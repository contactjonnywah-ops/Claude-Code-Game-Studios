// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Sword film sounds: real recordings =================
   Cut and layered by sounds.py, listed with their sources in SOUNDS.md. All clips sit in one file, found by their start and length. */
const { min, max, exp, abs } = Math, KIT = JSON.parse(document.getElementById('sound-list').textContent || '{}');
const SAME = { gong:'don', win:'don', full:'click' }; // moments that borrow another recording
const VOICES = ['grunt','kiai','hurt','die','dread','roar']; const loud = { fx:1, voice:1 }; let ac = null, out = null, tape = null, base = 0, mute = true; const last = {}, now = [], MOST = 14; /* more at once is not heard, but a phone falls behind and drops out */
const decode = async context => { const s = atob(document.getElementById('sound-tape').textContent.trim()), b = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i); const t = await context.decodeAudioData(b.buffer), d = t.getChannelData(0); /* browsers put a different pause in front of an mp3, so the click at .05 s is looked for */ let k = 0; while (k < d.length && abs(d[k]) < .3) k++; return { tape:t, base:k/t.sampleRate-.05 }; };
/* The valley answers a little, and a limiter keeps many blows at once from cracking */
async function start(context) {
  mute = false; if (ac) return; ac = context; out = ac.createGain(); const low = ac.createBiquadFilter(), c = ac.createDynamicsCompressor(), room = ac.createConvolver(), far = ac.createGain(), ir = ac.createBuffer(2,ac.sampleRate*1.3|0,ac.sampleRate);
  for (const ch of [0,1]) { const d = ir.getChannelData(ch); let l = 0; for (let i = 0; i < d.length; i++) { const t = i/ac.sampleRate; l += (Math.random()*2-1-l)*(.45-.3*min(1,t)); d[i] = l*exp(-t/.24)*min(1,t/.03); } }
  room.buffer = ir; far.gain.value = .16; low.type = 'highpass'; low.frequency.value = 40; c.threshold.value = -10; c.ratio.value = 4; c.attack.value = .003; c.release.value = .12; out.gain.value = 1.15; out.connect(low).connect(c).connect(ac.destination); low.connect(room).connect(far).connect(c);
  try { ({ tape, base } = await decode(ac)); } catch (e) { console.warn('The sword sounds could not be read',e); }
}
/* pan: -1 left to 1 right. Each play is a little higher or lower, and never the same take twice */
function play(name, v = 1, pan = 0, pitch = 1, wait = 0) { const n = SAME[name] || name, set = KIT[n]; if (mute || !set || !tape || ac.state !== 'running') return; let k = Math.random()*set.length|0; if (k === last[n] && set.length > 1) k = (k+1)%set.length; last[n] = k; const s = ac.createBufferSource(), g = ac.createGain(), p = ac.createStereoPanner(); s.buffer = tape; s.playbackRate.value = pitch*(.94+Math.random()*.12); g.gain.value = min(1.6,v)*(VOICES.includes(name) ? loud.voice : loud.fx); p.pan.value = max(-1,min(1,pan)); s.connect(g).connect(p).connect(out); if (now.length >= MOST) { const q = now.shift(), t = ac.currentTime; q.g.gain.setTargetAtTime(0,t,.015); q.s.stop(t+.08); } const me = { s, g }; now.push(me); s.onended = () => { const i = now.indexOf(me); if (i >= 0) now.splice(i,1); p.disconnect(); }; s.start(ac.currentTime+wait,max(0,base+set[k][0]),set[k][1]); }
return { loud, get voices() { return now.length; }, start, play, decode, KIT, SAME, get mute() { return mute; }, set mute(v) { mute = v; } };
