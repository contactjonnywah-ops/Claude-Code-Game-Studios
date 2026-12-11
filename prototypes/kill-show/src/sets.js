/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- rooms & waves ----------
// riot shield: its own sprite on the enemy's front; blocks hitscan and melee until broken (rockets and fire get round it)
const SHIELD_ART = {};
function shieldSprite() {
  if (SHIELD_ART.s) return SHIELD_ART.s;
  seed = 4242; const c = document.createElement('canvas'); c.width = SW; c.height = SH; const g = c.getContext('2d');
  slab(g, [[-0.31, 0.6], [0.31, 0.6], [0.33, 0.66], [0.33, 1.52], [0.31, 1.58], [-0.31, 1.58], [-0.33, 1.52], [-0.33, 0.66]], 0x4a5866);
  stroke(g, [[-0.28, 0.64], [0.28, 0.64], [0.29, 1.54], [-0.29, 1.54], [-0.28, 0.64]], 0x8aa0b0, 1);
  slab(g, [[-0.22, 1.42], [0.22, 1.42], [0.22, 1.48], [-0.22, 1.48]], 0x10161c);
  for (let k = 0; k < 6; k++) slab(g, [[-0.3 + k * 0.1, 0.66], [-0.25 + k * 0.1, 0.66], [-0.2 + k * 0.1, 0.74], [-0.25 + k * 0.1, 0.74]], 0xd4a800);
  for (let k = 0; k < 5; k++) ball(g, -0.2 + srand() * 0.4, 0.8 + srand() * 0.6, 0.03, 0.025, 0x2a323c, 0.8);
  smear(g, 0.08, 1.15, 0.08, 6); finish(c);
  const d = g.getImageData(0, 0, SW, SH).data; let i0 = SW, j0 = SH, i1 = -1, j1 = -1;
  for (let q = 0; q < SW * SH; q++) if (d[q * 4 + 3]) { const i = q % SW, j = (q / SW) | 0; i0 = Math.min(i0, i); i1 = Math.max(i1, i); j0 = Math.min(j0, j); j1 = Math.max(j1, j); }
  const w = i1 - i0 + 1, h = j1 - j0 + 1, cv = document.createElement('canvas'); cv.width = w; cv.height = h; cv.getContext('2d').drawImage(c, -i0, -j0);
  const tex = new T.CanvasTexture(cv); tex.magFilter = T.LinearFilter; tex.minFilter = T.LinearMipmapLinearFilter; tex.colorSpace = T.SRGBColorSpace; // mipmaps stop distant shimmer
  return (SHIELD_ART.s = { tex, w: w * SRES, h: h * SRES, cx: SX0 + (i0 + w / 2) * SRES, cy: SY1 - (j0 + h / 2) * SRES });
}
function attachShield(e) {
  const sk = shieldSprite(), m = new T.Mesh(new T.PlaneGeometry(sk.w, sk.h), new T.MeshBasicMaterial({ map: sk.tex, alphaTest: 0.5, side: T.DoubleSide }));
  m.position.set(sk.cx, sk.cy, 0.24); m.userData.shieldOf = e; e.root.add(m); e.shield = { mesh: m, hp: e.def.shield };
}
function hitShield(e, p) {
  sparks(p, 5, 0xbfe0ff); sfx.clang();
  if ((e.shield.hp -= 1) > 0) return;
  e.root.remove(e.shield.mesh); e.shield = null; sfx.boom(); pop('SHIELD BROKEN!', '#bfe0ff');
  for (let k = 0; k < 24; k++) emit(GIBS, p.x, p.y, p.z, (Math.random() - 0.5) * 6, 2 + Math.random() * 4, (Math.random() - 0.5) * 6, 0.08, _c.set(0x4a5866), 0);
}
// bloater death: a burst of acid that hurts anything close, including you and other enemies
function acidBurst(p, sc) {
  const R = CFG.acid.radius * Math.min(sc, 1.3); sfx.burst(); // burst size stays as tuned, however big the bloater is drawn shake = Math.max(shake, 0.4);
  for (let k = 0; k < 70; k++) emit(FLAMES, p.x + (Math.random() - 0.5) * R, 0.3 + Math.random() * 1.8 * sc, p.z + (Math.random() - 0.5) * R, (Math.random() - 0.5) * 3, 1 + Math.random() * 2, (Math.random() - 0.5) * 3, 0.2 + Math.random() * 0.3, _c.setRGB(0.4, 1, 0.1), -(0.5 + Math.random() * 0.6));
  for (let k = 0; k < 10; k++) splat(p.x + (Math.random() - 0.5) * R * 1.4, 0, p.z + (Math.random() - 0.5) * R * 1.4, 0, 0, 0.6 + Math.random() * 0.8, _c.setRGB(0.3, 0.6, 0.05));
  const pd = Math.hypot(player.pos.x - p.x, player.pos.z - p.z); if (pd < R) hurt(CFG.acid.damage * (1 - pd / R), p);
  for (const o of enemies.slice()) {
    if (o.dead || Math.hypot(o.root.position.x - p.x, o.root.position.z - p.z) > R) continue;
    char(o, 30); o.dmg = (o.dmg || 0) + CFG.acid.enemyDmg; checkEnemy(o, V(0, 1, 0), 3, false);
  }
}
const WAVE_MIX = (c) => ({ grunt: 1, gunner: 0.18 + c * 0.035, crawler: c >= 1 ? Math.min(0.3, 0.12 + (c - 1) * 0.05) : 0, bloater: c >= 2 ? 0.16 : 0, riot: c >= 3 ? 0.16 : 0, bomber: c >= 1 ? Math.min(0.22, 0.1 + (c - 1) * 0.03) : 0 });
function pickEnemy() {
  const L = active && active.lay, wm = L && L.waveMix && L.waveMix[Math.max(0, Math.min(L.waveMix.length, active.wave) - 1)]; // a set may name a line-up per wave
  const w = wm ? Object.assign({}, wm) : L && L.mix ? Object.assign({}, L.mix) : WAVE_MIX(clearedN), vm = active && active.voteMix; // a set's own line-up (editor) replaces the run's mix
  if (vm) w[vm] = Math.max(w[vm] || 0, 0.5) * 4; // the audience's line-up dominates
  let x = Math.random() * Object.values(w).reduce((a, b) => a + b, 0);
  for (const k in w) if ((x -= w[k]) < 0) return k; return 'grunt';
}
// ---------- set hazards: one per set, running only while that set's fight is on; they hurt enemies too ----------
const HZ = { saw: 'BUZZSAW ALLEY', flame: 'THE BARBECUE', crusher: 'THE PRESS', sweeper: 'THE SWEEPER', shock: 'LIVE WIRE' };
// AI-drawn props (assets/props.js): prize crates, projectiles and hazard surfaces, loaded as textures
const PROPT = { prize: {}, prj: {}, hz: {}, pw: {}, bonus: {}, wp: {} };
{ const TL = new T.TextureLoader(), A = window.AI_PROPS || {};
  for (const g of ['prize', 'prj', 'hz', 'pw', 'bonus', 'wp']) for (const [k, u] of Object.entries(A[g] || {})) { const t = PROPT[g][k] = TL.load(u); t.colorSpace = T.SRGBColorSpace; } }
const propSprite = (tex, s) => { const m = new T.Sprite(new T.SpriteMaterial({ map: tex, alphaTest: 0.3 })); m.scale.set(s, s, 1); return m; };
const hzMat = (k, color) => new T.MeshBasicMaterial({ color, map: PROPT.hz[k] || null });
const HZ_ORDER = ['saw', 'flame', 'crusher', 'sweeper', 'shock'];
const pressMat = new T.MeshLambertMaterial({ color: 0x4a4c54, emissive: 0x141418 }), rodMat = new T.MeshLambertMaterial({ color: 0xc0c6d0, emissive: 0x2a2c30 }); // the press frame and its polished piston rod
const hzMetal = new T.MeshBasicMaterial({ color: 0xc8ced8 }), hzDark = new T.MeshBasicMaterial({ color: 0x080606 }), hzGlow = new T.MeshBasicMaterial({ color: 0xffb000 }); // hazards are fullbright so they read across the set
const hzStripe = doorTex.clone(); hzStripe.needsUpdate = true; hzStripe.repeat.set(3, 3);
const hzStripeMat = new T.MeshBasicMaterial({ map: hzStripe }), hzBlade = new T.MeshBasicMaterial({ map: PROPT.hz.blade || null, transparent: true, alphaTest: 0.4, color: PROPT.hz.blade ? 0xffffff : 0xc8ced8 });
// once-per-`every`-seconds gate per thing (player or enemy) per hazard
const tick = (o, key, every) => (gt >= (o[key] || 0) ? ((o[key] = gt + every), true) : false);
const alive = () => enemies.filter((e) => !e.dead);
const near2 = (o, x, z) => Math.hypot(o.x - x, o.z - z);
function legHit(e, x, z, r, dmg) { if (!e.dead) damageBody(e, new T.Vector3(e.root.position.x, 0.35 * e.scale, e.root.position.z), r, new T.Vector3(e.root.position.x - x, 0.6, e.root.position.z - z).normalize(), dmg, false); }
const HAZ = {
  saw(r) {
    const blades = [];
    const SP = placed(r, 'saw'), lanes = owns(r, 'saw') ? SP.map(([x, z, a, L, spd, dmg]) => { const ax = a === 'z' ? 0 : 1; return [ax, x, z, L || (ax ? r.ihx : r.ihz) * 1.2, spd, dmg]; }) // a set's own saw lanes ['saw', x, z, axis, length, speed?, damage?], else three across the floor
      : [[1, -0.45], [0, 0], [1, 0.45]].map(([ax, off]) => [ax, r.cx + (ax ? 0 : off * r.ihx), r.cz + (ax ? off * r.ihz : 0), (ax ? r.ihx : r.ihz) * 1.2]);
    lanes.forEach(([ax, cx, cz, L, spd, dmg], k) => {
      const track = new T.Mesh(new T.PlaneGeometry(ax ? L : 0.4, ax ? 0.4 : L), hzDark); track.rotation.x = -Math.PI / 2;
      for (const sgn of [-1, 1]) { const edge = new T.Mesh(new T.PlaneGeometry(ax ? L : 0.08, ax ? 0.08 : L), hzGlow); edge.rotation.x = -Math.PI / 2; edge.position.set(cx + (ax ? 0 : sgn * 0.26), 0.014, cz + (ax ? sgn * 0.26 : 0)); scene.add(edge); }
      track.position.set(cx, 0.012, cz); scene.add(track);
      const grp = new T.Group(), disc = new T.Mesh(new T.CylinderGeometry(0.95, 0.95, 0.07, 16), [hzMetal, hzBlade, hzBlade]), hub = new T.Mesh(new T.CylinderGeometry(0.28, 0.28, 0.12, 10), hzDark);
      grp.add(disc, hub); if (ax) grp.rotation.x = Math.PI / 2; else grp.rotation.z = Math.PI / 2; grp.position.set(cx, 0.45, cz); scene.add(grp);
      const unit = placeModel('sawunit', cx, 0, cz, 1.9, 2, null, ax ? 0 : Math.PI / 2); if (unit) grp.visible = false; // the 3D saw trap rides the lane in place of the drawn disc
      blades.push({ grp, disc, hub, ax, cx, cz, L, ph: k * 2.1, unit, spd, dmg });
    });
    return { update(dt, on) {
      for (const b of blades) {
        if (!on) continue;
        const s = Math.sin(gt * (b.spd || CFG.traps.saw.speed) + b.ph) * (b.L / 2 - 0.7), x = b.cx + (b.ax ? s : 0), z = b.cz + (b.ax ? 0 : s);
        b.grp.position.set(x, 0.45, z); if (b.unit) b.unit.position.set(x, 0, z); b.disc.rotation.y += dt * 30; b.hub.rotation.y = b.disc.rotation.y; if (Math.random() < 0.3) sparks(new T.Vector3(x, 0.05, z), 2, 0xffd080);
        if (near2(player.pos, x, z) < CFG.traps.saw.r && tick(b, 'p', 0.25)) { hurt(b.dmg || CFG.traps.saw.dmg); sparks(new T.Vector3(x, 0.5, z), 8, 0xffd080); sfx.hzsaw(); }
        for (const e of alive()) if (near2(e.root.position, x, z) < 0.75 + 0.3 * e.scale && tick(e, 'saw', 0.2)) { legHit(e, x, z, 0.28, 8); sfx.hzsaw(near(x, z)); }
      }
    } };
  },
  flame(r) {
    const VP = placed(r, 'vent'), vents = (owns(r, 'vent') ? VP : [[-0.5, -0.4], [0, -0.55], [0.5, -0.4], [-0.5, 0.4], [0, 0.55], [0.5, 0.4]].map(([a, b]) => [r.cx + a * r.ihx, r.cz + b * r.ihz])).map(([x, z, cyc, dmg], k) => { // ['vent', x, z, cycle?, damage?]
      const grate = new T.Mesh(new T.BoxGeometry(2.1, 0.06, 2.1), hzDark);
      const glow = new T.Mesh(new T.PlaneGeometry(1.8, 1.8), hzMat('flame', 0x702000)); glow.rotation.x = -Math.PI / 2;
      grate.position.set(x, 0.03, z); glow.position.set(x, 0.065, z); scene.add(grate, glow);
      if (placeModel('grate', x, 0, z, 2.1, 0.14, 2.1, k % 4 * Math.PI / 2)) { grate.visible = false; glow.position.y = 0.15; glow.material.transparent = true; glow.material.opacity = 0.55; glow.material.blending = T.AdditiveBlending; glow.material.depthWrite = false; } // the 3D grate; its glow shows through on top
      return { x, z, glow, ph: k * 0.7, cyc, dmg };
    });
    return { update(dt, on) {
      for (const v of vents) {
        const F = CFG.traps.flame, C = Math.max(v.cyc || F.cycle, F.fire + F.warn + 0.2), t = on ? (gt + v.ph) % C : 0, fire = t >= C - F.fire, warn = !fire && t >= C - F.fire - F.warn;
        v.glow.material.color.setHex(fire ? 0xffd040 : warn ? (Math.sin(gt * 30) > 0 ? 0xff6000 : 0x702000) : 0x702000);
        if (fire && !v.lit) sfx.hzflame(near(v.x, v.z)); v.lit = fire;
        if (!fire) continue;
        for (let k = 0; k < 9; k++) emit(FLAMES, v.x + (Math.random() - 0.5) * 1.3, 0.1, v.z + (Math.random() - 0.5) * 1.3, (Math.random() - 0.5) * 0.8, 4 + Math.random() * 4, (Math.random() - 0.5) * 0.8, 0.25 + Math.random() * 0.25, _c.setRGB(1, 0.3 + Math.random() * 0.5, 0.05), -(0.4 + Math.random() * 0.3));
        if (near2(player.pos, v.x, v.z) < F.r && tick(v, 'p', 0.2)) hurt(v.dmg || F.dmg);
        for (const e of alive()) if (near2(e.root.position, v.x, v.z) < 0.8 + 0.3 * e.scale) e.onFire = CFG.fire.afterburn;
      }
    } };
  },
  crusher(r) {
    const top = CFG.wallH - 0.8, S = 3;
    const PP = placed(r, 'press'), cs = (owns(r, 'press') ? PP : [[-0.45, -0.45], [0.45, -0.45], [-0.45, 0.45], [0.45, 0.45]].map(([a, b]) => [r.cx + a * r.ihx, r.cz + b * r.ihz])).map(([x, z, cyc, dmg], k) => { // ['press', x, z, cycle?, damage?]
      const mark = new T.Mesh(new T.PlaneGeometry(S, S), hzStripeMat.clone()); mark.rotation.x = -Math.PI / 2; mark.position.set(x, 0.014, z);
      const block = new T.Mesh(new T.BoxGeometry(S - 0.1, 1.6, S - 0.1), PROPT.hz.crusher ? hzMat('crusher', 0xffffff) : hzStripeMat); block.position.set(x, top, z); scene.add(mark, block);
      if (modelIn('crushhead', block, S - 0.1, 1.6, S - 0.1)) { block.material = HIDDEN; if (placeModel('crushbase', x, 0, z, S, 0.14, S)) mark.position.y = 0.15; } // 3D press head on its box; its base plate on the floor
      // the press frame: four striped corner posts, a crossbeam on top, and a hydraulic piston down into the head (it stretches as the head drops)
      const P = CFG.press, H = top + 0.8 + P.above, o = S / 2 + P.post / 2;
      for (const [sx, sz] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) { const post = new T.Mesh(new T.BoxGeometry(P.post, H, P.post), pressMat); post.position.set(x + sx * o, H / 2, z + sz * o);
        const foot = new T.Mesh(new T.BoxGeometry(P.post + 0.04, 1.2, P.post + 0.04), hzStripeMat); foot.position.set(post.position.x, 0.6, post.position.z); scene.add(post, foot); }
      for (const [w, d] of [[S + P.post * 2, P.post], [P.post, S + P.post * 2]]) for (const sg of [-1, 1]) { const beam = new T.Mesh(new T.BoxGeometry(w, P.beam, d), pressMat); beam.position.set(x + (d === P.post ? 0 : sg * o), H + P.beam / 2, z + (d === P.post ? sg * o : 0)); scene.add(beam); }
      const cross = new T.Mesh(new T.BoxGeometry(S + P.post * 2, P.beam, P.beam * 1.4), pressMat); cross.position.set(x, H + P.beam / 2, z); scene.add(cross);
      const piston = new T.Mesh(new T.CylinderGeometry(P.rod, P.rod, 1, 12), rodMat), sleeve = new T.Mesh(new T.CylinderGeometry(P.rod * 1.6, P.rod * 1.6, P.sleeve, 12), pressMat);
      sleeve.position.set(x, H - P.sleeve / 2, z); scene.add(piston, sleeve);
      return { x, z, mark, block, ph: k * 1.25, hit: false, piston, H, cyc, dmg };
    });
    return { update(dt, on) {
      for (const c of cs) {
        const CY = c.cyc || CFG.traps.crusher.cycle, t = on ? (gt + c.ph) % CY * 5 / CY : 0, warn = t >= 3 && t < 4; // one slam per cycle s: the same rhythm, faster
        c.mark.material.color.setHex(warn && Math.sin(gt * 25) > 0 ? 0xff4040 : 0xffffff); if (c.mark.position.y > 0.1) c.mark.visible = warn && Math.sin(gt * 25) > 0; // over the 3D base the stripes only flash as a warning
        const y = t < 4 ? top : t < 4.15 ? top - (top - 0.8) * ((t - 4) / 0.15) : t < 4.6 ? 0.8 : 0.8 + (top - 0.8) * ((t - 4.6) / 0.4);
        c.block.position.y = y; { const a = y + 0.8, b = c.H - CFG.press.sleeve * 0.5; c.piston.scale.y = Math.max(0.01, b - a); c.piston.position.set(c.x, (a + b) / 2, c.z); } // the rod from sleeve to head
        if (t >= 4.15 && t < 4.6 && !c.hit) { // slam
          c.hit = true; sfx.hzcrush(near(c.x, c.z)); shake = Math.max(shake, 0.35); sfx.whoosh(); // slam: a hiss of steam and a spray of sparks round the base
          for (let k = 0; k < 6; k++) fxSprite(_v.set(c.x + (Math.random() - 0.5) * S, 0.4 + Math.random() * 0.8, c.z + (Math.random() - 0.5) * S), 0.5, 1.6, 0.9, false, 0xc8c8c8, 0.8); sparks(_v.set(c.x, 0.3, c.z), 24, 0xffc060);
          const inside = (o) => Math.abs(o.x - c.x) < S / 2 + CFG.traps.crusher.pad && Math.abs(o.z - c.z) < S / 2 + CFG.traps.crusher.pad;
          if (inside(player.pos)) hurt(c.dmg || CFG.traps.crusher.dmg);
          for (const e of alive()) if (inside(e.root.position)) { damageBody(e, e.root.position.clone().setY(1 * e.scale), 1.6 * e.scale, new T.Vector3(0, -1, 0), 12, true); for (let k = 0; k < 4; k++) splat(c.x + (Math.random() - 0.5) * S, 0, c.z + (Math.random() - 0.5) * S, 0, 0, 1 + Math.random()); }
        }
        if (t < 4) c.hit = false;
      }
    } };
  },
  sweeper(r) { // one sweeper per hub the set places (else one in the middle), each starting a quarter-turn on from the last
    const units = (owns(r, 'sweeper') ? placed(r, 'sweeper') : [[r.cx, r.cz]]).map(([hx, hz, len, spin, dmg], k) => sweepArm(r, hx, hz, len, k * Math.PI / 2, spin, dmg)); // ['sweeper', x, z, arm?, spin?, damage?]
    return { update(dt, on) { for (const u of units) u.update(dt, on); } };
  },
  shock(r) {
    const tiles = [];
    for (let i = 0; i < 6; i++) for (let j = 0; j < 6; j++) {
      const sx = r.ihx * 1.6 / 6, sz = r.ihz * 1.6 / 6, x = r.cx + (i - 2.5) * sx, z = r.cz + (j - 2.5) * sz, m = new T.Mesh(new T.PlaneGeometry(sx * 0.9, sz * 0.9), hzMat('shock', 0x0a1830));
      m.rotation.x = -Math.PI / 2; m.position.set(x, 0.016, z); scene.add(m); tiles.push({ x, z, m, hw: sx * 0.45, hd: sz * 0.45, pick: false });
    }
    const YP = placed(r, 'pylon'); for (const [x, z, ry] of YP) placeModel('pylon', x, 0, z, 1.2, 3.4, null, ry ?? Math.atan2(r.cx - x, r.cz - z)); // a set's own pylons, else one in each corner
    if (!owns(r, 'pylon')) for (const sx of [-1, 1]) for (const sz of [-1, 1]) { const P = propSpot(r, r.cx + sx * r.ihx * 0.86, r.cz + sz * r.ihz * 0.86, 0.8); if (P) placeModel('pylon', P[0], 0, P[1], 1.2, 3.4, null, Math.atan2(-sx, -sz)); } // arc-reactor pylons guard the corners of the wired floor (decor only)
    const SH = PROPT.hz.shock ? [0xffffff, 0xd0f0ff, 0xffb040, 0x404c66] : [0x50b0ff, 0xd0f0ff, 0xffa020, 0x12284a]; // tints: live, flicker, warn (amber), idle
    const C = CFG.shock; let cyc = -1;
    return { update(dt, on) {
      // each cycle a random handful of tiles is picked: they flash a warning first, then go live; only the player is hurt
      const t = on ? gt % C.cycle : -1, n = on ? Math.floor(gt / C.cycle) : -1;
      if (n !== cyc) { cyc = n; for (const s of tiles) s.pick = on && Math.random() < C.share; }
      const warn = on && t < C.warn, live = on && t >= C.warn && t < C.warn + C.live;
      if (live && !this.wasLive) sfx.hzshock(0.6); this.wasLive = live;
      for (const s of tiles) {
        const w = warn && s.pick, l = live && s.pick, f = t / C.warn; // the warning pulses faster as it nears going live
        s.m.material.color.setHex(l ? (Math.random() < 0.8 ? SH[0] : SH[1]) : w && Math.sin(gt * (8 + 30 * f)) > 0 ? SH[2] : SH[3]);
        if (w && Math.random() < 0.04 + 0.1 * f) sparks(new T.Vector3(s.x + (Math.random() - 0.5) * s.hw * 1.8, 0.1, s.z + (Math.random() - 0.5) * s.hd * 1.8), 1, 0x6090ff);
        if (!l) continue;
        if (Math.random() < 0.15) sparks(new T.Vector3(s.x + (Math.random() - 0.5) * s.hw * 1.8, 0.1, s.z + (Math.random() - 0.5) * s.hd * 1.8), 2, 0x80d0ff);
        if (Math.abs(player.pos.x - s.x) < s.hw && Math.abs(player.pos.z - s.z) < s.hd && player.pos.y < 0.2 && Math.hypot(player.pos.x - r.cx, player.pos.z - r.cz) > 6.3 && tick(s, 'p', 0.2)) { hurt(C.dmg); sfx.zap(); } // safe on a platform or on the centre stage, which covers the tiles
      }
    } };
  },
};
function sweepArm(r, hx, hz, len, a0, spin, dmg) {
    const Lr = len || Math.min(r.ihx, r.ihz) * 0.55, grp = new T.Group(), arm = new T.Mesh(new T.BoxGeometry(Lr, 0.5, 0.5), PROPT.hz.beam ? hzMat('beam', 0xffffff) : hzStripeMat), hub = new T.Mesh(new T.CylinderGeometry(0.6, 0.7, 1.2, 12), hzMetal);
    arm.position.set(Lr / 2 + 0.5, 0.6, 0); grp.add(arm, hub); hub.position.y = 0.6; grp.position.set(hx, 0, hz); grp.rotation.y = a0; scene.add(grp);
    const tip = new T.Mesh(new T.BoxGeometry(0.4, 0.4, 0.4), new T.MeshBasicMaterial({ color: 0xff2020 })); tip.position.set(Lr + 0.6, 0.6, 0); grp.add(tip);
    if (model('swarm') && placeModel('swhub', hx, 0, hz, 2.4, 1.5, null)) { const hold = new T.Group(); hold.position.set(Lr / 2 + 0.6, 1.15, 0); grp.add(hold); modelIn('swarm', hold, Lr + 0.6, 0.55, 0.5); arm.visible = hub.visible = tip.visible = false; } // the 3D hub stays put; the 3D arm turns from its collar
    const hit = (o, a) => { const dx = o.x - hx, dz = o.z - hz, along = dx * Math.cos(a) - dz * Math.sin(a), perp = dx * Math.sin(a) + dz * Math.cos(a); return along > 0.4 && along < Lr + 0.8 && Math.abs(perp) < 0.55; };
    return { update(dt, on) {
      if (!on) return; grp.rotation.y += dt * (spin || CFG.traps.sweeper.spin); const a = grp.rotation.y, px = -Math.sin(a), pz = -Math.cos(a); // push direction: the way the bar sweeps
      if (hit(player.pos, a) && tick(grp, 'p', CFG.traps.sweeper.cd)) { const W = CFG.traps.sweeper; hurt(dmg || W.dmg); player.pos.x += px * W.push; player.pos.z += pz * W.push; sfx.hzsweep(); }
      for (const e of alive()) if (hit(e.root.position, a) && tick(e, 'sweep', 0.8)) { legHit(e, e.root.position.x - px, e.root.position.z - pz, 0.3, 10); e.kb.set(px * 12, 0, pz * 12); }
    } };
}
const HZ_RUN = HZ_ORDER.slice(); for (let i = HZ_RUN.length - 1; i > 0; i--) { const j = Math.random() * (i + 1) | 0; [HZ_RUN[i], HZ_RUN[j]] = [HZ_RUN[j], HZ_RUN[i]]; } // each run deals the hazards in a new order
const PIECE_HZ = { saw: 'saw', vent: 'flame', press: 'crusher', sweeper: 'sweeper', pylon: 'shock' }; // trap pieces a set places in the editor, and the trap each belongs to
let hzP = 0; const dealHz = (r, k) => { const t = r.lay.trap, ban = r.lay.ban || []; if (t) return t === 'none' ? null : t; // a set's own trap choice wins
  const mine = [...new Set((r.lay.items || []).map((i) => PIECE_HZ[i[0]]).filter((h) => h && !ban.includes(h)))]; if (mine.length) return mine[Math.random() * mine.length | 0]; // a set with placed traps gets one of those, even as the first set
  if (k === 0 || !CFG.traps.random) return null; // else (random traps on) the next dealt trap it does not ban; the first set is a warm-up
  for (let n = 0; n < HZ_RUN.length; n++) { const h = HZ_RUN[(hzP + n) % HZ_RUN.length]; if (!ban.includes(h)) { hzP += n + 1; return h; } } return null; };
for (const id of RUN) { const r = rooms[id]; r.hzKind = dealHz(r, RUN.indexOf(id)); }
for (const r of rooms) { r.hzObjs = []; const add0 = scene.add; scene.add = function (...o) { r.hzObjs.push(...o); return add0.apply(scene, o); }; // remember the trap's meshes so a vote can swap it
  try { r.hazard = r.hzKind ? HAZ[r.hzKind](r) : { update() {} }; } finally { scene.add = add0; } } // the first set is a trap-free warm-up
zoneGuns();
// a test start from the set editor (?set=NAME&at=x,z&wave=n): the player begins at that spot in the first set, facing its centre, and the first set starts at that wave
const TEST = (() => { const q = new URLSearchParams(location.search), at = (q.get('at') || '').split(',').map(Number); return q.get('set') ? { name: q.get('set'), at: at.length === 2 && at.every(isFinite) ? at : null, wave: +q.get('wave') || 0 } : null; })();
if (TEST && TEST.at) { const r = rooms[RUN[0]], [x, z] = TEST.at; player.pos.set(r.cx + x, floorIn(r, r.cx + x, r.cz + z), r.cz + z); player.yaw = Math.atan2(x, z); }
function openNext(r) { // only the door to the next set on this run's path opens, with its NEXT SET sign lit
  const nxt = RUN[clearedN]; if (nxt === undefined) return; if (typeof streamNext === 'function') streamNext();
  for (const d of r.doors) if (d.to === nxt) { d.open = true; d.sign.visible = true; }
  for (const d of rooms[nxt].doors) if (d.to === r.id) { d.slow = 0; d.sign.visible = true; } // the next set's own door waits for you in the corridor, then grinds open slowly
}
// Every lit surface pays for every light, so only the set you are in and the nearest other set get a light (a fixed pair:
// a constant light count also avoids shader recompiles); the rest of the level is far, fogged and walled off anyway.
const ROOM_LIGHTS = [0, 1].map(() => { const l = new T.PointLight(0xffffff, 0, 56, 1.0); scene.add(l); return l; });
// the studio rig's cones really light the floor: a small pool of spotlights follows the cones nearest the player (fixed count: no shader recompiles)
const CONE_LIGHTS = Array.from({ length: CFG.light.spots }, () => { const l = new T.SpotLight(0xfff0d8, 0, CFG.light.spotRange, 0.5, 0.65, 1); scene.add(l, l.target); return l; });
// a kill flashes the set for a moment: red for a kill, a bigger orange burst for a gib
const killLight = new T.PointLight(0xff3018, 0, 10, 1); scene.add(killLight); let killT = -9, killPeak = 0;
function killFlash(p, gib) { killLight.position.set(p.x, p.y + 1, p.z); killLight.color.setHex(gib ? 0xff7a20 : 0xff3018); killLight.distance = gib ? 14 : 9; killPeak = gib ? CFG.light.gib : CFG.light.kill; killT = gt; }
// a set's mood (editor): light strength, fog colour and reach, spotlight colour, and a dark style that dims the fill light; eased in as you enter
const MOOD = { fog: new T.Color(0x070303), spot: new T.Color(0xfff0d8), dark: 0 }, _mc = new T.Color();
function updateMood(r) { const m = r.lay, k = 0.04; MOOD.fog.lerp(_mc.set(m.fog ?? 0x070303), k); scene.fog.color.copy(MOOD.fog); scene.fog.far += ((m.fogFar || CFG.light.fogFar) - scene.fog.far) * k;
  MOOD.spot.lerp(_mc.set(m.spot ?? 0xfff0d8), k); MOOD.dark += ((m.dark ? 1 : 0) - MOOD.dark) * k; AMB.intensity = CFG.light.ambient * (1 - 0.75 * MOOD.dark); HEMI.intensity = CFG.light.hemi * (1 - 0.75 * MOOD.dark); }
function updateRoomLights() {
  const near = rooms.slice().sort((a, b) => a.cx === b.cx && a.cz === b.cz ? 0 : Math.hypot(a.cx - player.pos.x, a.cz - player.pos.z) - Math.hypot(b.cx - player.pos.x, b.cz - player.pos.z));
  ROOM_LIGHTS.forEach((l, i) => { const L = near[i].light; l.position.copy(L.position); l.color.copy(L.color); l.intensity = L.intensity * (near[i].lay.bright || 1) * (1 - CFG.props.wreckDim * (near[i].wreck || 0)); l.distance = L.distance; }); updateMood(near[0]);
  const cones = (near[0].cones || []).slice().sort((a, b) => a.distanceToSquared(player.pos) - b.distanceToSquared(player.pos));
  CONE_LIGHTS.forEach((l, i) => { const c = cones[i]; if (!c) { l.intensity = 0; return; } l.position.set(c.x, CFG.wallH - 0.4, c.z); l.target.position.set(c.x, 0, c.z); l.target.updateMatrixWorld(); l.intensity = CFG.light.spot * (near[0].lay.bright || 1); l.color.copy(MOOD.spot); });
  killLight.intensity = killPeak * Math.max(0, 1 - (gt - killT) / CFG.light.killT);
}
// detail pieces in the set you are in (or nearest): the light pool goes to the nearest placed lights (with their flicker), emitters puff, models move
function updateDecor(dt) { const r = roomAt(player.pos.x, player.pos.z) || active; DECOR.pool.forEach((l) => (l.intensity = 0)); if (!r) return; const near = (q) => Math.hypot(q.x - player.pos.x, q.z - player.pos.z);
  (r.lights || []).slice().sort((a, b) => near(a) - near(b)).slice(0, DECOR.pool.length).forEach((q, i) => { const l = DECOR.pool[i], f = q.flicker ? 1 - q.flicker * (Math.random() < 0.06 ? 0.95 : Math.random() * 0.35) : 1;
    l.position.set(q.x, q.y, q.z); l.color.setHex(q.color); l.distance = q.range; l.intensity = q.power * f; q.glow.material.opacity = Math.min(1, 0.35 + 0.65 * f); });
  for (const q of r.lights || []) if (q.flicker && !DECOR.pool.some((l) => l.position.x === q.x && l.position.z === q.z)) q.glow.material.opacity = 0.35 + 0.65 * (1 - q.flicker * Math.random() * 0.35);
  for (const a of r.anims || []) { const o = a.o, t = gt * a.speed;
    if (a.kind === 'spin') o.rotation.y += a.speed * dt; else if (a.kind === 'bob') o.position.y = a.y0 + Math.sin(t * 2 + a.ph) * 0.25; else if (a.kind === 'swing') o.rotation.z = Math.sin(t * 2 + a.ph) * 0.35; else if (a.kind === 'sway') o.rotation.y = a.r0 + Math.sin(t + a.ph) * 0.25; }
  for (const f of r.fx || []) { if (Math.hypot(f.x - player.pos.x, f.z - player.pos.z) > CFG.decor.fxRange) continue; f.t -= dt * f.rate; if (f.t > 0) continue; const p = _v.set(f.x, f.y, f.z), j = () => (Math.random() - 0.5) * 0.4;
    if (f.effect === 'steam') { f.t = 0.12; fxSprite(_v.set(f.x + j(), f.y, f.z + j()), 0.35, 2.2, 1.6, false, 0xd8d8d8, 1.6); }
    else if (f.effect === 'smoke') { f.t = 0.22; fxSprite(_v.set(f.x + j(), f.y, f.z + j()), 0.5, 3, 2.6, false, 0x302820, 1); }
    else if (f.effect === 'fire') { f.t = 0.03; emit(FLAMES, f.x + j(), f.y, f.z + j(), j(), 2 + Math.random() * 2.5, j(), 0.3 + Math.random() * 0.35, _c.setRGB(1, 0.3 + Math.random() * 0.4, 0.05), -(0.35 + Math.random() * 0.3)); }
    else if (f.effect === 'sparks') { f.t = 0.3 + Math.random() * 1.2; sparks(p, 10 + (Math.random() * 10 | 0), 0xffc060); }
    else if (f.effect === 'blast') ovenBlast(r, f); } }
// an oven blast (effect 'blast', CFG.decor.blast): an oven's own fire flickers in its mouth; every few seconds it rumbles and spits sparks
// (the warning), then roars a jet of flame out toward the middle of the set that burns whoever stands in it
function ovenBlast(r, f) { const B = CFG.decor.blast, j = () => (Math.random() - 0.5) * 0.4; f.t = 0.03;
  if (f.next == null) { f.next = gt + B.every[0] + Math.random() * (B.every[1] - B.every[0]); f.dx = r.cx - f.x; f.dz = r.cz - f.z; const l = Math.hypot(f.dx, f.dz) || 1; f.dx /= l; f.dz /= l; }
  const k = gt - f.next, warn = k > -B.warn && k < 0, on = k >= 0 && k < B.dur, loud = near(f.x, f.z);
  if (!on) emit(FLAMES, f.x + j(), f.y, f.z + j(), j() + f.dx * (warn ? 1.5 : 0), 2 + Math.random() * 2.5, j() + f.dz * (warn ? 1.5 : 0), 0.3 + Math.random() * 0.35, _c.setRGB(1, 0.3 + Math.random() * 0.4, 0.05), -(0.35 + Math.random() * 0.3));
  if (warn && !f.warned) { f.warned = true; sfx.hzflame(0.4 * loud); }
  if (warn && Math.random() < 0.25) sparks(_v.set(f.x + f.dx * 0.6, f.y + 0.3, f.z + f.dz * 0.6), 4, 0xffa040);
  if (on) { if (!f.roared) { f.roared = true; sfx.hzflame(1.2 * loud); sfx.whoosh && sfx.whoosh(); shake = Math.max(shake, 0.25 * loud); }
    for (let n = 0; n < 6; n++) { const s = B.speed * (0.7 + Math.random() * 0.5), sp = (Math.random() - 0.5) * B.width; emit(FLAMES, f.x + j(), f.y + 0.2, f.z + j(), f.dx * s - f.dz * sp, 0.6 + Math.random() * 1.6, f.dz * s + f.dx * sp, 0.6 + Math.random() * 0.6, _c.setRGB(1, 0.25 + Math.random() * 0.45, 0.04), -(0.55 + Math.random() * 0.3)); }
    const rx = player.pos.x - f.x, rz = player.pos.z - f.z, along = rx * f.dx + rz * f.dz, off = Math.abs(rx * f.dz - rz * f.dx);
    if (along > 0 && along < B.len && off < B.width * (0.35 + 0.65 * along / B.len) && player.pos.y < f.y + 2.5 && tick(f, 'burn', B.tick)) hurt(B.dmg, _v.set(f.x, 0, f.z).clone()); }
  if (k >= B.dur) { f.next = gt + B.every[0] + Math.random() * (B.every[1] - B.every[0]); f.warned = f.roared = false; } }
function updateHazards(dt) { for (const r of rooms) r.hazard.update(dt, r === active); }
function startRoom(r) {
  active = r; r.wave = 0; r.waves = r.lay.waves || 2 + Math.floor(clearedN / 3); placePickups(r); if (TEST && TEST.wave > 1 && clearedN === 0) { r.waves = Math.max(r.waves, TEST.wave); r.wave = TEST.wave - 1; } r.waveT = 1.5; r.q = []; audienceVerdict(r); modStart(r); planTwist(r);
  for (const rr of rooms) for (const d of rr.doors) { d.open = false; d.slow = null; d.sign.visible = false; } sfx.door();
  chopperStart(r); STATS = { room: r, kills: 0, decaps: 0, limbs: 0, shots: 0, hits: 0, best: 0, prizes: 0, t0: gt, score0: score };
  const fin = clearedN === CFG.grid * CFG.grid - 1;
  const hz = r.hzKind && HZ[r.hzKind];
  announce(fin ? `FINAL SET — ${r.lay.name} — MEET THE MASCOT!` : `SET ${clearedN + 1}: ${r.lay.name}${hz ? ' · ' + hz : ''}`); say(fin ? 'Final set. Meet the mascot!' : hz ? `Welcome to ${hz.toLowerCase()}. Fight!` : 'Fight!', true);
}
function startWave(r) {
  r.wave++; if (r.wave === 1 && clearedN > 0) r.powerT = gt + CFG.power.dropMin + Math.random() * CFG.power.dropRand;
  const n = Math.round((6 + clearedN * 2 + r.wave * 3) * DIFF[OPT.difficulty].count * (r.lay.count || 1)), gf = 0.18 + clearedN * 0.035;
  for (let i = 0; i < n; i++) { const t = pickEnemy(); r.q.push(t); if (t === 'crawler') r.q.push(t); } // crawlers come in pairs
  if (clearedN === CFG.grid * CFG.grid - 1 && r.wave === r.waves) r.q.splice(3, 0, 'boss');
  if (r.lay.champ != null ? r.lay.champ > 0 && r.wave === Math.min(r.lay.champ, r.waves) : (clearedN + 1) % 3 === 0 && clearedN < rooms.length - 1 && r.wave === r.waves) r.q.splice(2, 0, 'champ'); // a set may name its champion's wave (0 = none)
  if (r.twist && r.wave === Math.min(2, r.waves)) startTwist(r);
  const sides = [[0, 1], [0, -1], [1, 0], [-1, 0]].sort(() => Math.random() - 0.5).slice(0, clearedN >= CFG.burst.twoSidesFrom ? 2 : 1); // this wave comes through 1 or 2 walls
  r.waveSides = sides.map(([a, b]) => a + ',' + b); r.spawnT = CFG.burst.warn; r.burstN = 0; sfx.siren(); pyro(r, 0.7); barriersShuffle(r);
  for (const h of r.hatches) h.lamp.visible = r.waveSides.includes(h.nx + ',' + h.nz);
  for (const [nx, nz] of sides) { const dx = r.cx - nx * r.hx - player.pos.x, dz = r.cz - nz * r.hz - player.pos.z, L = Math.hypot(dx, dz) || 1, fw = (-dx * Math.sin(player.yaw) - dz * Math.cos(player.yaw)) / L, rt = (dx * Math.cos(player.yaw) - dz * Math.sin(player.yaw)) / L;
    hitDir.t = Math.max(hitDir.t, fw * 0.6); hitDir.b = Math.max(hitDir.b, -fw * 0.6); hitDir.r = Math.max(hitDir.r, rt * 0.6); hitDir.l = Math.max(hitDir.l, -rt * 0.6); } // the screen edge glows toward the incoming side
  announce(`WAVE ${r.wave}/${r.waves}`); say(r.wave === r.waves ? 'Final wave!' : 'Wave ' + r.wave + '!', true);
}
function spawnFromQueue(r) {
  const type = r.q.shift();
  if (type === 'champ') return spawnChampion(r);
  if (type === 'boss') { // too big for a hatch: rises out of the stage
    const e = spawnEnemy('boss', r.cx, r.cz); e.rise = 1.6; e.root.position.y = -5; sfx.door(); sfx.roar(); bossStart(e, r); _v.set(r.cx, 0.3, r.cz); sparks(_v, 40, 0xffc000); return;
  }
  // fair spawns: skip hatches close to the player or behind them; if none qualify, use the farthest one
  const fx = -Math.sin(player.yaw), fz = -Math.cos(player.yaw), SS = CFG.spawnSafe;
  const side0 = r.hatches.filter((h) => !r.waveSides || r.waveSides.includes(h.nx + ',' + h.nz)), side = side0.length ? side0 : r.hatches; // every hatch on this wave's sides may be blocked
  const fair = side.filter((h) => { const dx = h.x - player.pos.x, dz = h.z - player.pos.z, d = Math.hypot(dx, dz); return d >= SS.dist && (dx * fx + dz * fz) / d > -SS.behind; });
  if (!r.traps) buildTraps(r); const ft = r.traps.filter((t) => Math.hypot(t.x - player.pos.x, t.z - player.pos.z) >= SS.dist);
  if (ft.length && (Math.random() < CFG.trapdoor.chance || !side.length)) { // up through a floor trapdoor
    const t = ft[Math.random() * ft.length | 0], e = spawnEnemy(type, t.x, t.z); e.rise = 1.6; e.root.position.y = -5; t.openT = CFG.trapdoor.open; sfx.hatch(); if (Math.random() < 0.5) sfx.growl(); _v.set(t.x, 0.2, t.z); sparks(_v, 8, 0xff2a55); return; }
  if (!side.length) { const a = Math.random() * 6.283, e = spawnEnemy(type, r.cx + Math.cos(a) * r.ihx * 0.7, r.cz + Math.sin(a) * r.ihz * 0.7); e.rise = 1.6; e.root.position.y = -5; sfx.hatch(); return; } // no hatch or trapdoor free: it climbs out of the floor
  const h = fair.length ? fair[Math.random() * fair.length | 0] : side.reduce((a, b) => (Math.hypot(b.x - player.pos.x, b.z - player.pos.z) > Math.hypot(a.x - player.pos.x, a.z - player.pos.z) ? b : a));
  if (h.openT <= 0) { sfx.hatch(); if (Math.random() < 0.5) sfx.growl(); } h.openT = 1.4;
  const e = spawnEnemy(type, h.x + h.nx * 0.5, h.z + h.nz * 0.5); e.wait = CFG.burst.hold; // waits at the hatch a beat before it comes for you
  _v.set(h.x + h.nx * 0.3, 1.2, h.z + h.nz * 0.3); sparks(_v, 6, 0xff2a55);
}
// Floor trapdoors: a few per set on open floor (clear of the stage, platforms, barriers, hazards and doors); built on first use, once the set is dressed
const trapHole = new T.MeshBasicMaterial({ color: 0x040202 }), trapLeaf = new T.MeshLambertMaterial({ color: 0x3a3c42, emissive: 0x0a0a0c });
function buildTraps(r) {
  const D = CFG.trapdoor, S = D.size, boxes = [...walls, ...r.plats, ...(r.barriers || []).map((b) => b.box)], hz = new T.Box3(); r.traps = [];
  const clear = (x, z, m) => !boxes.some((b) => b.x0 < x + m && b.x1 > x - m && b.z0 < z + m && b.z1 > z - m) && floorIn(r, x, z) < 0.01 && Math.hypot(x - r.cx, z - r.cz) > CFG.models.stageD / 2 + 2
    && !(r.hzObjs || []).some((o) => { hz.setFromObject(o); return hz.min.x < x + m && hz.max.x > x - m && hz.min.z < z + m && hz.max.z > z - m; }) && Math.abs(x - r.cx) > 3 && Math.abs(z - r.cz) > 3 && canReach(r, x, z); // off the door lanes, and where enemies can walk from it
  const own = placed(r, 'trapdoor'); // a set's own trapdoors, else up to D.max of the default spots
  for (const [x, z] of owns(r, 'trapdoor') ? own : D.spots.map(([ax, az]) => [r.cx + ax * r.ihx, r.cz + az * r.ihz])) { if (!owns(r, 'trapdoor') && r.traps.length >= D.max) break; if (!clear(x, z, S / 2 + 0.3)) continue;
    const hole = new T.Mesh(new T.PlaneGeometry(S, S), trapHole); hole.rotation.x = -Math.PI / 2; hole.position.set(x, 0.012, z); scene.add(hole);
    const rim = new T.Mesh(new T.PlaneGeometry(S + 0.5, S + 0.5), hzStripeMat); rim.rotation.x = -Math.PI / 2; rim.position.set(x, 0.008, z); scene.add(rim);
    const leaf = (s) => { const p = new T.Group(), m = new T.Mesh(new T.BoxGeometry(S / 2, 0.08, S), trapLeaf); m.position.x = -s * S / 4; p.add(m); p.position.set(x + s * S / 2, 0.04, z); scene.add(p); return p; }; // hinged at its outer edge
    r.traps.push({ x, z, l: leaf(-1), rt: leaf(1), openT: 0, a: 0 }); }
}
function updateRooms(dt) {
  if (!active) {
    for (const r of rooms) if (!r.cleared && Math.abs(player.pos.x - r.cx) < r.hx - 2 && Math.abs(player.pos.z - r.cz) < r.hz - 2) { startRoom(r); break; }
  } else {
    const r = active;
    if (r.q.length) { r.spawnT -= dt; if (r.spawnT <= 0 && (r.q[0] === 'boss' || alive().length < CFG.aliveCap + (clearedN >> 1))) { spawnFromQueue(r); const B = CFG.burst; r.spawnT = ++r.burstN % B.n ? B.gap : B.lull * Math.max(B.lullMin, 1 - B.lullDrop * clearedN); } } // they come in bursts with a lull between; the rest wait until the floor thins
    else if (!enemies.length) {
      if (r.wave < r.waves) { r.waveT -= dt; if (r.waveT <= 0) { startWave(r); r.waveT = 1.6; } }
      else if (!chopperHolds(r)) { // a boss set waits for its boss after the last wave
        r.cleared = true; active = null; for (const h of r.hatches) h.lamp.visible = false; confettiBurst(); pyro(r); barriersDown(r); clearedN++; killCam(); modEnd(); if (CFG.bonus.after.includes(clearedN) && clearedN < rooms.length) pendingBonus = r; else pendingVote = r; sfx.door(); sfx.cheer(); sfx.applause(); // the door waits for the audience vote; set cleared: the crowd goes wild
        dropPickup(r.cx - 1.5, r.cz); dropPickup(r.cx + 1.5, r.cz);
        announce('SET CLEARED!'); sayOne('round', true); crowdHype(1); setTimeout(queueTally, 1500);
      }
    }
  }
  for (const r of rooms) for (const t of r.traps || []) { t.openT -= dt; const k = t.openT > 0 ? 1 : 0; t.a += (k * 1.45 - t.a) * Math.min(1, dt * 7); t.l.rotation.z = t.a; t.rt.rotation.z = -t.a; }
  for (const r of rooms) for (const h of r.hatches) { h.openT -= dt; if (h.lamp.visible) h.lamp.material.color.setHex(Math.sin(gt * 12) > 0 ? 0xff2010 : 0x601008); h.panel.position.y += ((h.openT > 0 ? -1.7 : HATCH.h / 2) - h.panel.position.y) * Math.min(1, dt * 12); }
  const DC = CFG.door; for (const r of rooms) for (const d of r.doors) {
    if (d.slow != null) { const cx = (d.box.x0 + d.box.x1) / 2, cz = (d.box.z0 + d.box.z1) / 2; if (d.slow === 0 && Math.hypot(player.pos.x - cx, player.pos.z - cz) < DC.near) { d.slow = 1e-4; sfx.door(); shake = Math.max(shake, 0.25); }
      if (d.slow > 0) { const k0 = d.slow; d.slow = Math.min(1, d.slow + dt / DC.openT); if ((k0 * DC.clanks | 0) !== (d.slow * DC.clanks | 0)) { shake = Math.max(shake, 0.12); sfx.hitmark(); } if (d.slow >= DC.pass) d.open = true; if (d.slow >= 1) { d.slow = null; sfx.door(); } } // a clank every few steps as it lifts
      const k = d.slow == null ? 1 : d.slow, e = k < 0.12 ? k / 0.12 * 0.04 : 0.04 + (k - 0.12) / 0.88 * 0.96; d.mesh.position.y = CFG.wallH / 2 + (-CFG.wallH - CFG.wallH / 2) * e; continue; } // a jolt, then a slow lift
    const ty = d.open ? -CFG.wallH : CFG.wallH / 2; d.mesh.position.y += (ty - d.mesh.position.y) * Math.min(1, dt * 6); }
}
function colliders() { const c = walls.slice(); for (const r of rooms) for (const d of r.doors) if (!d.open) c.push(d.box); return c; }
function collide(p, rad, list) {
  for (const b of list) {
    const cx = Math.max(b.x0, Math.min(p.x, b.x1)), cz = Math.max(b.z0, Math.min(p.z, b.z1)), dx = p.x - cx, dz = p.z - cz, d2 = dx * dx + dz * dz;
    if (d2 >= rad * rad) continue;
    if (d2 > 1e-9) { const d = Math.sqrt(d2); p.x += dx / d * (rad - d); p.z += dz / d * (rad - d); }
    else { const pen = [p.x - b.x0, b.x1 - p.x, p.z - b.z0, b.z1 - p.z], m = Math.min(...pen), k = pen.indexOf(m);
      if (k === 0) p.x = b.x0 - rad; else if (k === 1) p.x = b.x1 + rad; else if (k === 2) p.z = b.z0 - rad; else p.z = b.z1 + rad; }
  }
}
