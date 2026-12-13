// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does the starting point feel good: waking on your plot, felling a tree, cutting logs and snapping up a wall and a hearth before the first rain comes in?
// Date: 2026-12-13
//
// Water and dirt, carried over from Rubble Yard. Water is Position Based Fluids (Macklin and
// Muller 2013: poly6 density, spiky gradient, the constraint clamped at >= 0, XSPH viscosity).
// Dirt has two forms that hand volume to each other without a jump. Still dirt on the ground is a
// heightfield that slumps past its angle of repose; moving dirt is grains (the same particles in a
// friction phase). A grain that comes to rest on the ground sinks into it over a few frames while
// the ground rises by exactly its volume; one that comes to rest on a solid or on other grains
// stays as that same grain, frozen, until its support moves or goes or something knocks it. Ground
// too steep to hold spills off as grains, and solids moving into the dirt push it aside: slowly,
// into a rim; fast, as a spray, losing the momentum they give it. Everything touches any convex
// solid the room hands over each step, and pushes it back.
(function () {
  'use strict';
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);

  /**
   * room: { x0, z0, x1, z1, top }. T: the live tuning values. rng: the seeded random.
   * Returns the grains object; index.html reads its arrays to draw.
   */
  function createGrains(T, rng, room) {
    const PD = T.particleSpacing, PR = PD * 0.5, PH = PD * 2, PH2 = PH * PH, PVOL = PD * PD * PD;
    const K6 = 315 / (64 * Math.PI * Math.pow(PH, 9)), KS = 45 / (Math.PI * Math.pow(PH, 6));
    const MAXP = 15000, MAXN = 48;
    const X0 = room.x0, Z0 = room.z0, X1 = room.x1, Z1 = room.z1, TOP = room.top;
    const GX = Math.ceil((X1 - X0) / PH), GY = Math.ceil(TOP / PH), GZ = Math.ceil((Z1 - Z0) / PH), GN = GX * GY * GZ;
    // dirt heightfield
    const S = T.dirtCell, NX = Math.round((X1 - X0) / S), NZ = Math.round((Z1 - Z0) / S);
    const H = new Float32Array(NX * NZ), WET = new Float32Array(NX * NZ);
    // FIX: the part of each column that is turf, packed and held by roots: it never slumps, is never pushed
    // aside, and only the spade loosens it (loosen). The ground starts as a layer soilDepth thick, all of it fixed.
    const FIX = new Float32Array(NX * NZ); { const D = T.soilDepth || 0; H.fill(D); FIX.fill(D); }
    const free = a => H[a] > FIX[a] ? H[a] - FIX[a] : 0;
    let hDirty = true, hVersion = 0;

    const px = new Float32Array(MAXP), py = new Float32Array(MAXP), pz = new Float32Array(MAXP);
    const ox = new Float32Array(MAXP), oy = new Float32Array(MAXP), oz = new Float32Array(MAXP);
    const pvx = new Float32Array(MAXP), pvy = new Float32Array(MAXP), pvz = new Float32Array(MAXP);
    const ph = new Uint8Array(MAXP), pStill = new Uint16Array(MAXP);
    // a dirt grain's state: 0 moving, 1 sinking into the ground (mT counts its frames), 2 at rest
    const st = new Uint8Array(MAXP), mT = new Uint8Array(MAXP), touch = new Uint8Array(MAXP); // mT/dirtSinkSteps is how far a sinking grain has gone under
    const sq = new Uint8Array(MAXP); // a grain pinned between the ground and a solid's underside: pressed into the ground, never lifting the solid
    const look = new Uint16Array(MAXP); let lookN = 0; // each grain's own turn, for drawing: kept as grains are added and removed
    const AV = new Float32Array(NX * NZ); // volume shed off too-steep ground, waiting to leave as a grain
    // columns a solid stands in. Under it (its outline at the cell's centre): no dirt goes in or slumps
    // out. Within a cell of its outline (occ): dirt may lie against its sides, but the collider there
    // is held down to the solid's underside (capC), so dirt never lifts it
    const botN = new Float32Array(NX * NZ), occ = new Int32Array(NX * NZ), under = new Int32Array(NX * NZ), pit = new Int32Array(NX * NZ), pitSeen = new Int32Array(NX * NZ), pitMem = new Float32Array(NX * NZ), capC = new Float32Array(NX * NZ); let occStamp = 1, occSig = 0;
    // dirt lying on top of a solid that stands in the dirt, so dirt can bury a solid: CV thick on the
    // solid's top TP. HS is the solid holding it (its index in this step's list); topN, hsN are this step's
    const CV = new Float32Array(NX * NZ), TP = new Float32Array(NX * NZ), HS = new Int32Array(NX * NZ), topN = new Float32Array(NX * NZ), hsN = new Int32Array(NX * NZ);
    const N8 = [1, -1, NX, -NX, NX + 1, NX - 1, 1 - NX, -1 - NX];
    // cells around a cell, nearest first: dirt bound for a cell a solid stands in goes to the nearest free one
    const RING = []; for (let dj = -16; dj <= 16; dj++) for (let di = -16; di <= 16; di++) if (di * di + dj * dj <= 256 && (di || dj)) RING.push([di, dj, di * di + dj * dj]);
    RING.sort((a, b) => a[2] - b[2]);
    const bSd = new Float32Array(MAXP), bNx = new Float32Array(MAXP), bNy = new Float32Array(MAXP), bNz = new Float32Array(MAXP); // the nearest solid's face: distance, normal
    const rhoI = new Float32Array(MAXP); // each water particle's density as a share of water's, from the last pass
    const lam = new Float32Array(MAXP), dpx = new Float32Array(MAXP), dpy = new Float32Array(MAXP), dpz = new Float32Array(MAXP);
    const nb = new Int32Array(MAXP * MAXN), nbc = new Uint8Array(MAXP), pCellOf = new Int32Array(MAXP);
    const pStart = new Int32Array(GN + 1), pOrd = new Int32Array(MAXP), pFill = new Int32Array(GN);
    const colTop = new Float32Array(NX * NZ), colSt = new Int32Array(NX * NZ), colN = new Uint16Array(NX * NZ); let colStamp = 0; // colN: standing water particles in the column
    let np = 0;
    const poly6 = r2 => { const d = PH2 - r2; return d > 0 ? K6 * d * d * d : 0; };
    let rho0 = 0, gradScale = 0;
    {
      for (let k = -3; k <= 3; k++) for (let j = -3; j <= 3; j++) for (let i = -3; i <= 3; i++) rho0 += poly6((i * i + j * j + k * k) * PD * PD);
      for (let k = -3; k <= 3; k++) for (let j = -3; j <= 3; j++) for (let i = -3; i <= 3; i++) {
        const r = Math.sqrt(i * i + j * j + k * k) * PD; if (r <= 0 || r >= PH) continue;
        const g = KS * (PH - r) * (PH - r) / rho0; gradScale += g * g;
      }
    }
    // A wall as water: the density a particle d from a flat wall would feel from a lattice of water mirrored
    // behind it (WD), and the push of that phantom water along the wall's normal (WG). Without it a particle
    // by the floor or a wall misses half its neighbours and packs in until it feels full: the water squashes
    // under its own weight, a quarter of its height, and bounces back like a jelly.
    const WN = 64, WD = new Float32Array(WN + 1), WG = new Float32Array(WN + 1);
    for (let q = 0; q <= WN; q++) {
      const d = q / WN * PH; let D = 0, Gs = 0;
      for (let k = 0; k < 3; k++) for (let j = -3; j <= 3; j++) for (let i = -3; i <= 3; i++) {
        const dn = d + PR + k * PD, r2 = dn * dn + (i * i + j * j) * PD * PD; if (r2 >= PH2) continue;
        const r = Math.sqrt(r2); D += poly6(r2); Gs += KS * (PH - r) * (PH - r) * dn / r;
      }
      WD[q] = D; WG[q] = Gs;
    }
    // cohesion (Akinci, Akinci and Teschner 2013): neighbours pull together across the kernel's outer half and
    // push apart close in, so water holds together as a body, a stream or a puddle, without knotting into clumps;
    // scaled so its strongest pull is 1
    const cohRaw = r => r <= PH * 0.5 ? 2 * (PH - r) ** 3 * r ** 3 - PH ** 6 / 64 : r < PH ? (PH - r) ** 3 * r ** 3 : 0, cohMax = cohRaw(PH * 0.5);
    const cohK = r => cohRaw(r) / cohMax;
    const wTab = (T, d) => { const f = clamp(d / PH, 0, 1) * WN, i = Math.min(WN - 1, f | 0), t = f - i; return T[i] * (1 - t) + T[i + 1] * t; };

    // ---- dirt heightfield ----
    const ci = x => Math.floor((x - X0) / S), cj = z => Math.floor((z - Z0) / S);
    function hAt(x, z) {
      let fx = (x - X0) / S - 0.5, fz = (z - Z0) / S - 0.5;
      fx = clamp(fx, 0, NX - 1.001); fz = clamp(fz, 0, NZ - 1.001);
      const i = fx | 0, j = fz | 0, tx = fx - i, tz = fz - j, a = i + j * NX;
      return (H[a] * (1 - tx) + H[a + 1] * tx) * (1 - tz) + (H[a + NX] * (1 - tx) + H[a + NX + 1] * tx) * tz;
    }
    const isU = a => under[a] === occStamp;
    /** The dirt's top over cell a: on the solid standing there (the solid's top plus the dirt on it), or the ground. */
    const lvl = a => under[a] === occStamp ? TP[a] + CV[a] : H[a];
    /**
     * How high grain i rests above what it lies on: the blended level, its own cell's, or the top of a solid
     * in a cell beside it that it overhangs (a turned solid's edge leaves cells it covers outside its column).
     */
    function restGap(i) {
      const y = py[i] - PR, i0 = clamp(ci(px[i]), 0, NX - 1), j0 = clamp(cj(pz[i]), 0, NZ - 1);
      let g = Math.max(lvlAt(px[i], pz[i]), lvl(i0 + j0 * NX));
      for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) {
        const ii = i0 + di, jj = j0 + dj; if (ii < 0 || jj < 0 || ii >= NX || jj >= NZ) continue;
        const b = ii + jj * NX; if (under[b] !== occStamp) continue;
        const t = TP[b] + CV[b]; if (t <= y + PR * 0.5 && t > g) g = t;
      }
      return y - g;
    }
    /** The dirt a cell can give: what lies on its solid, or its ground when no solid stands on it. */
    const own = a => under[a] === occStamp ? CV[a] : free(a);
    const give = (a, v) => { if (under[a] === occStamp) { CV[a] += v; cvSet.add(a); } else H[a] += v; };
    /** The surface drawn over cell a, and its thickness: the dirt burying a solid, or the ground. */
    const surf = a => under[a] === occStamp && CV[a] > 0 ? TP[a] + CV[a] : H[a];
    const thick = a => under[a] === occStamp && CV[a] > 0 ? CV[a] : H[a];
    /**
     * The height the dirt is drawn at. In a column a solid stands in with nothing on its top, the ground
     * there is hidden inside the solid: drawn at its underside, the dirt beside would slope down into a
     * trench along the solid's wall and cut through its faces. It is drawn at the level of the dirt around
     * it instead (never above the solid's top), so the dirt meets the wall level, as dirt heaped against it does.
     */
    function drawH(a) {
      if (under[a] !== occStamp) return H[a];
      if (CV[a] > 0) return TP[a] + CV[a];
      const i = a % NX, j = (a / NX) | 0; let sum = 0, n = 0;
      for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) {
        const ii = i + di, jj = j + dj; if (ii < 0 || jj < 0 || ii >= NX || jj >= NZ) continue;
        const b = ii + jj * NX; if (under[b] !== occStamp) { sum += H[b]; n++; }
      }
      return n ? Math.max(H[a], Math.min(TP[a], sum / n)) : H[a];
    }
    const cellAt = (x, z) => clamp(ci(x), 0, NX - 1) + clamp(cj(z), 0, NZ - 1) * NX;
    /** lvl between cell centres, as hAt is for the ground. */
    function lvlAt(x, z) {
      let fx = (x - X0) / S - 0.5, fz = (z - Z0) / S - 0.5;
      fx = clamp(fx, 0, NX - 1.001); fz = clamp(fz, 0, NZ - 1.001);
      const i = fx | 0, j = fz | 0, tx = fx - i, tz = fz - j, a = i + j * NX;
      return (lvl(a) * (1 - tx) + lvl(a + 1) * tx) * (1 - tz) + (lvl(a + NX) * (1 - tx) + lvl(a + NX + 1) * tx) * tz;
    }
    // the ground a grain at height gY meets: over a solid standing in the dirt, its top and the dirt
    // on it when the grain is above that top, else the ground; continuous across a solid's edge
    let gY = 0;
    const gCell = a => under[a] === occStamp && gY > TP[a] - PR ? TP[a] + CV[a] : H[a];
    function gAt(x, z) {
      let fx = (x - X0) / S - 0.5, fz = (z - Z0) / S - 0.5;
      fx = clamp(fx, 0, NX - 1.001); fz = clamp(fz, 0, NZ - 1.001);
      const i = fx | 0, j = fz | 0, tx = fx - i, tz = fz - j, a = i + j * NX;
      return (gCell(a) * (1 - tx) + gCell(a + 1) * tx) * (1 - tz) + (gCell(a + NX) * (1 - tx) + gCell(a + NX + 1) * tx) * tz;
    }
    const nrm = { x: 0, y: 1, z: 0 };
    function normalAt(x, z, f = hAt) {
      const gx = (f(x + S, z) - f(x - S, z)) / (2 * S), gz = (f(x, z + S) - f(x, z - S)) / (2 * S);
      const l = Math.hypot(gx, 1, gz); nrm.x = -gx / l; nrm.y = 1 / l; nrm.z = -gz / l; return nrm;
    }
    /**
     * One pass of slumping: any step steeper than the angle of repose sheds its excess downhill, onto
     * the ground or onto the top of a solid standing in the dirt (so dirt can bury it); then any cell
     * standing well above the mean of its eight neighbours sheds the excess to them, so settled dirt
     * has no spikes or knife-edge ridges.
     */
    let relaxN = 0, relaxBox = null;
    function relax() {
      const d2r = Math.PI / 180, tAv = Math.tan(T.dirtSpillAngle * d2r) * S;
      const tsD = Math.tan(T.reposeDry * d2r) * S, tdD = Math.tan(T.reposeDryDyn * d2r) * S;
      const tsW = Math.tan(T.reposeWet * d2r) * S, tdW = Math.tan(T.reposeWetDyn * d2r) * S;
      const k = T.slumpRate * 0.5, cap = Math.min(MAXP, T.maxParticles) - 50;
      let moved = 0, spilled = 0; // spilled: grains a steep face has shed this pass, capped so a collapse slides instead of raining
      // eight neighbours (each pair once): the diagonals keep a pile round instead of a square pyramid
      // only where loose dirt lies (found over the whole map every few passes, with a margin it can slide into)
      if (!(relaxN++ % 5)) {
        let i0 = NX, i1 = -1, j0 = NZ, j1 = -1;
        for (let j = 0; j < NZ; j++) { const r = j * NX; for (let i = 0; i < NX; i++) { const a = r + i; if (H[a] > FIX[a] + 1e-6 || CV[a] > 0) { if (i < i0) i0 = i; if (i > i1) i1 = i; if (j < j0) j0 = j; if (j > j1) j1 = j; } } }
        const m = 6; relaxBox = i1 < 0 ? null : [Math.max(0, i0 - m), Math.min(NX - 1, i1 + m), Math.max(0, j0 - m), Math.min(NZ - 1, j1 + m)];
      }
      if (!relaxBox) return 0;
      const [bi0, bi1, bj0, bj1] = relaxBox;
      for (let j = bj0; j <= bj1; j++) for (let i = bi0; i <= bi1; i++) {
        const a = i + j * NX, la = lvl(a);
        if (own(a) <= 1e-6 && (i + 1 >= NX || own(a + 1) <= 1e-6) && (j + 1 >= NZ || own(a + NX) <= 1e-6) && (i < 1 || j + 1 >= NZ || own(a + NX - 1) <= 1e-6) && (i + 1 >= NX || j + 1 >= NZ || own(a + NX + 1) <= 1e-6)) continue;
        for (let s = 0; s < 4; s++) {
          if ((s !== 1 && i + 1 >= NX) || (s !== 0 && j + 1 >= NZ) || (s === 3 && i < 1)) continue;
          const b = s === 0 ? a + 1 : s === 1 ? a + NX : s === 2 ? a + NX + 1 : a + NX - 1;
          const L = s < 2 ? 1 : Math.SQRT2, kk = s < 2 ? k : k * 0.5;
          const l1 = lvl(a), l2 = lvl(b), hi = l1 >= l2 ? a : b, lo = hi === a ? b : a, lh = l1 >= l2 ? l1 : l2;
          const ad = Math.abs(l1 - l2) / L;
          const wet = WET[a] > 0.3 || WET[b] > 0.3;
          if (ad <= (wet ? tsW : tsD)) continue;
          let amt = (ad - (wet ? tdW : tdD)) * kk * L;
          const av = own(hi); // a solid's top gives only the dirt on it; nothing flows out from under a solid
          if (amt > av) amt = av;
          if (amt <= 1e-6) continue;
          give(hi, -amt); moved += amt;
          if (ad > tAv && np < cap && spilled < T.dirtSpillMax) { // too steep to slide as a sheet: it spills as grains
            AV[hi] += amt * S * S;
            while (AV[hi] >= PVOL && spilled < T.dirtSpillMax) {
              AV[hi] -= PVOL; spilled++;
              const hiI = hi % NX, hiJ = (hi / NX) | 0, dx = (lo % NX) - hiI, dz = Math.round((lo - hi - dx) / NX);
              const x = X0 + (hiI + 0.5 + dx * 0.3 + (rng() - 0.5) * 0.4) * S, z = Z0 + (hiJ + 0.5 + dz * 0.3 + (rng() - 0.5) * 0.4) * S;
              addP(x, lh - amt + PR * 0.9, z, dx * 0.8, -0.2, dz * 0.8, 1);
            }
            if (AV[hi] >= PVOL) { const e = AV[hi] - AV[hi] % PVOL; AV[hi] -= e; give(lo, e / (S * S)); } // past the cap it slides
          } else give(lo, amt);
        }
      }
      // rounding: a cone's tip or a ridge's crest stands above its neighbours' mean; a plain slope does not
      const pk = Math.tan(T.dirtPeakAngle * d2r) * S;
      for (let j = Math.max(1, bj0); j <= Math.min(NZ - 2, bj1); j++) for (let i = Math.max(1, bi0); i <= Math.min(NX - 2, bi1); i++) {
        const a = i + j * NX, av = own(a); if (av <= 1e-4) continue;
        const la = lvl(a); let sum = 0;
        for (let q = 0; q < 8; q++) sum += lvl(a + N8[q]);
        const e = la - sum / 8 - pk; if (e <= 1e-5) continue;
        const take = Math.min(av, e * 0.5);
        let nl = 0; for (let q = 0; q < 8; q++) if (lvl(a + N8[q]) < la - take) nl++;
        if (!nl) continue;
        for (let q = 0; q < 8; q++) { const b = a + N8[q]; if (lvl(b) < la - take) give(b, take / nl); }
        give(a, -take); moved += take;
      }
      if (moved > 1e-5) { hDirty = true; hVersion++; }
      return moved;
    }
    /** Raises cell a by dh, or, when a solid stands on it, the nearest cell no solid stands on: dirt never lifts a solid. */
    function putH(a, dh, y) {
      if (under[a] !== occStamp) { H[a] += dh; return; }
      if (y !== undefined && y >= TP[a] - PR) { CV[a] += dh; cvSet.add(a); return; } // it came to rest on the solid's top: it lies there
      const i = a % NX, j = (a / NX) | 0;
      for (const [di, dj] of RING) {
        const ii = i + di, jj = j + dj; if (ii < 0 || jj < 0 || ii >= NX || jj >= NZ) continue;
        const b = ii + jj * NX; if (under[b] !== occStamp) { H[b] += dh; return; }
      }
      H[a] += dh;
    }
    function addHeight(x, z, vol, y) {
      const i = ci(x), j = cj(z);
      for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) {
        const ii = i + di, jj = j + dj; if (ii < 0 || jj < 0 || ii >= NX || jj >= NZ) continue;
        const w = (di === 0 ? 0.5 : 0.25) * (dj === 0 ? 0.5 : 0.25);
        putH(ii + jj * NX, vol * w / (S * S), y);
      }
      hDirty = true; hVersion++;
    }
    /** A cone of dirt. */
    function pile(x, z, r, h) {
      for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
        const d = Math.hypot(X0 + (i + 0.5) * S - x, Z0 + (j + 0.5) * S - z);
        if (d < r) H[i + j * NX] = Math.max(H[i + j * NX], FIX[i + j * NX] + h * (1 - d / r));
      }
      hDirty = true; hVersion++;
    }
    /** Digs a bowl of the given volume at x,z; part of it flies as grains along dir, the rest makes the rim. Returns the volume moved. */
    function crater(x, z, vol, dir, speed, maxGrains = 400, maxDepth = Infinity) {
      const R = clamp(Math.cbrt(vol * 1.3), S, 2.5), depth = Math.min(maxDepth, vol / (Math.PI * R * R * 0.5));
      let dug = 0;
      wake(x, hAt(x, z), z, R * 2);
      const i0 = ci(x - R * 1.6), i1 = ci(x + R * 1.6), j0 = cj(z - R * 1.6), j1 = cj(z + R * 1.6);
      for (let j = Math.max(0, j0); j <= Math.min(NZ - 1, j1); j++) for (let i = Math.max(0, i0); i <= Math.min(NX - 1, i1); i++) {
        const d = Math.hypot(X0 + (i + 0.5) * S - x, Z0 + (j + 0.5) * S - z) / R;
        if (d >= 1) continue;
        const a = i + j * NX, cut = Math.min(own(a), depth * (1 - d * d));
        give(a, -cut); dug += cut * S * S;
      }
      const n = Math.min(maxGrains, Math.floor(dug * T.craterShare / PVOL));
      let flew = 0;
      for (let k = 0; k < n; k++) {
        const a = rng() * Math.PI * 2, rr = Math.sqrt(rng()) * R * 0.8, up = 0.6 + rng() * 0.8;
        const sp = speed * (0.4 + rng() * 0.6);
        if (addP(x + Math.cos(a) * rr, hAt(x, z) + PR + rng() * 0.2, z + Math.sin(a) * rr,
          (Math.cos(a) * 0.6 - dir[0] * 0.6) * sp, up * sp, (Math.sin(a) * 0.6 - dir[2] * 0.6) * sp, 1) >= 0) flew++;
      }
      const rim = dug - flew * PVOL; // what did not fly makes the rim, so no dirt is lost
      for (let k = 0; k < 24 && rim > 0; k++) { const a = k / 24 * Math.PI * 2; addHeight(x + Math.cos(a) * R * 1.15, z + Math.sin(a) * R * 1.15, rim / 24); }
      hDirty = true; hVersion++;
      return dug;
    }

    // ---- particles ----
    function addP(x, y, z, vx, vy, vz, phase) {
      if (np >= Math.min(MAXP, T.maxParticles)) return -1;
      const i = np++;
      px[i] = x; py[i] = y; pz[i] = z; ox[i] = x; oy[i] = y; oz[i] = z; pvx[i] = vx; pvy[i] = vy; pvz[i] = vz;
      ph[i] = phase; pStill[i] = 0; st[i] = 0; mT[i] = 0; look[i] = (lookN = (lookN + 7919) % 65521); return i;
    }
    function remP(i) {
      const j = --np; if (i === j) return;
      px[i] = px[j]; py[i] = py[j]; pz[i] = pz[j]; ox[i] = ox[j]; oy[i] = oy[j]; oz[i] = oz[j];
      pvx[i] = pvx[j]; pvy[i] = pvy[j]; pvz[i] = pvz[j]; ph[i] = ph[j]; pStill[i] = pStill[j]; st[i] = st[j]; mT[i] = mT[j]; look[i] = look[j];
    }
    /** A block of water at rest, x0..x1 by z0..z1 from y0 up to y1. */
    function fillWater(x0, x1, z0, z1, y0, y1) {
      for (let y = y0 + PR; y < y1; y += PD) for (let z = z0 + PR; z < z1; z += PD) for (let x = x0 + PR; x < x1; x += PD)
        addP(x + (rng() - 0.5) * 0.002, y, z + (rng() - 0.5) * 0.002, 0, 0, 0, 0);
    }
    const pcell = (x, y, z) => clamp(Math.floor((x - X0) / PH), 0, GX - 1) + GX * (clamp(Math.floor(y / PH), 0, GY - 1) + GY * clamp(Math.floor((z - Z0) / PH), 0, GZ - 1));
    function buildPGrid() {
      // only the slabs of the grid (along z) the particles lie in, and one either side, are counted: the
      // room can be wide while the water stays in one corner of it
      let k0 = GZ, k1 = -1;
      for (let i = 0; i < np; i++) { const k = clamp(Math.floor((pz[i] - Z0) / PH), 0, GZ - 1); if (k < k0) k0 = k; if (k > k1) k1 = k; }
      if (k1 < 0) return;
      const cLo = GX * GY * Math.max(0, k0 - 1), cHi = Math.min(GN, GX * GY * (k1 + 2));
      pStart.fill(0, cLo, cHi + 1);
      for (let i = 0; i < np; i++) { const c = pcell(px[i], py[i], pz[i]); pCellOf[i] = c; pStart[c + 1]++; }
      for (let c = cLo; c < cHi; c++) pStart[c + 1] += pStart[c];
      pFill.set(pStart.subarray(cLo, cHi), cLo);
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

    // ---- solids the room hands over each step: convex pieces as world planes, and balls ----
    // solids: [{ pl: Float32Array [nx,ny,nz,d,...], lo:[3], hi:[3], body, ball: {x,y,z,r} | null }]
    let solids = [], sGrid = new Map();
    const SG = 1;
    const skey = (i, j, k) => (i + 64) + 128 * ((j + 8) + 32 * (k + 64));
    function setSolids(list) {
      solids = list; sGrid.clear();
      for (let s = 0; s < list.length; s++) {
        const o = list[s];
        for (let k = Math.floor(o.lo[2] - PH); k <= Math.floor(o.hi[2] + PH); k++) // within a kernel's reach: the water feels a face that near (bSd)
          for (let j = Math.floor(o.lo[1] - PH); j <= Math.floor(o.hi[1] + PH); j++)
            for (let i = Math.floor(o.lo[0] - PH); i <= Math.floor(o.hi[0] + PH); i++) {
              const key = skey(i, j, k); let a = sGrid.get(key); if (!a) sGrid.set(key, a = []); a.push(s);
            }
      }
    }
    const push = { x: 0, y: 0, z: 0 };
    let onPush = null; // (solid, point, impulse) for two-way coupling, set by the room
    let noFilm = null; // (x, y, z) => true inside a container whose water must stay water (the rig's hopper), set by the room
    let onDrag = null; // (solid, momentum): dirt slowing a solid; the room takes it off what the solid still has, never more
    function collideP(i, full, rub = true) {
      const r = PR;
      if (px[i] < X0 + r) px[i] = X0 + r; else if (px[i] > X1 - r) px[i] = X1 - r;
      if (pz[i] < Z0 + r) pz[i] = Z0 + r; else if (pz[i] > Z1 - r) pz[i] = Z1 - r;
      if (py[i] > TOP) py[i] = TOP;
      gY = py[i]; const hf = gAt;
      const h = hf(px[i], pz[i]);
      if (py[i] < h + r) {
        const n = normalAt(px[i], pz[i], hf), d = (h + r - py[i]) * n.y;
        px[i] += n.x * d; py[i] += n.y * d; pz[i] += n.z * d;
        const h2 = hf(px[i], pz[i]) + r * 0.8; if (py[i] < h2) py[i] = h2;
        // water rubs on the floor once a step, as it lands there (rub): in every solver pass as well, that took
        // most of its motion each step and it stopped like a slime; dirt rubs in every pass, as it always has
        const f = ph[i] ? T.dirtFriction : rub ? T.waterFloorFriction : 0;
        touch[i] = 1;
        const mx = px[i] - ox[i], my = py[i] - oy[i], mz = pz[i] - oz[i], mn = mx * n.x + my * n.y + mz * n.z;
        px[i] -= (mx - mn * n.x) * f; py[i] -= (my - mn * n.y) * f; pz[i] -= (mz - mn * n.z) * f;
      }
      if (!full || !solids.length) return;
      const list = sGrid.get(skey(Math.floor(px[i]), Math.floor(py[i]), Math.floor(pz[i])));
      if (!list) return;
      for (const s of list) {
        const o = solids[s];
        if (px[i] < o.lo[0] - r || px[i] > o.hi[0] + r || py[i] < o.lo[1] - r || py[i] > o.hi[1] + r || pz[i] < o.lo[2] - r || pz[i] > o.hi[2] + r) continue;
        let sd, nx, ny, nz;
        let hitV = 0;
        if (o.ball) {
          // the whole path the ball swept this step, not only where it ended: a fast ball smaller than a particle
          // would slip between the particles and leave the water still
          const sv = o.vel || ZV, ax = o.ball.x - sv[0] * stepDt, ay = o.ball.y - sv[1] * stepDt, az = o.ball.z - sv[2] * stepDt;
          const ex = o.ball.x - ax, ey = o.ball.y - ay, ez = o.ball.z - az, el = ex * ex + ey * ey + ez * ez;
          const t = el > 1e-12 ? clamp(((px[i] - ax) * ex + (py[i] - ay) * ey + (pz[i] - az) * ez) / el, 0, 1) : 1;
          const dx = px[i] - (ax + ex * t), dy = py[i] - (ay + ey * t), dz = pz[i] - (az + ez * t), dl = Math.hypot(dx, dy, dz) || 1e-6;
          sd = dl - o.ball.r; nx = dx / dl; ny = dy / dl; nz = dz / dl; hitV = 1;
        } else {
          // signed distance to a convex solid: the largest face distance; push out along that face
          const pl = o.pl; sd = -1e9;
          for (let f = 0; f < pl.length; f += 4) {
            const s2 = pl[f] * px[i] + pl[f + 1] * py[i] + pl[f + 2] * pz[i] - pl[f + 3];
            if (s2 > sd) { sd = s2; nx = pl[f]; ny = pl[f + 1]; nz = pl[f + 2]; if (sd > r) break; }
          }
        }
        if (sd >= r) continue;
        if (ph[i] && ny < -0.3 && py[i] - hAt(px[i], pz[i]) < r * 2.2) { sq[i] = 1; continue; }
        const pu = r - sd;
        px[i] += nx * pu; py[i] += ny * pu; pz[i] += nz * pu;
        // water struck by the ball is carried with it a share of the way, as well as pushed aside: the splash
        if (hitV && !ph[i] && full) { const sv = o.vel, k = T.waterSplash * stepDt; px[i] += sv[0] * k; py[i] += sv[1] * k; pz[i] += sv[2] * k; }
        const f = ph[i] ? 0.5 : 0.05; // friction along the face
        const mx = px[i] - ox[i], my = py[i] - oy[i], mz = pz[i] - oz[i], mn = mx * nx + my * ny + mz * nz;
        px[i] -= (mx - mn * nx) * f; py[i] -= (my - mn * ny) * f; pz[i] -= (mz - mn * nz) * f;
        if (full && ph[i] && onDrag && o.body && o.vel) { const v = solidSpeed(o, px[i], py[i], pz[i]); if (v > 1e-3) onDrag(o, T.dirtDensity * PVOL * v * T.dirtGrainDrag); } // a grain it touches must be carried along: that takes the solid's motion
        const cpl = ph[i] ? T.coupling : T.waterCoupling; // water holds a solid up by buoyancy (the room's): its own push is only the flow's
        if (onPush && o.body && cpl > 0) {
          const m = (ph[i] ? T.dirtDensity : T.waterDensity) * PVOL * cpl * 60; // the push as an impulse over one step
          push.x = -nx * pu * m; push.y = -ny * pu * m; push.z = -nz * pu * m;
          onPush(o, px[i], py[i], pz[i], push);
        }
      }
    }
    let stepDt = 1 / 60;
    function step(dt) {
      stepDt = dt; simT += dt;
      const g = T.gravity;
      touch.fill(0, 0, np); sq.fill(0, 0, np);
      for (let i = 0; i < np; i++) {
        ox[i] = px[i]; oy[i] = py[i]; oz[i] = pz[i];
        if (st[i]) { pvx[i] = pvy[i] = pvz[i] = 0; continue; } // sinking or at rest: it holds still
        pvy[i] -= g * dt;
        px[i] += pvx[i] * dt; py[i] += pvy[i] * dt; pz[i] += pvz[i] * dt;
        collideP(i, true);
      }
      if (!np) return;
      buildPGrid();
      const eps = T.pbfRelax * gradScale, iters = T.pbfIterations, ms = PD * 0.95, mu = T.dirtStatic;
      // each water particle's nearest solid face, once a step (the floor is read in each pass, it is cheap)
      for (let i = 0; i < np; i++) {
        bSd[i] = PH; if (ph[i] || !solids.length) continue;
        const list = sGrid.get(skey(Math.floor(px[i]), Math.floor(py[i]), Math.floor(pz[i]))); if (!list) continue;
        for (const si of list) {
          const o = solids[si];
          if (px[i] < o.lo[0] - PH || px[i] > o.hi[0] + PH || py[i] < o.lo[1] - PH || py[i] > o.hi[1] + PH || pz[i] < o.lo[2] - PH || pz[i] > o.hi[2] + PH) continue;
          let sd = -1e9, nx = 0, ny = 1, nz = 0;
          if (o.ball) { const dx = px[i] - o.ball.x, dy = py[i] - o.ball.y, dz = pz[i] - o.ball.z, dl = Math.hypot(dx, dy, dz) || 1e-6; sd = dl - o.ball.r; nx = dx / dl; ny = dy / dl; nz = dz / dl; }
          else { const pl = o.pl; for (let f = 0; f < pl.length; f += 4) { const s2 = pl[f] * px[i] + pl[f + 1] * py[i] + pl[f + 2] * pz[i] - pl[f + 3]; if (s2 > sd) { sd = s2; nx = pl[f]; ny = pl[f + 1]; nz = pl[f + 2]; } } }
          if (sd < bSd[i]) { bSd[i] = sd; bNx[i] = nx; bNy[i] = ny; bNz[i] = nz; }
        }
      }
      const wallK = T.waterWallDensity;
      for (let it = 0; it < iters; it++) {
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
          if (wallK > 0) { // the floor and the nearest solid face, as water
            gY = y; const fd = y - gAt(x, z);
            if (fd < PH) { const n = normalAt(x, z, gAt), w = WG[0] ? wTab(WG, fd) * wallK / rho0 : 0; rho += wTab(WD, fd) * wallK; gx -= n.x * w; gy -= n.y * w; gz -= n.z * w; s2 += w * w; }
            const sd = bSd[i]; if (sd < PH) { const w = wTab(WG, sd) * wallK / rho0; rho += wTab(WD, sd) * wallK; gx -= bNx[i] * w; gy -= bNy[i] * w; gz -= bNz[i] * w; s2 += w * w; }
          }
          const C = rho / rho0 - 1; rhoI[i] = rho / rho0;
          lam[i] = C > 0 ? -C / (s2 + gx * gx + gy * gy + gz * gz + eps) : 0;
        }
        for (let i = 0; i < np; i++) {
          let ax = 0, ay = 0, az = 0;
          const base = i * MAXN, x = px[i], y = py[i], z = pz[i];
          if (st[i]) { dpx[i] = dpy[i] = dpz[i] = 0; continue; }
          if (!ph[i]) {
            const li = lam[i];
            for (let t = 0; t < nbc[i]; t++) {
              const n = nb[base + t], dx = x - px[n], dy = y - py[n], dz = z - pz[n], r2 = dx * dx + dy * dy + dz * dz;
              if (r2 >= PH2 || r2 < 1e-12) continue;
              const r = Math.sqrt(r2), lsum = li + (ph[n] ? li : lam[n]);
              const c = -KS * (PH - r) * (PH - r) / (r * rho0) * lsum;
              ax += c * dx; ay += c * dy; az += c * dz;
            }
            if (wallK > 0 && li < 0) { // pushed off the floor and the solid face by the phantom water there
              gY = y; const fd = y - gAt(x, z);
              if (fd < PH) { const n = normalAt(x, z, gAt), w = -li * wTab(WG, fd) * wallK / rho0; ax += n.x * w; ay += n.y * w; az += n.z * w; }
              const sd = bSd[i]; if (sd < PH) { const w = -li * wTab(WG, sd) * wallK / rho0; ax += bNx[i] * w; ay += bNy[i] * w; az += bNz[i] * w; }
            }
          } else {
            let cnt = 0;
            for (let t = 0; t < nbc[i]; t++) {
              const n = nb[base + t], dx = x - px[n], dy = y - py[n], dz = z - pz[n], r2 = dx * dx + dy * dy + dz * dz;
              if (r2 >= ms * ms || r2 < 1e-12) continue;
              const r = Math.sqrt(r2), ov = ms - r, nx = dx / r, ny = dy / r, nz = dz / r;
              const w = ph[n] ? (st[n] ? 1 : 0.5) : 0.25; // a still grain does not give way
              ax += nx * ov * w; ay += ny * ov * w; az += nz * ov * w; cnt++;
              if (ph[n]) { // positional friction between grains (static, then kinetic)
                let rx = (px[i] - ox[i]) - (px[n] - ox[n]), ry = (py[i] - oy[i]) - (py[n] - oy[n]), rz = (pz[i] - oz[i]) - (pz[n] - oz[n]);
                const rn = rx * nx + ry * ny + rz * nz; rx -= rn * nx; ry -= rn * ny; rz -= rn * nz;
                const rt = Math.hypot(rx, ry, rz);
                if (rt > 1e-7) { const f = rt < mu * ov ? 0.5 : 0.5 * Math.min(1, mu * 0.8 * ov / rt); ax -= rx * f; ay -= ry * f; az -= rz * f; }
              }
            }
            if (cnt > 0) touch[i] = 1;
            if (cnt > 1) { const s = 1.4 / cnt; ax *= s; ay *= s; az *= s; }
          }
          dpx[i] = ax; dpy[i] = ay; dpz[i] = az;
        }
        const last = it === iters - 1;
        for (let i = 0; i < np; i++) { if (st[i]) continue; px[i] += dpx[i]; py[i] += dpy[i]; pz[i] += dpz[i]; collideP(i, last, false); }
      }
      const c = T.xsph, inv = 1 / dt, coh = T.waterCohesion * dt;
      for (let i = 0; i < np; i++) { pvx[i] = (px[i] - ox[i]) * inv; pvy[i] = (py[i] - oy[i]) * inv; pvz[i] = (pz[i] - oz[i]) * inv; }
      for (let i = 0; i < np; i++) {
        if (ph[i]) { dpx[i] = dpy[i] = dpz[i] = 0; continue; }
        let ax = 0, ay = 0, az = 0, cx = 0, cy = 0, cz = 0; const base = i * MAXN;
        for (let t = 0; t < nbc[i]; t++) {
          const n = nb[base + t]; if (ph[n]) continue;
          const dx = px[i] - px[n], dy = py[i] - py[n], dz = pz[i] - pz[n], r2 = dx * dx + dy * dy + dz * dz, w = poly6(r2) / rho0;
          ax += (pvx[n] - pvx[i]) * w; ay += (pvy[n] - pvy[i]) * w; az += (pvz[n] - pvz[i]) * w;
          if (coh > 0 && r2 < PH2 && r2 > 1e-12) { const r = Math.sqrt(r2), k = cohK(r) / r; cx -= dx * k; cy -= dy * k; cz -= dz * k; }
        }
        // only where water is short of neighbours (its surface, a stream, a film) does it pull together: in the
        // bulk the pull from all round fights the pressure and the water churns without end
        const sc = coh * clamp((1 - rhoI[i]) * 2.5, 0, 1);
        dpx[i] = ax * c + cx * sc; dpy[i] = ay * c + cy * sc; dpz[i] = az * c + cz * sc;
      }
      const stillV2 = T.waterStillSpeed * T.waterStillSpeed, stillK = 1 - T.waterStillDamp;
      const depV = T.dirtDepositSpeed, depS = T.dirtDepositSteps, MS = Math.max(1, Math.round(T.dirtSinkSteps));
      stepNo++;
      markFilm(dt);
      for (let i = np - 1; i >= 0; i--) {
        if (fUp[i]) { deposit(px[i], pz[i], PVOL, (px[i] - ox[i]) / dt, (pz[i] - oz[i]) / dt, py[i]); fUp[i] = fUp[np - 1]; remP(i); continue; }
        if (sq[i]) { addHeight(px[i], pz[i], PVOL); remP(i); continue; }
        if (st[i] === 1) { // sinking: the dirt under it takes its volume a little each frame; it stays where it is until that dirt reaches it
          const f = ++mT[i] / MS;
          addHeight(px[i], pz[i], PVOL / MS, py[i]);
          const y = lvlAt(px[i], pz[i]) + PR * (1 - 2 * f); if (py[i] > y) py[i] = y;
          if (mT[i] >= MS) remP(i);
          continue;
        }
        if (st[i] === 2) continue;
        pvx[i] += dpx[i]; pvy[i] += dpy[i]; pvz[i] += dpz[i];
        if (!ph[i]) { const v2 = pvx[i] * pvx[i] + pvy[i] * pvy[i] + pvz[i] * pvz[i]; if (v2 < stillV2 && rhoI[i] > T.waterStillDepth) { pvx[i] *= stillK; pvy[i] *= stillK; pvz[i] *= stillK; } } // calm water goes still: the solver's leftover jiggle would shimmer its surface for ever
        if (ph[i] && touch[i] && Math.hypot(pvx[i], pvz[i]) + Math.max(0, pvy[i]) > T.dirtDampAbove) { // dirt hardly bounces: a landing grain loses most of its splash; slow sliding and rolling are left alone
          const k = 1 - T.dirtContactDamp; pvx[i] *= k; pvz[i] *= k; if (pvy[i] > 0) pvy[i] *= k;
        }
        const sp = Math.hypot(pvx[i], pvy[i], pvz[i]);
        if (sp > 60) { pvx[i] *= 60 / sp; pvy[i] *= 60 / sp; pvz[i] *= 60 / sp; }
        const gap = py[i] - PR - hAt(px[i], pz[i]);
        if (!ph[i]) {
          if (gap < 0.06) { const a = clamp(ci(px[i]), 0, NX - 1) + clamp(cj(pz[i]), 0, NZ - 1) * NX; if (H[a] > 0) WET[a] = 1; }
        } else if (sp < depV && touch[i] && restGap(i) < T.dirtSinkGap) { // down on the dirt and slow: it becomes dirt at once
          st[i] = 1; mT[i] = 0; pvx[i] = pvy[i] = pvz[i] = 0;
        } else if (sp < depV) { // on other grains or a solid: it must hold still a while first, so a grain at the top of a bounce never freezes there
          if (++pStill[i] > depS) { st[i] = restGap(i) < T.dirtSinkGap ? 1 : 2; mT[i] = 0; pvx[i] = pvy[i] = pvz[i] = 0; }
        } else pStill[i] = 0;
      }
      if (stepNo % 6 === 0) checkRest();
      filmStep(dt);
      // the water's top in each column, for buoyancy
      colStamp++;
      // only water standing in the column counts: water lying on a solid, or flying or falling, holds nothing up
      const lv2 = T.waterLevelSpeed * T.waterLevelSpeed;
      for (let i = 0; i < np; i++) {
        if (ph[i]) continue;
        if (bSd[i] < PD && bNy[i] > 0.5) continue;
        if (pvx[i] * pvx[i] + pvy[i] * pvy[i] + pvz[i] * pvz[i] > lv2) continue;
        const ii = ci(px[i]), jj = cj(pz[i]); if (ii < 0 || jj < 0 || ii >= NX || jj >= NZ) continue;
        const a = ii + jj * NX;
        if (colSt[a] !== colStamp) { colSt[a] = colStamp; colTop[a] = py[i]; colN[a] = 1; } else { if (py[i] > colTop[a]) colTop[a] = py[i]; colN[a]++; }
      }
    }
    let stepNo = 0;
    /** The velocity of solid o at a point, or 0 for a fixed one. */
    function solidSpeed(o, x, y, z) {
      if (!o.vel) return 0;
      const w = o.ang, rx = x - o.com[0], ry = y - o.com[1], rz = z - o.com[2];
      return Math.hypot(o.vel[0] + w[1] * rz - w[2] * ry, o.vel[1] + w[2] * rx - w[0] * rz, o.vel[2] + w[0] * ry - w[1] * rx);
    }
    function solidDist(o, x, y, z) {
      if (o.ball) return Math.hypot(x - o.ball.x, y - o.ball.y, z - o.ball.z) - o.ball.r;
      const pl = o.pl; let sd = -1e9;
      for (let f = 0; f < pl.length; f += 4) { const s2 = pl[f] * x + pl[f + 1] * y + pl[f + 2] * z - pl[f + 3]; if (s2 > sd) sd = s2; }
      return sd;
    }
    /**
     * Grains at rest keep their place while something holds them: the ground (then they sink into
     * it), a solid that is not moving, or a still grain under them. Otherwise they move again.
     */
    function checkRest() {
      const wakeV = T.dirtWakeSpeed;
      for (let i = 0; i < np; i++) {
        if (st[i] !== 2) continue;
        const x = px[i], y = py[i], z = pz[i];
        if (restGap(i) < T.dirtSinkGap) { st[i] = 1; mT[i] = 0; continue; }
        let held = false, knocked = false, under = 0;
        const list = sGrid.get(skey(Math.floor(x), Math.floor(y), Math.floor(z)));
        if (list) for (const s of list) {
          const o = solids[s];
          if (x < o.lo[0] - PD || x > o.hi[0] + PD || y < o.lo[1] - PD || y > o.hi[1] + PD || z < o.lo[2] - PD || z > o.hi[2] + PD) continue;
          if (solidDist(o, x, y, z) < PR * 1.35) { if (solidSpeed(o, x, y, z) > wakeV) knocked = true; else held = true; }
        }
        if (!knocked) {
          const base = i * MAXN;
          for (let t = 0; t < nbc[i]; t++) {
            const n = nb[base + t];
            const dx = x - px[n], dy = y - py[n], dz = z - pz[n], d2 = dx * dx + dy * dy + dz * dz;
            if (d2 > PD * PD * 1.3) continue;
            if (!st[n]) { if (Math.hypot(pvx[n], pvy[n], pvz[n]) > wakeV * 4) knocked = true; continue; }
            if (ph[n] && dy > PR * 0.25) { under++; if (dy * dy > d2 * 0.8) held = true; } // one grain right under it, or two or more around below
          }
        }
        if (under >= 2) held = true;
        if (knocked || !held) { st[i] = 0; pStill[i] = 0; }
      }
    }
    /** Grains at rest within R of a point move again. */
    function wake(x, y, z, R) {
      for (let i = 0; i < np; i++) if (st[i] === 2 && Math.hypot(px[i] - x, py[i] - y, pz[i] - z) < R) { st[i] = 0; pStill[i] = 0; }
    }
    // the height range [bot, top] a solid fills over the column at x,z, shifted by (vx,vy,vz) and
    // widened by most of a cell (a corner that only clips a cell still meets its dirt); false when it misses
    const span = { bot: 0, top: 0, botNy: -1 }, CM = S * 0.7, ZV = [0, 0, 0];
    const CH = S * 1.45; // the collider's triangles span a cell's diagonal: every corner whose triangles reach under a solid is held down
    function column(o, x, z, vx, vy, vz, m = CM) {
      if (o.ball) {
        const rr = o.ball.r + m * 0.5, dx = x - o.ball.x - vx, dz = z - o.ball.z - vz, r2 = rr * rr - dx * dx - dz * dz;
        if (r2 <= 0) return false;
        const s = Math.sqrt(r2); span.bot = o.ball.y + vy - s; span.top = o.ball.y + vy + s; span.botNy = -1; return true;
      }
      const pl = o.pl; let bot = -1e9, top = 1e9, bny = -1;
      for (let f = 0; f < pl.length; f += 4) {
        const nx = pl[f], ny = pl[f + 1], nz = pl[f + 2], rhs = pl[f + 3] + m * Math.hypot(nx, nz) + nx * vx + ny * vy + nz * vz - nx * x - nz * z;
        if (ny < -1e-5) { const v = rhs / ny; if (v > bot) { bot = v; bny = ny; } } else if (ny > 1e-5) { const v = rhs / ny; if (v < top) top = v; } else if (rhs < 0) return false;
      }
      if (bot >= top) return false;
      span.bot = bot; span.top = top; span.botNy = bny; return true; // botNy: the face it meets from below (near 0: a side)
    }
    /**
     * Solids moving into the ground push the dirt in their way aside, at the pose they will have
     * next step: slowly, into a rim beside them; faster than dirtSpraySpeed, as thrown grains. The
     * dirt's momentum, times dirtPlowDrag, slows them. A solid slower than dirtYieldSpeed rests on
     * the dirt. Columns a solid stands in are marked so the slumping dirt does not flow into them.
     * Returns true when the ground changed.
     */
    /** Dirt t thick lying on cell a's solid leaves it: its top as grains, with solid o's motion (or none), the rest straight to the ground. */
    function throwOff(a, t, o) {
      const vol = t * S * S, x = X0 + (a % NX + 0.5) * S, z = Z0 + (((a / NX) | 0) + 0.5) * S, cap = Math.min(MAXP, T.maxParticles) - 50;
      const v = o && o.vel ? o.vel : ZV;
      // only the top of it flies (a grain or so a cell); the rest drops to the ground at once: a whole buried
      // solid's load thrown as grains would bury the frame rate with it
      let n = Math.min(Math.floor(vol / PVOL), T.dirtCoverGrains), flew = 0;
      for (let k = 0; k < n && np < cap; k++)
        if (addP(x + (rng() - 0.5) * S, TP[a] + PR + rng() * t, z + (rng() - 0.5) * S, v[0] + (rng() - 0.5) * 0.4, v[1] + rng() * 0.3, v[2] + (rng() - 0.5) * 0.4, 1) >= 0) flew++;
      const rest = vol - flew * PVOL; if (rest > 0) putH(a, rest / (S * S));
      hDirty = true; hVersion++;
    }
    let cutBuf = new Float64Array(768);
    let occBuf = new Float64Array(512);
    const growF = (b, n) => { const c = new Float64Array(n); c.set(b); return c; };
    let hMaxC = 0, hMaxAge = 0;
    // the cells solids stood in this step (under, occ, pit), so the passes below visit only those, not the map;
    // cvSet: the cells with dirt lying on a solid's top
    const uL = [], oL = [], pL = [], cvSet = new Set();
    function displace(dt) {
      occStamp++; uL.length = oL.length = pL.length = 0;
      // the dirt's highest point, found now and then over the whole map (a margin covers what is heaped in between)
      if (!(hMaxAge++ % 20)) { hMaxC = 0; for (let a = 0; a < H.length; a++) { const v = CV[a] > 0 ? TP[a] + CV[a] : H[a]; if (v > hMaxC) hMaxC = v; } }
      const hMax = hMaxC + 0.4;
      // every solid on or in the dirt, moving or not, marks the columns it stands in
      for (let si = 0; si < solids.length; si++) {
        const o = solids[si];
        if (o.lo[1] > hMax + 0.2) continue;
        let eSum = 0, eN = 0; // how deep the solid sits in the dirt, as a share of its height
        let nOcc = 0, nTight = 0;
        // where it will be next step across, but at the height it is now: dirt held down to where a falling solid
        // will be lets it fall through, and to where a rising one will be lifts it further
        const v = o.vel || ZV, vx = v[0] * dt, vy = 0, vz = v[2] * dt;
        let embed = 0;
        // a sleeping solid marks the same columns every step: it keeps those it found when it fell asleep (looked
        // at again now and then, as the dirt around it may move), so a heap of sleeping pieces costs next to nothing
        const mk = o.sleep && o.mk && o.mk.age++ < 30 ? o.mk : null;
        if (mk) {
          nOcc = mk.nOcc; if (nOcc * 2 > occBuf.length) occBuf = growF(occBuf, nOcc * 2 + 64);
          occBuf.set(mk.occ); embed = mk.embed; nTight = mk.under.length / 3;
          for (let c = 0; c < mk.under.length; c += 3) {
            const a = mk.under[c], bot = mk.under[c + 1], top = mk.under[c + 2];
            if (under[a] !== occStamp) uL.push(a);
            if (under[a] !== occStamp || bot < botN[a]) botN[a] = bot;
            if (under[a] !== occStamp || top > topN[a]) { topN[a] = top; hsN[a] = si; }
            under[a] = occStamp;
          }
        }
        const und = o.sleep && !mk ? [] : null;
        const i0 = mk ? 1 : Math.max(0, ci(Math.min(o.lo[0], o.lo[0] + vx) - CH)), i1 = mk ? 0 : Math.min(NX - 1, ci(Math.max(o.hi[0], o.hi[0] + vx) + CH));
        const j0 = Math.max(0, cj(Math.min(o.lo[2], o.lo[2] + vz) - CH)), j1 = Math.min(NZ - 1, cj(Math.max(o.hi[2], o.hi[2] + vz) + CH));
        for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
          const a = i + j * NX, x = X0 + (i + 0.5) * S, z = Z0 + (j + 0.5) * S;
          if (!column(o, x, z, vx, vy, vz, CH) || span.bot > H[a] + T.dirtHoldGap) continue;
          if (nOcc * 2 + 2 > occBuf.length) occBuf = growF(occBuf, occBuf.length * 2);
          occBuf[nOcc * 2] = a; occBuf[nOcc * 2 + 1] = span.bot; nOcc++;
          if (H[a] - span.bot > embed) embed = H[a] - span.bot;
          eSum += clamp((Math.max(H[a], CV[a] > 0 ? TP[a] + CV[a] : 0) - span.bot) / Math.max(1e-3, span.top - span.bot), 0, 1); eN++;
          // under it: where the column meets its underside; one that only meets a steep side is beside it
          if (column(o, x, z, vx, vy, vz, 0) && span.botNy < -T.dirtUnderFace) {
            if (under[a] !== occStamp) uL.push(a);
            if (under[a] !== occStamp || span.bot < botN[a]) botN[a] = span.bot;
            if (under[a] !== occStamp || span.top > topN[a]) { topN[a] = span.top; hsN[a] = si; }
            under[a] = occStamp; nTight++;
            if (und) und.push(a, span.bot, span.top);
          }
        }
        if (und) o.mk = { age: 0, nOcc, occ: occBuf.slice(0, nOcc * 2), embed, under: und };
        // The dirt beside a solid is held down to its underside, so it cannot reach in under it. A solid less
        // than two cells across has no plateau of its own to stand on: resting on the dirt it stands on the
        // cells around it, which are left as they are; buried, every cell it is in is held down, a pit it lies in.
        const small = Math.min(o.hi[0] - o.lo[0], o.hi[2] - o.lo[2]) < 2 * S, buried = small && embed > T.dirtBuriedGap;
        if ((nTight && !small) || buried) for (let c = 0; c < nOcc; c++) {
          const a = occBuf[c * 2], bot = occBuf[c * 2 + 1];
          if (occ[a] !== occStamp) { occ[a] = occStamp; capC[a] = bot; oL.push(a); } else if (bot < capC[a]) capC[a] = bot;
          if (buried && pit[a] !== occStamp) { pit[a] = occStamp; pL.push(a); }
        }
        // a solid sunk in dirt is held by it: the deeper, the more of its motion the dirt takes each step
        if (onDrag && o.body && o.vel && eN && eSum > 0) {
          const v = Math.hypot(o.vel[0], o.vel[1], o.vel[2]) + Math.hypot(o.ang[0], o.ang[1], o.ang[2]) * 0.3;
          if (v > 1e-3) onDrag(o, o.mass * v * Math.min(1, T.dirtBuryDamp * (eSum / eN) * dt));
        }
      }
      // dirt standing above a solid's underside in a column the solid now stands in (it tipped or slid over
      // it) is pushed out to the nearest free cell, where it rises at the surface: it never lifts the solid
      uL.sort((p, q) => p - q); oL.sort((p, q) => p - q); pL.sort((p, q) => p - q); // in the map's order, as a sweep over it would go
      for (const a of uL) {
        const ex = Math.min(free(a), H[a] - Math.max(0, botN[a]));
        if (ex > T.dirtShedGap) { H[a] -= ex; putH(a, ex); hDirty = true; hVersion++; }
      }
      // a pit only deepens where the dirt was paid for (cut): resting in it, a solid's contact settling a hair
      // into it each step must not carry the pit, and the solid, down with it
      for (const a of pL) {
        if (pitSeen[a] === occStamp - 1) capC[a] = Math.max(capC[a], Math.min(pitMem[a], H[a]));
        pitMem[a] = capC[a]; pitSeen[a] = occStamp;
      }
      // the dirt on a solid's top rides on it while it holds still, falls off as grains when it moves away or is knocked
      const wakeV = T.dirtWakeSpeed;
      for (const a of Array.from(cvSet).sort((p, q) => p - q)) if (under[a] !== occStamp) { if (CV[a] > 0) throwOff(a, CV[a], null); CV[a] = 0; cvSet.delete(a); }
      for (const a of uL) {
        const o = solids[hsN[a]], x = X0 + (a % NX + 0.5) * S, z = Z0 + (((a / NX) | 0) + 0.5) * S;
        if (CV[a] > 0) {
          if (Math.abs(topN[a] - TP[a]) > 0.02 && solidSpeed(o, x, topN[a], z) > wakeV) { throwOff(a, CV[a], o); CV[a] = 0; cvSet.delete(a); continue; }
          if (Math.abs(topN[a] - TP[a]) > 1e-3) { hDirty = true; hVersion++; }
        }
        TP[a] = topN[a]; HS[a] = hsN[a];
      }
      // the collider follows when the held-down columns change, not only when the dirt does
      let sig = 0; for (const a of oL) if (capC[a] < H[a]) sig = (sig * 31 + a * 7 + Math.round(capC[a] * 100)) | 0;
      const sigChanged = sig !== occSig;
      if (sigChanged) { occSig = sig; hDirty = true; hVersion++; }
      let changed = false;
      const yieldV = T.dirtYieldSpeed, sprayV = T.dirtSpraySpeed, rhoD = T.dirtDensity, cap = Math.min(MAXP, T.maxParticles) - 50;
      for (const o of solids) {
        if (!o.vel || o.sleep) continue; // a sleeping solid is still: it cuts nothing
        const vx = o.vel[0] * dt, vy = o.vel[1] * dt, vz = o.vel[2] * dt;
        if (Math.min(o.lo[1], o.lo[1] + vy) > hMax + 0.1) continue;
        const i0 = Math.max(0, ci(Math.min(o.lo[0], o.lo[0] + vx))), i1 = Math.min(NX - 1, ci(Math.max(o.hi[0], o.hi[0] + vx)));
        const j0 = Math.max(0, cj(Math.min(o.lo[2], o.lo[2] + vz))), j1 = Math.min(NZ - 1, cj(Math.max(o.hi[2], o.hi[2] + vz)));
        let Jsum = 0; const Jmax = o.mass * Math.hypot(o.vel[0], o.vel[1], o.vel[2]) * 0.95;
        let spray = 0, sx = 0, sz = 0, sn = 0, Ed = 0, ex = 0, ez = 0, thrown = 0;
        // the dirt's level around the solid: the deeper a cut lies below it, the firmer the dirt
        let ring = 0, rn = 0;
        for (let j = Math.max(0, j0 - 1); j <= Math.min(NZ - 1, j1 + 1); j++) for (let i = Math.max(0, i0 - 1); i <= Math.min(NX - 1, i1 + 1); i++) {
          if (i >= i0 && i <= i1 && j >= j0 && j <= j1) continue;
          const a = i + j * NX; ring += Math.max(H[a], CV[a] > 0 ? TP[a] + CV[a] : 0); rn++;
        }
        // first the cells it would cut, and what cutting them costs
        let nc = 0, cost = 0;
        for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
          const x = X0 + (i + 0.5) * S, z = Z0 + (j + 0.5) * S, a = i + j * NX;
          if (!column(o, x, z, vx, vy, vz)) continue;
          if (CV[a] > 0 && under[a] === occStamp && solids[HS[a]] !== o) { // into the dirt lying on another solid: it goes flying
            const c = Math.min(span.top, TP[a] + CV[a]) - Math.max(span.bot, TP[a]);
            if (c > 1e-4 && solidSpeed(o, x, TP[a] + CV[a], z) > yieldV) { const t = Math.min(c, CV[a]); CV[a] -= t; throwOff(a, t, o); changed = true; }
          }
          const lo = Math.max(span.bot, FIX[a]), ov = Math.min(span.top, H[a]) - lo;
          if (ov <= 2e-4) continue;
          const sp = solidSpeed(o, x, lo, z);
          if (sp < yieldV) continue;
          if (nc * 3 + 3 > cutBuf.length) cutBuf = growF(cutBuf, cutBuf.length * 2);
          cutBuf[nc * 3] = a; cutBuf[nc * 3 + 1] = ov; cutBuf[nc * 3 + 2] = sp; nc++;
          const d = Math.max(0, (rn ? ring / rn : H[a]) - (H[a] - ov * 0.5)); // depth of the cut's middle below the dirt around
          cost += ov * S * S * T.dirtBearing * (1 + d / T.dirtBearDepth);
        }
        if (!nc) continue;
        // the solid has only its motion (its weight's pull included) to spend: what it cannot pay for holds it up
        const fx = Math.max(S, o.hi[0] - o.lo[0]), fz = Math.max(S, o.hi[2] - o.lo[2]);
        cost *= Math.min(1, fx * fz / (nc * S * S)); // each cell stands for the part of the footprint it covers
        const s2 = Math.hypot(o.vel[0], o.vel[1], o.vel[2]) + Math.hypot(o.ang[0], o.ang[1], o.ang[2]) * 0.3, KE = 0.5 * o.mass * s2 * s2;
        const fr = cost > KE ? KE / cost : 1, spent = fr * cost;
        if (onDrag && o.body && KE > 0) onDrag(o, o.mass * s2 * (1 - Math.sqrt(Math.max(0, 1 - spent / KE))));
        for (let c = 0; c < nc; c++) {
          const a = cutBuf[c * 3], i = a % NX, j = (a / NX) | 0, x = X0 + (i + 0.5) * S, z = Z0 + (j + 0.5) * S;
          const ov = cutBuf[c * 3 + 1] * fr, sp = cutBuf[c * 3 + 2];
          if (ov <= 1e-5 || Jsum >= Jmax) continue;
          H[a] -= ov; changed = true;
          const vol = ov * S * S, J = Math.min(Jmax - Jsum, vol * rhoD * sp * T.dirtPlowDrag); Jsum += J;
          if (sp > sprayV) { const e = J * sp * 0.5; Ed += e; ex += x * e; ez += z * e; } // the energy the dirt takes from a fast solid
          if (onDrag && o.body) onDrag(o, J); // the dirt takes momentum from the solid; it never pushes it
          // where the dirt goes: out of the solid's way, along its motion and away from its middle
          let ox2 = x - o.com[0] + o.vel[0] * 0.3, oz2 = z - o.com[2] + o.vel[2] * 0.3; const ol = Math.hypot(ox2, oz2) || 1; ox2 /= ol; oz2 /= ol;
          let ti = i, tj = j;
          for (let k = 1; k <= 10; k++) {
            const ni = clamp(Math.round(i + ox2 * k), 0, NX - 1), nj = clamp(Math.round(j + oz2 * k), 0, NZ - 1);
            ti = ni; tj = nj;
            if (!column(o, X0 + (ni + 0.5) * S, Z0 + (nj + 0.5) * S, vx, vy, vz) || span.bot > H[ni + nj * NX] + PR) break;
          }
          // a fast solid throws only the top of the dirt it cuts, and only so many grains; the rest is pushed into the rim
          const fly = sp > sprayV && np < cap && thrown < T.dirtSprayMax ? Math.min(vol, T.dirtSprayDepth * S * S) : 0;
          if (fly < vol) putH(ti + tj * NX, (vol - fly) / (S * S));
          if (fly > 0) {
            spray += fly; sx += ox2; sz += oz2; sn++;
            while (spray >= PVOL && np < cap && thrown < T.dirtSprayMax) { thrown++;
              spray -= PVOL;
              const up = 0.35 + rng() * 0.35, out = 0.35 + rng() * 0.3;
              addP(X0 + (ti + 0.5 + (rng() - 0.5)) * S, H[ti + tj * NX] + PR * 1.1 + rng() * PR, Z0 + (tj + 0.5 + (rng() - 0.5)) * S,
                o.vel[0] * 0.25 + ox2 * sp * out, sp * up, o.vel[2] * 0.25 + oz2 * sp * out, 1);
            }
          }
        }
        if (Ed > 0) crater(ex / Ed, ez / Ed, Ed / T.digToughness, [o.vel[0], o.vel[1], o.vel[2]].map(v => v / Math.max(1e-6, Math.hypot(o.vel[0], o.vel[1], o.vel[2]))), Math.sqrt(Ed) * 0.08, Math.max(0, T.dirtSprayMax - thrown), T.dirtSprayDepth); // an impact digs a crater by the energy it loses, as a strike does, but only in the top layer; it throws only the grains left in its share
        if (spray > 0 && sn) { const ti = clamp(ci(o.com[0] + sx / sn * (o.hi[0] - o.lo[0])), 0, NX - 1), tj = clamp(cj(o.com[2] + sz / sn * (o.hi[2] - o.lo[2])), 0, NZ - 1); putH(ti + tj * NX, spray / (S * S)); }
      }
      if (changed) { hDirty = true; hVersion++; }
      return changed || sigChanged;
    }
    /**
     * A spade's scoop at x,z: a bowl of dirtDigRadius, up to dirtDigDepth deep, lifted out as grains
     * and thrown along (tx, tz). Returns the volume moved.
     */
    function dig(x, z, tx, tz) {
      const R = T.dirtDigRadius, D = T.dirtDigDepth, top = Math.max(hAt(x, z), lvlAt(x, z));
      let vol = 0;
      const i0 = Math.max(0, ci(x - R)), i1 = Math.min(NX - 1, ci(x + R)), j0 = Math.max(0, cj(z - R)), j1 = Math.min(NZ - 1, cj(z + R));
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const d = Math.hypot(X0 + (i + 0.5) * S - x, Z0 + (j + 0.5) * S - z) / R; if (d >= 1) continue;
        const a = i + j * NX, cut = Math.min(own(a), D * (1 - d * d)); if (cut <= 0) continue;
        give(a, -cut); vol += cut * S * S;
      }
      if (vol <= 0) return 0;
      wake(x, top, z, R * 2);
      const cap = Math.min(MAXP, T.maxParticles) - 50, th = T.dirtDigThrow;
      let n = Math.floor(vol / PVOL), rest = vol - n * PVOL;
      while (n > 0 && np < cap) {
        n--;
        const a = rng() * Math.PI * 2, r = Math.sqrt(rng()) * R * 0.6, s = th * (0.75 + rng() * 0.5);
        addP(x + Math.cos(a) * r, top + PR + rng() * 0.2, z + Math.sin(a) * r, tx * s * 0.7 + (rng() - 0.5) * 0.6, s * 0.75, tz * s * 0.7 + (rng() - 0.5) * 0.6, 1);
      }
      rest += n * PVOL; // past the grain limit, the rest lands at once beside the hole
      if (rest > 0) addHeight(x + tx * R * 2, z + tz * R * 2, rest);
      hDirty = true; hVersion++;
      return vol;
    }
    /**
     * A spadeful: up to maxVol of loose dirt lifted out of a bowl of dirtDigRadius at x,z (the deepest at the
     * middle) and kept: nothing flies, the spade holds it. Returns the volume taken.
     */
    function scoop(x, z, maxVol) {
      const R = T.dirtDigRadius, D = T.dirtDigDepth, cells = [];
      let want = 0;
      const i0 = Math.max(0, ci(x - R)), i1 = Math.min(NX - 1, ci(x + R)), j0 = Math.max(0, cj(z - R)), j1 = Math.min(NZ - 1, cj(z + R));
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const d = Math.hypot(X0 + (i + 0.5) * S - x, Z0 + (j + 0.5) * S - z) / R; if (d >= 1) continue;
        const a = i + j * NX, cut = Math.min(own(a), D * (1 - d * d)); if (cut <= 0) continue;
        cells.push(a, cut); want += cut * S * S;
      }
      if (want <= 0) return 0;
      const k = Math.min(1, maxVol / want);
      for (let c = 0; c < cells.length; c += 2) give(cells[c], -cells[c + 1] * k);
      wake(x, hAt(x, z), z, R * 2);
      hDirty = true; hVersion++;
      return want * k;
    }
    /** Throws vol of dirt from x,y,z at vx,vy,vz as grains, a little spread; past the grain limit the rest lands under it. */
    function toss(x, y, z, vx, vy, vz, vol) {
      const cap = Math.min(MAXP, T.maxParticles) - 50, sp = Math.hypot(vx, vy, vz) * 0.12 + 0.15;
      let n = Math.floor(vol / PVOL), rest = vol - n * PVOL;
      while (n > 0 && np < cap) {
        n--;
        addP(x + (rng() - 0.5) * 0.12, y + (rng() - 0.5) * 0.06, z + (rng() - 0.5) * 0.12, vx + (rng() - 0.5) * sp, vy + (rng() - 0.5) * sp, vz + (rng() - 0.5) * sp, 1);
      }
      rest += n * PVOL;
      if (rest > 0) addHeight(x, z, rest);
      return vol;
    }
    /** The water surface near x,z (the highest water within a few cells), or -Infinity. */
    /** The heights the solids' collider uses: the dirt, held down to the underside of a solid standing in it. */
    // Under a solid the dirt is left as it is: no dirt is ever added there, so it can only hold the solid
    // up, never lift it. Beside it, where dirt may stand higher than its underside, it is held down.
    function colliderH(a) { const h = H[a]; return occ[a] === occStamp && (under[a] !== occStamp || pit[a] === occStamp) && capC[a] < h ? Math.max(FIX[a], capC[a]) : h; }
    /** The spade's bite: the turf within r of x,z comes loose, all the way down, and is dirt from then on. Returns the cells loosened. */
    function loosen(x, z, r) {
      let n = 0; const i0 = Math.max(0, ci(x - r)), i1 = Math.min(NX - 1, ci(x + r)), j0 = Math.max(0, cj(z - r)), j1 = Math.min(NZ - 1, cj(z + r));
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        if (Math.hypot(X0 + (i + 0.5) * S - x, Z0 + (j + 0.5) * S - z) >= r) continue;
        const a = i + j * NX; if (FIX[a] > 0) { FIX[a] = 0; n++; }
      }
      if (n) { hDirty = true; hVersion++; }
      return n;
    }
    /** Loose dirt lying at x,z, over the turf (0 on untouched ground). */
    const looseAt = (x, z) => free(cellAt(x, z));
    function waterTop(x, z) {
      const ii = ci(x), jj = cj(z); let top = -Infinity;
      for (let dj = -2; dj <= 2; dj++) for (let di = -2; di <= 2; di++) {
        const i = ii + di, j = jj + dj; if (i < 0 || j < 0 || i >= NX || j >= NZ) continue;
        const a = i + j * NX; if (colSt[a] === colStamp && colTop[a] > top) top = colTop[a];
      }
      return top === -Infinity ? top : top + PR * 0.5;
    }
    /**
     * The level of the water standing around x, z: over the columns within r that hold any (and that skip(x, z), if
     * given, does not refuse), the ground plus as deep as that much water would stand, on average; or -Infinity.
     * From how much water there is, not its highest particle: a drop at the top of a splash raises nothing.
     */
    function waterLevel(x, z, r, skip) {
      const n = Math.ceil(r / S), ii = ci(x), jj = cj(z), d1 = PVOL / (S * S); let sum = 0, cnt = 0;
      for (let dj = -n; dj <= n; dj++) for (let di = -n; di <= n; di++) {
        const i = ii + di, j = jj + dj; if (i < 0 || j < 0 || i >= NX || j >= NZ) continue;
        const a = i + j * NX, cx = X0 + (i + 0.5) * S, cz = Z0 + (j + 0.5) * S;
        if (skip && skip(cx, cz)) continue;
        const fa = fci(cx) + fcj(cz) * FNX, sheet = F[fa] > 0.02 ? FB[fa] + F[fa] : -Infinity; // a pool of sheet counts; a film floats nothing (and under a basin it is not the basin's level) // the sheet's surface, where it stands
        if (colSt[a] !== colStamp) { if (sheet === -Infinity) continue; sum += sheet; cnt++; continue; }
        sum += Math.max(hAt(cx, cz) + colN[a] * d1, sheet); cnt++;
      }
      return cnt ? sum / cnt : -Infinity;
    }
    function dry(dt) { const k = T.dryRate * dt; for (let a = 0; a < WET.length; a++) if (WET[a] > 0) WET[a] = Math.max(0, WET[a] - k); }
    // ---- water in a thin sheet on the ground ----
    // Water spread one particle thick no longer moves or draws as particles (each a disc): it joins a sheet,
    // a depth per cell (waterFilmCell) that runs downhill through pipes between cells (the virtual-pipe
    // shallow-water model), keeps a film (waterFilmHold) where it has been and does not spread thinner than
    // that, soaks into dirt and dries. It may stand at any depth (a pool against a heap): turned back into
    // particles where it gathered, it churned, rising and falling back for ever. On a solid standing on the ground the sheet lies on its top; over the solid's edge (a drop of more
    // than waterFilmLedge) it does not flow but pours off, as particles that fall.
    const FS = T.waterFilmCell, FNX = Math.round((X1 - X0) / FS), FNZ = Math.round((Z1 - Z0) / FS), FA = FS * FS;
    const F = new Float32Array(FNX * FNZ), QX = new Float32Array(FNX * FNZ), QZ = new Float32Array(FNX * FNZ);
    const FB = new Float32Array(FNX * FNZ), FK = new Uint8Array(FNX * FNZ), FSC = new Float32Array(FNX * FNZ), SP = new Float32Array(FNX * FNZ);
    const FBp = new Float32Array(FNX * FNZ), FBs = new Int32Array(FNX * FNZ).fill(-9); let filmN = 0; // last step's base, and when it was found
    const LX = new Uint8Array(FNX * FNZ), LZ = new Uint8Array(FNX * FNZ); // a pipe over a ledge: it pours, into SP
    const fBox = { i0: FNX, i1: -1, j0: FNZ, j1: -1 }; // the cells the sheet lies in
    let filmVer = 0;
    const fci = x => clamp(Math.floor((x - X0) / FS), 0, FNX - 1), fcj = z => clamp(Math.floor((z - Z0) / FS), 0, FNZ - 1);
    const restingSolid = o => !o.ball && (!o.vel || o.vel[0] * o.vel[0] + o.vel[1] * o.vel[1] + o.vel[2] * o.vel[2] < 0.09);
    /** What water at height y lies on at x, z: the top of a resting solid just under it, or the ground. */
    function baseAt(x, z, y) {
      let b = hAt(x, z);
      const list = sGrid.get(skey(Math.floor(x), Math.floor(y), Math.floor(z))); if (!list) return b;
      for (const si of list) {
        const o = solids[si]; if (!restingSolid(o) || x < o.lo[0] || x > o.hi[0] || z < o.lo[2] || z > o.hi[2]) continue;
        if (column(o, x, z, 0, 0, 0, 0) && span.top > b && span.top < y + 0.05) b = span.top;
      }
      return b;
    }
    /** The top of the highest resting solid over x, z, or the ground: what the sheet's cell there lies on. */
    function cellTop(x, z) {
      let b = hAt(x, z);
      for (const o of solids) {
        if (!restingSolid(o) || x < o.lo[0] || x > o.hi[0] || z < o.lo[2] || z > o.hi[2]) continue;
        if (column(o, x, z, 0, 0, 0, 0) && span.top > b) b = span.top;
      }
      return b;
    }
    function boxAdd(i, j) { if (i < fBox.i0) fBox.i0 = i; if (i > fBox.i1) fBox.i1 = i; if (j < fBox.j0) fBox.j0 = j; if (j > fBox.j1) fBox.j1 = j; }
    /** Puts vol of water into the sheet at x, z, moving at vx, vz: spread over the cells around it. */
    function deposit(x, z, vol, vx, vz, y = 0) {
      // over the cells within two of it, most in the middle (a particle holds litres: in one cell it would stand as a column)
      const i = fci(x), j = fcj(z), b0 = baseAt(X0 + (i + .5) * FS, Z0 + (j + .5) * FS, y), lg = T.waterFilmLedge; let ws = 0;
      const same = new Uint8Array(25);
      for (let dj = -2; dj <= 2; dj++) for (let di = -2; di <= 2; di++) { const ii = i + di, jj = j + dj; if (ii >= 0 && jj >= 0 && ii < FNX && jj < FNZ) same[di + 2 + (dj + 2) * 5] = !(di || dj) || Math.abs(baseAt(X0 + (ii + .5) * FS, Z0 + (jj + .5) * FS, y) - b0) < lg ? 1 : 0; }
      for (let pass = 0; pass < 2; pass++) for (let dj = -2; dj <= 2; dj++) for (let di = -2; di <= 2; di++) {
        const ii = i + di, jj = j + dj; if (ii < 0 || jj < 0 || ii >= FNX || jj >= FNZ || !same[di + 2 + (dj + 2) * 5]) continue;
        const w = (3 - Math.abs(di)) * (3 - Math.abs(dj));
        if (!pass) { ws += w; continue; }
        const a = ii + jj * FNX; F[a] += vol * w / ws / FA; boxAdd(ii, jj);
      }
      // its motion goes on in the sheet: a stream landing on it pushes it outward
      const a = i + j * FNX, k = T.waterFilmCarry * vol / FS;
      if (i > 0) QX[a - 1] += vx * k * 0.5; QX[a] += vx * k * 0.5;
      if (j > 0) QZ[a - FNX] += vz * k * 0.5; QZ[a] += vz * k * 0.5;
      filmVer++;
    }
    /**
     * A drop of vol m³ at x, y, z moving at vx, vy, vz: whether it is inside a solid. A solid that moves takes the
     * drop's momentum (a jet pushes what it hits).
     */
    function hitSolid(x, y, z, vol, vx, vy, vz) {
      const list = sGrid.get(skey(Math.floor(x), Math.floor(y), Math.floor(z))); if (!list) return false;
      for (const si of list) {
        const o = solids[si]; if (x < o.lo[0] || x > o.hi[0] || y < o.lo[1] || y > o.hi[1] || z < o.lo[2] || z > o.hi[2]) continue;
        if (o.ball) { if (Math.hypot(x - o.ball.x, y - o.ball.y, z - o.ball.z) > o.ball.r) continue; }
        else { const pl = o.pl; let inside = true; for (let k = 0; k < pl.length; k += 4) if (pl[k] * x + pl[k + 1] * y + pl[k + 2] * z > pl[k + 3]) { inside = false; break; } if (!inside) continue; }
        if (onPush && o.body) { const m = T.waterDensity * vol; push.x = vx * m; push.y = vy * m; push.z = vz * m; onPush(o, x, y, z, push); }
        return true;
      }
      return false;
    }
    function filmAt(x, z) { return F[fci(x) + fcj(z) * FNX]; }
    function filmStep(dt0) {
      if (fBox.i1 < 0) return;
      const i0 = Math.max(0, fBox.i0 - 1), i1 = Math.min(FNX - 1, fBox.i1 + 1), j0 = Math.max(0, fBox.j0 - 1), j1 = Math.min(FNZ - 1, fBox.j1 + 1);
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const a = i + j * FNX; FBp[a] = FBs[a] === filmN - 1 ? FB[a] : NaN; FBs[a] = filmN; FB[a] = hAt(X0 + (i + 0.5) * FS, Z0 + (j + 0.5) * FS); FK[a] = 0; }
      // the tops of solids standing on the ground
      const bx0 = X0 + i0 * FS, bx1 = X0 + (i1 + 1) * FS, bz0 = Z0 + j0 * FS, bz1 = Z0 + (j1 + 1) * FS;
      for (const o of solids) {
        if (!restingSolid(o) || o.hi[0] < bx0 || o.lo[0] > bx1 || o.hi[2] < bz0 || o.lo[2] > bz1) continue;
        const si0 = Math.max(i0, fci(o.lo[0])), si1 = Math.min(i1, fci(o.hi[0])), sj0 = Math.max(j0, fcj(o.lo[2])), sj1 = Math.min(j1, fcj(o.hi[2]));
        for (let j = sj0; j <= sj1; j++) for (let i = si0; i <= si1; i++) {
          const a = i + j * FNX, x = X0 + (i + 0.5) * FS, z = Z0 + (j + 0.5) * FS;
          if (column(o, x, z, 0, 0, 0, 0) && span.top > FB[a]) { FB[a] = span.top; FK[a] = 1; }
        }
      }
      // a solid set down over the sheet: the film under it is squeezed out (a film holds next to nothing)
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const a = i + j * FNX; if (F[a] > 0 && FB[a] - FBp[a] > T.waterFilmLedge) { F[a] = 0; QX[a] = QZ[a] = 0; } }
      filmN++;
      // a deep pool's waves outrun one step a frame (cell to cell and back, a churning checkerboard): the sheet takes
      // as many short steps as its deepest water needs to stay under a third of a cell a step
      let fm = 0; for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) if (F[i + j * FNX] > fm) fm = F[i + j * FNX];
      const nSub = clamp(Math.ceil(Math.sqrt(T.gravity * fm) * dt0 / (0.3 * FS)), 1, 8), dt = dt0 / nSub;
      for (let sub = 0; sub < nSub; sub++) {
      const hold = T.waterFilmHold, kd = Math.max(0, 1 - T.waterFilmDrag * dt), c = dt * T.gravity, lg = T.waterFilmLedge, spill = T.waterFilmSpill * FA, bed = T.waterFilmBed * dt, rough = T.waterFilmRough * dt;
      // the pipes: QX[a] runs from a to the cell east of it, QZ[a] to the one south; the level difference drives them.
      // Over a ledge only the higher side gives, as fast as waterFilmSpill takes what it has over its film
      const pipe = (a, b, q) => {
        if (F[a] <= 0 && F[b] <= 0) return 0;
        const d = FB[a] - FB[b];
        if (d > lg) return spill * Math.max(0, F[a] - hold);
        if (d < -lg) return -spill * Math.max(0, F[b] - hold);
        // the pipe is as deep as the water it runs from (a film passes little, a pool much), and the ground holds
        // a thin sheet back far more than a deep one
        // a thin sheet back far more than a deep one, and fast flow far more than slow (turbulent friction: a big slosh
        // dies in a moment, a gentle spread runs on)
        const dl = FB[a] + F[a] - FB[b] - F[b], hf = Math.min(2, Math.max(dl > 0 ? F[a] : F[b], hold));
        const u = Math.abs(q) / (hf * FS), kb = 1 / (1 + (bed + rough * u) / hf);
        return (q * kd + c * hf * dl) * kb;
      };
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const a = i + j * FNX;
        if (i < i1) { QX[a] = pipe(a, a + 1, QX[a]); LX[a] = Math.abs(FB[a] - FB[a + 1]) > lg ? 1 : 0; } else QX[a] = 0;
        if (j < j1) { QZ[a] = pipe(a, a + FNX, QZ[a]); LZ[a] = Math.abs(FB[a] - FB[a + FNX]) > lg ? 1 : 0; } else QZ[a] = 0;
      }
      if (i0 > 0) for (let j = j0; j <= j1; j++) QX[i0 - 1 + j * FNX] = 0;
      if (j0 > 0) for (let i = i0; i <= i1; i++) QZ[i + (j0 - 1) * FNX] = 0;
      // a cell gives no more than it has over the film it keeps
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const a = i + j * FNX;
        const out = Math.max(0, QX[a]) + Math.max(0, QZ[a]) + (i > 0 ? Math.max(0, -QX[a - 1]) : 0) + (j > 0 ? Math.max(0, -QZ[a - FNX]) : 0);
        const avail = Math.max(0, F[a] - hold) * FA;
        FSC[a] = out * dt > avail ? avail / (out * dt) : 1;
      }
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const a = i + j * FNX;
        if (QX[a] > 0) QX[a] *= FSC[a]; else if (QX[a] < 0) QX[a] *= FSC[a + 1];
        if (QZ[a] > 0) QZ[a] *= FSC[a]; else if (QZ[a] < 0) QZ[a] *= FSC[a + FNX];
      }
      const dry = T.waterFilmDry * dt, soak = T.waterSoak * dt;
      let ni0 = FNX, ni1 = -1, nj0 = FNZ, nj1 = -1;
      // what pours over a ledge gathers below it, and leaves as a particle from the edge above
      const pourOff = (a, b, q, ax, az) => { // q > 0: from a down to b
        SP[b] += q * dt; if (SP[b] < PVOL) return;
        SP[b] -= PVOL;
        const x = X0 + ((a % FNX) + 0.5) * FS + ax * FS * 0.6, z = Z0 + (Math.floor(a / FNX) + 0.5) * FS + az * FS * 0.6;
        addP(x + (rng() - 0.5) * 0.02, FB[a] + PR, z + (rng() - 0.5) * 0.02, ax * 0.6, 0, az * 0.6, 0);
      };
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const a = i + j * FNX;
        if (LX[a] && QX[a]) { if (QX[a] > 0) pourOff(a, a + 1, QX[a], 1, 0); else pourOff(a + 1, a, -QX[a], -1, 0); }
        if (LZ[a] && QZ[a]) { if (QZ[a] > 0) pourOff(a, a + FNX, QZ[a], 0, 1); else pourOff(a + FNX, a, -QZ[a], 0, -1); }
      }
      const inX = a => LX[a] ? Math.min(0, QX[a]) : QX[a], outX = a => LX[a] ? Math.max(0, QX[a]) : QX[a]; // over a ledge the lower side gets none of it (it pours)
      const inZ = a => LZ[a] ? Math.min(0, QZ[a]) : QZ[a], outZ = a => LZ[a] ? Math.max(0, QZ[a]) : QZ[a];
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) {
        const a = i + j * FNX;
        // in from the west and north, out to the east and south; across a ledge only the giving side changes
        let f = F[a] + dt * ((i > 0 ? inX(a - 1) : 0) - outX(a) + (j > 0 ? inZ(a - FNX) : 0) - outZ(a)) / FA;
        if (f > 0) {
          const x = X0 + (i + 0.5) * FS, z = Z0 + (j + 0.5) * FS, da = clamp(ci(x), 0, NX - 1) + clamp(cj(z), 0, NZ - 1) * NX;
          if (!FK[a] && H[da] > 0.01) { f -= soak; WET[da] = 1; } // on dirt: it soaks in, and darkens it
          f -= dry;
        }
        F[a] = f > 1e-5 ? f : 0;
        if (F[a] > 0) { if (i < ni0) ni0 = i; if (i > ni1) ni1 = i; if (j < nj0) nj0 = j; if (j > nj1) nj1 = j; }
        else { QX[a] = 0; QZ[a] = 0; }
      }
      fBox.i0 = ni0; fBox.i1 = ni1; fBox.j0 = nj0; fBox.j1 = nj1;
      }
      filmVer++;
    }
    function filmVol() { let v = 0; for (let a = 0; a < F.length; a++) v += F[a]; return v * FA; }
    const fUp = new Uint8Array(MAXP); // a water particle at rest in one layer on the ground: it joins the sheet this step
    /** Water still and one layer deep on the ground, nothing over it: it becomes part of the sheet. */
    function markFilm(dt) {
      const vJoin = T.waterFilmSpeed, vJoinWet = T.waterFilmJoin, hold = T.waterFilmHold;
      for (let i = 0; i < np; i++) {
        fUp[i] = 0; if (ph[i] || (noFilm && noFilm(px[i], py[i], pz[i]))) continue;
        const vx0 = (px[i] - ox[i]) / dt, vz0 = (pz[i] - oz[i]) / dt; if (vx0 * vx0 + vz0 * vz0 > vJoinWet * vJoinWet) continue;
        // on the ground, or (near a solid's face) on a solid's top
        let gnd = hAt(px[i], pz[i]); if (py[i] - PR - gnd > 0.03) { if (bSd[i] > PR * 1.5) continue; gnd = baseAt(px[i], pz[i], py[i]); if (py[i] - PR - gnd > 0.03 || py[i] - PR - gnd < -0.03) continue; }
        const vx = (px[i] - ox[i]) / dt, vy = (py[i] - oy[i]) / dt, vz = (pz[i] - oz[i]) / dt, sp = Math.hypot(vx, vy, vz);
        const f = filmAt(px[i], pz[i]);
        if (sp > (f > hold ? vJoinWet : vJoin)) continue;
        if (cellTop(X0 + (fci(px[i]) + 0.5) * FS, Z0 + (fcj(pz[i]) + 0.5) * FS) > gnd + T.waterFilmLedge) continue; // under a solid: its cell's sheet lies on top of it
        // nothing over it; or, where the sheet already lies, no more than one over it: water landing in a
        // puddle (a stream's foot) runs into it instead of heaping up as particles
        let over = 0; const base = i * MAXN, most = f > hold ? 1 : 0;
        for (let k = 0; k < nbc[i]; k++) { const j = nb[base + k]; if (!ph[j] && py[j] > py[i] + PR && Math.hypot(px[j] - px[i], pz[j] - pz[i]) < PD && ++over > most) break; }
        // and the water standing over it in its column (last step's top) is no more than a layer: under a basin's
        // worth it stays a particle, so a sheet beneath a pool never eats it from below
        const ca = clamp(ci(px[i]), 0, NX - 1) + clamp(cj(pz[i]), 0, NZ - 1) * NX;
        if (over <= most && (colSt[ca] !== colStamp || colTop[ca] - py[i] < PD * 1.2)) fUp[i] = 1;
      }
    }
    // a stream from a nozzle: rings of water leave it, each a particle's spacing behind the last
    let simT = 0, pourT = -1, pourAcc = 0;
    function stream(o, d, dt0) {
      const v = T.waterStreamSpeed, R = T.waterStreamWidth * 0.5;
      const dt = pourT >= 0 && simT - pourT < 0.1 ? simT - pourT : stepDt; pourT = simT;
      if (dt <= 0) return;
      pourAcc += v * dt;
      // across the stream: two directions square to it
      let ex = -d.z, ey = 0, ez = d.x; const el = Math.hypot(ex, ez); if (el < 1e-3) { ex = 1; ez = 0; } else { ex /= el; ez /= el; }
      const fx = d.y * ez - d.z * ey, fy = d.z * ex - d.x * ez, fz = d.x * ey - d.y * ex;
      const n = Math.ceil(R / PD) + 1;
      while (pourAcc >= PD) {
        pourAcc -= PD; const off = 0.6 + pourAcc;
        for (let b = -n; b <= n; b++) for (let a = -n; a <= n; a++) {
          const u = (a + (b & 1) * 0.5) * PD, w = b * PD * 0.866;
          if ((a || b) && u * u + w * w > R * R) continue;
          const j = PD * 0.08, ju = (rng() - 0.5) * j, jw = (rng() - 0.5) * j;
          addP(o.x + d.x * off + ex * (u + ju) + fx * (w + jw), o.y + d.y * off + ey * (u + ju) + fy * (w + jw), o.z + d.z * off + ez * (u + ju) + fz * (w + jw),
            d.x * v, d.y * v, d.z * v, 0);
        }
      }
    }
    /** A stream from o along d: water (phase 0) or dirt (1). */
    function pour(phase, o, d, speed) {
      if (phase === 0) return stream(o, d);
      for (let k = 0; k < T.pourRate; k++) {
        const j = 0.06;
        addP(o.x + d.x * 0.6 + (rng() - 0.5) * j, o.y + d.y * 0.6 + (rng() - 0.5) * j, o.z + d.z * 0.6 + (rng() - 0.5) * j,
          d.x * speed + (rng() - 0.5) * 0.5, d.y * speed + (rng() - 0.5) * 0.5, d.z * speed + (rng() - 0.5) * 0.5, phase);
      }
    }
    /** Pushes particles near P outward (a blow or a landing). */
    function kick(x, y, z, R, speed) {
      wake(x, y, z, R);
      for (let i = 0; i < np; i++) {
        const dx = px[i] - x, dy = py[i] - y, dz = pz[i] - z, d = Math.hypot(dx, dy, dz);
        if (d > R || d < 1e-6) continue;
        const s = speed * (1 - d / R) / d; pvx[i] += dx * s; pvy[i] += Math.abs(dy) * s + speed * 0.3 * (1 - d / R); pvz[i] += dz * s;
      }
    }
    function snapshot() {
      return { np, px: px.slice(0, np), py: py.slice(0, np), pz: pz.slice(0, np), pvx: pvx.slice(0, np), pvy: pvy.slice(0, np), pvz: pvz.slice(0, np), ph: ph.slice(0, np), st: st.slice(0, np), mT: mT.slice(0, np), H: H.slice(), FIX: FIX.slice(), WET: WET.slice(), CV: CV.slice(), TP: TP.slice(), F: F.slice(), QX: QX.slice(), QZ: QZ.slice(), SP: SP.slice(), fBox: { ...fBox } };
    }
    function restore(s) {
      np = s.np; px.set(s.px); py.set(s.py); pz.set(s.pz); pvx.set(s.pvx); pvy.set(s.pvy); pvz.set(s.pvz); ph.set(s.ph); st.set(s.st); mT.set(s.mT); AV.fill(0);
      ox.set(s.px); oy.set(s.py); oz.set(s.pz); pStill.fill(0, 0, np); H.set(s.H); if (s.FIX) FIX.set(s.FIX); WET.set(s.WET); CV.set(s.CV); TP.set(s.TP); cvSet.clear(); for (let a = 0; a < CV.length; a++) if (CV[a] > 0) cvSet.add(a); hDirty = true; hVersion++;
      if (s.F) { F.set(s.F); QX.set(s.QX); QZ.set(s.QZ); SP.set(s.SP); Object.assign(fBox, s.fBox); filmVer++; }
    }
    return {
      PR, PD, S, NX, NZ, X0, Z0, H, FIX, WET, loosen, looseAt, scoop, toss, F, FB, FS, FNX, FNZ, fBox, filmVol, deposit, px,
      get filmVer() { return filmVer; }, py, pz, pvx, pvy, pvz, ph, st, mT, look, AV, nb, nbc, MAXN,
      get np() { return np; },
      get hVersion() { return hVersion; },
      takeDirty() { const d = hDirty; hDirty = false; return d; },
      PVOL, baseAt, hitSolid, remP, hAt, drawH, normalAt, relax, pile, crater, addHeight, addP, fillWater, setSolids, step, waterTop, waterLevel, dry, pour, kick, snapshot, restore, displace, dig, wake, colliderH, surf, thick, CV,
      set onPush(f) { onPush = f; },
      set noFilm(f) { noFilm = f; },
      set onDrag(f) { onDrag = f; },
    };
  }
  window.createGrains = createGrains;
})();
