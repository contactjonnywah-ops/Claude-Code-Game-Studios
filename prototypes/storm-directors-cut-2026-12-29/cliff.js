// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the director's cut: the drop, and men who have not seen him =================
   Whoever dies or is kicked close to a cliff goes over it, and rolls down as far as the slope carries him.
   From below, hanging on the rock, he can be pulled over it. */
/* Down there: the ground under him is his floor, and on a slope it pulls him on */
function plunged(f, o, B, dt) {
  const c = middle(B.p), [X,Z] = flatTo(c[0],c[2]), y = (World.height(X,Z)-o.h)/SIZE, [gx,gz] = slopeAt2(c[0],c[2]), g = Math.hypot(gx,gz); o.S.floor = y; const low = min(B.p[CHE][1],B.p[PEL][1],B.p[HEA][1])-y, v = middle(B.v), sp = len(v);
  if (!o.down && o.t < .15) return; if (low < .32 && (o.gap = (o.gap ?? 1)+dt) > .22 && sp > 3.2) { const k = min(1,sp/12); o.gap = 0; o.down ||= dt; sound('thud',.7+.7*k); if (k > .5) { sound('break',.9); sound('slam',.5*k); } if (cam.film?.f === f || len(sub(c,P.p)) < 8) { shake = max(shake,.15+.4*k); buzz(30); } const at3 = [c[0],0,c[2]]; ground(at3,.25+.5*k); for (let i = 0; i < 6; i++) bit(add(at3,some(.3)),[some(2)[0],1.5+rng()*3,some(2)[2]],.9,.03+rng()*.05,[.58,.56,.52]); stain(at3,UP,.2+rng()*.3*k); if (k > .5 && tune.blood) for (let i = 0; i < 9; i++) stain(add(at3,some(.9)),UP,.10+rng()*.22); }
  if (o.down) { o.down += dt; if (low < .5 && g > .25 && o.down < 7) for (const q of B.v) { q[0] -= gx/g*dt*9*min(1,g); q[2] -= gz/g*dt*9*min(1,g); if (low < .1) q[1] = max(q[1],0); } }
}
/* A man standing at the edge above him, near enough to take by the ankle */
function overMe() { if (P.st !== 'climb') return null; const l0 = Math.hypot(P.n[0],P.n[2]) || 1, go2 = [P.n[0]/l0,0,P.n[2]/l0]; return GANG.find(f => { if (f.hp <= 0 || f.free || f.st === 'gone' || f.p[1] < -9 || flat(sub(f.p,P.p)) > 2.9) return false; const h = (H(f.p[0],f.p[2])-H(P.p[0],P.p[2]))/SIZE; return h > .2 && h < 4 && behind(f,go2)?.kind === 'drop'; }) || null; }
function drags() { const f = overMe(); if (!f || !took('attack',.2)) return false; const l0 = Math.hypot(P.n[0],P.n[2]) || 1, go2 = [P.n[0]/l0,0,P.n[2]/l0], was = arm, mate = GANG.find(q => q !== f && unaware(q)); if (duel?.f === f) endDuel(); sound('grab'); sound('swing2',.8); cry('die',f,1.4); f.guard = 0; f.grit = 0; arm = 'club'; slay(f,go2,norm(add(go2,UP,.3)),{ shape:'side' },'l1',false); arm = was; if (f.loss) f.loss.cast = true; say('',0); if (tune.cam_cut && f.loss?.edge) { cam.cutAt = clock; cam.film = { f, t:0, wait:0, T:3.4 }; truce = QUIET; } tag('Over the edge',add(f.p,UP,1.4),true); buzz([20,30,60]); if (mate) later2 = [2.6,'Ronin: ...Hello?']; return true; }
let told7 = 0; function cliffs(dt) { watched(dt); executes(dt); if (told7 === 0 && !scene && P.hp > 0) { if (overMe()) told7 = 1; else if (P.st === 'ground' && GANG.some(f => f.away && unaware(f) && len(sub(f.p,P.p)) < 13)) { told7 = 1; say('He hasn’t seen you. Sneak up behind him, then Strike',3.4); } } }
/* ---------- How it is seen: from the air beside the rock. It sees him come off the edge, and looks after him all the way down ---------- */
const asSeen = h => (h-base)/SIZE;
function fromAir(q) {
  const f = q.f, e = f.loss.edge, go = e.go, a = f.b ? f.b.p[PEL] : f.p, rim = add([a[0],0,a[2]],go,max(0,e.d)), [X0,Z0] = flatTo(a[0],a[2]), h = f.over?.h ?? World.height(X0,Z0), first = q.side ?? 1;
  for (const [o,w] of [[2.4,4.2],[3.4,3.4],[1.6,4.8],[4.6,2.2]]) for (const s of [first,-first]) { const p = add(add(rim,go,o),[go[2],0,-go[0]],s*w), [X,Z] = flatTo(p[0],p[2]), y = max(h+.75*SIZE,World.height(X,Z)+1.5*SIZE); const open = [.2,.4,.6,.8].every(k => { const m = mix3(p,rim,k), [mx,mz] = flatTo(m[0],m[2]); return World.height(mx,mz) < lerp(y,h+SIZE,k)-.4*SIZE; }) && !DEMO.trees.some(t => t[3] > 5 && Math.hypot(t[0]-X,t[1]-Z) < 3); if (open) { q.side = s; return Object.assign(q,{ eye:[p[0],asSeen(y),p[2]], eyeH:y, dropH:h, at:[a[0],asSeen(h)+1,a[2]], water:true, rim, look:1, roll:.07*s, wide:tall() ? 1.05 : .82, turn:0, near2:0, one:true, fresh:true, k:0, plan:[['river',1]], until:1e9 }); } }
  return null;
}
function lookAfter(q, real) { const b = q.f.b ? q.f.b.p[PEL] : q.f.p, to = [b[0],b[1]+asSeen(q.dropH)+.2,b[2]], e = 1-exp(-real*(q.f.over && !q.f.over.down ? 26 : 7)); q.t += real; tillWet(q); q.at = mix3(q.at,to,e); q.eye = [q.eye[0],asSeen(q.eyeH),q.eye[2]]; q.wide = lerp(q.wide,q.f.over?.down ? .34 : .62,1-exp(-real*1.6)); return q; }
