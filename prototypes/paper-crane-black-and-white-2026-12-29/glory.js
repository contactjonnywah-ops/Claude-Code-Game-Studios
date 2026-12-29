// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: the great kills =================
   The picture cuts to a camera that moves, once or two or three times; just as the blood is in the air time all but stops and the camera goes on round it; then he falls. Afterwards the hero clears his blade. */
/* degrees round from the line between them, height, height it looks at, tilt, how much air around them, how fast it goes round and comes nearer, and whether it is about the dying man alone */
const SHOT = { low:[84,.55,1.15,.06,1,.16,.10], over:[156,1.62,1.12,.05,.86,-.10,.16], close:[62,1.12,1.12,-.07,.66,.20,.05,1], high:[118,3.5,.55,-.05,1.08,.12,.14], wide:[70,.95,1.0,.02,1.6,-.08,.22], back:[24,1.05,1.12,-.05,.92,.13,.08] };
/* what follows what, and for what share of the time: the Captain's end, the last of them, and any other */
const PLANS = { boss:[[['close',.24],['over',.34],['wide',.42]],[['back',.24],['close',.32],['low',.44]]], last:[[['close',.40],['low',.60]],[['low',.45],['over',.55]],[['back',.40],['wide',.60]],[['over',.42],['high',.58]]], one:[[['low',1]],[['over',1]],[['close',1]],[['back',1]],[['high',1]]] };
const HOLD = { from:.24, to:.72, dt:.055 }; /* seconds of the picture in which time all but stops */
const bullet = () => { if (P.exec) return P.exec.slow; if (cam.film?.own) return ownTime(cam.film); const q = cam.film, e = q?.eye && !q.duel && q.f.loss?.edge; if (e) return edgeTime(q); return q?.eye && !q.duel && q.t > HOLD.from && q.t < HOLD.to ? HOLD.dt : .24; };
/* Somebody alive between the camera and them, or right in front of it */
const inWay = (him, e0, to) => { const n = len(sub(e0,to)); return [E,...GANG].some(f => { if (f === him || f.hp <= 0 || f.p[1] < -9) return false; const v = mulv(sub(e0,to),-1/n), p = sub(add(f.p,UP),e0), u = dot(p,v), w = len(sub(p,mulv(v,u))); return u > .1 && (u < n*.62 ? w < .35+.6*u : u < n-.2 && w < .5); }); };
const veiled = (a,b) => { const p = flatTo(a[0],a[2]), q = flatTo(b[0],b[2]), side = (a,b,c) => (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]); return veils.some(r => { if (felled.has(r.w)) return false; const [u,v] = r; return side(p,q,u)*side(p,q,v) < 0 && side(u,v,p)*side(u,v,q) < 0; }); };
/* A place for this shot, from either side, or else for one of the others */
function place2(q) {
  if (q.f.loss?.edge && fromWater(q)) return q;
  const him = q.f.b ? q.f.b.p[PEL] : q.f.p, a = P.p, b = [him[0],P.p[1],him[2]], d = sub(b,a), l = max(.6,flat(d)), way0 = flat(d) > .3 ? atan2(d[0],d[2]) : P.yaw; q.side ??= sin(way0-cam.yaw) > 0 ? -1 : 1;
  const names = [q.plan[q.k][0],...Object.keys(SHOT)]; for (let k = 0; k < names.length*2; k++) { const [deg,h,look,roll,air,turn,near2,own1] = SHOT[names[k>>1]], one = own1 || l > 3.6 /* struck from afar: only he is in the picture */, e = (k%2 ? -1 : 1)*q.side, half = (tall() ? .86 : .60)*(one ? .9 : 1), tx = Math.tan(half/2)*min(1,innerWidth/innerHeight), ty = Math.tan(half/2), ang = way0+e*(tall() ? deg > 90 ? max(deg,145) : deg*.62 : deg)/57.3;
    const w = (one ? .2 : l/2)*abs(sin(ang-way0))+.95, r = clamp((max(w/tx,1.25/ty)+(one ? 0 : l/2*abs(cos(ang-way0))))*air*(q.f.st === 'held' ? .74 : 1),2.1,10), m = one ? b : mulv(add(a,b),.5), to = [m[0],P.p[1]+look,m[2]], e0 = add(to,[sin(ang)*r,h-look,cos(ang)*r]), v = sub(e0,to), n = len(v); let t = .4; for (let i = 0; i < 40 && t < n; i++) { const o = near(add(to,v,t/n),1.5).d-.24; if (o < .02) break; t += max(.06,o); }
    if (t < n || sight(e0).d < .3 || sight(mix3(e0,to,.4)).d < .15 || veiled(e0,to) || inWay(q.f,e0,to)) continue; return Object.assign(q,{ eye:e0, at:to, look, roll:roll*e, wide:half, turn:turn*e, near2, one, fresh:true }); }
  return null;
}
function cutting2(foes, real) {
  let q = cam.film; if (!q && duel?.ready && tune.cam_cut) q = cam.film = { f:duel.f, t:0, wait:0, T:99, duel:true };
  if (!q) return null; if (q.fixed) { q.t += real; if (q.rides) { if (!flying.includes(q.rides)) return leave(q); Object.assign(q,behindIt(q.rides)); q.mid = q.at; } q.at = add(q.at,sub(q.mid,q.at),1-exp(-real*4)); return q.t > q.T || P.hp <= 0 && !q.dead || P.hp > 0 && q.dead ? leave(q) : q; } if (cam.quick > clock) q.wait = 0; if (q.wait > 0 && (q.wait -= real) > 0) return null; if (q.duel && !duel && !(P.st === 'attack' && P.m === 'draw' && !P.hitn) || q.t > q.T || P.hp <= 0 || q.done) return leave(q);
  if (closeUps(q)) { q.t += real; return q; } if (ownEyes(q)) return lastSight(q,real);
  if (!q.plan) { const set = q.duel ? [[['low',1]]] : q.f.loss?.way === 'wall' ? [[['low',1]],[['over',.4],['low',.6]]] : PLANS[q.f === E ? 'boss' : q.f.loss?.big ? 'last' : 'one']; q.plan = set[cam.nth++%set.length]; q.k = 0; q.until = q.plan[0][1]*q.T; }
  if (!q.eye && !place2(q)) return leave(q); /* no clear place to stand: no cut */ if (q.t > q.until && q.k < q.plan.length-1) { q.k++; q.until += q.plan[q.k][1]*q.T; q.side *= -1; const was = q.turn; if (!place2(q)) q.turn = was; }
  if (q.water) return overWater(q,real);
  const f = q.f, b = f.b ? f.b.p[PEL] : f.p, m = q.one || f.torch ? b : mulv(add(P.p,b),.5), e = 1-exp(-real*(f.torch ? 9 : 5)), lift = q.look+(f.over ? -.6 : 0)+(f.b ? clamp(f.b.p[PEL][1]-P.p[1]-.9,-.35,.9)*.6 : 0); q.t += real;
  if (f.loss?.way === 'over') tillWet(q); const was = q.at; q.at = [lerp(q.at[0],m[0],e),lerp(q.at[1],P.p[1]+lift,e),lerp(q.at[2],m[2],e)]; let v = sub(add(q.eye,sub(q.at,was),f.torch ? .9 : .7),q.at); const a = q.turn*real*(bullet() < .1 ? 2.6 : 1), c = cos(a), s = sin(a); v = mulv([v[0]*c+v[2]*s,v[1],v[2]*c-v[0]*s],1-q.near2*real/len(v)*2); const next = add(q.at,v); if (near(next,.5).d > .26 && !inWay(f,next,q.at)) q.eye = next; else q.turn *= -.5; if (f.torch && veiled(q.eye,q.at)) place2(q); /* back again, slower */ return q;
}
/* ---------- What is on the blade goes ---------- */
const FLICK = .62; function clearing(g) {
  if (!(P.flick > 0)) return false; if (P.flick < 9 && (P.block || P.speed > 3.5 || P.sheathed || P.putting || arm === 'club' || arm === 'hammer')) { P.flick = 0; return false; }
  const t = clock-P.flicked, p = 3*t/FLICK; if (t < 0) return false; if (t > FLICK) { P.flick = 0; return false; } const A = row(SWING.flick,p < 1 ? smooth(0,1,p) : p), w = smooth(0,.10,t)*(1-smooth(FLICK-.16,FLICK,t)), c = [-.08,1.33+(g.hip[1]-.88)*.9,A[8]*.4]; g.hR = mix3(g.hR,add(c,ball3(A[3],A[4]),A[5]),w); g.sw = norm(mix3(g.sw,ball3(A[1],A[2]),w)); g.twist = lerp(g.twist,A[6],w); g.lean = lerp(g.lean,A[8]+.04,w); P.loose = true;
  if (p > 1.5 && P.flick === 1) { P.flick = 2; sound('swing2',.8); const x = [-cos(P.yaw),0,sin(P.yaw)], z = [sin(P.yaw),0,cos(P.yaw)]; for (let i = 0; i < 9; i++) spill(add(P.grip,sub(P.tip,P.grip),.35+.07*i),add(add(mulv(x,2.6+i*.35),z,1.8-i*.15),UP,-.4),4,.5,.9); P.wet = 0; }
  return true;
}
const clearSoon = () => { P.flick = 1; P.flicked = clock+.62; }; /* the clock hardly moves while time stands still */
/* a camera is not to stand inside a house, or behind one: houses are the wide places nobody can walk through */
const within = p => p[1] < 3.6 && wallAt(p[0],p[2]) < -.45 && kindAt(p[0],p[2]) === THING, indoors = (a,dir,l) => !within(a) && [.35,.55,.75,.9,1].some(u => within(add(a,dir,l*u)));
