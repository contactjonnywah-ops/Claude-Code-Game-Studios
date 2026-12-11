/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- player, weapons ----------
const player = { pos: new T.Vector3(0, 0, 4), vel: new T.Vector3(), yaw: 0, pitch: 0, hp: CFG.player.hp, w: 1, ammo: CFG.weapons.map(w => w.ammo), cd: 0, dead: false };
const keys = {}, pad = { x: 0, y: 0, prev: [] }, tch = { x: 0, y: 0, fire: false }; let mouseFire = false, altHeld = false, firing = false, state = 'menu', shake = 0, score = 0, combo = 0, comboT = 0, clearedN = 0, active = null, bob = 0;
const gun = new T.Group(); camera.add(gun); gun.position.set(0.32, -0.3, -0.55);
// ---------- aggression loop (CFG.aggro) ----------
let slowEnd = 0, fovPunch = 0, frenzyOn = false;
const frenzy = () => combo >= CFG.aggro.frenzyAt && comboT > 0 && state === 'play';
function healP(n, label) { if (player.dead || n <= 0) return; const before = player.hp; player.hp = Math.min(CFG.player.hp, player.hp + n); const got = Math.round(player.hp - before); if (got > 0 && label) pop(label + ' +' + got + ' HP', '#40ff60'); }
function enemyHealth(e) { const t = e.parts.torso, h = e.parts.head, L = CFG.lethal; // 1 = untouched, 0 = dead (same rules as checkEnemy)
  if (e.champ) return Math.max(0, 1 - (e.dmg || 0) / e.def.hp);
  return Math.max(0, 1 - Math.max((e.dmg || 0) / e.def.hp, (1 - t.cols / t.colTotal) / L.torso, h.attached ? (1 - h.cols / h.colTotal) / L.head : 1)); }
function tryStagger(e) { // a badly hurt enemy freezes and flashes: walk up and finish it
  if (e.dead || e.staggered || e.type === 'boss' || e.champ || enemyHealth(e) > CFG.aggro.staggerAt) return;
  e.staggered = true; // one roll per enemy, and only one staggered at a time
  if (Math.random() > CFG.aggro.staggerChance || enemies.some((o) => o !== e && o.stagger > gt)) return; e.stagger = gt + CFG.aggro.staggerT; e.windT = 0; sfx.epain(); }
function tryGlory() { // melee finisher on the nearest staggered enemy in front of you
  if (state !== 'play' || player.dead) return false; const fx = -Math.sin(player.yaw), fz = -Math.cos(player.yaw); let best = null, bd = CFG.aggro.gloryRange;
  for (const e of enemies) { if (e.dead || !(e.stagger > gt)) continue; const dx = e.root.position.x - player.pos.x, dz = e.root.position.z - player.pos.z, d = Math.hypot(dx, dz);
    if (d < bd + 0.6 * e.scale && (dx * fx + dz * fz) / (d || 1) > 0.3) { best = e; bd = d; } }
  if (!best) return false;
  slowEnd = performance.now() + CFG.aggro.slowMs; fovPunch = 1; shake = Math.max(shake, 0.6); sfx.punch(); sfx.splat(); sfx.roar2(); crowdHype(1);
  const dir = new T.Vector3(best.root.position.x - player.pos.x, 0.3, best.root.position.z - player.pos.z).normalize(); player.pos.addScaledVector(_v.set(dir.x, 0, dir.z), Math.max(0, bd - 1.4)); // lunge in
  styleGlory = true; aberrate(0.7); killEnemy(best, dir, 12, 'boom'); addScore(300, 'GLORY KILL!'); audience = Math.min(100, audience + CFG.audience.glory); announce('GLORY KILL!'); healP(CFG.aggro.gloryHeal, 'GLORY');
  const w = CFG.weapons[player.w]; if (w.pickN && player.ammo[player.w] !== Infinity) player.ammo[player.w] += w.pickN * CFG.aggro.gloryAmmo;
  return true;
}
function updateAggro(dt) {
  if (state !== 'play') { if (frenzyOn) frenzyOn = false; $('glory').hidden = true; return; }
  const A = CFG.aggro;
  const f = frenzy(); if (f !== frenzyOn) { frenzyOn = f; if (f) { announce('FRENZY!'); sfx.roar2(); crowdHype(0.6); } }
  const fx = -Math.sin(player.yaw), fz = -Math.cos(player.yaw), can = enemies.some((e) => { if (e.dead || !(e.stagger > gt)) return false; const dx = e.root.position.x - player.pos.x, dz = e.root.position.z - player.pos.z, d = Math.hypot(dx, dz); return d < A.gloryRange + 0.6 * e.scale && (dx * fx + dz * fz) / (d || 1) > 0.3; });
  const ge = $('glory'); if (ge.hidden === can) { ge.hidden = !can; const tg = $('tGlory'); if (tg) tg.classList.toggle('ready', can); } // prompt when a finisher is in reach
  fovPunch = fovPunch > 0 ? Math.max(0, fovPunch - dt * 3) : Math.min(0, fovPunch + dt * 3); // >0 zooms in (punch), <0 widens (dash)
  const fov = OPT.fov - fovPunch * 9 + (f ? 4 : 0); if (Math.abs(camera.fov - fov) > 0.05) { camera.fov += (fov - camera.fov) * Math.min(1, dt * 10); camera.updateProjectionMatrix(); }
}
const flash = { visible: false, rotation: {} }; // muzzle state only; the flash is drawn into the weapon sprite
const flashLight = new T.PointLight(0xffaa44, 0, 12, 1); camera.add(flashLight);
const boomLight = new T.PointLight(0xff6020, 0, 18, 1); scene.add(boomLight);
// ---------- boss fight: spotlight entrance, health bar, three phases (volleys; + slams and backup; + rage and fireball rings)
const bossSpot = new T.SpotLight(0xfff0d0, 0, 60, 0.32, 0.5, 1); scene.add(bossSpot, bossSpot.target); // created up front: a constant light count avoids shader recompiles
const boss = { e: null, phase: 0, low: false };
function bossStart(e, r) {
  boss.e = e; boss.phase = 1; boss.low = false; e.slamCd = 3; e.sprayCd = 2; $('bossbar').hidden = false;
  bossSpot.position.set(r.cx, CFG.wallH - 0.2, r.cz); bossSpot.intensity = CFG.boss.spot;
  setTimeout(() => { say('Ladies and gentlemen... put your hands together for... the mascot!', true); sfx.applause(); sfx.roar2(); }, 600);
}
function bossEnd() { boss.e = null; $('bossbar').hidden = true; bossSpot.intensity = 0; }
function bossHealth(e) { const t = e.parts.torso, h = e.parts.head, L = CFG.lethal;
  if (e.champ) return Math.max(0, 1 - (e.dmg || 0) / e.def.hp);
  return Math.max(0, 1 - Math.max((e.dmg || 0) / e.def.hp, (1 - t.cols / t.colTotal) / L.torso, h.attached ? (1 - h.cols / h.colTotal) / L.head : 1)); }
// gunner rifle round: a thin glowing yellow tracer streak aimed along its flight, with a muzzle flash at the gun
const tracerGeo = new T.BoxGeometry(0.05, 0.05, 0.9), tracerMat = new T.MeshBasicMaterial({ color: 0xffe060, blending: T.AdditiveBlending, transparent: true, depthWrite: false });
const tracerGlow = new T.SpriteMaterial({ map: (() => { const c = document.createElement('canvas'); c.width = c.height = 32; const x = c.getContext('2d'), g = x.createRadialGradient(16, 16, 0, 16, 16, 16);
  g.addColorStop(0, 'rgba(255,250,200,1)'); g.addColorStop(0.35, 'rgba(255,200,60,0.7)'); g.addColorStop(1, 'rgba(255,140,0,0)'); x.fillStyle = g; x.fillRect(0, 0, 32, 32); return new T.CanvasTexture(c); })(),
  blending: T.AdditiveBlending, transparent: true, depthWrite: false }); // halo, so a round coming straight at you still reads
const foeFlash = new T.PointLight(0xffb040, 0, CFG.light.foeFlashR, 1.2), foeFlashS = new T.Sprite(tracerGlow); scene.add(foeFlash, foeFlashS); foeFlashS.visible = false; let foeFlashT = 0; // a gunner's muzzle flash: lights his surroundings for a blink
function updateFoeFlash(dt) { if (foeFlashT <= 0) return; foeFlashT -= dt; const k = Math.max(0, foeFlashT / CFG.light.foeFlashT); foeFlash.intensity = CFG.light.foeFlash * k; foeFlashS.material.opacity = k; if (k <= 0) foeFlashS.visible = false; }
function tracerShot(e, r, nx, nz, pp, def) {
  const m = new T.Mesh(tracerGeo, tracerMat), gl = new T.Sprite(tracerGlow); gl.scale.set(0.45, 0.45, 1); m.add(gl); m.position.set(r.position.x + nx * 0.5 * e.scale, r.position.y + 1.35 * e.scale, r.position.z + nz * 0.5 * e.scale); { const mz = gunMuzzle(e); if (mz) { m.position.copy(mz); e.gb.gun.kick = 1; } foeFlash.position.copy(m.position); foeFlashS.position.copy(m.position); foeFlashS.scale.setScalar(CFG.light.foeFlashS * (0.8 + Math.random() * 0.4)); foeFlashS.visible = true; foeFlashT = CFG.light.foeFlashT; } /* a modelled gun fires from its muzzle */ scene.add(m);
  _v.set(pp.x, pp.y + 1.2, pp.z).sub(m.position).normalize(); _v.x += (Math.random() - .5) * 2 * def.spread; _v.y += (Math.random() - .5) * def.spread; _v.z += (Math.random() - .5) * 2 * def.spread; _v.normalize();
  m.lookAt(_v2.copy(m.position).add(_v)); sparks(m.position, 5, 0xffd040);
  shots.push({ m, v: _v.clone().multiplyScalar(def.shotSpeed), dmg: def.shotDmg, life: 2, tracer: true });
}
function enemyShot(from, dir, speed, dmg) {
  const m = PROPT.prj.fireball ? propSprite(PROPT.prj.fireball, 0.7) : new T.Mesh(shotGeo, shotMat); m.position.copy(from); scene.add(m);
  shots.push({ m, v: dir.clone().normalize().multiplyScalar(speed), dmg, life: 4 });
}
function updateBoss(dt) {
  const e = boss.e; if (!e) return; if (e.dead) return bossEnd();
  const B = CFG.boss, hp = bossHealth(e), r = e.root.position; $('bossfill').style.width = (hp * 100).toFixed(1) + '%';
  bossSpot.target.position.set(r.x, 0, r.z); bossSpot.intensity = B.spot * (boss.phase === 3 ? 0.8 + Math.random() * 0.4 : 1);
  const ph = hp > 0.66 ? 1 : hp > 0.33 ? 2 : 3;
  if (ph > boss.phase) { boss.phase = ph; sfx.roar(); shake = Math.max(shake, 0.4);
    if (ph === 2) { say("He's bleeding, folks! Keep it coming!", true); if (active) active.q.unshift(...Array(B.backup).fill('grunt')); }
    if (ph === 3) { say('Uh oh. Now the mascot is mad!', true); e.speed *= B.rageSpeed; } }
  if (!boss.low && hp < 0.12) { boss.low = true; say('One more hit! Finish him!', true); }
  if (e.rise > 0 || player.dead) return;
  const d = Math.hypot(player.pos.x - r.x, player.pos.z - r.z);
  if (boss.phase >= 2) { e.slamCd -= dt; // ground slam: arms up, then a shockwave around him
    if (!e.slamT && e.slamCd <= 0 && d < B.slamRange) { e.slamT = gt + B.slamWindup; e.atkT = e.slamT + 0.2; }
    if (e.slamT && gt >= e.slamT) { e.slamT = 0; e.slamCd = B.slamEvery; sfx.hzcrush(1); shake = Math.max(shake, 0.6); shockRing(_v.set(r.x, 0, r.z), B.slamRadius, 0xff8040);
      for (let k = 0; k < 20; k++) emit(GIBS, r.x + (Math.random() - 0.5) * 3, 0.2, r.z + (Math.random() - 0.5) * 3, (Math.random() - 0.5) * 10, 4 + Math.random() * 6, (Math.random() - 0.5) * 10, 0.08, _c.setRGB(0.15, 0.12, 0.1), 0);
      if (d < B.slamRadius) hurt(B.slamDmg * (1 - d / B.slamRadius) + 6, r); } }
  if (boss.phase === 3) { e.sprayCd -= dt; // fireball ring
    if (e.sprayCd <= 0) { e.sprayCd = B.sprayEvery; e.atkT = gt + 0.4; sfx.eshot(1);
      for (let k = 0; k < B.sprayN; k++) { const a = k / B.sprayN * 6.283 + gt; enemyShot(_v.set(r.x, 1.6 * e.scale * 0.5 + 1, r.z), _v2.set(Math.sin(a), 0, Math.cos(a)), e.def.shotSpeed * 0.6, e.def.shotDmg * 0.7); } } }
}
// combo meter under the crosshair: multiplier and the time left to keep it
let comboBump = 0;
function updateHitDir(dt) { updateAggro(dt); for (const k in hitDir) { hitDir[k] = Math.max(0, hitDir[k] - dt * 1.4); const el = $('hit' + k); if (el) el.style.opacity = hitDir[k].toFixed(2); } }
function updateCombo() { const el = $('combo'), on = combo > 1 && comboT > 0 && state === 'play'; el.style.opacity = on ? 1 : 0;
  if (on) { if (el.dataset.c != combo) { el.dataset.c = combo; el.innerHTML = 'x' + combo + '<small>COMBO</small><i><u style="display:block;height:100%;background:#ffb000"></u></i>'; } el.querySelector('u').style.width = (comboT / CFG.comboWindow * 100).toFixed(0) + '%'; el.style.transform = `translateX(-50%) scale(${1 + comboBump * 0.35})`; el.style.color = combo >= 6 ? '#ff4030' : combo >= 4 ? '#ffd040' : '#ffb000'; }
  comboBump = Math.max(0, comboBump - 0.08);
  const kc = $('kc'), show = state === 'play' && !!STATS; kc.hidden = !show; if (show) { const t = `KILLS <b>${RUNSTAT.kills}</b> · SPREE <b>${spree}</b>`; if (kc.innerHTML !== t) kc.innerHTML = t; } }
// fixed pool of rocket lights: a constant light count keeps three.js from recompiling every material mid-fight
const rocketLights = [0, 1].map(() => { const l = new T.PointLight(0xff8a30, 0, 9, 1.4); scene.add(l); return l; });
// explosion and smoke sprites: fireball art (assets/props.js) grown and faded, additive for fire, normal for smoke
const fx = [];
function fxSprite(p, size, grow, life, additive, color, vy = 0) {
  const tex = PROPT.prj.fireball; if (!tex) return;
  const s = new T.Sprite(new T.SpriteMaterial({ map: tex, color, transparent: true, depthWrite: false, blending: additive ? T.AdditiveBlending : T.NormalBlending, opacity: additive ? 1 : 0.55 }));
  s.position.copy(p); s.scale.set(size, size, 1); s.material.rotation = Math.random() * 6; scene.add(s); fx.push({ s, size, grow, life, t: life, vy, op: s.material.opacity, spin: (Math.random() - 0.5) * 2 });
}
function updateFx(dt) {
  updateFuel(dt);
  for (let i = fx.length - 1; i >= 0; i--) { const f = fx[i]; f.t -= dt; if (f.t <= 0) { scene.remove(f.s); f.s.material.dispose(); fx.splice(i, 1); continue; }
    const k = 1 - f.t / f.life, sz = f.size + f.grow * Math.sqrt(k); f.s.scale.set(sz, sz, 1); f.s.position.y += f.vy * dt; f.s.material.rotation += f.spin * dt; f.s.material.opacity = f.op * (1 - k * k); }
  if (shock) { shock.t -= dt; const k = 1 - shock.t / 0.35; shock.m.scale.setScalar(0.5 + k * shock.r); shock.m.material.opacity = 0.8 * (1 - k); if (shock.t <= 0) { scene.remove(shock.m); shock = null; } }
  // rocket lights follow the two newest rockets and flicker
  rocketLights.forEach((l, i) => { const r = rockets[rockets.length - 1 - i]; if (r) { l.position.copy(r.m.position); l.intensity = 2.2 + Math.random() * 0.8; } else l.intensity = 0; });
  boomLight.color.setHSL(0.03 + Math.min(0.08, boomLight.intensity * 0.012), 1, 0.55); // fades from yellow-white to deep red
}
let shock = null;
function shockRing(p, r, color) { if (shock) scene.remove(shock.m); const sm = new T.Mesh(new T.RingGeometry(0.85, 1, 32), new T.MeshBasicMaterial({ color, transparent: true, depthWrite: false, blending: T.AdditiveBlending }));
  sm.rotation.x = -Math.PI / 2; sm.position.set(p.x, 0.05, p.z); scene.add(sm); shock = { m: sm, t: 0.35, r }; }
function setWeapon(i) { if (PU.rampage > 0 && i !== 0) return; if (WHEEL.pistol && CFG.weapons[i].name !== 'PISTOL') return; if (i === player.w && gun.userData.set) return; gun.userData.set = true; player.w = i; gun.position.y = -0.6; updateHud(); sfx.swap(); }
const ray = new T.Raycaster();
function targets() {
  const t = []; for (const e of enemies) for (const p of e.list) t.push(p.im);
  for (const c of chunks) t.push(c.part.im);
  for (const e of enemies) if (e.shield) t.push(e.shield.mesh); for (const m of PROP_HITS) if (m.visible) t.push(m); // lamps and rig chains
  for (const r of rooms) for (const d of r.doors) if (!d.open) t.push(d.mesh);
  chopperTargets(t); return t.concat(wallMeshes);
}
const _v3 = new T.Vector3(), _v4 = new T.Vector3();
function castFirst(origin, dir, far, tg) {
  ray.set(origin, dir); ray.far = far;
  for (const h of ray.intersectObjects(tg, false)) { const part = h.object.userData.part; if (part && !part.alive[h.instanceId]) continue; return h; }
  return null;
}
const SHOT = { pre: false }; // this shot's force: the weapon's, falling off with range
const shotForce = (w, d) => (w.force || 0) * (w.fall ? Math.max(CFG.force.farK, 1 - Math.max(0, d - w.fall[0]) / Math.max(0.1, w.fall[1] - w.fall[0]) * (1 - CFG.force.farK)) : 1);
function hitscan(origin, dir, w, tg) {
  const h = castFirst(origin, dir, w.range || 90, tg);
  if (!w.melee) tracer(vmMuzzle(camera.localToWorld(_v3.set(0.08, -0.22, -0.7))), h ? h.point : _v4.copy(origin).addScaledVector(dir, w.range || 90), w.color);
  if (!h) return;
  const sh = h.object.userData.shieldOf; if (sh) { if (sh.shield) hitShield(sh, h.point); return false; }
  if (h.object.userData.chopper) { chopperHit((w.dmg || CFG.chopper.hitDmg) * ((PU.double > 0 || PU.rampage > 0) ? 1.5 : 1), h.point); return true; } // Big Chopper
  const part = h.object.userData.part, FC = CFG.force, Fw = shotForce(w, h.distance);
  if (part) { const b = part.body; if (b.shotT !== gt) { b.shotT = gt; b.shotF = 0; } if (!SHOT.pre) b.shotF += Fw; b.hitF = b.shotF; } // pellets landing together add up
  // melee sprays back at the player instead of through the target
  if (part) { part.body.painT = gt + 0.22; if (part.body.gb) foeWound(part.body, origin, dir); }
  if (part && tick(part.body, 'pain', 0.35)) sfx.epain();
  if (part && !w.melee && part.body.shotF >= FC.gib) part.body.gibT = gt; // enough force at once (a point-blank boomstick): this kill gibs
  const boost = ((PU.double > 0 || PU.rampage > 0) ? 1.5 : 1) * (frenzy() ? CFG.aggro.frenzyDmg : 1), small = w.dmg && !part?.body.c && part && part.body.shotF < FC.carve; // too little force to tear: a wound, never a lost limb
  if (part && small) shotWound(part, h.point, dir, w.dmg * boost, Fw);
  else if (part) damageBody(part.body, h.point, w.radius * (part.body.scale > 1 ? 1.6 : 1) * boost, w.melee ? dir.clone().negate() : dir, w.melee ? w.force : Math.max(Fw, part.body.shotF * 0.5), false);
  else if (h.object.userData.prop) propHit(h.object.userData.prop, Math.max(1, shotForce(w, h.distance)), h.point.clone(), dir); // a set piece takes the hit
  else { _v.copy(h.point).addScaledVector(dir, -0.05); sparks(_v, 3, 0xffcc66); if (!w.melee) bulletHole(h); }
  return !!part;
}
function fire(wo) { // wo: an alt-fire variant of the current weapon
  const w = wo || CFG.weapons[player.w];
  if (player.ammo[player.w] <= 0 && !OPT.infAmmo) { sfx.empty(); const nxt = player.ammo.findIndex((a, i) => a > 0 && i !== player.w); setWeapon(nxt < 0 ? 0 : nxt); return; }
  player.cd = w.rate * (PU.rapid > 0 ? 0.45 : 1); if (!OPT.infAmmo) player.ammo[player.w]--; shake = Math.max(shake, w.shake); gun.position.z = -0.55 + w.kick;
  camera.getWorldPosition(_s); camera.getWorldDirection(_v2); sfx[w.sfx](); if (w.sfx === 'shotgun') setTimeout(sfx.sgreload, 260); if (w.rocket) setTimeout(sfx.rlreload, 320);
  if (w.altKind) return altEffect(w);
  if (w.voodoo) return voodooStab(w);
  if (w.throw) { VM.t0 = performance.now() / 1000; VM.cThrow = w.power === 'chick'; return w.power === 'chick' ? throwChicken(w) : throwMolotov(w); }
  if (!w.melee) { flash.visible = true; flashLight.color.setHex(w.color || 0xffaa44); flashLight.intensity = CFG.light.muzzle * (w.pellets > 1 || w.rocket || w.nails > 1 ? 1.6 : 1); flashT = CFG.light.muzzleT * (w.pellets > 1 || w.rocket || w.nails > 1 ? 1.6 : 1); } // muzzle flash lights the room; heavier guns flash harder
  if (!w.melee) vmFired(w);
  if (w.beam) { fireBeam(w); return; }
  if (w.nail) { for (let n = 0; n < (w.nails || 1); n++) fireNail(w); if (STATS) STATS.shots++; pitchKick += w.kick * 0.12; return; }
  if (w.rocket) { const m = rocketMesh(); m.position.copy(_s).addScaledVector(_v2, 0.6); m.position.y -= 0.15; scene.add(m); rockets.push({ m, v: _v2.clone().multiplyScalar(w.speed), life: 3, split: w.cluster ? w.alt : null }); return; }
  const tg = targets(), origin = _s.clone(), d = new T.Vector3(); let hit = false;
  const dirs = []; for (let k = 0; k < w.pellets; k++) { d.copy(_v2); d.x += (Math.random() - .5) * 2 * w.spread; d.y += (Math.random() - .5) * 2 * w.spread; d.z += (Math.random() - .5) * 2 * w.spread; dirs.push(d.clone().normalize()); }
  if (w.pellets > 1) { for (const dd of dirs) { const h = castFirst(origin, dd, w.range || 90, tg), part = h && h.object.userData.part; if (!part) continue; const b = part.body; if (b.shotT !== gt) { b.shotT = gt; b.shotF = 0; } b.shotF += shotForce(w, h.distance); } SHOT.pre = true; } // a spread: its whole force is weighed before any pellet lands
  for (const dd of dirs) hit = hitscan(origin, dd, w, tg) || hit; SHOT.pre = false;
  if (!w.melee && STATS) { STATS.shots++; if (hit) STATS.hits++; }
  if (w.melee) { if (hit) audHit(); } else audShot(hit); // the audience watches your aim
  pitchKick += w.kick * 0.12;
}
const rocketMesh = (s = 0.55) => PROPT.prj.rocket ? propSprite(PROPT.prj.rocket, s) : new T.Mesh(rocketGeo, rocketMat);
// ---------- alt fire (right click / left trigger): each weapon's second mode, set by its .alt in CFG.weapons ----------
function fireAlt() {
  const i = player.w, w = CFG.weapons[i], A = w.alt; if (!A || player.cd > 0 || player.dead || state !== 'play') return; if (w.voodoo && !voodooPay(A.hpCost)) return;
  if (player.ammo[i] < A.cost && !OPT.infAmmo) { sfx.empty(); return; }
  if (!OPT.infAmmo) player.ammo[i] -= A.cost - 1; // fire() takes the last one
  player.altT = gt; player.altCd = A.cd + A.n * A.gap;
  if (A.kind === 'burst') { for (let n = 0; n < A.n; n++) setTimeout(() => { if (state === 'play' && player.w === i && !player.dead) { fire(); player.cd = A.cd; } }, n * A.gap * 1000); return; }
  const v = Object.assign({}, w, { double: { pellets: w.pellets * 2, spread: w.spread * 1.5, kick: w.kick * 2, shake: w.shake * 2 }, scatter: { nails: A.n, spread: A.spread, tear: true, shake: 0.32, kick: 0.22, sfx: 'shotgun' }, buck: { pellets: A.pellets, spread: A.spread, dmg: A.dmg, shake: 0.14, kick: 0.1, sfx: 'shotgun' }, cluster: { cluster: true } }[A.kind] || { altKind: A.kind });
  fire(v); player.cd = A.cd; player.altT = gt; player.altCd = A.cd;
  if (A.kind === 'scatter') { sfx.nail(); sfx.punch(); aberrate(0.25); pitchKick += 0.06; sparks(vmMuzzle(camera.localToWorld(new T.Vector3(0.08, -0.22, -0.7))), 24, 0xffd080); } // a slam, a spray of sparks at the barrel
}
// ---------- Dr Shakala's voodoo doll: paid for in your own blood ----------
const VOO = { stabT: -9, waveT: -9 };
function voodooPay(c) { if (player.hp <= c + 1) { sfx.empty(); pop('TOO WEAK FOR VOODOO', '#b080ff'); return false; } player.hp -= c; dmgEl.style.opacity = 0.35; return true; } // never kills you
function voodooStab(w) { if (!voodooPay(w.hpCost)) { player.cd = 0.3; return; } VOO.stabT = performance.now() / 1000; flashT = 0.14; sfx.punch(); sfx.splat();
  camera.getWorldPosition(_s); camera.getWorldDirection(_v2); let best = null, ba = w.aim; // the enemy nearest your aim, walls or not: it is the doll that is hurt
  for (const e of alive()) { const c = chest(e); _v.copy(c).sub(_s); const d = _v.length(); if (d > w.range) continue; const a = _v.angleTo(_v2); if (a < ba) { ba = a; best = e; } }
  if (STATS) STATS.shots++; if (!best) { audShot(false); return; } const c = chest(best).clone(), dir = c.clone().sub(_s).setY(0).normalize(); if (STATS) STATS.hits++; audShot(true);
  best.painT = gt + 0.3; if (best.gb) foeHit(best, Math.random() < 0.5 ? 'chest' : 'spine', dir, null, 1.4); blood(c, dir.clone().negate().setY(0.3), 14, 5); sparks(c, 6, 0xb080ff); fxSprite(c, 0.25, 1.4, 0.35, true, 0x9060ff, 1);
  best.dmg = (best.dmg || 0) + w.dmg * (PU.double > 0 ? 2 : 1) * (WHEEL.dmg || 1); if (best.dmg >= best.def.hp) killEnemy(best, dir, 3, 'shot'); else audHit(); }
function voodooHex(w) { const A = w.alt; VOO.waveT = performance.now() / 1000; sfx.whoosh(); sfx.hzshock && sfx.hzshock(0.6); aberrate(0.4); shake = Math.max(shake, 0.3); shockRing(player.pos.clone().setY(0.2), A.r, 0x9060ff); // a hand passed over the doll: everything near you writhes
  for (const e of alive()) { _v.copy(e.root.position).sub(player.pos).setY(0); const d = _v.length(); if (d > A.r) continue; const dir = _v.normalize().clone(), c = chest(e);
    fxSprite(c, 0.3, 1.2, 0.5, true, 0x8040ff, 1); e.kb.addScaledVector(dir, A.push * (1 - d / A.r * 0.5)); e.painT = gt + 0.4; if (!e.champ) e.stunT = gt + A.stun; if (e.gb) foeHit(e, 'chest', dir, null, 1.6);
    e.dmg = (e.dmg || 0) + (e.def.baseHp || e.def.hp) * A.dmg; if (e.dmg >= e.def.hp) killEnemy(e, dir, 5, 'shot'); else audHit(); } }
function altEffect(w) { // the alt modes that are not a variant of the primary shot
  const A = w.alt, i = player.w; VM.t0 = performance.now() / 1000; if (A.kind === 'hex') return voodooHex(w);
  if (A.kind === 'flock') { VM.cThrow = true; for (let n = 0; n < A.n; n++) setTimeout(() => throwChicken(w, (Math.random() - 0.5) * 2 * A.spreadYaw, Math.random() * A.up, 0.5 + Math.random() * 0.7), n * 70); return; }
  flash.visible = true; flashLight.color.setHex(w.color || 0xffaa44); flashLight.intensity = CFG.light.muzzle * 2; flashT = CFG.light.muzzleT * 2; vmFired(w); shake = Math.max(shake, 0.3);
  const muzzle = vmMuzzle(camera.localToWorld(new T.Vector3(0.08, -0.22, -0.7)));
  if (A.kind === 'napalm') { sfx.hzflame(0.9); sfx.whoosh(); // one big burning glob that floods its landing spot with fire
    const d = camera.getWorldDirection(new T.Vector3()), m = new T.Mesh(shotGeo, shotMat); m.scale.setScalar(A.size); m.position.copy(muzzle); scene.add(m);
    molos.push({ m, v: d.multiplyScalar(A.speed).add(_v.set(0, 3, 0)), w: { fireR: A.fireR, fireT: A.fireT }, napalm: A.size }); }
  else if (A.kind === 'surge') { sfx.hzshock(1); aberrate(0.5); shockRing(player.pos.clone().setY(0.2), A.r, 0x60d0ff); // every enemy around you takes a bolt and, unless it is a champion, locks up
    for (const e of alive()) { if (_v.copy(e.root.position).sub(player.pos).setY(0).length() > A.r) continue; const c = chest(e).clone(); arc(muzzle, c); sparks(c, 8, 0x9fe6ff);
      e.painT = gt + 0.3; e.zapT = gt; if (!e.champ) e.stunT = gt + A.stun; e.dmg = (e.dmg || 0) + (e.def.baseHp || e.def.hp) * A.dmg; if (e.dmg >= e.def.hp) killEnemy(e, c.sub(player.pos).normalize(), 3, 'zap'); else audHit(); } }
  else if (A.kind === 'selfdestruct') { announce('MICROWAVE OVERLOAD!'); sfx.micro(); player.ammo[i] = 0; // the gun is spent: it beeps down, cooks everything around you, then it is gone
    A.beeps.forEach((t, k) => setTimeout(() => { if (state !== 'play') return; sfx.beep(); if (k < 3) announce(String(3 - k)); }, t * 1000));
    setTimeout(() => { if (state !== 'play') return; const p = player.pos.clone().setY(1); sfx.hzflame(); sfx.boom(); aberrate(1); shake = Math.max(shake, 0.8); shockRing(p.clone().setY(0.2), A.r, 0xb0ff40); fxSprite(p, 0.5, A.r, 0.4, true, 0xd0ff80);
      for (const e of alive()) { if (_v.copy(e.root.position).sub(p).setY(0).length() > A.r) continue; const dir = _v2.copy(e.root.position).sub(p).setY(0).normalize().clone();
        if (e.champ || e.type === 'boss') { e.dmg = (e.dmg || 0) + (e.def.baseHp || e.def.hp) * A.dmg; e.painT = gt + 0.3; if (e.dmg >= e.def.hp) killEnemy(e, dir, 4, 'ash'); } else killEnemy(e, dir, 4, 'ash'); }
      if (player.w === i) { const nxt = player.ammo.findIndex((a, k) => a > 0 && k !== i); setWeapon(nxt < 0 ? 0 : nxt); } }, A.delay * 1000); }
}
let flashT = 0, pitchKick = 0, tvT = 0, lastDt = 0.016;
const rocketGeo = new T.BoxGeometry(0.12, 0.12, 0.12), rocketMat = new T.MeshBasicMaterial({ color: 0xffe080 });
const shotGeo = new T.IcosahedronGeometry(0.22, 0), shotMat = new T.MeshBasicMaterial({ color: 0xff7a10 });
// Nails: thin steel spikes that fly fast, hurt what they hit and stay stuck in walls and bodies (riding along when a limb comes off)
const nailGeo = new T.BoxGeometry(0.03, 0.03, 0.32), nailMat = new T.MeshLambertMaterial({ color: 0xa8aeb8, emissive: 0x2a2a2a });
const nails = [], stuckNails = [];
function fireNail(w) {
  const d = _v2.clone(); d.x += (Math.random() - 0.5) * 2 * w.spread; d.y += (Math.random() - 0.5) * 2 * w.spread; d.z += (Math.random() - 0.5) * 2 * w.spread; d.normalize();
  const m = new T.Mesh(nailGeo, nailMat); m.position.copy(_s).addScaledVector(d, 0.5); m.position.y -= 0.1; m.lookAt(_v.copy(m.position).add(d)); scene.add(m);
  nails.push({ m, d, life: 1.5, w });
}
// Pinning: a nail that hits a loose body part drives it to the nearest wall or platform behind it, where it stays nailed up and bleeding
const _pinRay = new T.Raycaster();
function pinChunk(c, d) {
  if (!c || c.pin || c.pinned) return; const pv = c.part.pivot;
  _pinRay.set(pv.position, d); _pinRay.far = CFG.nails.pinRange; const h = _pinRay.intersectObjects(wallMeshes, false)[0];
  if (!h) { c.vel.addScaledVector(d, 10); c.rest = false; return; } // nothing behind it: just a hard shove
  const nrm = h.face ? h.face.normal.clone().transformDirection(h.object.matrixWorld) : d.clone().negate();
  c.pin = { to: h.point.clone().addScaledVector(nrm, c.part.minHalf * c.body.scale * 0.6 + 0.05), nrm }; c.rest = false; c.bleed = Math.max(c.bleed, 3);
}
function stickNail(m, obj, p, d) {
  m.position.copy(p).addScaledVector(d, -0.08); m.lookAt(_v.copy(m.position).add(d)); if (obj) obj.attach(m);
  stuckNails.push(m); if (stuckNails.length > CFG.nails.maxStuck) { const o = stuckNails.shift(); o.parent && o.parent.remove(o); }
}
function updateNails(dt) {
  if (!nails.length) return; const tg = targets();
  for (let i = nails.length - 1; i >= 0; i--) { const n = nails[i], w = n.w, step = w.speed * dt; n.life -= dt;
    const h = castFirst(n.m.position, n.d, step + 0.05, tg);
    if (!h) { n.m.position.addScaledVector(n.d, step); if (n.life <= 0) { scene.remove(n.m); nails.splice(i, 1); } continue; }
    nails.splice(i, 1); const sh = h.object.userData.shieldOf, part = h.object.userData.part;
    if (sh) { if (sh.shield) hitShield(sh, h.point); stickNail(n.m, h.object, h.point, n.d); sfx.nailhit(near(h.point.x, h.point.z)); continue; }
    if (h.object.userData.chopper) { chopperHit(w.dmg || CFG.chopper.hitDmg, h.point); scene.remove(n.m); continue; } // Big Chopper
    if (part) { part.body.painT = gt + 0.22; if (part.body.gb) foeWound(part.body, h.point.clone().addScaledVector(n.d, -1), n.d); if (tick(part.body, 'pain', 0.35)) sfx.epain(); { audHit(); if (STATS) STATS.hits++; };
      const boost = ((PU.double > 0 || PU.rampage > 0) ? 1.5 : 1) * (frenzy() ? CFG.aggro.frenzyDmg : 1);
      if (!part.body.c && !w.tear) shotWound(part, h.point, n.d, w.dmg * boost); else damageBody(part.body, h.point, w.radius * boost, n.d, w.force, false); // a nail wounds; it only tears severed chunks
      if (!part.body.dead && part.alive) stickNail(n.m, part.im || h.object, h.point, n.d); else scene.remove(n.m);
      if (part.body.chunk) pinChunk(part.body.c, n.d); // a severed limb (or one the nail just took off) is carried to the wall behind it
      continue; }
    stickNail(n.m, null, h.point, n.d); sparks(_v.copy(h.point).addScaledVector(n.d, -0.05), 2, 0xffcc66); sfx.nailhit(near(h.point.x, h.point.z) * 0.7);
  }
}
// ---------- power guns: tesla arcs, flamethrower stream, microwave cone ----------
const arcs = [], arcGlow = new T.MeshBasicMaterial({ color: 0x5ab8ff, transparent: true, opacity: 0.45, blending: T.AdditiveBlending, depthWrite: false, fog: false, toneMapped: false }),
  arcMid = new T.MeshBasicMaterial({ color: 0xa8e8ff, transparent: true, opacity: 0.8, blending: T.AdditiveBlending, depthWrite: false, fog: false, toneMapped: false }),
  arcCore = new T.MeshBasicMaterial({ color: 0xffffff, transparent: true, blending: T.AdditiveBlending, depthWrite: false, fog: false, toneMapped: false });
function bolt(a, b, rough, layers) { // one jagged tube path from a to b, drawn as nested glow / mid / white-core tubes
  const L = a.distanceTo(b), n = Math.max(6, Math.round(L * 3)), side = new T.Vector3().subVectors(b, a).cross(_v.set(0, 1, 0)).normalize(), pts = [];
  for (let i = 0; i <= n; i++) { const t = i / n, j = i === 0 || i === n ? 0 : (Math.random() - 0.5) * rough * Math.min(1, L / 3);
    pts.push(new T.Vector3().lerpVectors(a, b, t).addScaledVector(side, j).add(_v2.set(0, (Math.random() - 0.5) * rough * Math.min(1, L / 3), 0))); }
  const path = new T.CatmullRomCurve3(pts, false, 'catmullrom', 0.1);
  for (const [mat, r] of layers) { const m = new T.Mesh(new T.TubeGeometry(path, n * 3, r, 5, false), mat.clone()); scene.add(m); arcs.push({ l: m, t: 0.1, op: mat.opacity }); }
  return pts;
}
function arc(a, b) { // fat crackling bolt from a to b, with a couple of short forks
  const W = CFG.fx.arcW, pts = bolt(a, b, 0.9, [[arcGlow, W * 3], [arcMid, W * 1.3], [arcCore, W * 0.45]]);
  for (let f = 0; f < 2; f++) { const p = pts[1 + Math.floor(Math.random() * (pts.length - 2))];
    bolt(p, p.clone().add(_v.set((Math.random() - 0.5) * 1.6, (Math.random() - 0.3) * 1.2, (Math.random() - 0.5) * 1.6)), 0.5, [[arcMid, W * 0.7], [arcCore, W * 0.25]]); }
}
// the microwave's ray: a cone from the microwave's door out to its range, narrow end at the gun, with waves rolling outward
const microTex = (() => { const c = document.createElement('canvas'); c.width = 4; c.height = 64; const g = c.getContext('2d');
  for (let y = 0; y < 64; y++) { const a = (0.35 + 0.65 * Math.pow(Math.sin(y / 64 * Math.PI * 4), 2)) * (1 - y / 64 * 0.6); g.fillStyle = `rgba(255,255,255,${a.toFixed(3)})`; g.fillRect(0, y, 4, 1); }
  const t = new T.CanvasTexture(c); t.wrapT = T.RepeatWrapping; return t; })();
const microCone = new T.Group(); microCone.visible = false; camera.add(microCone);
for (const [r, op] of [[1, 0.22], [0.5, 0.32], [0.2, 0.45]]) { const m = new T.Mesh(new T.ConeGeometry(r, 1, 28, 1, true), new T.MeshBasicMaterial({ color: 0x70ff10, map: microTex, transparent: true, opacity: op, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, fog: false, toneMapped: false })); m.rotation.x = Math.PI / 2; microCone.add(m); } // apex toward the camera
let microT = 0;
const chest = (e) => _s2.copy(e.root.position).setY(e.root.position.y + 1.15 * e.scale);
const _s2 = new T.Vector3();
const _tRay = new T.Raycaster();
function inCone(e, w, minDot) { const c = chest(e), d = c.distanceTo(_s); if (d > w.range) return 0; const dot = _v.copy(c).sub(_s).normalize().dot(_v2); return dot > minDot ? d : 0; }
// flamethrower stream: burning fuel blobs leave the drawn nozzle, arc down under gravity, swell and cool from white-hot to red,
// and splash into floor fires where they land
const FUEL = makePool(700, new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map: flameTex, transparent: true, depthWrite: false, toneMapped: false }), 0); // normal blending: puffs stack as orange fire, not a white-out
const fuelT = new Float32Array(FUEL.n), _fq = new T.Quaternion(), _fp = new T.Vector3(), _fs = new T.Vector3();
function sprayFuel(from, dir, rate) {
  const F = CFG.fuel;
  for (let k = 0; k < F.n; k++) { const j = () => (Math.random() - 0.5) * F.spread * 2, age = (k / F.n) * rate; // staggered back in time, so the stream is continuous, not puffs
    const vx = (dir.x + j()) * F.speed, vy = (dir.y + j()) * F.speed + F.lift, vz = (dir.z + j()) * F.speed;
    const i = emit(FUEL, from.x + vx * age, from.y + vy * age, from.z + vz * age, vx, vy, vz, F.s0, _c.setRGB(1, 0.95, 0.7), F.life); fuelT[i] = age; }
}
function updateFuel(dt) {
  const P = FUEL, F = CFG.fuel, wl = colliders(); let any = false; _fq.copy(camera.quaternion);
  for (let i = 0; i < P.n; i++) { if (!P.live[i]) continue; any = true;
    const t = (fuelT[i] += dt), k = t / F.life, o = i * 3, dr = Math.exp(-F.drag * dt);
    if (k >= 1) { P.live[i] = 0; P.im.setMatrixAt(i, ZERO); continue; }
    P.v[o + 1] -= F.grav * dt; P.v[o] *= dr; P.v[o + 1] *= dr; P.v[o + 2] *= dr;
    const x = (P.p[o] += P.v[o] * dt), y = (P.p[o + 1] += P.v[o + 1] * dt), z = (P.p[o + 2] += P.v[o + 2] * dt);
    if (y < floorAt(x, z) + 0.05 || wl.some((b) => x > b.x0 && x < b.x1 && z > b.z0 && z < b.z1)) { // landed: a burst of floor fire where it hit
      for (let s = 0; s < F.splash; s++) flame(x + (Math.random() - 0.5) * 0.5, Math.max(floorAt(x, z), y) + 0.05, z + (Math.random() - 0.5) * 0.5, 0.7);
      P.live[i] = 0; P.im.setMatrixAt(i, ZERO); continue; }
    const sz = F.s0 + (F.s1 - F.s0) * k, h = F.glow * (1 - 0.6 * k); // small at the nozzle; yellow -> orange -> dull red as it cools
    P.im.setColorAt(i, _c.setRGB(h * 1.6, h * Math.max(0.25, 1.25 - k * 1.4), h * Math.max(0.05, 0.5 - k * 1.2)));
    P.im.setMatrixAt(i, _m.compose(_fp.set(x, y, z), _fq, _fs.set(sz, sz, 1))); }
  if (any) P.im.instanceMatrix.needsUpdate = P.im.instanceColor.needsUpdate = true;
}
function fireBeam(w) {
  if (STATS) STATS.shots++; const muzzle = vmMuzzle(camera.localToWorld(new T.Vector3(0.08, -0.22, -0.7))), tgs = targets();
  if (w.power === 'tesla') {
    // the first arc goes to the nearest enemy in front of you; each further arc jumps from the last one hit to the nearest
    // enemy within chain range. Every zap does steady damage (not a voxel carve, which would leave a hole the next arc misses) and stuns.
    const seen = (a, b) => { _v.copy(b).sub(a); const L = _v.length(); _tRay.set(a, _v.divideScalar(L)); _tRay.far = L; return !_tRay.intersectObjects(wallMeshes, false).length; };
    const first = alive().map((e) => [e, inCone(e, w, 0.55)]).filter(([e, d]) => d && seen(_s, chest(e))).sort((a, b) => a[1] - b[1])[0];
    const chain = []; if (first) { chain.push(first[0]); while (chain.length < w.targets) { const last = chest(chain[chain.length - 1]).clone();
      const nx = alive().filter((e) => !chain.includes(e)).map((e) => [e, chest(e).distanceTo(last)]).filter(([e, d]) => d < w.chain && seen(last, chest(e))).sort((a, b) => a[1] - b[1])[0];
      if (!nx) break; chain.push(nx[0]); } }
    let from = muzzle, hits = 0;
    for (const e of chain) { const c = chest(e).clone().add(_v.set((Math.random() - 0.5) * 0.4 * e.scale, (Math.random() - 0.3) * 0.6 * e.scale, 0)); arc(from, c); from = c; hits++;
      e.painT = gt + 0.15; e.zapT = gt; if (!e.champ) e.stunT = gt + w.stun; e.dmg = (e.dmg || 0) + (e.def.baseHp || e.def.hp) * w.dps * w.rate * WHEEL.dmg; // beam damage is a share of the normal health; a champion's extra health and stun immunity stand
      if (Math.random() < 0.25) char(e, 1); if (Math.random() < 0.5) sparks(c, 4, 0x9fe6ff); if (tick(e, 'zapP', 0.4)) sfx.epain();
      if (e.dmg >= e.def.hp) killEnemy(e, c.clone().sub(_s).normalize(), 2, 'zap'); }
    if (!hits) arc(muzzle, muzzle.clone().addScaledVector(_v2, 3 + Math.random() * 2).add(_v.set((Math.random() - 0.5), (Math.random() - 0.5), (Math.random() - 0.5)))); // fizzles in the air
    else { audHit(); if (STATS) STATS.hits++; };
  } else if (w.power === 'flame') {
    sprayFuel(muzzle, _v2, w.rate);
    for (const e of alive()) if (inCone(e, w, 0.8)) { e.onFire = CFG.fire.afterburn; e.painT = gt + 0.1; if (tick(e, 'flm', 0.3)) { damageBody(e, chest(e).clone(), 0.1, _v2, 1, false); { audHit(); if (STATS) STATS.hits++; }; } }
    if (Math.random() < 0.15) { const d = 3 + Math.random() * (w.range - 3), x = _s.x + _v2.x * d, z = _s.z + _v2.z * d; splat(x, 0, z, 0, 0, 0.8, _c.setRGB(0.05, 0.04, 0.03), true); } // scorched floor
  } else if (w.power === 'micro') {
    microT = 0.12; const P = CFG.power;
    for (const e of alive()) { if (!inCone(e, w, w.cone)) continue; // cooked from the inside while the beam stays on them: steady damage, no flames yet
      const hp = e.def.hp, d = (e.def.baseHp || hp) * w.dps * w.rate * WHEEL.dmg; e.dmg = (e.dmg || 0) + d; e.micro = (e.micro || 0) + d; // a champion cooks at a normal enemy's rate e.painT = gt + 0.12; audHit(); if (tick(e, 'mcP', 0.45)) sfx.epain();
      if (Math.random() < 0.08) char(e, 1); // the skin starts to blister
      if (Math.random() < 0.45) { const c = chest(e).clone().add(_v.set((Math.random() - 0.5) * 0.5 * e.scale, (Math.random() - 0.5) * 0.8 * e.scale, (Math.random() - 0.5) * 0.4)); blood(c, _v.set((Math.random() - 0.5) * 2, 1.5, (Math.random() - 0.5) * 2).normalize(), 6, 4); } // ...spurts blood...
      if (e.micro >= hp * w.combust) { // ...until it combusts: a burst of flame, then ash
        const c = chest(e); for (let k = 0; k < 30; k++) emit(FLAMES, c.x, c.y, c.z, (Math.random() - 0.5) * 4, 1.5 + Math.random() * 3, (Math.random() - 0.5) * 4, 0.1 + Math.random() * 0.14, _c.setHSL(0.04 + Math.random() * 0.06, 1, 0.5), -0.55);
        sfx.hzflame(); sfx.splat(); e.onFire = CFG.fire.afterburn; killEnemy(e, _v2.clone(), 4, 'ash'); if (STATS) STATS.hits++; } }
  }
}
function updatePower(dt) {
  for (let i = arcs.length - 1; i >= 0; i--) { const a = arcs[i]; a.t -= dt; a.l.material.opacity = Math.max(0, a.t / 0.1) * (a.op ?? 1) * (0.6 + 0.4 * Math.random()); if (a.t <= 0) { scene.remove(a.l); a.l.geometry.dispose(); a.l.material.dispose(); arcs.splice(i, 1); } }
  microT -= dt; const w = CFG.weapons[player.w]; microCone.visible = microT > 0 && w.power === 'micro';
  if (microCone.visible) { const L = w.range, R = L * Math.tan(Math.acos(w.cone)); microCone.scale.set(R, R, L); microCone.position.set(0, -0.32, -L / 2 - 0.55); microTex.offset.y = -gt * 2.5; // the cone starts just past the near plane, so it is never cut
    for (const m of microCone.children) m.material.color.setHSL(0.27, 1, 0.42 + Math.random() * 0.12); }
  // the power-gun drop: once per set from set 2, at a random moment in the first wave
  if (active && active.powerT && gt > active.powerT && state === 'play') { active.powerT = 0; dropPower(); }
}
function explode(p, k = 1) { // k scales the blast (exploding enemies use a small one)
  const R = k * CFG.weapons.find((w) => w.rocket).radius * ((PU.double > 0 || PU.rampage > 0) ? 1.3 : 1); propsBlast(p, R); sfx.boom(); if (p.distanceTo(player.pos) < R * 2.5) aberrate(0.6); shake = Math.max(shake, 0.6); boomLight.position.copy(p); boomLight.intensity = 6;
  sparks(p, 40, 0xffa030); boomLight.intensity = 9;
  // fireball: a bright core, rolling fire lobes, then smoke rising out of it; flash ring on the floor, scorch, debris
  fxSprite(p, 0.6, R * 2.2, 0.35, true, 0xffffff); for (let k = 0; k < 6; k++) fxSprite(_v.set(p.x + (Math.random() - 0.5) * R, p.y + Math.random() * R * 0.5, p.z + (Math.random() - 0.5) * R), 0.5, R * 1.1, 0.4 + Math.random() * 0.25, true, 0xffc080, 1.5);
  for (let k = 0; k < 7; k++) fxSprite(_v.set(p.x + (Math.random() - 0.5) * R * 0.8, Math.max(0.3, p.y) + Math.random() * 0.6, p.z + (Math.random() - 0.5) * R * 0.8), 0.8, R * 1.4, 1.4 + Math.random() * 0.8, false, 0x403530, 1.2 + Math.random());
  shockRing(p, R * 1.3, 0xffc070);
  splat(p.x, 0, p.z, 0, 0, R * 0.9, _c.setRGB(0.04, 0.03, 0.03), true);
  for (let k = 0; k < 30; k++) emit(GIBS, p.x, Math.max(0.2, p.y), p.z, (Math.random() - 0.5) * 14, 3 + Math.random() * 8, (Math.random() - 0.5) * 14, 0.05 + Math.random() * 0.06, _c.setRGB(0.12, 0.1, 0.09), 0);
  for (const e of enemies.slice()) {
    const d = _v.copy(e.root.position).setY(p.y).distanceTo(p);
    if (d < R + 0.6 * e.scale) { damageBody(e, p, R, _v2.copy(e.root.position).sub(p).setY(0.5).normalize(), 16, true); audHit(); }
  }
  for (const c of chunks.slice()) if (c.part.pivot.position.distanceTo(p) < R + 0.6) damageBody(c.body, p, R, _v2.copy(c.part.pivot.position).sub(p).normalize(), 12, true);
  chopperBlast(p, R);
  const pd = _v.set(player.pos.x, player.pos.y + 1, player.pos.z).distanceTo(p); if (pd < R) hurt((R - pd) * 14 * k, p);
}

// ---------- pickups ----------
const PICK = { health: 0x30ff40, shells: 0xffb000, molotovs: 0xff8a00, nails: 0xc0c8d0, rockets: 0xff3020 };
function dropPickup(x, z, force) { // force: 'health' or 'ammo' for a set's own pickup spots
  if (!force && Math.random() < CFG.drops.weapon) { const un = [2, 3, 4, 5].filter((i) => !owned.has(i)); if (un.length) return dropGun(x, z, un[Math.random() * un.length | 0]); }
  const types = Object.keys(PICK).filter((t) => (t === 'health' && !WHEEL.noHealth) || CFG.weapons.some((w, i) => w.pick === t && owned.has(i))), ammo = types.filter((t) => t !== 'health'), type = force === 'health' ? 'health' : force === 'ammo' ? ammo[Math.random() * ammo.length | 0] || 'health' : types[Math.random() * types.length | 0]; if (!type) return;
  const tx = PROPT.prize[type === 'health' ? 'health' : 'ammo'], m = tx ? propSprite(tx, 0.8) : new T.Mesh(new T.BoxGeometry(0.5, 0.5, 0.5), new T.MeshBasicMaterial({ color: PICK[type] })); m.position.set(x, 0.5, z); m.userData.fy = floorAt(x, z); scene.add(m);
  pickups.push({ m, type });
}
// gun pickups: dropped by kills now and then, and one hidden in each set (on a ledge where there is one)
const owned = new Set([1]), GUN_ART = { 2: 'sg', 3: 'mol', 4: 'nail', 5: 'rl' };
function dropGun(x, z, wi, y) {
  const w = CFG.weapons[wi], tx = PROPT.wp[GUN_ART[wi]], m = tx ? propSprite(tx, 1.3) : new T.Mesh(new T.BoxGeometry(0.9, 0.3, 0.3), new T.MeshBasicMaterial({ color: 0xffd040 }));
  m.position.set(x, 0.5, z); m.userData.fy = y ?? floorAt(x, z); scene.add(m); pickups.push({ m, type: 'gun', wi });
}
function zoneGuns() { RUN.forEach((id, k) => { const r = rooms[id], own = placed(r, 'pickup').find((p) => p[2] === 'gun'); if (k < 1 && !own) return; const wi = CFG.zoneGuns[k - 1] ?? [2, 3, 4, 5][Math.random() * 4 | 0];
  if (own) return dropGun(own[0], own[1], wi); // a set's own gun spot (editor)
  const ledges = r.plats.filter((q) => q.h >= 1 && (q.x1 - q.x0) * (q.z1 - q.z0) > 4), q = ledges[Math.random() * ledges.length | 0];
  if (q) dropGun((q.x0 + q.x1) / 2, (q.z0 + q.z1) / 2, wi, q.h);
  else { const a = Math.random() * 6.283, d = Math.min(r.hx, r.hz) * 0.6; dropGun(r.cx + Math.cos(a) * d, r.cz + Math.sin(a) * d, wi); } }); }
// a set's own health / ammo spots (editor), stocked each time the set starts
function placePickups(r) { for (const [x, z, t] of placed(r, 'pickup')) if (t !== 'gun') dropPickup(x, z, t === 'ammo' ? 'ammo' : 'health'); }
function takePickup(p) {
  const D = CFG.drops;
  if (p.type === 'gun') { const w = CFG.weapons[p.wi], had = owned.has(p.wi); owned.add(p.wi); cheatGuns.delete(p.wi); /* picked up for real: it stays when the cheat goes off */ player.ammo[p.wi] += had ? w.pickN : w.give;
    pop(had ? '+' + w.pick.toUpperCase() : 'YOU GOT THE ' + w.name + '!', '#ffd040'); sfx.gunpick(); if (!had) { announce(w.name + '!'); setWeapon(p.wi); sfx.roar2(); say(GUN_VO[p.wi], true); } }
  if (p.type === 'health') { player.hp = Math.min(CFG.player.hp, player.hp + D.health); pop('+HEALTH', '#30ff40'); healEl.style.opacity = 0.9; } // a green flash
  const wi = CFG.weapons.findIndex((w) => w.pick === p.type);
  if (wi >= 0) { player.ammo[wi] += CFG.weapons[wi].pickN; pop('+' + p.type.toUpperCase(), '#' + PICK[p.type].toString(16).padStart(6, '0')); }
  sfx.pick(); scene.remove(p.m); pickups.splice(pickups.indexOf(p), 1);
}
