// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: the man behind the shield =================
   A board of oak as high as his chest. From the front nothing gets through: strikes, arrows, the thrown spear.
   Kick him over, let him strike first and turn it aside, get behind him, or bring the heavy down on it: two of them split it, the hammer needs one. */
const shielded = f => f.kind === 'shield' && f.wall !== 0 && f.hp > 0, OAK = [[.44,.33,.21],[.39,.29,.18],[.47,.36,.24],[.40,.30,.19]]; let shieldTold = 0;
const awed = () => { for (const f of GANG) if (shielded(f) && f.st === 'stalk' && P.st === 'attack' && P.mv?.slow && P.t < contact()+.1) { f.think = max(f.think,.3); f.braced = clock+.35; } }; /* he crouches behind it when something heavy comes */
const upWall = f => shielded(f) && !floored(f) && !['open','reel','stagger','stuck','gone'].includes(f.st) && !(f.st === 'attack' && f.due <= 0);
/* is he covered from this side? n: which way the blow goes */
const covered = (f,n) => upWall(f) && sin(f.yaw)*n[0]+cos(f.yaw)*n[2] < -.25;
function onWood(f, n, from, m, k) { /* true: the board took it */
  if (!covered(f,n) || ['pin','crit','draw'].includes(k)) return false; const heavy2 = m.big && m.slow || k === 'fin' || k === 'smash', w = heavy2 ? hold().blunt ? 2 : 1 : 0; f.wall = (f.wall ?? 2)-w; const c = add(add(f.p,UP,1.05),n,-.48); sound('block',1); sound('ka',.9); stop = max(stop,tune.hit_stop*(w ? 1.4 : .8)); shake = max(shake,w ? .4 : .18); buzz(w ? 40 : 14); f.flash = .4; if (w) f.braced = clock+.9; owe('cut',.6);
  for (let i = 0; i < (w ? 16 : 6); i++) bit(c,add(add(mulv(n,-1-rng()*2.5),UP,rng()*2.5),some(2)),.5+rng()*.4,.015+rng()*(w ? .06 : .03),OAK[i%4]); knock(P,mulv(n,-1),w ? 1.5 : 2.6); f.v = add(f.v,n,w ? 2.6 : 1.1); chainUp(w ? 'Splinters' : 'Wood'); if (!w) { P.chain = 0; P.flow = max(0,(P.flow || 0)-1); if (f.st === 'stalk') f.think = min(f.think,.25); if (clock-shieldTold > 9) { shieldTold = clock; say('The shield is solid oak. Kick him, or use a heavy strike',1.8); } }
  if (f.wall <= 0) splits3(f,n); return true;
}
function splits3(f, n) { f.wall = 0; const c = add(add(f.p,UP,1.0),n,-.45), s = [n[2],0,-n[0]]; sound('break',1.2); sound('bash',1); for (const e of [-1.5,-.5,.5,1.5]) { const a = add(add(c,s,e*.16),UP,.5), b = add(add(c,s,e*.16),UP,-.5), v = add(add(mulv(s,e*2.4),n,1.5+rng()*2),UP,2.5+rng()*2); props.push({ a, b, va:add(v,some(3)), vb:add(v,some(3)), L:1, k:1, arm:'board', c:OAK[(e+1.5)|0], t:0 }); }
  for (let i = 0; i < 22; i++) bit(c,add(add(mulv(n,1+rng()*4),UP,1+rng()*4),some(3)),.7,.02+rng()*.06,OAK[i%4]); shake = max(shake,.55); if (f.hp > 0 && !floored(f)) Object.assign(f,{ st:'reel', t:0, guard:0, ft:null, v:mulv(n,4) }); tag('Split',c,true); inTime(1); cry('hurt',f,.8); }
function wallStands(f, g) { const at5 = f.st === 'attack', u = at5 ? .6 : 0; g.hL = [lerp(.10,.30,u),lerp(1.06,1.0,u),lerp(.47,.34,u)]; if (!at5) { g.hR = [-.34,1.16,.02]; g.sw = [-.22,.86,.30]; g.hip = [0,.80,0]; g.lean = .14; g.twist = .22; } }
function drawWall(f) { if (!shielded(f) || !f.b || f.p[1] < -9 || f.st === 'gone') return; const B = f.b.g || f.b.p, T = trunk(B).T, up4 = floored(f) || f.st === 'reel', z = up4 ? T.z : norm([sin(f.yaw),-.10,cos(f.yaw)]), y = up4 ? T.y : UP, F = frame(add(add(B[HAL],z,.07),y,-.06),z,y);
  for (let i = 0; i < 4; i++) cube(F,[(i-1.5)*.155,.015*(i%2),0],[.150,1.10-.05*(i%2),.035],OAK[i],0,0,0); for (const h of [-.34,.36]) cube(F,[0,h,.022],[.63,.055,.022],SOOT); if ((f.wall ?? 2) < 2) for (const [x,h,t] of [[-.08,.16,.5],[.05,-.05,-.4],[.16,.22,.7]]) cube(F,[x,h,.024],[.022,.34,.012],[.09,.07,.06],0,0,t); else { for (const t of [0,PI/2]) cube(F,[0,.03,.023],[.05,.26,.014],[.78,.74,.64],0,0,t+PI/4); } }
function drawBoard(K, c = OAK[0]) { cube(K,[0,0,.5],[.15,.035,1.0],c); }
