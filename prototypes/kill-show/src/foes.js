/* PROTOTYPE - NOT FOR PRODUCTION */
// Model enemies: set-exclusive enemies whose body is one of the user's Meshy models (def.model, assets/models.js) instead of the
// painted voxel body. They run on the usual enemy AI (src/update.js); the usual body stays, hidden, as their hitbox, as in the
// Chicken Round. Each model is split once by vertex position into body, arms and legs (def.joints, in model units), which swing
// in code as it runs. def.knife names the arm that winds up and slashes on a melee attack. A model with a skeleton in its entry
// (bones / si / sw, written by the rig tool: tools/rig-chef.py) is skinned instead and animated bone by bone.
// Every hit flinches it and leaves a wound mark stuck to the body where the shot landed; a limb the hidden body loses flies off visibly.
//   ginger (Gingerbread bomber): the bomber's sprint and fuse; it bursts into chunks of biscuit.
//   chef (Sous chef): a knife fighter; it falls flat when killed, or bursts into chunks when blown up.
'use strict';
const FOE = { split: {}, flying: [], corpses: [], blades: [] };
function foeSplit(def) { // -> { parts: { body, armL, armR, legL, legR }, chunks: [{ g, x, y }] } sharing the model's vertices, or null
  const key = def.model; if (key in FOE.split) return FOE.split[key]; const M = model(key); if (!M) return (FOE.split[key] = null);
  const P = M.g.getAttribute('position'), I = M.g.index.array, J = def.joints, S = { body: [], armL: [], armR: [], legL: [], legR: [] }, [cx, cy] = def.grid, C = {};
  const geo = (ix) => { const g = new T.BufferGeometry(); for (const a of ['position', 'normal', 'uv']) g.setAttribute(a, M.g.getAttribute(a)); g.setIndex(ix); g.computeBoundingSphere(); return g; };
  for (let t = 0; t < I.length; t += 3) { const x = (P.getX(I[t]) + P.getX(I[t + 1]) + P.getX(I[t + 2])) / 3, y = (P.getY(I[t]) + P.getY(I[t + 1]) + P.getY(I[t + 2])) / 3;
    S[y < J.hip ? (x < 0 ? 'legL' : 'legR') : Math.abs(x) > J.shoulderX ? (x < 0 ? 'armL' : 'armR') : 'body'].push(I[t], I[t + 1], I[t + 2]);
    const k = Math.min(cx - 1, Math.floor((x - M.min[0]) / M.size[0] * cx)) + ',' + Math.min(cy - 1, Math.floor((y - M.min[1]) / M.size[1] * cy)); // its burst chunk: a cell of a grid over its outline
    (C[k] = C[k] || { ix: [], x: 0, y: 0, n: 0 }); C[k].ix.push(I[t], I[t + 1], I[t + 2]); C[k].x += x; C[k].y += y; C[k].n++; }
  const parts = {}; for (const n in S) parts[n] = geo(S[n]);
  const chunks = []; for (const k in C) if (C[k].n > 20) chunks.push({ g: geo(C[k].ix), x: C[k].x / C[k].n, y: C[k].y / C[k].n });
  return (FOE.split[key] = { parts, chunks, M }); }
function foeify(e) {
  const D = e.def, F = foeSplit(D); if (!F) return; for (const p of e.list) { if (p.plane) p.plane.visible = false; if (p.skel) p.skel.visible = false; } glowsOff(e);
  const M = F.M, J = D.joints, k = D.height / M.size[1], o = new T.Group(), mat = retroMat(M.mat.clone()), piv = {}; // its own material, so a fuse or a hit can flash it
  o.scale.setScalar(k); o.position.y = -M.min[1] * k;
  for (const n in F.parts) { const side = n.endsWith('L') ? -1 : 1, at = n === 'body' ? [0, 0] : n.startsWith('leg') ? [side * J.hipX, J.hip] : [side * J.shoulderX, J.shoulderY];
    const g = new T.Group(), m = new T.Mesh(F.parts[n], mat); g.position.set(at[0], at[1], 0); m.position.set(-at[0], -at[1], 0); g.add(m); o.add(g); piv[n] = g; }
  e.root.add(o); e.gb = { o, piv, mat, F, y0: o.position.y, em0: mat.emissive.clone(), ph: Math.random() * 6, last: e.root.position.clone(), hurt: 0, hs: 1, pain0: 0, wounds: 0 };
  const R = window.AI_MODELS[D.model]; if (R.bones) foeRig(e, R, M, mat);
}
function foeRig(e, R, M, mat) { // a skinned body in place of the split parts
  const G = e.gb, b64 = (x, A) => new A(Uint8Array.from(atob(x), (c) => c.charCodeAt(0)).buffer);
  if (!M.skin) { M.skin = M.g.clone(); M.skin.setAttribute('skinIndex', new T.Uint16BufferAttribute(b64(R.si, Uint16Array), 4)); M.skin.setAttribute('skinWeight', new T.Float32BufferAttribute(b64(R.sw, Float32Array), 4));
    M.limbs = {}; for (const k in R.limbs) { const g = new T.BufferGeometry(); for (const a of ['position', 'normal', 'uv']) g.setAttribute(a, M.g.getAttribute(a)); g.setIndex(new T.BufferAttribute(b64(R.limbs[k], Uint16Array), 1)); g.computeBoundingSphere(); M.limbs[k] = g; } }
  for (const n in G.piv) G.o.remove(G.piv[n]); G.piv = null;
  const bones = R.bones.map(([n]) => Object.assign(new T.Bone(), { name: n })), B = {};
  R.bones.forEach(([n, p, h], i) => { const ph = p >= 0 ? R.bones[p][2] : [0, 0, 0]; bones[i].position.set(h[0] - ph[0], h[1] - ph[1], h[2] - ph[2]); if (p >= 0) bones[p].add(bones[i]); B[n] = bones[i]; });
  const body = new T.SkinnedMesh(M.skin, mat); body.add(bones[0]); body.frustumCulled = false; G.o.add(body); G.o.updateMatrixWorld(true); body.bind(new T.Skeleton(bones));
  G.B = B; G.body = body; G.lost = {}; G.held = {};
  for (const k in R.props || {}) { const n = k.split('.')[1], hb = B['hand.' + n], at = R.bones.find((b) => b[0] === 'hand.' + n)[2]; // held props (the butcher's cleavers): rigid, riding the hand bone
    if (!M.props) M.props = {}; if (!M.props[k]) { const g = new T.BufferGeometry(); for (const a of ['position', 'normal', 'uv']) g.setAttribute(a, M.g.getAttribute(a)); g.setIndex(new T.BufferAttribute(b64(R.props[k], Uint16Array), 1)); g.computeBoundingSphere(); M.props[k] = g; }
    const m = new T.Mesh(M.props[k], mat); m.position.set(-at[0], -at[1], -at[2]); hb.add(m); G.held[n] = m; }
}
function foePop(e, how, dir, force = 4) { // killEnemy hands its model enemies here (a bomber's blast itself comes from killEnemy)
  const G = e.gb, p = e.root.position, s = e.root.scale.x * G.o.scale.x, yaw = e.root.rotation.y;
  if (!e.def.bomb && how !== 'boom' && G.B) { scene.attach(G.o); scene.remove(e.root); G.mat.emissive.copy(G.em0); blood(_v.copy(p).setY(p.y + 1.2), _v2.set(0, 1, 0), 16, 4); sfx.splat(); FOE.corpses.push(ragdoll(e, G, dir, force)); return; } // a skinned body goes limp and drops as a ragdoll
  if (!e.def.bomb && how !== 'boom') { // an ordinary kill: falls flat on its back and lies there
    scene.attach(G.o); scene.remove(e.root); G.o.rotation.reorder('YXZ'); G.o.rotation.z = 0; blood(_v.copy(p).setY(p.y + 1.2), _v2.set(0, 1, 0), 16, 4); sfx.splat(); if (G.piv) for (const n in G.piv) G.piv[n].rotation.set(0, 0, 0); if (G.B) { for (const n in G.B) G.B[n].rotation.set(0, 0, 0); G.B['upper.L'].rotation.z = -0.5; G.B['upper.R'].rotation.z = 0.5; G.B.head.rotation.z = 0.5; } G.mat.emissive.copy(G.em0);
    FOE.corpses.push({ o: G.o, t: 0, y0: G.o.position.y, y1: floorAt(p.x, p.z) + G.F.M.size[2] * s * 0.35, life: e.def.corpseLife }); return; }
  if (e.root.parent) scene.remove(e.root); e.def.bomb ? sfx.splat() : (sfx.splat(), sfx.splat());
  for (const c of G.F.chunks) { const m = new T.Mesh(c.g, G.mat), g = new T.Group(); m.position.set(-c.x, -c.y, 0); g.add(m); g.scale.setScalar(s);
    const lx = c.x * s, ly = G.y0 * e.root.scale.x + c.y * s; g.position.set(p.x + Math.cos(yaw) * lx, p.y + ly, p.z - Math.sin(yaw) * lx); g.rotation.y = yaw; scene.add(g);
    const a = Math.atan2(lx, 1) + yaw + (Math.random() - 0.5) * 2, v = 4 + Math.random() * 7;
    FOE.flying.push({ g, v: new T.Vector3(Math.sin(a) * v, 4 + Math.random() * 6, Math.cos(a) * v), spin: new T.Vector3((Math.random() - 0.5) * 14, (Math.random() - 0.5) * 8, (Math.random() - 0.5) * 14), t: e.def.chunkLife * (0.8 + Math.random() * 0.4), lie: 0.12 * s }); }
  const cr = e.def.crumbs; for (let k = 0; k < 40; k++) emit(GIBS, p.x, p.y + 1, p.z, (Math.random() - 0.5) * 10, 2 + Math.random() * 7, (Math.random() - 0.5) * 10, 0.05 + Math.random() * 0.07, _c.setRGB(cr[0], cr[1], cr[2]), 0); // crumbs
}
// a wound where a shot hit: the ray is cast again at the visible model, and a mark is stuck to the bone or part it landed on
const WOUND = {};
function woundTex(kind) { if (WOUND[kind]) return WOUND[kind]; const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'), bite = kind === 'bite';
  for (let k = 0; k < 9; k++) { const a = Math.random() * 6.3, r = k ? 6 + Math.random() * 10 : 0, s = k ? 5 + Math.random() * 7 : 16; g.fillStyle = bite ? (k ? '#3a1d0a' : '#2a1406') : (k ? '#6a0606' : '#3a0202'); g.beginPath(); g.arc(32 + Math.cos(a) * r, 32 + Math.sin(a) * r, s, 0, 7); g.fill(); }
  g.fillStyle = bite ? '#c89050' : '#a01010'; for (let k = 0; k < 12; k++) { const a = Math.random() * 6.3, r = 18 + Math.random() * 10; g.beginPath(); g.arc(32 + Math.cos(a) * r, 32 + Math.sin(a) * r, 1 + Math.random() * 2.5, 0, 7); g.fill(); } // spatter, or crumbs round a bite
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; return (WOUND[kind] = new T.MeshBasicMaterial({ map: t, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4 })); }
function foeWound(e, origin, dir) {
  const G = e.gb; if (!G) return; G.pain0 = -1; if (G.wounds >= e.def.wounds) return; FOE.ray = FOE.ray || new T.Raycaster(); FOE.ray.set(origin, dir); FOE.ray.far = 200;
  G.o.updateMatrixWorld(true); const h = FOE.ray.intersectObject(G.o, true)[0]; if (!h || !h.face) return;
  const n = h.face.normal.clone().transformDirection(h.object.matrixWorld), s = e.def.woundSize * (0.7 + Math.random() * 0.6), m = new T.Mesh(FOE.quad = FOE.quad || new T.PlaneGeometry(1, 1), woundTex(e.def.bomb ? 'bite' : 'blood'));
  m.scale.set(s, s, 1); m.position.copy(h.point).addScaledVector(n, 0.01); m.lookAt(h.point.clone().add(n)); m.rotateZ(Math.random() * 6.3); scene.add(m);
  let host = h.object.parent; if (G.B) { const si = G.body.geometry.getAttribute('skinIndex'), sw = G.body.geometry.getAttribute('skinWeight'); let best = 0; for (let j = 0; j < 4; j++) if (sw.getComponent(h.face.a, j) > sw.getComponent(h.face.a, best)) best = j; host = G.body.skeleton.bones[si.getComponent(h.face.a, best)]; }
  host.attach(m); G.wounds++; }
function foeLimb(e, part) { // the hidden body lost a limb: the model's goes too, flying off with the hidden chunk
  const G = e.gb, k = part.name; let geo = null; G.o.updateMatrixWorld(true); if (part.sprite) part.sprite.visible = false; // the hidden body's own art for the piece stays hidden
  if (G.B) { const root = { armL: 'upper.L', armR: 'upper.R', legL: 'thigh.L', legR: 'thigh.R', head: 'head' }[k]; if (!root || G.lost[k]) return; G.lost[k] = true; G.B[root].scale.setScalar(0.001); geo = G.F.M.limbs[k]; }
  else if (G.piv[k]) { if (!G.piv[k].visible) return; G.piv[k].visible = false; geo = G.piv[k].children[0]; }
  if (!geo) return; const m = geo.isMesh ? geo.clone() : new T.Mesh(geo, G.mat); if (geo.isMesh) { scene.add(m); geo.matrixWorld.decompose(m.position, m.quaternion, m.scale); }
  else { scene.add(m); G.o.matrixWorld.decompose(m.position, m.quaternion, m.scale); } part.pivot.attach(m); }
// thrown cleavers (def.throw): a wind-up, then a spinning blade lobbed at where the player will be; it sticks where it lands
function foeThrow(e, G, dist, dt) {
  const W = e.def.throw, A = G.thr;
  if (!A) { if (gt >= (G.thNext || 0) && !e.windT && dist > W.min && dist < W.range && !player.dead && !(e.stunT > gt) && !(e.stagger > gt)) { const n = G.held.R && G.held.R.visible ? 'R' : 'L'; if (!G.held[n] || !G.held[n].visible) return; G.thr = { n, t: gt, rel: gt + W.windup + W.release }; } return; }
  if (A.done || gt < A.rel) return; A.done = true; const m0 = G.held[A.n]; m0.visible = false; setTimeout(() => { if (m0) m0.visible = true; }, W.regrow * 1000); // a fresh cleaver from the belt
  const p = m0.getWorldPosition(new T.Vector3()), tg = _v.set(player.pos.x + player.vel.x * 0.3, player.pos.y + 1.1, player.pos.z + player.vel.z * 0.3), d = tg.clone().sub(p), tt = Math.max(0.25, d.length() / W.speed);
  const m = new T.Mesh(m0.geometry, m0.material), s = m0.getWorldScale(new T.Vector3()).x, g = new T.Group(); m.position.copy(m0.position); m.scale.setScalar(s); m.position.multiplyScalar(s); g.add(m); g.position.copy(p); scene.add(g);
  FOE.blades.push({ g, v: d.divideScalar(tt).add(new T.Vector3(0, W.gravity * tt / 2, 0)), t: 0, dmg: W.dmg, spin: W.spin, from: e.root.position.clone() }); sfx.whoosh(); }
function updateBlades(dt) {
  const W = CFG.enemy.butcher.throw; FOE.ray = FOE.ray || new T.Raycaster();
  for (let i = FOE.blades.length - 1; i >= 0; i--) { const b = FOE.blades[i], g = b.g; b.t += dt;
    if (b.stuck) { if (b.t > W.stick) { scene.remove(g); FOE.blades.splice(i, 1); } continue; }
    b.v.y -= W.gravity * dt; const step = b.v.length() * dt; FOE.ray.set(g.position, b.v.clone().normalize()); FOE.ray.far = step + 0.1; const h = FOE.ray.intersectObjects(wallMeshes, false)[0];
    if (h || g.position.y + b.v.y * dt < floorAt(g.position.x, g.position.z) + 0.05) { if (h) g.position.copy(h.point); else g.position.y = floorAt(g.position.x, g.position.z) + 0.05; b.stuck = true; b.t = 0; sfx.nailhit && sfx.nailhit(near(g.position.x, g.position.z)); continue; } // thunk: stuck in a wall or the floor
    g.position.addScaledVector(b.v, dt); g.rotateOnAxis(_v.set(1, 0, 0), -b.spin * dt);
    if (!player.dead && Math.hypot(player.pos.x - g.position.x, player.pos.z - g.position.z) < W.hitR && g.position.y > player.pos.y && g.position.y < player.pos.y + 2) { hurt(b.dmg, b.from); sfx.punch(); blood(g.position.clone(), b.v.clone().normalize().negate(), 10, 4); scene.remove(g); FOE.blades.splice(i, 1); } }
}
// An overhand throw in three beats, each eased in: cock (turn side-on, lean back, throwing arm up and back with the elbow bent and
// the blade behind the head, the other arm pointing at the target, weight on the back leg), whip (hips, then shoulders, then arm
// uncoil; the elbow snaps straight and the blade leaves at W.release into it), follow-through (the arm carries down across the body),
// then it eases back into the walk. Arm angles assume T-posed arms (y swings an arm forward or back, z raises or lowers it).
const ease = (a, b, t) => { const k = Math.min(1, Math.max(0, (t - a) / (b - a))); return k * k * (3 - 2 * k); };
function throwPose(e, G, A) {
  const B = G.B, W = e.def.throw, t = gt - A.t, sg = A.n === 'R' ? 1 : -1, o = A.n === 'R' ? 'L' : 'R', dn = e.def.armDown || 0;
  const cock = ease(0, W.windup * 0.85, t), whip = ease(W.windup, W.windup + W.whip, t), fol = ease(W.windup + W.whip * 0.6, W.windup + W.whip + 0.12, t), back = ease(W.windup + W.whip + 0.15, W.windup + W.whip + W.recover, t);
  if (back >= 1) { G.thr = null; G.thNext = gt + W.cd * (0.8 + Math.random() * 0.4); return; }
  const w = cock * (1 - back), mix = (a, b, c) => a + (b - a) * whip + (c - b) * fol; // cock -> release -> follow-through
  const set = (bn, x, y, z) => { const r = B[bn].rotation; r.x += (x - r.x) * w; r.y += (y - r.y) * w; r.z += (z - r.z) * w; };
  // torso: wound away from the target, then uncoiled through it; the head keeps looking at the target
  const twist = mix(-0.55, 0.35, 0.6), lean = mix(-0.22, 0.3, 0.45);
  set('hips', 0, sg * twist * 0.45, sg * mix(0.06, -0.05, -0.08)); set('spine', lean * 0.5, sg * twist * 0.35, 0); set('chest', lean * 0.6, sg * twist * 0.3, 0); set('neck', -lean * 0.5, -sg * twist * 0.5, 0); set('head', -lean * 0.3, -sg * twist * 0.4, 0);
  // throwing arm: shoulder raised and turned outward so the bent forearm stands up and back with the blade behind the head (x turns
  // the arm about its own length, the same way on both sides); then turned inward and driven forward, the elbow snapping straight
  const so = -sg; set('upper.' + A.n, mix(-1.0, 0.7, 0.9), sg * mix(0.4, -0.7, -1.2), sg * mix(0.15, 0.1, -0.7)); set('fore.' + A.n, 0, 0, sg * mix(1.6, 0.25, 0.15)); set('hand.' + A.n, 0, 0, sg * mix(1.5, 0.4, 0.1)); // wrist cocked so the blade lies back along the forearm, then flicked through
  // the other arm points at the target, then pulls back in as the body turns through
  set('upper.' + o, 0, -so * mix(0.9, 0.3, -0.1), so * mix(0.1, -0.5, -dn)); set('fore.' + o, 0, 0, so * mix(0.2, 0.5, 0.4));
  // legs: weight back on the throwing side, then a step through onto the front leg
  set('thigh.' + A.n, mix(0.25, -0.05, 0.05), 0, 0); set('shin.' + A.n, mix(0.35, 0.15, 0.2), 0, 0); set('thigh.' + o, mix(-0.35, -0.45, -0.3), 0, 0); set('shin.' + o, mix(0.15, 0.3, 0.15), 0, 0);
}
function foePose(e, G, run, s, dt) { // the skinned body, bone by bone: walk, knife, flinch
  const B = G.B, kn = e.def.knife, h = G.hurt, c = Math.cos(G.ph);
  for (const n in B) B[n].rotation.set(0, 0, 0);
  B['thigh.L'].rotation.x = -s * 0.65; B['thigh.R'].rotation.x = s * 0.65; B['shin.L'].rotation.x = Math.max(0, Math.sin(G.ph + 1.2)) * 0.9 * run; B['shin.R'].rotation.x = Math.max(0, -Math.sin(G.ph + 1.2)) * 0.9 * run;
  B['foot.L'].rotation.x = -B['shin.L'].rotation.x * 0.4; B['foot.R'].rotation.x = -B['shin.R'].rotation.x * 0.4;
  const wd = e.def.waddle || 0; B.hips.rotation.z = s * wd; // a heavy body rolls from foot to foot
  B.hips.rotation.y = s * 0.12; B.spine.rotation.set(0.12 * run, -s * 0.22, -s * wd * 0.6); B.chest.rotation.x = 0.06 * run + Math.sin(gt * 2.1 + e.t) * 0.03; // twist against the hips, lean in, breathe
  B.head.rotation.set(Math.sin(gt * 1.7 + e.t) * 0.08 - 0.1 * run, Math.sin(gt * 0.9 + e.t) * 0.25, Math.sin(gt * 3.1 + e.t) * 0.12); // the undead head loll
  const dn = e.def.armDown || 0; B['upper.L'].rotation.z = dn; B['upper.R'].rotation.z = -dn; // a T-posed model lowers its arms
  B['upper.L'].rotation.x = s * 0.6; B['fore.L'].rotation.z = -0.3 - Math.abs(s) * 0.3; B['upper.R'].rotation.x = -s * 0.4;
  if (kn) { const w = e.windT ? 1 - Math.max(0, e.windT - gt) / CFG.meleeWindup : 0, sl = !e.windT && e.atkT > gt ? 1 - (e.atkT - gt) / 0.15 : 0, U = B['upper.' + kn], F = B['fore.' + kn], sg = kn === 'R' ? 1 : -1;
    if (w > 0) { U.rotation.set(-0.9 * w, 0, sg * (1.9 * w - dn * (1 - w))); F.rotation.z = sg * 0.9 * w; B.spine.rotation.y += -sg * 0.45 * w; B.chest.rotation.x -= 0.2 * w; } // knife raised high, body wound back
    else if (sl > 0) { const q = 1 - sl; U.rotation.set(-0.9 * q + 0.8 * sl, 0, sg * (1.9 * q - (0.5 + dn * 0.6) * sl)); F.rotation.z = sg * 0.9 * q; B.spine.rotation.y += sg * (0.5 * sl - 0.45 * q); B.chest.rotation.x += 0.35 * sl; } } // and hacked down across
  const A = G.thr; if (A) throwPose(e, G, A); // the throw, blended over the walk
  if (h > 0) { const d = G.hs; B.spine.rotation.x -= 0.45 * h; B.chest.rotation.x -= 0.35 * h; B.spine.rotation.z += 0.3 * h * d; B.head.rotation.x -= 0.6 * h; B.head.rotation.z += 0.4 * h * d; // snapped back by the hit
    B['upper.L'].rotation.z -= 0.8 * h; B['upper.R'].rotation.z += 0.8 * h; B['thigh.L'].rotation.x -= 0.2 * h * d; }
}
// Ragdoll: a point at every bone's head, held apart by sticks (each bone, plus braces that keep the torso and hips in one piece),
// moved by Verlet integration under gravity and stopped by the floor; each frame every bone is turned to point at its child's point.
const RAG_KID = { hips: 'spine', spine: 'chest', chest: 'neck', neck: 'head', 'upper.L': 'fore.L', 'fore.L': 'hand.L', 'upper.R': 'fore.R', 'fore.R': 'hand.R', 'thigh.L': 'shin.L', 'shin.L': 'foot.L', 'thigh.R': 'shin.R', 'shin.R': 'foot.R' };
const RAG_BRACE = [['hips', 'chest'], ['hips', 'neck'], ['spine', 'neck'], ['chest', 'head'], ['upper.L', 'upper.R'], ['upper.L', 'spine'], ['upper.R', 'spine'], ['upper.L', 'neck'], ['upper.R', 'neck'], ['thigh.L', 'thigh.R'], ['thigh.L', 'spine'], ['thigh.R', 'spine'], ['upper.L', 'hips'], ['upper.R', 'hips']];
function ragdoll(e, G, dir, force) {
  const R = CFG.ragdoll, B = G.B, names = Object.keys(B), P = {}, kv = new T.Vector3(dir ? dir.x : 0, 0, dir ? dir.z : 1).normalize(), mv = new T.Vector3(); G.o.updateMatrixWorld(true);
  for (const n of names) { const pos = B[n].getWorldPosition(new T.Vector3()), up = Math.max(0, pos.y - G.o.position.y) / 2; // the hit shoves the upper body hardest
    const v = kv.clone().multiplyScalar(force * R.push * (0.4 + up)).add(new T.Vector3((Math.random() - 0.5) * R.jitter, R.lift * up, (Math.random() - 0.5) * R.jitter));
    P[n] = { p: pos, q: pos.clone().addScaledVector(v, -1 / 60).sub(mv) }; }
  const sticks = []; const stick = (a, b) => sticks.push([P[a], P[b], P[a].p.distanceTo(P[b].p)]);
  for (const n of names) { const par = B[n].parent; if (par && par.isBone) stick(par.name, n); } for (const [a, b] of RAG_BRACE) if (P[a] && P[b]) stick(a, b);
  return { o: G.o, B, P, sticks, t: 0, life: e.def.corpseLife, rad: R.radius }; }
function ragStep(c, dt) {
  const R = CFG.ragdoll, sink = c.t > c.life; const sub = 2, h = Math.min(dt, 1 / 30) / sub;
  for (let s = 0; s < sub; s++) {
    for (const n in c.P) { const P = c.P[n], p = P.p, vx = (p.x - P.q.x) * R.damp, vy = (p.y - P.q.y) * R.damp, vz = (p.z - P.q.z) * R.damp; P.q.copy(p); p.x += vx; p.y += vy - (sink ? 0 : R.gravity * h * h); p.z += vz; }
    for (let it = 0; it < R.iters; it++) {
      for (const [a, b, L] of c.sticks) { const dx = b.p.x - a.p.x, dy = b.p.y - a.p.y, dz = b.p.z - a.p.z, d = Math.hypot(dx, dy, dz) || 1e-6, k = (d - L) / d * 0.5; a.p.x += dx * k; a.p.y += dy * k; a.p.z += dz * k; b.p.x -= dx * k; b.p.y -= dy * k; b.p.z -= dz * k; }
      if (!sink) for (const n in c.P) { const P = c.P[n], p = P.p, f = floorAt(p.x, p.z) + c.rad; if (p.y < f) { p.y = f; P.q.x += (p.x - P.q.x) * R.friction; P.q.z += (p.z - P.q.z) * R.friction; } } } } // floor contact drags it to a stop
  if (sink) for (const n in c.P) { c.P[n].p.y -= dt * 0.4; c.P[n].q.copy(c.P[n].p); }
  const stp = RETRO_STEP(); if (stp && (c.acc = (c.acc || 0) + dt) < stp) return; if (stp) c.acc %= stp;
  // pose the bones: the hips go to their point, then each bone turns to aim at its child's point
  const B = c.B, hips = B.hips, body = hips.parent; body.updateMatrixWorld(true); hips.position.copy(body.worldToLocal(c.P.hips.p.clone())); hips.quaternion.identity();
  const q = new T.Quaternion(), a = new T.Vector3(), b = new T.Vector3();
  for (const n of Object.keys(B)) { const kid = RAG_KID[n], bn = B[n]; if (!kid || !c.P[kid]) continue; bn.parent.updateMatrixWorld(true); bn.parent.getWorldQuaternion(q).invert();
    bn.quaternion.setFromUnitVectors(a.copy(B[kid].position).normalize(), b.copy(c.P[kid].p).sub(bn.getWorldPosition(new T.Vector3())).applyQuaternion(q).normalize()); bn.updateMatrixWorld(true); }
}
function foeUpdate(dt) {
  for (const e of enemies) { const G = e.gb; if (!G) continue; const pos = e.root.position, mv = Math.hypot(pos.x - G.last.x, pos.z - G.last.z), P = G.piv, kn = e.def.knife; G.last.copy(pos);
    G.ph += mv * e.def.stride * Math.PI; const run = Math.min(1, mv / Math.max(1e-4, dt) / (e.def.speed[0] * 0.7)), s = Math.sin(G.ph) * run; // legs and arms swing with the ground covered
    if (G.pain0 !== (e.painT || 0)) { if ((e.painT || 0) > gt) { G.hurt = 1; G.hs = Math.random() < 0.5 ? -1 : 1; } G.pain0 = e.painT || 0; } G.hurt = Math.max(0, G.hurt - dt * 3.5); // a new hit: flinch
    if (e.def.throw && G.B) foeThrow(e, G, Math.hypot(player.pos.x - pos.x, player.pos.z - pos.z), dt);
    const stp = RETRO_STEP(), pose = !stp || (G.acc = (G.acc || 0) + dt) >= stp; if (pose && stp) G.acc %= stp; // poses step at the retro frame rate
    if (G.B) { if (pose) foePose(e, G, run, s, dt); G.o.position.y = G.y0 + Math.abs(Math.cos(G.ph)) * 0.06 * run; G.o.rotation.set(0, 0, 0); }
    else if (pose) { P.legL.rotation.x = s * 0.8; P.legR.rotation.x = -s * 0.8; P.armL.rotation.x = -s * 0.6; P.armR.rotation.x = s * 0.6;
    if (e.def.bomb) { P.armL.rotation.z = -0.3 * run; P.armR.rotation.z = 0.3 * run; } // arms up, waving the bombs
    if (kn) { const A = P['arm' + kn], w = e.windT ? 1 - Math.max(0, e.windT - gt) / CFG.meleeWindup : 0, sl = !e.windT && e.atkT > gt ? 1 - (e.atkT - gt) / 0.15 : 0; // the knife: raised on the wind-up, slashed down on the swing
      if (w > 0) { A.rotation.x = -2.4 * w; A.rotation.z = (kn === 'R' ? 0.4 : -0.4) * w; } else if (sl > 0) { A.rotation.x = -2.4 + 3.2 * sl; A.rotation.z = (kn === 'R' ? -0.5 : 0.5) * sl; } }
    G.o.position.y = G.y0 + Math.abs(Math.cos(G.ph)) * 0.12 * run; G.o.rotation.x = 0.18 * run - 0.4 * G.hurt; G.o.rotation.z = s * 0.08 + 0.25 * G.hurt * G.hs; // bob, lean in, waddle; rocked back by a hit
    P.armL.rotation.z -= 0.9 * G.hurt; P.armR.rotation.z += 0.9 * G.hurt; } // arms flung up
    if (e.fuseT && Math.sin(gt * 40) > 0) G.mat.emissive.setHex(0xff2010); else if (e.hitT > 0) G.mat.emissive.setHex(0x603030); else G.mat.emissive.copy(G.em0); } // a fuse flashes red, a hit flashes
  updateBlades(dt);
  for (let i = FOE.corpses.length - 1; i >= 0; i--) { const c = FOE.corpses[i], o = c.o, k = Math.min(1, (c.t += dt) / 0.7); // topples back, lies a while, then sinks away
    if (c.P) { ragStep(c, dt); if (c.t > c.life + 4) { scene.remove(o); FOE.corpses.splice(i, 1); } continue; }
    o.rotation.x = -Math.PI / 2 * k * k; o.position.y = c.y0 + (c.y1 - c.y0) * k * k - Math.max(0, c.t - c.life) * 0.4; if (c.t > c.life + 4) { scene.remove(o); FOE.corpses.splice(i, 1); } }
  for (let i = FOE.flying.length - 1; i >= 0; i--) { const c = FOE.flying[i], g = c.g; c.t -= dt;
    if (c.t <= 0) { scene.remove(g); FOE.flying.splice(i, 1); continue; } if (c.t < 1) g.position.y -= dt * 0.4; // sinks away at the end
    if (!c.v) continue; c.v.y -= 22 * dt; g.position.addScaledVector(c.v, dt); g.rotation.x += c.spin.x * dt; g.rotation.y += c.spin.y * dt; g.rotation.z += c.spin.z * dt;
    const f = floorAt(g.position.x, g.position.z) + c.lie; if (g.position.y < f) { g.position.y = f; c.v.multiplyScalar(0.3); c.v.y = Math.abs(c.v.y) > 2.5 ? -c.v.y : 0; c.spin.multiplyScalar(0.4);
      if (!c.v.y && c.v.lengthSq() < 1) { c.v = null; g.rotation.set(Math.random() < 0.5 ? -Math.PI / 2 : Math.PI / 2, 0, Math.random() * 6.3); } } } // lands flat
}
