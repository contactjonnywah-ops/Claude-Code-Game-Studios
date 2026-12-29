// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: an end that uses the place =================
   When a man dies with a rail, a river, a rock or a tree close behind him, that is where he goes: over the rail and into the water, or back against the stone, where he slides down.
   A body in the river keeps the height of the ground it left (over.h) as its zero, and its floor is the water: everything else about it stays as it was. */
/* grass that burns for a while where powder went off */ const burning = []; const BEHIND = 2.6, trialEdge = { on:true }; let edges = 0;
/* What is behind him, looking along n and to both sides of it: what it is, which way, and how far */
function behind(f, n, more = 0) {
  if (!trialEdge.on || f === E || !Water.world) return null; const a0 = atan2(n[0],n[2]), [X0,Z0] = flatTo(f.p[0],f.p[2]), h0 = World.height(X0,Z0), deck = deckAt(X0,Z0,0) > -1e8, wet = (X,Z) => { const t = Water.world.top(X,Z); return t !== null && t-Water.world.at(Water.world.bed,X,Z) > 1.2 && t < h0+.5; }; let best = null; const take = (kind, go, d, off, n2 = mulv(go,-1)) => { const s = d+abs(off)*.9; if (d > .1 && (!best || s < best.s)) best = { kind, go, d, s, n:n2 }; };
  if (tale) for (const [,x,z,size,when] of FIRES) if (when(at2)) { const d = sub(toFlat(x,z),f.p), l = flat(d), off = wrap(atan2(d[0],d[2])-a0); if (l < BEHIND+.9+more && l > .5 && abs(off) < 1.1) { take('fire',[d[0]/l,0,d[2]/l],max(.12,l-.45-size*.4),off*.3); } }
  for (const q of burning) { const d = sub(q.p,f.p), l = flat(d), off = wrap(atan2(d[0],d[2])-a0); if (l < BEHIND+.9+more && l > .5 && abs(off) < 1.1) take('fire',[d[0]/l,0,d[2]/l],max(.12,l-.6),off*.3); }
  if (!deck) for (const [x,z,,high] of DEMO.trees) if (high > 5) { const t = toFlat(x,z), d = sub(t,f.p), l = flat(d), off = wrap(atan2(d[0],d[2])-a0), r = high*.027/SIZE; if (l < BEHIND+r && l > r+.35 && abs(off) < 1) take('tree',[d[0]/l,0,d[2]/l],l-r-.17,off); }
  for (let k = 0; k < 13; k++) { const off = (k+1>>1)*(k%2 ? 1 : -1)*.22, u = [sin(a0+off),0,cos(a0+off)], at2 = t => flatTo(f.p[0]+u[0]*t,f.p[2]+u[2]*t);
    if (!deck && abs(off) < 1) for (const w of WALLS) { if (felled.has(w)) continue; const e = faced(w,f.p,u); if (e && e.t < BEHIND) { take('wall',u,e.t,off,e.n); if (best?.go === u) best.h = w[5]; } }
    for (let t = .3; t < BEHIND+more; t += .1) { const [X,Z] = at2(t), [X2,Z2] = at2(t+.7); if (deck) { if (deckAt(X,Z,0) > -1e8) continue; if (wet(X2,Z2) && deckAt(X2,Z2,0) < -1e8) take('rail',u,t,off); break; } const c = kindAt(f.p[0]+u[0]*t,f.p[2]+u[2]*t); /* nothing under him for a long way */ if (c !== WET && c !== THING && abs(off) < 1) { const [X3,Z3] = at2(t+1.7); if (World.height(X,Z)-h0 < 1 && h0-World.height(X3,Z3) > 6) { take('drop',u,t,off*.6); break; } } if (c === WET) { if (wet(X2,Z2)) take('river',u,t,off); break; } if (c === THING) break; if (World.height(X,Z)-h0 > 1) { if (abs(off) < .9 && World.height(X2,Z2)-h0 > 5) take('rock',u,max(.1,t-.12),off); break; } } }
  return best;
}
/* Where the way u meets a wall, with room for a man's back, and which way that side of it looks */
function faced([x, z, turn, l, w, h], p, u) {
  const c = cos(turn-place.turn), s = sin(turn-place.turn), a = sub(p,toFlat(x,z)), o = [a[0]*c-a[2]*s,a[2]*c+a[0]*s], d = [u[0]*c-u[2]*s,u[2]*c+u[0]*s], half = [l+.15,w+.15]; let t0 = -9, t1 = 9, side = 0;
  for (const i of [0,1]) { if (abs(d[i]) < 1e-3) { if (abs(o[i]) > half[i]) return null; continue; } const q = -half[i]*Math.sign(d[i]), lo = (q-o[i])/d[i], hi = (-q-o[i])/d[i]; if (lo > t0) { t0 = lo; side = i; } t1 = min(t1,hi); }
  if (t0 > t1 || t0 < 0) return null; const n = [0,0]; n[side] = -Math.sign(d[side]); if (h < 1.5 && side) return null; /* the cart: only its sides are high enough */ return { t:t0, n:[n[0]*c+n[1]*s,0,n[1]*c-n[0]*s] };
}
/* Known before the blood comes, like every other end. Whoever has lost his legs goes nowhere */
function edged(f, n) { const q = f.loss; if (trial.way || q.cut === 'waist' || q.cut?.startsWith('leg')) return; const e = behind(f,n); if (!e) return; q.edge = e; q.way = e.kind === 'fire' ? 'fire' : ['rail','river','drop'].includes(e.kind) ? 'over' : 'wall'; if (q.way === 'wall') f.stone = { h:e.kind === 'wall' ? e.h-.12 : 9, c:add(add([f.p[0],0,f.p[2]],e.go,e.d),e.n,-.15), n:e.n }; q.go = e.go; q.pulp = false; edges++; }
/* ---------- Into the river ---------- */
/* Off his feet and over. d: how far it still is; hard: thrown by a club or a hammer */
function overboard(f, go, d, hard) {
  const [X,Z] = flatTo(f.p[0],f.p[2]), S = sizeOf(f), h = World.height(X,Z); for (const s of spouts) if (s.f === f) s.t = s.T; fall(f,add(mulv(go,hard ? clamp(d/.36,3.6,6) : clamp(d/.20,2.6,6)),UP,hard ? 4.6 : 3.7),mulv(cross(UP,go),hard ? 5.2 : 4.4)); brace(f,'back',hard ? 5 : 8); f.fell = true; f.over = { drop:f.loss.edge?.kind === 'drop', h, t:0, wet:0, red:0, S:{ ...S, floor:-9 }, level:-1 }; if (!hard) sound('thud',.8);
}
const deep = (f, p) => ({ d:p[1]-f.over.S.floor, n:UP, c:p });
/* What he lies against is a flat face, whatever it looks like. shortcut: a body that rolls far enough round a trunk leans on nothing, a round one is needed if that is ever seen */
const against = (f, p, r) => { const { c, n } = f.stone, d = dot(sub(p,c),n); return d < r && d < p[1] ? { d, n, c:p } : { d:p[1], n:UP, c:p }; };
const flatWay = (x, z) => { const c = cos(place.turn), s = sin(place.turn); return [(x*c-z*s)/SIZE,(x*s+z*c)/SIZE]; };
const hinted = new Set(); let look3 = 0; /* once each: that the place can be used at all */
/* ---------- Into the fire ---------- */
/* Fires that move: whoever burns, and later a sword. where() says where it is now, or nothing when it is out */
const torches = []; const torch = (size, where) => { const q = ['Torch',0,0,size]; q.where = where; if (torches.length < 4) torches.push(q); return q; };
function alight(f) { f.torch = 1e-3; f.loss.great = false; { const mine2 = f.loss, of2 = () => [...GANG,...fallen].find(q => q.loss === mine2 && q.b); torch(.40,() => { const q = of2(); return q?.torch && q.torch < 8 ? add(mix3(q.b.p[PEL],q.b.p[CHE],.5),UP,.12) : null; }); } if (!cam.film && clock-(cam.cutAt ?? -9) > 4 && tune.cam_cut) { cam.cutAt = clock; cam.film = { f, t:0, wait:.05, T:2.6 }; } sound('spray',1.2); cry('die',f,1.2); for (let k = 0; k < 26; k++) bit(add(f.p,some(.5)),[some(1.6)[0],1.5+rng()*3.4,some(1.6)[2]],.9,.02+rng()*.03,[.85,.42,.06],1,-1); if (cam.film?.f === f) cam.film.T = max(cam.film.T,cam.film.t+2.6); }
/* he runs, and it runs with him */
function ablaze(f, q, dt) { const t = f.torch, a = atan2(-q.go[0],-q.go[2])+sin(t*2.6+(q.e || 1))*1.3, s = 3.6*(1-.45*smooth(1.2,2.6,t)), e = 1-exp(-dt*6); if (t > .8 && !q.cried) { q.cried = 1; cry('die',f,1); } f.v[0] += (sin(a)*s-f.v[0])*e; f.v[2] += (cos(a)*s-f.v[2])*e; f.yaw += wrap(a-f.yaw)*(1-exp(-dt*8)); f.tone = [.95,.8,.75]; f.ft = null; if (t > 2.6) { fall(f,add(f.v,UP,1),[f.v[2]*.9,0,-f.v[0]*.9]); brace(f,'front',5); } return .85; }
function aflame(dt) { for (const f of [...GANG,...fallen]) if (f.torch && f.b) { f.torch += dt; const n = 14*(1-smooth(5,10,f.torch))*dt, B = f.b.p; f.soak = 1; for (let k = 0; k < Math.floor(n+rng()); k++) { const i = rng()*B.length|0; bit(add(B[i],some(.10)),[(f.v?.[0] || 0)*.3+some(.3)[0],1.3+rng()*2.0,(f.v?.[2] || 0)*.3+some(.3)[2]],.8,.018+rng()*.025,[.85,.42,.06],1,-1); } if (f.torch > 10) f.torch = 0; } }
function adrift(dt) {
  aflame(dt);
  if (tale && !scene && (look3 -= dt) < 0) { look3 = .4; const f = hinted.size < 2 && P.hp > 0 && GANG.find(f => f.hp > 0 && ['stalk','open'].includes(f.st) && len(sub(f.p,P.p)) < 4), e = f && behind(f,norm(sub(f.p,P.p))), k = e && (e.kind === 'drop' ? 'There is nothing behind him. Block and strike: kick him over' : e.kind === 'fire' ? 'The fire is behind him. Block and strike: kick him in' : ['rail','river'].includes(e.kind) ? 'The river is behind him. Block and strike: kick him in' : 'His back is to the wall'); if (k && !hinted.has(k)) { hinted.add(k); say(k,2.4); look3 = 6; } }
  for (const f of [...GANG,...fallen]) { const o = f.over, B = f.b; if (f.flung && !f.loss?.edge) f.flung = 0; if (f.flung && B && B.wall > 2) { f.flung = 0; slammed(f,B.wall); } if (f.slam && f.free) f.slam += dt; if (!o || !B) continue; o.t += dt; const c = middle(B.p), [X,Z] = flatTo(c[0],c[2]), W = Water.world, top = W.top(X,Z); if (top !== null) o.level = (top-o.h)/SIZE; if (o.drop && (top === null || top < World.height(X,Z)+1)) { if (!o.wet) { plunged(f,o,B,dt); continue; } }
    if (!o.wet) { if (min(B.p[CHE][1],B.p[PEL][1],B.p[HEA][1]) > o.level || o.t < .15) continue; o.wet = dt; B.hold = null; sound('splash'); shake = max(shake,.22); Leaves.splash(X,o.h+o.level*SIZE,Z,1); for (const v of B.v) for (const k of [0,2]) v[k] *= .35; }
    /* under, up again, and then slowly away */ o.wet += dt; const t = o.wet, low = lerp(1.0,.14,smooth(.25,1.1,t))+1.3*smooth(4.5,8,t); o.S.floor = o.level-low; const [cx,cz] = flatWay(W.at(W.u,X,Z),W.at(W.v,X,Z)), m = middle(B.v), e = 1-exp(-dt*2), l = Math.hypot(cx,cz), k = l > 1.6 ? 1.6/l : 1; if (top !== null) for (const v of B.v) { v[0] += (cx*k-m[0])*e; v[2] += (cz*k-m[2])*e; if (t < 1.4) v[1] *= exp(-dt*3); }
    if (t < 6 && (o.red -= dt) < 0) { o.red = .16+t*.05; Leaves.bloom(X,o.h+o.level*SIZE+.12,Z,[cx*k*SIZE,cz*k*SIZE],t < 1 ? 1.5 : 1); } if (t > 8 && cam.film?.f !== f) { f.b = null; f.p = [0,-60,0]; f.st = 'dead'; f.over = null; }
  }
}
/* His own height while he falls: every piece of him is told where its zero is */
function drawn(f) { const o = f.over; if (!o || !f.b) return drawMan(f); const at0 = {}; for (const k in shapes) at0[k] = shapes[k].list.length; drawMan(f); const u = smooth(0,.12,o.t); for (const k in shapes) { const l = shapes[k].list; for (let i = at0[k]; i < l.length; i += 20) l[i+15] = max(2,lerp(H(l[i+12],l[i+14]),o.h,u)); } }
/* ---------- On the way there ---------- */
/* On his own feet: driven back by the blow, faster than he can step */
function toEdge(f, q, S, dt) {
  if (f.torch) return ablaze(f,q,dt); const go = q.go; q.e ??= rng() < .5 ? 1 : -1; f.ft = null; const s = 3.0*(1+.25*sin(f.t*10)), e = 1-exp(-dt*7); f.v[0] += (go[0]*s-f.v[0])*e; f.v[2] += (go[2]*s-f.v[2])*e; q.edge.d -= max(0,dot(f.v,go))*dt; f.yaw += wrap(atan2(-go[0],-go[2])-f.yaw)*(1-exp(-dt*5)); f.tone = [.95,.85,.7];
  if (q.way === 'wall') { if (f.slam) { f.slam += dt; f.v = [0,0,0]; f.tone = [.8,.75,.5]; if (f.slam > 1.1 && !f.pooled) { f.pooled = true; stain([f.p[0],.004,f.p[2]],UP,.46+rng()*.2,null,3.5); } if (f.slam > 2.4) { f.st = 'dead'; f.t = 0; } /* there he stays, sitting */ } else if (q.edge.d < .05 || f.t > f.last) slammed(f,3); return .85; }
  if (q.way === 'fire') { if (q.edge.d < .1 || f.t > f.last) alight(f); return .85; }
  if (q.edge.d < .8 || f.t > f.last) overboard(f,go,q.edge.d,false); return .85;
}
/* Off his feet at once */
function hurled(f, q) { if (q.way === 'fire') { fall(f,add(mulv(q.go,clamp(q.edge.d/.32,2.5,6)),UP,3.2),mulv(cross(UP,q.go),2.4)); brace(f,'back',7); alight(f); } else if (q.way === 'wall') { fall(f,add(mulv(q.go,clamp(q.edge.d/.18,5.5,9)),UP,2.6),mulv(cross(UP,q.go),1.2)); brace(f,'back',9); f.flung = 1; } else overboard(f,q.go,q.edge.d,true); push(f,f.b.p[CHE],mulv(q.go,3)); if (hold().blunt) sound('break',.8); }
/* ---------- Against a trunk or a rock ---------- */
/* His back meets it. v: how fast */
function slammed(f, v) {
  { const w4 = v > 4.5 && f.loss.edge?.kind === 'wall' && stakeAt(add(f.b.p[CHE],f.loss.go,.4),.35); if (w4) breaks(w4,f.loss.go,min(1.3,v/7)); } const go = f.loss.go, B = f.b, c = B.p[CHE], w = add(c,go,.35), [X,Z] = flatTo(w[0]+go[0]*.4,w[2]+go[2]*.4), tree = f.loss.edge.kind === 'tree', k = min(1,v/7); f.slam = 1e-3; f.v = [0,0,0]; sound('thud',1.3); sound('slam',.35+.5*k); if (k > .6) sound('break',.7); shake = max(shake,.22+.4*k); buzz(40);
  spray(w,add(mulv(go,-1),UP,.8),260+500*k,4.5+3*k,1.1,sizeOf(f).floor); spill(w,add(mulv(go,-1.6),UP,1.6),16+20*k,2.2,1); for (let i = 0; i < 9; i++) stain(add(add(w,go,.05+i*.10),[go[2],0,-go[0]],(rng()-.5)*.5),UP,.10+rng()*.16*(1+k),mulv(go,-2)); /* on a rock face this runs up the stone */ smear(f,c);
  if (tree) Leaves.shower(X,World.height(X,Z),Z,Math.round(30+50*k)); else for (let i = 0; i < 14; i++) bit(w,add(mulv(go,-1.5-rng()*3),some(1.6)),.9,.03+rng()*.06,[.58,.56,.52]); if (f.free) for (const q of B.v) { q[0] = q[0]*.15-go[0]*.5; q[1] = min(q[1],.4); q[2] = q[2]*.15-go[2]*.5; }
}
/* What he leaves on it: one broad mark where he struck, and a streak down to where he sits */
const smears = []; function smear(f, at2) { const { c, n } = f.stone, o = add(at2,n,.012-dot(sub(at2,c),n)), x = [n[2],0,-n[0]], add3 = (u,y,w,h,k) => { if (o[1]+y < f.stone.h) smears.push({ o:add(add(o,x,u),UP,y), x, z:n, s:[w,h,.02], k }); if (smears.length > 90) smears.shift(); }; add3(0,.05,.34,.40,0); for (let i = 0; i < 9; i++) add3((rng()-.5)*.5,.05+(rng()-.4)*.6,.05+rng()*.10,.06+rng()*.12,0); for (let i = 0; i < 6; i++) add3((rng()-.5)*.14,-.18-i*.13,.20-i*.015+rng()*.06,.26,.12+i*.11); }
const drawSmears = () => { for (const q of smears) { q.k -= 1/60; if (q.k < 0) put('ball',{ o:q.o, x:q.x, y:UP, z:q.z },q.s,[.30,.012,.016]); } };
/* His back slides down it until he sits */
function slump(f, g, hurt) { const t = f.slam, v = smooth(.12,.95,t), hit2 = 1-smooth(0,.16,t); g.hip = [0,lerp(.84,.20,v)+.04*hit2,-.10-.04*v]; const last2 = smooth(1.1,2.2,t); g.lean = -.10-.14*hit2+.10*v+.42*last2; g.tip = (.10*v+.16*last2)*(f.loss.e || 1); g.twist = 0; g.fL = [.17,.07,lerp(.12,.62,v)]; g.fR = [-.15,.07,lerp(.02,.52,v)]; hurt(); g.hR = [-.40-.1*hit2,lerp(.95,.16,v)+.3*hit2,lerp(-.05,.16,v)]; g.sw = [-.2,-.4,.9]; }
/* ---------- How it is seen ---------- */
/* Over the water he comes backwards over the rail towards the camera, and it goes down with him. At a wall it stands beside him and sees both him and what he meets */
function fromWater(q) {
  if (q.f.loss.way === 'fire') return null; if (q.f.loss.edge.kind === 'drop') return fromAir(q);
  const f = q.f, e = f.loss.edge, over3 = f.loss.way === 'over', go = over3 ? e.go : f.stone.n, a = f.b ? f.b.p[PEL] : f.p, rim = add([a[0],0,a[2]],e.go,max(0,e.d)), [X0,Z0] = flatTo(rim[0]+go[0]*.8,rim[2]+go[2]*.8), top = over3 && e.kind !== 'drop' ? Water.world.top(X0,Z0) : null, sea = top === null ? -1 : (top-base)/SIZE, first = q.side ?? (P.p[0]*go[2]-P.p[2]*go[0] > a[0]*go[2]-a[2]*go[0] ? -1 : 1), mid2 = over3 ? rim : add(rim,go,.45), y0 = over3 ? 0 : (H(mid2[0],mid2[2])-base)/SIZE, sees2 = add(mid2,UP,over3 ? 0 : y0+.7);
  for (const far2 of over3 ? [4.6,3.8,5.4,3.1] : [3.9,3.3]) for (const w of over3 ? [.55,.85,.25,1.1] : [1.15,.8,1.35,.45]) for (const s of [first,-first]) { const eye2 = add(add(mid2,go,far2*cos(w)),[go[2],0,-go[0]],s*far2*sin(w)); const above = ((Water.world.top(...flatTo(eye2[0],eye2[2])) ?? -99)-base)/SIZE; eye2[1] = over3 ? max(sea+.75,min(.55,sea+1.5),above+.6) : max(y0+.75,(H(eye2[0],eye2[2])-base)/SIZE+.6); const open = [0,.25,.5,.75].every(k => { const p = mix3(eye2,sees2,k), [X,Z] = flatTo(p[0],p[2]); return (k > .6 && over3 || sight(p).d > .3 && (!over3 || deckAt(X,Z,3) < -1e8)) && !DEMO.trees.some(t => t[3] > 5 && Math.hypot(t[0]-X,t[1]-Z) < 2.4); }) && !veiled(eye2,sees2) && !inWay(f,eye2,sees2); if (open) return Object.assign(q,{ eye:eye2, at:add(mid2,UP,over3 ? 1 : y0+.95), water:true, rim:add(mid2,UP,y0), look:1, roll:.05*s, wide:tall() ? .98 : .74, turn:0, near2:0, one:true, fresh:true, k:0, plan:[[over3 ? 'river' : 'wall',1]], until:1e9 }); }
  return null;
}
const tillWet = q => { if (q.t < 4.8 && !(q.f.over?.wet > .45 || q.f.over?.down > 1.5)) q.T = max(q.T,q.t+.05); }; /* no cut back before he is in the water */
function overWater(q, real) { if (q.eyeH) return lookAfter(q,real); const f = q.f, over3 = f.loss.way === 'over', b = f.b ? f.b.p[PEL] : f.p, e = 1-exp(-real*7), to = mix3(add(q.rim,UP,over3 ? 1 : .95),b,over3 ? f.over ? .7 : .25 : f.slam ? .35 : .15); q.t += real; if (over3) tillWet(q); if (f.b) q.at = mix3(q.at,to,e); q.eye = add(q.eye,norm(sub(q.at,q.eye)),real*.12); return q; }
/* It runs almost at full speed, and all but stops when he tips over the edge, or meets the wall */
const edgeTime = q => { const o = q.f.over ? q.f.over.t : q.f.slam || 0; return o > .15 && o < .21 ? .10 : o ? .75 : q.t < .35 ? .35 : .7; };
