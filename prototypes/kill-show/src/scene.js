/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- renderer / scene ----------
const renderer = new T.WebGLRenderer({ antialias: false });
renderer.useLegacyLights = true;
renderer.toneMapping = T.ACESFilmicToneMapping; renderer.toneMappingExposure = CFG.light.exposure; // filmic curve: brighter mids, contrast kept, highlights roll off instead of clipping
document.body.prepend(renderer.domElement);
const scene = new T.Scene();
scene.background = new T.Color(0x070303);
scene.fog = new T.Fog(0x070303, CFG.light.fogNear, CFG.light.fogFar);
const camera = new T.PerspectiveCamera(75, 1, 0.05, 170);
camera.rotation.order = 'YXZ';
scene.add(camera);
// dynamic resolution (CFG.drs): when frames run slow the render scale drops a step, and creeps back up once there is headroom
const DRS = { k: 1, avg: 1 / 60, t: 0 };
function updateDRS(dt) { const C = CFG.drs; if (!C.on || !(dt > 0) || dt > 0.25) return; DRS.avg += (dt - DRS.avg) * 0.05; if ((DRS.t += dt) < C.every) return; DRS.t = 0;
  const goal = 1 / C.fps, k = DRS.avg > goal * 1.12 ? Math.max(C.min, DRS.k - C.step) : DRS.avg < goal * 0.8 ? Math.min(1, DRS.k + C.step) : DRS.k; if (k !== DRS.k) { DRS.k = k; resize(); } }
function resize() { renderer.setPixelRatio(PIXEL[OPT.pixel] * DRS.k); renderer.setSize(innerWidth, innerHeight); camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix(); }
addEventListener('resize', resize); resize();
const AMB = new T.AmbientLight(0x9a9290, CFG.light.ambient); scene.add(AMB); // neutral fill, so colours read true in the shadows
const HEMI = new T.HemisphereLight(0x9a8a80, 0x2a1210, CFG.light.hemi); scene.add(HEMI); // light from above, dark bounce from the floor: gives shapes a top and a bottom

function canvasTex(w, h, draw, rx = 1, ry = 1) {
  const c = document.createElement('canvas'); c.width = w; c.height = h; draw(c.getContext('2d'), w, h);
  const t = new T.CanvasTexture(c); t.magFilter = T.LinearFilter; t.minFilter = T.LinearMipmapLinearFilter; t.anisotropy = 4;
  t.wrapS = t.wrapT = T.RepeatWrapping; t.repeat.set(rx, ry); t.colorSpace = T.SRGBColorSpace; return t;
}
function grime(g, w, h, n, a) { for (let i = 0; i < n; i++) { g.fillStyle = `rgba(0,0,0,${Math.random() * a})`; g.fillRect(Math.random() * w | 0, Math.random() * h | 0, 1 + Math.random() * 3 | 0, 1 + Math.random() * 2 | 0); } }
// Environment art: denser, grimier studio textures (64px per 4 m). Mipmapped minification stops floor and wall shimmer.
const rnd = (a, b) => a + Math.random() * (b - a);
function stains(g, w, h, n, col, rmax) { for (let i = 0; i < n; i++) { g.fillStyle = col; g.globalAlpha = rnd(0.15, 0.5); g.beginPath(); g.ellipse(rnd(0, w), rnd(0, h), rnd(1, rmax), rnd(1, rmax * 0.7), rnd(0, 3), 0, 7); g.fill(); } g.globalAlpha = 1; }
const floorTex = canvasTex(64, 64, (g) => {
  for (let y = 0; y < 2; y++) for (let x = 0; x < 2; x++) {
    const dark = (x + y) % 2, base = dark ? [52, 14, 16] : [26, 24, 30], v = rnd(-6, 6);
    g.fillStyle = `rgb(${base[0] + v},${base[1] + v},${base[2] + v})`; g.fillRect(x * 32, y * 32, 32, 32);
    g.fillStyle = 'rgba(255,255,255,0.06)'; g.fillRect(x * 32 + 1, y * 32 + 1, 30, 1); g.fillRect(x * 32 + 1, y * 32 + 1, 1, 30); // bevel
    g.fillStyle = 'rgba(0,0,0,0.35)'; g.fillRect(x * 32 + 1, y * 32 + 30, 30, 1); g.fillRect(x * 32 + 30, y * 32 + 1, 1, 30);
    for (let k = 0; k < 6; k++) { g.strokeStyle = 'rgba(255,255,255,0.05)'; g.beginPath(); const sx = x * 32 + rnd(2, 28), sy = y * 32 + rnd(2, 28); g.moveTo(sx, sy); g.lineTo(sx + rnd(-6, 6), sy + rnd(-3, 3)); g.stroke(); } // scuffs
  }
  g.fillStyle = '#080606'; for (const p of [0, 32]) { g.fillRect(p, 0, 1, 64); g.fillRect(0, p, 64, 1); } // grout
  stains(g, 64, 64, 6, '#3a0404', 6); grime(g, 64, 64, 260, 0.5);
}, 70, 70);
const wallTex = canvasTex(64, 96, (g) => {
  g.fillStyle = '#2c2630'; g.fillRect(0, 0, 64, 96);
  for (let y = 8; y < 56; y += 8) for (let x = (y / 8) % 2 ? 0 : 4; x < 64; x += 8) { // acoustic foam wedges
    g.fillStyle = '#3a3240'; g.beginPath(); g.moveTo(x, y); g.lineTo(x + 4, y + 4); g.lineTo(x, y + 8); g.fill();
    g.fillStyle = '#1e1a22'; g.beginPath(); g.moveTo(x + 8, y); g.lineTo(x + 4, y + 4); g.lineTo(x + 8, y + 8); g.fill();
  }
  g.fillStyle = '#16121a'; g.fillRect(0, 0, 64, 7); g.fillRect(0, 56, 64, 3);
  g.fillStyle = '#ff2a55'; g.fillRect(0, 59, 64, 2); g.fillStyle = '#7a1028'; g.fillRect(0, 61, 64, 1); // neon strip
  for (let x = 0; x < 64; x += 32) { // riveted steel wainscot
    g.fillStyle = '#3c3a40'; g.fillRect(x, 62, 32, 34); g.fillStyle = '#4e4c54'; g.fillRect(x + 1, 63, 30, 1); g.fillStyle = '#1c1a20'; g.fillRect(x + 31, 62, 1, 34);
    g.fillStyle = '#6a6870'; for (const [rx, ry] of [[3, 66], [28, 66], [3, 91], [28, 91]]) g.fillRect(x + rx, ry, 2, 2);
  }
  for (let k = 0; k < 4; k++) { const x = rnd(4, 60); g.fillStyle = 'rgba(10,6,4,0.45)'; g.fillRect(x, 7, 1, rnd(6, 40)); } // drips from the top band
  stains(g, 64, 96, 3, '#4a0606', 5); grime(g, 64, 96, 300, 0.45);
});
const ceilTex = canvasTex(32, 32, (g) => {
  g.fillStyle = '#0e0c10'; g.fillRect(0, 0, 32, 32); g.strokeStyle = '#2c2832'; g.lineWidth = 2;
  g.strokeRect(1, 1, 30, 30); g.beginPath(); g.moveTo(1, 1); g.lineTo(31, 31); g.moveTo(31, 1); g.lineTo(1, 31); g.stroke(); // lighting truss
  g.fillStyle = '#4a4650'; for (const p of [[0, 0], [30, 0], [0, 30], [30, 30]]) g.fillRect(p[0], p[1], 2, 2); grime(g, 32, 32, 60, 0.5);
}, 70, 70);
// AI-painted textures (assets/textures.js) are drawn into the same canvases when loaded, so every wall clone updates
for (const [k, tex] of [['floor', floorTex], ['wall', wallTex], ['ceil', ceilTex]]) {
  const uri = (window.AI_TEX || {})[k]; if (!uri) continue;
  const img = new Image(); img.onload = () => { const c = tex.image; c.width = img.width; c.height = img.height; const g = c.getContext('2d'); g.drawImage(img, 0, 0);
    tex.source.needsUpdate = true; if (k !== 'wall') tex.repeat.set(35, 35); /* AI floor/ceiling tiles span 8 m */ }; img.src = uri;
}
const doorTex = canvasTex(32, 32, (g) => { for (let i = -32; i < 64; i += 8) { g.fillStyle = (i / 8) % 2 ? '#111' : '#e0b000'; g.beginPath(); g.moveTo(i, 0); g.lineTo(i + 8, 0); g.lineTo(i + 40, 32); g.lineTo(i + 32, 32); g.fill(); } grime(g, 32, 32, 60, .5); }, 2, 2);
function signTex(text, fg, bg) {
  return canvasTex(128, 32, (g) => { g.fillStyle = bg; g.fillRect(0, 0, 128, 32); g.strokeStyle = fg; g.lineWidth = 2; g.strokeRect(2, 2, 124, 28); g.fillStyle = fg; g.font = 'bold 18px monospace'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText(text, 64, 17); });
}

// ---------- level: 3x3 grid of TV sets ----------
const walls = [];   // AABB colliders {x0,x1,z0,z1}
const wallMeshes = [];
const ext = CFG.gap * (CFG.grid - 1);
const floor = new T.Mesh(new T.PlaneGeometry(420, 420), new T.MeshLambertMaterial({ map: floorTex }));
floor.rotation.x = -Math.PI / 2; floor.position.set(ext / 2, 0, ext / 2); scene.add(floor);

function addWall(cx, cz, sx, sz, h = CFG.wallH) {
  const t = wallTex.clone(); t.needsUpdate = true; t.repeat.set(Math.max(sx, sz) / 4, h / CFG.wallH);
  const m = new T.Mesh(new T.BoxGeometry(sx, h, sz), new T.MeshLambertMaterial({ map: t }));
  m.position.set(cx, h / 2, cz); scene.add(m); wallMeshes.push(m);
  walls.push({ x0: cx - sx / 2, x1: cx + sx / 2, z0: cz - sz / 2, z1: cz + sz / 2, h }); // h: its height, for baked shadows
}
const SIGNS = [['ON AIR', '#ff2a2a', '#200'], ['KILL FOR CASH', '#ffd000', '#210'], ['APPLAUSE', '#ff60ff', '#202'], ['STAY TUNED', '#40e0ff', '#022'], ['BIG MONEY', '#60ff60', '#020'], ['NO REFUNDS', '#ff8020', '#210']];
const LIGHTS = [0xff3355, 0x3388ff, 0xffaa22, 0xff22cc, 0x22ffaa, 0xff5511, 0x8844ff, 0xffee44, 0xff0000];
const rooms = [];
// studio dressing shared by every set
const coneGeo = new T.CylinderGeometry(0.5, 3.2, CFG.wallH - 0.45, 16, 1, true);
const coneMat = (c) => (CFG.vol.on ? volMat(c, 1.6) : (coneMat[c] = coneMat[c] || new T.MeshBasicMaterial({ color: new T.Color(c).lerp(new T.Color(0xfff0d0), 0.6), transparent: true, opacity: 0.13, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide }))); // the studio spots' shafts (src/atmos.js)
const tvCanvas = document.createElement('canvas'); tvCanvas.width = 48; tvCanvas.height = 36;
const tvTex = new T.CanvasTexture(tvCanvas); tvTex.magFilter = tvTex.minFilter = T.NearestFilter; tvTex.generateMipmaps = false; tvTex.colorSpace = T.SRGBColorSpace;
function drawTV() { // static with a LIVE bug and the ratings ticker
  const g = tvCanvas.getContext('2d'), im = g.createImageData(48, 36);
  for (let i = 0; i < im.data.length; i += 4) { const v = Math.random() * 120 | 0; im.data[i] = v + 20; im.data[i + 1] = v; im.data[i + 2] = v + 10; im.data[i + 3] = 255; }
  g.putImageData(im, 0, 0); g.fillStyle = '#c00'; g.fillRect(2, 2, 16, 7); g.fillStyle = '#fff'; g.font = 'bold 7px monospace'; g.fillText('LIVE', 3, 8);
  g.fillStyle = 'rgba(0,0,0,0.7)'; g.fillRect(0, 27, 48, 9); g.fillStyle = '#ffb000'; let sc = 0; try { sc = score; } catch (e) {} /* not declared yet on the first draw */ g.fillText(String(sc).padStart(7, '0'), 4, 34); tvTex.needsUpdate = true;
}
drawTV();
const camMat = new T.MeshLambertMaterial({ color: 0x2a2a30 }), tallyMat = new T.MeshBasicMaterial({ color: 0xff1010 }), tvFrameMat = new T.MeshLambertMaterial({ color: 0x151418 }), tvMat = new T.MeshBasicMaterial({ map: tvTex });
function studioProps(r) {
  for (const [ax, az] of [[-0.84, -0.84], [0.84, 0.84]]) { // TV cameras on tripods, aimed at the stage
    const g = new T.Group(); g.position.set(r.cx + ax * r.hx, floorIn(r, r.cx + ax * r.hx, r.cz + az * r.hz), r.cz + az * r.hz); g.rotation.y = Math.atan2(-ax, -az);
    for (let k = 0; k < 3; k++) { const a = k / 3 * 6.283, leg = new T.Mesh(new T.CylinderGeometry(0.03, 0.03, 1.6), camMat); leg.position.set(Math.cos(a) * 0.35, 0.75, Math.sin(a) * 0.35); leg.rotation.set(Math.sin(a) * 0.4, 0, -Math.cos(a) * 0.4); g.add(leg); }
    const body = new T.Mesh(new T.BoxGeometry(0.5, 0.5, 0.9), camMat); body.position.y = 1.75; g.add(body);
    const lens = new T.Mesh(new T.CylinderGeometry(0.16, 0.2, 0.4, 12), camMat); lens.rotation.x = Math.PI / 2; lens.position.set(0, 1.75, 0.6); g.add(lens);
    const tally = new T.Mesh(new T.BoxGeometry(0.1, 0.06, 0.06), tallyMat); tally.position.set(0, 2.04, 0.3); g.add(tally); scene.add(g);
  }
  for (const s of [-1, 1]) for (const off of [-0.45, 0.45]) { // wall monitors on the side walls
    const x = r.cx + s * (r.hx - 0.1), z = r.cz + off * r.hz, ry = s > 0 ? -Math.PI / 2 : Math.PI / 2;
    const f = new T.Mesh(new T.BoxGeometry(2.4, 1.8, 0.2), tvFrameMat); f.position.set(x, 3.9, z); f.rotation.y = ry; scene.add(f);
    const sc = new T.Mesh(new T.PlaneGeometry(2.1, 1.55), tvMat); sc.position.set(x - s * 0.11, 3.9, z); sc.rotation.y = ry; scene.add(sc);
  }
}
// ---------- arenas: every set has its own layout; the run visits them along a random path ----------
// Platforms are boxes you can stand on (floorAt); anything taller than CFG.player.step needs stairs. Door lanes (|offset| < 4.5
// from each wall's centre) and the middle ~62% of the floor stay clear, so doors and the set hazards always fit.
const platMat = new T.MeshLambertMaterial({ map: (() => { const t = wallTex.clone(); t.needsUpdate = true; t.repeat.set(1, 0.4); return t; })(), color: 0x9a8a80 });
const stairMat = new T.MeshLambertMaterial({ color: 0x5a4a44 }), edgeMat = new T.MeshBasicMaterial({ color: 0xffb000 });
const PROPS = []; // shootable set pieces (src/props.js)
function plat(r, x0, x1, z0, z1, h, mat = platMat, y0 = 0) { // y0: where its box starts (a piece standing on the stage)
  const m = new T.Mesh(new T.BoxGeometry(x1 - x0, h - y0, z1 - z0), mat); m.position.set(r.cx + (x0 + x1) / 2, (y0 + h) / 2, r.cz + (z0 + z1) / 2); scene.add(m); wallMeshes.push(m);
  r.plats.push({ x0: r.cx + x0, x1: r.cx + x1, z0: r.cz + z0, z1: r.cz + z1, h });
  if (mat === platMat) { const e = new T.Mesh(new T.BoxGeometry(x1 - x0 + 0.04, 0.08, z1 - z0 + 0.04), edgeMat); e.position.set(m.position.x, h - 0.03, m.position.z); scene.add(e); m.userData.lip = e; } // lit lip so ledges read
}
function stairs(r, x0, x1, z0, z1, h, axis, dir) { // rises toward +axis (dir 1) or -axis (dir -1), steps <= 0.4 m
  const n = Math.ceil(h / 0.4);
  for (let k = 0; k < n; k++) { const f0 = k / n, f1 = (k + 1) / n, hh = h * (k + 1) / n;
    if (axis === 'x') { const a = dir > 0 ? x0 + (x1 - x0) * f0 : x1 - (x1 - x0) * f1, b = dir > 0 ? x0 + (x1 - x0) * f1 : x1 - (x1 - x0) * f0; plat(r, a, b, z0, z1, hh, stairMat); }
    else { const a = dir > 0 ? z0 + (z1 - z0) * f0 : z1 - (z1 - z0) * f1, b = dir > 0 ? z0 + (z1 - z0) * f1 : z1 - (z1 - z0) * f0; plat(r, x0, x1, a, b, hh, stairMat); } }
}
const SETTEX = {}; // AI wall art for individual sets (assets/settex.js), loaded once per key
function setTex(k) { const uri = k && (window.AI_SETTEX || {})[k]; if (!uri) return null;
  if (!SETTEX[k]) { const t = new T.TextureLoader().load(uri); t.colorSpace = T.SRGBColorSpace; t.magFilter = T.LinearFilter; t.anisotropy = 8; t.wrapS = t.wrapT = T.RepeatWrapping; SETTEX[k] = t; } return SETTEX[k]; }
const pillar = (r, x, z, w = 1.4, h = CFG.wallH) => { addWall(r.cx + x, r.cz + z, w, w, h); if (placeModel('pillar', r.cx + x, 0, r.cz + z, w * 1.15, h, w * 1.15, (r.cx + x + z) % 4 * Math.PI / 2)) wallMeshes[wallMeshes.length - 1].visible = false; }; // the 3D pillar; its box stays as the (hidden) collider and bullet stop
// curved pieces: drawn as true curves; they collide as a chain of small boxes along the curve, and ramps set the floor height through r.floorFns
// Angles are in radians in the floor plane: 0 points along +x, and they turn toward +z.
function arcWall(r, R, a0, a1, h = 3.2, t = 1, ox = 0, oz = 0) { // a wall of thickness t along a circle of radius R round (ox, oz) from the set centre
  const sh = new T.Shape(); sh.absarc(0, 0, R + t / 2, -a0, -a1, true); sh.absarc(0, 0, R - t / 2, -a1, -a0, false); // shape y becomes world -z
  const tex = wallTex.clone(); tex.needsUpdate = true; tex.repeat.set(0.25, 1 / CFG.wallH);
  const g = new T.ExtrudeGeometry(sh, { depth: h, bevelEnabled: false, curveSegments: Math.ceil((a1 - a0) * R / 1.2) }), P = g.getAttribute('position'), U = g.getAttribute('uv');
  for (let i = 0; i < P.count; i++) { const d = ((-Math.atan2(P.getY(i), P.getX(i)) - a0) % (Math.PI * 2) + Math.PI * 2) % (Math.PI * 2); U.setXY(i, d * R, P.getZ(i)); } // UVs in metres: along the curve and up, so it tiles like the straight walls
  const m = new T.Mesh(g, new T.MeshLambertMaterial({ map: tex })); m.userData.arc = true;
  m.rotation.x = -Math.PI / 2; m.position.set(r.cx + ox, 0, r.cz + oz); scene.add(m); wallMeshes.push(m);
  for (let a = a0; a <= a1 + 1e-6; a += Math.min(0.9, t * 0.9) / R) { const x = r.cx + ox + Math.cos(a) * R, z = r.cz + oz + Math.sin(a) * R; walls.push({ h, x0: x - t * 0.55, x1: x + t * 0.55, z0: z - t * 0.55, z1: z + t * 0.55 }); }
}
// a straight wall at any angle rot (0 runs along +x, turning toward +z): drawn as one turned box, it collides as a chain of small boxes along its line
function slantWall(r, x, z, len, t = 1, h = CFG.wallH, rot = 0) { const tex = wallTex.clone(); tex.needsUpdate = true; tex.repeat.set(len / 4, h / CFG.wallH);
  const m = new T.Mesh(new T.BoxGeometry(len, h, t), new T.MeshLambertMaterial({ map: tex })); m.position.set(r.cx + x, h / 2, r.cz + z); m.rotation.y = -rot; scene.add(m); wallMeshes.push(m);
  const st = Math.min(0.9, t * 0.9), e = t * 0.55; for (let s = -len / 2; s <= len / 2 + 1e-6; s += st) { const px = r.cx + x + Math.cos(rot) * s, pz = r.cz + z + Math.sin(rot) * s; walls.push({ h, x0: px - e, x1: px + e, z0: pz - e, z1: pz + e }); } }
// the set's corners (editor, lay.corners: { style: 'cut' | 'round', size }): a diagonal or a quarter-round wall across each corner of the room
const CORNER_LID = new T.MeshLambertMaterial({ color: 0x141214, side: T.DoubleSide });
function cornerSize(r) { const C = r.lay.corners || CFG.arena.corners; if (!C || (C.style !== 'cut' && C.style !== 'round')) return 0; return Math.max(2, Math.min(C.size || 8, r.hx - 5, r.hz - 5, r.lay.corners ? 99 : Math.min(r.hx, r.hz) * CFG.arena.cornerShare)); } // a set without its own corners gets the stadium's rounded ones
function roomCorners(r) { const C = r.lay.corners || CFG.arena.corners; if (!C || (C.style !== 'cut' && C.style !== 'round')) return; const c = cornerSize(r), H = CFG.wallH; r.corner = { style: C.style, c };
  if (C.style === 'round') for (const [sx, sz] of [[1, 1], [-1, 1], [-1, -1], [1, -1]]) { const sh = new T.Shape(), ox = sx * (r.hx - c), oz = sz * (r.hz - c); // a lid over the dead pocket behind each curve, flush with the wall top
    sh.moveTo(sx * (r.hx + 1), sz * (r.hz + 1)); sh.lineTo(sx * (r.hx + 1), oz); for (let k = 0; k <= 16; k++) { const a = k / 16 * Math.PI / 2; sh.lineTo(ox + sx * Math.cos(a) * c, oz + sz * Math.sin(a) * c); } sh.lineTo(ox, sz * (r.hz + 1));
    const lid = new T.Mesh(new T.ShapeGeometry(sh).rotateX(Math.PI / 2), CORNER_LID); lid.position.set(r.cx, H + 0.02, r.cz); scene.add(lid); }
  for (const [sx, sz] of [[1, 1], [-1, 1], [-1, -1], [1, -1]]) { if (C.style === 'round') { const a0 = sx > 0 ? (sz > 0 ? 0 : -Math.PI / 2) : sz > 0 ? Math.PI / 2 : Math.PI; arcWall(r, c, a0, a0 + Math.PI / 2, H, 1, sx * (r.hx - c), sz * (r.hz - c)); }
    else { const ax = sx * r.hx, az = sz * (r.hz - c), bx = sx * (r.hx - c), bz = sz * r.hz; slantWall(r, (ax + bx) / 2, (az + bz) / 2, Math.hypot(bx - ax, bz - az) + 1, 1, H, Math.atan2(bz - az, bx - ax)); } } }
// where enemies can walk from the middle of a set (1 m cells; walls and anything above a step block): spawns cut off by the set's own walls are not used
function reachGrid(r) { if (r.reachG) return r.reachG; const G = 1, nx = Math.ceil(r.hx * 2 / G), nz = Math.ceil(r.hz * 2 / G), x0 = r.cx - r.hx, z0 = r.cz - r.hz, N = nx * nz, block = new Uint8Array(N), ok = new Uint8Array(N);
  const W = walls.filter((b) => b.x1 > x0 && b.x0 < r.cx + r.hx && b.z1 > z0 && b.z0 < r.cz + r.hz);
  for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const x = x0 + (i + 0.5) * G, z = z0 + (j + 0.5) * G; block[j * nx + i] = W.some((b) => b.x0 < x + 0.45 && b.x1 > x - 0.45 && b.z0 < z + 0.45 && b.z1 > z - 0.45) || floorIn(r, x, z) > CFG.player.step ? 1 : 0; }
  const q = []; for (let R = 5; !q.length && R < Math.max(r.hx, r.hz) * 1.5; R += 3) for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; if (!block[c] && !ok[c] && Math.hypot(x0 + (i + 0.5) * G - r.cx, z0 + (j + 0.5) * G - r.cz) < R) { ok[c] = 1; q.push(c); } } // start from the open floor nearest the middle (a raised stage can fill the middle)
  for (let k = 0; k < q.length; k++) { const c = q[k], i = c % nx, j = (c / nx) | 0; for (const [a, b] of [[i + 1, j], [i - 1, j], [i, j + 1], [i, j - 1]]) { if (a < 0 || b < 0 || a >= nx || b >= nz) continue; const n = b * nx + a; if (!ok[n] && !block[n]) { ok[n] = 1; q.push(n); } } }
  return (r.reachG = { G, nx, nz, x0, z0, ok }); }
function canReach(r, x, z) { const g = reachGrid(r), i = Math.floor((x - g.x0) / g.G), j = Math.floor((z - g.z0) / g.G); return i >= 0 && j >= 0 && i < g.nx && j < g.nz && !!g.ok[j * g.nx + i]; }
function spiral(r, lx, lz, r1, r2, H, a0, sweep) { // a ramp winding round a column at (lx, lz) from angle a0, rising H over sweep, then a landing for the rest of the turn
  const sx = r.cx + lx, sz = r.cz + lz, TAU = Math.PI * 2, hAt = (u) => (u < sweep ? H * u / sweep : H);
  r.floorFns.push((x, z) => { const dx = x - sx, dz = z - sz, d = Math.hypot(dx, dz); if (d < r1 || d > r2) return 0; return hAt(((Math.atan2(dz, dx) - a0) % TAU + TAU) % TAU); });
  const N = 64, P = [], UV = [], quad = (a, b, c, d) => { for (const v of [a, b, c, a, c, d]) { P.push(v[0], v[1], v[2]); UV.push(v[3], v[4]); } };
  const pt = (u, rad, y, top) => [sx + Math.cos(a0 + u) * rad, y, sz + Math.sin(a0 + u) * rad, u * rad / 3, top ? rad / 3 : y / 3]; // uv: metres along the curve, across or up
  for (let i = 0; i < N; i++) { const u0 = i / N * TAU, u1 = (i + 1) / N * TAU, h0 = hAt(u0), h1 = hAt(u1);
    quad(pt(u0, r1, h0, 1), pt(u0, r2, h0, 1), pt(u1, r2, h1, 1), pt(u1, r1, h1, 1)); // the walking surface
    quad(pt(u0, r2, 0), pt(u1, r2, 0), pt(u1, r2, h1), pt(u0, r2, h0)); } // the outer skirt down to the floor
  quad(pt(TAU, r1, 0), pt(TAU, r2, 0), pt(TAU, r2, H), pt(TAU, r1, H)); // the drop at the end of the landing
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(P, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(UV, 2)); g.computeVertexNormals();
  const rt = wallTex.clone(); rt.needsUpdate = true; scene.add(new T.Mesh(g, new T.MeshLambertMaterial({ map: rt, color: 0x9a8a80, side: T.DoubleSide })));
  const ct = wallTex.clone(); ct.needsUpdate = true; ct.repeat.set(2, 1); const col = new T.Mesh(new T.CylinderGeometry(r1, r1, CFG.wallH, 20), new T.MeshLambertMaterial({ map: ct })); col.position.set(sx, CFG.wallH / 2, sz); scene.add(col); wallMeshes.push(col);
  walls.push({ x0: sx - r1 * 0.8, x1: sx + r1 * 0.8, z0: sz - r1 * 0.8, z1: sz + r1 * 0.8 });
}
function ring(r, R, y, h) { const m = new T.Mesh(new T.CylinderGeometry(R, R, h, 120, 1, true), new T.MeshLambertMaterial({ color: 0x8a7060, side: T.DoubleSide })); m.position.set(r.cx, y, r.cz); scene.add(m); } // an open band round the set centre (decor)
const crate = (r, x, z, w = 2.6, h = 1.3) => { const M = model('crate'), y0 = floorIn(r, r.cx + x, r.cz + z); plat(r, x - w / 2, x + w / 2, z - w / 2, z + w / 2, y0 + h, M ? HIDDEN : platMat, y0); const col = wallMeshes[wallMeshes.length - 1]; if (M) modelIn('crate', col, w, h, w, (x * 7 + z) % 4 * Math.PI / 2); PROPS.push({ reg: ['crate', r, col, [], { plat: r.plats[r.plats.length - 1], w, h }] }); }; // a cover island you can also hop onto
// The sets come from data (assets/levels.js, edited by hand or in the level editor; a saved editor draft overrides a set in this browser).
// cover props: a hazard-striped oil drum you can hop onto, a static barricade (the pop-up barrier's model) and a studio camera on its pedestal, each on a hidden collider
const propMats = { drum: new T.MeshLambertMaterial({ color: 0xb02018, emissive: 0x200404 }), band: new T.MeshLambertMaterial({ color: 0xffc020, emissive: 0x302000 }), dark: new T.MeshLambertMaterial({ color: 0x24262c }), lens: new T.MeshBasicMaterial({ color: 0x4060a0 }), tally: new T.MeshBasicMaterial({ color: 0xff1010 }) };
function barrel(r, x, z) { const y0 = floorIn(r, r.cx + x, r.cz + z); plat(r, x - 0.45, x + 0.45, z - 0.45, z + 0.45, y0 + 1.1, HIDDEN, y0); const col = wallMeshes[wallMeshes.length - 1], pl = r.plats[r.plats.length - 1], X = r.cx + x, Z = r.cz + z, d = new T.Mesh(new T.CylinderGeometry(0.45, 0.45, 1.1, 14), propMats.drum); d.position.set(X, y0 + 0.55, Z); scene.add(d); const vis = [d];
  for (const y of [0.3, 0.8]) { const b = new T.Mesh(new T.CylinderGeometry(0.47, 0.47, 0.12, 14), propMats.band); b.position.set(X, y0 + y, Z); scene.add(b); vis.push(b); } PROPS.push({ reg: ['barrel', r, col, vis, { plat: pl }] }); } // registered once src/props.js is up
function barricade(r, x, z, axis = 'x') { const L = CFG.dress.barL, H = CFG.dress.barH, along = axis !== 'z'; addWall(r.cx + x, r.cz + z, along ? L : 0.9, along ? 0.9 : L, H); const m = wallMeshes[wallMeshes.length - 1];
  if (model('barrier')) { m.material = HIDDEN; modelIn('barrier', m, L, H, 0.9, along ? 0 : Math.PI / 2); } }
function studioCam(r, x, z, rot) { const X = r.cx + x, Z = r.cz + z, ry = rot ?? Math.atan2(-x, -z); addWall(X, Z, 1.1, 1.1, 2.2); wallMeshes[wallMeshes.length - 1].material = HIDDEN; // faces the centre unless turned
  const g = new T.Group(); g.position.set(X, 0, Z); g.rotation.y = ry; scene.add(g); const add = (geo, mat, px, py, pz, rx = 0) => { const m = new T.Mesh(geo, mat); m.position.set(px, py, pz); m.rotation.x = rx; g.add(m); };
  add(new T.CylinderGeometry(0.55, 0.65, 0.2, 10), propMats.dark, 0, 0.1, 0); add(new T.CylinderGeometry(0.1, 0.12, 1.3, 8), propMats.dark, 0, 0.85, 0); add(new T.BoxGeometry(0.6, 0.55, 0.95), propMats.dark, 0, 1.7, 0);
  add(new T.CylinderGeometry(0.2, 0.24, 0.45, 12), propMats.dark, 0, 1.7, 0.66, Math.PI / 2); add(new T.CircleGeometry(0.17, 12), propMats.lens, 0, 1.7, 0.89); add(new T.BoxGeometry(0.12, 0.08, 0.06), propMats.tally, 0.18, 2.02, 0.4); }
// an image prop (set editor): a flat standing picture, a sign, poster or cut-out (transparent PNGs keep their shape), w x h m, its bottom y m up, facing rot (default: the centre)
function imageProp(r, x, z, w = 2, h = 2, rot, img, y = 0) { const src = imgSrc(img); if (!src) return; const t = new T.TextureLoader().load(src); t.colorSpace = T.SRGBColorSpace;
  const m = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshLambertMaterial({ map: t, transparent: true, alphaTest: 0.4, side: T.DoubleSide })); m.position.set(r.cx + x, y + h / 2, r.cz + z); m.rotation.y = rot ?? Math.atan2(-x, -z); scene.add(m); }
// a 3D set piece from assets/models.js (set editor 'model' piece): h m tall, turned rot, its bottom y m up; solid 'block' (a wall box),
// 'round' (a ring wall up to its top tier, 84% of h, so whatever stands on top can be shot), 'plat' (a box you can stand on) or 'none'
function modelPiece(r, x, z, key, h = 2, rot = 0, solid = 'block', y = 0, wide, anim = 'none', speed = 1) { const M = model(key); if (!M) return; const k = h / M.size[1], kw = wide ? wide / M.size[0] : k, w = M.size[0] * kw, d = M.size[2] * kw, X = r.cx + x, Z = r.cz + z; // wide: its width in m (squashes or stretches it against h)
  if (solid === 'shell') return shellPiece(r, M, X, y, Z, w, h, d, rot);
  const o = placeModel(key, X, y, Z, w, h, d, rot); if (o && anim !== 'none') animate(r, o, anim, speed, X, y + h, Z, h); const c = Math.abs(Math.cos(rot)), s = Math.abs(Math.sin(rot)), bw = w * c + d * s, bd = w * s + d * c;
  if (solid === 'block') { addWall(X, Z, bw, bd, y + h); wallMeshes[wallMeshes.length - 1].material = HIDDEN; }
  else if (solid === 'plat') plat(r, x - bw / 2, x + bw / 2, z - bd / 2, z + bd / 2, y + h, HIDDEN);
  else if (solid === 'round') { arcWall(r, Math.max(w, d) / 2 * 0.92 - 0.5, 0, Math.PI * 2, y + h * 0.84, 1, x, z); wallMeshes.pop().material = HIDDEN; // you walk into its base
    for (const [y0, y1, rad] of modelProfile(M, 14, 0.84)) { const c = new T.Mesh(new T.CylinderGeometry(rad * k, rad * k, (y1 - y0) * k, 24), HIDDEN); c.position.set(X, y + (y0 + y1) / 2 * k, Z); scene.add(c); wallMeshes.push(c); } } return o; } // shots stop at its real outline, tier by tier
// ---------- detail pieces (set editor): lights, floor decals, effect emitters, animated models; decoration only, none of them collide ----------
// A placed light gets a glow sprite; the real lights are a small fixed pool (CFG.decor.lights) handed to the placed lights nearest the player
// each frame (a constant light count avoids shader recompiles). updateDecor (src/sets.js) runs the pool, the flicker, the emitters and the motion.
const DECOR = { pool: Array.from({ length: CFG.decor.lights }, () => { const l = new T.PointLight(0xffffff, 0, 10, 1.4); scene.add(l); return l; }), glow: null };
function lightPiece(r, x, z, y = 3, color = 0xffb060, power = 2, range = 10, flicker = 0) {
  if (!DECOR.glow) { const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'), gr = g.createRadialGradient(32, 32, 0, 32, 32, 32); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.25, 'rgba(255,255,255,0.5)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 64); DECOR.glow = new T.CanvasTexture(c); }
  const s = new T.Sprite(new T.SpriteMaterial({ map: DECOR.glow, color, blending: T.AdditiveBlending, transparent: true, depthWrite: false })); s.scale.setScalar(0.6 + power * 0.25); s.position.set(r.cx + x, y, r.cz + z); scene.add(s);
  volCone(r.cx + x, y, r.cz + z, color, power); // its shaft of light down to the floor
  (r.lights = r.lights || []).push({ x: r.cx + x, y, z: r.cz + z, color, power, range, flicker, glow: s }); }
let decalN = 0;
function decalPiece(r, x, z, w = 3, rot = 0, img = 'gen:blood', opacity = 0.85) { const src = decalSrc(img) || imgSrc(img); if (!src) return; const t = new T.TextureLoader().load(src); t.colorSpace = T.SRGBColorSpace;
  const m = new T.Mesh(new T.PlaneGeometry(w, w), new T.MeshLambertMaterial({ map: t, transparent: true, opacity, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -3 }));
  m.rotation.set(-Math.PI / 2, 0, rot); m.position.set(r.cx + x, 0.02 + (decalN++ % 20) * 0.001, r.cz + z); scene.add(m); (r.decals = r.decals || []).push(m); } // laid in order, each a hair above the last
function fxPiece(r, x, z, y = 0.2, effect = 'steam', rate = 1) { (r.fx = r.fx || []).push({ x: r.cx + x, y, z: r.cz + z, effect, rate, t: Math.random() }); }
function animate(r, o, kind, speed, X, topY, Z, h) { let t = o; // swinging hangs from its top; the rest turn or float where they stand
  if (kind === 'swing') { t = new T.Group(); t.position.set(X, topY, Z); scene.add(t); scene.remove(o); o.position.set(0, -h, 0); t.add(o); }
  (r.anims = r.anims || []).push({ o: t, kind, speed, y0: t.position.y, r0: t.rotation.y, ph: Math.random() * 6 }); }
// a whole-arena model (solid 'shell'): doorways are cut through it at the set's four doors, shots hit its own mesh, and walking collision
// comes from a height map on a 0.5 m grid - per cell the lowest overhead surface (an archway's underside) and the highest floor under it;
// floor above 1.2 m is wall, a step to 1.2 m is a ledge, and anything outside the model's footprint is wall (doorways excepted)
function shellPiece(r, M, X, y, Z, w, h, d, rot) {
  const kx = w / M.size[0], ky = h / M.size[1], kz = d / M.size[2], P = M.g.getAttribute('position'), Nm = M.g.getAttribute('normal'), I = M.g.getIndex().array;
  const o = new T.Group(), m = new T.Mesh(M.g, M.mat); o.position.set(X, y, Z); o.rotation.y = rot; m.scale.set(kx, ky, kz); m.position.set(-(M.min[0] + M.size[0] / 2) * kx, -M.min[1] * ky, -(M.min[2] + M.size[2] / 2) * kz); o.add(m); o.updateMatrixWorld(true);
  const W = new Float32Array(P.count * 3), v = new T.Vector3(); for (let i = 0; i < P.count; i++) { v.fromBufferAttribute(P, i).applyMatrix4(m.matrixWorld); W[i * 3] = v.x; W[i * 3 + 1] = v.y; W[i * 3 + 2] = v.z; }
  const hw = CFG.doorW / 2 + 0.4, L = 8, lanes = [[r.cx, r.cz - r.hz, 0, 1], [r.cx, r.cz + r.hz, 0, -1], [r.cx - r.hx, r.cz, 1, 0], [r.cx + r.hx, r.cz, -1, 0]].map(([dx, dz, ix, iz]) => (iz
    ? { x0: dx - hw, x1: dx + hw, z0: Math.min(dz, dz + iz * L), z1: Math.max(dz, dz + iz * L) } : { x0: Math.min(dx, dx + ix * L), x1: Math.max(dx, dx + ix * L), z0: dz - hw, z1: dz + hw }));
  const inLane = (x, z) => lanes.some((b) => x > b.x0 && x < b.x1 && z > b.z0 && z < b.z1), keep = [];
  for (let t = 0; t < I.length; t += 3) { const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3; if (inLane((W[a] + W[b] + W[c]) / 3, (W[a + 2] + W[b + 2] + W[c + 2]) / 3) && Math.max(W[a + 1], W[b + 1], W[c + 1]) > 0.6) continue; keep.push(I[t], I[t + 1], I[t + 2]); } // the doorways
  const g = new T.BufferGeometry(); for (const k of ['position', 'normal', 'uv']) g.setAttribute(k, M.g.getAttribute(k)); g.setIndex(keep); g.computeBoundingSphere(); m.geometry = g; m.userData.keep = true; scene.add(o); wallMeshes.push(m);
  const G = 0.5, nx = Math.ceil(r.hx * 2 / G), nz = Math.ceil(r.hz * 2 / G), x0 = r.cx - r.hx, z0 = r.cz - r.hz, N = nx * nz, top = new Float32Array(N).fill(1e9), ground = new Float32Array(N).fill(-1);
  const raster = (pass) => { for (let t = 0; t < keep.length; t += 3) { const ia = keep[t], ib = keep[t + 1], ic = keep[t + 2], up = Nm.getY(ia) + Nm.getY(ib) + Nm.getY(ic) > 0; if ((pass === 0) === up) continue;
    const ax = W[ia * 3], ay = W[ia * 3 + 1], az = W[ia * 3 + 2], bx = W[ib * 3], by = W[ib * 3 + 1], bz = W[ib * 3 + 2], cx2 = W[ic * 3], cy = W[ic * 3 + 1], cz2 = W[ic * 3 + 2], dd = (bz - cz2) * (ax - cx2) + (cx2 - bx) * (az - cz2); if (Math.abs(dd) < 1e-9) continue;
    const i0 = Math.max(0, Math.floor((Math.min(ax, bx, cx2) - x0) / G)), i1 = Math.min(nx - 1, Math.floor((Math.max(ax, bx, cx2) - x0) / G)), j0 = Math.max(0, Math.floor((Math.min(az, bz, cz2) - z0) / G)), j1 = Math.min(nz - 1, Math.floor((Math.max(az, bz, cz2) - z0) / G));
    for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const px = x0 + (i + 0.5) * G, pz = z0 + (j + 0.5) * G, l1 = ((bz - cz2) * (px - cx2) + (cx2 - bx) * (pz - cz2)) / dd, l2 = ((cz2 - az) * (px - cx2) + (ax - cx2) * (pz - cz2)) / dd, l3 = 1 - l1 - l2;
      if (l1 < -1e-4 || l2 < -1e-4 || l3 < -1e-4) continue; const hh = l1 * ay + l2 * by + l3 * cy, c = j * nx + i;
      if (pass === 0) { if (hh > 0.6) top[c] = Math.min(top[c], hh); } else if (hh < top[c]) ground[c] = Math.max(ground[c], hh); } } };
  raster(0); raster(1); // overhead undersides first, then the floor under them
  const kind = (c) => { const i = c % nx, j = (c / nx) | 0; if (inLane(x0 + (i + 0.5) * G, z0 + (j + 0.5) * G)) return 0; return ground[c] < -0.5 || ground[c] > 1.2 ? 2 : ground[c] > CFG.player.step ? 1 : 0; };
  for (let j = 0; j < nz; j++) for (let i = 0; i < nx;) { const c = j * nx + i, k = kind(c); let e = i + 1; // runs along each row: walls, and ledges of about one height
    while (e < nx && kind(j * nx + e) === k && (k !== 1 || Math.abs(ground[j * nx + e] - ground[c]) < 0.1)) e++;
    const b = { x0: x0 + i * G, x1: x0 + e * G, z0: z0 + j * G, z1: z0 + (j + 1) * G }; if (k === 2) walls.push(b); else if (k === 1) r.plats.push(Object.assign(b, { h: ground[c] })); i = e; }
}
// a round model's outline from the side: n bands up to `top` of its height, each with the widest radius in it (model units), for a stepped shot collider
function modelProfile(M, n, top) { const P = M.g.getAttribute('position'), cx = M.min[0] + M.size[0] / 2, cz = M.min[2] + M.size[2] / 2, R = new Float32Array(n), H = M.size[1] * top;
  for (let i = 0; i < P.count; i++) { const v = P.getY(i) - M.min[1]; if (v >= H) continue; const b = Math.min(n - 1, Math.floor(v / H * n)); R[b] = Math.max(R[b], Math.hypot(P.getX(i) - cx, P.getZ(i) - cz)); }
  return [...R].map((rad, b) => [b * H / n, (b + 1) * H / n, rad]).filter((q) => q[2] > 0); }
const PIECES = { crate, plat, stairs, pillar, arcWall, spiral, ring, barrel, barricade, camera: studioCam, image: imageProp, model: (r, ...a) => { const w0 = walls.length, m0 = wallMeshes.length, o = modelPiece(r, ...a); if (a[2] === 'cake' && o) r.cake = { o, w0, w1: walls.length, m0, m1: wallMeshes.length, h: a[3] ?? 2 }; }, light: lightPiece, decal: decalPiece, fx: fxPiece, wall: (r, x, z, sx, sz, h, rot) => (rot ? slantWall(r, x, z, sx, sz, h ?? undefined, rot) : addWall(r.cx + x, r.cz + z, sx, sz, h ?? undefined)) }; // rot: a wall at an angle (sx its length, sz its thickness)
const MATS = { '@stairMat': stairMat };
function buildSet(r, items) { for (const [k, ...a] of items) { const f = PIECES[k]; if (f) f(r, ...a.map((v) => (v === null ? undefined : MATS[v] || v))); } }
// The pool: the file's sets plus any made in the editor ('killshow-custom-sets'); a saved draft's items and set options (trap, ban) win
const lsJSON = (k) => { try { return JSON.parse(localStorage.getItem(k) || 'null'); } catch (e) { return null; } };
const IMGS = Object.assign({}, window.LEVEL_IMAGES || {}, lsJSON('killshow-images') || {}), imgSrc = (id) => (IMGS[id] || {}).src; // the editor's image library (and images an exported levels.js carries)
// a test set ("test": true) plays only when asked for by name (?set=NAME)
const POOL = [...(window.LEVELS || []), ...(lsJSON('killshow-custom-sets') || [])].filter((L) => !L.test || L.name === new URLSearchParams(location.search).get('set')).map((L) => { const d = fitDraft(lsJSON('killshow-level-' + L.name), L) || {};
  const items = d.items || L.items || []; return Object.assign({}, L, d.props || {}, { items, build(r) { buildSet(r, items); roomCorners(r); } }); });
// A run uses grid² sets: all of them when the pool holds no more; otherwise the first and the finale (the file's last set) and a random pick of the rest, in pool order
const LAYOUTS = (() => { const N = CFG.grid ** 2, last = (window.LEVELS || []).filter((L) => !L.test).slice(-1)[0], fin = POOL.find((P) => last && P.name === last.name); let list = POOL.slice();
  if (list.length > N) { const mid = list.slice(1).filter((L) => L !== fin).map((L) => [Math.random(), L]).sort((a, b) => a[0] - b[0]).slice(0, N - 2).map((p) => p[1]); list = [list[0], ...POOL.filter((L) => mid.includes(L)), fin]; }
  const q = new URLSearchParams(location.search).get('set'), L = POOL.find((P) => P.name === q); // ?set=NAME (the editor's Play button) makes that set the first one
  if (L) { list = list.filter((P) => P !== L); if (list.length >= N) list.splice(list.length - 2, 1); list.unshift(L); } return list; })();
// A random path from set 1 that visits every set once, moving only between neighbours; each set takes the layout for its place in the run
function runPath() {
  const N = CFG.grid, path = [0], seen = new Set(path);
  const nb = (i) => [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([dx, dz]) => [i % N + dx, (i / N | 0) + dz]).filter(([x, z]) => x >= 0 && z >= 0 && x < N && z < N).map(([x, z]) => z * N + x);
  const step = () => { if (path.length === N * N) return true;
    for (const i of nb(path[path.length - 1]).filter((i) => !seen.has(i)).sort(() => Math.random() - 0.5)) { seen.add(i); path.push(i); if (step()) return true; seen.delete(i); path.pop(); }
    return false; };
  step(); return path;
}
const RUN = runPath(), LAY = []; RUN.forEach((id, k) => { LAY[id] = LAYOUTS[k]; });
function roomAt(x, z) { const gx = Math.round(x / CFG.gap), gz = Math.round(z / CFG.gap); return gx >= 0 && gz >= 0 && gx < CFG.grid && gz < CFG.grid ? rooms[gz * CFG.grid + gx] : null; }
const HALLS = []; // the corridors between sets: [along z?, x, z, start, end, wall offset]
const hasStage = (lay) => lay.stage !== false && (lay.stage === true || lay.stageH != null || lay === LAYOUTS[0]); // the centre stage: the first set (it is the entrance lift), or a set that asks for one
const stageTop = (lay) => lay.stageH ?? CFG.models.stageH; // the centre stage's height: the set's own (editor), else the default
function stageRings(top) { // the steps round a stage too high to walk up: evenly spaced, each comfortably under the step-up limit, outermost first
  const n = Math.ceil(top / (CFG.player.step * 0.85)), out = []; if (n < 2) return out;
  for (let k = 1; k < n; k++) out.push({ h: top * k / n, R: CFG.models.stageD / 2 + CFG.models.stageStep * (n - k) / (n - 1) }); return out; }
function stageSideTex() { if (stageSideTex.t) return stageSideTex.t; const c = document.createElement('canvas'); c.width = 256; c.height = 32; const g = c.getContext('2d'); g.fillStyle = '#5a5c64'; g.fillRect(0, 0, 256, 32); // brushed steel panels
  for (let y = 0; y < 32; y++) { g.fillStyle = `rgba(255,255,255,${Math.random() * 0.06})`; g.fillRect(0, y, 256, 1); } for (let x = 0; x < 256; x += 32) { g.fillStyle = '#2a2c32'; g.fillRect(x, 0, 2, 32); g.fillStyle = '#8a8c94'; g.fillRect(x + 2, 0, 1, 32); g.fillStyle = '#b0b2ba'; for (const y of [5, 26]) { g.fillRect(x + 7, y, 2, 2); g.fillRect(x + 23, y, 2, 2); } }
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.wrapS = T.RepeatWrapping; t.repeat.set(6, 1); return (stageSideTex.t = t); }
function stageTopTex(col) { const c = document.createElement('canvas'); c.width = c.height = 512; const g = c.getContext('2d'), m = 256, css = '#' + col.clone().lerp(new T.Color(0xffffff), 0.2).getHexString(); // the stage floor, seen from above
  g.fillStyle = '#34343c'; g.fillRect(0, 0, 512, 512); for (let i = 0; i < 4000; i++) { g.fillStyle = `rgba(${Math.random() < 0.5 ? '255,255,255' : '0,0,0'},0.05)`; g.fillRect(Math.random() * 512, Math.random() * 512, 2, 2); } // rubber grit
  for (let k = 0; k < 16; k++) { g.save(); g.translate(m, m); g.rotate(k * Math.PI / 8); g.fillStyle = k % 2 ? '#3c3c46' : '#30303a'; g.beginPath(); g.moveTo(0, 0); g.arc(0, 0, 250, 0, Math.PI / 8); g.fill(); g.restore(); } // pie segments
  g.strokeStyle = css; g.lineWidth = 6; for (const R0 of [244, 196]) { g.beginPath(); g.arc(m, m, R0, 0, 7); g.stroke(); } g.lineWidth = 2; g.beginPath(); g.arc(m, m, 120, 0, 7); g.stroke();
  g.save(); g.translate(m, m); g.fillStyle = css; g.font = 'bold 30px Impact, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle'; const txt = 'KILL SHOW LIVE \u2605 '.repeat(3); // the show's name round the ring
  for (let i = 0; i < txt.length; i++) { const a = i / txt.length * Math.PI * 2; g.save(); g.rotate(a); g.translate(0, -220); g.fillText(txt[i], 0, 0); g.restore(); } g.restore();
  for (let k = 0; k < 24; k++) { const a = k / 24 * Math.PI * 2; g.fillStyle = k % 2 ? '#e0b000' : '#111'; g.beginPath(); g.moveTo(m + Math.cos(a) * 60, m + Math.sin(a) * 60); g.arc(m, m, 60, a, a + Math.PI / 12); g.arc(m, m, 48, a + Math.PI / 12, a, true); g.fill(); } // the lift seam, hazard-striped
  g.fillStyle = css; g.beginPath(); g.arc(m, m, 10, 0, 7); g.fill();
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 4; return t; }
const stepTopMat = new T.MeshLambertMaterial({ color: 0x4a4c54, emissive: 0x202228 });
function floorIn(r, x, z) { let h = 0; if (r) { for (const b of r.plats) if (x > b.x0 && x < b.x1 && z > b.z0 && z < b.z1 && b.h > h) h = b.h; for (const f of r.floorFns) h = Math.max(h, f(x, z)); if (hasStage(r.lay)) { const top = stageTop(r.lay), d2 = (x - r.cx) ** 2 + (z - r.cz) ** 2; if (h < top && d2 < (CFG.models.stageD / 2 - 0.2) ** 2) h = top; else for (const s of stageRings(top)) if (h < s.h && d2 < s.R ** 2) h = s.h; } } return h; } // stage top included so blood and gibs land on it // boxes, plus any shaped floors (ramps)
// A spot for a prop of half-width m: the whole footprint on open floor (no wall or platform box, no raised or ramped floor anywhere under it).
// Starting at (x, z) it steps toward the set centre until clear; null if it never is.
function owns(r, kind) { return placed(r, kind).length > 0 || (r.lay.own || []).includes(kind); } // the set decides this kind itself (editor): its own spots, even none
function placed(r, kind) { return (r.lay.items || []).filter((i) => i[0] === kind).map(([, x, z, ...a]) => [r.cx + x, r.cz + z, ...a]); } // the trap and prop spots a set lists for itself (assets/levels.js), in world space; none = the default layout
function propSpot(r, x, z, m, steps = 8) {
  const clear = (px, pz) => !walls.some((b) => b.x0 < px + m && b.x1 > px - m && b.z0 < pz + m && b.z1 > pz - m) && !r.plats.some((b) => b.x0 < px + m && b.x1 > px - m && b.z0 < pz + m && b.z1 > pz - m)
    && [-1, 0, 1].every((a) => [-1, 0, 1].every((b) => floorIn(r, px + a * m, pz + b * m) < 0.01));
  for (let k = 0; k <= steps; k++) { const d = Math.hypot(r.cx - x, r.cz - z) || 1, px = x + (r.cx - x) / d * k, pz = z + (r.cz - z) / d * k; if (clear(px, pz)) return [px, pz]; }
  return null;
}
const floorAt = (x, z) => floorIn(roomAt(x, z), x, z);
const HATCH = { w: 2.2, h: 3 };
const hatchHoleGeo = new T.PlaneGeometry(HATCH.w, HATCH.h), hatchHoleMat = new T.MeshBasicMaterial({ color: 0x050202 });
const hatchLampGeo = new T.SphereGeometry(0.5, 12, 8);
const hatchFrameGeo = new T.BoxGeometry(HATCH.w + 0.4, 0.24, 0.06), hatchFrameMat = new T.MeshBasicMaterial({ color: 0xff2a2a });
const hatchPanelGeo = new T.BoxGeometry(HATCH.w, HATCH.h, 0.18);
const hatchMat = (() => { const uri = (window.AI_TEX || {}).hatch; if (!uri) return doorMat; const t = new T.TextureLoader().load(uri); t.colorSpace = T.SRGBColorSpace; t.magFilter = T.LinearFilter; // AI-painted monster-pen gate
  const face = new T.MeshLambertMaterial({ map: t, emissive: 0x2e2218 }), edge = new T.MeshLambertMaterial({ color: 0x3a2a22 }); return [edge, edge, edge, edge, face, face]; })();
const doorGeo = new T.BoxGeometry(CFG.doorW, CFG.wallH, 0.8), doorMat = new T.MeshLambertMaterial({ map: doorTex, emissive: 0x221800 }); // doorMat: the enemy hatch panels
// set doors: an AI-painted blast door (assets/textures.js) on both faces, gunmetal edges, framed by posts with a red warning strip
const blastMat = (() => { const uri = (window.AI_TEX || {}).door; if (!uri) return doorMat; const t = new T.TextureLoader().load(uri); t.colorSpace = T.SRGBColorSpace; t.magFilter = T.LinearFilter;
  const face = new T.MeshLambertMaterial({ map: t, emissive: 0x1a0a06 }), edge = new T.MeshLambertMaterial({ color: 0x2a2d33 }); return [edge, edge, edge, edge, face, face]; })();
const postGeo = new T.BoxGeometry(0.55, CFG.wallH, 1.3), postMat = new T.MeshLambertMaterial({ color: 0x34373e, emissive: 0x08080a }), stripGeo = new T.BoxGeometry(0.12, CFG.wallH - 0.6, 1.34), stripMat = new T.MeshBasicMaterial({ color: 0xff2a20 });
for (let gz = 0; gz < CFG.grid; gz++) for (let gx = 0; gx < CFG.grid; gx++) {
  const wm0 = wallMeshes.length, id = rooms.length, lay = LAY[id], cx = gx * CFG.gap, cz = gz * CFG.gap, r = { id, gx, gz, cx, cz, hx: lay.hx, hz: lay.hz, ihx: lay.inner || lay.hx, ihz: lay.inner || lay.hz, lay, plats: [], floorFns: [], cleared: false, doors: [], wave: 0, waves: 0, q: [], spawnT: 0, waveT: 0 };
  // sides: [dx,dz] = direction of neighbour
  for (const [dx, dz] of [[0, -1], [0, 1], [-1, 0], [1, 0]]) {
    const nx = gx + dx, nz = gz + dz, open = nx >= 0 && nz >= 0 && nx < CFG.grid && nz < CFG.grid;
    const horiz = dz !== 0, L = (horiz ? r.hx : r.hz) * 2 + 1, seg = (L - CFG.doorW) / 2, so = CFG.doorW / 2 + seg / 2, wx = cx + dx * (r.hx + 0.5), wz = cz + dz * (r.hz + 0.5);
    if (!open) { horiz ? addWall(wx, wz, L, 1) : addWall(wx, wz, 1, L); continue; }
    if (horiz) { addWall(wx - so, wz, seg, 1); addWall(wx + so, wz, seg, 1); } else { addWall(wx, wz - so, 1, seg); addWall(wx, wz + so, 1, seg); }
    const d = new T.Mesh(doorGeo, blastMat); d.position.set(wx, -CFG.wallH, wz); if (!horiz) d.rotation.y = Math.PI / 2; scene.add(d);
    for (const sd of [-1, 1]) { const fx = horiz ? wx + sd * (CFG.doorW / 2 + 0.27) : wx, fz = horiz ? wz : wz + sd * (CFG.doorW / 2 + 0.27); // door frame posts with a lit strip on the inner edge
      const post = new T.Mesh(postGeo, postMat); post.position.set(fx, CFG.wallH / 2, fz); if (!horiz) post.rotation.y = Math.PI / 2; scene.add(post);
      const st = new T.Mesh(stripGeo, stripMat); st.position.set(horiz ? fx - sd * 0.22 : fx, CFG.wallH / 2, horiz ? fz : fz - sd * 0.22); if (!horiz) st.rotation.y = Math.PI / 2; scene.add(st); }
    const hw = CFG.doorW / 2, ht = 0.5;
    const sign = new T.Mesh(new T.PlaneGeometry(4, 1), new T.MeshBasicMaterial({ map: signTex('NEXT SET', '#60ff60', '#020'), fog: false })); // lit only on the way onward
    sign.position.set(wx - dx * 0.62, CFG.wallH - 0.9, wz - dz * 0.62); sign.rotation.y = Math.atan2(-dx, -dz); sign.visible = false; scene.add(sign);
    r.doors.push({ to: nz * CFG.grid + nx, sign, mesh: d, open: false, box: horiz ? { x0: wx - hw, x1: wx + hw, z0: wz - ht, z1: wz + ht } : { x0: wx - ht, x1: wx + ht, z0: wz - hw, z1: wz + hw } });
    if (dx > 0 || dz > 0) { // corridor to the +x / +z neighbour
      const nl = LAY[nz * CFG.grid + nx], a = horiz ? cz + r.hz + 1 : cx + r.hx + 1, b = horiz ? cz + CFG.gap - nl.hz - 1 : cx + CFG.gap - nl.hx - 1; // corridor length follows both sets' sizes
      const len = b - a, mid = (a + b) / 2, o = CFG.doorW / 2 + 0.5;
      horiz ? (addWall(cx - o, mid, 1, len), addWall(cx + o, mid, 1, len)) : (addWall(mid, cz - o, len, 1), addWall(mid, cz + o, len, 1)); HALLS.push([horiz, cx, cz, a, b, o]); // its Wonder Wall (src/wonder.js)
    }
  }
  // set dressing: signs, stage, light rig, room light
  lay.build(r);
  for (const side of [-1, 1]) for (const off of [-r.hx * 0.55, r.hx * 0.55]) {
    const [txt, fg, bg] = SIGNS[(r.id * 3 + (side + 1) + (off > 0)) % SIGNS.length];
    const s = new T.Mesh(new T.PlaneGeometry(4, 1), new T.MeshBasicMaterial({ map: signTex(txt, fg, bg), fog: false }));
    s.position.set(cx + off, 4.2, cz + side * (r.hz - 0.02)); if (side > 0) s.rotation.y = Math.PI; scene.add(s);
  }
  if (hasStage(lay)) { const top = stageTop(lay), R = CFG.models.stageD / 2, col = new T.Color(lay.col || 0xff3020), g = new T.Group(); g.position.set(cx, 0, cz); scene.add(g); (r.stageParts = r.stageParts || []).push(g); // the centre stage: a drum of brushed steel, its top painted with the show's ring, an LED band round the lip
    const side = new T.MeshLambertMaterial({ map: stageSideTex(), color: 0xb0b0b8, emissiveMap: stageSideTex(), emissive: 0x6a6a72 }), drum = new T.Mesh(new T.CylinderGeometry(R * 0.97, R * 0.99, top, 48, 1, true), side); drum.position.y = top / 2; g.add(drum);
    const lid = new T.Mesh(new T.CircleGeometry(R * 0.97, 64), (() => { const t = stageTopTex(col); return new T.MeshLambertMaterial({ map: t, emissiveMap: t, emissive: 0x505058 }); })()); lid.rotation.x = -Math.PI / 2; lid.position.y = top + 0.002; g.add(lid);
    const band = new T.Mesh(new T.TorusGeometry(R * 0.975, 0.045, 6, 96), new T.MeshBasicMaterial({ color: col.clone().lerp(new T.Color(0xffffff), 0.3), toneMapped: false })); band.rotation.x = Math.PI / 2; band.position.y = top - 0.04; g.add(band);
    const lip = new T.Mesh(new T.TorusGeometry(R * 0.97, 0.06, 6, 96), new T.MeshLambertMaterial({ color: 0xc8ccd4, emissive: 0x202024 })); lip.rotation.x = Math.PI / 2; lip.position.y = top; g.add(lip); // a chrome lip
    for (const st of stageRings(top)) { const m = new T.Mesh(new T.CylinderGeometry(st.R, st.R, st.h, 64, 1, true), side), cap = new T.Mesh(new T.RingGeometry(st.R - CFG.models.stageStep / Math.max(1, stageRings(top).length) - 0.4, st.R, 64), stepTopMat); m.position.set(cx, st.h / 2, cz); cap.rotation.x = -Math.PI / 2; cap.position.set(cx, st.h + 0.002, cz); scene.add(m, cap);
      const e = new T.Mesh(new T.TorusGeometry(st.R - 0.05, 0.03, 4, 96), new T.MeshBasicMaterial({ color: 0xffc020, toneMapped: false })); e.rotation.x = Math.PI / 2; e.position.set(cx, st.h + 0.01, cz); scene.add(e); } } // the steps, each lit along its edge
  for (const [lx, lz] of [-0.5, 0, 0.5].flatMap((a) => [-0.5, 0.5].map((b) => [a * r.hx, b * r.hz]))) {
    const rig = new T.Mesh(new T.BoxGeometry(2, 0.3, 0.6), new T.MeshBasicMaterial({ color: 0xfff0d0 })); rig.position.set(cx + lx, CFG.wallH - 0.3, cz + lz); scene.add(rig);
    const cone = new T.Mesh(coneGeo, coneMat(lay.col)); cone.position.set(cx + lx, (CFG.wallH - 0.45) / 2, cz + lz); scene.add(cone); (r.cones = r.cones || []).push(cone.position); PROPS.push({ reg: ['light', r, rig, [], { cone, conePos: cone.position }] }); // a lamp you can shoot out
  }
  studioProps(r);
  const tint = new T.Color(0xffffff).lerp(new T.Color(lay.col), CFG.theme.wall); // this set's walls, pillars and platforms take its colour
  for (let i = wm0; i < wallMeshes.length; i++) { const m = wallMeshes[i]; if (m.userData.keep) continue; if (m.material !== stairMat && m.material !== platMat) m.material.color.multiply(tint); }
  const st = setTex(lay.tex); if (st) for (let i = wm0; i < wallMeshes.length; i++) { const m = wallMeshes[i], old = m.material.map; if (m.userData.keep || !old || m.material === stairMat || m.material === platMat) continue; // this set's own wall art (square tiles, 4 m)
    const t = st.clone(); t.needsUpdate = true; t.repeat.set(old.repeat.x, old.repeat.y * 1.5); m.material.map = t; }
  // imported surface images (set editor, lay.skin: { floor, wall, plat: { src, m } }, m = metres per tile) replace the set's look, untinted
  const SK = lay.skin || {}, SKT = {}, skin = (k, w, h) => { const S = SK[k], src = S && (S.src || imgSrc(S.img)); if (!src) return null;
    if (!SKT[k]) { SKT[k] = new T.TextureLoader().load(src); SKT[k].colorSpace = T.SRGBColorSpace; SKT[k].wrapS = SKT[k].wrapT = T.RepeatWrapping; } const t = SKT[k].clone(); t.repeat.set(Math.max(w, 0.1) / (S.m || 4), Math.max(h, 0.1) / (S.m || 4)); return t; };
  for (let i = wm0; i < wallMeshes.length; i++) { const m = wallMeshes[i], g = m.geometry.parameters, isP = m.material === platMat || m.material === stairMat; if (!m.material.visible || (m.geometry.type !== 'BoxGeometry' && !m.userData.arc)) continue;
    const t = m.userData.arc ? skin('wall', 1, 1) : isP ? skin('plat', g.width, g.depth) : skin('wall', Math.max(g.width, g.depth), g.height); if (t) { m.material = new T.MeshLambertMaterial({ map: t }); if (m.userData.lip) m.userData.lip.position.y = g.height - 0.05; } } // a textured top keeps its lit lip only as a rim round the edge
  const ft = skin('floor', r.hx * 2, r.hz * 2) || floorTex.clone(); ft.needsUpdate = true; if (!SK.floor) ft.repeat.set(r.hx / 6, r.hz / 6);
  const fl = new T.Mesh(new T.PlaneGeometry(r.hx * 2, r.hz * 2), new T.MeshLambertMaterial({ map: ft, color: SK.floor ? 0xffffff : new T.Color(0xffffff).lerp(new T.Color(lay.col), CFG.theme.floor) }));
  fl.rotation.x = -Math.PI / 2; fl.position.set(cx, 0.004, cz); scene.add(fl); r.floor = fl; bakeFloor(r, fl); // its light and shadow, baked now the set's pieces are all in (src/atmos.js)
  // enemy hatches: four small drop-panel doors in every wall, two either side of the main door
  r.hatches = [];
  const HP = placed(r, 'hatch').map(([x, z]) => { const dx = (x - cx) / r.hx, dz = (z - cz) / r.hz; return Math.abs(dx) >= Math.abs(dz) ? [-Math.sign(dx), 0, cx + Math.sign(dx) * r.hx, z] : [0, -Math.sign(dz), x, cz + Math.sign(dz) * r.hz]; }); // a set's own hatches, each moved onto its nearest wall
  for (const [nx, nz, x, z] of owns(r, 'hatch') ? HP : [[0, 1], [0, -1], [1, 0], [-1, 0]].flatMap(([nx, nz]) => [-0.62, -0.3, 0.3, 0.62].map((k) => [nx, nz, cx - nx * r.hx + (nz ? k * r.hx : 0), cz - nz * r.hz + (nx ? k * r.hz : 0)]))) {
    const ry = Math.atan2(nx, nz);
    const fx = x + nx * 1.6, fz = z + nz * 1.6, near = (b) => b.x0 < fx + 1.3 && b.x1 > fx - 1.3 && b.z0 < fz + 1.3 && b.z1 > fz - 1.3;
    if (r.plats.some(near) || floorIn(r, fx, fz) > 0.01 || !canReach(r, fx, fz)) continue; // a platform or seating stands in front of it: no hatch here (pillars are fine, enemies walk round them)
    const hole = new T.Mesh(hatchHoleGeo, hatchHoleMat); hole.position.set(x + nx * 0.02, HATCH.h / 2, z + nz * 0.02); hole.rotation.y = ry; scene.add(hole);
    const frame = new T.Mesh(hatchFrameGeo, hatchFrameMat); frame.position.set(x + nx * 0.03, HATCH.h + 0.12, z + nz * 0.03); frame.rotation.y = ry; scene.add(frame);
    const panel = new T.Mesh(hatchPanelGeo, hatchMat); panel.position.set(x + nx * 0.1, HATCH.h / 2, z + nz * 0.1); panel.rotation.y = ry; scene.add(panel);
    const lamp = new T.Mesh(hatchLampGeo, new T.MeshBasicMaterial({ color: 0xff2010 })); lamp.position.set(x + nx * 0.12, HATCH.h + 0.8, z + nz * 0.12); lamp.visible = false; scene.add(lamp); // lit before a wave comes through this wall
    r.hatches.push({ x, z, nx, nz, panel, lamp, openT: 0 });
  }
  r.light = { color: new T.Color(0xffffff).lerp(new T.Color(lay.col), CFG.light.roomTint), intensity: CFG.light.room, distance: Math.max(56, Math.max(r.hx, r.hz) * 2.4), position: new T.Vector3(cx, 5, cz) }; // lit by the shared ROOM_LIGHTS pool
  rooms.push(r);
}
