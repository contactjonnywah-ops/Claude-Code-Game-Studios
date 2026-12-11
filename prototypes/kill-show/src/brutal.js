/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- brutal: the 3D enemies fight and die harder (CFG.brutal) ----------
// Damage is tallied per body region from each shot's force. Enough on one spot opens a gash (ribs, a shot-off jaw); a shot-up leg makes
// him limp, a shot-up arm hangs useless (a gunner drops his gun and comes at you); a heavy hit staggers him open to a glory kill; nearly
// dead, he may drop and crawl at you, clutching the wound. Severed limbs get a capped stump. Some kills play a short death stagger from
// the model's own clip before the ragdoll takes over. In a fight they sidestep your aim, shoulder-charge from range and grab you close in.
const region = (b) => (/thigh|shin|foot/.test(b) ? 'leg' + b.slice(-1) : /upper|fore|hand/.test(b) ? 'arm' + b.slice(-1) : b === 'head' || b === 'neck' ? 'head' : 'torso');
const BRUTAL_TEX = {};
function brutalTex(kind) { if (BRUTAL_TEX[kind]) return BRUTAL_TEX[kind]; const c = document.createElement('canvas'); c.width = c.height = 128; const g = c.getContext('2d');
  const blob = (x, y, rx, ry, col) => { g.fillStyle = col; g.beginPath(); for (let k = 0; k <= 24; k++) { const a = k / 24 * 6.283, j = 0.75 + Math.random() * 0.4; g.lineTo(x + Math.cos(a) * rx * j, y + Math.sin(a) * ry * j); } g.fill(); };
  if (kind === 'gash') { blob(64, 64, 52, 40, '#4a0404'); blob(64, 64, 40, 28, '#7a1010'); g.save(); g.beginPath(); g.ellipse(64, 64, 30, 20, 0, 0, 7); g.clip(); g.strokeStyle = '#a89878'; g.lineWidth = 3; for (let k = -1; k <= 1; k++) { g.beginPath(); g.moveTo(36, 60 + k * 11); g.quadraticCurveTo(64, 54 + k * 11, 92, 60 + k * 11); g.stroke(); } g.restore(); blob(64, 64, 16, 10, '#2a0000'); } // torn flesh, ribs showing inside it (clipped: they used to run past the wound as white bars)
  else if (kind === 'jaw') { blob(64, 70, 48, 34, '#3a0202'); blob(64, 70, 34, 22, '#140000'); g.fillStyle = '#efe6cc'; for (let k = 0; k < 9; k++) g.fillRect(34 + k * 7, 48 + (k % 2) * 2, 4, 7); } // the jaw shot away, teeth in the top row
  else { blob(64, 64, 56, 56, '#5a0808'); blob(64, 64, 42, 42, '#8a1414'); g.fillStyle = '#efe6cc'; g.beginPath(); g.arc(64, 64, 15, 0, 7); g.fill(); g.fillStyle = '#c8b898'; g.beginPath(); g.arc(64, 64, 7, 0, 7); g.fill(); } // a stump: meat round a bone
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; return (BRUTAL_TEX[kind] = new T.MeshBasicMaterial({ map: t, transparent: true, alphaTest: 0.1, side: T.DoubleSide, polygonOffset: true, polygonOffsetFactor: -4, color: 0xb0b0b0 })); }
function brutalHit(e, bone, point, nrm) { // a shot landed on this bone: tally it, and act on what it adds up to
  const G = e.gb, B = CFG.brutal; if (!G || !G.B) return; const F = e.hitF || CFG.force.ref, rg = region(bone); G.bd = G.bd || {}; G.bd[rg] = (G.bd[rg] || 0) + F; const d = G.bd[rg];
  if (point && nrm && (rg === 'torso' || rg === 'head') && d >= B.gash[rg] && !(G.gashed || {})[rg]) { (G.gashed = G.gashed || {})[rg] = true; // a gash (or the jaw) where it was hit hardest
    const m = new T.Mesh(FOE.quad = FOE.quad || new T.PlaneGeometry(1, 1), brutalTex(rg === 'head' ? 'jaw' : 'gash')), s = rg === 'head' ? B.jawSize : B.gashSize; m.scale.set(s, s * 0.8, 1); m.position.copy(point).addScaledVector(nrm, 0.012); m.lookAt(_bv.copy(point).add(nrm)); scene.add(m); G.B[rg === 'head' ? 'head' : bone].attach(m); blood(point.clone(), nrm.clone(), 20, 5); }
  if (/leg/.test(rg) && d >= B.limp && !e.limp) { e.limp = rg.slice(-1); e.spdK = Math.min(e.spdK || 1, B.limpSpeed); } // a shot-up leg: he limps
  if (/arm/.test(rg) && d >= B.disarm && !e.disarmed) { e.disarmed = rg.slice(-1); if (G.gun) foeDropGun(e, G); } // a shot-up arm hangs; a gunner loses his gun
  if (e.shotT === gt && e.shotF >= B.staggerF && !e.champ && e.type !== 'boss' && !(e.stagger > gt) && !enemies.some((o) => o !== e && o.stagger > gt)) { e.stagger = gt + B.staggerT; e.windT = 0; e.grabT = 0; sfx.epain(); } // a heavy hit rocks him: a glory kill window
  e.grabT = 0; // hurt, he lets go
  if (!e.crawl && !e.crawlRoll && (e.dmg || 0) >= e.def.hp * B.crawlAt) { e.crawlRoll = true; if (Math.random() < B.crawlChance) { e.crawl = true; e.crawlT0 = gt; e.crawlK = 0; G.dipV = (G.dipV || 0) + 2.5; e.spdK = Math.min(e.spdK || 1, B.crawlSpeed); e.clutch = rg === 'torso' || rg === 'head' ? 'chest' : rg; } } } // nearly dead: down on the floor, crawling
const _bv = new T.Vector3(), _bv2 = new T.Vector3(), _bq = new T.Quaternion();
function brutalStump(e, G, root, limb) { // the severed end: a short meat plug filling the opening, its outer face meat round a bone
  const M = G.F.M, S = (M.stump = M.stump || {})[limb] || (M.stump[limb] = stumpFit(window.AI_MODELS[e.def.model], M, root, limb)), sk = G.body.skeleton, pb = G.B[root].parent;
  const m = new T.Mesh(new T.CylinderGeometry(S.r, S.r, S.len, 18), [BRUTAL_TEX.meat || (BRUTAL_TEX.meat = new T.MeshLambertMaterial({ color: 0x5a0a0a, side: T.DoubleSide })), brutalTex('stump'), brutalTex('stump')]);
  m.position.copy(S.c); m.quaternion.setFromUnitVectors(_bv.set(0, 1, 0), S.ax); m.updateMatrix(); G.o.updateMatrixWorld(true); // placed in the rest pose, then carried to where the parent bone is now
  m.matrix.premultiply(new T.Matrix4().multiplyMatrices(pb.matrixWorld, sk.boneInverses[sk.bones.indexOf(pb)]).multiply(G.body.bindMatrix)); m.matrix.decompose(m.position, m.quaternion, m.scale); scene.add(m); pb.attach(m); }
function stumpFit(R, M, root, limb) { // rest-pose size of the opening: the limb's own mesh, the band of it nearest the joint (once per model and limb)
  const bi = R.bones.findIndex((b) => b[0] === root), ci = R.bones.findIndex((b) => b[1] === bi), J = new T.Vector3().fromArray(R.bones[bi][2]), ax = ci >= 0 ? new T.Vector3().fromArray(R.bones[ci][2]).sub(J).normalize() : J.clone().sub(new T.Vector3().fromArray(R.bones[R.bones[bi][1]][2])).normalize(); // down the limb (to its next bone); the head has none: away from the neck
  const P = M.g.getAttribute('position'), I = M.limbs[limb].index.array, v = new T.Vector3(), ts = []; for (const i of I) ts.push(v.fromBufferAttribute(P, i).sub(J).dot(ax));
  const t0 = Math.min(...ts), band = (Math.max(...ts) - t0) * 0.12, c = new T.Vector3(), rs = []; let n = 0;
  I.forEach((i, k) => { if (ts[k] > t0 + band) return; v.fromBufferAttribute(P, i).sub(J).addScaledVector(ax, -ts[k]); c.add(v); n++; }); c.divideScalar(n || 1);
  I.forEach((i, k) => { if (ts[k] <= t0 + band) rs.push(v.fromBufferAttribute(P, i).sub(J).addScaledVector(ax, -ts[k]).distanceTo(c)); }); rs.sort((x, y) => x - y);
  const r = rs[Math.floor(rs.length * 0.5)] || band, len = r, tOut = t0; // the typical edge, not the widest point (a collar or cuff flares); the outer face flush with where the limb began
  return { r, len, ax, c: J.clone().add(c).addScaledVector(ax, tOut - len / 2) }; }
function brutalPose(e, G) { const B = G.B, P = CFG.brutal; if (!B) return; const dn = e.def.armDown ?? 1.25, arm = (n, x, y = 0) => B['upper.' + n].rotation.set(x, y, (n === 'L' ? 1 : -1) * dn); // the models rest in a T-pose: an arm is lowered first, then swung
  if (e.crawl) { const ck = e.crawlK = Math.min(1, (gt - (e.crawlT0 ?? -99)) / CFG.brutal.crawlFall), keep = ck < 1 ? Object.keys(B).map((n) => [n, B[n].quaternion.clone()]) : null; // going down: blended in from how he stood
  { // an army crawl: one arm reaches out ahead and plants, then drags the body up to it while the opposite knee pushes; the other arm does the same half a cycle later
    const P2 = CFG.brutal, ph = (e.cph = (e.cph || Math.random()) + (G.dtp || 0.016) * P2.crawlRate), ease = (x) => x * x * (3 - 2 * x); let push = 0;
    for (const n of ['L', 'R']) { const sg = n === 'R' ? 1 : -1, u = ((ph + (n === 'R' ? 0.5 : 0)) % 1 + 1) % 1, lame = e.disarmed === n || e.clutch === 'arm' + n;
      let sw, el; // sw: the arm's swing (-2.9 reaching ahead past the head, -0.5 back beside the chest); el: the elbow's bend
      if (u < 0.35) { const k = ease(u / 0.35); sw = -0.5 - 2.4 * k; el = 1.0 - 0.7 * k; } // reach: lifted and swung forward, straightening
      else { const k = ease((u - 0.35) / 0.65); sw = -2.9 + 2.4 * k; el = 0.3 + Math.sin(k * Math.PI) * 1.2; push = Math.max(push, Math.sin(k * Math.PI)); } // plant and pull: the elbow bends as the body is dragged up
      if (lame) { arm(n, -0.7); B['fore.' + n].rotation.set(0, -sg * 1.9, 0); continue; } // a useless arm stays tucked to the wound
      arm(n, sw, sg * 0.25); B['fore.' + n].rotation.set(0, -sg * el, 0); B['hand.' + n].rotation.set(-0.3, 0, 0);
      const leg = n === 'L' ? 'R' : 'L', lk = u < 0.35 ? 0 : Math.sin((u - 0.35) / 0.65 * Math.PI); // the opposite knee comes up and out, then shoves
      B['thigh.' + leg].rotation.set(-0.35 * lk, 0, (leg === 'L' ? -1 : 1) * 0.5 * lk); B['shin.' + leg].rotation.set(0.25 + 1.1 * lk, 0, 0); B['foot.' + leg].rotation.set(0.4, 0, 0); }
    B.spine.rotation.set(0, Math.sin(ph * Math.PI * 2) * 0.18, Math.sin(ph * Math.PI * 2) * 0.1); B.chest.rotation.set(-0.15 * push, Math.sin(ph * Math.PI * 2) * 0.12, 0); // shoulders roll with each pull
    B.neck.rotation.set(-0.5, 0, 0); B.head.rotation.set(-0.6 + push * 0.15, Math.sin(ph * Math.PI) * 0.2, 0); // the head strains up toward you
    e.crawlPush = push; e.spdK = P2.crawlSpeed * (0.15 + 1.7 * push) * ck * ck; e.crawlRoll2 = Math.sin(ph * Math.PI * 2) * 0.1 * ck; } // it only moves on a pull
    if (keep) { const k = ck * ck * (3 - 2 * ck); for (const [n, q] of keep) { _bq.copy(B[n].quaternion); B[n].quaternion.copy(q).slerp(_bq, k); } } return; }
  if (e.limp) { const L = e.limp, s = Math.sin(gt * 6 + e.t); B['thigh.' + L].rotation.x *= 0.4; B['shin.' + L].rotation.x *= 0.3; B.hips.rotation.z += (L === 'L' ? -1 : 1) * Math.max(0, s) * 0.12; B.spine.rotation.z += (L === 'L' ? 1 : -1) * Math.max(0, s) * 0.1; } // the bad leg barely bends; he lurches over it
  if (e.disarmed && !(e.windT || 0)) { const A = e.disarmed; arm(A, 0.1); B['fore.' + A].rotation.set(0, 0, 0); B['hand.' + A].rotation.set(0, 0, 0); } // the useless arm hangs
  if (e.stagger > gt) { B.spine.rotation.x += 0.45; B.chest.rotation.x += 0.25; B.head.rotation.x += 0.5; for (const n of ['L', 'R']) { arm(n, 0.2); B['fore.' + n].rotation.x = -0.4; } } // doubled over, reeling
  if (e.grabT > gt) { const C = G.clips && G.clips.Forward_punch; if (C) clipSample(G, C, C.hit * (0.85 + Math.sin(gt * 9) * 0.1), false, _bv.copy(B.hips.position), 1); else for (const n of ['L', 'R']) { arm(n, -1.5); B['fore.' + n].rotation.set(-0.3, 0, 0); } } // a hand on you: the punch's own reach, held and shaking (a captured pose, never a T)
  if (e.chargeT > gt) { B.spine.rotation.x += 0.45; B.chest.rotation.y += 0.3; B.head.rotation.x -= 0.2; } } // shoulder down, charging
// a kill reaction: the model's Death clip plays for a moment (staggering, buckling), then the ragdoll takes the body from that pose
const DYING = [];
function brutalDeath(e, G, dir, force, how) { const B = CFG.brutal, C = G.clips && G.clips.Death; if (!C || how === 'head' || (e.shotF || 0) >= CFG.force.carve || Math.random() >= B.deathClip) return false;
  DYING.push({ e, G, dir, force, t: 0, dur: B.deathClipT * (0.8 + Math.random() * 0.4) }); return true; }
function updateDying(dt) { for (let i = DYING.length - 1; i >= 0; i--) { const d = DYING[i], G = d.G; d.t += dt; clipSample(G, G.clips.Death, d.t, false, G.B.hips.position, 1); G.B.hips.position.x = G.bh0.x; G.B.hips.position.z = G.bh0.z;
  if (G.sp) for (const n in G.sp) { const b = G.B[n], q = G.sp[n]; if (b) { b.rotation.x += q[0]; b.rotation.y += q[1]; } } foeReact(G, dt);
  if (d.t >= d.dur) { DYING.splice(i, 1); G.o.updateMatrixWorld(true); FOE.corpses.push(ragdoll(d.e, G, d.dir, d.force * 0.4)); } } }
// fight variety, run from the enemy update for each 3D enemy alive: sidestepping your aim, a shoulder charge from range, a grab close in
function brutalFight(e, dist, nx, nz, dt) { const B = CFG.brutal; if (!e.gb || e.crawl || e.stagger > gt || e.type === 'boss' || e.def.bomb) return;
  if (gt > (e.dodgeT || 0) && dist > 4 && !(e.chargeT > gt)) { camera.getWorldDirection(_bv2); _bv.copy(e.root.position).setY(e.root.position.y + 1.2).sub(camera.position); if (_bv.angleTo(_bv2) < B.dodgeAim && Math.random() < dt * B.dodgeRate) { const s = Math.random() < 0.5 ? 1 : -1; e.kb.x += -nz * s * B.dodgeSpeed; e.kb.z += nx * s * B.dodgeSpeed; e.dodgeT = gt + B.dodgeGap; } } // a quick sidestep out of your sights
  if (e.type === 'grunt' && !e.limp && gt > (e.chargeCd || 0) && dist > B.charge[0] && dist < B.charge[1] && Math.random() < dt * 0.5) { e.chargeT = gt + B.chargeT; e.chargeCd = gt + B.chargeGap; sfx.epain(); } // a run at you, head down
  if (e.chargeT > gt) { e.spdBoost = B.chargeSpeed; if (dist < 1.6) { e.chargeT = 0; hurt(e.def.melee * 1.3, e.root.position); player.vel.x += nx * B.chargeKnock; player.vel.z += nz * B.chargeKnock; shake = Math.max(shake, 0.5); sfx.punch(); } } else e.spdBoost = 1; // the shoulder hits: you are knocked back
  if (e.grabT > gt) { PLAYER_GRAB.t = gt + 0.1; if (tick(e, 'grab', 0.35)) { hurt(B.grabDmg, e.root.position); shake = Math.max(shake, 0.2); } } } // held: you can barely move and it hurts
function brutalTryGrab(e) { const B = CFG.brutal; if (!e.gb || e.type !== 'grunt' || e.disarmed || e.crawl || Math.random() >= B.grabChance) return false; e.grabT = gt + B.grabT; e.cd = B.grabT + 0.6; sfx.epain(); return true; } // instead of a punch: both hands on you
const PLAYER_GRAB = { t: 0 };
