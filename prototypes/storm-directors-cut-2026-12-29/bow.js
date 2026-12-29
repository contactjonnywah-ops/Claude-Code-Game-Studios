// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: archers, arrows, and a spear that is thrown =================
   An archer keeps away and shoots by himself, but never two at a time and never into the moment of another man's cut. The ring on him closes as the arrow arrives.
   Block then and it is turned aside; in the very middle it goes back where it came from. A cut at the right moment splits it, a dodge lets it by, and whoever stands in its way has it. */
const SHAFT = 34, DRAWN = 1.15, flying = [], litter = []; let volley = 0;
const bowman = f => f.kind === 'archer', chestOf = f => f.b ? add(f.b.p[CHE],UP,-.06) : add(f.p,UP,1.2);
/* From where he stands: is there nobody and nothing between? */
const clearShot = f => { const a = add(f.p,UP,1.35), b = body(); for (const u of [.25,.5,.75]) if (sight(mix3(a,b,u)).d < .15) return false; return !veiled(a,b); };
/* Every tick, for one who is on his feet and not held up by anything */
function shoots(f, dt) {
  const d = sub(P.p,f.p), l = flat(d) || 1, face = atan2(d[0],d[2]), turn = q => f.yaw += clamp(wrap(face-f.yaw),-q*dt,q*dt); if (f.st === 'stalk') { f.st = 'aim'; f.t = 0; f.draw = 0; f.rest = .4+rng()*.6; } if (f.st !== 'aim') { f.draw = 0; return; }
  f.guard = 0; turn(7); f.hop = max(0,(f.hop || 0)-dt); let go2 = [0,0,0]; const away2 = [-d[0]/l,0,-d[2]/l], side = [away2[2],0,-away2[0]], ok = p => wallAt(p[0],p[2]) > .8 && kindAt(p[0],p[2]) < WET;
  if (l < 2.7 && f.hop <= 0 && !P.stuck) { f.hop = 2.6; f.draw = 0; springs(f,7.5); f.rest = .5; return; } // too near: he leaps back once, then he is yours
  if (l < (GANG.some(q => q !== f && inIt(q) && !bowman(q)) ? 8.5 : 6.5)) { const back = add(f.p,away2,1.2); go2 = ok(back) ? mulv(away2,f.draw > .1 ? 1.1 : 3.3) : mulv(side,(f.k%2 ? 1 : -1)*2.2); } else if (l > 15 || !clearShot(f)) go2 = mulv(d,2.8/l); if (!(f.draw > 0)) go2 = add(go2,shifts(f)); f.v = mix3(f.v,go2,1-exp(-dt*7));
  if (P.hp <= 0 || truce > 0) { f.draw = max(0,f.draw-dt*3); return; } if (f.fear) { f.draw = 0; return; }
  if (!f.draw) { if ((f.rest -= dt) > 0 || volley > 0 || abs(wrap(face-f.yaw)) > .3 || l > 16 || !clearShot(f) || GANG.some(q => q !== f && bowman(q) && q.draw > 0) || laneShut(f) || pack.next && pack.next.st === 'attack') return; f.draw = .001; sound('warn'); if (rng() < .5) cry('grunt',f,.4); }
  f.draw += dt/DRAWN; const hit2 = [E,...GANG].find(q => q !== f && q.st === 'attack' && !q.did), due = (1-f.draw)*DRAWN+l/SHAFT; if (hit2 && abs((hit2.due ?? 9)-due) < .42) f.draw = min(f.draw,.86); // he holds it until the other blade has come down
  if (f.board && inLane(f,f.board)) f.draw = min(f.draw,.86); /* and until his board is out of the way */ f.due = max(.01,due); if (f.draw >= 1) { f.draw = 0; f.rest = 1.5+rng()*1.3; volley = .75; loose(f); }
}
function loose(f) { const F = frame(f.p,[sin(f.yaw),0,cos(f.yaw)]), p = at(F,[-.05,1.42,.62]), d = norm(sub(body(),p)); flying.push({ kind:'arrow', p, d, f, own:f, v:SHAFT, t:0, trail:1 }); f.jolted = .14; sound('swing2',.9); sound('ka',.55); cry('kiai',f,.45); }
/* A dead man from afar: as if a sword had done it, whatever is in the hero's hand */
function shotDead(f, d, shape = 'side') { const was = arm, n = norm([d[0],0,d[2]]); arm = 'sword'; f.guard = 0; slay(f,n,norm(add(cross(UP,n),UP,-.3)),{ shape },'l1',false); arm = was; push(f,add(f.p,UP,1.2),mulv(d,8),.9); }
/* It stays where it struck. In a man it is kept in the frame of his chest */
function sticks(q, f) { if (f?.b) { const T = trunk(f.b.p).T, s = sizeOf(f).stand/.86, y = clamp(local(T,q.p)[1],.10*s,.42*s), n = way({ x:[T.x[0],T.y[0],T.z[0]], y:[T.x[1],T.y[1],T.z[1]], z:[T.x[2],T.y[2],T.z[2]] },q.d); (f.pins ||= []).push({ o:add([clamp(n[0],-1,1)*-.05,y,-n[2]*.02],n,-.02), d:n, kind:q.kind, arm:q.arm }); if (f.pins.length > 4) f.pins.shift(); spill(q.p,add(mulv(q.d,-2),UP,1),14,1.4); sound('stab',.9); } else { litter.push({ p:[...q.p], d:q.d, kind:q.kind, t:0 }); if (litter.length > 26) litter.shift(); sound('ka',.35); } }
const splits = q => P.st === 'attack' && !P.weak && P.t > contact()-.11 && P.t < contact()+.13 && abs(wrap(atan2(-q.d[0],-q.d[2])-P.yaw)) < 1.3;
/* Gives back false when the arrow is no more */
function meets(q) {
  const from = mulv(q.d,-1), front = abs(wrap(atan2(from[0],from[2])-P.yaw)) < 1.5; if (truce > 0 || P.hp <= 0 || P.st === 'dodge' && P.t < safeFor()+.10 || ['mantle','dead'].includes(P.st)) { if (P.st === 'dodge' && !q.past) { q.past = 1; inTime(); sound('swing'); say('Close.',.7); } return true; }
  const n = [q.d[0],0,q.d[2]], spin2 = () => { props.push({ a:[...q.p], b:add(q.p,q.d,.8), va:add(mulv(from,2),UP,4+rng()*2), vb:add(add(mulv(from,3),UP,2),some(3)), L:.8, k:1, arm:'arrow', t:0 }); };
  if (P.block && front) { if (P.guard < tune.parry_time*1.25) { const fine = P.guard < .14; sparks(q.p,[1,.9,.55],20,8); flare = .8; sound('parry'); owe('block'); inTime(fine ? 2 : 1); buzz(25); if (q.own?.hp > 0 && fine) { tag('Perfect',q.p,1); slow = max(slow,.5); q.back = q.own; q.d = norm(sub(chestOf(q.own),q.p)); q.v = 30; q.t = 0; rideOn(q,q.own); chainUp('Sent back'); return true; } spin2(); chainUp('Deflect'); } else { sparks(q.p,[1,.75,.4],8,5); sound('block'); owe('block',.6); spend(16); P.v = mulv(n,2.4); spin2(); } return false; }
  if (splits(q)) { sparks(q.p,[1,.9,.6],16,7); sound('clank'); sound('swing2',.8); tag('Perfect',q.p,1); inTime(2); chainUp('Split'); buzz(20); for (const e of [-1,1]) props.push({ a:add(q.p,q.d,.1), b:add(q.p,q.d,.45), va:[q.d[2]*e*4+q.d[0]*5,2.5,-q.d[0]*e*4+q.d[2]*5], vb:[q.d[2]*e*5+q.d[0]*5,2,-q.d[0]*e*5+q.d[2]*5], L:.4, k:.5, arm:'arrow', t:0 }); return false; }
  if (P.calm < .9 || P.st === 'attack' && ['crit','fin','draw','crush'].includes(P.m)) return true; hurt(1,n); sound('stab'); return false;
}
function arrows(dt) {
  volley = max(0,volley-dt); let n = 0; if (!scene) for (const f of GANG) if (bowman(f) && f.hp > 0 && f.p[1] > -9 && f.st !== 'wait') shoots(f,pace(f,dt)); if (P.st === 'attack' && P.m === 'cast' && !P.sent && P.t > contact()) { P.sent = true; (P.extra ? castBlade : castSpear)(P.castAt?.hp > 0 ? P.castAt : null); }
  for (const q of flying) { q.t += dt; if (q.t > 3) continue; if (q.back) { if (q.back.b && q.back.hp > 0) q.d = norm(sub(chestOf(q.back),q.p)); } else if (q.own && q.t < 9 && flat(sub(body(),q.p)) > 2.2 && P.st !== 'dodge') q.d = norm(mix3(q.d,norm(sub(body(),q.p)),1-exp(-dt*9)));
    const step2 = q.v*dt, a = q.p, b = add(a,q.d,step2), m = mix3(a,b,.5); let gone = false; if (q.kind === 'spear') { q.d = norm([q.d[0],q.d[1]-dt*.16,q.d[2]]); }
    for (const f of [E,...GANG]) { if (f === q.own && !q.back || f.hp <= 0 || !f.b || f.p[1] < -9 || f.st === 'gone' || q.hits?.has(f)) continue; const c = sub(chestOf(f),m), side = len(add(c,q.d,-dot(c,q.d))); if (dot(c,q.d) < -step2 || abs(dot(c,q.d)) > step2*.5+.35 || side > (f === E ? .55 : .42)) continue; q.p = add(chestOf(f),q.d,-.12); gone = pierced(q,f); if (gone) break; } if (gone) continue;
    if (!q.back && q.own && P.hp > 0) { const c = sub(body(),m); if (abs(dot(c,q.d)) < step2*.5+.38 && len(add(c,q.d,-dot(c,q.d))) < .62 && !meets(q)) continue; }
    q.p = q.back && q.v ? add(q.p,q.d,step2) : b; const g = near(q.p,.02); if (g.d < .02) { q.p = add(g.c,q.d,-.02); q.d = norm([q.d[0],min(q.d[1],-.30),q.d[2]]); if (q.kind === 'blade') { sound('clank',.7); sparks(q.p,[1,.9,.6],6,4); falls4(q,[q.d[0]*-1.5,3,q.d[2]*-1.5]); continue; } sticks(q); if (q.kind === 'spear') landed2(q); continue; } if (q.p[1] < -2 || q.p[1] > 30) { if (q.kind === 'spear') landed2(q); continue; } flying[n++] = q; }
  flying.length = n; for (const q of litter) q.t += dt; fetch();
}
/* What an arrow, or the spear, does to the man it finds. True when it stays in him */
function pierced(q, f) {
  if (covered(f,q.d)) { sound('block'); sound('stab',.5); if (q.kind === 'spear') { f.wall = 0; splits3(f,norm([q.d[0],0,q.d[2]])); landed2(q); } else { f.v = add(f.v,q.d,.8); f.flash = .3; if (rng() < .3) say('Stuck in the wood.',.8); props.push({ a:[...q.p], b:add(q.p,q.d,-.8), va:[0,2,0], vb:add(mulv(q.d,-2),some(3)), L:.8, k:1, arm:'arrow', t:0 }); } return true; }
  if (q.kind === 'blade') return bladed(q,f); offIt(q); if (q.kind === 'spear') return impaled(q,f); const friend = !q.back; if (f === E) { if (E.st === 'attack' || E.guard) { sparks(q.p,[1,.9,.6],10,6); sound('clank'); return true; } E.hp = max(.5,E.hp-.5); sticks(q,f); return true; }
  sticks(q,f); epic = max(epic,friend ? .35 : .5); if (friend) say('Hit by his own side’s arrow.',1.2); if (!friend || (f.hp -= 1) <= 0) { if (f.grit > 0 && f.kind !== 'archer') { f.grit--; f.hp = tune.husk_health; Object.assign(f,{ st:'reel', t:0, guard:0, ft:null, v:mulv(q.d,3) }); } else shotDead(f,q.d); } else if (!f.free) Object.assign(f,{ st:'reel', t:0, guard:0, ft:null, v:mulv(q.d,2.4) }); return true;
}

/* ---------- The spear, thrown: Heavy with the spear at a man who is out of its reach. It nails him, then it has to be fetched ---------- */
let far3 = null; /* where it is: { f } in a man, or { p } in the ground */
const outOfReach = () => { const own = arm === 'spear' && !far3; if (!own && !looseBlade()) return null; const f = onlyTarget(); if (!f || f === D) return null; const l = len(sub(f.p,P.p)); return l > (own ? 5 : 4) && l < 17 ? f : null; };
const onlyTarget = () => lock ? target() : [E,...GANG].filter(f => f.hp > 0 && f.p[1] > -9 && !f.hide && f.st !== 'gone').map(f => { const d = sub(f.p,P.p), l = flat(d); return { f, s:l+9*abs(wrap(atan2(d[0],d[2])-(wish.l > .3 ? atan2(wish.x,wish.z) : cam.yaw))) }; }).sort((a,b) => a.s-b.s)[0]?.f;
for (const w of Object.values(ARMS)) w.mv.cast = { ...BLOW(.30,.10,.42,0,0,0,0,'over',14,{ slow:1, lead:1 }), art:'over' };
const hurl = f => { P.castAt = f; P.sent = false; const d = sub(f.p,P.p); if (arm !== 'spear' || far3) kicksUp(); must = f; strike('cast'); must = null; P.aim = null; P.yaw = atan2(d[0],d[2]); P.chain = 0; };
function castSpear(f) { const p = add(add(P.p,UP,1.5),[sin(P.yaw),0,cos(P.yaw)],.5), l = f ? len(sub(f.p,P.p)) : 9, lead = f ? add(chestOf(f),f.v || [0,0,0],l/27) : add(p,[sin(P.yaw),-.05,cos(P.yaw)],9); flying.push({ kind:'spear', p, d:norm(add(sub(lead,p),UP,l*l*.0032)), v:27, t:0, trail:1.6, hits:new Set() }); rideOn(flying[flying.length-1],f); sound('heavy'); cry2('kiai'); shake = max(shake,.12); buzz(30); far3 = {}; arm = 'sword'; P.sheathed = false; if (tale) owned.delete('spear'); }
const cry2 = k => DEMO.cry?.(k,1.1,.95,...flatTo(P.p[0],P.p[2]),0);
function impaled(q, f) { q.hits.add(f); const n = norm([q.d[0],0,q.d[2]]); stop = max(stop,tune.hit_stop*2); shake = max(shake,.4); buzz([20,20,60]); sound('stab',1.3); sound('thud'); spray(q.p,add(q.d,UP,.4),700,7,.45); spray(add(q.p,q.d,.3),add(q.d,UP,.2),500,9,.35); owe('kill');
  if (f === E) { E.hp = max(.5,E.hp-1.5); E.soak = clamp(1-E.hp/E.full,0,1); sticks(q,f); far3 = { f }; if (E.st !== 'roar') foe('reel'); E.poise -= tune.enemy_stance*.4; return true; }
  if (f.grit > 1) { f.grit--; sticks(q,f); far3 = { f }; Object.assign(f,{ st:'reel', t:0, guard:0, ft:null, v:mulv(n,4) }); return true; }
  f.grit = 0; sticks(q,f); far3 = { f }; const big = !cam.film; shotDead(f,q.d,'stab2'); if (f.b) { fall(f,add(mulv(n,7.5),UP,2.6),[n[2]*2.2,0,-n[0]*2.2]); brace(f,'back',9); } epic = max(epic,.6); chainUp('Thrown'); return true; }
function landed2(q) { far3 = { p:[...q.p] }; ground(q.p,.4); }
/* Walk up to it and it is his again */
function fetch() { if (!far3) return; const f = far3.f, home = f ? [f,...fallen].find(g => g.b && g.pins?.some(p => p.kind === 'spear')) : null, p = far3.p || home?.b && home.b.p[CHE] || (f ? f.p : null); far3.at = p; if (!p || P.st !== 'ground' && P.st !== 'attack' || home && home.hp > 0) return; if (flat(sub(p,P.p)) < 1.5) { regain(home); sound('pull'); wieldBack(); } }
function regain(home) { for (const g of [far3?.f,home]) if (g?.pins) g.pins = g.pins.filter(p => p.kind !== 'spear'); const i = litter.findIndex(q => q.kind === 'spear'); if (i >= 0) litter.splice(i,1); for (let k = flying.length; k--;) if (flying[k].kind === 'spear') flying.splice(k,1); far3 = null; if (tale) owned.add('spear'); }
const wieldBack = () => { if (arm !== 'spear') { arm = 'spear'; P.chain = 0; P.sheathed = false; P.putting = 0; P.grip = P.tip = undefined; } say('He has the spear back.',1.4); };
const clearShots = () => { if (far3) regain(); flying.length = litter.length = 0; volley = 0; };

/* ---------- How it looks ---------- */
/* p: the point. d: which way it flies */
function drawArrow(p, d, k = 1, bare2 = 0) { const X2 = norm(cross(abs(d[1]) > .95 ? [1,0,0] : UP,d)), F = { o:p, x:X2, y:cross(d,X2), z:d }; if (bare2 < 1) on('cone',F,[0,0,.02],[.026*k,.10*k,.010*k],STEEL,PI/2); seg(add(p,d,-.02),add(p,d,-.86*k),.0085*k,[.55,.44,.28],'pipe'); for (const e of [-.55,0,.55]) on('cube',F,[sin(e*2.2)*.02*k,cos(e*2.2)*.02*k,-.75*k],[.004,.045*k,.17*k],CREAM,0,0,-e*2.2); }
function drawPins(f) { if (!f.b || !f.pins) return; const T = trunk(f.b.p).T; for (const p of f.pins) { const d = norm(way(T,p.d)), o = at(T,p.o); if (p.kind === 'spear') drawArm('spear',frame(add(o,d,-1.42),d,abs(d[1]) > .92 ? T.z : UP),0,.6); else if (p.kind === 'blade') drawArm(p.arm,frame(add(o,d,p.arm === 'spear' ? -1.42 : -.62),d,abs(d[1]) > .92 ? T.z : UP),0,.6); else drawArrow(add(o,d,.10),d,1,.5); } }
/* A long bow, held a third from its foot. The other hand has the string while it is drawn */
function drawBow(f, S, other) { const u = f.st === 'aim' ? smooth(0,.8,f.draw || 0) : 0, W2 = [.20,.12,.09], P2 = t => at(S,[0,lerp(-.10,-.34,abs(t)**1.7)-.13*u*abs(t)**2+(abs(t) > .86 ? .035 : 0),t > 0 ? t*(1.16-.10*u) : t*(.72-.06*u)]); let a = P2(-1); for (let k = 1; k <= 12; k++) { const b = P2(k/6-1); seg(a,b,.020-.008*abs(k/6-1.1),k%3 ? W2 : [.62,.50,.30],'pipe'); a = b; } const s = u > .05 ? other : at(S,[0,-.36,.2]); seg(P2(1),s,.0045,CREAM,'pipe'); seg(s,P2(-1),.0045,CREAM,'pipe'); if (u > .05) { const g = add(S.o,norm(S.z),.06), d = norm(sub(g,other)); drawArrow(add(other,d,.88),d); } }
/* His stance: side on, the bow arm out, the other hand back to his ear */
function bowStands(f, g) { const u = f.st === 'aim' ? smooth(0,.85,f.draw || 0) : 0, k = f.jolted > 0 ? 1 : 0, x = sin(clock*37+f.k)*.004*smooth(.7,1,f.draw || 0); if (f.st === 'aim') Object.assign(g,{ hR:mix3([-.22,1.02,.36],[-.03+x,1.42,.60],max(u,k)), sw:norm(mix3([.25,.9,.35],[.04,1,-.03],max(u,k))), hL:mix3([.16,1.0,.26],[k ? .42 : .15,1.45,k ? -.28 : -.12],max(u,k)), twist:.55*max(u,k)+.1, lean:.02 }); else if (f.st === 'wait' || f.st === 'home') Object.assign(g,{ hR:[-.30,.98,.16], sw:[.02,1,.05] }); }
function drawShots() { drawKegs(); drawBoulders(); drawHorses(); drawRain(); for (const f of [...GANG,...fallen]) drawChain(f); for (const f of GANG) drawWall(f); drawThrown(); for (const q of flying) if (q.kind !== 'blade') q.kind === 'spear' ? drawArm('spear',frame(add(q.p,q.d,-1.75),q.d,UP),.25) : drawArrow(q.p,q.d); for (const q of litter) q.kind === 'spear' ? drawArm('spear',frame(add(q.p,q.d,-1.5),q.d,abs(q.d[1]) > .92 ? [1,0,0] : UP),0) : drawArrow(add(q.p,q.d,.12),q.d); for (const f of [E,...GANG,...fallen]) if (f.b && f.p[1] > -9) drawPins(f); }
/* Whose arrow is on its way to you, how long it still takes, and where to look for it */
const incoming = () => { let best = castNow(); for (const f of GANG) if (bowman(f) && f.st === 'aim' && f.draw > 0 && f.hp > 0) { const q = { f, due:f.due }; if (!best || q.due < best.due) best = q; } for (const q of flying) if (q.own && !q.back && !q.past) { const due = flat(sub(body(),q.p))/q.v; if (!best || due < best.due) best = { f:q.own, due, p:q.p }; } return best; };
