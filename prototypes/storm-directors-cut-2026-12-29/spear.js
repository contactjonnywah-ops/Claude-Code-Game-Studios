// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: the spearman =================
   The point is his guard. While it is between you, he turns every cut aside, gives ground as fast as you come and stabs from where a sword cannot reach.
   Past the point he has nothing but the shaft: step in beside the stab, turn it aside, or let him run by. With a rail behind him there is no more ground to give. */
const INSIDE = 2.45;
/* free: from how near he stabs without coming closer first; least: nearer than this the point is already behind you; wide: how far beside the line it still finds you; back: he takes himself out of reach again */
Object.assign(CUTS,{ poke:CUT(.60,.12,.50,4.0,{ point:1, keep:3.1, free:4.5, least:1.5, wide:.62, back:1 }), check:CUT(.36,.12,.50,4.0,{ point:1, keep:3.1, free:4.5, least:1.5, wide:.62, back:1 }), poke2:CUT(.62,.12,.24,4.0,{ point:1, keep:3.1, free:4.5, least:1.5, wide:.62, next:'poke' }), reap:CUT(.86,.16,.62,3.6,{ side:1, keep:2.6, free:4.3, low:1, back:1 }),
  lance:CUT(1.0,.22,1.35,3.4,{ ok:false, point:1, keep:3.0, free:9, least:.9, wide:.62 }), butt:CUT(.40,.12,.55,2.5,{ side:1, keep:1.75, free:9, shove:1, back:1 }) });
const misses = (f, m, d, l) => m.point && (l < m.least || abs(sin(wrap(atan2(d[0],d[2])-f.yaw)))*l > m.wide) || m.low && d[1] > .45;
/* What he does next, whoever asked for it: always something the spear can do from here */
function spearman(f, k) {
  if (f.kind === 'spear' && trial.spear) return trial.spear;
  if (f.kind !== 'spear' || k === 'poke' && f.name === 'poke2' && f.st === 'attack') return k; if (k === 'check' && f.name === 'butt') return k; const d = sub(P.p,f.p), l = flat(d) || 1; if (l < INSIDE) return 'butt'; const across = abs(P.v[0]*d[2]-P.v[2]*d[0])/l, n = f.turn2 = (f.turn2 || 0)+1;
  if (l < 4.8 && (P.v[0]*-d[0]+P.v[2]*-d[2])/l > 2) return 'check'; /* you are walking onto the point */
  return P.block && P.guard > .9 && l > 2.9 || l > 4.7 ? 'lance' : across > 2.2 && f.name !== 'reap' ? 'reap' : ['poke','poke2','reap','poke2','lance'][n%5];
}
/* Every tick while he waits. The guard falls only a moment after you are inside: a leap from outside still meets the shaft */
const springs = (f, v) => { const d = sub(f.p,P.p), l = flat(d) || 1; f.st = 'slip'; f.t = 0; f.guard = 0; f.v = mulv([d[0]/l,0,d[2]/l],v); sound('step',1.6); };
/* You were quicker than the stab: the shaft instead. */
function presses(f) {
  if (f.st === 'attack' && f.mv.point && !f.did && f.due > .22 && f.due < 9 && len(sub(f.p,P.p)) < 1.9) return cutting(f,'butt');
  if (f.st !== 'attack' || !f.mv.point || f.due < .08 || f.due > 8) return; const d = sub(f.p,P.p), l = flat(d) || 1, walks = P.st === 'ground' && !P.block && l < 2.9 && (P.v[0]*d[0]+P.v[2]*d[2])/l > 1.5, leaps2 = P.st === 'attack' && !P.hitn && !P.sharp && !(P.edge > 0) && P.ahead > 1.2 && l < 3.4;
  if (l > f.mv.least && (walks || leaps2)) f.wait -= (f.due-.07)*tune.husk_speed; /* straight at him, on foot or with a blow out of time: you run onto the point */
}
function spearWaits(f, dt) {
  const d = sub(f.p,P.p), l = flat(d) || 1, coming = (P.v[0]*d[0]+P.v[2]*d[2])/l; f.lax = 9; f.near2 = l < INSIDE ? (f.near2 || 0)+dt : 0; f.guard = f.fear || f.near2 > .16 ? 0 : 1; f.hop = (f.hop || 0)-dt;
  if (f.near2 > .40) { f.near2 = 0; if (f.hop < 0) { f.hop = 2.2; springs(f,8); } else f.think = -1; }
  else if (l < 5 && P.calm > 1.7 && (P.st === 'attack' && !P.hitn && P.t > contact()+.1 || l < 4.8 && coming > 2)) f.think = min(f.think,.02); /* a blow into the air, or running at the point */
}
/* The ground he gives, metres a second; at the water's edge there is none left */
const gives = (f, l) => { if (f.kind !== 'spear') return 1.7*tune.husk_speed; const d = sub(f.p,P.p); return kindAt(f.p[0]+d[0]/l*.8,f.p[2]+d[2]/l*.8) >= WET ? 0 : lerp(4.6,1.4,smooth(2.9,4.0,l))*tune.husk_speed; };
/* In and out: he gathers where he stands, is at you in a third of a second, and gone again before you can answer. Only the lance carries him too far */
const spearSteps = (f, m, t, a, l) => t < a-(m.ok ? .30 : .42) ? l > m.free ? 2.6 : m.ok && !m.shove && l < 3.5 ? -gives(f,l)*.8 : 0 : t < a+m.b ? l > m.keep || !m.ok && misses(f,m,sub(P.p,f.p),l) ? m.ok ? 8.5 : 10.5 : 0 : m.back && t > a+m.b+.08 ? -gives(f,l) : 0;
/* The shaft across your chest: no wound, but you are back where the point is, and it is coming */
function shoved(f, n) { f.mv = { ...f.mv, c:.12, next:'check' }; stop = max(stop,tune.hit_stop); shake = .3; sound('bash'); buzz(30); spend(18); knock(P,n,6); P.dive = false; P.chain = 0; P.flow = 0; go('hurt'); P.v = mulv(n,11); }
/* [when: 0 to 1 gathers, 1.5 the blow lands, 2 to 3 back again], right hand x y z, the spear's turn and rise, how far the hands are apart, hips y z, lean, twist, left foot, right foot. The shaft slides through the left hand */
const YARI = {
  poke:[[0,-.27,1.0,.02,.16,.32,.46,.92,0,.10,-.18,.22,-.25],[.6,-.34,1.0,-.34,.14,.36,.76,.86,-.12,.02,-.60,.24,-.36],[1,-.35,.98,-.40,.12,.40,.80,.84,-.16,.0,-.68,.22,-.38],[1.5,-.12,1.16,.62,.0,.0,.20,.78,.26,.26,.30,.74,-.44],[2,-.10,1.17,.70,.0,.0,.16,.76,.30,.30,.36,.78,-.44],[2.3,-.32,1.02,-.20,.08,.15,.70,.84,.02,.10,-.40,.50,-.34],[3,-.27,1.0,.02,.16,.32,.46,.92,0,.10,-.18,.22,-.25]],
  reap:[[0,-.27,1.0,.02,.16,.32,.46,.92,0,.10,-.18,.22,-.25],[.6,.06,1.02,.14,1.35,.16,.50,.84,-.06,.08,.62,.24,-.30],[1,.12,1.04,.10,1.72,.12,.50,.80,-.08,.10,.86,.24,-.34],[1.5,-.10,.88,.44,.10,-.34,.44,.70,.12,.42,-.05,.52,-.36],[2,-.34,.92,.26,-1.20,-.22,.42,.72,.14,.36,-.60,.56,-.36],[2.35,-.40,.98,.16,-1.50,-.08,.42,.78,.10,.24,-.70,.52,-.34],[3,-.27,1.0,.02,.16,.32,.46,.92,0,.10,-.18,.22,-.25]],
  lance:[[0,-.27,1.0,.02,.16,.32,.46,.92,0,.10,-.18,.22,-.25],[.6,-.30,1.20,-.10,.10,1.05,.60,.86,-.14,.04,-.70,.30,-.40],[1,-.32,1.30,-.18,.08,1.22,.62,.80,-.20,.02,-.85,.30,-.46],[1.5,-.12,1.14,.66,.0,.0,.18,.70,.30,.40,.36,.88,-.52],[2,-.10,1.10,.72,.0,-.03,.16,.66,.34,.46,.40,.92,-.54],[2.6,-.12,1.02,.56,.05,-.10,.24,.70,.26,.40,.25,.80,-.46],[3,-.27,1.0,.02,.16,.32,.46,.92,0,.10,-.18,.22,-.25]],
  butt:[[0,-.27,1.0,.02,.16,.32,.46,.92,0,.10,-.18,.22,-.25],[.6,-.34,.96,-.22,.20,.75,.44,.86,-.08,-.02,-.75,.20,-.34],[1,-.34,.94,-.28,.22,.90,.44,.84,-.10,-.04,-.85,.18,-.34],[1.5,-.06,1.18,.52,.10,2.15,.40,.84,.22,.20,.45,.30,.30],[2,-.02,1.24,.58,.05,2.45,.40,.84,.26,.24,.60,.28,.42],[2.35,-.04,1.20,.50,.08,2.20,.42,.86,.20,.18,.45,.28,.36],[3,-.27,1.0,.02,.16,.32,.46,.92,0,.10,-.18,.22,-.25]] };
YARI.poke2 = YARI.check = YARI.poke;
function hisSpear(f, g, t, m, a) {
  const q = t < a-.09 ? t/(a-.09) : 0, p = t < a-.09 ? smooth(0,.72,q)*.93+.07*q : t < a+.09 ? 1+(t-a+.09)/.18 : 2+min(1,(t-a-.09)/max(.2,m.b+m.c-.09)), A = row(YARI[f.name] || YARI.poke,p), hold2 = p < 1 ? smooth(.65,.95,p) : 0, x = sin(clock*47+f.k)*.005*hold2;
  Object.assign(g,{ hR:[A[1]+x,A[2],A[3]], sw:ball3(A[4],A[5]), hip:[x,A[7],A[8]], lean:A[9], twist:A[10], pel:A[10]*.4, fL:[.15,.06,A[11]], fR:[-.17,.06,A[12]] }); f.gap = A[6]; if (p > 1 && p < 1.5) g.fL[1] = .06+.12*sin(PI*(p-1)*2);
}
/* Between his cuts: low, the point towards your eyes wherever you go. In a clash the shaft goes across */
function spearStands(f, g) {
  const t = clock*2.3+f.k, u = f.st === 'clash' ? sin(PI*min(1,f.t/.20)) : 0; f.gap = lerp(f.gap ?? .46,.46,.2); Object.assign(g,{ hR:[-.27+.10*u,(g.set2 === g.hip ? 1.06 : 1.0)+.10*u+.012*sin(t),.02+.10*u], sw:ball3(.16+.018*sin(t*.7)-(f.k%2 ? .8 : -.8)*u,.32+.02*sin(t*1.3)+.35*u) }); if (f.st === 'stalk') g.hip[1] -= .035;
}
