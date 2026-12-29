// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: how he falls =================
   His own death is a picture too: black and white, from in front and low down, the man who did it behind him. */
const LAST_WORDS = [`${GIRL} is still out there.`,'Get up, farmer.','Not here. Not yet.','She is waiting.','The rice does not cut itself.']; let fallen5 = false, turned5 = 0;
function hisFall(dt) {
  if (P.st !== 'dead' || P.hp > 0) { fallen5 = false; return; } if (fallen5) { P.yaw += wrap(turned5-P.yaw)*(1-exp(-dt*5)); /* he staggers round, away from the blade */ if (P.t > 1.35 && P.t-dt <= 1.35) sound('thud',1.3); for (const f of [E,...GANG]) if (f.hp > 0 && f.st === 'stalk') { f.think = max(f.think,1.5); if (len(sub(f.p,P.p)) < 2.4) { const d = norm(sub(f.p,P.p)); f.v = add(mulv([d[0],0,d[2]],1.1),UP,0); } } const q = cam.film; if (q?.dead) q.mid[1] = lerp(1.05,.42,smooth(.9,2.1,P.t)); return; }
  fallen5 = true; gore = 0; bout = null; slow = max(slow,.55); const by = [E,...GANG].filter(f => f.hp > 0 && f.p[1] > -9 && f.st !== 'gone').sort((a,b) => len(sub(a.p,P.p))-len(sub(b.p,P.p)))[0], from5 = by ? norm(add(sub(by.p,P.p),[1e-4,0,0])) : mulv(facing(P),-1); from5[1] = 0;
  spray(add(P.p,UP,1.25),add(mulv(from5,-.8),UP,.7),900,7,.8); sound('gong'); if (died < 1 || !tale) say('Down.',1.4); else say(LAST_WORDS[(died-1)%LAST_WORDS.length],2.2); turned5 = atan2(-from5[0],-from5[2]); if (!tune.cam_cut) return;
  const a0 = turned5, to = add(P.p,UP,1.05); for (const [r,h] of [[2.7,.42],[2.1,.5],[2.9,1.5]]) for (const a of [.35,-.35,.8,-.8,1.4,-1.4,2.4]) { const y = a0+a, e = add(P.p,[sin(y)*r,h,cos(y)*r]); if (sight(e).d < .22 || sight(mix3(e,to,.4)).d < .15 || veiled(e,to)) continue; cam.cutAt = clock; cam.film = { f:by || E, t:0, wait:0, T:3.3, fixed:true, dead:true, eye:e, at:to, mid:[...to], look:1, roll:a > 0 ? .06 : -.06, wide:tall() ? .95 : .74, turn:0, near2:0, fresh:true }; return; }
}

/* ---------- One life left: he hears his heart ---------- */
let heart = 0, beats9 = 0, lub = 0; const lastLife = () => P.hp === 1 && FULL > 1 && !scene && !bout && (alive().some(f => !['wait','home'].includes(f.st) && len(sub(f.p,P.p)) < 16) || E.hp > 0 && !['wait','gone','dead'].includes(E.st) && at2 === 11);
function hearts(dt) { lub = max(0,lub-dt*3.2); if (!lastLife()) { heart = 0; beats9 = max(0,beats9-dt); return; } const was = heart; heart += dt; const v = beats9 < 9 ? .55 : .28; /* quieter once he knows */ for (const [t,k] of [[.3,1],[.58,.6]]) if (was < t && heart >= t) { sound('don',v*k); lub = max(lub,k); if (k === 1) buzz(18); } if (heart > 1.12) { heart = 0; beats9++; } }
