// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does breaking a smooth solid by cutting new vertices in at the point of impact, more and further with more force, look and behave like real fracture, without the blocky look of voxels?
// Date: 2026-12-13
'use strict';
// First person: you stand in the room as a capsule moved by Rapier's character controller (it slides
// along walls, steps up low edges, stands on the dirt and on solids, and shoves loose pieces aside).
// The mouse looks; WASD walks. The tool works at the centre of the view. With the Axe you hold one:
// a click swings it, and the blade is tilted to the swing's angle (the wheel or X turns it), so the
// plane the axe sweeps through is the plane it cuts. The cut lands when the blade reaches the
// middle of the swing, and only within fpReach of the eye.

const fp = { on: false, rb: null, col: null, ctrl: null, ctrlWorld: null, pos: null, yaw: 0, pitch: 0, vy: 0, swing: -1, hitDone: false, view: null, roll: 0 };
// the walk stick on a touch screen: a thumb put down in the lower left sets its centre there, and
// pushing away from that centre walks that way, faster the further it goes, running near the rim
const FP_STICK = { x: 200, y: 470, zone: { x1: 520, y0: 250, y1: 610 } };
const FP_START = { x: 5.0, z: -5.35, yaw: -0.12 }; // facing the tree, a step out of reach

/** The player's capsule in the current world: made on first use, again after a reset swaps the world. */
function fpBody() {
  if (fp.ctrlWorld !== world) { fp.ctrl = world.createCharacterController(0.02); fp.ctrlWorld = world; fp.ctrl.enableAutostep(tune.fpStepHeight, 0.15, false); fp.ctrl.enableSnapToGround(0.25); fp.ctrl.setApplyImpulsesToDynamicBodies(true); fp.ctrl.setMaxSlopeClimbAngle(50 * Math.PI / 180); }
  if (fp.rb && world.getRigidBody(fp.rb.handle) === null) fp.rb = null;
  if (!fp.rb) {
    const p = fp.pos || { x: FP_START.x, y: 0, z: FP_START.z };
    const hh = Math.max(0.05, (tune.fpEyeHeight + 0.1) / 2 - tune.fpRadius);
    fp.rb = world.createRigidBody(RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(p.x, p.y + hh + tune.fpRadius + 0.02, p.z));
    fp.col = world.createCollider(RAPIER.ColliderDesc.capsule(hh, tune.fpRadius).setFriction(0), fp.rb);
    fp.hh = hh;
  }
  return fp.rb;
}
function fpDrop() { fp.stick = null; if (fp.rb && world.getRigidBody(fp.rb.handle)) world.removeRigidBody(fp.rb); fp.rb = null; fp.col = null; }
/** Turn first person on or off. Entering puts you where you last stood (in front of the tree the first time). */
function fpToggle() {
  fp.on = !fp.on;
  if (fp.on) {
    if (!fp.pos) { fp.yaw = FP_START.yaw; fp.pitch = -0.08; }
    fpBody(); tool = TOOLS.findIndex(t => t.id === 'axe'); camera.fov = tune.fpFov;
    if (canvas.requestPointerLock && !params.get('manual')) try { canvas.requestPointerLock(); } catch (e) { /* the next click asks again */ }
  } else {
    const t = fp.rb ? fp.rb.translation() : null;
    if (t) { fp.pos = { x: t.x, y: t.y - fp.hh - tune.fpRadius - 0.02, z: t.z }; Object.assign(cam, { tx: t.x - Math.sin(fp.yaw) * 2, ty: 1, tz: t.z - Math.cos(fp.yaw) * 2, yaw: fp.yaw, dist: 6, pitch: 0.35 }); }
    fpDrop(); camera.fov = 50; fp.swing = -1;
    if (document.pointerLockElement === canvas) document.exitPointerLock();
  }
  const hint = document.getElementById('hint');
  if (!fp.hint) fp.hint = hint.textContent;
  hint.textContent = fp.on ? 'Mouse looks (Esc frees it; right-drag looks too) · WASD walk, Shift run · click swings · wheel or X tilts the blade · C leaves' : fp.hint;
  camera.updateProjectionMatrix(); panelDirty = true;
}
/** After a reset: back in front of the tree. After an undo: the restored world holds the capsule it had then. */
function fpAfterWorld(saved) {
  fp.rb = saved ? world.getRigidBody(saved.rb) : null; fp.col = saved ? world.getCollider(saved.col) : null;
  if (!fp.on && fp.rb) fpDrop();
}
function fpReset() { fp.rb = null; fp.col = null; fp.pos = null; fp.yaw = FP_START.yaw; fp.pitch = -0.08; }
function fpSave() { return fp.rb ? { rb: fp.rb.handle, col: fp.col.handle } : null; }

/** One step of walking: WASD along the view's level directions, gravity, the controller's slide. */
function fpStep(dt) {
  if (!fp.on) return;
  const rb = fpBody();
  let fx = 0, fz = 0;
  if (down.has('KeyW')) fz -= 1; if (down.has('KeyS')) fz += 1; if (down.has('KeyA')) fx -= 1; if (down.has('KeyD')) fx += 1;
  let l = Math.hypot(fx, fz) || 1, sp = (down.has('ShiftLeft') || down.has('ShiftRight') ? tune.fpRunSpeed : tune.fpWalkSpeed) * dt / l;
  if (fp.stick && !fx && !fz) { // the stick: up walks forward; how far it is pushed sets the pace
    const m = Math.hypot(fp.stick.x, fp.stick.y);
    if (m > 0.12) { fx = fp.stick.x / m; fz = fp.stick.y / m; sp = (m > tune.fpStickRun ? tune.fpRunSpeed : tune.fpWalkSpeed * Math.min(1, m / tune.fpStickRun)) * dt; }
  }
  const s = Math.sin(fp.yaw), c = Math.cos(fp.yaw);
  const mx = (fx * c + fz * s) * sp, mz = (-fx * s + fz * c) * sp;
  fp.vy = fp.grounded ? -0.5 : Math.max(-20, fp.vy - tune.gravity * dt);
  fp.ctrl.computeColliderMovement(fp.col, { x: mx, y: fp.vy * dt, z: mz }, undefined, undefined, c2 => { const m = colMap.get(c2.handle); return !(m && m.leaf); });
  const mv = fp.ctrl.computedMovement(), t = rb.translation();
  fp.grounded = fp.ctrl.computedGrounded();
  const nx = Math.max(ROOM.x0 + tune.fpRadius, Math.min(ROOM.x1 - tune.fpRadius, t.x + mv.x)), nz = Math.max(ROOM.z0 + tune.fpRadius, Math.min(ROOM.z1 - tune.fpRadius, t.z + mv.z));
  rb.setNextKinematicTranslation({ x: nx, y: Math.max(fp.hh + tune.fpRadius - 0.3, t.y + mv.y), z: nz });
}
/** A touch that starts in the stick's corner becomes the stick; returns whether it took the touch. */
function fpStickStart(id, p) {
  if (!fp.on || fp.stick || p.x > FP_STICK.zone.x1 || p.y < FP_STICK.zone.y0 || p.y > FP_STICK.zone.y1) return false;
  fp.stick = { id, x0: p.x, y0: p.y, x: 0, y: 0 }; return true;
}
function fpStickMove(id, p) {
  if (!fp.stick || fp.stick.id !== id) return false;
  const R = tune.fpStickRadius; let dx = p.x - fp.stick.x0, dy = p.y - fp.stick.y0; const l = Math.hypot(dx, dy);
  if (l > R) { dx *= R / l; dy *= R / l; }
  fp.stick.x = dx / R; fp.stick.y = dy / R; return true;
}
function fpStickEnd(id) { if (!fp.stick || fp.stick.id !== id) return false; fp.stick = null; return true; }
/** The stick on the HUD: its ring and knob where the thumb is, a faint ring where to put it otherwise. */
function fpDrawStick(ctx) {
  const R = tune.fpStickRadius, s = fp.stick, cx = s ? s.x0 : FP_STICK.x, cy = s ? s.y0 : FP_STICK.y;
  ctx.save(); ctx.lineWidth = 3;
  ctx.fillStyle = s ? 'rgba(29,34,40,0.18)' : 'rgba(29,34,40,0.08)'; ctx.strokeStyle = s ? 'rgba(255,255,255,0.85)' : 'rgba(255,255,255,0.5)';
  ctx.beginPath(); ctx.arc(cx, cy, R, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
  if (s && Math.hypot(s.x, s.y) > tune.fpStickRun) { ctx.strokeStyle = 'rgba(31,95,191,0.9)'; ctx.beginPath(); ctx.arc(cx, cy, R, 0, Math.PI * 2); ctx.stroke(); }
  ctx.fillStyle = 'rgba(255,255,255,0.9)'; ctx.beginPath(); ctx.arc(cx + (s ? s.x * R : 0), cy + (s ? s.y * R : 0), R * 0.38, 0, Math.PI * 2); ctx.fill();
  if (!s) { ctx.fillStyle = 'rgba(29,34,40,0.55)'; ctx.font = '600 20px system-ui, sans-serif'; ctx.textAlign = 'center'; ctx.fillText('Walk', cx, cy + 7); }
  ctx.restore();
}
/** The eye: the top of the capsule. */
function fpEye() {
  const t = fp.rb ? fp.rb.translation() : { x: FP_START.x, y: fp.hh || 0.8, z: FP_START.z };
  return [t.x, t.y - (fp.hh + tune.fpRadius + 0.02) + tune.fpEyeHeight, t.z];
}
function fpLook(dx, dy) { fp.yaw -= dx * tune.fpLookSpeed; fp.pitch = Math.max(-1.45, Math.min(1.45, fp.pitch - dy * tune.fpLookSpeed)); }
function fpPlaceCamera() {
  const e = fpEye(); camera.position.set(e[0], e[1], e[2]);
  camera.rotation.set(fp.pitch, fp.yaw, 0, 'YXZ');
  if (Math.abs(camera.fov - tune.fpFov) > 0.01) { camera.fov = tune.fpFov; camera.updateProjectionMatrix(); }
}

// ---- The axe in your hands -----------------------------------------------------------------------
/** The axe you hold: a hickory handle and a steel head, its blade flat in the plane it swings through. */
function fpBuildView() {
  const g = new THREE.Group(); // rolls to the swing's angle
  const arm = new THREE.Group(); g.add(arm); // turns through the swing
  const tilt = new THREE.Group(); arm.add(tilt); // raised at rest, level in the cut
  const wood = new THREE.MeshStandardMaterial({ color: 0x9a6a3c, roughness: 0.6 }), steel = new THREE.MeshStandardMaterial({ color: 0x6d737b, roughness: 0.35, metalness: 0.8 }), edge = new THREE.MeshStandardMaterial({ color: 0xd9dde2, roughness: 0.25, metalness: 0.9 });
  const handle = new THREE.Mesh(new THREE.CylinderGeometry(0.014, 0.018, 0.62, 10), wood); handle.rotation.x = Math.PI / 2; handle.position.set(0, 0, -0.55); tilt.add(handle);
  // the head: a wedge, thick at the eye and thin at the edge, edge leading the swing (toward -x)
  const sh = new THREE.Shape(); sh.moveTo(0.03, -0.035); sh.lineTo(-0.05, -0.05); sh.quadraticCurveTo(-0.13, -0.075, -0.15, -0.1); sh.lineTo(-0.15, 0.06); sh.quadraticCurveTo(-0.12, 0.03, -0.05, 0.03); sh.lineTo(0.03, 0.035); sh.closePath();
  const headGeo = new THREE.ExtrudeGeometry(sh, { depth: 0.03, bevelEnabled: true, bevelThickness: 0.006, bevelSize: 0.004, bevelSegments: 1 });
  headGeo.translate(0, 0, -0.015);
  const head = new THREE.Mesh(headGeo, steel); head.rotation.x = -Math.PI / 2; head.position.set(0, 0, -0.86); tilt.add(head);
  const bit = new THREE.Mesh(new THREE.BoxGeometry(0.012, 0.016, 0.16), edge); bit.position.set(-0.152, 0, -0.84); tilt.add(bit);
  // drawn over the room, handle first, so the blade never sinks into what it is about to hit
  [handle, head, bit].forEach((m, i) => { m.castShadow = false; m.renderOrder = 20 + i; m.material.depthTest = false; m.material.depthWrite = false; });
  g.position.set(TOUCH ? -0.08 : 0.04, -0.25, 0); // a touch screen's wider panel covers more of the right
  camera.add(g); if (!camera.parent) scene3.add(camera);
  fp.view = g; fp.arm = arm; fp.tilt = tilt;
}
/** Start a swing (a click with the Axe). The blade's tilt is the swing angle at that moment. */
function fpSwing() { if (fp.swing >= 0) return; fp.swing = 0; fp.hitDone = false; fp.swingDeg = tune.axeAngle; noise(0.16, 'bandpass', 700, 0.12, 1.5, 1400); }
/** Animate the held axe; at the middle of the swing the cut lands at the centre of the view. */
function fpAnimate(dt) {
  if (!fp.view) fpBuildView();
  const show = fp.on && TOOLS[tool].id === 'axe' && scene === 'play';
  fp.view.visible = show;
  if (!show) { fp.swing = -1; return; }
  const target = (fp.swing >= 0 ? fp.swingDeg : tune.axeAngle) * Math.PI / 180;
  fp.roll += (target - fp.roll) * Math.min(1, dt * 14); fp.view.rotation.z = fp.roll;
  // the swing: wind up to the side, sweep through the middle, follow through, come back to rest
  const rest = -0.3, wind = -1.05, through = 0.4; // turning about the arm's up: negative is off to the right
  let a = rest, k = 1; // k: how far the axe is raised from its swing plane
  if (fp.swing >= 0) {
    fp.swing += dt / tune.fpSwingTime; const s = fp.swing;
    if (s < 0.3) { a = rest + (wind - rest) * Math.sin(s / 0.3 * Math.PI / 2); k = 1 - s / 0.3; }
    else if (s < 0.5) { const u = (s - 0.3) / 0.2; a = wind + (through - wind) * u * u; k = 0; }
    else if (s < 1) { const u = (1 - Math.cos((s - 0.5) / 0.5 * Math.PI)) / 2; a = through + (rest - through) * u; k = u; }
    else { fp.swing = -1; a = rest; }
    if (!fp.hitDone && s >= 0.45) { fp.hitDone = true; useTool(W / 2, H / 2, true, fp.swingDeg); }
  }
  fp.arm.rotation.y = a; fp.tilt.rotation.x = 0.5 * k;
}
