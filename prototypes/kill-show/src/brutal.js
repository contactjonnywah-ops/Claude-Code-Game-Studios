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
  if (kind === 'gash') { blob(64, 64, 52, 40, '#4a0404'); blob(64, 64, 40, 28, '#7a1010'); g.fillStyle = '#e8dcc4'; for (let k = -2; k <= 2; k++) { g.fillRect(30, 56 + k * 11, 68, 4); } blob(64, 64, 16, 10, '#2a0000'); } // torn flesh, ribs showing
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
  if (!e.crawl && !e.crawlRoll && (e.dmg || 0) >= e.def.hp * B.crawlAt) { e.crawlRoll = true; if (Math.random() < B.crawlChance) { e.crawl = true; e.spdK = Math.min(e.spdK || 1, B.crawlSpeed); e.clutch = rg === 'torso' || rg === 'head' ? 'chest' : rg; } } } // nearly dead: down on the floor, crawling
const _bv = new T.Vector3(), _bv2 = new T.Vector3();
function brutalStump(pb, at, dir, limb, e) { const r = (limb === 'head' ? 0.09 : /leg/.test(limb) ? 0.1 : 0.065) * e.scale, m = new T.Mesh(new T.CircleGeometry(r, 16), brutalTex('stump')); m.position.copy(at); m.lookAt(_bv.copy(at).add(dir)); scene.add(m); pb.attach(m); } // the severed end: meat round a bone
function brutalPose(e, G) { const B = G.B, P = CFG.brutal; if (!B) return; const dn = e.def.armDown ?? 1.25, arm = (n, x, y = 0) => B['upper.' + n].rotation.set(x, y, (n === 'L' ? 1 : -1) * dn); // the models rest in a T-pose: an arm is lowered first, then swung
  if (e.crawl) { const ph = gt * 3.2 + e.t, s = Math.sin(ph), reach = e.clutch === 'armL' ? 'R' : e.clutch === 'armR' ? 'L' : s > 0 ? 'L' : 'R', hold = reach === 'L' ? 'R' : 'L'; // on his belly: one arm drags him on, the other clutches the wound
    for (const n of ['L', 'R']) { B['thigh.' + n].rotation.set(0.15 + Math.sin(ph + (n === 'L' ? 0 : 3)) * 0.12, 0, 0); B['shin.' + n].rotation.set(0.3, 0, 0); }
    arm(reach, -2.6 + Math.sin(ph * 2) * 0.35); B['fore.' + reach].rotation.set(-0.2 - Math.max(0, Math.sin(ph * 2)) * 0.6, 0, 0);
    arm(hold, -0.6); B['fore.' + hold].rotation.set(0, (hold === 'L' ? 1 : -1) * 2, 0); B.head.rotation.set(-0.9, Math.sin(ph * 0.5) * 0.3, 0); B.neck.rotation.set(-0.4, 0, 0); return; }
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
