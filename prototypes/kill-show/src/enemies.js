/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- enemies, chunks ----------
const enemies = [], chunks = [], shots = [], rockets = [], pickups = [];
function spawnEnemy(type, x, z) {
  const def = CFG.enemy[type], root = new T.Group(), parts = {};
  root.position.set(x, 0, z); root.scale.setScalar(def.scale);
  const e = { type, def, root, parts, list: [], speed: def.speed[0] + Math.random() * (def.speed[1] - def.speed[0]), scale: def.scale,
    t: Math.random() * 6, cd: 1 + Math.random(), kb: new T.Vector3(), stumps: [], room: active, dead: false };
  const sps = spriteParts(type);
  template(type).forEach((tp, k) => { const p = makePart(tp, sps[k]); p.body = e; parts[p.name] = p; e.list.push(p); root.add(p.pivot); });
  attachSkeleton(parts.torso, skeletonSprite(type));
  if (def.shield) attachShield(e);
  scene.add(root); enemies.push(e); return e;
}
function detach(e, part, dir, force) {
  part.attached = false; e.list.splice(e.list.indexOf(part), 1);
  const pv = part.pivot, im = part.im;
  // recentre the chunk on its voxel centroid so it tumbles and rests believably
  _v.set(0, 0, 0); let k = 0; for (let i = 0; i < part.total; i++) if (part.alive[i]) { _v.x += part.loc[i * 3]; _v.y += part.loc[i * 3 + 1]; _v.z += part.loc[i * 3 + 2]; k++; }
  if (k) _v.divideScalar(k);
  scene.attach(pv); const wc = im.localToWorld(_v.clone()); im.position.sub(_v); pv.position.copy(wc);
  spriteToChunk(part);
  if (!e.dead) e.stumps.push({ p: part.joint, t: 2.5 });
  const c = { body: { list: [part], scale: e.scale, chunk: true }, part, vel: new T.Vector3(dir.x * force * 0.5 + (Math.random() - .5) * 4, 3 + Math.random() * 5, dir.z * force * 0.5 + (Math.random() - .5) * 4),
    ang: new T.Vector3((Math.random() - .5) * 14, (Math.random() - .5) * 14, (Math.random() - .5) * 14), bleed: 2 + Math.random() * 2, rest: false };
  part.body = c.body; c.body.c = c; chunks.push(c);
  if (chunks.length > 160) { const old = chunks.shift(); scene.remove(old.part.pivot); old.part.im.dispose(); if (!old.part.spr.shared) old.part.spr.tex.dispose(); }
}
function killEnemy(e, dir, force, how) {
  e.dead = true; enemies.splice(enemies.indexOf(e), 1);
  if (how !== 'boom' && e.zapT && gt - e.zapT < 0.35) how = 'zap'; // the tesla had it last: electrocution
  if (how !== 'boom' && e.gibT === gt) how = 'boom';
  const throes = (how === 'zap' || how === 'burn' || how === 'ash') && e.type !== 'boss';
  _v.copy(e.root.position); _v.y = e.root.position.y + 1.2 * e.scale; killFlash(e.root.position, how === 'boom');
  if (throes) startDeath(e, how, dir);
  else if (how !== 'boom' && e.type !== 'boss') { // ordinary kill: the body topples over whole, so a gib stays special
    blood(_v, _v2.set(0, 1, 0), 16, 4); sfx.splat(); if (e.parts.head.attached && how === 'head') detach(e, e.parts.head, dir, force);
    e.dieT = 0; e.dieHow = 'fall'; e.y0 = e.root.position.y; e.root.rotation.order = 'YXZ'; e.root.rotation.z = 0; setFrame(e, 2); dying.push(e); }
  else { blood(_v, _v2.set(0, 1, 0), 40, 7); for (const p of e.list.slice()) detach(e, p, dir, force * (0.6 + Math.random())); scene.remove(e.root); sfx.splat(); sfx.splat(); flingMeat(_v, how === 'boom' ? 8 : 3, how === 'boom' ? 9 : 4); }
  const base = e.def.score + (how === 'head' ? 200 : how === 'burn' || how === 'zap' || how === 'ash' ? 150 : 0);
  addScore(base, { head: 'DECAPITATED!', boom: 'GIBBED!', burn: 'TORCHED!', zap: 'FRIED!', ash: 'COOKED!' }[how] || 'KILL'); onKill(how === 'ash' ? 'burn' : how);
  ({ crawler: sfx.screech, bloater: () => {}, boss: sfx.roar }[e.type] || sfx.edeath)();
  if (e.type === 'boss') { bossEnd(); announce('THE MASCOT IS DOWN!'); say('The mascot is down!', true); }
  if (e.type === 'bloater') acidBurst(e.root.position.clone(), e.scale);
  if (Math.random() < CFG.drops.chance || e.type === 'boss') dropPickup(e.root.position.x, e.root.position.z);
}
// Death throes keep the body standing for a moment instead of gibbing it at once.
// zap: convulses, flickers between x-ray white and black, sparks and arcs, ends charred black and falls apart.
// burn / ash (fire, microwave): flails in flames as it chars to charcoal, then crumbles into ash and smoke.
const dying = [], ASH = new T.Color(0x2c2824), CHAR = new T.Color(0x141110);
function startDeath(e, how, dir) {
  e.dieT = 0; e.dieHow = how; e.dieDir = dir.clone(); e.sy = e.root.scale.y; e.c0 = e.list.find((p) => p.plane)?.plane.material.color.clone() || new T.Color(1, 1, 1);
  dying.push(e); if (how === 'zap') sfx.hzshock(0.9); else { sfx.hzflame(0.6); sfx.screech(0.5); }
}
function dieColor(e, c) { for (const p of e.list) if (p.plane) p.plane.material.color.copy(c); if (e.parts.torso.skel) e.parts.torso.skel.material.color.copy(c); }
function darkenVoxels(e, k) { for (const p of e.list) { const a = p.im.instanceColor && p.im.instanceColor.array; if (!a) continue; for (let i = 0; i < a.length; i++) a[i] *= k; p.im.instanceColor.needsUpdate = true; } }
function updateDying(dt) {
  for (let i = dying.length - 1; i >= 0; i--) {
    const e = dying[i], r = e.root, D = CFG.deaths; e.dieT += dt; const t = e.dieT, top = r.position.y + 1.2 * e.scale;
    if (e.dieHow === 'fall') { // tips backward, lies in a pool, then sinks away
      const k = Math.min(1, t / D.fall);
      if (e.type === 'crawler') { // low already, so it hops, flips onto its side (facing you, in the screen plane) and twitches
        e.side = e.side || (Math.random() < 0.5 ? -1 : 1); r.rotation.z = e.side * 1.9 * (1 - (1 - k) ** 3) + (t < 1.6 ? Math.sin(t * 40) * 0.08 * (1.6 - t) : 0);
        r.position.y = e.y0 + Math.sin(Math.min(1, k) * Math.PI) * 0.45 + 0.1 * k; }
      else { r.rotation.x = -1.5 * k * k; r.position.y = e.y0 + 0.12 * k; }
      if (k >= 1 && !e.pooled) { e.pooled = true; splat(r.position.x, 0, r.position.z, 0, 0, 1.6 * e.scale); sfx.splat(); }
      if (t > D.fall + D.corpse) r.position.y = e.y0 + 0.12 - (t - D.fall - D.corpse) / D.sink * 0.6;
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
  if (e.dead) return;
  for (const n of ['head', 'armL', 'armR', 'legL', 'legR']) {
    const p = e.parts[n];
    if (p.attached && p.cols < p.colTotal * CFG.limbBreak) { detach(e, p, dir, force); if (n !== 'head') { addScore(50, 'LIMB OFF!'); RUNSTAT.limbs++; if (STATS) STATS.limbs++; } sfx.splat(); }
  }
  const t = e.parts.torso, h = e.parts.head, L = CFG.lethal;
  if (!h.attached || h.cols < h.colTotal * (1 - L.head)) return killEnemy(e, dir, force, 'head');
  if (t.cols < t.colTotal * (1 - L.torso) || (e.dmg || 0) >= e.def.hp || (!e.parts.legL.attached && !e.parts.legR.attached)) killEnemy(e, dir, force, boom ? 'boom' : 'body');
}
// Damage one body at p. Returns voxels removed.
function damageBody(body, p, r, dir, force, boom) {
  const budget = { n: (boom ? 70 : 24) * GORE_K[OPT.gore] }; let removed = 0;
  for (const part of body.list.slice()) { const c0 = part.cols, n = carve(part, p, r, dir, force, budget); if (n && !body.c) { wound(part, p, r); body.dmg = (body.dmg || 0) + (c0 - part.cols) * CFG.dmgWeight[part.name.replace(/[LR]$/, '')]; } removed += n; }
  if (!removed) return 0;
  if (!body.c) body.hitT = 0.09;
  blood(p, dir, Math.min(40, 6 + removed * 2), boom ? 9 : 6);
  if (body.c) { if (body.c.part.count < 3) { scene.remove(body.c.part.pivot); chunks.splice(chunks.indexOf(body.c), 1); } else body.c.rest = false; }
  else { body.kb.addScaledVector(_v2.set(dir.x, 0, dir.z), force * 0.25); checkEnemy(body, dir, force, boom); }
  sfx.splat(); return removed;
}
