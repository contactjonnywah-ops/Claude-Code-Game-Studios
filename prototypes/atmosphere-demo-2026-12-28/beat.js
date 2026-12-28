// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: the fight keeps time =================
   now counts beats. While the fight music plays it follows what is heard, otherwise it goes on by itself, so the rhythm is there without sound too.
   Every blow at the hero lands on a beat, and on the beats before it an instrument says which kind it is: a string for one he can turn aside, a deep drum for one he cannot.
   heat, 0 to 1, is how well he fights. It is only ever heard: score.js adds more of the band the higher it gets. */
const beat = { now:0, per:.6, heat:0, deed:-9, note:0, song:false, lag:0 }, SLOWEST = .15; /* a man may swing this much sooner than he would by himself */
const keepTime = () => { const q = DEMO.tempo?.(); beat.lag = q?.lag || 0; beat.song = !!q?.per; beat.per = q?.per || (E.hp > 0 && !['wait','home','gone'].includes(E.st) ? 60/84 : .6); if (!beat.song) return; const e = ((q.at-beat.now)%4+6)%4-2; beat.now += abs(e) > .2 ? e : e*.15; };
function pulse(dt) { beat.now += dt/beat.per; const on = [E,...GANG].some(f => f.hp > 0 && !['wait','home','gone','dead'].includes(f.st) && len(sub(f.p,P.p)) < 14); if (!on) beat.heat = max(0,beat.heat-dt*.10); else if (clock-beat.deed > 3.5) beat.heat = max(0,beat.heat-dt*.05); }
const warm = v => { beat.heat = clamp(beat.heat+v,0,1); if (v > 0) beat.deed = clock; };
/* When does his blow land? left: seconds until it would by itself. Gives back how much longer he holds it. Time runs slower now and then while the music does not, so he aims anew until it is nearly there; then the ring is closing and nothing moves any more */
function aim(f, swing, left, held, lead, half) {
  const G = half ? .5 : 1; if (f.land !== null && left+held < .28) return held; const soonest = left-swing*SLOWEST, least = max(soonest,f.land === null ? lead : 0);
  if (f.land === null) { f.land = Math.ceil((beat.now+least/beat.per)/G-.02)*G; f.rung = -1e9; } while ((f.land-beat.now)*beat.per < soonest-.01) f.land += G; while ((f.land-beat.now)*beat.per > max(soonest,lead)+beat.per*1.4) f.land -= 1;
  return (f.land-beat.now)*beat.per-left;
}
/* [beats before the blow, half tones above D]. The third string sounds as the blades meet */
const KOTO = [[-1,0],[-.5,5],[0,12]], TAIKO = [[-1,0],[-.5,-2],[-.25,-2],[0,-5]];
function ring(f, ok) { for (const [b,step] of ok ? KOTO : TAIKO) { const at = f.land+b, wait = (at-beat.now)*beat.per; if (at <= f.rung || wait > beat.lag+.07) continue; f.rung = at; if (wait < -.06) continue; const d = wrap(atan2(f.p[0]-P.p[0],f.p[2]-P.p[2])-cam.yaw); DEMO.cue?.(ok ? 'koto' : 'taiko',wait-beat.lag,step,ok ? 1.1 : 1.3,-sin(d)*.6); } }
/* The moment for the next cut is on the beat or half way to the next one, never closer to the last cut than the weapon allows */
function meet() { if (P.hitAt === undefined) return hold().meet; if (P.metFor !== P.hitAt) { P.metFor = P.hitAt; const least = hold().meet-.07+(P.hitOn && P.hitOn !== D && P.hitOn.hp <= 0 ? .06 : 0)-(clock-P.hitAt); P.met = Math.ceil((beat.now+least/beat.per)*2)/2; } return clock-P.hitAt+(P.met-beat.now)*beat.per; }
/* A cut in time plays the next note of the tune, high and soft, so that a good string of them is a melody */
const TUNE2 = [17,18,22,24,25,24,22,18,17,15,14,17], sing = () => DEMO.cue?.('koto',0,TUNE2[beat.note++%TUNE2.length],.30+.18*beat.heat);
