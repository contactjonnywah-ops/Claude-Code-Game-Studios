// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: how people stand, walk and run =================
   Takes the place of the grey room's own stride() and of the way its men stood. Lengths in metres, in the body's own space: x to his left, y up, z ahead. A foot is given by the point 5 cm under its ankle, and by how far its heel is up (p, in radians). */
const ANKLE = .11, BALL = .13, LEG = .874, BODY0 = frame([0,0,0],[0,0,1]);
/* How far two steps carry him at speed v: longer steps as well as quicker ones, as people do it */
const paceOf = (v, k = 1) => 1.28*max(.4,v)**.52*k;
/* The ankle when the ball of the foot is at z and the heel is up by p */
const ankleAt = (z, p) => p > 0 ? [z-BALL*cos(p)+ANKLE*sin(p),BALL*sin(p)+ANKLE*cos(p)] : [z-BALL,ANKLE+.07*sin(-p)];
/* Both feet and the hips at phase ph (in turns, the left foot lands at 0). a: which way he goes, seen from himself */
function steps(v, ph, a = [0,1]) {
  const run = smooth(2.5,4.4,v), fast = smooth(5.5,8.5,v), k = 1-.35*(1-max(0,a[1])), L = paceOf(v), T = lerp(min(1,.62*L),lerp(.78,.88,fast),run), down = T/L, land2 = T*lerp(.50,.37,run), ahead = max(-.25,a[1]);
  const lift = s => lerp(s < .14 ? -.30*(1-s/.14) : 1.0*max(0,(s-.52)/.48)**1.6,1.12*max(0,(s-.40)/.60)**1.4,run), m = (1-down)*L*lerp(.60,.52,run), [z0,y0] = ankleAt(land2-T,lift(1)), [z1,y1] = ankleAt(land2,lift(0)), high2 = lerp(.085,lerp(.40,.56,fast),run);
  const foot = (o, x) => { const q = ((ph+o)%1+1)%1; let z, y, p; if (q < down) { const s = q/down; p = lift(s); [z,y] = ankleAt(land2-T*s,p); } else { const u = (q-down)/(1-down), u2 = u*u, u3 = u2*u; z = z0*(2*u3-3*u2+1)-m*(u3-2*u2+u)+z1*(3*u2-2*u3)-m*(u3-u2); y = lerp(y0,y1,u)+high2*sin(PI*u**lerp(.8,.72,run))**1.25; p = lerp(lift(1),lift(0),smooth(0,.85,u))+run*.55*sin(PI*u)*(1-u); }
    return { at:[x*lerp(1,.62,run)*(1+.2*abs(a[0]))+a[0]*z*k*.8,y-.05,a[1]*z*k+(1-abs(a[1]))*x*.3], p:p*ahead }; };
  const l = foot(0,.115), r = foot(.5,-.115), w = TAU*ph, mid = PI*down, walks = cos(2*(w-mid)); return { fL:l.at, fR:r.at, pL:l.p, pR:r.p, run, fast, k, down,
    hip:[lerp(.030,.012,run)*cos(w-mid),lerp(.985+.014*walks,.945-.042*cos(2*(w-mid)-.25),run),lerp(.015,.05,run)], pel:-lerp(.13,.22,run)*cos(w+.2)*a[1], roll:lerp(.055,.045,run)*cos(w-mid), swing:-cos(w-.15)*a[1] /* the left arm: forward when the right foot is */, twist:lerp(.09,.24,run)*cos(w+.05)*a[1] };
}
/* Where a hand is when its arm swings forward by al from the shoulder and the elbow is bent by be */
function armAt(g, e, al, be, out2 = .10, inw = .05) { const S = at(turned(BODY0,g.hip,g.lean,g.twist,g.tip || 0),[e*.19,.46,0]), D = turned(BODY0,S,g.lean*.35,g.twist*.7,g.tip || 0); return add(add(S,way(D,[e*out2,-cos(al),sin(al)]),.285),way(D,[-e*inw,-cos(al+be),sin(al+be)]),.275); }
/* The hips can only be as high as both legs reach. z: how big he is, pelvis: hip joints [out, down] */
function settleHip(o, joint = [.10,.02], leg = LEG, ankle = .05) { let y = o.hip[1]; const c = cos(o.pel || 0), s = sin(o.pel || 0); for (const [f,e] of [[o.fL,1],[o.fR,-1]]) { const dx = f[0]-(o.hip[0]+e*joint[0]*c), dz = f[2]-(o.hip[2]-e*joint[0]*s), d = dx*dx+dz*dz, r = leg*leg; y = min(y,f[1]+ankle+sqrt(max(.04,r-d))+joint[1]-e*joint[0]*sin(o.roll || 0)); } o.hip[1] = y; return o; }
/* A foot that stays behind comes up on its ball, or the leg would not reach */
function heels(o) { for (const [f,p] of [['fL','pL'],['fR','pR']]) { const back = o.hip[2]-o[f][2], up2 = max(0,o[f][1]-.06), h = .72*smooth(.24,.52,back)*(1-smooth(.02,.10,up2))+.6*smooth(.02,.12,up2)*smooth(-.10,.10,back); o[p] = h; if (up2 < .10) { o[f][1] += BALL*sin(h)+ANKLE*cos(h)-ANKLE; o[f][2] += BALL*(1-cos(h))+ANKLE*sin(h); } } }
/* The grey room's poses were made for bent legs. Everything above a crouch goes up by this much, hands included */
const taller = h => .105*smooth(.56,.90,h);
/* The hero, standing at ease: his weight goes from one leg to the other, he breathes, looks round, and now and then wipes his forehead. still: since when */
function atEase(g, still, bare) {
  const t = clock, W = clamp(sin(t*.43+1)*2.4,-1,1), w = W*(1.5-.5*W*W), b = sin(t*1.75), c = still%19; g.hip = [.045*w,1.0-.006*abs(w)+b*.003,.005]; g.roll = .075*w; g.tip = -.045*w; g.twist = .05*w+.04*sin(t*.31); g.pel = .10*w; g.lean = .015-b*.012; g.gaze = -.06*w+.50*(smooth(3,3.7,c)-smooth(5.6,6.5,c))-.45*(smooth(9,9.8,c)-smooth(11.4,12.4,c)); g.nod = .05*sin(t*.6)-.05*(smooth(9,9.8,c)-smooth(11.4,12.4,c));
  g.fL = [.135,.06,.06+.05*(w < 0 ? 1 : 0)]; g.fR = [-.13,.06,-.03+.03*(w > 0 ? 1 : 0)]; g.hR = armAt(g,-1,.05+.03*sin(t*.9)+.02*w,.24+.02*b,.17,.02); g.hL = armAt(g,1,.04+.03*sin(t*.9+1),.26,.17,.02); const u = P.sheathed ? smooth(14,14.7,c)*(1-smooth(16.4,17.2,c)) : 0; if (u) { g.hR = mix3(g.hR,[-.03+.07*sin(t*3.2),1.70,.17],u); g.nod += .16*u; g.gaze -= .10*u; }
  return [[.135,.06,.07],[-.13,.06,-.04]];
}
/* The hero on the ground. Returns where his feet want to stand, or null while they are under way */
function onGround(g, moving, guard) {
  const t = clock, br = sin(t*1.9); P.still = moving || clock-(P.stoodAt ?? 0) > .2 ? 0 : (P.still || 0)+clock-P.stoodAt; P.stoodAt = clock; P.loose = false; if (!moving) { if (!guard) return atEase(g,P.still,P.bare); const rock = sin(t*2.15); g.hip = [.012*sin(t*1.07),.945+.007*br,.02+.022*rock]; g.lean = .09+.012*br; g.pel = -.32; g.twist = .02*sin(t*1.07); g.roll = 0; return [[.16,.06,.25],[-.19,.06,-.27]]; }
  const v = P.speed, a = [(P.v[0]*cos(P.yaw)-P.v[2]*sin(P.yaw))/v,(P.v[0]*sin(P.yaw)+P.v[2]*cos(P.yaw))/v], s = steps(v,P.phase/TAU,a), low = guard && !P.run ? .035*(1-s.run) : 0; P.pace = s.k; Object.assign(g,{ fL:s.fL, fR:s.fR, pL:s.pL, pR:s.pR, hip:s.hip, pel:s.pel+(guard && !P.run ? -.14 : 0), roll:s.roll, twist:s.twist }); g.hip[1] -= low; g.lean = lerp(.035,lerp(.13,.26,s.fast),s.run)*lerp(.2,1,max(0,a[1]))+(P.run ? .06 : 0)-.05*max(0,-a[1]); g.tip = -a[0]*.09*s.run-s.roll*.6; g.gaze = 0; g.nod = -.02*cos(2*P.phase);
  const A = lerp(lerp(.30,.46,smooth(1,2.4,v)),lerp(.72,1.0,s.fast),s.run), c0 = lerp(.04,-.16,s.run), arm2 = e => { const w = s.swing*(e > 0 ? 1 : -1); return armAt(g,e,c0+A*w,lerp(.26+.16*max(0,w),1.45+.30*w,s.run),lerp(.13,.20,s.run),lerp(.02,.30,s.run)); }; g.hL = arm2(1); g.hR = arm2(-1); P.gait = s; return null;
}
/* Off the ground: he pushes off from one leg, draws both up at the top, and reaches for the ground on the way down */
const LEAP = [[['fL',[.12,.44,.32]],['fR',[-.12,.04,-.44]],['hL',[.34,1.02,-.26]],['hR',[-.38,1.26,.34]],['sw',[-.5,.35,-.75]],['lean',.15]],[['fL',[.14,.42,.24]],['fR',[-.14,.36,-.32]],['hL',[.52,1.14,.16]],['hR',[-.54,1.08,.04]],['sw',[-.75,.10,-.60]],['lean',.17]],[['fL',[.16,.10,.20]],['fR',[-.16,.22,-.14]],['hL',[.60,1.26,.12]],['hR',[-.62,1.20,.02]],['sw',[-.8,.3,-.4]],['lean',.02]]];
function leaps(g) { const v = P.v[1], a = smooth(.5,4.5,v), b = smooth(-.5,-5,v), w = clock*8; LEAP[1].forEach(([k,m],i) => { const f = (x,y,u) => Array.isArray(x) ? mix3(x,y,u) : lerp(x,y,u); g[k] = f(f(m,LEAP[0][i][1],a),LEAP[2][i][1],b); }); const c = .07*smooth(-6,-11,v); g.hL = add(g.hL,[0,sin(w),cos(w)],c); g.hR = add(g.hR,[0,sin(w+2),cos(w+2)],c); g.pL = .5-.4*b; g.pR = .95-.5*b; g.nod = .12*b; }
/* On a wall: a hand and the other foot let go, reach past and take hold again while the hips swing over the leg that carries him */
function climbs(g) { const s = sin(P.phase), c = cos(P.phase), go2 = min(1,P.climbing = lerp(P.climbing || 0,P.moved > 1e-4 ? 1 : 0,.12)), S = s*.21, D = P.dash > 0 ? .15 : 0, off = k => max(0,k)*.13*go2, b = sin(clock*1.9)*.006; Object.assign(g,{ hip:[s*.045,.90+b+.02*abs(s),-.13-.02*go2], pel:s*.16, roll:-s*.10, lean:.10, twist:s*.12, tip:-s*.05, fL:[.21,.26-S-D,.24-off(-c)], fR:[-.21,.26+S-D,.24-off(c)], hL:[.29,1.66+S+D,.36-off(c)], hR:[-.29,1.66-S+D,.36-off(-c)], sw:[0,-.95,-.3], gaze:0, nod:-.12*go2 }); }
/* The men: the same legs, and three ways to wait. f.k gives everybody his own time */
function manStands(f, g, sp, a, fit2) {
  const t = clock*(.9+.13*(f.k%3))+f.k*2.1, br = sin(t*1.9), go2 = smooth(.15,.9,sp), idle = f.st === 'wait' || f.st === 'home'; let base2;
  if (idle) { const W = clamp(sin(t*.45)*2.4,-1,1), w = W*(1.5-.5*W*W); base2 = { hip:[.045*w,.998+br*.003,0], lean:.02-br*.012, twist:.06*w, tip:-.04*w, roll:.07*w, pel:.08*w, fL:[.15,.06,.09-.03*w], fR:[-.14,.06,-.04-.03*w] }; } else base2 = { hip:[.015*sin(t*1.1),.99-.050*fit2+br*.007,.01+.022*sin(t*2.2)*fit2], lean:.06+.05*fit2+br*.010, twist:-.18, tip:0, roll:0, pel:-.22*fit2, fL:[.15,.06,.13+.10*fit2], fR:[-.17,.06,-.13-.12*fit2] };
  if (go2 > 0) { const s = steps(max(sp,.5),f.phase/TAU,a), q = { hip:[s.hip[0],s.hip[1]-.03*fit2*(1-s.run),s.hip[2]], lean:lerp(.05,.17,s.run)*lerp(.3,1,max(0,a[1]))+.03*fit2, twist:s.twist-.14*fit2, tip:-s.roll*.6, roll:s.roll, pel:s.pel-.12*fit2, fL:s.fL, fR:s.fR }; f.pace = s.k; for (const k in q) base2[k] = Array.isArray(q[k]) ? mix3(base2[k],q[k],go2) : lerp(base2[k],q[k],go2); f.swing = s.swing*go2; } else f.swing = 0;
  Object.assign(g,base2); g.set2 = g.hip;
}
/* Last of all: poses from the grey room are lifted to full height, and the hips come down to where the feet can be reached */
function upright2(g, hands = true, k = 1.06) { if (g.set2 !== g.hip) { const l = taller(g.hip[1])*k; g.hip = add(g.hip,UP,l); if (hands) { g.hL = add(g.hL,UP,l); g.hR = add(g.hR,UP,l); } heels(g); } delete g.set2; g.roll ??= 0; g.pel ??= g.twist*.3; settleHip(g,[.10,.03],.848,.06); }
/* Raizo: his poses are kept in a frame of their own, a little shorter than he is */
function raizoStands(q) { const l = .155*smooth(.60,.95,q.hip[1]), sp = flat(E.v), z = 1.14; for (const k of ['hip','hL','hR']) q[k] = add(q[k],UP,l); if (['stalk','home','wait'].includes(E.st)) { const go2 = smooth(.15,.9,sp), t = clock, a = sp > .05 ? [(E.v[0]*cos(E.yaw)-E.v[2]*sin(E.yaw))/sp,(E.v[0]*sin(E.yaw)+E.v[2]*cos(E.yaw))/sp] : [0,1], s = steps(max(sp,.5)/z,E.phase/TAU,a); E.pace = s.k; const still = [[.24,.07,.24],[-.24,.07,-.22]]; q.fL = mix3(still[0],mulv(s.fL,z),go2); q.fR = mix3(still[1],mulv(s.fR,z),go2); q.hip = [lerp(.02*sin(t*.8),s.hip[0]*z,go2),lerp(1.08+.008*sin(t*1.4),s.hip[1]*z-.03,go2),lerp(.015*sin(t*1.5),s.hip[2],go2)]; q.roll = s.roll*go2; q.pel = lerp(-.15,s.pel-.1,go2); q.twist = (q.twist || 0)+s.twist*go2; q.tip = -s.roll*.6*go2; } else heels(q); settleHip(q,[.114,.034],.966,.068); }
/* Which way a man's foot points: flat, or up on its ball when it is off the ground behind him */
const footOf = (F0, p, L, z, floor) => turned(F0,p,1.0*clamp((p[1]-floor-.12*z)/.14,0,1)*smooth(-.10,.12,dot(sub(L.o,p),F0.z)));
