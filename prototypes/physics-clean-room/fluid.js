// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does breaking a smooth solid by cutting new vertices in at the point of impact, more and further with more force, look and behave like real fracture, without the blocky look of voxels?
// Date: 2026-12-12
//
// Water and dirt, carried over from Rubble Yard. Water is Position Based Fluids (Macklin and
// Muller 2013: poly6 density, spiky gradient, the constraint clamped at >= 0, XSPH viscosity).
// Dirt is a heightfield that slumps past its angle of repose, plus loose grains (the same
// particles in a friction phase) that settle back into it. Both touch any convex solid the room
// hands over each step, and push it back.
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
    let hDirty = true, hVersion = 0;

    const px = new Float32Array(MAXP), py = new Float32Array(MAXP), pz = new Float32Array(MAXP);
    const ox = new Float32Array(MAXP), oy = new Float32Array(MAXP), oz = new Float32Array(MAXP);
    const pvx = new Float32Array(MAXP), pvy = new Float32Array(MAXP), pvz = new Float32Array(MAXP);
    const ph = new Uint8Array(MAXP), pStill = new Uint16Array(MAXP);
    const lam = new Float32Array(MAXP), dpx = new Float32Array(MAXP), dpy = new Float32Array(MAXP), dpz = new Float32Array(MAXP);
    const nb = new Int32Array(MAXP * MAXN), nbc = new Uint8Array(MAXP), pCellOf = new Int32Array(MAXP);
    const pStart = new Int32Array(GN + 1), pOrd = new Int32Array(MAXP), pFill = new Int32Array(GN);
    const colTop = new Float32Array(NX * NZ), colSt = new Int32Array(NX * NZ); let colStamp = 0;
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

    // ---- dirt heightfield ----
    const ci = x => Math.floor((x - X0) / S), cj = z => Math.floor((z - Z0) / S);
    function hAt(x, z) {
      let fx = (x - X0) / S - 0.5, fz = (z - Z0) / S - 0.5;
      fx = clamp(fx, 0, NX - 1.001); fz = clamp(fz, 0, NZ - 1.001);
      const i = fx | 0, j = fz | 0, tx = fx - i, tz = fz - j, a = i + j * NX;
      return (H[a] * (1 - tx) + H[a + 1] * tx) * (1 - tz) + (H[a + NX] * (1 - tx) + H[a + NX + 1] * tx) * tz;
    }
    const nrm = { x: 0, y: 1, z: 0 };
    function normalAt(x, z) {
      const gx = (hAt(x + S, z) - hAt(x - S, z)) / (2 * S), gz = (hAt(x, z + S) - hAt(x, z - S)) / (2 * S);
      const l = Math.hypot(gx, 1, gz); nrm.x = -gx / l; nrm.y = 1 / l; nrm.z = -gz / l; return nrm;
    }
    /** One pass of slumping: any step steeper than the angle of repose sheds its excess downhill. */
    function relax(blocked) {
      const d2r = Math.PI / 180;
      const tsD = Math.tan(T.reposeDry * d2r) * S, tdD = Math.tan(T.reposeDryDyn * d2r) * S;
      const tsW = Math.tan(T.reposeWet * d2r) * S, tdW = Math.tan(T.reposeWetDyn * d2r) * S;
      const k = T.slumpRate * 0.5;
      let moved = 0;
      for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
        const a = i + j * NX;
        if (H[a] <= 0 && (i + 1 >= NX || H[a + 1] <= 0) && (j + 1 >= NZ || H[a + NX] <= 0)) continue;
        for (let s = 0; s < 2; s++) {
          if (s === 0 ? i + 1 >= NX : j + 1 >= NZ) continue;
          const b = s === 0 ? a + 1 : a + NX;
          const d = H[a] - H[b], ad = d < 0 ? -d : d;
          const wet = WET[a] > 0.3 || WET[b] > 0.3;
          if (ad <= (wet ? tsW : tsD)) continue;
          const hi = d > 0 ? a : b, lo = d > 0 ? b : a;
          if (blocked && blocked(lo)) continue; // a solid sits on that cell: dirt does not flow under it
          let amt = (ad - (wet ? tdW : tdD)) * k;
          if (amt > H[hi]) amt = H[hi];
          if (amt <= 1e-6) continue;
          H[hi] -= amt; H[lo] += amt; moved += amt;
        }
      }
      if (moved > 1e-5) { hDirty = true; hVersion++; }
      return moved;
    }
    function addHeight(x, z, vol) {
      const i = ci(x), j = cj(z);
      for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) {
        const ii = i + di, jj = j + dj; if (ii < 0 || jj < 0 || ii >= NX || jj >= NZ) continue;
        const w = (di === 0 ? 0.5 : 0.25) * (dj === 0 ? 0.5 : 0.25);
        H[ii + jj * NX] += vol * w / (S * S);
      }
      hDirty = true; hVersion++;
    }
    /** A cone of dirt. */
    function pile(x, z, r, h) {
      for (let j = 0; j < NZ; j++) for (let i = 0; i < NX; i++) {
        const d = Math.hypot(X0 + (i + 0.5) * S - x, Z0 + (j + 0.5) * S - z);
        if (d < r) H[i + j * NX] = Math.max(H[i + j * NX], h * (1 - d / r));
      }
      hDirty = true; hVersion++;
    }
    /** Digs a bowl of the given volume at x,z; part of it flies as grains along dir, the rest makes the rim. Returns the volume moved. */
    function crater(x, z, vol, dir, speed) {
      const R = clamp(Math.cbrt(vol * 1.3), S, 2.5), depth = vol / (Math.PI * R * R * 0.5);
      let dug = 0;
      const i0 = ci(x - R * 1.6), i1 = ci(x + R * 1.6), j0 = cj(z - R * 1.6), j1 = cj(z + R * 1.6);
      for (let j = Math.max(0, j0); j <= Math.min(NZ - 1, j1); j++) for (let i = Math.max(0, i0); i <= Math.min(NX - 1, i1); i++) {
        const d = Math.hypot(X0 + (i + 0.5) * S - x, Z0 + (j + 0.5) * S - z) / R;
        if (d >= 1) continue;
        const a = i + j * NX, cut = Math.min(H[a], depth * (1 - d * d));
        H[a] -= cut; dug += cut * S * S;
      }
      const thrown = dug * T.craterShare;
      let rim = dug - thrown;
      for (let k = 0; k < 24 && rim > 0; k++) { const a = k / 24 * Math.PI * 2; addHeight(x + Math.cos(a) * R * 1.15, z + Math.sin(a) * R * 1.15, rim / 24); }
      const n = Math.min(400, Math.round(thrown / PVOL));
      for (let k = 0; k < n; k++) {
        const a = rng() * Math.PI * 2, rr = Math.sqrt(rng()) * R * 0.8, up = 0.6 + rng() * 0.8;
        const sp = speed * (0.4 + rng() * 0.6);
        addP(x + Math.cos(a) * rr, hAt(x, z) + PR + rng() * 0.2, z + Math.sin(a) * rr,
          (Math.cos(a) * 0.6 - dir[0] * 0.6) * sp, up * sp, (Math.sin(a) * 0.6 - dir[2] * 0.6) * sp, 1);
      }
      hDirty = true; hVersion++;
      return dug;
    }

    // ---- particles ----
    function addP(x, y, z, vx, vy, vz, phase) {
      if (np >= Math.min(MAXP, T.maxParticles)) return -1;
      const i = np++;
      px[i] = x; py[i] = y; pz[i] = z; ox[i] = x; oy[i] = y; oz[i] = z; pvx[i] = vx; pvy[i] = vy; pvz[i] = vz;
      ph[i] = phase; pStill[i] = 0; return i;
    }
    function remP(i) {
      const j = --np; if (i === j) return;
      px[i] = px[j]; py[i] = py[j]; pz[i] = pz[j]; ox[i] = ox[j]; oy[i] = oy[j]; oz[i] = oz[j];
      pvx[i] = pvx[j]; pvy[i] = pvy[j]; pvz[i] = pvz[j]; ph[i] = ph[j]; pStill[i] = pStill[j];
    }
    /** A block of water at rest, x0..x1 by z0..z1 from y0 up to y1. */
    function fillWater(x0, x1, z0, z1, y0, y1) {
      for (let y = y0 + PR; y < y1; y += PD) for (let z = z0 + PR; z < z1; z += PD) for (let x = x0 + PR; x < x1; x += PD)
        addP(x + (rng() - 0.5) * 0.002, y, z + (rng() - 0.5) * 0.002, 0, 0, 0, 0);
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

    // ---- solids the room hands over each step: convex pieces as world planes, and balls ----
    // solids: [{ pl: Float32Array [nx,ny,nz,d,...], lo:[3], hi:[3], body, ball: {x,y,z,r} | null }]
    let solids = [], sGrid = new Map();
    const SG = 1;
    const skey = (i, j, k) => (i + 64) + 128 * ((j + 8) + 32 * (k + 64));
    function setSolids(list) {
      solids = list; sGrid.clear();
      for (let s = 0; s < list.length; s++) {
        const o = list[s];
        for (let k = Math.floor(o.lo[2] - PR); k <= Math.floor(o.hi[2] + PR); k++)
          for (let j = Math.floor(o.lo[1] - PR); j <= Math.floor(o.hi[1] + PR); j++)
            for (let i = Math.floor(o.lo[0] - PR); i <= Math.floor(o.hi[0] + PR); i++) {
              const key = skey(i, j, k); let a = sGrid.get(key); if (!a) sGrid.set(key, a = []); a.push(s);
            }
      }
    }
    const push = { x: 0, y: 0, z: 0 };
    let onPush = null; // (solid, point, impulse) for two-way coupling, set by the room
    function collideP(i, full) {
      const r = PR;
      if (px[i] < X0 + r) px[i] = X0 + r; else if (px[i] > X1 - r) px[i] = X1 - r;
      if (pz[i] < Z0 + r) pz[i] = Z0 + r; else if (pz[i] > Z1 - r) pz[i] = Z1 - r;
      if (py[i] > TOP) py[i] = TOP;
      const h = hAt(px[i], pz[i]);
      if (py[i] < h + r) {
        const n = normalAt(px[i], pz[i]), d = (h + r - py[i]) * n.y;
        px[i] += n.x * d; py[i] += n.y * d; pz[i] += n.z * d;
        const h2 = hAt(px[i], pz[i]) + r * 0.8; if (py[i] < h2) py[i] = h2;
        const f = ph[i] ? T.dirtFriction : T.waterFloorFriction;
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
        if (o.ball) {
          const dx = px[i] - o.ball.x, dy = py[i] - o.ball.y, dz = pz[i] - o.ball.z, dl = Math.hypot(dx, dy, dz) || 1e-6;
          sd = dl - o.ball.r; nx = dx / dl; ny = dy / dl; nz = dz / dl;
        } else {
          // signed distance to a convex solid: the largest face distance; push out along that face
          const pl = o.pl; sd = -1e9;
          for (let f = 0; f < pl.length; f += 4) {
            const s2 = pl[f] * px[i] + pl[f + 1] * py[i] + pl[f + 2] * pz[i] - pl[f + 3];
            if (s2 > sd) { sd = s2; nx = pl[f]; ny = pl[f + 1]; nz = pl[f + 2]; if (sd > r) break; }
          }
        }
        if (sd >= r) continue;
        const pu = r - sd;
        px[i] += nx * pu; py[i] += ny * pu; pz[i] += nz * pu;
        const f = ph[i] ? 0.5 : 0.05; // friction along the face
        const mx = px[i] - ox[i], my = py[i] - oy[i], mz = pz[i] - oz[i], mn = mx * nx + my * ny + mz * nz;
        px[i] -= (mx - mn * nx) * f; py[i] -= (my - mn * ny) * f; pz[i] -= (mz - mn * nz) * f;
        if (onPush && o.body && T.coupling > 0) {
          const m = (ph[i] ? T.dirtDensity : T.waterDensity) * PVOL * T.coupling * 60; // the push as an impulse over one step
          push.x = -nx * pu * m; push.y = -ny * pu * m; push.z = -nz * pu * m;
          onPush(o, px[i], py[i], pz[i], push);
        }
      }
    }
    function step(dt) {
      const g = T.gravity;
      for (let i = 0; i < np; i++) {
        pvy[i] -= g * dt;
        ox[i] = px[i]; oy[i] = py[i]; oz[i] = pz[i];
        px[i] += pvx[i] * dt; py[i] += pvy[i] * dt; pz[i] += pvz[i] * dt;
        collideP(i, true);
      }
      if (!np) return;
      buildPGrid();
      const eps = T.pbfRelax * gradScale, iters = T.pbfIterations, ms = PD * 0.95, mu = T.dirtStatic;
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
              if (ph[n]) { // positional friction between grains (static, then kinetic)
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
        for (let i = 0; i < np; i++) { px[i] += dpx[i]; py[i] += dpy[i]; pz[i] += dpz[i]; collideP(i, last); }
      }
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
        const sp = Math.hypot(pvx[i], pvy[i], pvz[i]);
        if (sp > 60) { pvx[i] *= 60 / sp; pvy[i] *= 60 / sp; pvz[i] *= 60 / sp; }
        const onGround = py[i] - PR - hAt(px[i], pz[i]) < 0.06;
        if (!ph[i]) {
          if (onGround) { const a = clamp(ci(px[i]), 0, NX - 1) + clamp(cj(pz[i]), 0, NZ - 1) * NX; if (H[a] > 0) WET[a] = 1; }
        } else if (sp < depV && onGround) {
          if (++pStill[i] > depS) { addHeight(px[i], pz[i], PVOL); remP(i); continue; }
        } else pStill[i] = 0;
      }
      // the water's top in each column, for buoyancy
      colStamp++;
      for (let i = 0; i < np; i++) {
        if (ph[i]) continue;
        const ii = ci(px[i]), jj = cj(pz[i]); if (ii < 0 || jj < 0 || ii >= NX || jj >= NZ) continue;
        const a = ii + jj * NX;
        if (colSt[a] !== colStamp) { colSt[a] = colStamp; colTop[a] = py[i]; } else if (py[i] > colTop[a]) colTop[a] = py[i];
      }
    }
    /** The water surface near x,z (the highest water within a few cells), or -Infinity. */
    function waterTop(x, z) {
      const ii = ci(x), jj = cj(z); let top = -Infinity;
      for (let dj = -2; dj <= 2; dj++) for (let di = -2; di <= 2; di++) {
        const i = ii + di, j = jj + dj; if (i < 0 || j < 0 || i >= NX || j >= NZ) continue;
        const a = i + j * NX; if (colSt[a] === colStamp && colTop[a] > top) top = colTop[a];
      }
      return top === -Infinity ? top : top + PR * 0.5;
    }
    function dry(dt) { const k = T.dryRate * dt; for (let a = 0; a < WET.length; a++) if (WET[a] > 0) WET[a] = Math.max(0, WET[a] - k); }
    /** A stream from o along d: water (phase 0) or dirt (1). */
    function pour(phase, o, d, speed) {
      for (let k = 0; k < T.pourRate; k++) {
        const j = 0.06;
        addP(o.x + d.x * 0.6 + (rng() - 0.5) * j, o.y + d.y * 0.6 + (rng() - 0.5) * j, o.z + d.z * 0.6 + (rng() - 0.5) * j,
          d.x * speed + (rng() - 0.5) * 0.5, d.y * speed + (rng() - 0.5) * 0.5, d.z * speed + (rng() - 0.5) * 0.5, phase);
      }
    }
    /** Pushes particles near P outward (a blow or a landing). */
    function kick(x, y, z, R, speed) {
      for (let i = 0; i < np; i++) {
        const dx = px[i] - x, dy = py[i] - y, dz = pz[i] - z, d = Math.hypot(dx, dy, dz);
        if (d > R || d < 1e-6) continue;
        const s = speed * (1 - d / R) / d; pvx[i] += dx * s; pvy[i] += Math.abs(dy) * s + speed * 0.3 * (1 - d / R); pvz[i] += dz * s;
      }
    }
    function snapshot() {
      return { np, px: px.slice(0, np), py: py.slice(0, np), pz: pz.slice(0, np), pvx: pvx.slice(0, np), pvy: pvy.slice(0, np), pvz: pvz.slice(0, np), ph: ph.slice(0, np), H: H.slice(), WET: WET.slice() };
    }
    function restore(s) {
      np = s.np; px.set(s.px); py.set(s.py); pz.set(s.pz); pvx.set(s.pvx); pvy.set(s.pvy); pvz.set(s.pvz); ph.set(s.ph);
      ox.set(s.px); oy.set(s.py); oz.set(s.pz); pStill.fill(0, 0, np); H.set(s.H); WET.set(s.WET); hDirty = true; hVersion++;
    }
    return {
      PR, PD, S, NX, NZ, X0, Z0, H, WET, px, py, pz, pvx, pvy, pvz, ph,
      get np() { return np; },
      get hVersion() { return hVersion; },
      takeDirty() { const d = hDirty; hDirty = false; return d; },
      hAt, normalAt, relax, pile, crater, addHeight, addP, fillWater, setSolids, step, waterTop, dry, pour, kick, snapshot, restore,
      set onPush(f) { onPush = f; },
    };
  }
  window.createGrains = createGrains;
})();
