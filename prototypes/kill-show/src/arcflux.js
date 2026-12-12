/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- lightning bolts: ARCFLUX Lite v1.0.7 (Godot, MIT, (c) 2026 gennai) ported to Three.js ----------
// A bolt is a midpoint-displaced main channel plus recursive branches, drawn as camera-facing ribbons with a white
// core and blue halo, a leader that grows from the source, a few restrikes and an afterglow, and a flare at each end.
const AF = { bolts: [], _vh: new T.Vector2() };
const afGauss = () => Math.max(-2.2, Math.min(2.2, Math.sqrt(-2 * Math.log(1 - Math.random())) * Math.cos(6.2832 * Math.random())));
function afBasis(dir) { const u = new T.Vector3().crossVectors(dir, Math.abs(dir.y) < 0.95 ? _v.set(0, 1, 0) : _v.set(1, 0, 0)).normalize(); return [u, new T.Vector3().crossVectors(dir, u).normalize()]; }
function afDisplace(a, b, C, k = 1) { // midpoint displacement: coarse levels bend less than fine ones
  const L = a.distanceTo(b); let pts = [a.clone(), b.clone()]; if (L < 1e-5) return pts;
  const detail = Math.max(1, Math.min(9, Math.ceil(Math.log2(L / Math.max(C.seg, 0.01))))), dir = b.clone().sub(a).divideScalar(L), [u, v] = afBasis(dir);
  for (let lv = 0; lv < detail; lv++) { const amp = C.chaos * k * (0.3 + 0.7 * Math.min(1, lv / 4)), nx = [];
    for (let j = 0; j < pts.length - 1; j++) { const p = pts[j], q = pts[j + 1], s = p.distanceTo(q);
      nx.push(p, p.clone().add(q).multiplyScalar(0.5).addScaledVector(u, afGauss() * s * amp).addScaledVector(v, afGauss() * s * amp)); }
    nx.push(pts[pts.length - 1]); pts = nx; }
  return pts;
}
function afBuild(a, b, C) { // main strand first, then branches: { p, w, r, lv, br }
  const p = afDisplace(a, b, C), n = p.length, cum = [0]; for (let i = 1; i < n; i++) cum.push(cum[i - 1] + p[i].distanceTo(p[i - 1]));
  const tot = Math.max(cum[n - 1], 1e-5), main = { p, lv: 0, br: 1, r: cum.map((c) => c / tot), w: cum.map((c) => (1 + (C.endW - 1) * c / tot) * (0.85 + 0.15 * Math.random())) };
  main.w[0] *= 0.7; const out = [main]; if (C.depth > 0) afGrow(main, tot, 1, C.branches, C, out); return out;
}
function afGrow(par, parL, depth, count, C, out) {
  const n = par.p.length; if (n < 4) return; const all = par.p[n - 1].clone().sub(par.p[0]).normalize(), k = Math.floor(count + Math.random());
  for (let b = 0; b < k; b++) { const idx = Math.max(1, Math.min(n - 3, Math.floor(Math.min(0.95, Math.pow(Math.random(), 1.3) * 0.85 + 0.05) * (n - 1))));
    const rem = parL * (1 - idx / (n - 1)), L = rem * C.branchLen * (0.45 + 0.55 * Math.random()); if (L < C.seg * 2) continue;
    const fwd = all.clone().multiplyScalar(0.8).addScaledVector(par.p[idx + 1].clone().sub(par.p[idx - 1]).normalize(), 0.2).normalize(), [u, v] = afBasis(fwd), t = Math.random() * 6.2832;
    const ang = C.branchAngle * Math.PI / 180 * (0.5 + 0.75 * Math.random()), dir = fwd.clone().multiplyScalar(Math.cos(ang)).addScaledVector(u.multiplyScalar(Math.cos(t)).addScaledVector(v, Math.sin(t)), Math.sin(ang)).normalize();
    const p = afDisplace(par.p[idx], par.p[idx].clone().addScaledVector(dir, L), C, 1.15), m = p.length, r0 = par.r[idx], r1 = r0 + (par.r[n - 1] - r0) * L / Math.max(rem, 1e-5), w0 = par.w[idx] * 0.62;
    const st = { p, lv: depth, br: Math.pow(0.55, depth), w: p.map((_, i) => w0 * (1 - (i / (m - 1)) ** 2 * 0.95)), r: p.map((_, i) => r0 + (r1 - r0) * i / (m - 1)) };
    out.push(st); if (depth < C.depth) afGrow(st, L, depth + 1, count * 0.45, C, out); }
}
function afSmooth(st) { // box-filtered copy of a strand for the wide halo, which would show fins on sharp corners otherwise
  const n = st.p.length, R = 4, o = { p: [], w: [], r: [], lv: st.lv, br: st.br }; if (n < 3) return st;
  for (let i = 0; ; i = Math.min(i + 2, n - 1)) { const acc = new T.Vector3(); let ws = 0;
    for (let k = -R; k <= R; k++) { const w = 1 - Math.abs(k) / (R + 1); acc.addScaledVector(st.p[Math.max(0, Math.min(n - 1, i + k))], w); ws += w; }
    o.p.push(st.p[i].clone().lerp(acc.divideScalar(ws), Math.min(1, Math.min(i, n - 1 - i) / R * 2))); o.w.push(1); o.r.push(st.r[i]); if (i === n - 1) break; }
  return o;
}
function afGeo(strands, W, C) { // each point twice; uv = (distance, side), wl = (width, level), col = (brightness, reveal, s, halo)
  const P = [], Tg = [], U = [], WL = [], CO = [], I = [];
  const add = (st, width, halo) => { const n = st.p.length, b = P.length / 3; let d = 0;
    for (let i = 0; i < n; i++) { if (i) d += st.p[i].distanceTo(st.p[i - 1]); const t = _v.copy(st.p[Math.min(n - 1, i + 1)]).sub(st.p[Math.max(0, i - 1)]).normalize();
      for (const sd of [-1, 1]) { P.push(st.p[i].x, st.p[i].y, st.p[i].z); Tg.push(t.x, t.y, t.z); U.push(d, sd); WL.push(st.w[i] * width, st.lv); CO.push(st.br, st.r[i], i / (n - 1), halo); }
      if (i < n - 1) { const q = b + i * 2; I.push(q, q + 1, q + 2, q + 1, q + 3, q + 2); } } };
  for (const st of strands) { add(st, W, 0); if (C.halo > 0 && st.lv <= 1) add(afSmooth(st), W * C.halo, 1); }
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(P, 3)); g.setAttribute('tng', new T.Float32BufferAttribute(Tg, 3));
  g.setAttribute('uv', new T.Float32BufferAttribute(U, 2)); g.setAttribute('wl', new T.Float32BufferAttribute(WL, 2)); g.setAttribute('col', new T.Float32BufferAttribute(CO, 4)); g.setIndex(I); return g;
}
const AF_PAL = { core: new T.Color(0.86, 0.93, 1.0), glow: new T.Color(0.24, 0.52, 1.0), coreE: 5, glowE: 2.2 };
const afRibbonMat = new T.ShaderMaterial({ transparent: true, depthWrite: false, blending: T.AdditiveBlending, side: T.DoubleSide, toneMapped: false,
  uniforms: { uCore: { value: AF_PAL.core }, uGlow: { value: AF_PAL.glow }, uCoreE: { value: AF_PAL.coreE }, uGlowE: { value: AF_PAL.glowE }, uViewH: { value: 800 },
    uWidth: { value: 1 }, uInt: { value: 1 }, uCoreGain: { value: 1 }, uBranch: { value: 1 }, uReveal: { value: 2 }, uPhase: { value: 0 }, uSeed: { value: 0 } },
  vertexShader: `attribute vec3 tng; attribute vec2 wl; attribute vec4 col; uniform float uWidth, uViewH;
varying vec2 vUv; varying float vB, vR, vS, vL, vE, vH;
void main() {
  vec3 p = (modelViewMatrix * vec4(position, 1.0)).xyz, t = (modelViewMatrix * vec4(tng, 0.0)).xyz, side = cross(t, normalize(p));
  float sl = length(side); side = sl > 1e-5 ? side / sl : vec3(1.0, 0.0, 0.0);
  float w = wl.x * uWidth, px = 2.0 / (projectionMatrix[1][1] * uViewH) * max(-p.z, 0.001), w2 = max(w, 1.25 * px / 0.18);
  vE = w / w2; p += side * (w2 * 0.5 * uv.y);
  vUv = uv; vB = col.r; vR = col.g; vS = col.b; vH = col.a; vL = wl.y;
  gl_Position = projectionMatrix * vec4(p, 1.0);
}`,
  fragmentShader: `uniform vec3 uCore, uGlow; uniform float uCoreE, uGlowE, uInt, uCoreGain, uBranch, uReveal, uPhase, uSeed;
varying vec2 vUv; varying float vB, vR, vS, vL, vE, vH;
float h1(float n) { return fract(sin(mod(n, 4096.0) * 78.233 + 11.137) * 24634.6345); }
float n1(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h1(i), h1(i + 1.0), f); }
void main() {
  float d = abs(vUv.y), core = 1.0 - smoothstep(0.072, 0.18, d), halo = pow(clamp(1.0 - d, 0.0, 1.0), 2.4);
  float br = vL > 0.5 ? uBranch : 1.0, head = 1.0 - smoothstep(uReveal - 0.03, uReveal, vR);
  float tip = 1.0 + 3.0 * exp(-max(uReveal - vR, 0.0) * 60.0) * step(uReveal, 1.0);
  float crk = mix(1.0, 0.3 + 1.4 * n1(vUv.x * 3.0 + uSeed * 37.0 + uPhase), 0.35);
  vec3 c = uCore * (uCoreE * core * uCoreGain) + uGlow * (uGlowE * halo);
  if (vH > 0.5) c = uGlow * (uGlowE * 0.22 * pow(clamp(1.0 - d, 0.0, 1.0), 2.5));
  gl_FragColor = vec4(c * (vB * vE * uInt * br * head * tip * crk), 1.0);
}` });
const afFlareGeo = new T.PlaneGeometry(1, 1), afFlareMat = new T.ShaderMaterial({ transparent: true, depthWrite: false, blending: T.AdditiveBlending, toneMapped: false,
  uniforms: { uCore: { value: AF_PAL.core }, uGlow: { value: AF_PAL.glow }, uSize: { value: 1 }, uInt: { value: 0 }, uRot: { value: 0 } },
  vertexShader: `uniform float uSize; varying vec2 vUv;
void main() { vUv = uv; vec4 c = modelViewMatrix * vec4(0.0, 0.0, 0.0, 1.0); float dist = length(c.xyz), s = uSize;
  float nd = dist - min(0.45 * s, max(dist - 0.1, 0.0)); c.xyz *= nd / max(dist, 1e-4); s *= nd / max(dist, 1e-4); /* pulled toward the camera so walls do not cut it */
  c.xy += position.xy * s; gl_Position = projectionMatrix * c; }`,
  fragmentShader: `uniform vec3 uCore, uGlow; uniform float uInt, uRot; varying vec2 vUv;
void main() { vec2 q = vUv * 2.0 - 1.0; float r = length(q), edge = 1.0 - smoothstep(0.6, 1.0, r), core = exp(-(r * r) / 0.01), glow = exp(-r * 5.0) * edge;
  float ray = pow(abs(cos((atan(q.y, q.x) + uRot) * 3.0)), 24.0) * (1.0 - r) * (1.0 - r) * edge;
  gl_FragColor = vec4((uCore * 5.0 * core + uGlow * 2.2 * (glow + ray * 0.6)) * uInt, 1.0); }` });
function afFlare(p, size) { const m = new T.Mesh(afFlareGeo, afFlareMat.clone()); m.material.uniforms.uSize.value = size; m.material.uniforms.uRot.value = Math.random() * 6.28; m.position.copy(p); m.frustumCulled = false; scene.add(m); return m; }
// One strike from a to b. short = a quick, weaker crackle for beams that strike again every few frames (no restrikes, brief afterglow).
function afBolt(a, b, short) {
  const C = short ? { ...CFG.arcflux, branches: CFG.arcflux.beamBranches, chaos: CFG.arcflux.beamChaos, halo: CFG.arcflux.beamHalo } : CFG.arcflux, strands = afBuild(a, b, C), mat = afRibbonMat.clone(), m = new T.Mesh(afGeo(strands, C.width * (short ? C.beamW : 1), C), mat);
  m.frustumCulled = false; scene.add(m); mat.uniforms.uViewH.value = renderer.getDrawingBufferSize(AF._vh).y; mat.uniforms.uSeed.value = Math.random();
  const lead = C.leader, fl = short ? C.beamFlicker : C.flicker, st = [lead], amp = [1];
  for (let i = 0, n = short ? 0 : C.restrikes; i < n; i++) { st.push(lead + fl * (i + 1) / (n + 1) * (0.7 + 0.45 * Math.random())); amp.push((0.45 + 0.4 * Math.random()) * 0.85 ** i); }
  const bo = { m, st, amp, next: 1, age: 0, phase: Math.random() * 100, fl, glow: short ? C.beamAfter : C.afterglow, f0: afFlare(a, C.flare * (short ? 0.05 : 0.6)), f1: afFlare(b, C.flare * (short ? 0.6 : 1)) };
  bo.life = lead + fl + bo.glow; AF.bolts.push(bo);
  if (!short && FXC.on) FXK.flash(b, { color: 0x6aa8ff, intensity: 3, range: 6, duration: 0.25 });
}
function afEnv(bo, t) { let e = t < bo.st[0] ? 0.35 : 0; // leader glow, then each stroke decays; a faint tail fades out over the afterglow
  for (let i = 0; i < bo.st.length; i++) { const d = t - bo.st[i]; if (d >= 0) e = Math.max(e, bo.amp[i] * Math.exp(-Math.max(d - 0.03, 0) * 9)); }
  const g = t - bo.st[0]; return g < 0 ? e : Math.max(e, 0.22 * (1 - T.MathUtils.smoothstep(g, 0, bo.fl + bo.glow)));
}
function afUpdate(dt) {
  for (let i = AF.bolts.length - 1; i >= 0; i--) { const bo = AF.bolts[i], u = bo.m.material.uniforms; bo.age += dt; bo.phase += dt * 28;
    if (bo.age >= bo.life) { for (const o of [bo.m, bo.f0, bo.f1]) { scene.remove(o); o.material.dispose(); } bo.m.geometry.dispose(); AF.bolts.splice(i, 1); continue; }
    if (bo.next < bo.st.length && bo.age >= bo.st[bo.next]) { bo.next++; const P = bo.m.geometry.attributes.position, j = CFG.arcflux.seg * 0.08; // each restrike shifts the channel a little
      for (let k = 2; k < P.count - 2; k += 2) { const x = (Math.random() - 0.5) * j, y = (Math.random() - 0.5) * j, z = (Math.random() - 0.5) * j; P.setXYZ(k, P.getX(k) + x, P.getY(k) + y, P.getZ(k) + z); P.setXYZ(k + 1, P.getX(k), P.getY(k), P.getZ(k)); }
      P.needsUpdate = true; }
    const e = afEnv(bo, bo.age), lead = bo.st[0], fl = bo.age >= lead ? e : 0;
    u.uInt.value = e * 1.4; u.uCoreGain.value = Math.min(1, e * 1.6); u.uReveal.value = bo.age < lead ? bo.age / lead : 2; u.uPhase.value = bo.phase;
    u.uBranch.value = Math.exp(-Math.max(bo.age - lead, 0) * 7); u.uWidth.value = 0.55 + 0.45 * Math.min(1, e * 1.5);
    bo.f1.material.uniforms.uInt.value = fl; bo.f0.material.uniforms.uInt.value = fl * 0.7; }
}
