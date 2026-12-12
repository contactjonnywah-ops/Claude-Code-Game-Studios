/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- loop ----------
const clock = new T.Clock();
function frame() {
  requestAnimationFrame(frame);
  updateRoomLights();
  pollInput(Math.min(0.05, lastDt || 0.016));
  if (AC) { const [m, lv] = musicFor(); setMusic(m, lv); updateCrowd(Math.min(0.05, lastDt || 0.016)); }
  const dt = Math.min(0.05, clock.getDelta()) * timeScale(); // hit-stop, glory kills and the kill-cam bend time
  if (state !== 'play') { walletEl.style.visibility = 'hidden'; usePrompt.hidden = true; } // the wallet and the locker prompt show only in play
  if (state === 'play' || state === 'over') {
    if (state === 'play') { gt += dt; updateJuice(dt); updatePlayer(dt); updateRooms(dt); updateEnemies(dt); updatePrizes(dt); updateHazards(dt); updateDecor(dt); chopperUpdate(dt); foeUpdate(dt); updateWonder(dt); updateProps(dt); updateEntrance(dt); updateStream(); updateDRS(lastDt); }
    lastDt = dt;
    updateProjectiles(dt); updateNails(dt); updatePower(dt); updateDying(dt); updateBonus(dt); updateFires(dt); updatePools(dt); updateMeat(dt); updateFx(dt); updateBoss(dt); updateCombo(); updateHitDir(dt); updateHud(dt);
  }
  if ((tvT = (tvT || 0) - dt) <= 0) { tvT = 0.1; drawTV(); }
  if (state === 'tally' && (tallyT -= dt) <= 0) endTally();
  renderFeeds(); renderFrame(); // jumbotron feed, then the scene with bloom (post.js)
}
camera.position.set(0, 1.6, 4);
frame();
// The first spawn, first severed limb and first kill each compiled new shaders mid-fight (a hitch, worst on the first gib). Draw one tiny copy
// of each of those materials for a few frames on the title screen, so they are compiled before play.
function shaderWarm() { const g = new T.Group(), q = new T.PlaneGeometry(1, 1), add = (o) => { o.frustumCulled = false; g.add(o); return o; };
  for (const type in CFG.enemy) { if (!CFG.enemy[type].model) continue; const e = spawnEnemy(type, 0, 0); enemies.splice(enemies.indexOf(e), 1); g.add(e.root); e.root.traverse((o) => { o.frustumCulled = false; }); if (e.gb) add(new T.Mesh(q, e.gb.mat)); } // skinned body, and a severed limb (same material, not skinned)
  for (const m of [brutalTex('gash'), brutalTex('jaw'), brutalTex('stump'), BRUTAL_TEX.meat, spurtMat, woundTex('blood'), woundTex('bite')]) add(new T.Mesh(q, m)); // wounds, stump plugs, arterial jets
  add(new T.Sprite(new T.SpriteMaterial({ map: GORE_T.gib[0] || null, alphaTest: 0.3 }))); add(new T.Sprite(new T.SpriteMaterial({ map: PROPT.prj.fireball || null, transparent: true }))); // flying meat, smoke and fire puffs
  g.scale.setScalar(0.001); camera.updateMatrixWorld(); g.position.copy(camera.position).add(camera.getWorldDirection(new T.Vector3())); scene.add(g); // a speck in front of the title camera
  if (FXC.on) { const P = camera.position.clone().addScaledVector(camera.getWorldDirection(new T.Vector3()), 3), N = [0, 1, 0], k = 0.02; // one of each FX kit effect, a speck in front of the title camera
    FXK.explosion(P, { scale: k, shake: 0, decal: false }); FXK.impact(P, N, { surface: 'metal', scale: k, decal: false }); FXK.impact(P, N, { surface: 'flesh', scale: k, decal: false }); FXK.muzzleFlash(P, N, { scale: k, light: false });
    const f = molFire(P.x, P.z, 0.05); const j = fireVol(P.x, 0, P.z, 0.05, 0.05, null, true); setTimeout(() => { molFireEnd(f); fireVolEnd(j); }, 300); }
  let n = 0; const done = () => { if (++n < 4) return requestAnimationFrame(done); scene.remove(g); }; requestAnimationFrame(done); }
shaderWarm();

// ---------- self-test (run with ?selftest; asserts core voxel damage rules) ----------
function selfTest() {
  const e = spawnEnemy('grunt', 0, -6); scene.updateMatrixWorld(true);
  const head = e.parts.head, before = head.count;
  const P1 = new T.Vector3(0, 1.66, -6); const n = carve(head, P1, 0.15, _v2.set(0, 0, -1), 5, { n: 5 });
  console.assert(n > 0 && head.count === before - n, 'carve removes voxels near the hit');
  console.assert(carve(head, P1, 0.15, _v2, 5, { n: 0 }) === 0, 'carving the same spot twice removes nothing');
  damageBody(e, new T.Vector3(0, 1.66, -6), 0.4, _v2.set(0, 0, -1), 5, false);
  console.assert(e.dead && !head.attached, 'blowing the head off detaches it and kills');
  const g = spawnEnemy('grunt', 3, -6); scene.updateMatrixWorld(true);
  damageBody(g, new T.Vector3(3 - 0.4 * g.scale, 1.15 * g.scale, -6), 0.28, _v2.set(1, 0, 0), 5, false);
  console.assert(!g.dead && !g.parts.armL.attached, 'shooting an arm off leaves the enemy alive');
  console.log('SELFTEST DONE');
  return { headRemoved: n, killed: e.dead, armOff: !g.parts.armL.attached, alive: !g.dead };
}
window.__SPR = SPRITES;
{ const TAGS = ['Nine sets. One contestant. Zero survivors.', 'Live, uncut, and extremely messy.', 'Tonight: guns, gibs and a very angry mascot.', 'The ratings go up when the body count does.', 'Studio audience: please mind the splash zone.'];
  let ti = 0; setInterval(() => { const el = $('tag'); if (!el || state !== 'menu') return; el.style.opacity = 0; setTimeout(() => { ti = (ti + 1) % TAGS.length; el.textContent = TAGS[ti]; el.style.opacity = 1; }, 300); }, 3500); }
{ const types = Object.keys(CFG.enemy); let k = 0; // one type per tick, so the title screen stays responsive
  const warm = () => { if (k >= types.length) return; const t = types[k];
    if (!AI_IMG[t] || !AI_IMG[t].complete || (AI_FIMG[t] || []).some((im) => !im.complete)) { setTimeout(warm, 200); return; }
    try { const sps = spriteParts(t); template(t); skeletonSprite(t); for (const sp of sps) for (const tx of sharedTex(sp)) renderer.initTexture(tx); } catch (err) { console.warn(err); }
    k++; setTimeout(warm, 30); };
  setTimeout(warm, 300); }
window.G = { player, enemies, chunks, rooms, HZ, startRoom, prizes, PU, hitscan, spawnEnemy, spawnFromQueue, damageBody, explode, fire, go, selfTest, setWeapon, get state() { return state; } };
