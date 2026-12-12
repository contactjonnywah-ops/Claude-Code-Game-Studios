/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- weapon sprites: a tiny software renderer bakes Duke-style pixel art at load ----------
// Guns point straight ahead, seen from just behind and right of the eye (like Duke 3D's viewmodels).
const SPR = { W: 320, H: 180, f: 250, cx: 160, cy: 25 }; // cy = screen centre (crosshair) in sprite pixels
const RAMP = {
  metal: ['#040506', '#090b0e', '#0f1216', '#161a20', '#1e232b', '#282e38', '#343c48', '#46505e', '#5e6a7c', '#8592a6', '#c4d0e0', '#f4f8ff'],
  dark: ['#050506', '#0c0d0f', '#141619', '#1d2024', '#272b30', '#33383e', '#424850', '#5a616b'],
  wood: ['#170a04', '#2b1408', '#43200d', '#5c2d13', '#773d1a', '#925024', '#ab6633', '#c47f45'],
  skin: ['#2a140c', '#4a2616', '#6e3c22', '#94573a', '#b87656', '#d69a78', '#ecc0a0'],
  sleeve: ['#0f120a', '#1b2011', '#283019', '#364123', '#47552e', '#5a6b3a'],
  red: ['#1e0202', '#3a0505', '#5e0909', '#860f0f', '#ae1a1a', '#d42a26', '#f25a46', '#ffa090'],
  yellow: ['#2a2000', '#5a4500', '#9a7600', '#d4a800', '#ffd21e'],
  brass: ['#3a2606', '#6a4a0e', '#9a7016', '#c89a24', '#ecc85a', '#fff0a0'],
  olive: ['#0d0f07', '#181c0d', '#242a14', '#323a1c', '#424c25', '#535f2f', '#68763b', '#83924c', '#a9b870'],
  amber: ['#1a0a02', '#361604', '#5a2808', '#80400e', '#a85c18', '#d08028', '#f0aa48', '#fff0c0'],
  cloth: ['#2a2418', '#4a4030', '#6e6248', '#948866', '#bcb08c'],
};
const SHINY = new Set(['metal', 'dark', 'red', 'amber', 'brass', 'olive']);
const LIGHT = new T.Vector3(-0.45, 0.75, -0.5).normalize();
let seed = 7; const srand = () => ((seed = (seed * 16807) % 2147483647) / 2147483647); // deterministic art
const V = (x, y, z) => new T.Vector3(x, y, z), V3 = (a) => V(a[0], a[1], a[2]);
function face(F, pts, ramp, o, center) {
  const n = new T.Vector3().subVectors(pts[1], pts[0]).cross(new T.Vector3().subVectors(pts[2], pts[0])).normalize();
  const cen = pts.reduce((a, p) => a.add(p), V(0, 0, 0)).divideScalar(pts.length); if (n.dot(cen.sub(center)) < 0) n.negate();
  F.push({ pts, n, ramp, edge: o.edge !== false, grad: o.grad !== false, tex: o.tex, flat: o.flat, bias: o.bias || 0 });
}
function box(F, c, s, ramp, o = {}) {
  const m = new T.Matrix4().makeRotationFromEuler(new T.Euler(o.rx || 0, o.ry || 0, o.rz || 0)).setPosition(c[0], c[1], c[2]), P = [];
  for (let i = 0; i < 8; i++) P.push(V(i & 1 ? s[0] / 2 : -s[0] / 2, i & 2 ? s[1] / 2 : -s[1] / 2, i & 4 ? s[2] / 2 : -s[2] / 2).applyMatrix4(m));
  for (const q of [[0, 2, 6, 4], [1, 5, 7, 3], [0, 4, 5, 1], [2, 3, 7, 6], [0, 1, 3, 2], [4, 6, 7, 5]]) face(F, q.map((i) => P[i]), ramp, o, V3(c));
}
function basis(ax) { const u = Math.abs(ax.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0), rt = u.clone().cross(ax).normalize(); return [rt, ax.clone().cross(rt)]; }
function cyl(F, a, b, r0, r1, n, ramp, o = {}) {
  const A = V3(a), B = V3(b), ax = B.clone().sub(A).normalize(), [rt, up] = basis(ax), mid = A.clone().add(B).multiplyScalar(0.5);
  const ring = (C, r) => Array.from({ length: n }, (_, i) => { const t = i / n * Math.PI * 2 + 0.3; return C.clone().addScaledVector(rt, Math.cos(t) * r).addScaledVector(up, Math.sin(t) * r); });
  const ra = ring(A, r0), rb = ring(B, r1);
  for (let i = 0; i < n; i++) { const j = (i + 1) % n; face(F, [ra[i], ra[j], rb[j], rb[i]], ramp, { ...o, edge: false, grad: false }, mid); }
  face(F, ra, ramp, o, mid); face(F, rb, ramp, o, mid);
}
// rounded-rectangle bar running along z (bevelled gun bodies); taper scales the far end
function prism(F, x, y, z0, z1, w, h, r, ramp, o = {}) {
  const pr = [], t = o.taper || 1;
  for (const [cx, cy, a0] of [[w / 2 - r, h / 2 - r, 0], [-w / 2 + r, h / 2 - r, Math.PI / 2], [-w / 2 + r, -h / 2 + r, Math.PI], [w / 2 - r, -h / 2 + r, Math.PI * 1.5]])
    for (let i = 0; i <= 3; i++) { const a = a0 + i / 3 * Math.PI / 2; pr.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]); }
  const A = pr.map(([u, v]) => V(x + u, y + v, z0)), B = pr.map(([u, v]) => V(x + u * t, y + v * t, z1)), mid = V(x, y, (z0 + z1) / 2);
  for (let i = 0; i < pr.length; i++) { const j = (i + 1) % pr.length; face(F, [A[i], A[j], B[j], B[i]], ramp, { ...o, edge: false, grad: false, tex: o.tex }, mid); }
  face(F, A, ramp, o, mid); face(F, B, ramp, o, mid);
}
// flat-coloured decal lying on a surface: disc, or quad from 4 points
function disc(F, c, nrm, r, col, k = 10) {
  const N = V3(nrm).normalize(), C = V3(c).addScaledVector(N, 0.004), [rt, up] = basis(N);
  F.push({ pts: Array.from({ length: k }, (_, i) => { const t = i / k * Math.PI * 2; return C.clone().addScaledVector(rt, Math.cos(t) * r).addScaledVector(up, Math.sin(t) * r); }), n: N, flat: col, edge: false, bias: -0.08 });
}
const backRect = (F, z, x0, y0, x1, y1, col) => F.push({ pts: [V(x0, y0, z), V(x1, y0, z), V(x1, y1, z), V(x0, y1, z)], n: V(0, 0, -1), flat: col, edge: false, bias: -0.08 });
// fist seen from behind on a grip: knuckle block, thumb up the left side, wrist and sleeve off the bottom
function fist(F, x, y, z, w = 0.26) {
  cyl(F, [x + 0.02, y - 0.2, z - 0.12], [x, y - 0.06, z], 0.1, 0.1, 10, 'skin');
  prism(F, x, y, z - 0.08, z + 0.16, w, 0.2, 0.08, 'skin');
  for (let k = 0; k < 4; k++) disc(F, [x - w / 2 + 0.04 + k * (w - 0.08) / 3, y + 0.04, z - 0.08], [0, 0.4, -1], 0.02, '#d69a78', 6);
  cyl(F, [x - w / 2 + 0.01, y + 0.02, z - 0.02], [x - w / 2 + 0.02, y + 0.14, z + 0.16], 0.045, 0.04, 8, 'skin');
}
function texture(g, s, tex, C) {
  let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9, a = 0, best = 0;
  s.forEach(([x, y], i) => { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); const [u, v] = s[(i + 1) % s.length], l = Math.hypot(u - x, v - y); if (l > best) { best = l; a = Math.atan2(v - y, u - x); } });
  g.save(); g.clip(); g.lineWidth = 1;
  if (tex === 'wood') { g.translate((x0 + x1) / 2, (y0 + y1) / 2); g.rotate(a); const R = Math.hypot(x1 - x0, y1 - y0);
    for (let k = -R; k < R; k += 2 + srand() * 2) { g.strokeStyle = C(srand() < 0.6 ? -1 : 1); g.beginPath(); const ph = srand() * 9; for (let x = -R; x <= R; x += 3) g.lineTo(x, k + Math.sin(x * 0.07 + ph) * 1.4); g.stroke(); } }
  else { const n = (x1 - x0) * (y1 - y0) / 22; for (let k = 0; k < n; k++) { g.fillStyle = C(srand() < 0.5 ? -1 : 1); g.fillRect(x0 + srand() * (x1 - x0) | 0, y0 + srand() * (y1 - y0) | 0, 1, 1); } }
  g.restore();
}
function post(g) { // hard alpha, film grain, 1px black ink outline
  const im = g.getImageData(0, 0, SPR.W, SPR.H), d = im.data, W = SPR.W, op = new Uint8Array(W * SPR.H);
  for (let i = 0; i < op.length; i++) { const k = i * 4; if (d[k + 3] < 110) { d[k + 3] = 0; continue; } op[i] = 1; d[k + 3] = 255; const n = (srand() - 0.5) * 10;
    const lum = 0.3 * d[k] + 0.59 * d[k + 1] + 0.11 * d[k + 2]; for (let c = 0; c < 3; c++) d[k + c] = 128 + (lum + (d[k + c] - lum) * 0.75 - 128) * 1.15 + n; } // same grade as the enemy art
  for (let i = 0; i < op.length; i++) { if (op[i]) continue; const x = i % W; if ((x > 0 && op[i - 1]) || (x < W - 1 && op[i + 1]) || op[i - W] || op[i + W]) { const k = i * 4; d[k] = d[k + 1] = d[k + 2] = 5; d[k + 3] = 255; } }
  g.putImageData(im, 0, 0);
}
function star(g, x, y, r, cols = ['#ff7a00', '#ffc21e', '#fff6c0']) {
  const rot = srand() * 6;
  [1, 0.72, 0.42].forEach((rr, ci) => {
    g.fillStyle = cols[ci]; g.beginPath();
    for (let i = 0; i < 18; i++) { const a = i / 18 * Math.PI * 2 + rot, R = (i % 2 ? 0.42 : 1) * r * rr * (0.75 + srand() * 0.5); g.lineTo(x + Math.cos(a) * R, y + Math.sin(a) * R * 0.85); }
    g.fill();
  });
}
const proj = (p) => [SPR.cx + SPR.f * p.x / p.z, SPR.cy - SPR.f * p.y / p.z];
// build(F, st) pushes faces; F.fl collects [point, radius] muzzle flashes, drawn when `flashes` is set
function renderSprite(build, st = {}, M = null, flashes = false) {
  const c = document.createElement('canvas'); c.width = SPR.W; c.height = SPR.H; const g = c.getContext('2d'), F = [], list = [];
  F.fl = []; build(F, st);
  if (M) { const seen = new Set(); for (const f of F) { for (const p of f.pts) if (!seen.has(p)) { seen.add(p); p.applyMatrix4(M); } f.n.transformDirection(M); } } // faces share corner vectors: move each once
  for (const f of F) {
    if (f.pts.some((p) => p.z < 0.5)) continue;
    const cen = f.pts.reduce((a, p) => a.add(p), V(0, 0, 0)).divideScalar(f.pts.length);
    if (f.n.dot(cen) >= 0) continue; f.cen = cen; f.key = cen.length() + f.bias; list.push(f);
  }
  list.sort((a, b) => b.key - a.key);
  for (const f of list) {
    const s = f.pts.map(proj); let ar = 0; s.forEach(([x, y], i) => { const [u, v] = s[(i + 1) % s.length]; ar += x * v - u * y; });
    if (Math.abs(ar) < 4) continue; // edge-on sliver
    g.beginPath(); s.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.closePath();
    if (f.flat) { g.fillStyle = f.flat; g.fill(); continue; }
    const R = RAMP[f.ramp], H = LIGHT.clone().add(f.cen.clone().negate().normalize()).normalize();
    const sh = 0.08 + 0.72 * Math.max(0, f.n.dot(LIGHT)) + (SHINY.has(f.ramp) ? 1.0 : 0.2) * Math.pow(Math.max(0, f.n.dot(H)), 40);
    const idx = Math.round(Math.min(1, sh) * (R.length - 1)), C = (k) => R[Math.max(0, Math.min(R.length - 1, idx + k))];
    if (f.grad) { let y0 = 1e9, y1 = -1e9; for (const [, y] of s) { y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
      const gr = g.createLinearGradient(0, y0, 0, y1 + 0.01); for (const [t, k] of [[0, 1], [0.2, 1], [0.2, 0], [0.65, 0], [0.65, -1], [1, -1]]) gr.addColorStop(t, C(k)); g.fillStyle = gr; }
    else g.fillStyle = C(0);
    g.fill(); if (f.tex) texture(g, s, f.tex, C);
    if (f.edge) { g.beginPath(); s.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.closePath(); g.strokeStyle = C(-2); g.lineWidth = 1; g.stroke(); }
  }
  post(g);
  if (flashes) for (const [p, r, cols] of F.fl) { const q = M ? p.clone().applyMatrix4(M) : p, [x, y] = proj(q); star(g, x, y, r * SPR.f / q.z, cols); }
  return c;
}
function buildSaw(F, st) {
  const X = 0.3, Y = -0.4;
  const BY = Y + 0.1, BX = X - 0.02; // guide bar runs straight ahead, laid flat so its broad face shows
  box(F, [BX, BY, 2.2], [0.2, 0.035, 1.1], 'metal');
  cyl(F, [BX, BY - 0.018, 2.75], [BX, BY + 0.018, 2.75], 0.1, 0.1, 14, 'metal');
  for (let z = 1.7 + (st.phase || 0); z < 2.75; z += 0.08) for (const [x, k] of [[BX - 0.105, 0], [BX + 0.105, 1]]) box(F, [x, BY, z], [0.035, 0.05, 0.045], (Math.round(z * 12.5) + k) % 2 ? 'dark' : 'metal');
  if (st.blood) for (let k = 0; k < 16; k++) disc(F, [BX - 0.08 + srand() * 0.16, BY + 0.019, 1.75 + srand() * 0.95], [0, 1, 0], 0.012 + srand() * 0.025, srand() < 0.5 ? '#7a0606' : '#b01010', 7);
  box(F, [BX, BY - 0.06, 1.68], [0.12, 0.08, 0.1], 'dark');
  prism(F, X, Y, 1.05, 1.68, 0.34, 0.34, 0.09, 'red', { taper: 0.9 });
  prism(F, X, Y + 0.15, 1.1, 1.6, 0.24, 0.08, 0.03, 'dark');
  for (let k = 0; k < 4; k++) backRect(F, 1.048, X - 0.12, Y - 0.1 - k * 0.04, X + 0.02, Y - 0.115 - k * 0.04, '#140303');
  F.push({ pts: [V(X + 0.06, Y - 0.02, 1.048), V(X + 0.14, Y - 0.02, 1.048), V(X + 0.1, Y + 0.06, 1.048)], n: V(0, 0, -1), flat: '#ffd21e', edge: false, bias: -0.08 });
  backRect(F, 1.048, X - 0.15, Y + 0.08, X + 0.15, Y + 0.1, '#f0e0c0');
  box(F, [X + 0.07, Y + 0.13, 1.02], [0.14, 0.04, 0.04], 'dark'); disc(F, [X - 0.1, Y + 0.05, 1.048], [0, 0, -1], 0.03, '#1d2024', 8);
  cyl(F, [X + 0.2, Y + 0.02, 1.45], [X + 0.2, Y + 0.02, 1.7], 0.035, 0.03, 8, 'dark');
  box(F, [X, Y - 0.24, 1.12], [0.1, 0.18, 0.16], 'dark');
  fist(F, X, Y - 0.32, 1.05, 0.24);
}
function buildSMG(F) {
  const X = 0.36, Y = -0.3;
  box(F, [X, Y - 0.29, 1.85], [0.14, 0.4, 0.2], 'dark', { rx: -0.15 });
  for (let k = 0; k < 4; k++) box(F, [X - 0.071, Y - 0.17 - k * 0.08, 1.85], [0.004, 0.025, 0.16], 'metal', { edge: false });
  cyl(F, [X, Y - 0.04, 2.2], [X, Y - 0.04, 2.7], 0.1, 0.1, 16, 'metal');
  for (let z = 2.3; z < 2.66; z += 0.12) for (const a of [1.7, 2.3, 2.9]) disc(F, [X + Math.cos(a) * 0.1, Y - 0.04 + Math.sin(a) * 0.1, z], [Math.cos(a), Math.sin(a), 0], 0.026, '#050506', 8);
  cyl(F, [X, Y - 0.04, 2.7], [X, Y - 0.04, 2.86], 0.055, 0.055, 10, 'dark');
  box(F, [X, Y + 0.12, 2.18], [0.03, 0.09, 0.04], 'dark');
  prism(F, X, Y, 1.12, 2.2, 0.3, 0.3, 0.07, 'metal', { taper: 0.94 });
  prism(F, X, Y + 0.175, 1.22, 2.1, 0.12, 0.05, 0.01, 'dark');
  for (let z = 1.32; z < 2.06; z += 0.12) box(F, [X, Y + 0.21, z], [0.14, 0.03, 0.05], 'metal');
  box(F, [X - 0.065, Y + 0.22, 1.17], [0.04, 0.09, 0.05], 'dark'); box(F, [X + 0.065, Y + 0.22, 1.17], [0.04, 0.09, 0.05], 'dark');
  backRect(F, 1.118, X - 0.1, Y - 0.09, X + 0.1, Y + 0.08, '#202328'); backRect(F, 1.117, X - 0.1, Y + 0.08, X + 0.1, Y + 0.095, '#9aa2ae');
  for (let k = 0; k < 3; k++) backRect(F, 1.116, X - 0.07, Y + 0.03 - k * 0.05, X + 0.07, Y + 0.015 - k * 0.05, '#08090b');
  disc(F, [X + 0.115, Y + 0.1, 1.118], [0, 0, -1], 0.017, '#ff3020', 8);
  for (const [dx, dy] of [[-0.12, 0.11], [0.12, -0.11], [-0.12, -0.11]]) disc(F, [X + dx, Y + dy, 1.118], [0, 0, -1], 0.011, '#c8cdd5', 6);
  cyl(F, [X - 0.15, Y + 0.04, 1.55], [X - 0.22, Y + 0.04, 1.55], 0.028, 0.028, 8, 'metal'); disc(F, [X - 0.225, Y + 0.04, 1.55], [-1, 0, 0], 0.03, '#2a2e36', 8);
  box(F, [X - 0.151, Y - 0.04, 1.7], [0.004, 0.025, 0.45], 'red', { edge: false });
  box(F, [X + 0.01, Y - 0.29, 1.27], [0.16, 0.3, 0.22], 'dark', { rx: 0.25 });
  fist(F, X + 0.01, Y - 0.38, 1.2, 0.26);
  F.fl.push([V(X, Y - 0.04, 2.94), 0.26]);
}
function buildSG(F) {
  const X = 0.2, Y = -0.34;
  for (const dx of [-0.1, 0.1]) cyl(F, [X + dx, Y + 0.05, 1.55], [X + dx, Y + 0.06, 2.7], 0.095, 0.092, 16, 'metal');
  box(F, [X, Y + 0.14, 2.1], [0.05, 0.035, 1.1], 'dark'); cyl(F, [X, Y + 0.165, 2.62], [X, Y + 0.165, 2.66], 0.022, 0.022, 6, 'brass');
  prism(F, X, Y - 0.13, 1.62, 2.4, 0.3, 0.13, 0.05, 'wood', { tex: 'wood' });
  for (let k = 0; k < 6; k++) box(F, [X - 0.151, Y - 0.13, 1.72 + k * 0.1], [0.004, 0.09, 0.02], 'wood', { edge: false });
  prism(F, X, Y, 1.02, 1.6, 0.42, 0.27, 0.05, 'metal', { tex: 'metal' });
  for (const [x0, y0, x1, y1] of [[-0.16, 0.08, -0.04, 0.095], [0.04, 0.08, 0.16, 0.095], [-0.17, -0.1, -0.05, -0.085], [0.05, -0.1, 0.17, -0.085]]) backRect(F, 1.018, X + x0, Y + y0, X + x1, Y + y1, '#c89a24');
  box(F, [X, Y + 0.16, 1.12], [0.06, 0.04, 0.16], 'metal');
  cyl(F, [X - 0.22, Y - 0.06, 1.56], [X + 0.22, Y - 0.06, 1.56], 0.035, 0.035, 8, 'brass');
  prism(F, X + 0.02, Y - 0.2, 0.62, 1.02, 0.27, 0.3, 0.07, 'wood', { tex: 'wood' }); // stock runs off the bottom edge
  box(F, [X, Y - 0.17, 1.45], [0.04, 0.12, 0.03], 'dark');
  prism(F, X, Y - 0.24, 1.85, 2.2, 0.36, 0.1, 0.045, 'skin');
  for (let k = 0; k < 4; k++) cyl(F, [X + 0.17, Y - 0.26, 1.9 + k * 0.085], [X + 0.17, Y - 0.1, 1.9 + k * 0.085], 0.035, 0.03, 8, 'skin');
  cyl(F, [X - 0.17, Y - 0.26, 1.9], [X - 0.17, Y - 0.1, 2.12], 0.04, 0.034, 8, 'skin');
  F.fl.push([V(X - 0.1, Y + 0.06, 2.78), 0.3], [V(X + 0.1, Y + 0.06, 2.78), 0.3]);
}
function buildMolotov(F, st) {
  const X = 0.38, Y = -0.66;
  if (st.empty) { prism(F, X, Y - 0.05, 1.2, 1.42, 0.26, 0.22, 0.09, 'skin'); for (let k = 0; k < 4; k++) cyl(F, [X - 0.1 + k * 0.065, Y + 0.05, 1.3], [X - 0.12 + k * 0.07, Y + 0.18, 1.38], 0.03, 0.026, 8, 'skin'); return; }
  cyl(F, [X, Y - 0.22, 1.42], [X, Y + 0.1, 1.42], 0.1, 0.1, 16, 'amber');
  cyl(F, [X, Y + 0.1, 1.42], [X, Y + 0.18, 1.42], 0.1, 0.04, 16, 'amber');
  cyl(F, [X, Y + 0.18, 1.42], [X, Y + 0.32, 1.42], 0.04, 0.04, 10, 'amber');
  backRect(F, 1.315, X - 0.07, Y - 0.02, X + 0.07, Y + 0.08, '#d8c8a0'); backRect(F, 1.314, X - 0.07, Y + 0.025, X + 0.07, Y + 0.04, '#a01414');
  disc(F, [X - 0.05, Y + 0.05, 1.33], [-0.5, 0, -1], 0.018, '#fff0c0', 6);
  box(F, [X, Y + 0.36, 1.42], [0.075, 0.1, 0.075], 'cloth', { rz: 0.25 }); box(F, [X + 0.03, Y + 0.3, 1.36], [0.03, 0.08, 0.02], 'cloth', { rz: -0.4 });
  prism(F, X + 0.02, Y - 0.12, 1.42, 1.6, 0.24, 0.2, 0.08, 'skin');
  for (let k = 0; k < 4; k++) cyl(F, [X - 0.11, Y - 0.19 + k * 0.05, 1.3], [X + 0.11, Y - 0.19 + k * 0.05, 1.3], 0.03, 0.03, 8, 'skin');
  cyl(F, [X - 0.12, Y - 0.2, 1.36], [X - 0.11, Y - 0.04, 1.32], 0.035, 0.03, 8, 'skin');
  F.fl.push([V(X, Y + 0.45, 1.42), 0.08, ['#ff4000', '#ff9a1e', '#fff0a0']]);
}
function buildRL(F) {
  const X = 0.42, Y = -0.36;
  cyl(F, [X, Y, 1.25], [X, Y + 0.03, 2.55], 0.27, 0.27, 20, 'olive', { tex: 'metal' });
  for (const [z0, z1, r] of [[2.0, 2.1, 'yellow'], [2.1, 2.18, 'dark'], [2.18, 2.28, 'yellow'], [2.28, 2.36, 'dark']]) cyl(F, [X, Y + 0.03 * (z0 - 1.25) / 1.3, z0], [X, Y + 0.03 * (z1 - 1.25) / 1.3, z1], 0.275, 0.275, 20, r);
  cyl(F, [X, Y + 0.03, 2.45], [X, Y + 0.03, 2.63], 0.3, 0.3, 20, 'metal');
  cyl(F, [X, Y, 1.18], [X, Y, 1.34], 0.31, 0.31, 20, 'metal');
  disc(F, [X, Y, 1.18], [0, 0, -1], 0.23, '#0a0a0b', 20); disc(F, [X, Y, 1.181], [0, 0, -1], 0.14, '#6a0c0c', 14); disc(F, [X - 0.03, Y + 0.03, 1.182], [0, 0, -1], 0.05, '#c82020', 8);
  for (const a of [0.8, 2.4, 3.9, 5.5]) { const ca = Math.cos(a), sa = Math.sin(a); F.push({ pts: [V(X + ca * 0.07, Y + sa * 0.07, 1.183), V(X + ca * 0.21, Y + sa * 0.21, 1.183), V(X + ca * 0.21 - sa * 0.025, Y + sa * 0.21 + ca * 0.025, 1.183), V(X + ca * 0.07 - sa * 0.025, Y + sa * 0.07 + ca * 0.025, 1.183)], n: V(0, 0, -1), flat: '#3a3f46', edge: false, bias: -0.2 }); }
  for (let k = 0; k < 10; k++) { const a = k / 10 * Math.PI * 2; disc(F, [X + Math.cos(a) * 0.27, Y + Math.sin(a) * 0.27, 1.179], [0, 0, -1], 0.012, '#c8cdd5', 6); }
  box(F, [X - 0.26, Y + 0.18, 1.75], [0.05, 0.12, 0.35], 'metal');
  cyl(F, [X - 0.26, Y + 0.29, 1.5], [X - 0.26, Y + 0.29, 2.05], 0.065, 0.065, 12, 'dark');
  disc(F, [X - 0.26, Y + 0.29, 1.5], [0, 0, -1], 0.048, '#30c8dc', 10); disc(F, [X - 0.275, Y + 0.305, 1.499], [0, 0, -1], 0.016, '#d0fbff', 6);
  box(F, [X - 0.285, Y - 0.04, 1.85], [0.04, 0.18, 0.7], 'metal', { tex: 'metal' });
  for (let k = 0; k < 4; k++) for (const dy of [-0.06, 0.06]) disc(F, [X - 0.306, Y - 0.04 + dy, 1.6 + k * 0.17], [-1, 0, 0], 0.012, '#b0b6c0', 6);
  box(F, [X - 0.08, Y + 0.27, 1.95], [0.09, 0.012, 0.6], 'red', { edge: false });
  box(F, [X + 0.05, Y - 0.38, 1.62], [0.12, 0.24, 0.16], 'dark', { rx: 0.2 });
  fist(F, X + 0.05, Y - 0.46, 1.55, 0.25);
  F.fl.push([V(X, Y + 0.03, 2.7), 0.34], [V(X, Y, 1.12), 0.28]);
}
// reload pose: gun canted over and dropped
const cantM = (a, p, dy) => new T.Matrix4().makeTranslation(p[0], p[1] + dy, p[2]).multiply(new T.Matrix4().makeRotationZ(a)).multiply(new T.Matrix4().makeRotationX(-0.12)).multiply(new T.Matrix4().makeTranslation(-p[0], -p[1], -p[2]));
// Viewmodel framing, after Doom / Duke 3D / Blood: the gun rises out of the bottom edge just right of centre,
// seen slightly from above, angled up so the muzzle sits a little under the crosshair; ~40% of screen height.
// poseM re-poses a model built along +z: its back point B goes to P, pitched up and yawed in toward the centre.
const poseM = (B, P, pitch, yaw) => new T.Matrix4().makeTranslation(P[0], P[1], P[2]).multiply(new T.Matrix4().makeRotationY(yaw)).multiply(new T.Matrix4().makeRotationX(-pitch)).multiply(new T.Matrix4().makeTranslation(-B[0], -B[1], -B[2]));
const POSE = {
  saw: poseM([0.3, -0.4, 1.05], [0.17, -0.52, 0.8], 0.1, -0.08),
  smg: poseM([0.36, -0.3, 1.12], [0.15, -0.48, 0.75], 0.12, -0.068),
  sg: poseM([0.2, -0.34, 1.02], [0.09, -0.5, 0.8], 0.11, -0.05),
  mol: poseM([0.38, -0.66, 1.42], [0.24, -0.5, 1.1], 0, 0),
  rl: poseM([0.42, -0.36, 1.2], [0.3, -0.42, 0.85], 0.06, -0.08),
};
const at = (k, m) => (m ? POSE[k].clone().multiply(m) : POSE[k]);
const SPRITES = [
  { idle: renderSprite(buildSaw, {}, at('saw')), idle2: renderSprite(buildSaw, { phase: 0.04 }, at('saw', new T.Matrix4().makeTranslation(0, -0.01, 0))), fire: renderSprite(buildSaw, { blood: 1 }, at('saw')), fire2: renderSprite(buildSaw, { blood: 1, phase: 0.04 }, at('saw', new T.Matrix4().makeTranslation(0.01, 0.015, 0))) },
  { idle: renderSprite(buildSMG, {}, at('smg')), fire: renderSprite(buildSMG, {}, at('smg'), true) },
  { idle: renderSprite(buildSG, {}, at('sg')), fire: renderSprite(buildSG, {}, at('sg'), true), reload: renderSprite(buildSG, {}, at('sg', cantM(0.28, [0.2, -0.34, 1.5], -0.1))) },
  { idle: renderSprite(buildMolotov, {}, at('mol'), true), idle2: renderSprite(buildMolotov, {}, at('mol'), true), fire: renderSprite(buildMolotov, { empty: 1 }, at('mol', new T.Matrix4().makeTranslation(0, 0.08, 0.1))) },
  { idle: renderSprite(buildRL, {}, at('rl')), fire: renderSprite(buildRL, {}, at('rl'), true), reload: renderSprite(buildRL, {}, at('rl', cantM(-0.18, [0.42, -0.36, 1.5], -0.12))) },
];
// AI-drawn weapon art (assets/weapons.js) replaces the rendered frames once loaded: idle is the picture, fire adds
// our muzzle flash at its tip, reload tilts and drops it, the molotov's thrown frame is an empty hand-down (blank).
SPRITES.splice(4, 0, { ...SPRITES[1] }); // nailer slot: borrows the SMG frames until its own art loads
SPRITES.push(...[0, 1, 2, 3, 4].map(() => ({ ...SPRITES[1] }))); // power-gun slots until their art loads
// Dr Shakala's voodoo doll: drawn here in 2D (placeholder art, no file): a burlap doll in your left hand, a pin stabbed in from the right, or a hand passed over it
function voodooFrame(mode, bob = 0) { const c = document.createElement('canvas'); c.width = SPR.W; c.height = SPR.H; const g = c.getContext('2d'), X = 150, Y = 96 + bob, sq = mode === 'fire' ? 0.9 : 1; g.translate(X, Y); g.scale(1.35, 1.35); g.translate(-X, -Y);
  const skin = (x, y, w, h, r = 0) => { g.save(); g.translate(x, y); g.rotate(r); g.fillStyle = '#c08a64'; g.fillRect(-w / 2, -h / 2, w, h); g.fillStyle = '#a06e4c'; g.fillRect(-w / 2, h / 2 - 5, w, 5); g.restore(); };
  skin(X - 6, Y + 52, 60, 34, -0.15); skin(X - 46, Y + 40, 22, 30, 0.4); // the holding hand and its thumb
  g.save(); g.translate(X, Y); g.scale(1 / sq, sq); g.fillStyle = '#8a6a40'; g.beginPath(); g.ellipse(0, -30, 20, 18, 0, 0, 7); g.fill(); // head
  g.fillRect(-14, -14, 28, 40); g.fillRect(-30, -10, 60, 12); g.fillRect(-14, 22, 11, 26); g.fillRect(3, 22, 11, 26); // body, arms, legs
  g.strokeStyle = '#4a3418'; g.lineWidth = 2; for (let k = -12; k < 26; k += 6) { g.beginPath(); g.moveTo(-14, k); g.lineTo(14, k + 2); g.stroke(); } // burlap weave
  g.strokeStyle = '#201008'; g.lineWidth = 3; for (const ex of [-8, 8]) { g.beginPath(); g.moveTo(ex - 4, -36); g.lineTo(ex + 4, -28); g.moveTo(ex + 4, -36); g.lineTo(ex - 4, -28); g.stroke(); } // button-stitch X eyes
  g.beginPath(); g.moveTo(-9, -20); for (let k = -9; k <= 9; k += 3) g.lineTo(k, k % 6 ? -18 : -21); g.stroke(); // stitched mouth
  g.fillStyle = '#b02010'; g.fillRect(-6, -6, 12, 10); // a red heart patch
  for (const [px, py, col] of [[-20, -40, '#ff3050'], [16, 8, '#40c0ff'], [-10, 30, '#ffd030']]) { g.strokeStyle = '#c8c8d0'; g.lineWidth = 2; g.beginPath(); g.moveTo(px, py); g.lineTo(px + 10, py - 12); g.stroke(); g.fillStyle = col; g.beginPath(); g.arc(px + 11, py - 13, 4, 0, 7); g.fill(); } g.restore(); // old pins
  if (mode === 'fire') { g.strokeStyle = '#e0e0e8'; g.lineWidth = 3; g.beginPath(); g.moveTo(X + 4, Y - 2); g.lineTo(X + 70, Y - 40); g.stroke(); g.fillStyle = '#ff2040'; g.beginPath(); g.arc(X + 72, Y - 41, 6, 0, 7); g.fill(); skin(X + 92, Y - 46, 40, 26, -0.5); // a fresh pin, driven home
    g.fillStyle = '#c01010'; for (let k = 0; k < 6; k++) g.fillRect(X - 2 + (k * 7) % 12 - 6, Y + 2 + k * 3, 3, 3); }
  if (mode === 'wave') { skin(X + 6, Y - 74, 70, 30, 0.1); for (let k = 0; k < 4; k++) skin(X - 20 + k * 15, Y - 94, 10, 26, 0.1); // an open hand over the doll, purple smoke curling off it
    g.globalAlpha = 0.7; g.strokeStyle = '#a060ff'; g.lineWidth = 4; for (let k = 0; k < 5; k++) { g.beginPath(); g.moveTo(X - 30 + k * 15, Y - 50); g.bezierCurveTo(X - 40 + k * 15, Y - 30, X - 10 + k * 15, Y - 20, X - 25 + k * 15, Y); g.stroke(); } g.globalAlpha = 1; }
  post(g); return c; }
// the user's doll art (assets/voodoo.js): two layers, the doll hand and the pin hand, moved separately for the two attacks
const VOOART = { n: 0, parts: {}, drops: [] }; if (window.AI_VOODOO) for (const k in AI_VOODOO) { const [src, x, y, w, h] = AI_VOODOO[k], im = new Image(); im.onload = () => { VOOART.n++; }; im.src = src; VOOART.parts[k] = { im, x, y, w, h }; }
function drawVoodoo(g, now) { const P = VOOART.parts, ox = (SPR.W - 205) / 2, oy = 4, ts = now - VOO.stabT, th = now - VOO.waveT, ease = (x) => x * x * (3 - 2 * x);
  let dx = 0, dy = Math.sin(now * 2) * 2, sq = 1, jx = 0, px = Math.sin(now * 1.6 + 1) * 2, py = Math.sin(now * 2.3) * 2, pr = 0;
  if (ts >= 0 && ts < 0.34) { // stab: a short draw back, a hard thrust into the doll's chest, a beat, then back
    if (ts < 0.07) { const k = ease(ts / 0.07); px += 10 * k; py -= 8 * k; pr = 0.12 * k; }
    else if (ts < 0.12) { const k = ease((ts - 0.07) / 0.05); px += 10 - 54 * k; py += -8 + 38 * k; pr = 0.12 - 0.2 * k; }
    else if (ts < 0.2) { px -= 44; py += 30; pr = -0.08; sq = 0.93; jx = -3; if (!VOOART.hit) { VOOART.hit = true; for (let i = 0; i < 9; i++) VOOART.drops.push({ x: ox + 58, y: oy + 80, vx: -40 + Math.random() * 120, vy: -90 - Math.random() * 80, t: 0 }); } }
    else { const k = ease((ts - 0.2) / 0.14); px += -44 * (1 - k); py += 30 * (1 - k); pr = -0.08 * (1 - k); sq = 0.93 + 0.07 * k; } }
  else VOOART.hit = false;
  if (th >= 0 && th < 0.75) { // hex: the pin hand lifts over the doll and passes back and forth above it, the doll shuddering
    const up = th < 0.15 ? ease(th / 0.15) : th > 0.6 ? 1 - ease((th - 0.6) / 0.15) : 1; px += (-50 + Math.sin(th * 20) * 18) * up; py += -62 * up; pr = (-0.35 + Math.sin(th * 20) * 0.15) * up; jx = (Math.random() - 0.5) * 4 * up; }
  const D = P.doll, Q = P.pin; g.save(); g.translate(ox + D.x + D.w / 2 + dx + jx, oy + D.y + D.h + dy); g.scale(1, sq); g.drawImage(D.im, -D.w / 2, -D.h); g.restore();
  if (th >= 0 && th < 0.75) { g.save(); g.globalAlpha = 0.6; g.strokeStyle = '#a060ff'; g.lineWidth = 3; for (let k = 0; k < 4; k++) { const x0 = ox + 40 + k * 14 + Math.sin(now * 9 + k) * 5; g.beginPath(); g.moveTo(x0, oy + 60); g.bezierCurveTo(x0 - 10, oy + 40, x0 + 12, oy + 28, x0 + Math.sin(now * 7 + k) * 8, oy + 8); g.stroke(); } g.restore(); } // purple smoke rising off the doll
  g.save(); g.translate(ox + Q.x + Q.w * 0.6 + px, oy + Q.y + Q.h + py); g.rotate(pr); g.drawImage(Q.im, -Q.w * 0.6, -Q.h); g.drawImage(Q.im, 0, Q.h - 2, Q.w, 2, -Q.w * 0.6, -1, Q.w, 90); g.restore(); // the pin hand turns about its wrist; its sleeve runs on off the bottom when it is raised
  const dt = Math.min(0.05, lastDt || 0.016); g.fillStyle = '#9a0c0c'; for (let i = VOOART.drops.length - 1; i >= 0; i--) { const d = VOOART.drops[i]; d.t += dt; d.vy += 600 * dt; d.x += d.vx * dt; d.y += d.vy * dt; g.fillRect(d.x | 0, d.y | 0, 3, 3); if (d.t > 0.6) VOOART.drops.splice(i, 1); } } // blood flicks off the doll
SPRITES.push({ idle: voodooFrame('idle'), idle2: voodooFrame('idle', 2), fire: voodooFrame('fire'), wave: voodooFrame('wave') }); // slot 11: the voodoo doll
const AI_WEAPON_ORDER = ['saw', 'smg', 'sg', 'mol', 'nail', 'rl', 'mini', 'tesla', 'flame', 'micro', 'chick'];
for (const [k, w] of Object.entries(window.AI_WEAPON || {})) {
  const alt = /2$/.test(k) && AI_WEAPON_ORDER.includes(k.slice(0, -1)), i = AI_WEAPON_ORDER.indexOf(alt ? k.slice(0, -1) : k), img = new Image(); // 'micro2': the second view
  img.onload = () => {
    if (alt) { AIW2[i] = { img, mx: w.mx, my: w.my }; return; }
    const mk = (fn) => { const c = document.createElement('canvas'); c.width = SPR.W; c.height = SPR.H; fn(c.getContext('2d')); return c; };
    const base = (g) => g.drawImage(img, 0, 0), S = SPRITES[i];
    S.idle = mk(base);
    if (k === 'saw') { S.idle2 = mk((g) => g.drawImage(img, 1, 1)); S.fire = mk((g) => g.drawImage(img, -1, 1)); S.fire2 = mk((g) => g.drawImage(img, 1, -1)); }
    else if (k === 'mol') { S.idle2 = mk((g) => { base(g); star(g, w.mx, w.my + 4, 7, ['#ff4000', '#ff9a1e', '#fff0a0']); }); S.fire = mk(() => {}); }
    else {
      S.fire = mk((g) => { base(g); star(g, w.mx, w.my, k === 'sg' ? 26 : k === 'rl' ? 30 : 18); });
      if (S.reload) S.reload = mk((g) => { g.translate(SPR.W, SPR.H + 30); g.rotate(k === 'rl' ? -0.25 : 0.3); g.translate(-SPR.W, -SPR.H); base(g); });
    }
    let src = img;
    if (k === 'mol') { // remove the painted flame above the wick; drawMolFlame() animates a live one there
      src = mk(base); const g = src.getContext('2d'), d = g.getImageData(0, 0, SPR.W, w.my + 34);
      for (let n = 0; n < d.data.length; n += 4) { const r = d.data[n], gg = d.data[n + 1], b = d.data[n + 2]; if (r > 150 && r - b > 70 && gg < r) d.data[n + 3] = 0; }
      g.putImageData(d, 0, 0);
    }
    if (window.AI_ANIM && AI_ANIM[k] && k !== 'chick') return; // weapons with sprite-sheet frames keep those (whichever image finishes loading first)
    AIW[i] = { img: src, mx: w.mx, my: w.my }; gunKey = '';
  };
  img.src = w.uri;
}
const ANIM = Object.fromEntries(Object.entries(window.AI_ANIM || {}).map(([k, a]) => [k, a.map((u) => { const im = new Image(); if (k === 'miniF') im.onload = () => warmFlash(im); im.src = u; return im; })])); // sprite-sheet frames per weapon
function warmFlash(im) { // the painted minigun flash has a pale white rim: turn white-ish pixels into a see-through orange glow
  im.onload = null; const c = document.createElement('canvas'); c.width = im.naturalWidth; c.height = im.naturalHeight; const g = c.getContext('2d'); g.drawImage(im, 0, 0); const D = g.getImageData(0, 0, c.width, c.height), d = D.data;
  for (let i = 0; i < d.length; i += 4) { if (d[i] <= 200 || d[i + 1] <= 160 || d[i + 2] <= 125) continue; const w = Math.min(1, (d[i + 2] - 125) / 110); d[i + 1] -= w * 70; d[i + 2] -= w * 160; d[i + 3] *= 1 - 0.45 * w; }
  g.putImageData(D, 0, 0); im.src = c.toDataURL(); }
// weapons animated from video clips (assets/anim.js AI_ANIM_MUZZLE): anchored a little below the muzzle so the hands show above the HUD
const CLIPS = window.AI_ANIM_MUZZLE || {}; // clip weapons sit low so their own flash / fire and the crosshair stay clear
for (const [k, mx, my] of [['chick', 205, 30], ['micro', 160, 18], ...Object.entries(CLIPS).map(([k, m]) => [k, m[0], m[1]])]) { const F = ANIM[k]; if (!F || !F.length) continue; // animated-only weapons: their first frame stands in as the base art
  F[0].addEventListener('load', () => { const i = AI_WEAPON_ORDER.indexOf(k); AIW[i] = { img: F[0], mx, my, ay: CLIPS[k] ? my + (k === 'saw' ? 8 : k === 'micro' || k === 'tesla' ? 4 : -10) : my }; SPRITES[i].idle = F[0]; gunKey = ''; }); }
const gunc = document.getElementById('gunc'), gctx = gunc.getContext('2d');
let gunKey = '';
let gunK = 1;
function sizeGun() { const k = gunK = Math.max(1, Math.round((innerHeight - 104) * 0.5 / SPR.H)); gunc.style.width = SPR.W * k + 'px'; gunc.style.height = SPR.H * k + 'px'; }
addEventListener('resize', sizeGun); sizeGun();
// ---------- viewmodel animation: the AI gun art is redrawn every frame with recoil, reloads, throws and effects ----------
// Effects live in viewmodel-canvas pixels: muzzle flashes, rising smoke, ejected casings/shells, saw sparks.
const AIW = {}, AIW2 = {}; // weapon index -> { img, mx, my }; AIW2: alternate view (unused now that the microwave animates)
const VM = { t0: -9, shot: 0, smoke: [], brass: [], sparks: [], heat: {} }; // heat: per weapon key, 0..1, from long bursts
const VMCFG = { // per weapon: kick px, kick rotation, kick decay, flash radius, casing colour or null, smoke per shot
  smg: { kick: 16, rot: 0.07, decay: 15, flash: 0, brass: '#d8a830', smoke: 1 }, // the pistol (keeps the smg slot and art key)
  sg: { kick: 30, rot: 0.1, decay: 9, flash: 34, brass: '#c02a1a', smoke: 4 },
  nail: { kick: 7, rot: 0.02, decay: 32, flash: 10, brass: null, smoke: 0 },
  mini: { kick: 5, rot: 0.01, decay: 40, flash: 15, brass: '#d8a830', smoke: 0, heat: 0.018 }, // heat: added per shot (full after a few seconds' burst)
  tesla: { kick: 1.5, rot: 0, decay: 30, flash: 0, brass: null, smoke: 0, heat: 0.022 },
  flame: { kick: 1, rot: 0, decay: 30, flash: 0, brass: null, smoke: 0 },
  micro: { kick: 0, rot: 0, decay: 30, flash: 0, brass: null, smoke: 0 },
  chick: { kick: 0, rot: 0, decay: 1, flash: 0, brass: null, smoke: 0 },
  rl: { kick: 26, rot: 0.06, decay: 7, flash: 30, brass: null, smoke: 9 },
  saw: { kick: 0, rot: 0, decay: 1, flash: 0, brass: null, smoke: 0 },
  mol: { kick: 0, rot: 0, decay: 1, flash: 0, brass: null, smoke: 0, wick: [-12, 31] }, // wick: flame base offset from the art's top pixel
};
function vmFired(w) { // called from fire(): stamp the shot and spawn casings and smoke at the muzzle
  const k = AI_WEAPON_ORDER[player.w], A = AIW[player.w], C = VMCFG[k]; VM.t0 = performance.now() / 1000; VM.shot++;
  if (!A || !C) return; if (C.heat) VM.heat[k] = Math.min(1, (VM.heat[k] || 0) + C.heat);
  if (C.brass) for (let n = 0; n < (k === 'sg' ? 0 : 1); n++) VM.brass.push({ x: A.mx + 30, y: A.my + 50, vx: 90 + Math.random() * 60, vy: -120 - Math.random() * 60, r: 0, vr: 18, life: 0.8, col: C.brass, w: 4, h: 2 });
  VM.puff = (VM.puff || 0) + C.smoke; // spawned on the next drawn frame, at the muzzle where the kicked gun actually is
  if (k === 'rl') for (let n = 0; n < 10; n++) VM.smoke.push({ x: 300 + Math.random() * 30, y: 175, vx: 40 + Math.random() * 60, vy: -40 - Math.random() * 40, r: 10 + Math.random() * 12, life: 0.8 + Math.random() * 0.5, max: 1.3 }); // backblast
}
function flashBurst(g, x, y, r, seed) { // layered muzzle flash: glare, ragged star, hot core
  const s0 = seed * 9301 % 233280, rnd = (i) => ((s0 + i * 49297) % 233280) / 233280;
  const gl = g.createRadialGradient(x, y, 0, x, y, r * 1.8); gl.addColorStop(0, 'rgba(255,240,180,0.9)'); gl.addColorStop(0.35, 'rgba(255,150,40,0.45)'); gl.addColorStop(1, 'rgba(255,60,0,0)');
  g.fillStyle = gl; g.beginPath(); g.arc(x, y, r * 1.8, 0, 7); g.fill();
  for (const [rr, col] of [[1, '#ff6a00'], [0.7, '#ffc21e'], [0.4, '#fffbe0']]) {
    g.fillStyle = col; g.beginPath();
    for (let i = 0; i < 16; i++) { const a = i / 16 * 6.283 + rnd(99) * 6, R = (i % 2 ? 0.35 : 0.75 + rnd(i) * 0.5) * r * rr; g.lineTo(x + Math.cos(a) * R, y + Math.sin(a) * R * 0.8); }
    g.fill();
  }
}
function drawMolFlame(g, x, y, k, lean, now, alpha) { // licking flame tongues on the wick, plus glow and rising embers
  g.save(); g.globalAlpha = alpha; g.translate(x, y); g.rotate(lean); g.scale(k, k);
  const gl = g.createRadialGradient(0, -8, 0, 0, -8, 30); gl.addColorStop(0, 'rgba(255,170,60,0.45)'); gl.addColorStop(1, 'rgba(255,90,0,0)');
  g.fillStyle = gl; g.beginPath(); g.arc(0, -8, 30, 0, 7); g.fill();
  const tongue = (ox, w, h, sway) => { g.beginPath(); g.moveTo(ox - w, 0); g.quadraticCurveTo(ox - w * 1.1, -h * 0.55, ox + sway, -h); g.quadraticCurveTo(ox + w * 1.1, -h * 0.55, ox + w, 0); g.closePath(); g.fill(); };
  for (const [col, sc] of [['#c8200a', 1], ['#ff6a10', 0.78], ['#ffb22a', 0.55], ['#fff2b0', 0.3]]) {
    g.fillStyle = col;
    for (let n = 0; n < 4; n++) { const f = now * (9 + n * 2.3) + n * 1.7, h = (20 + Math.sin(f) * 6 + Math.sin(f * 2.7) * 3 - n * 2.5) * sc, sw = Math.sin(f * 0.8 + n) * 5 * sc;
      tongue((n - 1.5) * 3 * sc, (5 - Math.abs(n - 1.5)) * sc + 1, h, sw); }
  }
  g.restore();
  if (alpha > 0.5 && Math.random() < 0.35) VM.sparks.push({ x: x + (Math.random() - 0.5) * 8, y: y - 14 * k, vx: (Math.random() - 0.5) * 30, vy: -40 - Math.random() * 40, life: 0.5, col: Math.random() < 0.5 ? '#ffb040' : '#ff5010', up: 1 });
}
function drawAnimatedGun(dt) {
  const i = player.w, k = AI_WEAPON_ORDER[i], A = AIW[i], C = VMCFG[k], w = CFG.weapons[i], now = performance.now() / 1000, t = now - VM.t0, g = gctx;
  g.clearRect(0, 0, SPR.W, SPR.H);
  let dx = 0, dy = 0, rot = 0, alpha = 1, scale = 1;
  const kick = Math.exp(-t * C.decay); dx += kick * C.kick * 0.25; dy += kick * C.kick; rot += kick * C.rot;
  const p = player.cd > 0 ? 1 - player.cd / (w.rate * (PU.rapid > 0 ? 0.45 : 1)) : 1; // progress through the cooldown
  if (k === 'sg' && p > 0.3 && p < 0.95) { const q = Math.sin(Math.PI * (p - 0.3) / 0.65); rot += 0.35 * q; dy += 46 * q; // break open, reload
    if (Math.abs(p - 0.55) < dt * 2) for (let n = 0; n < 2; n++) VM.brass.push({ x: A.mx + 20, y: A.my + 60, vx: 70 + n * 30, vy: -150, r: 0, vr: 10, life: 0.9, col: '#c02a1a', w: 6, h: 3 }); }
  if (k === 'rl' && p > 0.35 && p < 0.95) { const q = Math.sin(Math.PI * (p - 0.35) / 0.6); dy += 70 * q; rot -= 0.12 * q; }
  let lean = 0; // flame lean: trails behind the bottle while it moves
  if (k === 'mol') {
    const tt = t, sw = Math.sin(now * 2.2); dx += sw * 2; dy += Math.abs(Math.cos(now * 2.2)) * 2; lean = -sw * 0.15; // idle sway
    if (tt < 0.08) { const q = tt / 0.08; dx += 22 * q; dy += 18 * q; rot += 0.35 * q; lean = -0.6 * q; } // snap back
    else if (tt < 0.26) { const q = (tt - 0.08) / 0.18, e = q * q; dx += 22 - 150 * e; dy += 18 - 120 * e; rot += 0.35 - 1.3 * e; scale = 1 - 0.55 * e; alpha = 1 - Math.max(0, q - 0.6) / 0.4; lean = 1.1; } // hurl up and away
    else if (tt < 0.5) alpha = 0; // empty hand off screen
    else if (tt < 0.85) { const q = (tt - 0.5) / 0.35; dy += 150 * (1 - q) * (1 - q); rot += 0.2 * (1 - q); lean = -0.4 * (1 - q); } // a fresh bottle rises, wick lit
  }
  const sawing = k === 'saw' && firing && !player.dead;
  if (k === 'mini' && firing && !player.dead) { dx += (Math.random() - 0.5) * 3; dy += (Math.random() - 0.5) * 3; } // minigun judder
  if (k === 'saw') { const j = sawing ? 3 : 0.8; dx += (Math.random() - 0.5) * j * 2; dy += (Math.random() - 0.5) * j * 2; }
  const hot = firing && !player.dead && t < 0.15;
  if (k === 'mini') { VM.spin = Math.max(0, Math.min(1, (VM.spin || 0) + (firing && !player.dead ? 3 : -1.2) * dt)); VM.ang = (VM.ang || 0) + VM.spin * 40 * dt; }
  if (k === 'tesla') { dx += Math.sin(now * 60) * (hot ? 1.2 : 0.3); }
  if (k === 'flame') { rot += Math.sin(now * (hot ? 18 : 3)) * (hot ? 0.025 : 0.01); dy += Math.abs(Math.sin(now * 3)) * 2; }
  let img = A.img, flip = 1;
  if (k === 'micro') { const on = firing && !player.dead && player.ammo[player.w] > 0; VM.turn = on ? 1 : 0; // straight from held to firing pose, no turn
    if (on) sfx.mhum(); else if (VM.mOn) sfx.ding(); VM.mOn = on; // hums while cooking, dings when you let go
    if (on) { dy += Math.abs(Math.sin(now * 40)) * 1.5; dx += (Math.random() - 0.5) * 2; } // shakes in place else { dy += Math.abs(Math.sin(now * 2)) * 2; }
    const F = ANIM.micro; if (F.length === 8 && F[0].complete) img = F[(on ? 4 : 0) + (Math.floor(now * (on ? 14 : 8)) % 4)]; } // sprite-sheet frames: sparks spit while held, the overload when firing
  if (CLIPS[k] && ANIM[k] && ANIM[k].length > 1 && ANIM[k][0].complete) { // clip frames played forward then back (a seamless loop), faster while firing
    const on = firing && !player.dead, FF = on && ANIM[k + 'F'] && ANIM[k + 'F'].length > 1 && ANIM[k + 'F'][0].complete ? ANIM[k + 'F'] : ANIM[k]; // own firing clip when there is one
    const n = FF.length, f = Math.floor(now * (on ? 24 : 8)) % (2 * n - 2); img = FF[f < n ? f : 2 * n - 2 - f]; }
  if (k === 'chick') { const F = ANIM.chick, tt = t, thrown = VM.cThrow && tt < 0.9; // head bobs and a wing twitches; on a throw the fuse lights and it is hurled
    if (F.length === 6 && F[0].complete) {
      if (thrown && tt < 0.22) img = F[4 + (Math.floor(now * 14) % 2)]; else if (!thrown) { const c = Math.floor(now * 5) % 8; img = F[[0, 1, 0, 1, 0, 2, 0, 3][c]]; } else img = F[0];
      if (thrown) { if (tt < 0.22) { dy += 10 * tt / 0.22; dx += 12 * tt / 0.22; } else if (tt < 0.36) { const q = (tt - 0.22) / 0.14; dx += 12 - 140 * q; dy += 10 - 110 * q; rot -= 0.6 * q; alpha = 1 - q; } else if (tt < 0.6) alpha = 0; else { const q = (tt - 0.6) / 0.3; dy += 150 * (1 - q) * (1 - q); } } } }
  g.save(); g.globalAlpha = alpha; g.translate(SPR.W / 2 + dx, SPR.H + dy); g.rotate(rot); g.scale(scale * flip, scale); g.translate(-SPR.W / 2, -SPR.H); g.drawImage(img, 0, 0);
  if (k === 'mini' && VM.spin > 0.02 && !CLIPS.mini) { const R = CFG.vm.miniR, H = CFG.vm.miniH, x0 = A.mx - R, per = 7; // barrels spinning: light and dark bands sweep sideways across them
    g.save(); g.beginPath(); g.rect(x0, A.my, R * 2, H); g.clip(); g.globalCompositeOperation = 'source-atop';
    const off = (VM.ang * 9) % per; for (let x = x0 - per + off; x < x0 + R * 2; x += per) { g.fillStyle = `rgba(0,0,0,${0.35 * VM.spin})`; g.fillRect(x, A.my, per * 0.45, H); g.fillStyle = `rgba(255,240,210,${0.18 * VM.spin})`; g.fillRect(x + per * 0.5, A.my, 1.5, H); }
    g.restore(); }
  if (k === 'tesla' && !CLIPS.tesla) { const pulse = 0.25 + 0.2 * Math.sin(now * (hot ? 40 : 5)) + (hot ? 0.3 : 0), gl = g.createRadialGradient(A.mx, A.my + 55, 0, A.mx, A.my + 55, 40); gl.addColorStop(0, `rgba(120,210,255,${pulse})`); gl.addColorStop(1, 'rgba(40,120,255,0)'); g.globalCompositeOperation = 'lighter'; g.fillStyle = gl; g.fillRect(A.mx - 40, A.my + 15, 80, 80); } // coils glow
  const H = VM.heat[k] = Math.max(0, (VM.heat[k] || 0) - dt * CFG.fx.heatCool); if (H > 0.05) { const hg = g.createRadialGradient(A.mx, A.my + 28, 0, A.mx, A.my + 28, 50); hg.addColorStop(0, `rgba(255,120,30,${(0.6 * H).toFixed(2)})`); hg.addColorStop(0.5, `rgba(255,60,10,${(0.35 * H).toFixed(2)})`); hg.addColorStop(1, 'rgba(255,40,0,0)'); g.globalCompositeOperation = 'source-atop'; g.fillStyle = hg; g.fillRect(A.mx - 50, A.my - 22, 100, 100); } // a hot barrel glows orange (only on the gun's own pixels)
  g.restore();
  // the muzzle after the same transform, so flashes and sparks stay on the barrel
  const c = Math.cos(rot), s = Math.sin(rot), mx0 = A.mx - SPR.W / 2, my0 = A.my - SPR.H, mx = SPR.W / 2 + dx + (mx0 * c - my0 * s) * scale, my = SPR.H + dy + (mx0 * s + my0 * c) * scale;
  VM.mx = mx; VM.my = my; // read by vmMuzzle() so shots leave from the drawn barrel
  if (k === 'mol' && alpha > 0.05) { const wx = C.wick[0], wy = C.wick[1]; drawMolFlame(g, mx + (wx * c - wy * s) * scale, my + (wx * s + wy * c) * scale, scale, rot + lean, now, alpha); }
  if ((VM.heat[k] || 0) > 0.3 && t > 0.2 && Math.random() < dt * 14 * VM.heat[k]) VM.smoke.push({ x: mx + (Math.random() - 0.5) * 4, y: my, vx: Math.sin(now * 3) * 10, vy: -16 - Math.random() * 10, r: 2 + Math.random() * 3, life: 1.6, max: 1.6 }); // smoke curls off a hot barrel once you stop
  for (; VM.puff > 0; VM.puff--) VM.smoke.push({ x: mx + (Math.random() - 0.5) * 6, y: my, vx: (Math.random() - 0.5) * 20, vy: -25 - Math.random() * 25, r: 4 + Math.random() * 5, life: 0.9 + Math.random() * 0.6, max: 1.5 });
  if (C.flash && !ANIM[k + 'F'] && t < (k === 'smg' || k === 'mini' ? 0.045 : 0.08)) flashBurst(g, mx, my, C.flash * (1 - t * 6), VM.shot);
  const live = firing && !player.dead && t < 0.15;
  if (k === 'tesla' && !CLIPS.tesla) { g.save(); g.strokeStyle = live ? '#c8f4ff' : 'rgba(120,200,255,0.6)'; g.lineWidth = live ? 2 : 1; g.globalCompositeOperation = 'lighter'; // crackle on the electrode
    for (let n = 0; n < (live ? 5 : 2); n++) { g.beginPath(); g.moveTo(mx, my); let x = mx, y = my; for (let q = 0; q < 5; q++) { x += (Math.random() - 0.5) * 14; y += (Math.random() - 0.7) * 8; g.lineTo(x, y); } g.stroke(); }
    if (live) { const gl = g.createRadialGradient(mx, my, 0, mx, my, 28); gl.addColorStop(0, 'rgba(160,230,255,0.8)'); gl.addColorStop(1, 'rgba(40,120,255,0)'); g.fillStyle = gl; g.beginPath(); g.arc(mx, my, 28, 0, 7); g.fill(); } g.restore(); }
  if (k === 'flame') { if (live && !ANIM.flameF) flashBurst(g, mx, my - 4, 14 + Math.random() * 8, VM.shot + (now * 30 | 0)); else if (!CLIPS.flame) { g.fillStyle = '#4aa0ff'; g.beginPath(); g.arc(mx, my, 2 + Math.random(), 0, 7); g.fill(); } } // pilot light when idle (the clip frames have their own)
  if (sawing && !ANIM.sawF && Math.random() < 0.7) VM.sparks.push({ x: mx + (Math.random() - 0.5) * 10, y: my + 10, vx: (Math.random() - 0.5) * 160, vy: -60 - Math.random() * 120, life: 0.25, col: Math.random() < 0.5 ? '#ffd080' : '#b01010' });
  for (const L of [VM.smoke, VM.brass, VM.sparks]) for (let n = L.length - 1; n >= 0; n--) { const o = L[n]; o.life -= dt; if (o.life <= 0) L.splice(n, 1); }
  for (const o of VM.smoke) { o.x += o.vx * dt; o.y += o.vy * dt; o.r += dt * 10; g.fillStyle = `rgba(150,140,140,${0.35 * o.life / o.max * Math.max(0, Math.min(1, (o.y - o.r) / 20))})`; g.beginPath(); g.arc(o.x, o.y, o.r, 0, 7); g.fill(); } // smoke fades before the canvas top
  for (const o of VM.brass) { o.vy += 500 * dt; o.x += o.vx * dt; o.y += o.vy * dt; o.r += o.vr * dt; g.save(); g.translate(o.x, o.y); g.rotate(o.r); g.fillStyle = o.col; g.fillRect(-o.w / 2, -o.h / 2, o.w, o.h); g.fillStyle = '#ffe8a0'; g.fillRect(-o.w / 2, -o.h / 2, 1, o.h); g.restore(); }
  for (const o of VM.sparks) { o.vy += (o.up ? -60 : 400) * dt; o.x += o.vx * dt; o.y += o.vy * dt; g.fillStyle = o.col; g.fillRect(o.x | 0, o.y | 0, 2, 2); }
}
// world point just in front of the drawn muzzle (sprite weapons), so tracers, arcs and fire start at the barrel on screen
const _mz = new T.Vector3();
function vmMuzzle(fallback) {
  if (!AIW[player.w] || VM.mx == null) return fallback; const r = gunc.getBoundingClientRect();
  _mz.set(((r.left + VM.mx / SPR.W * r.width) / innerWidth) * 2 - 1, 1 - ((r.top + VM.my / SPR.H * r.height) / innerHeight) * 2, 0.5).unproject(camera).sub(camera.position).normalize();
  return camera.position.clone().addScaledVector(_mz, 0.8);
}
function drawGun() {
  if (AIW[player.w]) { drawAnimatedGun(Math.min(0.05, clock.getDelta ? lastDt : 0.016)); gunKey = '';
    const muz = innerHeight - 104 - (SPR.H - (AIW[player.w].ay ?? AIW[player.w].my)) * gunK, drop = Math.max(0, innerHeight / 2 + 40 - muz); // keep the muzzle under the crosshair
    const cx = CLIPS[AI_WEAPON_ORDER[player.w]] ? (SPR.W / 2 - AIW[player.w].mx) * gunK : 0; // clip weapons: barrel lined up under the crosshair
    gunc.style.transform = `translate(calc(-50% + ${((gun.position.x - 0.32) * 400 + cx).toFixed(1)}px), ${((-0.3 - gun.position.y) * 500 + drop + gunDip()).toFixed(1)}px)`; gunc.style.visibility = player.dead ? 'hidden' : 'visible'; return; }
  const w = CFG.weapons[player.w], S = SPRITES[player.w], t = performance.now(), sawing = w.melee && firing && !player.dead;
  if (w.voodoo && VOOART.n >= 2) { gunKey = ''; gctx.clearRect(0, 0, SPR.W, SPR.H); drawVoodoo(gctx, t / 1000); gunc.style.transform = `translate(calc(-50% + ${((gun.position.x - 0.32) * 400).toFixed(1)}px), ${((gun.position.z + 0.55) * 300 + (-0.3 - gun.position.y) * 500 + gunDip()).toFixed(1)}px)`; gunc.style.visibility = player.dead ? 'hidden' : 'visible'; return; }
  let fr;
  if (w.melee) fr = sawing ? (t % 90 < 45 ? 'fire' : 'fire2') : (t % 220 < 110 ? 'idle' : 'idle2');
  else if (w.throw) fr = player.cd > 0 ? 'fire' : (t % 160 < 80 ? 'idle' : 'idle2');
  else if (w.voodoo) fr = performance.now() / 1000 - VOO.waveT < 0.6 ? 'wave' : performance.now() / 1000 - VOO.stabT < 0.22 ? 'fire' : (t % 900 < 450 ? 'idle' : 'idle2');
  else fr = flashT > 0 ? 'fire' : S.reload && player.cd > 0.12 && player.cd < w.rate - 0.08 ? 'reload' : 'idle';
  const key = player.w + fr;
  if (key !== gunKey) { gunKey = key; gctx.clearRect(0, 0, SPR.W, SPR.H); gctx.drawImage(S[fr], 0, 0); }
  // reuse the old viewmodel's spring values (kick / raise / bob) as sprite offsets; the saw judders while cutting
  const j = sawing ? (Math.random() - 0.5) * 6 : 0;
  gunc.style.transform = `translate(calc(-50% + ${((gun.position.x - 0.32) * 400 + j).toFixed(1)}px), ${((gun.position.z + 0.55) * 300 + (-0.3 - gun.position.y) * 500 + j + gunDip()).toFixed(1)}px)`;
  gunc.style.visibility = player.dead ? 'hidden' : 'visible';
}

// ---------- molotov fire ----------
const molos = [], fires = [];
const bottleGeo = new T.BoxGeometry(0.1, 0.24, 0.1), bottleMat = new T.MeshLambertMaterial({ color: 0x8a5a18, emissive: 0x301000 }), wickMat = new T.MeshBasicMaterial({ color: 0xffa020 });
const fireLight = new T.PointLight(0xff7020, 0, 14, 1); scene.add(fireLight);
function flame(x, y, z, k) {
  const r = Math.random();
  emit(FLAMES, x, y, z, (Math.random() - 0.5) * 0.6, 1 + Math.random() * 2, (Math.random() - 0.5) * 0.6, (0.1 + Math.random() * 0.22) * k,
    _c.setRGB(1, 0.25 + r * 0.6, r * 0.15), -(0.3 + Math.random() * 0.4));
}
function throwMolotov(w) {
  let m; if (PROPT.prj.molotov) m = propSprite(PROPT.prj.molotov, 0.5); else { m = new T.Mesh(bottleGeo, bottleMat); const wk = new T.Mesh(rocketGeo, wickMat); wk.position.y = 0.16; m.add(wk); }
  m.position.copy(_s).addScaledVector(_v2, 0.5); m.position.y -= 0.1; scene.add(m);
  molos.push({ m, v: _v2.clone().multiplyScalar(w.speed).add(V(0, 3, 0)), w });
}
// ---------- the exploding chicken: lit, hurled, flaps forward in an arc to the floor and blows up ----------
const chicks = [], chickTex = (window.AI_ANIM && AI_ANIM.chickFly || []).map((u) => { const t = new T.TextureLoader().load(u); t.colorSpace = T.SRGBColorSpace; t.magFilter = T.NearestFilter; return t; });
function throwChicken(w, yaw = 0, up = 0, spd = 1) { // yaw: turn off the aim; up: extra lift; spd: speed scale (a flock scatters)
  sfx.fuse();
  setTimeout(() => { // the fuse catches, then the throw
    camera.getWorldPosition(_s); camera.getWorldDirection(_v2); _v2.applyAxisAngle(V(0, 1, 0), yaw);
    const m = new T.Sprite(new T.SpriteMaterial({ map: chickTex[0] || null, color: chickTex[0] ? 0xffffff : 0xfff0c0, alphaTest: 0.3 })); m.scale.set(0.9, 0.9, 1);
    m.position.copy(_s).addScaledVector(_v2, 0.6); m.position.y -= 0.15; scene.add(m);
    chicks.push({ m, v: _v2.clone().setY(0).normalize().multiplyScalar(w.speed * spd).add(V(0, 4.5 + _v2.y * 6 + up, 0)), w, t: 0 }); sfx.cluck(); sfx.flap();
  }, 200);
}
function updateChicks(dt) {
  const wl = colliders();
  for (const c of chicks.slice()) { c.t += dt; const p = c.m.position;
    c.v.y -= 11 * dt; // flapping slows its fall: a long, low arc
    p.addScaledVector(c.v, dt); p.y += Math.sin(c.t * 22) * 0.02; // bobbing with each wing beat
    if (chickTex.length > 1) c.m.material.map = chickTex[Math.floor(c.t * 12) % 2]; // wings up, wings down
    c.m.material.rotation = Math.sin(c.t * 9) * 0.25;
    if (Math.random() < 0.6) emit(FLAMES, p.x, p.y + 0.4, p.z, (Math.random() - 0.5), 1 + Math.random(), (Math.random() - 0.5), 0.07, _c.setHSL(0.1, 1, 0.6), 0.25); // fuse sparks
    if (Math.random() < 0.15) emit(GIBS, p.x, p.y, p.z, (Math.random() - 0.5) * 2, 1, (Math.random() - 0.5) * 2, 0.06, _c.setRGB(0.95, 0.93, 0.88), 0); // feathers
    const hitE = enemies.some((e) => !e.dead && Math.hypot(e.root.position.x - p.x, e.root.position.z - p.z) < 0.55 * e.scale && p.y < 1.9 * e.scale);
    if (p.y < floorAt(p.x, p.z) + 0.25 || hitE || c.t > 4 || wl.some((b) => p.x > b.x0 && p.x < b.x1 && p.z > b.z0 && p.z < b.z1)) {
      scene.remove(c.m); chicks.splice(chicks.indexOf(c), 1); explode(p.clone().setY(Math.max(p.y, floorAt(p.x, p.z) + 0.3)), c.w.blast); sfx.cluck(0.6);
      for (let k = 0; k < 25; k++) emit(GIBS, p.x, p.y + 0.3, p.z, (Math.random() - 0.5) * 9, 2 + Math.random() * 6, (Math.random() - 0.5) * 9, 0.05 + Math.random() * 0.05, _c.setRGB(0.95, 0.93, 0.88), 0); // a burst of feathers
    } }
}
function smash(b) {
  const p = b.m.position; if (!b.napalm) sfx.glass(); else { sfx.hzflame(); shake = Math.max(shake, 0.25); } sparks(p, 16, 0xc0ffb0);
  const C = CFG.firevol, R = b.w.fireR, h = Math.hypot(b.v.x, b.v.z), dx = h > C.splashV ? b.v.x / h : 0, dz = h > C.splashV ? b.v.z / h : 0; // the fuel splashes on along the throw
  fires.push({ x: p.x, z: p.z, x0: p.x, z0: p.z, dx, dz, r: R, t: b.w.fireT, tick: 0, fx: FXC.on ? molFire(p.x, p.z, R, dx, dz) : null }); // fireLight below lights the room
  if (dx || dz) { const x = p.x + dx * R * C.splashAhead, z = p.z + dz * R * C.splashAhead; if (!colliders().some((w) => x > w.x0 && x < w.x1 && z > w.z0 && z < w.z1)) fires.push({ x, z, x0: x, z0: z, dx, dz, r: R * C.splashR, t: b.w.fireT * 0.7, tick: 0, age: -C.splashLag, fx: FXC.on ? molFire(x, z, R * C.splashR, dx, dz) : null }); } // a smaller splash thrown on ahead
  scene.remove(b.m); molos.splice(molos.indexOf(b), 1);
}
// the flamethrower's jet lands: burning fuel where it meets the floor (or a wall's foot, or under the jet's end if that is low),
// a small molotov-style pool that burns enemies standing in it. Aiming at one spot keeps that pool alight instead of adding more.
function jetPool(from, dir) { const C = CFG.firevol, L = C.jetL * JET.len, wl = colliders(); let x = from.x, z = from.z, y = from.y; if (L < 2) return; // still shooting out
  for (let d = 2; d <= L; d += 0.4) { x = from.x + dir.x * d; z = from.z + dir.z * d; y = from.y + dir.y * d - C.jetDrop * C.jetW * (d / C.jetL) ** 2;
    if (wl.some((w) => x > w.x0 && x < w.x1 && z > w.z0 && z < w.z1)) { x -= dir.x * 0.5; z -= dir.z * 0.5; y = 0; break; }
    if (y <= floorAt(x, z) + 0.1) break; }
  if (y - floorAt(x, z) > C.jetPoolUp || Math.hypot(x - player.pos.x, z - player.pos.z) < C.jetPoolR + 0.5) return; // ends high in the air, or would land at your feet
  const near = fires.find((f) => f.jet && !f.out && Math.hypot(f.x - x, f.z - z) < C.jetPoolR); if (near) { near.t = Math.max(near.t, C.jetPoolT); return; }
  const js = fires.filter((f) => f.jet && !f.out); if (js.length >= (FV.low ? C.jetPoolsLow : C.jetPools)) { const o = js.reduce((a, f) => (f.t < a.t ? f : a)); o.out = true; o.t = Math.min(o.t, 1); } // at the cap the oldest pool burns down, so the fire keeps following the jet
  fires.push({ x, z, r: C.jetPoolR, t: C.jetPoolT, tick: 0, jet: true, fx: FXC.on ? molFire(x, z, C.jetPoolR) : null }); }
// a molotov's burning pool: a splash of fuel on the floor, a low ragged sheet of flame over most of it, smaller flames where it splashed further, black smoke
const poolTex = (() => { const L = []; return () => { if (L.length < 4) { const c = document.createElement('canvas'); c.width = c.height = 256; const g = c.getContext('2d'), blob = (x, y, r, a) => { const gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, `rgba(30,16,6,${a})`); gr.addColorStop(0.7, `rgba(22,12,5,${a * 0.9})`); gr.addColorStop(1, 'rgba(20,10,4,0)'); g.fillStyle = gr; g.beginPath(); g.arc(x, y, r, 0, 6.283); g.fill(); };
    for (let k = 0; k < 14; k++) { const a = Math.random() * 6.283, d = Math.random() * 60; blob(128 + Math.cos(a) * d, 128 + Math.sin(a) * d * 0.7, 30 + Math.random() * 40, 0.85); } // the main spill
    for (let k = 0; k < 18; k++) { const a = Math.random() * 6.283, d = 70 + Math.random() * 50; blob(128 + Math.cos(a) * d, 128 + Math.sin(a) * d, 4 + Math.random() * 10, 0.9); } // splashes thrown further out
    const gl = g.createRadialGradient(128, 128, 0, 128, 128, 100); gl.addColorStop(0, 'rgba(255,120,30,0.35)'); gl.addColorStop(1, 'rgba(255,90,20,0)'); g.globalCompositeOperation = 'source-atop'; g.fillStyle = gl; g.fillRect(0, 0, 256, 256); // the flames shine on the wet fuel
    const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; L.push(t); } return L[Math.random() * L.length | 0]; }; })();
function molFire(x, z, R, dx = 0, dz = 0) { const C = CFG.firevol, y = floorAt(x, z);
  const pool = new T.Mesh(new T.PlaneGeometry(R * 2.4, R * 2.4), new T.MeshBasicMaterial({ map: poolTex(), transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 })); pool.rotation.set(-Math.PI / 2, 0, dx || dz ? Math.atan2(-dx, -dz) : Math.random() * 6.283); /* its long side along the throw */ pool.position.set(x, y + 0.02, z); scene.add(pool);
  const fire = fireVol(x, y, z, R * 2 * C.cover, C.poolH); fire.rotation.y = Math.atan2(dx, dz); return { pool, fire, e: dx || dz ? C.splashStretch : 0 }; } // the fuel, and the volumetric fire over it (src/firevol.js)
function molFireK(f, k, g) { const s = Math.max(0.05, k); f.fire.scale.set(s * g * (1 - 0.4 * f.e), s * (0.4 + 0.6 * g), s * g * (1 + f.e)); f.pool.scale.set(g * (1 - 0.4 * f.e), g * (1 + f.e), 1); f.pool.material.opacity = Math.min(1, k * 2); } // g spreads it out from the splash, k burns it down
function molFireEnd(f) { fireVolEnd(f.fire); scene.remove(f.pool); f.pool.geometry.dispose(); f.pool.material.dispose(); }
// Set an enemy's voxels alight: first pass chars a voxel black, second burns it away as ash.
function char(e, n) {
  const sp = e.list[Math.random() * e.list.length | 0]; if (sp) scorch(sp);
  for (let k = 0; k < n; k++) {
    const p = e.list[Math.random() * e.list.length | 0]; if (!p) return;
    const i = Math.random() * p.total | 0; if (!p.alive[i]) continue;
    if (p.charred[i]) {
      p.alive[i] = 0; p.count--; p.im.setMatrixAt(i, ZERO); p.im.instanceMatrix.needsUpdate = true;
      _cv.fromArray(p.loc, i * 3).applyMatrix4(p.im.matrixWorld);
      emit(GIBS, _cv.x, _cv.y, _cv.z, (Math.random() - 0.5) * 2, 2, (Math.random() - 0.5) * 2, VOX * e.scale, _c.setRGB(0.06, 0.05, 0.05), 0);
    } else { p.charred[i] = 1; p.im.getColorAt(i, _c); p.im.setColorAt(i, _c.multiplyScalar(0.25)); p.im.instanceColor.needsUpdate = true; }
  }
}
function updateFires(dt) {
  updateChicks(dt); const F = CFG.fire, wl = colliders();
  for (const b of molos.slice()) {
    b.v.y -= 18 * dt; b.m.position.addScaledVector(b.v, dt); b.m.rotation.x += dt * 12; if (b.m.material && b.m.isSprite) b.m.material.rotation += dt * 12; const p = b.m.position;
    const hitE = enemies.some((e) => Math.hypot(e.root.position.x - p.x, e.root.position.z - p.z) < 0.45 * e.scale && p.y < 1.9 * e.scale);
    if (p.y < floorAt(p.x, p.z) + 0.08 || hitE || wl.some((w) => p.x > w.x0 && p.x < w.x1 && p.z > w.z0 && p.z < w.z1)) { if (!hitE) p.addScaledVector(b.v, -dt); smash(b); }
  }
  let lit = null;
  for (const f of fires.slice()) {
    f.t -= dt; if (f.t <= 0) { if (f.fx) molFireEnd(f.fx); fires.splice(fires.indexOf(f), 1); continue; }
    lit = f; const k = Math.min(1, f.t), g = 0.15 + 0.85 * (1 - (1 - Math.max(0, Math.min(1, (f.age = (f.age || 0) + dt) / CFG.firevol.spreadT))) ** 3); if (f.fx) molFireK(f.fx, k, g); // eases out from the splash to full size
    if (f.dx || f.dz) { f.x = f.x0 + f.dx * f.r * 0.3 * g; f.z = f.z0 + f.dz * f.r * 0.3 * g; if (f.fx) { f.fx.fire.position.x = f.fx.pool.position.x = f.x; f.fx.fire.position.z = f.fx.pool.position.z = f.z; } } // and runs on a little the way it was thrown
    if (!f.fx) for (let i = 0; i < 6; i++) { const a = Math.random() * 6.283, r = Math.sqrt(Math.random()) * f.r; flame(f.x + Math.cos(a) * r, 0.05, f.z + Math.sin(a) * r, k); }
    if ((f.tick -= dt) > 0) continue; f.tick = 0.2;
    for (const e of enemies) if (Math.hypot(e.root.position.x - f.x, e.root.position.z - f.z) < f.r * g + 0.3 * e.scale) e.onFire = F.afterburn;
    if (!player.dead && Math.hypot(player.pos.x - f.x, player.pos.z - f.z) < f.r * g) hurt(F.playerDps * 0.2);
  }
  fireLight.intensity = lit ? 2.2 * (0.75 + Math.random() * 0.5) : 0; if (lit) fireLight.position.set(lit.x, 1.2, lit.z);
  const dead = [];
  for (const e of enemies) {
    if (!(e.onFire > 0) || e.dead) { if (!e.dead) bodyFire(e, false); continue; } // a dying body: its death decides
    bodyFire(e, true);
    e.onFire -= dt; e.burnT = (e.burnT || 0) + dt; const r = e.root.position;
    if ((e.charT = (e.charT || 0) - dt) <= 0) { e.charT = 0.1; char(e, 12 * e.scale); }
    if (!e.champ && e.burnT > F.burnKill * (e.type === 'boss' ? 4 : 1)) dead.push(e); // a champion only burns down through its health
  }
  for (const e of dead) killEnemy(e, V(0, 1, 0), 3, 'burn'); // burns to ash (see startDeath)
}
