// PROTOTYPE - NOT FOR PRODUCTION
// Level checker: loads the game headless and reports, per set, what it observes about the layout (assets/levels.js).
// It lists observations, not verdicts: what blocks a door, what overlaps, how much floor you can walk to, which platforms need a jump
// or cannot be reached, and which enemy spawns cannot reach the middle. Usage: node tools/levels-check.cjs   (needs playwright)
const { chromium } = require('playwright'), path = require('path');
(async () => {
  const b = await chromium.launch(), p = await b.newPage(), errs = []; p.on('pageerror', (e) => errs.push(e.message));
  await p.goto('file://' + path.join(__dirname, '..', 'index.html')); await p.waitForFunction(() => window.G && rooms.length, null, { timeout: 60000 });
  const report = await p.evaluate(() => {
    const STEP = CFG.player.step, JUMP = CFG.player.jump ** 2 / (2 * gravity()) + CFG.player.step, RAD = CFG.player.radius, G = 0.5, out = [];
    const hit = (b, x0, x1, z0, z1) => b.x0 < x1 && b.x1 > x0 && b.z0 < z1 && b.z1 > z0;
    for (const r of [...rooms].sort((a, b) => a.lay.name.localeCompare(b.lay.name))) {
      const L = [], nx = Math.round(r.hx * 2 / G), nz = Math.round(r.hz * 2 / G), idx = (i, j) => j * nx + i;
      const cx = (i) => r.cx - r.hx + (i + 0.5) * G + 0.013, cz = (j) => r.cz - r.hz + (j + 0.5) * G + 0.013; // nudged off exact piece edges
      const inRoom = (b) => b.x1 > r.cx - r.hx - 0.5 && b.x0 < r.cx + r.hx + 0.5 && b.z1 > r.cz - r.hz - 0.5 && b.z0 < r.cz + r.hz + 0.5;
      const W = walls.filter(inRoom), solid = new Uint8Array(nx * nz), h = new Float32Array(nx * nz);
      for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const x = cx(i), z = cz(j); solid[idx(i, j)] = W.some((b) => hit(b, x - RAD, x + RAD, z - RAD, z + RAD)) ? 1 : 0; h[idx(i, j)] = floorIn(r, x, z); }
      // walkable from the doors: a step up of at most STEP walks; up to JUMP needs a jump
      const walk = new Uint8Array(nx * nz), any = new Uint8Array(nx * nz), cell = (x, z) => idx(Math.max(0, Math.min(nx - 1, Math.floor((x - r.cx + r.hx) / G))), Math.max(0, Math.min(nz - 1, Math.floor((z - r.cz + r.hz) / G))));
      const doorCells = r.doors.map((d) => { const x = (d.box.x0 + d.box.x1) / 2, z = (d.box.z0 + d.box.z1) / 2, ix = (x - r.cx) / r.hx, iz = (z - r.cz) / r.hz; return cell(x - Math.sign(Math.abs(ix) > 0.9 ? ix : 0) * 2, z - Math.sign(Math.abs(iz) > 0.9 ? iz : 0) * 2); });
      const flood = (seen, lim) => { const q = doorCells.filter((c) => !solid[c]); q.forEach((c) => (seen[c] = 1));
        for (let k = 0; k < q.length; k++) { const c = q[k], i = c % nx, j = (c / nx) | 0;
          for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const a = i + di, bb = j + dj; if (a < 0 || bb < 0 || a >= nx || bb >= nz) continue; const n = idx(a, bb); if (seen[n] || solid[n] || h[n] - h[c] > lim) continue; seen[n] = 1; q.push(n); } } };
      flood(walk, STEP); flood(any, JUMP);
      let open = 0, wk = 0; for (let c = 0; c < nx * nz; c++) if (!solid[c]) { open++; if (walk[c]) wk++; }
      L.push(`floor reachable on foot ${Math.round(wk / open * 100)}% of ${Math.round(open * G * G)} m2`);
      // doors: anything solid or raised in the 3 m inside each door
      r.doors.forEach((d, k) => { const x = (d.box.x0 + d.box.x1) / 2, z = (d.box.z0 + d.box.z1) / 2, sx = Math.abs(x - r.cx) > r.hx - 1 ? Math.sign(r.cx - x) : 0, sz = Math.abs(z - r.cz) > r.hz - 1 ? Math.sign(r.cz - z) : 0;
        const lx0 = sx ? Math.min(x, x + sx * 3) : x - 2, lx1 = sx ? Math.max(x, x + sx * 3) : x + 2, lz0 = sz ? Math.min(z, z + sz * 3) : z - 2, lz1 = sz ? Math.max(z, z + sz * 3) : z + 2;
        const blk = W.filter((b) => hit(b, lx0, lx1, lz0, lz1) && !(b === d.box)).length + r.plats.filter((b) => hit(b, lx0, lx1, lz0, lz1)).length; if (blk) L.push(`door ${k} (${sx ? (sx > 0 ? 'west' : 'east') : sz > 0 ? 'north' : 'south'} wall): ${blk} piece(s) in its 3 m doorway`); });
      // platforms: how each can be reached
      const tops = {}; r.plats.forEach((pl) => { if (pl.h <= STEP) return; const c = cell((pl.x0 + pl.x1) / 2, (pl.z0 + pl.z1) / 2); const how = walk[c] ? null : any[c] ? 'only by jumping' : 'not from the floor';
        if (how) { const k = `${how}, ${+pl.h.toFixed(2)} m high`; (tops[k] = tops[k] || []).push(`${(pl.x0 - r.cx).toFixed(0)},${(pl.z0 - r.cz).toFixed(0)}`); } });
      for (const k in tops) L.push(`${tops[k].length} raised top(s) reachable ${k}: at ${tops[k].slice(0, 6).join('  ')}${tops[k].length > 6 ? ' ...' : ''}`);
      // overlapping pieces: platforms poking into walls, walls stacked on walls (the room's own walls left out)
      const inner = W.filter((b) => b.x0 > r.cx - r.hx + 0.6 && b.x1 < r.cx + r.hx - 0.6 && b.z0 > r.cz - r.hz + 0.6 && b.z1 < r.cz + r.hz - 0.6);
      const pw = r.plats.filter((pl) => inner.some((b) => hit(b, pl.x0 + 0.05, pl.x1 - 0.05, pl.z0 + 0.05, pl.z1 - 0.05))).length; if (pw) L.push(`${pw} platform(s) overlap a wall or pillar`);
      // spawns: hatches and trapdoors that cannot walk to the stage
      if (!r.traps && window.buildTraps) buildTraps(r);
      const centre = cell(r.cx, r.cz), reach = new Uint8Array(nx * nz); { const q = [centre]; reach[centre] = 1; for (let k = 0; k < q.length; k++) { const c = q[k], i = c % nx, j = (c / nx) | 0;
        for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const a = i + di, bb = j + dj; if (a < 0 || bb < 0 || a >= nx || bb >= nz) continue; const n = idx(a, bb); if (reach[n] || solid[n] || Math.abs(h[n] - h[c]) > STEP) continue; reach[n] = 1; q.push(n); } } }
      const sp = [...r.hatches.map((t) => [t.x + t.nx * 1.5, t.z + t.nz * 1.5, 'hatch']), ...(r.traps || []).map((t) => [t.x, t.z, 'trapdoor'])], bad = sp.filter(([x, z]) => !reach[cell(x, z)]);
      L.push(`spawns: ${r.hatches.length} wall hatches, ${(r.traps || []).length} trapdoors` + (bad.length ? `; ${bad.length} cannot walk to the middle (${bad.map((s) => s[2]).join(', ')})` : ''));
      out.push(`${r.lay.name}  (${r.hx * 2} x ${r.hz * 2} m, ${r.lay.items.length} pieces)\n  - ` + L.join('\n  - '));
    }
    return out.join('\n\n');
  });
  console.log(report); if (errs.length) console.log('\npage errors:', [...new Set(errs)].slice(0, 5)); await b.close();
})();
