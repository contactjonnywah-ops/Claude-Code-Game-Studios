/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- movement: dash, jump pads, combo speed ----------
// Dash (Shift / pad A): a short burst in the move direction with a moment of invulnerability, on a cooldown.
let dashCd = 0, dashT = 0, iframeT = 0; const dashV = new T.Vector3();
function tryDash() {
  if (state !== 'play' || player.dead || dashCd > 0) return; const M = CFG.move;
  const f = (keys.KeyW ? 1 : 0) - (keys.KeyS ? 1 : 0) - pad.y - tch.y, s = (keys.KeyD ? 1 : 0) - (keys.KeyA ? 1 : 0) + pad.x + tch.x;
  dashV.set(s, 0, -f); if (dashV.lengthSq() < 0.01) dashV.set(0, 0, -1); dashV.normalize().applyAxisAngle(_v2.set(0, 1, 0), player.yaw).multiplyScalar(M.dashSpeed);
  dashT = M.dashTime; dashCd = M.dashCd; dashAt = gt; iframeT = M.dashIframes; fovPunch = Math.max(fovPunch, -0.6); sfx.whoosh(); shake = Math.max(shake, 0.05);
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
  if (frenzyOn) g *= 1.5; g *= styleMul();
  if (e && onCamera(e)) { g *= 2; pop('ON CAMERA!', '#ff4040'); crowdHype(0.4); }
  audience = Math.min(100, audience + g);
}
// The meter holds while you are landing hits with decent aim. It drains when you are not: faster standing still, running
// around without shooting, or spraying and missing. Between waves, with nothing to fight, it holds.
let audHitT = -99, audShotT = -99; const audShots = [];
// hit marker: four ticks round the crosshair flash white on a hit, big and red on a kill, gold on a headshot, with a tick / thunk
const hitEl = document.createElement('div'); hitEl.setAttribute('aria-hidden', 'true');
hitEl.style.cssText = 'position:fixed;left:50%;top:50%;width:34px;height:34px;margin:-17px 0 0 -17px;pointer-events:none;z-index:11;opacity:0;color:#fff;filter:drop-shadow(0 0 1px #000)';
hitEl.innerHTML = '<svg viewBox="0 0 34 34" width="34" height="34" stroke="currentColor" stroke-width="3" stroke-linecap="square"><path d="M4 4l7 7M30 4l-7 7M4 30l7-7M30 30l-7-7"/></svg>';
document.body.appendChild(hitEl);
let killMarkEnd = 0;
function hitMark(kind) {
  const kill = kind === 'kill' || kind === 'head', J = CFG.juice, now = performance.now();
  if (!kill && now < killMarkEnd) return; // a plain hit never covers a kill marker still showing
  if (kill) killMarkEnd = now + J.killMarkMs;
  hitEl.style.color = kind === 'head' ? '#ffd23a' : kill ? '#ff3030' : '#fff';
  hitEl.animate([{ opacity: 1, transform: `scale(${kill ? 1.5 : 1.1})` }, { opacity: 0, transform: 'scale(1)' }], { duration: kill ? J.killMarkMs : J.markMs, easing: 'ease-out' });
  if (kill) sfx.killmark(); else sfx.hitmark();
}
function audHit() { audHitT = gt; hitMark('hit'); }
function audShot(hit) { audShotT = gt; audShots.push(hit ? 1 : 0); if (audShots.length > CFG.audience.accN) audShots.shift(); if (hit) audHit(); }
const audAcc = () => (audShots.length < 6 ? 1 : audShots.reduce((a, b) => a + b, 0) / audShots.length);
function audDrain() { // meter loss per second right now
  const A = CFG.audience; if (!enemies.some((e) => !e.dead && !(e.wait > 0))) return 0;
  const acc = audAcc(); if (gt - audHitT < A.engageT && acc >= A.minAcc) return 0; // in the fight: no drain
  return A.decay + (player.vel.length() < 1 ? A.camp : gt - audShotT > A.engageT ? A.roam : 0) + (acc < A.minAcc ? A.miss : 0);
}
function updateAudience(dt) {
  if (state !== 'play' || !active || bonus) return; const A = CFG.audience;
  audience = Math.max(0, audience - audDrain() * dt);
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
  if (modelIn('drone', drone, 1.5, 0.68, null)) { body.visible = lens.visible = glass.visible = false; for (const r of drone.rotors) r.visible = false; drone.tally.position.set(0.25, 0.3, 0.45); } // the 3D drone (faces +z like the lens); the red tally light stays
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

// ---------- style rank: every kill is scored for how you made it ----------
// Air, slide and dash kills, long shots, point-blank, heads, gibs, glory kills and switching guns all earn style; the same
// trick twice in a row earns less. Style drains, faster at high rank, and getting hit knocks it down. The rank multiplies score.
const RANKS = [['D', 'DULL', '#8a8a8a'], ['C', 'CUTE', '#6ad0ff'], ['B', 'BLOODY', '#ff5050'], ['A', 'AWESOME', '#ffb000'], ['S', 'SAVAGE', '#ff40ff'], ['SS', 'SADISTIC', '#ff2020'], ['SSS', 'SICK SICK SICK', '#ffffff']];
let styleP = 0, styleRank = 0, dashAt = -9, lastKillW = -1, styleGlory = false; const styleRecent = [];
const styleEl = document.createElement('div'); styleEl.id = 'style'; styleEl.setAttribute('aria-hidden', 'true');
styleEl.style.cssText = 'position:fixed;right:22px;top:34%;text-align:right;font:900 64px Impact,sans-serif;text-shadow:0 4px 0 #000;pointer-events:none;z-index:9;transition:transform .12s';
styleEl.innerHTML = '<div id="styleL"></div><div id="styleW" style="font-size:18px;letter-spacing:3px"></div><div style="width:160px;height:6px;background:#0008;margin:6px 0 0 auto"><i id="styleB" style="display:block;height:100%;width:0"></i></div>';
document.body.appendChild(styleEl);
const styleMul = () => CFG.style.mul[styleRank];
function styleKill(how, e) {
  const S = CFG.style, tags = [], p = e ? e.root.position : player.pos, d = Math.hypot(p.x - player.pos.x, p.z - player.pos.z);
  if (player.pos.y - floorAt(player.pos.x, player.pos.z) > S.airH) tags.push('air');
  if (slideT > 0) tags.push('slide'); if (gt - dashAt < S.dashWin) tags.push('dash');
  if (d > S.longR) tags.push('long'); else if (d < S.closeR && player.w !== 0 && !styleGlory) tags.push('close');
  if (styleGlory) tags.push('glory'); else if (how === 'head') tags.push('head'); else if (how === 'boom') tags.push('gib'); else if (how === 'burn') tags.push('burn');
  if (lastKillW >= 0 && player.w !== lastKillW) tags.push('swap'); lastKillW = player.w; styleGlory = false;
  let g = S.kill; for (const t of tags) g += S.tag[t] * S.repeat ** styleRecent.filter((x) => x === t).length;
  styleRecent.push(...tags); while (styleRecent.length > S.memory) styleRecent.shift();
  if (tags.length) pop(tags.map((t) => S.name[t]).join(' + '), RANKS[styleRank][2]);
  addStyle(g);
}
function addStyle(g) {
  styleP = Math.max(0, styleP + g); let r = 0; CFG.style.at.forEach((v, i) => { if (styleP >= v) r = i; });
  if (r > styleRank) { announce(RANKS[r][1] + '!'); sfx.cheer(); crowdHype(0.5); styleEl.style.transform = 'scale(1.35)'; setTimeout(() => (styleEl.style.transform = ''), 140); RUNSTAT.rank = Math.max(RUNSTAT.rank || 0, r); }
  styleRank = r;
}
function styleHurt(d) { addStyle(-d * CFG.style.hurt); }
function updateStyle(dt) {
  const S = CFG.style, live = state === 'play' && !!active && !bonus;
  if (live) addStyle(-(S.decay + styleRank * S.decayPerRank) * dt);
  styleEl.style.visibility = live && styleP > 0.5 ? 'visible' : 'hidden'; if (!live) return;
  const [L, W, c] = RANKS[styleRank], lo = S.at[styleRank], hi = S.at[styleRank + 1] || lo + 200;
  $('styleL').textContent = L; $('styleL').style.color = c; $('styleW').textContent = W; $('styleW').style.color = c;
  $('styleB').style.width = Math.min(100, (styleP - lo) / (hi - lo) * 100).toFixed(0) + '%'; $('styleB').style.background = c;
}

function updateJuice(dt) { updateFx3(dt); updateStyle(dt); updateDressing(); updateSpectacle(dt); updateMove(dt); updateAudience(dt); updateDrone(dt); }
