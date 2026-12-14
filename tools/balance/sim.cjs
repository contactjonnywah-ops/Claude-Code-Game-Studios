// Simulated player for balance checks. Build first (npm run build:single), then:
//   node tools/balance/sim.cjs <contract id> <seconds between scares> [verbose]
// Patient play is 13 (past scareSettleSeconds), spammy is 4. It reads phobias from the victim files (as if
// found from clues), dodges the hunter trap and the priest rite, mashes out of traps, and uses telekinesis.
const { chromium } = require('playwright');
const fs = require('fs');
const root = require('path').join(__dirname, '../../data/');
const [contract, every = '13', verbose] = process.argv.slice(2);
const c = JSON.parse(fs.readFileSync(root + 'contracts/' + contract + '.json'));
const ids = c.victims ?? [c.victim];
const spare = (c.twist && c.twist.spare) || [], DR = (c.twist && c.twist.deathRoom) || '';
// With a death room, a patient player builds fright to 70 anywhere, then saves scares for that room.
const phobias = ids.map(id => JSON.parse(fs.readFileSync(root + 'victims/' + id + '.json')).phobias);
(async () => {
  const b = await chromium.launch({ executablePath: process.env.CHROME || undefined, args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage();
  p.on('pageerror', e => console.log('ERR', e.message));
  await p.goto('file://' + require('path').join(__dirname, '../../dist-single/index.html') + '?manual=1&contract=' + contract + (process.env.Q || ''));
  await p.waitForFunction(() => window.game && window.game.step, null, { timeout: 60000 });
  const E = +every; let lastLog = -999, used = {}, captures = 0, recent = [];
  for (let s = 0; s < 4000; s++) {
    const r = await p.evaluate(([s, E, recent, phobias, spare, ids, DR]) => {
      const st = game.state;
      if (st.lost || st.won || game.scene === 'death' || game.scene === 'results') return { end: true, lost: st.lost, why: st.lostWhy, won: st.won, dead: st.dead, needed: st.needed, s, vs: st.victims.map(v => `${v.name.split(' ').slice(-2).join(' ')}:${v.mode} f${v.fear.toFixed(0)} fl${v.flight.toFixed(0)}`).join(' '), E: st.energy.earned };
      if (game.scene === 'trap') return { capture: true };
      const vs = st.victims;
      // Target: the most frightened victim still in play.
      let i = -1; vs.forEach((v, k) => { if (!spare.includes(ids[k]) && v.mode !== 'dead' && v.mode !== 'gone' && (i < 0 || v.fear > vs[i].fear)) i = k; });
      let did = '';
      const trap = st.hunter.trap;
      const place = () => {
        const a = debug.victimAt(i);
        let dx = 1, dz = 0.4;
        if (trap && trap.floor === a.floor) { dx = a.x - trap.x; dz = a.z - trap.z; const d = Math.hypot(dx, dz) || 1; dx /= d; dz /= d; }
        debug.ghost(a.x + dx * 1.6, a.z + dz * 1.6, a.floor);
      };
      const pr = st.priest, rite = pr && pr.rite && pr.mode === 'working';
      if (i >= 0 && rite) {
        const a = debug.victimAt(i);
        const tier = [0, 80, 200, 400, 700].filter(x => st.energy.earned >= x).length, range = 4 + 2 * (tier - 1);
        const dp = Math.hypot(pr.x - a.x, pr.z - a.z), need = 5.6 - dp;
        if (pr.floor === a.floor && dp < 6.5 && need < range - 0.4 && dp > 0.1) {
          const ux = (a.x - pr.x) / dp, uz = (a.z - pr.z) / dp, d = Math.max(1.2, need + 0.3);
          if (s % E === 0) { debug.ghost(a.x + ux * d, a.z + uz * d, a.floor); game.step(1, false); const order = ['nightmare', 'illusion', 'apparition', 'touch', 'writing', 'whisper', 'smell', 'coldspot', 'flicker']; let did = ''; for (const id of order) { const r = debug.use(id); if (r && !/locked|banned|energy|range|cool|nothing|no |can't|cannot|blessed|tier|need/i.test(r)) { did = id; break; } } game.step(60, false); return { did, t: s, E: st.energy.current, earned: st.energy.earned, vs: 'dodging priest', sus: st.suspicion, hour: st.hour }; }
          debug.ghost(a.x + ux * d, a.z + uz * d, a.floor); game.step(60, false); return { t: s, E: st.energy.current, earned: st.energy.earned, vs: 'dodging priest', sus: st.suspicion, hour: st.hour };
        }
        if (pr.floor === a.floor && dp < 6.5) { debug.ghost(a.x < 6 ? 11.5 : 0.5, a.z < 5 ? 9.5 : 0.5, 1 - a.floor); game.step(60, false); return { hide: true, t: s, E: st.energy.current, earned: st.energy.earned, vs: '', sus: st.suspicion, hour: st.hour }; }
      }
      if (i >= 0) {
        const near = trap && Math.hypot(st.ghost.x - trap.x, st.ghost.z - trap.z) < 2.6;
        if (near) place();
        const wait = DR && vs[i].fear >= 70 && vs[i].room !== DR;
        if (!wait && (s % E === 0 || debug.held().kinds.length)) {
          place(); game.step(1, false);
          const v = vs[i], ph = phobias[i];
          const order = ['nightmare', 'haunted', 'illusion', 'apparition', 'possess', 'telekinesis_power', 'touch', 'writing', 'telekinesis', 'whisper', 'slam', 'appliance', 'smell', 'coldspot', 'nudge', 'flicker', 'knock']
            .filter(id => !recent.slice(-2).includes(id));
          if (ph.includes('the_dark') && !recent.slice(-2).includes('flicker')) order.unshift('flicker');
          const tries = debug.held().kinds.length ? ['throw'] : order;
          for (const id of tries) { if (v.asleep && !['nightmare', 'touch', 'coldspot', 'knock', 'haunted', 'slam', 'appliance', 'whisper'].includes(id)) continue; const r = debug.use(id); if (r && !/locked|banned|energy|range|cool|nothing|no |can't|cannot|blessed|tier|need/i.test(r)) { did = id; break; } }
        }
      }
      game.step(60, false);
      return { did, i, t: s, E: st.energy.current, earned: st.energy.earned, vs: vs.map(v => `${v.name.split(' ').pop()}@${v.room}[${v.doing}]:${v.mode[0]} f${v.fear.toFixed(0)} fl${v.flight.toFixed(0)}`).join(' '), sus: st.suspicion, hour: st.hour };
    }, [s, E, recent, phobias, spare, ids, DR]);
    if (r.capture) { captures++; for (let k = 0; k < 40; k++) { await p.keyboard.press('Space'); await p.evaluate(() => game.scene === 'trap' && game.step(2, false)); } continue; }
    if (r.end) { console.log(`${contract} every ${E}s: END t=${r.s}s won=${r.won} why=${r.why} dead=${r.dead}/${r.needed} earned=${r.E.toFixed(0)} captures=${captures} | ${r.vs} | ${JSON.stringify(used)}`); break; }
    if (r.did) { recent.push(r.did); used[r.did] = (used[r.did] || 0) + 1; }
    if (verbose && (r.t - lastLog >= +verbose)) { lastLog = r.t; console.log(r.t, r.hour.toFixed(2), 'E', r.E.toFixed(0), 'earned', r.earned.toFixed(0), 'sus', r.sus.toFixed(0), r.vs, r.did); }
  }
  await b.close();
})();
