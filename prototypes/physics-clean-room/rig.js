// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does breaking a smooth solid by cutting new vertices in at the point of impact, more and further with more force, look and behave like real fracture, without the blocky look of voxels?
// Date: 2026-12-12
'use strict';
/*
 * The pipe rig: a clear hopper on legs, a pipe down from its floor, a stop valve, then a header that splits three
 * ways to a line jet, a spray head and a ring nozzle.
 *
 * The water in the hopper is the room's own water: particles, held by its walls and floor like the basin's. At the
 * hopper's floor the pipe takes them in. Inside the pipes the water is a flow model, not particles (a pipe is
 * narrower than a particle): the head is the height of the water standing over the valve, the valve and the
 * outlets lose head as K v^2 / 2g and C_d A sqrt(2 g h), and the flow follows a change over rigPipeLag (the water
 * in the pipe must speed up or slow down). Out of the outlets it leaves as drops, each carrying its share of the
 * water; a drop flies, slows in the air, pushes what it hits and lands as sheet water where it falls (or as a
 * particle in deep water). The water is counted all the way: hopper, pipe, air, ground.
 *
 * Reads the room's globals at call time: THREE, RAPIER, scene3, world, grains, tune, rng, STEP.
 */
const RIG = {
  x: -8.0, z: 5.5,        // the hopper's centre
  top: 2.9, bot: 1.9,     // its rim and its floor, inside
  at: 0.75, ab: 0.2,      // its inside half width at the rim and at the floor
  wall: 0.04,             // the glass, drawn and as a collider for solids
  hold: 0.14,             // how thick the walls are to the water (thin walls let a particle through)
  pipeY: 1.2,             // the run's centre line
  rMain: 0.06, rBranch: 0.04,
  valveX: -7.3, manX: -6.6, endX: -5.4,
  zs: [4.4, 5.5, 6.6],    // the branches: line, spray, ring
};
const RIG_OUT = ['Line', 'Spray', 'Circle'];
const rig = {
  valveOpen: 0, Vu: 0, Vd: 0, Q: 0, Qout: 0, head: 0, hm: 0, hopperV: 0, hopperY: RIG.bot, feed: false, feedAcc: 0,
  acc: [0, 0, 0], q: [0, 0, 0], v: 0, phi: 0, landed: 0, solids: [], look: null,
  // drops in the air
  n: 0, MAX: 9000, dx: null, dy: null, dz: null, dvx: null, dvy: null, dvz: null, dvol: null, dk: null, dage: null,
};
rig.dx = new Float32Array(rig.MAX); rig.dy = new Float32Array(rig.MAX); rig.dz = new Float32Array(rig.MAX);
rig.dvx = new Float32Array(rig.MAX); rig.dvy = new Float32Array(rig.MAX); rig.dvz = new Float32Array(rig.MAX);
rig.dvol = new Float32Array(rig.MAX); rig.dk = new Uint8Array(rig.MAX); rig.dage = new Uint16Array(rig.MAX);
const landAcc = new Map(); // drops falling into deep water, by cell, until they make a particle

// ---- Shape ---------------------------------------------------------------------------------------------
const rigK = () => (RIG.at - RIG.ab) / (RIG.top - RIG.bot);
/** The hopper's inside half width at height y. */
function rigHalf(y) { return RIG.ab + rigK() * Math.max(0, Math.min(RIG.top - RIG.bot, y - RIG.bot)); }
/** Water volume (m^3) the hopper holds up to height s over its floor: the square frustum's. */
function rigVolAt(s) { const k = rigK(), a = RIG.ab; return 4 * (a * a * s + a * k * s * s + k * k * s * s * s / 3); }
function rigLevel(V) { let lo = 0, hi = (RIG.top - RIG.bot) * 1.5; for (let i = 0; i < 30; i++) { const m = (lo + hi) / 2; if (rigVolAt(m) < V) lo = m; else hi = m; } return (lo + hi) / 2; }
/** Whether x, y, z is inside the hopper (its water stays particles there: no sheet). */
function inHopper(x, y, z) { if (y < RIG.bot - 0.05 || y > RIG.top + 0.4) return false; const w = rigHalf(y) + 0.03; return Math.abs(x - RIG.x) < w && Math.abs(z - RIG.z) < w; }
const pipeArea = r => Math.PI * r * r;
const RIG_UP_LEN = (RIG.bot - RIG.pipeY) + (RIG.valveX - RIG.x);   // floor to valve
const RIG_CAP_UP = RIG_UP_LEN * pipeArea(RIG.rMain);
const RIG_CAP_RUN = (RIG.valveX - RIG.x) * pipeArea(RIG.rMain);      // the level part of it, before the valve
const RIG_CAP_DOWN = ((RIG.manX - RIG.valveX) + (RIG.zs[2] - RIG.zs[0])) * pipeArea(RIG.rMain) + 3 * (RIG.endX - RIG.manX) * pipeArea(RIG.rBranch);
/** Each outlet: where its water leaves, which way, and what kind. */
function rigOutlets() {
  const y = RIG.pipeY, e = RIG.endX, up = 8 * Math.PI / 180, dn = -40 * Math.PI / 180;
  return [
    { p: [e + 0.14, y, RIG.zs[0]], d: [Math.cos(up), Math.sin(up), 0], A: Math.PI * (tune.rigLineDiameter / 2) ** 2, cd: tune.rigLineCd, drop: tune.rigLineDrop / 1000 },
    { p: [e + 0.12 + 0.05 * Math.cos(dn), y - 0.02 + 0.05 * Math.sin(dn), RIG.zs[1]], d: [Math.cos(dn), Math.sin(dn), 0], A: tune.rigSprayArea, cd: tune.rigSprayCd, drop: tune.rigSprayDrop / 1000 },
    { p: [e + 0.06, y - 0.24, RIG.zs[2]], d: [0, -1, 0], A: tune.rigCircleArea, cd: tune.rigCircleCd, drop: tune.rigCircleDrop / 1000 },
  ];
}

// ---- Solids: one list of oriented boxes, for the physics and for the water ------------------------------------
function rigBox(c, ax, half, hold) { // centre, three unit axes, half sizes; hold: half sizes the water sees
  const h = hold || half, pl = [], lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
  for (let k = 0; k < 3; k++) for (const s of [1, -1]) { const n = ax[k].map(v => v * s); pl.push(n[0], n[1], n[2], n[0] * c[0] + n[1] * c[1] + n[2] * c[2] + h[k]); }
  for (const a of [-1, 1]) for (const b of [-1, 1]) for (const d of [-1, 1]) for (let i = 0; i < 3; i++) {
    const v = c[i] + a * h[0] * ax[0][i] + b * h[1] * ax[1][i] + d * h[2] * ax[2][i]; if (v < lo[i]) lo[i] = v; if (v > hi[i]) hi[i] = v;
  }
  return { c, ax, half, water: { pl: new Float32Array(pl), lo, hi, body: null } };
}
const AX = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
function buildRigSolids() {
  const R = RIG, out = [], H = R.top - R.bot, sl = Math.hypot(H, R.at - R.ab), c = H / sl, s = (R.at - R.ab) / sl;
  // the four sloping walls: along the slope, through the wall, across; reaching a little under the floor
  for (const [sx, sz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
    const out_ = [sx, 0, sz], along = [sx * s, c, sz * s], nrm = [sx * c, -s, sz * c];
    const across = [along[1] * nrm[2] - along[2] * nrm[1], along[2] * nrm[0] - along[0] * nrm[2], along[0] * nrm[1] - along[1] * nrm[0]]; // right-handed, so it is a turn
    const mid = R.ab + (R.at - R.ab) / 2, cy = R.bot + H / 2;
    const make = t => { const ce = [R.x + out_[0] * mid + nrm[0] * t / 2, cy + nrm[1] * t / 2, R.z + out_[2] * mid + nrm[2] * t / 2]; return ce; };
    const b = rigBox(make(R.wall), [along, nrm, across], [sl / 2 + 0.06, R.wall / 2, R.at + R.wall], null);
    const w = rigBox(make(R.hold), [along, nrm, across], [sl / 2 + 0.12, R.hold / 2, R.at + R.hold], null);
    b.water = w.water; out.push(b);
  }
  // the floor, the throat the pipe takes the water from
  { const b = rigBox([R.x, R.bot - R.wall / 2, R.z], AX, [R.ab + 0.08, R.wall / 2, R.ab + 0.08]); b.water = rigBox([R.x, R.bot - R.hold / 2, R.z], AX, [R.ab + 0.12, R.hold / 2, R.ab + 0.12]).water; out.push(b); }
  // legs, the pipes (square to the water), the valve body and stands
  const leg = R.at + 0.07;
  for (const [a, b] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) out.push(rigBox([R.x + a * leg, R.top / 2, R.z + b * leg], AX, [0.035, R.top / 2, 0.035]));
  const rm = R.rMain, rb = R.rBranch, y = R.pipeY;
  out.push(rigBox([R.x, (R.bot + y) / 2, R.z], AX, [rm, (R.bot - y) / 2, rm]));
  out.push(rigBox([(R.x + R.manX) / 2, y, R.z], AX, [(R.manX - R.x) / 2, rm, rm]));
  out.push(rigBox([R.manX, y, (R.zs[0] + R.zs[2]) / 2], AX, [rm, rm, (R.zs[2] - R.zs[0]) / 2 + rm]));
  for (const z of R.zs) out.push(rigBox([(R.manX + R.endX) / 2, y, z], AX, [(R.endX - R.manX) / 2, rb, rb]));
  out.push(rigBox([R.valveX, y, R.z], AX, [0.09, 0.1, 0.1]));
  for (const z of R.zs) out.push(rigBox([R.endX - 0.15, (y - rb) / 2, z], AX, [0.025, (y - rb) / 2, 0.025]));
  out.push(rigBox([R.manX, (y - rm) / 2, R.z], AX, [0.03, (y - rm) / 2, 0.03]));
  rig.solids = out;
  return out;
}
/** The rig's colliders for solids, added with the room's fixed() (tag 'rig'). */
function addRigColliders(fixed) {
  const q = new THREE.Quaternion(), m = new THREE.Matrix4();
  for (const b of buildRigSolids()) {
    m.makeBasis(new THREE.Vector3(...b.ax[0]), new THREE.Vector3(...b.ax[1]), new THREE.Vector3(...b.ax[2])); q.setFromRotationMatrix(m);
    fixed(RAPIER.ColliderDesc.cuboid(b.half[0], b.half[1], b.half[2]).setTranslation(b.c[0], b.c[1], b.c[2]).setRotation({ x: q.x, y: q.y, z: q.z, w: q.w }), 'rig');
  }
}
/** The rig's shapes as the water sees them (static: no body). */
function rigWaterSolids() { return rig.solids.map(b => b.water); }

// ---- Start: an empty pipe, the hopper filled to rigFill, the valve as configured -----------------------------
function resetRig() {
  Object.assign(rig, { valveOpen: tune.rigValve, Vu: 0, Vd: 0, Q: 0, Qout: 0, head: 0, hm: 0, feed: false, feedAcc: 0, acc: [0, 0, 0], q: [0, 0, 0], v: 0, n: 0, landed: 0 });
  landAcc.clear();
  grains.noFilm = inHopper;
  const R = RIG, PD = grains.PD, PR = grains.PR, top = R.bot + rigLevel(rigVolAt(R.top - R.bot) * tune.rigFill);
  for (let y = R.bot + PR; y < top; y += PD) {
    const w = rigHalf(y) - PR * 0.9; if (w <= 0) continue;
    const n = Math.max(1, Math.floor(2 * w / PD) + 1), o = (2 * w - (n - 1) * PD) / 2;
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) grains.addP(R.x - w + o + i * PD + (rng() - 0.5) * 0.002, y, R.z - w + o + j * PD + (rng() - 0.5) * 0.002, 0, 0, 0, 0);
  }
}
function rigSnapshot() { return { s: { valveOpen: rig.valveOpen, Vu: rig.Vu, Vd: rig.Vd, Q: rig.Q, feed: rig.feed } }; }
function rigRestore(snap) { if (!snap) return; Object.assign(rig, snap.s); rig.n = 0; rig.acc = [0, 0, 0]; landAcc.clear(); }

// ---- One step -------------------------------------------------------------------------------------------
function rigStep(dt) {
  const R = RIG, G = grains, PD = G.PD, PR = G.PR, PVOL = G.PVOL, g = tune.gravity;
  // the wheel turns toward where the valve is set
  const vt = tune.rigValve, vs = dt / tune.rigValveTurn; rig.valveOpen += Math.max(-vs, Math.min(vs, vt - rig.valveOpen));
  // the hopper: its water, and what the pipe takes in at its floor (as much as the pipe has room for)
  let n = 0;
  for (let i = G.np - 1; i >= 0; i--) {
    if (G.ph[i]) continue;
    const x = G.px[i], y = G.py[i], z = G.pz[i]; if (!inHopper(x, y, z)) continue;
    if (y < R.bot + PR + PD && Math.abs(x - R.x) < R.ab + PR * 0.5 && Math.abs(z - R.z) < R.ab + PR * 0.5 && rig.Vu + PVOL <= RIG_CAP_UP) { rig.Vu += PVOL; G.remP(i); continue; }
    n++;
  }
  rig.hopperV = n * PVOL; rig.hopperY = n ? R.bot + rigLevel(rig.hopperV) : R.bot;
  // the head over the valve: the hopper's surface while the pipe down from it is full, else the water in that pipe
  // (the hopper hands the pipe whole particles, 2.7 L at a time: within two of full, with water waiting, it is full)
  const fullUp = n > 0 ? rig.Vu >= RIG_CAP_UP - PVOL * 2 : rig.Vu >= RIG_CAP_UP - 1e-6;
  const colTop = fullUp ? Math.max(R.bot, rig.hopperY) : R.pipeY + Math.max(0, rig.Vu - RIG_CAP_RUN) / pipeArea(R.rMain);
  const hv = rig.head = Math.max(0, colTop - R.pipeY);
  // the outlets in parallel: Q = Co sqrt(h), Co = sum C_d A sqrt(2g); the valve in series: Q = Cv sqrt(dh)
  const outs = rigOutlets(); let Co = 0; for (const o of outs) Co += o.cd * o.A * Math.sqrt(2 * g);
  const Cv = rig.valveOpen * pipeArea(R.rMain) * Math.sqrt(2 * g / tune.rigValveLoss);
  const fullDown = rig.Vd >= RIG_CAP_DOWN * 0.999;
  let Qt = 0;
  if (Cv > 0 && hv > 0) Qt = fullDown ? Math.sqrt(hv / (1 / (Cv * Cv) + 1 / (Co * Co))) : Cv * Math.sqrt(hv);
  // the flow follows over rigPipeLag; but water running into an empty pipe that fills is stopped short by it, at once
  rig.Q += (Qt - rig.Q) * Math.min(1, dt / (fullDown && rig.Q > Qt && tune.rigValve >= rig.valveOpen ? STEP * 3 : tune.rigPipeLag));
  if (Cv <= 0 && rig.Q < 2e-4) rig.Q = 0; // shut: the last trickle stops (0.2 L/s and less)
  rig.Q = Math.max(0, Math.min(rig.Q, rig.Vu / dt));
  rig.Vu -= rig.Q * dt; rig.Vd += rig.Q * dt;
  // out: once the pipe is full, all that comes in is pushed out. While the valve is open, air follows the water in
  // and a part-full pipe drains as far as its own depth drives it; shut, no air can get in behind the water, so the
  // pipe stays full and the outlets stop as the flow does
  const drain = rig.valveOpen > 0 ? Co * Math.sqrt(Math.max(0, Math.min(1, rig.Vd / RIG_CAP_DOWN)) * 2 * R.rBranch) : 0;
  let Qo = Math.min(drain, rig.Vd / dt);
  if (rig.Vd - Qo * dt > RIG_CAP_DOWN) Qo = (rig.Vd - RIG_CAP_DOWN) / dt;
  rig.Vd = Math.max(0, Math.min(RIG_CAP_DOWN, rig.Vd - Qo * dt));
  rig.Qout = Qo; rig.hm = (Qo / Co) ** 2; rig.v = Math.sqrt(2 * g * rig.hm);
  // each outlet its share, as drops
  const jit = tune.rigJitter;
  for (let k = 0; k < 3; k++) {
    const o = outs[k], qk = Qo * o.cd * o.A * Math.sqrt(2 * g) / Co; rig.q[k] = qk; rig.acc[k] += qk * dt;
    // across the outlet's axis
    const d = o.d; let ex = [-d[2], 0, d[0]]; if (Math.hypot(ex[0], ex[2]) < 1e-3) ex = [1, 0, 0]; const el = Math.hypot(...ex); ex = ex.map(v => v / el);
    const ey = [d[1] * ex[2] - d[2] * ex[1], d[2] * ex[0] - d[0] * ex[2], d[0] * ex[1] - d[1] * ex[0]];
    let cnt = 0;
    while (rig.acc[k] >= o.drop && cnt++ < 60) {
      rig.acc[k] -= o.drop; if (rig.n >= rig.MAX) continue;
      let dir, p = o.p.slice(), sp = rig.v * (0.97 + (rng() - 0.5) * 0.04);
      if (k === 0) { // the line: one tight jet
        const a = rng() * Math.PI * 2, r = jit * Math.sqrt(rng()); dir = [0, 1, 2].map(i => d[i] + (ex[i] * Math.cos(a) + ey[i] * Math.sin(a)) * r);
        const pr = Math.sqrt(rng()) * Math.sqrt(o.A / Math.PI) * 0.6, pa = rng() * Math.PI * 2; for (let i = 0; i < 3; i++) p[i] += (ex[i] * Math.cos(pa) + ey[i] * Math.sin(pa)) * pr;
      } else if (k === 1) { // the spray: a filled cone, the same water through every part of it
        const ca = Math.cos(tune.rigSprayAngle * Math.PI / 180), ct = 1 - rng() * (1 - ca), st = Math.sqrt(1 - ct * ct), a = rng() * Math.PI * 2;
        dir = [0, 1, 2].map(i => d[i] * ct + (ex[i] * Math.cos(a) + ey[i] * Math.sin(a)) * st); sp *= 0.85 + rng() * 0.15;
        const pr = Math.sqrt(rng()) * 0.055; for (let i = 0; i < 3; i++) p[i] += (ex[i] * Math.cos(a) + ey[i] * Math.sin(a)) * pr;
      } else { // the ring: a hollow cone, round the slot in turn
        rig.phi += 2.39996; const t = tune.rigCircleAngle * Math.PI / 180 + (rng() - 0.5) * jit * 2, a = rig.phi;
        dir = [0, 1, 2].map(i => d[i] * Math.cos(t) + (ex[i] * Math.cos(a) + ey[i] * Math.sin(a)) * Math.sin(t));
        for (let i = 0; i < 3; i++) p[i] += (ex[i] * Math.cos(a) + ey[i] * Math.sin(a)) * 0.045;
      }
      const dl = Math.hypot(...dir), j = rig.n++;
      // spread along the step, so a fast jet leaves as a line and not in clumps
      const lag = rng() * dt;
      rig.dx[j] = p[0] + dir[0] / dl * sp * lag; rig.dy[j] = p[1] + dir[1] / dl * sp * lag; rig.dz[j] = p[2] + dir[2] / dl * sp * lag;
      rig.dvx[j] = dir[0] / dl * sp; rig.dvy[j] = dir[1] / dl * sp; rig.dvz[j] = dir[2] / dl * sp; rig.dvol[j] = o.drop; rig.dk[j] = k; rig.dage[j] = 0;
    }
  }
  // the drops: fly, slow in the air, land
  for (let j = rig.n - 1; j >= 0; j--) {
    const r = Math.cbrt(3 * rig.dvol[j] / (4 * Math.PI)), kd = Math.max(0, 1 - tune.rigAirDrag * (0.01 / r) * dt);
    rig.dvx[j] *= kd; rig.dvz[j] *= kd; rig.dvy[j] = rig.dvy[j] * kd - g * dt;
    const x = rig.dx[j] += rig.dvx[j] * dt, y = rig.dy[j] += rig.dvy[j] * dt, z = rig.dz[j] += rig.dvz[j] * dt;
    if (rig.dage[j] < 60000) rig.dage[j]++;
    let land = false, into = false;
    const wt = G.waterTop(x, z), base = G.baseAt(x, z, y);
    if (y < -1 || Math.abs(x) > 9.95 || Math.abs(z) > 9.95) land = true;
    else if (wt > base + PD && y < wt) { land = true; into = true; }
    else if (y < base + G.F[Math.min(G.FNX - 1, Math.max(0, Math.floor((x - G.X0) / G.FS))) + Math.min(G.FNZ - 1, Math.max(0, Math.floor((z - G.Z0) / G.FS))) * G.FNX]) land = true;
    else if (rig.dage[j] > 3 && G.hitSolid(x, y, z, rig.dvol[j], rig.dvx[j], rig.dvy[j], rig.dvz[j])) land = true;
    if (!land) continue;
    const vol = rig.dvol[j];
    if (into) { // into a body of water: it joins as a particle once a particle's worth has come
      const key = Math.floor(x / PD) + 1000 * Math.floor(z / PD); let a = landAcc.get(key); if (!a) landAcc.set(key, a = { v: 0, x: 0, z: 0, vx: 0, vy: 0, vz: 0 });
      a.v += vol; a.x = x; a.z = z; a.vx = rig.dvx[j] * 0.3; a.vy = rig.dvy[j] * 0.3; a.vz = rig.dvz[j] * 0.3;
      if (a.v >= PVOL) { a.v -= PVOL; G.addP(a.x, Math.max(wt - PR, base + PR), a.z, a.vx, a.vy, a.vz, 0); }
    } else if (Math.abs(x) < 9.95 && Math.abs(z) < 9.95) G.deposit(x, z, vol, rig.dvx[j] * 0.3, rig.dvz[j] * 0.3, y + 0.05);
    rig.landed += vol;
    const e = --rig.n; if (j !== e) { rig.dx[j] = rig.dx[e]; rig.dy[j] = rig.dy[e]; rig.dz[j] = rig.dz[e]; rig.dvx[j] = rig.dvx[e]; rig.dvy[j] = rig.dvy[e]; rig.dvz[j] = rig.dvz[e]; rig.dvol[j] = rig.dvol[e]; rig.dk[j] = rig.dk[e]; rig.dage[j] = rig.dage[e]; }
  }
  // the feed: a stream down into the hopper until it is full to rigFeedStop
  if (rig.feed) {
    if (rig.hopperV >= rigVolAt(R.top - R.bot) * tune.rigFeedStop) rig.feed = false;
    else {
      const v = tune.rigFeedSpeed, Rw = tune.rigFeedWidth / 2, y0 = R.top + 0.6; rig.feedAcc += v * dt;
      const m = Math.ceil(Rw / PD) + 1;
      while (rig.feedAcc >= PD) {
        rig.feedAcc -= PD;
        for (let b = -m; b <= m; b++) for (let a = -m; a <= m; a++) {
          const u = (a + (b & 1) * 0.5) * PD, w = b * PD * 0.866; if ((a || b) && u * u + w * w > Rw * Rw) continue;
          G.addP(R.x + u + (rng() - 0.5) * 0.01, y0 - rig.feedAcc, R.z + w + (rng() - 0.5) * 0.01, 0, -v, 0, 0);
        }
      }
    }
  }
}
/** How much water the rig holds out of sight: in its pipes and in the air (m^3). */
function rigHeld() { let a = 0; for (let j = 0; j < rig.n; j++) a += rig.dvol[j]; return { pipes: rig.Vu + rig.Vd, air: a }; }

// ---- Look ----------------------------------------------------------------------------------------------------
function buildRigLook() {
  const R = RIG, grp = new THREE.Group(), L = rig.look = { grp };
  const glass = new THREE.MeshPhysicalMaterial({ color: 0xdfeaf0, roughness: 0.05, metalness: 0, transparent: true, opacity: 0.2, depthWrite: false, side: THREE.DoubleSide });
  const steel = new THREE.MeshStandardMaterial({ color: 0x6d747c, roughness: 0.45, metalness: 0.6 });
  const tube = new THREE.MeshPhysicalMaterial({ color: 0xe6eef2, roughness: 0.08, metalness: 0, transparent: true, opacity: 0.28, depthWrite: false });
  const fill = new THREE.MeshStandardMaterial({ color: 0x2f86c0, roughness: 0.15, transparent: true, opacity: 0.8 });
  const red = new THREE.MeshStandardMaterial({ color: 0xc0262b, roughness: 0.5, metalness: 0.2 });
  const brass = new THREE.MeshStandardMaterial({ color: 0xa48a4c, roughness: 0.35, metalness: 0.7 });
  const add = (geo, mat, x, y, z, shadow = true) => { const m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.castShadow = shadow; m.receiveShadow = true; grp.add(m); return m; };
  // the hopper: four glass trapezoids and a steel frame round its rim and down its corners
  { const t = R.top, b = R.bot, A = R.at, B = R.ab, v = [];
    const quad = (p) => { v.push(...p[0], ...p[1], ...p[2], ...p[0], ...p[2], ...p[3]); };
    quad([[-B, b, -B], [B, b, -B], [A, t, -A], [-A, t, -A]]); quad([[B, b, -B], [B, b, B], [A, t, A], [A, t, -A]]);
    quad([[B, b, B], [-B, b, B], [-A, t, A], [A, t, A]]); quad([[-B, b, B], [-B, b, -B], [-A, t, -A], [-A, t, A]]);
    quad([[-B, b, -B], [-B, b, B], [B, b, B], [B, b, -B]]);
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(v, 3)); g.computeVertexNormals();
    const m = add(g, glass, R.x, 0, R.z, false); m.renderOrder = 2;
    const bar = (p, q, r = 0.018) => { const d = new THREE.Vector3(q[0] - p[0], q[1] - p[1], q[2] - p[2]), len = d.length(); const c = add(new THREE.CylinderGeometry(r, r, len, 8), steel, (p[0] + q[0]) / 2 + R.x, (p[1] + q[1]) / 2, (p[2] + q[2]) / 2 + R.z); c.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize()); };
    for (const [a, c] of [[[-1, -1], [1, -1]], [[1, -1], [1, 1]], [[1, 1], [-1, 1]], [[-1, 1], [-1, -1]]]) { bar([a[0] * A, t, a[1] * A], [c[0] * A, t, c[1] * A], 0.022); bar([a[0] * B, b, a[1] * B], [c[0] * B, b, c[1] * B]); }
    for (const [sx, sz] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) bar([sx * B, b, sz * B], [sx * A, t, sz * A]);
    const lg = A + 0.07;
    for (const [sx, sz] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) { add(new THREE.BoxGeometry(0.07, t, 0.07), steel, R.x + sx * lg, t / 2, R.z + sz * lg); bar([sx * lg, t - 0.03, sz * lg], [sx * A, t - 0.03, sz * A], 0.015); bar([sx * lg, b + 0.25, sz * lg], [sx * (B + (A - B) * 0.25), b + 0.25, sz * (B + (A - B) * 0.25)], 0.015); }
  }
  // pipes: clear, with the water in them drawn by how full they are
  L.fills = [];
  const pipe = (p, q, r, part) => {
    const d = new THREE.Vector3(q[0] - p[0], q[1] - p[1], q[2] - p[2]), len = d.length(), dir = d.clone().normalize(), mid = [(p[0] + q[0]) / 2, (p[1] + q[1]) / 2, (p[2] + q[2]) / 2];
    const o = add(new THREE.CylinderGeometry(r, r, len, 20, 1, true), tube, ...mid, false); o.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir); o.renderOrder = 2;
    const w = add(new THREE.CylinderGeometry(r * 0.86, r * 0.86, 1, 16), fill, ...mid, false); w.quaternion.copy(o.quaternion);
    L.fills.push({ w, p, q, r, len, dir, part, vertical: Math.abs(dir.y) > 0.9 });
  };
  const y = R.pipeY, rm = R.rMain, rb = R.rBranch;
  pipe([R.x, R.bot, R.z], [R.x, y, R.z], rm, 'up');
  pipe([R.x, y, R.z], [R.valveX - 0.09, y, R.z], rm, 'run');
  pipe([R.valveX + 0.09, y, R.z], [R.manX, y, R.z], rm, 'down');
  pipe([R.manX, y, R.zs[0] - rm], [R.manX, y, R.zs[2] + rm], rm, 'down');
  for (const z of R.zs) pipe([R.manX + rm, y, z], [R.endX, y, z], rb, 'down');
  // fittings: elbows and tees as steel collars
  const collar = (x, yy, z, r, ax) => { const c = add(new THREE.CylinderGeometry(r * 1.25, r * 1.25, 0.05, 20), steel, x, yy, z); if (ax === 'x') c.rotation.z = Math.PI / 2; if (ax === 'z') c.rotation.x = Math.PI / 2; };
  add(new THREE.SphereGeometry(rm * 1.2, 16, 12), steel, R.x, y, R.z); add(new THREE.SphereGeometry(rm * 1.2, 16, 12), steel, R.manX, y, R.z);
  for (const z of [R.zs[0], R.zs[2]]) add(new THREE.SphereGeometry(rm * 1.2, 16, 12), steel, R.manX, y, z);
  collar(R.x, R.bot - 0.03, R.z, rm, 'y');
  for (const z of R.zs) { collar(R.manX + rm + 0.03, y, z, rb, 'x'); add(new THREE.BoxGeometry(0.05, y - rb, 0.05), steel, R.endX - 0.15, (y - rb) / 2, z); }
  add(new THREE.BoxGeometry(0.06, y - rm, 0.06), steel, R.manX, (y - rm) / 2, R.z);
  // the stop valve: a body, a bonnet, a stem that rises as it opens, a red hand wheel
  add(new THREE.SphereGeometry(0.1, 20, 14), brass, R.valveX, y, R.z);
  for (const s of [-1, 1]) { const f = add(new THREE.CylinderGeometry(rm * 1.5, rm * 1.5, 0.03, 20), brass, R.valveX + s * 0.1, y, R.z); f.rotation.z = Math.PI / 2; }
  add(new THREE.CylinderGeometry(0.045, 0.06, 0.14, 16), brass, R.valveX, y + 0.15, R.z);
  L.stem = add(new THREE.CylinderGeometry(0.012, 0.012, 0.2, 8), steel, R.valveX, y + 0.27, R.z);
  const wheel = new THREE.Group(); wheel.add(new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.014, 8, 28), red));
  for (let i = 0; i < 3; i++) { const s = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.012, 0.012), red); s.rotation.z = i * Math.PI / 3; wheel.add(s); }
  wheel.rotation.x = Math.PI / 2; wheel.children.forEach(c => { c.castShadow = true; }); grp.add(wheel); L.wheel = wheel;
  // the outlets
  const outs = rigOutlets();
  { const o = outs[0], c = add(new THREE.CylinderGeometry(0.02, rb, 0.16, 16), brass, R.endX + 0.07, y, R.zs[0]); c.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), new THREE.Vector3(...o.d)); }
  { const o = outs[1], dir = new THREE.Vector3(...o.d); const n = add(new THREE.CylinderGeometry(rb, rb, 0.08, 16), brass, R.endX + 0.06, y - 0.01, R.zs[1]); n.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir);
    const h = add(new THREE.CylinderGeometry(0.075, 0.05, 0.05, 24), brass, R.endX + 0.12, y - 0.04, R.zs[1]); h.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir);
    const holes = new THREE.Mesh(new THREE.CircleGeometry(0.068, 24), new THREE.MeshStandardMaterial({ color: 0x3a3226, roughness: 0.8 })); holes.position.set(o.p[0] - dir.x * 0.008, o.p[1] - dir.y * 0.008, o.p[2]); holes.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), dir); grp.add(holes); }
  { const z = R.zs[2]; add(new THREE.SphereGeometry(rb * 1.15, 14, 10), brass, R.endX + 0.06, y, z); add(new THREE.CylinderGeometry(rb, rb, 0.16, 16), brass, R.endX + 0.06, y - 0.1, z);
    add(new THREE.CylinderGeometry(0.055, rb, 0.06, 24), brass, R.endX + 0.06, y - 0.21, z); const ring = add(new THREE.TorusGeometry(0.045, 0.008, 8, 24), steel, R.endX + 0.06, y - 0.24, z); ring.rotation.x = Math.PI / 2; }
  // the feed: a pipe out of the wall behind, turning down over the hopper
  { const fy = R.top + 0.95, fr = tune.rigFeedWidth / 2 + 0.03;
    const a = add(new THREE.CylinderGeometry(0.07, 0.07, R.x + 9.95, 16), steel, (R.x - 9.95) / 2, fy, R.z); a.rotation.z = Math.PI / 2;
    add(new THREE.SphereGeometry(0.09, 16, 12), steel, R.x, fy, R.z);
    add(new THREE.CylinderGeometry(0.07, fr, 0.22, 24), steel, R.x, fy - 0.15, R.z);
    add(new THREE.CylinderGeometry(fr, fr, 0.06, 24, 1, true), steel, R.x, fy - 0.29, R.z); }
  scene3.add(grp);
}
/** Each frame: the valve's wheel and stem, how full each pipe is. */
function drawRig() {
  const L = rig.look; if (!L) return;
  const R = RIG, o = rig.valveOpen;
  L.wheel.position.set(R.valveX, R.pipeY + 0.33 + o * 0.08, R.z); L.wheel.rotation.z = o * Math.PI * 6;
  L.stem.position.y = R.pipeY + 0.27 + o * 0.08;
  const run = Math.min(1, rig.Vu / RIG_CAP_RUN), down = Math.min(1, rig.Vd / RIG_CAP_DOWN);
  const colH = rig.Vu > RIG_CAP_RUN ? (rig.Vu - RIG_CAP_RUN) / pipeArea(R.rMain) : 0;
  for (const f of L.fills) {
    const mid = [(f.p[0] + f.q[0]) / 2, (f.p[1] + f.q[1]) / 2, (f.p[2] + f.q[2]) / 2];
    if (f.vertical) { // a column standing from the bottom
      const h = Math.min(f.len, colH); f.w.visible = h > 0.005; f.w.scale.set(1, Math.max(h, 0.001), 1); f.w.position.set(mid[0], R.pipeY + h / 2, mid[2]);
    } else { // lying along the bottom of the pipe, as deep as it is full: squashed across the axis that is up now
      const k = Math.max(0.05, f.part === 'run' ? run : down); f.w.visible = k > 0.06;
      f.w.position.set(mid[0], mid[1] - f.r * 0.86 * (1 - k), mid[2]);
      f.w.scale.set(f.dir.x !== 0 ? k : 1, f.len, f.dir.z !== 0 ? k : 1);
    }
  }
}
/** The drops for the water's drawing: position, speed, axis and stretch, radius as a share of a particle's. */
function rigDrops(wp, ws, wa, wr, w, cap, uR) {
  for (let j = 0; j < rig.n && w < cap; j++) {
    const vx = rig.dvx[j], vy = rig.dvy[j], vz = rig.dvz[j], sp = Math.hypot(vx, vy, vz) || 1, r = Math.cbrt(3 * rig.dvol[j] / (4 * Math.PI)) * tune.rigDropDraw;
    const q = w * 3; wp[q] = rig.dx[j]; wp[q + 1] = rig.dy[j]; wp[q + 2] = rig.dz[j]; ws[w] = rig.dk[j] === 0 ? -1 : -2; // marks a drop for the water's drawing (index.html's thickness pass)
    const k = rig.dk[j] === 0 ? 1 + Math.min(sp * 0.35, 2.5) : 1 + Math.min(sp * 0.12, 1);
    const qa = w * 4; wa[qa] = vx / sp; wa[qa + 1] = vy / sp; wa[qa + 2] = vz / sp; wa[qa + 3] = k; wr[w] = r / uR; w++;
  }
  return w;
}
