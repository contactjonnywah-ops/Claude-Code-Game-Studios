/* PROTOTYPE - NOT FOR PRODUCTION */
// ---------- the Wheel of Fate: after an audience vote a game-show wheel drops onto the stage; press E to gamble on it ----------
// It drops into the set you just cleared, after the vote. Its 12 segments are the ones painted on the model (CFG.wheel.paint);
// the painted face is split from the model so it really spins. What you win lasts through the next set.
const WHEEL = { speed: 1, dmg: 1, fast: 1, pistol: false, noHealth: false, chicken: false, prizes: false, pending: null }; // live modifiers, read by movement, damage, enemies, weapons and drops
let wheel = null;
const wheelModel = (() => { const D = window.AI_WHEEL3D; if (!D) return null; // the user's 3D model: geometry from base64 typed arrays, its own colour texture
  const b = (x, A) => new A(Uint8Array.from(atob(x), (c) => c.charCodeAt(0)).buffer), I = D.idx32 ? Uint32Array : Uint16Array, g = new T.BufferGeometry(), f = new T.BufferGeometry();
  for (const [k, n, s] of [['position', D.pos, 3], ['normal', D.nrm, 3], ['uv', D.uv, 2]]) { const a = new T.BufferAttribute(b(n, Float32Array), s); g.setAttribute(k, a); f.setAttribute(k, a); }
  g.setIndex(new T.BufferAttribute(b(D.idx, I), 1)); f.setIndex(new T.BufferAttribute(b(D.fidx, I), 1)); // the painted wheel face is split off so it can turn
  const t = new T.TextureLoader().load(D.tex); t.flipY = false; t.colorSpace = T.SRGBColorSpace;
  return { g, f, fc: D.fc, bulbs: D.bulbs || [], mat: new T.MeshLambertMaterial({ map: t, emissiveMap: t, emissive: 0x555555, side: T.DoubleSide }), h: D.max[1] - D.min[1], y0: D.min[1] }; })();
// spotlights on the wheel: they find it as it comes down and stay on it; while it spins they cycle colours (lights made up front: a constant light count)
const WSPOT = (() => { const W = CFG.wheel.spot, geo = new T.CylinderGeometry(0.2, W.beamR, 1, 20, 1, true).translate(0, -0.5, 0);
  return Array.from({ length: W.n }, () => { const l = new T.SpotLight(0xffffff, 0, 40, W.angle, 0.45, 1), mat = CFG.vol.on ? volMat(0xffffff, W.beam).clone() : new T.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.12, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide }), beam = new T.Mesh(geo, mat);
    beam.visible = false; scene.add(l, l.target, beam); return { l, beam, mat }; }); })();
function wheelSpots(w, dt) { const S = CFG.wheel.spot, here = roomAt(player.pos.x, player.pos.z) === w.r, on = here ? Math.min(1, (w.spotK = (w.spotK || 0) + dt / S.fade)) : 0, p = w.m.position;
  const intro = w.state === 'open' || w.state === 'rise', e = w.state === 'rise' ? Math.min(1, w.t / w.dur) : intro ? 0 : 1, W = CFG.wheel; // while it comes up the beams sweep the stage and strobe, closing in on it
  WSPOT.forEach((s, i) => { const a = i / WSPOT.length * 6.2832 + 0.4, sx = p.x + Math.cos(a) * S.r, sz = p.z + Math.sin(a) * S.r, sy = w.y + S.h, b = gt * (1.3 + i * 0.4) + i * 2.1, A = W.sweep * (1 - e);
    s.l.position.set(sx, sy, sz); s.l.target.position.set(p.x + Math.cos(b) * A, Math.max(w.y, p.y) + W.size * 0.45 * e, p.z + Math.sin(b) * A); s.l.intensity = S.power * on * (intro ? (((gt * W.strobe + i * 0.37) | 0) % 2 ? 1.8 : 0.35) : 1); s.beam.visible = on > 0;
    const c = w.state === 'spin' ? _wc.setHSL(((gt * S.cycle | 0) / 6 + i / WSPOT.length) % 1, 1, 0.55) : w.state === 'done' && gt - w.doneT < 3 ? _wc.setHSL((gt * 3) % 1, 1, 0.6) : _wc.set(S.col); s.l.color.copy(c);
    if (s.mat.uniforms) s.mat.uniforms.col.value.copy(c).multiplyScalar(s.l.intensity / S.power); else { s.mat.color.copy(c); s.mat.opacity = 0.12 * s.l.intensity / S.power; }
    const d = _wd.copy(s.l.target.position).sub(s.l.position), L = d.length(); s.beam.position.copy(s.l.position); s.beam.scale.set(1, L, 1); s.beam.quaternion.setFromUnitVectors(_wu, d.normalize().negate()); }); }
const _wc = new T.Color(), _wd = new T.Vector3(), _wu = new T.Vector3(0, 1, 0);
function spawnWheel(r) {
  if (!wheelModel) return; const W = CFG.wheel, M = wheelModel, [fx, fy] = M.fc; if (wheel) { if (wheel.spinSrc) wheel.spinSrc.stop(); scene.remove(wheel.m, wheel.hatch); for (const b of wheel.cols || []) walls.splice(walls.indexOf(b), 1); } // a new wheel replaces the last one
  const m = new T.Group(); m.scale.setScalar(W.size / M.h); const body = new T.Mesh(M.g, M.mat); body.position.y = -M.y0; m.add(body);
  const disc = new T.Group(), face = new T.Mesh(M.f, M.mat); disc.position.set(fx, fy - M.y0, 0); face.position.set(-fx, -fy, 0); disc.add(face); m.add(disc); // spins about the hub
  const bulbs = M.bulbs.map(([x, by, z, col]) => { const bl = new T.Sprite(new T.SpriteMaterial({ map: glowTex, color: col, blending: T.AdditiveBlending, transparent: true, depthWrite: false }));
    bl.position.set(x, by - M.y0, z + W.bulbZ); bl.scale.setScalar(W.bulbSize); m.add(bl); return bl; }); // a glow on each painted bulb, in its own colour (positions found on the model)
  const fb = new T.Box3().setFromObject(m), HW = fb.max.x - fb.min.x + 0.6, HD = fb.max.z - fb.min.z + 0.6; // a stage lift just bigger than the wheel
  const y = floorAt(r.cx, r.cz), hatch = new T.Group(); hatch.position.set(r.cx, y, r.cz); hatch.rotation.y = m.rotation.y = Math.atan2(player.pos.x - r.cx, player.pos.z - r.cz); // faces you as it comes up, then stays put: walk round it
  const flat = (w, d, mat, h) => { const p = new T.Mesh(new T.PlaneGeometry(w, d), mat); p.rotation.x = -Math.PI / 2; p.position.y = h; hatch.add(p); return p; }; // the trapdoors' look (sets.js), bigger
  const hole = flat(HW, HD, trapHole, 0.012); flat(HW + 0.5, HD + 0.5, hzStripeMat, 0.008);
  const leaf = (s) => { const p = new T.Group(), l = new T.Mesh(new T.BoxGeometry(HW / 2, 0.08, HD), trapLeaf); l.position.x = -s * HW / 4; p.add(l); p.position.set(s * HW / 2, 0.04, 0); hatch.add(p); return p; }; // hinged at its outer edge, drops open into the floor
  const lift = new T.Mesh(new T.BoxGeometry(HW - 0.1, 0.2, HD - 0.1), trapLeaf); hatch.add(lift); m.position.set(r.cx, y - W.size - 0.5, r.cz); scene.add(m, hatch); // the wheel waits under the floor on its lift
  wheel = { r, m, disc, bulbs, segs: W.paint, y, y0: m.position.y, sx: HW - 0.6, sz: HD - 0.6, hatch, hole, lift, leaves: [leaf(-1), leaf(1)], t: 0, a: (Math.floor(Math.random() * W.paint.length) + 0.5) * 6.2832 / W.paint.length, v: 0, state: 'open', tick: 0 }; disc.rotation.z = -wheel.a; hole.visible = false;
  sfx.hatch(); sfx.door(); wheel.dur = play('wheel_rise') ? Math.max(1, SFXB.wheel_rise.duration - W.open) : W.descend; announce('THE WHEEL OF FATE!'); say('The Wheel of Fate!', true); // the intro line plays while it comes up through the stage
}
const smokeTex = canvasTex(64, 64, (g, w, h) => { for (let k = 0; k < 9; k++) { const x = w * (0.3 + Math.random() * 0.4), y = h * (0.3 + Math.random() * 0.4), r = w * (0.16 + Math.random() * 0.14), gr = g.createRadialGradient(x, y, 0, x, y, r);
  gr.addColorStop(0, 'rgba(255,255,255,0.35)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, w, h); } }); // soft lumpy puff, tinted grey per sprite
const FOG = []; // stage smoke pooling out of the lift pit along the floor
function fogPuff(x, y, z, rx, rz, yaw = 0, vy = 0, col) { const F = CFG.wheel.fog, a = Math.random() * 6.2832; if (FOG.length >= F.max) return; // a puff from the edge of an ellipse (turned by yaw) at x, y, z, drifting outward and up by vy
  const s = new T.Sprite(new T.SpriteMaterial({ map: smokeTex, color: col || F.col, transparent: true, depthWrite: false, opacity: 0 })); s.material.rotation = Math.random() * 6.2832;
  const v = new T.Vector3(Math.cos(a) * rx, 0, Math.sin(a) * rz).applyAxisAngle(_wu, yaw); s.position.set(x + v.x, y, z + v.z); scene.add(s);
  FOG.push({ s, v: v.normalize().multiplyScalar(F.speed * (0.5 + Math.random())).setY(vy), t: 0, life: F.life * (0.7 + Math.random() * 0.6), y: y + 0.1 + Math.random() * 0.25 }); }
function updateFog(dt) { const F = CFG.wheel.fog; for (let i = FOG.length - 1; i >= 0; i--) { const f = FOG[i], k = (f.t += dt) / f.life; if (k >= 1) { scene.remove(f.s); f.s.material.dispose(); FOG.splice(i, 1); continue; }
  f.s.position.addScaledVector(f.v, dt); f.y += f.v.y * dt; f.v.multiplyScalar(Math.exp(-F.drag * dt)); f.s.position.y = f.y + k * 0.25; const sz = F.size * (0.6 + k); f.s.scale.set(sz * 1.5, sz * 0.6, 1); // flat and spreading: it hugs the stage
  f.s.material.opacity = F.op * Math.min(1, k * 5) * (1 - k * k); } }
function wheelSolid(w) { const p = w.m.position, a = w.m.rotation.y, c = Math.cos(a), s = Math.sin(a), h = Math.max(0.3, w.sz / 2); w.cols = []; // once it stands, a row of small boxes along its face blocks you and them (one box would be too big when it stands at an angle)
  for (let u = -w.sx / 2 + h; u <= w.sx / 2 - h + 1e-6; u += h) { const x = p.x + c * u, z = p.z - s * u, b = { x0: x - h, x1: x + h, z0: z - h, z1: z + h, h: w.y + CFG.wheel.size }; walls.push(b); w.cols.push(b); } }
const respinCost = () => CFG.wheel.respin[Math.min((wheel.n || 1) - 1, CFG.wheel.respin.length - 1)]; // the first spin is free; each one after costs more
function tryWheel() {
  if (!wheel || state !== 'play' || !(wheel.state === 'ready' || (wheel.state === 'done' && !wheel.closed))) return;
  if (Math.hypot(player.pos.x - wheel.m.position.x, player.pos.z - wheel.m.position.z) > CFG.wheel.reach) return;
  if (wheel.state === 'done') { const c = respinCost(); if (WONDER.cash < c) { pop('NEED $' + c.toLocaleString() + ' TO SPIN AGAIN', '#ff6040'); return; } addCash(-c); sfx.kaching(); announce('SPIN AGAIN!'); }
  wheel.n = (wheel.n || 0) + 1;
  wheel.state = 'spin'; wheel.v = CFG.wheel.spin[0] + Math.random() * (CFG.wheel.spin[1] - CFG.wheel.spin[0]); wheel.spinSrc = play('wheel_spin', 1, true); crowdHype(0.4); $('wheelp').hidden = true;
}
function wheelResult() {
  const w = wheel, n = w.segs.length, k = Math.floor((((-w.a) % 6.2832) + 6.2832) % 6.2832 / (6.2832 / n)), P = CFG.wheel.prizes.find((p) => p.id === w.segs[k]), W = CFG.wheel;
  announce(P.name.toUpperCase().replace(/!*$/, '!')); if (P.good) { sfx.cheer(); crowdHype(0.8); } else sfx.boo(); w.state = 'done'; w.doneT = gt;
  if (w.spinSrc) { w.spinSrc.stop(); w.spinSrc = null; } play('wheel_stop'); setTimeout(() => say(P.name, true), 500); // the announcer calls it
  const m = w.m, fx = Math.sin(m.rotation.y), fz = Math.cos(m.rotation.y), h = m.position.y + W.size * 0.55; // confetti pops out from behind the wheel
  for (const side of [-1, 1]) confettiAt(_v.set(m.position.x - fx * 0.8 + fz * side * 1.2, h, m.position.z - fz * 0.8 - fx * side * 1.2), W.confettiPop);
  WHEEL.pending = P; // it takes effect when you enter the next set (applyWheel, from modStart)
  if (doorHeld) { const r = doorHeld; doorHeld = null; setTimeout(() => { openNext(r); sfx.door(); }, 1200); } // the result is in: the way on opens
}
function applyWheel(r) {
  const P = WHEEL.pending, W = CFG.wheel; if (!P) return; WHEEL.pending = null; announce('WHEEL OF FATE: ' + P.name.toUpperCase().replace(/!*$/, '!'));
  const pistol = CFG.weapons.findIndex((x) => x.name === 'PISTOL');
  if (P.id === 'health') { player.hp = Math.min(CFG.player.hp * W.healthCap, player.hp + W.health); healEl.style.opacity = 1; }
  if (P.id === 'speed') WHEEL.speed = 2;
  if (P.id === 'damage') WHEEL.dmg = 2;
  if (P.id === 'pistol') { setWeapon(pistol); WHEEL.pistol = true; }
  if (P.id === 'nohealth') WHEEL.noHealth = true;
  if (P.id === 'fast') WHEEL.fast = W.fastK;
  if (P.id === 'swarm') WHEEL.swarmAt = { r, t: gt + W.swarmDelay }; // in game time, so a pause holds it
  if (P.id === 'chicken') WHEEL.chicken = true;
  if (P.id === 'low') player.hp = Math.min(player.hp, W.lowHp);
  if (P.id === 'prizes') WHEEL.prizes = true;
}
function updateWheel(dt) {
  if (WHEEL.swarmAt && gt >= WHEEL.swarmAt.t) { const r = WHEEL.swarmAt.r; WHEEL.swarmAt = null; wheelSwarm(r); }
  updateCash(dt);
  for (const e of enemies) if (e.chicken && !e.dead) e.chicken.material.map = chickTex[Math.floor(gt * 10 + e.speed * 3) % 2] || null; // flapping
  updateFog(dt); const w = wheel; if (!w) return; const W = CFG.wheel, m = w.m; wheelSpots(w, dt);
  w.bulbs.forEach((b, i) => { const on = w.state === 'spin' ? (Math.floor(gt * 14) + i) % 3 === 0 : w.state === 'done' && gt - w.doneT < 3 ? Math.sin(gt * 20) > 0 : (Math.floor(gt * 4) + i) % 2 === 0; // chase, faster while it spins, all flashing on a win
    b.material.opacity = (on ? 1 : 0.2) * (Math.random() < 0.06 ? 0.3 : 1); b.scale.setScalar(W.bulbSize * (on ? 1 : 0.7)); });
  if (w.state === 'open' || w.state === 'rise') { w.t += dt; const k = w.state === 'rise' ? 1 : Math.min(1, w.t / W.open); w.hole.visible = true; w.leaves[0].rotation.z = -1.6 * k * k; w.leaves[1].rotation.z = 1.6 * k * k; // the doors fall open
    for (let n = Math.floor(W.fog.rate * dt + Math.random()); n > 0; n--) { const g = w.lift.geometry.parameters, H = w.hatch.position; fogPuff(H.x, H.y, H.z, g.width * 0.4, g.depth * 0.4, w.hatch.rotation.y); }
    if (w.state === 'open') { if (k >= 1) { w.state = 'rise'; w.t = 0; } return; }
    const e = Math.min(1, w.t / w.dur); m.position.y = w.y0 + (w.y - w.y0) * e * e * (3 - 2 * e); w.lift.position.y = m.position.y - w.y - 0.07; // eases up and to a stop, the lift flush with the floor
    if (e >= 1) { play('wheel_land'); shake = Math.max(shake, 0.4); shockRing(m.position.clone().setY(0.15), 4, 0xffd060); w.state = 'ready'; wheelSolid(w); } return; }
  const near = (w.state === 'ready' || (w.state === 'done' && !w.closed && gt - w.doneT > 1.5)) && state === 'play' && Math.hypot(player.pos.x - m.position.x, player.pos.z - m.position.z) < W.reach, el = $('wheelp');
  if (w.state === 'spin') { const n = w.segs.length, k = Math.floor((((-w.a) % 6.2832) + 6.2832) % 6.2832 / (6.2832 / n)); el.hidden = true; void k; } // no on-screen readout: the wheel itself shows where it lands
  else { el.hidden = !near; el.textContent = w.state === 'ready' ? 'E \u2014 SPIN THE WHEEL OF FATE' : 'E \u2014 SPIN AGAIN ($' + respinCost().toLocaleString() + ')' + (WONDER.cash < respinCost() ? ' \u2014 NOT ENOUGH CASH' : ''); }
  if (w.state === 'spin') { const a0 = w.a; w.a += w.v * dt; w.v *= Math.exp(-W.friction * dt); w.disc.rotation.z = -w.a;
    const s = 6.2832 / w.segs.length; if (Math.floor(w.a / s) !== Math.floor(a0 / s)) sfx.hitmark(); // a click each time a peg passes
    if (w.v < 0.15) wheelResult(); }
  // once spun it stays standing, lights flashing, until a new wheel replaces it
}
// the door on from a cleared set is held shut while the Wheel is on (applyVote); walking up to it and pressing E opens it, forfeiting the wheel
let doorHeld = null;
function heldDoor() { if (!doorHeld) return null; const nxt = RUN[clearedN]; return doorHeld.doors.find((d) => d.to === nxt) || null; }
function doorNear() { const d = heldDoor(); return d && Math.hypot(player.pos.x - (d.box.x0 + d.box.x1) / 2, player.pos.z - (d.box.z0 + d.box.z1) / 2) < CFG.wheel.doorReach ? d : null; }
function tryDoor() { if (state !== 'play' || !doorNear() || (wheel && wheel.state === 'spin')) return; const r = doorHeld; doorHeld = null;
  if (wheel && wheel.state !== 'done') { announce('WHEEL FORFEITED!'); sfx.boo(); } wheelLeave(); openNext(r); sfx.door(); }
function wheelLeave() { if (wheel) { wheel.closed = true; if (wheel.state !== 'done') { wheel.state = 'done'; wheel.doneT = gt; } $('wheelp').hidden = true; } } // the next set starts: an unspun wheel can no longer be spun
function wheelSwarm(r) { if (active !== r) return; announce('ENEMY SWARM!'); for (let i = 0; i < CFG.wheel.swarm; i++) { const a = Math.random() * 6.283; spawnEnemy(Math.random() < 0.6 ? 'crawler' : 'grunt', r.cx + Math.cos(a) * (r.hx - 3), r.cz + Math.sin(a) * (r.hz - 3)); } }
function chickenify(e) { // Chicken Round: every enemy is a giant exploding chicken; the body stays (hidden) as its hitbox
  for (const p of e.list) { if (p.plane) p.plane.visible = false; if (p.skel) { p.skel.parent.remove(p.skel); p.skel = null; } } glowsOff(e);
  const s = new T.Sprite(new T.SpriteMaterial({ map: chickTex[0] || null, color: chickTex[0] ? 0xffffff : 0xfff0c0, alphaTest: 0.3 })); s.scale.set(CFG.wheel.chickenSize, CFG.wheel.chickenSize, 1); s.position.y = CFG.wheel.chickenSize / 2;
  e.root.add(s); e.chicken = s; e.def = Object.assign({}, e.def, { hp: e.def.hp * CFG.wheel.chickenHp }); e.speed *= CFG.wheel.chickenSpeed;
}
function chickenPop(e) { const p = e.root.position.clone().setY(0.8); scene.remove(e.root); sfx.cluck(0.8); explode(p, CFG.wheel.chickenBlast);
  for (let k = 0; k < 30; k++) emit(GIBS, p.x, p.y, p.z, (Math.random() - 0.5) * 9, 2 + Math.random() * 6, (Math.random() - 0.5) * 9, 0.05 + Math.random() * 0.05, _c.setRGB(0.95, 0.93, 0.88), 0); }
function prizePop(e) { const p = e.root.position, W = CFG.wheel, c = _v.set(p.x, p.y + 1.2 * e.scale, p.z).clone(); confettiAt(c, W.confetti); sfx.ding(); sparks(c, 20, 0xffd040);
  for (let i = 0; i < W.cashN; i++) cashOut(c); if (Math.random() < W.prizeDrop) dropPickup(p.x, p.z); }
const cash = []; // prize money thrown out of a Prize Explosion kill: it lands, bobs and blinks out; walk over it to bank it
function cashOut(p) { const B = CFG.bonus, kinds = Object.keys(B.weight); let x = Math.random() * kinds.reduce((a, k) => a + B.weight[k], 0), kind = kinds[0]; for (const k of kinds) if ((x -= B.weight[k]) < 0) { kind = k; break; }
  const m = PROPT.bonus[kind] ? propSprite(PROPT.bonus[kind], kind === 'gem' ? 0.7 : 0.85) : new T.Mesh(new T.BoxGeometry(0.5, 0.25, 0.35), new T.MeshBasicMaterial({ color: 0x40c040 })); m.position.copy(p); scene.add(m);
  const a = Math.random() * 6.283, s = 2 + Math.random() * 3; cash.push({ m, kind, v: new T.Vector3(Math.cos(a) * s, 4 + Math.random() * 3, Math.sin(a) * s), t: CFG.wheel.cashLife }); }
function updateCash(dt) {
  for (let i = cash.length - 1; i >= 0; i--) { const c = cash[i], m = c.m, fy = floorAt(m.position.x, m.position.z) + 0.45; c.t -= dt;
    if (c.v) { c.v.y -= 18 * dt; m.position.addScaledVector(c.v, dt); if (m.position.y <= fy) { m.position.y = fy; c.v = null; } } else m.position.y = fy + Math.sin(gt * 5 + i) * 0.08;
    m.visible = c.t > 1.5 || Math.sin(gt * 30) > 0;
    if (!c.v) cashGlint(c, dt);
    const got = !c.v && Math.hypot(player.pos.x - m.position.x, player.pos.z - m.position.z) < 1.3 && Math.abs(fy - player.pos.y) < 1.5;
    if (got || c.t <= 0) { scene.remove(m); cash.splice(i, 1); if (got) { const v = CFG.bonus.value[c.kind]; score += v; addCash(v); pop('+$' + v, c.kind === 'gem' ? '#80e0ff' : '#ffd040'); sfx.kaching(); } } }
}
Object.assign(VO_KEY, { 'the wheel of fate!': 'wheel_intro', 'bonus health': 'wheel_health', 'double speed': 'wheel_speed', 'double damage': 'wheel_damage', 'pistol only': 'wheel_pistol', 'no health drops': 'wheel_nohealth', 'fast enemies': 'wheel_fast', 'enemy swarm': 'wheel_swarm', 'chicken round!': 'wheel_chicken', 'low health': 'wheel_low', 'prize explosion!': 'wheel_prizes' }); // the announcer's call per outcome (assets/wheelaudio.js)
function wheelEnd() { // the set is over: what the wheel gave wears off and the wheel goes
  Object.assign(WHEEL, { speed: 1, dmg: 1, fast: 1, pistol: false, noHealth: false, chicken: false, prizes: false, swarmAt: null }); $('wheelp').hidden = true;
  if (wheel && wheel.spinSrc) { wheel.spinSrc.stop(); wheel.spinSrc = null; } // the wheel itself stays standing where it dropped
}
