/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- pools: gibs, blood droplets, splats ----------
const _v = new T.Vector3(), _v2 = new T.Vector3(), _c = new T.Color(), _c2 = new T.Color(), _q = new T.Quaternion(), _e = new T.Euler(), _s = new T.Vector3(), _m = new T.Matrix4();
const ZERO = new T.Matrix4().makeScale(0, 0, 0);
function roomClamp(p, v, pad, onWall) { // keep particles inside the room they are in; shortcut: ignores corridors, fine while doors are shut during fights
  const r = roomAt(p.x, p.z); if (!r) return; const rx = r.cx, rz = r.cz, lx = r.hx - pad, lz = r.hz - pad;
  if (Math.abs(p.z - rz) < r.hz + 1 && Math.abs(p.x - rx) < r.hx + 1) {
    if (p.x < rx - lx) { p.x = rx - lx; v.x = Math.abs(v.x) * 0.3; onWall && onWall(1, 0); } else if (p.x > rx + lx) { p.x = rx + lx; v.x = -Math.abs(v.x) * 0.3; onWall && onWall(-1, 0); }
    if (p.z < rz - lz) { p.z = rz - lz; v.z = Math.abs(v.z) * 0.3; onWall && onWall(0, 1); } else if (p.z > rz + lz) { p.z = rz + lz; v.z = -Math.abs(v.z) * 0.3; onWall && onWall(0, -1); }
  }
}
function makePool(n, geo, mat, grav = 22) {
  const im = new T.InstancedMesh(geo, mat, n); im.instanceMatrix.setUsage(T.DynamicDrawUsage); im.frustumCulled = false;
  for (let i = 0; i < n; i++) { im.setMatrixAt(i, ZERO); im.setColorAt(i, _c.set(0)); } scene.add(im);
  return { im, n, i: 0, p: new Float32Array(n * 3), v: new Float32Array(n * 3), s: new Float32Array(n), life: new Float32Array(n), r: new Float32Array(n * 4), live: new Uint8Array(n), g: grav };
}
const GIBS = makePool(5000, new T.BoxGeometry(1, 1, 1), new T.MeshLambertMaterial());
const DROPS = makePool(4000, new T.BoxGeometry(1, 1, 1), new T.MeshBasicMaterial());
const flameTex = (() => { const c = document.createElement('canvas'); c.width = c.height = 32; const g = c.getContext('2d'), gr = g.createRadialGradient(16, 16, 0, 16, 16, 16);
  gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.4, 'rgba(255,255,255,0.55)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 32, 32); return new T.CanvasTexture(c); })();
const FLAMES = makePool(2000, new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map: flameTex, transparent: true, blending: T.AdditiveBlending, depthWrite: false }), -3); // soft round glows facing the camera, not cubes
FLAMES.shrink = true;
const SPLATS = makePool(1400, new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ color: new T.Color().setScalar(CFG.goreShade), polygonOffset: true, polygonOffsetFactor: -2, depthWrite: false, transparent: true, opacity: 0.92 }));
// AI gore (assets/gore.js): painted blood pools for floors, smears for walls, meat chunks that fly from kills
const GORE_T = { pool: [], smear: [], gib: [] };
{ const TL = new T.TextureLoader(), A = window.AI_GORE || {}; for (const k in GORE_T) GORE_T[k] = (A[k] || []).map((u) => { const t = TL.load(u); t.colorSpace = T.SRGBColorSpace; return t; }); }
// floor gore is drawn unlit: piled-up splats overlap many times over, and a lit material paid for every light in the set on every layer (the frame drops standing in a pool of blood)
const goreMat = (t) => new T.MeshBasicMaterial({ map: t, color: new T.Color().setScalar(CFG.goreShade), polygonOffset: true, polygonOffsetFactor: -2, depthWrite: false, transparent: true, alphaTest: 0.05 });
const POOLS = GORE_T.pool.map((t) => makePool(300, new T.PlaneGeometry(1, 1), goreMat(t))), SMEARS = GORE_T.smear.map((t) => makePool(200, new T.PlaneGeometry(1, 1), goreMat(t)));
const meat = [];
function flingMeat(p, n, spd = 5) { // sprite chunks with simple physics; they come to rest and stay a while
  if (!GORE_T.gib.length) return;
  n = Math.round(n * GORE()); for (let k = 0; k < n; k++) {
    const s = new T.Sprite(new T.SpriteMaterial({ map: GORE_T.gib[Math.random() * GORE_T.gib.length | 0], alphaTest: 0.3 })), sz = 0.22 + Math.random() * 0.2;
    s.scale.set(sz, sz, 1); s.position.copy(p); scene.add(s);
    meat.push({ s, v: new T.Vector3((Math.random() - 0.5) * spd * 2, 2 + Math.random() * spd, (Math.random() - 0.5) * spd * 2), t: 20, sz });
    if (meat.length > 80) scene.remove(meat.shift().s);
  }
}
function updateMeat(dt) {
  for (let i = meat.length - 1; i >= 0; i--) { const m = meat[i], p = m.s.position; m.t -= dt;
    if (m.t <= 0) { scene.remove(m.s); meat.splice(i, 1); continue; }
    if (p.y > floorAt(p.x, p.z) + m.sz / 2 || m.v.y > 0) { m.v.y -= 22 * dt; p.addScaledVector(m.v, dt); m.s.material.rotation += dt * 8 * Math.sign(m.v.x || 1); roomClamp(p, m.v, 0.1, (nx, nz) => { if (m.v.lengthSq() > 1) splat(p.x, p.y, p.z, nx, nz, 0.4 + Math.random() * 0.4); }); // a wet smear where it hits the wall
      const mf = floorAt(p.x, p.z) + m.sz / 2; if (p.y < mf) { p.y = mf; if (Math.abs(m.v.y) > 3) { sfx.splat(0.35); m.v.y *= -0.3; m.v.x *= 0.5; m.v.z *= 0.5; } else { m.v.set(0, 0, 0); splat(p.x, 0, p.z, 0, 0, 0.5 + Math.random() * 0.4); } } }
  }
}
function emit(P, x, y, z, vx, vy, vz, size, col, life) {
  if (P === DROPS && life > 0 && Math.random() >= GORE()) return -1; // blood thinned (or off) by the gore option
  const i = P.i; P.i = (P.i + 1) % P.n;
  P.p[i * 3] = x; P.p[i * 3 + 1] = y; P.p[i * 3 + 2] = z; P.v[i * 3] = vx; P.v[i * 3 + 1] = vy; P.v[i * 3 + 2] = vz;
  P.s[i] = size; P.life[i] = life; P.live[i] = 1; P.r[i * 4] = Math.random() * 6; P.r[i * 4 + 1] = Math.random() * 6; P.r[i * 4 + 2] = (Math.random() - .5) * 20; P.r[i * 4 + 3] = (Math.random() - .5) * 20;
  P.im.setColorAt(i, col); P.im.instanceColor.needsUpdate = true; return i;
}
let splatY = 0;
function splat(x, y, z, nx, nz, size, col, raw) { // raw: use col as given (scorch marks)
  if (Math.random() >= GORE()) return;
  const set = nx || nz ? SMEARS : POOLS, SP = set.length ? set[Math.random() * set.length | 0] : SPLATS; if (set.length) { size *= 1.6; col = raw ? col : col ? _c.copy(col).lerp(_c2.setRGB(1, 1, 1), 0.35) : _c.setRGB(0.75 + Math.random() * 0.25, 0.7, 0.7); }
  const i = SP.i; SP.i = (SP.i + 1) % SP.n; splatY = (splatY + 1) % 50;
  if (nx || nz) { _q.setFromEuler(_e.set(0, Math.atan2(nx, nz), Math.random() * 6)); _v.set(x + nx * 0.02, y, z + nz * 0.02); }
  else { _q.setFromEuler(_e.set(-Math.PI / 2, 0, Math.random() * 6)); _v.set(x, floorAt(x, z) + 0.015 + splatY * 0.0003, z); }
  (SP.own = SP.own || [])[i] = null;
  if (nx || nz) _q.setFromEuler(_e.set(0, Math.atan2(nx, nz), set.length ? (Math.random() - 0.5) * 0.3 : Math.random() * 6)); // smears run downward
  SP.im.setMatrixAt(i, _m.compose(_v, _q, _s.set(size, size * (0.6 + Math.random() * 0.8), 1)));
  SP.im.setColorAt(i, col || _c.setRGB(0.25 + Math.random() * 0.25, 0, 0.01)); SP.im.instanceMatrix.needsUpdate = SP.im.instanceColor.needsUpdate = true;
  if (!raw && !nx && !nz) SP.own[i] = SOAK[SOAK.push({ SP, i, t: 0, p: _v.clone(), q: _q.clone(), sx: _s.x, sy: _s.y, c: new T.Color() }) - 1]; if (SP.own[i]) SP.im.getColorAt(i, SP.own[i].c); // floor blood soaks in: see updateSoak
}
const SOAK = [], _soakC = new T.Color();
function updateSoak(dt) { const B = CFG.bleed; // a fresh splat spreads a little as it soaks in, then darkens from wet red to dried brown
  for (let k = SOAK.length - 1; k >= 0; k--) { const o = SOAK[k]; o.t += dt; if (o.SP.own[o.i] !== o) { SOAK.splice(k, 1); continue; } // its slot was reused by a newer splat
    const g = 1 + B.soakGrow * (1 - (1 - Math.min(1, o.t / B.soakT)) ** 2), d = B.dry * Math.min(1, o.t / B.dryT);
    o.SP.im.setMatrixAt(o.i, _m.compose(o.p, o.q, _s.set(o.sx * g, o.sy * g, 1))); o.SP.im.setColorAt(o.i, _soakC.setRGB(o.c.r * (1 - 0.45 * d), o.c.g * (1 - 0.7 * d), o.c.b * (1 - 0.7 * d)));
    o.SP.im.instanceMatrix.needsUpdate = o.SP.im.instanceColor.needsUpdate = true; if (o.t >= Math.max(B.soakT, B.dryT)) SOAK.splice(k, 1); } }
function blood(p, dir, n, spd = 6) {
  n = Math.round(n * Math.max(1, GORE_K[OPT.gore]));
  for (let k = 0; k < n; k++) {
    const s = spd * (0.3 + Math.random());
    emit(DROPS, p.x, p.y, p.z, dir.x * s + (Math.random() - .5) * 2, dir.y * s + Math.random() * 1.5, dir.z * s + (Math.random() - .5) * 2, // a short, tight spray along the hit
      0.015 + Math.random() * 0.02, _c.setRGB(0.1 + Math.random() * 0.08, 0.003, 0.006), 2.5); // dark, like the stump jets and drips
  }
}
const _hbN = new T.Vector3();
function hitBlood(p, dir, n, spd) { if (FXC.on) { FXK.impact(p, _hbN.copy(dir).negate(), { surface: 'flesh', direction: dir, decal: false }); n = Math.ceil(n / 3); } blood(p, dir, n, spd); } // a shot's blood: the kit's mist and spray, plus a few game drops that land and splat
function sparks(p, n, col) { for (let k = 0; k < n; k++) emit(DROPS, p.x, p.y, p.z, (Math.random() - .5) * 8, Math.random() * 6, (Math.random() - .5) * 8, 0.04, _c.set(col), -0.35); } // negative life = no splat
// a corpse bleeds out: a pool that spreads under the body over a few seconds and stays, so the floor builds up over a fight (CFG.bleed)
const bleeding = [];
function corpsePool(x, z) { const B = CFG.bleed; if (!POOLS.length || Math.random() >= GORE()) return; bleeding.push({ x, z, t: -B.delay, size: B.size[0] + Math.random() * (B.size[1] - B.size[0]), rot: Math.random() * 6, SP: null, i: 0, sy: 0.7 + Math.random() * 0.5 }); }
function updateBleed(dt) { const B = CFG.bleed;
  for (let k = bleeding.length - 1; k >= 0; k--) { const b = bleeding[k]; b.t += dt; if (b.t < 0) continue;
    if (!b.SP) { b.SP = POOLS[Math.random() * POOLS.length | 0]; b.i = b.SP.i; b.SP.i = (b.SP.i + 1) % b.SP.n; b.SP.im.setColorAt(b.i, _c.setRGB(0.42 + Math.random() * 0.15, 0.4, 0.4)); b.SP.im.instanceColor.needsUpdate = true; splatY = (splatY + 1) % 50; b.y = floorAt(b.x, b.z) + 0.012 + splatY * 0.0003; }
    const f = Math.min(1, b.t / B.grow), s = b.size * (1 - (1 - f) ** 2.2); _q.setFromEuler(_e.set(-Math.PI / 2, 0, b.rot));
    b.SP.im.setMatrixAt(b.i, _m.compose(_v.set(b.x, b.y, b.z), _q, _s.set(s, s * b.sy, 1))); b.SP.im.instanceMatrix.needsUpdate = true; if (f >= 1) bleeding.splice(k, 1); }
}
function updatePools(dt) { updateBleed(dt); updateSoak(dt);
  for (const P of [GIBS, DROPS, FLAMES]) {
    const gib = P === GIBS;
    for (let i = 0; i < P.n; i++) {
      if (!P.live[i]) continue;
      const o = i * 3, s = P.s[i];
      _v.set(P.p[o], P.p[o + 1], P.p[o + 2]); _v2.set(P.v[o], P.v[o + 1] - P.g * dt, P.v[o + 2]);
      _v.addScaledVector(_v2, dt);
      if (!gib) {
        if (P.life[i] < 0) { P.life[i] += dt; if (P.life[i] >= 0) { P.live[i] = 0; P.im.setMatrixAt(i, ZERO); continue; } }
        let hit = false;
        roomClamp(_v, _v2, 0.05, (nx, nz) => { if (P.life[i] > 0 && Math.random() < 0.5) splat(_v.x, _v.y, _v.z, nx, nz, 0.15 + s * 4); hit = P.life[i] > 0; });
        if (_v.y < floorAt(_v.x, _v.z) + 0.02 || hit) { if (P.life[i] > 0 && Math.random() < 0.6) splat(_v.x, 0, _v.z, 0, 0, 0.12 + s * 5); P.live[i] = 0; P.im.setMatrixAt(i, ZERO); continue; }
        const sc = P.shrink ? s * Math.min(1, -P.life[i] * 3) : s; P.im.setMatrixAt(i, _m.compose(_v, P === FLAMES ? camera.quaternion : _q.identity(), _s.set(sc * 1.3, sc * 1.8, sc)));
      } else {
        roomClamp(_v, _v2, s, null);
        const gf = floorAt(_v.x, _v.z) + s / 2; if (_v.y < gf) { _v.y = gf; _v2.y = Math.abs(_v2.y) > 2 ? -_v2.y * 0.25 : 0; _v2.x *= 0.6; _v2.z *= 0.6; P.r[i * 4 + 2] *= 0.5; P.r[i * 4 + 3] *= 0.5;
          if (Math.abs(_v2.x) + Math.abs(_v2.z) + Math.abs(_v2.y) < 0.15) { P.live[i] = 0; } } // rests on floor forever (until pool wraps)
        P.r[i * 4] += P.r[i * 4 + 2] * dt; P.r[i * 4 + 1] += P.r[i * 4 + 3] * dt;
        _q.setFromEuler(_e.set(P.r[i * 4], P.r[i * 4 + 1], 0)); P.im.setMatrixAt(i, _m.compose(_v, _q, _s.set(s, s, s)));
      }
      P.p[o] = _v.x; P.p[o + 1] = _v.y; P.p[o + 2] = _v.z; P.v[o] = _v2.x; P.v[o + 1] = _v2.y; P.v[o + 2] = _v2.z;
    }
    P.im.instanceMatrix.needsUpdate = true;
  }
}
