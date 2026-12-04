/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- extra visual effects: tracers, bullet holes, enemy glows, set intro sweep, screen effects (CFG.fx) ----------
const FX = CFG.fx;

// --- tracers: every hitscan shot leaves a short lit streak from the muzzle to where it landed ---
const tracers = Array.from({ length: 24 }, () => { const m = new T.Mesh(new T.BoxGeometry(1, 1, 1), new T.MeshBasicMaterial({ transparent: true, blending: T.AdditiveBlending, depthWrite: false }));
  m.visible = false; scene.add(m); return { m, t: 0 }; });
let tracerI = 0;
function tracer(from, to, col) {
  if (!FX.tracers) return; // switched off in CFG.fx
  const tr = tracers[tracerI++ % tracers.length], L = from.distanceTo(to); if (L < 0.5) return;
  tr.m.position.copy(from).add(to).multiplyScalar(0.5); tr.m.lookAt(to); tr.m.scale.set(FX.tracerW, FX.tracerW, L);
  tr.m.material.color.setHex(col || 0xffd890); tr.m.material.opacity = 1; tr.m.visible = true; tr.t = FX.tracerT;
}

// --- bullet holes: shots that hit walls and floors leave a dark pock mark (oldest reused first) ---
const holeTex = (() => { const c = document.createElement('canvas'); c.width = c.height = 16; const g = c.getContext('2d');
  const gr = g.createRadialGradient(8, 8, 0, 8, 8, 8); gr.addColorStop(0, 'rgba(0,0,0,0.95)'); gr.addColorStop(0.45, 'rgba(10,8,6,0.85)'); gr.addColorStop(0.7, 'rgba(60,50,40,0.5)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
  g.fillStyle = gr; g.fillRect(0, 0, 16, 16); const t = new T.CanvasTexture(c); t.magFilter = T.NearestFilter; return t; })();
const HOLES = new T.InstancedMesh(new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map: holeTex, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4 }), FX.holes);
HOLES.count = 0; HOLES.frustumCulled = false; scene.add(HOLES); let holeI = 0;
const _hn = new T.Vector3(), _hm = new T.Matrix3(), _hq = new T.Quaternion(), _hz = new T.Vector3(0, 0, 1);
function bulletHole(h) {
  if (!h.face) return; _hn.copy(h.face.normal).applyMatrix3(_hm.getNormalMatrix(h.object.matrixWorld)).normalize();
  const s = FX.holeSize * (0.7 + Math.random() * 0.6); _hq.setFromUnitVectors(_hz, _hn);
  HOLES.setMatrixAt(holeI, _m.compose(_v.copy(h.point).addScaledVector(_hn, 0.01), _hq, _s.set(s, s, 1)));
  holeI = (holeI + 1) % FX.holes; HOLES.count = Math.max(HOLES.count, holeI || FX.holes); HOLES.instanceMatrix.needsUpdate = true;
}

// --- enemy glows: each type has its own lit feature, so you can tell them apart across a big set ---
const GLOW = { gunner: [0xffb020, 'visor'], crawler: [0x60ff40, 'eyes'], bloater: [0xff8a20, 'belly'], riot: [0x40a0ff, 'visor'], boss: [0xd040ff, 'eyes'] };
const glowTex = (() => { const c = document.createElement('canvas'); c.width = c.height = 32; const g = c.getContext('2d'), gr = g.createRadialGradient(16, 16, 0, 16, 16, 16);
  gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.35, 'rgba(255,255,255,0.6)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 32, 32); return new T.CanvasTexture(c); })();
function addGlow(e) {
  const G = GLOW[e.type], P = e.parts; if (!G) return; e.glows = [];
  const put = (part, x, y, z, s) => { if (!part) return; const sp = new T.Sprite(new T.SpriteMaterial({ map: glowTex, color: G[0], transparent: true, blending: T.AdditiveBlending, depthWrite: false }));
    sp.position.set(x, y, z); sp.scale.setScalar(s); sp.renderOrder = 20; part.pivot.add(sp); e.glows.push(sp); };
  if (G[1] === 'eyes') { put(P.head, -0.06, 0.14, 0.32, 0.15); put(P.head, 0.06, 0.14, 0.32, 0.15); } // in front of the sprite planes so they are not hidden
  else if (G[1] === 'visor') put(P.head, 0, 0.13, 0.34, 0.3);
  else put(P.torso, 0, 0.15, 0.45, 0.6);
}
function glowsOff(e) { for (const g of e.glows || []) g.visible = false; }

// --- set intro: entering a set, the world holds still while the camera sweeps once round it ---
// the sweep is clocked per frame (capped), so a stall while shaders compile cannot eat it
let introLeft = 0, introLast = 0, introR = null, introA = 0; const _cp = new T.Vector3(), _cq = new T.Quaternion();
function introStart(r) { if (!FX.intro) return; introR = r; introA = Math.atan2(player.pos.z - r.cz, player.pos.x - r.cx); introLeft = FX.intro; introLast = performance.now(); }
function introPose() { // returns true while the sweep owns the camera
  const now = performance.now(); if (introLeft > 0 && state === 'play') introLeft -= Math.min(0.05, (now - introLast) / 1000); introLast = now;
  const left = introLeft; if (left <= 0 || !introR || state !== 'play') return false;
  const k = 1 - left / FX.intro, e = k * k * (3 - 2 * k), r = introR, R = Math.min(r.hx, r.hz) * 0.85, a = introA + Math.PI * 0.6 * e;
  _cp.copy(camera.position); _cq.copy(camera.quaternion);
  camera.position.set(r.cx + Math.cos(a) * R, 7.5 - 4 * e, r.cz + Math.sin(a) * R); camera.lookAt(r.cx, 1.2, r.cz); camera.updateMatrixWorld(); return true;
}
function introRestore() { camera.position.copy(_cp); camera.quaternion.copy(_cq); camera.updateMatrixWorld(); }

// --- screen effects: colour split on big hits, a pulsing red vignette at low health, optional TV scanlines ---
const lowEl = document.createElement('div'); lowEl.style.cssText = 'position:fixed;inset:0;pointer-events:none;z-index:5;opacity:0;background:radial-gradient(ellipse at center,transparent 45%,rgba(140,0,0,.9))'; document.body.appendChild(lowEl);
const crtEl = document.createElement('div'); crtEl.style.cssText = 'position:fixed;inset:0;pointer-events:none;z-index:6;display:none;background:repeating-linear-gradient(0deg,rgba(0,0,0,.22) 0 1px,transparent 1px 3px),radial-gradient(ellipse at center,transparent 60%,rgba(0,0,0,.45))'; document.body.appendChild(crtEl);
let aberT = 0, lastFilter = '';
function aberrate(k) { aberT = Math.max(aberT, Math.min(1, k)); }
function updateScreenFx(dt) {
  aberT = Math.max(0, aberT - dt * 3);
  const px = (aberT * FX.aberPx).toFixed(1), f = ((frenzyOn ? 'saturate(1.8) contrast(1.12) ' : '') + (aberT > 0.02 ? `drop-shadow(${px}px 0 0 rgba(255,0,40,.55)) drop-shadow(-${px}px 0 0 rgba(0,220,255,.55))` : '')).trim();
  if (f !== lastFilter) { lastFilter = f; cv.style.filter = f; }
  const hp = player.hp / CFG.player.hp; lowEl.style.opacity = state === 'play' && !player.dead && hp < FX.lowHp ? ((0.55 + 0.45 * Math.sin(gt * 7)) * (1 - hp / FX.lowHp)).toFixed(2) : '0';
  crtEl.style.display = OPT.crt ? '' : 'none';
}

function updateFx3(dt) {
  for (const tr of tracers) if (tr.t > 0) { tr.t -= dt; tr.m.material.opacity = Math.max(0, tr.t / FX.tracerT); if (tr.t <= 0) tr.m.visible = false; }
  updateScreenFx(dt);
}
