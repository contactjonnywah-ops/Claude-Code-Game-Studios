/* PROTOTYPE - NOT FOR PRODUCTION */
// Model enemies: set-exclusive enemies whose body is one of the user's Meshy models (def.model, assets/models.js) instead of the
// painted voxel body. They run on the usual enemy AI (src/update.js); the usual body stays, hidden, as their hitbox, as in the
// Chicken Round. Each model is split once by vertex position into body, arms and legs (def.joints, in model units), which swing
// in code as it runs. def.knife names the arm that winds up and slashes on a melee attack. A model with a skeleton in its entry
// (bones / si / sw, written by the rig tool: tools/rig-chef.py) is skinned instead and animated bone by bone.
// Every hit flinches it and leaves a wound mark stuck to the body where the shot landed; a limb the hidden body loses flies off visibly.
//   ginger (Gingerbread bomber): the bomber's sprint and fuse; it bursts into chunks of biscuit.
//   chef (Sous chef): a knife fighter; it falls flat when killed, or bursts into chunks when blown up.
//   grunt (the Convict): the common brawler, punching; burned or shocked to death, he drops charred.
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
// rim light: a thin bright edge, in the set's colour, round every model enemy so it stands out of the dark (CFG.rim)
const RIM = { col: { value: new T.Color(1, 1, 1) }, k: { value: 1 } };
function foeRim(mat) { const R = CFG.rim; if (!R.on) return; const prev = mat.onBeforeCompile, key = mat.customProgramCacheKey ? mat.customProgramCacheKey() : '';
  mat.onBeforeCompile = (sh, r) => { if (prev) prev.call(mat, sh, r); sh.uniforms.rimCol = RIM.col; sh.uniforms.rimK = RIM.k;
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform vec3 rimCol; uniform float rimK;').replace('#include <opaque_fragment>', `{ float fr = 1.0 - abs(dot(normalize(normal), normalize(vViewPosition)));
      outgoingLight += rimCol * rimK * smoothstep(${(1 - R.width).toFixed(2)}, 1.0, fr); }
      #include <opaque_fragment>`); };
  mat.customProgramCacheKey = () => key + 'rim'; }
function foeRimUpdate() { const R = CFG.rim, r = active || roomAt(player.pos.x, player.pos.z); RIM.col.value.set(r ? r.lay.col : 0xffffff).lerp(_fc.set(0xffffff), R.white); RIM.k.value = R.strength; }
const _fc = new T.Color();
function foeify(e) {
  const D = e.def, F = foeSplit(D); if (!F) return; for (const p of e.list) { if (p.plane) p.plane.visible = false; if (p.skel) { p.skel.parent.remove(p.skel); p.skel = null; } } glowsOff(e); /* the old sprite skeleton goes for good: the sprite code would show it again */
  const M = F.M, J = D.joints, k = D.height / M.size[1], o = new T.Group(), mat = retroMat(M.mat.clone(), CFG.retro.charSmooth), piv = {}; // its own material, so a fuse or a hit can flash it
  o.scale.setScalar(k); o.position.y = -M.min[1] * k;
  { const V = CFG.variety; mat.color.multiply(new T.Color().setHSL(Math.random(), V.tintSat, 1 - Math.random() * V.shade)); } /* a slight tint and shade of its own, so a crowd of one kind does not look cloned */
  for (const n in F.parts) { const side = n.endsWith('L') ? -1 : 1, at = n === 'body' ? [0, 0] : n.startsWith('leg') ? [side * J.hipX, J.hip] : [side * J.shoulderX, J.shoulderY];
    const g = new T.Group(), m = new T.Mesh(F.parts[n], mat); g.position.set(at[0], at[1], 0); m.position.set(-at[0], -at[1], 0); g.add(m); o.add(g); piv[n] = g; }
  e.root.add(o); e.gb = { o, piv, mat, F, y0: o.position.y, em0: mat.emissive.clone(), ph: Math.random() * 6, last: e.root.position.clone(), hurt: 0, hs: 1, pain0: 0, wounds: 0 };
  foeRim(mat); const R = window.AI_MODELS[D.model]; if (R.bones) foeRig(e, R, M, mat);
}
function foeRig(e, R, M, mat) { // a skinned body in place of the split parts
  const G = e.gb, b64 = (x, A) => new A(Uint8Array.from(atob(x), (c) => c.charCodeAt(0)).buffer);
  if (!M.skin) { M.skin = M.g.clone(); M.skin.setAttribute('skinIndex', new T.Uint16BufferAttribute(b64(R.si, Uint16Array), 4)); M.skin.setAttribute('skinWeight', new T.Float32BufferAttribute(b64(R.sw, Float32Array), 4));
    M.limbs = {}; for (const k in R.limbs) { const g = new T.BufferGeometry(); for (const a of ['position', 'normal', 'uv']) g.setAttribute(a, M.g.getAttribute(a)); g.setIndex(new T.BufferAttribute(b64(R.limbs[k], Uint16Array), 1)); g.computeBoundingSphere(); M.limbs[k] = g; } }
  for (const n in G.piv) G.o.remove(G.piv[n]); G.piv = null;
  const bones = R.bones.map(([n]) => Object.assign(new T.Bone(), { name: n })), B = {};
  R.bones.forEach(([n, p, h], i) => { const ph = p >= 0 ? R.bones[p][2] : [0, 0, 0]; bones[i].position.set(h[0] - ph[0], h[1] - ph[1], h[2] - ph[2]); if (p >= 0) bones[p].add(bones[i]); B[n] = bones[i]; });
  const body = new T.SkinnedMesh(M.skin, mat); body.add(bones[0]); body.frustumCulled = false; G.o.add(body); G.o.updateMatrixWorld(true); body.bind(new T.Skeleton(bones));
  G.B = B; G.body = body; G.lost = {}; G.held = {}; G.bh0 = B.hips.position.clone(); if (R.clips && CFG.clips.on) clipLoad(G, R);
  if (e.def.gun) { const D = e.def, GM = model(D.gun), GD = window.AI_MODELS[D.gun]; if (GM) { const mount = new T.Group(), gm = new T.Mesh(GM.g, GM.mat), gs = D.gunLen / (G.o.scale.x * D.scale); // a two-handed gun: rigid on the chest, hands kept on it by IK
    gm.scale.setScalar(gs); mount.add(gm); B.chest.add(mount); const v = (a) => new T.Vector3().fromArray(a);
    G.gun = { mount, mesh: gm, grip: { L: v(GD.grip.L), R: v(GD.grip.R) }, muzzle: v(GD.muzzle), aim: 0, kick: 0, rest: { fore: { L: B['hand.L'].position.clone(), R: B['hand.R'].position.clone() }, upper: { L: B['fore.L'].position.clone(), R: B['fore.R'].position.clone() } } }; } }
  for (const k in R.props || {}) { const n = k.split('.')[1], hb = B['hand.' + n], at = R.bones.find((b) => b[0] === 'hand.' + n)[2]; // held props (the butcher's cleavers): rigid, riding the hand bone
    if (!M.props) M.props = {}; if (!M.props[k]) { const g = new T.BufferGeometry(); for (const a of ['position', 'normal', 'uv']) g.setAttribute(a, M.g.getAttribute(a)); g.setIndex(new T.BufferAttribute(b64(R.props[k], Uint16Array), 1)); g.computeBoundingSphere(); M.props[k] = g; }
    const m = new T.Mesh(M.props[k], mat); m.position.set(-at[0], -at[1], -at[2]); hb.add(m); G.held[n] = m; }
}
function foeDropGun(e, G) { const Gn = G.gun; if (!Gn || G.gunDropped) return; G.gunDropped = true; const m = Gn.mesh; scene.attach(m); const r = () => (Math.random() - 0.5);
  FOE.flying.push({ g: m, v: new T.Vector3(r() * 3, 2 + Math.random() * 2, r() * 3), spin: new T.Vector3(r() * 6, r() * 6, r() * 6), t: e.def.corpseLife || 10, lie: 0.06, flat: (g) => g.rotation.set(0, Math.random() * 6.3, Math.PI / 2) }); } // it lies on its side
function foePop(e, how, dir, force = 4) { // killEnemy hands its model enemies here (a bomber's blast itself comes from killEnemy)
  if (e.gb) foeDropGun(e, e.gb); const G = e.gb, p = e.root.position, s = e.root.scale.x * G.o.scale.x, yaw = e.root.rotation.y;
  if (!e.def.bomb && !e.def.burstDeath && how !== 'boom' && G.B) { scene.attach(G.o); scene.remove(e.root); G.mat.emissive.copy(G.em0); if (how === 'burn' || how === 'ash' || how === 'zap') { G.mat.color.setHex(how === 'zap' ? 0x302830 : 0x2a2018); fxSprite(_v.copy(p).setY(p.y + 1.2), 0.6, 3, 2.4, false, 0x302820, 1); if (how === 'zap') sparks(_v.copy(p).setY(p.y + 1.2), 20, 0x80c0ff); } /* fire, the microwave and the tesla leave him charred */ blood(_v.copy(p).setY(p.y + 1.2), _v2.set(0, 1, 0), 16, 4); sfx.splat(); if (brutalDeath(e, G, dir, force, how)) return; FOE.corpses.push(ragdoll(e, G, dir, force)); return; } // a skinned body goes limp and drops as a ragdoll
  if (!e.def.bomb && !e.def.burstDeath && how !== 'boom') { // an ordinary kill: falls flat on its back and lies there
    scene.attach(G.o); scene.remove(e.root); G.o.rotation.reorder('YXZ'); G.o.rotation.z = 0; blood(_v.copy(p).setY(p.y + 1.2), _v2.set(0, 1, 0), 16, 4); sfx.splat(); if (G.piv) for (const n in G.piv) G.piv[n].rotation.set(0, 0, 0); if (G.B) { for (const n in G.B) G.B[n].rotation.set(0, 0, 0); G.B['upper.L'].rotation.z = -0.5; G.B['upper.R'].rotation.z = 0.5; G.B.head.rotation.z = 0.5; } G.mat.emissive.copy(G.em0);
    FOE.corpses.push({ o: G.o, t: 0, y0: G.o.position.y, y1: floorAt(p.x, p.z) + G.F.M.size[2] * s * 0.35, life: e.def.corpseLife }); return; }
  if (e.root.parent) scene.remove(e.root); e.def.bomb ? sfx.splat() : (sfx.splat(), sfx.splat());
  const parts = [];
  for (const c of G.F.chunks) { const m = new T.Mesh(c.g, G.mat), g = new T.Group(); parts.push(g); m.position.set(-c.x, -c.y, 0); g.add(m); g.scale.setScalar(s);
    const lx = c.x * s, ly = G.y0 * e.root.scale.x + c.y * s; g.position.set(p.x + Math.cos(yaw) * lx, p.y + ly, p.z - Math.sin(yaw) * lx); g.rotation.y = yaw; scene.add(g);
    const a = Math.atan2(lx, 1) + yaw + (Math.random() - 0.5) * 2, v = 4 + Math.random() * 7;
    FOE.flying.push({ g, v: new T.Vector3(Math.sin(a) * v, 4 + Math.random() * 6, Math.cos(a) * v), spin: new T.Vector3((Math.random() - 0.5) * 14, (Math.random() - 0.5) * 8, (Math.random() - 0.5) * 14), t: e.def.chunkLife * (0.8 + Math.random() * 0.4), lie: 0.12 * s }); }
  if (parts.length) for (const sp of SPURTS) { let o = sp.m; while (o && o !== G.o) o = o.parent; if (!o) continue; sp.m.getWorldPosition(_v); let best = parts[0]; for (const g of parts) if (g.position.distanceTo(_v) < best.position.distanceTo(_v)) best = g; best.attach(sp.m); } // his wounds' jets ride the piece they were on, not the spot he stood
  const cr = e.def.crumbs; for (let k = 0; k < 40; k++) emit(GIBS, p.x, p.y + 1, p.z, (Math.random() - 0.5) * 10, 2 + Math.random() * 7, (Math.random() - 0.5) * 10, 0.05 + Math.random() * 0.07, _c.setRGB(cr[0], cr[1], cr[2]), 0); // crumbs
}
// a wound where a shot hit: the ray is cast again at the visible model, and a mark is stuck to the bone or part it landed on
const WOUND = {};
function woundTex(kind) { if (WOUND[kind]) return WOUND[kind]; const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'), bite = kind === 'bite';
  for (let k = 0; k < 9; k++) { const a = Math.random() * 6.3, r = k ? 6 + Math.random() * 10 : 0, s = k ? 5 + Math.random() * 7 : 16; g.fillStyle = bite ? (k ? '#3a1d0a' : '#2a1406') : (k ? '#6a0606' : '#3a0202'); g.beginPath(); g.arc(32 + Math.cos(a) * r, 32 + Math.sin(a) * r, s, 0, 7); g.fill(); }
  g.fillStyle = bite ? '#c89050' : '#a01010'; for (let k = 0; k < 12; k++) { const a = Math.random() * 6.3, r = 18 + Math.random() * 10; g.beginPath(); g.arc(32 + Math.cos(a) * r, 32 + Math.sin(a) * r, 1 + Math.random() * 2.5, 0, 7); g.fill(); } // spatter, or crumbs round a bite
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; return (WOUND[kind] = new T.MeshBasicMaterial({ map: t, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4 })); }
// ---------- arterial spurts: a rare bullet wound pumps a stream of blood in time with a heartbeat, weakening as it runs out (CFG.bleeder) ----------
const SPURTS = [], _sp1 = new T.Vector3(), _sp2 = new T.Vector3(), _sp3 = new T.Vector3(), _sp4 = new T.Vector3(), SPURT_N = 72;
const spurtMat = new T.MeshBasicMaterial({ color: 0x3a0306, side: T.DoubleSide }); // the jet is a thin ribbon of liquid drawn through the path its blood has taken (not separate drops)
function spurtMesh() { const g = new T.BufferGeometry(), P = new Float32Array(SPURT_N * 2 * 3), I = []; for (let k = 0; k < SPURT_N - 1; k++) { const a = k * 2; I.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
  g.setAttribute('position', new T.BufferAttribute(P, 3).setUsage(T.DynamicDrawUsage)); g.setIndex(I); const m = new T.Mesh(g, spurtMat); m.frustumCulled = false; scene.add(m); return m; }
// a severed limb's stump: a few thicker jets from the joint, pumping outward and up, on whatever is left of the body (alive or not)
function stumpSpurt(parent, at, dir) { const S = CFG.bleeder, a = new T.Object3D(); a.position.copy(at); a.lookAt(_sp3.copy(at).add(dir)); parent.attach(a);
  for (let n = 0; n < S.stumpJets; n++) SPURTS.push({ m: a, t: 0, dur: S.stumpTime * (0.7 + Math.random() * 0.6), ph: Math.random(), ws: S.stumpWidth, ss: S.stumpSpeed * (0.8 + Math.random() * 0.4), jit: new T.Vector3((Math.random() - 0.5) * 0.7, (Math.random() - 0.5) * 0.5, (Math.random() - 0.5) * 0.7) }); }
function updateSpurts(dt) { const S = CFG.bleeder; camera.getWorldPosition(_sp4);
  for (let i = SPURTS.length - 1; i >= 0; i--) { const s = SPURTS[i]; s.t += dt; const on = s.t < s.dur && s.m.parent; if (!s.pts) { s.pts = []; s.mesh = spurtMesh(); }
    if (on) { const life = 1 - s.t / s.dur, beat = Math.max(0, Math.sin((s.t * S.beat + s.ph) * Math.PI * 2)) ** 2, k = (0.3 + 0.7 * beat) * life; s.m.getWorldPosition(_sp1); _sp2.set(0, 0, 1).transformDirection(s.m.matrixWorld); if (s.jit) _sp2.add(s.jit).normalize();
      const v = S.speed * (0.35 + k) * (s.ss || 1); s.pts.unshift({ p: _sp1.clone(), v: _sp2.clone().multiplyScalar(v).add(_sp3.set(0, 0.5, 0)), w: S.width * (s.ws || 1) * (0.5 + 0.5 * k) }); if (s.pts.length > SPURT_N) s.pts.length = SPURT_N; } // a new bead of the jet leaves the wound
    for (let k = s.pts.length - 1; k >= 0; k--) { const q = s.pts[k]; q.v.y -= 22 * dt; q.p.addScaledVector(q.v, dt); const fl = floorAt(q.p.x, q.p.z); if (q.p.y < fl + 0.02) { if (Math.random() < S.splash) splat(q.p.x, 0, q.p.z, 0, 0, 0.18 + Math.random() * 0.2); s.pts.length = k; } } // the jet ends where it hits the floor, pooling there
    const P = s.mesh.geometry.attributes.position, n = s.pts.length;
    for (let k = 0; k < n; k++) { const a = s.pts[k].p, b = s.pts[Math.min(n - 1, k + 1)].p, c = s.pts[Math.max(0, k - 1)].p; _sp1.subVectors(b, c); _sp2.subVectors(a, _sp4); _sp3.crossVectors(_sp1, _sp2).normalize().multiplyScalar(s.pts[k].w * (1 - 0.4 * k / SPURT_N)); // a ribbon facing the camera
      P.setXYZ(k * 2, a.x + _sp3.x, a.y + _sp3.y, a.z + _sp3.z); P.setXYZ(k * 2 + 1, a.x - _sp3.x, a.y - _sp3.y, a.z - _sp3.z); }
    P.needsUpdate = true; s.mesh.geometry.setDrawRange(0, Math.max(0, n - 1) * 6);
    if (!on && !n) { scene.remove(s.mesh); s.mesh.geometry.dispose(); SPURTS.splice(i, 1); } } }
function foeWound(e, origin, dir) {
  const G = e.gb; if (!G) return; G.pain0 = -1; FOE.ray = FOE.ray || new T.Raycaster(); FOE.ray.set(origin, dir); FOE.ray.far = 200;
  G.o.updateMatrixWorld(true); const h = FOE.ray.intersectObject(G.o, true)[0]; if (!h || !h.face) { if (G.B) foeHit(e, 'chest', dir, null, forceK(e)); return; }
  let bone = null; if (G.B) { const si = G.body.geometry.getAttribute('skinIndex'), sw = G.body.geometry.getAttribute('skinWeight'); let best = 0; for (let j = 0; j < 4; j++) if (sw.getComponent(h.face.a, j) > sw.getComponent(h.face.a, best)) best = j; bone = G.body.skeleton.bones[si.getComponent(h.face.a, best)]; foeHit(e, bone.name, dir, h.point, forceK(e)); brutalHit(e, bone.name, h.point, h.face.normal.clone().transformDirection(h.object.matrixWorld)); } // the body reacts where the shot landed
  if (G.wounds >= e.def.wounds) return;
  const n = h.face.normal.clone().transformDirection(h.object.matrixWorld), s = e.def.woundSize * (0.7 + Math.random() * 0.6), m = new T.Mesh(FOE.quad = FOE.quad || new T.PlaneGeometry(1, 1), woundTex(e.def.bomb ? 'bite' : 'blood'));
  m.scale.set(s, s, 1); m.position.copy(h.point).addScaledVector(n, 0.01); m.lookAt(h.point.clone().add(n)); m.rotateZ(Math.random() * 6.3); scene.add(m);
  const host = bone || h.object.parent; if (Math.random() < CFG.bleeder.chance && !e.def.bomb) SPURTS.push({ m, t: 0, dur: CFG.bleeder.time * (0.7 + Math.random() * 0.6), ph: Math.random() }); // now and then a shot opens an artery
  host.attach(m); G.wounds++; }
function foeLimb(e, part) { // the hidden body lost a limb: the model's goes too, flying off with the hidden chunk
  const G = e.gb, k = part.name; let geo = null; G.o.updateMatrixWorld(true); if (part.sprite) part.sprite.visible = false; // the hidden body's own art for the piece stays hidden
  if (G.B) { const root = { armL: 'upper.L', armR: 'upper.R', legL: 'thigh.L', legR: 'thigh.R', head: 'head' }[k]; if (!root || G.lost[k]) return; G.lost[k] = true; { const rb = G.B[root], pb = rb.parent, at = rb.getWorldPosition(new T.Vector3()), d = at.clone().sub(pb.getWorldPosition(new T.Vector3())).normalize(); d.y += 0.5; stumpSpurt(pb, at, d); brutalStump(e, G, root, k); } /* the stump pumps, capped with meat and bone */ G.B[root].scale.setScalar(0.001); geo = G.F.M.limbs[k]; }
  else if (G.piv[k]) { if (!G.piv[k].visible) return; G.piv[k].visible = false; geo = G.piv[k].children[0]; }
  if (!geo) return; const m = geo.isMesh ? geo.clone() : new T.Mesh(geo, G.mat); if (geo.isMesh) { scene.add(m); geo.matrixWorld.decompose(m.position, m.quaternion, m.scale); }
  else { scene.add(m); G.o.matrixWorld.decompose(m.position, m.quaternion, m.scale); } part.pivot.attach(m);
  // the piece is centred on the flying chunk's pivot, and the chunk's resting size is set from the piece itself, so a kicked head rolls on
  // the floor and a lost limb lies on it (the hidden body's own sizes are for its painted art, not for this model)
  const L = limbBounds(m.geometry), sc = m.getWorldScale(new T.Vector3()).x, c = part.pivot.worldToLocal(L.c.clone().applyMatrix4(m.matrixWorld)); m.position.sub(c);
  if (k === 'head') part.headR = L.r * sc * 0.85 / e.scale; else part.minHalf = L.half * sc / e.scale; }
function limbBounds(g) { // centre, radius and smallest half-size of the triangles an index actually uses (its position buffer is the whole body's)
  if (g.userData.lb) return g.userData.lb; const P = g.getAttribute('position'), I = g.index ? g.index.array : null, lo = new T.Vector3(1e9, 1e9, 1e9), hi = new T.Vector3(-1e9, -1e9, -1e9), v = new T.Vector3();
  const n = I ? I.length : P.count; for (let i = 0; i < n; i++) { v.fromBufferAttribute(P, I ? I[i] : i); lo.min(v); hi.max(v); }
  const c = lo.clone().add(hi).multiplyScalar(0.5), s = hi.clone().sub(lo); return (g.userData.lb = { c, r: Math.max(s.x, s.y, s.z) / 2, half: Math.min(s.x, s.y, s.z) / 2 }); }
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
// The gunner's carbine (def.gun): held in a bladed stance (upper body turned toward the gun hand, the head turned back to the target),
// at a low ready while he walks and brought up to aim while he fires; each shot kicks it back. Both hands stay on it: two-bone IK
// bends each arm so its wrist reaches the grip (right hand) or the foregrip (left), elbows out and down.
const _ik = { a: new T.Vector3(), b: new T.Vector3(), c: new T.Vector3(), q: new T.Quaternion() };
function ikPoint(bone, childRest, target) { const { a, b, c, q } = _ik; bone.parent.updateMatrixWorld(true); bone.parent.getWorldQuaternion(q).invert(); bone.getWorldPosition(a);
  bone.quaternion.setFromUnitVectors(c.copy(childRest).normalize(), b.copy(target).sub(a).applyQuaternion(q).normalize()); bone.updateMatrixWorld(true); }
function ikArm(G, n, target, pole) { const B = G.B, up = B['upper.' + n], R = G.gun.rest, S = up.getWorldPosition(new T.Vector3()), s = up.getWorldScale(new T.Vector3()).x;
  const la = R.upper[n].length() * s, lb = R.fore[n].length() * s, tv = target.clone().sub(S), d = Math.min(Math.max(tv.length(), 1e-4), (la + lb) * 0.999), dir = tv.normalize();
  const ca = Math.max(-1, Math.min(1, (la * la + d * d - lb * lb) / (2 * la * d))), sa = Math.sqrt(1 - ca * ca), m = pole.clone().sub(dir.clone().multiplyScalar(pole.dot(dir))).normalize();
  ikPoint(up, R.upper[n], S.clone().addScaledVector(dir, la * ca).addScaledVector(m, la * sa)); ikPoint(B['fore.' + n], R.fore[n], S.clone().addScaledVector(dir, d)); }
function gunPose(e, G) {
  const B = G.B, Gn = G.gun, D = e.def, firing = e.burst > 0 || gt < (e.atkT || 0) + 0.35; Gn.aim += ((firing ? 1 : 0) - Gn.aim) * 0.35; Gn.kick *= 0.55; const a = Gn.aim, bl = D.bladed;
  B.spine.rotation.y += bl * 0.5; B.chest.rotation.y += bl * 0.5; B.neck.rotation.y -= bl * 0.45; B.head.rotation.y -= bl * 0.45; // bladed: shoulders turned, eyes on the target
  if (a > 0.01) { const c = B.chest.getWorldPosition(_ik.a), dx = player.pos.x - c.x, dz = player.pos.z - c.z; B.chest.rotation.x += Math.atan2(c.y - (player.pos.y + 1.2), Math.hypot(dx, dz)) * a; } // tilt to aim up or down at him
  Gn.mount.position.fromArray(D.gunMount); Gn.mount.position.z -= 0.02 * Gn.kick; Gn.mount.rotation.set(D.gunLow * (1 - a) - 0.15 * Gn.kick, D.gunYaw, 0); // low ready, raised to aim, kicked by each shot
  G.o.updateMatrixWorld(true); const q = G.o.getWorldQuaternion(new T.Quaternion()), pole = (sx) => new T.Vector3(sx * 0.6, -1, -0.2).applyQuaternion(q).normalize();
  for (const n of ['R', 'L']) if (!G.lost['arm' + n]) { ikArm(G, n, Gn.mesh.localToWorld(Gn.grip[n].clone()), pole(n === 'R' ? 1 : -1));
    const h = B['hand.' + n]; h.parent.getWorldQuaternion(_ik.q).invert(); h.quaternion.setFromUnitVectors(new T.Vector3(n === 'R' ? 1 : -1, 0, 0), Gn.mesh.getWorldDirection(_ik.b).applyQuaternion(_ik.q).normalize()); } } // each hand lies along the gun
function gunMuzzle(e) { const Gn = e.gb && e.gb.gun; return Gn && !e.gb.gunDropped ? Gn.mesh.localToWorld(Gn.muzzle.clone()) : null; } // where the gunner's shots leave (src/combat.js tracerShot)
// ---------- hit reactions: procedural, physics-driven (CFG.react) ----------
// Every bone of a skinned enemy carries a damped spring on its bend (x), twist (y) and lean (z). A hit kicks the springs of the bone it
// landed on and its neighbours, in the direction the shot travelled, with a twist from how far off-centre it struck: a head shot snaps
// the head back, a shoulder hit spins the chest and flings the arm, a leg hit buckles the knee and drops the body. The springs ring
// out and settle on their own, so rapid fire builds into a hunched, staggering push instead of a twitch, and the walk carries on under it.
const REACT_CHAIN = { head: [['head', 1], ['neck', 0.7], ['chest', 0.3]], neck: [['head', 0.8], ['neck', 0.8], ['chest', 0.4]],
  chest: [['chest', 1], ['spine', 0.7], ['head', 0.45], ['upper.L', 0.35], ['upper.R', 0.35]], spine: [['spine', 1], ['chest', 0.6], ['hips', 0.3], ['head', 0.3]], hips: [['hips', 0.7], ['spine', 0.6], ['thigh.L', 0.3], ['thigh.R', 0.3]] };
for (const s of ['L', 'R']) { REACT_CHAIN['upper.' + s] = [['upper.' + s, 1.4], ['fore.' + s, 0.9], ['chest', 0.5], ['spine', 0.2]]; REACT_CHAIN['fore.' + s] = [['fore.' + s, 1.4], ['upper.' + s, 0.8], ['hand.' + s, 0.6], ['chest', 0.25]]; REACT_CHAIN['hand.' + s] = REACT_CHAIN['fore.' + s];
  REACT_CHAIN['thigh.' + s] = [['hips', 0.45], ['spine', 0.3]]; REACT_CHAIN['shin.' + s] = [['hips', 0.3], ['spine', 0.15]]; REACT_CHAIN['foot.' + s] = REACT_CHAIN['shin.' + s]; } // a leg hit buckles the knee (below), it does not swing the leg
const forceK = (e) => (e.hitF != null ? Math.max(CFG.force.minK, Math.min(CFG.force.maxK, e.hitF / CFG.force.ref)) : 1); // a shot's force against the reference: how hard the body reacts
function foeHit(e, bone, dir, point, k = 1) { const G = e.gb, R = CFG.react; if (!G || !G.B) return; if (!REACT_CHAIN[bone]) bone = 'chest';
  if (!G.sp) G.sp = {}; const y = e.root.rotation.y, fx = Math.sin(y), fz = Math.cos(y), dl = Math.hypot(dir.x, dir.z) || 1, dx = dir.x / dl, dz = dir.z / dl;
  const f = dx * fx + dz * fz, sd = dx * fz - dz * fx; let tw = 0; if (point) { const ox = point.x - e.root.position.x, oz = point.z - e.root.position.z; tw = (oz * dx - ox * dz) * R.twist; } // off-centre hits spin the body
  const m = R.kick * k * (0.8 + Math.random() * 0.4); for (const [n, w] of REACT_CHAIN[bone]) { const s = G.sp[n] || (G.sp[n] = [0, 0, 0, 0, 0, 0]); s[3] += f * m * w; s[4] += tw * m * w; s[5] -= sd * m * w * R.lean; }
  if (bone.startsWith('thigh') || bone.startsWith('shin') || bone.startsWith('foot')) G.dipV = (G.dipV || 0) + R.buckle * k; else G.dipV = (G.dipV || 0) + R.buckle * 0.25 * k; // a leg hit buckles the knees
  e.kb.x += dx * R.shove * k; e.kb.z += dz * R.shove * k; G.lastHit = { bone, dir: new T.Vector3(dx, 0, dz), t: gt }; G.hitT = gt; }
function foeReact(G, dt) { if (!isFinite(G.dip)) G.dip = 0; if (!isFinite(G.dipV)) G.dipV = 0; const R = CFG.react, n = Math.max(1, Math.ceil(dt * 120)), h = dt / n; // spring step: a few sub-steps a frame, so it never explodes
  for (let i = 0; i < n; i++) { if (G.sp) for (const k in G.sp) { const s = G.sp[k]; for (let a = 0; a < 3; a++) { s[a + 3] += (-R.stiff * s[a] - R.damp * s[a + 3]) * h; s[a] = Math.max(-R.max, Math.min(R.max, s[a] + s[a + 3] * h)); } }
    G.dip = G.dip || 0; G.dipV = (G.dipV || 0) + (-R.stiff * 0.7 * G.dip - R.damp * G.dipV) * h; G.dip = Math.max(0, Math.min(R.dipMax, G.dip + G.dipV * h)); if (G.dip === 0 && G.dipV < 0) G.dipV = 0; } }
// ---------- motion-captured clips (a model that has them, e.g. the convict's Mixamo set): walk and run blended by speed and stepped by
// the ground actually covered (no skating), the idle look-round when he stands, a punch timed so the fist lands as the hit does ----------
const _kq = new T.Quaternion(), _kq2 = new T.Quaternion(), _kv = new T.Vector3(), _kv2 = new T.Vector3(), _kv3 = new T.Vector3();
function clipLoad(G, R) { const b64 = (x) => new Float32Array(Uint8Array.from(atob(x), (c) => c.charCodeAt(0)).buffer), C = R.clipsC || {}; if (!R.clipsC) for (const k in R.clips) { const c = R.clips[k]; C[k] = { fps: c.fps, n: c.n, q: b64(c.q), hip: b64(c.hip), hit: c.hit, len: (c.n - 1) / c.fps }; } G.clips = R.clipsC = C; /* decoded once per model: spawns hitched on it */ G.bn = R.bones.map((b) => b[0]); G.cph = Math.random(); G.cid = Math.random() * 6; }
function clipSample(G, c, t, loop, out, w) { const f = (loop ? ((t / c.len) % 1 + 1) % 1 * (c.n - 1) : Math.min(c.n - 1, Math.max(0, t * c.fps))), i = Math.floor(f), u = f - i, j = loop ? (i + 1) % c.n : Math.min(c.n - 1, i + 1), nb = G.bn.length;
  for (let b = 0; b < nb; b++) { _kq.fromArray(c.q, (i * nb + b) * 4); _kq2.fromArray(c.q, (j * nb + b) * 4); _kq.slerp(_kq2, u); const bone = G.B[G.bn[b]]; if (w >= 1) bone.quaternion.copy(_kq); else bone.quaternion.slerp(_kq, w); }
  _kv.fromArray(c.hip, i * 3).lerp(_kv2.fromArray(c.hip, j * 3), u); if (w >= 1) out.copy(_kv); else out.lerp(_kv, w); }
function clipPose(e, G, run) { const C = G.clips, K = CFG.clips, now = gt, dt = Math.min(0.1, now - (G.clipT ?? now)), hip = G.B.hips.position; G.clipT = now;
  const spd = G.spd || 0, wr = Math.min(1, Math.max(0, (spd - K.walkSpeed) / (K.runSpeed - K.walkSpeed))), cyc = (K.walkCycle + (K.runCycle - K.walkCycle) * wr) * e.scale; G.cph += dt * spd / cyc; // the cycle steps with the ground covered
  if (run < 0.06) { G.cid += dt; clipSample(G, C.Short_Breathe_and_Look_Around, G.cid, true, hip, 1); } // standing: breathing, looking round
  else { clipSample(G, C.Walking, G.cph * C.Walking.len, true, hip, 1); if (wr > 0) clipSample(G, C.Running, G.cph * C.Running.len, true, hip, wr); if (run < 0.25) { const k = 1 - run / 0.25; G.cid += dt; clipSample(G, C.Short_Breathe_and_Look_Around, G.cid, true, hip, k * 0.8); } }
  const w = e.windT ? 1 - Math.max(0, e.windT - gt) / CFG.meleeWindup : -1, tp = !e.windT && e.atkT ? gt - (e.atkT - 0.15) : -1; // the punch: the wind-up plays the clip up to its hit, the hit lands with the fist
  if (w >= 0 || (tp >= 0 && tp < K.recover)) { if (!G.pc) G.pc = Math.random() < K.combo ? C.Punch_Combo : C.Forward_punch; const c = G.pc, t = w >= 0 ? w * c.hit : c.hit + tp * K.after, fade = w >= 0 ? Math.min(1, w * 4) : 1 - Math.max(0, tp - K.recover * 0.6) / (K.recover * 0.4); clipSample(G, c, t, false, _kv3.copy(hip), fade); }
  else G.pc = null;
  hip.x = G.bh0.x; hip.z = G.bh0.z; } // in place: the game moves him
function foePose(e, G, run, s, dt) { // the skinned body, bone by bone: walk, knife, flinch
  const B = G.B, kn = e.def.knife, h = G.hurt, c = Math.cos(G.ph);
  for (const n in B) B[n].rotation.set(0, 0, 0); G.dtp = dt;
  const crawling = e.crawl && (e.crawlK ?? 1) >= 1; if (G.clips && !crawling) clipPose(e, G, run); else if (!crawling) {
  // The walk, built on the classic cycle: contact (legs apart, body lowest), passing (one leg swinging through, body highest).
  // Legs: the thigh swings; the knee folds while its leg swings forward and stays a little bent on contact; the foot lifts its toe on
  // the way in and pushes off behind. Pelvis: turns toward the leading leg and drops over the swinging one. The spine and chest turn
  // against the pelvis, the head undoes most of that so the eyes stay level, and each forearm trails its upper arm (overlap).
  const S = Math.sin(G.ph), C = Math.cos(G.ph), r = run, wd = e.def.waddle || 0, dn = e.def.armDown || 0, t = gt + e.t, still = 1 - r;
  B['thigh.L'].rotation.x = -S * 0.55 * r; B['thigh.R'].rotation.x = S * 0.55 * r;
  B['shin.L'].rotation.x = r * (0.12 + 0.95 * Math.max(0, C) ** 1.5); B['shin.R'].rotation.x = r * (0.12 + 0.95 * Math.max(0, -C) ** 1.5);
  B['foot.L'].rotation.x = -B['shin.L'].rotation.x * 0.45 + r * 0.25 * Math.max(0, S); B['foot.R'].rotation.x = -B['shin.R'].rotation.x * 0.45 + r * 0.25 * Math.max(0, -S);
  B.hips.rotation.set(0, S * 0.16 * r, (C * 0.06 + S * wd) * r + Math.sin(t * 0.9) * 0.03 * still); // weight shifts from foot to foot when he stands
  B.spine.rotation.set(0.06 + 0.1 * r, -S * 0.2 * r, -(C * 0.05 + S * wd * 0.6) * r); B.chest.rotation.set(Math.sin(t * 1.9) * 0.03, -S * 0.1 * r, 0); // lean in with speed; breathe
  const loll = e.def.loll ?? 0.4; B.neck.rotation.set(-0.04 * r, S * 0.12 * r, (C * 0.04 + S * wd) * r * 0.6);
  B.head.rotation.set(Math.sin(t * 1.7) * 0.08 * loll - 0.06 * r + C * C * 0.04 * r, S * 0.14 * r + Math.sin(t * 0.9) * 0.25 * loll, Math.sin(t * 3.1) * 0.12 * loll); // a nod with each step
  B['upper.L'].rotation.set(S * 0.5 * r + Math.sin(t * 1.9) * 0.03 * still, 0, dn); B['upper.R'].rotation.set(-S * 0.5 * r + Math.sin(t * 1.9 + 1) * 0.03 * still, 0, -dn);
  if (dn) { B['fore.L'].rotation.y = 0.2 + 0.4 * r * Math.max(0, -Math.sin(G.ph - 0.6)); B['fore.R'].rotation.y = -(0.2 + 0.4 * r * Math.max(0, Math.sin(G.ph - 0.6))); } // lowered arms: elbows bend more as each arm swings forward, a beat late
  else if (e.def.armHang) { B['fore.L'].rotation.x = -(0.3 + 0.35 * r * Math.max(0, -Math.sin(G.ph - 0.6))); B['fore.R'].rotation.x = -(0.3 + 0.35 * r * Math.max(0, Math.sin(G.ph - 0.6))); } // arms modelled hanging: elbows bend on x
  else { B['fore.L'].rotation.z = -0.3 - Math.abs(S) * 0.3 * r; }
  if (e.def.smash) { const w = e.windT ? 1 - Math.max(0, e.windT - gt) / CFG.meleeWindup : 0, tp = !e.windT && e.atkT ? gt - (e.atkT - 0.15) : -1, k = tp >= 0 && tp < 0.5 ? (tp < 0.1 ? tp / 0.1 : 1 - Math.max(0, tp - 0.25) / 0.25) : 0; // the smash: both fists raised overhead, then brought down together
    if (w || k) { const up = w ? w : 1 - k; for (const n of ['L', 'R']) { B['upper.' + n].rotation.x = -2.7 * up - 0.9 * k; B['fore.' + n].rotation.x = -0.7 * up - 0.2 * k; B['upper.' + n].rotation.z = (n === 'R' ? -1 : 1) * 0.25 * up; }
      B.spine.rotation.x += -0.25 * w + 0.45 * k; B.chest.rotation.x += -0.2 * w + 0.35 * k; B.head.rotation.x += 0.2 * w - 0.2 * k; B['shin.L'].rotation.x += 0.35 * k; B['shin.R'].rotation.x += 0.35 * k; B['thigh.L'].rotation.x -= 0.25 * k; B['thigh.R'].rotation.x -= 0.25 * k; } }
  if (e.def.punch) { // the punch: fist drawn back by the shoulder on the wind-up, snapped straight out, held a beat, then pulled back
    const w = e.windT ? 1 - Math.max(0, e.windT - gt) / CFG.meleeWindup : 0, tp = !e.windT && e.atkT ? gt - (e.atkT - 0.15) : -1, ext = tp >= 0 && tp < 0.45 ? (tp < 0.07 ? tp / 0.07 : 1 - Math.max(0, tp - 0.2) / 0.25) : 0;
    if (w || ext) { if (!G.pn) G.pn = Math.random() < 0.5 ? 'L' : 'R'; const n = G.pn, U = B['upper.' + n], F = B['fore.' + n], sg = n === 'R' ? 1 : -1, cock = w ? w : 1 - ext;
      if (w) { U.rotation.set(0.6 * w, 0, -sg * dn); F.rotation.set(0, -sg * 2.1 * w, 0); } // elbow back, forearm bent up in front (y bends the elbow forward on a lowered arm)
      else { U.rotation.set(0, -sg * 1.5 * ext, -sg * dn * (1 - ext)); F.rotation.set(0, -sg * 0.15 * ext, 0); } // the arm swings out straight in front at shoulder height
      B.spine.rotation.y += sg * (0.4 * w - 0.45 * ext); B.chest.rotation.x += 0.12 * ext - 0.08 * w; /* the punching shoulder turns back on the wind-up and drives forward with the fist */ B['thigh.' + (n === 'R' ? 'L' : 'R')].rotation.x -= 0.35 * ext; }
    else G.pn = null; }
  if (kn) { const w = e.windT ? 1 - Math.max(0, e.windT - gt) / CFG.meleeWindup : 0, sl = !e.windT && e.atkT > gt ? 1 - (e.atkT - gt) / 0.15 : 0, U = B['upper.' + kn], F = B['fore.' + kn], sg = kn === 'R' ? 1 : -1;
    if (w > 0) { U.rotation.set(-0.9 * w, 0, sg * (1.9 * w - dn * (1 - w))); F.rotation.z = sg * 0.9 * w; B.spine.rotation.y += -sg * 0.45 * w; B.chest.rotation.x -= 0.2 * w; } // knife raised high, body wound back
    else if (sl > 0) { const q = 1 - sl; U.rotation.set(-0.9 * q + 0.8 * sl, 0, sg * (1.9 * q - (0.5 + dn * 0.6) * sl)); F.rotation.z = sg * 0.9 * q; B.spine.rotation.y += sg * (0.5 * sl - 0.45 * q); B.chest.rotation.x += 0.35 * sl; } } // and hacked down across
  if (e.def.frantic) { const f = e.fuseT ? 1.6 : 1, q = gt * 1.7 + e.t; B.spine.rotation.z += Math.sin(q * 7.6) * 0.09 * f; B.chest.rotation.y += Math.sin(q * 5.3) * 0.12 * f; B.head.rotation.x += Math.sin(q * 9.1) * 0.18 * f; B.head.rotation.z += Math.sin(q * 6.7) * 0.25 * f; // a maniac's lurch and twitch, wilder once the fuse is lit
    B['thigh.L'].rotation.x *= 1.25; B['thigh.R'].rotation.x *= 1.25; B['shin.L'].rotation.x *= 1.3; B['shin.R'].rotation.x *= 1.3; } /* high knees */
  }
  if (G.gun && !crawling) gunPose(e, G); const A = G.thr; if (A) throwPose(e, G, A); brutalPose(e, G); // the throw, blended over the walk; wounds, limps, crawls
  if (G.sp) for (const n in G.sp) { const b = B[n], q = G.sp[n]; if (!b) continue; b.rotation.x += q[0]; b.rotation.y += q[1]; b.rotation.z += n.endsWith('.L') ? -Math.abs(q[2]) - Math.abs(q[0]) * 0.6 : n.endsWith('.R') ? Math.abs(q[2]) + Math.abs(q[0]) * 0.6 : q[2]; } /* hit reaction springs; arms fly outward */
  if (G.dip > 0) { const d = G.dip / CFG.react.dipMax; for (const s of ['L', 'R']) { B['thigh.' + s].rotation.x -= 0.9 * d; B['shin.' + s].rotation.x += 1.5 * d; B['foot.' + s].rotation.x -= 0.6 * d; } B.spine.rotation.x += 0.35 * d; } /* knees buckle, the body folds forward over them */
  if (e.def.armless) for (const n of ['upper.L', 'upper.R', 'fore.L', 'fore.R', 'hand.L', 'hand.R']) B[n].rotation.set(0, 0, 0); // arms bound in the jacket: they ride the chest
}
// Ragdoll: a point at every bone's head, held apart by sticks (each bone, plus braces that keep the torso and hips in one piece),
// moved by Verlet integration under gravity and stopped by the floor; each frame every bone is turned to point at its child's point.
const RAG_KID = { hips: 'spine', spine: 'chest', chest: 'neck', neck: 'head', 'upper.L': 'fore.L', 'fore.L': 'hand.L', 'upper.R': 'fore.R', 'fore.R': 'hand.R', 'thigh.L': 'shin.L', 'shin.L': 'foot.L', 'thigh.R': 'shin.R', 'shin.R': 'foot.R' };
const RAG_BRACE = [['hips', 'chest'], ['hips', 'neck'], ['spine', 'neck'], ['chest', 'head'], ['upper.L', 'upper.R'], ['upper.L', 'spine'], ['upper.R', 'spine'], ['upper.L', 'neck'], ['upper.R', 'neck'], ['thigh.L', 'thigh.R'], ['thigh.L', 'spine'], ['thigh.R', 'spine'], ['upper.L', 'hips'], ['upper.R', 'hips']];
function ragdoll(e, G, dir, force) {
  const L0 = G.lastHit, head = !!(L0 && gt - L0.t < 0.25 && (L0.bone === 'head' || L0.bone === 'neck')), yaw = e.root.rotation.y, fwd = new T.Vector3(Math.sin(yaw), 0, Math.cos(yaw)); // a head shot drops it where it stands: the knees go, then it slumps
  const R = CFG.ragdoll, B = G.B, names = Object.keys(B), P = {}, kv = new T.Vector3(dir ? dir.x : 0, 0, dir ? dir.z : 1).normalize().multiplyScalar(head ? R.headPush : 1), mv = new T.Vector3(); G.o.updateMatrixWorld(true);
  for (const n of names) { const pos = B[n].getWorldPosition(new T.Vector3()), up = Math.max(0, pos.y - G.o.position.y) / 2; // the hit shoves the upper body hardest
    const v = kv.clone().multiplyScalar(force * R.push * (0.4 + up)).add(new T.Vector3((Math.random() - 0.5) * R.jitter, R.lift * up, (Math.random() - 0.5) * R.jitter));
    if (G.vel) v.addScaledVector(G.vel, R.carry); // it keeps going the way it was moving
    if (head && /shin/.test(n)) v.addScaledVector(fwd, R.kneeKick).y -= 1; else if (/shin/.test(n)) v.addScaledVector(fwd, R.knee * (0.6 + Math.random() * 0.8)); // knees fold forward: hard on a head shot, a little on any death
    if (n === 'hips') v.y -= head ? R.drop : R.drop * 0.4; // the legs give
    const L = G.lastHit; if (!head && L && gt - L.t < 0.25) { const w = n === L.bone ? 1 : (REACT_CHAIN[L.bone] || []).find((c) => c[0] === n) ? 0.5 : /thigh|shin|foot/.test(n) ? 0.05 : 0.3; if (w) v.addScaledVector(L.dir, force * R.hitKick * w).y += force * R.hitLift * w; } // the killing shot knocks its own spot hardest
    P[n] = { p: pos, q: pos.clone().addScaledVector(v, -1 / 60).sub(mv), im: 1 / (RAG_MASS[n.split('.')[0]] || 1) }; } // im: 1/mass, the torso outweighs the limbs
  let lo = 0; for (const n of names) lo = Math.max(lo, floorAt(P[n].p.x, P[n].p.z) + R.radius - P[n].p.y); if (lo > 0) for (const n of names) { P[n].p.y += lo; P[n].q.y += lo; } // a body that died sunk into a step starts on top of it
  const hp = P.hips.p, rest = {}; for (const n of names) if (!/thigh|shin|foot/.test(n)) rest[n] = P[n].p.clone().sub(hp); // the pose the upper body tries to hold
  const sticks = []; const stick = (a, b) => sticks.push([P[a], P[b], P[a].p.distanceTo(P[b].p)]);
  for (const n of names) { const par = B[n].parent; if (par && par.isBone) stick(par.name, n); } for (const [a, b] of RAG_BRACE) if (P[a] && P[b]) stick(a, b);
  const box = new T.Box3(); for (const n of names) box.expandByPoint(P[n].p); box.expandByScalar(3); const near = walls.filter((b) => b.x1 > box.min.x && b.x0 < box.max.x && b.z1 > box.min.z && b.z0 < box.max.z); // the walls and props it can fall against
  return { o: G.o, B, P, sticks, t: 0, life: e.def.corpseLife, rad: R.radius, rest, musc: head ? R.headMuscle : 1, near }; }
const RAG_MASS = { hips: 3.2, spine: 2.6, chest: 3, neck: 0.8, head: 1.6, upper: 1, fore: 0.7, hand: 0.4, thigh: 1.6, shin: 1, foot: 0.5 }; // relative masses, roughly a body's
const _rf = new T.Vector3(), _ra = new T.Vector3(), _ru = new T.Vector3(), _ro = new T.Vector3();
function ragJoints(c) { // knees bend only forward and elbows only backward (the body's own forward, from its hips and spine); each a hinge, never bent the wrong way
  const P = c.P; if (!P['thigh.L'] || !P['thigh.R']) return; _ra.subVectors(P['thigh.R'].p, P['thigh.L'].p); _ru.subVectors(P.chest.p, P.hips.p); _rf.crossVectors(_ra, _ru); const fl = _rf.length(); if (fl < 1e-6) return; _rf.divideScalar(fl); // facing +z, '.R' on +x: across x up = forward
  for (const [a, b, d, sgn] of [['thigh.L', 'shin.L', 'foot.L', 1], ['thigh.R', 'shin.R', 'foot.R', 1], ['upper.L', 'fore.L', 'hand.L', -1], ['upper.R', 'fore.R', 'hand.R', -1]]) { if (!P[a] || !P[b] || !P[d]) continue;
    const A = P[a].p, K = P[b].p, E = P[d].p; _ro.subVectors(E, A); const L2 = _ro.lengthSq(); if (L2 < 1e-8) continue; const t = Math.max(0, Math.min(1, _ra.subVectors(K, A).dot(_ro) / L2)), o = _ra.subVectors(K, A).addScaledVector(_ro, -t), f = o.dot(_rf) * sgn;
    if (f < 0) K.addScaledVector(_rf, -f * sgn * 1.1); } } // pushed back through the straight line to the right side
function ragWalls(c) { for (const n in c.P) { const p = c.P[n].p, r = c.rad; for (const b of c.near) { if (b.h != null && p.y > b.h + r) continue; const cx = Math.max(b.x0, Math.min(p.x, b.x1)), cz = Math.max(b.z0, Math.min(p.z, b.z1)), dx = p.x - cx, dz = p.z - cz, d2 = dx * dx + dz * dz; if (d2 >= r * r) continue;
  if (d2 > 1e-9) { const d = Math.sqrt(d2); p.x += dx / d * (r - d); p.z += dz / d * (r - d); } else { const pen = [p.x - b.x0, b.x1 - p.x, p.z - b.z0, b.z1 - p.z], k = pen.indexOf(Math.min(...pen)); if (k === 0) p.x = b.x0 - r; else if (k === 1) p.x = b.x1 + r; else if (k === 2) p.z = b.z0 - r; else p.z = b.z1 + r; }
  const Q = c.P[n].q; Q.x += (p.x - Q.x) * 0.5; Q.z += (p.z - Q.z) * 0.5; } } } // a body slumps against a wall instead of passing through it, losing speed as it hits
function ragCap() { const live = FOE.corpses.filter((c) => c.P && !c.frozen); for (let k = 0; k < live.length - CFG.ragdoll.maxActive; k++) live[k].freeze = true; } // too many falling at once: the oldest set rigid
function ragStep(c, dt) {
  const R = CFG.ragdoll, sink = c.t > c.life; const sub = 2, h = Math.min(dt, 1 / 30) / sub;
  for (let s = 0; s < sub; s++) {
    for (const n in c.P) { const P = c.P[n], p = P.p, vx = (p.x - P.q.x) * R.damp, vy = (p.y - P.q.y) * R.damp, vz = (p.z - P.q.z) * R.damp; P.q.copy(p); p.x += vx; p.y += vy - (sink ? 0 : R.gravity * h * h); p.z += vz; }
    for (let it = 0; it < R.iters; it++) {
      for (const [a, b, L] of c.sticks) { const dx = b.p.x - a.p.x, dy = b.p.y - a.p.y, dz = b.p.z - a.p.z, d = Math.hypot(dx, dy, dz) || 1e-6, k = (d - L) / d / (a.im + b.im), ka = k * a.im, kb = k * b.im; a.p.x += dx * ka; a.p.y += dy * ka; a.p.z += dz * ka; b.p.x -= dx * kb; b.p.y -= dy * kb; b.p.z -= dz * kb; } // the lighter end gives way
      if (it % 3 === 0) ragJoints(c); if (it === R.iters - 1 && c.near.length) ragWalls(c);
      if (c.rest && c.t < R.active * c.musc && it === 0) { const m = R.muscle * c.musc * (1 - c.t / (R.active * c.musc)) ** 2, hp = c.P.hips.p; let k = 0; for (const n in c.rest) if (n !== 'hips') k++; for (const n in c.rest) { if (n === 'hips') continue; const p = c.P[n].p, r = c.rest[n], x = (hp.x + r.x - p.x) * m, y = (hp.y + r.y - p.y) * m, z = (hp.z + r.z - p.z) * m; p.x += x; p.y += y; p.z += z; hp.x -= x / k; hp.y -= y / k; hp.z -= z / k; } } // active ragdoll: the body fights to stay up as it dies, the legs going first
      if (!sink) for (const n in c.P) { const P = c.P[n], p = P.p, f = floorAt(p.x, p.z) + c.rad; if (p.y < f) { p.y = f; P.q.y = Math.max(P.q.y, f - 0.002); P.q.x += (p.x - P.q.x) * R.friction; P.q.z += (p.z - P.q.z) * R.friction; } } } } // floor contact drags it to a stop
  if (sink) for (const n in c.P) { c.P[n].p.y -= dt * 0.4; c.P[n].q.copy(c.P[n].p); }
  let mv = 0; for (const n in c.P) { const P = c.P[n]; mv = Math.max(mv, Math.abs(P.p.x - P.q.x), Math.abs(P.p.y - P.q.y), Math.abs(P.p.z - P.q.z)); } // fastest point this step
  c.still = mv < R.rest * h ? (c.still || 0) + dt : 0; if (!sink && (c.still > R.settle || c.freeze)) c.frozen = true; // settled (or told to): it becomes a rigid, still body
  const stp = RETRO_STEP(); if (!c.frozen && stp && (c.acc = (c.acc || 0) + dt) < stp) return; if (stp) c.acc %= stp; // a body freezing takes its last pose now
  // pose the bones: the hips go to their point, then each bone turns to aim at its child's point
  const B = c.B, hips = B.hips, body = hips.parent; body.updateMatrixWorld(true); hips.position.copy(body.worldToLocal(c.P.hips.p.clone())); hips.quaternion.identity();
  const q = new T.Quaternion(), a = new T.Vector3(), b = new T.Vector3();
  for (const n of Object.keys(B)) { const kid = RAG_KID[n], bn = B[n]; if (!kid || !c.P[kid]) continue; bn.parent.updateMatrixWorld(true); bn.parent.getWorldQuaternion(q).invert();
    bn.quaternion.setFromUnitVectors(a.copy(B[kid].position).normalize(), b.copy(c.P[kid].p).sub(bn.getWorldPosition(new T.Vector3())).applyQuaternion(q).normalize()); bn.updateMatrixWorld(true); }
}
const _fv = new T.Vector3();
function foeUpdate(dt) {
  for (const e of enemies) { const G = e.gb; if (!G) continue; const pos = e.root.position, mv = Math.hypot(pos.x - G.last.x, pos.z - G.last.z), P = G.piv, kn = e.def.knife; if (dt > 0) (G.vel = G.vel || new T.Vector3()).lerp(_fv.set((pos.x - G.last.x) / dt, 0, (pos.z - G.last.z) / dt), 0.3); G.last.copy(pos); // its own momentum, for the fall
    G.ph += mv * e.def.stride * Math.PI; const run = Math.min(1, mv / Math.max(1e-4, dt) / (e.def.speed[0] * 0.7)), _sp = (G.spd = (G.spd || 0) + (mv / Math.max(1e-4, dt) - (G.spd || 0)) * Math.min(1, dt * 8)), s = Math.sin(G.ph) * run; // legs and arms swing with the ground covered
    if (G.pain0 !== (e.painT || 0)) { if ((e.painT || 0) > gt) { G.hurt = 1; G.hs = Math.random() < 0.5 ? -1 : 1; if (G.B && gt - (G.hitT || -9) > CFG.react.gap) foeHit(e, 'chest', _fv.set(pos.x - player.pos.x, 0, pos.z - player.pos.z), null, 0.6); } G.pain0 = e.painT || 0; } G.hurt = Math.max(0, G.hurt - dt * 3.5); // a new hit: flinch (a hit with no ray of its own, melee, blast or fire, pushes from the player)
    if (G.B) foeReact(G, dt);
    if (e.def.throw && G.B) foeThrow(e, G, Math.hypot(player.pos.x - pos.x, player.pos.z - pos.z), dt);
    const stp = RETRO_STEP(), pose = !stp || (G.acc = (G.acc || 0) + dt) >= stp; if (pose && stp) G.acc %= stp; // poses step at the retro frame rate
    if (G.B) { if (pose) foePose(e, G, run, s, dt); G.o.position.y = G.y0 + Math.abs(Math.cos(G.ph)) * 0.06 * run - (G.dip || 0); G.o.rotation.set(0, 0, 0); }
    else if (pose) { P.legL.rotation.x = s * 0.8; P.legR.rotation.x = -s * 0.8; P.armL.rotation.x = -s * 0.6; P.armR.rotation.x = s * 0.6;
    if (e.def.bomb) { P.armL.rotation.z = -0.3 * run; P.armR.rotation.z = 0.3 * run; } // arms up, waving the bombs
    if (kn) { const A = P['arm' + kn], w = e.windT ? 1 - Math.max(0, e.windT - gt) / CFG.meleeWindup : 0, sl = !e.windT && e.atkT > gt ? 1 - (e.atkT - gt) / 0.15 : 0; // the knife: raised on the wind-up, slashed down on the swing
      if (w > 0) { A.rotation.x = -2.4 * w; A.rotation.z = (kn === 'R' ? 0.4 : -0.4) * w; } else if (sl > 0) { A.rotation.x = -2.4 + 3.2 * sl; A.rotation.z = (kn === 'R' ? -0.5 : 0.5) * sl; } }
    G.o.position.y = G.y0 + Math.abs(Math.cos(G.ph)) * 0.12 * run; G.o.rotation.x = 0.18 * run - 0.4 * G.hurt; G.o.rotation.z = s * 0.08 + 0.25 * G.hurt * G.hs; // bob, lean in, waddle; rocked back by a hit
    P.armL.rotation.z -= 0.9 * G.hurt; P.armR.rotation.z += 0.9 * G.hurt; } // arms flung up
    if (e.fuseT && Math.sin(gt * 40) > 0) G.mat.emissive.setHex(0xff2010); else if (gt - (e.zapT || -9) < CFG.fx.zapGlow) G.mat.emissive.setRGB(0.12, 0.3, 0.85).multiplyScalar(0.5 + Math.random()); else if (e.hitT > 0) G.mat.emissive.setHex(0x603030); else G.mat.emissive.copy(G.em0); } // a fuse flashes red, the tesla flickers blue, a hit flashes
  updateBlades(dt); updateSpurts(dt); updateDying(dt); ragCap(); foeRimUpdate();
  for (let i = FOE.corpses.length - 1; i >= 0; i--) { const c = FOE.corpses[i], o = c.o, k = Math.min(1, (c.t += dt) / 0.7); // topples back, lies a while, then sinks away
    if (c.P) { if (c.frozen) { if (c.t > c.life) o.position.y -= dt * 0.4; } else ragStep(c, dt); if (c.t > c.life + 4) { scene.remove(o); FOE.corpses.splice(i, 1); } continue; } // a frozen body costs nothing until it sinks away
    o.rotation.x = -Math.PI / 2 * k * k; o.position.y = c.y0 + (c.y1 - c.y0) * k * k - Math.max(0, c.t - c.life) * 0.4; if (c.t > c.life + 4) { scene.remove(o); FOE.corpses.splice(i, 1); } }
  { const K = CFG.gibCap, low = FV.low; let n = FOE.flying.filter((c) => c.t > 1).length - (low ? K.piecesLow : K.pieces); for (const c of FOE.flying) { if (n <= 0) break; if (c.t > 1) { c.t = 1; n--; } } // too many gibs lying about: the oldest sink away early
    n = FOE.corpses.filter((c) => c.t < c.life).length - (low ? K.corpsesLow : K.corpses); for (const c of FOE.corpses) { if (n <= 0) break; if (c.t < c.life) { c.t = c.life; c.freeze = true; n--; } } } // and the oldest bodies
  for (let i = FOE.flying.length - 1; i >= 0; i--) { const c = FOE.flying[i], g = c.g; c.t -= dt;
    if (c.t <= 0) { scene.remove(g); FOE.flying.splice(i, 1); continue; } if (c.t < 1) g.position.y -= dt * 0.4; // sinks away at the end
    if (!c.v) continue; c.v.y -= 22 * dt; g.position.addScaledVector(c.v, dt); g.rotation.x += c.spin.x * dt; g.rotation.y += c.spin.y * dt; g.rotation.z += c.spin.z * dt;
    const f = floorAt(g.position.x, g.position.z) + c.lie; if (g.position.y < f) { if (!c.flat && tick(c, 'smear', 0.06)) splat(g.position.x, 0, g.position.z, 0, 0, CFG.deaths.gibSmear * (0.6 + Math.random() * 0.8)); /* a piece of him bleeds where it lands and slides */ g.position.y = f; c.v.multiplyScalar(0.3); c.v.y = Math.abs(c.v.y) > 2.5 ? -c.v.y : 0; c.spin.multiplyScalar(0.4);
      if (!c.v.y && c.v.lengthSq() < 1) { c.v = null; if (c.flat) c.flat(g); else g.rotation.set(Math.random() < 0.5 ? -Math.PI / 2 : Math.PI / 2, 0, Math.random() * 6.3); } } } // lands flat
}
