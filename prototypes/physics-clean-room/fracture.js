// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does breaking a smooth solid by cutting new vertices in at the point of impact, more and further with more force, look and behave like real fracture, without the blocky look of voxels?
// Date: 2026-12-12
//
// Convex polyhedra and the cut that breaks them. A solid is a set of convex pieces joined by
// bonds (shared faces). A hit cuts the pieces near it with Voronoi cells around seeds scattered
// at the point of impact, the way Muller et al. 2013 place a fracture pattern at the impact.
// Every new face is a fracture face; its corners are the new vertices.
//
// A poly is { f: [face] }, a face { v: [[x,y,z], ...] wound counter-clockwise seen from outside,
// n: [nx,ny,nz] outward unit normal, d: n.p for points p on it, k: 0 outer | 1 fracture, t: tag }.
(function () {
  'use strict';
  const EPS = 1e-7;
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const len = a => Math.hypot(a[0], a[1], a[2]);

  /** An axis-aligned box as a poly, centred at c with half sizes h. */
  function box(hx, hy, hz, cx = 0, cy = 0, cz = 0) {
    const P = (sx, sy, sz) => [cx + sx * hx, cy + sy * hy, cz + sz * hz];
    const face = (n, vs) => ({ v: vs, n, d: dot(n, vs[0]), k: 0, t: '' });
    return { f: [
      face([1, 0, 0], [P(1, -1, -1), P(1, 1, -1), P(1, 1, 1), P(1, -1, 1)]),
      face([-1, 0, 0], [P(-1, -1, -1), P(-1, -1, 1), P(-1, 1, 1), P(-1, 1, -1)]),
      face([0, 1, 0], [P(-1, 1, -1), P(-1, 1, 1), P(1, 1, 1), P(1, 1, -1)]),
      face([0, -1, 0], [P(-1, -1, -1), P(1, -1, -1), P(1, -1, 1), P(-1, -1, 1)]),
      face([0, 0, 1], [P(-1, -1, 1), P(1, -1, 1), P(1, 1, 1), P(-1, 1, 1)]),
      face([0, 0, -1], [P(-1, -1, -1), P(-1, 1, -1), P(1, 1, -1), P(1, -1, -1)]),
    ] };
  }

  /** Keeps the part of poly where n.x <= d; the cut face gets kind k and tag t. null when nothing is left. */
  function clip(poly, n, d, k, t) {
    let cuts = false, anyIn = false;
    for (const f of poly.f) for (const p of f.v) { const s = dot(n, p) - d; if (s > EPS) cuts = true; else anyIn = true; }
    if (!cuts) return poly;
    if (!anyIn) return null;
    const out = [], cap = [];
    for (const f of poly.f) {
      const vs = f.v, m = vs.length, res = [];
      for (let i = 0; i < m; i++) {
        const a = vs[i], b = vs[(i + 1) % m], sa = dot(n, a) - d, sb = dot(n, b) - d;
        if (sa <= EPS) { res.push(a); if (Math.abs(sa) <= EPS) cap.push(a); }
        if ((sa < -EPS && sb > EPS) || (sa > EPS && sb < -EPS)) {
          const u = sa / (sa - sb), q = [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u];
          res.push(q); cap.push(q);
        }
      }
      const r = dedupe(res);
      if (r.length >= 3) out.push({ v: r, n: f.n, d: f.d, k: f.k, t: f.t });
    }
    const c = dedupe(cap);
    if (c.length >= 3) {
      // order the cap's corners counter-clockwise around n
      let cx = 0, cy = 0, cz = 0; for (const p of c) { cx += p[0]; cy += p[1]; cz += p[2]; }
      cx /= c.length; cy /= c.length; cz /= c.length;
      const u0 = Math.abs(n[0]) < 0.9 ? [1, 0, 0] : [0, 1, 0];
      let u = cross(n, u0); const ul = len(u); u = [u[0] / ul, u[1] / ul, u[2] / ul];
      const w = cross(n, u);
      c.sort((a, b) => Math.atan2(dot(sub(a, [cx, cy, cz]), w), dot(sub(a, [cx, cy, cz]), u)) - Math.atan2(dot(sub(b, [cx, cy, cz]), w), dot(sub(b, [cx, cy, cz]), u)));
      // u, w, n are right-handed, so increasing angle runs counter-clockwise seen from +n
      out.push({ v: c, n: n.slice(), d, k, t });
    }
    return out.length >= 4 ? { f: out } : null;
  }
  function dedupe(ps) {
    const r = [];
    for (const p of ps) {
      let dup = false;
      for (const q of r) if (Math.abs(p[0] - q[0]) < 1e-6 && Math.abs(p[1] - q[1]) < 1e-6 && Math.abs(p[2] - q[2]) < 1e-6) { dup = true; break; }
      if (!dup) r.push(p);
    }
    return r;
  }

  /** Volume and centroid, from tetrahedra to a point inside. */
  function props(poly) {
    let rx = 0, ry = 0, rz = 0, nv = 0;
    for (const f of poly.f) for (const p of f.v) { rx += p[0]; ry += p[1]; rz += p[2]; nv++; }
    const r = [rx / nv, ry / nv, rz / nv];
    let vol = 0, cx = 0, cy = 0, cz = 0;
    for (const f of poly.f) {
      const a = f.v[0];
      for (let i = 1; i + 1 < f.v.length; i++) {
        const b = f.v[i], c = f.v[i + 1];
        const v = dot(sub(a, r), cross(sub(b, r), sub(c, r))) / 6;
        vol += v; cx += v * (r[0] + a[0] + b[0] + c[0]) / 4; cy += v * (r[1] + a[1] + b[1] + c[1]) / 4; cz += v * (r[2] + a[2] + b[2] + c[2]) / 4;
      }
    }
    return vol > 1e-12 ? { vol, c: [cx / vol, cy / vol, cz / vol] } : { vol: 0, c: r };
  }

  /** Each corner once, as a flat array for a convex hull collider. */
  function points(poly) {
    const ps = []; for (const f of poly.f) for (const p of f.v) ps.push(p);
    const u = dedupe(ps), a = new Float32Array(u.length * 3);
    u.forEach((p, i) => { a[i * 3] = p[0]; a[i * 3 + 1] = p[1]; a[i * 3 + 2] = p[2]; });
    return a;
  }
  function bounds(poly) {
    const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
    for (const f of poly.f) for (const p of f.v) for (let a = 0; a < 3; a++) { if (p[a] < lo[a]) lo[a] = p[a]; if (p[a] > hi[a]) hi[a] = p[a]; }
    return { lo, hi };
  }

  /**
   * Cuts poly into the Voronoi cells of seeds. With a grain (unit g, stretch s > 1) the cells are
   * measured in a space squeezed along the grain, so they come out long along it: wood splits.
   * Returns [{ poly, i }], i the seed's index; cap tags are 'i,j' for the pair that made them.
   */
  function cells(poly, seeds, g, s, pre = '') {
    const S = p => { if (!g) return p; const a = dot(p, g) * (1 / s - 1); return [p[0] + a * g[0], p[1] + a * g[1], p[2] + a * g[2]]; };
    const ss = seeds.map(S), out = [];
    for (let i = 0; i < seeds.length; i++) {
      let c = poly;
      const order = ss.map((q, j) => [j, (q[0] - ss[i][0]) ** 2 + (q[1] - ss[i][1]) ** 2 + (q[2] - ss[i][2]) ** 2]).filter(e => e[0] !== i).sort((a, b) => a[1] - b[1]);
      for (const [j] of order) {
        // the bisector in squeezed space, n'.x' = d', is (S n').x = d' in real space (S is symmetric)
        const np = sub(ss[j], ss[i]), mid = [(ss[i][0] + ss[j][0]) / 2, (ss[i][1] + ss[j][1]) / 2, (ss[i][2] + ss[j][2]) / 2];
        let n = S(np); const l = len(n); if (l < 1e-9) continue;
        n = [n[0] / l, n[1] / l, n[2] / l];
        const d = dot(np, mid) / l;
        c = clip(c, n, d, 1, pre + (i < j ? i + ',' + j : j + ',' + i));
        if (!c) break;
      }
      if (c) out.push({ poly: c, i });
    }
    return out;
  }

  /** The overlap of two convex faces on one plane (normal n): its area and corners. */
  function overlap(a, b, n) {
    const u0 = Math.abs(n[0]) < 0.9 ? [1, 0, 0] : [0, 1, 0];
    let u = cross(n, u0); const ul = len(u); u = [u[0] / ul, u[1] / ul, u[2] / ul];
    const w = cross(n, u), d = dot(n, a[0]);
    const to2 = p => [dot(p, u), dot(p, w)];
    let P = a.map(to2);
    const Q = b.map(to2);
    const area2 = ps => { let s = 0; for (let i = 0; i < ps.length; i++) { const p = ps[i], q = ps[(i + 1) % ps.length]; s += p[0] * q[1] - q[0] * p[1]; } return s / 2; };
    const orient = area2(Q) >= 0 ? 1 : -1;
    for (let i = 0; i < Q.length && P.length; i++) {
      const e0 = Q[i], e1 = Q[(i + 1) % Q.length], res = [];
      const side = p => orient * ((e1[0] - e0[0]) * (p[1] - e0[1]) - (e1[1] - e0[1]) * (p[0] - e0[0]));
      for (let k = 0; k < P.length; k++) {
        const p = P[k], q = P[(k + 1) % P.length], sp = side(p), sq = side(q);
        if (sp >= -1e-9) res.push(p);
        if ((sp >= -1e-9) !== (sq >= -1e-9)) { const t = Math.min(1, Math.max(0, sp / (sp - sq))); res.push([p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t]); }
      }
      P = res;
    }
    if (P.length < 3) return { area: 0, v: [] };
    const area = Math.abs(area2(P));
    return { area, v: P.map(q => [u[0] * q[0] + w[0] * q[1] + n[0] * d, u[1] * q[0] + w[1] * q[1] + n[1] * d, u[2] * q[0] + w[2] * q[1] + n[2] * d]) };
  }
  function faceArea(v, n) {
    let x = 0, y = 0, z = 0;
    for (let i = 0; i < v.length; i++) { const c = cross(v[i], v[(i + 1) % v.length]); x += c[0]; y += c[1]; z += c[2]; }
    return Math.abs(x * n[0] + y * n[1] + z * n[2]) / 2;
  }
  function centroid(v) { let x = 0, y = 0, z = 0; for (const p of v) { x += p[0]; y += p[1]; z += p[2]; } return [x / v.length, y / v.length, z / v.length]; }

  window.Frac = { box, clip, props, points, bounds, cells, overlap, faceArea, centroid, dot, sub, cross, len };
})();
