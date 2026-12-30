// PROTOTYPE - NOT FOR PRODUCTION
/* ================= How a body gives way =================
   Every part of him weighs what it weighs: a trunk pulls an arm along, an arm hardly moves a trunk. His joints stop where joints stop.
   And whoever falls on somebody lies on him. */
const HEFT = [14,17,6,5,5,2.4,2.4,1.3,1.3,8,8,5,5,2.2,2.2,1], KIN = [[CHE,SHL],[CHE,SHR],[SHL,ELL],[SHR,ELR],[ELL,HAL],[ELR,HAR],[CHE,HEA],[PEL,HIL],[PEL,HIR],[HIL,KNL],[HIR,KNR],[KNL,FTL],[KNR,FTR]];
/* a and b apart along n by l: each gives way by the weight of the other */
const part9 = (p, a, b, n, l) => { const u = HEFT[b]/(HEFT[a]+HEFT[b]); p[a] = add(p[a],n,-l*u); p[b] = add(p[b],n,l*(1-u)); };
/* flesh is not string: what hangs on a joint is braked by it. More while there is life in the muscles */
function sinew(v, k) { for (const [a,b] of KIN) { const u = HEFT[b]/(HEFT[a]+HEFT[b]); for (let i = 0; i < 3; i++) { const d = (v[b][i]-v[a][i])*k; v[a][i] += d*u; v[b][i] -= d*(1-u); } } for (const q of v) { const d = sub(q,v[CHE]), l = len(d); if (l > 13) for (let i = 0; i < 3; i++) q[i] = v[CHE][i]+d[i]*13/l; } /* and no arm goes round faster than an arm can */ }
function joints(p, S, T, L) {
  const k = .35; for (const [h,n,e] of [[HIL,KNL,1],[HIR,KNR,-1]]) { const d = sub(p[n],p[h]), l = len(d) || 1, z = dot(d,L.z)/l, x = dot(d,L.x)/l*e; if (z < -.34) part9(p,h,n,L.z,(-.34-z)*l*k); if (x < -.30) part9(p,h,n,L.x,(-.30-x)*l*k*e); if (x > .72) part9(p,h,n,L.x,(.72-x)*l*k*e); const y = dot(d,T.y)/l; if (y > .12) part9(p,h,n,T.y,(.12-y)*l*k); /* nor does he fold up like a knife */ }
  for (const [s,m,h,e] of [[SHL,ELL,HAL,1],[SHR,ELR,HAR,-1]]) { const d = sub(p[m],p[s]), l = len(d) || 1, z = dot(d,T.z)/l; if (z < -.72) part9(p,s,m,T.z,(-.72-z)*l*k); /* nor through his own chest */ for (const i of [m,h]) { const q = sub(p[i],p[PEL]), y = clamp(dot(q,T.y),-.05,S.sh[1]), o = sub(q,mulv(T.y,y)), r = len(o), w = i === m ? S.r*1.25 : S.r*1.15; if (r < w) part9(p,CHE,i,r > .01 ? mulv(o,1/r) : mulv(T.x,e),(w-r)*k); } }
  { const d = sub(p[HEA],p[CHE]), l = len(d), y = dot(d,T.y)/(l || 1); if (l < .5 && y < .45) part9(p,CHE,HEA,T.y,(.45-y)*l*k); } /* a neck gives as far as the shoulder, no further */
  if (p.cut) return; /* chest against hips: half a right angle and no more */ const c = dot(T.x,L.x); if (c < .66) { const s = dot(cross(L.x,T.x),T.y) > 0 ? -1 : 1, a = (Math.acos(clamp(c,-1,1))-.85)*k*s; for (const [i,j,g] of [[SHL,SHR,a*.7],[HIL,HIR,-a*.3]]) { const m = mix3(p[i],p[j],.5); for (const q of [i,j]) { const d = sub(p[q],m); p[q] = add(p[q],cross(T.y,d),g); } } }
}
/* Nobody turns himself over in the air by his own joints: whatever turn or shove came out of putting them right is taken back. was: where everything stood before */
function unspun(p, was) {
  let W = 0; const c = [0,0,0], u = [0,0,0]; for (let i = 0; i < 15; i++) { const w = HEFT[i]; W += w; for (let k = 0; k < 3; k++) { c[k] += p[i][k]*w; u[k] += (p[i][k]-was[i][k])*w; } } for (let k = 0; k < 3; k++) { c[k] /= W; u[k] /= W; }
  let a = 1e-4, b = 1e-4, d = 1e-4, e = 0, g = 0, h = 0; const l = [0,0,0]; for (let i = 0; i < 15; i++) { const w = HEFT[i], [x,y,z] = sub(p[i],c), q = cross([x,y,z],sub(p[i],was[i])); a += w*(y*y+z*z); b += w*(x*x+z*z); d += w*(x*x+y*y); e -= w*x*y; g -= w*x*z; h -= w*y*z; for (let k = 0; k < 3; k++) l[k] += w*q[k]; }
  const A = b*d-h*h, B = g*h-e*d, C = e*h-g*b, det = a*A+e*B+g*C; if (!(det > 1e-9)) return; const o = [(A*l[0]+B*l[1]+C*l[2])/det,(B*l[0]+(a*d-g*g)*l[1]+(e*g-a*h)*l[2])/det,(C*l[0]+(e*g-a*h)*l[1]+(a*b-e*e)*l[2])/det];
  for (let i = 0; i < 16; i++) { const t = cross(o,sub(p[i],c)); for (let k = 0; k < 3; k++) p[i][k] -= t[k]+u[k]; }
}
/* Two bodies in one place. The one who is still falling makes room; what has come to rest stays */
const PILE = [[PEL,CHE,.15],[CHE,HEA,.09],[HIL,KNL,.085],[HIR,KNR,.085],[KNL,FTL,.06],[KNR,FTR,.06]];
function piles(f, S, p) {
  if (f.over || f.b.rest > .3) return 0; let n = 0; for (const list of [GANG,fallen]) for (const o of list) { const q = o.b?.p; if (!q || o === f || o.hp > 0 || !(o.free || o.st === 'dead') || abs(q[PEL][0]-p[PEL][0])+abs(q[PEL][2]-p[PEL][2]) > 2.6 || abs(q[PEL][1]-p[PEL][1]) > 1.2 || o.b.p.cut) continue;
    for (const [a,b,r] of PILE) { const u = sub(q[b],q[a]), l2 = dot(u,u) || 1; for (let i = 0; i < 15; i++) { const w = r+(i < 2 ? S.r*.85 : i === HEA ? .11 : .05), d = sub(p[i],q[a]); if (abs(d[1]) > 1) continue; const g = sub(d,mulv(u,clamp(dot(d,u)/l2,0,1))), e = len(g); if (e >= w) continue; const m = norm(add(e > .01 ? mulv(g,1/e) : UP,UP,.6)); p[i] = add(p[i],m,min(.035,(w-e)*.6)); n++; } } }
  return min(n,3);
}
/* Going down on his face he puts out a hand, as anybody would. For a moment it holds him; then the arm gives */
function hand9(f, ax) { const l = [SHL,HAL,'armL'], r = [SHR,HAR,'armR'], [s,h,cut] = f.cut === 'armR' || f.cut !== 'armL' && rng() < .5 ? l : r; return { s, h, on:false, t:0, at:null, z:norm(cross(ax,UP)) }; }
function leansOn(f, S, p, v, dt) {
  const q = f.prop, A = S.arm[0]+S.arm[1], { s, h } = q; q.t += dt; if (q.t > 2 || f.over || p.cut) return f.prop = null;
  if (!q.on) { const w = 15, t = [p[s][0]+q.z[0]*.22,S.floor+.05,p[s][2]+q.z[2]*.22]; for (const k of [0,1,2]) v[h][k] += ((t[k]-p[h][k])*w*w-(v[h][k]-v[CHE][k])*w*1.2)*dt; if (p[h][1] < S.floor+.12 && p[s][1] < S.floor+A*1.06) { q.on = true; q.t = 0; q.at = [...p[h]]; sound('thud',.35); } return; }
  if (len(sub(p[h],q.at)) > .10) return f.prop = null; /* it slips */ const give = smooth(.22,.70,q.t), d = sub(p[s],p[h]), l = len(d) || 1, least = A*.93*(1-give); p[h] = mix3(p[h],q.at,.8*(1-give)); if (l < least) { const up = mulv(d,(least-l)/l*.6); p[s] = add(p[s],up); p[CHE] = add(p[CHE],up,.6); } if (q.t > .8) f.prop = null;
}
/* Cut, but on his feet: his free hand goes to the wound and stays there a while, and he stands crooked over it */
const sore9 = new WeakMap(); function hurts(f, i) { if (i !== undefined) sore9.set(f,{ i, at:clock }); }
function nurses(f, g, one) {
  const q = sore9.get(f); if (!q || !f.b || f.hp <= 0 || !['stalk','reel'].includes(f.st) || f.horse || f.fear || f.arm === 'spear' || f.arm === 'bow' || shielded(f)) return one; const age = clock-q.at, u = smooth(.12,.42,age)*(1-smooth(2.0,3.0,age)); if (u < .01) return one; if (age > 3) { sore9.delete(f); return one; }
  const F = frame(f.p,[sin(f.yaw),0,cos(f.yaw)]), left = [SHL,ELL,HAL].includes(q.i), o = local(F,left ? mix3(f.b.p[CHE],f.b.p[PEL],.55) : f.b.p[q.i === HAR || q.i === TIP ? ELR : q.i]); o[1] = max(o[1],.62); const l = Math.hypot(o[0],o[2]) || 1; g.hL = mix3(g.hL,[o[0]+(left ? .02 : o[0]/l*.05),o[1],o[2]+.13],u); g.lean += .17*u; g.twist = (g.twist || 0)+clamp(-o[0]*1.1,-.22,.22)*u; if (g.hip) g.hip = [g.hip[0]+clamp(o[0],-.12,.12)*.3*u,g.hip[1]-.045*u,g.hip[2]]; return one || u > .3;
}
/* The dead are in the way: whoever walks there treads on them, one foot at a time, and comes up a little with it */
function heapAt(x, z, y) { let h = 0; for (const list of [GANG,fallen]) for (const o of list) { const q = o.b?.p; if (!q || q.cut || o.over || !(o.free || o.st === 'dead') || o.b.rest < .2 || abs(q[PEL][0]-x)+abs(q[PEL][2]-z) > 1.9 || abs(q[PEL][1]-y) > .8) continue;
  for (const [a,b,r] of PILE) { const u = [q[b][0]-q[a][0],q[b][2]-q[a][2]], t = clamp(((x-q[a][0])*u[0]+(z-q[a][2])*u[1])/(u[0]*u[0]+u[1]*u[1] || 1),0,1), d = Math.hypot(x-q[a][0]-u[0]*t,z-q[a][2]-u[1]*t), w = r+.05; if (d < w) h = max(h,lerp(q[a][1],q[b][1],t)-y+sqrt(w*w-d*d)-.05); } } return min(h,.34); }
function treads(who, F, g, dt) { const s = who.tread ||= [0,0]; ['fL','fR'].forEach((k,i) => { const w = at(F,g[k]), h = heapAt(w[0],w[2],F.o[1]); s[i] += (max(0,h)-s[i])*(1-exp(-dt*(h > s[i] ? 26 : 12))); if (s[i] > .004) g[k] = [g[k][0],max(g[k][1],s[i]+.06),g[k][2]]; }); const up = min(s[0],s[1])+.35*abs(s[0]-s[1]); if (up > .004) g.hip = [g.hip[0],g.hip[1]+up,g.hip[2]]; }
