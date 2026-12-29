// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: how a man dies =================
   The same sixteen points and muscles as in the grey room. New here: a dying body stays braced while it goes down, so it topples about its feet, full length, and only goes limp when it hits the ground.
   And a blade that has gone through him stays in the hole: the falling body carries the blade, and the hero's hands go with it. */
const WAYS = { head:['knees','arch','reel'], arm:['spin','reel','lunge'], stab:['reel','arch','lunge'], up:['hurl','arch','reel'], over:['knees','reel','arch'], side:['spin','reel','lunge','knees'] }, trial = { way:null }; let wayWas = '';
/* q: what is known of the blow. Never the same end twice in a row */
function wayOf(f, blunt, cut, stab, shape, great) {
  if (trial.way) return trial.way; if (blunt) return 'thrown'; if (cut === 'waist') return 'waist'; if (cut?.startsWith('leg')) return 'leg'; const all = WAYS[cut === 'head' ? 'head' : cut ? 'arm' : stab ? 'stab' : shape === 'up' && !great ? 'over' : shape] || WAYS.side, set = all.filter(q => q !== wayWas); return wayWas = set[rng()*set.length|0];
}
const GOES = { back:{ hip:[0,.84,0], lean:-.34, twist:.15, tip:0, hL:[.64,1.22,-.04], hR:[-.56,1.46,-.16], sw:[0,0,1], fL:[.16,.06,.20], fR:[-.13,.06,-.06] }, front:{ hip:[0,.84,0], lean:.12, twist:-.12, tip:0, hL:[.30,.74,-.26], hR:[-.42,1.30,.34], sw:[0,0,1], fL:[.12,.06,.02], fR:[-.13,.06,-.20] }, flat:{ hip:[0,.84,0], lean:-.10, twist:.3, tip:.18, hL:[.60,1.05,.10], hR:[-.34,1.62,.05], sw:[0,0,1], fL:[.13,.06,.10], fR:[-.12,.06,-.08] }, knees:{ hip:[0,.47,0], lean:.10, twist:.1, tip:0, hL:[.30,.60,-.06], hR:[-.32,.86,.22], sw:[0,0,1], fL:[.13,.07,-.42], fR:[-.13,.07,-.40] } };
const facing = f => [sin(f.yaw),0,cos(f.yaw)], WHOLE = [...Array(15).keys()], ARMLESS = WHOLE.filter(i => i < 5 || i > 8), middle = (p,set = WHOLE) => { const c = [0,0,0]; for (const i of set) for (const k of [0,1,2]) c[k] += p[i][k]/set.length; return c; };
/* The shape he keeps while he falls. k: how firmly */
function brace(f, go, k = 16) { const B = f.b, S = sizeOf(f), z = S.stand/.86, c = middle(B.p), from = B.p.map(q => sub(q,c)); let to = from; if (go) { const g = { ...GOES[go] }; for (const e of ['hip','hL','hR','fL','fR']) g[e] = mulv(g[e],z); const w = wanted(S,g,frame([0,0,0],facing(f)),0), m = middle(w); to = w.map(q => sub(q,m)); } B.hold = { from, to, k, t:0, down:0, vy:0, R:[[1,0,0],[0,1,0],[0,0,1]] }; }
/* Pulls the points towards that shape, wherever it has turned to. It moves nothing as a whole: only the ground and his weight do that (rotation after Mueller and others, 2016) */
function stiffen(f, S, dt) {
  const B = f.b, h = B.hold, p = B.p; h.t += dt; const low = min(p[CHE][1],p[PEL][1]) < S.floor+S.r+.05 || h.t > .3 && len(B.v[CHE]) < .9; /* down, or propped up on a stiff arm */ h.vy = min(h.vy,B.v[CHE][1]); if (low && !h.down) { h.down = h.t; landed(f,-h.vy); }
  const k = h.k*(h.down ? 1-smooth(0,.28,h.t-h.down) : 1); if (k <= .01 || h.t > 3) { B.hold = h.down ? null : B.hold; if (h.t > 3) B.hold = null; return; }
  const set = f.st === 'stuck' ? ARMLESS : WHOLE /* his hands are busy: they count for nothing here, or he would push himself along */, u = smooth(0,.24,h.t), q0 = h.from.map((a,i) => mix3(a,h.to[i],u)), m = middle(q0,set), q = q0.map(a => sub(a,m)), c = middle(p,set), A = [[0,0,0],[0,0,0],[0,0,0]]; for (const i of set) { const d = sub(p[i],c); for (const j of [0,1,2]) for (const e of [0,1,2]) A[j][e] += d[e]*q[i][j]; }
  for (let n = 0; n < 3; n++) { const R = h.R; let w = [0,0,0], s = 1e-6; for (const j of [0,1,2]) { w = add(w,cross(R[j],A[j])); s += dot(R[j],A[j]); } w = mulv(w,1/abs(s)); const a = len(w); if (a < 1e-6) break; const x = mulv(w,1/a), C = cos(a), Z = sin(a); h.R = R.map(v => add(add(mulv(v,C),cross(x,v),Z),x,dot(x,v)*(1-C))); }
  const e = 1-exp(-dt*k*4), [X2,Y2,Z2] = h.R; for (const i of set) { const g = add(add(add(c,X2,q[i][0]),Y2,q[i][1]),Z2,q[i][2]); for (const j of [0,1,2]) p[i][j] += (g[j]-p[i][j])*e; }
}
/* The whole length of him comes down */
function landed(f, v) { f.fell = true; if (f.over) return; if (v < 1.2) return; const B = f.b, k = min(1,v/6); sound('thud',.8+k*.8); if (len(sub(B.p[PEL],P.p)) < 5) shake = max(shake,.10*k); for (let i = 0; i < 12*k; i++) bit(B.p[[PEL,CHE,HEA][i%3]],[(rng()-.5)*3,.6+rng()*1.6,(rng()-.5)*3],.6,.08,[.74,.73,.70]); if (f.hp <= 0) spill(B.p[CHE],[0,1.6,0],14*k,1.6,.8); for (let i = 0; i < 15; i++) B.v[i] = add(B.v[i],UP,v*(i === HEA || i > 4 ? .26 : .16)); }
/* Over he goes, about his feet or his knees */
function topple(f, dir, w, go, k = 16) { const B = f.b, p = B.p, S = sizeOf(f), kneel = p[PEL][1] < S.floor+S.stand*.68, [a,b] = kneel ? [KNL,KNR] : [FTL,FTR], o = mix3(p[a],p[b],.5), ax = cross(UP,norm([dir[0],0,dir[2]])), on2 = f.v ? mulv(f.v,.5) : [0,0,0]; hatOff(f,mulv(dir,1.2)); dropArm(f); f.tone = null; f.ft = null; f.st = 'down'; f.t = 0; f.free = true; f.guard = 0; f.due = 9; f.fell = false; B.rest = 0; B.limp.fill(0); B.v = p.map((q,i) => add(add(mulv(B.v[i],.3),on2),cross(mulv(ax,w),sub(q,o)))); brace(f,kneel ? 'knees' : go,k); f.prop = (go === 'front' || kneel) && f.hp <= 0 && rng() < .65 ? hand9(f,ax) : null; }

/* On his feet, but already dead */
function fade(f, S, dt) {
  const q = f.loss, u = min(1,f.t/f.last), first = !q.go; f.soak = min(1,f.soak+dt*.9); const z = facing(f), side = [z[2],0,-z[0]]; if (first) { q.e = rng() < .5 ? 1 : -1; f.ft = null; const past = add(mulv(q.n,-1),[q.n[2],0,-q.n[0]],q.e*.95); q.go = norm(q.way === 'lunge' ? past : q.way === 'spin' ? add(q.n,[q.d[0],0,q.d[2]],.8) : add(q.n,[q.n[2],0,-q.n[0]],q.e*.3)); if (['reel','lunge'].includes(q.way)) f.v = mulv(q.go,q.way === 'reel' ? 2.5 : 1.5); }
  if (q.edge) return toEdge(f,q,S,dt);
  const done = (dir,w,go) => { if (f === E) f.p = add(f.p,f.v,dt); topple(f,dir,w,go); return .8; }; let m = .8;
  if (q.way === 'reel' || q.way === 'lunge') { /* he is driven back, or comes on past you, catching himself again and again, each time worse */
    const s = (q.way === 'reel' ? 2.1 : 1.9)*(1+.35*sin(f.t*9))*(1-.25*u), e = 1-exp(-dt*3.5); f.v[0] += (q.go[0]*s-f.v[0])*e; f.v[2] += (q.go[2]*s-f.v[2])*e; if (q.way === 'lunge') f.yaw += wrap(atan2(q.go[0],q.go[2])-f.yaw)*(1-exp(-dt*7)); f.tone = [1-u*.30,1-u*.25,.7]; if (!balance(f,dt,S,1-u*.45) && f.t > .25 || u >= 1) return done(flat(f.v) > .4 ? f.v : q.go,1.0+flat(f.v)*.45,q.way === 'reel' ? 'back' : 'front'); m = .82; }
  else if (q.way === 'spin') { /* the cut turns him right round on his feet */ f.yaw += (q.d[0]*q.n[2]-q.d[2]*q.n[0] > 0 ? 1 : -1)*dt*(12.5*(1-u)+2.5); f.v = mulv(q.go,1.5*(1-u*.5)); f.tone = [1-u*.2,1-u*.2,.75]; if (u >= 1) return done(q.go,1.7,dot(z,q.go) > .3 ? 'front' : dot(z,q.go) < -.3 ? 'back' : 'flat'); }
  else if (q.way === 'arch') { /* he goes up on his toes, stiff, his arms come open */ f.v = mulv(f.v,exp(-dt*7)); f.tone = [1,1,.85]; if (u >= 1) return done(add(mulv(z,-1),side,q.e*.45),.9,'back'); m = .92; }
  else { /* to his knees, and from there on his face or his side */ f.v = mulv(f.v,exp(-dt*6)); f.tone = [1,1-u*.2,.75]; if (u >= 1) return done(add(z,side,q.e*(q.big ? .15 : .6)),2.4); }
  if (f === E) f.p = inside(add(f.p,f.v,dt)); return m;
}
function dyingPose(f, g) {
  const q = f.loss, w = q.at, t = f.t, u = min(1,t/f.last), e = q.e || 1, z = sizeOf(f).stand/.86, hurt = () => { g.hL = [w[0]/z+.03,g.hip[1]+w[1]/z-.02,w[2]/z+.05]; };
  if (q.way === 'knees') { const v = smooth(.05,.42,t), y = lerp(.80,.41,v), up2 = smooth(.45,.75,t)*(1-smooth(.8,1,u)); g.hip = [sin(t*5)*.03,y,-.02*v]; g.fL = [.13,.07,lerp(-.12,-.36,v)]; g.fR = [-.13,.07,lerp(.16,-.30,v)]; hurt(); g.lean = lerp(.34,.10,v)-.34*up2; g.tip = sin(t*4)*.09; g.twist = .2*sin(t*2.6); g.hR = [-.30,lerp(1,.80,v),.34]; g.sw = [-.12,-1,.12]; }
  else if (q.way === 'arch') { const v = smooth(0,.16,t), h = sin(t*41)*.012; g.hip = [h,.80+.06*v,.10*v]; g.lean = -.46*v+h*2; g.tip = .10*e*smooth(.5,1,u); g.twist = .1*e; g.hL = [.40+.16*v,.92+.12*v+h,-.12*v]; g.hR = [-.40-.16*v,.90+.10*v-h,-.12*v]; g.sw = [-.3,-.7,.3]; g.fL = [.14,.05+.05*v,.02]; g.fR = [-.13,.05+.05*v,-.10]; }
  else if (q.way === 'spin') { g.hip = [0,.82,0]; g.lean = -.16; g.tip = .14*e; const o = smooth(0,.15,t); g.hL = [.30+.36*o,.95+.30*o,0]; g.hR = [-.30-.36*o,.90+.35*o,.02]; g.sw = [-.8,.3,.2]; g.fL = [.15,.06,.10]; g.fR = [-.12,.06+.06*abs(sin(t*12)),-.12]; }
  else if (q.way === 'lunge') { g.lean += .30; hurt(); g.hR = [-.24,1.28+.12*sin(t*7),.42]; g.sw = [.1,.55-.9*u,.8]; g.tip += .10*sin(t*8); }
  else if (f.torch) { const k = clock*9; g.hip = [0,.84+abs(sin(k*.7))*.03,0]; g.lean = .16+.14*sin(k*.5); g.twist = .3*sin(k*.6); g.hR = [-.42+.12*sin(k*1.3),1.55+.22*sin(k),.16+.2*cos(k*.9)]; g.hL = [.42+.12*cos(k*1.1),1.50+.22*cos(k*1.2),.16+.2*sin(k)]; g.sw = [-.5,.7,.3]; g.fL = [.14,.07+.12*max(0,sin(k)),.30*cos(k)]; g.fR = [-.14,.07+.12*max(0,-sin(k)),-.30*cos(k)]; }
  else if (f.slam) slump(f,g,hurt);
  else { g.lean -= .20; if (e > 0) hurt(); g.tip += .16*sin(t*9+e); g.twist += .28*sin(t*6.5); }
  return true;
}
/* From the moment the blood comes */
function throwDown(f, q, p) {
  f.last = { reel:.95, lunge:1.15, spin:.60, arch:.62, knees:1.15, over:1.4, wall:1.4 }[q.way]*(q.big ? 1.25 : 1)*(.9+rng()*.25);
  if (q.edge && (hold().blunt || q.cast)) return hurled(f,q); if (q.edge) return;
  if (q.way === 'lie') { f.st = 'down'; f.free = true; f.fell = true; for (const i of [CHE,HEA,SHL,SHR]) f.b.v[i] = add(f.b.v[i],UP,1.5); }
  else if (q.way === 'cast') { fall(f,add(q.cast,UP,2.6),[q.cast[2]*1.3,0,-q.cast[0]*1.3]); brace(f,null,5); }
  else if (q.way === 'thrown') { fall(f,add(mulv(q.n,5.4*hold().throws),UP,2.4),[q.n[2]*4,0,-q.n[0]*4]); push(f,p,mulv(q.n,6)); brace(f,'back',5); }
  else if (q.way === 'hurl') { fall(f,add(mulv(q.n,3.9),UP,3.1),[-q.n[2]*-2.6,rng()*4-2,q.n[0]*-2.6]); brace(f,'back',9); }
  else if (q.way === 'leg') { const l = q.cut === 'legL' ? 1 : -1; f.v = mulv(q.n,.8); topple(f,add([cos(f.yaw)*l,0,-sin(f.yaw)*l],q.n,.55),1.5,'flat',10); }
  else if (q.way === 'waist') { fall(f,mulv(q.n,.5),[q.n[2]*.8,0,-q.n[0]*.8]); for (let i = 0; i < 16; i++) f.b.v[i] = UPPER[i] ? add(add(add(mulv(q.d,2.3),q.n,1.3),UP,2.0),cross([q.n[2]*3.2,side0(q)*2,-q.n[0]*3.2],sub(f.b.p[i],f.b.p[CHE]))) : mulv(q.n,.35); /* the upper half goes with the blade, the legs still stand */ }
}

/* ---------- Run through. The hole keeps its place in his chest and the blade keeps going through it. s: how far the hole is from the hand ---------- */
const through = () => arm === 'spear' ? .52 : .40, hand = () => add(P.tip,norm(sub(P.tip,P.grip)),-hold().len), holeOf = (f,q) => at(trunk(f.b.p).T,q);
function pierce(q, f) { const T = trunk(f.b.p).T, z = sizeOf(f).stand/.86, d = norm(sub(P.tip,P.grip)), o = hand(), a = sub(o,T.o), b = dot(d,T.y), c = (dot(a,T.y)*b-dot(a,d))/max(.05,1-b*b), l = local(T,add(o,d,c)); f.hole = [clamp(l[0],-.06*z,.06*z),clamp(l[1],.14*z,.36*z),0]; f.run2 = q.fs.indexOf(f); if (f.run2) q.lift = true; else Object.assign(q,{ d, dl:[dot(d,T.x),dot(d,T.y),dot(d,T.z)], s:clamp(dot(sub(holeOf(f,f.hole),o),d),.25,hold().len), to:hold().len-through(), knees:trial.way ? trial.way === 'knees' : f === E || rng() < .3, low:0 }); f.loss.at = [f.hole[0],f.hole[1],f.loss.at[2]]; }
/* Before he is drawn: his hands go where the hilt is */
function grasp(F) {
  const q = P.stuck, f = q?.fs[0]; if (!q || q.lift || !f?.hole || !f.b || P.st !== 'attack') return; const u = smooth(0,.10,q.t), h = add(holeOf(f,f.hole),q.d,-q.s), s = way({ x:[F.x[0],F.y[0],F.z[0]], y:[F.x[1],F.y[1],F.z[1]], z:[F.x[2],F.y[2],F.z[2]] },q.d); hp_.hR = mix3(hp_.hR,local(F,h),u); hp_.sw = norm(mix3(hp_.sw,s,u)); hp_.run.hR.fill(0); hp_.run.sw.fill(0);
}
const crouch = g => { const q = P.stuck, l = q.low, u = smooth(.03,.22,q.t), o = smooth(0,.16,q.out || 0); g.hip = mix3(g.hip,[0,lerp(.76,.55,l)+.05*o,lerp(.16,.04,l)-.12*o],u); g.lean = lerp(g.lean,lerp(.36,.66,l)-.30*o,u); g.twist = lerp(g.twist,lerp(.35,.05,l)-.35*o,u); };
/* After everybody has moved: whatever his arms could not reach is taken up by the body, so hole and steel are never apart */
function stuck(dt) {
  const q = P.stuck; if (!q) return; if (P.st !== 'attack' || P.mv !== q.mv) return pull(); if (stop <= 0) q.t += dt; for (const f of q.fs) if (f.b && !f.hole) pierce(q,f); const d = norm(sub(P.tip,P.grip)), o = hand();
  for (const f of q.fs) { if (f.st !== 'stuck' || !f.b) continue; const S = sizeOf(f), B = f.b, first = f === q.fs[0], h = holeOf(f,f.hole);
    if (!f.ran) { f.ran = 1; const out = add(h,d,S.r); spray(out,add(d,UP,.25),f.loss.great ? 900 : 380,f.loss.great ? 7 : 4.5,.40); spill(out,add(mulv(d,4),UP,1.2),18,1.6,.7); }
    const along = q.lift ? hold().len-through()-.40*f.run2 : clamp(dot(sub(h,o),d),.2,hold().len+.1), e = mulv(sub(add(o,d,along),h),min(1,++f.ran/12)) /* caught within a tenth of a second, also while time stands still for the blow */, side2 = flat(e), k = q.lift || !first || f.ran < 12 ? 0 : min(1,5*dt/(side2 || 1)); /* nothing pulls at the falling man: the hero goes along with him */ if (k) for (const o2 of [P.p,P.grip,P.tip,o]) for (const c of [0,2]) o2[c] -= e[c]*k; e[0] *= 1-k; e[2] *= 1-k; for (const p of B.p) for (const c of [0,1,2]) p[c] += e[c]; if (e[1] > 5e-4) for (const v of B.v) v[1] = max(v[1],-1.5);
    if (q.lift) { const w = add(h,e), off = f.hw ? sub(mulv(sub(w,f.hw),1/dt),B.v[CHE]) : [0,0,0], l = len(off), m = l > 9 ? 9/l : 1; for (const v of B.v) for (const c of [0,1,2]) v[c] += off[c]*m; f.hw = w; } f.p = add(f.p,e); if (!q.lift) f.p[1] = S.floor; if (q.lift) { B.p.forEach(p => { p[1] = max(p[1],S.floor+.05); }); f.p[1] = max(S.floor,f.p[1]); }
    if (rng() < dt*26) spill(rng() < .5 ? add(h,d,-S.r) : P.tip,[0,-.6,0],1,.25,.9); }
  if (q.lift) { if (q.t > .55) pull(); return; } const f = q.fs[0], B = f.b, S = sizeOf(f), T = trunk(B.p).T;
  if (!q.knees && !f.free && !f.loss.edge && q.t > .15) { const n = f.loss.n; f.v = mulv(n,1.5); f.heft = 14; topple(f,n,1.15,'back',15); f.st = 'stuck'; }
  if (f.free) for (const v of B.v) { const k9 = exp(-dt*2.5); v[0] *= k9; v[2] *= k9; } /* the steel and the man who holds it brake him */
  const down = B.p[CHE][1] < S.floor+S.r+.10; q.rest = (q.rest || 0)+(down ? dt : 0); if (q.out === undefined && (q.rest > .20 || q.t > (f.loss.edge ? .75 : q.knees ? 1.25 : 1.9))) { q.out = 0; sound('pull'); q.pulled = true; }
  if (q.out !== undefined) { q.out += dt; q.s = lerp(q.to,hold().len+.06,smooth(0,.20,q.out)); for (const i of [CHE,SHL,SHR]) B.v[i] = add(B.v[i],q.d,-dt*(f.free ? 14 : 5)); } else q.s = lerp(q.s,q.to,1-exp(-dt*22));
  /* the way it points is the way it went in, as far as a man standing there can hold it */
  const t2 = way(T,q.dl), el = clamp(Math.asin(clamp(t2[1],-1,1)),arm === 'spear' ? -.95 : -1.30,.30), az = flat(t2) > .3 ? clamp(wrap(atan2(t2[0],t2[2])-P.yaw),-.5,.5) : 0, own = [sin(P.yaw+az)*cos(el),sin(el),cos(P.yaw+az)*cos(el)], ease = add(add(P.p,UP,lerp(1.16,.66,q.low)),[sin(P.yaw),0,cos(P.yaw)],.56), want = norm(add(norm(sub(holeOf(f,f.hole),ease)),own,.7)); if (q.out === undefined) q.d = norm(mix3(q.d,want,1-exp(-dt*24)));
  const g = add(holeOf(f,f.hole),q.d,-q.s), z = [sin(P.yaw),0,cos(P.yaw)]; q.low = lerp(q.low,1-smooth(.62,1.12,g[1]-P.p[1]),1-exp(-dt*14)); const to = sub(add(add(g,z,-lerp(.55,.44,q.low)),[z[2],0,-z[0]],-.16*smooth(.05,.35,q.t)) /* beside his legs, not in them */,P.p), go = q.out === undefined ? mix3(B.v[CHE],B.v[PEL],.3) : [0,0,0], sp = add(mulv([to[0],0,to[2]],14),[go[0],0,go[2]]), l = flat(sp); P.v = add([0,P.v[1],0],sp,l > 4.5 ? 4.5/l : 1); if (q.out > .22) pull();
}
/* He is off it */
function pull() {
  const q = P.stuck; if (!q) return; P.stuck = null; const d = [sin(P.yaw),0,cos(P.yaw)], e = rng() < .5 ? 1 : -1; for (const f of q.fs) if (f.st === 'stuck') { f.heft = undefined; if (f.loss.edge) f.loss.cast = q.lift; else if (q.lift) { f.loss.way = 'cast'; f.loss.cast = add(mulv([cos(P.yaw),0,-sin(P.yaw)],e*3.4),d,1.2); } else { f.loss.way = f.free ? 'lie' : 'knees'; f.p[1] = sizeOf(f).floor; } burst(f); if (f.loss.way === 'knees') f.t = .42; } if (P.on && P.st === 'attack' && P.mv === q.mv) { const [a,b,c] = times(); P.t = max(P.t,a+b+c*.82); } /* the thrust is over, he does not stab the air again */ if (!q.pulled) sound('pull'); shake = max(shake,.12); buzz(26); P.wet = 1; if (P.on && P.st === 'attack' && q.lift) { P.v[0] -= d[0]*2.4; P.v[2] -= d[2]*2.4; }
}
/* While it is in him: both hands on the steel, on his feet or going down */
function stuckPose(f, g) { const F = frame(f.p,facing(f)), z = sizeOf(f).stand/.86, q = P.stuck, t = q?.t || 0, k = sin(clock*23+f.k)*.02, u = smooth(0,.14,t), v = q?.knees ? smooth(.16,.62,t) : 0; g.hip = [k*.5,lerp(.80,.41,v),-.06*u]; g.lean = .38*u*(1-v)+.06*v+.05*sin(t*7); g.tip = .06*sin(t*5)*v; g.twist = 0; g.fL = [.16,.06,lerp(.10,-.32,v)]; g.fR = [-.14,.06,lerp(-.22,-.36,v)]; if (q && f.hole) { const h = holeOf(f,f.hole), d = q.lift ? norm(sub(P.tip,P.grip)) : q.d; g.hL = mulv(local(F,add(h,d,-.19*z)),1/z); g.hR = mulv(local(F,add(h,d,-.27*z)),1/z); } }
function cling(f, dt) { const q = P.stuck, { p, v } = f.b; if (!q || !f.hole) return; const h = holeOf(f,f.hole), d = q.lift ? norm(sub(P.tip,P.grip)) : q.d; for (const [i,l] of [[HAL,.18],[HAR,.26]]) { const t = add(h,d,-l); for (const k of [0,1,2]) { const a = (clamp(t[k]-p[i][k],-.3,.3)*260-(v[i][k]-v[CHE][k])*22)*dt; v[i][k] += a; for (const j of [CHE,PEL,SHL,SHR]) v[j][k] -= a/4; } } if (f.b.hold?.down || !f.b.hold) for (const [i,e] of [[FTL,0],[FTR,2.4]]) v[i] = add(v[i],[0,sin(f.t*11+e)*9,0],dt); }
/* Who is left behind when the next men come: he keeps falling until he lies. Wherever he was on the way down, he goes over from there */
function laid(f, big = false) { if (!f.b || f.hp > 0 || f.p[1] <= -9) return; const q = { ...f, big }; for (const s of spouts) if (s.f === f) s.f = q; if (P.stuck?.fs.includes(f)) P.stuck = null; fallen.push(q); f.b = null; }
function sink(dt) { for (const f of fallen) { if (!f.b || f.st === 'dead') continue; if (f.slam > .9 && !f.free) { f.st = 'dead'; continue; } /* he sits against the wall already */ const S = sizeOf(f); f.t += dt; f.heft = undefined; if (f.st !== 'down' || !f.free) topple(f,f.loss?.n || facing(f),1.6,'back'); resting(f,S); if (f.st !== 'dead') flesh(f,S,f.b.g || f.b.p,dt,1); } }
/* Dead and at rest, but not lying down: whatever props him up gives way */
const upright = (f, S) => f.b.p[CHE][1] > S.floor+S.stand*.55 && !f.b.p.cut;
