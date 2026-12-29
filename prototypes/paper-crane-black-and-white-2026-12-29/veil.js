// PROTOTYPE - NOT FOR PRODUCTION
/* ---------- Cloth walls round a camp ----------
   Real cloth: points held together by threads. The wind fills it, whoever walks through it lifts it, a blade parts the threads it crosses and what hangs on nothing any more falls down.
   Nobody can see through it, but whoever stands between it and the fire throws a shadow on it. */
const curtains = [], CELL = .95, HANG = 6.6, TOP9 = 7.2; const VEILS = [
  { land:0, on:k => k >= PART.camp && k < PART.wood, lines:[[23,6,35,7],[40,7,52,6],[55,3,57,-9],[21,2,20,-10]] },
  { land:1, on:k => k >= PART.yard, lines:[[-165,-62,-165,-74],[-114,-62,-114,-74]] }];
function veil(x0, z0, x1, z1) {
  const L = Math.hypot(x1-x0,z1-z0), nx = Math.round(L/CELL)+1, ny = Math.round(HANG/CELL)+1, n = nx*ny, P9 = new Float32Array(n*3), links = [], y0 = World.height(x0,z0)+TOP9, y1 = World.height(x1,z1)+TOP9;
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const u = i/(nx-1), k = (j*nx+i)*3; P9[k] = lerp(x0,x1,u); P9[k+1] = lerp(y0,y1,u)-1.1*u*(1-u)-j*CELL; P9[k+2] = lerp(z0,z1,u); const a = j*nx+i; if (i < nx-1) links.push({ a, b:a+1, l:L/(nx-1)*1.045, on:true }); if (j < ny-1) links.push({ a, b:a+nx, l:CELL, on:true }); }
  const pole = (x,z,y) => Cuts.stand({ kind:'pole', solids:[Cuts.rod([x,y-TOP9-.5,z],[x,y+.5,z],.13,.11,7,[.30,.23,.16],0,PALE)], a:[x,y-TOP9-.5,z], b:[x,y+.5,z], th:.13, x, z });
  const v = { x0, z0, x1, z1, L, nx, ny, n, P:P9, O:P9.slice(), N:new Float32Array(n*3), R:new Float32Array(n), pin:Array.from({ length:n },(_,k) => k < nx || k%nx%(nx-1) === 0 ? [...P9.slice(k*3,k*3+3)] : null), links, quad:new Uint8Array((nx-1)*(ny-1)).fill(1), poles:[pole(x0,z0,y0),pole(x1,z1,y1)], cx:(x0+x1)/2, cz:(z0+z1)/2 };
  v.threads = new Map(links.map(q => [q.a*n+q.b,q])); curtains.push(v); for (let k = 0; k < 40; k++) drape(v,1/60,[]); return v;
}
/* set up with the part, and whole again when it begins anew */
function hangVeils() { curtains.length = 0; Cuts.unstand('pole'); const land = MAPS.indexOf(map2); if (tale) for (const q of VEILS) if (q.land === land && q.on(at2)) for (const l of q.lines) veil(...l); }
/* one step for one cloth. who: the people near it, as [x, z, feet, head] */
function drape(v, dt, who) {
  const { P:p, O:o, N, nx, ny, n, pin } = v, wind = DEMO.gust ?? .3, g2 = 29.4*dt*dt;
  for (let k = 0; k < n; k++) { const i = k%nx, j = k/nx|0, a = (i ? k-1 : k)*3, b = (i < nx-1 ? k+1 : k)*3, c = (j ? k-nx : k)*3, d = (j < ny-1 ? k+nx : k)*3, ux = p[b]-p[a], uy = p[b+1]-p[a+1], uz = p[b+2]-p[a+2], wx = p[d]-p[c], wy = p[d+1]-p[c+1], wz = p[d+2]-p[c+2]; let x = uy*wz-uz*wy, y = uz*wx-ux*wz, z = ux*wy-uy*wx; const l = Math.hypot(x,y,z) || 1; N[k*3] = x/l; N[k*3+1] = y/l; N[k*3+2] = z/l; }
  for (let k = 0; k < n; k++) { const e = k*3; if (pin[k]) { for (let i = 0; i < 3; i++) o[e+i] = p[e+i] = pin[k][i]; continue; }
    const vx = (p[e]-o[e])*.986, vy = (p[e+1]-o[e+1])*.986, vz = (p[e+2]-o[e+2])*.986, t = clock*1.7-(p[e]*.94+p[e+2]*.34)*.16, blow = wind*(8+8*sin(t)+4*sin(t*2.7+p[e+1]*.5)), rx = .94*blow-vx/dt, ry = -vy/dt, rz = .34*blow-vz/dt, f = clamp((rx*N[e]+ry*N[e+1]+rz*N[e+2])*1.7,-34,34)*dt*dt;
    o[e] = p[e]; o[e+1] = p[e+1]; o[e+2] = p[e+2]; p[e] += vx+N[e]*f; p[e+1] += vy+N[e+1]*f-g2; p[e+2] += vz+N[e+2]*f; }
  for (let it = 0; it < 4; it++) for (const q of v.links) { if (!q.on) continue; const a = q.a*3, b = q.b*3, x = p[b]-p[a], y = p[b+1]-p[a+1], z = p[b+2]-p[a+2], l = Math.hypot(x,y,z) || 1e-6, A = pin[q.a] ? 0 : 1, B = pin[q.b] ? 0 : 1; if (l < q.l && it || !(A+B)) continue; /* a thread holds, but does not push */ const k = (l-q.l)/l/(A+B)*(l < q.l ? .12 : 1); p[a] += x*k*A; p[a+1] += y*k*A; p[a+2] += z*k*A; p[b] -= x*k*B; p[b+1] -= y*k*B; p[b+2] -= z*k*B; }
  for (let k = 0; k < n; k++) { if (pin[k]) continue; const e = k*3; for (const [x,z,lo,hi] of who) { if (p[e+1] < lo || p[e+1] > hi) continue; const dx = p[e]-x, dz = p[e+2]-z, l = Math.hypot(dx,dz), r = p[e+1] > hi-1.2 ? .62 : 1; if (l < r && l > 1e-4) { p[e] = x+dx/l*r; p[e+2] = z+dz/l*r; } }
    const y = v.poles[0].a[1]+.56; if (p[e+1] < y) { p[e+1] = y; o[e] = lerp(o[e],p[e],.5); o[e+2] = lerp(o[e+2],p[e+2],.5); } }
}
let veilDt = 0; function drapes(dt) {
  if (!tale || !curtains.length || dt <= 0) return; veilDt = min(veilDt+dt,1/20); while (veilDt >= 1/60) { veilDt -= 1/60; const [px,pz] = flatTo(P.p[0],P.p[2]);
    for (const v of curtains) { if (Math.hypot(v.cx-px,v.cz-pz) > 75) continue; const who = []; for (const f of [P,E,...GANG,...fallen]) { if (f.p[1] < -9 || f.p[1] > 4 || f !== P && f.st === 'gone') continue; const q = set(f.p); if (Math.hypot(q[0]-v.cx,q[2]-v.cz) < v.L/2+4) clings(v,f,q), who.push([q[0],q[2],q[1]-.5,q[1]+(f !== P && f.hp <= 0 ? 1.2 : 5.5)]); }
      v.poles.forEach((q,e) => { /* a pole cut through lets go of its half */ if (q.b[1] < q.whole.b[1]-.7) for (let k = 0; k < v.n; k++) { const i = k%v.nx; if (e ? i >= v.nx/2 : i < v.nx/2) v.pin[k] = null; } }); drape(v,1/60,who); } } }
/* Whole cloth holds back whoever goes through it: he comes on at a little over half his pace. Once it is cut open it lets him pass */
const last9 = new WeakMap(); function clings(v, f, q) {
  if (f !== P && f.hp <= 0 || f.free || f.st === 'glide') return; const was = last9.get(f), dx = v.x1-v.x0, dz = v.z1-v.z0, t = ((q[0]-v.x0)*dx+(q[2]-v.z0)*dz)/(v.L*v.L), side = abs((q[0]-v.x0)*dz-(q[2]-v.z0)*dx)/v.L; if (t < 0 || t > 1 || side > 1.5) { if (was?.v === v) last9.delete(f); return; }
  const now = [f.p[0],f.p[2]]; if (was?.v === v && clock-was.at < .1) { const i = min(v.nx-2,t*(v.nx-1)|0); let whole = 0; for (let j = 0; j < v.ny-1; j++) whole += v.quad[j*(v.nx-1)+i]; if (whole > (v.ny-1)*.6 && v.pin[i]) { const mx = now[0]-was.p[0], mz = now[1]-was.p[1]; if (Math.hypot(mx,mz) < .4) { const k = .45*(1-side/1.5*.5); f.p[0] -= mx*k; f.p[2] -= mz*k; now[0] = f.p[0]; now[1] = f.p[2]; } } } last9.set(f,{ v, p:now, at:clock });
}
/* the blade was a0 b0 and is a1 b1 */
function tears(v, a0, b0, a1, b1) { const lo = Math.min(a1[0],b1[0],b0[0]), hi = Math.max(a1[0],b1[0],b0[0]); if (hi < Math.min(v.x0,v.x1)-4 || lo > Math.max(v.x0,v.x1)+4) return 0; let n = 0; const at9 = k => [v.P[k*3],v.P[k*3+1],v.P[k*3+2]], gone = (i,j) => { if (i >= 0 && j >= 0 && i < v.nx-1 && j < v.ny-1) v.quad[j*(v.nx-1)+i] = 0; };
  for (const q of v.links) { if (!q.on) continue; const a = at9(q.a); if (Math.abs(a[0]-b1[0])+Math.abs(a[2]-b1[2]) > 12) continue; if (Cuts.crosses({ a, b:at9(q.b) },a0,b0,a1,b1) < 0) continue; q.on = false; n++; const i = q.a%v.nx, j = q.a/v.nx|0; if (q.b === q.a+1) { gone(i,j-1); gone(i,j); } else { gone(i-1,j); gone(i,j); } } return n; }
/* blood that lands on cloth */
function blots(at3, dir) { for (const v of curtains) for (let k = 0; k < v.n; k++) { const e = k*3, x = v.P[e]-at3[0], y = v.P[e+1]-at3[1], z = v.P[e+2]-at3[2], l = Math.hypot(x,y,z); if (l > 9) continue; const c = (x*dir[0]+z*dir[2])/(l || 1); if (c > .25) v.R[k] = min(1,v.R[k]+(c-.25)*1.3*(1-l/9)*(.4+rng()*1.1)); } }
/* is there whole cloth on the straight way from a to b (fight points)? */
function hidden9(a, b) { if (!curtains.length) return false; const [ax,az] = flatTo(a[0],a[2]), [bx,bz] = flatTo(b[0],b[2]); for (const v of curtains) { const dx = bx-ax, dz = bz-az, ex = v.x1-v.x0, ez = v.z1-v.z0, k = dx*ez-dz*ex; if (abs(k) < 1e-6) continue; const s = ((v.x0-ax)*ez-(v.z0-az)*ex)/k, t = ((v.x0-ax)*dz-(v.z0-az)*dx)/k; if (s < 0 || s > 1 || t < 0 || t > 1) continue; const i = min(v.nx-2,t*(v.nx-1)|0); let whole = 0; for (let j = 0; j < v.ny-1; j++) whole += v.quad[j*(v.nx-1)+i]; if (whole > (v.ny-1)*.6 && v.pin[i]) return true; } return false; }
/* What the graphics chip is given: the cloth, and the bones of whoever is near it, for his shadow */
const BONES9 = [[PEL,CHE,.21],[CHE,HEA,.12],[HEA,HEA,.15],[CHE,HAR,.07],[CHE,HAL,.07],[PEL,KNL,.12],[KNL,FTL,.09],[PEL,KNR,.12],[KNR,FTR,.09]], shades9 = new Float32Array(30*8);
function drawVeils() {
  Cuts.shades = null; if (!tale) return; const [px,pz] = flatTo(P.p[0],P.p[2]), out = Cuts.strips; let near = null, best = 60;
  for (const v of curtains) { const far = Math.hypot(v.cx-px,v.cz-pz); if (far > 150) continue; if (far < best) { best = far; near = v; } const p = v.P, N = v.N, put9 = k => { const e = k*3; out.push(p[e],p[e+1],p[e+2],N[e],N[e+1],N[e+2],(k%v.nx)/(v.nx-1)*v.L/HANG,(k/v.nx|0)/(v.ny-1),v.R[k],0,8,0); }; for (let j = 0; j < v.ny-1; j++) for (let i = 0; i < v.nx-1; i++) if (v.quad[j*(v.nx-1)+i]) { const a = j*v.nx+i; put9(a); put9(a+1); put9(a+v.nx); put9(a+1); put9(a+v.nx+1); put9(a+v.nx); } }
  if (!near) return; let n = 0; const line = (a,b,r) => { if (n >= 30) return; const A = set(a), B = set(b); shades9.set([A[0],A[1]+24,A[2],r*SIZE,B[0],B[1]+24,B[2],0],n++*8); };
  const men = [...GANG,E].filter(f => f.b && f.st !== 'gone' && f.p[1] > -9).map(f => { const [x,z] = flatTo(f.p[0],f.p[2]); return [Math.hypot(x-near.cx,z-near.cz),f]; }).filter(q => q[0] < 26).sort((a,b) => a[0]-b[0]).slice(0,3); for (const [,f] of men) { for (const [a,b,r] of BONES9) line(f.b.p[a],f.b.p[b],r); if (f.steel) line(f.steel[0],f.steel[1],.025); } Cuts.shades = n ? { n, data:shades9 } : null;
}
