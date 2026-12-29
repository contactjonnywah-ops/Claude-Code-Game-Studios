// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: the bridge goes up behind him =================
   Tetsu is dead, so the men on the far bank light the powder under the bridge. It goes piece by piece, from behind, a little faster than he walks. */
const SPAN = DECKS[1], PIECES = 6, GAP5 = .40; let run5 = null, strip5 = null, off5 = 0;
const mapDir = (x,z) => norm(sub(toFlat(x,z),toFlat(0,0))), alongSpan = p => { const [x,z] = flatTo(p[0],p[2]); return abs(z-SPAN.a[1]) < SPAN.w/2+4 ? (x-SPAN.a[0])/(SPAN.b[0]-SPAN.a[0]) : -9; };
/* takes the first part of the bridge away: for the picture, for his feet and for everybody's way */
function respan(cut) {
  if (!strip5) { strip5 = []; for (let c = 0; c < G*G; c++) { const x = (c%G+.5)*2-G, z = ((c/G|0)+.5)*2-G; if (deckAt(x,z) > -1e8 && x > SPAN.a[0]-1 && x < SPAN.b[0]+1 && abs(z-SPAN.a[1]) < 12) strip5.push([c,(x-SPAN.a[0])/(SPAN.b[0]-SPAN.a[0]),kind[c],farWide[c]]); } }
  SPAN.cut = cut; const l = SPAN.b[0]-SPAN.a[0]; for (const [c,u,k,w] of strip5) { kind[c] = cut && u < cut ? WET : k; farWide[c] = cut && u < cut ? -1 : cut ? min(w,(u-cut)*l) : w; }
}
function pieceGoes(k) {
  const a = k/PIECES, b = (k+1)/PIECES, x = lerp(SPAN.a[0],SPAN.b[0],(a+b)/2), c = toFlat(x,SPAN.a[1]), w = set(c), near5 = len(sub(c,P.p)); DEMO.blast?.([w[0],w[1]-2.5,w[2]],.5); /* under the planks: it must not blind him */ if (!k) DEMO.flash?.(true); ground(c,1.2); shake = max(shake,clamp(1.3-near5*.06,.3,1)); cam.kick = 1; buzz([60,20,80]); hearth = 1; sound('break',1.2);
  const y5 = (deckAt(x,SPAN.a[1])-base)/SIZE, away5 = mapDir(1,0), side5 = mapDir(0,1); /* planks fly from where the bridge was, not from the river below */
  for (const f of [...fallen,...GANG]) if (f.hp <= 0 && f.p[1] > -9) { const u = alongSpan(f.p); if (u > a-.02 && u < b+.02) { spray(add(f.p,UP,.3),UP,420,6,.8); f.p = [0,-60,0]; f.b = null; } }
  for (let i = 0; i < 9; i++) { const p = add(add(c,away5,some(1.8)[0]),side5,some(3.6)[0]), d = norm(some(1)), v = add(add(mulv(some(1),4),UP,5+rng()*6),away5,2+rng()*3); props.push({ a:add(add(p,d,.7),UP,.4), b:add(add(p,d,-.7),UP,.4), va:add(v,some(3)), vb:add(v,some(3)), L:1.4, k:1, arm:'stake', c:i%2 ? PLANK : PLANK2, t:0 }); }
  for (let i = 0; i < 40; i++) bit(add(add(c,away5,some(2)[0]),side5,some(3)[0]),[some(9)[0],3+rng()*8,some(9)[2]],.7+rng()*.8,.04+rng()*.09,i%3 ? PLANK : [1,.55,.15],i%3 ? 0 : 1);
  respan(b); 
}
const east5 = () => { P.yaw = cam.yaw = atan2(...(d => [d[0],d[2]])(mapDir(1,0))); cam.pitch = tall() ? .11 : .15; cam.vy = 0; };
function lightsIt() { run5 = { t:-1.5, k:0, front:-9 }; }
function bridged(dt) {
  if (!tale || at2 !== 9) { run5 = null; return; } if (!run5) return; const L5 = SPAN.b[0]-SPAN.a[0], u = alongSpan(P.p), z5 = SPAN.a[1];
  if (run5.t < 0) { if (scene || P.st !== 'ground' || (run5.t += dt) < 0) return; run5.t = 0; /* he stands on it when it is lit, wherever Tetsu fell */ P.p = toFlat(SPAN.a[0]+L5*.30,z5); P.v = [0,0,0]; east5(); word = null; queue = []; sound('warn',1.1); sound('spray',.6);
    show2([{ eye:[SPAN.a[0]-7,3.0,z5+4.5], eye2:[SPAN.a[0]-5,2.2,z5+4], at:[SPAN.a[0]+L5*.30,3,z5], d:1.9, say:'Ronin: Light it! Drop him in the river!', fov:.6 }],() => { if (!run5) return; run5.front = -.10; east5(); say('Run!',1.2); }); run5.spark = -.12; return; }
  if (scene && !scene.dash) { run5.spark += dt*.13; sparks5(run5.spark,L5,z5); return; }
  run5.front += dt*5.3*SIZE/L5; sparks5(run5.front+.10,L5,z5);
  while (run5 && run5.k < PIECES && run5.front >= (run5.k+.5)/PIECES) pieceGoes(run5.k++);
  if (P.hp > 0 && u >= 0 && u < (SPAN.cut || 0) && P.p[1] < 4) { P.safe = toFlat(0,z5); hurt(1,mapDir(1,0),true); drown(); if (P.hp > 0) say('He falls in with the bridge.',1.8); run5.wet = true; }
  if (!run5.wet && !run5.shot && u > .93 && P.hp > 0 && run5.k < PIECES) { run5.shot = true; east5(); run5.front = max(run5.front,.52); show2([{ eye:[SPAN.b[0]+19,1.6,z5+3.4], eye2:[SPAN.b[0]+21,1.8,z5+3.8], at:[SPAN.b[0]-3,4,z5], d:1.5, say:'', fov:.62 }],() => { east5(); say('The bridge is gone.',1.8); }); scene.dash = true; }
  if (scene?.dash) slow = max(slow,.10);
  if (run5.k >= PIECES && !scene) { if (P.hp > 0 && !run5.shot) say('The bridge is gone.',1.8); run5 = null; }
}
function sparks5(u, L5, z5) { const x = SPAN.a[0]+L5*clamp(u,0,1); if (deckAt(x,z5) > -1e8) for (let i = 0; i < 2; i++) bit(add(toFlat(x,z5),UP,.15),[some(2)[0],2+rng()*3,some(2)[2]],.4,.03+rng()*.03,[1,.7,.25],1); }
