// Playwright: the single-file build opened from disk, driven through the game-state hook
// (src/hook.ts). npm run smoke runs only the @boot test.
import { expect, test, type Page } from '@playwright/test';
import { mkdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const build = (query: string): string => `${pathToFileURL(resolve('dist-single/index.html')).href}?${query}`;
type S = { floor: number; ghost: { x: number; z: number }; orbit: { yaw: number }; fadedWalls: number };

async function open(page: Page, query: string): Promise<string[]> {
  const errors: string[] = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  await page.goto(build(query));
  await expect.poll(() => page.evaluate(() => typeof window.game?.step)).toBe('function');
  return errors;
}
const state = (page: Page): Promise<S> => page.evaluate(() => JSON.parse(JSON.stringify(window.game!.state)));

test('boots into the house with no errors @boot', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await page.evaluate(() => window.game!.step(30));
  expect(await page.evaluate(() => window.game!.scene)).toBe('play');
  expect((await state(page)).fadedWalls).toBeGreaterThan(0);
  mkdirSync('production/qa/evidence', { recursive: true });
  await page.screenshot({ path: 'production/qa/evidence/m1-ground-floor.png' });
  expect(errors).toEqual([]);
});

test('WASD moves the ghost, Q rotates the camera, Page Up changes floor', async ({ page }) => {
  await open(page, 'manual=1');
  const s0 = await state(page);
  await page.evaluate(() => { const g = window.game!; g.hold('KeyW', true); g.hold('KeyQ', true); g.step(60); g.hold('KeyW', false); g.hold('KeyQ', false); });
  const s1 = await state(page);
  expect(Math.hypot(s1.ghost.x - s0.ghost.x, s1.ghost.z - s0.ghost.z)).toBeGreaterThan(1);
  expect(s1.orbit.yaw).not.toBe(s0.orbit.yaw);
  await page.evaluate(() => { window.game!.press('PageUp'); window.game!.step(30); });
  expect((await state(page)).floor).toBe(1);
  await page.screenshot({ path: 'production/qa/evidence/m1-upstairs-rotated.png' });
});

type Debug = { ghost(x: number, z: number, floor?: number): void; fear(f: number): void; use(id: string): string; victimAt(): { x: number; z: number } };
type V = { fear: number; state: string; mode: string; room: string; asleep: boolean };
const victim = (page: Page): Promise<V> => page.evaluate(() => JSON.parse(JSON.stringify((window.game!.state as { victim: unknown }).victim)));

test('Milestone 2: scares raise fear, repeats go stale, Fear 100 is death', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await page.evaluate(() => window.game!.step(60)); // Gerald walks to dinner in the kitchen
  expect((await victim(page)).room).toBe('Kitchen');
  // From the living room he notices nothing.
  expect(await page.evaluate(() => (window as unknown as { debug: Debug }).debug.use('knock'))).toBe('unseen');
  await page.evaluate(() => { const d = (window as unknown as { debug: Debug }).debug; d.ghost(9.5, 4.5); window.game!.step(300); });
  expect(await page.evaluate(() => (window as unknown as { debug: Debug }).debug.use('flicker'))).toBe('scared');
  const first = (await victim(page)).fear;
  expect(first).toBeGreaterThan(0);
  expect(await page.evaluate(() => (window as unknown as { debug: Debug }).debug.use('flicker'))).toBe('cooldown');
  await page.evaluate(() => window.game!.step(60));
  await page.evaluate(() => { window.game!.step(300); (window as unknown as { debug: Debug }).debug.use('flicker'); });
  const second = (await victim(page)).fear - first;
  expect(second).toBeLessThan(first); // the same scare in the same room is stale
  await page.screenshot({ path: 'production/qa/evidence/m2-scare.png' });
  await page.evaluate(() => { const d = (window as unknown as { debug: Debug }).debug; window.game!.step(400); d.fear(99); d.use('knock'); window.game!.step(30); });
  const v = await victim(page);
  expect(v.state).toBe('Dead');
  expect(v.mode).toBe('dead');
  await page.screenshot({ path: 'production/qa/evidence/m2-death.png' });
  expect(errors).toEqual([]);
});

test('Milestone 2: Gerald follows his routine up the stairs to bed and falls asleep', async ({ page }) => {
  await open(page, 'manual=1');
  // 23:50 is 2h50m after 9 pm; at 80 s an hour that is 226.7 s, then walking and dozing off.
  await page.evaluate(() => window.game!.step(60 * 300));
  const v = await victim(page);
  expect(v.room).toBe('Main bedroom');
  expect(v.asleep).toBe(true);
  await page.evaluate(() => { (window as unknown as { debug: Debug }).debug.ghost(3, 3, 1); window.game!.step(1); });
  await page.screenshot({ path: 'production/qa/evidence/m2-asleep.png' });
});
