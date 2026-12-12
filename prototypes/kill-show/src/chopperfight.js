/* PROTOTYPE - NOT FOR PRODUCTION */
// Big Chopper's boss fight (a set with "boss": "chopper", e.g. BIG CHOPPER'S COOKOFF in assets/levels.js). A few seconds after the set's final wave is dead
// he bursts out of the top of the cake with fireworks and flying cake, then stays up there and cycles his attacks:
// Attack 1, aimed flame (twice), then Attack 2, a wind-up and a mega wall of fire swept once round the arena that the player has to outrun.
// He takes damage from hitscan guns, nails and explosions (src/combat.js calls chopperHit / chopperBlast); the set is not cleared until he is dead.
'use strict';
const CH = { r: null, rig: null, hp: 0, dead: false, up: false, startAt: 0, step: 0, stepT: 0, hit: null, flashT: 0, cake: [], chunks: [], fall: 0, beat: 0 };
const CH_SEQ = ['fire', 'rest', 'fire', 'rest', 'windup', 'sweep', 'rest'];
const cakeTex = (() => { const c = document.createElement('canvas'); c.width = c.height = 32; const g = c.getContext('2d'); g.fillStyle = '#f4c8d4'; g.beginPath(); g.arc(16, 16, 13, 0, 7); g.fill(); g.fillStyle = '#fff4e8'; g.beginPath(); g.arc(12, 11, 6, 0, 7); g.fill(); g.fillStyle = '#d02040'; g.beginPath(); g.arc(20, 19, 3, 0, 7); g.fill(); return new T.CanvasTexture(c); })();
function chopperHolds(r) { return r.lay.boss === 'chopper' && !CH.dead; } // the set waits for him
function chopperStart(r) {
  if (r.lay.boss !== 'chopper' || CH.r === r) return; const C = CFG.chopper; CH.r = r; CH.hp = C.hp; CH.dead = false; CH.up = false; CH.startAt = 0; CH.step = -1;
  if (!CH.rig) { CH.rig = makeChopper(C.scale, { sweep: C.sweep, unlit: true, sink: true }); if (!CH.rig) return; scene.add(CH.rig.root);
    CH.hit = new T.Mesh(new T.BoxGeometry(0.62, 0.5, 0.6), new T.MeshBasicMaterial({ visible: false })); CH.hit.position.y = 0.22; CH.hit.userData.chopper = true; CH.rig.root.add(CH.hit); } // the hitbox covers his upper body: the rest is in the cake
  CH.rig.root.position.set(r.cx, chopperTop(r) + 0.05 * C.scale, r.cz); CH.rig.root.visible = false;
}
function chopperTop(r) { const c = (r.lay.items || []).find((i) => i[0] === 'model' && i[3] === 'cake'); return (c ? c[4] ?? 2 : 2) * CFG.chopper.waist; } // his waist: the top tier of the cake, his legs hidden inside it
function chopperTargets(t) { if (CH.rig && CH.up && !CH.dead) t.push(CH.hit); return t; }
function chopperHit(dmg, p) {
  if (!CH.up || CH.dead || !CH.rig) return; CH.hp -= dmg; CH.flashT = 0.08; sparks(p, 6, 0xff3020); if (tick(CH, 'pain', 0.5)) sfx.epain(); audHit(); if (STATS) STATS.hits++;
  if (CH.hp <= 0) chopperDie();
}
function chopperBlast(p, R) { if (!CH.up || CH.dead) return; const c = CH.rig.root.position, d = p.distanceTo(c); if (d < R + 1.2 * CFG.chopper.scale * 0.5) chopperHit(Math.max(10, 80 * (1 - d / (R + 2))), c); }
function chopperDie() {
  CH.dead = true; CH.rig.set('die'); $('bossfill').style.width = '0%'; setTimeout(() => { $('bossbar').hidden = true; }, 1500);
  announce("BIG CHOPPER'S BEEN CHOPPED!"); say('Big Chopper is done! Somebody call the health inspector!', true); sfx.roar2(); sfx.applause(); sfx.cheer();
  crumbleCake(CH.r); CH.rig.opts.sink = false; CH.fall = 0; chopperDropGun();
  addScore(CFG.chopper.score, 'BIG CHOPPER'); confettiBurst(); pyro(CH.r); killFlash(CH.rig.root.position, true); explode(CH.rig.root.position.clone().setY(CH.rig.root.position.y + 0.5), 1.4);
}
function chopperEmerge() {
  const r = CH.r, top = chopperTop(r); CH.up = true; CH.upAt = gt; CH.otT = 0; CH.rig.root.visible = true; CH.rig.set('emerge'); CH.step = -1; CH.stepT = gt + 1.6;
  $('bossbar').hidden = false; $('bossbar').querySelector('span').textContent = 'BIG CHOPPER'; $('bossfill').style.width = '100%';
  announce("BIG CHOPPER'S CRAZY COOKOFF!"); say("Ladies and gentlemen, he's the head chef, he's the meat sweats, he's... Big Chopper!", true); sfx.boom(); sfx.roar2(); sfx.applause(); shake = Math.max(shake, 0.6);
  pyro(r); confettiBurst(); // fireworks off the mortars, confetti from the rigging, and cake everywhere
  for (let k = 0; k < 10; k++) setTimeout(() => { const a = Math.random() * 6.283, h = 9 + Math.random() * 5; sparks(new T.Vector3(r.cx + Math.cos(a) * 8, h, r.cz + Math.sin(a) * 8), 40, [0xff4040, 0xffd040, 0x40c0ff, 0xff60ff][k % 4]); sfx.whoosh(); }, k * 160);
  for (let k = 0; k < 70; k++) { const s = new T.Sprite(new T.SpriteMaterial({ map: cakeTex, transparent: true })), sz = 0.3 + Math.random() * 0.6, a = Math.random() * 6.283, v = 4 + Math.random() * 10;
    s.scale.set(sz, sz, 1); s.position.set(r.cx + Math.cos(a), top + 0.5, r.cz + Math.sin(a)); scene.add(s); CH.cake.push({ s, v: new T.Vector3(Math.cos(a) * v, 6 + Math.random() * 10, Math.sin(a) * v), t: 8 + Math.random() * 4, sz }); }
}
// the cake falls apart when he dies: its model and colliders go, chunks of it fly out and stay on the floor (the Wheel of Fate lands there next)
function crumbleCake(r) { const K = r && r.cake; if (!K) return; r.cake = null; scene.remove(K.o);
  for (let i = K.w0; i < K.w1; i++) Object.assign(walls[i], { x0: 1e9, x1: 1e9, z0: 1e9, z1: 1e9 });
  for (let i = K.m0; i < K.m1; i++) { const m = wallMeshes[i]; m.position.y -= 1e4; m.updateMatrixWorld(true); }
  const mesh = K.o.children[0], mat = mesh.material, R = new T.Box3().setFromObject(K.o).getSize(new T.Vector3()).x / 2, c = K.o.position;
  for (let k = 0; k < CFG.chopper.crumbs; k++) { const sz = 0.25 + Math.random() * 0.6, m = new T.Mesh(new T.IcosahedronGeometry(sz, 0), mat), a = Math.random() * 6.283, d = Math.random() * R, v = 2 + Math.random() * 7;
    m.position.set(c.x + Math.cos(a) * d, c.y + Math.random() * K.h, c.z + Math.sin(a) * d); m.rotation.set(Math.random() * 6, Math.random() * 6, 0); scene.add(m);
    CH.chunks.push({ m, v: new T.Vector3(Math.cos(a) * v, 3 + Math.random() * 6, Math.sin(a) * v), sz: sz * 0.6, spin: Math.random() * 8 }); }
  for (let k = 0; k < 40; k++) { const s = new T.Sprite(new T.SpriteMaterial({ map: cakeTex, transparent: true })), sz = 0.3 + Math.random() * 0.5, a = Math.random() * 6.283, v = 3 + Math.random() * 8;
    s.scale.set(sz, sz, 1); s.position.set(c.x + Math.cos(a) * R * 0.5, c.y + Math.random() * K.h, c.z + Math.sin(a) * R * 0.5); scene.add(s); CH.cake.push({ s, v: new T.Vector3(Math.cos(a) * v, 4 + Math.random() * 8, Math.sin(a) * v), t: 8 + Math.random() * 4, sz }); }
  sfx.boom(); shake = Math.max(shake, 0.5); }
// he lets go of the flamethrower: it drops to the floor and lies flat
function chopperDropGun() { if (!CH.rig) return; const g = CH.rig.gun, q0 = g.getWorldQuaternion(new T.Quaternion()), f = new T.Vector3(0, 0, 1).applyQuaternion(q0); scene.attach(g);
  const qF = new T.Quaternion().setFromEuler(new T.Euler(0, Math.atan2(f.x, f.z), 0)); g.quaternion.copy(qF); g.updateMatrixWorld(true); const lift = g.position.y - new T.Box3().setFromObject(g).min.y; g.quaternion.copy(q0);
  CH.gun = { g, q0, qF, lift, v: 0, k: 0 }; }
function chopperUpdate(dt) {
  if (CH.gun && CH.gun.k < 1) { const D = CH.gun, p = D.g.position, f = floorAt(p.x, p.z) + D.lift; D.v += 22 * dt; p.y = Math.max(f, p.y - D.v * dt); D.k = Math.min(1, D.k + dt * 1.5); D.g.quaternion.slerpQuaternions(D.q0, D.qF, D.k); }
  for (const c of CH.chunks) { if (!c.v) continue; const p = c.m.position; c.v.y -= 22 * dt; p.addScaledVector(c.v, dt); c.m.rotation.x += c.spin * dt;
    const f = floorAt(p.x, p.z) + c.sz; if (p.y < f) { p.y = f; c.v.multiplyScalar(0.3); c.v.y = Math.abs(c.v.y) > 2 ? -c.v.y : 0; c.spin *= 0.4; if (c.v.lengthSq() < 0.5) c.v = null; } } // chunks settle and stay
  for (let i = CH.cake.length - 1; i >= 0; i--) { const c = CH.cake[i], p = c.s.position; c.t -= dt; if (c.t <= 0) { scene.remove(c.s); CH.cake.splice(i, 1); continue; }
    if (c.v.lengthSq() > 0.01) { c.v.y -= 22 * dt; p.addScaledVector(c.v, dt); const f = floorAt(p.x, p.z) + c.sz / 2; if (p.y < f) { p.y = f; c.v.multiplyScalar(0.25); c.v.y = Math.abs(c.v.y) > 2 ? -c.v.y : 0; if (c.v.lengthSq() < 0.5) c.v.set(0, 0, 0); } }
    if (c.t < 1) c.s.material.opacity = c.t; }
  if (!CH.r || !CH.rig) return; const r = CH.r, C = CFG.chopper, rig = CH.rig;
  if (!CH.up && !CH.dead) { if (active !== r) return; if (!CH.startAt && r.wave >= r.waves && !enemies.length && !(r.q && r.q.length)) CH.startAt = gt + C.delay; if (CH.startAt && gt >= CH.startAt) chopperEmerge(); return; } // he bursts out once the final wave is dead
  if (CH.flashT > 0) { CH.flashT -= dt; rig.gun.material.color.setHex(CH.flashT > 0 ? 0xff7060 : 0xe0dcd8); }
  rig.aimAt(new T.Vector3(player.pos.x, player.pos.y + 1, player.pos.z)); { const stp = RETRO_STEP(); CH.acc = (CH.acc || 0) + dt; if (!stp || CH.acc >= stp) { rig.update(CH.acc); CH.acc = 0; } } // poses step at the retro frame rate
  if (CH.dead && CH.jet) { if (CH.jet.m) CH.jet.m.visible = false; CH.wall.forEach((m) => (m.visible = false)); }
  if (CH.dead) { const p = rig.root.position, f = floorAt(p.x, p.z) + C.lie; if (p.y > f) { CH.fall += 22 * dt; p.y = Math.max(f, p.y - CH.fall * dt); } return; } // he drops to the floor with the cake gone
  if (gt - CH.upAt > C.overtime && gt >= CH.otT) { // overtime: a long fight sends in gingerbread bombers now and then
    if (!CH.otT) { announce('OVERTIME! GINGERBREAD RUSH!'); say("He's taking too long, folks! Release the gingerbread!", true); }
    CH.otT = gt + C.otGap[0] + Math.random() * (C.otGap[1] - C.otGap[0]); const n = C.otN[0] + Math.floor(Math.random() * (C.otN[1] - C.otN[0] + 1)); for (let k = 0; k < n; k++) r.q.push('ginger'); r.spawnT = 0; }
  if (gt - CH.upAt > C.overtime && gt >= CH.otT) { // overtime: a long fight sends in gingerbread bombers now and then
    if (!CH.otT) { announce('OVERTIME! GINGERBREAD RUSH!'); say("He's taking too long, folks! Release the gingerbread!", true); }
    CH.otT = gt + C.otGap[0] + Math.random() * (C.otGap[1] - C.otGap[0]); const n = C.otN[0] + Math.floor(Math.random() * (C.otN[1] - C.otN[0] + 1)); for (let k = 0; k < n; k++) r.q.push('ginger'); r.spawnT = 0; }
  $('bossfill').style.width = (Math.max(0, CH.hp / C.hp) * 100).toFixed(1) + '%';
  // the attack cycle
  if (gt >= CH.stepT) { CH.step = (CH.step + 1) % CH_SEQ.length; const m = CH_SEQ[CH.step]; CH.stepT = gt + (m === 'fire' ? C.fire : m === 'rest' ? C.rest : m === 'windup' ? C.windup : Math.PI * 2 / C.sweep);
    if (m === 'windup') { rig.set('idle'); announce('MEGA WALL OF FIRE!'); say('Run! Run like the soufflé depends on it!', true); sfx.roar2(); }
    else rig.set(m === 'rest' ? 'idle' : m); }
  const mz = rig.muzzle(), fw = rig.forward(), sweep = CH_SEQ[CH.step] === 'sweep', FV2 = CFG.firevol; // his fire: a volumetric jet (aimed) or a row of fires along the floor (the mega wall)
  if (!CH.jet) { CH.jet = jetMake(C.width * FV2.bossJetW, C.range, FV2.boss); CH.wall = []; }
  if (rig.firing && !sweep) jetOn(CH.jet, 0.1); jetStep(CH.jet, dt, mz, fw);
  if (rig.firing && sweep && !CH.wall.length) CH.wall.push(fireVol(0, 0, 0, FV2.bossWallW, C.wallH * FV2.bossWallH, null, false, C.range)); // one long box: a wall of fire
  CH.wall.forEach((m) => { m.visible = rig.firing && sweep; if (!m.visible) return; const yaw = Math.atan2(fw.x, fw.z), d = C.wallFrom + C.range / 2; m.rotation.y = yaw; m.position.set(r.cx + Math.sin(yaw) * d, floorAt(r.cx, r.cz), r.cz + Math.cos(yaw) * d); });
  if (!rig.firing) return;
  if (tick(CH, 'fsnd', 0.45)) sfx.hzflame(0.8);
  const pc = _v.set(player.pos.x, player.pos.y + 1, player.pos.z);
  if (sweep) { // the mega wall: a sheet of fire along the floor from the cake out to the walls, at his bearing
    const yaw = Math.atan2(fw.x, fw.z), ca = Math.sin(yaw), cz = Math.cos(yaw);
    const dx = player.pos.x - r.cx, dz = player.pos.z - r.cz, d = Math.hypot(dx, dz), da = Math.abs(Math.atan2(Math.sin(Math.atan2(dx, dz) - yaw), Math.cos(Math.atan2(dx, dz) - yaw)));
    if (d > C.wallFrom && da < C.wallHalf + 0.8 / Math.max(1, d) && player.pos.y < C.wallH && tick(CH, 'burn', 0.2)) { hurt(C.wallDmg, rig.root.position); sfx.hzflame(); }
  } else { // the aimed stream: a widening cone from the muzzle, stopped by walls
    const rel = pc.clone().sub(mz), along = rel.dot(fw), off = rel.clone().addScaledVector(fw, -along).length();
    if (along > 0 && along < C.range && off < C.width * (0.4 + along / C.range) && tick(CH, 'burn', 0.2)) { CH.ray = CH.ray || new T.Raycaster(); CH.ray.set(mz, rel.clone().normalize()); CH.ray.near = 1.5; CH.ray.far = rel.length();
      if (!CH.ray.intersectObjects(wallMeshes, false).length) hurt(C.dmg, rig.root.position); }
  }
}
