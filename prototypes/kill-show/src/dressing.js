/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- set dressing: the studio audience in stands above the walls, lighting trusses under the high ceiling,
// and painted floors (the show's logo ring, lane and track lines, the Colosseum's sand, old blood stains) ----------
const D = CFG.dress, TL0 = new T.TextureLoader(), stands = [];
const crowdTex = window.AI_CROWD ? TL0.load(window.AI_CROWD) : null;
if (crowdTex) { crowdTex.anisotropy = renderer.capabilities.getMaxAnisotropy(); crowdTex.colorSpace = T.SRGBColorSpace; crowdTex.wrapS = T.RepeatWrapping; crowdTex.magFilter = T.LinearFilter; }
const ROWS = [[0, 0.36], [0.36, 0.64], [0.64, 1]]; // the three seat rows in the crowd art, as v ranges (bottom row first)

// canvas textures
function canvasTex(w, h, draw) { const c = document.createElement('canvas'); c.width = w; c.height = h; draw(c.getContext('2d'), w, h); const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.magFilter = T.LinearFilter; return t; }
// the crowd: dimmed (crowdShade) and drained of colour (crowdSat) so the stands sit back and the arena floor and the enemies lead the eye
function crowdMat(tex, D) { const m = new T.MeshBasicMaterial({ map: tex, color: new T.Color(D.crowdShade, D.crowdShade, D.crowdShade) });
  m.onBeforeCompile = (sh) => { sh.fragmentShader = sh.fragmentShader.replace('#include <map_fragment>', `#include <map_fragment>
    diffuseColor.rgb = mix(vec3(dot(diffuseColor.rgb, vec3(0.299, 0.587, 0.114))), diffuseColor.rgb, ${D.crowdSat.toFixed(2)});`); }; m.customProgramCacheKey = () => 'crowd' + D.crowdSat; return m; }
const domeLamps = [], girderMat = new T.MeshLambertMaterial({ color: 0x3a3c42, emissive: 0x141416 }), lampGlow = (() => { const c = document.createElement('canvas'); c.width = c.height = 32; const g = c.getContext('2d'), gr = g.createRadialGradient(16, 16, 0, 16, 16, 16); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.3, 'rgba(255,255,255,0.5)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 32, 32); return new T.CanvasTexture(c); })();
const trussTex = canvasTex(64, 16, (g, w, h) => { g.strokeStyle = '#9aa0a8'; g.lineWidth = 2; g.strokeRect(1, 1, w - 2, h - 2); g.beginPath(); for (let x = 0; x < w; x += 16) { g.moveTo(x, 1); g.lineTo(x + 8, h - 1); g.lineTo(x + 16, 1); } g.stroke(); });
trussTex.wrapS = T.RepeatWrapping;
const ringTex = (col) => canvasTex(256, 256, (g, w) => { // the show's logo, painted round the stage
  const c = w / 2; g.translate(c, c); g.strokeStyle = col; g.fillStyle = col; g.lineWidth = 5;
  g.beginPath(); g.arc(0, 0, 124, 0, 6.283); g.stroke(); g.beginPath(); g.arc(0, 0, 96, 0, 6.283); g.stroke();
  g.font = 'bold 19px Impact, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
  const txt = ' KILL SHOW LIVE ★ KILL SHOW LIVE ★'; for (let i = 0; i < txt.length; i++) { g.save(); g.rotate(i / txt.length * 6.283); g.fillText(txt[i], 0, -110); g.restore(); }
});
const decal = (r, map, x, z, sx, sz, opacity = 0.85, color = 0xffffff, rot = 0) => {
  const m = new T.Mesh(new T.PlaneGeometry(sx, sz), new T.MeshBasicMaterial({ map, color: new T.Color(color).multiplyScalar(CFG.goreShade), transparent: true, opacity, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1 })); // unlit, like the gore (cheap however many overlap)
  let y = Infinity; for (const [u, v] of [[0, 0], [-1, -1], [1, -1], [-1, 1], [1, 1], [0, -1], [0, 1], [-1, 0], [1, 0]]) y = Math.min(y, floorIn(r, r.cx + x + u * sx / 2, r.cz + z + v * sz / 2)); // the lowest floor under it: a wide decal round a raised stage lies on the ground, not on the stage top
  m.rotation.set(-Math.PI / 2, 0, rot); m.position.set(r.cx + x, y + 0.035, r.cz + z); scene.add(m); (r.decals = r.decals || []).push(m); return m;
};
const sandTex = canvasTex(64, 64, (g) => { for (let y = 0; y < 64; y += 2) for (let x = 0; x < 64; x += 2) { const v = 150 + Math.random() * 50 | 0; g.fillStyle = `rgb(${v + 30},${v},${v - 60})`; g.fillRect(x, y, 2, 2); } }); // raked arena sand
sandTex.wrapS = sandTex.wrapT = T.RepeatWrapping; sandTex.repeat.set(14, 14);
const lineTex = canvasTex(8, 64, (g) => { g.fillStyle = '#fff'; g.fillRect(0, 0, 8, 40); }); lineTex.wrapT = T.RepeatWrapping;

function rowGeo(L, len, n) { // a row of n separate quads side by side, so each knot of people can move on its own
  const P = [], UV = [], I = [];
  for (let i = 0; i < n; i++) { const x0 = -L / 2 + L * i / n, x1 = -L / 2 + L * (i + 1) / n, b = i * 4;
    P.push(x0, -len / 2, 0, x1, -len / 2, 0, x1, len / 2, 0, x0, len / 2, 0); UV.push(i / n, 0, (i + 1) / n, 0, (i + 1) / n, 1, i / n, 1); I.push(b, b + 1, b + 2, b, b + 2, b + 3); }
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(P, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(UV, 2)); g.setIndex(I); return g;
}
const domeGlow = canvasTex(4, 64, (g) => { const gr = g.createLinearGradient(0, 64, 0, 0); gr.addColorStop(0, '#fff'); gr.addColorStop(0.18, '#666'); gr.addColorStop(0.5, '#181818'); gr.addColorStop(1, '#080808'); g.fillStyle = gr; g.fillRect(0, 0, 4, 64); }); // the dome's glow: bright at the rim, dark at the crown
// ---------- the stadium shell (CFG.arena): entrance tunnels, floor markings, an LED strip round the floor edge, a camera dolly on a wall rail ----------
const tunMat = new T.MeshLambertMaterial({ color: 0x1a1a1e, emissive: 0x060608 }), hatchFloorMat = new T.MeshLambertMaterial({ map: (() => { const t = doorTex.clone(); t.needsUpdate = true; t.wrapS = t.wrapT = T.RepeatWrapping; t.repeat.set(2, 1); return t; })(), transparent: true, opacity: 0.85, polygonOffset: true, polygonOffsetFactor: -2 }), RAILS = [], tunHazeTex = canvasTex(64, 64, (g) => { const gr = g.createRadialGradient(32, 32, 0, 32, 32, 32); gr.addColorStop(0, 'rgba(255,255,255,0.55)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 64); });
// the curved stands round a rounded corner: the same three tiers, swept round a quarter circle from the end of one straight stand to the next
function cornerStands(r) { const c = r.corner.c, W = CFG.wallH;
  for (const [sx, sz] of [[1, 1], [-1, 1], [-1, -1], [1, -1]]) { const ox = r.cx + sx * (r.hx - c), oz = r.cz + sz * (r.hz - c);
    for (let k = 0; k < 3; k++) { const [v0, v1] = ROWS[k], r0 = c + 0.5 + D.standDepth * k / 3, r1 = c + 0.5 + D.standDepth * (k + 1) / 3, y0 = W + D.standRise * k / 3, y1 = W + D.standRise * (k + 1) / 3, n = 10, arc = (r0 + r1) / 2 * Math.PI / 2;
      const P = [], UV = [], I = []; for (let i = 0; i <= n; i++) { const a = i / n * Math.PI / 2, cx = Math.cos(a) * sx, cz = Math.sin(a) * sz, u = i / n * arc / D.crowdTile; P.push(ox + cx * r0, y0, oz + cz * r0, ox + cx * r1, y1, oz + cz * r1); UV.push(u, v0, u, v1); if (i < n) { const b = i * 2; I.push(b, b + 2, b + 1, b + 1, b + 2, b + 3); } }
      const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(P, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(UV, 2)); g.setIndex(I);
      const tex = crowdTex.clone(); tex.needsUpdate = true; tex.offset.set(Math.random(), 0); const m = new T.Mesh(g, crowdMat(tex, D)); m.material.side = T.DoubleSide; scene.add(m); } } }
function arenaDress(r, col) { const A = CFG.arena, H = CFG.wallH, c = r.corner ? r.corner.c : 0, led = new T.MeshBasicMaterial({ color: col.clone().lerp(new T.Color(0xffffff), 0.25), toneMapped: false }), hw = CFG.doorW / 2, T0 = A.tunnel;
  for (const d of r.doors) { const cx = (d.box.x0 + d.box.x1) / 2, cz = (d.box.z0 + d.box.z1) / 2, horiz = d.box.x1 - d.box.x0 > d.box.z1 - d.box.z0, nx = horiz ? 0 : Math.sign(r.cx - cx), nz = horiz ? Math.sign(r.cz - cz) : 0; // nx, nz: into the set
    const inX = cx + nx * (0.4 + T0 / 2), inZ = cz + nz * (0.4 + T0 / 2), ax = horiz ? 1 : 0, az = horiz ? 0 : 1; // the tunnel mouth stands out from the wall into the set
    for (const s of [-1, 1]) { const px = inX + ax * s * (hw + 0.4), pz = inZ + az * s * (hw + 0.4); addWall(px, pz, horiz ? 0.8 : T0, horiz ? T0 : 0.8, H - 0.4); const w = wallMeshes[wallMeshes.length - 1]; w.material = tunMat;
      const st = new T.Mesh(new T.BoxGeometry(0.08, H - 1.5, 0.08), led); st.position.set(px - ax * s * 0.42 + nx * T0 / 2, (H - 1.5) / 2, pz - az * s * 0.42 + nz * T0 / 2); scene.add(st); } // an LED edge up each side of the mouth
    const lin = new T.Mesh(new T.BoxGeometry(horiz ? CFG.doorW + 1.6 : T0, 1.1, horiz ? T0 : CFG.doorW + 1.6), tunMat); lin.position.set(inX, H - 0.95, inZ); scene.add(lin);
    const lb = new T.Mesh(new T.BoxGeometry(horiz ? CFG.doorW : 0.06, 0.08, horiz ? 0.06 : CFG.doorW), led); lb.position.set(inX + nx * T0 / 2, H - 1.5, inZ + nz * T0 / 2); scene.add(lb);
    d.sign.position.set(inX + nx * (T0 / 2 + 0.03), H - 0.95, inZ + nz * (T0 / 2 + 0.03)); // the NEXT SET sign on the tunnel's face
    for (let k = -3; k <= Math.ceil(T0); k++) for (const s of [-1, 1]) { const f = new T.Mesh(new T.BoxGeometry(0.25, 0.04, 0.25), led), along = cx + nx * (k + 0.5), alongZ = cz + nz * (k + 0.5); f.position.set(along + ax * s * (hw - 0.4), 0.03, alongZ + az * s * (hw - 0.4)); scene.add(f); } // floor lights leading out
    const hz = new T.Sprite(new T.SpriteMaterial({ map: tunHazeTex, color: col.clone().lerp(new T.Color(0xffffff), 0.6), transparent: true, opacity: 0.35, depthWrite: false })); hz.position.set(cx + nx * T0, 0.9, cz + nz * T0); hz.scale.set(CFG.doorW * 1.3, 2, 1); scene.add(hz); } // smoke at the mouth
  for (const h of r.hatches || []) { const ry = Math.atan2(h.nx, h.nz), g = new T.Group(); g.position.set(h.x, 0, h.z); g.rotation.y = ry; scene.add(g); const hw = HATCH.w / 2, d = A.hatchTunnel; // a little tunnel mouth round each enemy hatch
    for (const s of [-1, 1]) { const p = new T.Mesh(new T.BoxGeometry(0.35, HATCH.h + 0.5, d), tunMat); p.position.set(s * (hw + 0.2), (HATCH.h + 0.5) / 2, d / 2); g.add(p); const e = new T.Mesh(new T.BoxGeometry(0.05, HATCH.h + 0.3, 0.05), led); e.position.set(s * (hw + 0.02), (HATCH.h + 0.3) / 2, d); g.add(e); }
    const top = new T.Mesh(new T.BoxGeometry(HATCH.w + 1.1, 0.45, d), tunMat); top.position.set(0, HATCH.h + 0.5, d / 2); g.add(top); const tb = new T.Mesh(new T.BoxGeometry(HATCH.w + 0.4, 0.05, 0.05), led); tb.position.set(0, HATCH.h + 0.26, d); g.add(tb);
    const st = new T.Mesh(new T.PlaneGeometry(HATCH.w, d), hatchFloorMat); st.rotation.x = -Math.PI / 2; st.position.set(0, 0.03, d / 2); g.add(st); } // hazard stripes on the floor of the mouth
  // floor markings: the boundary line and the halfway line (the ring logo is laid separately)
  const ins = 2.5; for (const s of [-1, 1]) { decal(r, null, 0, s * (r.hz - ins), (r.hx - Math.max(c, ins)) * 2, 0.3, 0.45, 0xffffff); decal(r, null, s * (r.hx - ins), 0, 0.3, (r.hz - Math.max(c, ins)) * 2, 0.45, 0xffffff); }
  decal(r, null, 0, 0, 0.3, r.hz * 2 - ins * 2, 0.35, 0xffffff);
  if (c && r.corner.style === 'round') for (const [sx, sz] of [[1, 1], [-1, 1], [-1, -1], [1, -1]]) { const R0 = c - ins + 0.5; if (R0 < 1) continue; const g = new T.RingGeometry(R0 - 0.15, R0 + 0.15, 24, 1, 0, Math.PI / 2), m = new T.Mesh(g, new T.MeshLambertMaterial({ color: 0xffffff, transparent: true, opacity: 0.45, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1 }));
    m.rotation.x = -Math.PI / 2; m.rotation.z = Math.atan2(sz, sx) - Math.PI / 4; m.position.set(r.cx + sx * (r.hx - c), 0.04, r.cz + sz * (r.hz - c)); m.scale.set(1, 1, 1); scene.add(m); } // the boundary line rounds the corners
  if (A.floorLed) { const ed = (x, z, sx, sz) => { const m = new T.Mesh(new T.BoxGeometry(sx, 0.07, sz), led); m.position.set(r.cx + x, 0.04, r.cz + z); scene.add(m); };
    for (const [nx, nz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const half = nx ? r.hx : r.hz, len = (nx ? r.hz : r.hx) - c, door = r.doors.some((d) => Math.abs(((d.box.x0 + d.box.x1) / 2 - r.cx) * nx + ((d.box.z0 + d.box.z1) / 2 - r.cz) * nz - half - 0.5) < 1), g = door ? hw + 1.4 : 0;
      for (const [a, b] of g ? [[-len, -g], [g, len]] : [[-len, len]]) { const m = (a + b) / 2, L = b - a; if (L > 0.2) ed(nx * (half - 0.12) + (nx ? 0 : m), nz * (half - 0.12) + (nz ? 0 : m), nx ? 0.08 : L, nx ? L : 0.08); } }
    if (c && r.corner.style === 'round') for (const [sx, sz] of [[1, 1], [-1, 1], [-1, -1], [1, -1]]) { const pts = []; for (let k = 0; k <= 16; k++) { const a = k / 16 * Math.PI / 2; pts.push(new T.Vector3(r.cx + sx * (r.hx - c + Math.cos(a) * (c - 0.62)), 0.05, r.cz + sz * (r.hz - c + Math.sin(a) * (c - 0.62)))); }
      scene.add(new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3(pts), 24, 0.045, 4), led)); } }
  if (A.rail) { const nz = r.doors.some((d) => (d.box.z0 + d.box.z1) / 2 < r.cz - r.hz + 1) ? 1 : -1, z = r.cz + nz * (r.hz - 0.3), len = (r.hx - Math.max(c, 3)) * 2, y = 3.4; // a camera dolly running along a rail on a wall with no door
    const rail = new T.Mesh(new T.BoxGeometry(len, 0.12, 0.12), propMats.dark); rail.position.set(r.cx, y, z); scene.add(rail);
    const dolly = new T.Group(), body = new T.Mesh(new T.BoxGeometry(0.7, 0.5, 0.6), propMats.dark), lens = new T.Mesh(new T.CylinderGeometry(0.16, 0.2, 0.45, 10), propMats.dark), tally = new T.Mesh(new T.SphereGeometry(0.07, 8, 6), new T.MeshBasicMaterial({ color: 0xff2010 }));
    body.position.y = -0.35; lens.rotation.x = Math.PI / 2; lens.position.set(0, -0.4, -nz * 0.45); tally.position.set(0.25, -0.05, -nz * 0.3); dolly.add(body, lens, tally); dolly.position.set(r.cx, y, z - nz * 0.15); scene.add(dolly); RAILS.push({ r, dolly, len, x: 0 }); }
}
function updateRails(dt) { for (const R of RAILS) { if (R.r !== active && roomAt(player.pos.x, player.pos.z) !== R.r) continue; const want = Math.max(-R.len / 2 + 0.5, Math.min(R.len / 2 - 0.5, player.pos.x - R.r.cx)); R.x += Math.max(-2.5 * dt, Math.min(2.5 * dt, want - R.x)); R.dolly.position.x = R.r.cx + R.x; R.dolly.lookAt(player.pos.x, R.dolly.position.y - 0.5, player.pos.z); R.dolly.rotation.x = 0; R.dolly.rotation.z = 0; } } // it follows the action
// the LED ad ribbon round the top of each set's wall: sponsor names crawling past (one shared texture, drawn once, scrolled in updateDressing)
const RIBBON = (() => { const c = document.createElement('canvas'); c.width = 1024; c.height = 32; const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.wrapS = T.RepeatWrapping; t.magFilter = T.NearestFilter; return { c, t, mat: new T.MeshBasicMaterial({ map: t, fog: false, toneMapped: false }) }; })();
function ribbon(r, nx, nz, half, L, ry) { const W = CFG.wallH, H = D.ribbonH, y = W - H / 2 - 0.12, gap = r.doors.some((d) => Math.abs(((d.box.x0 + d.box.x1) / 2 - r.cx) * nx + ((d.box.z0 + d.box.z1) / 2 - r.cz) * nz - half - 0.5) < 1) ? CFG.doorW / 2 + 0.7 : 0;
  for (const [a, b] of gap ? [[-L / 2 + 0.3, -gap], [gap, L / 2 - 0.3]] : [[-L / 2 + 0.3, L / 2 - 0.3]]) { const len = b - a, g = new T.PlaneGeometry(len, H), uv = g.attributes.uv; for (let i = 0; i < uv.count; i++) uv.setX(i, (uv.getX(i) * len + a) / D.ribbonTile);
    const m = new T.Mesh(g, RIBBON.mat), c = (a + b) / 2, tx = Math.cos(ry), tz = -Math.sin(ry); m.position.set(r.cx + nx * (half - 0.02) + tx * c, y, r.cz + nz * (half - 0.02) + tz * c); m.rotation.y = ry; scene.add(m); } }
for (const r of rooms) {
  const col = new T.Color(r.lay.col), css = '#' + col.clone().lerp(new T.Color(0xffffff), 0.35).getHexString(), W = CFG.wallH;
  // 1. stands: three tiers of the audience rise back from the top of each wall
  if (crowdTex) for (const [nx, nz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
    const L0 = (nx ? r.hz : r.hx) * 2 + 1, half = nx ? r.hx : r.hz, ry = Math.atan2(-nx, -nz), cr = r.corner && r.corner.style === 'round' ? r.corner.c : 0, L = L0 - cr * 2; // ry turns each stand to face the set; rounded corners take their own curved stands
    for (let k = 0; k < 3; k++) {
      const [v0, v1] = ROWS[k], d0 = half + 0.5 + D.standDepth * k / 3, d1 = half + 0.5 + D.standDepth * (k + 1) / 3, y0 = W + D.standRise * k / 3, y1 = W + D.standRise * (k + 1) / 3;
      const tex = crowdTex.clone(); tex.needsUpdate = true; tex.repeat.set(L / D.crowdTile, v1 - v0); tex.offset.set(Math.random(), v0);
      const len = Math.hypot(d1 - d0, y1 - y0), n = Math.max(2, Math.round(L / D.chunk)), m = new T.Mesh(rowGeo(L, len, n), crowdMat(tex, D));
      const g = new T.Group(); g.position.set(r.cx + nx * (d0 + d1) / 2, (y0 + y1) / 2, r.cz + nz * (d0 + d1) / 2); g.rotation.y = ry; g.add(m); m.rotation.x = -(Math.PI / 2 - Math.atan2(y1 - y0, d1 - d0)); scene.add(g); // tilted back, away from the set
      const c = Math.cos(ry), sn = Math.sin(ry), ang = [], ph = []; // each knot's angle round the set (for the Mexican wave) and its own beat
      for (let i = 0; i < n; i++) { const xc = -L / 2 + L * (i + 0.5) / n; ang.push(Math.atan2(g.position.z - sn * xc - r.cz, g.position.x + c * xc - r.cx)); ph.push(Math.random() * 6.283); }
      stands.push({ r, m, base: m.geometry.attributes.position.array.slice(), n, ang, ph, row: k });
    }
    const led = new T.Mesh(new T.BoxGeometry(nx ? 0.12 : L0, 0.12, nx ? L0 : 0.12), new T.MeshBasicMaterial({ color: col })); // a light strip along the wall top
    led.position.set(r.cx + nx * (half + 0.45), W + 0.06, r.cz + nz * (half + 0.45)); scene.add(led); ribbon(r, nx, nz, half, L0, ry);
  }
  if (crowdTex && r.corner && r.corner.style === 'round') cornerStands(r);
  arenaDress(r, col);
  // 1b. corner dressing: a pyro mortar where the pyro jets fire and a speaker stack beside it, each on a hidden box collider
  const solid = (x, z, w, h, vis) => { addWall(x, z, w, w, h); wallMeshes[wallMeshes.length - 1].visible = false; if (vis) PROPS.push({ reg: ['speaker', r, wallMeshes[wallMeshes.length - 1], [vis]] }); }, OM = placed(r, 'mortar'), OS = placed(r, 'speaker'); // a set's own mortars / speakers replace the corner pairs
  for (const [x, z, ry] of OM) if (placeModel('mortar', x, 0, z, 1.5, 1.8, null, ry ?? Math.atan2(r.cx - x, r.cz - z))) solid(x, z, 1.2, 1.6);
  for (const [x, z, ry] of OS) { const g = placeModel('speaker', x, 0, z, 1.8, 3.2, null, ry ?? Math.atan2(r.cx - x, r.cz - z)); if (g) solid(x, z, 1.5, 3.2, g); }
  if (!owns(r, 'mortar') && !owns(r, 'speaker')) for (const sx of [-1, 1]) for (const sz of [-1, 1]) { const face = Math.atan2(-sx, -sz);
    const M = propSpot(r, r.cx + sx * (r.hx - 3), r.cz + sz * (r.hz - 3), 1.3); if (M && placeModel('mortar', M[0], 0, M[1], 1.5, 1.8, null, face)) solid(M[0], M[1], 1.2, 1.6);
    const P = propSpot(r, r.cx + sx * (r.hx - 1.6), r.cz + sz * (r.hz - 7), 1.3), sg = P && placeModel('speaker', P[0], 0, P[1], 1.8, 3.2, null, face); if (sg) solid(P[0], P[1], 1.5, 3.2, sg); } // moved in off any ledge, ramp or platform
  // 1c. the domed roof: a half-ellipsoid from the top of the stands, with girder ribs and rings, lamps where they cross; it stops shots (wallMeshes)
  { const DM = CFG.dome, base = W + D.standRise + DM.lift, rx = r.hx + D.standDepth + DM.over, rz = r.hz + D.standDepth + DM.over, H = DM.h;
    const t = ceilTex.clone(); t.wrapS = t.wrapT = T.RepeatWrapping; t.repeat.set(Math.round((rx + rz) / 4), Math.round(H / 3)); t.needsUpdate = true;
    const dome = new T.Mesh(new T.SphereGeometry(1, 48, 14, 0, Math.PI * 2, 0, Math.PI / 2), new T.MeshLambertMaterial({ map: t, color: DM.tint, emissiveMap: domeGlow, emissive: col.clone().multiplyScalar(DM.glow).add(new T.Color(DM.lit)), side: T.BackSide })); // the set's colour glows up the dome from the rim, fading into the dark
    dome.scale.set(rx, H, rz); dome.position.set(r.cx, base, r.cz); scene.add(dome); wallMeshes.push(dome);
    const at = (a, f, k = 0.985) => new T.Vector3(r.cx + Math.cos(a) * rx * Math.cos(f) * k, base + H * Math.sin(f) * k, r.cz + Math.sin(a) * rz * Math.cos(f) * k); // a point just inside the dome
    for (let i = 0; i < DM.ribs; i++) { const a = i / DM.ribs * 6.283, pts = []; for (let j = 0; j <= 12; j++) pts.push(at(a, j / 12 * Math.PI / 2));
      scene.add(new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3(pts), 24, DM.ribR, 6), girderMat)); }
    { const pts = []; for (let j = 0; j < 64; j++) pts.push(at(j / 64 * 6.283, 0.015, 0.99)); scene.add(new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3(pts, true), 128, DM.rimR, 6, true), new T.MeshBasicMaterial({ color: col.clone().lerp(new T.Color(0xffffff), 0.3), fog: false, toneMapped: false }))); } // an LED ring round the rim
    for (const fr of DM.rings) { const f = fr * Math.PI / 2, pts = []; for (let j = 0; j < 48; j++) pts.push(at(j / 48 * 6.283, f));
      scene.add(new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3(pts, true), 96, DM.ribR * 0.8, 6, true), girderMat));
      for (let i = 0; i < DM.ribs; i++) { const red = Math.random() < DM.red, l = new T.Sprite(new T.SpriteMaterial({ map: lampGlow, color: red ? 0xff2010 : 0xffe0b0, blending: T.AdditiveBlending, transparent: true, depthWrite: false, fog: false }));
        l.position.copy(at(i / DM.ribs * 6.283, f, 0.95)); l.scale.setScalar(DM.lamp * 3); l.red = red; l.ph = Math.random() * 6; scene.add(l); domeLamps.push(l); } } }
  // 2. lighting trusses under the high ceiling, cables down to the lamp rigs, an ON AIR sign over the stage
  const ty = D.trussY, tm = new T.MeshLambertMaterial({ map: trussTex, transparent: true, alphaTest: 0.5, side: T.DoubleSide, color: 0xc0c4cc });
  const TM = model('truss'), segs = []; // the 3D truss model, tiled along each beam (one instanced draw per set)
  const beam = (x, z, sx, sz) => { if (TM) { const len = Math.max(sx, sz), n = Math.max(1, Math.round(len / (TM.size[0] * CFG.models.trussK))), along = sx >= sz;
      for (let i = 0; i < n; i++) segs.push([r.cx + x + (along ? (i + 0.5) / n * len - len / 2 : 0), r.cz + z + (along ? 0 : (i + 0.5) / n * len - len / 2), len / n / TM.size[0], along ? 0 : Math.PI / 2]); return; }
    const t = tm.clone(); t.map = trussTex.clone(); t.map.needsUpdate = true; t.map.repeat.set(Math.max(sx, sz) / 2, 1);
    const b = new T.Mesh(new T.BoxGeometry(sx, 0.6, sz), t); b.position.set(r.cx + x, ty, r.cz + z); scene.add(b); };
  for (const z of [-0.5, 0.5]) beam(0, z * r.hz, r.hx * 2, 0.6);
  for (const x of [-0.5, 0, 0.5]) beam(x * r.hx, 0, 0.6, r.hz * 2);
  if (segs.length) { const K = CFG.models.trussK, im = new T.InstancedMesh(TM.g, TM.mat, segs.length), mo = new T.Matrix4(), q = new T.Quaternion(), cy = -(TM.min[1] + TM.size[1] / 2) * K;
    segs.forEach(([x, z, kx, ry], i) => im.setMatrixAt(i, mo.compose(_v.set(x, ty + cy, z), q.setFromAxisAngle(_v2.set(0, 1, 0), ry), new T.Vector3(kx, K, K)))); im.computeBoundingSphere(); scene.add(im); }
  for (const p of r.cones || []) { const c = new T.Mesh(new T.BoxGeometry(0.05, ty - W, 0.05), new T.MeshBasicMaterial({ color: 0x202020 })); c.position.set(p.x, (ty + W) / 2 - 0.3, p.z); scene.add(c); }
  for (const s of [-1, 1]) { const sg = new T.Mesh(new T.PlaneGeometry(5, 1.25), new T.MeshBasicMaterial({ map: signTex('ON AIR', '#ff2a2a', '#200'), fog: false })); sg.position.set(r.cx, ty - 1.4, r.cz + r.hz * 0.5 + s * 0.03); if (s > 0) sg.rotation.y = Math.PI; scene.add(sg); } // back to back, readable from both sides
  // 3. painted floor: logo ring, set-specific markings, old stains
  decal(r, ringTex(css), 0, 0, 24, 24, 0.75);
  const name = r.lay.name;
  if (name === 'THE LONG HALL') for (const x of [-7, 7]) { const t = lineTex.clone(); t.needsUpdate = true; t.repeat.set(1, r.hz / 3); decal(r, t, x, 0, 0.35, r.hz * 2 - 2, 0.55, 0xffe070); }
  if (name === 'THE RING') for (const k of [22, 25]) for (const [x, z, sx, sz] of [[0, k, 2 * k, 0.3], [0, -k, 2 * k, 0.3], [k, 0, 0.3, 2 * k], [-k, 0, 0.3, 2 * k]]) decal(r, null, x, z, sx, sz, 0.5, 0xffffff);
  if (name === 'THE COLOSSEUM') { const sand = new T.Mesh(new T.CircleGeometry(35.4, 72), new T.MeshLambertMaterial({ map: sandTex, color: 0x8a7258, polygonOffset: true, polygonOffsetFactor: -1 }));
    sand.rotation.x = -Math.PI / 2; sand.position.set(r.cx, 0.02, r.cz); scene.add(sand); }
  if (GORE_T.pool.length) for (let i = 0; i < D.stains; i++) { const s = 2 + Math.random() * 3; decal(r, GORE_T.pool[i % GORE_T.pool.length], (Math.random() * 2 - 1) * r.hx * 0.85, (Math.random() * 2 - 1) * r.hz * 0.85, s, s * (0.6 + Math.random() * 0.6), 0.5, 0x6a3a30, Math.random() * 6.283); }
}
let waveT = -99, lastLvl = 0; const FLASHQ = [], FLASHES = [], _fl = new T.Vector3();
const flashMat = new T.SpriteMaterial({ map: canvasTex(64, 64, (g) => { const gr = g.createRadialGradient(32, 32, 0, 32, 32, 32); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.25, 'rgba(220,235,255,0.9)'); gr.addColorStop(1, 'rgba(200,220,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 64); }), blending: T.AdditiveBlending, transparent: true, depthWrite: false, fog: false }); // a camera flash: hard white core, cold halo
function crowdFlash(n) { for (let k = 0; k < n; k++) FLASHQ.push(gt + Math.random() * D.flashSpread); } // the audience's cameras go off (src/show.js, a gory kill)
function updateDressing() { updateRails(Math.min(0.05, lastDt || 0.016)); const nowS = performance.now() / 1000, ev = EVT.t && nowS - EVT.at < D.eventTime; RIBBON.t.offset.x = (nowS * D.ribbonSpeed * (ev ? 3 : 1)) % 1; RIBBON.mat.color.setScalar(ev && (nowS * 5 | 0) % 2 ? 0.45 : 1); updateBarriers(Math.min(0.05, lastDt || 0.016)); updateHaze(); updateShadows(); updateFx2(Math.min(0.05, lastDt || 0.016)); updateCrowdRows(); }
function updateCrowdRows() { // knots of people bounce to their own beat, sway and jump harder as the crowd gets louder; a big cheer sends a Mexican wave round the set
  if (crowdLvl > 0.9 && lastLvl <= 0.9 && gt - waveT > D.waveGap) waveT = gt; lastLvl = crowdLvl;
  for (let i = FLASHQ.length - 1; i >= 0; i--) { if (FLASHQ[i] > gt) continue; FLASHQ.splice(i, 1); const R = roomAt(player.pos.x, player.pos.z), S = stands.filter((s) => s.r === R), s = S[Math.random() * S.length | 0]; if (!s) continue; // a flash at a random knot of people in this set's stands
    const v = (Math.random() * s.n | 0) * 12, B = s.base; _fl.set((B[v] + B[v + 6]) / 2, (B[v + 1] + B[v + 7]) / 2, (B[v + 2] + B[v + 8]) / 2); s.m.localToWorld(_fl); _fl.y += 0.6; const f = new T.Sprite(flashMat.clone()); f.position.copy(_fl); f.scale.setScalar(D.flashSize); scene.add(f); FLASHES.push({ f, t0: gt }); } // lifted off the seats so the stand does not cut it
  for (let i = FLASHES.length - 1; i >= 0; i--) { const F = FLASHES[i], k = (gt - F.t0) / D.flashLife; if (k >= 1) { scene.remove(F.f); F.f.material.dispose(); FLASHES.splice(i, 1); continue; } F.f.material.opacity = 1 - k * k; }
  const wa = (gt - waveT) * D.waveSpeed, waving = wa < 6.6;
  for (const s of stands) { if (s.r !== active && Math.hypot(s.r.cx - player.pos.x, s.r.cz - player.pos.z) > 90) continue;
    const pa = s.m.geometry.attributes.position, A = pa.array, B = s.base;
    for (let i = 0; i < s.n; i++) { const ph = s.ph[i], beat = Math.abs(Math.sin(gt * (3 + s.row) + ph));
      let up = D.bob * beat + D.jump * crowdLvl * Math.abs(Math.sin(gt * 8 + ph * 2)), side = D.sway * crowdLvl * Math.sin(gt * 4 + ph);
      if (waving) { let d = ((s.ang[i] - wa + Math.PI) % 6.283 + 6.283) % 6.283 - Math.PI; up += D.wave * Math.exp(-d * d * 18); } // the wave's crest passes each knot in turn
      for (let v = i * 4; v < i * 4 + 4; v++) { A[v * 3] = B[v * 3] + side; A[v * 3 + 1] = B[v * 3 + 1] + up; } }
    pa.needsUpdate = true; }
}

// ---------- blob shadows: a soft dark disc under every enemy and pickup (one instanced draw) ----------
const shadowTex = canvasTex(64, 64, (g) => { const gr = g.createRadialGradient(32, 32, 0, 32, 32, 32); gr.addColorStop(0, 'rgba(0,0,0,0.75)'); gr.addColorStop(1, 'rgba(0,0,0,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 64); });
shadowTex.magFilter = T.LinearFilter;
const SHADOWS = new T.InstancedMesh(new T.PlaneGeometry(1, 1).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ map: shadowTex, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -3 }), 260);
SHADOWS.frustumCulled = false; SHADOWS.count = 0; scene.add(SHADOWS);
const SHADOW_UP = new T.Vector3(0, 1, 0);
function updateShadows() {
  let n = 0; const put = (x, z, s, l = s, yaw = 0) => { if (n >= 260) return; SHADOWS.setMatrixAt(n++, _m.compose(_v.set(x, floorAt(x, z) + 0.03, z), _q.setFromAxisAngle(SHADOW_UP, yaw), _s.set(s, 1, l))); };
  for (const c of FOE.corpses) { const P = c.P; if (P && P.hips && P.neck) { const a = P.hips.p, b = P.neck.p, dx = b.x - a.x, dz = b.z - a.z; if (Math.min(a.y, b.y) - floorAt(a.x, a.z) < 1) put((a.x + b.x) / 2, (a.z + b.z) / 2, D.shadow * 0.75, D.shadow * 0.75 + Math.hypot(dx, dz) * 1.6, Math.atan2(dx, dz)); } /* a body lying on the floor: a long shadow under it */
    else if (!P) put(c.o.position.x, c.o.position.z, D.shadow); }
  for (const e of enemies) if (!e.dead && e.root.visible && e.root.position.y > -1) put(e.root.position.x, e.root.position.z, D.shadow * e.scale);
  for (const p of pickups) put(p.m.position.x, p.m.position.z, 0.9);
  const air = (q, sz) => { const h = q.y - floorAt(q.x, q.z); if (h < 3) put(q.x, q.z, sz * (1 - h / 4)); }; // small things: the shadow shrinks as they fly up, so they sit on the floor when they land
  for (const c of FOE.flying) air(c.g.position, D.gibShadow); for (const c of chunks) air(c.part.pivot.position, D.gibShadow); for (const c of cash) air(c.m.position, D.cashShadow); if (bonus) for (const it of bonus.items) air(it.m.position, D.cashShadow);
  SHADOWS.count = n; SHADOWS.instanceMatrix.needsUpdate = true;
}

// ---------- jumbotron: a four-sided screen over the stage shows the camera drone's live feed ----------
// the jumbotron's sponsors: canvas ads, one after another, each with a scrolling ticker (it used to re-shoot the whole scene for a live
// feed every other frame; nobody watched it, and it doubled the cost of a frame)
const SPON = (() => { const c = document.createElement('canvas'); c.width = D.feedW * 2; c.height = D.feedH * 2; const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.magFilter = T.NearestFilter; return { c, g: c.getContext('2d'), t, i: 0, at: 0, drawn: -1 }; })();
const SPONSORS = [['MEAT SWEATS CO.', 'SWEAT LIKE YOU MEAN IT', '#3a0a06', '#ff5030', '\u{1F969}'], ['GUTWALKER ENERGY', '100% TOXIC \u2022 0% REGRET', '#0c2a06', '#80ff40', '\u2623'], ['CHOP CHOP KNIVES', 'NOW 30% SHARPER', '#1a1a22', '#e0e8ff', '\u{1F52A}'],
  ["BIG CHOPPER'S CAKES", 'TO DIE FOR', '#3a0a24', '#ff80c0', '\u{1F382}'], ['BONEZ PROTEIN', 'GAINS FROM REMAINS', '#2a2008', '#ffd040', '\u{1F480}'], ['LAWYERS 4 LESS', 'DIED ON TV? CALL US!', '#081a3a', '#60c0ff', '\u2696'], ['LIVE GRENADE COLA', "IT'S A BLAST!", '#3a1206', '#ff9020', '\u{1F4A3}']];
function drawRibbon(ev) { const c = RIBBON.c, g = c.getContext('2d'); g.fillStyle = ev ? '#300400' : '#050403'; g.fillRect(0, 0, c.width, c.height); let x = 8; g.font = 'bold 22px Impact, sans-serif'; g.textBaseline = 'middle'; // the ribbon's artwork: every sponsor in its own colour (or the event, over and over), LED dots over the top
  if (ev) while (x < c.width) { g.fillStyle = '#ffd040'; g.fillText(ev, x, 17); x += g.measureText(ev).width + 16; g.fillStyle = '#ff3018'; g.fillText('\u25B6', x, 17); x += 34; }
  else for (const s of SPONSORS) { g.fillStyle = s[3]; g.fillText(s[0], x, 17); x += g.measureText(s[0]).width + 14; g.fillStyle = '#ffd040'; g.fillText('\u2605', x, 17); x += 30; if (x > c.width - 40) break; }
  g.fillStyle = 'rgba(0,0,0,0.45)'; for (let y = 0; y < c.height; y += 2) g.fillRect(0, y, c.width, 1); for (let xx = 0; xx < c.width; xx += 2) g.fillRect(xx, 0, 1, c.height); RIBBON.t.needsUpdate = true; }
drawRibbon();
// show events in the world, not on the screen: the jumbotron flashes the event card and the wall ribbon runs it, then both go back to the ads
const EVT = { t: '', at: -99 };
function showEvent(t) { EVT.t = String(t).toUpperCase(); EVT.at = performance.now() / 1000; drawRibbon(EVT.t); SPON.drawn = -1; }
function drawEvent(g, W, H, now) { const k = now - EVT.at, on = (k * 4 | 0) % 2 === 0 || k > 1;
  g.fillStyle = on ? '#2a0200' : '#000'; g.fillRect(0, 0, W, H); g.fillStyle = '#ff3018'; g.fillRect(0, 0, W, H * 0.12); g.fillRect(0, H * 0.88, W, H * 0.12);
  g.fillStyle = '#000'; g.font = `bold ${Math.round(H * 0.08)}px monospace`; g.textAlign = 'center'; g.fillText('\u25CF LIVE', W / 2, H * 0.085);
  const words = EVT.t.split(' '), lines = []; let cur = ''; g.font = `bold ${Math.round(H * 0.2)}px Impact, sans-serif`;
  for (const w of words) { const tr = cur ? cur + ' ' + w : w; if (g.measureText(tr).width > W * 0.9 && cur) { lines.push(cur); cur = w; } else cur = tr; } lines.push(cur);
  const fs = Math.min(H * 0.24, H * 0.62 / lines.length), sc = Math.min(1, ...lines.map((l) => W * 0.92 / Math.max(1, (g.font = `bold ${Math.round(fs)}px Impact, sans-serif`, g.measureText(l).width)))), f = Math.round(fs * sc * (k < 0.25 ? 0.7 + k * 1.2 : 1));
  g.font = `bold ${f}px Impact, sans-serif`; g.lineWidth = 6; g.strokeStyle = '#000'; g.fillStyle = on ? '#ffd040' : '#ff6030'; g.textBaseline = 'middle';
  lines.forEach((l, i) => { const y = H / 2 + (i - (lines.length - 1) / 2) * f * 1.05; g.strokeText(l, W / 2, y); g.fillText(l, W / 2, y); }); g.textBaseline = 'alphabetic'; }
function drawSponsor() { const S = SPON, g = S.g, W = S.c.width, H = S.c.height, now = performance.now() / 1000;
  if (EVT.t) { if (now - EVT.at < D.eventTime) { drawEvent(g, W, H, now); S.t.needsUpdate = true; return; } EVT.t = ''; drawRibbon(); S.at = now; }
  if (now - S.at > D.sponsorTime) { S.at = now; S.i = (S.i + 1) % SPONSORS.length; } const [name, tag, bg, fg, icon] = SPONSORS[S.i], k = Math.min(1, (now - S.at) * 3);
  g.fillStyle = bg; g.fillRect(0, 0, W, H); g.globalAlpha = 0.15; g.fillStyle = fg; for (let x = -H; x < W; x += 28) { g.beginPath(); g.moveTo(x + (now * 40) % 28, 0); g.lineTo(x + 14 + (now * 40) % 28, 0); g.lineTo(x + 14 + H + (now * 40) % 28, H); g.lineTo(x + H + (now * 40) % 28, H); g.fill(); } g.globalAlpha = 1; // moving stripes
  g.textAlign = 'center'; g.fillStyle = fg; g.font = `${Math.round(H * 0.3)}px sans-serif`; g.fillText(icon, W / 2, H * 0.36);
  g.font = `bold ${Math.round(H * 0.17 * (0.6 + 0.4 * k))}px Impact, sans-serif`; g.lineWidth = 6; g.strokeStyle = '#000'; g.strokeText(name, W / 2, H * 0.62); g.fillText(name, W / 2, H * 0.62);
  g.font = `bold ${Math.round(H * 0.08)}px sans-serif`; g.fillStyle = '#fff'; g.fillText(tag, W / 2, H * 0.75);
  g.fillStyle = '#000'; g.fillRect(0, H * 0.84, W, H * 0.16); g.fillStyle = '#ffd040'; g.textAlign = 'left'; g.font = `bold ${Math.round(H * 0.09)}px monospace`; // the ticker
  const tick = 'KILL SHOW LIVE IS BROUGHT TO YOU BY ' + SPONSORS.map((s) => s[0]).join(' \u2022 ') + ' \u2022 '; const tw = g.measureText(tick).width, x0 = -((now * 90) % tw); g.fillText(tick, x0, H * 0.955); g.fillText(tick, x0 + tw, H * 0.955);
  S.t.needsUpdate = true; }
const jumbo = new T.Group(); jumbo.screens = []; {
  const S = D.jumboW, H = S * D.feedH / D.feedW, scr = new T.MeshBasicMaterial({ map: SPON.t, fog: false }), frame = new T.MeshLambertMaterial({ color: 0x18161a });
  const JM = model('jumbo'), [jx, jy, jw, jh, jz] = CFG.models.jumboScreen; // the 3D jumbotron: the feed is laid on its four screens
  if (JM) { const k = S / jw, body = new T.Mesh(JM.g, JM.mat); body.scale.setScalar(k); body.position.y = -jy * k; jumbo.add(body);
    for (let i = 0; i < 4; i++) { const f = new T.Mesh(new T.PlaneGeometry(S, jh * k), scr), a = i * Math.PI / 2; f.position.set(Math.sin(a) * (jz + 0.012) * k, 0, Math.cos(a) * (jz + 0.012) * k); f.rotation.y = a; jumbo.add(f); jumbo.screens.push(f); } }
  else { jumbo.add(new T.Mesh(new T.BoxGeometry(S + 0.4, H + 0.4, S + 0.4), frame));
    for (let k = 0; k < 4; k++) { const f = new T.Mesh(new T.PlaneGeometry(S, H), scr), a = k * Math.PI / 2; f.position.set(Math.sin(a) * (S / 2 + 0.21), 0, Math.cos(a) * (S / 2 + 0.21)); f.rotation.y = a; jumbo.add(f); jumbo.screens.push(f); } }
  const live = new T.Mesh(new T.SphereGeometry(0.18, 8, 6), new T.MeshBasicMaterial({ color: 0xff2020 })); live.position.set(0, H / 2 + 0.35, 0); jumbo.add(live); jumbo.live = live;
  const cab = new T.Mesh(new T.BoxGeometry(0.08, D.trussY - D.jumboY, 0.08), new T.MeshBasicMaterial({ color: 0x202020 })); cab.position.y = (D.trussY - D.jumboY) / 2; jumbo.add(cab); jumbo.cab = cab;
  jumbo.visible = false; scene.add(jumbo);
}
let feedN = 0;
function renderFeeds() { // every other frame, re-shoot the drone's view into the jumbotron (the jumbotron itself hidden for the shot)
  const r = active; if (r && r !== JUMBO.r && !r.lay.boss) jumboHang(r); /* a new set gets a whole jumbotron; a wreck stays where it fell (src/props.js) */ if (JUMBO.state !== 'hang') { jumbo.visible = true; return; }
  jumbo.visible = !!r && state === 'play' && !r.lay.boss; if (!jumbo.visible) return; // a boss set's centre belongs to the boss
  jumbo.position.set(r.cx, D.jumboY, r.cz); jumbo.rotation.y += 0.004; jumbo.live.visible = Math.sin(gt * 6) > 0; // it turns slowly so every side of the set sees it
  if (++feedN % 3) return; drawSponsor(); // the ads redraw every third frame (a 2D canvas, no 3D render)
}

// ---------- confetti (set clears, champion kills) and pyro jets (wave starts) ----------
const CONF = new T.InstancedMesh(new T.PlaneGeometry(0.16, 0.1), new T.MeshBasicMaterial({ side: T.DoubleSide }), D.confetti); CONF.count = 0; CONF.frustumCulled = false; scene.add(CONF);
const confetti = []; const CONF_COLS = [0xff3355, 0xffd000, 0x40e0ff, 0x60ff60, 0xff60ff, 0xffffff].map((c) => new T.Color(c));
let confN = 0;
function confettiAt(p, n) { // a burst of confetti thrown out from a point (a prize kill)
  for (let k = 0; k < n; k++) { const i = confN++ % D.confetti, a = Math.random() * 6.283, s = 2 + Math.random() * 4;
    confetti[i] = { x: p.x, y: p.y, z: p.z, vx: Math.cos(a) * s, vz: Math.sin(a) * s, vy: 3 + Math.random() * 5, ph: Math.random() * 6, spin: 2 + Math.random() * 6, t: 0, c: CONF_COLS[i % CONF_COLS.length] }; } }
function confettiBurst() { // a drop from the rigging over the player
  for (let i = 0; i < D.confetti; i++) { const a = Math.random() * 6.283, d = Math.random() * 16;
    confetti[i] = { x: player.pos.x + Math.cos(a) * d, y: D.trussY - Math.random() * 2, z: player.pos.z + Math.sin(a) * d, vy: -1 - Math.random(), ph: Math.random() * 6, spin: 2 + Math.random() * 6, t: 0, c: CONF_COLS[i % CONF_COLS.length] }; }
  sfx.applause(); }
const pyros = [];
function pyro(r, dur = D.pyroT) { const M = placed(r, 'mortar'); if (M.length) for (const [x, z] of M) pyros.push({ x, z, t: dur }); else for (const sx of [-1, 1]) for (const sz of [-1, 1]) pyros.push({ x: r.cx + sx * (r.hx - 3), z: r.cz + sz * (r.hz - 3), t: dur }); sfx.whoosh(); } // jets fire from the set's own mortars, else its corners
function updateFx2(dt) {
  for (const l of domeLamps) if (l.red) l.material.opacity = 0.2 + 0.8 * Math.max(0, Math.sin(gt * 6.283 / CFG.dome.blink + l.ph)) ** 4; // the red ones blink
  let n = 0;
  for (const c of confetti) { if (!c || c.t > 7) continue; c.t += dt;
    if (c.vx) { c.x += c.vx * dt; c.z += c.vz * dt; c.vx *= Math.exp(-2 * dt); c.vz *= Math.exp(-2 * dt); c.vy = Math.max(-1.2, c.vy - 9 * dt); } // (thrown confetti flies out, then flutters down)
    c.y = Math.max(floorAt(c.x, c.z) + 0.02, c.y + c.vy * dt); const fl = c.y > 0.05;
    c.x += Math.sin(gt * 2 + c.ph) * 0.6 * dt * fl; c.z += Math.cos(gt * 1.7 + c.ph) * 0.6 * dt * fl;
    _e.set(fl ? gt * c.spin : -Math.PI / 2, fl ? gt * c.spin * 0.7 : 0, c.ph); CONF.setMatrixAt(n, _m.compose(_v.set(c.x, c.y, c.z), _q.setFromEuler(_e), _s.set(1, 1, 1))); CONF.setColorAt(n++, c.c); }
  CONF.count = n; if (n) { CONF.instanceMatrix.needsUpdate = true; CONF.instanceColor.needsUpdate = true; }
  for (let i = pyros.length - 1; i >= 0; i--) { const p = pyros[i]; p.t -= dt; // a pyro column of volumetric fire (src/firevol.js), dying down at the end
    if (!p.fv) p.fv = fireVol(p.x, floorAt(p.x, p.z), p.z, CFG.firevol.pyroW, CFG.firevol.pyroH); p.fv.scale.setScalar(Math.max(0.05, Math.min(1, p.t * 2)));
    if (p.t <= 0) { fireVolEnd(p.fv); pyros.splice(i, 1); } }
}

// ---------- moving set pieces: barriers rise out of the floor and sink again, reshuffled every wave ----------
// Four slabs per set sit on open floor in the diagonal quarters (clear of doors, walls, pillars and platforms). Risen, a slab is
// cover and blocks movement (its box joins `walls`); sunk, it is gone. Each wave raises a new random mix; a cleared set sinks them all.
const barMat = new T.MeshLambertMaterial({ map: (() => { const t = doorTex.clone(); t.needsUpdate = true; t.repeat.set(2, 0.6); return t; })() });
function barrierAt(r, x, z, horiz, fixed) { const w = horiz ? D.barL : 0.8, d = horiz ? 0.8 : D.barL; // one pop-up slab, sunk until a wave raises it
  const mesh = new T.Mesh(new T.BoxGeometry(w, D.barH, d), model('barrier') ? HIDDEN : barMat); mesh.position.set(x, -D.barH / 2 - 0.05, z); scene.add(mesh); modelIn('barrier', mesh, D.barL, D.barH, 0.9, horiz ? 0 : Math.PI / 2);
  r.barriers.push({ mesh, box: { x0: x - w / 2, x1: x + w / 2, z0: z - d / 2, z1: z + d / 2 }, up: false, k: 0, solid: false, fixed }); }
for (const r of rooms) { r.barriers = []; const own = placed(r, 'popup'); // a set's own pop-up spots (editor): 'up' ones rise every wave, the rest join the shuffle
  for (const [x, z, axis, mode] of own) barrierAt(r, x, z, axis !== 'z', mode === 'up');
  if (!owns(r, 'popup')) for (const [sx, sz] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) for (const at of D.barAt) { // the first spot in this quarter that is open floor
    const horiz = sx * sz > 0, w = horiz ? D.barL : 0.8, d = horiz ? 0.8 : D.barL, x = r.cx + sx * r.ihx * at, z = r.cz + sz * r.ihz * at, m = 1.5;
    const hit = (b) => b.x0 < x + w / 2 + m && b.x1 > x - w / 2 - m && b.z0 < z + d / 2 + m && b.z1 > z - d / 2 - m;
    if (walls.some(hit) || r.plats.some(hit) || floorIn(r, x, z) > 0.01) continue;
    barrierAt(r, x, z, horiz, false); break;
  } }
const _bb = new T.Box3();
function inTrapPath(r, b) { // moving traps need their paths clear: the sweeper's circle, saw lanes, press heads, flame jets (the Live Wire floor is fine)
  const k = r.hzKind; if (!k || k === 'shock') return false;
  const x = (b.box.x0 + b.box.x1) / 2, z = (b.box.z0 + b.box.z1) / 2;
  if (k === 'sweeper') return (owns(r, 'sweeper') ? placed(r, 'sweeper') : [[r.cx, r.cz]]).some(([hx, hz, len]) => Math.hypot(x - hx, z - hz) < (len || Math.min(r.ihx, r.ihz) * 0.55) + D.barL / 2 + 1);
  return (r.hzObjs || []).some((o) => { _bb.setFromObject(o); return _bb.min.x < b.box.x1 + 0.6 && _bb.max.x > b.box.x0 - 0.6 && _bb.min.z < b.box.z1 + 0.6 && _bb.max.z > b.box.z0 - 0.6; });
}
function barriersShuffle(r) { // a new mix each wave: at least one rises (if any is clear of the trap)
  const ok = r.barriers.filter((b) => !inTrapPath(r, b)); for (const b of r.barriers) b.up = ok.includes(b) && (b.fixed || Math.random() < 0.5);
  if (!ok.length) return; if (!ok.some((b) => b.up)) ok[Math.random() * ok.length | 0].up = true; sfx.hzcrush(0.5); shake = Math.max(shake, 0.08);
}
function barriersDown(r) { for (const b of r.barriers || []) b.up = false; }
function updateBarriers(dt) {
  for (const r of rooms) for (const b of r.barriers) { const k0 = b.k; b.k = Math.max(0, Math.min(1, b.k + (b.up ? 1 : -1) * dt / D.barT)); if (b.k === k0) continue;
    b.mesh.position.y = -D.barH / 2 - 0.05 + b.k * D.barH;
    if (b.up && b.k > 0.15 && Math.random() < 0.4) sparks(_v.set(b.mesh.position.x, 0.1, b.mesh.position.z), 2, 0xffc040); // grinding up out of the floor
    const solid = b.k > 0.5; if (solid !== b.solid) { b.solid = solid; if (solid) walls.push(b.box); else walls.splice(walls.indexOf(b.box), 1); } }
}

// ---------- haze: big soft drifting clouds in the set you are in, tinted by its light ----------
const hazeTex = canvasTex(64, 64, (g) => { for (let i = 0; i < 9; i++) { const x = 16 + Math.random() * 32, y = 16 + Math.random() * 32, r = 10 + Math.random() * 14, gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, 'rgba(255,255,255,0.35)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 64); } });
hazeTex.magFilter = T.LinearFilter;
const hazes = Array.from({ length: D.haze }, () => { const s = new T.Sprite(new T.SpriteMaterial({ map: hazeTex, transparent: true, opacity: D.hazeA, depthWrite: false, blending: T.AdditiveBlending, fog: true }));
  s.visible = false; scene.add(s); return { s, ox: 0, oz: 0, y: 0, sp: 0.2 + Math.random() * 0.4, ph: Math.random() * 6.283 }; });
let hazeRoom = null;
function updateHaze() {
  const r = active; if (r !== hazeRoom) { hazeRoom = r; for (const h of hazes) { h.s.visible = !!r; if (!r) continue; h.ox = (Math.random() * 2 - 1) * r.hx * 0.85; h.oz = (Math.random() * 2 - 1) * r.hz * 0.85; h.y = 4 + Math.random() * 5; // above head height, so you never stand inside a cloud
    const sc = 9 + Math.random() * 9; h.s.scale.set(sc, sc * 0.6, 1); h.s.material.color.copy(r.light.color).lerp(_c.setRGB(1, 1, 1), 0.5); } }
  if (!r) return; for (const h of hazes) { h.s.position.set(r.cx + h.ox + Math.sin(gt * 0.05 * h.sp + h.ph) * 6, h.y + Math.sin(gt * 0.3 + h.ph) * 0.3, r.cz + h.oz + Math.cos(gt * 0.04 * h.sp + h.ph) * 6); const d = h.s.position.distanceTo(camera.position), k = Math.min(1, Math.max(0, (d - h.s.scale.x * 0.35) / (h.s.scale.x * 0.5))); h.s.material.opacity = D.hazeA * k; h.s.visible = k > 0.02; } // a cloud fades as you near it: up close it fills the screen and costs the most
}
