/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- enemies, chunks ----------
const enemies = [], chunks = [], shots = [], rockets = [], pickups = [];
function spawnEnemy(type, x, z) {
  const def = CFG.enemy[type], root = new T.Group(), parts = {}, sc = def.scale * (1 + (Math.random() * 2 - 1) * CFG.variety.scale); /* no two of a kind quite the same size */
  root.position.set(x, 0, z); root.scale.setScalar(sc);
  const e = { type, def, root, parts, list: [], speed: def.speed[0] + Math.random() * (def.speed[1] - def.speed[0]), scale: sc,
    t: Math.random() * 6, cd: 1 + Math.random(), kb: new T.Vector3(), stumps: [], room: active, dead: false };
  const sps = spriteParts(type);
  template(type).forEach((tp, k) => { const p = makePart(tp, sps[k]); p.body = e; parts[p.name] = p; e.list.push(p); root.add(p.pivot); });
  attachSkeleton(parts.torso, skeletonSprite(type));
  if (def.shield) attachShield(e);
  addGlow(e); scene.add(root); enemies.push(e); if (WHEEL.chicken && type !== 'boss') chickenify(e); else if (def.model) foeify(e); return e;
}
function detach(e, part, dir, force) {
  part.attached = false; e.list.splice(e.list.indexOf(part), 1);
  const pv = part.pivot, im = part.im;
  // recentre the chunk on its voxel centroid so it tumbles and rests believably
  _v.set(0, 0, 0); let k = 0; for (let i = 0; i < part.total; i++) if (part.alive[i]) { _v.x += part.loc[i * 3]; _v.y += part.loc[i * 3 + 1]; _v.z += part.loc[i * 3 + 2]; k++; }
  if (k) _v.divideScalar(k);
  scene.attach(pv); const wc = im.localToWorld(_v.clone()); im.position.sub(_v); pv.position.copy(wc);
  spriteToChunk(part); if (e.gb) foeLimb(e, part); // a model enemy's limb flies off with it
  if (!e.dead && !e.gb) { const at = e.root.localToWorld(part.joint.clone()); stumpSpurt(e.root, at, new T.Vector3(0, 1, 0)); } // a model enemy's stump is set up in foeLimb
  const c = { head: part.name === 'head', body: { list: [part], scale: e.scale, chunk: true }, part, vel: new T.Vector3(dir.x * force * 0.5 + (Math.random() - .5) * 4, 3 + Math.random() * 5, dir.z * force * 0.5 + (Math.random() - .5) * 4),
    ang: new T.Vector3((Math.random() - .5) * 14, (Math.random() - .5) * 14, (Math.random() - .5) * 14), bleed: 2 + Math.random() * 2, rest: false };
  part.body = c.body; c.body.c = c; chunks.push(c);
  if (chunks.length > 160) { const old = chunks.shift(); scene.remove(old.part.pivot); old.part.im.dispose(); if (!old.part.spr.shared) old.part.spr.tex.dispose(); }
}
function killEnemy(e, dir, force, how) {
  glowsOff(e);
  e.dead = true; enemies.splice(enemies.indexOf(e), 1);
  if (how !== 'boom' && e.zapT && gt - e.zapT < 0.35) how = 'zap'; // the tesla had it last: electrocution
  if (how !== 'boom' && e.gibT === gt) how = 'boom';
  if (how !== 'boom' && how !== 'burn' && how !== 'ash' && how !== 'zap' && !e.def.bomb) corpsePool(e.root.position.x + (dir ? dir.x : 0) * 0.5, e.root.position.z + (dir ? dir.z : 0) * 0.5); /* bleeds out where it falls */
  const weak = e.shotT === gt && e.shotF < CFG.force.gib; // killed by a light gun (a pistol): it never bursts, vote or not
  if (MOD && !weak && e.type !== 'boss' && how !== 'zap' && how !== 'burn' && how !== 'ash' && (MOD === 'boom' || MOD === 'gore')) how = 'boom'; // voted bonus: every kill bursts
  if (MOD === 'boom' && !weak && e.type !== 'boss') { const bp = e.root.position.clone().setY(1); setTimeout(() => { if (state === 'play') explode(bp, CFG.vote.popK); }, 140); } // ...and blows up, chaining into its neighbours
  if (MOD === 'gore') { blood(e.root.position.clone().setY(1.2), new T.Vector3(0, 1, 0), 80, 9); flingMeat(e.root.position.clone().setY(1.2), 10, 10); }
  const throes = (how === 'zap' || how === 'burn' || how === 'ash') && e.type !== 'boss';
  _v.copy(e.root.position); _v.y = e.root.position.y + 1.2 * e.scale; killFlash(e.root.position, how === 'boom');
  const sqd = e.type !== 'boss' && how !== 'boom' && e.list.find((p) => p.spr && p.spr.seq)?.spr.seq; // a full animation set draws its deaths itself; explosives still blow it apart
  if (e.def.bomb && !e.blown) { e.blown = true; const p = e.root.position.clone().setY(1); queueMicrotask(() => explode(p, e.def.bomb.blast)); } // a bomber always goes off, fuse or bullet
  if (WHEEL.prizes) prizePop(e); // Wheel of Fate: every kill bursts with confetti, money and maybe a pickup
  if (e.chicken) chickenPop(e);
  else if (e.gb) foePop(e, how, dir, force);
  else if (sqd) seqDeath(e, sqd, how, dir, force);
  else if (throes) startDeath(e, how, dir);
  else if (how !== 'boom' && e.type !== 'boss') { // ordinary kill: the body topples over whole, so a gib stays special
    blood(_v, _v2.set(0, 1, 0), 16, 4); sfx.splat(); if (e.parts.head.attached && how === 'head' && !e.clean) detach(e, e.parts.head, dir, force); // a small-arms headshot drops them whole
    e.dieT = 0; e.dieHow = 'fall'; e.dieDir = dir.clone(); const ds = e.list.find((p) => p.spr && p.spr.nDeath); e.death0 = ds ? ds.spr.cvs.length - (ds.spr.nAtk || 0) - ds.spr.nDeath : 0; // e.death0: first drawn death frame, if this type has them
    if (e.death0 && e.shield) { e.root.remove(e.shield.mesh); e.shield = null; } // the death frames draw the dropped shield themselves
    if (e.death0 && e.parts.torso.skel) e.parts.torso.skel.visible = false; // the bone layer is drawn for the standing pose only
    e.stagger = 0; e.hitT = 0; tintEnemy(e, 0); // a stagger's white strobe must not stick to the corpse
    e.sy = e.root.scale.y; e.y0 = e.root.position.y; e.root.rotation.order = 'YXZ'; e.root.rotation.z = 0; setFrame(e, 2); dying.push(e); }
  else { blood(_v, _v2.set(0, 1, 0), 40, 7); for (const p of e.list.slice()) detach(e, p, dir, force * (0.6 + Math.random())); scene.remove(e.root); sfx.splat(); sfx.splat(); flingMeat(_v, how === 'boom' ? 8 : 3, how === 'boom' ? 9 : 4); }
  const base = e.def.score + (how === 'head' ? 200 : how === 'burn' || how === 'zap' || how === 'ash' ? 150 : 0);
  addScore(base, { head: e.clean ? 'HEADSHOT!' : 'DECAPITATED!', boom: 'GIBBED!', burn: 'TORCHED!', zap: 'FRIED!', ash: 'COOKED!' }[how] || 'KILL'); onKill(how === 'ash' ? 'burn' : how, e);
  ({ crawler: sfx.screech, bloater: () => {}, boss: sfx.roar }[e.type] || sfx.edeath)();
  if (e.type === 'boss') { bossEnd(); announce('THE MASCOT IS DOWN!'); say('The mascot is down!', true); }
  if (e.type === 'bloater' && !(sqd && e.burstF != null)) acidBurst(e.root.position.clone(), e.scale); // a drawn burst sprays the acid on its burst frame instead
  if (Math.random() < CFG.drops.chance || e.type === 'boss') dropPickup(e.root.position.x, e.root.position.z);
  if (Math.random() < CFG.wonder.killCash) cashOut(e.root.position.clone().setY(1.2)); // a little cash for the wallet (src/wonder.js)
}
// Death throes keep the body standing for a moment instead of gibbing it at once.
// zap: convulses, flickers between x-ray white and black, sparks and arcs, ends charred black and falls apart.
// burn / ash (fire, microwave): flails in flames as it chars to charcoal, then crumbles into ash and smoke.
const dying = [], ASH = new T.Color(0x2c2824), CHAR = new T.Color(0x141110);
function startDeath(e, how, dir) {
  e.dieT = 0; e.dieHow = how; e.dieDir = dir.clone(); e.sy = e.root.scale.y; e.c0 = e.list.find((p) => p.plane)?.plane.material.color.clone() || new T.Color(1, 1, 1);
  dying.push(e); if (how === 'zap') sfx.hzshock(0.9); else { sfx.hzflame(0.6); sfx.screech(0.5); }
}
function seqDeath(e, Q, how, dir, force) { // play the drawn death for how it died, then lie there and sink away
  const nm = how === 'ash' ? 'gib' : how === 'zap' ? 'zap' : how === 'burn' ? 'ash' : 'die'; // ash = microwave: cooked until it bursts
  if (nm === 'die') { blood(_v, _v2.set(0, 1, 0), 16, 4); sfx.splat(); if (e.parts.head.attached && how === 'head' && !e.clean) detach(e, e.parts.head, dir, force); }
  else if (nm === 'zap') sfx.hzshock(0.9); else if (nm === 'ash') { sfx.hzflame(0.6); sfx.screech(0.5); } else if (nm === 'gib') sfx.screech(0.5);
  e.dieHow = 'seq'; e.seqName = nm; e.seqD = Q[nm]; e.dieT = 0; e.dieDir = dir.clone(); e.death0 = Q[nm][0]; e.burstF = ((window.AI_SEQ_BURST || {})[e.type] || {})[nm];
  if (e.shield) { e.root.remove(e.shield.mesh); e.shield = null; } if (e.parts.torso.skel) e.parts.torso.skel.visible = false;
  e.stagger = 0; e.hitT = 0; tintEnemy(e, 0); e.y0 = e.root.position.y; e.root.rotation.set(0, e.root.rotation.y, 0); setFrame(e, e.death0); dying.push(e);
}
function dieColor(e, c) { for (const p of e.list) if (p.plane) p.plane.material.color.copy(c); if (e.parts.torso.skel) e.parts.torso.skel.material.color.copy(c); }
function darkenVoxels(e, k) { for (const p of e.list) { const a = p.im.instanceColor && p.im.instanceColor.array; if (!a) continue; for (let i = 0; i < a.length; i++) a[i] *= k; p.im.instanceColor.needsUpdate = true; } }
function updateDying(dt) {
  for (let i = dying.length - 1; i >= 0; i--) {
    const e = dying[i], r = e.root, D = CFG.deaths; e.dieT += dt; const t = e.dieT, top = r.position.y + 1.2 * e.scale;
    if (e.dieHow === 'seq') { const [f0, n] = e.seqD, nm = e.seqName, end = n * D.seq[nm], f = Math.min(n - 1, Math.floor(t / D.seq[nm]));
      const k = ((window.AI_SEQ_K || {})[e.type] || [])[f0 + f - 1] || 1, sw = nm === 'gib' && e.burstF ? 1 + D.swell * Math.min(1, f / e.burstF) : 1; // undo the cutter's shrink-to-fit; a microwaved body swells up to its pop
      r.scale.setScalar(e.scale * sw / k);
      setFrame(e, f0 + f); r.rotation.set(0, Math.atan2(player.pos.x - r.position.x, player.pos.z - r.position.z), 0); // drawn frames always face the camera
      if (t < end) { if (nm === 'zap' && Math.random() < 0.5) sparks(_v.set(r.position.x + (Math.random() - 0.5) * 0.8 * e.scale, r.position.y + Math.random() * 1.6 * e.scale * (1 - f / n), r.position.z), 3, 0x9fe6ff);
        if (nm === 'ash' && t < end * 0.7) for (let k = 0; k < 2; k++) flame(r.position.x + (Math.random() - 0.5) * 0.6 * e.scale, r.position.y + Math.random() * 1.6 * e.scale * (1 - f / n), r.position.z, e.scale); }
      if (e.burstF != null && f >= e.burstF && !e.burstDone) { e.burstDone = true; if (e.type === 'bloater') acidBurst(r.position.clone(), e.scale); _v.set(r.position.x, top, r.position.z); blood(_v, _v2.set(0, 1, 0), 40, 7); flingMeat(_v, 6, 7); sfx.splat(); sfx.splat(); }
      if (t >= end && !e.pooled) { e.pooled = true; sfx.punch(); shake = Math.max(shake, 0.06 * e.scale);
        if (nm === 'ash') splat(r.position.x, 0, r.position.z, 0, 0, 1.4 * e.scale, _c.setRGB(0.09, 0.085, 0.08), true); else splat(r.position.x, 0, r.position.z, 0, 0, 1.6 * e.scale); }
      if (t > end + D.corpse) r.position.y = e.y0 - (t - end - D.corpse) / D.sink * 0.6 * e.scale;
      if (t > end + D.corpse + D.sink) { scene.remove(r); dying.splice(i, 1); }
      continue; }
    if (e.dieHow === 'fall') { // tips backward, lies in a pool, then sinks away
      const k = Math.min(1, t / (e.type === 'crawler' ? D.crawlFall : D.fall));
      if (e.death0) { // drawn death: recoil, knees go, collapse, heap; always facing the camera, damage carried onto every frame
        const T0 = CFG.deaths.frames, f = t < T0[0] ? 0 : t < T0[1] ? 1 : t < T0[2] ? 2 : 3; setFrame(e, e.death0 + f);
        r.rotation.set(0, Math.atan2(player.pos.x - r.position.x, player.pos.z - r.position.z), 0);
        const a = Math.min(1, t / T0[0]), F = e.fall || (e.fall = { x0: r.position.x, z0: r.position.z }); r.position.x = F.x0 + e.dieDir.x * 0.5 * a; r.position.z = F.z0 + e.dieDir.z * 0.5 * a;
        if (f === 3 && !e.thudded) { e.thudded = true; sfx.punch(); shake = Math.max(shake, 0.08 * e.scale); } }
      else if (e.type === 'crawler') { // low already, so it hops, flips onto its side (facing you, in the screen plane) and twitches
        e.side = e.side || (Math.random() < 0.5 ? -1 : 1); r.rotation.z = e.side * 1.9 * (1 - (1 - k) ** 3) + (t < 1.6 ? Math.sin(t * 40) * 0.08 * (1.6 - t) : 0);
        r.position.y = e.y0 + Math.sin(Math.min(1, k) * Math.PI) * 0.45 + 0.1 * k; }
      else { // a body, not a board: knocked back, knees buckle, then it crumples sideways (in the screen plane, so it stays readable) with limbs flopping
        const F = e.fall || (e.fall = { s: Math.random() < 0.5 ? -1 : 1, fwd: Math.random() < 0.4, x0: r.position.x, z0: r.position.z }), ease = (x) => 1 - (1 - x) ** 3, cl = (x) => Math.max(0, Math.min(1, x));
        const a = ease(cl(t / 0.2)), b = ease(cl((t - 0.1) / 0.3)), c = cl((t - 0.3) / (D.fall - 0.3)), cz = c * c * (3 - 2 * c), land = t - D.fall;
        r.position.x = F.x0 + e.dieDir.x * 0.7 * a; r.position.z = F.z0 + e.dieDir.z * 0.7 * a; // the hit carries it back a step
        r.scale.y = e.sy * (1 - 0.14 * b * (1 - cz * 0.5)); // knees give
        const thud = land > 0 ? Math.exp(-land * 7) * Math.sin(land * 26) * 0.07 : 0; // one bounce as it hits the floor
        r.rotation.z = F.s * (1.42 * cz + thud); r.rotation.x = (F.fwd ? 0.28 : -0.22) * cz; r.position.y = e.y0 + 0.12 * cz;
        const P = e.parts, rot = (n, z) => { if (P[n] && P[n].attached) P[n].pivot.rotation.z = z; };
        rot('legL', -0.38 * b * (1 - cz * 0.6)); rot('legR', 0.38 * b * (1 - cz * 0.6)); // legs splay as it buckles
        const fl = Math.sin(t * 13) * 0.45 * (1 - cz); rot('armL', -F.s * 0.75 * cz + fl); rot('armR', -F.s * 0.75 * cz - fl); // arms flail, then flop toward the floor
        rot('head', -F.s * 0.45 * cz + Math.sin(t * 9) * 0.2 * (1 - cz)); // head lolls toward the floor
        if (land > 0 && !e.thudded) { e.thudded = true; sfx.punch(); shake = Math.max(shake, 0.08 * e.scale); } }
      if (k >= 1 && !e.pooled) { e.pooled = true; splat(r.position.x, 0, r.position.z, 0, 0, 1.6 * e.scale); sfx.splat(); }
      if (t > D.fall + D.corpse) r.position.y = e.y0 + 0.12 - (t - D.fall - D.corpse) / D.sink * 0.6 * e.scale;
      if (t > D.fall + D.corpse + D.sink) { scene.remove(r); dying.splice(i, 1); }
      continue; }
    if (e.dieHow === 'zap') {
      if (t < D.zapShake) { r.rotation.z = (Math.random() - 0.5) * 0.35; r.rotation.x = (Math.random() - 0.5) * 0.15; r.position.y = (e.fy || 0) + Math.random() * 0.06;
        dieColor(e, _c.set(Math.random() < 0.5 ? 0xe4f8ff : 0x0c0c10).multiplyScalar(Math.random() < 0.4 ? 2.2 : 1)); // x-ray flicker
        if (Math.random() < 0.6) sparks(_v.set(r.position.x + (Math.random() - 0.5) * 0.8 * e.scale, r.position.y + Math.random() * 1.9 * e.scale, r.position.z + (Math.random() - 0.5) * 0.8 * e.scale), 3, 0x9fe6ff);
        if (Math.random() < 0.3) arc(_v.set(r.position.x, top, r.position.z).clone(), _v2.set(r.position.x + (Math.random() - 0.5) * 3, floorAt(r.position.x, r.position.z), r.position.z + (Math.random() - 0.5) * 3).clone()); }
      else if (!e.charred) { e.charred = true; r.rotation.set(0, r.rotation.y, 0); dieColor(e, CHAR); darkenVoxels(e, 0.12); sfx.splat();
        for (let k = 0; k < 4; k++) fxSprite(_v.set(r.position.x + (Math.random() - 0.5) * 0.6, top - Math.random(), r.position.z + (Math.random() - 0.5) * 0.6), 0.5, 1.2, 1.4, false, 0x302a26, 1); }
      if (t > D.zapShake + D.zapHold) { for (const p of e.list.slice()) detach(e, p, e.dieDir, 2 + Math.random() * 2); scene.remove(r); dying.splice(i, 1); } // charred black, it falls to pieces
    } else {
      const burn = Math.min(1, t / D.ashChar); dieColor(e, _c.copy(e.c0).lerp(ASH, burn));
      if (t < D.ashChar) { r.rotation.z = Math.sin(t * 22) * 0.12; for (let k = 0; k < 3; k++) flame(r.position.x + (Math.random() - 0.5) * 0.6 * e.scale, r.position.y + Math.random() * 1.8 * e.scale, r.position.z + (Math.random() - 0.5) * 0.6 * e.scale, e.scale); }
      else { if (!e.ashed) { e.ashed = true; darkenVoxels(e, 0.2); }
        const k = Math.min(1, (t - D.ashChar) / D.ashCrumble); r.scale.y = e.sy * (1 - k * 0.92); r.rotation.z *= 0.9; // slumps and crumbles
        for (let q = 0; q < 4; q++) emit(GIBS, r.position.x + (Math.random() - 0.5) * 0.7 * e.scale, r.position.y + Math.random() * 1.8 * e.scale * (1 - k), r.position.z + (Math.random() - 0.5) * 0.7 * e.scale, (Math.random() - 0.5) * 1.5, Math.random(), (Math.random() - 0.5) * 1.5, 0.04 + Math.random() * 0.05, _c.setRGB(0.16 + Math.random() * 0.1, 0.15, 0.14), 0);
        if (Math.random() < 0.3) fxSprite(_v.set(r.position.x, r.position.y + 1.2 * e.scale * (1 - k), r.position.z), 0.4, 1, 1.2, false, 0x3a3632, 0.8);
        if (k >= 1) { splat(r.position.x, 0, r.position.z, 0, 0, 1.4 * e.scale, _c.setRGB(0.09, 0.085, 0.08), true); scene.remove(r); dying.splice(i, 1); } } // leaves an ash pile
    }
  }
}
function checkEnemy(e, dir, force, boom) {
  if (e.dead) return; queueMicrotask(() => tryStagger(e)); // after this hit has been judged
  if (e.champ) { if ((e.dmg || 0) >= e.def.hp) killEnemy(e, dir, force, boom ? 'boom' : 'body'); return; } // a champion keeps its head and limbs and goes down only when its health is gone
  for (const n of ['head', 'armL', 'armR', 'legL', 'legR']) {
    const p = e.parts[n];
    if (p.attached && p.cols < p.colTotal * CFG.limbBreak) { detach(e, p, dir, force); if (n !== 'head') { addScore(50, 'LIMB OFF!'); RUNSTAT.limbs++; if (STATS) STATS.limbs++; } sfx.splat(); }
  }
  const t = e.parts.torso, h = e.parts.head, L = CFG.lethal;
  if (!h.attached || h.cols < h.colTotal * (1 - L.head)) return killEnemy(e, dir, force, 'head');
  if (t.cols < t.colTotal * (1 - L.torso) || (e.dmg || 0) >= e.def.hp || (!e.parts.legL.attached && !e.parts.legR.attached)) killEnemy(e, dir, force, boom ? 'boom' : 'body');
}
// Small arms: a bullet wound on the sprite and plain hp damage. Nothing is carved or torn off, so tearing bodies apart
// stays special (explosions, the point-blank boomstick, the ripper).
function shotWound(part, p, dir, dmg, F = 3) {
  const e = part.body; if (e.dead) return;
  wound(part, p, 0, true); e.hitT = 0.09; e.dmg = (e.dmg || 0) + dmg * WHEEL.dmg * CFG.dmgWeight[part.name.replace(/[LR]$/, '')];
  const hs = part.name === 'head', H = CFG.headshot; if (Math.random() < CFG.hitSpray) blood(p, dir, 5, 4); e.kb.addScaledVector(_v2.set(dir.x, 0, dir.z), F * CFG.force.push * (hs ? 1.4 : 1)); // pushed back by the shot's force
  if (hs) { blood(p, _v2.set(dir.x * 0.3, 1, dir.z * 0.3).normalize(), H.spray, 6); fxSprite(p, 0.3, H.mist * e.scale, 0.35, false, 0x8a0a0a, 0.6); e.painT = gt + H.flinch; } // headshot: a red pop and a flinch
  if (e.dmg >= e.def.hp) { e.clean = true; if (hs) { blood(p, _v2.set(0, 1, 0), H.spray * 2, 8); sfx.splat(); } killEnemy(e, dir, Math.max(1, e.shotF || F) * CFG.force.kill, hs ? 'head' : 'body'); } else queueMicrotask(() => tryStagger(e));
}
// Damage one body at p. Returns voxels removed.
function damageBody(body, p, r, dir, force, boom) {
  if (body.champ && enemyHealth(body) > CFG.spectacle.champGoreAt) { // a healthy champion soaks it up: wounds and blood, but no holes until it is nearly dead
    const pt = body.list.reduce((a, q) => (q.pivot.getWorldPosition(_v).distanceTo(p) < a.d ? { q, d: _v.distanceTo(p) } : a), { q: body.parts.torso, d: 1e9 }).q;
    wound(pt, p, 0, true); body.dmg = (body.dmg || 0) + (boom ? CFG.spectacle.champBoom : CFG.spectacle.champHit) * WHEEL.dmg; body.hitT = 0.09;
    if (boom || Math.random() < CFG.hitSpray) blood(p, dir, 10, boom ? 9 : 6); body.kb.addScaledVector(_v2.set(dir.x, 0, dir.z), force * 0.1); checkEnemy(body, dir, force, boom); sfx.splat(); return 1; }
  const budget = { n: (boom ? 70 : 24) * GORE_K[OPT.gore] }; let removed = 0;
  for (const part of body.list.slice()) { const c0 = part.cols, n = carve(part, p, r, dir, force, budget); if (n && !body.c) { wound(part, p, r); body.dmg = (body.dmg || 0) + (c0 - part.cols) * WHEEL.dmg * CFG.dmgWeight[part.name.replace(/[LR]$/, '')]; } removed += n; }
  if (body.champ) { body.dmg = (body.dmg || 0) + (boom ? CFG.spectacle.champBoom : CFG.spectacle.champHit) * WHEEL.dmg; removed = Math.max(removed, 1); } // every hit counts, even once its body is shot through
  if (!removed) return 0;
  if (!body.c) body.hitT = 0.09;
  if (boom || body.c || Math.random() < CFG.hitSpray) blood(p, dir, Math.min(40, 6 + removed * 2), boom ? 9 : 6);
  if (body.c) { if (body.c.part.count < 3) { scene.remove(body.c.part.pivot); chunks.splice(chunks.indexOf(body.c), 1); } else body.c.rest = false; }
  else { body.kb.addScaledVector(_v2.set(dir.x, 0, dir.z), force * 0.25); checkEnemy(body, dir, force, boom); }
  sfx.splat(); return removed;
}
