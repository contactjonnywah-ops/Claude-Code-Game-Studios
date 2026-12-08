/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- audio (synthesised) ----------
let AC = null, NB = null, master = null, voBus = null, mainOut = null, musicBus = null, voiceOut = null; const SFXB = {}, VOB = {}, MUSB = {};
// Music: one looping track at a time, crossfaded; ducked while paused or on the results card
const mus = { cur: null, src: null, g: null };
function setMusic(name, level) {
  if (!AC || !master) return;
  if (mus.cur !== name && MUSB[name]) {
    const t = AC.currentTime;
    if (mus.g) { const og = mus.g, os = mus.src; og.gain.setTargetAtTime(0, t, 0.4); setTimeout(() => { try { os.stop(); } catch (e) {} }, 2500); }
    const s = AC.createBufferSource(), g = AC.createGain(); s.buffer = MUSB[name]; s.loop = true; g.gain.value = 0; s.connect(g).connect(musicBus); s.start();
    mus.cur = name; mus.src = s; mus.g = g;
  }
  if (mus.g) mus.g.gain.setTargetAtTime(level * (CFG.musicVol ?? 0.45), AC.currentTime, 0.3);
}
function musicFor() { // which track fits the moment
  if (state === 'menu' || state === 'over' || bonus) return ['title', 1]; // the game-show theme plays over the bonus round
  const boss = enemies.some((e) => e.type === 'boss' && !e.dead);
  return [boss ? 'boss' : 'combat', state === 'pause' ? 0.35 : state === 'tally' ? 0.6 : 1];
}
addEventListener('pointerdown', () => { initAudio(); }, { once: true }); // browsers only allow audio after a gesture: the first click on the title starts its theme
function play(k, g = 1, loop = false) { // play a decoded sample with slight pitch variation; false when not loaded so callers fall back to synth
  const b = SFXB[k]; if (!AC || !b) return false; const s = AC.createBufferSource(), a = AC.createGain();
  s.buffer = b; s.loop = loop; s.playbackRate.value = 0.94 + Math.random() * 0.12; a.gain.value = g; s.connect(a).connect(master); s.start(); return s;
}
let sawSrc = null, sawStop = 0;
let crowdSrc = null, crowdGain = null, crowdLvl = 0;
function crowdHype(k) { crowdLvl = Math.min(1, crowdLvl + k); }
function updateCrowd(dt) { // the studio audience never goes quiet during a show; kills and prizes make it roar
  if (!AC || !SFXB.crowd) return; const C = CFG.crowd, live = state === 'play' || state === 'tally';
  if (!crowdSrc) { crowdSrc = AC.createBufferSource(); crowdSrc.buffer = SFXB.crowd; crowdSrc.loop = true; crowdGain = AC.createGain(); crowdGain.gain.value = 0; crowdSrc.connect(crowdGain).connect(master); crowdSrc.start(); }
  crowdLvl = Math.max(0, crowdLvl - C.decay * dt); const target = live ? C.base + (C.max - C.base) * crowdLvl : 0;
  crowdGain.gain.setTargetAtTime(target, AC.currentTime, 0.25); crowdSrc.playbackRate.value = 1 + crowdLvl * 0.08; }
function initAudio() {
  if (AC) return AC.resume();
  AC = new (window.AudioContext || window.webkitAudioContext)(); mainOut = AC.createGain(); mainOut.connect(AC.destination); master = AC.createGain(); master.connect(mainOut); musicBus = AC.createGain(); musicBus.connect(mainOut); voiceOut = AC.createGain(); voiceOut.connect(mainOut); setVolumes();
  for (const [k, uri] of Object.entries(window.AI_SFX || {})) { // AI sound effects (assets/sfx.js) decoded once; synth stays as fallback
    const b = atob(uri.split(',')[1]), u = new Uint8Array(b.length); for (let i = 0; i < b.length; i++) u[i] = b.charCodeAt(i);
    AC.decodeAudioData(u.buffer).then((buf) => { SFXB[k] = buf; }, () => {});
  }
  for (const [k, uri] of Object.entries(window.AI_MUSIC || {})) { // AI music (assets/music.js): title, combat, boss
    const b = atob(uri.split(',')[1]), u = new Uint8Array(b.length); for (let i = 0; i < b.length; i++) u[i] = b.charCodeAt(i);
    AC.decodeAudioData(u.buffer).then((buf) => { MUSB[k] = buf; mus.cur = null; }, () => {});
  }
  for (const [k, uri] of Object.entries(window.AI_VO || {})) { // AI announcer lines (assets/vo.js)
    const b = atob(uri.split(',')[1]), u = new Uint8Array(b.length); for (let i = 0; i < b.length; i++) u[i] = b.charCodeAt(i);
    AC.decodeAudioData(u.buffer).then((buf) => { VOB[k] = buf; }, () => {});
  }
  { const hp = AC.createBiquadFilter(), lp = AC.createBiquadFilter(), pk = AC.createBiquadFilter(), sh = AC.createWaveShaper(), g = AC.createGain(), T2 = CFG.tvVoice;
    hp.type = 'highpass'; hp.frequency.value = T2.low; lp.type = 'lowpass'; lp.frequency.value = T2.high; pk.type = 'peaking'; pk.frequency.value = T2.honk; pk.gain.value = 7; pk.Q.value = 1.2;
    const c = new Float32Array(1024); for (let i = 0; i < 1024; i++) { const x = i / 511.5 - 1; c[i] = Math.tanh(x * T2.drive) / Math.tanh(T2.drive); } sh.curve = c; g.gain.value = 0.9;
    hp.connect(lp).connect(pk).connect(sh).connect(g).connect(voiceOut); voBus = hp;
    const cv = AC.createConvolver(), wet = AC.createGain(), n = AC.sampleRate * 2.2, ir = AC.createBuffer(2, n, AC.sampleRate); // arena reverb tail
    for (let ch = 0; ch < 2; ch++) { const d = ir.getChannelData(ch); for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / n, 2.6); }
    cv.buffer = ir; wet.gain.value = CFG.vo.reverb; g.connect(cv).connect(wet).connect(voiceOut); } // announcer chain: old TV speaker, then the arena's reverb // announcer chain: sounds like an old TV speaker
  NB = AC.createBuffer(1, AC.sampleRate, AC.sampleRate); const d = NB.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
}
function noise(dur, type, f0, f1, g) {
  if (!AC) return; const t = AC.currentTime, s = AC.createBufferSource(), f = AC.createBiquadFilter(), a = AC.createGain();
  s.buffer = NB; s.loop = true; f.type = type; f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(f1, t + dur);
  a.gain.setValueAtTime(g, t); a.gain.exponentialRampToValueAtTime(0.001, t + dur); s.connect(f).connect(a).connect(master); s.start(t, Math.random() * 0.5); s.stop(t + dur);
}
// master is the sound-effects bus; music and the announcer have their own; all three feed mainOut (the master volume)
function setVolumes() { if (!AC) return; mainOut.gain.value = OPT.volume / 100 * 0.7; master.gain.value = OPT.sfxVol / 100; musicBus.gain.value = OPT.musicVol / 100; voiceOut.gain.value = OPT.voiceVol / 100; }
function tone(type, f0, f1, dur, g) {
  if (!AC) return; const t = AC.currentTime, o = AC.createOscillator(), a = AC.createGain();
  o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(f1, t + dur);
  a.gain.setValueAtTime(g, t); a.gain.exponentialRampToValueAtTime(0.001, t + dur); o.connect(a).connect(master); o.start(t); o.stop(t + dur);
}
let splatCd = 0;
const SYN = {
  hitmark() { tone('triangle', 2400, 1500, 0.035, 0.12); }, // hit confirm tick
  killmark() { tone('square', 700, 260, 0.09, 0.16); noise(0.06, 'highpass', 3000, 1500, 0.2); }, // kill confirm thunk
  pistol() { noise(0.1, 'bandpass', 2200, 500, 0.6); tone('square', 140, 45, 0.08, 0.25); },
  gunpick() { tone('square', 220, 110, 0.05, 0.2); setTimeout(() => tone('square', 330, 160, 0.06, 0.2), 90); },
  smg() { noise(0.08, 'bandpass', 3000, 700, 0.5); tone('square', 160, 50, 0.06, 0.2); },
  shotgun() { noise(0.35, 'lowpass', 2500, 200, 0.9); tone('sawtooth', 90, 30, 0.25, 0.4); },
  rocket() { noise(0.5, 'bandpass', 600, 2500, 0.5); },
  boom() { noise(1.1, 'lowpass', 1200, 60, 1.2); tone('sine', 70, 25, 0.8, 0.8); },
  splat() { noise(0.18, 'bandpass', 500 + Math.random() * 300, 120, 0.7); tone('sawtooth', 180, 50, 0.12, 0.15); },
  hurt() { tone('square', 240, 90, 0.22, 0.3); },
  punch() { noise(0.1, 'lowpass', 800, 100, 0.6); },
  zap() { tone('sine', 900, 200, 0.25, 0.15); },
  pick() { // short low "d-doop": a quick low tick, then a slightly higher, longer note
    if (!AC) return; const t = AC.currentTime, P = CFG.pickTone;
    for (const [f, at, dur] of [[P.f1, 0, P.d1], [P.f2, P.gap, P.d2]]) for (const [type, g] of [['square', 0.09], ['triangle', 0.22]]) {
      const o = AC.createOscillator(), a = AC.createGain(), lp = AC.createBiquadFilter(); o.type = type; o.frequency.setValueAtTime(f, t + at); lp.type = 'lowpass'; lp.frequency.value = 1400;
      a.gain.setValueAtTime(0, t + at); a.gain.linearRampToValueAtTime(g, t + at + 0.006); a.gain.setValueAtTime(g, t + at + dur * 0.6); a.gain.exponentialRampToValueAtTime(0.001, t + at + dur);
      o.connect(lp).connect(a).connect(master); o.start(t + at); o.stop(t + at + dur + 0.02);
    }
  },
  hatch() { tone('square', 220, 110, 0.12, 0.12); noise(0.35, 'bandpass', 900, 300, 0.3); },
  clang() { tone('square', 1400 + Math.random() * 300, 700, 0.08, 0.1); noise(0.06, 'highpass', 4000, 2000, 0.25); },
  door() { tone('sawtooth', 55, 40, 0.7, 0.25); noise(0.7, 'lowpass', 400, 80, 0.3); },
  saw() { tone('sawtooth', 70 + Math.random() * 30, 55, 0.08, 0.14); noise(0.07, 'bandpass', 1100, 700, 0.18); },
  whoosh() { noise(0.3, 'bandpass', 400, 1600, 0.3); },
  glass() { noise(0.25, 'highpass', 5000, 3000, 0.5); noise(0.9, 'lowpass', 900, 150, 0.6); },
  cheer() { noise(1.6, 'bandpass', 1800, 900, 0.35); },
  rifle() { for (let k = 0; k < 3; k++) setTimeout(() => noise(0.05, 'bandpass', 2200, 700, 0.3), k * 100); },
  mhum() { tone('sawtooth', 120, 120, 0.06, 0.14); tone('square', 60, 60, 0.06, 0.06); },
  beep() { tone('square', 1700, 1700, 0.09, 0.22); },
  ding() { tone('sine', 2600, 2580, 0.6, 0.3); },
  siren() { for (let k = 0; k < 2; k++) { setTimeout(() => tone('sawtooth', 380, 760, 0.4, 0.12), k * 520); setTimeout(() => tone('sawtooth', 760, 380, 0.12, 0.1), k * 520 + 400); } },
  kaching() { tone('square', 1320, 1760, 0.12, 0.12); },
  mini() { noise(0.04, 'bandpass', 2500, 900, 0.35); }, tesla() { tone('sawtooth', 300 + Math.random() * 400, 120, 0.06, 0.08); }, flamer() { noise(0.08, 'lowpass', 900, 300, 0.25); }, micro() { tone('sine', 120, 118, 0.08, 0.1); },
  nail() { noise(0.05, 'highpass', 3000, 1500, 0.4); tone('square', 420, 200, 0.04, 0.12); },
  nailhit() { tone('square', 900, 500, 0.03, 0.08); },
};
const SFX_GAIN = { smg: 0.55, shotgun: 0.9, rocket: 0.8, boom: 1, splat: 0.7, hurt: 0.8, punch: 0.8, zap: 0.5, pick: 0.6, hatch: 0.5, clang: 0.4, door: 0.7, saw: 0.6, whoosh: 0.7, glass: 0.8, cheer: 1 };
const LOOPED = new Set(['saw', 'mini', 'tesla', 'flamer', 'micro', 'mhum']), loops = {};
Object.assign(SFX_GAIN, { cluck: 1, fuse: 0.8, flap: 0.7, mhum: 2.2, ding: 0.8, crowd: 1, pistol: 0.8, gunpick: 0.8, rifle: 0.5, kaching: 0.55, mini: 0.55, tesla: 0.5, flamer: 0.55, micro: 0.3, nail: 0.5, nailhit: 0.35, applause: 1, ooh: 0.9, boo: 0.9, roar2: 1, epain: 0.6, edeath: 0.7, screech: 0.6, burst: 0.9, roar: 1, growl: 0.5, sgreload: 0.6, rlreload: 0.6, swap: 0.5, empty: 0.6, eshot: 0.45, hzsaw: 0.6, hzflame: 0.7, hzcrush: 1, hzsweep: 0.8, hzshock: 0.5, step: 0.35 });
const SFX_CD = { hitmark: 45, killmark: 40, rifle: 80, nailhit: 40, ooh: 2500, boo: 3000, roar2: 1500, epain: 120, edeath: 80, screech: 100, growl: 400, eshot: 60, hzsaw: 300, hzflame: 400, hzshock: 500, step: 120 }, sfxNext = {}; // ms between plays, so swarms do not stack
const near = (x, z) => Math.max(0.15, 1 - Math.hypot(player.pos.x - x, player.pos.z - z) / 30); // distance falloff for positional sounds
let stepN = 0;
const sfx = {};
for (const k of new Set([...Object.keys(SYN), ...Object.keys(SFX_GAIN)])) sfx[k] = (g = 1) => {
  if (SFX_CD[k]) { const t = performance.now(); if (t < (sfxNext[k] || 0)) return; sfxNext[k] = t + SFX_CD[k]; }
  if (k === 'splat') { if (splatCd > performance.now()) return; splatCd = performance.now() + 60; }
  if (LOOPED.has(k) && SFXB[k]) { // one looping sound while the trigger is held (chainsaw, minigun, tesla, torch, microwave)
    const L = loops[k] || (loops[k] = {}); if (!L.src) L.src = play(k, SFX_GAIN[k], true);
    clearTimeout(L.stop); L.stop = setTimeout(() => { if (L.src) { L.src.stop(); L.src = null; } }, 150); return;
  }
  if (!play(k, SFX_GAIN[k] * (typeof g === 'number' ? g : 1)) && SYN[k]) SYN[k]();
};
