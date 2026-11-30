// PROTOTYPE - NOT FOR PRODUCTION — smoke check: node check.cjs (needs playwright)
const { chromium } = require('playwright');
const path = require('path');
(async () => {
const url = 'file://' + path.join(__dirname, 'index.html');
const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
const errs = []; p.on('pageerror', e => errs.push(e.message)); p.on('console', m => (m.type() === 'error' || m.type() === 'assert') && errs.push(m.text()));
await p.goto(url); await p.waitForFunction(() => window.G, null, { timeout: 30000 }); await p.waitForTimeout(500);
await p.screenshot({ path: (process.argv[2] || require('os').tmpdir()) + '/title.png' });
console.log('selftest', await p.evaluate(() => G.selfTest()));
await p.evaluate(() => G.go()); await p.waitForTimeout(3500);
// aim at nearest enemy and fire
for (let i = 0; i < 40; i++) {
  await p.evaluate((i) => { const e = G.enemies[0]; if (!e) return; const pp = G.player.pos, d = e.root.position;
    G.player.yaw = Math.atan2(-(d.x - pp.x), -(d.z - pp.z)); G.player.pitch = -0.08; G.setWeapon(i % 10 === 0 ? 4 : i % 10 === 5 ? 3 : 2); G.player.hp = 100; G.fire(); }, i);
  await p.waitForTimeout(120);
}
// chainsaw: step up to the nearest enemy and cut
for (let i = 0; i < 30; i++) {
  await p.evaluate(() => { const e = G.enemies[0]; if (!e) return; const d = e.root.position; G.player.pos.set(d.x, 0, d.z + 1.4);
    G.player.yaw = 0; G.player.pitch = -0.25; G.setWeapon(0); G.player.hp = 100; G.fire(); });
  await p.waitForTimeout(60);
}
await p.waitForTimeout(400);
const s = await p.evaluate(() => ({ state: G.state, enemies: G.enemies.length, chunks: G.chunks.length, hp: G.player.hp }));
console.log('after combat', s);
await p.screenshot({ path: (process.argv[2] || require('os').tmpdir()) + '/combat.png' });
console.log('errors', errs);
await b.close();
if (errs.length) process.exit(1);
})();
