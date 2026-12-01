/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- spectacle: the crowd throws things, champion mini-bosses, mid-set twists (CFG.spectacle) ----------
const SPX_LINES = { sudden: 'Sudden death! Clear the set before the clock runs out!', lights: 'Lights out...', champ: 'Ladies and gentlemen... here comes the champion!', love: 'The crowd loves you!', hate: 'Uh oh... the crowd is turning on you!' };

// --- the crowd throws things: gifts when the audience is happy, bottles when it is not ---
const thrown = []; let throwT = 6, saidLove = -99, saidHate = -99;
const ringGeo = new T.RingGeometry(0.75, 1.0, 20);
function crowdThrow(kind, tx, tz, item) { // lobbed from the top of a set wall onto (tx, tz)
  const r = active, side = Math.random() * 4 | 0, u = Math.random() * 2 - 1;
  const ox = side < 2 ? r.cx + u * r.hx : r.cx + (side === 2 ? -r.hx : r.hx), oz = side < 2 ? r.cz + (side === 0 ? -r.hz : r.hz) : r.cz + u * r.hz;
  const tex = kind === 'bottle' ? PROPT.prj.molotov : item && item.gun ? PROPT.wp[GUN_ART[item.wi]] : PROPT.prize[item && item.type === 'health' ? 'health' : 'ammo'];
  const m = tex ? propSprite(tex, kind === 'bottle' ? 0.45 : 0.8) : new T.Mesh(new T.BoxGeometry(0.4, 0.4, 0.4), new T.MeshBasicMaterial({ color: kind === 'bottle' ? 0x40a040 : 0xffd040 }));
  m.position.set(ox, CFG.wallH + 1.2, oz); scene.add(m);
  const ty = floorAt(tx, tz), ring = new T.Mesh(ringGeo, new T.MeshBasicMaterial({ color: kind === 'bottle' ? 0xff3020 : 0x40ff60, transparent: true, opacity: 0.8, depthWrite: false, side: T.DoubleSide }));
  ring.rotation.x = -Math.PI / 2; ring.position.set(tx, ty + 0.04, tz); scene.add(ring); // where it will land
  thrown.push({ kind, item, m, ring, ox, oz, oy: CFG.wallH + 1.2, tx, tz, ty, t: 0, dur: CFG.spectacle.flight * (0.85 + Math.random() * 0.3) });
}
function crowdTurn() {
  const S = CFG.spectacle, r = active, near = (k) => { const a = Math.random() * 6.283, d = k * (0.4 + Math.random() * 0.6);
    return [Math.max(r.cx - r.hx + 1.5, Math.min(r.cx + r.hx - 1.5, player.pos.x + Math.cos(a) * d)), Math.max(r.cz - r.hz + 1.5, Math.min(r.cz + r.hz - 1.5, player.pos.z + Math.sin(a) * d))]; };
  if (audience >= S.giftAt) { // a gift lands near you: a gun you lack, else health or ammo
    const un = [2, 3, 4, 5].filter((i) => !owned.has(i)), gun = un.length && Math.random() < 0.35, [x, z] = near(4);
    crowdThrow('gift', x, z, gun ? { gun: true, wi: un[Math.random() * un.length | 0] } : { type: player.hp < 60 ? 'health' : 'ammo' });
    if (gt - saidLove > 25) { saidLove = gt; sayOne('love'); } sfx.cheer();
  } else if (audience <= S.bottleAt) { // a volley of bottles: one at you, the rest around you
    for (let k = 0; k < S.bottles; k++) { const [x, z] = k === 0 ? [player.pos.x + player.vel.x * 0.5, player.pos.z + player.vel.z * 0.5] : near(3); crowdThrow('bottle', x, z); }
    if (gt - saidHate > 25) { saidHate = gt; sayOne('hate'); } sfx.boo();
  }
}
function updateThrown(dt) {
  for (let i = thrown.length - 1; i >= 0; i--) { const o = thrown[i]; o.t += dt; const k = Math.min(1, o.t / o.dur);
    o.m.position.set(o.ox + (o.tx - o.ox) * k, o.oy + (o.ty + 0.4 - o.oy) * k + Math.sin(k * Math.PI) * 4, o.oz + (o.tz - o.oz) * k); if (o.m.material) o.m.material.rotation = (o.m.material.rotation || 0) + dt * 9;
    o.ring.material.opacity = 0.4 + 0.5 * Math.abs(Math.sin(o.t * 12)); o.ring.scale.setScalar(1.3 - k * 0.4);
    if (k < 1) continue;
    scene.remove(o.m); scene.remove(o.ring); thrown.splice(i, 1);
    if (o.kind === 'bottle') { _v.set(o.tx, o.ty + 0.3, o.tz); sparks(_v, 14, 0xc0ffc0); sfx.glass(); splat(o.tx, 0, o.tz, 0, 0, 0.7, _c.setRGB(0.25, 0.2, 0.05), true);
      if (Math.hypot(player.pos.x - o.tx, player.pos.z - o.tz) < CFG.spectacle.bottleR && Math.abs(player.pos.y - o.ty) < 1.2) hurt(CFG.spectacle.bottleDmg, { x: o.ox, z: o.oz }); }
    else if (o.item.gun) dropGun(o.tx, o.tz, o.item.wi); else { dropPickup(o.tx, o.tz); const p = pickups[pickups.length - 1]; if (p && p.type !== 'gun') p.type = o.item.type; } // the gift the crowd chose
  }
}

// --- champions: on sets 3 and 6 the final wave brings a giant of the voted (or a random) enemy type ---
let champ = null;
function spawnChampion(r) {
  const S = CFG.spectacle, type = r.voteMix && r.voteMix !== 'crawler' ? r.voteMix : ['grunt', 'gunner', 'bloater', 'riot'][Math.random() * 4 | 0];
  const e = spawnEnemy(type, r.cx, r.cz); e.champ = true; e.scale *= S.champScale; e.root.scale.setScalar(e.scale); e.speed *= 0.85;
  e.def = Object.assign({}, e.def, { hp: e.def.hp * S.champHp, score: e.def.score * 8, melee: e.def.melee * 1.6 }); e.rise = 1.6; e.root.position.y = -5;
  champ = e; $('bossbar').hidden = false; $('bossbar').querySelector('span').textContent = 'CHAMPION ' + type.toUpperCase();
  announce('HERE COMES THE CHAMPION!'); say("Let's hear it for our champion!", true); sfx.roar(); sfx.door(); sfx.applause(); crowdHype(1); _v.set(r.cx, 0.3, r.cz); sparks(_v, 40, 0xffc000);
}
function updateChampion() {
  if (!champ) return; if (champ.dead) { // down: the crowd erupts and the network pays out
    const p = champ.root.position; announce('THE CHAMPION IS DOWN!'); sfx.roar2(); sfx.cheer(); crowdHype(1); audience = Math.min(100, audience + 15);
    if (STATS) dropPrize(); dropPickup(p.x, p.z); confettiBurst(); champ = null; if (!boss.e) $('bossbar').hidden = true; return; }
  $('bossfill').style.width = (bossHealth(champ) * 100).toFixed(1) + '%';
}

// --- mid-set twists: from set 3, some sets turn halfway through ---
let sudden = null, twistDarkT = 0;
function planTwist(r) { r.twist = clearedN >= 2 && clearedN < rooms.length - 1 && Math.random() < CFG.spectacle.twistChance ? (Math.random() < 0.5 ? 'sudden' : 'lights') : null; }
function startTwist(r) {
  const S = CFG.spectacle;
  if (r.twist === 'sudden') { sudden = { r, t: S.suddenT }; $('sudden').hidden = false; announce('SUDDEN DEATH!'); sayOne('sudden', true); sfx.roar2(); }
  if (r.twist === 'lights') { twistDarkT = S.lightsT; announce('LIGHTS OUT!'); say("We're going dark...", true); sfx.hzshock(1); }
  r.twist = null;
}
function updateSudden(dt) {
  if (!sudden) return; const s = sudden;
  if (s.r !== active) { if (s.r.cleared) { addScore(2000, 'BEAT THE CLOCK!'); sfx.cheer(); } sudden = null; $('sudden').hidden = true; return; }
  s.t -= dt; $('sudden').textContent = 'SUDDEN DEATH ' + Math.max(0, s.t).toFixed(1);
  if (s.t <= 0) { // too slow: the network throws everything in and the survivors go berserk
    announce('TIME\'S UP! THE NETWORK SENDS EVERYTHING!'); sfx.boo(); for (let k = 0; k < CFG.spectacle.suddenExtra; k++) s.r.q.push(pickEnemy());
    for (const e of enemies) if (!e.dead) e.speed *= 1.35; sudden = null; $('sudden').hidden = true; }
}
function spectacleKill() { if (sudden) sudden.t += CFG.spectacle.suddenKill; }

function updateSpectacle(dt) {
  updateThrown(dt); updateChampion(); updateSudden(dt);
  if (!active || bonus || player.dead) return;
  if ((throwT -= dt) <= 0) { throwT = CFG.spectacle.throwEvery * (0.7 + Math.random() * 0.6); if (enemies.some((e) => !e.dead)) crowdTurn(); }
}
