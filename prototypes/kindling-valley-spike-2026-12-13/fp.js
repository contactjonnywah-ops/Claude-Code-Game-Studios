// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does the starting point feel good: waking on your plot, felling a tree, cutting logs and snapping up a wall and a hearth before the first rain comes in?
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
const FP_START = { x: 0, z: 1.2, yaw: 0 }; // by the bedroll: the game sets it from the valley's seed

/** The player's capsule in the current world: made on first use, again after a reset swaps the world. */
function fpBody() {
  if (fp.ctrlWorld !== world) { fp.ctrl = world.createCharacterController(0.02); fp.ctrlWorld = world; fp.ctrl.enableAutostep(tune.fpStepHeight, 0.15, false); fp.ctrl.enableSnapToGround(0.25); fp.ctrl.setApplyImpulsesToDynamicBodies(false); /* you shove only what is light enough (fpStep), never a fallen trunk */ fp.ctrl.setMaxSlopeClimbAngle(50 * Math.PI / 180); }
  if (fp.rb && world.getRigidBody(fp.rb.handle) === null) fp.rb = null;
  if (!fp.rb) {
    const p = fp.pos || { x: FP_START.x, y: 0, z: FP_START.z };
    const hh = Math.max(0.05, (tune.fpEyeHeight + 0.1) / 2 - tune.fpRadius);
    fp.rb = world.createRigidBody(RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(p.x, p.y + hh + tune.fpRadius + 0.02, p.z));
    fp.col = world.createCollider(RAPIER.ColliderDesc.capsule(hh, tune.fpRadius).setFriction(0).setSolverGroups(0x00010000) /* the controller stops you at things; the solver never shoves them (fpStep nudges only the light) */, fp.rb);
    fp.hh = hh;
  }
  return fp.rb;
}
function fpDrop() { fp.stick = null; if (fp.rb && world.getRigidBody(fp.rb.handle)) world.removeRigidBody(fp.rb); fp.rb = null; fp.col = null; }
/** Into first person: the game is always seen through your eyes. */
function fpEnter() {
  fp.on = true;
  if (!fp.pos) { fp.yaw = FP_START.yaw; fp.pitch = -0.08; }
  fpBody(); camera.fov = tune.fpFov; camera.updateProjectionMatrix();
}
/** Moves you (the capsule) to x, z facing yaw: waking at the bedroll. */
function fpTeleport(x, z, yaw) {
  const rb = fpBody(), y = (typeof groundAt === 'function' ? groundAt(x, z) : 0) + fp.hh + tune.fpRadius + 0.05;
  rb.setTranslation({ x, y, z }, true); rb.setNextKinematicTranslation({ x, y, z });
  fp.yaw = yaw; fp.pitch = -0.1; fp.vy = 0;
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
  // walking into a loose piece light enough (under fpPushMax) nudges it along; anything heavier just stops you
  for (let i = 0, n = fp.ctrl.numComputedCollisions(); i < n; i++) {
    const hit = fp.ctrl.computedCollision(i), o = hit && hit.collider && hit.collider.parent();
    if (!o || !o.isDynamic() || o.mass() > tune.fpPushMax) continue;
    const l = Math.hypot(mx, mz); if (l < 1e-6) continue;
    const J = o.mass() * tune.fpPushSpeed * (1 - o.mass() / tune.fpPushMax);
    o.applyImpulse({ x: mx / l * J, y: 0, z: mz / l * J }, true);
  }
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

// ---- The tool in your hands ----------------------------------------------------------------------
/** The tools you hold: axe, pick, spade and the builder's mallet, each drawn from a few shapes, swung the same way. */
function fpBuildView() {
  const g = new THREE.Group(); // rolls to the swing's angle
  const arm = new THREE.Group(); g.add(arm); // turns through the swing
  const tilt = new THREE.Group(); arm.add(tilt); // raised at rest, level in the cut
  const wood = new THREE.MeshStandardMaterial({ color: 0x9a6a3c, roughness: 0.6 }), steel = new THREE.MeshStandardMaterial({ color: 0x6d737b, roughness: 0.35, metalness: 0.8 }), edge = new THREE.MeshStandardMaterial({ color: 0xd9dde2, roughness: 0.25, metalness: 0.9 });
  const darkWood = new THREE.MeshStandardMaterial({ color: 0x6b4526, roughness: 0.7 }), wrap = new THREE.MeshStandardMaterial({ color: 0x8a3b2a, roughness: 0.9 });
  const handle = (len, r0, r1, mat) => { const h = new THREE.Mesh(new THREE.CylinderGeometry(r0, r1, len, 10), mat || wood); h.rotation.x = Math.PI / 2; h.position.set(0, 0, -0.24 - len / 2); return h; };
  const tools = {};
  { // the axe: a wedge head, thick at the eye and thin at the edge, edge leading the swing (toward -x)
    const t = new THREE.Group(); t.add(handle(0.62, 0.014, 0.018));
    const sh = new THREE.Shape(); sh.moveTo(0.03, -0.035); sh.lineTo(-0.05, -0.05); sh.quadraticCurveTo(-0.13, -0.075, -0.15, -0.1); sh.lineTo(-0.15, 0.06); sh.quadraticCurveTo(-0.12, 0.03, -0.05, 0.03); sh.lineTo(0.03, 0.035); sh.closePath();
    const hg = new THREE.ExtrudeGeometry(sh, { depth: 0.03, bevelEnabled: true, bevelThickness: 0.006, bevelSize: 0.004, bevelSegments: 1 }); hg.translate(0, 0, -0.015);
    const head = new THREE.Mesh(hg, steel); head.rotation.x = -Math.PI / 2; head.position.set(0, 0, -0.86); t.add(head);
    const bit = new THREE.Mesh(new THREE.BoxGeometry(0.012, 0.016, 0.16), edge); bit.position.set(-0.152, 0, -0.84); t.add(bit);
    tools.axe = t;
  }
  { // the pick: a curved two-pointed head across the handle's end
    const t = new THREE.Group(); t.add(handle(0.62, 0.015, 0.019));
    const curve = new THREE.QuadraticBezierCurve3(new THREE.Vector3(-0.2, 0, -0.78), new THREE.Vector3(0, 0, -0.9), new THREE.Vector3(0.2, 0, -0.78));
    const head = new THREE.Mesh(new THREE.TubeGeometry(curve, 12, 0.017, 6, false), steel); t.add(head);
    for (const sgn of [-1, 1]) { const tip = new THREE.Mesh(new THREE.ConeGeometry(0.017, 0.07, 6), edge); tip.position.set(sgn * 0.225, 0, -0.765); tip.rotation.z = sgn * Math.PI / 2 + sgn * 0.35; t.add(tip); }
    const collar = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.045, 0.06), steel); collar.position.set(0, 0, -0.87); t.add(collar);
    tools.pick = t;
  }
  { // the spade: a long handle with a grip, a dished blade
    const t = new THREE.Group(); t.add(handle(0.7, 0.014, 0.016));
    const grip = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.022, 0.022), darkWood); grip.position.set(0, 0, -0.25); t.add(grip);
    const blade = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.11, 0.22, 12, 1, true, -0.9, 1.8), steel); blade.material.side = THREE.DoubleSide;
    blade.rotation.x = Math.PI / 2; blade.position.set(0, -0.08, -1.0); t.add(blade);
    // a spadeful of soil, heaped in the blade's dish: shown while the spade holds one
    const load = new THREE.Mesh(new THREE.IcosahedronGeometry(1, 1), new THREE.MeshStandardMaterial({ color: 0x6e4f33, roughness: 1, flatShading: true }));
    load.position.set(0, -0.12, -1.0); load.visible = false; t.add(load); t.userData.load = load;
    tools.shovel = t;
  }
  { // the mallet you build with: a round wooden head, a wrapped grip
    const t = new THREE.Group(); t.add(handle(0.46, 0.014, 0.017));
    const g2 = new THREE.Mesh(new THREE.CylinderGeometry(0.019, 0.019, 0.12, 8), wrap); g2.rotation.x = Math.PI / 2; g2.position.set(0, 0, -0.3); t.add(g2);
    const head = new THREE.Mesh(new THREE.CylinderGeometry(0.055, 0.055, 0.16, 12), darkWood); head.rotation.z = Math.PI / 2; head.position.set(0, 0, -0.72); t.add(head);
    t.scale.setScalar(0.62); t.position.set(0.07, -0.09, -0.14); // smaller and lower than the axe, so it does not hide the piece you place
    tools.build = t;
  }
  for (const k in tools) {
    tilt.add(tools[k]);
    tools[k].traverse(m => { if (!m.isMesh) return; m.castShadow = false; m.renderOrder = 20; m.material = m.material.clone(); m.material.depthTest = false; m.material.depthWrite = false; m.material.transparent = true; }); // drawn last of all: the ground and water are see-through materials, drawn after every solid one, and would paint over a tool drawn with them
  }
  g.position.set(TOUCH ? -0.02 : 0.1, -0.24, 0); g.scale.setScalar(0.78); // a little smaller in the view than life, so the work stays in sight
  camera.add(g); if (!camera.parent) scene3.add(camera);
  fp.view = g; fp.arm = arm; fp.tilt = tilt; fp.tools = tools;
}
/** Start a swing. Its plane is the tool's: the axe at the blade's tilt, the pick and spade straight down. */
function fpSwing() { if (fp.swing >= 0) return; fp.swing = 0; fp.hitDone = false; fp.swingDeg = toolAngle(); noise(0.16, 'bandpass', 700, 0.12, 1.5, 1400); }
/** Animate the held tool; at the middle of the swing it lands at the centre of the view. */
function fpAnimate(dt) {
  if (!fp.view) fpBuildView();
  const id = heldTool(), show = fp.on && scene === 'play' && !!id;
  fp.view.visible = show;
  for (const k in fp.tools) fp.tools[k].visible = k === id;
  { // the soil on the spade grows with what it holds
    const L = fp.tools.shovel.userData.load, f = typeof state !== 'undefined' && state && state.load > 0 ? Math.cbrt(state.load / tune.spadeLoad) : 0;
    L.visible = f > 0; if (f > 0) L.scale.set(0.085 * f, 0.05 * f, 0.1 * f);
  }
  if (!show) { fp.swing = -1; return; }
  const target = (fp.swing >= 0 ? fp.swingDeg : toolAngle()) * Math.PI / 180;
  fp.roll += (target - fp.roll) * Math.min(1, dt * 14); fp.view.rotation.z = fp.roll;
  // the swing: wind up to the side, sweep through the middle, follow through, come back to rest
  const rest = -0.3, wind = -1.05, through = 0.4; // turning about the arm's up: negative is off to the right
  let a = rest, k = 1; // k: how far the tool is raised from its swing plane
  if (fp.swing >= 0) {
    fp.swing += dt / tune.fpSwingTime; const s = fp.swing;
    if (s < 0.3) { a = rest + (wind - rest) * Math.sin(s / 0.3 * Math.PI / 2); k = 1 - s / 0.3; }
    else if (s < 0.5) { const u = (s - 0.3) / 0.2; a = wind + (through - wind) * u * u; k = 0; }
    else if (s < 1) { const u = (1 - Math.cos((s - 0.5) / 0.5 * Math.PI)) / 2; a = through + (rest - through) * u; k = u; }
    else { fp.swing = -1; a = rest; }
    if (!fp.hitDone && s >= 0.45) { fp.hitDone = true; swingLands(fp.swingDeg); }
  }
  fp.arm.rotation.y = a; fp.tilt.rotation.x = 0.5 * k;
}
