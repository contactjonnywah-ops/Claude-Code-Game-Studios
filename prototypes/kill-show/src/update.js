/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- update ----------
const hitDir = { t: 0, b: 0, l: 0, r: 0 };
const _neckP = new T.Vector3(), _neckD = new T.Vector3(); // a severed head's neck end and the way it points
function hurt(d, from) {
  const hp0 = player.hp;
  if (OPT.godMode) return; // cheat: nothing hurts you
  if (player.dead || iframeT > 0 || (PU.shield > 0 || PU.rampage > 0)) return; // a dash dodges through hits
  if (from) { const dx = from.x - player.pos.x, dz = from.z - player.pos.z, L = Math.hypot(dx, dz) || 1, sy = Math.sin(player.yaw), cy = Math.cos(player.yaw);
    const fw = (-dx * sy - dz * cy) / L, rt = (dx * cy - dz * sy) / L, k = Math.min(1, 0.45 + d / 20); // facing component and side component of the attack
    hitArc(Math.atan2(rt, fw), k); } d *= DIFF[OPT.difficulty].dmg; player.hp -= d; styleHurt(d); if (d >= 8) aberrate(d / 25); if (!from) dmgEl.style.opacity = Math.min(1, 0.4 + d / 25); sfx.hurt(); shake = Math.max(shake, 0.15); if (d >= 15) sfx.boo(); // the crowd turns on you when you take a beating
  if (player.hp <= 0 && WONDER.card) secondChance();
  if (player.hp <= 0) { player.hp = 0; player.dead = true; sfx.boo(1.3); bloodPour(); sayOne('over', true); setTimeout(() => endGame(false), 2400); }
  else if (player.hp < CFG.vo.lowHp && hp0 >= CFG.vo.lowHp) sayOne('low', true); // health just dropped into the red
  else if (d >= CFG.vo.bigHit && gt - (hurt.bigT || -99) > CFG.vo.bigGap) { hurt.bigT = gt; sayOne('bighit'); } // a big hit lands
}
function updatePlayer(dt) {
  const w = CFG.player, f = (keys.KeyW ? 1 : 0) - (keys.KeyS ? 1 : 0) - pad.y - tch.y, s = (keys.KeyD ? 1 : 0) - (keys.KeyA ? 1 : 0) + pad.x + tch.x; // keys, stick and touch stick add up
  _v.set(s, 0, -f); if (_v.lengthSq() > 1) _v.normalize(); if (PLAYER_GRAB.t > gt) _v.multiplyScalar(CFG.brutal.grabSlow); /* held by a convict */ if (_v.lengthSq()) _v.applyAxisAngle(_v2.set(0, 1, 0), player.yaw).multiplyScalar(w.speed * WHEEL.speed * comboSpeed() * (frenzy() ? CFG.aggro.frenzySpeed : 1) * (PU.rampage > 0 ? CFG.rampage.speed : PU.haste > 0 ? 1.45 : 1));
  if (player.dead) _v.set(0, 0, 0);
  const airborne = player.pos.y - floorAt(player.pos.x, player.pos.z) > 0.05;
  player.vel.lerp(_v, Math.min(1, w.accel * dt / w.speed * (airborne ? w.airControl : 1))); if (dashT > 0) player.vel.copy(dashV); // less steering in the air; dash or jump-pad push overrides
  updateSlide(dt);
  const ox = player.pos.x, oz = player.pos.z; if (ENT.on) { player.vel.set(0, 0, 0); player.vy = 0; player.pos.set(ENT.x, ENT.y, ENT.z); } else { // riding the entrance lift: held on the platform
  player.pos.addScaledVector(player.vel, dt); collide(player.pos, w.radius, colliders());
  // ledges: anything higher than a step blocks you (slide along whichever axis is free); drops are fine
  const tooHigh = (x, z) => floorAt(x, z) - player.pos.y > w.step;
  if (tooHigh(player.pos.x, player.pos.z)) { const nx = player.pos.x, nz = player.pos.z; player.pos.x = ox; player.pos.z = oz;
    if (!tooHigh(nx, oz)) player.pos.x = nx; else if (!tooHigh(ox, nz)) player.pos.z = nz; }
  const fl = floorAt(player.pos.x, player.pos.z);
  const jumpKey = keys.Space || pad.jump;
  if (jumpKey && !player.jumpHeld && !player.dead && fl >= player.pos.y - 0.05) { player.vy = CFG.player.jump; player.pos.y = fl + 0.03; sfx.step(0.6); } // jump: one per press, from the floor
  player.jumpHeld = !!jumpKey;
  if (fl >= player.pos.y - 0.02 && !(player.vy > 0)) { if (player.vy < -w.landHard || player.pound) land(player.vy); player.pos.y += (fl - player.pos.y) * Math.min(1, dt * 18); player.vy = 0; }
  else { player.vy = (player.vy || 0) - gravity() * dt; player.pos.y = Math.max(fl, player.pos.y + player.vy * dt); } }
  const spd = player.vel.length(); bob += spd * dt * 1.6;
  if (Math.floor(bob / Math.PI) !== stepN) { stepN = Math.floor(bob / Math.PI); if (spd > 2 && !player.dead) sfx.step(0.45); }
  player.cd -= dt; if (firing && player.cd <= 0 && !player.dead) fire();
  if ((altHeld || pad.alt) && player.cd <= 0 && CFG.weapons[player.w].alt?.auto) fireAlt(); // automatic alt modes keep firing while held
  pitchKick *= Math.exp(-dt * 12);
  const sh = RM || !OPT.shake ? 0 : shake; shake = Math.max(0, shake - dt * 1.8);
  camera.position.set(player.pos.x + (Math.random() - .5) * sh * 0.4, player.pos.y + (player.dead ? 0.4 : eyeHeight()) + Math.sin(bob * 2) * 0.05 * Math.min(1, spd / 5) + (Math.random() - .5) * sh * 0.4, player.pos.z + (Math.random() - .5) * sh * 0.4);
  camera.rotation.set(player.pitch + pitchKick, player.yaw, player.dead ? 0.5 : 0);
  gun.position.z += (-0.55 - gun.position.z) * Math.min(1, dt * 14);
  gun.position.y += (-0.3 + Math.abs(Math.sin(bob)) * -0.025 - gun.position.y) * Math.min(1, dt * 10);
  gun.position.x = 0.32 + Math.cos(bob) * 0.02;
  updateFoeFlash(dt); flashT -= dt; if (flashT <= 0) { flash.visible = false; flashLight.intensity = 0; }
  drawGun(); drawLegs();
  boomLight.intensity *= Math.exp(-dt * 8);
  dmgEl.style.opacity = Math.max(0, (+dmgEl.style.opacity || 0) - dt * 1.5); healEl.style.opacity = Math.max(0, (+healEl.style.opacity || 0) - dt * 1.8);
  for (const p of pickups.slice()) { p.m.rotation.y += dt * 3; p.m.position.y = (p.m.userData.fy || 0) + 0.5 + Math.sin(performance.now() / 300) * 0.1; if (p.m.position.distanceTo(_v.set(player.pos.x, player.pos.y + 0.5, player.pos.z)) < 1.2) takePickup(p); }
}
function land(vy) { // a hard landing thumps; a ground pound knocks everything around you flat
  const P = CFG.player, p = player.pos, k = Math.min(1, -vy / 20); shake = Math.max(shake, 0.12 + k * 0.25); sfx.step(1); pitchKick -= 0.04 * k;
  for (let i = 0; i < 8; i++) fxSprite(_v.set(p.x + (Math.random() - 0.5) * 1.2, p.y + 0.1, p.z + (Math.random() - 0.5) * 1.2), 0.3, 0.9, 0.5, false, 0x6a645e, 0.3);
  if (!player.pound) return; player.pound = false; sfx.punch(); sfx.hzcrush(0.6); shake = Math.max(shake, 0.5); shockRing(p.clone().setY(0.15), P.poundR, 0xffe0a0);
  for (const e of alive()) { _v.copy(e.root.position).sub(p).setY(0); const d = _v.length(); if (d > P.poundR) continue;
    e.kb.addScaledVector(_v.normalize(), P.poundPush * (1 - d / P.poundR)); e.painT = gt + 0.4; if (!e.champ) e.stunT = gt + P.poundStun; e.dmg = (e.dmg || 0) + P.poundDmg; if (e.dmg >= e.def.hp) killEnemy(e, _v.clone(), 3, 'body'); }
}
// sprites are unlit, so light them by hand: the set's colour, the player's muzzle flash, a white flash when hit
const _tint = new T.Color();
function tintEnemy(e, dt) {
  e.hitT = Math.max(0, (e.hitT || 0) - dt);
  _tint.set(0xffffff).lerp(e.room ? e.room.light.color : _tint, 0.28).multiplyScalar(0.82 + flashLight.intensity * 0.12);
  if (e.hitT > 0) _tint.setRGB(2, 1.4, 1.4);
  if (e.stagger > gt && Math.sin(gt * 22) > 0) _tint.setRGB(2.4, 2.4, 2.6); // staggered: strobing white
  if (e.stunT > gt && Math.sin(gt * 40) > 0) _tint.setRGB(1.2, 1.8, 2.6); // electrified: flickers blue
  for (const p of e.list) if (p.plane) p.plane.material.color.copy(_tint);
  if (e.parts.torso.skel) e.parts.torso.skel.material.color.copy(_tint);
}
function updateEnemies(dt) {
  const pp = player.pos;
  for (const e of enemies) {
    const r = e.root, def = e.def, dx = pp.x - r.position.x, dz = pp.z - r.position.z, dist = Math.hypot(dx, dz) || 1, nx = dx / dist, nz = dz / dist;
    if (def.bomb && !player.dead && !(e.rise > 0)) { const B = def.bomb; // suicide bomber: close enough, the fuse lights; it beeps and flashes, then blows
      if (!e.fuseT && dist < B.r) { e.fuseT = gt + B.fuse; e.speed *= 0.4; sfx.beep(); }
      if (e.fuseT) { if (Math.sin(gt * 40) > 0) e.hitT = 0.05; if (gt >= e.fuseT) { killEnemy(e, _v.set(nx, 0, nz).clone(), 6, 'boom'); continue; } } }
    if (e.rise > 0) { e.rise -= dt; r.position.y = -5 * Math.max(0, e.rise / 1.6) ** 2; r.rotation.y = Math.atan2(dx, dz); continue; } // boss stage lift
    if (e.wait > 0) { e.wait -= dt; r.rotation.y = Math.atan2(dx, dz); continue; } // stepping out of a hatch
    if (e.stunT > gt) { e.cd = Math.max(e.cd, 0.3); setFrame(e, 2); r.position.x += (Math.random() - 0.5) * 0.03; r.position.z += (Math.random() - 0.5) * 0.03; tintEnemy(e, dt); continue; } // tesla-stunned: frozen and twitching
    if (e.stagger > gt) { e.cd = Math.max(e.cd, 0.4); setFrame(e, 2); tintEnemy(e, dt); continue; } // staggered: rooted to the spot, flashing, open to a glory kill
    const legs = (e.parts.legL.attached ? 1 : 0) + (e.parts.legR.attached ? 1 : 0), spd = e.speed * WHEEL.fast * DIFF[OPT.difficulty].speed * (legs === 2 ? 1 : 0.35) * (e.spdK || 1) * (e.spdBoost || 1); brutalFight(e, dist, nx, nz, dt); if (e.grabT > gt) { r.rotation.y = Math.atan2(dx, dz); tintEnemy(e, dt); continue; } // limping, crawling, charging; holding you // difficulty applies live
    if (def.turn) { const a = Math.atan2(dx, dz), d = Math.atan2(Math.sin(a - r.rotation.y), Math.cos(a - r.rotation.y)); r.rotation.y += Math.max(-def.turn * dt, Math.min(def.turn * dt, d)); } // slow turners can be flanked
    else r.rotation.y = Math.atan2(dx, dz);
    let mv = 1;
    if (e.type === 'gunner' && !e.disarmed) mv = dist > 10 ? 1 : dist < 6 ? -0.7 : 0;
    const reach = (def.reach || 1.3) * e.scale;
    if ((e.type !== 'gunner' || e.disarmed) && dist < reach) mv = 0;
    // strafe a little so packs spread out
    const st = Math.sin(e.t * 0.7) * (def.strafe || 0.4);
    const lunge = e.type !== 'gunner' && dist < reach * CFG.lunge.range && dist > reach ? CFG.lunge.boost : 1; // a burst of speed for the last few metres
    r.position.x += (nx * mv - nz * st) * spd * lunge * dt + e.kb.x * dt; r.position.z += (nz * mv + nx * st) * spd * lunge * dt + e.kb.z * dt;
    e.kb.multiplyScalar(Math.exp(-dt * 6));
    for (const o of enemies) if (o !== e) { const ox = r.position.x - o.root.position.x, oz = r.position.z - o.root.position.z, d2 = ox * ox + oz * oz, mind = 0.6 * (e.scale + o.scale);
      if (d2 < mind * mind && d2 > 1e-6) { const d = Math.sqrt(d2), push = (mind - d) * 0.5; r.position.x += ox / d * push; r.position.z += oz / d * push; } }
    if (e.room) { const lx = e.room.hx - 0.5 * e.scale, lz = e.room.hz - 0.5 * e.scale; r.position.x = Math.max(e.room.cx - lx, Math.min(e.room.cx + lx, r.position.x)); r.position.z = Math.max(e.room.cz - lz, Math.min(e.room.cz + lz, r.position.z)); }
    // walk cycle: the phase advances with ground covered (one step per CFG.anim.stride m), so feet do not skate
    const A = CFG.anim, gait = e.gait = (e.gait || 0) + ((Math.min(1, Math.abs(mv) + Math.abs(st) * 0.6) - (e.gait || 0)) * Math.min(1, dt * 6));
    const stepLen = Math.max(A.stride * e.scale, spd / (def.cadence || A.cadence)); // fast walkers lengthen their stride instead of stepping faster
    e.t += dt * spd * gait * Math.PI / stepLen;
    const sw = Math.sin(e.t) * Math.max(gait, 0.12), P = e.parts, pass = 1 - Math.abs(Math.sin(e.t)); // pass: 1 when the legs cross, 0 at foot contact
    if (r.rotation.order !== 'YXZ') r.rotation.order = 'YXZ'; // yaw first, so the lean tips toward the player
    // legs lift in turn, the body rises as they pass and drops on each footfall, weight sways side to side, torso leans in
    const lift = e.list.some((p) => p.spr && p.spr.cvs.length > 3) ? 0 : A.lift; // drawn walk frames move the legs themselves
    if (P.legL.attached) P.legL.pivot.position.y = P.legL.joint.y + Math.max(0, sw) * lift * e.scale; if (P.legR.attached) P.legR.pivot.position.y = P.legR.joint.y + Math.max(0, -sw) * lift * e.scale;
    { const ft = floorAt(r.position.x, r.position.z), up = ft > (e.fy || 0); e.fy = (e.fy || 0) + (ft - (e.fy || 0)) * Math.min(1, dt * (up ? CFG.anim.climb : 14)); } // climb up ledges, drop down quickly
    r.position.y = e.fy + pass * A.bob * e.scale * gait; r.rotation.z = sw * A.sway; r.rotation.x = A.lean * gait * (mv < 0 ? -1 : 1);
    const contact = Math.sign(Math.sin(e.t)); if (gait > 0.3 && contact !== e.foot) { e.foot = contact; // footfall
      const d = Math.hypot(r.position.x - pp.x, r.position.z - pp.z);
      if (e.type === 'boss') { sfx.hzcrush(Math.max(0.15, 0.6 - d / 40)); shake = Math.max(shake, 0.12 * Math.max(0, 1 - d / 25)); } else if (d < 9) sfx.step(0.25 * (1 - d / 9)); }
    const posed = e.list.some((p) => p.spr && p.spr.cvs.length > 3), atkNow = e.cd < 0.25 && dist < reach * 1.5 || gt < (e.atkT || 0);
    if (posed) { const sq = e.list.find((q) => q.spr).spr, na = sq.nAtk || 0, nw = sq.cvs.length - 3 - (sq.nDeath || 0) - na, cyc = ((e.t % 6.2832) + 6.2832) % 6.2832 / 6.2832; // drawn walk cycle: one loop per two strides
      if (!atkNow) e.atk0 = null; else if (e.atk0 == null) e.atk0 = gt; // drawn attack frames play once from the start of the strike
      if (sq.seq) { const Q = sq.seq, A2 = CFG.anim, at = (n, i) => Q[n][0] + Math.min(Q[n][1] - 1, Math.max(0, Math.floor(i))), mv = e.speed * gait > A2.runSpeed ? Q.run : Q.walk; // full animation set: idle, walk/run, pain, attack
        setFrame(e, gt < (e.painT || 0) ? at('pain', (1 - (e.painT - gt) / A2.painDur) * Q.pain[1]) : atkNow ? at('attack', (gt - e.atk0) / A2.atkFrame) : gait > 0.3 ? mv[0] + Math.floor(cyc * mv[1]) % mv[1] : Q.idle[0] + Math.floor(gt * A2.idleFps + e.speed * 5) % Q.idle[1]); }
      else setFrame(e, gt < (e.painT || 0) ? 2 : atkNow ? (na ? sq.cvs.length - na + Math.min(na - 1, Math.floor((gt - e.atk0) / CFG.anim.atkFrame)) : 1) : gait > 0.3 ? 3 + Math.floor(cyc * nw) % nw : 0); }
    if (def.holdArms || posed) { if (P.armL.attached) { P.armL.pivot.rotation.x = 0; P.armL.pivot.rotation.z *= 0.8; } if (P.armR.attached) { P.armR.pivot.rotation.x = 0; P.armR.pivot.rotation.z *= 0.8; } } // rifle held across the body / pose frames draw the arms
    else { // arms swing in the sprite's own plane (around the shoulder), so they stay joined; attacks raise them to claw
      const atk = e.cd < 0.25 && dist < reach * 1.5 ? 1.4 : -sw * CFG.anim.armSwing;
      if (P.armL.attached) P.armL.pivot.rotation.z += (-atk * 0.85 - P.armL.pivot.rotation.z) * Math.min(1, dt * 14); if (P.armR.attached) P.armR.pivot.rotation.z += (atk * 0.85 - P.armR.pivot.rotation.z) * Math.min(1, dt * 14); }
    if (legs < 2) r.position.y = e.fy; // crawl: no bob
    if (e.crawl) { const k = e.crawlK ?? 1, f = k < 0.35 ? 0.15 * k / 0.35 : 0.15 + 0.85 * ((k - 0.35) / 0.65) ** 1.6; r.rotation.x = CFG.brutal.crawlPitch * f; r.rotation.z = e.crawlRoll2 || 0; r.position.y = e.fy + CFG.brutal.crawlY * e.scale * f; } // to his knees first, then forward onto his front // down on his belly (the hidden hit-body goes down with him)
    tintEnemy(e, dt);
    // attacks
    e.cd -= dt * WHEEL.fast; // Fast Enemies: they attack sooner too
    if (e.burst > 0 && gt >= e.burstT && !player.dead) { e.burst--; e.burstT = gt + def.burstGap; tracerShot(e, r, nx, nz, pp, def); }
    if (!player.dead && e.cd <= 0) {
      if (e.windT) { if (gt >= e.windT) { e.windT = 0; e.cd = 0.9; if (dist < reach + 0.5) { hurt(def.melee, r.position); sfx.punch(); } } } // swing lands, or whiffs if you backed off
      else if (dist < reach + 0.2) { if (!brutalTryGrab(e)) { e.windT = gt + CFG.meleeWindup; e.atkT = e.windT + 0.15; } } // wind-up: arms go up first (or he grabs you)
      else if (def.fire && !e.disarmed && dist < 40 && (P.armL.attached || P.armR.attached)) {
        e.cd = def.fire * (0.7 + Math.random() * 0.6); e.atkT = gt + (def.fireFrame ? 0.6 : 0.35); // drawn shooting: the whole raise-and-fire plays
        if (def.burst) { e.burst = def.burst; e.burstT = gt + (def.fireFrame || 0) * CFG.anim.atkFrame; // shots leave on the muzzle-flash frame
          sfx.rifle(near(r.position.x, r.position.z)); } else {
        sfx.eshot(near(r.position.x, r.position.z));
        const n = e.type === 'boss' ? 5 : 1;
        for (let k = 0; k < n; k++) {
          const a = (k - (n - 1) / 2) * 0.18, m = PROPT.prj.fireball ? propSprite(PROPT.prj.fireball, 0.7) : new T.Mesh(shotGeo, shotMat);
          m.position.set(r.position.x + nx * 0.5 * e.scale, 1.35 * e.scale, r.position.z + nz * 0.5 * e.scale); scene.add(m);
          _v.set(pp.x, pp.y + 1.2, pp.z).sub(m.position).normalize().applyAxisAngle(_v2.set(0, 1, 0), a);
          shots.push({ m, v: _v.clone().multiplyScalar(def.shotSpeed), dmg: def.shotDmg, life: 4 });
        } }
      } else e.cd = 0.3;
    }
    // stump bleeding
    for (const s of e.stumps) if (s.t > 0) { s.t -= dt; _v.copy(s.p); r.localToWorld(_v); emit(DROPS, _v.x, _v.y, _v.z, (Math.random() - .5) * 2, 3 + Math.random() * 3, (Math.random() - .5) * 2, 0.025, _c.setRGB(0.12, 0.003, 0.006), 2); }
  }
}
function updateProjectiles(dt) {
  const wl = colliders();
  for (const s of shots.slice()) {
    s.m.position.addScaledVector(s.v, dt); s.life -= dt; if (!s.tracer) s.m.rotation.x += dt * 9;
    const p = s.m.position, hitWall = wl.some(b => p.x > b.x0 && p.x < b.x1 && p.z > b.z0 && p.z < b.z1);
    if (_v.set(player.pos.x, player.pos.y + 1.2, player.pos.z).distanceTo(p) < 0.7 && !player.dead) { hurt(s.dmg, { x: p.x - s.v.x, z: p.z - s.v.z }); s.life = 0; }
    if (hitWall || p.y < floorAt(p.x, p.z) || s.life <= 0) { sparks(p, s.tracer ? 4 : 8, s.tracer ? 0xffd040 : 0xff8020); scene.remove(s.m); shots.splice(shots.indexOf(s), 1); }
  }
  let tg = null;
  for (const r of rockets.slice()) {
    if (r.split && (r.t = (r.t || 0) + dt) > r.split.split) { // cluster rocket: bursts into a spread of small rockets
      for (let n = 0; n < r.split.n; n++) { const v = r.v.clone().applyAxisAngle(_v2.set(0, 1, 0), (Math.random() - 0.5) * 0.9); v.y += (Math.random() - 0.5) * 4; const m = rocketMesh(0.4); m.position.copy(r.m.position); scene.add(m); rockets.push({ m, v, life: 2, k: r.split.k }); }
      sparks(r.m.position, 20, 0xffaa40); sfx.rocket(); scene.remove(r.m); rockets.splice(rockets.indexOf(r), 1); continue; }
    const step = r.v.length() * dt; tg = tg || targets();
    const h = castFirst(r.m.position, _v.copy(r.v).normalize(), step + 0.1, tg); r.life -= dt;
    if (h || r.life <= 0 || r.m.position.y < floorAt(r.m.position.x, r.m.position.z)) { explode(h ? h.point.clone().addScaledVector(_v, -0.2) : r.m.position.clone(), r.k || 1); scene.remove(r.m); rockets.splice(rockets.indexOf(r), 1); tg = null; continue; }
    r.m.position.addScaledVector(r.v, dt); sparks(r.m.position, 1, 0xffaa40);
    if (r.m.isSprite) { const f = (0.5 + Math.random() * 0.12) * (r.k || 1); r.m.scale.set(f, f, 1); r.m.material.rotation += dt * 9; } // exhaust flicker and spin
    r.trail = (r.trail || 0) - dt; if (r.trail <= 0) { const F = CFG.fx; r.trail = F.trailEvery; _v2.copy(r.m.position).addScaledVector(_v.copy(r.v).normalize(), -0.4); fxSprite(_v2, 0.22, 0.1, 0.08, true, 0xffb060); // the exhaust flame, then a thick trail that swells, drifts up and lingers
      if (_v2.distanceTo(camera.position) > F.trailFrom) { _v2.add(_v.set(Math.random() - 0.5, Math.random() - 0.5, Math.random() - 0.5).multiplyScalar(0.12)); fxSprite(_v2, F.trailSize, F.trailGrow * (0.7 + Math.random() * 0.6), F.trailLife * (0.8 + Math.random() * 0.4), false, 0x9a948c, 0.3, smokeTex); } } // not right in front of your face
  }
  const K = CFG.kick, ps = Math.hypot(player.vel.x, player.vel.z);
  const neckAt = (c) => { const pv = c.part.pivot; _neckD.set(0, -1, 0).applyQuaternion(pv.quaternion); return _neckP.copy(pv.position).addScaledVector(_neckD, c.part.headR * c.body.scale * 0.8); }; // the cut end of a severed head
  const neckBurst = (c, n, spd) => { const q = neckAt(c), d = _neckD; for (let i = 0; i < n; i++) emit(DROPS, q.x, q.y, q.z, d.x * spd + (Math.random() - .5) * spd, d.y * spd * 0.5 + (0.5 + Math.random()) * spd, d.z * spd + (Math.random() - .5) * spd, K.drop * (0.6 + Math.random() * 0.8), _c.setRGB(0.1 + Math.random() * 0.08, 0.003, 0.006), 2); };
  for (const c of chunks) {
    if (c.head && !c.pinned && !c.pin && !player.dead && ps > K.minSpeed && gt - (c.kickT || -9) > K.cd) { // a severed head on the floor: walk into it and it gets kicked
      const q = c.part.pivot.position, dx = q.x - player.pos.x, dz = q.z - player.pos.z;
      if (q.y < 0.8 && dx * dx + dz * dz < K.r * K.r) { const s = ps * K.carry + K.add;
        c.vel.set(player.vel.x / ps * s, K.up, player.vel.z / ps * s); c.ang.set((Math.random() - 0.5) * 6, (Math.random() - 0.5) * 6, -s * 2.5 * Math.sign(player.vel.x || 1));
        c.rest = false; c.kickT = gt; c.trail = K.trail; c.lastSplat = q.clone(); sfx.punch(); sfx.splat(0.5); neckBurst(c, K.burst, 3); } }
    if (c.trail > 0) { c.trail -= dt; const q = c.part.pivot.position; // leaves a smear of blood where it rolls
      if (q.y > c.part.headR * c.body.scale + floorAt(q.x, q.z) + 0.05 && Math.random() < K.stream) { const n = neckAt(c); emit(DROPS, n.x, n.y, n.z, -c.vel.x * 0.15 + (Math.random() - .5) * 0.8, -0.5 + Math.random(), -c.vel.z * 0.15 + (Math.random() - .5) * 0.8, K.drop * 0.7, _c.setRGB(0.12, 0.003, 0.006), 2); } // a trickle of blood from the neck while it flies (K.stream: chance per frame)
      if (q.y < 0.5 && q.distanceTo(c.lastSplat) > K.trailGap) { c.lastSplat.copy(q); splat(q.x, 0, q.z, 0, 0, 0.25 + Math.random() * 0.25); } }
    if (c.bleed > 0) { c.bleed -= dt; if (Math.random() < 0.35) { const q = c.part.pivot.position; emit(DROPS, q.x + (Math.random() - .5) * 0.1, q.y, q.z + (Math.random() - .5) * 0.1, (Math.random() - .5) * 0.4, -0.2, (Math.random() - .5) * 0.4, 0.028, _c.setRGB(0.08, 0.002, 0.004), 2); } } // a severed piece drips dark blood (its stump on the body does the pumping)
    if (c.rest) continue;
    if (c.pin) { const pv = c.part.pivot, toGo = _v.subVectors(c.pin.to, pv.position), dist = toGo.length(), step = CFG.nails.pinSpeed * dt; // flying to the wall
      pv.rotation.x += c.ang.x * dt * 0.3; pv.rotation.z += c.ang.z * dt * 0.3;
      if (dist > step) { pv.position.addScaledVector(toGo, step / dist); continue; }
      pv.position.copy(c.pin.to); c.pinned = true; c.rest = true; const N = c.pin.nrm; c.pin = null; sfx.nailhit(near(pv.position.x, pv.position.z)); sfx.splat();
      if (Math.abs(N.y) < 0.5) splat(pv.position.x - N.x * 0.1, pv.position.y, pv.position.z - N.z * 0.1, N.x, N.z, 1.1); else splat(pv.position.x, 0, pv.position.z, 0, 0, 0.9); // smear where it hit
      blood(pv.position, N, 12, 3); continue; }
    const pv = c.part.pivot, fl = floorAt(pv.position.x, pv.position.z) + (c.head ? c.part.headR : c.part.minHalf) * c.body.scale;
    c.vel.y -= gravity() * dt; pv.position.addScaledVector(c.vel, dt);
    pv.rotation.x += c.ang.x * dt; pv.rotation.y += c.ang.y * dt; pv.rotation.z += c.ang.z * dt;
    if (c.part.sprite && !c.head) c.part.sprite.material.rotation += c.ang.z * dt; // heads stay upright
    roomClamp(pv.position, c.vel, 0.3, null);
    if (pv.position.y < fl) { if (c.head && -c.vel.y > K.bounceMin) neckBurst(c, K.burst * 0.6, 2); pv.position.y = fl; c.vel.y = c.head ? (Math.abs(c.vel.y) > CFG.kick.bounceMin ? -c.vel.y * CFG.kick.bounce : 0) : Math.abs(c.vel.y) > 2 ? -c.vel.y * 0.3 : 0; const fr = c.kickT ? Math.exp(-K.friction * dt) : 0.6; c.vel.x *= fr; c.vel.z *= fr; c.ang.multiplyScalar(c.kickT ? fr : 0.55); // a kicked head rolls on; anything else thuds to a stop
      if (c.vel.lengthSq() < (c.head ? 0.3 : 0.05)) { c.rest = true; if (c.part.sprite && !c.head && c.part.spr.h > c.part.spr.w) c.part.sprite.material.rotation = Math.PI / 2 * (Math.random() < 0.5 ? 1 : -1); splat(pv.position.x, 0, pv.position.z, 0, 0, 0.6 + Math.random() * 0.6); } }
  }
}
