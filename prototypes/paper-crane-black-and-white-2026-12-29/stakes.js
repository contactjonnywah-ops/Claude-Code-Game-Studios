// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: the stakes break =================
   A man thrown hard enough, or powder, brings a row of stakes down. It is gone after that: for him, for the others and for the picture. */
const felled = new Set(), STAKES = [1,2,3], ROWS = BLOCKS.length-4*(WALLS.length-1); let rewall = null;
const bare3 = k => { const w = Math.floor((k-ROWS)/4)+1; return k >= ROWS && felled.has(WALLS[w]); };
function breaks(w, go, k = 1) {
  if (felled.has(w)) return; felled.add(w); rewall?.(w); const [x,z,t,l] = w, c = toFlat(x,z), F = frame([c[0],0,c[2]],[sin(t+place.turn),0,cos(t+place.turn)]); sound('break',1.4); sound('bash',1.1); sound('slam',.6); shake = max(shake,.45); buzz(50); ground(F.o,.7); const n = go[0]*F.z[0]+go[2]*F.z[2] < 0 ? -1 : 1;
  for (let i = 0; i < 9; i++) { const u = (i/8-.5)*2*l, a = at(F,[u,0,0]), b = at(F,[u,1.7,0]), near2 = 1.5-abs(u)/l, v = add(mulv(F.z,n*(1.5+rng()*3)*near2*k),UP,1+rng()*3*k); props.push({ a, b, va:add(v,some(1)), vb:add(add(v,some(2)),mulv(F.z,n*(2+rng()*2)*k)), L:1.7, k:1, arm:'stake', c:i%2 ? PLANK : PLANK2, t:0 }); }
  for (let i = 0; i < 26; i++) bit(at(F,[(rng()-.5)*2*l,.3+rng()*1.3,0]),add(add(mulv(F.z,n*(2+rng()*5)*k),UP,1+rng()*4),some(2)),.6+rng()*.6,.03+rng()*.06,i%3 ? PLANK : PLANK2);
}
const stakeAt = (p, r) => STAKES.map(k => WALLS[k]).find(w => { if (felled.has(w)) return false; const q = toFlat(w[0],w[1]), t = w[2]+place.turn, d = sub(p,q); d[1] = 0; const u = d[0]*cos(t)-d[2]*sin(t), v = d[0]*sin(t)+d[2]*cos(t); return abs(u) < w[3]+r && abs(v) < .55+r; });
function mends() { if (felled.size) { felled.clear(); rewall?.(); } }
