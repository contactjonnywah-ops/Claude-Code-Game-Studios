// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Trees of Tree Studio, rocks of Rock Studio =================
   Both grow in the studios' own code (build.mjs cuts it out). Here they become plants of the world tool, which brings the leaf pictures, wind, light, grass on the rocks and the thinning with distance.
   Every one is made twice from the same seed, so that the light one far away has the same shape as the fine one near by. */
const GROVE = { oak:['maple',2.2,1.0], birch:['birch',2.35,1.1], pine:['softwood',1.35,.8] }; // Tree Studio's wood, size of its leaves, fullness
function grove(m, p, coarse, type, vary) {
  const [wood,leaf,full] = GROVE[type], T = Trees9, H = p.height, d = Object.assign(T.design(wood,vary+1),{ height:H, girth:H*(type === 'pine' ? .022 : type === 'birch' ? .022 : .032), bend:.35*p.bend+.1, leaf:leaf*p.leaf*H/30, full:full*p.full });
  const wide = g => { const q = g.cards.map(c => Math.hypot(c.p[0],c.p[2])+c.s*.3).sort((a,b) => a-b); return 2*q[q.length*.97|0]; }; let g = T.grow(d); for (let k = 0; k < 2; k++) { d['length'] = clamp(d['length']*p.width/wide(g),.3,2.6); g = T.grow(d); } // as wide as the planting expects
  const y9 = H/g.cards.reduce((a,c) => Math.max(a,c.p[1]+c.s*.3),1), P = q => [q[0],q[1]*y9-.4*Math.max(0,1-q[1]),q[2]], sway = y => .25*(y/H)**2, F = T.FLOATS;
  const solid = (M, from, to, all) => { const id = new Map(), seen = k => M.v[M.i[k-k%3]*F+14] < 1; /* not the wood inside a joint */ for (let k = from; k < to; k++) { if (!seen(k)) continue; const i = M.i[k]; if (!id.has(i)) { const o = i*F, v = M.v, q = P([v[o],v[o+1],v[o+2]]), c = P([v[o+16],v[o+17],v[o+18]]); id.set(i,m.v(q,[v[o+3],v[o+4],v[o+5]],barkUV(1-Math.abs(1-2*(v[o+6]-Math.floor(v[o+6]))),Math.abs((v[o+7]*.5+1)%2-1)),v[o+12],sway(q[1]),0,all ? q : c)); } } for (let k = from; k < to; k += 3) if (seen(k)) m.tri(id.get(M.i[k]),id.get(M.i[k+1]),id.get(M.i[k+2])); };
  const trunk = T.trunkMesh(g,[{ id:1, y0:-1, y1:g.top, notches:[] }],coarse ? .05 : .45); solid(trunk,0,trunk.i.length,true);
  const many = g.branches.length; g.branches.forEach((b,i) => { if (coarse && b.level > 1) return; const B = T.branchMesh({ ...g, branches:[b] },coarse ? .15 : b.level > 1 ? .3 : .5); m.el(b.level > 1 ? .45+.5*i/many : .1+.2*i/many); solid(B,0,B.i.length,false); });
  /* the dark heart of every cloud of leaves: without it one looks through the crown */
  if (g.clouds.length) for (const [i,c] of g.clouds.entries()) { if (i%(coarse ? 4 : 2)) continue; m.el(0); const q = P(c.p); lathe(m,q,[[.02,-1],[1,0],[.02,1]].map(([a,b]) => [a*c.R*(coarse ? 1 : .8),b*c.R*(coarse ? .8 : .62)*c.flat]),5,t => stripUV(3,.2+.6*t),.7,sway(q[1])); }
  else lathe(m,[0,0,0],[[p.width*.16,H*.2],[p.width*.12,H*.5],[.01,H*.95]],6,t => stripUV(3,t*.5),.7,.08);
  g.cards.forEach((c,i) => { if (coarse && i%2) return; /* half the leaves, each larger */ const at = P(c.p), s = c.s/2*(coarse ? 1.34 : 1), k = (coarse ? i>>1 : i)%2, bough = type === 'pine'; m.el(spread(i),.42); m.quad(...[[-1,-1],[1,-1],[1,1],[-1,1]].map(([a,b]) => { const o = add(c.x.map(v => v*a*s),c.y,b*s); return m.v(add(at,o),add(c.n,norm(o),.3),bough ? cardUV(k,b*.5+.5,a*.5+.5) : cardUV(k,a*.5+.5,b*.5+.5),clamp(c.ao*.75+.3,0,1),sway(at[1])+.05,.6+.4*c.tone,at); })); });
}
/* The points and faces of a rock; within(q, k, m): is q inside a stone other than k, deeper the smaller m is */
function boulder9(p, seed, drop) {
  const d = Object.assign(Rocks9.design('rock',seed+1),{ width:clamp(p.width,2,30), height:p.height, detail:drop ? .4 : 1, veins:0, amount:0, layers:.35, rough:.45, round:.28 }), g = Rocks9.grow(d), P = [], owner = [], F = [];
  g.solids.forEach((s,k) => { const n = P.length, b = Rocks9.ball(s.n); for (const q of s.p) { P.push(q); owner.push(k); } for (let i = 0; i < b.i.length; i += 3) F.push([b.i[i]+n,b.i[i+1]+n,b.i[i+2]+n]); });
  return { P, owner, F, within:(q,k,m) => g.solids.some((s,i) => i !== k && s.f(q) < (m-1)*1.5) };
}
