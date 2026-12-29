// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: how several men fight one =================
   One blade at a time, whoever it belongs to and whatever set it off. When it is over there is a breath in which nobody comes: that one is the hero's. Then one man steps in and calls out, and only then he cuts.
   The others keep further off, go round, make as if to come, and give ground when a friend dies. */
const pack = { next:null, gap:1.2, rank:new Map(), sort:0, feint:2, side:1, cried:-9 }, inIt = f => f.hp > 0 && !f.hide && !['wait','home','face','gone'].includes(f.st);
/* Every way to an attack goes through here: his turn, an answer to a bad blow, and what follows a step aside. A man's own string goes on */
const mayCut = f => !bowman(f) && !holdsOff(f) && (f.st === 'attack' || duel?.f === f || ![E,...GANG].some(q => q !== f && q.hp > 0 && q.st === 'attack')), breath = () => (tale ? 1.25-.03*at2 : 1.25-.06*min(round,6))+rng()*.55;
/* Never from behind the camera or while the hero is bound to a finishing blow */
const able = f => f.st === 'stalk' && !f.fear && !(f.braced > clock) && f.kind !== 'duelist' && !unseen(f) && abs(wrap(atan2(f.p[0]-P.p[0],f.p[2]-P.p[2])-cam.yaw)) < 1.1 && len(sub(f.p,P.p)) < 8;
/* A great kill belongs to him who does it. From the blow until the picture is his again, and a moment longer, a cut on its way is broken off, everybody steps back and nobody begins a new one */
const QUIET = .9; let truce = 0; function giveWay(dt) {
  if (truce > 0) truce = cam.film && !cam.film.duel || P.stuck || mallet ? QUIET : max(0,truce-dt); if (!(truce > 0)) return;
  pack.next = null; pack.gap = max(pack.gap,.6); for (const f of GANG) if (inIt(f)) { if (f.st === 'attack' && (!f.did || f.mv.next) || f.st === 'clash') { f.st = 'stalk'; f.t = 0; f.due = 9; f.v = [0,0,0]; } f.guard = 0; f.think = max(f.think,truce+.3); if (f.st === 'stalk') f.fear = max(f.fear,truce); }
  E.next = []; if (E.hp > 0 && E.st === 'attack' && !E.did) { E.p[1] = HOME[1]; E.due = 9; foe('stalk'); } if (E.hp > 0) E.think = max(E.think || 0,truce+.3);
}
function packed(dt) {
  const on = GANG.filter(inIt), far2 = f => len(sub(f.p,P.p)), busy = on.find(f => f.st === 'attack'); if (P.hp <= 0 || !on.length) { pack.next = flank.f = null; return; }
  if ((pack.sort -= dt) <= 0) { pack.sort = .7; covers(on); pack.rank.clear(); on.filter(f => f !== pack.next).sort((a,b) => far2(a)-far2(b)).forEach((f,i) => pack.rank.set(f,i)); if (rng() < .12) pack.side *= -1; }
  flanks(on,dt); if (on.length < 2) { pack.next = on[0]; pack.gap = 0; return; } /* alone he comes when he likes, as ever */
  if (busy) { busy.went = clock; pack.next = null; pack.gap = breath(); return; } if (P.calm < .4) pack.gap = max(pack.gap,1.7); /* he has just been cut: time to get his feet under him */ pack.gap -= dt; if (pack.next && pack.next !== flank.f && !able(pack.next)) pack.next = null;
  if (!pack.next && pack.gap <= 0) { const cost = q => far2(q)*.6+4*max(0,1-(clock-(q.went ?? -99))/12), f = on.filter(able).sort((a,b) => cost(a)-cost(b))[0]; /* near, but above all not the same one again */ if (f) { pack.next = f; pack.rank.delete(f); f.think = .50+rng()*.35; f.guard = 0; f.lax = 2; cry('kiai',f,.55); } }
  for (const f of on) if (f !== pack.next) f.think = max(f.think,.4); else if (f.think < .12 && far2(f) > 4.3) f.think = .12; /* he has to get there first */
  if ((pack.feint -= dt) <= 0) { pack.feint = 1.8+rng()*2.2; const f = on.filter(q => q !== pack.next && able(q) && far2(q) < 5.6)[0]; if (f) { f.twitch = .30; f.guard = 0; const d = sub(P.p,f.p), l = flat(d) || 1; f.v = [d[0]/l*3.4,0,d[2]/l*3.4]; sound('step',1.8); if (rng() < .5) cry('grunt',f,.35); } }
}
/* How far off he stands: the one whose turn it is close, the next at a sword's length and a step, the rest behind them */
const ringOf = f => { const w = wardRing(f); if (w) return w; const own = f.kind === 'spear' ? 4.2 : 3.5+f.k%3*.28; if (GANG.filter(inIt).length < 2) return own; return f === pack.next ? own-.6 : own+.7+min(2,pack.rank.get(f) ?? 1)*1.05; };
/* Standing where he should, he does not stand still. From behind the hero's back he comes round to where he can be seen */
const prowl = (f, to) => { if (GANG.filter(inIt).length < 2 || f === pack.next) return [to,1.5]; const r = rounds(f); if (r) return r; const o = wrap(atan2(f.p[0]-P.p[0],f.p[2]-P.p[2])-cam.yaw); return abs(o) > (tall() ? .55 : .9) ? [o > 0 ? -1 : 1,2.7] : to ? [to,1.5] : [pack.side,sin(clock*.7+f.k*2.1) > -.1 ? .75 : 0]; };
/* A friend is dead. They give ground, and the last one left of many may run at you for it */
function mourn(f) {
  const by = GANG.filter(q => q !== f && inIt(q) && len(sub(q.p,P.p)) < 11).sort((a,b) => len(sub(a.p,f.p))-len(sub(b.p,f.p))); if (!by.length) return; pack.next = null; pack.gap = max(pack.gap,breath()+.5); by.forEach((q,i) => { if (['stalk','clash'].includes(q.st)) { q.st = 'stalk'; q.guard = 0; q.fear = max(q.fear,(i < 2 ? 1.0 : .5)+rng()*.4); } }); cry('dread',by[0],1,.35);
  if (by.length === 1 && mates(f).length > 2 && rng() < .6) { by[0].fear = 1.9; cry('roar',by[0],.8,1.7); }
}
/* ---------- Voices. Everyone has his own, higher or lower; two never shout over each other, except one who dies ---------- */
const throat = f => f === E ? .80 : (f.kind === 'brute' ? .80 : f.kind === 'duelist' ? .92 : f.kind === 'archer' ? 1.08 : 1)*(.90+(f.k*37%7)*.034);
function cry(k, f, v = 1, wait = 0) {
  const now = clock+wait; if (k !== 'die' && (now-pack.cried < .22 || now-(f.cried ?? -9) < .7)) return; if (k !== 'die') pack.cried = now; f.cried = now; const [x,z] = flatTo(f.p[0],f.p[2]); DEMO.cry?.(k,v*1.15/(1+len(sub(f.p,P.p))*.06),throat(f)*(epic > 0 || soon ? .84 : 1),x,z,wait);
}
