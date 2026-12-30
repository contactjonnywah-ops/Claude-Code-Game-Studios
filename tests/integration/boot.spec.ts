// Playwright: the single-file build opened from disk, driven through src/hook.ts and the page's
// own controls. npm run smoke runs only the @boot test.
import { expect, test, type Page } from '@playwright/test';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const build = (query: string): string => `${pathToFileURL(resolve('dist-single/index.html')).href}?${query}`;
const errors: string[] = [];
interface Lab { last: any; busy: boolean; particles: number; sparks: number; marks: number; scrapes: number; voices: number; scrapeVoices: number; audio: string }

/** Opens the bench with its loop stopped, so only step() moves it. */
async function open(page: Page, query = 'manual=1&seed=7'): Promise<void> {
  errors.length = 0;
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => { if (m.type() === 'error' || m.type() === 'warning' && m.text().includes('ImpactSystem')) errors.push(m.text()); });
  await page.goto(build(query));
  await expect.poll(() => page.evaluate(() => typeof window.game?.step)).toBe('function');
}
const pair = async (page: Page, striker: string, target: string): Promise<void> => {
  await page.locator('#striker').selectOption(striker);
  await page.locator('#target').selectOption(target);
};
const step = (page: Page, n: number): Promise<Lab> => page.evaluate(k => { window.game!.step(k); return JSON.parse(JSON.stringify(window.game!.state)); }, n);

/** Records the loudest sample that reaches the speakers, as window.loudest. Call before open(). */
async function listen(page: Page): Promise<void> {
  await page.addInitScript(() => {
    const connect = AudioNode.prototype.connect as (this: AudioNode, to: any, ...rest: any[]) => any;
    AudioNode.prototype.connect = function (this: AudioNode, to: any, ...rest: any[]) {
      if (to === this.context.destination) {
        const ear = this.context.createAnalyser();
        ear.fftSize = 32768; // two thirds of a second, so a busy page cannot miss the attack
        connect.call(this, ear);
        const heard = new Float32Array(ear.fftSize);
        (window as any).loudest = 0;
        setInterval(() => { ear.getFloatTimeDomainData(heard); (window as any).loudest = Math.max((window as any).loudest, ...heard.map(Math.abs)); }, 10);
      }
      return connect.call(this, to, ...rest);
    } as any;
  });
}

test.afterEach(() => { expect(errors).toEqual([]); });

test('boots to the bench with no errors @boot', async ({ page }) => {
  await open(page);
  expect(await page.evaluate(() => window.game!.scene)).toBe('bench');
  await expect(page.locator('#strike')).toBeVisible();
});

test('sword on sword sparks, scratches and plays a sound', async ({ page }) => {
  await listen(page);
  await open(page);
  await page.locator('#strike').click();
  const s = await step(page, 11);
  expect(s.last.kind).toBe('hit');
  expect(s.sparks).toBeGreaterThan(2);
  expect(s.marks).toBe(1);
  expect(s.voices).toBe(1);
  await expect(page.locator('#verdict')).toHaveText('Sword on sword, 6.0 m/s');
  await expect.poll(async () => (await step(page, 0)).audio).toBe('running');
  await expect.poll(() => page.evaluate(() => (window as any).loudest)).toBeGreaterThan(0.1);
  expect((await step(page, 300)).particles).toBe(0); // everything thrown is gone in time
});

test('the first hit is as loud as the next, and a thud as loud as a clang', async ({ page }) => {
  // Regression: a compressor node starts part closed and swallowed most of the first hit.
  await listen(page);
  await open(page);
  await pair(page, 'hammer', 'concrete_slab');
  const loudness = async (): Promise<number> => {
    await page.locator('#strike').click();
    await page.evaluate(() => { (window as any).loudest = 0; window.game!.step(11, false); });
    await page.waitForTimeout(600); // the thud is over in 0.6 s of real time
    const peak = await page.evaluate(() => (window as any).loudest);
    await page.waitForTimeout(800); // until the listener has forgotten it
    await step(page, 60);
    return peak;
  };
  const first = await loudness(), next = await loudness();
  expect(first).toBeGreaterThan(next * 0.75);
  await pair(page, 'sword', 'sword');
  expect(await loudness()).toBeGreaterThan(next * 0.6);
});

test('hammer on concrete throws chips and dust but no sparks', async ({ page }) => {
  await open(page);
  await pair(page, 'hammer', 'concrete_slab');
  await page.locator('#strike').click();
  const s = await step(page, 11);
  expect(s.sparks).toBe(0);
  expect(s.particles).toBeGreaterThan(8);
  expect(s.last.plan.mark.kind).toBe('dent');
});

test('a scrape sounds and leaves a trail while it lasts, then stops by itself', async ({ page }) => {
  await open(page);
  await pair(page, 'sword', 'stone_slab');
  await page.locator('#scrape').click();
  const during = await step(page, 15);
  expect(during).toMatchObject({ scrapes: 1, scrapeVoices: 1 });
  expect(during.sparks).toBeGreaterThan(0);
  const after = await step(page, 90);
  expect(after).toMatchObject({ scrapes: 0, scrapeVoices: 0, busy: false });
  expect(after.marks).toBeGreaterThan(10);
});

test('clicking the target strikes it and dragging scrapes it', async ({ page }) => {
  await open(page);
  await pair(page, 'hammer', 'wood_plank');
  const box = (await page.locator('#game').boundingBox())!, x = box.x + box.width / 2, y = box.y + box.height / 2;
  await page.mouse.click(x, y);
  expect((await step(page, 11)).last.kind).toBe('hit');
  await step(page, 60);
  await page.mouse.move(x, y);
  await page.mouse.down();
  for (let i = 1; i <= 8; i++) { await page.mouse.move(x + i * 10, y); await step(page, 1); }
  expect((await step(page, 1)).last.kind).toBe('scrape');
  await page.mouse.up();
  expect((await step(page, 60)).scrapes).toBe(0);
});

test('caps hold when contacts pile up', async ({ page }) => {
  await open(page);
  await pair(page, 'hammer', 'glass_pane');
  await page.locator('#speed').fill('12');
  await page.locator('#strike').click();
  const s = await page.evaluate(() => {
    let most = 0, voices = 0, marks = 0;
    for (let i = 0; i < 150; i++) {
      window.game!.press('Space');
      window.game!.step(10, false);
      const now = window.game!.state as { particles: number; voices: number; marks: number };
      most = Math.max(most, now.particles); voices = Math.max(voices, now.voices); marks = Math.max(marks, now.marks);
    }
    return { most, voices, marks };
  });
  const caps = JSON.parse(readFileSync('data/impact_materials.json', 'utf8')).settings;
  expect(s.most).toBeLessThanOrEqual(caps.max_particles);
  expect(s.voices).toBeLessThanOrEqual(caps.max_voices);
  expect(s.marks).toBe(caps.max_marks);
});

test('an edit changes the next hit, saves to a file, loads back and can be undone', async ({ page }) => {
  await open(page);
  await pair(page, 'hammer', 'concrete_slab');
  const chips = async (): Promise<number> => {
    await page.locator('#strike').click();
    const { last } = await step(page, 11);
    await step(page, 60);
    return last.plan.debris.find((d: any) => d.kind === 'chip')?.count ?? 0;
  };
  const amount = page.locator('[data-path="debris.amount"]');
  const before = await chips();
  await page.locator('#subject').selectOption('material:concrete');
  await amount.fill('0');
  expect(await chips()).toBe(0);
  const [download] = await Promise.all([page.waitForEvent('download'), page.locator('#save').click()]);
  const saved = readFileSync(await download.path(), 'utf8');
  expect(JSON.parse(saved).materials.concrete.debris.amount).toBe(0);

  await page.locator('#reset').click();
  expect(await chips()).toBe(before);
  await page.locator('#file').setInputFiles({ name: 'mine.json', mimeType: 'application/json', buffer: Buffer.from(saved) });
  await expect(page.locator('#message')).toHaveText('Loaded mine.json.');
  expect(await chips()).toBe(0);
  await page.locator('#file').setInputFiles({ name: 'bad.json', mimeType: 'application/json', buffer: Buffer.from('{"version":1}') });
  await expect(page.locator('#message')).toContainText('bad.json was not loaded');
  expect(await chips()).toBe(0); // the library in use is untouched
});

test('ticking a pair value tunes that pair, and unticking blends it again', async ({ page }) => {
  await open(page);
  await pair(page, 'hammer', 'concrete_slab');
  const sparks = async (): Promise<number> => {
    await page.locator('#strike').click();
    const { last } = await step(page, 11);
    await step(page, 60);
    return last.plan.debris.find((d: any) => d.kind === 'spark')?.count ?? 0;
  };
  await page.locator('#subject').selectOption('pair');
  await page.getByRole('checkbox', { name: 'Sparks at full strength' }).check();
  await page.locator('[data-path="sparks"]').fill('60');
  expect(await sparks()).toBeGreaterThan(20);
  await page.getByRole('checkbox', { name: 'Sparks at full strength' }).uncheck();
  expect(await sparks()).toBe(0);
});
