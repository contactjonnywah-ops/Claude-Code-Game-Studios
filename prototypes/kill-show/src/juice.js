/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- movement: dash, jump pads, combo speed ----------
// Dash (Shift / pad A): a short burst in the move direction with a moment of invulnerability, on a cooldown.
let dashCd = 0, dashT = 0, iframeT = 0; const dashV = new T.Vector3();
function tryDash() {
  if (state !== 'play' || player.dead || dashCd > 0) return; const M = CFG.move;
  const f = (keys.KeyW ? 1 : 0) - (keys.KeyS ? 1 : 0) - pad.y - tch.y, s = (keys.KeyD ? 1 : 0) - (keys.KeyA ? 1 : 0) + pad.x + tch.x;
  dashV.set(s, 0, -f); if (dashV.lengthSq() < 0.01) dashV.set(0, 0, -1); dashV.normalize().applyAxisAngle(_v2.set(0, 1, 0), player.yaw).multiplyScalar(M.dashSpeed);
  dashT = M.dashTime; dashCd = M.dashCd; iframeT = M.dashIframes; fovPunch = Math.max(fovPunch, -0.6); sfx.whoosh(); shake = Math.max(shake, 0.05);
}
const comboSpeed = () => 1 + Math.min(combo, 8) * CFG.move.comboSpeed; // the hotter the streak, the faster you move
// Jump pads: a glowing plate at the foot of each tall ledge throws you up onto it.
const padGeo = new T.CylinderGeometry(0.9, 1, 0.12, 20), padMat = new T.MeshBasicMaterial({ color: 0x40ffb0 }), padRingGeo = new T.RingGeometry(0.95, 1.25, 24);
const jumpPads = [];
for (const r of rooms) {
  const tall = r.plats.filter((q) => q.h >= 1.2 && (q.x1 - q.x0) * (q.z1 - q.z0) > 6).slice(0, CFG.move.padsPerSet);
  for (const q of tall) {
    const cx = (q.x0 + q.x1) / 2, cz = (q.z0 + q.z1) / 2, dx = r.cx - cx, dz = r.cz - cz; // step out from the ledge toward the middle of the set
    const ax = Math.abs(dx) / ((q.x1 - q.x0) / 2 + 0.01), az = Math.abs(dz) / ((q.z1 - q.z0) / 2 + 0.01), out = 1.6;
    const px = ax > az ? (dx > 0 ? q.x1 + out : q.x0 - out) : Math.max(q.x0 + 1, Math.min(q.x1 - 1, cx)), pz = ax > az ? Math.max(q.z0 + 1, Math.min(q.z1 - 1, cz)) : (dz > 0 ? q.z1 + out : q.z0 - out);
    if (floorAt(px, pz) > 0.05) continue; // must sit on the set floor
    const m = new T.Mesh(padGeo, padMat); m.position.set(px, 0.06, pz); scene.add(m);
    const ring = new T.Mesh(padRingGeo, new T.MeshBasicMaterial({ color: 0x40ffb0, transparent: true, opacity: 0.6, side: T.DoubleSide, depthWrite: false })); ring.rotation.x = -Math.PI / 2; ring.position.set(px, 0.14, pz); scene.add(ring);
    jumpPads.push({ x: px, z: pz, h: q.h, tx: cx, tz: cz, ring, cd: 0 });
  }
}
function updateMove(dt) {
  dashCd = Math.max(0, dashCd - dt); iframeT = Math.max(0, iframeT - dt);
  dashT = Math.max(0, dashT - dt); // updatePlayer drives the body along dashV while it runs
  const onFloor = player.pos.y - floorAt(player.pos.x, player.pos.z) < 0.05;
  for (const p of jumpPads) { p.cd = Math.max(0, p.cd - dt); const pu = 1 + Math.sin(gt * 6) * 0.15; p.ring.scale.set(pu, pu, 1);
    if (onFloor && p.cd <= 0 && Math.hypot(player.pos.x - p.x, player.pos.z - p.z) < 1 && !player.dead) { // launch: enough to clear the ledge, carried over its edge
      p.cd = 0.6; player.pos.y += 0.06; player.vy = Math.sqrt(2 * gravity() * (p.h + 1.3)); const dx = p.tx - p.x, dz = p.tz - p.z, L = Math.hypot(dx, dz) || 1;
      dashV.set(dx / L, 0, dz / L).multiplyScalar(CFG.move.padPush); dashT = 0.45; sfx.whoosh(); sfx.zap(); } }
  const el = $('dashbar'); if (el) el.style.width = ((1 - dashCd / CFG.move.dashCd) * 100).toFixed(0) + '%';
}

// ---------- juice: hit-stop, kill-cam ----------
let stopEnd = 0;
function hitStop(ms) { stopEnd = Math.max(stopEnd, performance.now() + ms); } // the world freezes for a beat on a big hit
function killCam() { slowEnd = performance.now() + CFG.juice.killCamMs; fovPunch = 1; } // last enemy of a set: slow motion
const timeScale = () => { const n = performance.now(); return n < stopEnd ? 0.02 : n < slowEnd ? CFG.aggro.slow : 1; };

// ---------- audience meter: style keeps the network happy; camping and one-gun play bore it ----------
let audience = CFG.audience.start; const lastGuns = [];
function audienceKill(how, e) {
  const A = CFG.audience; let g = A.kill + (how === 'head' ? A.head : how === 'boom' ? A.gib : 0) + (how === 'glory' ? A.glory : 0);
  lastGuns.push(player.w); if (lastGuns.length > 4) lastGuns.shift();
  if (lastGuns.length === 4 && lastGuns.every((w) => w === player.w)) { g *= A.samePenalty; if (Math.random() < 0.15) pop('THE AUDIENCE IS BORED', '#a0a0a0'); }
  if (frenzyOn) g *= 1.5;
  if (e && onCamera(e)) { g *= 2; pop('ON CAMERA!', '#ff4040'); crowdHype(0.4); }
  audience = Math.min(100, audience + g);
}
function updateAudience(dt) {
  if (state !== 'play' || !active || bonus) return; const A = CFG.audience;
  audience = Math.max(0, audience - (A.decay + (player.vel.length() < 1 ? A.camp : 0)) * dt); // standing still is boring TV
  const el = $('aud'); if (el) { el.style.width = audience.toFixed(0) + '%'; el.style.background = audience < A.low ? '#ff3020' : audience > A.high ? '#40ff60' : '#ffc040'; }
}
function audienceVerdict(r) { // at each set start the network reacts to the audience
  const A = CFG.audience; r.hot = false;
  if (audience < A.low) { r.waves += 1; setTimeout(() => announce('RATINGS TANKING! THE NETWORK SENDS MORE!'), 1800); sfx.boo(); }
  else if (audience > A.high) { r.hot = true; setTimeout(() => announce('RATINGS THROUGH THE ROOF! SCORE x' + A.hotMul + '!'), 1800); sfx.cheer(); }
}

// ---------- camera drone: a floating TV camera follows you; kills in its shot count double ----------
const drone = new T.Group(); {
  const body = new T.Mesh(new T.BoxGeometry(0.6, 0.45, 0.8), new T.MeshLambertMaterial({ color: 0x2a2d33 })); drone.add(body);
  const lens = new T.Mesh(new T.CylinderGeometry(0.17, 0.22, 0.35, 12), new T.MeshLambertMaterial({ color: 0x111111 })); lens.rotation.x = Math.PI / 2; lens.position.z = 0.55; drone.add(lens);
  const glass = new T.Mesh(new T.CircleGeometry(0.15, 12), new T.MeshBasicMaterial({ color: 0x3060ff })); glass.position.z = 0.73; drone.add(glass);
  drone.tally = new T.Mesh(new T.SphereGeometry(0.07, 8, 6), new T.MeshBasicMaterial({ color: 0xff2020 })); drone.tally.position.set(0.22, 0.27, 0.3); drone.add(drone.tally);
  for (const s of [-1, 1]) { const rotor = new T.Mesh(new T.BoxGeometry(0.9, 0.03, 0.08), new T.MeshBasicMaterial({ color: 0x888888 })); rotor.position.set(s * 0.45, 0.3, -0.1); drone.add(rotor); (drone.rotors = drone.rotors || []).push(rotor); }
  drone.visible = false; scene.add(drone);
}
const droneFwd = new T.Vector3();
function updateDrone(dt) {
  const on = state === 'play' && !!active; drone.visible = on; if (!on) return;
  const a = gt * CFG.juice.droneOrbit, R = CFG.juice.droneDist, tx = player.pos.x + Math.cos(a) * R, tz = player.pos.z + Math.sin(a) * R; // circles you, keeping its distance
  const lx = Math.max(active.cx - active.hx + 1.5, Math.min(active.cx + active.hx - 1.5, tx)), lz = Math.max(active.cz - active.hz + 1.5, Math.min(active.cz + active.hz - 1.5, tz));
  const k = Math.min(1, dt * 2); drone.position.x += (lx - drone.position.x) * k; drone.position.z += (lz - drone.position.z) * k; drone.position.y = 3.4 + Math.sin(gt * 2) * 0.15;
  drone.lookAt(player.pos.x, player.pos.y + 1.2, player.pos.z); droneFwd.set(0, 0, 1).applyQuaternion(drone.quaternion);
  for (const r of drone.rotors) r.rotation.y += dt * 40; drone.tally.visible = Math.sin(gt * 8) > -0.3;
}
function onCamera(e) { if (!drone.visible) return false; _v.copy(e.root.position).setY(e.root.position.y + 1).sub(drone.position); const d = _v.length(); return d < CFG.juice.droneRange && _v.dot(droneFwd) / d > Math.cos(CFG.juice.droneFov); }

function updateJuice(dt) { updateDressing(); updateSpectacle(dt); updateMove(dt); updateAudience(dt); updateDrone(dt); }
