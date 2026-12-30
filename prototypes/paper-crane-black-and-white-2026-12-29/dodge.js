// PROTOTYPE - NOT FOR PRODUCTION
/* ---------- Getting out of the way ----------
   A light push of the stick and Dodge: one quick step. A full push, or while he runs: a roll. Keys know no light push: there a second tap turns the step into a roll.
   Both go on from the speed he has and end at the speed he wants, bend after the stick, and whoever stands in the way is passed at the shoulder, not run into. */
const STEP = { T:.36, safe:0, cost:13, act:.72 }, ROLL = { T:.60, L:5.2, safe:.42, cost:19, act:.66 }; let going = STEP;
function dodge(again) {
  const u = wish.l > .2 ? [wish.x/wish.l,wish.z/wish.l] : lock && target() ? [-sin(P.yaw),-cos(P.yaw)] : [sin(P.yaw),cos(P.yaw)], roll = wish.l > .2 && (inp.by === 'keys' ? !!again || clock-(P.ranAt ?? -9) < .3 : wish.l >= .8), K = roll ? ROLL : STEP, was = P.yaw+(P.turned || 0), n = [u[1],-u[0]], foes = [E,...GANG].filter(f => f.hp > 0 && there(f) && len(sub(f.p,P.p)) < 7);
  let L = K.L || tune.dodge_length, side = 0, by = .5, past = null, e = 0;
  for (const f of foes) { const d = sub(f.p,P.p), z = d[0]*u[0]+d[2]*u[1], x = d[0]*n[0]+d[2]*n[1], w = f.wide+.40; if (z < .3 || z > L+.6 || abs(x) > w || past && past.z < z) continue; past = { f, z, x, w }; }
  if (past) { const { f, z, x, w } = past, free = k => { const q = [0,2].map(i => f.p[i]+u[i/2]*1.3+n[i/2]*k*w); return !tale || wallAt(...q) > .35 && kindAt(...q) !== WET; }; e = x > 0 ? -1 : 1; if (!free(e) && free(-e)) e = -e; side = x+e*w; L = clamp(z+1.35,L,L+1.9); by = clamp(z/L*.7,.18,.55); }
  spend(K.cost); go('dodge'); owe('dodge'); sound('dodge'); { const p = set(P.p), w = turnTo([u[0],0,u[1]]); if (P.on) DEMO.fling?.(p[0],p[2],roll ? 16 : 7,[w[0]*5,w[2]*5],roll ? 3 : 1.8,.5); } P.dir = u; P.rolls = roll;
  going = { ...K, L, n, side, by, f:past?.f, e, q:0, v0:max((P.v[0]*u[0]+P.v[2]*u[1])*K.T,L*1.3), v1:wish.l > .2 ? min(L*.95,(P.run ? tune.sprint_speed : tune.run_speed)*wish.l*K.T) : L*.12 };
  if (roll || !foes.length) { P.yaw = atan2(u[0],u[1]); P.turned = wrap(was-P.yaw); }
  if ([E,...GANG].some(f => f.st === 'attack' && f.due > -.05 && f.due < .30 && len(sub(f.p,P.p)) < 4)) { slow = .8; P.edge = 1.2; inTime(); sound('slow'); }
}
/* He comes down from high up at a run: over the shoulder and on. It costs nothing and he goes no further than he would have */
function rollsOut() { const v = flat(P.v); if (v < 3.5 || P.sneak || !inp.held.dodge && (wish.l < .5 || cam.fight > .5)) return; const u = [P.v[0]/v,P.v[2]/v], L = v*ROLL.T*.85; go('dodge'); P.dir = u; P.rolls = true; P.yaw = atan2(u[0],u[1]); P.turned = 0; going = { ...ROLL, L, n:[u[1],-u[0]], side:0, by:.5, f:null, e:0, q:0, v0:v*ROLL.T, v1:v*ROLL.T*.9 }; sound('dodge'); }
const safeFor = () => going.safe || tune.dodge_safe;
function slips(dt) {
  const g = going, q = min(1,P.t/g.T), way2 = t => { const a = t*t, b = a*t; return g.v0*(b-2*a+t)+g.L*(3*a-2*b)+g.v1*(b-a); }, h = max((q-g.q)*g.T,1e-5), ds = (way2(q)-way2(g.q))/h, dn = g.side*(smooth(0,g.by,q)-smooth(0,g.by,g.q))/h; /* the last bit of it is shorter than a tick */
  if (!g.f && wish.l > .2) { const a = atan2(P.dir[0],P.dir[1]), w = wrap(atan2(wish.x,wish.z)-a); if (abs(w) < 2) { const b = a+clamp(w,-dt*3,dt*3); P.dir = [sin(b),cos(b)]; if (P.rolls) P.yaw = b; } }
  if (g.f && g.q < g.by && q >= g.by) { g.f.fooled = clock+.75; if (g.f === E) E.think = max(E.think || 0,.6); } // it takes him a moment to find who has slipped past
  P.v[0] = P.dir[0]*ds+g.n[0]*dn; P.v[2] = P.dir[1]*ds+g.n[1]*dn; if (P.rolls && g.q < .30 && q >= .30) ground(P.p,.22); g.q = q;
  const f = !P.rolls && (g.f || eye); if (f && f.hp > 0) P.yaw += wrap(atan2(f.p[0]-P.p[0],f.p[2]-P.p[2])-P.yaw)*(1-exp(-dt*13)); // he never takes his eyes off him
  if (!P.rolls && inp.by === 'keys' && P.t > .06 && wish.l > .2 && !P.tired && took('dodge',.1)) return dodge(true);
  if (P.t > g.T*g.act && act(false)) return; if (P.t >= g.T) go('ground');
}
/* How it looks. In the roll he is a ball, turned over about its middle */
const tumbled = F => { const c = at(F,[0,.47,.08]), G = turned(F,c,P.tumble); return { ...G, o:at(G,[0,-.47,-.08]) }; };
function dodges(g) {
  const u = min(1,P.t/going.T);
  if (P.rolls) { const k = smooth(0,.20,u)*(1-smooth(.74,1,u)), m = (a,b) => a.map((v,i) => lerp(v,b[i],k)); P.tumble = TAU*smooth(.05,.88,u); if (P.tumble > TAU-.001) P.tumble = 0;
    Object.assign(g,{ hip:m([0,.76,.04],[0,.43,-.10]), lean:lerp(.55,1.42,k), twist:0, tip:0, roll:0, pel:0, nod:1.45*k, fL:m([.13,.12,.34],[.12,.17,.24]), fR:m([-.13,.10,-.32],[-.12,.15,.17]), hL:m([.26,.82,.42],[.22,.44,.36]), hR:m([-.28,.86,.38],[-.25,.47,.32]), sw:norm(m([-.55,.25,.80],[-.98,.10,.14])) }); }
  else { const x = P.dir[0]*cos(P.yaw)-P.dir[1]*sin(P.yaw), z = P.dir[0]*sin(P.yaw)+P.dir[1]*cos(P.yaw), o = sin(PI*min(1,u*1.04)), a = smooth(0,.42,u), b = smooth(.42,1,u), left = abs(x) > .35 ? x > 0 : z > 0, foot = (e,lead) => { const s = lead ? .50*a-.36*b : -.52*a*(1-b)+.12*b, h = lead ? .13*sin(PI*min(1,u/.45)) : .11*sin(PI*smooth(.40,1,u)); return [e*.13+x*s,SOLE+max(0,h),z*s]; };
    Object.assign(g,{ hip:[x*.05*o,.86-.15*o,z*.05*o], lean:.10+.36*z*o, tip:-x*.36*o, twist:going.f ? going.e*.62*o : -x*.25*o, pel:going.f ? going.e*.30*o : 0, fL:foot(1,left), fR:foot(-1,!left), hR:[-.16,1.0-.08*o,.30], sw:[.10,.30,.94], hL:[.28,.96-.06*o,.22] }); }
  if (P.sheathed) { g.sw = [.15,-.32,-.93]; if (!P.rolls) { const u2 = sin(PI*min(1,u*1.04)), z = P.dir[0]*sin(P.yaw)+P.dir[1]*cos(P.yaw); const y = g.hip[1]; g.hL = mix3([.32,y-.02+.10*u2,.12-z*.40*u2],[.21,y+.05,.17],P.hilt ?? 0); g.hR = [-.30,y+.02+.10*u2,.20+z*.16*u2]; } }
}
