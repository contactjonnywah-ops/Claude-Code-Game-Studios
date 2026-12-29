// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: what each man in a group is for =================
   The board goes in front of the archer and steps out of the line while he draws: that is when there is a way in. It also goes in front of whoever has just been thrown down.
   One of three or more walks round to the hero's back, calls, and cuts. Look at him before he gets there and he loses heart. Still one blade at a time: pack.js hands out the turns */
const bearing = p => atan2(p[0]-P.p[0],p[2]-P.p[2]), round9 = f => wrap(bearing(f.p)-cam.yaw), plainMan = f => !f.kind || f.kind === 'ronin' || f.kind === 1;
const flank = { f:null, t:0, wait:5, side:1, past:false, told:0 };
/* whom each board covers: a friend on the ground first, else the nearest archer. One board to an archer */
function covers(on) {
  for (const f of on) f.board = null; for (const f of on.filter(shielded)) { const by = q => len(sub(q.p,f.p)); f.ward = GANG.filter(q => q !== f && q.hp > 0 && floored(q) && by(q) < 4.5 && len(sub(q.p,P.p)) < 5).sort((a,b) => by(a)-by(b))[0] || on.filter(q => bowman(q) && !q.board && by(q) < 18).sort((a,b) => by(a)-by(b))[0] || null; if (f.ward && bowman(f.ward)) f.ward.board = f; }
}
const warding = f => shielded(f) && f.ward?.hp > 0 && f !== pack.next && (bowman(f.ward) || floored(f.ward)) ? f.ward : null;
/* How far in front of the hero the board stands, or nothing */
const wardRing = f => { const q = warding(f); return !q ? 0 : bowman(q) ? 3.6 : clamp(len(sub(q.p,P.p))-1.1,1.7,3.6); };
/* Where he goes round to: [which way, how fast] */
function rounds(f) {
  if (f === flank.f && f !== pack.next) return abs(round9(f)) > 2.5 ? [0,0] : [flank.side,3.1];
  const q = warding(f); if (!q) return null; if (q.draw > 0) f.opens = clock+.9; const w = wrap(bearing(q.p)+(f.opens > clock ? (f.k%2 ? 1 : -1)*.30 : 0)-bearing(f.p)); return abs(w) < .05 ? [0,0] : [w > 0 ? 1 : -1,min(3.6,.8+abs(w)*9)];
}
/* A friend between him and the hero? His own board does not count, it opens */
const inLane = (f, q) => { const d = sub(P.p,f.p), l = flat(d) || 1, e = sub(q.p,f.p), u = (e[0]*d[0]+e[2]*d[2])/l; return u > .3 && u < l && abs(e[0]*d[2]-e[2]*d[0])/l < .6; }, laneShut = f => GANG.some(q => q !== f && q !== f.board && q.hp > 0 && q.p[1] > -9 && !floored(q) && inLane(f,q));
/* An archer who is not drawing gets behind his board, or steps out until nobody is in the way */
function shifts(f) { const b = bearing(f.p), round = [cos(b),0,-sin(b)], w = f.board ? wrap(bearing(f.board.p)-b) : 0, v = f.board ? abs(w) > .4 ? (w > 0 ? 3 : -3) : 0 : laneShut(f) ? f.k%2 ? 2 : -2 : 0, to = add(f.p,round,Math.sign(v)*.9); return v && wallAt(to[0],to[2]) > .8 && kindAt(to[0],to[2]) < WET ? mulv(round,v) : [0,0,0]; }
function flanks(on, dt) {
  const f = flank.f; if (!f) { if ((flank.wait -= dt) > 0 || on.length < 3 || mode === 'story' || P.calm < 1.5 || truce > 0) return; const q = on.filter(q => plainMan(q) && q !== pack.next && able(q) && len(sub(q.p,P.p)) < 6.5).sort((a,b) => abs(round9(b))-abs(round9(a)))[0]; if (q) Object.assign(flank,{ f:q, t:0, side:round9(q) >= 0 ? 1 : -1, past:false }); return; }
  const over = (t = 7+rng()*5) => { flank.f = null; flank.wait = t; if (pack.next === f && f.st !== 'attack') pack.next = null; }; flank.t += dt; if (f.st === 'attack') { flank.went = true; return; } if (flank.went || !inIt(f) || f.st !== 'stalk' || f.fear || truce > 0 || flank.t > 9) { flank.went = false; return over(); }
  const o = abs(round9(f)); if (o > 1.5) flank.past = true; if (flank.past && o < .8) { f.fear = .8; f.guard = 0; f.lax = 2.5; cry('dread',f,.8); say('Seen.',.8); return over(); }
  if (o > 2.2 && pack.next !== f && pack.gap <= 0) { if (pack.next) pack.next.think = max(pack.next.think,.4); pack.next = f; pack.rank.delete(f); f.think = .6; f.guard = 0; f.lax = 2; cry('kiai',f,1); if (flank.told++ < 3) say('Behind you.',1.1); }
}
