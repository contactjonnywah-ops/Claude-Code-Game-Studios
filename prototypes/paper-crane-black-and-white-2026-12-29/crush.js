// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: what the warhammer does =================
   It never cuts, it breaks. Five ways: folded round the head of it and thrown, the skull gone, driven face first into the ground, thrown up and over,
   and the great one in two blows: the first puts him on his back, the second comes down on the climax of the music. */
Object.assign(GOES,{ fold:{ hip:[0,.84,-.30], lean:1.30, twist:.1, tip:0, hL:[.34,.72,.80], hR:[-.36,.66,.84], sw:[0,0,1], fL:[.17,.42,.62], fR:[-.15,.34,.56] }, flop:{ hip:[0,.84,0], lean:.20, twist:-.2, tip:.1, hL:[.70,1.30,-.10], hR:[-.72,1.20,.10], sw:[0,0,1], fL:[.24,.14,-.34], fR:[-.20,.06,-.20] } });
Object.assign(SHOT,{ under:[22,.55,1.35,.05,1.02,.10,.10], smash:[78,.50,.45,.07,.92,.12,.14] });
/* from low beside him, up behind his back until he stands on his toes, and down with everything he has; then he leans on it */
SWING.crush = [[0,.3,-.7,.2,-.5,.5,.2,.1,.35,0,.74,.10,0,0,0],[.45,.15,1.2,.1,.75,.48,.1,0,-.05,0,.90,0,0,0,0],[.8,0,2.70,0,1.50,.50,-.1,0,-.40,0,.98,-.12,0,0,0],[1,0,2.95,0,1.62,.50,-.12,0,-.48,0,1.0,-.15,0,0,0],[1.5,0,-.62,0,-.42,.60,.1,.1,.60,0,.58,.24,0,0,0],[2,0,-.80,0,-.62,.60,.1,.1,.74,0,.50,.26,0,0,0],[2.35,0,-.78,0,-.62,.59,.1,.1,.76,0,.50,.26,0,0,0],[3,0,-.55,0,-.45,.5,0,0,.40,0,.72,.12,0,0,0]];
for (const w of Object.values(ARMS)) w.mv.crush = { ...BLOW(.42,.11,.85,9,0,0,0,'over',0,{ big:2, slow:1, lead:-1 }), art:'crush', off:1.25 };
const IVORY = [.86,.79,.66], PULP = [.34,.03,.04], EARTH2 = [.30,.23,.16], AFTER = 2; let mallet = null, crushNth = 0; /* AFTER: beats the picture stays once it has come down */
/* Which way he goes. Known before the blood comes */
function crushed(f, m, great) {
  const q = f.loss, z = sizeOf(f).stand/.86, firm = P.on && near(f.p,1).n[1] > .8; q.way = trial.way || (m.shape === 'over' ? great && firm ? 'stamp' : 'face' : m.shape === 'up' ? 'launch' : ++crushNth%2 ? 'fold' : 'skull');
  if (q.way === 'skull' || q.way === 'face' && great) Object.assign(q,{ cut:'head', pulp:true, at:mulv([0,.53,.06],z), out:[0,1,.2] }); else if (q.way === 'launch') Object.assign(q,{ at:mulv([0,.52,.12],z), out:[0,.5,1] }); else if (q.way === 'stamp') q.great = false;
}
const shards = (p, v, n) => { for (let i = 0; i < n; i++) bit(p,add(mulv(v,.4+rng()*.9),some(2.6)),.9+rng()*.8,.022+rng()**2*.055,i%5 < 2 ? IVORY : PULP,0,13); };
/* There is no head any more */
function skull(f, v = add(mulv(f.loss.d,5),UP,2.4)) { const p = [...f.b.p[HEA]]; f.cut = 'head'; hatOff(f,mulv(v,.8)); sound('sever',1.1); sound('break',.8); shards(p,v,26); spray(p,v,900,8.5,.75,sizeOf(f).floor); spray(p,UP,350,4,1.2,sizeOf(f).floor); spill(p,v,46,3,1.5); }
const cough = (f, v, n) => { const p = f.b.p[HEA]; spray(p,v,n,len(v)*1.5,.45,sizeOf(f).floor); spill(p,v,n*.05,1.2,1.3); }; /* out of his mouth */
const CRUSHES = {
  /* round the hammer's head like a cloth, then away, low and fast */
  fold(f, q) { const v = add(mulv([q.d[0],0,q.d[2]],4.6),q.n,4.4), l = flat(v) || 1; fall(f,add(mulv(v,min(1.1,5.8/l)*hold().throws),UP,1.5),mulv(cross(UP,mulv(v,1/l)),2.4)); brace(f,'fold',17); f.smear = 0; shards(from2(f),mulv(v,.5),8); cough(f,add(mulv(v,.6),UP,1.5),420); sound('break',.9); },
  /* the head goes with the hammer, the body turns over in the air after it */
  skull(f, q) { const d = norm([q.d[0],0,q.d[2]]); fall(f,add(add(mulv(d,2.3),q.n,1.0),UP,2.3),mulv(cross(UP,d),6.2)); brace(f,'flop',7); f.smear = 0; },
  /* from above: his face meets the ground before his feet have left it */
  face(f, q) { fall(f,add(mulv(q.n,.5),UP,-2),mulv(cross(UP,mulv(q.n,-1)),5)); for (const i of [HEA,CHE,SHL,SHR]) f.b.v[i][1] = -10; for (const i of [FTL,FTR]) f.b.v[i][1] = 4.5; brace(f,'front',9); f.pound = 1; },
  /* under the chin */
  launch(f, q) { fall(f,add(mulv(q.n,2.4),UP,6.4),mulv(cross(UP,q.n),5.2)); brace(f,'back',7); shards(f.b.p[HEA],add(mulv(q.n,2),UP,4),12); cough(f,add(mulv(q.n,1.2),UP,4),560); sound('break',.8); },
  stamp(f, q) { fall(f,add(mulv(q.n,.7),UP,-1.5),mulv(cross(UP,q.n),5.5)); for (const i of [HEA,CHE,SHL,SHR]) f.b.v[i][1] = -7; brace(f,'back',9); f.pound = 1; }
};
/* The second blow. head: what it lands on */
function mash(f, head) {
  const S = sizeOf(f), B = f.b, i = head ? HEA : CHE, c = [...B.p[i]], g = [c[0],S.floor,c[2]]; if (head) skull(f,[0,4,0]); else { f.squash = [1.30,1,.40]; shards(c,[0,4.5,0],16); } f.marks.length = 0; hatOff(f,[0,2,0]); dropArm(f);
  B.hold = null; B.rest = 0; f.st = 'down'; f.free = true; f.fell = true; f.t = min(f.t,1); B.limp.fill(1); B.p.forEach((p,k) => { const d = sub(p,c), l = len(d) || 1; B.v[k] = k === i ? [0,-7,0] : add(mulv([d[0]/l,0,d[2]/l],1.5),UP,k > 9 || k === HAL || k === HAR ? 3.4+rng()*1.6 : 1.6); }); /* everything else jumps */
  sound('slam',.62); sound('bash',1.5); sound('sever',.9); sound('spray',1.6); stop = .15; shake = max(shake,.8); cam.kick = 1; buzz([40,20,90]); if (tune.ink) { ink = .07; inkAt = clock; }
  for (let k = 0; k < 12; k++) { const a = (k+rng()*.7)*TAU/12, d = [cos(a),0,sin(a)], r = .55+rng()*1.1; spray(c,add(d,UP,.25+rng()*.4),130,8,.16,S.floor); spill(c,add(mulv(d,4.5),UP,1.5),6,.7,1.4); stain(add(add(g,d,r),UP,.01),UP,.10+rng()*.10,mulv(d,9)); bit(g,add(mulv(d,4),UP,2+rng()*3),.9,.05+rng()*.07,EARTH2); } stain(add(g,UP,.01),UP,.62,null,1.1);
  const b = { f, at:mulv(head ? [0,.53,.06] : [0,.24,.10],S.stand/.86), out:[0,.3,1], from:head ? PEL : null, to:CHE, great:false, t:0, T:2.6, w:.8 }; spouts.push(b); for (let k = 0; k < 9; k++) lensRed.push({ x:k%2 ? .03+.24*Math.random() : .73+.24*Math.random(), y:.06+.8*Math.random(), r:.006+.026*Math.random()**2, k:Math.random(), at:clock+.03*k }); P.gore = min(1,(P.gore || 0)+.35); P.wet = 1; warm(.05);
}
/* T: seconds until the climax. The picture first shows him go down, then the hammer from where he lies, then the end of it */
function crushSoon(f, big) { if (f.loss.way !== 'stamp') return; mallet = { f, at:beat.peak, head:crushNth++%2, on:false }; if (!big) return; const q = cam.film, T0 = q.T, T = T0+AFTER*beat.per; Object.assign(q,{ T, k:0, plan:[['low',.42*T0/T],['under',.50*T0/T],['smash',1]] }); q.until = q.plan[0][1]*T; soon = { t:.10, v:.42 }; }
/* Logs, posts and slopes throw a body about. This one stays where the hammer can reach him, on the side he fell to */
function tether(f, q, dt) { const B = f.b, c = middle(B.p), n = f.loss.n, off = sub(add(P.p,n,1.7),c), l = flat(off), v = middle(B.v), k = 1-exp(-dt*12); if (l < .45 && flat(v) < 3) return; const u = min(1,3.2/(l*5 || 1)); for (const w of B.v) for (const i of [0,2]) w[i] += (off[i]*5*u-v[i])*k; }
function crushing(dt) {
  for (const f of [E,...GANG,...fallen]) { const B = f.b; if (!B || f.hp > 0 || f.st !== 'down') continue; if (f.pound && B.p[CHE][1] < sizeOf(f).floor+.30) { f.pound = 0; const c = B.p[f.cut ? CHE : HEA]; sound('slam',.6); shake = max(shake,.45); ground(c,.45); spray(c,UP,650,5.5,1.3,sizeOf(f).floor); spill(c,[0,3,0],26,2.6,1.3); shards(c,[0,2.5,0],8); stain([c[0],sizeOf(f).floor+.01,c[2]],UP,.44,null,.8); for (const v of B.v) v[1] += 1.4; } /* the ground gives him back a little */
    if (f.loss?.way === 'fold' && f.t < 3 && B.p[PEL][1] < sizeOf(f).floor+.5) { const foot = mix3(B.p[FTL],B.p[FTR],.5), d = sub(B.p[HEA],foot), l = flat(d); if (l < 1.35) { const u = l > .15 ? [d[0]/l,0,d[2]/l] : f.loss.n; for (const [i,k] of [[HEA,1],[CHE,.6],[FTL,-1],[FTR,-1],[KNL,-.5],[KNR,-.5]]) B.v[i] = add(B.v[i],u,k*dt*26*(1.35-l)); } } /* thrown down, he comes apart again and lies long, not in a ball */
    if (f.smear !== undefined && B.p[PEL][1] < sizeOf(f).floor+.42) { const v = flat(B.v[PEL]); if (v > .8 && (f.smear += v*dt) > .13) { f.smear = 0; const p = B.p[f.cut ? CHE : PEL]; stain([p[0],sizeOf(f).floor+.01,p[2]],UP,.13+rng()*.10,mulv(B.v[PEL],1.6)); } } }
  const q = mallet; if (!q) return; const f = q.f, m = hold().mv.crush, left = (q.at-beat.now)*beat.per; if (!f.b || P.hp <= 0 || arm !== 'hammer' || !P.on || !['attack','ground'].includes(P.st) || q.on && P.m !== 'crush' || left < -.4) return void (mallet = null);
  if (!q.on) { tether(f,q,dt); if (P.st === 'attack') { const [a,b] = times(); if (P.t < a+b*1.6) return; } q.on = true; go('attack'); Object.assign(P,{ m:'crush', mv:m, hitn:0, power:0, let:true, aim:null, goal:null, ext:0, adv:0, push0:9, push1:9, stepped:true, chain:0, weak:false, rush:false, pending:false, dive:false }); trail.length = 0; }
  tether(f,q,dt); epic = min(epic,.08); const c = f.b.p[q.head ? HEA : CHE], d = sub(c,P.p), l = flat(d) || 1, [a,b] = times(), a0 = a-P.ext; P.yaw += wrap(atan2(d[0],d[2])-P.yaw)*(1-exp(-dt*10)); if (left > .10) { const w = l-1.62, s = clamp(w*9,-4,5); P.v = [d[0]/l*s,P.v[1],d[2]/l*s]; } else P.v = [0,P.v[1],0];
  if (P.t < a-.01) P.ext = max(0,P.t+left-a0-b*.5); if (left > .3 && f.b.p[CHE][1] < sizeOf(f).floor+.4) for (const i of [HAL,HAR]) f.b.v[i] = add(f.b.v[i],sub(add(c,UP,.62),f.b.p[i]),dt*46); /* he sees it coming */ if (P.t >= a+b*.5-.004) { mallet = null; mash(f,q.head); epic = .55; }
}
