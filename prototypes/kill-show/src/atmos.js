/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- atmosphere (CFG.vol): soft light shafts and drifting dust ----------
// volMat(color): an additive shader for light-shaft meshes (an open cone or cylinder, source at the top). It is brightest along the
// middle of the beam and fades out at its silhouette, nearer the floor and with distance (so far shafts do not wash the view), and
// slow scrolling noise makes it look like air with dust in it. volCone puts one under a light. Dust: specks drifting round the camera.
const VOL = { t: { value: 0 }, mats: {} };
function volMat(c, k = 1) {
  const key = c + ':' + k; if (VOL.mats[key]) return VOL.mats[key]; const V = CFG.vol;
  return (VOL.mats[key] = new T.ShaderMaterial({ transparent: true, depthWrite: false, blending: T.AdditiveBlending, side: T.FrontSide, toneMapped: false, fog: false,
    uniforms: { col: { value: new T.Color(c).lerp(new T.Color(0xfff0d0), V.whiten) }, k: { value: V.strength * k }, t: VOL.t, far: { value: V.far } },
    vertexShader: `varying vec3 vN; varying vec3 vV; varying vec3 vW; varying float vY;
      void main() { vec4 w = modelMatrix * vec4(position, 1.0); vW = w.xyz; vec4 mv = viewMatrix * w; vV = mv.xyz; vN = normalize(normalMatrix * normal);
        vY = 1.0 - uv.y; gl_Position = projectionMatrix * mv; }`, // a cylinder's v runs 1 at the top to 0 at the bottom
    fragmentShader: `uniform vec3 col; uniform float k; uniform float t; uniform float far; varying vec3 vN; varying vec3 vV; varying vec3 vW; varying float vY;
      void main() { float edge = pow(abs(dot(normalize(vN), normalize(-vV))), 1.6); float fall = pow(1.0 - vY, 1.4) * 0.85 + 0.15;
        float n = 0.72 + 0.28 * sin(vW.x * 2.3 + vW.y * 1.7 + t * 0.6) * sin(vW.z * 2.1 - vW.y * 1.3 - t * 0.45);
        float dist = length(vV), d = (1.0 - smoothstep(far * 0.35, far, dist)) * smoothstep(1.5, 7.0, dist); // fades far away, and close up so a shaft you stand in does not white out the view
        gl_FragColor = vec4(min(col * k * edge * fall * n * d, vec3(0.28)), 1.0); }` })); // capped: stacked shafts stay haze, not glare
}
function volCone(x, y, z, color, power, top = 0.25, k = 1) { // a shaft from a light at height y down to the floor, widening as it falls
  if (!CFG.vol.on || y < 1.5) return null; const V = CFG.vol, R = Math.max(top, V.spread * y), g = new T.CylinderGeometry(top, R, y, 20, 1, true);
  const m = new T.Mesh(g, volMat(color, k * Math.min(1.6, 0.5 + power * 0.35))); m.position.set(x, y / 2, z); m.renderOrder = 2; scene.add(m); return m; }
// dust: points in a box round the camera, drifting slowly, wrapping at the box's edge; faint and warm, brighter where the light is
let DUST; // made on the first frame, once the scene exists
const makeDust = () => { const V = CFG.vol; if (!V.on || !V.dust) return null; const n = V.dust, p = new Float32Array(n * 3), B = V.dustBox;
  for (let i = 0; i < n; i++) { p[i * 3] = (Math.random() - 0.5) * B; p[i * 3 + 1] = Math.random() * 6; p[i * 3 + 2] = (Math.random() - 0.5) * B; }
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.BufferAttribute(p, 3)); g.setAttribute('color', new T.BufferAttribute(new Float32Array(n * 3), 3)); // each speck's own brightness: lit in a shaft, faint elsewhere
  const c = document.createElement('canvas'); c.width = c.height = 16; const x = c.getContext('2d'), gr = x.createRadialGradient(8, 8, 0, 8, 8, 8); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = gr; x.fillRect(0, 0, 16, 16);
  const pts = new T.Points(g, new T.PointsMaterial({ map: new T.CanvasTexture(c), size: V.dustSize, vertexColors: true, transparent: true, opacity: 1, blending: T.AdditiveBlending, depthWrite: false, sizeAttenuation: true }));
  pts.frustumCulled = false; scene.add(pts); return { pts, p, B, ph: new Float32Array(n).map(() => Math.random() * 6.3) }; };
function updateAtmos(dt) {
  VOL.t.value += dt; if (DUST === undefined) DUST = makeDust(); if (!DUST) return; const { p, B, ph, pts } = DUST, cx = camera.position.x, cz = camera.position.z, t = VOL.t.value;
  for (let i = 0; i < ph.length; i++) { const j = i * 3; p[j] += Math.sin(t * 0.3 + ph[i]) * dt * 0.12 + dt * 0.05; p[j + 1] += Math.sin(t * 0.5 + ph[i] * 2) * dt * 0.08 - dt * 0.02; p[j + 2] += Math.cos(t * 0.27 + ph[i]) * dt * 0.12;
    if (p[j] - cx > B / 2) p[j] -= B; else if (cx - p[j] > B / 2) p[j] += B; if (p[j + 2] - cz > B / 2) p[j + 2] -= B; else if (cz - p[j + 2] > B / 2) p[j + 2] += B; if (p[j + 1] < 0) p[j + 1] += 6; else if (p[j + 1] > 6) p[j + 1] -= 6; }
  pts.geometry.attributes.position.needsUpdate = true;
  // light on the dust: a speck inside a light's shaft (below it, within the shaft's width at that height) catches that light's colour
  const V = CFG.vol, r = (typeof roomAt === 'function' && roomAt(cx, cz)) || active, C = pts.geometry.attributes.color.array, src = DUST.src || (DUST.src = []), cc = DUST.cc || (DUST.cc = new T.Color());
  if (DUST.room !== r) { DUST.room = r; src.length = 0; if (r) { for (const l of r.lights || []) src.push([l.x, l.z, l.y, cc.setHex(l.color).toArray(), V.spread, 0.25]); for (const s of r.cones || []) src.push([s.x, s.z, CFG.wallH - 0.45, cc.set(r.lay.spot ?? 0xfff0d8).toArray(), 2.7 / (CFG.wallH - 0.45), 0.5]); } }
  for (let i = 0; i < ph.length; i++) { const j = i * 3, x = p[j], y = p[j + 1], z = p[j + 2]; let R = V.dustBase, G = V.dustBase * 0.9, Bc = V.dustBase * 0.8;
    for (const [lx, lz, ly, c, sp, top] of src) { if (y >= ly) continue; const w = top + sp * (ly - y), d = Math.hypot(x - lx, z - lz); if (d >= w) continue; const k = V.dustLit * (1 - d / w) * (0.6 + 0.4 * Math.sin(t * 2 + ph[i] * 5)); R += c[0] * k; G += c[1] * k; Bc += c[2] * k; } // twinkles as it turns
    C[j] = R; C[j + 1] = G; C[j + 2] = Bc; }
  pts.geometry.attributes.color.needsUpdate = true; }
// ---------- baked floor light (CFG.bake) ----------
// Each set's floor gets a light map worked out once when the set is built: a warm pool under every placed light, studio spot and fire,
// falling off with distance, with hard 2D shadows cast by the walls and solid props between the light and the floor (then softened),
// plus an occlusion map that darkens the floor along walls and round props. The real-time lights can then stay low, so most of the
// set sits in shadow and the light reads as pools, as in a dungeon lit by torches.
function bakeFloor(r, fl) { const K = CFG.bake; if (!K.on) return; const D = K.res, W = Math.ceil(r.hx * 2 * D), H = Math.ceil(r.hz * 2 * D), x0 = r.cx - r.hx, z0 = r.cz - r.hz;
  const src = []; for (const l of r.lights || []) src.push([l.x, l.z, l.y, l.color, l.power * K.light, l.range]);
  for (const c of r.cones || []) src.push([c.x, c.z, CFG.wallH, (r.lay.spot ?? 0xfff0d8), K.spot * (r.lay.bright || 1), K.spotRange]);
  for (const f of r.fx || []) if (f.effect === 'fire' || f.effect === 'blast') src.push([f.x, f.z, 1.2, 0xff7020, K.fire, K.fireRange]);
  const box = walls.filter((b) => b.x1 > x0 - 1 && b.x0 < r.cx + r.hx + 1 && b.z1 > z0 - 1 && b.z0 < r.cz + r.hz + 1 && (b.x1 - b.x0) * (b.z1 - b.z0) < r.hx * r.hz);
  let ly = 1; const hit = (ax, az, bx, bz, B) => { for (const b of B) { let t0 = 0, t1 = 1; const dx = bx - ax, dz = bz - az; // segment against box (slab test)
      if (Math.abs(dx) < 1e-9) { if (ax < b.x0 || ax > b.x1) continue; } else { let a = (b.x0 - ax) / dx, c = (b.x1 - ax) / dx; if (a > c) [a, c] = [c, a]; t0 = Math.max(t0, a); t1 = Math.min(t1, c); if (t0 > t1) continue; }
      if (Math.abs(dz) < 1e-9) { if (az < b.z0 || az > b.z1) continue; } else { let a = (b.z0 - az) / dz, c = (b.z1 - az) / dz; if (a > c) [a, c] = [c, a]; t0 = Math.max(t0, a); t1 = Math.min(t1, c); if (t0 > t1) continue; }
      if (t1 > 0.02 && t0 < 0.98 && t0 < (b.h ?? 1e9) / ly) return true; } return false; }; // blocked only where the ray to the light is still below the box's top (a low counter casts a short shadow)
  const L = new Float32Array(W * H * 3), col = new T.Color();
  for (const [lx, lz, y, c, p, R] of src) { ly = y; col.setHex(c); const B = box.filter((b) => b.x1 > lx - R && b.x0 < lx + R && b.z1 > lz - R && b.z0 < lz + R && !(lx > b.x0 && lx < b.x1 && lz > b.z0 && lz < b.z1));
    const i0 = Math.max(0, Math.floor((lx - R - x0) * D)), i1 = Math.min(W - 1, Math.ceil((lx + R - x0) * D)), j0 = Math.max(0, Math.floor((lz - R - z0) * D)), j1 = Math.min(H - 1, Math.ceil((lz + R - z0) * D));
    for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const x = x0 + (i + 0.5) / D, z = z0 + (j + 0.5) / D, d = Math.hypot(x - lx, z - lz, ly * K.height); if (d >= R) continue;
      const f = p * (1 - d / R) ** 2; if (f < 0.004 || hit(x, z, lx, lz, B)) continue; const k = (j * W + i) * 3; L[k] += col.r * f; L[k + 1] += col.g * f; L[k + 2] += col.b * f; } }
  const blur = (A, n) => { for (let q = 0; q < K.soft; q++) { const O = new Float32Array(A.length); for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) for (let c = 0; c < n; c++) { let s = 0, w = 0;
      for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) { const ii = i + di, jj = j + dj; if (ii < 0 || jj < 0 || ii >= W || jj >= H) continue; s += A[(jj * W + ii) * n + c]; w++; } O[(j * W + i) * n + c] = s / w; } A.set(O); } };
  blur(L, 3);
  const A = new Float32Array(W * H); for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) { const x = x0 + (i + 0.5) / D, z = z0 + (j + 0.5) / D; let m = K.aoR; // occlusion: distance to the nearest solid
    for (const b of box) { const dx = Math.max(b.x0 - x, 0, x - b.x1), dz = Math.max(b.z0 - z, 0, z - b.z1); m = Math.min(m, Math.hypot(dx, dz)); } A[j * W + i] = 1 - K.ao * (1 - m / K.aoR) ** 2; }
  blur(A, 1);
  const cv = (fill) => { const c = document.createElement('canvas'); c.width = W; c.height = H; const g = c.getContext('2d'), im = g.createImageData(W, H); fill(im.data); g.putImageData(im, 0, 0); const t = new T.CanvasTexture(c); return t; }; // flipped as usual: the canvas's top row (north) lands on the floor's far edge
  const lm = cv((d) => { for (let k = 0; k < W * H; k++) { d[k * 4] = Math.min(255, L[k * 3] * 255); d[k * 4 + 1] = Math.min(255, L[k * 3 + 1] * 255); d[k * 4 + 2] = Math.min(255, L[k * 3 + 2] * 255); d[k * 4 + 3] = 255; } });
  const ao = cv((d) => { for (let k = 0; k < W * H; k++) { d[k * 4] = d[k * 4 + 1] = d[k * 4 + 2] = A[k] * 255; d[k * 4 + 3] = 255; } });
  const m = fl.material; m.lightMap = lm; m.lightMapIntensity = K.intensity; m.aoMap = ao; m.aoMapIntensity = 1; m.needsUpdate = true; r.bake = { lm, ao }; }
