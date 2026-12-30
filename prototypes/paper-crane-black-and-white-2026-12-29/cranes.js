// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Paper Crane: what she leaves behind =================
   Kana folds her cranes out of the sheets with her father's song. Each one gives a line of it back (sheet.js). They lie all through the game: three in this chapter, the other lines wait for the ones after it.
   Near one that has not been found its first note is heard now and then, from where it lies. Nothing on the screen says so. */
/* a line: [semitones above the first string, beats] */
const SONG = [
  [[7,1],[8,.5],[7,.5],[5,1],[7,2]], [[5,1],[7,.5],[5,.5],[1,1],[0,2]], [[0,1],[1,.5],[5,.5],[7,1],[8,1],[7,2]], [[12,1],[8,.5],[7,.5],[5,1],[1,1],[0,2]],
  [[12,1],[13,.5],[12,.5],[8,1],[7,2]], [[8,1],[7,.5],[5,.5],[7,1],[1,2]], [[5,1],[1,.5],[0,.5],[-4,1],[0,3]]], SLOW = .62;
/* where they lie, in studs, and how high above the ground, in metres */
const CRANES = [[159.6,28.4,.06],[GRASS[0],GRASS[1],1.77],[54,-19,1.92],[58,57,.5,1,true]];
const cranes = new Set((() => { try { return JSON.parse(localStorage.getItem('film-cut-cranes')) || []; } catch { return []; } })()); let singing = 0, calls = 0;
/* plays line k from wait on and says how long it takes */
function line(k, wait = 0, v = .8) { let t = wait; for (const [n,b] of SONG[k]) { DEMO.cue?.('koto',t,n,v); if (b > 1) DEMO.cue?.('koto',t,n-12,v*.45); t += b*SLOW; } return t-wait; }
function keepCranes() { if (!posed) try { localStorage.setItem('film-cut-cranes',JSON.stringify([...cranes])); } catch {} }
function foundCrane(k) { if (cranes.has(k)) return; cranes.add(k); keepCranes(); singing = clock+6; opens(k); }
function seeksCranes(fighting) {
  if (at2 >= ROAD || fighting || scene) return; let best = null, d = 16; CRANES.forEach((q,k) => { if (cranes.has(k) || q[4] /* he is given that one */ || landOf(at2) !== (q[3] || 0)) return; const l = near2(q); if (l < d) { d = l; best = k; } }); if (best === null) return;
  if (d < 1.7 && P.st === 'ground' && !GANG.some(f => f.hide && f.hp > 0)) /* it was put there for him to find: first the men in the grass */ return foundCrane(best); if (clock < singing || (calls -= 1/60) > 0) return; calls = 3.4; const p = toFlat(...CRANES[best]), a = atan2(p[0]-P.p[0],p[2]-P.p[2])-cam.yaw; DEMO.cue?.('koto',0,SONG[best][0][0],.12+.4*(1-d/16),-.7*sin(a));
}
/* A folded crane: two wings that stir in the wind, neck and beak, tail; her father's writing across the wings */
function crane(F, u) { const paper = [.93,.90,.80], ink = [.10,.09,.10], s = 1.25, z = 0, flap = .10*sin(clock*2.3+u)+.05*sin(clock*5.1+u*2), c3 = (p,q,c,...r) => on('cone',F,mulv(p,s),mulv(q,s),c,...r,.22);
  c3([0,.075,z],[.10,.15,.20],paper,0,0,0); c3([0,.05,z],[.09,.09,.19],[.80,.76,.66],PI,0,0);
  for (const e of [-1,1]) { const a = -e*(1.15+flap); c3([e*.13,.14+flap*-.09,z],[.19,.27,.014],paper,0,0,a); for (const i of [-1,0,1]) on('cube',F,mulv([e*(.10+.012*abs(i)),.128,z+i*.032],s),mulv([.10,.004,.010],s),ink,0,0,-e*(flap-.42)); }
  const fold = (a,b,r,c = paper) => seg(at(F,mulv(a,s)),at(F,mulv(b,s)),r,c,'cone',.18); fold([0,.06,.02],[0,.27,.17],.036); fold([0,.235,.150],[0,.185,.245],.026); fold([0,.06,-.02],[0,.27,-.21],.036); }
function drawCranes() { CRANES.forEach(([x,z,y,q4],k) => { if (cranes.has(k) || k === 3 || at2 >= ROAD || k === 2 && at2 < PART.cliff || landOf(at2) !== (q4 || 0)) return; const p = toFlat(x,z); if (len(sub(p,P.p)) > 45 && !scene) return; const a = k*2.1+.12*sin(clock*1.3+k); crane(frame(add(p,UP,y),[sin(a),0,cos(a)]),k); }); }

/* The persimmon tree at the farm, with his son's kite in the fork */
const TREE = [166.4,16.4]; function plantTree() { const BARK = [.24,.19,.15], tips = [[1.15,3.35,.25],[.55,3.75,-.35],[-.95,3.15,.15],[-.45,3.75,.40],[.10,3.95,.05]];
  stand2(...TREE,-.5,F => { pole(F,[0,-.8,0],[.06,1.55,0],.13,BARK); pole(F,[.06,1.5,0],[.65,2.75,.10],.080,BARK); pole(F,[.06,1.5,0],[-.55,2.70,.05],.075,BARK); for (const [k,q] of tips.entries()) pole(F,k < 2 ? [.62,2.7,.10] : k < 4 ? [-.53,2.65,.05] : [.62,2.7,.10],q,.035,BARK);
    for (let k = 0; k < 46; k++) { const q = tips[k%5], r = i => (some2(k*3+i)-.5)*1.25; rock(F,[q[0]+r(1),q[1]+r(2)*.55,q[2]+r(3)],[.34,.05,.26],[[.62,.22,.08],[.72,.36,.10],[.50,.16,.08]][k%3],r(4),k,r(5)); } for (let k = 0; k < 9; k++) { const q = tips[k%5]; on('ball',F,[q[0]+(some2(k)-.5)*.8,q[1]-.28-.2*some2(k+5),q[2]+(some2(k+9)-.5)*.7],[.13,.12,.13],[.95,.40,.08],0,0,0,.12); } });
  stand2(...TREE,-.5,F => kite(turned(F,at(F,[.05,1.35,.12]),-.18,.1,.35),.9),k => k < 2); }

/* His drum, slung low on his back beside the kite, the two sticks under its rope */
function carryDrum(T) { const [a,b] = P.soft?.hangs || [0,0] /* it swings on its strap */, D = turned(T,at(T,[-.13+.18*a,-.07+.10*a*a,-.235-.12*max(0,b)]),-b*.6,.10,PI/2+.16+a), WOOD3 = [.30,.085,.055], SKIN3 = [.86,.80,.66]; on('pipe',D,[0,0,0],[.27,.25,.27],WOOD3); for (const e of [-1,1]) { on('pipe',D,[0,e*.130,0],[.29,.020,.29],SKIN3); on('ball',D,[0,e*.141,0],[.10,.006,.10],[.55,.46,.34]); }
  for (let k = 0; k < 10; k++) { const a = k/10*TAU, b = a+TAU/20; seg(at(D,[cos(a)*.142,-.13,sin(a)*.142]),at(D,[cos(b)*.142,.13,sin(b)*.142]),.007,ROPE,'pipe'); } for (const e of [0,1]) seg(at(D,[-.03+e*.06,-.20,-.152]),at(D,[.03-e*.03,.21,-.152]),.011,PLANK,'pipe');
  const s = [[-.17,.02,-.15],[-.215,.10,.02],[-.05,.27,.165],[.13,.47,.09],[.12,.50,-.10],[.04,.30,-.19]]; for (let k = 1; k < s.length; k++) seg(at(T,s[k-1]),at(T,s[k]),.016,ROPE,'pipe'); }
