// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: the fight keeps time =================
   now counts beats. While the fight music plays it follows what is heard, otherwise it goes on by itself, so the rhythm is there without sound too.
   Every blow at the hero lands on a beat, and on the beats before it an instrument says which kind it is: a string for one he can turn aside, a deep drum for one he cannot.
   heat, 0 to 1, is how well he fights. It is only ever heard: score.js adds more of the band the higher it gets. */
const beat = { now:0, per:.6, heat:0, deed:-9, song:'', lag:0, off:0, peak:-9 }, SLOWEST = .15; /* a man may swing this much sooner than he would by himself */
const keepTime = () => { const q = DEMO.tempo?.(); beat.lag = q?.lag || 0; beat.song = q?.per ? q.song : ''; beat.per = q?.per || (E.hp > 0 && !['wait','home','gone'].includes(E.st) ? 60/TUNES.raizo.bpm : 60/TUNES.fight.bpm); if (!beat.song) return void (beat.off = 0); const e = ((q.at-beat.now)%4+6)%4-2; beat.now += abs(e) > .2 ? e : e*.15; beat.off = Math.round((q.at-beat.now)/4)*4; /* which bar of the tune this is */ };
function pulse(dt) { beat.now += dt/beat.per; const on = [E,...GANG].some(f => f.hp > 0 && !['wait','home','gone','dead'].includes(f.st) && len(sub(f.p,P.p)) < 14); if (dueNote) { const [k,v] = dueNote; dueNote = null; if (on || k === 'kill') note(k,v); } if (!on) beat.heat = max(0,beat.heat-dt*.10); else if (clock-beat.deed > 3.5) beat.heat = max(0,beat.heat-dt*.05); }
const warm = v => { beat.heat = clamp(beat.heat+v,0,1); if (v > 0) beat.deed = clock; };
/* When does his blow land? left: seconds until it would by itself. Gives back how much longer he holds it. Time runs slower now and then while the music does not, so he aims anew until it is nearly there; then the ring is closing and nothing moves any more */
function aim(f, swing, left, held, lead, half) {
  const G = half ? .5 : 1; if (f.land !== null && left+held < .28) return held; const soonest = left-swing*SLOWEST, least = max(soonest,f.land === null ? lead : 0);
  if (f.land === null) { f.land = Math.ceil((beat.now+least/beat.per)/G-.02)*G+(unsung && f === E ? .2+rng()*.6 : 0); f.rung = -1e9; } while ((f.land-beat.now)*beat.per < soonest-.01) f.land += G; while ((f.land-beat.now)*beat.per > max(soonest,lead)+beat.per*1.4) f.land -= 1;
  return (f.land-beat.now)*beat.per-left;
}
/* ---------- The hero plays along. tunes.json holds the chords and the lead of both fights, music.py plays them, and every note here is looked up in them, so none can be wrong ---------- */
const TUNES = Score.TUNES, CDE = { C:0, Db:1, D:2, Eb:3, E:4, F:5, Gb:6, G:7, Ab:8, A:9, Bb:10, B:11 }, midi = n => CDE[n.slice(0,-1)]+12*(+n.slice(-1)+1), SCALE = [0,2,3,5,7,8,10];
/* Whose sound a weapon has depends on the song as well. [instrument, half tones up or down]; for the hammer's great drum: the lowest it goes, for a drum an octave higher is a toy */
const VOICES = { fight:{ sword:['shami',0], spear:['flute',0], club:['kaya',-12], hammer:['odaiko',-4] }, raizo:{ sword:['biwa',-12], spear:['flute',12], club:['tom',-5], hammer:['odaiko',-9] } };
const songNow = () => beat.song || (E.hp > 0 && !['wait','home','gone'].includes(E.st) ? 'raizo' : 'fight'), LINES = Object.fromEntries(['fight','raizo'].map(k => [k,{ bars:TUNES[k].bars.split(' '), tune:TUNES[k].tune.join(' ').split(' ') }]));
/* what the song has at this beat: the root and the other note of its chord, and the note of the lead that sounds */
function chordAt(b) { const L = LINES[songNow()], q = ((b+beat.off)%32+32)%32, [root,other] = TUNES.chords[L.bars[q>>2]].split(' ').map(n => 60+CDE[n]); let i = Math.floor(q*2+.02); while (L.tune[i%64] === '.') i--; return { root, other, lead:midi(L.tune[i%64]) }; }
const upBy = (m,k) => { while (k) { m += k > 0 ? 1 : -1; if (SCALE.includes(m%12)) k -= k > 0 ? 1 : -1; } return m; };
const fold = (d, low) => ((d-low)%12+12)%12+low;
const play1 = (m, wait, v, turns = []) => { const [n,up] = VOICES[songNow()][arm], h = midi(TUNES.home[n]); if (n === 'odaiko') return void DEMO.cue?.(n,wait,fold(m-h,up),min(1,v),0); DEMO.cue?.(n,wait,m+up-h,min(1,v),0,turns.map(([t,q]) => [t,q+up-h])); };
/* how a kill ends: the hammer blows the horagai over its last stroke */
const last1 = (m, wait, v) => { play1(m,wait,v); if (arm === 'hammer') DEMO.cue?.('horagai',wait,fold(m-midi(TUNES.home.horagai),VOICES[songNow()].hammer[1]),min(1,v),0); };
/* The next sixteenth, if it is near enough not to be felt as late; else now. Gives back [the beat, seconds until then] */
const onGrid = () => { const p = beat.now+beat.lag/beat.per, g = Math.ceil(p*4-.05)/4, w = (g-p)*beat.per; return w < .075 ? [g,max(0,w)] : [p,0]; };
let dueNote = null, noteAt = -9; const owe = (k,v = 1) => { if (dueNote?.[0] !== 'kill') dueNote = [k,v]; };
/* one note each: a cut in time is the lead itself, any other cut its chord; a block the root, a dodge the note above it. A kill trills */
function note(k, v) {
  const [b,w] = onGrid(), q = chordAt(b); if (beat.peak > b+.1 || clock-noteAt < .05 && k !== 'kill') return; noteAt = clock;
  if (k === 'cut') return play1(v > 1 ? q.lead : v < 1 ? q.other : q.root,w,v > 1 ? .85 : v < 1 ? .3 : .55); if (k === 'block') return play1(q.root,w,.8); if (k === 'dodge') return play1(q.other+(q.other < q.root ? 12 : 0),w,.6);
  const end = Math.ceil((b+.75)*2)/2, n = Math.round((end-b)*8), a = q.lead, up = upBy(a,1), s = beat.per/8, last = chordAt(end).root+(chordAt(end).root < 67 ? 12 : 0);
  if (VOICES[songNow()][arm][0] === 'flute') play1(a,w,.7,[...Array(n-1).keys()].map(i => [(i+1)*s,i%2 ? a : up])); else for (let i = 0; i < n; i++) play1(i%2 ? up : a,w+i*s,.34+.36*i/n); last1(last,w+n*s,.9);
}
/* A great kill: everything drops away and climbs, weapon, drums and band, to the beat on which the picture is the player's again. T: about how long. Gives back how long it really is */
function crescendo(T) {
  const p = beat.now+beat.lag/beat.per; if (beat.peak > p+.3) { owe('kill'); return (Math.ceil(beat.now+max(T,(beat.peak-beat.now)*beat.per)/beat.per-.1)-beat.now)*beat.per; } const end = Math.round(beat.now+T/beat.per), left = (end-p)*beat.per, top = chordAt(end), high = top.root+(top.root < 65 ? 24 : 12); beat.peak = end; dueNote = null; DEMO.swell?.(left);
  const steps = []; for (let g = Math.ceil((p+.1)*4)/4; g < end-.01; g += end-g > 1.01 ? .25 : .125) steps.push(g); steps.forEach((g,i) => { const u = (i+1)/steps.length, k = steps.length-i, w = (g-p)*beat.per; play1(upBy(high,-Math.ceil(k*.62)-(i%2)),w,.12+.68*u*u); DEMO.cue?.('tom',w,-3+3*u,.08+.62*u*u); });
  last1(high,left,1); if (arm !== 'hammer') play1(high-12,left,.8); DEMO.cue?.('taiko',left,-4,1); if (arm === 'hammer') DEMO.cue?.('conch',max(0,left-3.1),0,.8); else DEMO.cue?.('bell',left,(top.root%12+60)-midi(TUNES.home.bell),.55); return (end-beat.now)*beat.per;
}
/* [beats before the blow, half tones]. For the koto they are counted from the chord, so the warning belongs to the tune; the third string sounds as the blades meet */
const KOTO = [[-1,0],[-.5,7],[0,12]], TAIKO = [[-1,0],[-.5,-2],[-.25,-2],[0,-5]];
const stringOf = (b,step) => { const { root, other } = chordAt(b); return (step === 7 ? (other-root+12)%12 : step)+root%12-2; };
function ring(f, ok) { for (const [b,step] of ok ? KOTO : TAIKO) { const at = f.land+b, wait = (at-beat.now)*beat.per; if (at <= f.rung || wait > beat.lag+.07) continue; f.rung = at; if (wait < -.06) continue; const d = wrap(atan2(f.p[0]-P.p[0],f.p[2]-P.p[2])-cam.yaw); DEMO.cue?.(ok ? 'koto' : 'taiko',wait-beat.lag,ok ? stringOf(f.land,step) : step,ok ? 1.1 : 1.3,-sin(d)*.6); } }
/* The moment for the next cut is on the beat or half way to the next one, never closer to the last cut than the weapon allows */
function meet() { if (P.hitAt === undefined) return hold().meet; if (P.metFor !== P.hitAt) { P.metFor = P.hitAt; const least = hold().meet-.07+(P.hitOn && P.hitOn !== D && P.hitOn.hp <= 0 ? .06 : 0)-(clock-P.hitAt); P.met = Math.ceil((beat.now+least/beat.per)*2)/2; } return clock-P.hitAt+(P.met-beat.now)*beat.per; }
