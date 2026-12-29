// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: chapter cards and the names of the men worth naming =================
   A chapter begins on black with one sign, painted stroke by stroke, a drum for each. Before a great fight the picture stops on the man and his name is thrown across it. */
/* Signs in a square of 100. Each stroke: points it passes, then how wide. They are drawn, so no phone needs a font for them */
const SIGNS = {
  father:[[[36,8],[30,20],[14,34],9],[[62,9],[72,18],[86,32],10],[[74,34],[56,66],[12,94],11],[[24,38],[48,70],[92,94],13]],
  river:[[[24,12],[25,52],[10,90],11],[[51,18],[52,46],[51,76],10],[[80,8],[81,50],[80,94],12]],
  mountain:[[[50,8],[51,48],[50,82],13],[[16,42],[17,64],[17,84],[84,82],10],[[84,38],[85,62],[84,92],11]],
  fire:[[[20,34],[25,44],[23,56],10],[[82,28],[78,42],[68,52],9],[[51,8],[50,54],[10,94],12],[[51,46],[66,76],[94,92],13]],
  rain:[[[12,13],[50,11],[90,12],9],[[17,32],[17,62],[15,92],9],[[17,32],[52,30],[84,31],[84,70],[80,92],[70,86],10],[[50,12],[51,50],[50,90],10],[[29,46],[35,51],[38,57],8],[[29,66],[35,71],[38,78],8],[[62,46],[68,51],[72,57],8],[[62,66],[68,71],[72,78],8]],
  tree:[[[10,32],[50,31],[92,30],11],[[50,6],[51,50],[50,94],13],[[48,34],[34,58],[8,78],10],[[52,34],[68,58],[94,78],13]],
  gate:[[[14,10],[15,50],[13,94],10],[[14,12],[30,11],[42,11],[42,42],9],[[15,27],[28,27],[41,27],7],[[15,42],[28,42],[41,42],7],[[58,11],[58,28],[58,42],9],[[58,12],[74,11],[87,11],[87,60],[86,92],[74,84],11],[[59,27],[72,27],[86,27],7],[[59,42],[72,42],[86,42],7]],
  sword:[[[18,22],[50,20],[80,19],[76,60],[68,88],[54,78],13],[[48,22],[42,56],[12,92],12]],
  night:[[[50,4],[54,10],[56,16],9],[[8,22],[50,21],[92,20],10],[[34,26],[24,48],[8,66],9],[[24,46],[25,70],[24,94],10],[[62,28],[56,44],[42,60],9],[[56,38],[80,37],[72,62],[38,94],10],[[54,54],[60,60],[64,66],7],[[52,60],[68,78],[92,94],12]],
  child:[[[22,14],[52,13],[76,14],[62,30],[50,38],10],[[50,38],[60,64],[52,92],[36,84],12],[[8,52],[50,49],[94,51],10]],
};
/* One stroke of the brush through its points, u of it painted so far: it lands heavy, thins, and lifts off */
function paint(X, q, s, u, seed) {
  const pts = q.slice(0,-1), w = q[q.length-1], n = 26, at = t => { const k = t*(pts.length-1), i = min(pts.length-2,k|0), f = k-i, g = j => pts[clamp(j,0,pts.length-1)], c = d => { const [a,b,e,h] = [g(i-1)[d],g(i)[d],g(i+1)[d],g(i+2)[d]]; return .5*(2*b+(e-a)*f+(2*a-5*b+4*e-h)*f*f+(3*b-a-3*e+h)*f**3); }; return [c(0),c(1)]; }, L = [], R = [], odd2 = k => sin(seed*91.7+k*37.3)*.5;
  for (let k = 0; k <= n*u; k++) { const t = k/n, p = at(t), a = at(max(0,t-.02)), b = at(min(1,t+.02)), dx = b[0]-a[0], dy = b[1]-a[1], l = Math.hypot(dx,dy) || 1, e = w*.62*(1.12-.42*sin(PI*min(1,t*1.15))+.10*odd2(k))*(t > .86 ? 1-(t-.86)*4.6 : 1); L.push([p[0]-dy/l*e,p[1]+dx/l*e]); R.push([p[0]+dy/l*e,p[1]-dx/l*e]); }
  if (L.length < 2) return; X.beginPath(); for (const p of [...L,...R.reverse()]) X.lineTo(p[0]*s,p[1]*s); X.closePath(); X.fill();
}
function sign(X, k, x, y, s, t, c) { X.save(); X.translate(x-s/2,y-s/2); X.fillStyle = c; SIGNS[k].forEach((q,i) => { const u = clamp((t-i*.13)/.16,0,1); if (u > 0) paint(X,q,s/100,u,i+2); }); X.restore(); }

/* ---------- Chapters ---------- */
let card = null, plain = false; /* plain: the tests, which have no time for titles */ const chapter = (n,k,title,then) => { if (plain) return then?.(); card = { n, k, title, t:0, d:2.9+SIGNS[k].length*.13, struck:0, then }; letGo(); queue = []; word = null; };
const CHAPTERS = { [PART.farm]:['One','father','Father'], [PART.hamlet]:['Two','child','The open place'], [PART.river]:['Three','river','The river'], [PART.cliff]:['Four','mountain','The cliff'], [PART.camp]:['Five','fire','Under the falls'], [PART.wood]:['Six','tree','Over the pass'], [PART.night]:['Seven','night','The tenth place'], [PART.gate]:['Eight','gate','The lord’s house'], [PART.lost]:['Nine','sword',BOSS], [PART.duel]:['','rain','The man in the rain'] };
function cardOver(W, H2) {
  const q = card, s = SIGNS[q.k].length, a = smooth(0,.14,q.t)*(1-smooth(q.d-.5,q.d,q.t)), size = min(H2*.50,W*.42), x = W*.5, y = H2*.42; X.globalAlpha = q.t > q.d-.5 ? a : 1; X.fillStyle = '#0b0908'; X.fillRect(0,0,W,H2); X.globalAlpha = a; sign(X,q.k,x,y,size*(1+q.t*.012),q.t-.25,Ink.SHU);
  const b = smooth(.35+s*.13,.8+s*.13,q.t)*a; X.globalAlpha = b; X.textAlign = 'center'; X.fillStyle = Ink.BONE; X.font = `500 ${clamp(H2*.060,18,30)}px ${Ink.FONT}`; X.fillText(q.title,x,y+size*.5+H2*.115); X.fillStyle = '#a89c8a'; X.font = `500 ${clamp(H2*.036,14,19)}px ${Ink.FONT}`; if (q.n) X.fillText(`Part ${q.n.toLowerCase()}`,x,y+size*.5+H2*.185); X.globalAlpha = 1;
}

/* ---------- Names ---------- */
let reveal = null; const known = new Set();
/* A place in front of him, low, to one side, from which he can be seen */
function announce(f, name, epithet) {
  if (plain || known.has(name)) return; known.add(name); const big = f === E, h = big ? 1.55 : 1.34, to = add(f.b ? [f.b.p[PEL][0],0,f.b.p[PEL][2]] : [f.p[0],0,f.p[2]],UP,h+(H(f.p[0],f.p[2])-base)/SIZE); let best = null;
  for (const r of [2.3,2.0,2.8]) for (const a of [.42,-.42,.75,-.75,.1,1.2,-1.2]) { const e = add(to,[sin(f.yaw+a)*r,-.42,cos(f.yaw+a)*r]); e[1] += max(0,.34-sight(e).d); if (!best && e[1] < to[1]+1.2 && sight(mix3(e,to,.5)).d > .12 && !veiled(e,to) && len(sub(e,P.p)) > .9) best = { e, side:a > 0 ? 1 : -1 }; } if (!best) return;
  reveal = { f, name, epithet, t:0, d:2.7, eye:best.e, at:to, side:best.side, base }; letGo(); sound('gong'); cry('kiai',f,.9,.12);
}
function revealView() { const r = reveal, u = smooth(0,.22,r.t), v = r.t/r.d, d = sub(r.eye,r.at), left = norm([d[2],0,-d[0]]), at3 = add(r.at,left,-r.side*.46), eye2 = add(r.at,d,lerp(1.55,1.0,u)-v*.07); return { eye:set(add(eye2,left,-r.side*.2),r.base), at:set(at3,r.base), fov:.66, roll:.055*r.side, R:40, near:true, raw:true, cut:true }; }
function revealOver(W, H2) {
  const r = reveal, u = smooth(.10,.34,r.t), out = 1-smooth(r.d-.18,r.d,r.t), h = H2*.10, z = clamp(W*.11,44,92), left = r.side > 0, x0 = left ? W*.04 : W*.96, x1 = lerp(x0,left ? W*.62 : W*.38,u); X.fillStyle = '#0b090a'; X.fillRect(0,0,W,h); X.fillRect(0,H2-h,W,h);
  X.globalAlpha = out; Ink.brush(X,x0,H2*.55,x1,H2*.515,z*1.5,4,'rgba(14,10,9,.90)'); Ink.brush(X,x0,H2*.55+z*.78,lerp(x0,left ? W*.50 : W*.50,smooth(.2,.5,r.t)),H2*.55+z*.70,z*.15,9,Ink.SHU);
  X.globalAlpha = out*smooth(.22,.40,r.t); X.textAlign = left ? 'left' : 'right'; const tx = left ? W*.07 : W*.93; X.fillStyle = Ink.BONE; X.font = `600 ${z}px ${Ink.FONT}`; X.fillText(r.name,tx,H2*.535+z*.30); X.globalAlpha = out*smooth(.55,.9,r.t); X.font = `500 ${clamp(z*.27,16,23)}px ${Ink.FONT}`; X.lineWidth = 4; X.lineJoin = 'round'; X.strokeStyle = 'rgba(10,9,10,.8)'; X.strokeText(r.epithet,tx,H2*.55+z*1.24); X.fillText(r.epithet,tx,H2*.55+z*1.24); X.globalAlpha = 1;
}

/* ---------- While one of them is up, nothing else moves. Gives back true as long as it does ---------- */
function shown(dt) {
  if (card) { const q = card; q.t += dt; const n = SIGNS[q.k].length; while (q.struck < n && q.t > .25+q.struck*.13) { q.struck++; sound(q.struck === n ? 'don' : 'ka',q.struck === n ? 1.4 : .5); } if (q.t >= q.d || q.done && q.t > .5) { card = null; blink = 1; q.then?.(); } return true; }
  if (leaf) { leaf.t += dt; if (leaf.t >= leaf.d || leaf.done && leaf.t > .5) { leaf = null; inp.hit = {}; } return true; }
  if (reveal) { reveal.t += dt; if (reveal.t >= reveal.d || reveal.done && reveal.t > .5) { reveal = null; inp.hit = {}; blink = .25; } return true; } return false;
}
/* ---------- Behind the title: the last night, the farmer in front of the camp, and those who wait for him there. It goes round until somebody presses Begin ---------- */
let posed = false, hold2 = []; const holds = () => { for (const [f,p] of hold2) { f.p = [...p]; f.v = [0,0,0]; if (f !== P) { f.think = 9; if (f.hp > 0 && !['stalk','wait'].includes(f.st)) f.st = f === E ? 'stalk' : 'wait'; } } P.hp = 3; };
function pose2() {
  posed = plain = true; setOut(PART.duel); plain = false; const a = toFlat(33,13), n = norm([.5,0,-.86]), s = [n[2],0,-n[0]]; P.p = inside(add(a,n,-3.4)); E.p = inside(add(a,n,3.6)); P.yaw = atan2(n[0],n[2]); E.yaw = P.yaw+PI; P.sheathed = false; P.st = 'ground'; P.on = true;
  GANG.slice(0,4).forEach((f,i) => { f.p = inside(add(add(a,n,4.6+i%2*1.1),s,[-3.4,-1.6,1.9,3.8][i])); Object.assign(f,{ hp:2, st:'wait', yaw:P.yaw+PI, b:null, kind:null, arm:i === 1 ? 'spear' : null, hide:0 }); }); base = H(P.p[0],P.p[2]);
  const see = (q,f,l,h) => { const p = add(add(q,n,f),s,l), w = set(p); return [w[0],h,w[2]]; }, m = mix3(P.p,E.p,.5);
  hold2 = [E,...GANG.slice(0,4)].map(f => [f,[...f.p]]); const p0 = [...P.p]; hold2.push([P,p0]);
  scene = { round:true, k:0, t:0, shots:[{ eye:see(P.p,-4.3,1.7,1.7), eye2:see(P.p,-3.7,1.3,2.2), at:see(E.p,.5,1.1,5.4), d:11, fov:.62, say:'' },{ eye:see(E.p,2.9,1.5,3.0), eye2:see(E.p,2.5,1.1,2.8), at:see(P.p,0,-1.6,5.0), d:11, fov:.58, say:'' }] };
}
/* The last man of a fight, for as long as time stands still: black shapes on red. A hard cut in and a hard cut out */
const lastOne = () => { const q = cam.film; return P.exec?.red && q?.eye ? 1 : tune.cam_cut && q?.last && q.eye && !q.k && !q.f.loss?.edge && q.t > HOLD.from-.04 && q.t < min(HOLD.to+.08,q.until) ? 1 : 0; };
const skip2 = () => { const q = card || leaf || reveal; if (q) q.done = true; return !!q; };
