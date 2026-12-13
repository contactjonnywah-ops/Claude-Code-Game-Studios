// Playwright: the single-file build opened from disk, driven through the game-state hook
// (src/hook.ts). npm run smoke runs only the @boot test.
import { expect, test, type Page } from '@playwright/test';
import { mkdirSync, readFileSync } from 'node:fs';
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

type Debug = { ghost(x: number, z: number, floor?: number): void; fear(f: number): void; use(id: string): string; victimAt(): { x: number; z: number }; energy(c: number, e?: number): void; time(h: number): void };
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

type G = { tier: number; witching: boolean; lost: boolean; won: boolean; energy: { current: number; earned: number } };
const g = (page: Page): Promise<G> => page.evaluate(() => JSON.parse(JSON.stringify(window.game!.state)));
const dbg = (page: Page, f: string): Promise<unknown> => page.evaluate(f);

test('Milestone 3: tiers unlock by energy earned, witching hour cuts costs, daybreak loses', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await page.evaluate(() => window.game!.step(60));
  expect(await dbg(page, "debug.use('throw')")).toBe('locked');
  // Scaring earns energy: Gerald is at dinner in the kitchen.
  await dbg(page, 'debug.ghost(9.5, 4.5); game.step(300)');
  const e0 = (await g(page)).energy.current;
  expect(await dbg(page, "debug.use('flicker')")).toBe('scared');
  expect((await g(page)).energy.current).toBeGreaterThan(e0 - 5);
  // 250 earned is tier 3: throw works on the kettle, levitate on the kitchen table.
  await dbg(page, 'debug.energy(200, 250); game.step(1)');
  expect((await g(page)).tier).toBe(3);
  expect(await dbg(page, "debug.use('levitate')")).not.toBe('locked');
  await dbg(page, 'game.step(20)');
  await page.screenshot({ path: 'production/qa/evidence/m3-tier3-levitate.png' });
  // The witching hour: 3 am, costs cut by a quarter.
  await dbg(page, 'debug.time(27.2); debug.energy(100); game.step(2)');
  const w = await g(page);
  expect(w.witching).toBe(true);
  expect(await dbg(page, "debug.use('writing')")).not.toBe('locked');
  await dbg(page, 'game.step(30)');
  await page.screenshot({ path: 'production/qa/evidence/m3-witching-hour.png' });
  // Daybreak.
  await dbg(page, 'debug.time(30); game.step(2)');
  expect((await g(page)).lost).toBe(true);
  await page.screenshot({ path: 'production/qa/evidence/m3-daybreak.png' });
  expect(errors).toEqual([]);
});

test('Milestone 3: writing costs 25% less in the witching hour', async ({ page }) => {
  await open(page, 'manual=1');
  await dbg(page, 'debug.time(26); debug.energy(100, 300); debug.ghost(1, 1); game.step(2)');
  await dbg(page, "debug.use('writing')");
  expect((await g(page)).energy.current).toBeCloseTo(75, 0);
  await dbg(page, 'debug.time(27.5); debug.energy(100, 300); debug.ghost(6, 9); game.step(2)');
  await dbg(page, "debug.use('writing')");
  expect((await g(page)).energy.current).toBeCloseTo(100 - Math.round(25 * 0.75), 0);
});

test('passing through a wall costs energy; with none left the wall stops the ghost', async ({ page }) => {
  await open(page, 'manual=1');
  const cost = JSON.parse(readFileSync('data/config.json', 'utf8')).wallPassCost.value;
  // From the living room, D at this camera angle heads through the wall into the kitchen.
  await dbg(page, "game.hold('KeyD', true); game.step(60); game.hold('KeyD', false)");
  const s = await g(page) as G & { ghost: { x: number } };
  expect(s.ghost.x).toBeGreaterThan(7);
  expect(s.energy.current).toBe(20 - cost);
  await dbg(page, "debug.ghost(6, 5); debug.energy(0); game.hold('KeyD', true); game.step(60); game.hold('KeyD', false)");
  const t = await g(page) as G & { ghost: { x: number } };
  expect(t.ghost.x).toBeLessThan(7);
});
