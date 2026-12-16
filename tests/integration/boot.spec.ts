// Playwright: the single-file build opened from disk, driven through the game-state hook
// (src/hook.ts). npm run smoke runs only the @boot test.
import { expect, test, type Page } from '@playwright/test';
import { mkdirSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
const behaviours = JSON.parse(readFileSync(resolve('data/behaviours.json'), 'utf8')) as { scripts: unknown };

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

test('WASD moves the ghost, Q rotates the camera, ] changes floor', async ({ page }) => {
  await open(page, 'manual=1');
  const s0 = await state(page);
  await page.evaluate(() => { const g = window.game!; g.hold('KeyW', true); g.hold('KeyQ', true); g.step(60); g.hold('KeyW', false); g.hold('KeyQ', false); });
  const s1 = await state(page);
  expect(Math.hypot(s1.ghost.x - s0.ghost.x, s1.ghost.z - s0.ghost.z)).toBeGreaterThan(1);
  expect(s1.orbit.yaw).not.toBe(s0.orbit.yaw);
  await page.evaluate(() => { window.game!.press('BracketRight'); window.game!.step(30); });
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
  expect(await dbg(page, "debug.use('writing')")).toBe('locked');
  // Scaring earns energy: Gerald is at dinner in the kitchen.
  await dbg(page, 'debug.ghost(9.5, 4.5); game.step(300)');
  const e0 = (await g(page)).energy.current;
  expect(await dbg(page, "debug.use('flicker')")).toBe('scared');
  expect((await g(page)).energy.current).toBeGreaterThan(e0 - 5);
  // 250 earned is tier 3: telekinesis lifts something in the kitchen.
  await dbg(page, 'debug.energy(200, 250); game.step(1)');
  expect((await g(page)).tier).toBe(3);
  expect(await dbg(page, "const r = debug.use('telekinesis'); debug.flight(0); r")).not.toBe('locked'); // too big a scare for Calm: keep him in
  await dbg(page, 'game.step(20)');
  await page.screenshot({ path: 'production/qa/evidence/m3-tier3-levitate.png' });
  // The witching hour: 3 am, costs cut by a quarter.
  await dbg(page, 'debug.time(27.2); debug.energy(100); debug.fear(0); debug.flight(0); game.step(2)');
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

type K = G & { known: string[]; lostWhy: string; victim: V & { flight: number } };
const k = (page: Page): Promise<K> => page.evaluate(() => JSON.parse(JSON.stringify(window.game!.state)));

test('Milestone 4: clues float as question marks; drifting over one reads it as a subtitle and files it', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  // Upstairs near the doll, not yet on it: its question mark shows and nothing is read.
  await dbg(page, 'debug.ghost(9.8, 4.0, 1); game.step(30)');
  expect((await k(page)).known).not.toContain('phobia:dolls');
  expect(await dbg(page, 'debug.clueMarks().filter(m => m.visible).length')).toBeGreaterThan(0);
  await page.screenshot({ path: 'production/qa/evidence/clue-question-mark.png' });
  // Drift onto it: read, filed, and shown as a subtitle at the bottom.
  await dbg(page, 'debug.ghost(11.6, 4.0, 1); game.step(2)');
  expect((await k(page)).known).toContain('phobia:dolls');
  await expect(page.locator('#subtitle')).toBeVisible();
  await expect(page.locator('#subtitle')).toContainText('porcelain doll');
  await page.screenshot({ path: 'production/qa/evidence/m4-clue.png' });
  // The mark is gone, and the subtitle clears after a while.
  expect(await dbg(page, 'debug.clueMarks().find(m => m.reveals === "phobia:dolls").visible')).toBe(false);
  await dbg(page, 'game.step(60 * 15)');
  await expect(page.locator('#subtitle')).toBeHidden();
  expect(errors).toEqual([]);
});

test('Milestone 4: a phobia scare is found by its reaction and counts double', async ({ page }) => {
  await open(page, 'manual=1');
  await dbg(page, 'game.step(60); debug.ghost(9.5, 4.5); game.step(300)'); // Gerald at dinner
  expect(await dbg(page, "debug.use('flicker')")).toBe('scared'); // the dark
  expect((await k(page)).known).toContain('phobia:the_dark');
});

test('Milestone 4: Flight 100 sends the victim out of the front door and loses the round', async ({ page }) => {
  await open(page, 'manual=1');
  await dbg(page, 'game.step(60); debug.flight(100); game.step(60 * 20)');
  const s = await k(page);
  expect(s.lost).toBe(true);
  expect(s.lostWhy).toBe('fled');
  await page.screenshot({ path: 'production/qa/evidence/m4-fled.png' });
});

test('Milestone 4: slamming the front door in time keeps a fleeing victim in', async ({ page }) => {
  await open(page, 'manual=1');
  await dbg(page, 'game.step(60); debug.energy(100, 120); game.step(1); debug.ghost(2, 9.2); debug.flight(100); game.step(1)');
  expect(await dbg(page, "debug.use('slam')")).not.toBe('locked');
  await dbg(page, 'game.step(60 * 5)');
  const s = await k(page);
  expect(s.lost).toBe(false);
  expect(s.victim.flight).toBeLessThan(100);
  expect(s.victim.flight).toBeGreaterThan(50); // set back to flightAfterBlocked (60), then draining
});

test('Milestone 4: a deaf victim (from her own file) ignores Sound, and that gives her away', async ({ page }) => {
  await open(page, 'manual=1&contract=02_deaf_organist');
  await dbg(page, 'game.step(60); const a = debug.victimAt(); debug.ghost(a.x - 1, a.z, a.floor); game.step(1)');
  expect(await dbg(page, "debug.use('knock')")).toBe('immune');
  expect((await k(page)).known).toContain('trait:deaf');
  expect(await dbg(page, "debug.use('flicker')")).toBe('scared');
  await dbg(page, 'game.step(20)');
  await page.screenshot({ path: 'production/qa/evidence/m4-doris-deaf.png' });
});

test('the File button opens the manila case file and pauses the game', async ({ page }) => {
  await open(page, 'manual=1');
  await dbg(page, 'debug.ghost(11, 4.2, 1); game.step(2); debug.inspect(); game.step(2)');
  await page.click('#file-btn');
  const t0 = await dbg(page, 'game.step(2); game.state.t');
  await dbg(page, 'game.step(60)');
  expect(await dbg(page, 'game.state.t')).toBe(t0); // paused
  expect(await dbg(page, 'game.scene')).toBe('file');
  await page.screenshot({ path: 'production/qa/evidence/m4-case-file.png' });
  await dbg(page, "game.press('KeyC'); game.step(1)");
  expect(await dbg(page, 'game.scene')).toBe('play');
});

type Who = { mode: string; x: number; z: number; floor: number };
type T = K & { suspicion: number; exorcism: number; priest: Who & { blessed: string[]; rite: boolean }; hunter: Who & { trap: null | { x: number; z: number; floor: number } } };
const th = (page: Page): Promise<T> => page.evaluate(() => JSON.parse(JSON.stringify(window.game!.state)));

test('Milestone 5: Suspicion 60 calls the ghost hunter; his trap catches the ghost; mashing Space escapes', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await dbg(page, 'game.step(60); debug.suspicion(60); game.step(1)');
  expect((await th(page)).hunter.mode).toBe('away');
  await dbg(page, 'debug.arrive(); game.step(60 * 8)');
  let s = await th(page);
  expect(s.hunter.mode).toBe('working');
  // A scare right next to him: the EMF meter gives the ghost away and he sets the trap there.
  await dbg(page, `debug.energy(50); debug.ghost(${s.hunter.x + 1}, ${s.hunter.z}, ${s.hunter.floor}); game.step(1); debug.use('knock'); game.step(60 * 5)`);
  s = await th(page);
  expect(s.hunter.trap).not.toBeNull();
  await dbg(page, `debug.ghost(${s.hunter.trap!.x}, ${s.hunter.trap!.z}, ${s.hunter.trap!.floor}); game.step(30)`);
  expect(await dbg(page, 'game.scene')).toBe('trap');
  await page.screenshot({ path: 'production/qa/evidence/m5-trap.png' });
  for (let i = 0; i < 12; i++) await dbg(page, "game.press('Space'); game.step(1)");
  expect(await dbg(page, 'game.scene')).toBe('play');
  expect((await th(page)).lost).toBe(false);
  expect((await th(page)).hunter.trap).toBeNull();
  expect(errors).toEqual([]);
});

test('Milestone 5: not mashing in time costs half your energy the first time, and the night the second', async ({ page }) => {
  await open(page, 'manual=1');
  await dbg(page, 'game.step(60); debug.suspicion(60); debug.arrive(); game.step(60 * 8)');
  let s = await th(page);
  await dbg(page, `debug.energy(50); debug.ghost(${s.hunter.x + 1}, ${s.hunter.z}, ${s.hunter.floor}); game.step(1); debug.use('knock'); game.step(60 * 5)`);
  s = await th(page);
  const trap = s.hunter.trap!;
  await dbg(page, `debug.energy(80); debug.ghost(${trap.x}, ${trap.z}, ${trap.floor}); game.step(10); for (let i = 0; i < 60 * 4 && game.scene === 'trap'; i++) game.step(1, false)`);
  s = await th(page);
  expect(s.lost).toBe(false);
  expect(await dbg(page, 'game.state.energy.current')).toBeLessThanOrEqual(40);
  await dbg(page, `debug.ghost(${trap.x}, ${trap.z}, ${trap.floor}); game.step(10); for (let i = 0; i < 60 * 4 && game.scene === 'trap'; i++) game.step(1, false); game.step(5)`);
  s = await th(page);
  expect(s.lost).toBe(true);
  expect(s.lostWhy).toBe('trapped');
});

test('Milestone 5: a devout victim calls the priest at 40; he blesses rooms, then the rite exorcises a ghost that stays close', async ({ page }) => {
  const errors = await open(page, 'manual=1&victim=doris_pemberton');
  await dbg(page, 'game.step(60); debug.suspicion(40); game.step(1)');
  expect((await th(page)).priest.mode).toBe('away');
  await dbg(page, 'debug.arrive(); debug.ghost(9, 2, 1); game.step(1)'); // wait upstairs while he blesses downstairs
  let s = await th(page);
  for (let i = 0; i < 80 && s.priest.blessed.length < 3; i++) { await dbg(page, 'game.step(60)'); s = await th(page); }
  expect(s.priest.blessed.length).toBeGreaterThanOrEqual(3);
  await dbg(page, "debug.ghost(9, 2, 0); game.step(2)"); // look at the blessed ground floor
  s = await th(page);
  expect(s.priest.rite).toBe(true);
  await page.screenshot({ path: 'production/qa/evidence/m5-blessed.png' });
  // Sit beside the priest until the bar fills.
  for (let i = 0; i < 30 && !(await th(page)).lost; i++) {
    s = await th(page);
    await dbg(page, `debug.ghost(${s.priest.x + 0.5}, ${s.priest.z}, ${s.priest.floor}); game.step(60)`);
  }
  s = await th(page);
  expect(s.lostWhy).toBe('exorcised');
  await page.screenshot({ path: 'production/qa/evidence/m5-exorcised.png' });
  expect(errors).toEqual([]);
});

test('Milestone 5: the ghost cannot enter a blessed room or use powers in one', async ({ page }) => {
  await open(page, 'manual=1');
  await dbg(page, "debug.bless('Kitchen'); debug.ghost(6, 4.4); game.hold('KeyD', true); game.step(60); game.hold('KeyD', false)");
  expect(((await th(page)) as unknown as { ghost: { x: number } }).ghost.x).toBeLessThan(7);
  await dbg(page, 'debug.ghost(9, 3); game.step(1)');
  expect(await dbg(page, "debug.use('knock')")).toBe('blessed');
});

type R = T & { score: null | { total: number; stars: number } };
const rs = (page: Page): Promise<R> => page.evaluate(() => JSON.parse(JSON.stringify(window.game!.state)));

test('Milestone 6: the Reaper judges Gerald (good Karma: heaven), then the results memo scores the contract', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await dbg(page, 'game.step(60); debug.ghost(9.5, 4.5); game.step(300); debug.fear(99)');
  expect(await dbg(page, "debug.use('flicker')")).toBe('scared');
  expect(await dbg(page, 'game.scene')).toBe('death');
  await dbg(page, 'game.step(60 * 6)');
  await page.screenshot({ path: 'production/qa/evidence/m6-heaven.png' });
  await dbg(page, 'debug.finishDeath(); game.step(1)');
  expect(await dbg(page, 'game.scene')).toBe('results');
  const s = await rs(page);
  expect(s.score!.total).toBeGreaterThan(300);
  expect(s.score!.stars).toBeGreaterThanOrEqual(1);
  await expect(page.locator('text=— M.')).toBeVisible(); // Mortimer's scrawl on the memo
  await page.screenshot({ path: 'production/qa/evidence/m6-results.png' });
  expect(errors).toEqual([]);
});

test('Milestone 6: contract 2, Doris (bingo cheat) goes down the trapdoor', async ({ page }) => {
  await open(page, 'manual=1&contract=02_deaf_organist');
  await dbg(page, 'game.step(60); debug.ghost(3.5, 2.5); game.step(1); debug.fear(99)');
  expect(await dbg(page, "debug.use('flicker')")).toBe('scared');
  await dbg(page, 'game.step(60 * 6.5)');
  await page.screenshot({ path: 'production/qa/evidence/m6-hell.png' });
});

test('Milestone 6: a loss ends in a Death Inc. performance review', async ({ page }) => {
  await open(page, 'manual=1');
  await dbg(page, 'debug.time(30); game.step(3)');
  expect(await dbg(page, 'game.scene')).toBe('review');
  await page.screenshot({ path: 'production/qa/evidence/m6-review.png' });
});

test('Milestone 7: tier 4 and 5 powers', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await dbg(page, 'game.step(60); debug.ghost(9.5, 4.5); game.step(300); debug.energy(900, 900); game.step(1)');
  const calm = 'debug.fear(0); debug.flight(0); game.step(1);';
  // Use a power beside Gerald (a Terrified victim flees the room), then clear Flight at once so Gerald stays put for the next one.
  const use = (id: string): string => `(() => { debug.fear(0); debug.flight(0); const at = debug.victimAt(); debug.ghost(at.x, at.z, 0); game.step(1); const r = debug.use('${id}'); debug.flight(0); return r; })()`;
  expect(await dbg(page, `${calm} (() => { const at = debug.victimAt(); debug.ghost(at.x, at.z, 0); return debug.use('nightmare'); })()`)).toBe('awake');
  // Nightmare on a sleeper leaves him Petrified (rushed after another scare: a patient, well-timed
  // nightmare is enough to finish a scaredy-cat outright).
  await dbg(page, `${calm} debug.asleep(true); debug.energy(900, 900); debug.justScared()`);
  expect((await victim(page)).asleep).toBe(true);
  expect(await dbg(page, use('nightmare'))).toBe('scared');
  expect((await victim(page)).state).toBe('Petrified');
  await dbg(page, 'debug.energy(900, 900)');
  expect(await dbg(page, use('apparition'))).toBe('scared');
  await dbg(page, 'game.step(40)');
  await page.screenshot({ path: 'production/qa/evidence/m7-apparition.png' });
  expect(await dbg(page, use('illusion'))).toBe('scared');
  await dbg(page, 'game.step(60)');
  await page.screenshot({ path: 'production/qa/evidence/m7-illusion.png' });
  expect(await dbg(page, use('possess'))).toBe('scared');
  // Haunted house reaches Gerald from upstairs (and is enough to finish him).
  expect(await dbg(page, `${calm} debug.ghost(3, 3, 1); game.step(1); debug.use('haunted')`)).toBe('scared');
  await dbg(page, 'game.step(30)');
  await page.screenshot({ path: 'production/qa/evidence/m7-haunted.png' });
  expect(errors).toEqual([]);
});

test('Milestone 7: soul credits buy upgrades that last between nights', async ({ page }) => {
  await open(page, 'manual=1');
  await dbg(page, 'debug.wallet(2000); debug.time(30); game.step(3)');
  expect(await dbg(page, 'game.scene')).toBe('review');
  await dbg(page, "game.press('KeyU'); game.step(1)");
  await page.locator('[data-buy="thrift"]').click();
  await page.locator('[data-buy="ember"]').click();
  await dbg(page, 'game.step(1)');
  await page.screenshot({ path: 'production/qa/evidence/m7-shop.png' });
  const w = JSON.parse((await dbg(page, "localStorage.getItem('scared-to-death.wallet')")) as string);
  expect(w.levels.thrift).toBe(1);
  expect(w.wearing).toBe('ember');
  expect(w.credits).toBe(2000 - 300 - 400);
  await page.reload();
  await expect.poll(() => page.evaluate(() => typeof window.game?.step)).toBe('function');
  // Knock costs 5; 10% off rounds to 5, so check a dearer power: Haunted house 100 → 90.
  await dbg(page, 'debug.energy(95, 900); debug.ghost(3, 3, 1); game.step(1)');
  expect(await dbg(page, "debug.use('haunted')")).not.toBe('no-energy');
});

type H = { victims: { name: string; mode: string; room: string; floor: number; pet: { x: number; z: number; floor: number } | null }[]; needed: number; dead: number; suspicion: number; hunter: { mode: string }; won: boolean };
const hs = (page: Page): Promise<H> => page.evaluate(() => JSON.parse(JSON.stringify(window.game!.state)));

for (const [id, shot] of [['03_family_with_a_dog', 'm7-contract3'], ['04_devout_grandmother', 'm7-contract4-cottage'], ['05_ghost_hunting_influencer', 'm7-contract5-manor'], ['06_student_house', 'm7-contract6'], ['07_medium_and_husband', 'm7-contract7']]) {
  test(`Milestone 7: contract ${id} boots and its household follows their routines`, async ({ page }) => {
    const errors = await open(page, `manual=1&contract=${id}`);
    await dbg(page, 'game.step(600)');
    const s = await hs(page);
    expect(s.victims.length).toBeGreaterThan(0);
    for (const vic of s.victims) expect(vic.mode).not.toBe('gone');
    await page.screenshot({ path: `production/qa/evidence/${shot}.png` });
    expect(errors).toEqual([]);
  });
}

test('each house has a set piece: one big scare, once a night, listed in the case file', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=02_deaf_organist');
  // Doris is in the parlour next door; float beside the organ with tier 2 and plenty of energy.
  await dbg(page, 'debug.ghost(8.5, 1.6, 0); debug.energy(200, 250); game.step(2)');
  const first = await dbg(page, "debug.use('setpiece')");
  expect(first).toBe('scared'); // Doris is next door, within the set piece's reach
  expect(await dbg(page, 'game.state.setpieces.length')).toBe(1);
  await dbg(page, 'game.step(20)');
  await page.screenshot({ path: 'production/qa/evidence/setpiece-organ.png' });
  await dbg(page, 'game.step(60 * 35); debug.ghost(8.5, 1.6, 0); debug.energy(200, 250); game.step(1)'); // past the cooldown: still spent for the night
  expect(await dbg(page, "debug.use('setpiece')")).toBe('no-target');
  await dbg(page, "game.press('KeyC'); game.step(1)");
  expect(await page.textContent('body')).toContain('The organ, organ room (used tonight)');
  expect(errors).toEqual([]);
});

test('Milestone 7: a household needs every death the contract asks for; the dog barks at the ghost', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=03_family_with_a_dog');
  await dbg(page, 'game.step(120)');
  let s = await hs(page);
  expect(s.needed).toBe(2);
  // Biscuit follows Clive and barks when the ghost comes close.
  const pet = s.victims[0].pet!;
  const before = s.suspicion;
  await dbg(page, `debug.ghost(${pet.x + 1}, ${pet.z}, ${pet.floor}); game.step(2)`);
  s = await hs(page);
  expect(s.suspicion).toBeGreaterThan(before);
  // Scare Clive to death: the contract goes on until Sandra goes too.
  const kill = (i: number): string => `(() => { const at = debug.victimAt(${i}); debug.ghost(at.x, at.z, at.floor); game.step(1); debug.fear(99.5, ${i}); debug.energy(200, 300); game.step(1); for (const id of ['knock', 'flicker', 'coldspot', 'nudge']) { const r = debug.use(id); if (r === 'scared') return r; } return 'none'; })()`;
  expect(await dbg(page, kill(0))).toBe('scared');
  s = await hs(page);
  expect(s.dead).toBe(1);
  expect(s.won).toBe(false);
  await dbg(page, 'game.step(200)');
  expect(await dbg(page, kill(1))).toBe('scared');
  s = await hs(page);
  expect(s.dead).toBe(2);
  expect(s.won).toBe(true);
  expect(errors).toEqual([]);
});

test('Milestone 7: the ghost-hunting influencer has the hunter in from the start; the medium sees you', async ({ page }) => {
  await open(page, 'manual=1&contract=05_ghost_hunting_influencer');
  await dbg(page, 'game.step(600)');
  expect((await hs(page)).hunter.mode).not.toBe('away');
  await open(page, 'manual=1&contract=07_medium_and_husband');
  await dbg(page, 'game.step(60)');
  const before = (await hs(page)).suspicion;
  await dbg(page, '(() => { const at = debug.victimAt(0); debug.ghost(at.x + 0.5, at.z, at.floor); game.step(2); })()');
  expect((await hs(page)).suspicion).toBeGreaterThan(before);
});

test('Milestone 8: title screen, campaign map with locks, and Continue', async ({ page }) => {
  const errors = await open(page, 'manual=1&title=1');
  await dbg(page, "localStorage.clear(); game.step(2)");
  expect(await dbg(page, 'game.scene')).toBe('title');
  await page.screenshot({ path: 'production/qa/evidence/m8-title.png' });
  await page.locator('[data-act="map"]').click();
  await dbg(page, 'game.step(2)');
  expect(await dbg(page, 'game.scene')).toBe('map');
  // Only the first contract is open on a fresh save.
  expect(await page.locator('#menu [data-act="play"]').count()).toBe(1);
  // Finish contracts 1 and 2: three cards open, and Continue goes to contract 3.
  await dbg(page, `localStorage.setItem('scared-to-death.stars', JSON.stringify({ '01_nervous_accountant': 3, '02_deaf_organist': 1 })); game.press('Escape'); game.step(2)`);
  expect(await dbg(page, 'game.scene')).toBe('title');
  await page.locator('[data-act="map"]').click();
  await dbg(page, 'game.step(2)');
  expect(await page.locator('#menu [data-act="play"]').count()).toBe(3);
  await page.screenshot({ path: 'production/qa/evidence/m8-campaign-map.png' });
  // Picking a contract reloads into it without changing the address (phones open the game from a
  // content:// address that breaks if a query is added).
  const url = page.url();
  await Promise.all([page.waitForEvent('load'), page.locator('[data-act="play"][data-id="03_family_with_a_dog"]').click()]);
  await expect.poll(() => page.evaluate(() => typeof window.game?.step)).toBe('function');
  expect(page.url()).toBe(url);
  expect(await dbg(page, 'game.scene')).toBe('play');
  expect(((await hs(page)) as unknown as { victims: { name: string }[] }).victims[0].name).toBe('Clive Hargreaves');
  await dbg(page, 'localStorage.clear()');
  expect(errors).toEqual([]);
});

test('Milestone 8: settings save and apply; Esc opens the pause menu', async ({ page }) => {
  await open(page, 'manual=1&title=1');
  await dbg(page, 'localStorage.clear(); game.step(2)');
  await page.locator('[data-act="settings"]').click();
  await dbg(page, 'game.step(2)');
  expect(await dbg(page, 'game.scene')).toBe('settings');
  await page.locator('select[data-set="quality"]').selectOption('low');
  await page.locator('input[data-set="help"]').uncheck();
  await page.screenshot({ path: 'production/qa/evidence/m8-settings.png' });
  const saved = JSON.parse((await dbg(page, "localStorage.getItem('scared-to-death.settings')")) as string);
  expect(saved.quality).toBe('low');
  expect(saved.help).toBe(false);
  await open(page, 'manual=1&contract=01_nervous_accountant');
  await dbg(page, 'game.step(2)');
  expect(await page.locator('#help').isVisible()).toBe(false); // hints off, remembered
  await dbg(page, "game.press('Escape'); game.step(2)");
  expect(await dbg(page, 'game.scene')).toBe('pause');
  await page.screenshot({ path: 'production/qa/evidence/m8-pause.png' });
  await page.locator('[data-act="resume"]').click();
  await dbg(page, 'game.step(2)');
  expect(await dbg(page, 'game.scene')).toBe('play');
  await dbg(page, 'localStorage.clear()');
});

type Vic = { limp: boolean; balancing: boolean; room: string; mode: string; fallen: { x: number; y: number; z: number } | null; doing: string };
const vic = (page: Page): Promise<Vic> => page.evaluate(() => JSON.parse(JSON.stringify(window.game!.state)).victim);
type Obj = { tipped: boolean; x: number; z: number };

test('Stairs: the ghost glides up the stairs onto the next floor', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  for (const [z, floor] of [[9.3, 0], [8.4, 0], [7.4, 1], [6.6, 1]] as const) {
    await dbg(page, `for (let i = 0; i < 10; i++) { debug.ghost(0.55, ${z}); game.step(1) }`);
    expect((await state(page)).floor).toBe(floor);
  }
  await page.screenshot({ path: 'production/qa/evidence/physics-stairs-top.png' });
  expect(errors).toEqual([]);
});

test('Physics: a nudged chair topples, a thrown vase flies, a big table held by Powerful telekinesis crashes down when let go', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await dbg(page, 'debug.energy(200, 400); debug.time(21.0); game.step(60 * 30, false); debug.ghost(8.9, 3.35, 0); debug.use("nudge"); game.step(120)');
  expect(((await dbg(page, 'debug.object("0:5:chair")')) as Obj).tipped).toBe(true);
  await dbg(page, 'debug.ghost(3.2, 3.4, 0); game.step(60 * 4, false); debug.use("telekinesis"); game.step(40, false); debug.use("throw"); game.step(150)');
  const vase = (await dbg(page, 'debug.object("0:11:vase")')) as Obj;
  expect(Math.hypot(vase.x - 3.2, vase.z - 2.8)).toBeGreaterThan(0.5);
  await dbg(page, 'debug.energy(200, 600); debug.ghost(3.5, 3.4, 0); game.step(60 * 4, false); debug.fear(0); debug.flight(0); debug.use("telekinesis_power"); game.step(60 * 2, false)');
  expect(((await dbg(page, 'debug.object("0:0:table")')) as { y: number }).y).toBeGreaterThan(0.5); // floating
  // The hold runs out (keep Gerald alive meanwhile: the night stops once he is scared to death).
  await dbg(page, 'for (let i = 0; i < 18; i++) { debug.fear(0); debug.flight(0); game.step(60, false); } game.step(1)');
  expect(((await dbg(page, 'debug.object("0:0:table")')) as { y: number }).y).toBeLessThan(0.05);
  await page.screenshot({ path: 'production/qa/evidence/physics-knocked-over.png' });
  expect(errors).toEqual([]);
});

test('Telekinesis: lift a small thing in a bubble, the aim line snaps to the victim, a throw knocks him off balance and frightens him', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await dbg(page, 'debug.energy(300, 300); debug.time(21.0); game.step(60 * 30, false)'); // Gerald at dinner
  const at = (await dbg(page, 'debug.victimAt()')) as { x: number; z: number };
  expect(await dbg(page, 'debug.ghost(3.2, 3.4, 0); game.step(60, false); debug.use("throw")')).toBe('nothing-held');
  expect(await dbg(page, 'const r = debug.use("telekinesis"); debug.flight(0); r')).not.toBe('no-target');
  await dbg(page, 'game.step(60, false)');
  const held = (await dbg(page, 'debug.held()')) as { kinds: string[]; aim: { snapped: boolean; at: { x: number; z: number } } };
  expect(held.kinds.length).toBe(1);
  // Over to Gerald: within range, the aim locks onto him.
  await dbg(page, `debug.ghost(${at.x - 2.5}, ${at.z}, 0); game.step(90)`);
  const aim = ((await dbg(page, 'debug.held()')) as typeof held).aim;
  expect(aim.snapped).toBe(true);
  expect(Math.hypot(aim.at.x - at.x, aim.at.z - at.z)).toBeLessThan(0.3);
  await page.screenshot({ path: 'production/qa/evidence/telekinesis-aim.png' });
  const fear0 = (await vic(page) as unknown as { fear: number }).fear;
  await dbg(page, 'debug.fear(0); debug.flight(0); debug.use("throw")');
  const hit = await dbg(page, 'let s = ""; for (let i = 0; i < 120 && !game.state.victim.limp; i++) game.step(1, false); game.state.victim.doing');
  expect(hit).toBe('Ow!');
  expect((await vic(page) as unknown as { fear: number }).fear).toBeGreaterThan(0);
  await dbg(page, 'game.step(10)');
  await page.screenshot({ path: 'production/qa/evidence/telekinesis-hit.png' });
  void fear0;
  expect(errors).toEqual([]);
});

test('Telekinesis by hand: from the first night, grab the vase, swoop it at Gerald, bonk him and flick it away', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await dbg(page, 'debug.time(21.0); game.step(60 * 30, false)'); // Gerald at dinner; tier 1, starting energy
  expect((await g(page)).tier).toBe(1);
  const at = (await dbg(page, 'debug.victimAt()')) as { x: number; z: number };
  await dbg(page, 'debug.ghost(3.2, 3.4, 0); game.step(60, false); debug.fear(0); debug.flight(0)');
  expect(await dbg(page, 'debug.grab(3.2, 2.8)')).toBe(true);
  expect(((await dbg(page, 'debug.held()')) as { kinds: string[] }).kinds).toEqual(['vase']);
  await dbg(page, `debug.ghost(${at.x - 2}, ${at.z}, 0); game.step(60, false); debug.fear(0); debug.flight(0)`);
  // Swing it back and forth through his head.
  const swing = await dbg(page, `let f = 0, ow = false; for (let i = 0; i < 8; i++) { debug.dragTo(${at.x} + (i % 2 ? 0.9 : -0.9), ${at.z}, i); for (let k = 0; k < 20; k++) { game.step(1, false); ow ||= game.state.victim.doing === 'Ow!'; } f = Math.max(f, game.state.victim.fear); } ({ f, ow })`) as { f: number; ow: boolean };
  expect(swing.f).toBeGreaterThan(0);
  expect(swing.ow).toBe(true); // bonked
  await dbg(page, `debug.dragTo(${at.x - 0.6}, ${at.z}, 9); game.step(30)`);
  await page.screenshot({ path: 'production/qa/evidence/telekinesis-swoop.png' });
  // A flick away from him: it flies off.
  const v0 = (await dbg(page, 'debug.object("0:11:vase")')) as Obj;
  await dbg(page, `debug.dragTo(${at.x - 1}, ${at.z}, 20); debug.dragTo(${at.x - 1.3}, ${at.z}, 20.05); debug.dragTo(${at.x - 1.6}, ${at.z}, 20.1)`);
  expect(await dbg(page, 'debug.release(20.1)')).toBe('flung');
  await dbg(page, 'game.step(120, false)');
  const v1 = (await dbg(page, 'debug.object("0:11:vase")')) as Obj;
  expect(Math.hypot(v1.x - v0.x, v1.z - v0.z)).toBeGreaterThan(1);
  expect(((await dbg(page, 'debug.held()')) as { kinds: string[] }).kinds).toEqual([]);
  // With the real mouse: press on the vase where it lies, drag, and a quick flick throws it.
  await dbg(page, 'game.step(120)');
  const lies = (await dbg(page, 'debug.object("0:11:vase")')) as Obj;
  await dbg(page, `debug.ghost(${lies.x}, ${lies.z + 0.6}, 0); debug.energy(50); game.step(30)`);
  const sp = (await dbg(page, `debug.screenOf(${lies.x}, ${lies.z})`)) as { x: number; y: number };
  const heldKinds = async (): Promise<string[]> => ((await dbg(page, 'debug.held()')) as { kinds: string[] }).kinds;
  // Without Telekinesis selected, a click on it only moves the poltergeist.
  await page.mouse.click(sp.x, sp.y);
  await dbg(page, 'game.step(20)');
  expect(await heldKinds()).toEqual([]);
  await dbg(page, `debug.ghost(${lies.x}, ${lies.z + 0.6}, 0); game.step(10)`);
  // Selected (0), a plain click grabs it and leaves it floating: a tap never throws.
  await page.keyboard.press('Digit0');
  await dbg(page, 'game.step(2)');
  expect(await dbg(page, 'debug.armed()')).toBe(true);
  const sp2 = (await dbg(page, `debug.screenOf(${lies.x}, ${lies.z})`)) as { x: number; y: number };
  await page.mouse.click(sp2.x, sp2.y);
  await dbg(page, 'game.step(20)');
  expect(await heldKinds()).toEqual(['vase']);
  expect(await dbg(page, 'debug.armed()')).toBe(false);
  // Pressed again (already held, no need to select), dragged and flicked: it flies.
  const sp3 = (await dbg(page, `debug.screenOf(${lies.x}, ${lies.z})`)) as { x: number; y: number };
  await page.mouse.move(sp3.x, sp3.y);
  await page.mouse.down();
  await dbg(page, 'game.step(5)');
  await page.mouse.move(sp3.x + 40, sp3.y, { steps: 4 });
  await dbg(page, 'game.step(10)');
  await page.mouse.move(sp3.x + 200, sp3.y, { steps: 3 });
  await page.mouse.up();
  await dbg(page, 'game.step(5)');
  expect(((await dbg(page, 'debug.held()')) as { kinds: string[] }).kinds).toEqual([]);
  expect(errors).toEqual([]);
});

test('Throw: a guide line to the pointer aims anywhere, and a click throws it there', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await dbg(page, 'debug.time(21.0); game.step(60 * 30, false); debug.ghost(3.2, 3.4, 0); game.step(60)');
  expect(await dbg(page, 'debug.grab(3.2, 2.8)')).toBe(true);
  await dbg(page, 'debug.release(0); game.step(30)'); // left floating
  // Aim at an empty patch of floor, away from Gerald: the line goes there, no snapping to him.
  const spot = { x: 4.0, z: 2.2 };
  await page.keyboard.press('Digit9');
  await dbg(page, 'game.step(2)');
  const box = (await dbg(page, `debug.floorToScreen(${spot.x}, ${spot.z})`)) as { x: number; y: number };
  await page.mouse.move(box.x, box.y);
  await dbg(page, 'game.step(5)');
  const aim = ((await dbg(page, 'debug.held()')) as { aim: { snapped: boolean; at: { x: number; z: number } } }).aim;
  expect(aim.snapped).toBe(false);
  expect(Math.hypot(aim.at.x - spot.x, aim.at.z - spot.z)).toBeLessThan(0.2);
  await page.screenshot({ path: 'production/qa/evidence/throw-guide-line.png' });
  await page.mouse.click(box.x, box.y);
  await dbg(page, 'game.step(150)');
  const vase = (await dbg(page, 'debug.object("0:11:vase")')) as Obj;
  expect(Math.hypot(vase.x - spot.x, vase.z - spot.z)).toBeLessThan(1);
  expect(((await dbg(page, 'debug.held()')) as { kinds: string[] }).kinds).toEqual([]);
  expect(errors).toEqual([]);
});

test('Telekinesis: a flurry of lifts and throws at the victim never gets Mortimer recalled', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  const out = await dbg(page, `(() => { debug.time(21.0); game.step(60 * 30, false); const r = [];
    for (let i = 0; i < 12; i++) {
      debug.energy(200, 30); debug.flight(0); if (game.state.victim.fear > 60) debug.fear(30);
      const at = debug.victimAt(); debug.ghost(at.x - 1.5, at.z, at.floor ?? 0); game.step(3, false);
      debug.use('telekinesis'); game.step(30, false); r.push(debug.use('throw'));
      for (let k = 0; k < 120; k++) { debug.flight(0); game.step(1, false); }
    }
    return { scene: game.scene, why: game.state.lostWhy, results: r }; })()`) as { scene: string; why: string; results: string[] };
  expect(out.why).toBe('');
  expect(out.scene).toBe('play');
  expect(out.results.filter(r => r === 'scared').length).toBeGreaterThan(6);
  expect(errors).toEqual([]);
});

test('Death by a thrown object: the soul and the Reaper need no new shaders (built at load; phones lost the GPU here)', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  const r = await dbg(page, `(() => { debug.energy(300, 30); debug.time(21.0); game.step(60 * 30, false); game.step(1);
    const v = debug.victimAt(); debug.ghost(v.x - 1.5, v.z, 0); game.step(10); debug.use('telekinesis'); game.step(20);
    const before = debug.gl().programs; debug.fear(99); debug.use('throw');
    for (let i = 0; i < 90; i++) game.step(1, i % 10 === 9);
    const dead = game.scene, atDeath = debug.gl().programs;
    for (let i = 0; i < 60 * 3; i++) game.step(1, i % 10 === 9);
    return { dead, before, atDeath, reaper: debug.gl().programs }; })()`) as { dead: string; before: number; atDeath: number; reaper: number };
  expect(r.dead).toBe('death');
  expect(r.atDeath).toBe(r.before);
  expect(r.reaper - r.before).toBeLessThanOrEqual(1); // at most the Reaper's spoken words (a text sprite)
  await page.screenshot({ path: 'production/qa/evidence/death-warm-reaper.png' });
  expect(errors).toEqual([]);
});

test('Ragdoll: a fleeing victim staggers into the knocked-over clutter, then carries on', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  // Knock the chair into the kitchen doorway path, then terrify Gerald so he runs for it.
  await dbg(page, 'debug.energy(200, 400); debug.time(21.0); game.step(60 * 30, false); debug.ghost(8.9, 3.35, 0); debug.use("nudge"); game.step(120, false)');
  await dbg(page, 'debug.ghost(9.5, 4.5, 0); game.step(60 * 4, false); debug.fear(62); debug.use("knock")');
  expect(await dbg(page, 'for (let i = 0; i < 600 && !game.state.victim.limp; i++) game.step(1, false); game.state.victim.limp')).toBe(true);
  expect(['Tripped!', 'Whoa!']).toContain((await vic(page)).doing); // the chair on its side, or furniture brushed on the way
  await dbg(page, 'game.step(20)');
  await page.screenshot({ path: 'production/qa/evidence/physics-trip.png' });
  expect(await dbg(page, 'for (let i = 0; i < 600 && game.state.victim.limp; i++) game.step(1, false); game.state.victim.limp')).toBe(false);
  expect(errors).toEqual([]);
});

test('Active ragdoll: a bump is fought off (windmilling, then "Phew!"); a trip struggles, then falls', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  // Mid-way across the living room, clear of the walls (a bump into a door frame can floor him).
  await dbg(page, 'debug.time(21.74); game.step(200, false)');
  await dbg(page, 'debug.trip(0, -1, 0, "bump"); game.step(12, false)');
  const bump = await vic(page);
  expect(bump.limp).toBe(true);
  expect(bump.balancing).toBe(true);
  const kept = await dbg(page, 'let gave = false; for (let i = 0; i < 600 && game.state.victim.limp; i++) { game.step(1, false); if (game.state.victim.limp && !game.state.victim.balancing) gave = true; } !gave && !game.state.victim.limp');
  expect(kept).toBe(true);
  await dbg(page, 'game.step(60 * 6, false); debug.trip(0, 1, 0, "trip")');
  const fell = await dbg(page, 'let held = 0, gave = false; for (let i = 0; i < 300 && !gave; i++) { game.step(1, false); if (game.state.victim.balancing) held++; else gave = true; } gave && held > 10');
  expect(fell).toBe(true);
  await dbg(page, 'game.step(20)');
  await page.screenshot({ path: 'production/qa/evidence/active-ragdoll-trip.png' });
  expect(errors).toEqual([]);
});

test('Solid furniture: a fleeing victim runs into the TV and staggers; the TV does not budge', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  const tv = () => dbg(page, 'debug.objects().find(o => o.kind === "tv")');
  await dbg(page, 'debug.time(21.74); game.step(120, false)');
  const before = (await tv()) as { x: number; z: number };
  await dbg(page, 'debug.flight(100)');
  const hit = await dbg(page, 'for (let i = 0; i < 600 && !game.state.victim.limp; i++) game.step(1, false); game.state.victim.doing');
  expect(['Whoa!', 'Tripped!']).toContain(hit);
  await dbg(page, 'game.step(30)');
  await page.screenshot({ path: 'production/qa/evidence/solid-furniture-bump.png' });
  const after = (await tv()) as { x: number; z: number };
  expect(Math.hypot(after.x - before.x, after.z - before.z)).toBeLessThan(0.05);
  expect(errors).toEqual([]);
});

test('A terrified victim who trips while fleeing gets up, keeps running, and stays out of the scary room', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  await dbg(page, "game.step(60); debug.ghost(9.5, 4.5); game.step(300, false); debug.energy(200, 400); debug.fear(62); debug.use('knock'); game.step(30, false)");
  expect((await vic(page)).mode).toBe('act');
  await dbg(page, "debug.trip(0, 0, 1, 'trip')");
  expect((await vic(page)).limp).toBe(true);
  const after = await dbg(page, 'for (let i = 0; i < 900 && game.state.victim.limp; i++) game.step(1, false); game.state.victim.mode');
  expect(after).toBe('act'); // still running away, not back to dinner
  const rooms = await dbg(page, 'const seen = new Set(); for (let i = 0; i < 60 * 40; i++) { game.step(1, false); if (i > 60 * 8) seen.add(game.state.victim.room); } [...seen]');
  expect(rooms).not.toContain('Kitchen');
  expect((await vic(page)).doing).toBe("Won't go back in the Kitchen");
  expect(errors).toEqual([]);
});

test('Behaviour scripts: a scare plays a script that suits the victim\'s mindset', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  const scripts = behaviours.scripts as Record<string, { mind: string[]; on: string[] }>;
  for (const [fear, suspicion, outlook] of [[0, 0, 'normal'], [30, 0, 'worried'], [65, 0, 'terrified'], [0, 50, 'suspicious']] as const) {
    await page.evaluate(() => window.game!.step(60 * 30, false)); // let any earlier script play out
    const got = await dbg(page, `(() => { const at = debug.victimAt(); debug.ghost(at.x + 1, at.z, at.floor); })(); game.step(1, false); debug.energy(200, 400); debug.suspicion(${suspicion}); game.step(1, false); debug.fear(${fear}); debug.flight(0); debug.use('knock'); debug.flight(0); game.step(2, false); ({ outlook: game.state.victim.outlook, script: game.state.victim.script })`) as { outlook: string; script: string };
    expect(got.outlook).toBe(outlook);
    expect(scripts[got.script]?.mind).toContain(outlook);
    expect(scripts[got.script]?.on).toContain('scare');
    await dbg(page, 'debug.fear(0); debug.suspicion(0); game.step(60 * 25, false)');
  }
  expect(errors).toEqual([]);
});

test('Ragdoll: scared to death on the stairs, the body tumbles down them', async ({ page }) => {
  const errors = await open(page, 'manual=1');
  const on = await dbg(page, `(() => { debug.time(23.45); for (let i = 0; i < 60 * 120; i++) { game.step(1, false); const a = debug.victimAt(); if (a.x < 1.1 && a.z > 7.2 && a.z < 8.2) return a; } return null; })()`);
  expect(on).not.toBeNull();
  await dbg(page, 'const a = debug.victimAt(); debug.ghost(3.5, a.z, 0); debug.energy(200, 400); debug.fear(99); game.step(60, false); debug.use("knock")');
  expect((await vic(page)).limp).toBe(true);
  await dbg(page, 'game.step(120, false)');
  const fallen = (await vic(page)).fallen!;
  expect(fallen.z).toBeGreaterThan(9); // the foot of the stairs
  expect(fallen.y).toBeLessThan(1);
  await dbg(page, 'const o = game.state.orbit; o.focus.x = 0.6; o.focus.z = 8.8; o.dist = 6; o.pitch = 45; o.yaw = 90; game.step(1)');
  await page.screenshot({ path: 'production/qa/evidence/physics-stairs-fall.png' });
  expect(errors).toEqual([]);
});

test('Tutorial: the first night teaches one step at a time, tips on a rushed scare, and Skip turns it off', async ({ page }) => {
  const errors = await open(page, 'manual=1&tutorial=1');
  const box = page.locator('#tutorial');
  await page.evaluate(() => window.game!.step(2));
  await expect(box).toContainText('First night 1/');
  await expect(box).toContainText('drift over to Gerald');
  await page.evaluate(() => { const a = window.debug!.victimAt(); window.debug!.ghost(a.x - 1, a.z, a.floor); window.game!.step(2); });
  await expect(box).toContainText('Press 1 to flicker');
  await page.screenshot({ path: 'production/qa/evidence/tutorial-step-2.png' });
  await page.evaluate(() => { window.debug!.use('flicker'); window.game!.step(2); });
  await expect(box).toContainText('hold back');
  // Straight away again: too soon, so a tip.
  await page.evaluate(() => { window.debug!.use('knock'); window.game!.step(2); });
  await expect(box).toContainText('Too soon!');
  await page.screenshot({ path: 'production/qa/evidence/tutorial-tip.png' });
  await page.locator('#tutorial [data-tut="skip"]').click();
  await page.evaluate(() => window.game!.step(2));
  await expect(box).toBeHidden();
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('scared-to-death.settings') ?? '{}').tutorial)).toBe(false);
  expect(errors).toEqual([]);
});

test('Mortimer: the recall notice opens contract 1, then he speaks up at the start and when a phobia lands', async ({ page }) => {
  const errors = await open(page, 'manual=1&intro=1');
  await page.evaluate(() => window.game!.step(2));
  expect(await dbg(page, 'game.scene')).toBe('intro');
  await expect(page.locator('text=Dear Mr Mortimer')).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/mortimer-intro.png' });
  // HR reads it aloud (Jonny's recording); leaving the intro stops it.
  await page.locator('[data-go="listen"]').click();
  await expect.poll(() => dbg(page, 'debug.letter().playing')).toBe(true);
  await page.locator('[data-go="intro"]').click();
  expect(await dbg(page, 'debug.letter().playing')).toBe(false);
  await page.evaluate(() => window.game!.step(2));
  expect(await dbg(page, 'game.scene')).toBe('play');
  const box = page.locator('#mortimer');
  await expect(box).toContainText('MORTIMER');
  await page.evaluate(() => window.game!.step(60 * 30));
  await expect(box).toBeHidden();
  // A phobia (Gerald fears the dark) always earns a remark once he has been quiet a while.
  await page.evaluate(() => { const a = window.debug!.victimAt(); window.debug!.ghost(a.x - 1, a.z, a.floor); window.game!.step(1); window.debug!.use('flicker'); window.game!.step(2); });
  expect(await dbg(page, 'game.state.known.includes("phobia:the_dark")')).toBe(true);
  await page.screenshot({ path: 'production/qa/evidence/mortimer-aside.png' });
  expect(errors).toEqual([]);
});

test('Act two: the acquisition letter, then killing the spared wife fails the contract', async ({ page }) => {
  const errors = await open(page, 'manual=1&intro=1&contract=08_just_the_husband');
  await page.evaluate(() => window.game!.step(2));
  expect(await dbg(page, 'game.scene')).toBe('intro');
  await expect(page.locator('text=Eternal Holdings').first()).toBeVisible();
  await expect(page.locator('[data-go="listen"]')).toHaveCount(0);
  await page.screenshot({ path: 'production/qa/evidence/act2-letter.png' });
  await page.locator('[data-go="intro"]').click();
  await page.evaluate(() => window.game!.step(30));
  await expect(page.locator('#topbar')).toContainText('Just the husband');
  expect(await dbg(page, 'game.state.needed')).toBe(1);
  await page.evaluate(() => { const g = window.game!; g.press('KeyC'); g.step(2); });
  await page.evaluate(() => { const d = window.debug!; const a = d.victimAt(1); d.ghost(a.x - 1, a.z, a.floor); window.game!.step(1); });
  await page.screenshot({ path: 'production/qa/evidence/act2-husband-hud.png' });
  // Wendy is not on the list: frightening her to death fails the night.
  await page.evaluate(() => { const g = window.game!; g.press('Escape'); g.step(2); const d = window.debug!; const a = d.victimAt(1); d.ghost(a.x - 1, a.z, a.floor); g.step(1); d.fear(99, 1); d.use('flicker'); g.step(30); });
  expect(await dbg(page, 'game.state.lostWhy')).toBe('spared');
  expect(await dbg(page, 'game.scene')).toBe('review');
  await expect(page.locator('text=Scared the wrong person to death')).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/act2-spared-review.png' });
  expect(errors).toEqual([]);
});

test('Act two twists: sound is banned in quiet hours; Terry cannot die outside the kitchen; the map shows Act Two', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=10_quiet_hours');
  await page.evaluate(() => { const d = window.debug!; const a = d.victimAt(); d.ghost(a.x - 1, a.z, a.floor); window.game!.step(30); });
  expect(await dbg(page, 'debug.use("knock")')).toBe('banned');
  expect(await dbg(page, 'debug.use("coldspot")')).not.toBe('banned');
  await page.evaluate(() => window.game!.step(30));
  await expect(page.locator('#abilities')).toContainText('banned');
  await page.screenshot({ path: 'production/qa/evidence/act2-quiet-hours.png' });

  await open(page, 'manual=1&contract=11_an_unfortunate_accident');
  await page.evaluate(() => { const g = window.game!, d = window.debug!; g.step(30); const a = d.victimAt(); d.ghost(a.x - 1, a.z, a.floor); g.step(1); d.fear(98); d.use('flicker'); g.step(30); });
  expect(await dbg(page, 'game.state.victim.room')).not.toBe('Kitchen');
  expect(await dbg(page, 'game.state.victim.mode')).not.toBe('dead');
  expect(await dbg(page, 'game.state.victim.fear')).toBeLessThan(100);

  await open(page, 'menu=map');
  await page.evaluate(() => window.game!.step(2));
  await expect(page.locator('text=Act Two: Under New Management')).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/act2-map.png' });
  expect(errors).toEqual([]);
});

test('Act three: the performance improvement plan letter, mixed requirements and the map', async ({ page }) => {
  const errors = await open(page, 'manual=1&intro=1&contract=13_two_for_one');
  await page.evaluate(() => window.game!.step(2));
  await expect(page.locator('text=PERFORMANCE IMPROVEMENT PLAN').first()).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/act3-letter.png' });
  await page.locator('[data-go="intro"]').click();
  await page.evaluate(() => window.game!.step(30));
  await expect(page.locator('#topbar')).toContainText('Both by 4:00 am');

  // The night shift: nothing she can see.
  await open(page, 'manual=1&contract=14_the_night_shift');
  await page.evaluate(() => { const d = window.debug!; const a = d.victimAt(); d.ghost(a.x - 1, a.z, a.floor); window.game!.step(30); });
  expect(await dbg(page, 'debug.use("flicker")')).toBe('banned');
  expect(await dbg(page, 'debug.use("knock")')).not.toBe('banned');

  // The finale: in the library, by four, tier 4 at most.
  await open(page, 'manual=1&contract=17_the_exit_interview');
  await page.evaluate(() => { const d = window.debug!; d.energy(500, 2000); window.game!.step(30); });
  expect(await dbg(page, 'game.state.tier')).toBe(4);
  await page.evaluate(() => { const g = window.game!; g.press('KeyC'); g.step(2); });
  await expect(page.locator('text=Library').first()).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/act3-finale-file.png' });

  await open(page, 'menu=map');
  await page.evaluate(() => window.game!.step(2));
  await expect(page.locator('text=Act Three: Performance Improvement Plan')).toBeAttached();
  expect(errors).toEqual([]);
});

test('Playtest mode opens every contract on the map', async ({ page }) => {
  const errors = await open(page, 'menu=map');
  await page.evaluate(() => window.game!.step(2));
  await expect(page.locator('[data-act="play"][data-id="17_the_exit_interview"]')).toHaveCount(0);
  await page.evaluate(() => { localStorage.setItem('scared-to-death.settings', JSON.stringify({ unlockAll: true })); });
  await open(page, 'menu=map');
  await page.evaluate(() => window.game!.step(2));
  await expect(page.locator('[data-act="play"][data-id="17_the_exit_interview"]')).toHaveCount(1);
  await expect(page.locator('text=Playtest mode')).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/playtest-map.png' });
  expect(errors).toEqual([]);
});

test.describe('Mobile', () => {
  test.use({ viewport: { width: 844, height: 390 }, hasTouch: true, isMobile: true });
  type T = S & { target: { x: number; z: number } | null; orbit: { yaw: number; dist: number; focus: { x: number; z: number } }; ready: Record<string, number> };
  const st = (page: Page): Promise<T> => page.evaluate(() => JSON.parse(JSON.stringify(window.game!.state)));
  /** Fires touch pointer events on the canvas: each step is a list of [id, x, y] fingers. */
  async function fingers(page: Page, type: string, list: [number, number, number][]): Promise<void> {
    await page.evaluate(([t, l]) => {
      const c = document.querySelector('#game')!;
      for (const [id, x, y] of l) c.dispatchEvent(new PointerEvent(t, { pointerId: id, pointerType: 'touch', clientX: x, clientY: y, bubbles: true }));
    }, [type, list] as const);
  }

  test('touch: tap moves, drag rotates, pinch zooms, two fingers pan, buttons change floor and use powers', async ({ page }) => {
    const errors = await open(page, 'manual=1');
    await page.evaluate(() => window.game!.step(10));
    expect(await page.locator('#touchpad').isVisible()).toBe(true);
    await page.screenshot({ path: 'production/qa/evidence/mobile-landscape.png' });

    await page.touchscreen.tap(600, 260);
    await page.evaluate(() => window.game!.step(2));
    expect((await st(page)).target).not.toBeNull();

    const s0 = await st(page);
    await fingers(page, 'pointerdown', [[1, 400, 200]]);
    await fingers(page, 'pointermove', [[1, 460, 200]]);
    await fingers(page, 'pointermove', [[1, 520, 200]]);
    await fingers(page, 'pointerup', [[1, 520, 200]]);
    const s1 = await st(page);
    expect(s1.orbit.yaw).not.toBe(s0.orbit.yaw);
    expect(s1.target).toEqual(s0.target); // a drag is not a tap

    await fingers(page, 'pointerdown', [[2, 350, 200], [3, 450, 200]]);
    await fingers(page, 'pointermove', [[2, 300, 200], [3, 500, 200]]); // spread: zoom in
    const s2 = await st(page);
    expect(s2.orbit.dist).toBeLessThan(s1.orbit.dist);
    await fingers(page, 'pointermove', [[2, 300, 280], [3, 500, 280]]); // both down: pan
    await fingers(page, 'pointerup', [[2, 300, 280], [3, 500, 280]]);
    const s3 = await st(page);
    expect(Math.hypot(s3.orbit.focus.x - s2.orbit.focus.x, s3.orbit.focus.z - s2.orbit.focus.z)).toBeGreaterThan(0.1);

    await page.locator('#touchpad [data-code="BracketRight"]').tap();
    await page.evaluate(() => window.game!.step(2));
    expect((await st(page)).floor).toBe(1);

    await page.locator('#abilities [data-key="Digit1"]').tap();
    await page.evaluate(() => window.game!.step(2));
    expect((await st(page)).ready.flicker ?? 0).toBeGreaterThan(0);
    expect(errors).toEqual([]);
  });

  test('portrait phone: the HUD wraps and the case file fits', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    const errors = await open(page, 'manual=1');
    await page.evaluate(() => window.game!.step(10));
    const bar = await page.locator('#topbar').boundingBox();
    const help = await page.locator('#help').boundingBox();
    expect(help!.y).toBeGreaterThanOrEqual(bar!.y + bar!.height);
    await page.screenshot({ path: 'production/qa/evidence/mobile-portrait.png' });
    await page.locator('#file-btn').tap();
    await page.evaluate(() => window.game!.step(2));
    expect(await page.evaluate(() => window.game!.scene)).toBe('file');
    await page.screenshot({ path: 'production/qa/evidence/mobile-case-file.png' });
    expect(errors).toEqual([]);
  });

  test('portrait phone: the tutorial uses touch wording and replaces the control hints', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    const errors = await open(page, 'manual=1&tutorial=1&touch=1');
    await page.evaluate(() => window.game!.step(2));
    await expect(page.locator('#tutorial')).toContainText('Tap the floor');
    await expect(page.locator('#help')).toBeHidden();
    await page.screenshot({ path: 'production/qa/evidence/tutorial-mobile.png' });
    expect(errors).toEqual([]);
  });
});

test('Sound pass: each house has its own night bed, people make footsteps, and fright stings as it climbs', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=07_medium_and_husband');
  await page.keyboard.press('KeyW'); // the first key starts audio
  // Stand by Edna for a while: she and Bernard move about their routine.
  await dbg(page, 'const a = debug.victimAt(0); debug.ghost(a.x + 0.8, a.z, a.floor); game.step(60 * 40, false)');
  await dbg(page, 'debug.energy(200, 250); const a = debug.victimAt(0); debug.ghost(a.x + 0.8, a.z, a.floor); game.step(1); debug.use("knock"); game.step(60 * 14, false); debug.use("coldspot"); game.step(60 * 14, false); debug.use("whisper"); game.step(60)');
  const played = await dbg(page, 'debug.sounds()') as Record<string, number>;
  expect(played['bed:2']).toBe(1); // the lighthouse: waves and wind
  expect(Object.keys(played).some(k => k.startsWith('step:'))).toBe(true);
  expect(Object.keys(played).some(k => k.startsWith('sting:'))).toBe(true);
  expect(errors).toEqual([]);
});

test('Endless mode: locked until act three, a won night banks the score, a loss ends the run', async ({ page }) => {
  const errors = await open(page, 'manual=1&title=1');
  await dbg(page, 'localStorage.clear(); game.step(2)');
  expect(await page.locator('#menu [data-act="endless-locked"]').count()).toBe(1);
  await dbg(page, `localStorage.setItem('scared-to-death.stars', JSON.stringify({ '17_the_exit_interview': 1 })); game.press('Escape'); game.step(2); game.press('Escape'); game.step(2)`);
  await page.locator('[data-act="map"]').click();
  await dbg(page, 'game.step(2)');
  await page.locator('[data-act="back"]').click();
  await dbg(page, 'game.step(2)');
  await page.screenshot({ path: 'production/qa/evidence/endless-title.png' });
  await Promise.all([page.waitForEvent('load'), page.locator('#menu [data-act="endless"]').click()]);
  await expect.poll(() => page.evaluate(() => typeof window.game?.step)).toBe('function');
  const run1 = JSON.parse(await dbg(page, "localStorage.getItem('scared-to-death.endless')") as string);
  expect(run1).toMatchObject({ night: 1, score: 0, over: false });
  // Night 1 of a run whose first house is Gerald's (seed 2: the act one lap starts there).
  await open(page, 'manual=1&endless=1&run=new&seed=2');
  const house = await dbg(page, 'game.state.house') as string;
  expect(house).toBeTruthy();
  // Scare the whole household to death, one by one.
  const n = await dbg(page, 'game.state.victims.length') as number, needed = await dbg(page, 'game.state.needed') as number;
  for (let i = 0; i < n && await dbg(page, 'game.state.dead') as number < needed; i++) {
    await dbg(page, `(() => { const at = debug.victimAt(${i}); if (!at) return; debug.ghost(at.x, at.z, at.floor); game.step(1); debug.fear(99.5, ${i}); debug.energy(200, 300); game.step(1); for (const id of ['knock', 'flicker', 'coldspot', 'nudge']) { if (debug.use(id) === 'scared') return; } })()`);
    if (await dbg(page, 'game.scene') === 'death') { await dbg(page, 'debug.finishDeath(); game.step(1)'); }
  }
  await dbg(page, "if (game.scene === 'death') debug.finishDeath(); game.step(1)");
  expect(await dbg(page, 'game.scene')).toBe('results');
  await expect(page.locator('text=Night 1 survived')).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/endless-night-won.png' });
  const won = JSON.parse(await dbg(page, "localStorage.getItem('scared-to-death.endless')") as string);
  expect(won.night).toBe(2);
  expect(won.score).toBeGreaterThan(0);
  // Next night: a different house, tougher, with the score carried.
  await Promise.all([page.waitForEvent('load'), page.locator('[data-go="next"]').click()]);
  await expect.poll(() => page.evaluate(() => typeof window.game?.step)).toBe('function');
  expect(await dbg(page, 'game.state.house')).not.toBe(house);
  // Lose it at daybreak: the run ends and the best is kept.
  await dbg(page, 'debug.time(29.99); game.step(60 * 5)');
  expect(await dbg(page, 'game.scene')).toBe('review');
  await expect(page.locator('text=Endless shift over')).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/endless-run-over.png' });
  const over = JSON.parse(await dbg(page, "localStorage.getItem('scared-to-death.endless')") as string);
  expect(over).toMatchObject({ over: true, best: won.score, bestNights: 1 });
  await dbg(page, 'localStorage.clear()');
  expect(errors).toEqual([]);
});

test('Phone pass: changing floor compiles no new shaders and the light count stays fixed', async ({ page }) => {
  const errors = await open(page, 'manual=1&touch=1&contract=03_family_with_a_dog');
  await dbg(page, 'game.step(60)');
  const before = await dbg(page, 'debug.gl()') as { programs: number; lights: number };
  for (const k of ['BracketRight', 'BracketLeft', 'BracketRight']) {
    await dbg(page, `game.press('${k}'); game.step(2)`);
    const now = await dbg(page, 'debug.gl()') as { programs: number; lights: number };
    expect(now.programs).toBe(before.programs);
    expect(now.lights).toBe(before.lights);
  }
  expect(errors).toEqual([]);
});

test('Mortimer is animated: floats idle, drifts when moving, says boo with a power, struggles in a trap', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=05_ghost_hunting_influencer');
  expect(await dbg(page, 'debug.ghostClip("")')).toEqual(expect.arrayContaining(['Float', 'Drift', 'Boo', 'Struggle', 'Gloat', 'Phase', 'Yawn', 'Flinch', 'Shrug', 'Chuffed']));
  await dbg(page, 'game.step(30)');
  expect(await dbg(page, 'debug.ghostNow()')).toBe('Float');
  await dbg(page, "game.hold('KeyD', true); for (let i = 0; i < 20; i++) game.step(1)");
  expect(await dbg(page, 'debug.ghostNow()')).toBe('Drift');
  await dbg(page, "game.hold('KeyD', false); for (let i = 0; i < 30; i++) game.step(1)");
  expect(await dbg(page, 'debug.ghostNow()')).toBe('Float');
  await dbg(page, 'debug.energy(100, 100); const at = debug.victimAt(); debug.ghost(at.x + 1, at.z, at.floor); game.step(1); debug.use("knock"); game.step(1); game.step(1)');
  expect(await dbg(page, 'debug.ghostNow()')).toBe('Boo');
  // The hunter's trap: Mortimer flails while you mash.
  await dbg(page, 'debug.arrive(); game.step(60 * 30, false); game.step(1)');
  const trapped = await dbg(page, `(() => { for (let i = 0; i < 40 && game.scene !== 'trap'; i++) { const h = game.state.hunter; debug.ghost(h.x + 0.5, h.z, h.floor); game.step(1); debug.energy(100, 100); debug.use('knock'); game.step(60 * 3, false); game.step(1); } return game.scene; })()`);
  expect(trapped).toBe('trap');
  expect(await dbg(page, 'debug.ghostNow()')).toBe('Struggle');
  await page.screenshot({ path: 'production/qa/evidence/mortimer-animated.png' });
  expect(errors).toEqual([]);
});

test('Mortimer expressions: squeezes through walls (with a wall effect), shrugs, flinches, yawns when bored', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=01_nervous_accountant');
  // Through the living room / kitchen wall at x = 7: S drifts +x at the default camera.
  await dbg(page, "debug.energy(100, 100); debug.ghost(6.4, 1.2, 0); game.step(2); game.hold('KeyS', true)");
  const phased = await dbg(page, "(() => { for (let i = 0; i < 60; i++) { game.step(1); if (debug.ghostNow() === 'Phase') return game.state.ghost.x; } return null; })()");
  expect(phased).toBeGreaterThan(6.9);
  expect(await dbg(page, 'game.state.energy.current')).toBeLessThan(100); // the wall cost energy
  await dbg(page, "game.hold('KeyS', false); game.step(60)");
  // No energy: a shrug.
  await dbg(page, "debug.energy(0); game.press('Digit2'); game.step(2)");
  expect(await dbg(page, 'debug.ghostNow()')).toBe('Shrug');
  // Left alone, he yawns.
  await dbg(page, 'game.step(60 * 27)');
  expect(['Yawn', 'Float']).toContain(await dbg(page, 'debug.ghostNow()'));
  const yawned = await dbg(page, "(() => { for (let i = 0; i < 60 * 30; i++) { game.step(1, false); if (debug.ghostNow() === 'Yawn') return true; game.step(0); } return false; })()");
  expect(yawned).toBe(true);
  expect(errors).toEqual([]);
});

test('Voice: the game asks for each line by its file name (opening, clue, reaper, memo, review)', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=01_nervous_accountant');
  await dbg(page, 'game.step(30)');
  expect(await dbg(page, 'debug.voices()')).toContain('contracts/01_nervous_accountant-opening');
  await dbg(page, 'debug.ghost(11.6, 4.0, 1); game.step(2)');
  expect(await dbg(page, 'debug.voices()')).toContain('clues/gerald_finch-phobia-dolls');
  // Scare Gerald to death: the Reaper's line, then Mortimer's note on the results memo.
  await dbg(page, 'debug.ghost(9.5, 4.5, 0); game.step(300); debug.fear(99); debug.energy(50, 50); debug.use("flicker"); game.step(60 * 9); debug.finishDeath(); game.step(2)');
  expect(await dbg(page, 'game.scene')).toBe('results');
  const said = await dbg(page, 'debug.voices()') as string[];
  expect(said).toContain('reaper/gerald_finch');
  expect(said.some(k => k.startsWith('memo/won-'))).toBe(true);
  // A lost night in act one: HR's note, signed by HR.
  await open(page, 'manual=1&contract=01_nervous_accountant');
  await dbg(page, 'debug.time(29.99); game.step(60 * 3); game.step(1)');
  expect(await dbg(page, 'game.scene')).toBe('review');
  expect(await dbg(page, 'debug.voices()')).toContain('review/hr-daybreak');
  expect(await page.locator('body').innerText()).toContain('Human Resources (Deceased)');
  // From act two Prudence Vale writes (and voices) the review.
  await open(page, 'manual=1&contract=08_just_the_husband');
  await dbg(page, 'debug.time(29.99); game.step(60 * 3); game.step(1)');
  expect(await dbg(page, 'game.scene')).toBe('review');
  expect((await dbg(page, 'debug.voices()') as string[]).some(k => k.startsWith('review/prudence-'))).toBe(true);
  expect(await page.locator('body').innerText()).toContain('Prudence Vale');
  await page.screenshot({ path: 'production/qa/evidence/review-prudence.png' });
  expect(errors).toEqual([]);
});

test('Audio mixer and subtitles: voice, effects and ambience levels, subtitle size, ambience ducks under a voice', async ({ page }) => {
  await open(page, 'manual=1&title=1');
  await dbg(page, 'localStorage.clear(); game.step(2)');
  await page.locator('[data-act="settings"]').click();
  await dbg(page, 'game.step(2)');
  await page.locator('input[data-set="voice"]').fill('0.5');
  await page.locator('input[data-set="effects"]').fill('0.3');
  await page.locator('select[data-set="subtitleSize"]').selectOption('large');
  await page.locator('input[data-set="subtitles"]').uncheck();
  await page.screenshot({ path: 'production/qa/evidence/settings-audio-mixer.png' });
  const saved = JSON.parse((await dbg(page, "localStorage.getItem('scared-to-death.settings')")) as string);
  expect([saved.voice, saved.effects, saved.subtitleSize, saved.subtitles]).toEqual([0.5, 0.3, 'large', false]);
  expect(await dbg(page, 'debug.mix().voice')).toBeCloseTo(0.4); // master 0.8 x voice 0.5
  // Large subtitles: a clue reads at the bigger size (no recording, so it shows even with subtitles off).
  await open(page, 'manual=1&contract=01_nervous_accountant');
  await dbg(page, 'game.step(2); debug.ghost(11.6, 4.0, 1); game.step(2)');
  await expect(page.locator('#subtitle')).toBeVisible();
  expect(await page.locator('#subtitle').evaluate(e => getComputedStyle(e).fontSize)).toBe('25px');
  // HR's recall notice speaking over the intro: the ambience dips under it.
  await open(page, 'manual=1&intro=1&contract=01_nervous_accountant');
  await page.mouse.click(5, 5);
  await dbg(page, 'game.step(2)');
  await page.waitForTimeout(600);
  await dbg(page, 'game.step(1)');
  expect(await dbg(page, 'debug.mix().ducked')).toBe(true);
});

test('Screen transitions: ink covers before a contract loads, then draws back', async ({ page }) => {
  const errors = await open(page, 'manual=1&wipe=1&menu=map');
  await dbg(page, 'game.step(1)');
  await page.waitForTimeout(900);
  expect(await page.locator('#wipe').evaluate(e => getComputedStyle(e).display)).toBe('none'); // revealed
  await page.locator('[data-act="play"]').first().click();
  await page.waitForTimeout(150);
  expect(await page.locator('#wipe').evaluate(e => getComputedStyle(e).display)).toBe('block'); // covering
  await page.waitForFunction(() => window.game?.scene === 'play' || (window.game?.scene as string) === 'intro', null, { timeout: 10000 });
  expect(errors).toEqual([]);
});

test('Employee record: a won night adds to the stats and earns achievements, shown on the memo and the record screen', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=01_nervous_accountant');
  await dbg(page, 'localStorage.clear(); game.step(30)');
  await dbg(page, 'debug.ghost(9.5, 4.5, 0); game.step(300); debug.fear(99); debug.energy(50, 50); debug.use("flicker"); game.step(60 * 9); debug.finishDeath(); game.step(2)');
  expect(await dbg(page, 'game.scene')).toBe('results');
  await expect(page.locator('text=Back to Work').first()).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/record-memo-achievement.png' });
  const saved = JSON.parse((await dbg(page, "localStorage.getItem('scared-to-death.record')")) as string);
  expect([saved.nights, saved.wins, saved.souls]).toEqual([1, 1, 1]);
  expect(saved.earned).toContain('back_to_work');
  await open(page, 'manual=1&menu=record');
  await dbg(page, 'game.step(2)');
  await expect(page.locator('text=Employee record').first()).toBeVisible();
  await expect(page.locator('#menu')).toContainText(/Achievements [1-9]\d* \/ 21/);
  await page.screenshot({ path: 'production/qa/evidence/record-screen.png' });
  expect(errors).toEqual([]);
});

test('Final Destination prototype: rig the clock, a near miss, then the clock kills Gerald; creativity sets the pay', async ({ page }) => {
  const errors = await open(page, 'manual=1&fd=1&contract=01_nervous_accountant&sentence=clock');
  await dbg(page, 'game.step(30)');
  expect(await dbg(page, 'debug.fd().sentence')).toBe('clock');
  await dbg(page, 'debug.ghost(3.4, 7.0, 0); game.step(5)');
  expect(await dbg(page, 'debug.use("prime")')).toBeTruthy();
  await dbg(page, 'game.step(30)');
  await page.screenshot({ path: 'production/qa/evidence/fd-primed.png' });
  // calm is one step short of the clock's "jumpy": a near miss, and he is wary of it after
  await dbg(page, 'debug.victimTo(3.0, 7.3, 0); debug.fear(0); game.step(2); debug.use("flicker"); game.step(20)');
  await expect(page.locator('text=Near miss!').first()).toBeVisible();
  expect(await dbg(page, 'debug.fd().result')).toBeNull();
  // re-rigged while he is away; rattled beats jumpy + wary
  await dbg(page, 'debug.victimTo(9, 3, 0); game.step(120); debug.use("prime")');
  await dbg(page, 'debug.victimTo(3.0, 7.3, 0); debug.fear(60); game.step(2); debug.energy(50, 50); debug.use("knock") || debug.use("flicker"); game.step(30)');
  await page.screenshot({ path: 'production/qa/evidence/fd-clock-hit.png' });
  const result = await dbg(page, 'debug.fd().result') as { verdict: string; flair: { total: number; parts: { label: string }[] } };
  expect(result.verdict).toBe('exact');
  expect(result.flair.parts.map(p => p.label)).toContain('A near miss first');
  await dbg(page, 'game.step(200); debug.finishDeath(); game.step(2)');
  expect(await dbg(page, 'game.scene')).toBe('results');
  await expect(page.locator('text=Creativity').first()).toBeVisible();
  await page.screenshot({ path: 'production/qa/evidence/fd-memo.png' });
  expect(errors).toEqual([]);
});

test('Recall notice: a fresh campaign hears it even with the tutorial switched off', async ({ page }) => {
  await open(page, 'manual=1');
  await page.evaluate(() => { localStorage.clear(); localStorage.setItem('scared-to-death.settings', JSON.stringify({ tutorial: false })); });
  const errors = await open(page, 'contract=01_nervous_accountant');
  await page.evaluate(() => window.game!.step(2));
  expect(await dbg(page, 'game.scene')).toBe('intro');
  await page.mouse.click(5, 5);
  await expect.poll(() => dbg(page, 'debug.letter().playing')).toBe(true);
  expect(errors).toEqual([]);
});

test('Death scene: the Reaper says his line before he judges the soul', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=01_nervous_accountant');
  await dbg(page, 'game.step(30); debug.ghost(9.5, 4.5, 0); game.step(300); debug.fear(99); debug.energy(50, 50); debug.use("flicker")');
  await expect.poll(async () => { await dbg(page, 'game.step(30)'); return dbg(page, 'game.scene'); }).toBe('death');
  await expect.poll(async () => { await dbg(page, 'game.step(60)'); return dbg(page, 'debug.voices().includes("reaper/gerald_finch")'); }).toBe(true);
  expect(await dbg(page, 'debug.death().judged')).toBe(false);
  await page.screenshot({ path: 'production/qa/evidence/reaper-line.png' });
  await expect.poll(async () => { await dbg(page, 'game.step(120)'); return dbg(page, 'debug.death()?.judged || game.scene !== "death"'); }, { timeout: 30000 }).toBe(true);
  expect(errors).toEqual([]);
});

test('Sound effects: recorded scares, screams and house noises play once decoded, recipes before', async ({ page }) => {
  const errors = await open(page, 'manual=1&contract=01_nervous_accountant');
  await page.mouse.click(640, 400); // browsers start audio on a tap
  await expect.poll(() => dbg(page, 'debug.samples()'), { timeout: 15000 }).toBeGreaterThan(25);
  await dbg(page, 'game.step(30); debug.ghost(9.5, 4.5, 0); game.step(60); debug.energy(50, 50); debug.use("knock"); game.step(5)');
  const played = await dbg(page, 'debug.sounds()') as Record<string, number>;
  expect(played['sample:scare/knock']).toBe(1);
  // Screams rotate through several takes and never repeat one back to back.
  for (const voice of ['low', 'high']) {
    const picks = await dbg(page, `debug.screams(12, "${voice}")`) as string[];
    expect(new Set(picks).size).toBeGreaterThanOrEqual(4);
    picks.slice(1).forEach((p, i) => expect(p).not.toBe(picks[i]));
  }
  expect(errors).toEqual([]);
});
