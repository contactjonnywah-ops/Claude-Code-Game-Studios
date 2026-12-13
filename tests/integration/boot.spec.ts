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
