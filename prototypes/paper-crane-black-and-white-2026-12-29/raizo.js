// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: Raizo in three parts =================
   He starts in his helmet. When he has had enough the blades lock, and whoever presses on the drum wins it. Then the camp burns and so does his sword. Then the rain puts everything out, and at last there is one cut each, on the lightning. */
const RAIZO = 14, HELD = [10,5,1]; let phase3 = 0, bout = null, final1 = false; const runners = [];
const BAGS = [null,[['sweep','back'],['wave'],['sweep','back','slam'],['back','around'],['wave','sweep'],['jab','slam']],[['sweep','back','sweep'],['jab','jab'],['back','around','back'],['leap','sweep'],['jab','sweep','back'],['charge','back'],['slam','around']]];
MOVES.wave = { a:.95, b:.14, c:.95, far:1.4, d:1, ok:false, pound:1.3 };
/* he has been hurt: does something else begin now? */
function yields() { if (tale && step2().fated) { E.hp = max(E.hp,STANDS2.floor); return false; } if (!tale || !step2().boss || bout || final1 || E.hp > HELD[phase3]) return false; E.hp = HELD[phase3]; E.next = []; steady(); if (E.free) { E.free = false; E.b.limp?.fill(0); } P.pending = false; if (phase3 < 2) locked(); else last3(); return true; }
/* The nearest level piece of ground, away from the fires, so that both stand at one height */
function even(m, n) { let best = m, s = 1e9; const f = FIRES.filter(f => f[4](at2)).map(f => toFlat(f[1],f[2])); for (let r = 0; r < 13; r += 2) for (let k = 0; k < (r ? 12 : 1); k++) { const p = add(m,[sin(k/12*TAU)*r,0,cos(k/12*TAU)*r]), y = [-3,-1.5,1.5,3].flatMap(d => [H(p[0]+n[0]*d,p[2]+n[2]*d),H(p[0]+n[2]*d,p[2]-n[0]*d)]), v = (max(...y)-min(...y))*1.2+r*.12+(wallAt(p[0],p[2]) < 3 ? 6 : 0)+(f.some(q => len(sub(q,p)) < 3.6) ? 6 : 0); if (v < s) { s = v; best = p; } } return best; }
const face2 = (gap,o) => { const d = sub(o.p,P.p), n = norm([d[0],0,d[2]+1e-4]); let mid = mix3(P.p,o.p,.5); mid[1] = 0; mid = inside(even(mid,n)); return { n, mid, a:add(mid,n,-gap/2), b:add(mid,n,gap/2) }; };
/* Where a camera sees both from the side with nothing in between */
function aside(q, r, high) { const s = [q.n[2],0,-q.n[0]]; let best = null; const things = kegs.map(k => k.p); for (const k of [r,r*.8,r*.62]) for (const e of [1,-1]) { const eye2 = add(add(q.mid,s,k*e),UP,high); eye2[1] += max(0,.35-sight(eye2).d); if (!best && !things.some(p => { const d = sub(p,q.mid), a = dot(d,mulv(s,e)); return a > .6 && a < k+1 && abs(dot(d,q.n)) < 1.1+a*.45; }) && !veiled(eye2,add(q.mid,UP,1.2)) && sight(mix3(eye2,add(q.mid,UP,1.2),.5)).d > .2) best = eye2; } return best || add(add(q.mid,s,r*.6),UP,high+.6); }
function both2(kind, gap, o = E) { const q = face2(gap,o); bout = { kind, o, t:0, ...q, u:0, beat:Math.floor(beat.now), cry:0 }; bout.eye = kind === 'lock' ? aside(q,tall() ? 3.9 : 3.0,1.35) : aside(q,clamp(3.2/(Math.tan(.31)*max(1,innerWidth/innerHeight)),4.6,7.4),.62); go('lock'); if (o === E) foe('lock'); else { o.st = 'lock'; o.t = 0; o.guard = 0; } P.v = [0,0,0]; o.v = [0,0,0]; P.block = false; P.sheathed = false; P.dive = false; P.on3 = null; cam.film = null; inp.hit = {}; delete P.stuck; truce = 0; base = H(q.mid[0],q.mid[2]); }
function locked() { both2('lock',1.72); sound('clank',1.2); sound('slam'); shake = .5; cry('roar',E,1); }
/* The same with a man who knows how to fight, once each: he and the hero alone, and the hero cuts into his guard */
function locksWith(f) { if (f.kind !== 'duelist' || f.locked5 || arm !== 'sword' || bout || duel || scene || cam.film || P.horse || P.hp <= 0 || f.free || GANG.some(g => g !== f && inIt(g) && len(sub(g.p,P.p)) < 7)) return false; f.locked5 = true; both2('lock',1.62,f); sound('clank',1.2); shake = .4; cry('kiai',f,1); return true; }
function parted(q, won) { const f = q.o; bout = null; go('ground'); sound('break'); sparks(q.mid2 || add(q.mid,UP,1.4),[1,.9,.55],36,9); shake = .55; stop = tune.hit_stop*2; f.p = inside(add(q.mid,q.n,1.2)); P.p = inside(add(q.mid,q.n,-1.0)); if (won) { opened(f,1.7,q.n); f.v = mulv(q.n,5); tag('He gives way',add(f.p,UP,1.9),true); warm(.3); chainUp('Lock'); return; } f.st = 'stalk'; f.t = 0; f.think = 1; if (P.hp > 1) hurt(1,mulv(q.n,-1)); else { P.v = mulv(q.n,-6); go('hurt'); } }
function last3() { if (arm !== 'sword') { arm = 'sword'; P.grip = P.tip = undefined; P.chain = 0; } /* it ends with the sword, whatever he fought with */ both2('last',4.3); bout.go = 2.6+rng()*2.4; bout.fake = bout.go*.5; sound('gong'); { const s = [bout.n[2],0,-bout.n[0]], far4 = dot(sub(bout.eye,bout.mid),s) > 0 ? -1 : 1; for (const [a,b,t] of [[0,4.6,-5],[2.1,5.4,-4],[-2.4,5.2,-4.5]]) smoulder(add(add(bout.mid,s,b*far4),bout.n,a),t); heaven(add(bout.mid,s,4.6*far4)); } }
/* Lightning goes into the ground here */
const heaven2 = p => { for (let i = 0; i < 16; i++) bit(add(p,some(1)),[some(2)[0],2+rng()*4,some(2)[2]],1,.07,[1,.45,.1],1,-1); }; function heaven(p) { const q = [p[0],0,p[2]]; DEMO.bolt?.(set(q)); DEMO.flash?.(true); ground(q,1); sound('slam',1.2); sound('break'); shake = max(shake,.9); buzz([60,20,90]); for (let k = 0; k < 24; k++) bit(add(q,UP,.2),[some(6)[0],3+rng()*6,some(6)[2]],.9,.03+rng()*.06,k%3 ? WOOD3 : [1,.55,.15],k%3 ? 0 : 1); }
function bouts(dt) {
  if (tale && at2 === PART.duel) runs(dt); if (!bout) return; const o = bout.o; if (P.hp <= 0 || (o === E ? at2 !== PART.duel : o.hp <= 0 || !tale)) { bout = null; return; } const q = bout; q.t += dt; P.st = 'lock'; o.st = 'lock'; P.yaw = atan2(q.n[0],q.n[2]); o.yaw = P.yaw+PI; if (o !== E) { o.t = 0; o.v = [0,0,0]; truce = max(truce,.6); } if (q.kind === 'still') { gore = .3; return stillness(q,dt); } const near4 = 1-exp(-dt*12);
  if (q.kind === 'lock') {
    const b = Math.floor(beat.now); if (b !== q.beat) { q.beat = b; sound('ka',.8); DEMO.cue?.('taiko',0,-4,.9); } q.u -= dt*(.15+phase3*.05); const hit3 = took('attack',.2) || took('heavy',.2) || took('block',.2); if (hit3) { const off = abs(beat.now-Math.round(beat.now))*beat.per, on = off < .13; q.u += on ? .27 : .06; if (on) { sparks(q.mid2 || add(q.mid,UP,1.4),[1,.9,.55],26,8); sound('block'); buzz(30); shake = max(shake,.35); cry2('grunt'); tag('Push',add(q.mid,UP,1.9),true); } }
    const j = q.u*.42, w = sin(clock*37)*.012; P.p = mix3(P.p,add(q.a,q.n,j+w),near4); o.p = mix3(o.p,add(q.b,q.n,j-w),near4); shake = max(shake,.10); q.mid2 = add(add(q.mid,q.n,j),UP,1.42); if (rng() < dt*34) sparks(q.mid2,[1,.85,.5],2,4); if ((q.cry -= dt) < 0) { q.cry = 1.1; sound('clank',.35); cry('grunt',o,.6); }
    if (q.u >= 1 || q.u <= -1) { if (o === E) turned2(q.u > 0); else parted(q,q.u > 0); }
  } else {
    if (q.t > .25) gore = .3; /* black and white, until one of them bleeds */ P.p = mix3(P.p,q.a,near4*.5); E.p = mix3(E.p,q.b,near4*.5); if (q.fake && q.t > q.fake) { q.fake = 0; sound('step',.6); for (let k = 0; k < 6; k++) bit(add(q.mid,UP,1.6),[some(1)[0],.4,some(1)[2]],1.4,.05,[.6,.2,.1]); }
    if (!q.lit && q.t > q.go) { q.lit = true; DEMO.flash?.(true); sound('warn'); buzz(40); } const hit3 = q.t > 1.3 && (took('attack',.15) || took('heavy',.15)); if (hit3) { if (q.lit) oneCut(); else misses2(); } else if (q.lit && q.t > q.go+.66) misses2();
  }
}
/* The lock is over: into the next part, whoever won it */
function turned2(won) {
  const q = bout; bout = null; phase3++; E.rage = true; E.bag = null; go('ground'); sound('break'); sound('slam'); sparks(q.mid2,[1,.9,.55],46,10); shake = .7; slow = max(slow,.4); stop = tune.hit_stop*2.4; E.p = inside(add(q.mid,q.n,1.5)); P.p = inside(add(q.mid,q.n,-1.2)); hatOff(E,mulv(q.n,2)); foe('roar'); E.t = .6;
  if (won) { E.v = mulv(q.n,7); tag('He gives way',add(E.p,UP,1.9),true); warm(.3); } else if (P.hp > 1) hurt(1,mulv(q.n,-1)); else { P.v = mulv(q.n,-7); go('hurt'); }
  DEMO.flash?.(true); soon2 = { t:1.15, k:phase3 };
}
let soon2 = null; function turns2(dt) {
  if (!soon2 || (soon2.t -= dt) > 0 || P.hp <= 0) return; const k = soon2.k; soon2 = null; const at3 = f => set(add(f.p,UP,1.45)), rel = p => [p[0],p[1]-World.height(p[0],p[2]),p[2]], n = norm([P.p[0]-E.p[0],0,P.p[2]-E.p[2]]), s = [n[2],0,-n[0]], from = (f,a,b,h) => { const e = add(add(f.p,n,a),s,b); return rel(set([e[0],h,e[2]])); }; E.p = inside(E.p);
  if (k === 1) show2([{ eye:from(E,2.5,.9,.7), eye2:from(E,2.1,.8,.8), at:rel(at3(E)), d:2.4, say:'', fov:.62 }],() => { foe('stalk'); E.think = 1.2; for (let i = 0; i < 40; i++) bit(add(E.p,some(1)),[some(2)[0],2+rng()*3,some(2)[2]],1,.08,[1,.45,.1],1,-1); sound('spray'); cry('roar',E,1.2); { const c = mix3(E.p,P.p,.5), a0 = atan2(E.p[0]-P.p[0],E.p[2]-P.p[2]); let n = 0; for (const a of [.75,-.75,2.4,-2.4,0,3.1,1.6,-1.6]) { const p = add(c,[sin(a0+a)*6.8,0,cos(a0+a)*6.8]); if (n < 3 && wallAt(p[0],p[2]) > .8 && kindAt(p[0],p[2]) === 0) { n++; smoulder(p,-75); heaven2(p); } } } });
  else show2([{ eye:from(E,2.3,-.8,1.2), eye2:from(E,2.0,-.7,1.2), at:rel(at3(E)), d:2.2, say:'', fov:.6 }],() => { foe('stalk'); E.think = 1; sound('gong'); });
  scene.hold = true; hold2 = [[E,[...E.p]],[P,[...P.p]]]; E.v = [0,0,0]; if (!E.free) E.st = 'stalk';
}
/* both run at once; only one blade arrives */
function oneCut() { const q = bout; q.kind = 'still'; q.t3 = 0; q.from = [...P.p]; q.to = add(add(E.p,q.n,2.3),[q.n[2],0,-q.n[0]],.75); q.stay = [...E.p]; sound('dodge'); sound('swing2',1.3); cry2('kiai'); buzz(40); DEMO.flash?.(true); word = null; }
/* They have passed each other. Nothing moves but the rain. Then his sword clicks home */
function stillness(q, dt) {
  const was = q.t3; q.t3 += dt; const u = smooth(0,.13,q.t3); P.p = mix3(q.from,q.to,u); E.p = [...q.stay]; if (was < .07 && q.t3 >= .07) { sound('cut',1.2); sparks(add(E.p,UP,1.45),[1,1,.95],16,9); shake = .3; } if (was < .75 && q.t3 >= .75) sound('spray',.3); if (q.t3 > .8 && rng() < dt*9) spill(add(E.p,UP,1.5),[0,-.4,0],1,.3,.8);
  if (was < .16 && q.t3 >= .16) { q.mid = mix3(q.stay,q.to,.5); q.mid[1] = 0; q.t = .5; q.eye = aside(q,clamp(2.5/(Math.tan(.36)*max(1,innerWidth/innerHeight)),3.4,5.6),.8); } /* from nearer by, both of them in it */ if (q.t3 < 1.85) return; bout = null; final1 = true; go('ground'); const n = q.n; E.guard = 0; E.hp = .1; foe('stalk'); cam.film = null; slay(E,n,norm(add(cross(UP,n),UP,.35)),hold().mv.fin,'fin',true); sound('click'); E.loss.cut = 'head'; E.fuse = .05; warm(1); P.idle = 0;
}
function misses2() { const q = bout, n = mulv(q.n,-1); bout = null; sound('swing2'); E.p = add(q.a,q.n,-1.6); P.p = add(q.mid,q.n,-.4); E.yaw = atan2(n[0],n[2]); go('ground'); foe('stalk'); E.think = 3; const h = P.hp; hurt(1,n); cry('kiai',E,1); if (h > 1) later3 = 1.6; }
let later3 = 0; function again3(dt) { if (later3 > 0 && (later3 -= dt) <= 0 && P.hp > 0 && at2 === PART.duel && !bout) last3(); }

/* ---------- The burning sword and the fire that runs along the ground ---------- */
function burnsOn(c) { runners.push({ p:[c[0],0,c[2]], d:[sin(E.yaw),0,cos(E.yaw)], t:0, did:false }); { const r = runners.at(-1); torch(.5,() => runners.includes(r) ? add(r.p,UP,.35) : null); } sound('spray'); sound('slam'); }
let blazing = false; function runs(dt) {
  if (phase3 === 1 && E.b && E.hp > 0 && E.st !== 'lock') { const a = E.b.p[HAR], b = E.b.p[TIP]; if (rng() < dt*30) bit(mix3(a,b,.25+rng()*.75),[some(.3)[0],1.1+rng()*1.3,some(.3)[2]],.6,.016+rng()*.02,[.85,.42,.06],1,-1); if (!blazing) { blazing = true; torch(.20,() => blazing && phase3 === 1 && at2 === PART.duel && E.b && E.hp > 0 ? mix3(E.b.p[HAR],E.b.p[TIP],.68) : (blazing = false,null)); } }
  for (let i = runners.length; i--;) { const r = runners[i]; r.t += dt; r.p = add(r.p,r.d,12.5*dt); for (let k = 0; k < 2; k++) bit(add(r.p,[some(.35)[0],.05,some(.35)[2]]),[r.d[0]*2,1.8+rng()*2.4,r.d[2]*2],.5,.03+rng()*.03,[.85,.42,.06],1,-1); if (!r.did && P.hp > 0) { const d = sub(P.p,r.p); if (flat(d) < .85 && P.p[1] < .7 && !(P.st === 'dodge' && P.t < safeFor()) && P.calm > .9) { r.did = true; hurt(1,r.d); } } if (r.t > 1 || wallAt(r.p[0],r.p[2]) < .2) runners.splice(i,1); }
  turns2(dt); again3(dt);
}
/* from the start of this part of the story, or where he fell */
function rebout(fresh) { if (fresh) phase3 = 0; bout = null; final1 = false; soon2 = null; later3 = 0; runners.length = 0; E.full = RAIZO; E.hp = [RAIZO,HELD[0],HELD[1]][phase3]; E.rage = phase3 > 0; E.bag = null; if (phase3) { E.hat = false; known.add(BOSS); } }
function boutView() { const q = bout, u = smooth(0,.5,q.t), to = q.kind === 'lock' ? add(q.mid,UP,1.28) : add(q.mid,UP,1.0), e = mix3(q.eye,to,q.kind === 'lock' ? -.10*(1-u)+min(.16,q.t*.03) : min(.14,q.t*.022)), s = shake*.05; return { eye:set(add(e,[sin(clock*61)*s,sin(clock*73)*s,0]),base), at:set(add(to,q.n,q.kind === 'lock' ? q.u*.35 : 0),base), fov:tall() ? .82 : .62+(q.kind === 'still' ? .10 : 0), roll:q.kind === 'lock' ? q.u*.07 : 0, R:40, near:true, raw:true, cut:true }; }
function boutOver(W, H2) {
  const q = bout; if (q.kind === 'still') return; if (q.kind === 'last') { if (q.lit) { X.globalAlpha = max(0,(DEMO.calm ? .2 : .8)-(q.t-q.go)*3); X.fillStyle = '#fff'; X.fillRect(0,0,W,H2); X.globalAlpha = 1; } return; } const p = seen(q.mid2 || add(q.mid,UP,1.4)); if (!p) return; const f = beat.now-Math.floor(beat.now), R = 30, r = R+58*(1-f); X.lineWidth = 5; X.strokeStyle = 'rgba(18,14,12,.6)'; X.beginPath(); X.arc(p[0],p[1],R+1,0,TAU); X.stroke(); Ink.enso(X,p[0],p[1],R,5,1,3,Ink.GOLD || '#e0b050',0); X.globalAlpha = f; X.lineWidth = 4; X.strokeStyle = Ink.BONE; X.beginPath(); X.arc(p[0],p[1],r,0,TAU); X.stroke(); X.globalAlpha = 1;
  const w = min(330,W*.6), x = W/2-w/2, y = H2*.80, u = (q.u+1)/2; Ink.brush(X,x,y,x+w,y,17,5,'rgba(12,9,8,.75)'); Ink.brush(X,x,y,x+w*u,y,12,5,Ink.BONE); Ink.brush(X,x+w*u,y,x+w,y,12,6,Ink.SHU);
}
