// Playwright: the physics playground's single-file build, opened from disk and stepped by hand.
import { expect, test, type Page } from '@playwright/test';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const URL_ = `${pathToFileURL(resolve('dist-single/playground/playground.html')).href}?manual=1&seed=7`;
const data = JSON.parse(readFileSync('data/playground_scene.json', 'utf8'));
const caps = JSON.parse(readFileSync('data/impact_materials.json', 'utf8')).settings;
interface Spot { x: number; y: number; z: number; px: number; py: number }
interface State { hits: number; things: number; holding: string | null; particles: number; sparks: number; marks: number; scrapes: number; voices: number; at: Record<string, Spot> }
const errors: string[] = [];

test.beforeEach(async ({ page }) => {
  errors.length = 0;
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => { if (m.type() === 'error' || m.text().includes('ImpactSystem')) errors.push(m.text()); });
  await page.goto(URL_);
  await expect.poll(() => page.evaluate(() => typeof window.game?.step)).toBe('function');
});
test.afterEach(() => { expect(errors).toEqual([]); });

/** Runs n frames, drawing only the last. */
const step = (page: Page, n: number): Promise<State> => page.evaluate(k => {
  window.game!.step(k - 1, false); window.game!.step(1);
  return JSON.parse(JSON.stringify(window.game!.state));
}, n);
/** How many pixels of an area of the screen are the hot yellow-white of a spark. */
async function hot(page: Page, clip: { x: number; y: number; width: number; height: number }): Promise<number> {
  const png = (await page.screenshot({ clip })).toString('base64');
  return page.evaluate(async data => {
    const image = new Image();
    image.src = `data:image/png;base64,${data}`;
    await image.decode();
    const g = Object.assign(document.createElement('canvas'), { width: image.width, height: image.height }).getContext('2d')!;
    g.drawImage(image, 0, 0);
    const { data: px } = g.getImageData(0, 0, image.width, image.height);
    let n = 0;
    for (let i = 0; i < px.length; i += 4) if (px[i] > 235 && px[i + 1] > 170 && px[i] - px[i + 2] > 25) n++;
    return n;
  }, png);
}
const apart = (a: Spot, b: Spot): number => Math.hypot(a.x - b.x, a.y - b.y, a.z - b.z);

test('the yard starts still and silent', async ({ page }) => {
  const first = await step(page, 1), later = await step(page, 180);
  for (const id of Object.keys(first.at)) expect(apart(first.at[id], later.at[id]), id).toBeLessThan(0.005);
  expect(later).toMatchObject({ hits: 0, particles: 0, marks: 0, scrapes: 0 });
});

test('a thrown rock cracks the window, then the next knocks the crates about', async ({ page }) => {
  const start = await step(page, 1);
  await page.locator('#throw').click();
  const cracked = await step(page, 60);
  await expect(page.locator('#log')).toContainText('Rock on glass pane');
  expect(cracked.marks).toBeGreaterThan(0);
  await page.locator('#throw').click();
  const fallen = await step(page, 90);
  await expect(page.locator('#log')).toContainText(/crate/i);
  expect(Object.keys(start.at).filter(id => id.startsWith('crate') && apart(start.at[id], fallen.at[id]) > 0.1).length).toBeGreaterThan(0);

  await page.locator('#reset').click();
  const again = await step(page, 1);
  expect(again).toMatchObject({ hits: 0, marks: 0, things: data.bodies.length });
  for (const id of Object.keys(start.at)) expect(apart(start.at[id], again.at[id]), id).toBeLessThan(0.005);
});

test('a sword picked up with the mouse sparks when swung down on the steel plate', async ({ page }) => {
  const { at } = await step(page, 1), sword = at.sword_1;
  await page.mouse.move(sword.px, sword.py);
  await page.mouse.down();
  expect((await step(page, 1)).holding).toMatch(/^sword/);
  await page.mouse.move(850, 330, { steps: 4 });
  await step(page, 50);
  await page.mouse.move(850, 640, { steps: 2 });
  const plate = { x: 640, y: 380, width: 420, height: 260 };
  expect(await hot(page, plate)).toBe(0);
  let seen = 0;
  for (let i = 0; i < 40 && seen < 20; i++) if ((await step(page, 1)).sparks > 2) seen = Math.max(seen, await hot(page, plate));
  expect(seen, 'pixels of spark on the screen').toBeGreaterThanOrEqual(20);
  await page.mouse.up();
  expect((await step(page, 1)).holding).toBeNull();
});

test('dragging empty space turns the camera and holds nothing', async ({ page }) => {
  const before = await step(page, 1);
  await page.mouse.move(640, 60);
  await page.mouse.down();
  await page.mouse.move(760, 60, { steps: 4 });
  const after = await step(page, 1);
  await page.mouse.up();
  expect(after.holding).toBeNull();
  expect(Math.abs(after.at.crate_1.px - before.at.crate_1.px)).toBeGreaterThan(10);
});

test('many throws stay within every cap, and nothing leaves the yard', async ({ page }) => {
  await page.locator('#throw').click();
  const most = await page.evaluate(() => {
    const top = { things: 0, particles: 0, marks: 0, voices: 0 };
    for (let i = 0; i < 40; i++) {
      window.game!.press('Space');
      window.game!.step(12, false);
      const s = window.game!.state as typeof top;
      for (const k of Object.keys(top) as (keyof typeof top)[]) top[k] = Math.max(top[k], s[k]);
    }
    return top;
  });
  expect(most.things).toBe(data.bodies.length + data.max_thrown);
  expect(most.particles).toBeLessThanOrEqual(caps.max_particles);
  expect(most.marks).toBeLessThanOrEqual(caps.max_marks);
  expect(most.voices).toBeLessThanOrEqual(caps.max_voices);
  const { at } = await step(page, 120);
  for (const [id, p] of Object.entries(at)) expect(Math.abs(p.x) < 5 && p.y > -0.1 && p.z > -4 && p.z < 5, `${id} at ${p.x}, ${p.y}, ${p.z}`).toBe(true);
});
