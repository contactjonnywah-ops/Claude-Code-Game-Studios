// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: the wounded =================
   A man who lost a leg or an arm is not dead at once. He drags himself away from you, hand over hand, and leaves a trail, until he stops. He counts as fallen all the while. */
const HURTS = 2; /* never more than this many at a time */
function crawls(dt) {
  let n = 0; for (const f of [...GANG,...fallen]) {
    const q = f.loss, B = f.b; if (!q?.cut || q.cut === 'waist' || q.cut === 'head' || f.hp > 0 || !B || f.st !== 'down' || f.torch || q.edge || q.way === 'crush' || q.blast || f.p[1] < -9) continue;
    const c = q.crawl; if (c === 0) continue; if (!c) { if (f.t < 1.1 || B.p[PEL][1] > sizeOf(f).floor+.45) continue; if (n >= HURTS || rng() > .75 || len(sub(f.p,P.p)) > 13) { q.crawl = 0; continue; } const a = sub(B.p[PEL],P.p), l = flat(a) || 1, e = (rng()-.5)*1.4, d = [a[0]/l,0,a[2]/l]; q.crawl = { t:0, T:4+rng()*3.5, d:[d[0]*cos(e)+d[2]*sin(e),0,d[2]*cos(e)-d[0]*sin(e)], at:[...B.p[PEL]], beat:0 }; B.hold = null; n++; continue; }
    n++; c.t += dt; f.t = min(f.t,2.4); B.rest = 0; const left = clamp(1-c.t/c.T,0,1); if (c.t > c.T) { q.crawl = 0; f.t = 3; continue; }
    const k = c.t/.95, ph = k%1, hand = Math.floor(k)%2 ? HAL : HAR, use = q.cut === 'armL' ? HAR : q.cut === 'armR' ? HAL : hand, on2 = near([B.p[CHE][0],B.p[CHE][1]+.2,B.p[CHE][2]],.1); if (wallAt(B.p[HEA][0]+c.d[0]*.4,B.p[HEA][2]+c.d[2]*.4) < .15 || kindAt(B.p[HEA][0]+c.d[0]*.5,B.p[HEA][2]+c.d[2]*.5)) c.d = [c.d[2],0,-c.d[0]];
    const give = (i,a,up) => { B.v[i] = add(add(B.v[i],c.d,a*dt*(.45+.55*left)),UP,up*dt); }; if (ph < .42) { give(use,34,13); give(HEA,6,17); give(CHE,3,8); } else { give(CHE,15,7); give(PEL,15,3); give(HEA,11,12); give(use,-6,-8); }
    if (Math.floor(k) !== c.beat) { c.beat = Math.floor(k); if (c.beat%2) cry('hurt',f,.45*left+.15); sound('step',.4); } if (flat(sub(B.p[PEL],c.at)) > .13) { stain([B.p[PEL][0],.01,B.p[PEL][2]],UP,.20+.10*left,mulv(c.d,2)); c.at = [...B.p[PEL]]; } if (rng() < dt*7*left) spill(B.p[PEL],UP,2,.6,.7);
  }
}
/* ---------- What he does stays on him: every man he cuts down close by. Rain washes it out slowly, the river at once ---------- */
function bloodied(dt) { if (lastOne() && !cam.film.drum) { cam.film.drum = true; sound('don',1.5); buzz([60]); } for (const f of [E,...GANG]) if (f.loss && !f.loss.onHim) { f.loss.onHim = true; if (!f.loss.blast && f.p[1] > -9 && flat(sub(f.p,P.p)) < 2.3) P.gore = max(P.gore || 0,min(.8,(P.gore || 0)+(f.loss.great ? .13 : .06))); } if (DEMO.wet > .4 && P.gore > 0) P.gore = max(0,P.gore-dt*.012*DEMO.wet); }
