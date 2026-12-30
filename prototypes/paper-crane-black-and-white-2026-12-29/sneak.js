// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Paper Crane: going unseen =================
   A man who expects nobody looks one way, and hears what runs. Low and slow he can be reached from behind, and what follows is no fight.
   `away` on a man in WAY makes him one of these; `looks` makes him look round now and then, `sits` lets him sit, `face` is what he looks at. */
const quietNow = () => tale && at2 < ROAD && P.st === 'ground' && P.hp > 0 && (!P.bare || step2().slow) && !P.horse && !duel && ![E,...GANG].some(f => f.hp > 0 && f.p[1] > -9 && !['wait','home','gone','held'].includes(f.st));
const toHim = f => abs(wrap(atan2(P.p[0]-f.p[0],P.p[2]-f.p[2])-f.yaw));
const unaware = f => tale && f.st === 'wait' && !f.hide && f.hp > 0 && (P.st === 'climb' || (f.away ? !(f.sus >= 1) : P.sneak && toHim(f) > 1.6));
const quietly = () => { let b = null, s = 2.1; for (const f of GANG) if (unaware(f) && toHim(f) > 1.2) { const l = flat(sub(f.p,P.p)); if (l < s) { s = l; b = f; } } return b; };
/* metres from which he sees and hears him, and how soon he is sure */
const SEES = { sneak:5.5, walk:12, cone:1.05 }, HEARS = { walk:4.2, run:9 };
function watched(dt) {
  if (took('sneak',.3)) P.sneak = !P.sneak && quietNow(); if (P.sneak && !quietNow()) P.sneak = false;
  if (!tale || scene) return; const shown9 = litUp(P.p); for (const f of GANG) { if (!f.away || f.st !== 'wait' || f.hp <= 0) continue; f.y0 ??= f.yaw; f.sus ??= 0; const dim = lerp(.72,1.2,shown9)*(1-.35*(DEMO.dust || 0)) /* blown dust hides him too */, l = flat(sub(f.p,P.p)), high = abs(H(f.p[0],f.p[2])-H(P.p[0],P.p[2]))/SIZE;
    const look2 = f.stirred > 0 || f.looks && (clock+f.k*2.3)%7.5 > 5.4; f.stirred = max(0,(f.stirred || 0)-dt); f.yaw += clamp(wrap((f.stirred > 0 && f.heed != null ? f.heed : f.y0+(look2 ? 2.3 : 0))-f.yaw),-2.6*dt,2.6*dt);
    const seen2 = !hidden9(f.p,P.p) && P.st !== 'climb' && high < 3 && toHim(f) < SEES.cone && l < (P.sneak ? SEES.sneak : SEES.walk)*dim, heard = P.st !== 'climb' && !P.sneak && P.speed > .8 && l < (P.speed > 5.4 ? HEARS.run : HEARS.walk); const was = f.sus; if (!f.uneasy && !P.exec && (f.eyes9 = (f.eyes9 ?? 1)-dt) < 0) { f.eyes9 = .4; const b = [...GANG,...fallen].find(q => q !== f && q.hp <= 0 && q.st !== 'gone' && q.p[1] > -9 && flat(sub(q.p,f.p)) < 8 && abs(wrap(atan2(q.p[0]-f.p[0],q.p[2]-f.p[2])-f.yaw)) < SEES.cone && !hidden9(f.p,q.p)); f.saw9 = b ? (f.saw9 || 0)+1 : 0; if (f.saw9 > 5) { /* two seconds until he takes it in */ f.uneasy = true; f.sits = 0; f.y0 = atan2(b.p[0]-f.p[0],b.p[2]-f.p[2]); f.sus = max(f.sus,.45); cry('dread',f,.7); } } /* he sees a dead man: he gets up, and does not calm down again */
    f.sus = clamp(f.sus+dt*(seen2 ? (P.sneak ? .75 : 1.5)*(1+max(0,1-l/4)*2) : heard ? P.speed > 5.4 ? 1.5 : .55 : -.4),f.uneasy ? min(was,.35) : 0,1); if (was < .35 && f.sus >= .35) { sound('tick',.7); f.sits = 0; f.heed = f.yaw+wrap(atan2(P.p[0]-f.p[0],P.p[2]-f.p[2])-f.yaw)*.6; f.stirred = 1.8; } /* he turns his head: something was there */
    if (f.sus >= 1) { let two = false; for (const q of GANG) if (q.away && q.st === 'wait' && q.hp > 0 && (q === f || len(sub(q.p,f.p)) < 9)) { q.away = 0; q.sits = 0; POSTS[q.post].near = 16; if (q !== f) { settle(q); two = true; } } if (two) settle(f); /* alone he wants his duel */ P.sneak = false; cry('kiai',f,1); }
  }
}
/* ---------- What follows ----------
   Rows of the hero: when, height of the hips, lean, twist, left hand, right hand, blade. Of the other: when, height of the hips, lean, tilt, left hand, right hand. All in the hero's own space: he stands D behind him. */
const EXEC = {
  /* a hand over his mouth, through the back, to his knees, and the head */
  back:{ D:.60, T:2.75, kill:1.80, cut:'head', hold:[.50,.60], plan:[['back',.42],['low',.24],['over',.34]],
    him:[[0,.88,.12,0, .16,1.34,.30, -.34,1.12,-.22, .10,.05,1],[.24,.90,.06,-.25, .03,1.50,.70, -.33,1.10,-.30, .16,.10,1],[.44,.86,.24,.25, .02,1.49,.68, -.09,1.17,.20, .04,.05,1],[1.00,.86,.20,.32, .02,1.46,.64, -.08,1.23,.18, .02,.12,1],[1.24,.90,.05,-.3, .12,1.30,.62, -.34,1.12,-.28, .10,.02,1],[1.62,.84,.10,.85, .30,1.30,.12, .20,1.36,.10, .92,.36,-.25],[1.80,.80,.22,-.35, .10,1.10,.36, -.30,1.10,.55, -.25,-.05,1],[1.98,.80,.20,-.8, .16,1.02,.22, -.56,1.02,.22, -.95,-.12,.15],[2.75,.86,.10,-.5, .20,1.0,.16, -.50,.96,.16, -.55,-.70,.45]],
    he:[[0,.88,.05,0, .24,.95,.16, -.24,.95,.16],[.24,.88,-.18,0, .08,1.45,.20, -.08,1.42,.20],[.44,.85,-.34,0, .16,1.25,.36, -.18,1.22,.36],[1.00,.80,-.20,.05, .05,1.14,.30, -.05,1.18,.32],[1.24,.70,.20,.05, .06,1.02,.24, -.06,1.0,.24],[1.58,.41,.16,0, .10,.62,.22, -.12,.60,.22],[2.75,.41,.16,0, .10,.62,.22, -.12,.60,.22]],
    does:[[.02,s => { sound('step',.5); }],[.22,s => { sound('grab',1); cry('hurt',s.f,.5); }],[.42,s => { sound('thud',.9); sound('sever',.6); s.spurt(1.16,.16,[0,.30,1],300,5.2,.32); shake = max(shake,.18); buzz([30,20,60]); }],[.50,s => sound('gong',.8)],[1.02,s => { sound('pull'); s.spurt(1.10,.14,[0,.12,1],160,3.4,.4); s.spurt(1.14,-.12,[.3,.2,-1],110,2.6,.5); buzz(24); }],[1.50,s => sound('thud',.7)],[1.72,s => { sound('swing2',1); cry2('kiai'); }]] },
  /* the head pulled back, the edge across the throat */
  throat:{ D:.46, T:2.35, kill:1.42, cut:'none', hold:[.60,.71], plan:[['back',.60],['close',.40]],
    him:[[0,.88,.12,0, .16,1.34,.30, -.34,1.12,.10, .30,.30,.9],[.26,.92,.0,-.1, .02,1.60,.56, -.34,1.40,.66, .97,.08,-.10],[.44,.92,-.06,.1, .02,1.63,.52, -.26,1.41,.70, .99,.04,-.14],[.60,.90,-.06,-.45, .02,1.63,.50, -.62,1.36,.44, .80,.10,.55],[1.10,.90,.0,-.5, .03,1.56,.50, -.62,1.20,.30, .10,-.35,.9],[1.42,.90,.10,-.2, .16,1.30,.62, -.52,1.0,.16, -.30,-.55,.75],[2.35,.90,.08,-.2, .24,1.0,.14, -.50,.94,.10, -.35,-.70,.6]],
    he:[[0,.88,.05,0, .24,.95,.16, -.24,.95,.16],[.26,.88,-.22,0, .10,1.46,.14, -.12,1.40,.20],[.60,.87,-.36,.05, .14,1.36,.26, -.16,1.34,.28],[1.10,.80,-.26,.10, .05,1.42,.12, -.05,1.40,.13],[1.42,.66,.05,.12, .04,1.36,.12, -.05,1.34,.13],[2.35,.5,.3,.1, .04,1.1,.12, -.05,1.1,.13]],
    does:[[.22,s => { sound('grab',1); cry('hurt',s.f,.4); }],[.50,s => { sound('sever',.8); s.spurt(1.40,.12,[-.25,.55,1],480,6.0,.42); shake = max(shake,.12); buzz([20,20,50]); }],[.60,s => sound('gong',.8)],[.86,s => { s.spurt(1.38,.12,[.15,.40,1],240,4.2,.45); }],[1.12,s => { s.spurt(1.34,.12,[0,.2,1],150,2.8,.5); }]] },
  /* off his feet, on to his knees, and down through the shoulder */
  down:{ D:.52, T:2.7, kill:1.62, cut:'none', hold:[.80,.91], plan:[['low',.62],['high',.38]],
    him:[[0,.88,.12,0, .16,1.34,.30, -.34,1.12,-.10, .10,.3,.9],[.22,.86,-.05,0, .16,1.42,.50, -.30,1.25,.10, .2,.6,.7],[.52,.94,-.10,0, .07,1.86,.30, -.07,1.90,.28, .03,-.98,.18],[.62,.96,-.12,0, .07,1.92,.26, -.07,1.96,.24, .03,-.98,.20],[.76,.70,.42,0, .08,1.22,.50, -.06,1.26,.48, .02,-.99,.10],[1.20,.68,.44,.15, .08,1.18,.50, -.06,1.22,.48, .05,-.99,.08],[1.52,.84,.14,.2, .10,1.56,.42, -.08,1.60,.38, .02,-.98,.14],[1.75,.90,.06,-.3, .16,1.36,.40, -.40,1.20,.20, -.45,-.55,.7],[2.7,.90,.08,-.3, .22,1.0,.14, -.50,.94,.10, -.4,-.70,.55]],
    he:[[0,.88,.05,0, .24,.95,.16, -.24,.95,.16],[.22,.70,-.25,0, .34,1.2,.30, -.34,1.2,.30],[.50,.41,.02,0, .30,.62,.30, -.30,.60,.30],[.76,.36,.34,0, .28,.50,.34, -.28,.50,.34],[1.20,.38,.10,.06, .10,.92,.20, -.10,.94,.20],[1.62,.40,-.05,.05, .16,.72,.24, -.18,.70,.24],[2.7,.40,.2,0, .16,.6,.24, -.18,.6,.24]],
    does:[[.12,s => { sound('thud',.9); cry('hurt',s.f,.8); }],[.46,s => sound('thud',.8)],[.66,s => { sound('swing2',1); cry2('kiai'); }],[.74,s => { sound('sever',1); sound('thud',1); s.spurt(1.00,-.02,[.15,1,.25],420,5.4,.28); shake = max(shake,.26); buzz([40,20,70]); }],[.80,s => sound('gong',.8)],[1.20,s => { sound('sever',.4); s.spurt(1.00,0,[-.2,1,.3],140,3.4,.4); }],[1.46,s => { sound('pull'); s.spurt(1.00,0,[.1,1,.1],300,4.8,.25); buzz(24); }]] },
};
const EXECS = ['back','throat','down']; let nthExec = 0;
const between2 = (rows,t) => { let i = 1; while (i < rows.length-1 && rows[i][0] < t) i++; const a = rows[i-1], b = rows[i], u = smooth(a[0],b[0],t); return a.map((v,k) => lerp(v,b[k],u)); };
/* Strike, behind somebody who knows nothing */
function creeps(early) {
  if (P.st !== 'ground' || !['sword'].includes(arm)) return false; const f = quietly(); if (!f || !took('attack',early)) return false; if (duel) endDuel(); const d = sub(f.p,P.p), way2 = atan2(d[0],d[2]), k = f.sits ? 'throat' : EXECS[nthExec++%3], e = EXEC[k];
  Object.assign(f,{ st:'held', t:0, guard:0, grit:0, hp:1, v:[0,0,0], away:0, ft:null, tone:null }); P.yaw = way2; P.v = [0,0,0]; P.sneak = P.sheathed = P.weak = P.block = false; P.putting = 0; go('exec'); lock = false; queue = []; word = null; say('',0);
  P.exec = { k, e, f, t:0, n:0, slow:1, way:way2, from:[...P.p], y0:f.yaw, red:false, spurt:(y,z,v,n,sp,w) => { if (!f.lost) dropArm(f); const c = [sin(P.exec.way),0,cos(P.exec.way)], s = [c[2],0,-c[0]]; spray(add(add(f.p,UP,y),c,z),norm(add(add(mulv(c,v[2]),s,v[0]),UP,v[1])),n*tune.blood|0,sp,w); stain(add(f.p,c,.5+rng()*.6),UP,.16+rng()*.18); P.gore = min(1,(P.gore || 0)+.12); f.soak = min(1,(f.soak || 0)+.25); } };
  if (tune.cam_cut) { cam.cutAt = clock; cam.film = { f, t:0, wait:0, T:e.T+1.0, plan:e.plan, k:0, until:e.plan[0][1]*(e.T+1.0) }; } DEMO.hush?.(true,e.T+1.2); return true;
}
function executes(dt) {
  const s = P.exec; if (!s) return; const { e, f } = s; if (P.st !== 'exec' || P.hp <= 0) { P.exec = null; epic = min(epic,.12); return; } s.t += dt; P.calm = 0; truce = QUIET; epic = max(epic,.6); s.red = s.t > e.hold[0] && s.t < e.hold[1]; s.slow = s.red ? .105 : s.t < e.hold[0] ? .9 : s.t > e.kill && s.t < e.kill+.16 ? .22 : .85;
  while (s.n < e.does.length && s.t > e.does[s.n][0]) e.does[s.n++][1](s); const c = [sin(s.way),0,cos(s.way)], u = smooth(0,.24,s.t); P.v = [0,0,0]; P.yaw = s.way; const to = add(f.p,c,-e.D); P.p = [lerp(s.from[0],to[0],u),P.p[1],lerp(s.from[2],to[2],u)]; P.tired = false;
  if (f.st === 'held') { f.t = 0; f.v = [0,0,0]; f.yaw = s.y0+wrap(s.way-s.y0)*u; }
  if (s.t > e.kill && !s.done) { s.done = true; const film = cam.film, side = [c[2],0,-c[0]]; f.must2 = e.cut; slay(f,mulv(c,e.cut === 'head' ? .6 : .35),norm(add(mulv(side,-1),UP,.1)),{ shape:'side' },'exec',true); f.must2 = null; if (battle && !battle.open && battle.list.length > 3) battle.list.pop(); /* one who is never called */ if (film) cam.film = film; soon = null; const mate = GANG.find(q => q !== f && q.away && q.st === 'wait' && q.hp > 0); if (mate) { mate.stirred = 2.6; mate.heed = null; } }
  if (s.t > e.T) { P.exec = null; epic = min(epic,.12); go('ground'); P.idle = 0; }
}
function execHim(g) { const r = between2(P.exec.e.him,P.exec.t); g.hip = [0,r[1],0]; g.lean = r[2]; g.twist = r[3]; g.pel = r[3]*.4; g.tip = 0; g.hL = r.slice(4,7); g.hR = r.slice(7,10); g.sw = norm(r.slice(10,13)); g.fL = [.18,SOLE,.24]; g.fR = [-.18,SOLE,-.30]; g.pL = g.pR = 0; P.loose = false; }
function heldPose(f, g) { const s = P.exec; if (!s || s.f !== f) return; const r = between2(s.e.he,s.t), v = 1-smooth(.42,.80,r[1]), k = sin(clock*31)*.018*(s.t > .2 ? 1 : 0); g.hip = [k,r[1],0]; g.lean = r[2]; g.tip = r[3]+k; g.twist = k*2; g.hL = r.slice(4,7); g.hR = r.slice(7,10); g.fL = [.16,.06,lerp(.06,-.34,v)]; g.fR = [-.14,.06,lerp(-.10,-.38,v)]; }
/* Sitting on a log by the fire, the blade over his knees */
const seated = (f,g) => { if (f.sits && f.st === 'wait') Object.assign(g,{ hip:[0,.46,-.06], lean:.30+.02*sin(clock*1.3), twist:0, tip:0, fL:[.20,.07,.42], fR:[-.20,.07,.40], hL:[.20,.62,.34], hR:[-.16,.60,.36], sw:[.96,.06,.20] }); };
/* Low: knees bent, a hand on the hilt */
function crouched(g) { P.low = lerp(P.low || 0,P.sneak && P.st === 'ground' ? 1 : 0,.16); const u = P.low; if (u < .01) return; g.hip[1] -= .25*u; g.hip[2] = (g.hip[2] || 0)-.06*u; g.lean += .46*u; g.nod = (g.nod || 0)-.10*u; g.hL = mix3(g.hL,[.24,.62,.36],u*.8); if (P.sheathed) g.hR = mix3(g.hR,[.02,.66,.34],u*.85); else { g.hR = mix3(g.hR,[-.36,.62,-.02],u*.8); g.sw = norm(mix3(g.sw,[-.35,-.05,-.92],u)); } }
/* What he has noticed so far, over his head; and who can be taken */
function noticesOver(X, seen, W) {
  if (P.low > .02) { const g = X.createRadialGradient(W/2,innerHeight*.55,min(W,innerHeight)*.42,W/2,innerHeight*.55,max(W,innerHeight)*.72); g.addColorStop(0,'rgba(8,8,14,0)'); g.addColorStop(1,`rgba(8,8,14,${.55*P.low})`); X.fillStyle = g; X.fillRect(0,0,W,innerHeight); }
  if (mode !== 'story') return; /* the others read it from how he stands */ const him = P.st === 'ground' && quietly(); for (const f of GANG) if (f.away && f.st === 'wait' && f.hp > 0 && len(sub(f.p,P.p)) < 22) { const p = seen(add(f.p,UP,f.sits ? 1.55 : 2.05)); if (!p) continue; if (f === him) { for (const e of [-1,1]) Ink.brush(X,p[0]+e*11,p[1]-12,p[0],p[1]+2,6,e+3,Ink.SHU); continue; } if (f.sus > .02) { X.lineWidth = 6; X.strokeStyle = 'rgba(18,14,12,.5)'; X.beginPath(); X.arc(p[0],p[1],11,0,TAU); X.stroke(); Ink.enso(X,p[0],p[1],11,5,f.sus,2,f.sus > .6 ? Ink.SHU : Ink.BONE,-PI/2); } }
}
