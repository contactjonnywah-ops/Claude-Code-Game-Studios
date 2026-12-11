/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- money, keys and the Wonder Wall (CFG.wonder) ----------
// Cash is the player's wallet: prize money and the bonus round add to it (as well as to the ratings), and kills sometimes throw out a
// little. It pays for Wheel of Fate re-spins and for keys. Keys are hidden one per set (a gold key glinting in a corner); each opens one
// locker in the Wonder Wall, a banged-up row of lockers in every corridor between sets, spray-painted and strung with fairy lights.
// A locker holds a prize or a booby prize. With no key, a key can be bought at the wall, at a price that rises with each one bought.
const WONDER = { card: false, cash: 0, keys: 0, bought: 0, lockers: [], keys3d: [], halls: [] };
const walletEl = (() => { const d = document.createElement('div'); d.id = 'wallet'; d.setAttribute('aria-hidden', 'true');
  d.style.cssText = 'position:fixed;left:12px;top:10px;z-index:30;font:bold 18px Impact,sans-serif;letter-spacing:1px;color:#ffd040;text-shadow:0 0 6px #000,2px 2px 0 #000;pointer-events:none';
  document.body.appendChild(d); return d; })();
function walletHud() { walletEl.textContent = '$' + WONDER.cash.toLocaleString() + '   •   KEYS ' + WONDER.keys + (WONDER.card ? '   •   \u{1F0CF} SECOND CHANCE' : ''); walletEl.style.visibility = state === 'play' ? '' : 'hidden'; }
function addCash(v) { WONDER.cash = Math.max(0, WONDER.cash + v); walletHud(); }
const usePrompt = (() => { const d = document.createElement('div'); d.id = 'usep'; d.hidden = true; d.style.cssText = 'position:fixed;left:50%;top:calc(50% + 100px);transform:translateX(-50%);z-index:30;font:22px Impact,sans-serif;letter-spacing:2px;color:#fff;text-shadow:0 0 8px #40ffc0,2px 2px 0 #000;cursor:pointer;text-align:center';
  d.addEventListener('click', () => { tryLocker(); tryDoor(); }); d.addEventListener('touchstart', (e) => { e.preventDefault(); tryLocker(); tryDoor(); }, { passive: false }); document.body.appendChild(d); return d; })(); // tap it on a phone

// ---------- textures ----------
const lockerTex = (() => { const mk = (door, seed) => { const c = document.createElement('canvas'); c.width = 64; c.height = 160; const g = c.getContext('2d'); let s = seed; const rnd = () => ((s = (s * 9301 + 49297) % 233280) / 233280);
    const base = ['#4d5a52', '#5a5048', '#46505c', '#5c5a3e'][seed % 4]; g.fillStyle = base; g.fillRect(0, 0, 64, 160);
    for (let i = 0; i < 40; i++) { g.fillStyle = `rgba(${rnd() < 0.5 ? '20,18,16' : '140,90,40'},${0.12 + rnd() * 0.2})`; g.beginPath(); g.arc(rnd() * 64, rnd() * 160, 2 + rnd() * 7, 0, 7); g.fill(); } // grime, rust, dents
    if (door) { g.fillStyle = '#1a1c1e'; for (let i = 0; i < 6; i++) g.fillRect(16, 14 + i * 5, 32, 2); g.fillStyle = '#9aa0a4'; g.fillRect(52, 76, 5, 14); // vents, latch
      const tags = ['#ff30a0', '#30e0ff', '#ffe030', '#60ff40', '#ff6020']; g.globalAlpha = 0.85; g.strokeStyle = tags[seed % tags.length]; g.lineWidth = 4; g.beginPath(); g.moveTo(6 + rnd() * 10, 60 + rnd() * 40);
      for (let i = 0; i < 5; i++) g.lineTo(6 + rnd() * 52, 50 + rnd() * 90); g.stroke(); g.globalAlpha = 1; // a spray-paint scrawl
      g.fillStyle = '#e8e0c8'; g.font = 'bold 16px monospace'; g.fillText(String(10 + seed), 22, 150); }
    const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.magFilter = T.LinearFilter; return t; };
  return { door: Array.from({ length: 8 }, (_, i) => mk(true, i)), body: mk(false, 3) }; })();
const wonderSignTex = (() => { const c = document.createElement('canvas'); c.width = 256; c.height = 64; const g = c.getContext('2d');
  g.font = 'bold 44px Impact, sans-serif'; g.lineWidth = 8; g.strokeStyle = '#200018'; g.strokeText('WONDER WALL', 14, 48); g.fillStyle = '#ff40c0'; g.fillText('WONDER WALL', 14, 48);
  g.fillStyle = 'rgba(255,64,192,0.6)'; for (let i = 0; i < 5; i++) g.fillRect(30 + i * 44, 50, 3, 6 + i * 2); // drips
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; return t; })();
const keyTex = (() => { const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'); g.fillStyle = '#ffd040'; g.strokeStyle = '#7a5208'; g.lineWidth = 3;
  g.beginPath(); g.arc(20, 32, 13, 0, 7); g.fill(); g.stroke(); g.fillStyle = '#000'; g.beginPath(); g.arc(20, 32, 5, 0, 7); g.fill(); g.fillStyle = '#ffd040';
  g.fillRect(31, 28, 28, 8); g.strokeRect(31, 28, 28, 8); g.fillRect(48, 36, 5, 9); g.fillRect(41, 36, 4, 7); const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; return t; })();

// ---------- the wall: built in every corridor (scene.js hands each corridor here) ----------
// locker doors: the first bank model's front is drawn once into a texture and cut into its ten door faces. The second model has open
// compartments, so each of its lockers gets one of those doors laid over it; an opened locker's swinging door is the same face, so it matches.
const LDOOR = { tex: null, mat: null, geo: [] };
function lockerDoors() { if (LDOOR.mat) return LDOOR; const MA = model('lockerA'); if (!MA) return null; const rt = new T.WebGLRenderTarget(320, 144), sc = new T.Scene(), m = new T.Mesh(MA.g, new T.MeshBasicMaterial({ map: MA.mat.map }));
  sc.add(m); const cam = new T.OrthographicCamera(MA.min[0], MA.max[0], MA.max[1], MA.min[1], -5, 5); cam.position.z = 2;
  LDOOR.draw = () => { const prev = renderer.getRenderTarget(); renderer.setRenderTarget(rt); renderer.render(sc, cam); renderer.setRenderTarget(prev); }; LDOOR.draw(); LDOOR.left = 90; // redrawn for the first frames: the bank's texture loads after the build
  LDOOR.tex = rt.texture; LDOOR.mat = new T.MeshLambertMaterial({ map: rt.texture, emissiveMap: rt.texture, emissive: CFG.models.selfLit, side: T.DoubleSide });
  for (let c = 0; c < 5; c++) for (let rw = 0; rw < 2; rw++) { const g = new T.PlaneGeometry(1, 1), uv = g.attributes.uv, i0 = 0.012; for (let i = 0; i < uv.count; i++) uv.setXY(i, (c + i0 + uv.getX(i) * (1 - 2 * i0)) / 5, (rw + i0 + uv.getY(i) * (1 - 2 * i0)) / 2); LDOOR.geo.push(g); } // crop c*2+rw
  return LDOOR; }
const HALL_ROOF = new T.MeshLambertMaterial({ color: 0x1c1c22, emissive: 0x060608 }), HALL_LAMP = new T.MeshBasicMaterial({ color: 0xfff0d0, toneMapped: false });
function wonderWall(horiz, cx, cz, a, b, o) { // corridor along z (horiz) at x = cx, or along x at z = cz, from a to b; its walls stand o m off the middle
  // the whole + side wall is lined with locker banks (the user's two models, five columns by two rows), stacked two high: four lockers a column. Any locker opens with a key.
  const W = CFG.wonder, BW = W.bankW, MA = model('lockerA'), MB = model('lockerB'), M0 = MA || MB, k = M0 ? BW / M0.size[0] : 1, BH = M0 ? M0.size[1] * k : 1.1, ld = M0 ? M0.size[2] * k : 0.6, lh = BH * W.tiers, side = 1, inner = o - 0.5 - ld / 2;
  const nB = Math.max(1, Math.floor((b - a - 1) / BW)), len = nB * BW, mid = (a + b) / 2, inst = new Map(), doors = []; // lockers against the + side wall, end to end
  const at = (u, d) => (horiz ? new T.Vector3(cx + side * d, 0, u) : new T.Vector3(u, 0, cz + side * d)), face = horiz ? -Math.PI / 2 * side : Math.PI * (side > 0 ? 1 : 0); // facing into the corridor
  const into = at(0, -1).sub(at(0, 0)).normalize(), along = horiz ? new T.Vector3(0, 0, 1) : new T.Vector3(1, 0, 0), right = new T.Vector3(Math.cos(face), 0, -Math.sin(face)); // right: the bank's own +x in the world
  for (let i = 0; i < nB; i++) for (let t = 0; t < W.tiers; t++) { const u = mid + (i - (nB - 1) / 2) * BW, p = at(u, inner), M = (Math.random() < 0.5 ? MA : MB) || M0; if (!M) continue;
    const g = new T.Object3D(); g.position.set(p.x, t * BH, p.z); g.rotation.y = face + (Math.random() - 0.5) * 0.012; g.rotation.z = (Math.random() - 0.5) * 0.008; g.updateMatrix(); // a hair askew, bank to bank
    const off = new T.Matrix4().compose(new T.Vector3(-(M.min[0] + M.size[0] / 2) * k, -M.min[1] * k, -(M.min[2] + M.size[2] / 2) * k), new T.Quaternion(), new T.Vector3(k, k, k)); (inst.get(M) || inst.set(M, []).get(M)).push(g.matrix.clone().multiply(off));
    for (let c = 0; c < 5; c++) for (let rw = 0; rw < 2; rw++) { const x = (c - 2) * BW / 5, y = t * BH + (rw + 0.5) * BH / 2, ctr = p.clone().addScaledVector(right, x).setY(y).addScaledVector(into, ld / 2);
      const crop = c * 2 + rw, Lk = { L: { position: ctr }, ctr, front: ctr.clone().addScaledVector(into, 0.9).setY(0), face, right: right.clone(), into, w: BW / 5, h: BH / 2, open: false, t: 0, hinge: null, n: WONDER.lockers.length, crop };
      if (M === MB && MA && lockerDoors()) { const dm = new T.Matrix4().compose(ctr.clone().addScaledVector(into, 0.012), new T.Quaternion().setFromAxisAngle(_wy, face), new T.Vector3(Lk.w * 0.94, Lk.h * 0.94, 1)); (doors[crop] = doors[crop] || []).push([dm, Lk]); } // the open-fronted bank gets doors
      WONDER.lockers.push(Lk); } }
  doors.forEach((list, crop) => { if (!list) return; const im = new T.InstancedMesh(LDOOR.geo[crop], LDOOR.mat, list.length); list.forEach(([m, Lk], i) => { im.setMatrixAt(i, m); Lk.cover = { im, i }; }); im.computeBoundingSphere(); scene.add(im); });
  for (const [M, mats] of inst) { const im = new T.InstancedMesh(M.g, M.mat, mats.length); mats.forEach((m, i) => im.setMatrixAt(i, m)); im.computeBoundingSphere(); scene.add(im); } // one draw per bank model per corridor
  const w0 = at(mid, inner + ld / 2); // collide: one box along the row
  walls.push(horiz ? { x0: w0.x - ld, x1: w0.x, z0: mid - len / 2, z1: mid + len / 2, h: lh } : { x0: mid - len / 2, x1: mid + len / 2, z0: w0.z - ld, z1: w0.z, h: lh });
  const NM = model('neonWW'); if (NM) { const N = CFG.wonder.neon, k = N.w / NM.size[0], sh = NM.size[1] * k, sd = NM.size[2] * k, sp = at(mid, o - 0.5 - sd / 2), y = lh + N.gap + sh / 2; // the Wonderwall neon sign over the lockers, lit
    const m = new T.Mesh(NM.g, neonMat(NM)); m.scale.setScalar(k); m.position.set(sp.x, y, sp.z); m.rotation.y = face; m.position.sub(_v.set(NM.min[0] + NM.size[0] / 2, NM.min[1] + NM.size[1] / 2, NM.min[2] + NM.size[2] / 2).multiplyScalar(k).applyAxisAngle(_wy, face)); scene.add(m);
    const halo = new T.Mesh(new T.PlaneGeometry(N.w * 1.5, sh * 1.9), NEON.halo), hp = at(mid, o - 0.52); halo.position.set(hp.x, y, hp.z); halo.rotation.y = face; scene.add(halo); // its glow on the wall behind
    const spill = new T.Mesh(new T.PlaneGeometry(N.w * 1.9, lh * 0.9), NEON.spill), lp = at(mid, inner - ld / 2 - 0.02); spill.position.set(lp.x, lh * 0.62, lp.z); spill.rotation.y = face; scene.add(spill); } // and on the locker fronts below
  else { const sign = new T.Mesh(new T.PlaneGeometry(3.2, 0.8), new T.MeshBasicMaterial({ map: wonderSignTex, transparent: true, fog: false })), sp = at(mid, o - 0.52); sign.position.set(sp.x, lh + 0.75, sp.z); sign.rotation.y = face; scene.add(sign); }
  // fairy lights: a string of coloured bulbs sagging between nails along the top of the row, twinkling
  const cols = [0xff3050, 0x40ff60, 0x4080ff, 0xffd030, 0xff60ff], span = len + 0.6, nb = Math.round(span / 0.22), bulbs = [];
  { const rl = b - a + 2, rw = o * 2 + 1, H = CFG.wallH, roof = new T.Mesh(new T.BoxGeometry(horiz ? rw : rl, 0.4, horiz ? rl : rw), HALL_ROOF), rc = at(mid, 0); roof.position.set(rc.x, H + 0.2, rc.z); scene.add(roof); // a roof over the corridor: the next set stays out of sight
    for (let u = a + 3; u < b - 2; u += 6) { const q = at(u, 0), lp = new T.Mesh(new T.BoxGeometry(horiz ? 1.2 : 0.5, 0.06, horiz ? 0.5 : 1.2), HALL_LAMP); lp.position.set(q.x, H - 0.03, q.z); scene.add(lp); } } // strip lamps along its underside
  const bp = [], bc = []; for (let k = 0; k <= nb; k++) { const f = k / nb, u = mid - span / 2 + f * span, sag = Math.sin(f * Math.PI * 3 % Math.PI) * 0.22, p = at(u, inner + ld / 2 - 0.02); bp.push(p.x, lh + 0.32 - sag, p.z); const c = new T.Color(cols[k % cols.length]); bc.push(c.r, c.g, c.b); }
  const bg = new T.BufferGeometry(); bg.setAttribute('position', new T.Float32BufferAttribute(bp, 3)); bg.setAttribute('color', new T.Float32BufferAttribute(bc, 3)); // the whole string is one draw
  bg.computeBoundingSphere(); const pts = new T.Points(bg, new T.PointsMaterial({ map: DECOR.glow || lampGlowTex(), size: 0.16, vertexColors: true, blending: T.AdditiveBlending, transparent: true, depthWrite: false })); pts.frustumCulled = true; scene.add(pts);
  WONDER.halls.push({ pts, base: bc.slice() }); // no real light: a light per corridor would slow every material's shader; the bulbs glow
}
// the neon: its own texture drawn unlit and over-bright (the bloom picks it up), a halo and a wash of its colour on the lockers, and a buzz-flicker now and then
const _wy = new T.Vector3(0, 1, 0), NEON = { mat: null, flick: 0, halo: null, spill: null };
{ const glow = (inner, outer) => { const c = document.createElement('canvas'); c.width = c.height = 128; const g = c.getContext('2d'), gr = g.createRadialGradient(64, 64, 0, 64, 64, 64); gr.addColorStop(0, inner); gr.addColorStop(1, outer); g.fillStyle = gr; g.fillRect(0, 0, 128, 128); return new T.CanvasTexture(c); };
  NEON.halo = new T.MeshBasicMaterial({ map: glow('rgba(255,90,160,0.55)', 'rgba(255,60,120,0)'), transparent: true, blending: T.AdditiveBlending, depthWrite: false, toneMapped: false, fog: false });
  NEON.spill = new T.MeshBasicMaterial({ map: glow('rgba(255,120,90,0.32)', 'rgba(255,80,60,0)'), transparent: true, blending: T.AdditiveBlending, depthWrite: false, toneMapped: false, polygonOffset: true, polygonOffsetFactor: -2 }); }
function neonMat(M) { if (!NEON.mat) NEON.mat = new T.MeshBasicMaterial({ map: M.mat.map, color: new T.Color().setScalar(CFG.wonder.neon.bright), toneMapped: false, side: T.DoubleSide }); return NEON.mat; }
function updateNeon(dt) { const N = CFG.wonder.neon; if (!NEON.mat) return; if (NEON.flick > 0) NEON.flick -= dt; else if (Math.random() < dt * N.flicker) NEON.flick = 0.05 + Math.random() * 0.25;
  const on = NEON.flick > 0 ? (Math.random() < 0.5 ? 0.35 : 1) : 1, k = N.bright * on * (0.96 + Math.sin(gt * 50) * 0.04); NEON.mat.color.setScalar(k); NEON.halo.opacity = on; NEON.spill.opacity = on; }
function lampGlowTex() { if (DECOR.glow) return DECOR.glow; const c = document.createElement('canvas'); c.width = c.height = 32; const g = c.getContext('2d'), gr = g.createRadialGradient(16, 16, 0, 16, 16, 16); gr.addColorStop(0, '#fff'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 32, 32); return (DECOR.glow = new T.CanvasTexture(c)); }

// ---------- keys: one hidden in every set, somewhere along its edge that can be walked to ----------
function hideKey(r) { const W = CFG.wonder; for (let k = 0; k < 400; k++) { const loose = k > 200; /* later tries accept anywhere off the centre lines */ const sx = Math.random() < 0.5 ? -1 : 1, sz = Math.random() < 0.5 ? -1 : 1, along = Math.random() < 0.5;
    const x = r.cx + (along ? (Math.random() * 2 - 1) * (r.hx - 3) : sx * (r.hx - 1.6 - Math.random() * 2)), z = r.cz + (along ? sz * (r.hz - 1.6 - Math.random() * 2) : (Math.random() * 2 - 1) * (r.hz - 3));
    const X = loose ? r.cx + (Math.random() * 2 - 1) * (r.hx - 2) : x, Z = loose ? r.cz + (Math.random() * 2 - 1) * (r.hz - 2) : z; if (Math.abs(X - r.cx) < 6 || Math.abs(Z - r.cz) < 6 || !canReach(r, X, Z)) continue; // not in a doorway lane, and somewhere you can get to
    const s = new T.Sprite(new T.SpriteMaterial({ map: keyTex, transparent: true })), y = floorIn(r, X, Z) + W.keyY; s.scale.setScalar(0.55); s.position.set(X, y, Z); scene.add(s); WONDER.keys3d.push({ s, y, r, ph: Math.random() * 6 }); return; } }

// ---------- opening a locker ----------
const _lk = new T.Vector3(), _lf = new T.Vector3(); let lockerHL = null;
function lockerNear() { const W = CFG.wonder; let best = null, ba = W.aim; camera.getWorldPosition(_lk); camera.getWorldDirection(_lf); // the locker you are looking at, within reach
  for (const L of WONDER.lockers) { if (L.open || Math.hypot(player.pos.x - L.ctr.x, player.pos.z - L.ctr.z) > W.reach + 1.2) continue; const v = L.ctr.clone().sub(_lk), a = v.angleTo(_lf); if (a < ba) { ba = a; best = L; } }
  if (!lockerHL) { lockerHL = new T.LineSegments(new T.EdgesGeometry(new T.PlaneGeometry(1, 1)), new T.LineBasicMaterial({ color: 0xffd040, fog: false })); scene.add(lockerHL); }
  lockerHL.visible = !!best; if (best) { lockerHL.position.copy(best.ctr).addScaledVector(best.into, 0.03); lockerHL.rotation.set(0, best.face, 0); lockerHL.scale.set(best.w * 0.9, best.h * 0.9, 1); } return best; } // a yellow frame round it
function keyPrice() { const P = CFG.wonder.keyCost; return P[Math.min(WONDER.bought, P.length - 1)]; }
function tryLocker() { if (state !== 'play') return; const L = lockerNear(); if (!L) return;
  if (WONDER.keys > 0) { WONDER.keys--; }
  else if (WONDER.cash >= keyPrice()) { addCash(-keyPrice()); WONDER.bought++; pop('KEY BOUGHT', '#ffd040'); sfx.kaching(); }
  else { pop('NEED A KEY — $' + keyPrice().toLocaleString(), '#ff6040'); sfx.boo && sfx.boo(); return; }
  L.open = true; L.t = 0; walletHud(); sfx.door(); lockerDoor(L); setTimeout(() => lockerPrize(L), 450); }
const lockerDoorMat = lockerTex.door.map((t) => new T.MeshLambertMaterial({ map: t, color: 0xb08870 })), lockerHole = new T.MeshBasicMaterial({ color: 0x050403 });
function lockerDoor(L) { // the opened locker: a dark hole and its door swung out on the left hinge
  const g = new T.Group(); g.position.copy(L.ctr).addScaledVector(L.into, 0.02); g.rotation.y = L.face; scene.add(g);
  const hole = new T.Mesh(new T.PlaneGeometry(L.w * 0.86, L.h * 0.86), lockerHole); g.add(hole); const hinge = new T.Group(); hinge.position.set(-L.w * 0.44, 0, 0.01); g.add(hinge);
  if (L.cover) { L.cover.im.setMatrixAt(L.cover.i, new T.Matrix4().makeScale(0, 0, 0)); L.cover.im.instanceMatrix.needsUpdate = true; } // its laid-on door comes off and swings
  const D = lockerDoors(), d = D ? new T.Mesh(D.geo[L.crop || 0], D.mat) : new T.Mesh(new T.BoxGeometry(L.w * 0.88, L.h * 0.88, 0.025), lockerDoorMat[L.n % lockerDoorMat.length]); if (D) d.scale.set(L.w * 0.9, L.h * 0.9, 1); d.position.x = L.w * 0.44; hinge.add(d); L.hinge = hinge; }
// ---------- the Second Chance card: death takes it instead of you ----------
const cardTex = (() => { const c = document.createElement('canvas'); c.width = 128; c.height = 80; const g = c.getContext('2d'); g.fillStyle = '#f4ecd0'; g.fillRect(0, 0, 128, 80); g.strokeStyle = '#d07020'; g.lineWidth = 5; g.strokeRect(4, 4, 120, 72);
  g.fillStyle = '#c03010'; g.textAlign = 'center'; g.font = 'bold 15px Impact, sans-serif'; g.fillText('SECOND CHANCE', 64, 26); g.fillStyle = '#202020'; g.font = 'bold 11px sans-serif'; g.fillText('GET OUT OF DEATH', 64, 46); g.fillText('FREE', 64, 60);
  g.font = '8px sans-serif'; g.fillText('This card may be kept until needed', 64, 72); const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; return t; })();
function secondChance() { const W = CFG.wonder; WONDER.card = false; player.hp = W.reviveHp; walletHud(); announce('SECOND CHANCE!'); sfx.cheer(); crowdHype(1); healEl.style.opacity = 1; aberrate(0.8); shake = Math.max(shake, 0.6);
  const p = player.pos.clone().setY(0.2); shockRing(p, W.reviveR, 0xffe080); confettiAt(p.clone().setY(1.6), 60); pop('GET OUT OF DEATH FREE!', '#ffe080'); // the card burns up and throws everything off you
  for (const e of alive()) { _v.copy(e.root.position).sub(player.pos).setY(0); const d = _v.length(); if (d > W.reviveR) continue; e.kb.addScaledVector(_v.normalize(), 14 * (1 - d / W.reviveR) + 4); e.painT = gt + 0.4; if (!e.champ) e.stunT = gt + 1.5; } }
// ---------- gag prizes: a dog, a balloon, a holiday ----------
const GAGS = [], boneMat = new T.MeshLambertMaterial({ color: 0xe8e0c8, emissive: 0x202018 }), redMat = new T.MeshLambertMaterial({ color: 0xff1020, emissive: 0x400004 });
function gagSparky(L) { const g = new T.Group(); g.position.copy(L.ctr).addScaledVector(L.into, -0.12); g.position.y = L.ctr.y - L.h * 0.38; g.rotation.y = L.face; scene.add(g); // a heap of bones on the locker floor, a skull on top, a collar with a tag
  for (let i = 0; i < 9; i++) { const b = new T.Mesh(new T.CylinderGeometry(0.018, 0.018, 0.16 + Math.random() * 0.1, 5), boneMat); b.position.set((Math.random() - 0.5) * L.w * 0.6, 0.03 + Math.random() * 0.05, (Math.random() - 0.5) * 0.12); b.rotation.set(Math.PI / 2 + (Math.random() - 0.5), Math.random() * 3, Math.random()); g.add(b); }
  const sk = new T.Mesh(new T.SphereGeometry(0.06, 8, 6), boneMat); sk.scale.set(1, 0.85, 1.4); sk.position.set(0, 0.12, 0.03); g.add(sk); const sn = new T.Mesh(new T.BoxGeometry(0.05, 0.04, 0.08), boneMat); sn.position.set(0, 0.1, 0.11); g.add(sn);
  const col = new T.Mesh(new T.TorusGeometry(0.07, 0.012, 5, 12), redMat); col.rotation.x = 1.2; col.position.set(0.06, 0.05, 0.07); g.add(col); sfx.boo(); pop('...GOOD BOY', '#e8e0c8'); }
function gagBalloon(L) { const g = new T.Group(), b = new T.Mesh(new T.SphereGeometry(0.22, 12, 10), new T.MeshLambertMaterial({ color: 0xff1020, emissive: 0x500006 })); b.scale.set(1, 1.2, 1); b.position.y = 0.5; g.add(b);
  const s = new T.Mesh(new T.CylinderGeometry(0.004, 0.004, 0.5, 3), boneMat); s.position.y = 0.05; g.add(s); g.position.copy(L.ctr).addScaledVector(L.into, 0.2); g.position.y -= 0.3; scene.add(g); // floats out and up, bobbing, and away into the rigging
  GAGS.push({ g, t: 0, v: L.into.clone().multiplyScalar(0.5), ph: Math.random() * 6 }); pop('IT FLOATS...', '#ff4050'); }
const pyongTex = (() => { const c = document.createElement('canvas'); c.width = 128; c.height = 96; const g = c.getContext('2d'); g.fillStyle = '#e8dcc0'; g.fillRect(0, 0, 128, 96); g.fillStyle = '#5a6a7a'; g.fillRect(6, 6, 116, 50); g.fillStyle = '#8a8a8a'; for (let i = 0; i < 6; i++) g.fillRect(14 + i * 18, 24 + (i % 2) * 6, 12, 32 - (i % 2) * 6);
  g.fillStyle = '#c02020'; g.fillRect(56, 10, 16, 8); g.fillStyle = '#202020'; g.textAlign = 'center'; g.font = 'bold 10px sans-serif'; g.fillText('GREETINGS FROM', 64, 70); g.fillStyle = '#c02020'; g.font = 'bold 12px Impact, sans-serif'; g.fillText('DISNEYLAND...', 64, 82); g.fillText('PYONGYANG', 64, 93);
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; return t; })();
function gagPyongyang(L) { const m = new T.Mesh(new T.PlaneGeometry(L.w * 0.7, L.w * 0.52), new T.MeshBasicMaterial({ map: pyongTex })); m.position.copy(L.ctr).addScaledVector(L.into, 0.03); m.rotation.set(0, L.face, (Math.random() - 0.5) * 0.3); scene.add(m); sfx.boo(); pop('ALL EXPENSES PAID!', '#ff4040'); } // a postcard taped inside
function updateGags(dt) { for (let i = GAGS.length - 1; i >= 0; i--) { const G = GAGS[i]; G.t += dt; G.g.position.addScaledVector(G.v, dt); G.v.multiplyScalar(Math.exp(-dt * 0.8)); G.g.position.y += dt * (0.25 + Math.min(1, G.t * 0.3)); G.g.rotation.z = Math.sin(gt * 1.3 + G.ph) * 0.15; G.g.position.x += Math.sin(gt * 0.7 + G.ph) * dt * 0.2;
  if (G.t > CFG.wonder.balloonT) { scene.remove(G.g); GAGS.splice(i, 1); } } }
function pickPrize() { const P = CFG.wonder.prizes; let x = Math.random() * P.reduce((a, p) => a + p.w, 0); for (const p of P) if ((x -= p.w) < 0) return p; return P[0]; }
function lockerPrize(L) { const p = pickPrize(), at = L.ctr.clone().addScaledVector(L.into, 0.6), W = CFG.wonder; announce(p.name); if (p.good) { sfx.cheer(); crowdHype(0.5); confettiAt(at, 40); } else { sfx.boo(); crowdHype(0.3); }
  if (p.id === 'health') { player.hp = Math.min(CFG.player.hp, player.hp + W.health); healEl.style.opacity = 0.9; pop('+' + W.health + ' HEALTH', '#30ff40'); }
  else if (p.id === 'ammo') { for (const i of owned) if (isFinite(player.ammo[i])) player.ammo[i] += CFG.weapons[i].pickN * 2; pop('AMMO RESTOCK', '#ffd040'); }
  else if (p.id === 'cash') { const v = W.cashPrize[0] + Math.floor(Math.random() * (W.cashPrize[1] - W.cashPrize[0]) / 50) * 50; addCash(v); score += v; pop('+$' + v.toLocaleString(), '#ffd040'); sfx.kaching(); for (let i = 0; i < 6; i++) cashOut(at); }
  else if (p.id === 'key') { WONDER.keys++; pop('+1 KEY', '#ffd040'); }
  else if (p.id === 'power') { const k = ['double', 'rapid', 'haste'][Math.random() * 3 | 0]; PU[k] = W.powerTime; pop(k.toUpperCase() + '!', '#80e0ff'); }
  else if (p.id === 'gun') { const un = [2, 3, 4, 5].filter((i) => !owned.has(i)); if (un.length) dropGun(L.front.x, L.front.z, un[Math.random() * un.length | 0]); else { player.hp = Math.min(CFG.player.hp, player.hp + W.health); pop('+HEALTH', '#30ff40'); } }
  else if (p.id === 'boom') explode(L.front.clone().setY(1), W.boom);
  else if (p.id === 'glove') { hurt(W.glove, L.L.position); const d = _v.set(player.pos.x - L.L.position.x, 0, player.pos.z - L.L.position.z).normalize(); player.vel.addScaledVector(d, 14); sfx.punch(); shake = Math.max(shake, 0.4); }
  else if (p.id === 'taxman') { const v = Math.round(WONDER.cash * W.tax); addCash(-v); pop('-$' + v.toLocaleString(), '#ff4040'); }
  else if (p.id === 'gas') { WONDER.gas = { at: L.front.clone(), t: W.gasTime }; }
  else if (p.id === 'card') { if (WONDER.card) { WONDER.keys++; pop('ALREADY HOLDING ONE: +1 KEY', '#ffd040'); } else { WONDER.card = true; const s = new T.Sprite(new T.SpriteMaterial({ map: cardTex })); s.scale.set(0.9, 0.56, 1); s.position.copy(at); scene.add(s); GAGS.push({ g: s, t: CFG.wonder.balloonT - 1.6, v: L.into.clone().multiplyScalar(1.2), ph: 0 }); pop('SECOND CHANCE CARD!', '#ffe080'); } }
  else if (p.id === 'voodoo') { const vi = CFG.weapons.findIndex((w) => w.voodoo); owned.add(vi); player.ammo[vi] = Infinity; gun.userData.set = false; setWeapon(vi); pop('VOODOO DOLL — COSTS HEALTH', '#b080ff'); }
  else if (p.id === 'sparky') gagSparky(L); else if (p.id === 'balloon') gagBalloon(L); else if (p.id === 'disney') gagPyongyang(L);
  walletHud(); }

// ---------- every frame ----------
function updateWonder(dt) { if (LDOOR.left > 0) { LDOOR.left--; LDOOR.draw(); } walletHud(); updateNeon(dt); updateGags(dt); const W = CFG.wonder; if (lockerHL && state !== 'play') lockerHL.visible = false;
  for (let i = WONDER.keys3d.length - 1; i >= 0; i--) { const k = WONDER.keys3d[i], s = k.s; s.position.y = k.y + Math.sin(gt * 3 + k.ph) * 0.1; s.material.rotation = Math.sin(gt * 2 + k.ph) * 0.4; // bobbing, turning
    if (Math.random() < dt * 1.2) sparks(s.position, 2, 0xfff0a0); // a glint gives it away
    if (Math.hypot(player.pos.x - s.position.x, player.pos.z - s.position.z) < 1.3 && Math.abs(player.pos.y + 0.8 - s.position.y) < 1.6) { scene.remove(s); WONDER.keys3d.splice(i, 1); WONDER.keys++; pop('KEY FOUND!', '#ffd040'); sfx.kaching(); announce('YOU FOUND A KEY!'); } }
  for (const L of WONDER.lockers) if (L.open && L.hinge && L.t < 1) { L.t = Math.min(1, L.t + dt * 2.5); L.hinge.rotation.y = -1.9 * (1 - (1 - L.t) ** 3); } // the door swings open
  if ((WONDER.tw = (WONDER.tw || 0) + dt) > 0.1) { WONDER.tw = 0; for (const h of WONDER.halls) { if (Math.hypot(player.pos.x - h.pts.geometry.boundingSphere?.center.x, player.pos.z - h.pts.geometry.boundingSphere?.center.z) > 70) continue; const a = h.pts.geometry.attributes.color; // twinkle (a few times a second, near you only)
      for (let i = 0; i < a.count; i++) { const k = 0.45 + 0.55 * (Math.sin(gt * 3 + i * 1.7) > -0.3 ? 1 : 0.2); a.setXYZ(i, h.base[i * 3] * k, h.base[i * 3 + 1] * k, h.base[i * 3 + 2] * k); } a.needsUpdate = true; } }
  if (WONDER.gas) { const G = WONDER.gas; G.t -= dt; if (Math.random() < dt * 14) fxSprite(_v.set(G.at.x + (Math.random() - 0.5) * 2, 0.6 + Math.random(), G.at.z + (Math.random() - 0.5) * 2), 0.8, 3, 2, false, 0x60a020, 0.8);
    if (Math.hypot(player.pos.x - G.at.x, player.pos.z - G.at.z) < 3 && tick(G, 'cough', 0.5)) hurt(W.gas, G.at); if (G.t <= 0) WONDER.gas = null; }
  const L = state === 'play' && lockerNear(), D = !L && state === 'play' && doorNear(); usePrompt.hidden = !(L || D) || !!(wheel && $('wheelp') && !$('wheelp').hidden);
  if (D) usePrompt.textContent = wheel && wheel.state !== 'done' ? 'E \u2014 OPEN THE DOOR (FORFEIT THE WHEEL)' : 'E \u2014 OPEN THE DOOR';
  if (L) usePrompt.textContent = WONDER.keys > 0 ? 'E — OPEN LOCKER (USE A KEY)' : WONDER.cash >= keyPrice() ? 'E — BUY A KEY ($' + keyPrice().toLocaleString() + ') & OPEN' : 'LOCKED — KEY $' + keyPrice().toLocaleString();
}

// build the walls in the corridors scene.js listed, hide a key in every set, and let the Wheel's prompt be tapped on a phone
for (const h of HALLS) wonderWall(...h);
for (const r of rooms) hideKey(r);
{ const wp = $('wheelp'); wp.style.pointerEvents = 'auto'; wp.style.cursor = 'pointer'; wp.addEventListener('click', () => tryWheel()); wp.addEventListener('touchstart', (e) => { e.preventDefault(); tryWheel(); }, { passive: false }); }
