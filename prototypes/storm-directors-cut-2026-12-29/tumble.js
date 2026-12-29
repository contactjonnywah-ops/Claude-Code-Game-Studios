// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: rocks from above =================
   While he climbs, the men at the top send boulders down on him. Each one rolls down the way he came up. A leap to the side, or letting go, saves him. */
const boulders3 = [], CLIFF = 6; let sent = 0, send3 = 0;
const incline = (x,z) => { const s = slopeAt2(x,z), g = Math.hypot(...s) || 1; return [s[0]/g,s[1]/g,g]; };
function sends3(side = 0) {
  let [x,,z] = P.p; const way3 = [[x,z]]; { const [a,b] = incline(x,z); x += b*side; z -= a*side; way3[0] = [x,z]; }
  for (let k = 0, over4 = 0; k < 40 && over4 < 3; k++) { const [a,b,g] = incline(x,z), d = .55/Math.hypot(1,g); x += a*d; z += b*d; if (kindAt(x,z) >= WET) break; way3.unshift([x,z]); if (kindAt(x,z) !== ROCK) over4++; }
  if (way3.length < 9) return false; sent++; boulders3.push({ way:way3, u:0, v:2.5, p:[...way3[0]], y:0, vy:0, r:.42+rng()*.16, spin:0, d:[0,0,1], look:rng(), t:0, side }); sound('slam',.5); sound('tumble',.6); buzz([15,30,15]); return true;
}
function shatters(q) { const c = [q.p[0],.3,q.p[1]]; sound('tumble',1); sound('thud',1.2); ground(c,.8); for (let k = 0; k < 16; k++) bit(add(c,some(.5)),[some(5)[0]+q.d[0]*3,1.5+rng()*4,some(5)[2]+q.d[2]*3],.7+rng()*.6,.05+rng()*.09,rng() < .5 ? GREY : [.38,.37,.35]); }
const under3 = () => tale && at2 === CLIFF && !scene && GANG.some(f => f.hp > 0);
function tumbles(dt) {
  if (tale && at2 === CLIFF && P.st !== 'ground' && P.st !== 'attack') for (const f of GANG) if (f.hp > 0 && f.st === 'stalk') f.st = 'wait'; /* nobody fights over the edge */
  const up4 = P.st === 'climb' && P.hp > 0 && under3() && GANG[0].hp > 0 && GANG[1].hp > 0 && !GANG.some(f => f.hp > 0 && flat(sub(f.p,P.p)) < 4.4);
  if (up4) { if ((send3 -= dt) <= 0) { const n = sent%3; if (sends3(n === 1 ? 0 : (rng() < .5 ? 1 : -1)*(n ? .4 : 1.9))) { if (sent === 1) say('Ronin: Something’s down there. Roll a rock on it.',2); send3 = 1.9+rng()*.7; } else send3 = .5; } } else send3 = max(send3,.8);
  for (let i = boulders3.length; i--;) {
    const q = boulders3[i]; q.t += dt; const was = q.p, [,,g] = incline(...q.p), fast = 1/Math.hypot(1,g); q.v = min(11,q.v+dt*(g > .3 ? 9 : -14)); let go4 = q.v*dt;
    if (q.u < q.way.length-1.01) { const k = q.u|0, a = q.way[k], b = q.way[k+1], l = Math.hypot(a[0]-b[0],a[1]-b[1])/fast; q.u += go4/max(.05,l); const n = min(q.way.length-1,q.u), j = min(q.way.length-2,n|0); q.p = [lerp(q.way[j][0],q.way[j+1][0],n-j),lerp(q.way[j][1],q.way[j+1][1],n-j)]; }
    else { const [a,b] = incline(...q.p); q.p = [q.p[0]-a*go4*fast,q.p[1]-b*go4*fast]; }
    const m = [q.p[0]-was[0],0,q.p[1]-was[1]]; if (flat(m) > 1e-5) q.d = norm(m); q.spin += go4/q.r; if (rng() < dt*45) bit(add([q.p[0],.1,q.p[1]],some(.5)),add(mulv(q.d,q.v*.25),some(1.4)),.5+rng()*.4,.03+rng()*.07,rng() < .4 ? [.62,.57,.48] : [.35,.33,.30]); q.vy -= 14*dt; q.y += q.vy*dt; if (q.y <= 0) { q.y = 0; if (q.v > 4) { q.vy = 1.2+rng()*1.8; sound('thud',.5); for (let k = 0; k < 4; k++) bit([q.p[0],.1,q.p[1]],[some(2)[0],1+rng()*2,some(2)[2]],.5,.03+rng()*.04,GREY); } }
    if (!q.did && P.hp > 0 && !scene) { const h = (H(...q.p)-H(P.p[0],P.p[2]))/SIZE+q.y+q.r-P.p[1]-(P.st === 'climb' ? .5 : .9), l = Math.hypot(q.p[0]-P.p[0],q.p[1]-P.p[2],h); if (l < .62+q.r*.6) { q.did = true; if (P.calm > .9 && !(P.st === 'climb' && P.dash > 0)) { hurt(1,q.d); sound('bash',1.2); shake = .6; q.vy = 3; } } else if (l < 2 && P.dash > 0 && !q.told) { q.told = true; say('Close.',.7); slow = max(slow,.12); } }
    if (q.t > 6 || q.v < 1.5 || kindAt(...q.p) >= WET || wallAt(...q.p) < -.2 && kindAt(...q.p) !== ROCK) { shatters(q); boulders3.splice(i,1); }
  }
}
function drawBoulders() { for (const q of boulders3) { const ax = [q.d[2],0,-q.d[0]], up = norm(add(mulv(UP,cos(q.spin)),q.d,sin(q.spin))); rock(frame([q.p[0],q.y+q.r*.9,q.p[1]],norm(cross(ax,up)),up),[0,0,0],[q.r*2.1,q.r*1.8,q.r*1.9],q.look < .5 ? [.23,.22,.21] : [.29,.26,.23]); const l = shapes.stone.list; l[l.length-5] = max(1.6,World.height(...flatTo(...q.p))); /* its own ground: it does not lean with the rock */ } }
/* where the next one comes from, while it is out of the picture */
function boulderOver(W) { for (const q of boulders3) { if (q.did) continue; const s = seen([q.p[0],(H(...q.p)-base)/SIZE,q.p[1]]), h = (H(...q.p)-H(P.p[0],P.p[2]))/SIZE; if (h < .5 || !s) continue; const x = clamp(s[0],40,W-40), y = max(78,min(s[1]-24,170)), k = .6+.4*sin(clock*18); X.globalAlpha = .45+k*.55; for (const [w,c] of [[19,'rgba(18,14,12,.75)'],[11,SHU4]]) { Ink.brush(X,x-26,y-18,x,y,w,3,c); Ink.brush(X,x+26,y-18,x,y,w,4,c); } X.globalAlpha = 1; } }
const SHU4 = Ink.SHU;
