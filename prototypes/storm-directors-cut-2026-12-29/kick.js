// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: what a swing does to the ground =================
   A blade that passes low takes leaves with it and bends the grass; the warhammer throws up dust where it comes down. */
const SWEEPS = { sword:[16,70], spear:[16,80], club:[20,95], hammer:[22,110] }; /* leaves from round his feet as he swings, and per second behind the tip while it is low */
let swung = null; const wind2 = [];
function kick(dt) {
  wind2.length = 0; if (P.st !== 'attack' || !P.tip || dt <= 0) { swung = null; return; } const s = swung && P.t >= swung.t && P.m === swung.m ? swung : swung = { m:P.m, t:0, tip:[...P.tip], hit:false, round:false }; s.t = P.t;
  const v = mulv(sub(P.tip,s.tip),1/dt), sp = len(v), [a,b] = times(), on = P.t > a-.06 && P.t < a+b+.12, h = P.tip[1]-P.p[1], [first,rate] = SWEEPS[arm]; s.tip = [...P.tip]; if (!P.on || scene) return; const at = set(P.tip), w = mulv(turnTo(v),SIZE); 
  if (on && !s.round && sp > 5) { s.round = true; const p = set(P.p); DEMO.fling?.(p[0],p[2],first,[w[0]*.22,w[2]*.22],4.2,.62); }
  if (on && sp > 6 && h < 1.5) { const n = rate*dt*clamp(sp/14,.4,1.5)*(1-h/1.9); DEMO.fling?.(at[0],at[2],Math.floor(n+Math.random()),[w[0]*.30,w[2]*.30],1.1,.7); const l = hypot(w[0],w[2]) || 1; wind2.push([at[0],at[2],w[0]/l*.8,w[2]/l*.8]); }
  if (arm === 'hammer' && !s.hit && P.t > a-.02 && h < .42 && v[1] < -1) { s.hit = true; ground(P.tip,P.m === 'crush' ? 1.15 : .8); }
}
/* something heavy comes down here */
function ground(p, k) { const [x,,z] = set(p), what = kindAt(p[0],p[2]); if (what === WET) return; DEMO.plume?.(x,z,k,what === ROCK); sound('land',.5+.5*k); shake = max(shake,.45*k); }
