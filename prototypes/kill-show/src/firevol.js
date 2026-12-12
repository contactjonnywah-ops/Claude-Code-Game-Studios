/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- volumetric fire: the Blender "Fire" shader (Fire_Shader.blend) ported to a ray-marched box ----------
// A box is marched front to back. At each step the shader rebuilds the node graph: a spherical gradient squashed by
// noise gives the flame shape, three noise fields (two fBm and a ridged one) give the licking detail, a colour ramp maps
// it to deep red through orange to white, and a second, slower field above the flames gives the smoke. Octaves are
// capped (Blender's 15 are invisible at game distance) and the march stops at the scene's depth, so walls and bodies
// cut the fire. The boxes sit on their own layer, drawn at reduced resolution after the scene and composited (src/post.js fireFrame).
const FV = { t: { value: 0 }, geo: new Map(), mat: null, layer: 30, low: matchMedia('(pointer: coarse)').matches }; // low: phones and tablets march fewer steps with fewer octaves
const FV_FRAG = `
uniform float uT, uBright, uDensity, uSmokeSpeed, uExpo, uSmokeAmb, uOct, uFlow, uJetK, uJetB; uniform vec3 uRad; uniform vec2 uShape; uniform vec2 uSpan, uDrop;
uniform vec3 uSize, uCam, uSmokeCol;
uniform sampler2D tDepth; uniform vec2 uRes, uNearFar; uniform float uHasDepth; uniform mat4 modelViewMatrix;
varying vec3 vLocal;
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
vec3 g3(vec3 p) { return normalize(vec3(h3(p), h3(p + 31.7), h3(p + 73.1)) * 2.0 - 1.0 + 1e-4); }
float sn(vec3 p) { vec3 i = floor(p), f = fract(p), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); // gradient noise, about -1..1
  return 1.2 * mix(mix(mix(dot(g3(i), f), dot(g3(i + vec3(1, 0, 0)), f - vec3(1, 0, 0)), u.x), mix(dot(g3(i + vec3(0, 1, 0)), f - vec3(0, 1, 0)), dot(g3(i + vec3(1, 1, 0)), f - vec3(1, 1, 0)), u.x), u.y),
                   mix(mix(dot(g3(i + vec3(0, 0, 1)), f - vec3(0, 0, 1)), dot(g3(i + vec3(1, 0, 1)), f - vec3(1, 0, 1)), u.x), mix(dot(g3(i + vec3(0, 1, 1)), f - vec3(0, 1, 1)), dot(g3(i + vec3(1, 1, 1)), f - vec3(1, 1, 1)), u.x), u.y), u.z); }
float fbm(vec3 p, float oct, float rough, float lac) { float s = 0.0, a = 1.0, m = 0.0; for (int i = 0; i < 6; i++) { if (float(i) >= oct) break; s += sn(p) * a; m += a; a *= rough; p *= lac; } return 0.5 * s / m + 0.5; } // Blender's normalized fBm
vec3 drift(float w) { return vec3(w * 0.71, w * 0.43, w * -0.37); } // stands in for Blender's 4D noise W
float lin(float x, float a, float va, float b, float vb) { return mix(va, vb, clamp((x - a) / (b - a), 0.0, 1.0)); }
float ease(float x, float a, float va, float b, float vb) { return mix(va, vb, smoothstep(a, b, x)); }
vec3 flameCol(float x) { // ColorRamp.004
  if (x < 0.4) return mix(vec3(0.563, 0.057, 0.0), vec3(0.651, 0.131, 0.0), clamp((x - 0.041) / 0.359, 0.0, 1.0));
  if (x < 0.405) return mix(vec3(0.651, 0.131, 0.0), vec3(0.956, 0.538, 0.025), (x - 0.4) / 0.005);
  if (x < 0.918) return mix(vec3(0.956, 0.538, 0.025), vec3(1.0, 0.597, 0.0), (x - 0.405) / 0.513);
  return mix(vec3(1.0, 0.597, 0.0), vec3(1.0), clamp((x - 0.918) / 0.032, 0.0, 1.0)); }
// one sample: x = flame density, y = smoke density, rgb of the flame in col
vec2 fire(vec3 p, out vec3 col) {
  vec3 G = p / uSize + vec3(0.5, 0.0, 0.5), O = vec3(p.x, p.z, p.y) / uSize.x * 4.0; float gz = G.y; col = vec3(0.0); // Blender: generated and object coordinates (z up), the object scaled to the 1 m cube the shader was made on
  float CR = gz < 0.223 ? mix(0.749, 1.0, smoothstep(0.0, 0.223, gz)) : 1.0, T = uT;
  vec3 M4 = vec3(3.5 * G.x - 1.8, 3.5 * G.z - 1.8, 3.5 * gz), Mp = O * vec3(CR, CR, 0.7) + vec3(0.0, 0.0, -T);
  float N2 = fbm(Mp + CR * 0.5 * vec3(sn(Mp + 7.1), sn(Mp + 19.3), sn(Mp + 37.9)) + drift(T / 3.0), min(uOct, 4.0), 0.708, 2.0); // the shape's wobble
  float c5 = lin(N2, 0.423, 1.0, 0.527, 0.0), mx = CR * mix(1.2, 0.6, c5);
  float g = max(1.0 - length(M4 * vec3(mx, mx, (c5 * 0.1 + 1.0) * 0.4)), 0.0), env = lin(g, 0.013, 0.0, 0.148, 1.0), Df = 0.0;
  if (env > 0.0) { vec3 dq = Mp + CR * 0.8 * vec3(sn(Mp * 1.3 + 3.3), sn(Mp * 1.3 + 11.9), sn(Mp * 1.3 + 23.5)); // distortion, shared by the three detail fields
    float N0 = fbm(dq, uOct, 0.6, 3.2), c1 = N0 < 0.491 ? lin(N0, 0.273, 0.0, 0.491, 0.0203) : lin(N0, 0.491, 0.0203, 0.655, 1.0);
    float c6 = lin(fbm(dq + 5.0, uOct, 1.0, 2.0), 0.409, 0.0, 1.0, 0.146);
    float r = sn(dq * 4.0 + drift(T / 3.0)); r *= r; // ridged multifractal (offset 0, gain 1): bright veins where it is near zero
    float m3 = (c1 + c6) * lin(r, 0.0, 1.0, 0.034, 0.207); Df = clamp(m3 * env, 0.0, 1.0); col = flameCol(m3); }
  vec3 Ms = O + vec3(0.0, 0.0, -T * uSmokeSpeed); float m16 = CR * mix(0.9, 0.1, fbm(Ms * 0.4 + drift(T / 3.0), 2.0, 0.708, 2.0));
  float sm = lin(max(1.0 - length(M4 * vec3(m16, m16, 0.2)), 0.0), 0.08, 0.0, 0.148, 1.0) * smoothstep(0.327, 1.0, gz), Ds = 0.0;
  if (sm > 0.0) Ds = sm * lin(fbm(Ms * 1.1, min(uOct, 3.0), 0.617, 2.7), 0.391, 0.0, 0.741, 1.0) * uDensity;
  return vec2(Df, Ds); }
// the flamethrower jet: the same detail fields along a box whose +y is the aim, a narrow stream at the nozzle swelling into a billowing mass.
// uDrop = how far it falls by the tip (box widths, along the box's x and z); uSpan = (start, end) of the lit part along the box, so the jet shoots out on the trigger and its tail flies off on release
vec2 jet(vec3 p, out vec3 col) {
  vec3 G = p / uSize + vec3(0.5, 0.0, 0.5); float a = G.y, s = smoothstep(uShape.x, uShape.y, a); col = vec3(0.0); // s: 0 in the stream, 1 in the mass it bursts into
  vec3 Q = vec3(p.x, p.z, p.y * mix(0.3, 1.0, s)) / uSize.x * 4.0 + vec3(0.0, 0.0, -uT * uFlow); // noise streams out along the axis, stretched into streaks in the stream
  float N2 = fbm(Q * 0.6 + drift(uT / 3.0), min(uOct, 3.0), 0.708, 2.0);
  float rad = mix(mix(uRad.x, uRad.y, a), uRad.z * sqrt(s), s) * mix(0.9 + 0.2 * N2, 0.4 + 1.2 * N2, s); // radius in box widths: a thin rod, then a billow
  vec2 off = G.xz - 0.5 - uDrop * a * a, up = -uDrop / max(length(uDrop), 1e-4); float vy = dot(off, up); // vy: height above the jet's axis
  vec2 e2 = vec2(length(off - up * vy), vy * (vy < 0.0 ? mix(1.0, 1.8, s) : mix(1.0, 0.75, s))); // the mass is flattened underneath and rises in licks above
  float env = lin(length(e2) / rad, 1.0, 0.0, mix(0.5, 0.3, s), 1.0) * lin(a, uSpan.x, 0.0, uSpan.x + 0.04, 1.0) * lin(a, uSpan.y - 0.2, 1.0, uSpan.y, 0.0);
  if (env <= 0.0) return vec2(0.0);
  vec3 dq = Q + mix(0.5, 2.2, s) * vec3(sn(Q * 1.3 + 3.3), sn(Q * 1.3 + 11.9), sn(Q * 1.3 + 23.5)); // strong warp in the mass: curls
  float r = sn(dq * 2.0 + drift(uT / 3.0)); r *= r; // curls about a metre across: finer detail only shimmers at game distance
  float v = lin(r, 0.0, 1.0, 0.034, 0.207), m3 = lin(fbm(dq, min(uOct, 3.0), 0.55, 2.2), 0.3, 0.0, 0.65, 1.0) * mix(0.5, 1.0, v); // v: bright sheets along the curls
  float d = clamp((m3 * 1.6 + 0.6 * (1.0 - s) - (1.0 - env)) * 1.3, 0.0, 1.0); // the stream is dense; in the mass the noise eats the edges into licks and curls
  col = flameCol(min(0.96, 0.36 + 0.6 * m3 + 0.25 * (1.0 - s))) * mix(0.4, 1.6, v) * uJetB / uBright; /* orange at the edges, pale yellow where dense, like the drawn flame at the nozzle */ return vec2(d * uJetK * mix(6.0, 1.0, s), 0.0); } // the thin stream is denser and hotter
void main() {
  vec3 ro = uCam, rd = normalize(vLocal - uCam), bmin = vec3(-0.5, 0.0, -0.5) * uSize, bmax = vec3(0.5, 1.0, 0.5) * uSize;
  vec3 ta = (bmin - ro) / rd, tb = (bmax - ro) / rd, t1v = min(ta, tb), t2v = max(ta, tb);
  float t0 = max(max(max(t1v.x, t1v.y), t1v.z), 0.0), t1 = min(min(t2v.x, t2v.y), t2v.z); if (t1 <= t0) discard;
  if (uHasDepth > 0.5) { float d = texture2D(tDepth, gl_FragCoord.xy / uRes).x * 2.0 - 1.0, n = uNearFar.x, f = uNearFar.y, sz = 2.0 * n * f / (f + n - d * (f - n)); // scene depth (view z)
    float vz0 = -(modelViewMatrix * vec4(ro, 1.0)).z, vzd = -(mat3(modelViewMatrix) * rd).z; if (vzd > 1e-5) t1 = min(t1, (sz - vz0) / vzd); if (t1 <= t0) discard; }
  const int N = STEPS; float steps = float(N), ds = (t1 - t0) / steps, Tr = 1.0, t = t0 + ds * fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))); /* interleaved-gradient jitter: an even pattern the soft upscale smooths away, where white noise shows as grain */ vec3 L = vec3(0.0), col;
  for (int i = 0; i < N; i++) { if (Tr < 0.02) break; 
#ifdef JET
    vec2 D = jet(ro + rd * t, col);
#else
    vec2 D = fire(ro + rd * t, col);
#endif

    L += Tr * (col * D.x * uBright + uSmokeCol * D.y * uSmokeAmb) * ds; Tr *= exp(-(D.x * 0.6 + D.y) * ds); t += ds; }
  gl_FragColor = vec4(1.0 - exp(-L * uExpo), 1.0 - Tr); }`;
/** A fire: a ray-marched box w wide, h tall and d deep (default w; a long box is a wall of fire), base at (x, y, z) or on parent. Returns the mesh; remove with fireVolEnd. */
function fireVol(x, y, z, w, h, parent, jet, d = w) { const C = CFG.firevol, key = w.toFixed(2) + ':' + h.toFixed(2) + ':' + d.toFixed(2);
  let geo = FV.geo.get(key); if (!geo) { geo = new T.BoxGeometry(w, h, d); geo.translate(0, h / 2, 0); FV.geo.set(key, geo); }
  if (!FV.mat) FV.mat = new T.ShaderMaterial({ vertexShader: 'varying vec3 vLocal; void main() { vLocal = position; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }', fragmentShader: FV_FRAG,
    uniforms: { uT: FV.t, uBright: { value: C.bright }, uDensity: { value: C.density }, uSmokeSpeed: { value: C.smokeSpeed }, uExpo: { value: C.expo }, uSmokeAmb: { value: C.smokeLight }, uOct: { value: FV.low ? C.lowOctaves : C.octaves }, uFlow: { value: C.jetFlow }, uJetK: { value: C.jetDensity }, uJetB: { value: C.jetBright }, uRad: { value: new T.Vector3() }, uShape: { value: new T.Vector2() }, uSpan: { value: new T.Vector2(0, 1) }, uDrop: { value: new T.Vector2() },
      uSize: { value: new T.Vector3() }, uCam: { value: new T.Vector3() }, uSmokeCol: { value: new T.Color(C.smoke) }, tDepth: { value: null }, uRes: { value: new T.Vector2() }, uNearFar: { value: new T.Vector2() }, uHasDepth: { value: 0 } },
    defines: { STEPS: FV.low ? C.lowSteps : C.steps }, side: T.BackSide, transparent: true, depthWrite: false, depthTest: false, blending: T.CustomBlending, blendSrc: T.OneFactor, blendDst: T.OneMinusSrcAlphaFactor });
  const m = new T.Mesh(geo, FV.mat.clone()), U = m.material.uniforms; U.uT = FV.t; if (jet) m.material.defines.JET = 1; U.uSize.value.set(w, h, d); m.frustumCulled = true; m.renderOrder = 2;
  m.onBeforeRender = (r, s, cam) => { const S = FXKIT.SHARED; U.uCam.value.copy(cam.position); m.worldToLocal(U.uCam.value); U.tDepth.value = S.tDepth.value; const rt = r.getRenderTarget(); if (rt) U.uRes.value.set(rt.width, rt.height); else U.uRes.value.copy(S.uResolution.value); U.uNearFar.value.copy(S.uNearFar.value); U.uHasDepth.value = S.uHasDepth.value; };
  m.position.set(x, y, z); m.layers.set(FV.layer); (parent || scene).add(m); return m; }
function fireVolEnd(m) { if (m.parent) m.parent.remove(m); m.material.dispose(); }
/** A burning body: its fire shown or hidden (made on first use). */
function bodyFire(e, on) { if (on && !e.fv && CFG.fxkit.on) e.fv = fireVol(0, 0, 0, CFG.firevol.bodyW, CFG.firevol.bodyH, e.root); if (e.fv) e.fv.visible = on; }
// fire jets (the player's flamethrower, oven blasts, pyro columns, Big Chopper): jetOn keeps one lit for `hold` s;
// jetStep each frame points it, grows it out from the nozzle and, once released, lets its tail fly off
const _jUp = new T.Vector3(0, 1, 0), _jq = new T.Quaternion();
function jetMake(w, l, shape = {}) { return { w, l, shape, m: null, hold: 0, len: 0, start: 1 }; } // shape: { rad, burst, k, b } to override CFG.firevol.jetRad / jetBurst, and density and glow multipliers
function jetOn(j, hold) { j.hold = hold; if (j.start > 0) { j.start = 0; j.len = 0; } }
function jetStep(j, dt, from, dir) { const C = CFG.firevol;
  if (j.hold > 0) { j.hold -= dt; j.len = Math.min(1, j.len + dt * C.jetGrow); } else if (j.start < 1) j.start = Math.min(1, j.start + dt * C.jetGrow);
  if (j.start >= 1) { if (j.m) j.m.visible = false; return; }
  if (!j.m) j.m = fireVol(0, 0, 0, j.w, j.l, null, true);
  const m = j.m; m.visible = true; m.position.copy(from); m.quaternion.setFromUnitVectors(_jUp, dir); const U = m.material.uniforms; U.uJetK.value = C.jetDensity * (j.shape.k || 1); U.uJetB.value = C.jetBright * (j.shape.b || 1); U.uRad.value.fromArray(j.shape.rad || C.jetRad); U.uShape.value.fromArray(j.shape.burst || C.jetBurst); U.uSpan.value.set(j.start, Math.max(j.start + 0.01, j.len));
  _jUp.set(0, -C.jetDrop, 0).applyQuaternion(_jq.copy(m.quaternion).invert()); U.uDrop.value.set(_jUp.x, _jUp.z); _jUp.set(0, 1, 0); } // the jet falls under gravity: world down in the box's frame
const JET = jetMake(CFG.firevol.jetW, CFG.firevol.jetL); // the player's
