// PROTOTYPE - NOT FOR PRODUCTION
// Question: Do four materials that each break and flow by their own rules make you want to keep wrecking?
// Date: 2026-12-12
//
// sim.js: Rubble Yard's physics, with no rendering. One unified step drives four models:
//  1. Dirt: a granular heightfield that slumps past its angle of repose (static 34 deg, dynamic
//     31 deg dry; steeper when wet), plus loose dirt particles that settle back into it
//     (the particle <-> heightfield exchange of "sand surface flow" papers).
//  2. Water: Position Based Fluids (Macklin & Muller 2013): an SPH density constraint solved
//     with PBD, XSPH viscosity, unified with the dirt particles (NVIDIA FleX style), carrying
//     sediment, wetting the ground and floating or sinking bodies by displaced volume.
//  3. Rock and wood: bonded 25 cm voxels. Rock breaks along random Voronoi cells (chunky);
//     wood is anisotropic: weak across the grain, strong along it, so it splits into splinters.
//     Support flows from the ground through bonds (Valheim / 7 Days to Die style), and a centre
//     of mass outside its footing topples the part above (the load path Teardown famously skips).
//  4. Debris: every loose cluster is a rigid body made of spheres (GPU Gems 3 ch. 29), solved
//     with sequential impulses, friction, sleeping, buoyancy, and impact fracture.
'use strict';
(function () {
  const S = 0.25, NX = 160, NY = 48, NZ = 160, X0 = -20, Z0 = -20, YTOP = NY * S;
  const ROCK = 1, WOOD = 2, LEAF = 3, IRON = 4;
  const DX = [1, -1, 0, 0, 0, 0], DY = [0, 0, 1, -1, 0, 0], DZ = [0, 0, 0, 0, 1, -1];
  const OPP = [1, 0, 3, 2, 5, 4], AX = [0, 0, 1, 1, 2, 2];
  const VOXV = S * S * S;
  const PR = 0.12, PD = 0.25, PH = 0.5, PVOL = PD * PD * PD, PH2 = PH * PH;
  const GX = 80, GY = 26, GZ = 80, GN = GX * GY * GZ;
  const BC = 0.5, BX = 80, BY = 26, BZ = 80, BN = BX * BY * BZ;
  const MAXV = 26000, MAXP = 12000, MAXN = 48, MAXS = 40000, MAXCT = 40000, MAXCH = 5000;
  const K6 = 315 / (64 * Math.PI * Math.pow(PH, 9)), KS = 45 / (Math.PI * Math.pow(PH, 6));
  const GROUND = 2.0;
  const POND = { x: 4, z: 3.5, rx: 3.8, rz: 2.8, level: 2.24 };
  const CABIN = { x: -9, z: 2 }, TOWER = { x: 9, z: -4 }, HILL = { x: -3, z: -10, r: 7.5, h: 3.0 };
  const TREES = [{ x: -15.5, z: -13 }, { x: 15.5, z: 11 }, { x: -16, z: 13 }];
  const SRC = { CABIN: 1, TOWER: 2, TREE: 3, LOG: 10, BOULDER: 11 };

  function createSim(T, rng) {
    const sim = { events: [], stepN: 0, S, NX, NY, NZ, X0, Z0, ROCK, WOOD, LEAF, IRON, PR, POND, CABIN, TOWER, HILL, SRC, GROUND };
    const ev = e => { if (sim.events.length < 400) sim.events.push(e); };
    const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);

    // =============================================================================== terrain
    const H = new Float32Array(NX * NZ), BED = new Float32Array(NX * NZ), WET = new Float32Array(NX * NZ);
    const DIST = new Uint8Array(NX * NZ), PIN = new Uint8Array(NX * NZ);
    const tDirty = { on: false, i0: 0, i1: 0, j0: 0, j1: 0 };
    const wakeR = { on: false, x0: 0, x1: 0, z0: 0, z1: 0 };
    function markT(i, j) {
      if (!tDirty.on) { tDirty.on = true; tDirty.i0 = tDirty.i1 = i; tDirty.j0 = tDirty.j1 = j; }
      else {
        if (i < tDirty.i0) tDirty.i0 = i; if (i > tDirty.i1) tDirty.i1 = i;
        if (j < tDirty.j0) tDirty.j0 = j; if (j > tDirty.j1) tDirty.j1 = j;
      }
      const x = X0 + i * S, z = Z0 + j * S;
      if (!wakeR.on) { wakeR.on = true; wakeR.x0 = wakeR.x1 = x; wakeR.z0 = wakeR.z1 = z; }
      else {
        if (x < wakeR.x0) wakeR.x0 = x; if (x > wakeR.x1) wakeR.x1 = x;
        if (z < wakeR.z0) wakeR.z0 = z; if (z > wakeR.z1) wakeR.z1 = z;
      }
    }
    const ci = x => Math.floor((x - X0) / S), cj = z => Math.floor((z - Z0) / S);
    /** Terrain height at world x,z (bilinear between cell centres). */
    function hAt(x, z) {
      let fx = (x - X0) / S - 0.5, fz = (z - Z0) / S - 0.5;
      if (fx < 0) fx = 0; else if (fx > NX - 1.001) fx = NX - 1.001;
      if (fz < 0) fz = 0; else if (fz > NZ - 1.001) fz = NZ - 1.001;
      const i = fx | 0, j = fz | 0, tx = fx - i, tz = fz - j, a = i + j * NX;
      return (H[a] * (1 - tx) + H[a + 1] * tx) * (1 - tz) + (H[a + NX] * (1 - tx) + H[a + NX + 1] * tx) * tz;
    }
    const nrm = { x: 0, y: 1, z: 0 };
    function normalAt(x, z) {
      const gx = (hAt(x + S, z) - hAt(x - S, z)) / (2 * S), gz = (hAt(x, z + S) - hAt(x, z - S)) / (2 * S);
      const l = Math.hypot(gx, 1, gz); nrm.x = -gx / l; nrm.y = 1 / l; nrm.z = -gz / l; return nrm;
    }
    function relax() {
      const d2r = Math.PI / 180;
      const tsD = Math.tan(T.reposeDry * d2r) * S, tdD = Math.tan(T.reposeDryDyn * d2r) * S;
      const tsW = Math.tan(T.reposeWet * d2r) * S, tdW = Math.tan(T.reposeWetDyn * d2r) * S;
      const k = T.slumpRate * 0.5;
      let moved = 0;
      for (let j = 1; j < NZ - 1; j++) for (let i = 1; i < NX - 1; i++) {
        const a = i + j * NX;
        for (let s = 0; s < 2; s++) {
          if (s === 0 ? i + 1 >= NX - 1 : j + 1 >= NZ - 1) continue;
          const b = s === 0 ? a + 1 : a + NX;
          const d = H[a] - H[b], ad = d < 0 ? -d : d;
          const wet = WET[a] > 0.3 || WET[b] > 0.3;
          if (ad <= (wet ? tsW : tsD)) continue;
          const hi = d > 0 ? a : b, lo = d > 0 ? b : a;
          if (PIN[hi]) continue;
          let amt = (ad - (wet ? tdW : tdD)) * k;
          const avail = H[hi] - BED[hi]; if (amt > avail) amt = avail;
          if (amt <= 1e-6) continue;
          H[hi] -= amt; H[lo] += amt; DIST[hi] = 1; DIST[lo] = 1; moved += amt;
          markT(hi % NX, (hi / NX) | 0); markT(lo % NX, (lo / NX) | 0);
        }
      }
      return moved;
    }
    function addHeight(x, z, vol) { // spreads a volume of dirt over a 3x3 patch
      const i = ci(x), j = cj(z);
      for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) {
        const ii = i + di, jj = j + dj;
        if (ii < 1 || jj < 1 || ii >= NX - 1 || jj >= NZ - 1) continue;
        const w = (di === 0 ? 0.5 : 0.25) * (dj === 0 ? 0.5 : 0.25);
        const a = ii + jj * NX; H[a] += vol * w / (S * S); DIST[a] = 1; markT(ii, jj);
      }
    }

    // ========================================================================= static voxels
    const vX = new Int16Array(MAXV), vY = new Int16Array(MAXV), vZ = new Int16Array(MAXV);
    const vMat = new Uint8Array(MAXV), vB = new Uint8Array(MAXV), vG = new Uint8Array(MAXV), vSrc = new Uint8Array(MAXV);
    const vAlive = new Uint8Array(MAXV), vLab = new Int32Array(MAXV), vStamp = new Int32Array(MAXV), noGround = new Uint8Array(MAXV);
    const vHp = new Float32Array(MAXV), vT = new Float32Array(MAXV), sup = new Float32Array(MAXV);
    const GRID = new Int32Array(NX * NY * NZ);
    let vN = 0, vCount = 0, vFree = [], stampN = 1;
    sim.staticVer = 0;
    const gidx = (ix, iy, iz) => (iy * NZ + iz) * NX + ix;
    function vAt(ix, iy, iz) {
      if (ix < 0 || iy < 0 || iz < 0 || ix >= NX || iy >= NY || iz >= NZ) return -1;
      return GRID[gidx(ix, iy, iz)] - 1;
    }
    const dens = m => (m === ROCK ? T.rockDensity : m === WOOD ? T.woodDensity : m === LEAF ? T.leafDensity : T.ironDensity);
    const crushE = m => (m === ROCK ? T.rockCrushE : m === WOOD ? T.woodCrushE : m === LEAF ? T.leafCrushE : 1e12);
    function addV(ix, iy, iz, mat, g, tint, src) {
      if (ix < 0 || iy < 0 || iz < 0 || ix >= NX || iy >= NY || iz >= NZ) return -1;
      const gi = gidx(ix, iy, iz);
      if (GRID[gi]) return GRID[gi] - 1;
      const id = vFree.length ? vFree.pop() : vN++;
      vX[id] = ix; vY[id] = iy; vZ[id] = iz; vMat[id] = mat; vG[id] = g; vT[id] = tint; vSrc[id] = src;
      vHp[id] = crushE(mat); vB[id] = 0; vAlive[id] = 1; GRID[gi] = id + 1; vCount++;
      return id;
    }
    function remV(id) {
      if (!vAlive[id]) return;
      for (let d = 0; d < 6; d++) if (vB[id] & (1 << d)) {
        const n = vAt(vX[id] + DX[d], vY[id] + DY[d], vZ[id] + DZ[d]);
        if (n >= 0) vB[n] &= ~(1 << OPP[d]);
      }
      GRID[gidx(vX[id], vY[id], vZ[id])] = 0; vAlive[id] = 0; vB[id] = 0; vFree.push(id); vCount--;
      sim.staticVer++;
    }
    function breakBondS(id, d) {
      if (!(vB[id] & (1 << d))) return false;
      vB[id] &= ~(1 << d);
      const n = vAt(vX[id] + DX[d], vY[id] + DY[d], vZ[id] + DZ[d]);
      if (n >= 0) vB[n] &= ~(1 << OPP[d]);
      return true;
    }
    function bondAllStatic() {
      for (let id = 0; id < vN; id++) if (vAlive[id]) for (let d = 0; d < 6; d += 2) {
        const n = vAt(vX[id] + DX[d], vY[id] + DY[d], vZ[id] + DZ[d]);
        if (n >= 0 && vSrc[n] === vSrc[id]) { vB[id] |= 1 << d; vB[n] |= 1 << OPP[d]; }
      }
    }
    function recomputePin() {
      PIN.fill(0);
      for (let id = 0; id < vN; id++) if (vAlive[id]) {
        const a = vX[id] + vZ[id] * NX;
        if (vY[id] * S <= H[a] + 0.3) PIN[a] = 1;
      }
    }
    const grounded = id => !noGround[id] && vY[id] * S <= H[vX[id] + vZ[id] * NX] + 0.02;
    const lossOf = (m, d) => (m === LEAF ? T.lossLeaf : d === 2 ? (m === ROCK ? T.lossUpRock : T.lossUpWood)
      : d === 3 ? (m === ROCK ? T.lossDownRock : T.lossDownWood) : (m === ROCK ? T.lossSideRock : T.lossSideWood));

    // max-heap for support propagation
    let hpId = new Int32Array(MAXV * 7), hpS = new Float32Array(MAXV * 7), hpN = 0;
    function hpush(id, s) {
      let i = hpN++;
      while (i > 0) { const p = (i - 1) >> 1; if (hpS[p] >= s) break; hpId[i] = hpId[p]; hpS[i] = hpS[p]; i = p; }
      hpId[i] = id; hpS[i] = s;
    }
    function hpop() {
      const top = hpId[0]; const lid = hpId[--hpN], ls = hpS[hpN];
      let i = 0;
      for (;;) {
        let c = 2 * i + 1; if (c >= hpN) break;
        if (c + 1 < hpN && hpS[c + 1] > hpS[c]) c++;
        if (hpS[c] <= ls) break;
        hpId[i] = hpId[c]; hpS[i] = hpS[c]; i = c;
      }
      hpId[i] = lid; hpS[i] = ls; return top;
    }
    function computeSupport() {
      sup.fill(-1, 0, vN); hpN = 0;
      for (let id = 0; id < vN; id++) if (vAlive[id] && grounded(id)) { sup[id] = 1; hpush(id, 1); }
      while (hpN > 0) {
        const s0 = hpS[0], id = hpop();
        if (s0 < sup[id]) continue;
        const b = vB[id];
        if (!b) continue;
        for (let d = 0; d < 6; d++) if (b & (1 << d)) {
          const n = vAt(vX[id] + DX[d], vY[id] + DY[d], vZ[id] + DZ[d]);
          if (n < 0) continue;
          const ns = s0 - lossOf(vMat[n], d);
          if (ns > sup[n]) { sup[n] = ns; if (hpN < hpId.length) hpush(n, ns); }
        }
      }
    }
    // 2D convex hull (monotone chain) and a point-in-hull-with-margin test
    function hull(pts) {
      pts.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
      if (pts.length < 3) return pts;
      const cr = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
      const lo = [], up = [];
      for (const p of pts) { while (lo.length >= 2 && cr(lo[lo.length - 2], lo[lo.length - 1], p) <= 0) lo.pop(); lo.push(p); }
      for (let i = pts.length - 1; i >= 0; i--) { const p = pts[i]; while (up.length >= 2 && cr(up[up.length - 2], up[up.length - 1], p) <= 0) up.pop(); up.push(p); }
      up.pop(); lo.pop(); return lo.concat(up);
    }
    function segDist(px, pz, a, b) {
      const dx = b[0] - a[0], dz = b[1] - a[1], l2 = dx * dx + dz * dz;
      const t = l2 > 0 ? clamp(((px - a[0]) * dx + (pz - a[1]) * dz) / l2, 0, 1) : 0;
      return Math.hypot(px - a[0] - t * dx, pz - a[1] - t * dz);
    }
    function inHull(hp, px, pz, margin) {
      if (hp.length === 0) return false;
      if (hp.length === 1) return Math.hypot(px - hp[0][0], pz - hp[0][1]) <= margin;
      if (hp.length === 2) return segDist(px, pz, hp[0], hp[1]) <= margin;
      let inside = true;
      for (let i = 0; i < hp.length; i++) {
        const a = hp[i], b = hp[(i + 1) % hp.length];
        if ((b[0] - a[0]) * (pz - a[1]) - (b[1] - a[1]) * (px - a[0]) < 0) { inside = false; break; }
      }
      if (inside) return true;
      for (let i = 0; i < hp.length; i++) if (segDist(px, pz, hp[i], hp[(i + 1) % hp.length]) <= margin) return true;
      return false;
    }
    // Load path: a structure whose centre of mass leaves its footing (on the ground, or on any
    // layer of itself) tips: the bonds under that layer give way. Returns true if it broke any.
    function toppleCheck() {
      stampN++;
      let broke = false;
      const margin = T.toppleMargin * S;
      const queue = [];
      for (let s = 0; s < vN; s++) {
        if (!vAlive[s] || sup[s] <= 0 || vStamp[s] === stampN) continue;
        const comp = []; vStamp[s] = stampN; queue.length = 0; queue.push(s);
        while (queue.length) {
          const id = queue.pop(); comp.push(id);
          for (let d = 0; d < 6; d++) if (vB[id] & (1 << d)) {
            const n = vAt(vX[id] + DX[d], vY[id] + DY[d], vZ[id] + DZ[d]);
            if (n >= 0 && vStamp[n] !== stampN && sup[n] > 0) { vStamp[n] = stampN; queue.push(n); }
          }
        }
        if (comp.length < 12) continue;
        let yMin = 1e9, yMax = -1, M = 0, MX = 0, MZ = 0;
        for (const id of comp) { if (vY[id] < yMin) yMin = vY[id]; if (vY[id] > yMax) yMax = vY[id]; }
        const L = yMax - yMin + 1, lm = new Float64Array(L), lx = new Float64Array(L), lz = new Float64Array(L);
        const gpts = [];
        for (const id of comp) {
          const m = dens(vMat[id]), x = X0 + (vX[id] + 0.5) * S, z = Z0 + (vZ[id] + 0.5) * S, k = vY[id] - yMin;
          lm[k] += m; lx[k] += m * x; lz[k] += m * z; M += m; MX += m * x; MZ += m * z;
          if (grounded(id)) gpts.push([x, z]);
        }
        // the whole structure on its ground footing
        if (gpts.length && !inHull(hull(gpts), MX / M, MZ / M, margin)) {
          for (const id of comp) noGround[id] = 1;
          broke = true; continue;
        }
        // each layer on the layer below
        let cm = 0, cx = 0, cz = 0;
        const cumM = new Float64Array(L), cumX = new Float64Array(L), cumZ = new Float64Array(L);
        for (let k = L - 1; k >= 0; k--) { cm += lm[k]; cx += lx[k]; cz += lz[k]; cumM[k] = cm; cumX[k] = cx; cumZ[k] = cz; }
        const byLayer = new Array(L); for (let k = 0; k < L; k++) byLayer[k] = [];
        for (const id of comp) if (vB[id] & 8) byLayer[vY[id] - yMin].push(id);
        for (let k = 1; k < L; k++) {
          const ids = byLayer[k]; if (!ids.length) continue;
          let allGround = true;
          for (const id of ids) if (!grounded(id)) { allGround = false; break; }
          if (allGround) continue;
          const pts = ids.map(id => [X0 + (vX[id] + 0.5) * S, Z0 + (vZ[id] + 0.5) * S]);
          if (!inHull(hull(pts), cumX[k] / cumM[k], cumZ[k] / cumM[k], margin)) {
            for (const id of ids) breakBondS(id, 3);
            broke = true; break;
          }
        }
      }
      return broke;
    }
    /** After voxels or bonds change: find what lost support, and turn each loose group into a body. */
    function restructure(src) {
      noGround.fill(0, 0, vN);
      let changed = true;
      for (let pass = 0; pass < 4 && changed; pass++) { computeSupport(); changed = toppleCheck(); }
      if (changed) computeSupport();
      // rubble: small pieces a hit has cut free are loose even if they rest on the ground
      if (src) {
        stampN++;
        const R = src.R + 0.6, lim = T.looseMax, q = [];
        const i0 = Math.max(0, ci(src.x - R)), i1 = Math.min(NX - 1, ci(src.x + R)), k0 = Math.max(0, cj(src.z - R)), k1 = Math.min(NZ - 1, cj(src.z + R));
        const j0 = Math.max(0, Math.floor((src.y - R) / S)), j1 = Math.min(NY - 1, Math.floor((src.y + R) / S));
        for (let k = k0; k <= k1; k++) for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
          const s0 = GRID[gidx(i, j, k)] - 1;
          if (s0 < 0 || sup[s0] <= 0 || vStamp[s0] === stampN) continue;
          const comp = [s0]; vStamp[s0] = stampN; q.length = 0; q.push(s0);
          let big = false;
          while (q.length && !big) {
            const id = q.pop();
            for (let d = 0; d < 6; d++) if (vB[id] & (1 << d)) {
              const n = vAt(vX[id] + DX[d], vY[id] + DY[d], vZ[id] + DZ[d]);
              if (n >= 0 && vStamp[n] !== stampN) { vStamp[n] = stampN; q.push(n); comp.push(n); if (comp.length > lim) { big = true; break; } }
            }
          }
          if (!big) for (const id of comp) sup[id] = -1;
        }
      }
      stampN++;
      const queue = [];
      for (let s = 0; s < vN; s++) {
        if (!vAlive[s] || sup[s] > 0 || vStamp[s] === stampN) continue;
        const group = []; vStamp[s] = stampN; queue.length = 0; queue.push(s);
        while (queue.length) {
          const id = queue.pop(); group.push(id);
          for (let d = 0; d < 6; d++) if (vB[id] & (1 << d)) {
            const n = vAt(vX[id] + DX[d], vY[id] + DY[d], vZ[id] + DZ[d]);
            if (n >= 0 && vStamp[n] !== stampN && sup[n] <= 0) { vStamp[n] = stampN; queue.push(n); }
          }
        }
        bodyFromStatic(group, src);
      }
      recomputePin();
    }

    // ================================================================================ bodies
    let bodies = [], nextId = 1;
    sim.bodies = () => bodies;
    const key = (x, y, z) => (x + 512) + (y + 512) * 1024 + (z + 512) * 1048576;
    function newBody(kind) {
      return {
        id: nextId++, kind, vox: [], map: new Map(), r: T.sphereRadius, n: 0,
        m: 1, invM: 1, Ii: new Float64Array(9), Iw: new Float64Array(9), R: new Float64Array([1, 0, 0, 0, 1, 0, 0, 0, 1]),
        comL: { x: 0, y: 0, z: 0 }, p: { x: 0, y: 0, z: 0 }, q: [0, 0, 0, 1], v: { x: 0, y: 0, z: 0 }, w: { x: 0, y: 0, z: 0 },
        wx: null, wy: null, wz: null, sub: null, rad: 0, asleep: false, dyn: true, still: 0, cool: 0, src: 0,
        fuse: 0, born: sim.stepN, imp: 0, impP: { x: 0, y: 0, z: 0 }, impN: { x: 0, y: 1, z: 0 }, impTerrain: false, subAvg: 0,
      };
    }
    function quatToR(b) {
      const [x, y, z, w] = b.q, R = b.R;
      R[0] = 1 - 2 * (y * y + z * z); R[1] = 2 * (x * y - z * w); R[2] = 2 * (x * z + y * w);
      R[3] = 2 * (x * y + z * w); R[4] = 1 - 2 * (x * x + z * z); R[5] = 2 * (y * z - x * w);
      R[6] = 2 * (x * z - y * w); R[7] = 2 * (y * z + x * w); R[8] = 1 - 2 * (x * x + y * y);
      const I = b.Ii, Iw = b.Iw, M = [0, 0, 0, 0, 0, 0, 0, 0, 0];
      for (let r = 0; r < 3; r++) for (let c = 0; c < 3; c++) M[r * 3 + c] = R[r * 3] * I[c] + R[r * 3 + 1] * I[3 + c] + R[r * 3 + 2] * I[6 + c];
      for (let r = 0; r < 3; r++) for (let c = 0; c < 3; c++) Iw[r * 3 + c] = M[r * 3] * R[c * 3] + M[r * 3 + 1] * R[c * 3 + 1] + M[r * 3 + 2] * R[c * 3 + 2];
    }
    function inv3(a, o) {
      const det = a[0] * (a[4] * a[8] - a[5] * a[7]) - a[1] * (a[3] * a[8] - a[5] * a[6]) + a[2] * (a[3] * a[7] - a[4] * a[6]);
      const id = Math.abs(det) > 1e-12 ? 1 / det : 0;
      o[0] = (a[4] * a[8] - a[5] * a[7]) * id; o[1] = (a[2] * a[7] - a[1] * a[8]) * id; o[2] = (a[1] * a[5] - a[2] * a[4]) * id;
      o[3] = (a[5] * a[6] - a[3] * a[8]) * id; o[4] = (a[0] * a[8] - a[2] * a[6]) * id; o[5] = (a[2] * a[3] - a[0] * a[5]) * id;
      o[6] = (a[3] * a[7] - a[4] * a[6]) * id; o[7] = (a[1] * a[6] - a[0] * a[7]) * id; o[8] = (a[0] * a[4] - a[1] * a[3]) * id;
    }
    /** Mass, centre of mass and inertia from the voxels. Keeps the world pose of the voxels. */
    function massProps(b, keepPose) {
      const old = { x: b.comL.x, y: b.comL.y, z: b.comL.z };
      b.n = b.vox.length;
      if (b.kind !== 'vox') {
        const v = (4 / 3) * Math.PI * b.r ** 3; b.m = dens(IRON) * v * (b.kind === 'bomb' ? 0.35 : 1);
        b.invM = 1 / b.m; const i = 1 / (0.4 * b.m * b.r * b.r);
        b.Ii.fill(0); b.Ii[0] = b.Ii[4] = b.Ii[8] = i; b.comL.x = b.comL.y = b.comL.z = 0;
        const vx = b.vox[0]; vx.lx = vx.ly = vx.lz = 0; b.rad = b.r;
      } else {
        let m = 0, cx = 0, cy = 0, cz = 0;
        for (const v of b.vox) { const mv = dens(v.mat) * VOXV; m += mv; cx += mv * (v.ix + 0.5) * S; cy += mv * (v.iy + 0.5) * S; cz += mv * (v.iz + 0.5) * S; }
        b.m = m; b.invM = 1 / m; b.comL.x = cx / m; b.comL.y = cy / m; b.comL.z = cz / m;
        const I = [0, 0, 0, 0, 0, 0, 0, 0, 0]; let rad = 0;
        for (const v of b.vox) {
          const mv = dens(v.mat) * VOXV;
          v.lx = (v.ix + 0.5) * S - b.comL.x; v.ly = (v.iy + 0.5) * S - b.comL.y; v.lz = (v.iz + 0.5) * S - b.comL.z;
          const own = mv * S * S / 6;
          I[0] += mv * (v.ly * v.ly + v.lz * v.lz) + own; I[4] += mv * (v.lx * v.lx + v.lz * v.lz) + own; I[8] += mv * (v.lx * v.lx + v.ly * v.ly) + own;
          I[1] -= mv * v.lx * v.ly; I[2] -= mv * v.lx * v.lz; I[5] -= mv * v.ly * v.lz;
          const rr = Math.hypot(v.lx, v.ly, v.lz); if (rr > rad) rad = rr;
        }
        I[3] = I[1]; I[6] = I[2]; I[7] = I[5];
        inv3(I, b.Ii); b.rad = rad + b.r;
      }
      b.map.clear(); b.vox.forEach((v, k) => b.map.set(key(v.ix, v.iy, v.iz), k));
      b.wx = new Float32Array(b.n); b.wy = new Float32Array(b.n); b.wz = new Float32Array(b.n); b.sub = new Float32Array(b.n);
      quatToR(b);
      if (keepPose) { // the body origin stays: p moves with the new centre of mass
        const R = b.R, dx = b.comL.x - old.x, dy = b.comL.y - old.y, dz = b.comL.z - old.z;
        const wx = R[0] * dx + R[1] * dy + R[2] * dz, wy = R[3] * dx + R[4] * dy + R[5] * dz, wz = R[6] * dx + R[7] * dy + R[8] * dz;
        b.p.x += wx; b.p.y += wy; b.p.z += wz;
        b.v.x += b.w.y * wz - b.w.z * wy; b.v.y += b.w.z * wx - b.w.x * wz; b.v.z += b.w.x * wy - b.w.y * wx;
      }
      spheresWorld(b);
    }
    function spheresWorld(b) {
      const R = b.R, p = b.p;
      for (let k = 0; k < b.n; k++) {
        const v = b.vox[k];
        b.wx[k] = p.x + R[0] * v.lx + R[1] * v.ly + R[2] * v.lz;
        b.wy[k] = p.y + R[3] * v.lx + R[4] * v.ly + R[5] * v.lz;
        b.wz[k] = p.z + R[6] * v.lx + R[7] * v.ly + R[8] * v.lz;
      }
    }
    function bondAllBody(b) {
      b.map.clear(); b.vox.forEach((v, k) => b.map.set(key(v.ix, v.iy, v.iz), k));
      for (const v of b.vox) {
        v.b = 0;
        for (let d = 0; d < 6; d++) if (b.map.has(key(v.ix + DX[d], v.iy + DY[d], v.iz + DZ[d]))) v.b |= 1 << d;
      }
    }
    function wake(b) { if (b.asleep) { b.asleep = false; b.still = 0; } }
    function kick(b, src) { // velocity from a fracture or blast that freed this piece
      if (!src) return;
      const dx = b.p.x - src.x, dy = b.p.y - src.y, dz = b.p.z - src.z, d = Math.hypot(dx, dy, dz) || 1;
      if (d > src.R * 2.5) return;
      const share = 0.12 * Math.exp(-d / Math.max(0.3, src.R));
      const sp = Math.min(22, Math.sqrt(2 * src.E * share / b.m));
      let nx = dx / d, ny = dy / d + 0.25, nz = dz / d;
      if (src.dir) { nx = nx * 0.45 + src.dir.x * 0.55; ny = ny * 0.45 + src.dir.y * 0.55; nz = nz * 0.45 + src.dir.z * 0.55; }
      const l = Math.hypot(nx, ny, nz) || 1;
      b.v.x += nx / l * sp; b.v.y += ny / l * sp; b.v.z += nz / l * sp;
      const sw = Math.min(8, sp * 0.6);
      b.w.x += (rng() - 0.5) * sw; b.w.y += (rng() - 0.5) * sw; b.w.z += (rng() - 0.5) * sw;
      wake(b);
    }
    function bodyFromStatic(group, src) {
      const b = newBody('vox');
      const inG = new Set(group);
      const counts = {};
      for (const id of group) {
        let bb = 0;
        for (let d = 0; d < 6; d++) if (vB[id] & (1 << d)) {
          const n = vAt(vX[id] + DX[d], vY[id] + DY[d], vZ[id] + DZ[d]);
          if (n >= 0 && inG.has(n)) bb |= 1 << d;
        }
        b.vox.push({ ix: vX[id], iy: vY[id], iz: vZ[id], lx: 0, ly: 0, lz: 0, mat: vMat[id], hp: vHp[id], b: bb, g: vG[id], t: vT[id] });
        counts[vSrc[id]] = (counts[vSrc[id]] || 0) + 1;
      }
      for (const id of group) remV(id);
      b.src = +Object.keys(counts).sort((a, c) => counts[c] - counts[a])[0];
      massProps(b, false);
      b.p.x = X0 + b.comL.x; b.p.y = b.comL.y; b.p.z = Z0 + b.comL.z;
      spheresWorld(b);
      b.w.x = (rng() - 0.5) * 0.08; b.w.z = (rng() - 0.5) * 0.08;
      if (src && !src.noKick) kick(b, src);
      bodies.push(b);
      let mats = 0; for (const v of b.vox) if (v.mat === ROCK) mats++;
      ev({ t: 'body', src: b.src, n: b.n, y: b.p.y, rock: mats > b.n / 2, x: b.p.x, z: b.p.z });
      return b;
    }
    /** Split a body whose bonds or voxels changed into its connected pieces. */
    function splitBody(b, src) {
      if (b.vox.length === 0) { bodies.splice(bodies.indexOf(b), 1); return; }
      b.map.clear(); b.vox.forEach((v, k) => b.map.set(key(v.ix, v.iy, v.iz), k));
      const lab = new Int32Array(b.vox.length).fill(-1); let nl = 0;
      for (let s = 0; s < b.vox.length; s++) {
        if (lab[s] >= 0) continue;
        const st = [s]; lab[s] = nl;
        while (st.length) {
          const k = st.pop(), v = b.vox[k];
          for (let d = 0; d < 6; d++) if (v.b & (1 << d)) {
            const n = b.map.get(key(v.ix + DX[d], v.iy + DY[d], v.iz + DZ[d]));
            if (n !== undefined && lab[n] < 0) { lab[n] = nl; st.push(n); }
          }
        }
        nl++;
      }
      if (nl === 1) { massProps(b, true); return; }
      const groups = Array.from({ length: nl }, () => []);
      b.vox.forEach((v, k) => groups[lab[k]].push(v));
      groups.sort((a, c) => c.length - a.length);
      const R = b.R, ox = b.p.x - (R[0] * b.comL.x + R[1] * b.comL.y + R[2] * b.comL.z);
      const oy = b.p.y - (R[3] * b.comL.x + R[4] * b.comL.y + R[5] * b.comL.z);
      const oz = b.p.z - (R[6] * b.comL.x + R[7] * b.comL.y + R[8] * b.comL.z);
      const v0 = { ...b.v }, w0 = { ...b.w }, p0 = { ...b.p };
      for (let gI = 0; gI < groups.length; gI++) {
        const nb = gI === 0 ? b : newBody('vox');
        nb.vox = groups[gI];
        if (gI > 0) { nb.q = b.q.slice(); nb.src = b.src; nb.asleep = false; nb.born = b.born; }
        massProps(nb, false);
        nb.p.x = ox + R[0] * nb.comL.x + R[1] * nb.comL.y + R[2] * nb.comL.z;
        nb.p.y = oy + R[3] * nb.comL.x + R[4] * nb.comL.y + R[5] * nb.comL.z;
        nb.p.z = oz + R[6] * nb.comL.x + R[7] * nb.comL.y + R[8] * nb.comL.z;
        const rx = nb.p.x - p0.x, ry = nb.p.y - p0.y, rz = nb.p.z - p0.z;
        nb.v = { x: v0.x + w0.y * rz - w0.z * ry, y: v0.y + w0.z * rx - w0.x * rz, z: v0.z + w0.x * ry - w0.y * rx };
        nb.w = { ...w0 };
        spheresWorld(nb); wake(nb);
        if (gI > 0) { bodies.push(nb); if (src && !src.noKick) kick(nb, src); }
      }
    }
    function removeBodyVoxel(b, k) {
      const v = b.vox[k];
      for (let d = 0; d < 6; d++) if (v.b & (1 << d)) {
        const n = b.map.get(key(v.ix + DX[d], v.iy + DY[d], v.iz + DZ[d]));
        if (n !== undefined) b.vox[n].b &= ~(1 << OPP[d]);
      }
      v.dead = true;
    }
    function breakBondB(b, v, d) {
      if (!(v.b & (1 << d))) return;
      v.b &= ~(1 << d);
      const n = b.map.get(key(v.ix + DX[d], v.iy + DY[d], v.iz + DZ[d]));
      if (n !== undefined) b.vox[n].b &= ~(1 << OPP[d]);
    }

    // ================================================================================ chips
    const chP = new Float32Array(MAXCH * 3), chV = new Float32Array(MAXCH * 3), chA = new Float32Array(MAXCH * 3), chW = new Float32Array(MAXCH * 3);
    const chS = new Float32Array(MAXCH * 3), chL = new Float32Array(MAXCH), chT = new Float32Array(MAXCH);
    const chM = new Uint8Array(MAXCH), chRest = new Uint8Array(MAXCH);
    let nch = 0;
    function addChip(x, y, z, vx, vy, vz, mat, sx, sy, sz, tint) {
      if (nch >= Math.min(MAXCH, T.maxChips)) return;
      const i = nch++, i3 = i * 3;
      chP[i3] = x; chP[i3 + 1] = y; chP[i3 + 2] = z; chV[i3] = vx; chV[i3 + 1] = vy; chV[i3 + 2] = vz;
      chA[i3] = rng() * 6.3; chA[i3 + 1] = rng() * 6.3; chA[i3 + 2] = rng() * 6.3;
      chW[i3] = (rng() - 0.5) * 20; chW[i3 + 1] = (rng() - 0.5) * 20; chW[i3 + 2] = (rng() - 0.5) * 20;
      chS[i3] = sx; chS[i3 + 1] = sy; chS[i3 + 2] = sz; chL[i] = T.chipLife * (0.7 + rng() * 0.6); chM[i] = mat; chT[i] = tint; chRest[i] = 0;
    }
    function chipsFor(x, y, z, mat, tint, P, dir, gAxis) {
      const n = mat === LEAF ? 2 : 3;
      for (let k = 0; k < n; k++) {
        let dx = x - P.x, dy = y - P.y, dz = z - P.z; const d = Math.hypot(dx, dy, dz) || 1;
        const sp = 2 + rng() * 5;
        let vx = dx / d * sp + (rng() - 0.5) * 3, vy = dy / d * sp + 1.5 + rng() * 3, vz = dz / d * sp + (rng() - 0.5) * 3;
        if (dir) { vx += dir.x * 3; vy += dir.y * 3; vz += dir.z * 3; }
        const jx = x + (rng() - 0.5) * S * 0.8, jy = y + (rng() - 0.5) * S * 0.8, jz = z + (rng() - 0.5) * S * 0.8;
        if (mat === WOOD) { // splinters: long along the grain
          const L = 0.12 + rng() * 0.22, t = 0.025 + rng() * 0.03;
          addChip(jx, jy, jz, vx, vy, vz, mat, gAxis === 0 ? L : t, gAxis === 1 ? L : t, gAxis === 2 ? L : t, tint);
        } else if (mat === ROCK) {
          const s = 0.06 + rng() * 0.08; addChip(jx, jy, jz, vx, vy, vz, mat, s, s * (0.6 + rng() * 0.6), s * (0.7 + rng() * 0.5), tint);
        } else addChip(jx, jy, jz, vx * 0.5, vy * 0.5, vz * 0.5, mat, 0.09, 0.02, 0.07, tint);
      }
    }
    function stepChips(dt) {
      const g = T.gravity;
      for (let i = nch - 1; i >= 0; i--) {
        chL[i] -= dt;
        if (chL[i] <= 0) { // swap-remove
          const j = --nch;
          if (i !== j) {
            for (let c = 0; c < 3; c++) { chP[i * 3 + c] = chP[j * 3 + c]; chV[i * 3 + c] = chV[j * 3 + c]; chA[i * 3 + c] = chA[j * 3 + c]; chW[i * 3 + c] = chW[j * 3 + c]; chS[i * 3 + c] = chS[j * 3 + c]; }
            chL[i] = chL[j]; chM[i] = chM[j]; chT[i] = chT[j]; chRest[i] = chRest[j];
          }
          continue;
        }
        if (chRest[i]) continue;
        const i3 = i * 3;
        chV[i3 + 1] -= g * dt;
        const ox = chP[i3], oy = chP[i3 + 1], oz = chP[i3 + 2];
        let x = ox + chV[i3] * dt, y = oy + chV[i3 + 1] * dt, z = oz + chV[i3 + 2] * dt;
        chA[i3] += chW[i3] * dt; chA[i3 + 1] += chW[i3 + 1] * dt; chA[i3 + 2] += chW[i3 + 2] * dt;
        if (vAt(ci(x), Math.floor(y / S), cj(z)) >= 0) {
          x = ox; z = oz; y = oy;
          chV[i3] *= -0.3; chV[i3 + 2] *= -0.3; chV[i3 + 1] = Math.abs(chV[i3 + 1]) * 0.2;
          if (vAt(ci(x), Math.floor((y - 0.05) / S), cj(z)) >= 0 && Math.abs(chV[i3 + 1]) < 0.4) chRest[i] = 1;
        }
        const h = hAt(x, z) + 0.02;
        if (y < h) {
          y = h; chV[i3 + 1] = -chV[i3 + 1] * 0.25; chV[i3] *= 0.55; chV[i3 + 2] *= 0.55;
          chW[i3] *= 0.5; chW[i3 + 1] *= 0.5; chW[i3 + 2] *= 0.5;
          if (Math.abs(chV[i3 + 1]) < 0.3 && Math.hypot(chV[i3], chV[i3 + 2]) < 0.2) chRest[i] = 1;
        }
        if (x < X0 + 0.1 || x > -X0 - 0.1) { chV[i3] *= -0.3; x = clamp(x, X0 + 0.1, -X0 - 0.1); }
        if (z < Z0 + 0.1 || z > -Z0 - 0.1) { chV[i3 + 2] *= -0.3; z = clamp(z, Z0 + 0.1, -Z0 - 0.1); }
        chP[i3] = x; chP[i3 + 1] = y; chP[i3 + 2] = z;
      }
    }
    function unrestChips(x, y, z, r) {
      for (let i = 0; i < nch; i++) if (chRest[i]) {
        const dx = chP[i * 3] - x, dy = chP[i * 3 + 1] - y, dz = chP[i * 3 + 2] - z;
        if (dx * dx + dy * dy + dz * dz < r * r) chRest[i] = 0;
      }
    }

    // ======================================================================== sphere hash
    const sCnt = new Int32Array(BN + 1), sOrd = new Int32Array(MAXS), sCell = new Int32Array(MAXS);
    const sBod = new Int32Array(MAXS), sK = new Int32Array(MAXS), sWater = new Uint16Array(MAXS), sFill = new Int32Array(BN);
    let ns = 0;
    const bcell = (x, y, z) => clamp(Math.floor((x - X0) / BC), 0, BX - 1) + BX * (clamp(Math.floor(y / BC), 0, BY - 1) + BY * clamp(Math.floor((z - Z0) / BC), 0, BZ - 1));
    function buildSphereHash() {
      ns = 0; sCnt.fill(0);
      for (let bi = 0; bi < bodies.length; bi++) {
        const b = bodies[bi];
        for (let k = 0; k < b.n && ns < MAXS; k++) {
          const c = bcell(b.wx[k], b.wy[k], b.wz[k]);
          sCell[ns] = c; sBod[ns] = bi; sK[ns] = k; sCnt[c + 1]++; ns++;
        }
      }
      for (let c = 0; c < BN; c++) sCnt[c + 1] += sCnt[c];
      sFill.set(sCnt.subarray(0, BN));
      for (let e = 0; e < ns; e++) sOrd[sFill[sCell[e]]++] = e;
    }
    // visit spheres near x,y,z (within one hash cell): cb(e) per entry
    function eachSphereNear(x, y, z, cb) {
      const cx = Math.floor((x - X0) / BC), cy = Math.floor(y / BC), cz = Math.floor((z - Z0) / BC);
      for (let k = cz - 1; k <= cz + 1; k++) {
        if (k < 0 || k >= BZ) continue;
        for (let j = cy - 1; j <= cy + 1; j++) {
          if (j < 0 || j >= BY) continue;
          for (let i = cx - 1; i <= cx + 1; i++) {
            if (i < 0 || i >= BX) continue;
            const c = i + BX * (j + BY * k);
            for (let t = sCnt[c]; t < sCnt[c + 1]; t++) cb(sOrd[t]);
          }
        }
      }
    }

    // ============================================================================ contacts
    const cA = new Int32Array(MAXCT), cBi = new Int32Array(MAXCT);
    const cRA = new Float64Array(MAXCT * 3), cRB = new Float64Array(MAXCT * 3), cN = new Float64Array(MAXCT * 3);
    const cDep = new Float64Array(MAXCT), cJ = new Float64Array(MAXCT), cK = new Float64Array(MAXCT), cTg = new Float64Array(MAXCT);
    let nc = 0;
    const tmp = { x: 0, y: 0, z: 0 }, tmp2 = { x: 0, y: 0, z: 0 };
    function velAt(b, rx, ry, rz, o) {
      o.x = b.v.x + b.w.y * rz - b.w.z * ry; o.y = b.v.y + b.w.z * rx - b.w.x * rz; o.z = b.v.z + b.w.x * ry - b.w.y * rx;
    }
    function kTerm(b, rx, ry, rz, nx, ny, nz) {
      const cx = ry * nz - rz * ny, cy = rz * nx - rx * nz, cz = rx * ny - ry * nx, I = b.Iw;
      const ix = I[0] * cx + I[1] * cy + I[2] * cz, iy = I[3] * cx + I[4] * cy + I[5] * cz, iz = I[6] * cx + I[7] * cy + I[8] * cz;
      return b.invM + nx * (iy * rz - iz * ry) + ny * (iz * rx - ix * rz) + nz * (ix * ry - iy * rx);
    }
    function applyImp(b, rx, ry, rz, jx, jy, jz) {
      b.v.x += jx * b.invM; b.v.y += jy * b.invM; b.v.z += jz * b.invM;
      const tx = ry * jz - rz * jy, ty = rz * jx - rx * jz, tz = rx * jy - ry * jx, I = b.Iw;
      b.w.x += I[0] * tx + I[1] * ty + I[2] * tz; b.w.y += I[3] * tx + I[4] * ty + I[5] * tz; b.w.z += I[6] * tx + I[7] * ty + I[8] * tz;
    }
    function addContact(ai, bi, px, py, pz, nx, ny, nz, dep) {
      if (nc >= MAXCT) return;
      const a = bodies[ai], i = nc++, i3 = i * 3;
      cA[i] = ai; cBi[i] = bi;
      cRA[i3] = px - a.p.x; cRA[i3 + 1] = py - a.p.y; cRA[i3 + 2] = pz - a.p.z;
      if (bi >= 0) { const b = bodies[bi]; cRB[i3] = px - b.p.x; cRB[i3 + 1] = py - b.p.y; cRB[i3 + 2] = pz - b.p.z; }
      cN[i3] = nx; cN[i3 + 1] = ny; cN[i3 + 2] = nz; cDep[i] = dep; cJ[i] = 0;
    }
    const best = { d: 0, nx: 0, ny: 0, nz: 0 };
    /** Deepest overlap of a sphere with the static voxels; fills best, returns false if none. */
    function sphereVsStatic(x, y, z, r) {
      best.d = 0;
      const i0 = ci(x - r), i1 = ci(x + r), j0 = Math.floor((y - r) / S), j1 = Math.floor((y + r) / S), k0 = cj(z - r), k1 = cj(z + r);
      for (let k = k0; k <= k1; k++) for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        if (vAt(i, j, k) < 0) continue;
        const bx0 = X0 + i * S, by0 = j * S, bz0 = Z0 + k * S;
        const qx = clamp(x, bx0, bx0 + S), qy = clamp(y, by0, by0 + S), qz = clamp(z, bz0, bz0 + S);
        const dx = x - qx, dy = y - qy, dz = z - qz, d2 = dx * dx + dy * dy + dz * dz;
        if (d2 >= r * r) continue;
        let dep, nx, ny, nz;
        if (d2 > 1e-10) { const d = Math.sqrt(d2); dep = r - d; nx = dx / d; ny = dy / d; nz = dz / d; }
        else { // centre inside the box: leave by the nearest open face
          let bd = 1e9; nx = 0; ny = 1; nz = 0;
          const faces = [[x - bx0, -1, 0, 0, i - 1, j, k], [bx0 + S - x, 1, 0, 0, i + 1, j, k], [y - by0, 0, -1, 0, i, j - 1, k], [by0 + S - y, 0, 1, 0, i, j + 1, k], [z - bz0, 0, 0, -1, i, j, k - 1], [bz0 + S - z, 0, 0, 1, i, j, k + 1]];
          for (const f of faces) if (f[0] < bd && vAt(f[4], f[5], f[6]) < 0) { bd = f[0]; nx = f[1]; ny = f[2]; nz = f[3]; }
          dep = r + (bd > 1e8 ? S : bd);
        }
        if (dep > best.d) { best.d = dep; best.nx = nx; best.ny = ny; best.nz = nz; }
      }
      return best.d > 0;
    }

    function stepBodies(dt) {
      const g = T.gravity;
      // forces, buoyancy, integration
      for (const b of bodies) {
        b.dyn = !b.asleep;
        if (b.cool > 0) b.cool--;
        if (!b.dyn) continue;
        b.v.y -= g * dt;
        // buoyancy and drag: each sphere's share of displaced water (Archimedes)
        let subSum = 0;
        if (b.sub) {
          const vol = b.kind === 'vox' ? VOXV : (4 / 3) * Math.PI * b.r ** 3, mk = b.m / b.n;
          for (let k = 0; k < b.n; k++) {
            const s = b.sub[k]; if (s <= 0) continue;
            subSum += s;
            const rx = b.wx[k] - b.p.x, ry = b.wy[k] - b.p.y, rz = b.wz[k] - b.p.z;
            velAt(b, rx, ry, rz, tmp);
            const dr = Math.min(1, T.waterDrag * dt) * s * mk * 0.5;
            applyImp(b, rx, ry, rz, -tmp.x * dr, 1000 * vol * g * s * dt - tmp.y * dr, -tmp.z * dr);
          }
        }
        b.subAvg = b.n ? subSum / b.n : 0;
        const ld = Math.max(0, 1 - T.linDamp * dt), ad = Math.max(0, 1 - T.angDamp * dt);
        b.v.x *= ld; b.v.y *= ld; b.v.z *= ld; b.w.x *= ad; b.w.y *= ad; b.w.z *= ad;
        const sp = Math.hypot(b.v.x, b.v.y, b.v.z);
        if (sp > 60) { b.v.x *= 60 / sp; b.v.y *= 60 / sp; b.v.z *= 60 / sp; }
        if (b.kind !== 'vox' && sweep(b, dt)) { /* swept balls place themselves */ }
        else { b.p.x += b.v.x * dt; b.p.y += b.v.y * dt; b.p.z += b.v.z * dt; }
        const [qx, qy, qz, qw] = b.q, wx = b.w.x, wy = b.w.y, wz = b.w.z, h = 0.5 * dt;
        b.q[0] = qx + h * (wx * qw + wy * qz - wz * qy); b.q[1] = qy + h * (wy * qw + wz * qx - wx * qz);
        b.q[2] = qz + h * (wz * qw + wx * qy - wy * qx); b.q[3] = qw + h * (-wx * qx - wy * qy - wz * qz);
        const ql = Math.hypot(...b.q); b.q[0] /= ql; b.q[1] /= ql; b.q[2] /= ql; b.q[3] /= ql;
        quatToR(b); spheresWorld(b);
        if (b.p.y < -5) b.dead = true;
      }
      if (bodies.some(b => b.dead)) bodies = bodies.filter(b => !b.dead);
      buildSphereHash();
      // contacts
      nc = 0;
      for (let ai = 0; ai < bodies.length; ai++) {
        const a = bodies[ai]; a.imp = 0; a.touch = nc;
        if (!a.dyn) continue;
        const r = a.r;
        for (let k = 0; k < a.n; k++) {
          const x = a.wx[k], y = a.wy[k], z = a.wz[k];
          const h = hAt(x, z);
          if (y - r < h + 0.02) {
            const n = normalAt(x, z), dep = (h - (y - r)) * n.y;
            if (dep > -0.02) addContact(ai, -1, x - n.x * r, y - n.y * r, z - n.z * r, n.x, n.y, n.z, dep), cTg[nc - 1] = 1;
          }
          if (sphereVsStatic(x, y, z, r)) addContact(ai, -1, x - best.nx * r, y - best.ny * r, z - best.nz * r, best.nx, best.ny, best.nz, best.d), cTg[nc - 1] = 0;
          if (x - r < X0 + 0.05) addContact(ai, -1, x - r, y, z, 1, 0, 0, X0 + 0.05 - (x - r)), cTg[nc - 1] = 0;
          if (x + r > -X0 - 0.05) addContact(ai, -1, x + r, y, z, -1, 0, 0, (x + r) - (-X0 - 0.05)), cTg[nc - 1] = 0;
          if (z - r < Z0 + 0.05) addContact(ai, -1, x, y, z - r, 0, 0, 1, Z0 + 0.05 - (z - r)), cTg[nc - 1] = 0;
          if (z + r > -Z0 - 0.05) addContact(ai, -1, x, y, z + r, 0, 0, -1, (z + r) - (-Z0 - 0.05)), cTg[nc - 1] = 0;
          let found = 0;
          eachSphereNear(x, y, z, e => {
            const bi = sBod[e]; if (bi === ai || found >= 3) return;
            const o = bodies[bi]; if (o.dyn && bi < ai) return;
            const kk = sK[e], dx = x - o.wx[kk], dy = y - o.wy[kk], dz = z - o.wz[kk], rr = r + o.r, d2 = dx * dx + dy * dy + dz * dz;
            if (d2 >= rr * rr || d2 < 1e-12) return;
            const d = Math.sqrt(d2), nx = dx / d, ny = dy / d, nz = dz / d;
            addContact(ai, o.dyn ? bi : -1, x - nx * r, y - ny * r, z - nz * r, nx, ny, nz, rr - d); cTg[nc - 1] = 0;
            if (!o.dyn) { cBi[nc - 1] = -2 - bi; } // asleep: static for this step, may wake below
            found++;
          });
        }
      }
      // rolling resistance: a resting cluster of spheres must not roll like a ball
      for (let bi = 0; bi < bodies.length; bi++) {
        const b = bodies[bi];
        if (!b.dyn || b.kind !== 'vox') continue;
        const touching = b.touch < nc && cA[b.touch] === bi;
        if (touching) { const k = Math.max(0, 1 - T.rollDamp * dt); b.w.x *= k; b.w.y *= k; b.w.z *= k; }
      }
      // prepare: effective mass, restitution and push-out targets; record impacts
      for (let i = 0; i < nc; i++) {
        const i3 = i * 3, a = bodies[cA[i]], bi = cBi[i], b = bi >= 0 ? bodies[bi] : null;
        const nx = cN[i3], ny = cN[i3 + 1], nz = cN[i3 + 2];
        let k = kTerm(a, cRA[i3], cRA[i3 + 1], cRA[i3 + 2], nx, ny, nz);
        velAt(a, cRA[i3], cRA[i3 + 1], cRA[i3 + 2], tmp);
        if (b) { k += kTerm(b, cRB[i3], cRB[i3 + 1], cRB[i3 + 2], nx, ny, nz); velAt(b, cRB[i3], cRB[i3 + 1], cRB[i3 + 2], tmp2); tmp.x -= tmp2.x; tmp.y -= tmp2.y; tmp.z -= tmp2.z; }
        const vn = tmp.x * nx + tmp.y * ny + tmp.z * nz;
        cK[i] = 1 / k;
        // only very deep overlaps get a velocity push; the rest is fixed in position below
        const bias = Math.min(T.maxBias, T.baumgarte / dt * Math.max(0, cDep[i] - 0.05));
        const rest = vn < -1.5 ? -T.restitution * vn : 0;
        const terrainHit = cTg[i] === 1;
        cTg[i] = Math.max(bias, rest);
        if (-vn > a.imp) { a.imp = -vn; a.impP.x = a.p.x + cRA[i3]; a.impP.y = a.p.y + cRA[i3 + 1]; a.impP.z = a.p.z + cRA[i3 + 2]; a.impN.x = nx; a.impN.y = ny; a.impN.z = nz; a.impTerrain = terrainHit; }
        if (bi <= -2) { const o = bodies[-2 - bi]; if (-vn > T.wakeSpeed) wake(o); cBi[i] = -1; }
      }
      // sequential impulses
      const mu = T.friction;
      for (let it = 0; it < T.solverIterations; it++) {
        for (let i = 0; i < nc; i++) {
          const i3 = i * 3, a = bodies[cA[i]], bi = cBi[i], b = bi >= 0 ? bodies[bi] : null;
          const nx = cN[i3], ny = cN[i3 + 1], nz = cN[i3 + 2];
          const rax = cRA[i3], ray = cRA[i3 + 1], raz = cRA[i3 + 2];
          velAt(a, rax, ray, raz, tmp);
          if (b) { velAt(b, cRB[i3], cRB[i3 + 1], cRB[i3 + 2], tmp2); tmp.x -= tmp2.x; tmp.y -= tmp2.y; tmp.z -= tmp2.z; }
          const vn = tmp.x * nx + tmp.y * ny + tmp.z * nz;
          let dj = (cTg[i] - vn) * cK[i];
          const jn = Math.max(0, cJ[i] + dj); dj = jn - cJ[i]; cJ[i] = jn;
          if (dj !== 0) {
            applyImp(a, rax, ray, raz, nx * dj, ny * dj, nz * dj);
            if (b) applyImp(b, cRB[i3], cRB[i3 + 1], cRB[i3 + 2], -nx * dj, -ny * dj, -nz * dj);
          }
          // friction (Coulomb, clamped by the accumulated normal impulse)
          velAt(a, rax, ray, raz, tmp);
          if (b) { velAt(b, cRB[i3], cRB[i3 + 1], cRB[i3 + 2], tmp2); tmp.x -= tmp2.x; tmp.y -= tmp2.y; tmp.z -= tmp2.z; }
          const vn2 = tmp.x * nx + tmp.y * ny + tmp.z * nz;
          let tx = tmp.x - vn2 * nx, ty = tmp.y - vn2 * ny, tz = tmp.z - vn2 * nz;
          const vt = Math.hypot(tx, ty, tz);
          if (vt > 1e-6) {
            tx /= vt; ty /= vt; tz /= vt;
            let kt = kTerm(a, rax, ray, raz, tx, ty, tz);
            if (b) kt += kTerm(b, cRB[i3], cRB[i3 + 1], cRB[i3 + 2], tx, ty, tz);
            const jt = Math.min(vt / kt, mu * cJ[i]);
            applyImp(a, rax, ray, raz, -tx * jt, -ty * jt, -tz * jt);
            if (b) applyImp(b, cRB[i3], cRB[i3 + 1], cRB[i3 + 2], tx * jt, ty * jt, tz * jt);
          }
        }
      }
      // split-impulse position correction: push overlaps apart without adding velocity
      for (const b of bodies) { b.cx = 0; b.cy = 0; b.cz = 0; b.cn = 0; }
      for (let i = 0; i < nc; i++) {
        const dep = cDep[i] - 0.003; if (dep <= 0) continue;
        const a = bodies[cA[i]], bi = cBi[i], i3 = i * 3, k = Math.min(dep, 0.08) * T.posCorrect;
        if (bi >= 0) { const b = bodies[bi]; a.cx += cN[i3] * k * 0.5; a.cy += cN[i3 + 1] * k * 0.5; a.cz += cN[i3 + 2] * k * 0.5; a.cn++; b.cx -= cN[i3] * k * 0.5; b.cy -= cN[i3 + 1] * k * 0.5; b.cz -= cN[i3 + 2] * k * 0.5; b.cn++; }
        else { a.cx += cN[i3] * k; a.cy += cN[i3 + 1] * k; a.cz += cN[i3 + 2] * k; a.cn++; }
      }
      for (const b of bodies) if (b.cn && b.dyn) {
        const f = 1 / Math.sqrt(b.cn); // many shallow contacts share one correction
        b.p.x += b.cx * f; b.p.y += b.cy * f; b.p.z += b.cz * f; spheresWorld(b);
      }
      // impacts break things; resting bodies sleep
      const hits = [];
      for (const b of bodies) {
        if (!b.dyn) continue;
        if (b.kind === 'vox' && b.imp > T.impactMinSpeed && b.cool <= 0) {
          const E = 0.5 * b.m * b.imp * b.imp * T.impactFrac;
          if (E > T.impactMinE) hits.push({ b, E, P: { ...b.impP }, N: { ...b.impN }, terrain: b.impTerrain });
        }
        const sp = Math.hypot(b.v.x, b.v.y, b.v.z), wsp = Math.hypot(b.w.x, b.w.y, b.w.z);
        if (sp < T.sleepSpeed && wsp < T.sleepSpeed * 2.5 && b.kind !== 'bomb') {
          if (++b.still > T.sleepSteps) { b.asleep = true; b.v.x = b.v.y = b.v.z = 0; b.w.x = b.w.y = b.w.z = 0; }
        } else b.still = 0;
      }
      for (const h of hits) {
        if (bodies.indexOf(h.b) < 0) continue;
        h.b.cool = 12;
        ev({ t: 'impact', x: h.P.x, y: h.P.y, z: h.P.z, E: h.E, rock: h.b.vox[0].mat === ROCK });
        if (h.terrain && h.E > 4000) crater(h.P.x, h.P.y, h.P.z, Math.min(1.4, 0.22 * Math.cbrt(h.E / 1000)), Math.min(0.5, 0.06 * Math.cbrt(h.E / 1000)), 0.25);
        fracture(h.P, h.E, { x: -h.N.x, y: -h.N.y, z: -h.N.z }, { noHp: true });
      }
    }

    /** Swept motion for fast balls and bombs so they cannot tunnel through a wall in one step. */
    function sweep(b, dt) {
      const sp = Math.hypot(b.v.x, b.v.y, b.v.z), dist = sp * dt;
      if (dist < 0.08) return false;
      const n = Math.ceil(dist / 0.07), r = b.r;
      let px = b.p.x, py = b.p.y, pz = b.p.z;
      for (let s = 1; s <= n; s++) {
        const t = s / n, x = b.p.x + b.v.x * dt * t, y = b.p.y + b.v.y * dt * t, z = b.p.z + b.v.z * dt * t;
        let hit = 0;
        if (y - r < hAt(x, z)) hit = 1;
        else if (sphereVsStatic(x, y, z, r)) hit = 2;
        else {
          eachSphereNear(x, y, z, e => {
            if (hit) return; const o = bodies[sBod[e]]; if (!o || o === b || sK[e] >= o.n) return;
            const k = sK[e], dx = x - o.wx[k], dy = y - o.wy[k], dz = z - o.wz[k];
            if (dx * dx + dy * dy + dz * dz < (r + o.r) ** 2) hit = 3;
          });
        }
        if (hit) {
          if (b.kind === 'ball' && sp > 8 && b.cool <= 0) {
            const E = 0.5 * b.m * sp * sp * T.ballImpactFrac, dir = { x: b.v.x / sp, y: b.v.y / sp, z: b.v.z / sp };
            const P = { x: x + dir.x * r, y: y + dir.y * r, z: z + dir.z * r };
            ev({ t: 'impact', x: P.x, y: P.y, z: P.z, E, rock: hit === 2, ball: true });
            if (hit === 1) {
              crater(P.x, P.y, P.z, Math.min(1.2, 0.16 * Math.cbrt(E / 1000)), Math.min(0.6, 0.05 * Math.cbrt(E / 1000)), 0.5);
              splashAt(P.x, P.y, P.z, 1.2, sp * 0.3);
              b.v.y = Math.abs(b.v.y) * 0.25; b.v.x *= 0.5; b.v.z *= 0.5;
            } else {
              fracture(P, E, dir, {});
              const k = T.ballSlowdown; b.v.x *= k; b.v.y *= k; b.v.z *= k;
            }
            b.cool = 2;
          }
          b.p.x = px; b.p.y = py; b.p.z = pz;
          return true;
        }
        px = x; py = y; pz = z;
      }
      b.p.x = px; b.p.y = py; b.p.z = pz;
      return true;
    }

    // ============================================================================ particles
    const px = new Float32Array(MAXP), py = new Float32Array(MAXP), pz = new Float32Array(MAXP);
    const ox = new Float32Array(MAXP), oy = new Float32Array(MAXP), oz = new Float32Array(MAXP);
    const pvx = new Float32Array(MAXP), pvy = new Float32Array(MAXP), pvz = new Float32Array(MAXP);
    const ph = new Uint8Array(MAXP), pStill = new Uint16Array(MAXP), pSed = new Float32Array(MAXP);
    const lam = new Float32Array(MAXP), dpx = new Float32Array(MAXP), dpy = new Float32Array(MAXP), dpz = new Float32Array(MAXP);
    const nb = new Int32Array(MAXP * MAXN), nbc = new Uint8Array(MAXP), pCellOf = new Int32Array(MAXP);
    const pStart = new Int32Array(GN + 1), pOrd = new Int32Array(MAXP), pFill = new Int32Array(GN);
    const colSt = new Int32Array(NX * NZ), colTop = new Float32Array(NX * NZ); let colStampN = 0;
    let np = 0;
    const poly6 = r2 => { const d = PH2 - r2; return d > 0 ? K6 * d * d * d : 0; };
    // rest density and solver scale from a full lattice at the particle spacing
    let rho0 = 0, gradScale = 0;
    {
      let gs = 0;
      for (let k = -3; k <= 3; k++) for (let j = -3; j <= 3; j++) for (let i = -3; i <= 3; i++) {
        const r2 = (i * i + j * j + k * k) * PD * PD; rho0 += poly6(r2);
      }
      for (let k = -3; k <= 3; k++) for (let j = -3; j <= 3; j++) for (let i = -3; i <= 3; i++) {
        const r = Math.sqrt(i * i + j * j + k * k) * PD; if (r <= 0 || r >= PH) continue;
        const gmag = KS * (PH - r) * (PH - r) / rho0; gs += gmag * gmag;
      }
      gradScale = gs;
    }
    function addP(x, y, z, vx, vy, vz, phase) {
      if (np >= Math.min(MAXP, T.maxParticles)) return -1;
      const i = np++;
      px[i] = x; py[i] = y; pz[i] = z; ox[i] = x; oy[i] = y; oz[i] = z; pvx[i] = vx; pvy[i] = vy; pvz[i] = vz;
      ph[i] = phase; pStill[i] = 0; pSed[i] = 0; return i;
    }
    function remP(i) {
      const j = --np; if (i === j) return;
      px[i] = px[j]; py[i] = py[j]; pz[i] = pz[j]; ox[i] = ox[j]; oy[i] = oy[j]; oz[i] = oz[j];
      pvx[i] = pvx[j]; pvy[i] = pvy[j]; pvz[i] = pvz[j]; ph[i] = ph[j]; pStill[i] = pStill[j]; pSed[i] = pSed[j];
    }
    const pcell = (x, y, z) => clamp(Math.floor((x - X0) / PH), 0, GX - 1) + GX * (clamp(Math.floor(y / PH), 0, GY - 1) + GY * clamp(Math.floor((z - Z0) / PH), 0, GZ - 1));
    function buildPGrid() {
      pStart.fill(0);
      for (let i = 0; i < np; i++) { const c = pcell(px[i], py[i], pz[i]); pCellOf[i] = c; pStart[c + 1]++; }
      for (let c = 0; c < GN; c++) pStart[c + 1] += pStart[c];
      pFill.set(pStart.subarray(0, GN));
      for (let i = 0; i < np; i++) pOrd[pFill[pCellOf[i]]++] = i;
      for (let i = 0; i < np; i++) {
        let cnt = 0; const base = i * MAXN, x = px[i], y = py[i], z = pz[i];
        const cx = Math.floor((x - X0) / PH), cy = Math.floor(y / PH), cz = Math.floor((z - Z0) / PH);
        for (let k = cz - 1; k <= cz + 1 && cnt < MAXN; k++) {
          if (k < 0 || k >= GZ) continue;
          for (let j = cy - 1; j <= cy + 1 && cnt < MAXN; j++) {
            if (j < 0 || j >= GY) continue;
            for (let ii = cx - 1; ii <= cx + 1 && cnt < MAXN; ii++) {
              if (ii < 0 || ii >= GX) continue;
              const c = ii + GX * (j + GY * k);
              for (let t = pStart[c]; t < pStart[c + 1]; t++) {
                const n = pOrd[t]; if (n === i) continue;
                const dx = x - px[n], dy = y - py[n], dz = z - pz[n];
                if (dx * dx + dy * dy + dz * dz < PH2) { nb[base + cnt++] = n; if (cnt >= MAXN) break; }
              }
            }
          }
        }
        nbc[i] = cnt;
      }
    }
    function collideP(i, full) {
      const r = PR;
      if (px[i] < X0 + r) px[i] = X0 + r; else if (px[i] > -X0 - r) px[i] = -X0 - r;
      if (pz[i] < Z0 + r) pz[i] = Z0 + r; else if (pz[i] > -Z0 - r) pz[i] = -Z0 - r;
      if (py[i] > YTOP) py[i] = YTOP;
      const h = hAt(px[i], pz[i]);
      if (py[i] < h + r) { // push out along the ground normal, so slopes let things slide
        const n = normalAt(px[i], pz[i]), d = (h + r - py[i]) * n.y;
        px[i] += n.x * d; py[i] += n.y * d; pz[i] += n.z * d;
        const h2 = hAt(px[i], pz[i]) + r * 0.8; if (py[i] < h2) py[i] = h2;
        const f = ph[i] ? T.dirtFriction : T.waterGroundFriction;
        const mx = px[i] - ox[i], my = py[i] - oy[i], mz = pz[i] - oz[i], mn = mx * n.x + my * n.y + mz * n.z;
        px[i] -= (mx - mn * n.x) * f; py[i] -= (my - mn * n.y) * f; pz[i] -= (mz - mn * n.z) * f;
      }
      if (!full) return;
      // static voxels
      const ix = ci(px[i]), iy = Math.floor(py[i] / S), iz = cj(pz[i]);
      if (vAt(ix, iy, iz) >= 0) {
        const bx = X0 + ix * S, by = iy * S, bz = Z0 + iz * S;
        const f = [[px[i] - bx, 0, -1, ix - 1, iy, iz], [bx + S - px[i], 0, 1, ix + 1, iy, iz], [py[i] - by, 1, -1, ix, iy - 1, iz], [by + S - py[i], 1, 1, ix, iy + 1, iz], [pz[i] - bz, 2, -1, ix, iy, iz - 1], [bz + S - pz[i], 2, 1, ix, iy, iz + 1]];
        let bd = 1e9, bf = null;
        for (const q of f) if (q[0] < bd && vAt(q[3], q[4], q[5]) < 0) { bd = q[0]; bf = q; }
        if (!bf) bf = f[3], bd = f[3][0];
        const push = bd + r;
        if (bf[1] === 0) px[i] += bf[2] * push; else if (bf[1] === 1) py[i] += bf[2] * push; else pz[i] += bf[2] * push;
      } else {
        const bx = X0 + ix * S, by = iy * S, bz = Z0 + iz * S;
        if (px[i] - r < bx && vAt(ix - 1, iy, iz) >= 0) px[i] = bx + r;
        if (px[i] + r > bx + S && vAt(ix + 1, iy, iz) >= 0) px[i] = bx + S - r;
        if (py[i] - r < by && vAt(ix, iy - 1, iz) >= 0) { py[i] = by + r; const f = ph[i] ? 0.6 : 0.05; px[i] = ox[i] + (px[i] - ox[i]) * (1 - f); pz[i] = oz[i] + (pz[i] - oz[i]) * (1 - f); }
        if (py[i] + r > by + S && vAt(ix, iy + 1, iz) >= 0) py[i] = by + S - r;
        if (pz[i] - r < bz && vAt(ix, iy, iz - 1) >= 0) pz[i] = bz + r;
        if (pz[i] + r > bz + S && vAt(ix, iy, iz + 1) >= 0) pz[i] = bz + S - r;
      }
      // body spheres (two-way: the body feels a share of the push)
      if (ns) eachSphereNear(px[i], py[i], pz[i], e => {
        const b = bodies[sBod[e]], k = sK[e]; if (!b || k >= b.n) return;
        const dx = px[i] - b.wx[k], dy = py[i] - b.wy[k], dz = pz[i] - b.wz[k], rr = b.r + r;
        const d2 = dx * dx + dy * dy + dz * dz;
        if (d2 >= rr * rr || d2 < 1e-12) return;
        const d = Math.sqrt(d2), push = rr - d;
        px[i] += dx / d * push; py[i] += dy / d * push; pz[i] += dz / d * push;
        if (b.dyn && T.coupling > 0) {
          const pm = (ph[i] ? 1600 : 1000) * PVOL * T.coupling / (1 / 60);
          applyImp(b, b.wx[k] - b.p.x, b.wy[k] - b.p.y, b.wz[k] - b.p.z, -dx / d * push * pm * (1 / 60), -dy / d * push * pm * (1 / 60), -dz / d * push * pm * (1 / 60));
        }
      });
    }
    function stepParticles(dt) {
      const g = T.gravity;
      buildSphereHash(); // bodies may have split or vanished since the body step
      for (let i = 0; i < np; i++) {
        pvy[i] -= g * dt;
        ox[i] = px[i]; oy[i] = py[i]; oz[i] = pz[i];
        px[i] += pvx[i] * dt; py[i] += pvy[i] * dt; pz[i] += pvz[i] * dt;
        collideP(i, false);
      }
      buildPGrid();
      const eps = T.pbfRelax * gradScale, iters = T.pbfIterations, ms = PD * 0.95, mu = T.dirtStatic;
      for (let it = 0; it < iters; it++) {
        // lambda per water particle: C = rho/rho0 - 1, clamped >= 0 (no tensile pull at the surface)
        for (let i = 0; i < np; i++) {
          if (ph[i]) continue;
          let rho = poly6(0), gx = 0, gy = 0, gz = 0, s2 = 0;
          const base = i * MAXN, x = px[i], y = py[i], z = pz[i];
          for (let t = 0; t < nbc[i]; t++) {
            const n = nb[base + t], dx = x - px[n], dy = y - py[n], dz = z - pz[n], r2 = dx * dx + dy * dy + dz * dz;
            if (r2 >= PH2) continue;
            rho += poly6(r2);
            const r = Math.sqrt(r2); if (r < 1e-6) continue;
            const c = -KS * (PH - r) * (PH - r) / (r * rho0);
            const ax = c * dx, ay = c * dy, az = c * dz;
            gx += ax; gy += ay; gz += az; s2 += ax * ax + ay * ay + az * az;
          }
          const C = rho / rho0 - 1;
          lam[i] = C > 0 ? -C / (s2 + gx * gx + gy * gy + gz * gz + eps) : 0;
        }
        for (let i = 0; i < np; i++) {
          let ax = 0, ay = 0, az = 0;
          const base = i * MAXN, x = px[i], y = py[i], z = pz[i];
          if (!ph[i]) {
            const li = lam[i];
            for (let t = 0; t < nbc[i]; t++) {
              const n = nb[base + t], dx = x - px[n], dy = y - py[n], dz = z - pz[n], r2 = dx * dx + dy * dy + dz * dz;
              if (r2 >= PH2 || r2 < 1e-12) continue;
              const r = Math.sqrt(r2), lsum = li + (ph[n] ? li : lam[n]);
              const c = -KS * (PH - r) * (PH - r) / (r * rho0) * lsum;
              ax += c * dx; ay += c * dy; az += c * dz;
            }
          } else {
            let cnt = 0;
            for (let t = 0; t < nbc[i]; t++) {
              const n = nb[base + t], dx = x - px[n], dy = y - py[n], dz = z - pz[n], r2 = dx * dx + dy * dy + dz * dz;
              if (r2 >= ms * ms || r2 < 1e-12) continue;
              const r = Math.sqrt(r2), ov = ms - r, nx = dx / r, ny = dy / r, nz = dz / r;
              const w = ph[n] ? 0.5 : 0.25;
              ax += nx * ov * w; ay += ny * ov * w; az += nz * ov * w; cnt++;
              if (ph[n]) { // positional friction between grains (static / kinetic)
                let rx = (px[i] - ox[i]) - (px[n] - ox[n]), ry = (py[i] - oy[i]) - (py[n] - oy[n]), rz = (pz[i] - oz[i]) - (pz[n] - oz[n]);
                const rn = rx * nx + ry * ny + rz * nz; rx -= rn * nx; ry -= rn * ny; rz -= rn * nz;
                const rt = Math.hypot(rx, ry, rz);
                if (rt > 1e-7) { const f = rt < mu * ov ? 0.5 : 0.5 * Math.min(1, mu * 0.8 * ov / rt); ax -= rx * f; ay -= ry * f; az -= rz * f; }
              }
            }
            if (cnt > 1) { const s = 1.4 / cnt; ax *= s; ay *= s; az *= s; }
          }
          dpx[i] = ax; dpy[i] = ay; dpz[i] = az;
        }
        const last = it === iters - 1;
        for (let i = 0; i < np; i++) {
          px[i] += dpx[i]; py[i] += dpy[i]; pz[i] += dpz[i];
          collideP(i, last);
        }
      }
      // velocities, XSPH viscosity, wetting, erosion and settling
      const c = T.xsph, inv = 1 / dt;
      for (let i = 0; i < np; i++) { pvx[i] = (px[i] - ox[i]) * inv; pvy[i] = (py[i] - oy[i]) * inv; pvz[i] = (pz[i] - oz[i]) * inv; }
      for (let i = 0; i < np; i++) {
        if (ph[i]) { dpx[i] = dpy[i] = dpz[i] = 0; continue; }
        let ax = 0, ay = 0, az = 0; const base = i * MAXN;
        for (let t = 0; t < nbc[i]; t++) {
          const n = nb[base + t]; if (ph[n]) continue;
          const dx = px[i] - px[n], dy = py[i] - py[n], dz = pz[i] - pz[n], w = poly6(dx * dx + dy * dy + dz * dz) / rho0;
          ax += (pvx[n] - pvx[i]) * w; ay += (pvy[n] - pvy[i]) * w; az += (pvz[n] - pvz[i]) * w;
        }
        dpx[i] = ax * c; dpy[i] = ay * c; dpz[i] = az * c;
      }
      const depV = T.dirtDepositSpeed, depS = T.dirtDepositSteps;
      for (let i = np - 1; i >= 0; i--) {
        pvx[i] += dpx[i]; pvy[i] += dpy[i]; pvz[i] += dpz[i];
        let sp = Math.hypot(pvx[i], pvy[i], pvz[i]);
        if (sp > 40) { pvx[i] *= 40 / sp; pvy[i] *= 40 / sp; pvz[i] *= 40 / sp; sp = 40; }
        const h = hAt(px[i], pz[i]), onGround = py[i] - PR - h < 0.08;
        const ii = ci(px[i]), jj = cj(pz[i]), a = clamp(ii, 0, NX - 1) + clamp(jj, 0, NZ - 1) * NX;
        if (!ph[i]) {
          if (onGround) {
            WET[a] = 1;
            if (sp > T.erosionSpeed && pSed[i] < T.sedimentMax && H[a] - BED[a] > 0.02 && !PIN[a] && ii > 0 && jj > 0 && ii < NX - 1 && jj < NZ - 1) {
              const e = Math.min(T.erosionRate * (sp / T.erosionSpeed), H[a] - BED[a]);
              H[a] -= e; pSed[i] += e * S * S; DIST[a] = 1; markT(ii, jj);
            } else if (sp < T.erosionSpeed * 0.4 && pSed[i] > 0) {
              const d = Math.min(pSed[i], 0.0004); pSed[i] -= d; addHeight(px[i], pz[i], d);
            }
          }
          if (py[i] < -3) remP(i);
        } else {
          if (sp < depV && onGround) {
            if (++pStill[i] > depS) { addHeight(px[i], pz[i], PVOL); remP(i); continue; }
          } else pStill[i] = 0;
        }
      }
      // buoyancy: the local water level (highest water in nearby columns) against each sphere
      colStampN++;
      for (let i = 0; i < np; i++) {
        if (ph[i]) continue;
        const ii = ci(px[i]), jj = cj(pz[i]); if (ii < 0 || jj < 0 || ii >= NX || jj >= NZ) continue;
        const a = ii + jj * NX;
        if (colSt[a] !== colStampN) { colSt[a] = colStampN; colTop[a] = py[i]; } else if (py[i] > colTop[a]) colTop[a] = py[i];
      }
      for (const b of bodies) {
        if (!b.sub) continue;
        let any = false;
        for (let k = 0; k < b.n; k++) {
          const x = b.wx[k], y = b.wy[k], z = b.wz[k], ii = ci(x), jj = cj(z);
          let top = -1e9;
          for (let dj = -3; dj <= 3; dj++) {
            const j = jj + dj; if (j < 0 || j >= NZ) continue;
            for (let di = -3; di <= 3; di++) {
              const i = ii + di; if (i < 0 || i >= NX) continue;
              const a = i + j * NX; if (colSt[a] === colStampN && colTop[a] > top) top = colTop[a];
            }
          }
          const sub = top > -1e8 ? clamp((top + PR * 0.5 - (y - b.r)) / (2 * b.r), 0, 1) : 0;
          b.sub[k] = sub; if (sub > 0) any = true;
        }
        if (any && b.asleep && b.kind === 'vox' && b.vox[0].mat !== ROCK) wake(b);
      }
    }
    function splashAt(x, y, z, R, speed) {
      for (let i = 0; i < np; i++) {
        const dx = px[i] - x, dy = py[i] - y, dz = pz[i] - z, d = Math.hypot(dx, dy, dz);
        if (d > R || d < 1e-4) continue;
        const k = speed * (1 - d / R);
        pvx[i] += dx / d * k; pvy[i] += Math.abs(dy / d) * k + k * 0.5; pvz[i] += dz / d * k; pStill[i] = 0;
      }
    }

    // ========================================================================= crater, fracture
    function crater(cx, cy, cz, R, depth, eject) {
      const h0 = hAt(cx, cz), bottom = Math.min(h0, cy) - depth;
      let removed = 0;
      const i0 = Math.max(1, ci(cx - R)), i1 = Math.min(NX - 2, ci(cx + R)), j0 = Math.max(1, cj(cz - R)), j1 = Math.min(NZ - 2, cj(cz + R));
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const x = X0 + (i + 0.5) * S, z = Z0 + (j + 0.5) * S, d = Math.hypot(x - cx, z - cz);
        if (d > R) continue;
        const a = i + j * NX, target = bottom + depth * (d / R) * (d / R);
        if (H[a] > target) { const amt = Math.min(H[a] - target, H[a] - BED[a]); if (amt > 0) { H[a] -= amt; removed += amt * S * S; DIST[a] = 1; markT(i, j); } }
      }
      if (removed <= 0) return 0;
      let n = Math.min(Math.floor(removed * eject / PVOL), T.craterMaxParticles);
      for (let k = 0; k < n; k++) {
        const ang = rng() * Math.PI * 2, rr = Math.sqrt(rng()) * R * 0.85;
        const x = cx + Math.cos(ang) * rr, z = cz + Math.sin(ang) * rr;
        const out = 2 + rng() * 5 * (R / 1.5), up = 3 + rng() * 6 * Math.min(1, R / 1.2);
        if (addP(x, hAt(x, z) + PR + rng() * 0.4, z, Math.cos(ang) * out, up, Math.sin(ang) * out, 1) < 0) { n = k; break; }
      }
      // the rest makes the rim
      const rem = removed - n * PVOL;
      if (rem > 0) {
        const r0 = R * 1.05, r1 = R * 1.7, cells = [];
        let sw = 0;
        for (let j = Math.max(1, cj(cz - r1)); j <= Math.min(NZ - 2, cj(cz + r1)); j++) for (let i = Math.max(1, ci(cx - r1)); i <= Math.min(NX - 2, ci(cx + r1)); i++) {
          const d = Math.hypot(X0 + (i + 0.5) * S - cx, Z0 + (j + 0.5) * S - cz);
          if (d < r0 || d > r1) continue;
          const w = 1 - Math.abs(d - (r0 + r1) / 2) / ((r1 - r0) / 2); if (w <= 0) continue;
          cells.push(i + j * NX, w); sw += w;
        }
        for (let t = 0; t < cells.length; t += 2) { const a = cells[t]; H[a] += rem * cells[t + 1] / sw / (S * S); DIST[a] = 1; markT(a % NX, (a / NX) | 0); }
      }
      ev({ t: 'crater', x: cx, z: cz, depth, R });
      unrestChips(cx, cy, cz, R * 1.8);
      // structures standing on this ground may have lost their footing
      let near = false;
      for (let j = Math.max(0, cj(cz - R - 0.5)); j <= Math.min(NZ - 1, cj(cz + R + 0.5)) && !near; j++)
        for (let i = Math.max(0, ci(cx - R - 0.5)); i <= Math.min(NX - 1, ci(cx + R + 0.5)); i++) if (PIN[i + j * NX]) { near = true; break; }
      if (near) restructure(null);
      return removed;
    }

    const radFor = (E, e) => Math.cbrt(Math.max(0, E / e) * VOXV * 0.2387);
    /**
     * Break things around P with energy E (J): crush voxels to dust near the centre, break rock
     * bonds along Voronoi cells, and wood bonds across the grain first. dir: the hit's direction.
     */
    function fracture(P, E, dir, opt) {
      if (E < 30) return;
      opt = opt || {};
      // a hit spends its energy in a volume around it; a blast spreads as 1/d^2 over a voxel's face
      const rf = opt.blast ? (e, t) => Math.sqrt(e * T.blastCoupling * S * S / (4 * Math.PI * t)) : radFor;
      const rcR = rf(E, T.rockCrushE), rbR = rf(E, T.rockBondE);
      const rcW = rf(E, T.woodCrushE), rbW = rf(E, T.woodCrossE), raW = rf(E, T.woodAlongE);
      const rcL = Math.min(2.5, rf(E, T.leafCrushE)), rbL = Math.min(3.2, rf(E, T.leafBondE));
      const Rmax = Math.min(6, Math.max(rbR, rbW * T.grainStretch, rbL) + S);
      const nSeeds = clamp(Math.round(4.19 * rbR ** 3 / VOXV / T.rockChunkVox), 2, 40);
      const seeds = [];
      for (let s = 0; s < nSeeds; s++) {
        let x, y, z; do { x = rng() * 2 - 1; y = rng() * 2 - 1; z = rng() * 2 - 1; } while (x * x + y * y + z * z > 1);
        seeds.push([P.x + x * rbR, P.y + y * rbR, P.z + z * rbR]);
      }
      const seedOf = (x, y, z) => { let bi = 0, bd = 1e9; for (let s = 0; s < seeds.length; s++) { const d = (x - seeds[s][0]) ** 2 + (y - seeds[s][1]) ** 2 + (z - seeds[s][2]) ** 2; if (d < bd) { bd = d; bi = s; } } return bi + 1; };
      const crushPts = []; let crushed = 0, woodBroke = 0, rockBroke = 0, staticChanged = false;
      const src = { x: P.x, y: P.y, z: P.z, E, R: Math.max(rbR, 0.3), dir, noKick: opt.noKick };
      const gvec = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
      // the voxel nearest the hit takes the full energy as wear (a few hammer blows crumble it)
      let nearS = -1, nearD = 1e9, nearB = null, nearBK = -1;
      // ---- static voxels
      const i0 = ci(P.x - Rmax), i1 = ci(P.x + Rmax), j0 = Math.max(0, Math.floor((P.y - Rmax) / S)), j1 = Math.min(NY - 1, Math.floor((P.y + Rmax) / S)), k0 = cj(P.z - Rmax), k1 = cj(P.z + Rmax);
      const region = [], toCrush = [];
      for (let k = Math.max(0, k0); k <= Math.min(NZ - 1, k1); k++) for (let j = j0; j <= j1; j++) for (let i = Math.max(0, i0); i <= Math.min(NX - 1, i1); i++) {
        const id = GRID[gidx(i, j, k)] - 1; if (id < 0) continue;
        const x = X0 + (i + 0.5) * S, y = (j + 0.5) * S, z = Z0 + (k + 0.5) * S;
        const dx = x - P.x, dy = y - P.y, dz = z - P.z, d = Math.sqrt(dx * dx + dy * dy + dz * dz);
        if (d < nearD) { nearD = d; nearS = id; nearB = null; }
        const m = vMat[id];
        if (m === ROCK) {
          if (d < rcR) toCrush.push(id); else if (d < rbR) { vLab[id] = seedOf(x, y, z); region.push(id); }
        } else if (m === WOOD) {
          if (d < rcW) { toCrush.push(id); continue; }
          const gv = gvec[vG[id] > 2 ? 1 : vG[id]], a = Math.abs(dx * gv[0] + dy * gv[1] + dz * gv[2]);
          const cr2 = Math.max(0, d * d - a * a), dw = Math.sqrt((a / T.grainStretch) ** 2 + cr2);
          const cross = dw < rbW, along = d < raW || (cross && rng() < T.splinterCut);
          if (!cross && !along) continue;
          for (let dd = 0; dd < 6; dd++) {
            if (!(vB[id] & (1 << dd))) continue;
            if (AX[dd] === vG[id] ? along : cross) { if (breakBondS(id, dd)) { woodBroke++; staticChanged = true; } }
          }
        } else if (m === LEAF) {
          if (d < rcL) toCrush.push(id);
          else if (d < rbL) for (let dd = 0; dd < 6; dd++) if (breakBondS(id, dd)) staticChanged = true;
        }
      }
      for (const id of region) for (let dd = 0; dd < 6; dd++) {
        if (!(vB[id] & (1 << dd))) continue;
        const n = vAt(vX[id] + DX[dd], vY[id] + DY[dd], vZ[id] + DZ[dd]);
        if (n < 0 || vLab[n] !== vLab[id]) { breakBondS(id, dd); rockBroke++; staticChanged = true; }
      }
      for (const id of region) vLab[id] = 0;
      // ---- bodies
      const pre = bodies.slice(), changedB = new Set();
      for (const b of pre) {
        const dc = Math.hypot(b.p.x - P.x, b.p.y - P.y, b.p.z - P.z);
        if (dc > b.rad + Rmax) continue;
        if (b.kind !== 'vox') continue;
        const R = b.R, bRegion = [];
        for (let k = 0; k < b.n; k++) {
          const v = b.vox[k], x = b.wx[k], y = b.wy[k], z = b.wz[k];
          const dx = x - P.x, dy = y - P.y, dz = z - P.z, d = Math.sqrt(dx * dx + dy * dy + dz * dz);
          if (d > Rmax) continue;
          if (d < nearD) { nearD = d; nearB = b; nearBK = k; nearS = -1; }
          if (v.mat === ROCK) {
            if (d < rcR) { v.crush = true; } else if (d < rbR) { v.lab = seedOf(x, y, z); bRegion.push(k); }
          } else if (v.mat === WOOD) {
            if (d < rcW) { v.crush = true; continue; }
            const g = v.g > 2 ? 1 : v.g, gx = R[g], gy = R[3 + g], gz = R[6 + g];
            const a = Math.abs(dx * gx + dy * gy + dz * gz), dw = Math.sqrt((a / T.grainStretch) ** 2 + Math.max(0, d * d - a * a));
            const cross = dw < rbW, along = d < raW || (cross && rng() < T.splinterCut);
            if (!cross && !along) continue;
            for (let dd = 0; dd < 6; dd++) if ((v.b & (1 << dd)) && (AX[dd] === v.g ? along : cross)) { breakBondB(b, v, dd); woodBroke++; changedB.add(b); }
          } else if (v.mat === LEAF) {
            if (d < rcL) v.crush = true; else if (d < rbL) for (let dd = 0; dd < 6; dd++) if (v.b & (1 << dd)) { breakBondB(b, v, dd); changedB.add(b); }
          }
        }
        for (const k of bRegion) {
          const v = b.vox[k];
          for (let dd = 0; dd < 6; dd++) {
            if (!(v.b & (1 << dd))) continue;
            const n = b.map.get(key(v.ix + DX[dd], v.iy + DY[dd], v.iz + DZ[dd]));
            if (n === undefined || b.vox[n].lab !== v.lab) { breakBondB(b, v, dd); rockBroke++; changedB.add(b); }
          }
        }
        for (const k of bRegion) b.vox[k].lab = 0;
      }
      // wear on the nearest voxel
      if (!opt.noHp && nearD < S * 1.2) {
        if (nearS >= 0) { vHp[nearS] -= E; if (vHp[nearS] <= 0 && toCrush.indexOf(nearS) < 0) toCrush.push(nearS); }
        else if (nearB) { const v = nearB.vox[nearBK]; v.hp -= E; if (v.hp <= 0) v.crush = true; }
      }
      // crush: voxels to chips and dust
      for (const id of toCrush) {
        if (!vAlive[id]) continue;
        const x = X0 + (vX[id] + 0.5) * S, y = (vY[id] + 0.5) * S, z = Z0 + (vZ[id] + 0.5) * S;
        chipsFor(x, y, z, vMat[id], vT[id], P, dir, vG[id]);
        if (crushPts.length < 36) crushPts.push(x, y, z, vMat[id]);
        if (vMat[id] === WOOD && opt.hammer) ev({ t: 'hammerWood', src: vSrc[id] });
        remV(id); crushed++; staticChanged = true;
      }
      for (const b of pre) {
        if (b.kind !== 'vox' || !b.vox.some(v => v.crush)) continue;
        for (let k = 0; k < b.n; k++) {
          const v = b.vox[k]; if (!v.crush) continue;
          const R = b.R, g = v.g > 2 ? 1 : v.g, ax = Math.abs(R[g]) > 0.7 ? 0 : Math.abs(R[3 + g]) > 0.7 ? 1 : 2;
          chipsFor(b.wx[k], b.wy[k], b.wz[k], v.mat, v.t, P, dir, ax);
          if (crushPts.length < 36) crushPts.push(b.wx[k], b.wy[k], b.wz[k], v.mat);
          removeBodyVoxel(b, k); crushed++;
        }
        b.vox = b.vox.filter(v => !v.dead);
        changedB.add(b);
      }
      if (crushed || woodBroke || rockBroke) ev({ t: 'break', x: P.x, y: P.y, z: P.z, crushed, wood: woodBroke, rock: rockBroke, pts: crushPts, E });
      if (staticChanged) { sim.staticVer++; restructure(src); }
      for (const b of changedB) if (bodies.indexOf(b) >= 0) splitBody(b, src);
      // the hit shoves nearby bodies
      if (!opt.noKick) for (const b of pre) {
        if (bodies.indexOf(b) < 0 || b.kind === 'ball') continue;
        let dmin = 1e9;
        for (let k = 0; k < b.n; k++) { const d = Math.hypot(b.wx[k] - P.x, b.wy[k] - P.y, b.wz[k] - P.z); if (d < dmin) dmin = d; }
        if (dmin > Math.max(0.5, rbR * 1.2)) continue;
        const sp = Math.min(14, Math.sqrt(2 * E * 0.06 * Math.exp(-dmin / Math.max(0.3, rbR)) / b.m));
        const d3 = dir || (() => { const dx = b.p.x - P.x, dy = b.p.y - P.y, dz = b.p.z - P.z, l = Math.hypot(dx, dy, dz) || 1; return { x: dx / l, y: dy / l, z: dz / l }; })();
        let rx = P.x - b.p.x, ry = P.y - b.p.y, rz = P.z - b.p.z; const rl = Math.hypot(rx, ry, rz); if (rl > b.rad) { rx *= b.rad / rl; ry *= b.rad / rl; rz *= b.rad / rl; }
        applyImp(b, rx, ry, rz, d3.x * sp * b.m, d3.y * sp * b.m, d3.z * sp * b.m);
        wake(b);
      }
      unrestChips(P.x, P.y, P.z, Rmax + 0.5);
      // wake anything resting near the change
      for (const b of bodies) if (b.asleep && Math.hypot(b.p.x - P.x, b.p.y - P.y, b.p.z - P.z) < b.rad + Rmax + 0.5) wake(b);
      capBodies();
    }
    function capBodies() {
      if (bodies.length <= T.maxBodies) return;
      bodies.sort((a, b) => (a.n - b.n) || (a.born - b.born));
      while (bodies.length > T.maxBodies && bodies[0].n <= 2 && bodies[0].kind === 'vox') {
        const b = bodies.shift();
        for (let k = 0; k < b.n; k++) chipsFor(b.wx[k], b.wy[k], b.wz[k], b.vox[k].mat, b.vox[k].t, b.p, null, b.vox[k].g);
      }
    }

    function explode(P) {
      const E = T.bombEnergy, R = T.blastRadius;
      ev({ t: 'boom', x: P.x, y: P.y, z: P.z });
      const h = hAt(P.x, P.z);
      if (P.y - h < T.craterRadius) {
        const k = 1 - Math.max(0, P.y - h) / (T.craterRadius * 1.2);
        crater(P.x, P.y, P.z, T.craterRadius * (0.5 + 0.5 * k), T.craterDepth * k, T.craterEjectFrac);
      }
      fracture(P, E, null, { noKick: true, noHp: true, blast: true });
      for (let i = 0; i < np; i++) {
        const dx = px[i] - P.x, dy = py[i] - P.y, dz = pz[i] - P.z, d = Math.hypot(dx, dy, dz);
        if (d > R || d < 1e-4) continue;
        const k = T.blastParticleKick * (1 - d / R) ** 2;
        pvx[i] += dx / d * k; pvy[i] += dy / d * k + k * 0.35; pvz[i] += dz / d * k; pStill[i] = 0;
      }
      for (const b of bodies) {
        let dmin = 1e9, kk = 0;
        for (let k = 0; k < b.n; k++) { const d = Math.hypot(b.wx[k] - P.x, b.wy[k] - P.y, b.wz[k] - P.z); if (d < dmin) { dmin = d; kk = k; } }
        if (dmin > R) continue;
        const dv = T.blastKick * (1 - dmin / R) ** 2 / Math.cbrt(Math.max(1, b.m / 40));
        const dx = b.p.x - P.x, dy = b.p.y - P.y, dz = b.p.z - P.z, l = Math.hypot(dx, dy, dz) || 1;
        applyImp(b, b.wx[kk] - b.p.x, b.wy[kk] - b.p.y, b.wz[kk] - b.p.z, dx / l * dv * b.m, (dy / l + 0.3) * dv * b.m, dz / l * dv * b.m);
        wake(b);
      }
      for (let i = 0; i < nch; i++) {
        const dx = chP[i * 3] - P.x, dy = chP[i * 3 + 1] - P.y, dz = chP[i * 3 + 2] - P.z, d = Math.hypot(dx, dy, dz);
        if (d > R || d < 1e-4) continue;
        const k = T.blastParticleKick * (1 - d / R); chRest[i] = 0;
        chV[i * 3] += dx / d * k; chV[i * 3 + 1] += dy / d * k + k * 0.4; chV[i * 3 + 2] += dz / d * k;
      }
    }

    // ============================================================================= raycast
    /** Nearest hit along a ray: static voxel, body sphere or terrain. */
    function raycast(o, d, maxT) {
      let bestT = maxT, kind = null, id = -1, body = null, nx = 0, ny = 1, nz = 0;
      // voxels (Amanatides-Woo DDA)
      let ix = ci(o.x), iy = Math.floor(o.y / S), iz = cj(o.z);
      const sx = d.x > 0 ? 1 : -1, sy = d.y > 0 ? 1 : -1, sz = d.z > 0 ? 1 : -1;
      const tdx = Math.abs(S / (d.x || 1e-9)), tdy = Math.abs(S / (d.y || 1e-9)), tdz = Math.abs(S / (d.z || 1e-9));
      let tmx = ((d.x > 0 ? X0 + (ix + 1) * S : X0 + ix * S) - o.x) / (d.x || 1e-9);
      let tmy = ((d.y > 0 ? (iy + 1) * S : iy * S) - o.y) / (d.y || 1e-9);
      let tmz = ((d.z > 0 ? Z0 + (iz + 1) * S : Z0 + iz * S) - o.z) / (d.z || 1e-9);
      let t = 0, lastAx = 1;
      for (let s = 0; s < 400 && t < bestT; s++) {
        const v = vAt(ix, iy, iz);
        if (v >= 0) { bestT = t; kind = 'static'; id = v; nx = lastAx === 0 ? -sx : 0; ny = lastAx === 1 ? -sy : 0; nz = lastAx === 2 ? -sz : 0; break; }
        if (tmx < tmy && tmx < tmz) { ix += sx; t = tmx; tmx += tdx; lastAx = 0; }
        else if (tmy < tmz) { iy += sy; t = tmy; tmy += tdy; lastAx = 1; }
        else { iz += sz; t = tmz; tmz += tdz; lastAx = 2; }
      }
      // bodies
      for (const b of bodies) {
        const cx = b.p.x - o.x, cy = b.p.y - o.y, cz = b.p.z - o.z, tc = cx * d.x + cy * d.y + cz * d.z;
        const dd = cx * cx + cy * cy + cz * cz - tc * tc;
        if (dd > b.rad * b.rad || tc + b.rad < 0) continue;
        for (let k = 0; k < b.n; k++) {
          const ex = b.wx[k] - o.x, ey = b.wy[k] - o.y, ez = b.wz[k] - o.z, te = ex * d.x + ey * d.y + ez * d.z;
          const q = ex * ex + ey * ey + ez * ez - te * te, rr = b.r * b.r;
          if (q > rr) continue;
          const th = te - Math.sqrt(rr - q);
          if (th > 0 && th < bestT) { bestT = th; kind = 'body'; body = b; id = k; const l = b.r; nx = (o.x + d.x * th - b.wx[k]) / l; ny = (o.y + d.y * th - b.wy[k]) / l; nz = (o.z + d.z * th - b.wz[k]) / l; }
        }
      }
      // terrain
      let prev = 0;
      for (let tt = 0.05; tt < bestT; tt += 0.1) {
        if (o.y + d.y * tt < hAt(o.x + d.x * tt, o.z + d.z * tt)) {
          let lo = prev, hi = tt;
          for (let r = 0; r < 8; r++) { const m = (lo + hi) / 2; if (o.y + d.y * m < hAt(o.x + d.x * m, o.z + d.z * m)) hi = m; else lo = m; }
          bestT = hi; kind = 'terrain'; const n = normalAt(o.x + d.x * hi, o.z + d.z * hi); nx = n.x; ny = n.y; nz = n.z; break;
        }
        prev = tt;
      }
      return { t: bestT, kind, id, body, x: o.x + d.x * bestT, y: o.y + d.y * bestT, z: o.z + d.z * bestT, nx, ny, nz };
    }

    // =========================================================================== world build
    function buildWorld() {
      H.fill(GROUND); BED.fill(0.12); WET.fill(0); DIST.fill(0); PIN.fill(0);
      GRID.fill(0); vAlive.fill(0); vB.fill(0); vN = 0; vCount = 0; vFree = [];
      bodies = []; np = 0; nch = 0; nextId = 1;
      // value noise for gentle ground roll
      const nz = []; for (let k = 0; k < 41 * 41; k++) nz.push(rng());
      const noise = (x, z) => {
        const fx = clamp((x - X0) / 1.0, 0, 39.999), fz = clamp((z - Z0) / 1.0, 0, 39.999), i = fx | 0, j = fz | 0, tx = fx - i, tz = fz - j;
        const s = t => t * t * (3 - 2 * t), a = nz[i + j * 41], b = nz[i + 1 + j * 41], c = nz[i + (j + 1) * 41], e = nz[i + 1 + (j + 1) * 41];
        return (a * (1 - s(tx)) + b * s(tx)) * (1 - s(tz)) + (c * (1 - s(tx)) + e * s(tx)) * s(tz);
      };
      for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
        const x = X0 + (i + 0.5) * S, z = Z0 + (j + 0.5) * S, a = i + j * NX;
        let h = GROUND + (noise(x, z) - 0.5) * 0.18;
        const dh = Math.hypot(x - HILL.x, z - HILL.z);
        if (dh < HILL.r) h += HILL.h * (0.5 + 0.5 * Math.cos(Math.PI * dh / HILL.r)) * (0.9 + 0.2 * noise(x * 1.7, z * 1.7));
        const e = Math.hypot((x - POND.x) / POND.rx, (z - POND.z) / POND.rz);
        if (e < 1) h = Math.min(h, GROUND - 1.75 * Math.pow(0.5 + 0.5 * Math.cos(Math.PI * e), 0.6) + 0.05);
        h += 0.32 * Math.exp(-(((e - 1.12) / 0.16) ** 2)); // the bank
        if (i < 2 || j < 2 || i >= NX - 2 || j >= NZ - 2) h = GROUND;
        H[a] = h;
        if (e < 1.05) WET[a] = 1;
      }
      for (let r = 0; r < 300; r++) relax();
      // footings: flat ground under the cabin, the tower and the trees
      const flat = (cx, cz, hw, hd) => { for (let j = cj(cz - hd); j <= cj(cz + hd); j++) for (let i = ci(cx - hw); i <= ci(cx + hw); i++) H[i + j * NX] = GROUND; };
      flat(CABIN.x, CABIN.z, 3.2, 2.7); flat(TOWER.x, TOWER.z, 2.2, 2.2); for (const t of TREES) flat(t.x, t.z, 0.6, 0.6);
      DIST.fill(0);
      buildCabin(); buildTower(); for (const t of TREES) buildTree(t.x, t.z);
      bondAllStatic(); recomputePin();
      for (let r = 0; r < 60; r++) relax();
      DIST.fill(0);
      // the pond: water on a lattice at rest density
      for (let z = POND.z - POND.rz * 1.2; z <= POND.z + POND.rz * 1.2; z += PD) for (let x = POND.x - POND.rx * 1.2; x <= POND.x + POND.rx * 1.2; x += PD) {
        const h = hAt(x, z);
        if (Math.hypot((x - POND.x) / POND.rx, (z - POND.z) / POND.rz) > 0.97) continue;
        for (let y = h + PR + 0.02; y < POND.level; y += PD) addP(x + (rng() - 0.5) * 0.01, y, z + (rng() - 0.5) * 0.01, 0, 0, 0, 0);
      }
      restructure(null);
      bodies = []; // stray leaves at the canopy's edge: not part of the yard
      sim.staticVer++; tDirty.on = true; tDirty.i0 = 0; tDirty.j0 = 0; tDirty.i1 = NX - 1; tDirty.j1 = NZ - 1;
    }
    function buildCabin() {
      const Lx = 20, Lz = 16, ix0 = ci(CABIN.x) - Lx / 2, iz0 = cj(CABIN.z) - Lz / 2, y0 = 7;
      const logTint = [];
      for (let c = 0; c < 12; c++) logTint.push(0.86 + rng() * 0.2);
      const doorX0 = ix0 + 8, doorX1 = ix0 + 11, front = iz0 + Lz - 1;
      const hole = (x, y, z) => (z === front && x >= doorX0 && x <= doorX1 && y >= 8 && y <= 15)
        || (z === front && x >= ix0 + 2 && x <= ix0 + 4 && y >= 11 && y <= 13)
        || ((x === ix0 || x === ix0 + Lx - 1) && z >= iz0 + 6 && z <= iz0 + 9 && y >= 11 && y <= 13);
      for (let y = y0; y <= 16; y++) {
        const c = (y - y0) >> 1, upper = (y - y0) & 1, t = logTint[c] * (upper ? 1.0 : 0.8);
        const sides = () => { const ext = c % 2 === 1; for (let z = ext ? iz0 - 1 : iz0; z <= (ext ? iz0 + Lz : iz0 + Lz - 1); z++) for (const x of [ix0, ix0 + Lx - 1]) if (!hole(x, y, z)) addV(x, y, z, WOOD, 2, t * (z < iz0 || z >= iz0 + Lz ? 1.12 : 1), SRC.CABIN); };
        const fronts = () => { const ext = c % 2 === 0; for (let x = ext ? ix0 - 1 : ix0; x <= (ext ? ix0 + Lx : ix0 + Lx - 1); x++) for (const z of [iz0, iz0 + Lz - 1]) if (!hole(x, y, z)) addV(x, y, z, WOOD, 0, t * (x < ix0 || x >= ix0 + Lx ? 1.12 : 1), SRC.CABIN); };
        if (c % 2 === 0) { fronts(); sides(); } else { sides(); fronts(); }
      }
      // gables (logs along z) and the roof (boards running down the slope)
      for (let k = 0; ; k++) {
        const za = iz0 + 1 + k, zb = iz0 + Lz - 2 - k; if (za > zb) break;
        for (let z = za; z <= zb; z++) for (const x of [ix0, ix0 + Lx - 1]) addV(x, 17 + k, z, WOOD, 2, 0.8 + ((17 + k) & 1) * 0.15, SRC.CABIN);
      }
      for (let k = 0; ; k++) {
        const zf = iz0 + Lz - k, zb = iz0 - 1 + k; if (zf < zb) break;
        for (let x = ix0 - 2; x <= ix0 + Lx + 1; x++) {
          const t = 0.62 + ((x >> 1) & 1) * 0.08 + rng() * 0.04;
          for (const z of zf === zb ? [zf] : [zf, zb]) { addV(x, 16 + k, z, WOOD, 2, t, SRC.CABIN); addV(x, 17 + k, z, WOOD, 2, t * 0.92, SRC.CABIN); }
        }
      }
    }
    function buildTower() {
      const cx = ci(TOWER.x), cz = cj(TOWER.z), Ro = 7.0, Ri = 4.7, y0 = 6, y1 = 41;
      const blockT = new Map();
      for (let y = y0; y <= y1 + 2; y++) for (let dz = -8; dz < 8; dz++) for (let dx = -8; dx < 8; dx++) {
        const rx = dx + 0.5, rz = dz + 0.5, r = Math.hypot(rx, rz);
        if (r >= Ro || r < Ri) continue;
        const ang = Math.atan2(rz, rx);
        if (y > y1) { if (r < Ro - 1.3 || (Math.floor((ang + Math.PI) / (2 * Math.PI) * 16) & 1)) continue; }
        if (dz > 0 && Math.abs(rx) < 2.1 && y >= 8 && y <= 15) continue; // door
        if ((y >= 22 && y <= 25) || (y >= 32 && y <= 35)) { // arrow slits
          if ((Math.abs(rx) < 0.6 && Math.abs(rz) > 3) || (Math.abs(rz) < 0.6 && Math.abs(rx) > 3)) continue;
        }
        const course = y >> 1, bi = Math.floor(((ang + Math.PI) * Ro) / (3 * S) + (course & 1) * 0.5);
        const kb = course * 1000 + bi;
        if (!blockT.has(kb)) blockT.set(kb, 0.8 + rng() * 0.28);
        const edge = (y & 1) === 1 ? 0.93 : 1;
        addV(cx + dx, y, cz + dz, ROCK, 3, blockT.get(kb) * edge, SRC.TOWER);
      }
      for (let dz = -6; dz < 6; dz++) for (let dx = -6; dx < 6; dx++) { // timber floor
        if (Math.hypot(dx + 0.5, dz + 0.5) < Ri + 0.4) addV(cx + dx, 27, cz + dz, WOOD, 0, 0.75 + ((dz & 1) ? 0.1 : 0), SRC.TOWER);
      }
    }
    function buildTree(x, z) {
      const cx = ci(x), cz = cj(z), y0 = 7, top = y0 + 19;
      for (let y = y0; y <= top; y++) for (let a = 0; a < 2; a++) for (let b = 0; b < 2; b++) addV(cx + a, y, cz + b, WOOD, 1, 0.55 + rng() * 0.08, SRC.TREE);
      const R = 5.3;
      for (let dy = -4; dy <= 6; dy++) for (let dz = -6; dz <= 6; dz++) for (let dx = -6; dx <= 6; dx++) {
        const ex = dx - 0.5, ez = dz - 0.5, ey = dy * 1.15;
        const d = Math.hypot(ex, ey, ez);
        if (d > R + (rng() - 0.5) * 1.2) continue;
        addV(cx + dx, top + dy, cz + dz, LEAF, 3, 0.8 + rng() * 0.35, SRC.TREE);
      }
    }

    // ================================================================================ tools
    sim.hammer = (o, d) => {
      const hit = raycast(o, d, T.reach);
      if (!hit.kind) return null;
      const P = { x: hit.x + d.x * 0.06, y: hit.y + d.y * 0.06, z: hit.z + d.z * 0.06 };
      if (hit.kind === 'terrain') {
        crater(hit.x, hit.y, hit.z, 0.4, 0.16, 0.7);
        splashAt(hit.x, hit.y, hit.z, 0.8, 3);
        ev({ t: 'thud', x: hit.x, y: hit.y, z: hit.z });
      } else {
        fracture(P, T.hammerEnergy, d, { hammer: true });
        ev({ t: 'thud', x: hit.x, y: hit.y, z: hit.z, rock: hit.kind === 'static' ? vMat[hit.id] === ROCK : (hit.body && hit.body.vox[hit.id] && hit.body.vox[hit.id].mat === ROCK) });
      }
      return hit;
    };
    sim.fireBall = (o, d, v0) => {
      const b = newBody('ball'); b.r = T.cannonRadius;
      b.vox.push({ ix: 0, iy: 0, iz: 0, lx: 0, ly: 0, lz: 0, mat: IRON, hp: 1e12, b: 0, g: 3, t: 1 });
      massProps(b, false);
      b.p = { x: o.x + d.x * 0.9, y: o.y + d.y * 0.9, z: o.z + d.z * 0.9 };
      b.v = { x: d.x * T.cannonSpeed + v0.x, y: d.y * T.cannonSpeed + v0.y, z: d.z * T.cannonSpeed + v0.z };
      spheresWorld(b); bodies.push(b);
      const balls = bodies.filter(x => x.kind === 'ball');
      if (balls.length > 30) bodies.splice(bodies.indexOf(balls[0]), 1);
      ev({ t: 'cannon' });
    };
    sim.throwBomb = (o, d, v0) => {
      const b = newBody('bomb'); b.r = 0.16; b.fuse = T.bombFuse;
      b.vox.push({ ix: 0, iy: 0, iz: 0, lx: 0, ly: 0, lz: 0, mat: IRON, hp: 1e12, b: 0, g: 3, t: 1 });
      massProps(b, false);
      b.p = { x: o.x + d.x * 0.6, y: o.y + d.y * 0.6 - 0.1, z: o.z + d.z * 0.6 };
      b.v = { x: d.x * T.bombThrow + v0.x, y: d.y * T.bombThrow + 2.5 + v0.y, z: d.z * T.bombThrow + v0.z };
      b.w = { x: (rng() - 0.5) * 6, y: (rng() - 0.5) * 6, z: (rng() - 0.5) * 6 };
      spheresWorld(b); bodies.push(b);
      ev({ t: 'throw' });
    };
    sim.pour = (phase, o, d) => {
      const n = T.pourRate;
      for (let k = 0; k < n; k++) {
        const jx = (rng() - 0.5) * 0.22, jy = (rng() - 0.5) * 0.22, jz = (rng() - 0.5) * 0.22;
        const x = o.x + d.x * 1.1 + jx, y = o.y + d.y * 1.1 - 0.25 + jy, z = o.z + d.z * 1.1 + jz;
        if (vAt(ci(x), Math.floor(y / S), cj(z)) >= 0 || y < hAt(x, z) + PR) continue;
        const sp = T.pourSpeed * (0.9 + rng() * 0.2);
        if (addP(x, y, z, d.x * sp + jx, d.y * sp + jy, d.z * sp + jz, phase) < 0) return false;
      }
      return true;
    };
    function spawnBody(src, build, P, yaw) {
      const b = newBody('vox'); b.src = src;
      build(b);
      bondAllBody(b);
      const half = yaw / 2; b.q = [0, Math.sin(half), 0, Math.cos(half)];
      massProps(b, false);
      b.p = { x: P.x, y: P.y, z: P.z };
      spheresWorld(b);
      // lift it clear of anything it would start inside
      for (let lift = 0; lift < 40; lift++) {
        let bad = false;
        for (let k = 0; k < b.n && !bad; k++) if (sphereVsStatic(b.wx[k], b.wy[k], b.wz[k], b.r * 0.9) || b.wy[k] - b.r < hAt(b.wx[k], b.wz[k])) bad = true;
        if (!bad) break;
        b.p.y += 0.15; spheresWorld(b);
      }
      bodies.push(b); capBodies();
      return b;
    }
    sim.spawnLog = (P, yaw) => {
      const L = T.logLength;
      spawnBody(SRC.LOG, b => {
        const t = 0.85 + rng() * 0.15;
        for (let i = 0; i < L; i++) for (let j = 0; j < 2; j++) for (let k = 0; k < 2; k++) b.vox.push({ ix: i, iy: j, iz: k, lx: 0, ly: 0, lz: 0, mat: WOOD, hp: T.woodCrushE, b: 0, g: 0, t: t * (j ? 1 : 0.85) });
      }, P, yaw);
      ev({ t: 'drop' });
    };
    sim.spawnBoulder = (P, yaw) => {
      const n = T.boulderSize, c = (n - 1) / 2;
      spawnBody(SRC.BOULDER, b => {
        for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) for (let k = 0; k < n; k++) {
          const d = Math.hypot(i - c, (j - c) * 1.15, k - c);
          if (d > c + 0.55 - rng() * 0.5) continue;
          b.vox.push({ ix: i, iy: j, iz: k, lx: 0, ly: 0, lz: 0, mat: ROCK, hp: T.rockCrushE, b: 0, g: 3, t: 0.78 + rng() * 0.28 });
        }
      }, P, yaw);
      ev({ t: 'drop' });
    };

    // ================================================================================= step
    let breachCount = 0;
    sim.step = (dt) => {
      sim.stepN++;
      for (const b of bodies) if (b.kind === 'bomb') { b.fuse -= dt; if (b.fuse <= 0) b.dead = true; }
      const booms = bodies.filter(b => b.dead && b.kind === 'bomb');
      if (booms.length) { bodies = bodies.filter(b => !b.dead); for (const b of booms) explode({ ...b.p }); }
      stepBodies(dt);
      stepParticles(dt);
      if (relax() > 0) {}
      if (wakeR.on) {
        for (const b of bodies) if (b.asleep && b.p.x + b.rad > wakeR.x0 - 0.3 && b.p.x - b.rad < wakeR.x1 + 0.3 && b.p.z + b.rad > wakeR.z0 - 0.3 && b.p.z - b.rad < wakeR.z1 + 0.3) wake(b);
        for (let i = 0; i < nch; i++) if (chRest[i] && chP[i * 3] > wakeR.x0 - 0.3 && chP[i * 3] < wakeR.x1 + 0.3 && chP[i * 3 + 2] > wakeR.z0 - 0.3 && chP[i * 3 + 2] < wakeR.z1 + 0.3) chRest[i] = 0;
        wakeR.on = false;
      }
      stepChips(dt);
      if (sim.stepN % 10 === 0) {
        const k = T.dryRate * dt * 10;
        for (let a = 0; a < WET.length; a++) if (WET[a] > 0) WET[a] = Math.max(0, WET[a] - k);
      }
      if (sim.stepN % 30 === 0) {
        let out = 0;
        for (let i = 0; i < np; i++) if (!ph[i]) {
          const e = Math.hypot((px[i] - POND.x) / POND.rx, (pz[i] - POND.z) / POND.rz);
          if (e > 1.45 && py[i] - hAt(px[i], pz[i]) < 0.5) out++;
        }
        if (out > 120) { breachCount++; if (breachCount === 1) ev({ t: 'breach' }); } // a splash spills about 60 grains, a breached bank 250 or more
        for (const b of bodies) {
          if (b.kind !== 'vox' || b.n < 4) continue;
          const sp = Math.hypot(b.v.x, b.v.y, b.v.z), mat = b.vox[0].mat;
          if (mat === WOOD && b.subAvg > 0.15 && b.subAvg < 0.95 && sp < 1.2) ev({ t: 'float' });
          if (mat === ROCK && b.subAvg > 0.45 && (b.asleep || sp < 0.3)) ev({ t: 'sink' });
        }
      }
    };

    // ============================================================================ undo, reset
    sim.snapshot = () => ({
      vN, vFree: vFree.slice(), vX: vX.slice(0, vN), vY: vY.slice(0, vN), vZ: vZ.slice(0, vN), vMat: vMat.slice(0, vN), vB: vB.slice(0, vN), vG: vG.slice(0, vN),
      vSrc: vSrc.slice(0, vN), vAlive: vAlive.slice(0, vN), vHp: vHp.slice(0, vN), vT: vT.slice(0, vN),
      H: H.slice(), WET: WET.slice(), DIST: DIST.slice(), np,
      P: [px, py, pz, ox, oy, oz, pvx, pvy, pvz, pSed].map(a => a.slice(0, np)), ph: ph.slice(0, np),
      bodies: bodies.map(b => ({ ...b, vox: b.vox.map(v => ({ ...v })), map: null, q: b.q.slice(), p: { ...b.p }, v: { ...b.v }, w: { ...b.w }, comL: { ...b.comL }, R: b.R.slice(), Ii: b.Ii.slice(), Iw: b.Iw.slice() })),
      nextId,
    });
    sim.restore = s => {
      vN = s.vN; vFree = s.vFree.slice();
      vX.set(s.vX); vY.set(s.vY); vZ.set(s.vZ); vMat.set(s.vMat); vB.set(s.vB); vG.set(s.vG); vSrc.set(s.vSrc); vAlive.fill(0); vAlive.set(s.vAlive); vHp.set(s.vHp); vT.set(s.vT);
      GRID.fill(0); vCount = 0;
      for (let id = 0; id < vN; id++) if (vAlive[id]) { GRID[gidx(vX[id], vY[id], vZ[id])] = id + 1; vCount++; }
      H.set(s.H); WET.set(s.WET); DIST.set(s.DIST); np = s.np;
      [px, py, pz, ox, oy, oz, pvx, pvy, pvz, pSed].forEach((a, k) => a.set(s.P[k])); ph.set(s.ph); pStill.fill(0, 0, np);
      bodies = s.bodies.map(b => { const c = { ...b, vox: b.vox.map(v => ({ ...v })), map: new Map(), q: b.q.slice(), p: { ...b.p }, v: { ...b.v }, w: { ...b.w }, comL: { ...b.comL }, R: b.R.slice(), Ii: b.Ii.slice(), Iw: b.Iw.slice() }; massProps(c, false); c.p = { ...b.p }; spheresWorld(c); return c; });
      nextId = s.nextId; nch = 0;
      recomputePin(); sim.staticVer++;
      tDirty.on = true; tDirty.i0 = 0; tDirty.j0 = 0; tDirty.i1 = NX - 1; tDirty.j1 = NZ - 1;
    };
    sim.reset = () => { buildWorld(); breachCount = 0; sim.events.length = 0; };

    // ============================================================= what the renderer reads
    sim.terrain = { H, WET, DIST, BED, dirty: tDirty };
    sim.statics = () => ({ vN, vX, vY, vZ, vMat, vG, vT, vAlive, count: vCount });
    sim.particles = () => ({ np, px, py, pz, pvx, pvy, pvz, ph, pSed });
    sim.chips = () => ({ n: nch, P: chP, A: chA, S: chS, M: chM, T: chT, L: chL });
    sim.hAt = hAt; sim.vAt = vAt; sim.raycast = raycast; sim.explode = explode; sim.fracture = fracture;
    sim.stats = () => ({ voxels: vCount, bodies: bodies.length, awake: bodies.filter(b => !b.asleep).length, particles: np, chips: nch, contacts: nc });
    return sim;
  }
  window.createSim = createSim;
})();
