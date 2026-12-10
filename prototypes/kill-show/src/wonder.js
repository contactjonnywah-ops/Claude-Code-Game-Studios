/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- money, keys and the Wonder Wall (CFG.wonder) ----------
// Cash is the player's wallet: prize money and the bonus round add to it (as well as to the ratings), and kills sometimes throw out a
// little. It pays for Wheel of Fate re-spins and for keys. Keys are hidden one per set (a gold key glinting in a corner); each opens one
// locker in the Wonder Wall, a banged-up row of lockers in every corridor between sets, spray-painted and strung with fairy lights.
// A locker holds a prize or a booby prize. With no key, a key can be bought at the wall, at a price that rises with each one bought.
const WONDER = { cash: 0, keys: 0, bought: 0, lockers: [], keys3d: [], halls: [] };
const walletEl = (() => { const d = document.createElement('div'); d.id = 'wallet'; d.setAttribute('aria-hidden', 'true');
  d.style.cssText = 'position:fixed;left:12px;top:10px;z-index:30;font:bold 18px Impact,sans-serif;letter-spacing:1px;color:#ffd040;text-shadow:0 0 6px #000,2px 2px 0 #000;pointer-events:none';
  document.body.appendChild(d); return d; })();
function walletHud() { walletEl.textContent = '$' + WONDER.cash.toLocaleString() + '   •   KEYS ' + WONDER.keys; walletEl.style.visibility = state === 'play' ? '' : 'hidden'; }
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
    const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.magFilter = T.NearestFilter; return t; };
  return { door: Array.from({ length: 8 }, (_, i) => mk(true, i)), body: mk(false, 3) }; })();
const wonderSignTex = (() => { const c = document.createElement('canvas'); c.width = 256; c.height = 64; const g = c.getContext('2d');
  g.font = 'bold 44px Impact, sans-serif'; g.lineWidth = 8; g.strokeStyle = '#200018'; g.strokeText('WONDER WALL', 14, 48); g.fillStyle = '#ff40c0'; g.fillText('WONDER WALL', 14, 48);
  g.fillStyle = 'rgba(255,64,192,0.6)'; for (let i = 0; i < 5; i++) g.fillRect(30 + i * 44, 50, 3, 6 + i * 2); // drips
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; return t; })();
const keyTex = (() => { const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'); g.fillStyle = '#ffd040'; g.strokeStyle = '#7a5208'; g.lineWidth = 3;
  g.beginPath(); g.arc(20, 32, 13, 0, 7); g.fill(); g.stroke(); g.fillStyle = '#000'; g.beginPath(); g.arc(20, 32, 5, 0, 7); g.fill(); g.fillStyle = '#ffd040';
  g.fillRect(31, 28, 28, 8); g.strokeRect(31, 28, 28, 8); g.fillRect(48, 36, 5, 9); g.fillRect(41, 36, 4, 7); const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; return t; })();

// ---------- the wall: built in every corridor (scene.js hands each corridor here) ----------
function wonderWall(horiz, cx, cz, a, b, o) { // corridor along z (horiz) at x = cx, or along x at z = cz, from a to b; its walls stand o m off the middle
  const W = CFG.wonder, n = W.lockers, lw = 0.75, ld = 0.55, lh = 2.1, mid = (a + b) / 2, side = 1, inner = o - 0.5 - ld / 2; // lockers against the + side wall
  const at = (u, d) => (horiz ? new T.Vector3(cx + side * d, 0, u) : new T.Vector3(u, 0, cz + side * d)), face = horiz ? -Math.PI / 2 * side : Math.PI * (side > 0 ? 1 : 0); // facing into the corridor
  const bodyMat = new T.MeshLambertMaterial({ map: lockerTex.body, emissiveMap: lockerTex.body, emissive: 0x505050 }), group = new T.Group(); scene.add(group);
  for (let i = 0; i < n; i++) { const u = mid + (i - (n - 1) / 2) * lw, p = at(u, inner), L = new T.Group(); L.position.copy(p); L.rotation.y = face + (horiz ? 0 : 0); group.add(L);
    const body = new T.Mesh(new T.BoxGeometry(lw * 0.96, lh, ld), bodyMat); body.position.y = lh / 2; L.add(body); L.rotation.z = (Math.random() - 0.5) * 0.02; // slightly askew
    const hinge = new T.Group(); hinge.position.set(-lw * 0.47, 0, ld / 2 + 0.01); L.add(hinge);
    const door = new T.Mesh(new T.BoxGeometry(lw * 0.92, lh * 0.94, 0.03), new T.MeshLambertMaterial({ map: lockerTex.door[(i + Math.floor(u)) % 8], emissiveMap: lockerTex.door[(i + Math.floor(u)) % 8], emissive: 0x606060 })); door.position.set(lw * 0.46, lh / 2, 0); hinge.add(door);
    const fy = Math.sin(i * 2.7) * 0.05; door.rotation.z = fy * 0.2; // a dented door hangs a little crooked
    const front = at(u, inner - ld / 2 - 0.9);
    WONDER.lockers.push({ L, hinge, front, open: false, t: 0 }); }
  const w0 = at(mid, inner + ld / 2), len = n * lw; // collide: one box along the row
  walls.push(horiz ? { x0: w0.x - ld, x1: w0.x, z0: mid - len / 2, z1: mid + len / 2, h: lh } : { x0: mid - len / 2, x1: mid + len / 2, z0: w0.z - ld, z1: w0.z, h: lh });
  const sign = new T.Mesh(new T.PlaneGeometry(3.2, 0.8), new T.MeshBasicMaterial({ map: wonderSignTex, transparent: true, fog: false })), sp = at(mid, o - 0.52); sign.position.set(sp.x, lh + 0.75, sp.z); sign.rotation.y = face; scene.add(sign);
  // fairy lights: a string of coloured bulbs sagging between nails along the top of the row, twinkling
  const cols = [0xff3050, 0x40ff60, 0x4080ff, 0xffd030, 0xff60ff], span = len + 0.6, nb = Math.round(span / 0.22), bulbs = [];
  for (let k = 0; k <= nb; k++) { const f = k / nb, u = mid - span / 2 + f * span, sag = Math.sin(f * Math.PI * 3 % Math.PI) * 0.22, p = at(u, inner + ld / 2 - 0.02);
    const s = new T.Sprite(new T.SpriteMaterial({ map: DECOR.glow || lampGlowTex(), color: cols[k % cols.length], blending: T.AdditiveBlending, transparent: true, depthWrite: false })); s.scale.setScalar(0.16); s.position.set(p.x, lh + 0.32 - sag, p.z); scene.add(s); bulbs.push(s); }
  WONDER.halls.push({ bulbs }); // no real light: a light per corridor would slow every material's shader; the bulbs glow
}
function lampGlowTex() { if (DECOR.glow) return DECOR.glow; const c = document.createElement('canvas'); c.width = c.height = 32; const g = c.getContext('2d'), gr = g.createRadialGradient(16, 16, 0, 16, 16, 16); gr.addColorStop(0, '#fff'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 32, 32); return (DECOR.glow = new T.CanvasTexture(c)); }

// ---------- keys: one hidden in every set, somewhere along its edge that can be walked to ----------
function hideKey(r) { const W = CFG.wonder; for (let k = 0; k < 400; k++) { const loose = k > 200; /* later tries accept anywhere off the centre lines */ const sx = Math.random() < 0.5 ? -1 : 1, sz = Math.random() < 0.5 ? -1 : 1, along = Math.random() < 0.5;
    const x = r.cx + (along ? (Math.random() * 2 - 1) * (r.hx - 3) : sx * (r.hx - 1.6 - Math.random() * 2)), z = r.cz + (along ? sz * (r.hz - 1.6 - Math.random() * 2) : (Math.random() * 2 - 1) * (r.hz - 3));
    const X = loose ? r.cx + (Math.random() * 2 - 1) * (r.hx - 2) : x, Z = loose ? r.cz + (Math.random() * 2 - 1) * (r.hz - 2) : z; if (Math.abs(X - r.cx) < 6 || Math.abs(Z - r.cz) < 6 || !canReach(r, X, Z)) continue; // not in a doorway lane, and somewhere you can get to
    const s = new T.Sprite(new T.SpriteMaterial({ map: keyTex, transparent: true })), y = floorIn(r, X, Z) + W.keyY; s.scale.setScalar(0.55); s.position.set(X, y, Z); scene.add(s); WONDER.keys3d.push({ s, y, r, ph: Math.random() * 6 }); return; } }

// ---------- opening a locker ----------
function lockerNear() { let best = null, bd = CFG.wonder.reach; for (const L of WONDER.lockers) { if (L.open) continue; const d = Math.hypot(player.pos.x - L.front.x, player.pos.z - L.front.z); if (d < bd) { bd = d; best = L; } } return best; }
function keyPrice() { const P = CFG.wonder.keyCost; return P[Math.min(WONDER.bought, P.length - 1)]; }
function tryLocker() { if (state !== 'play') return; const L = lockerNear(); if (!L) return;
  if (WONDER.keys > 0) { WONDER.keys--; }
  else if (WONDER.cash >= keyPrice()) { addCash(-keyPrice()); WONDER.bought++; pop('KEY BOUGHT', '#ffd040'); sfx.kaching(); }
  else { pop('NEED A KEY — $' + keyPrice().toLocaleString(), '#ff6040'); sfx.boo && sfx.boo(); return; }
  L.open = true; L.t = 0; walletHud(); sfx.door(); setTimeout(() => lockerPrize(L), 450); }
function pickPrize() { const P = CFG.wonder.prizes; let x = Math.random() * P.reduce((a, p) => a + p.w, 0); for (const p of P) if ((x -= p.w) < 0) return p; return P[0]; }
function lockerPrize(L) { const p = pickPrize(), at = L.front.clone().setY(1.3), W = CFG.wonder; announce(p.name); if (p.good) { sfx.cheer(); crowdHype(0.5); confettiAt(at, 40); } else { sfx.boo(); crowdHype(0.3); }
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
  walletHud(); }

// ---------- every frame ----------
function updateWonder(dt) { walletHud(); const W = CFG.wonder;
  for (let i = WONDER.keys3d.length - 1; i >= 0; i--) { const k = WONDER.keys3d[i], s = k.s; s.position.y = k.y + Math.sin(gt * 3 + k.ph) * 0.1; s.material.rotation = Math.sin(gt * 2 + k.ph) * 0.4; // bobbing, turning
    if (Math.random() < dt * 1.2) sparks(s.position, 2, 0xfff0a0); // a glint gives it away
    if (Math.hypot(player.pos.x - s.position.x, player.pos.z - s.position.z) < 1.3 && Math.abs(player.pos.y + 0.8 - s.position.y) < 1.6) { scene.remove(s); WONDER.keys3d.splice(i, 1); WONDER.keys++; pop('KEY FOUND!', '#ffd040'); sfx.kaching(); announce('YOU FOUND A KEY!'); } }
  for (const L of WONDER.lockers) if (L.open && L.t < 1) { L.t = Math.min(1, L.t + dt * 2.5); L.hinge.rotation.y = -1.9 * (1 - (1 - L.t) ** 3); } // the door swings open
  for (const h of WONDER.halls) { h.bulbs.forEach((b, i) => { b.material.opacity = 0.45 + 0.55 * (Math.sin(gt * 3 + i * 1.7) > -0.3 ? 1 : 0.2); }); }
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
