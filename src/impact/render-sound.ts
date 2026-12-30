// Turns a sound plan into samples. Pure, so tests can measure a clang without a browser.

import type { SoundPlan } from './blend';
import type { Rng } from './rng';

const SILENCE = Math.log(1000); // a ring time is the time to fall by 60 dB
const PEAK = 0.9;

/** Low-pass smoothing for a cutoff in Hz. */
const smoothing = (cutoff: number, rate: number): number => 1 - Math.exp(-2 * Math.PI * Math.min(cutoff, rate * 0.45) / rate);

/** Adds one decaying sine, stepped by a two-term recurrence so no sine is computed per sample. */
function addPing(out: Float32Array, rate: number, start: number, frequency: number, seconds: number, level: number): void {
  if (frequency > rate * 0.45 || level < 1e-4) return;
  const decay = Math.exp(-SILENCE / (seconds * rate)), w = 2 * Math.PI * frequency / rate;
  const c1 = 2 * decay * Math.cos(w), c2 = -decay * decay;
  let y1 = 0, y2 = -level * Math.sin(w) / decay; // so the first sample is 0 and the next rises: no click
  const end = Math.min(out.length, start + Math.ceil(seconds * rate));
  for (let n = start; n < end; n++) {
    out[n] += y1;
    const y = c1 * y1 + c2 * y2;
    y2 = y1; y1 = y;
  }
}

/** Adds a burst of noise that falls away, darker when brightness is low. */
function addBurst(out: Float32Array, rate: number, start: number, seconds: number, brightness: number, level: number, rng: Rng): void {
  const low = smoothing(300 * 40 ** brightness, rate), decay = Math.exp(-SILENCE / (seconds * rate));
  const makeUp = Math.min(4, 1 / Math.sqrt(low)); // a darker burst loses level to the filter
  const end = Math.min(out.length, start + Math.ceil(seconds * rate));
  let held = 0, env = level * makeUp;
  for (let n = start; n < end; n++) {
    held += low * (rng() * 2 - 1 - held);
    out[n] += held * env;
    env *= decay;
  }
}

/** Renders one hit as mono samples, its peak at a fixed level: loudness is the plan's `gain`. */
export function renderHit(plan: SoundPlan, rate: number, rng: Rng): Float32Array<ArrayBuffer> {
  const longest = Math.max(plan.thump.seconds, plan.noise.seconds, plan.scatter.gain > 0.01 ? plan.scatter.seconds + 0.2 : 0,
    ...plan.voices.filter(v => v.gain > 0.005).map(v => v.ringSeconds));
  const out = new Float32Array(Math.ceil((longest + 0.01) * rate));

  for (const v of plan.voices) {
    const detune = 1 + (rng() - 0.5) * 0.05; // two equal blades never sound quite equal
    v.overtones.forEach((ratio, k) => {
      const height = Math.abs(ratio - 1), wobble = 1 + (rng() - 0.5) * 0.012;
      const level = v.gain * Math.exp(-height * (1 - v.brightness) * 1.3) / Math.sqrt(k + 1) * (0.7 + 0.6 * rng());
      const seconds = v.ringSeconds / (1 + 0.3 * height * (1.4 - v.brightness));
      addPing(out, rate, 0, v.frequency * ratio * detune * wobble, seconds, level);
    });
  }
  addPing(out, rate, 0, plan.thump.frequency * (0.95 + 0.1 * rng()), plan.thump.seconds, plan.thump.gain * 1.4);
  addPing(out, rate, 0, plan.thump.frequency * 2.3, plan.thump.seconds * 0.6, plan.thump.gain * 0.9);
  addBurst(out, rate, 0, plan.noise.seconds, plan.noise.brightness, plan.noise.gain * 0.7, rng);

  if (plan.scatter.gain > 0.01) {
    const bits = Math.round(4 + plan.scatter.gain * 26);
    for (let i = 0; i < bits; i++) {
      const t = rng() ** 1.6, start = Math.floor((0.015 + t * plan.scatter.seconds) * rate);
      const level = plan.scatter.gain * 0.35 * (1 - 0.75 * t) * (0.4 + 0.6 * rng());
      addPing(out, rate, start, plan.scatter.pitch * (0.8 + 2.2 * rng()), 0.03 + 0.09 * rng(), level);
      addBurst(out, rate, start, 0.012, plan.noise.brightness, level, rng);
    }
  }

  let peak = 0;
  for (const s of out) peak = Math.max(peak, Math.abs(s));
  if (peak > 0) for (let n = 0; n < out.length; n++) out[n] *= PEAK / peak;
  const fade = Math.min(out.length, Math.floor(rate * 0.008)); // the end always reaches silence
  for (let n = 0; n < fade; n++) out[out.length - 1 - n] *= n / fade;
  return out;
}
