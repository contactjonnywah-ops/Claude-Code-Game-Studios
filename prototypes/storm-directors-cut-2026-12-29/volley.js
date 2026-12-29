// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: fire from the sky =================
   Somebody shouts "Loose!" and a line of burning arrows goes up behind the hill. A red mark shows where each comes down. Keep moving, or put a ronin where the mark is. */
const shafts = [], RAINS = { 10:[7,17], 11:[], [HUND]:[24,44,64,84] }; let rains = 0, rained = -1;
function looses(n = 13) {
  const away3 = rng()*TAU, dir = [sin(away3),0,cos(away3)], v = mulv(P.v,.55); sound('roar',.8); sound('warn',1.1); say('Ronin: Loose!',1.4); if (P.hp > 0) buzz([20,40,20]); rains++;
  for (let i = 0; i < n; i++) { let p = null; for (let k = 0; k < 8 && !p; k++) { const a = rng()*TAU, r = i < 3 ? rng()*.7 : 1.5+rng()*6.5, q = add(add(P.p,v,i < 3 ? 1 : .5),[sin(a)*r,0,cos(a)*r]); q[1] = 0; if (wallAt(q[0],q[2]) > .35 && !shafts.some(s => len(sub(s.to,q)) < 1.1)) p = q; } if (!p) continue; const from = add(p,dir,-30); shafts.push({ to:p, from, t:-.25-i*.075, T:1.55, down:0 }); }
}
const shaftAt = (q, u) => { const p = mix3(q.from,q.to,u); p[1] = 14*4*u*(1-u)*.8+.03; return p; };
function rainOf(dt) {
  if (battle && battle.killed !== rained) { rained = battle.killed; if ((RAINS[at2] || []).includes(battle.killed) && P.hp > 0 && !scene) battle.rain = 1.6; }
  if (battle?.rain > 0 && !cam.film && !(truce > 0) && P.st !== 'glide' && (battle.rain -= dt) <= 0) looses();
  for (let i = shafts.length; i--;) { const q = shafts[i]; if (q.down) { q.down += dt; if (rng() < dt*(q.down < 3 ? 26 : 5)) bit(add(q.to,[some(.25)[0],.1,some(.25)[2]]),[some(.4)[0],1+rng()*1.6,some(.4)[2]],.4+rng()*.4,.02+rng()*.03,[1,.42,.10],1,-1); if (q.down > 6) shafts.splice(i,1); continue; }
    const was = q.t; q.t += dt; if (was < 0 && q.t >= 0) sound('draw',.35); if (q.t < 0) continue; const p = shaftAt(q,min(1,q.t/q.T)); if (rng() < dt*40) bit(p,add(some(.4),UP,.4),.35,.02+rng()*.03,[1,.5,.12],1,-1); if (q.t < q.T) continue; q.down = .001; strikes3(q); }
}
function strikes3(q) {
  const l0 = len(sub(q.to,P.p)); sound('stab',clamp(1.1-l0*.08,.2,1)); if (l0 < 14) sound('ka',.5); for (let k = 0; k < 7; k++) bit(add(q.to,UP,.1),[some(2.4)[0],1.5+rng()*3,some(2.4)[2]],.4+rng()*.3,.03+rng()*.04,[1,.5,.14],1); for (const k of kegs) if (len(sub(k.p,q.to)) < 1.1) ignites(k,.25); shake = max(shake,l0 < 5 ? .14 : 0);
  for (const f of GANG) { if (f.hp <= 0 || f.p[1] < -9 || ['gone','stuck','wait'].includes(f.st) || len(sub(f.p,q.to)) > .85) continue; if (shielded(f) && upWall(f) && rng() < .5) { sound('block'); continue; } f.hp -= 1; if (f.hp <= 0) { shotDead(f,[0,-1,0]); f.torch = 1e-3; const mine2 = f.loss; torch(.34,() => { const b2 = [...GANG,...fallen].find(z => z.loss === mine2 && z.b); return b2?.torch && b2.torch < 6 ? add(b2.b.p[PEL],UP,.1) : null; }); say('Burnt by his own side.',1.3); warm(.08); } else if (!f.free && !f.horse) Object.assign(f,{ st:'reel', t:0, guard:0, ft:null, v:[0,0,0] }); }
  if (l0 < .78 && P.hp > 0 && !(truce > 0) && !cam.film && !duel && P.p[1] < 1.5) { if (P.st === 'dodge' && P.t < safeFor()+.12) { inTime(); say('Close.',.7); } else if (P.block && P.guard < .5) { sparks(add(P.p,UP,1.9),[1,.8,.4],14,6); sound('parry'); inTime(1); chainUp('Deflect'); } else if (P.calm > .9) { hurt(1,[0,0,1]); sound('ouch'); } }
}
function drawRain() { for (const q of shafts) { if (q.down) { drawArrow(add(q.to,UP,.42),norm([(q.to[0]-q.from[0])*.02,-1,(q.to[2]-q.from[2])*.02])); continue; } const u = q.t/q.T; if (u > -.2) { const e = smooth(-.2,.6,u), F = frame([q.to[0],0,q.to[2]],[0,0,1],UP); on('stone',F,[0,.05,0],[.95*e,.02,.95*e],[.75,.08,.04],0,0,0,.35+.5*u*u); on('stone',F,[0,.06,0],[.95*max(0,u),.03,.95*max(0,u)],[.85,.14,.04],0,0,0,.5); } if (u < 0) continue; const p = shaftAt(q,u), d = norm(sub(shaftAt(q,min(1,u+.02)),shaftAt(q,u-.02))); drawArrow(p,d); on('ball',frame(p,d,UP),[0,0,.1],[.16,.16,.34],[1,.55,.16],0,0,0,1); } }

/* ---------- Once in a big battle the storm takes a side: a man who holds his steel up to the sky, and everybody next to him ---------- */
const BOLTS = { 10:[15], [HUND]:[25,60] }; function storms(dt) {
  if (!battle || P.hp <= 0 || scene) return; if (battle.killed !== battle.skies) { battle.skies = battle.killed; if ((BOLTS[at2] || []).includes(battle.killed)) battle.sky2 = 1; }
  if (battle.sky2 === 1) { if (cam.film || truce > 0) return; const near = q => alive().filter(o => len(sub(o.p,q.p)) < BLAST).length, f = alive().filter(q => { const l = len(sub(q.p,P.p)); return l > BLAST+1.5 && l < 17 && inView(q) && !q.horse && q.kind !== 'brute' && q.st !== 'attack' && !floored(q); }).sort((a,b) => near(b)-near(a))[0]; if (f) { battle.sky2 = { f, t:0 }; sound('warn'); say('Ronin: The sky! Look at the sky!',1.4); bySky(f); } return; }
  const q = battle.sky2; if (!q?.f) return; if (q.f.hp <= 0) { battle.sky2 = 1; return; } q.t += dt; if (!q.f.free) q.f.fear = max(q.f.fear || 0,.2); if (q.f.b && rng() < dt*60) sparks(add(q.f.b.p[TIP],some(.1)),[.75,.85,1],2,2); if (q.t < 1) return; battle.sky2 = 0; heaven(q.f.p); goesOff({ p:[...q.f.p], a:0 }); say('Struck by lightning.',2);
}
/* From low down, with the sky over him; the others hold their breath as long as it lasts */
function bySky(f) { if (!tune.cam_cut) return; const at = add(f.p,UP,1.9), back = atan2(P.p[0]-f.p[0],P.p[2]-f.p[2]); let best = null; for (const r of [6.5,5]) for (const a of [.5,-.5,1,-1,1.6,-1.6,2.4,-2.4]) { const e = add(f.p,[sin(back+a)*r,.55,cos(back+a)*r]); e[1] += max(0,.35-sight(e).d); const w = [cos(back+a),0,-sin(back+a)]; if (!best && ![-1.1,-.5,0,.5,1.1].some(k => veiled(e,add(at,w,k)) || [.2,.45,.7].some(u => sight(mix3(e,add(add(f.p,UP,1),w,k),u)).d < .08)) && !GANG.some(o => o !== f && o.hp > 0 && len(sub(o.p,e)) < 1.6)) best = e; } if (!best) return; cam.cutAt = clock; truce = max(truce,2.6); cam.film = { f, t:0, wait:0, T:2.5, fixed:true, eye:best, at, mid:[...at], look:1, roll:.05, wide:tall() ? .95 : .82, turn:0, near2:0, fresh:true }; }
