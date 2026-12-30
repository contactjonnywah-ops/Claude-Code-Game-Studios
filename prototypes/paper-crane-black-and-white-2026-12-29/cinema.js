// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: chapter cards and nothing else that stops the game =================
   A chapter begins on black with one sign, painted stroke by stroke, a drum for each. */
/* Signs in a square of 100. Each stroke: points it passes, then how wide. They are drawn, so no phone needs a font for them */
const SIGNS = {
  father:[[[36,8],[30,20],[14,34],9],[[62,9],[72,18],[86,32],10],[[74,34],[56,66],[12,94],11],[[24,38],[48,70],[92,94],13]],
  rain:[[[12,13],[50,11],[90,12],9],[[17,32],[17,62],[15,92],9],[[17,32],[52,30],[84,31],[84,70],[80,92],[70,86],10],[[50,12],[51,50],[50,90],10],[[29,46],[35,51],[38,57],8],[[29,66],[35,71],[38,78],8],[[62,46],[68,51],[72,57],8],[[62,66],[68,71],[72,78],8]],
};
/* One stroke of the brush through its points, u of it painted so far: it lands heavy, thins, and lifts off */
function paint(X, q, s, u, seed) {
  const pts = q.slice(0,-1), w = q[q.length-1], n = 26, at = t => { const k = t*(pts.length-1), i = min(pts.length-2,k|0), f = k-i, g = j => pts[clamp(j,0,pts.length-1)], c = d => { const [a,b,e,h] = [g(i-1)[d],g(i)[d],g(i+1)[d],g(i+2)[d]]; return .5*(2*b+(e-a)*f+(2*a-5*b+4*e-h)*f*f+(3*b-a-3*e+h)*f**3); }; return [c(0),c(1)]; }, L = [], R = [], odd2 = k => sin(seed*91.7+k*37.3)*.5;
  for (let k = 0; k <= n*u; k++) { const t = k/n, p = at(t), a = at(max(0,t-.02)), b = at(min(1,t+.02)), dx = b[0]-a[0], dy = b[1]-a[1], l = Math.hypot(dx,dy) || 1, e = w*.62*(1.12-.42*sin(PI*min(1,t*1.15))+.10*odd2(k))*(t > .86 ? 1-(t-.86)*4.6 : 1); L.push([p[0]-dy/l*e,p[1]+dx/l*e]); R.push([p[0]+dy/l*e,p[1]-dx/l*e]); }
  if (L.length < 2) return; X.beginPath(); for (const p of [...L,...R.reverse()]) X.lineTo(p[0]*s,p[1]*s); X.closePath(); X.fill();
}
function sign(X, k, x, y, s, t, c) { X.save(); X.translate(x-s/2,y-s/2); X.fillStyle = c; SIGNS[k].forEach((q,i) => { const u = clamp((t-i*.13)/.16,0,1); if (u > 0) paint(X,q,s/100,u,i+2); }); X.restore(); }

/* ---------- Chapters ---------- */
let card = null, plain = false; /* plain: the tests, which have no time for titles */ const chapter = (n,k,title,then) => { if (plain) return then?.(); card = { n, k, title, t:0, d:1.7+SIGNS[k].length*.13, struck:0, then }; letGo(); queue = []; word = null; };
/* one card for the whole chapter: he walks from place to place, and nothing cuts the walk in pieces */ const DUEL9 = ['','rain','The man in the rain'];
/* where a player can start from the menu */
const CHAPTERS = { [PART.farm]:'The farm', [PART.hamlet]:'The first village', [PART.river]:'The river', [PART.cliff]:'The cliff', [PART.camp]:'The camp', [PART.wood]:'Over the pass', [PART.night]:'The second village', [PART.gate]:'The lord’s house', [PART.lost]:BOSS };
function cardOver(W, H2) {
  const q = card, s = SIGNS[q.k].length, a = smooth(0,.14,q.t)*(1-smooth(q.d-.5,q.d,q.t)), size = min(H2*.50,W*.42), x = W*.5, y = H2*.42; X.globalAlpha = q.t > q.d-.5 ? a : 1; X.fillStyle = '#0b0908'; X.fillRect(0,0,W,H2); X.globalAlpha = a; sign(X,q.k,x,y,size*(1+q.t*.012),q.t-.25,Ink.SHU);
  const b = smooth(.35+s*.13,.8+s*.13,q.t)*a; X.globalAlpha = b; X.textAlign = 'center'; X.fillStyle = Ink.BONE; X.font = `500 ${clamp(H2*.060,18,30)}px ${Ink.FONT}`; X.fillText(q.title,x,y+size*.5+H2*.115); X.globalAlpha = 1;
}

/* ---------- While one of them is up, nothing else moves. Gives back true as long as it does ---------- */
function shown(dt) {
  if (card) { const q = card; q.t += dt; const n = SIGNS[q.k].length; while (q.struck < n && q.t > .25+q.struck*.13) { q.struck++; sound(q.struck === n ? 'don' : 'ka',q.struck === n ? 1.4 : .5); } if (q.t >= q.d || q.done && q.t > .5) { card = null; blink = 1; q.then?.(); } return true; }
  if (leaf) { leaf.t += dt; /* it is in his hand while he goes on: it folds up when he walks, and the song is played to its end */ if (leaf.t > 2.6 && P.speed > 1.5 || leaf.done || P.hp <= 0 || GANG.some(f => f.hp > 0 && f.st === 'attack')) leaf.d = min(leaf.d,leaf.t+.6); if (leaf.t >= leaf.d) leaf = null; } return false;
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
const skip2 = () => { const q = card; if (q) q.done = true; return !!q; };
