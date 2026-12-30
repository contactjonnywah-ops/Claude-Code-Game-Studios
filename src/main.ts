// The Impact Lab page: the bench, its controls, the readout and the live editor. The tool itself
// is src/impact/ and needs none of this.

import * as THREE from 'three';
import config from '../data/config.json';
import data from '../data/impact_materials.json';
import { Editor, fill } from './bench/editor';
import { Stage, type Outcome } from './bench/stage';
import { audioContext, clock, install, manual, seedFrom } from './hook';
import { parseLibrary } from './impact';

const STEP = 1 / 60, DRAG_PIXELS = 6;
const el = <T extends HTMLElement>(id: string): T => document.getElementById(id) as T;
const canvas = el<HTMLCanvasElement>('game'), striker = el<HTMLSelectElement>('striker'), target = el<HTMLSelectElement>('target'), speed = el<HTMLInputElement>('speed');

const editor = new Editor(parseLibrary(data), () => stage.impacts.setLibrary(editor.library), () => { stage.impacts.setLibrary(editor.library); listObjects(); showPair(); });
const stage = new Stage(canvas, editor.library, seedFrom(config.seed));

// ---- Sound: started by the first gesture, as browsers require -----------------------------
let context: AudioContext | null = null, output: GainNode | null = null, muted = false;
const level = (): number => (muted ? 0 : config.volume.value);
/**
 * A way to the speakers that rounds off what would clip when many impacts add up, and leaves the rest alone. Not a compressor
 * node: in Chrome that starts part closed and swallows the first hit.
 */
function softLimit(ac: AudioContext): AudioNode {
  const KNEE = 0.6, RANGE = 4; // levels up to KNEE pass unchanged; sums up to RANGE are rounded off
  const curve = Float32Array.from({ length: 8193 }, (_, i) => {
    const v = (i / 4096 - 1) * RANGE, over = Math.max(0, Math.abs(v) - KNEE);
    return Math.sign(v) * (Math.min(Math.abs(v), KNEE) + (1 - KNEE) * Math.tanh(over / (1 - KNEE)));
  });
  const shaper = new WaveShaperNode(ac, { curve }), into = new GainNode(ac, { gain: 1 / RANGE });
  into.connect(shaper).connect(ac.destination);
  return into;
}
function startAudio(): void {
  if (!context) {
    context = audioContext();
    output = context.createGain();
    output.gain.value = level();
    output.connect(softLimit(context));
    stage.impacts.attachAudio(context, output);
  }
  if (context.state === 'suspended') void context.resume();
}
function toggleMute(): void {
  muted = !muted;
  if (output) output.gain.value = level();
  el('mute').setAttribute('aria-pressed', `${muted}`);
}

// ---- The pair and the controls ------------------------------------------------------------
function listObjects(): void {
  const objects = Object.entries(editor.library.objects);
  // A thing with a small face can be swung; a slab can only be struck.
  const held = objects.filter(([, o]) => o.face < 0.5).map(([id, o]): [string, string] => [id, o.label]);
  const struck = objects.filter(([id, o]) => o.face >= 0.5 || id === 'sword').map(([id, o]): [string, string] => [id, o.label]);
  const all = objects.map(([id, o]): [string, string] => [id, o.label]);
  fill(striker, held.length ? held : all);
  fill(target, struck.length ? struck : all);
}
function showPair(): void {
  stage.setPair(editor.library, striker.value, target.value);
  editor.show(striker.value, target.value);
}
const strike = (at?: THREE.Vector3): void => { startAudio(); stage.strike(speed.valueAsNumber, at); };
const scrape = (): void => { startAudio(); stage.scrape(speed.valueAsNumber); };
const showSpeed = (): void => { el('speed-out').textContent = `${speed.valueAsNumber.toFixed(1)} m/s`; };

const KEYS: Record<string, () => void> = { Space: () => strike(), KeyS: scrape, KeyC: () => stage.impacts.clear(), KeyM: toggleMute };
addEventListener('keydown', e => {
  // Leave the keys to a control that uses them, and to browser shortcuts.
  if (e.repeat || e.ctrlKey || e.metaKey || e.altKey || !KEYS[e.code]) return;
  const at = e.target as HTMLElement;
  if (at.closest('select, input:not([type="range"])') || (at.closest('button') && e.code === 'Space')) return;
  e.preventDefault();
  KEYS[e.code]();
});
el('strike').addEventListener('click', () => strike());
el('scrape').addEventListener('click', scrape);
el('clear').addEventListener('click', () => stage.impacts.clear());
el('mute').addEventListener('click', toggleMute);
speed.addEventListener('input', showSpeed);
striker.addEventListener('change', showPair);
target.addEventListener('change', showPair);

// ---- Click to strike, drag to scrape ------------------------------------------------------
let press: { id: number; x: number; y: number; dragging: boolean } | null = null;
const under = (e: PointerEvent): THREE.Vector3 | null => {
  const r = canvas.getBoundingClientRect();
  return stage.pick((e.clientX - r.left) / r.width * 2 - 1, 1 - (e.clientY - r.top) / r.height * 2);
};
canvas.addEventListener('pointerdown', e => {
  if (press || e.button !== 0) return;
  if (e.pointerType === 'mouse') startAudio(); // a touch only counts as a gesture when it lifts
  press = { id: e.pointerId, x: e.clientX, y: e.clientY, dragging: false };
  canvas.setPointerCapture(e.pointerId);
});
canvas.addEventListener('pointermove', e => {
  if (!press || e.pointerId !== press.id) return;
  press.dragging ||= Math.hypot(e.clientX - press.x, e.clientY - press.y) > DRAG_PIXELS;
  if (!press.dragging) return;
  const at = under(e);
  if (at) stage.dragTo(at); else stage.endDrag();
});
const letGo = (e: PointerEvent): void => {
  if (!press || e.pointerId !== press.id) return;
  startAudio();
  const at = press.dragging || e.type === 'pointercancel' ? null : under(e);
  press = null;
  stage.endDrag();
  if (at) strike(at);
};
canvas.addEventListener('pointerup', letGo);
canvas.addEventListener('pointercancel', letGo);

// ---- Readout ------------------------------------------------------------------------------
let last: Outcome | null = null;
function report(outcome: Outcome): void {
  last = outcome;
  const name = (id: string): string => editor.library.objects[id].label;
  el('verdict').textContent = `${name(striker.value)} ${outcome.kind === 'hit' ? 'on' : 'across'} ${name(target.value).toLowerCase()}, ${outcome.speed.toFixed(1)} m/s`;
  const facts: [string, string][] = [];
  const { plan } = outcome;
  if (!plan) facts.push(['Result', 'Too light to notice']);
  else {
    const per = outcome.kind === 'scrape' ? ' a second' : '';
    facts.push(['Strength', `${Math.round(('strength' in plan ? plan.strength : plan.intensity) * 100)}%`]);
    if ('strength' in plan) {
      const rings = plan.sound.voices.filter(v => v.gain > 0.02), longest = Math.max(0, ...rings.map(v => v.ringSeconds));
      const ring = rings.reduce((sum, v) => sum + v.gain, 0), thud = plan.sound.thump.gain;
      facts.push(['Sound', `${ring > thud ? 'Mostly ring' : 'Mostly thud'}, rings for ${longest.toFixed(2)} s`]);
    } else facts.push(['Sound', `Grind around ${Math.round(plan.sound.frequency)} Hz`]);
    facts.push(['Particles', plan.debris.filter(d => d.count >= 0.5).map(d => `${Math.round(d.count)} ${d.kind}${d.kind === 'dust' || Math.round(d.count) === 1 ? '' : 's'}`).join(', ') + (plan.debris.length ? per : '') || 'None']);
    facts.push(['Mark', plan.mark?.kind ?? 'None']);
  }
  el('facts').replaceChildren(...facts.flatMap(([k, v]) => [Object.assign(document.createElement('dt'), { textContent: k }), Object.assign(document.createElement('dd'), { textContent: v })]));
  el('wave').hidden = outcome.kind === 'scrape'; // it shows single hits only
  if (outcome.kind === 'hit') drawWave(plan ? stage.impacts.audio?.lastSamples ?? null : null);
}
/** The hit's waveform, always over the same length of time, so a ring looks longer than a thud. */
function drawWave(samples: Float32Array | null): void {
  const wave = el<HTMLCanvasElement>('wave'), ratio = devicePixelRatio || 1;
  const w = wave.width = Math.round(wave.clientWidth * ratio), h = wave.height = Math.round(wave.clientHeight * ratio);
  if (!samples || !context) return;
  const g = wave.getContext('2d')!, per = context.sampleRate * 1.5 / w;
  g.fillStyle = '#f2c230';
  for (let x = 0; x < w; x++) {
    let top = 0;
    for (let n = Math.floor(x * per); n < Math.min(samples.length, (x + 1) * per); n++) top = Math.max(top, Math.abs(samples[n]));
    const tall = Math.max(ratio, top * h);
    g.fillRect(x, (h - tall) / 2, 1, tall);
  }
}
stage.onContact = report;

// ---- Start, loop and the hook the checks drive ----------------------------------------------
const { value, min, max, step: notch } = config.strike_speed;
Object.assign(speed, { min, max, step: notch, value });
showSpeed();
listObjects();
striker.value = 'sword'; target.value = 'sword';
showPair();

const fit = (): void => {
  const { width, height } = canvas.parentElement!.getBoundingClientRect();
  if (!width || !height) return;
  stage.resize(width, height, Math.min(devicePixelRatio || 1, 2));
  stage.draw();
};
new ResizeObserver(fit).observe(canvas.parentElement!);
fit();

const timer = new THREE.Timer();
timer.connect(document); // time spent in a hidden tab is skipped
let owed = 0;
function tick(): void {
  timer.update(clock.now() * 1000);
  owed += Math.min(timer.getDelta(), 0.1); // a stall never fast-forwards
  while (owed >= STEP) { stage.step(STEP); owed -= STEP; }
  stage.draw();
}
install({
  scene: 'bench',
  get state() {
    const { particles, marks, scrapeCount, audio } = stage.impacts;
    return {
      last, busy: stage.busy, particles: particles.count(), sparks: particles.count('spark'), marks: marks.count, scrapes: scrapeCount,
      voices: audio?.voiceCount ?? 0, scrapeVoices: audio?.scrapeCount ?? 0, audio: context?.state ?? 'none',
    };
  },
  press(code) { KEYS[code]?.(); },
  hold() { /* the bench has no held keys */ },
  step(n = 1, draw = true) { for (let i = 0; i < n; i++) stage.step(STEP); if (draw) stage.draw(); },
});
if (!manual) stage.renderer.setAnimationLoop(tick);
