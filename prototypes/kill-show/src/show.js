/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- HUD / messaging ----------
const $ = (id) => document.getElementById(id), puEl = $('pu'), tallyEl = $('tally'), tallyCard = $('tallyCard'), dmgEl = $('dmg'), healEl = $('heal'), msgEl = $('msg'), popsEl = $('pops'), ov = $('ov');
let msgT = 0;
function announce(t) { msgEl.textContent = t; msgT = 2.2; showEvent(t); } // events show in the world (jumbotron, wall ribbon); the hidden #msg keeps them for screen readers // re-triggers the slam-in
function pop(t, color = '#f2e6d8') { const d = document.createElement('div'), m = /^(.*?)( \+\d.*)?$/.exec(t); d.textContent = m[1]; if (m[2]) { const b = document.createElement('b'); b.textContent = m[2].trim(); d.append(b); } d.style.color = color; popsEl.prepend(d); setTimeout(() => d.remove(), 1600); while (popsEl.children.length > 5) popsEl.lastChild.remove(); }
const HYPE = ['THE CROWD GOES WILD!', 'RATINGS SPIKE!', 'MEAT PARADE!', 'SPONSORS LOVE IT!'];
// the style rank (juice.js) multiplies every kill's score
function addScore(base, label) {
  combo = comboT > 0 ? Math.min(8, combo + 1) : 1; comboT = CFG.comboWindow;
  const pts = Math.round(base * combo * styleMul() * (active && active.hot ? CFG.audience.hotMul : 1)); score += pts; RUNSTAT.combo = Math.max(RUNSTAT.combo, combo); comboBump = 1; pop(`${label} +${pts}${combo > 1 ? ' x' + combo : ''}`, combo > 3 ? '#ffb000' : '#f2e6d8');
  if (combo === 5) announce(HYPE[Math.random() * HYPE.length | 0]);
}
const hud = { hp: $('hHp'), w: $('hWep'), a: $('hAmmo'), s: $('hScore'), r: $('hRoom') }, last = {};
function setTxt(k, v) { if (last[k] !== v) { last[k] = v; hud[k].textContent = v; } }
let voSrc = null, voQueue = null; // the announcer line playing, and the one waiting behind it
function updateHud(dt = 0) { // also called with no time step (a weapon swap): timers then just hold
  if (state === 'play' && !voSrc && gt > (updateHud.spon || (updateHud.spon = gt + CFG.vo.sponsor[0]))) { updateHud.spon = gt + CFG.vo.sponsor[0] + Math.random() * (CFG.vo.sponsor[1] - CFG.vo.sponsor[0]); sayOne('sponsor'); } // a sponsor break now and then, when he is not already talking
  { const A = CFG.weapons[player.w].alt, el = $('altcd'), k = A && player.altCd ? Math.min(1, (gt - (player.altT || -99)) / player.altCd) : 1; // alt-fire charge under the crosshair; fades out once ready
    el.style.opacity = !A || state !== 'play' ? 0 : k < 1 ? 1 : Math.max(0, 1 - (gt - player.altT - player.altCd) * 2) || 0; el.firstChild.style.width = k * 100 + '%'; el.classList.toggle('ready', k >= 1); }
  setTxt('hp', Math.ceil(player.hp) + '%'); setTxt('w', CFG.weapons[player.w].name);
  const a = player.ammo[player.w]; setTxt('a', a === Infinity ? '∞' : String(a)); setTxt('s', String(score));
  setTxt('r', active ? `${clearedN + 1}/9` + (active.wave ? ` · W${active.wave}/${active.waves}` : '') : `${clearedN}/9`);
  hud.hp.style.filter = player.hp < 30 ? 'drop-shadow(0 0 6px #f00)' : '';
  comboT -= dt; if (comboT <= 0) spree = 0; msgT -= dt; if (msgT <= 0 && msgEl.textContent) msgEl.textContent = '';
}
// High scores: top 10 kept in this browser; a qualifying run enters three initials
const HS_KEY = 'killshow-scores';
function loadScores() { try { const a = JSON.parse(localStorage.getItem(HS_KEY) || '[]'); return Array.isArray(a) ? a.filter((x) => x && typeof x.s === 'number').slice(0, 10) : []; } catch (e) { return []; } }
function saveScores(a) { try { localStorage.setItem(HS_KEY, JSON.stringify(a.slice(0, 10))); } catch (e) {} }
const esc = (t) => String(t).replace(/[&<>"']/g, (c) => '&#' + c.charCodeAt(0) + ';');
function scoreList(a, n, mark) { return a.length ? '<b>TOP RATINGS</b><br>' + a.slice(0, n).map((x, i) => `${i === mark ? '<b>' : ''}${i + 1}. ${esc(x.i)} — ${x.s} · ${x.sets}/9 · ${esc(x.d)}${i === mark ? '</b>' : ''}`).join('<br>') : ''; }
function renderTitleScores() { const el = $('hsTitle'); if (el) el.innerHTML = scoreList(loadScores(), 5, -1); }
renderTitleScores();
// death: blood pours down the screen from the top, in drips that thicken and merge, until it covers the view
function bloodPour() {
  const c = document.createElement('canvas'), W = c.width = Math.ceil(innerWidth / 4), H = c.height = Math.ceil(innerHeight / 4), g = c.getContext('2d');
  c.id = 'bloodpour'; document.body.appendChild(c); if (RM) { g.fillStyle = 'rgba(110,0,0,0.75)'; g.fillRect(0, 0, W, H); c.style.opacity = 1; return; }
  const drips = Array.from({ length: Math.ceil(W / 3) }, (_, i) => ({ x: i * 3 + Math.random() * 3, y: -Math.random() * 30, v: 18 + Math.random() * 60, w: 2 + Math.random() * 5, d: Math.random() * 0.6 }));
  const t0 = performance.now(); let last = t0;
  const step = (now) => { const dt = Math.min(0.05, (now - last) / 1000), t = (now - t0) / 1000; last = now;
    for (const d of drips) { if (t < d.d) continue; d.y = Math.min(H + 10, d.y + d.v * dt); d.v += 14 * dt;
      g.fillStyle = `rgb(${120 + Math.random() * 30 | 0},0,${Math.random() * 8 | 0})`; g.fillRect(d.x - d.w / 2, 0, d.w, d.y);
      g.beginPath(); g.arc(d.x, d.y, d.w * 0.75, 0, 7); g.fill(); }
    c.style.opacity = Math.min(0.92, 0.35 + t * 0.5).toFixed(2);
    if (t < 3.5 && c.isConnected) requestAnimationFrame(step); };
  requestAnimationFrame(step);
}
function endGame(win) {
  const bp = $('bloodpour'); if (bp) bp.classList.add('dim'); // the blood stays, faded, behind the results
  state = 'over'; document.exitPointerLock && document.exitPointerLock(); if (!win) sfx.boo(1.3);
  const list = loadScores(), rank = list.filter((x) => x.s >= score).length, qualifies = score > 0 && rank < 10;
  let last = ''; try { last = localStorage.getItem('killshow-initials') || ''; } catch (e) {}
  const R = RUNSTAT, mins = Math.floor((gt - R.t0) / 60), secs = String(Math.floor((gt - R.t0) % 60)).padStart(2, '0'), cell = (l, v) => `<div><b>${v}</b>${l}</div>`;
  if (win) sayOne('round', true);
  ov.innerHTML = `<h1>${win ? 'SHOW\'S OVER — YOU WIN' : 'CANCELLED'}</h1><p>${win ? 'The network renews you.' : 'You were gibbed on live TV.'}</p><p>FINAL RATINGS: <b>${score.toLocaleString()}</b> · SETS: ${clearedN}/9</p>`
    + `<div class="sum">${cell('KILLS', R.kills)}${cell('GIBS', R.gibs)}${cell('HEADS', R.decaps)}${cell('LIMBS', R.limbs)}${cell('BEST COMBO', 'x' + R.combo)}${cell('BEST SPREE', R.spree)}${cell('TOP STYLE', RANKS[R.rank || 0][0])}${cell('AIR TIME', mins + ':' + secs)}</div>`
    + (qualifies ? `<div class="hs"><b>${rank === 0 ? 'NEW TOP RATING!' : 'YOU MADE THE TOP 10 — #' + (rank + 1)}</b><br><label for="ini">INITIALS</label> <input id="ini" maxlength="3" value="${esc(last)}" autocomplete="off"> <button id="save" class="sec">SAVE</button></div>` : '')
    + `<div class="hs" id="hsOver">${scoreList(list, 10, -1)}</div><button id="go">ONE MORE SHOW?</button>`;
  ov.style.display = 'flex'; $('go').onclick = () => location.reload();
  if (qualifies) { const save = () => { const i = ($('ini').value || '???').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 3) || '???';
      try { localStorage.setItem('killshow-initials', i); } catch (e) {}
      const a = loadScores(); a.push({ i, s: score, sets: clearedN, d: OPT.difficulty }); a.sort((x, y) => y.s - x.s); saveScores(a);
      $('hsOver').innerHTML = scoreList(a, 10, a.findIndex((x) => x.s === score && x.i === i)); $('save').closest('.hs').innerHTML = '<b>SAVED</b>'; $('go').focus(); };
    $('save').onclick = save; $('ini').onkeydown = (k) => { if (k.key === 'Enter') save(); }; $('ini').focus(); $('ini').select(); }
  else $('go').focus();
}

// ---------- prizes, announcer, set tally ----------
// Kill sprees and multi-kills earn a prize: a gift box drops from the rig near you. Power-ups run on timers.
const PU = { double: 0, rapid: 0, shield: 0, haste: 0, rampage: 0 };
const PRIZES = [
  { id: 'health', name: 'MEGA HEALTH', color: 0x30ff40, w: 3 },
  { id: 'ammo', name: 'AMMO CRATE', color: 0xffb000, w: 3 },
  { id: 'double', name: 'DOUBLE DAMAGE', color: 0xff3020, w: 2 },
  { id: 'rapid', name: 'RAPID FIRE', color: 0xffe040, w: 2 },
  { id: 'shield', name: 'SHIELD', color: 0x40c0ff, w: 1.5 },
  { id: 'haste', name: 'SPEED BOOST', color: 0xc060ff, w: 1.5 },
  { id: 'rampage', name: 'RAMPAGE', color: 0xff2040, w: 1.2, saw: true },
];
PRIZES.find((p) => p.saw).tex = PROPT.wp.saw; // the chainsaw pickup art
const hexCss = (c) => '#' + c.toString(16).padStart(6, '0');
let rampPrev = 1;
const prizes = []; let gt = 0, killTimes = [], spree = 0, STATS = null, tallyT = 0;
const giftGeo = new T.BoxGeometry(0.8, 0.8, 0.8), ribA = new T.BoxGeometry(0.84, 0.84, 0.14), ribB = new T.BoxGeometry(0.14, 0.84, 0.84), ribMat = new T.MeshBasicMaterial({ color: 0xffffff });
const beamGeo = new T.CylinderGeometry(0.6, 0.6, CFG.wallH, 12, 1, true);
function dropPower() { // one of the four power guns, falling like a prize
  const list = CFG.weapons.map((w, i) => [w, i]).filter(([w]) => w.power), [w, wi] = list[Math.random() * list.length | 0];
  dropPrize({ id: 'pw', wi, name: w.name, color: w.color, tex: PROPT.pw[w.power] || (w.power === 'chick' ? chickTex[0] : undefined) }); pop('POWER WEAPON INCOMING!', '#ffd040'); sfx.roar2();
}
function dropPrize(force) {
  const r = STATS && STATS.room; if (!r) return;
  let x = Math.random() * PRIZES.reduce((a, p) => a + p.w, 0), P = force || PRIZES[0];
  if (!force) for (const p of PRIZES) if ((x -= p.w) < 0) { P = p; break; }
  const a = Math.random() * 6.283, d = 3 + Math.random() * 3;
  const px = Math.max(r.cx - r.hx + 2, Math.min(r.cx + r.hx - 2, player.pos.x + Math.cos(a) * d)), pz = Math.max(r.cz - r.hz + 2, Math.min(r.cz + r.hz - 2, player.pos.z + Math.sin(a) * d)), fy = floorAt(px, pz);
  const g = new T.Group(), ptex = P.tex || PROPT.prize[P.id]; if (ptex) g.add(propSprite(ptex, P.tex ? 1.8 : 1.4)); else g.add(new T.Mesh(giftGeo, new T.MeshBasicMaterial({ color: P.color })), new T.Mesh(ribA, ribMat), new T.Mesh(ribB, ribMat));
  g.position.set(px, CFG.wallH - 0.5, pz); g.userData.fy = fy; scene.add(g);
  const beam = new T.Mesh(beamGeo, new T.MeshBasicMaterial({ color: P.color, transparent: true, opacity: 0.25, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide }));
  beam.position.set(px, CFG.wallH / 2, pz); scene.add(beam);
  const ring = new T.Mesh(new T.RingGeometry(0.75, 0.95, 24), new T.MeshBasicMaterial({ color: P.color, transparent: true, opacity: 0.8, depthWrite: false })); ring.rotation.x = -Math.PI / 2; ring.position.set(px, fy + 0.03, pz); scene.add(ring); // landing spot
  prizes.push({ g, beam, ring, P, t: CFG.prizes.life });
  if (!force) pop('PRIZE INCOMING!', '#ffe040'); sfx.pick();
}
function claimPrize(P) {
  if (STATS) STATS.prizes++;
  if (P.id === 'pw') { const w = CFG.weapons[P.wi]; player.ammo[P.wi] += w.give; setWeapon(P.wi); pop(w.name + '!', hexCss(w.color)); announce(w.name + '!'); sfx.roar2(); sfx.pick(); if (LINES[w.power]) sayOne(w.power, true); crowdHype(0.8); return; }
  if (P.id === 'health') { player.hp = Math.min(CFG.player.hp, player.hp + 60); healEl.style.opacity = 1; }
  else if (P.id === 'ammo') CFG.weapons.forEach((w, i) => { if (w.pickN && owned.has(i)) player.ammo[i] += w.pickN * 2; });
  else if (P.id === 'rampage') { if (!(PU.rampage > 0)) rampPrev = player.w; PU.rampage = CFG.rampage.time; player.ammo[0] = Infinity; gun.userData.set = false; setWeapon(0); }
  else PU[P.id] = CFG.prizes.time;
  pop('YOU WIN: ' + P.name + '!', hexCss(P.color)); announce('YOU WIN: ' + P.name + '!'); if (P.id === 'rampage') sayOne('rampage', true); else say(PRIZE_VO[P.id] || 'You win, ' + P.name.toLowerCase() + '!', true); crowdHype(0.6); sfx.cheer(); sfx.pick();
}
function updatePrizes(dt) {
  for (const z of prizes.slice()) {
    z.t -= dt; const g = z.g; g.rotation.y += dt * 2;
    const fy = g.userData.fy || 0; g.position.y = g.position.y > fy + 0.45 ? Math.max(fy + 0.45, g.position.y - dt * 4) : fy + 0.45 + Math.sin(gt * 4) * 0.08;
    z.beam.material.opacity = 0.25 * Math.min(1, z.t / 3) * (0.7 + Math.random() * 0.3);
    const pu = 1 + Math.sin(gt * 8) * 0.15; z.ring.scale.set(pu, pu, 1); z.ring.material.opacity = 0.8 * Math.min(1, z.t / 3); g.scale.setScalar(1 + Math.max(0, Math.sin(gt * 5)) * 0.15);
    const got = g.position.y < fy + 1.5 && Math.abs(fy - player.pos.y) < 1 && Math.hypot(player.pos.x - g.position.x, player.pos.z - g.position.z) < 1.4;
    if (got || z.t <= 0) { scene.remove(g); scene.remove(z.beam); scene.remove(z.ring); prizes.splice(prizes.indexOf(z), 1); if (got) claimPrize(z.P); }
  }
  for (const k in PU) PU[k] = Math.max(0, PU[k] - dt);
  $('rampTint').style.opacity = PU.rampage > 0 ? (PU.rampage < 2 ? 0.5 + 0.5 * Math.sin(gt * 20) : 1) : 0; // red screen while raging, flickering as it runs out
  if (player.ammo[0] > 0 && !(PU.rampage > 0)) { player.ammo[0] = 0; setWeapon(player.ammo[rampPrev] > 0 ? rampPrev : 1); pop('RAMPAGE OVER', '#ff2040'); } // the saw goes, the old gun comes back
  const txt = PRIZES.filter((p) => PU[p.id] > 0).map((p) => { const full = p.id === 'rampage' ? CFG.rampage.time : CFG.prizes.time, k = PU[p.id] / full; return `<div class="pw${PU[p.id] < 3 ? ' low' : ''}" style="color:${hexCss(p.color)}">${p.name} <span style="float:right">${Math.ceil(PU[p.id])}</span><i><u style="width:${(k * 100).toFixed(0)}%"></u></i></div>`; }).join('');
  if (puEl.innerHTML !== txt) puEl.innerHTML = txt;
}
// Every kill feeds sprees (kills without a long pause) and multi-kills (several within a second).
const RUNSTAT = { kills: 0, decaps: 0, gibs: 0, limbs: 0, combo: 0, spree: 0, rank: 0, t0: 0 };
let gibTimes = [], gibSaid = -99, callSaid = -99;
function onKill(how, e) {
  styleKill(how, e); spectacleKill(); const J = CFG.juice; if (how === 'head') hitStop(J.stopHead); else if (how === 'boom') hitStop(J.stopGib); else hitStop(J.stopKill); hitMark(how === 'head' ? 'head' : 'kill'); audienceKill(how, e); if (how === 'head' || how === 'boom' || how === 'glory') crowdFlash(CFG.dress.flashN * (how === 'head' ? 1 : 2)); // a gory kill: the stands light up with cameras
  if (how === 'head' || how === 'boom') sfx.ooh(); // decapitations and gibbings draw a gasp
  RUNSTAT.kills++; if (how === 'head') RUNSTAT.decaps++; healP(CFG.aggro.heal[how] || CFG.aggro.heal.body); crowdHype(how === 'boom' || how === 'head' ? 0.35 : 0.15);
  if (how === 'boom') { RUNSTAT.gibs++; gibTimes = gibTimes.filter((t) => gt - t < CFG.vo.gibWindow); gibTimes.push(gt);
    if (gibTimes.length >= CFG.vo.gibGroup && gt - gibSaid > CFG.vo.gibGap) { gibSaid = gt; gibTimes = []; sayOne('gib', true); sfx.cheer(); crowdHype(1); } }
  if ((how === 'head' || how === 'boom' || how === 'body') && gt - callSaid > CFG.vo.callGap && Math.random() < CFG.vo.callChance) { callSaid = gt; sayOne('call'); }
  if (!STATS) return;
  STATS.kills++; if (how === 'head') STATS.decaps++; RUNSTAT.spree = Math.max(RUNSTAT.spree, spree + 1);
  killTimes = killTimes.filter((t) => gt - t < CFG.prizes.multiWindow); killTimes.push(gt); spree++; STATS.best = Math.max(STATS.best, spree);
  const mk = { 3: 'HOMICIDE!', 5: "HE'S HEATING UP!", 7: 'SERIAL KILLER!' }[killTimes.length];
  const sp = spree % CFG.prizes.spreeEvery === 0 ? (["IT'S A KILLING SPREE!", "HE'S HEATING UP!", 'SERIAL KILLER!'][spree / CFG.prizes.spreeEvery - 1] || 'SERIAL KILLER!') : null;
  if (mk) hitStop(CFG.juice.stopMulti);
  if (mk || sp) { announce(mk || sp); say(sp && Math.random() < 0.5 ? '#streak' : mk || sp, true); sfx.roar2(); dropPrize(); return; }
  const g = { head: 'head', boom: 'boom' }[how];
  if (g && Math.random() < CFG.vo.killChance) sayOne(g); else if (how === 'burn' && Math.random() < CFG.vo.killChance) say('Torched!'); else if (Math.random() < 0.25) say(['Splat!', 'Messy!', 'Ooh!', 'Nice!', 'Big hit!'][Math.random() * 5 | 0]);
}
// Announcer: the browser's own speech synthesis (works offline), deep and fast like a game-show host.
let sayT = 0;
const BONUS_START_KEY = "it's the bonus round! grab that cash!", BONUS_END_KEY = "time's up!";
const GUN_VO = { 2: 'Boomstick!', 3: "Molotovs! Light 'em up!", 4: "The Nailer! Nail 'em to the wall!", 5: 'Meat rocket!' };
// rotating callouts: each group plays its lines in turn, so repeats are spaced out
const LINES = {
  rampage: ['Rampage!', "It's a massacre!", "He's gone (bleep)ing crazy!"],
  flame: ["It's about to get toasty!", 'Anyone for some smores?', "It's barbecue season!"],
  chick: ['Boom time, mother cluckers!', 'I feel like chicken tonight!', 'Spicy chicken wings!'],
  micro: ['Who ordered their gibs well done?', "That's what I call fast food!", "He's gone nuclear!"],
  mini: ["Holy (bleep)! He's got a mini-gun!", 'Hasta la vista, baby!'],
  round: ['Big money!', 'Cash money!', 'Big kills! Bigger prizes!', 'Winner winner chicken dinner!'],
  gib: ['Clean up on aisle everywhere!', "That's disgusting!", "I think I'm gonna be sick!", "He's gone Postal!"],
  call: ["Who's your daddy?!", 'Boom-shack-alacka!', "I'd buy that for a dollar!"],
  boom: ['Gibbed!', '#boom', 'Messy!', 'Splat!'], head: ['Decapitation!', '#head'], // explosion and headshot kills take turns, so no line every time
  bighit: ['#big1', '#big2'], low: ['#low1', '#low2', '#low3'], sponsor: ['#spon1', '#spon2', '#spon3'], between: ['#btw1', '#btw2', '#btw3'], over: ['#over1', '#over2'],
}, lineAt = {};
function sayOne(g, important) { const L = LINES[g], i = lineAt[g] = ((lineAt[g] ?? Math.random() * L.length | 0) + 1) % L.length; say(L[i], important); }
const PRIZE_VO = { health: 'Mega health!', ammo: 'Ammo dump!', double: "He's juiced!", rapid: 'Guns go brrrrr!', shield: 'Shields up!', haste: "Holy (bleep), he's fast!" };
Object.assign(LINES, { sudden: ['Sudden death!', "It's mano a mano!"], love: ['The crowd loves this guy!', 'Would you listen to that crowd, folks!', 'And the crowd goes wild!'], hate: ["Oh no, the crowd aren't happy with that one.", 'What a snooze-fest!', 'Borrrring! Borrrring!'] });
const VO_KEY = { 'big money!': 'cleared', 'homicide!': 'st1', "he's heating up!": 'st2', "it's a killing spree!": 'st3', 'serial killer!': 'st4',
  'mega health!': 'win_health', 'ammo dump!': 'win_ammo', "he's juiced!": 'win_double', 'guns go brrrrr!': 'win_rapid', 'shields up!': 'win_shield', "holy (bleep), he's fast!": 'win_haste',
  'sudden death!': 'sx_sudden', "it's mano a mano!": 'sx_sudden2', "let's hear it for our champion!": 'sx_champ',
  'the crowd loves this guy!': 'love1', 'would you listen to that crowd, folks!': 'love2', 'and the crowd goes wild!': 'love3',
  "oh no, the crowd aren't happy with that one.": 'hate1', 'what a snooze-fest!': 'hate2', 'borrrring! borrrring!': 'hate3', 'sudden death! clear the set before the clock runs out!': 'sx_sudden', 'ladies and gentlemen... here comes the champion!': 'sx_champ', 'the crowd loves you!': 'sx_love', 'uh oh... the crowd is turning on you!': 'sx_hate', "it's time to vote! audience, you decide what happens next!": 'vote_start', 'the audience has spoken!': 'vote_end', "it's a massacre!": 'rampage2', "he's gone (bleep)ing crazy!": 'rampage3', "it's about to get toasty!": 'flame1', 'anyone for some smores?': 'flame2', "it's barbecue season!": 'flame3',
  'boom time, mother cluckers!': 'chick1', 'i feel like chicken tonight!': 'chick2', 'spicy chicken wings!': 'chick3',
  'who ordered their gibs well done?': 'micro1', "that's what i call fast food!": 'micro2', "he's gone nuclear!": 'micro3', "holy (bleep)! he's got a mini-gun!": 'mini1', 'hasta la vista, baby!': 'mini2',
  'cash money!': 'round1', 'big kills! bigger prizes!': 'round2', 'winner winner chicken dinner!': 'round3', 'clean up on aisle everywhere!': 'gib1', "that's disgusting!": 'gib2',
  "i think i'm gonna be sick!": 'gib3', "he's gone postal!": 'gib4', "who's your daddy?!": 'call1', 'boom-shack-alacka!': 'call2', "i'd buy that for a dollar!": 'call3', 'boomstick!': 'gun_sg', "molotovs! light 'em up!": 'gun_mol', "the nailer! nail 'em to the wall!": 'gun_nail', 'meat rocket!': 'gun_rl', 'rampage!': 'rampage', 'fight!': 'fight', 'final set. meet the mascot!': 'final', 'welcome to buzzsaw alley. fight!': 'hz_saw', 'welcome to the barbecue. fight!': 'hz_flame',
  'welcome to the press. fight!': 'hz_crusher', 'welcome to the sweeper. fight!': 'hz_sweeper', 'welcome to live wire. fight!': 'hz_shock', 'wave 1!': 'wave1', 'wave 2!': 'wave2', 'wave 3!': 'wave3',
  'final wave!': 'finalwave', 'set cleared! big money!': 'cleared', 'multi kill!': 'multi', 'mega kill!': 'mega', 'monster kill!': 'monster', 'killing spree!': 'spree', 'rampage!': 'rampage',
  'unstoppable!': 'unstoppable', 'godlike!': 'godlike', 'decapitation!': 'decap', 'torched!': 'torched', 'gibbed!': 'gibbed', 'splat!': 'splat', 'messy!': 'messy', 'ooh!': 'ooh', 'nice!': 'nice',
  'big hit!': 'bighit', 'you win, mega health!': 'win_health', 'you win, ammo crate!': 'win_ammo', 'you win, double damage!': 'win_double', 'you win, rapid fire!': 'win_rapid',
  'you win, shield!': 'win_shield', 'you win, speed boost!': 'win_haste', 'the mascot is down!': 'mascot', 'ladies and gentlemen... put your hands together for... the mascot!': 'boss_intro',
  "he's bleeding, folks! keep it coming!": 'boss_hurt', 'uh oh. now the mascot is mad!': 'boss_rage', 'one more hit! finish him!': 'boss_low', [BONUS_START_KEY]: 'bonus_start', [BONUS_END_KEY]: 'bonus_end' };
Object.assign(VO_KEY, { '#big1': 'ann_big1', '#big2': 'ann_big2', '#boom': 'ann_boom', '#head': 'ann_head', '#low1': 'ann_low1', '#low2': 'ann_low2', '#low3': 'ann_low3', '#spon1': 'ann_spon1', '#spon2': 'ann_spon2', '#spon3': 'ann_spon3',
  '#btw1': 'ann_btw1', '#btw2': 'ann_btw2', '#btw3': 'ann_btw3', '#over1': 'ann_over1', '#over2': 'ann_over2', '#streak': 'ann_streak' }); // clips with no on-screen text (assets/vo2.js), keyed by tag
function playVO(vb) { if (!AC) return; const s = AC.createBufferSource(), a = AC.createGain(); s.buffer = vb; a.gain.value = 1.1; s.connect(a).connect(voBus || master); s.onended = () => { if (voSrc === s) voSrc = null; if (voQueue) { const q = voQueue; voQueue = null; playVO(q); } }; s.start(); voSrc = s; }
function say(text, important) {
  const now = performance.now(), vb = VOB[VO_KEY[text.toLowerCase()]];
  if (vb && AC && OPT.volume > 0) { // recorded announcer line; a line without a recording stays on screen only
    if (!important && (now < sayT || voSrc)) return;
    if (voSrc) { voQueue = vb; return; } // let the current line finish; the newest waiting line plays next
    const s = AC.createBufferSource(), a = AC.createGain(); s.buffer = vb; a.gain.value = 1.1; s.connect(a).connect(voBus || master); s.onended = () => { if (voSrc === s) voSrc = null; if (voQueue) { const q = voQueue; voQueue = null; playVO(q); } }; s.start(); voSrc = s; sayT = now + 600; return;
  }
}
// Between sets: a results card, with a bonus for accuracy, speed and prizes won.
function showTally() {
  const s = STATS, time = Math.round(gt - s.t0), acc = s.shots ? s.hits / s.shots : 0;
  const earned = score - s.score0, bonus = 1000 + Math.round(acc * 1000) + Math.max(0, 150 - time) * 10 + s.prizes * 250;
  score += bonus;
  const rows = [['Kills', s.kills], ['Decapitations', s.decaps], ['Limbs severed', s.limbs], ['Accuracy', Math.round(acc * 100) + '%'], ['Best spree', s.best], ['Prizes won', s.prizes],
    ['Time', `${Math.floor(time / 60)}:${String(time % 60).padStart(2, '0')}`], ['Ratings this set', earned], ['Set bonus', '+' + bonus]];
  tallyCard.innerHTML = `<h2>SET ${clearedN} OF 9 CLEARED</h2>` + rows.map(([k, v], i) => `<div class="row" style="animation-delay:${i * 0.12}s"><span>${k}</span><b>${v}</b></div>`).join('')
    + `<div class="row total" style="animation-delay:${rows.length * 0.12}s"><span>TOTAL RATINGS</span><b>${score}</b></div><div class="hint">${clearedN === rooms.length ? 'SPACE / CLICK for the finale' : 'SPACE / CLICK for the next set'}</div>`;
  tallyEl.hidden = false; state = 'tally'; tallyT = 7; firing = false; msgEl.textContent = ''; setTxt('s', String(score));
}
function queueTally() { if (state === 'play') showTally(); else if (state !== 'over') setTimeout(queueTally, 300); }
function endTally() {
  if (state !== 'tally') return; tallyEl.hidden = true;
  if (clearedN === rooms.length) return endGame(true);
  state = 'play'; if (document.pointerLockElement !== cv) go();
  if (pendingBonus) { const r = pendingBonus; pendingBonus = null; startBonus(r); return; }
  if (pendingVote) { const r = pendingVote; pendingVote = null; startVote(r); return; }
}
// ---------- bonus round: cash rains into the set you just cleared; grab what you can before the clock runs out ----------
let pendingBonus = null, pendingVote = null, bonus = null;
const BONUS_START = "It's the bonus round! Grab that cash!", BONUS_END = "Time's up!";
function startBonus(r) {
  bonus = { r, t: CFG.bonus.time, got: 0, spawnT: 0.5, items: [] }; $('bonusHud').hidden = false;
  announce('BONUS ROUND!'); say(BONUS_START, true); sfx.applause(); sfx.roar2();
}
function bonusItem(r) {
  const B = CFG.bonus, kinds = Object.keys(B.weight); let x = Math.random() * kinds.reduce((a, k) => a + B.weight[k], 0), kind = kinds[0];
  for (const k of kinds) if ((x -= B.weight[k]) < 0) { kind = k; break; }
  const px = r.cx + (Math.random() * 2 - 1) * (r.hx - 2.5), pz = r.cz + (Math.random() * 2 - 1) * (r.hz - 2.5), fy = floorAt(px, pz);
  const m = PROPT.bonus[kind] ? propSprite(PROPT.bonus[kind], kind === 'gem' ? 0.9 : 1.1) : new T.Mesh(new T.BoxGeometry(0.6, 0.3, 0.4), new T.MeshBasicMaterial({ color: 0x40c040 }));
  m.position.set(px, CFG.wallH - 0.4, pz); scene.add(m); bonus.items.push({ m, kind, fy, t: B.life });
}
// cash on the floor glints now and then: a small four-point star pops on it, nudged toward the camera so the sprite does not hide it
let GLINT_TEX = null;
function cashGlint(it, dt) { if ((it.gl = (it.gl ?? Math.random()) - dt) > 0 || !it.m.visible) return; const B = CFG.bonus; it.gl = B.glintEvery * (0.6 + Math.random() * 0.8);
  GLINT_TEX = GLINT_TEX || canvasTex(32, 32, (g, w, h) => { for (const [dx, dy] of [[1, 0], [0, 1]]) { const gr = g.createLinearGradient(16 - 16 * dx, 16 - 16 * dy, 16 + 16 * dx, 16 + 16 * dy); gr.addColorStop(0, 'rgba(255,255,255,0)'); gr.addColorStop(0.5, '#fff'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(dx ? 0 : 15, dx ? 15 : 0, dx ? 32 : 2, dx ? 2 : 32); } const c = g.createRadialGradient(16, 16, 0, 16, 16, 7); c.addColorStop(0, '#fff'); c.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = c; g.fillRect(0, 0, 32, 32); });
  const s = it.m.scale.x, p = _v.copy(it.m.position).add(_v2.set((Math.random() - 0.5) * s * 0.6, (Math.random() - 0.3) * s * 0.4, 0)); p.addScaledVector(_v2.subVectors(camera.position, p).normalize(), 0.2);
  fxSprite(p, 0.05, B.glintSize, 0.3, true, 0xfff0b0, 0, GLINT_TEX); }
function updateBonus(dt) {
  if (!bonus || state !== 'play') return; const B = CFG.bonus, b = bonus;
  b.t -= dt; b.r.hazard.update(dt, true); // the set's hazard keeps running
  if ((b.spawnT -= dt) <= 0 && b.t > 1) { b.spawnT = B.every; bonusItem(b.r); }
  for (let i = b.items.length - 1; i >= 0; i--) { const it = b.items[i], m = it.m; it.t -= dt;
    m.position.y = m.position.y > it.fy + 0.55 ? Math.max(it.fy + 0.55, m.position.y - dt * 7) : it.fy + 0.55 + Math.sin(gt * 5 + i) * 0.08;
    m.visible = it.t > 1.5 || Math.sin(gt * 30) > 0; // blinks before it vanishes
    cashGlint(it, dt);
    const got = Math.hypot(player.pos.x - m.position.x, player.pos.z - m.position.z) < 1.3 && Math.abs(it.fy - player.pos.y) < 1;
    if (got || it.t <= 0) { scene.remove(m); b.items.splice(i, 1);
      if (got) { const v = B.value[it.kind]; score += v; addCash(v); b.got += v; pop('+$' + v, it.kind === 'gem' ? '#80e0ff' : '#ffd040'); sfx.kaching(); if (it.kind === 'gem') sfx.roar2(); } } }
  $('bonusHud').textContent = 'BONUS ROUND  0:' + String(Math.max(0, Math.ceil(b.t))).padStart(2, '0') + '  \u00b7  $' + b.got.toLocaleString();
  if (b.t <= 0) { // time is up: clear the floor, bank it, open the way on
    for (const it of b.items) scene.remove(it.m); $('bonusHud').hidden = true;
    announce('TIME\'S UP! $' + b.got.toLocaleString() + ' BANKED'); say(BONUS_END, true); sfx.cheer(); const vr = b.r; bonus = null; setTimeout(() => startVote(vr), 1500); // after the bonus, the audience votes
  }
}
