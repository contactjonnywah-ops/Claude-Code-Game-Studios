/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- the entrance: the contestant rises on a lift into the middle of the first set (CFG.entrance) ----------
// The run starts in a lit shaft under the centre of the set: a beat of rumble, the iris doors overhead slide apart, and the lift
// carries you up into the crowd's roar. You can look round on the way up but not move; the first wave waits until you are up.
const ENT = { on: false, t: 0, x: 0, y: 0, z: 0, top: 0, g: null, plat: null, doors: [], done: false };
function shaftTex() { const c = document.createElement('canvas'); c.width = 128; c.height = 64; const g = c.getContext('2d'); g.fillStyle = '#6a6a74'; g.fillRect(0, 0, 128, 64); // steel panels, seams and rivets, grime
  for (let x = 0; x < 128; x += 32) { g.fillStyle = '#16161a'; g.fillRect(x, 0, 2, 64); g.fillStyle = '#9a9aa4'; g.fillRect(x + 2, 0, 1, 64); for (let y = 4; y < 64; y += 10) { g.fillStyle = '#b0b0b8'; g.fillRect(x + 5, y, 2, 2); g.fillRect(x + 26, y, 2, 2); } }
  g.fillStyle = '#16161a'; g.fillRect(0, 31, 128, 2); for (let i = 0; i < 60; i++) { g.fillStyle = `rgba(${Math.random() < 0.5 ? '10,8,6' : '90,60,30'},0.2)`; g.fillRect(Math.random() * 128, Math.random() * 64, 2 + Math.random() * 6, 2 + Math.random() * 10); }
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.wrapS = t.wrapT = T.RepeatWrapping; t.repeat.set(4, CFG.entrance.depth / 2); t.magFilter = T.LinearFilter; return t; }
function entranceStart() { const E = CFG.entrance; if (!E.on || ENT.done || (typeof TEST !== 'undefined' && TEST)) return; const r = rooms[RUN[0]]; ENT.done = true;
  const top = floorAt(r.cx, r.cz), bot = top - E.depth, parts = r.stageParts || [], R = parts.length ? CFG.models.stageD / 2 : E.r, col = new T.Color(r.lay.col), g = new T.Group(); ENT.x = r.cx; ENT.z = r.cz; ENT.R = R; ENT.top = top; ENT.y = bot; ENT.t = 0; ENT.on = true; ENT.g = g; g.frustumCulled = false; scene.add(g); /* not filed for streaming or batching: it moves */
  const wall = new T.Mesh(new T.CylinderGeometry(R + 0.1, R + 0.1, E.depth + 0.4, 24, 1, true), new T.MeshBasicMaterial({ map: shaftTex(), color: 0x707078, fog: false, side: T.BackSide })); wall.position.set(r.cx, bot + E.depth / 2 - 0.2, r.cz); g.add(wall); // the shaft
  const led = new T.MeshBasicMaterial({ color: col.clone().lerp(new T.Color(0xffffff), 0.3), toneMapped: false });
  for (let y = bot + 0.6; y < top - 0.2; y += 1) { const ring = new T.Mesh(new T.TorusGeometry(R + 0.05, 0.035, 4, 32), led); ring.rotation.x = Math.PI / 2; ring.position.set(r.cx, y, r.cz); g.add(ring); } // light rings slide past on the way up
  if (parts.length && r.floor) { const hx = r.hx, hz = r.hz, sh = new T.Shape(); sh.moveTo(-hx, -hz); sh.lineTo(hx, -hz); sh.lineTo(hx, hz); sh.lineTo(-hx, hz); sh.lineTo(-hx, -hz); const hole = new T.Path(); hole.absarc(0, 0, R * 0.96, 0, Math.PI * 2, true); sh.holes.push(hole); // a hole in the floor for the lift: the stage closes it once it is up
    const fg = new T.ShapeGeometry(sh, 48), uv = fg.attributes.uv, P = fg.attributes.position; for (let i = 0; i < uv.count; i++) uv.setXY(i, (P.getX(i) + hx) / (2 * hx), (P.getY(i) + hz) / (2 * hz)); r.floor.geometry.dispose(); r.floor.geometry = fg; }
  const plat = new T.Group(); plat.position.set(r.cx, bot, r.cz); plat.frustumCulled = false; scene.add(plat); ENT.plat = plat; ENT.parts = parts.map((o) => ({ o, y: o.position.y })); // the lift is the set's own stage: it rides up and settles in its place
  for (const P of ENT.parts) { P.o.frustumCulled = false; P.o.position.y = P.y - E.depth; }
  if (!parts.length) { const disc = new T.Mesh(new T.CylinderGeometry(R, R, 0.25, 32), new T.MeshLambertMaterial({ color: 0x3a3a42, emissive: 0x0a0a0e })), rim = new T.Mesh(new T.TorusGeometry(R - 0.06, 0.05, 4, 32), led); disc.position.y = -0.125; rim.rotation.x = Math.PI / 2; rim.position.y = 0.01; plat.add(disc, rim); } // no stage: a plain lift
  const dm = new T.MeshLambertMaterial({ color: 0x2c2c32, emissive: 0x0c0c10, map: (() => { const t = doorTex.clone(); t.needsUpdate = true; t.wrapS = t.wrapT = T.RepeatWrapping; t.repeat.set(3, 3); return t; })(), side: T.DoubleSide });
  ENT.doors = [-1, 1].map((s) => { const d = new T.Mesh(new T.CircleGeometry(R + 0.15, 24, s < 0 ? Math.PI / 2 : -Math.PI / 2, Math.PI), dm); d.rotation.x = -Math.PI / 2; d.position.set(r.cx, top + 0.02, r.cz); g.add(d); return d; }); // the iris overhead, in two halves
  player.pos.set(ENT.x, ENT.y, ENT.z); player.vel.set(0, 0, 0); player.vy = 0; player.pitch = 0.25; sfx.door(); }
function updateEntrance(dt) { if (!ENT.on) return; const E = CFG.entrance, t = (ENT.t += dt), ease = (x) => x * x * (3 - 2 * x);
  if (active) active.waveT = Math.max(active.waveT || 0, 2); // the first wave waits for the contestant
  const k = Math.min(1, Math.max(0, (t - E.wait) / E.open)); ENT.doors.forEach((d, i) => { d.position.x = ENT.x + (i ? 1 : -1) * ease(k) * (ENT.R * 2.1); d.visible = k < 1; }); // the doors slide apart
  if (k > 0 && !ENT.opened) { ENT.opened = true; sfx.door(); crowdHype(0.6); sfx.cheer(); }
  const u = Math.min(1, Math.max(0, (t - E.wait - E.open * 0.6) / E.rise)), y = ENT.top - E.depth + E.depth * ease(u); ENT.y = y; ENT.plat.position.y = y; for (const P of ENT.parts) P.o.position.y = P.y - (ENT.top - y); // smooth: no shake on the ride, the floor rises with you
  if (u >= 1) { ENT.on = false; ENT.y = ENT.top; player.pos.set(ENT.x, ENT.top, ENT.z); player.vy = 0; ENT.plat.position.y = ENT.top + 0.005; for (const P of ENT.parts) { P.o.position.y = P.y; P.o.frustumCulled = true; } sfx.cheer(); sfx.applause && sfx.applause(); crowdHype(1); shake = Math.max(shake, 0.4); shockRing(new T.Vector3(ENT.x, ENT.top + 0.1, ENT.z), 6, 0xffe080); confettiAt(new T.Vector3(ENT.x, ENT.top + 3, ENT.z), 80);
    setTimeout(() => { scene.remove(ENT.g); }, 600); } }
