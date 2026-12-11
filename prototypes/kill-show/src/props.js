/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- the set fights back (CFG.props): props you can shoot, and lighting rigs you can drop on people ----------
// Barrels blow up (and set each other off), crates splinter, speaker stacks spark and die, the studio lamps shatter and their pool of
// light goes dark. Each set also has lighting rigs hung on two chains: shoot one chain and the rig swings down on the other; shoot
// that and it drops, crushing whoever is under it. Pieces register themselves in PROPS as the sets are built (src/scene.js, dressing).
const PROP_HITS = []; // extra things bullets can hit (lamps, chains); the rest are colliders already in wallMeshes
function propReg(kind, r, col, vis, extra) { const C = CFG.props, P = Object.assign({ kind, r, col, vis: vis || [], hp: C.hp[kind], dead: false }, extra || {}); col.userData.prop = P; PROPS.push(P); return P; }
function propRelease(o) { if (typeof BATCH === 'undefined') return; o.traverse((c) => { if (!BATCH.gone.has(c)) return; for (const b of BATCH.list) if (b.mesh.parent && b.ms.includes(c)) { const lay = b.mesh.layers.mask === 1 ? 0 : 1; scene.remove(b.mesh); for (const m of b.ms) { BATCH.gone.delete(m); m.layers.set(lay); } } }); } // a batched piece about to change: its batch is undone now
function propRemove(o) { if (!o) return; propRelease(o); if (o.parent) o.parent.remove(o); const i = wallMeshes.indexOf(o); if (i >= 0) wallMeshes.splice(i, 1); }
function propHit(P, F, p, dir) { if (P.dead) return; P.hp -= F; sparks(p, 4, P.kind === 'light' ? 0xffffff : 0xffcc66); if (P.kind === 'chain') { sfx.hitmark(); } if (P.hp <= 0) propBreak(P, dir); }
function propBreak(P, dir) { P.dead = true; const c = P.col.getWorldPosition(new T.Vector3()), C = CFG.props; propRelease(P.col); for (const v of P.vis) propRelease(v);
  if (P.kind === 'barrel') { propRemove(P.col); for (const v of P.vis) propRemove(v); const pi = P.r.plats.indexOf(P.plat); if (pi >= 0) P.r.plats.splice(pi, 1); P.r.reachG = null; setTimeout(() => explode(c.setY(c.y + 0.05), C.barrelBlast), 60 + Math.random() * 120); } // a chain of barrels goes up one after another
  else if (P.kind === 'crate') { propRemove(P.col); const pi = P.r.plats.indexOf(P.plat); if (pi >= 0) P.r.plats.splice(pi, 1); P.r.reachG = null; sfx.punch(); sfx.splat(); // splinters and dust
    for (let k = 0; k < 26; k++) emit(GIBS, c.x + (Math.random() - 0.5) * P.w, c.y - P.h / 2 + 0.3 + Math.random() * P.h, c.z + (Math.random() - 0.5) * P.w, (Math.random() - 0.5) * 7 + (dir ? dir.x * 3 : 0), 2 + Math.random() * 5, (Math.random() - 0.5) * 7 + (dir ? dir.z * 3 : 0), 0.08 + Math.random() * 0.16, _pc.setRGB(0.42, 0.28, 0.14), 6);
    for (let k = 0; k < 4; k++) fxSprite(_pv.set(c.x + (Math.random() - 0.5) * P.w, c.y - P.h / 2 + 0.5 + Math.random(), c.z + (Math.random() - 0.5) * P.w), 0.8, 2.2, 1.2, false, 0x6a5a48, 0.6); }
  else if (P.kind === 'speaker') { sfx.hzshock && sfx.hzshock(0.7); sfx.glass(); for (const v of P.vis) { v.rotation.z += (Math.random() - 0.5) * 0.25; v.rotation.x += 0.12; v.traverse((m) => { if (m.isMesh) { m.material = m.material.clone(); m.material.color.multiplyScalar(0.35); m.material.emissive && m.material.emissive.setScalar(0); } }); } // it lurches, goes dark
    P.sparkT = C.speakerSparks; PROPS_LIVE.push(P); }
  else if (P.kind === 'light') { sfx.glass(); P.col.material.color.setHex(0x1a1a1a); if (P.cone) P.cone.visible = false; const i = (P.r.cones || []).indexOf(P.conePos); if (i >= 0) P.r.cones.splice(i, 1); // the lamp is out: its shaft and its pool of light go
    for (let k = 0; k < 24; k++) emit(DROPS, c.x, c.y - 0.2, c.z, (Math.random() - 0.5) * 4, -Math.random() * 2, (Math.random() - 0.5) * 4, 0.03, _pc.setRGB(0.9, 0.95, 1), -0.8); sparks(c, 20, 0xffffff);
    if (P.r.floor && CFG.bake.on) setTimeout(() => bakeFloor(P.r, P.r.floor), 30); }
  else if (P.kind === 'chain') rigChain(P); }
function propsBlast(p, R) { for (const P of PROPS) { if (P.dead || P.kind === 'chain' || P.kind === 'light') continue; const c = P.col.getWorldPosition(_pv); if (c.distanceTo(p) < R + 0.6) propHit(P, CFG.props.blastF, c.clone(), c.clone().sub(p).normalize()); } } // explosions set off barrels, smash crates, kill speakers
const PROPS_LIVE = [], _pv = new T.Vector3(), _pc = new T.Color();
// the pieces built before this file ran left their registrations waiting
for (let i = PROPS.length - 1; i >= 0; i--) if (PROPS[i].reg) { const a = PROPS.splice(i, 1)[0].reg; propReg(...a); if (a[0] === 'light') PROP_HITS.push(a[2]); }
// ---------- the lighting rigs ----------
const RIGS = [], rigMat = new T.MeshLambertMaterial({ color: 0x2a2c32, emissive: 0x08080a }), chainMat = new T.MeshLambertMaterial({ color: 0x6a6c74, emissive: 0x101014 }), canMat = new T.MeshLambertMaterial({ color: 0x18181c });
function buildRig(r, x, z) { const C = CFG.props, y = C.rigY, top = CFG.dress.trussY, g = new T.Group(); g.position.set(x, y, z); g.frustumCulled = false; scene.add(g); // a truss bar with lamps, hung on two chains
  const bar = new T.Mesh(new T.BoxGeometry(C.rigW, 0.32, 0.32), rigMat); g.add(bar); const glows = [];
  for (let k = -1; k <= 1; k++) { const can = new T.Mesh(new T.CylinderGeometry(0.16, 0.22, 0.4, 10), canMat); can.position.set(k * C.rigW * 0.33, -0.32, 0); can.rotation.x = 0.35; g.add(can);
    const gl = new T.Sprite(new T.SpriteMaterial({ map: DECOR.glow || lampGlowTex(), color: 0xfff0d0, blending: T.AdditiveBlending, transparent: true, depthWrite: false })); gl.scale.setScalar(0.8); gl.position.set(k * C.rigW * 0.33, -0.55, 0.06); g.add(gl); glows.push(gl); }
  const R = { g, r, glows, state: 'hang', chains: [], v: new T.Vector3(), w: 0, ang: 0, av: 0, pivot: 0 };
  for (const s of [-1, 1]) { const len = top - y, ch = new T.Mesh(new T.CylinderGeometry(0.04, 0.04, len, 6), chainMat); ch.position.set(s * C.rigW * 0.42, len / 2, 0); g.add(ch); const P = propReg('chain', r, ch, [], { rig: R, side: s }); R.chains.push(P); PROP_HITS.push(ch); }
  RIGS.push(R); }
function rigChain(P) { const R = P.rig, C = CFG.props; P.col.visible = false; const i = PROP_HITS.indexOf(P.col); if (i >= 0) PROP_HITS.splice(i, 1); sfx.hitmark(); sparks(P.col.getWorldPosition(_pv), 8, 0xffd080);
  if (R.state === 'hang') { R.state = 'dangle'; R.pivot = -P.side; R.av = P.side * 2.2; sfx.glass(); for (const q of R.chains) if (q !== P) { R.g.updateMatrixWorld(true); scene.attach(q.col); } } // one chain gone: it swings down on the other, which stays hanging straight
  else if (R.state === 'dangle') { R.state = 'fall'; R.v.set(0, 0, 0); for (const q of R.chains) q.col.visible = false; sfx.glass(); } } // both gone: it drops
function updateProps(dt) { const C = CFG.props;
  for (let i = PROPS_LIVE.length - 1; i >= 0; i--) { const P = PROPS_LIVE[i]; P.sparkT -= dt; if (P.sparkT <= 0) { PROPS_LIVE.splice(i, 1); continue; } if (Math.random() < dt * 6) { const c = P.col.getWorldPosition(_pv); sparks(_pv.set(c.x + (Math.random() - 0.5), 1 + Math.random() * 2, c.z + (Math.random() - 0.5)), 6, 0x9fd8ff); if (Math.random() < 0.3) fxSprite(_pv, 0.5, 1.4, 1, false, 0x303030, 0.8); } } // a dead speaker spits sparks and smoke
  for (const R of RIGS) { const g = R.g;
    if (R.state === 'dangle') { const target = R.pivot * Math.PI / 2; R.av += (-(R.ang - target) * 30 - R.av * 2.2) * dt; R.ang += R.av * dt; const px = R.pivot * C.rigW * 0.42; g.position.x += 0; g.rotation.z = R.ang; // swinging from the chain left at one end
      g.children.forEach(() => {}); if (!R.base) R.base = g.position.clone(); _pv.set(px, 0, 0).applyAxisAngle(_rz, R.ang); g.position.set(R.base.x + px - _pv.x, R.base.y - _pv.y, R.base.z); for (const gl of R.glows) gl.material.opacity = Math.random() < 0.15 ? 0.3 : 1; }
    else if (R.state === 'fall') { R.v.y -= 22 * dt; g.position.addScaledVector(R.v, dt); g.rotation.z += (0 - g.rotation.z) * Math.min(1, dt * 3); const fl = floorAt(g.position.x, g.position.z);
      if (g.position.y < fl + 0.25) { g.position.y = fl + 0.25; R.state = 'down'; rigLand(R); } } } }
const _rz = new T.Vector3(0, 0, 1);
function rigLand(R) { const C = CFG.props, p = R.g.position.clone(); sfx.boom(); sfx.glass(); shake = Math.max(shake, 0.7); aberrate(0.3); sparks(p, 50, 0xffd080); for (const gl of R.glows) gl.visible = false; // it hits the floor: whoever was under it is crushed
  for (let k = 0; k < 6; k++) fxSprite(_pv.set(p.x + (Math.random() - 0.5) * C.rigW, 0.4 + Math.random() * 0.6, p.z + (Math.random() - 0.5) * 1.5), 0.8, 2.6, 1.3, false, 0x5a5048, 0.7);
  for (const e of alive()) { const ex = e.root.position.x - p.x, ez = e.root.position.z - p.z; if (Math.abs(ex) < C.rigW / 2 + C.crushR && Math.abs(ez) < C.crushR) { if (e.champ || e.type === 'boss') { e.dmg = (e.dmg || 0) + e.def.hp * 0.5; e.painT = gt + 0.4; } else { killEnemy(e, new T.Vector3(ex, 0, ez).normalize(), 6, 'boom'); addScore(C.crushScore, 'CRUSHED!'); } } }
  if (Math.abs(player.pos.x - p.x) < C.rigW / 2 + C.crushR * 0.8 && Math.abs(player.pos.z - p.z) < C.crushR * 0.8) hurt(C.crushHurt, p); }
// every set gets its rigs, hung over the open floor
for (const r of rooms) { const C = CFG.props; for (let k = 0; k < C.rigs; k++) { for (let t = 0; t < 30; t++) { const x = r.cx + (Math.random() * 2 - 1) * r.hx * 0.55, z = r.cz + (Math.random() * 2 - 1) * r.hz * 0.55; if (Math.hypot(x - r.cx, z - r.cz) < 7 || floorIn(r, x, z) > 0.05 || RIGS.some((q) => q.r === r && q.g.position.distanceTo(_pv.set(x, C.rigY, z)) < 8)) continue; buildRig(r, x, z); break; } } }
