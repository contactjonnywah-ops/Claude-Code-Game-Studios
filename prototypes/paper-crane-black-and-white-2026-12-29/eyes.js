// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the director's cut: the last thing he sees =================
   Now and then a kill is seen through the eyes of the man who dies: he looks at the one who did it, the picture tips over with him, and his eyes close.
   When it is his head that goes, the picture goes with it. */
let seen5 = 0; const OWN = 5;
function ownEyes(q) { if (q.own !== undefined) return q.own; const f = q.f, l = f.loss; q.own = false; if (q.duel || q.last || q.fixed || f === E || !f.b || !l || l.edge || l.pulp || f.torch || f.horse || flat(sub(f.p,P.p)) > 3.2) return false; seen5 += l.cut === 'head' ? 2 : 1; if (seen5 < OWN) return false; seen5 = 0; hatOff(f,mulv(l.n || [0,0,1],1.5)); q.T = max(q.T,l.cut === 'head' ? 3.1 : 2.8); return q.own = true; }
function lastSight(q, real) {
  const f = q.f, B = f.b, h = f.loss.cut === 'head' && props.find(p => p.head && p.f.k === f.k && p.t < 9); if (!B && !h) return leave(q); q.t += real;
  const c = h ? h.a : B.p[HEA], U = h ? h.F.y : norm(sub(B.p[HEA],B.p[CHE])), him = add(P.p,UP,1.2), to = norm(sub(him,c)), see = h ? norm(mix3(h.F.z,to,smooth(.35,1.1,h.t))) : to, side = sub(see,mulv(U,dot(see,U))), face = len(side) > .15 ? norm(side) : UP, /* out of his face, never down into his own chest */ eye = add(add(c,face,.24),U,.05); eye[1] = max(eye[1],.22); const e = 1-exp(-real*(h ? 30 : 14)); q.eye = eye; q.at = q.fresh2 ? mix3(q.at,add(eye,see,3),e) : add(eye,see,3); q.fresh = !q.fresh2; q.fresh2 = true;
  const d = norm(sub(q.at,q.eye)), r = norm(cross(d,UP)), u = cross(r,d), a = -atan2(dot(U,r),dot(U,u) || 1e-3); q.roll = (q.roll || 0)+wrap(clamp(a,-1.75,1.75)-(q.roll || 0))*e; q.wide = tall() ? 1.25 : 1.0; q.look = 1; q.one = true;
  /* his eyes close */ if (q.t > q.T-.55) blink = max(blink,smooth(q.T-.55,q.T-.08,q.t)); return q;
}
const ownTime = q => q.t < .55 ? .16 : q.t < 1.6 ? .5 : .8;
/* ---------- The stand-off, before anybody moves: his hand on the hilt, the straw over the other one, then past his own brim at him, each on a stroke of the drum; then both of them, and there it happens ---------- */
function closeUps(q) {
  if (!q.duel || !duel?.ready || duel.on || tall()) { if (q.near4 !== undefined && q.near4 >= 0) { q.near4 = -1; q.eye = null; q.plan = null; } return false; }
  const D3 = duel.drum, CLOSE = [D3[1],D3[2],D3[2]+.42]; if (duel.held < D3[0]) return false; const k = CLOSE.findIndex(t => duel.held < t); if (k < 0) { if (q.near4 >= 0) { q.near4 = -1; q.eye = null; q.plan = null; } return false; } if (q.near4 === -1) return false;
  const f = q.f, d = norm([f.p[0]-P.p[0],0,f.p[2]-P.p[2]]), s = [d[2],0,-d[0]], u = duel.held-D3[k], slide = u*.10; let at, eye; if (k === 0) { at = add(P.grip,d,.06); eye = add(add(add(at,s,.62),d,.42-slide),UP,.14); } else if (k === 1) { const h = f.b ? f.b.p[HEA] : add(f.p,UP,1.6); at = add(h,UP,-.045); at = add(h,UP,-.11); eye = add(add(add(h,d,-.80+slide),s,.20),UP,-.13); /* straw, and nothing under it but the dark */ } else { /* past the edge of his own hat, at the other one */ const L = P.look, h = add(L.o,L.y,.12); const g9 = f.b ? f.b.p[HEA] : add(f.p,UP,1.6); at = add(mix3(h,add(g9,UP,(H(f.p[0],f.p[2])-H(P.p[0],P.p[2]))/SIZE),.38),s,.10); eye = add(add(add(h,d,-1.05+slide),s,.66),UP,.06); }
  q.fresh = q.near4 !== k; q.near4 = k; Object.assign(q,{ eye, at, foot:k === 1 ? f.p : P.p /* whose ground it is measured from */, look:1, roll:k === 1 ? -.05 : .04, wide:.62, turn:0, near2:0, one:true }); return true;
}
