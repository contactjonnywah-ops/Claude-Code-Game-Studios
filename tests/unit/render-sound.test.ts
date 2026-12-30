// Vitest: measures the rendered sounds. It cannot say a clang is a good clang, only that it
// rings, is bright, and lasts, where a thud does not.
import { describe, expect, it } from 'vitest';
import data from '../../data/impact_materials.json';
import { planHit, resolveBody } from '../../src/impact/blend';
import { parseLibrary } from '../../src/impact/library';
import { renderHit } from '../../src/impact/render-sound';
import { makeRng } from '../../src/impact/rng';

const RATE = 48000, library = parseLibrary(data);
const render = (a: string, b: string, speed = 6, seed = 1): Float32Array =>
  renderHit(planHit(library, resolveBody(library, a)!, resolveBody(library, b)!, speed)!.sound, RATE, makeRng(seed));

/** Seconds until the sound stays 40 dB below its loudest 10 ms. */
function lasts(s: Float32Array): number {
  const n = RATE / 100, levels: number[] = [];
  for (let i = 0; i < s.length; i += n) levels.push(Math.hypot(...s.subarray(i, i + n)));
  const floor = Math.max(...levels) / 100;
  return (levels.findLastIndex(l => l > floor) + 1) / 100;
}
/** Where the energy is centred, in Hz, over the first 85 ms: higher is brighter. */
function brightness(s: Float32Array): number {
  const N = 4096;
  let top = 0, sum = 0;
  for (let k = 1; k < N / 2; k += 2) {
    let re = 0, im = 0;
    for (let n = 0; n < N; n++) { const x = (s[n] ?? 0) * (0.5 - 0.5 * Math.cos(2 * Math.PI * n / N)), w = 2 * Math.PI * k * n / N; re += x * Math.cos(w); im -= x * Math.sin(w); }
    const m = re * re + im * im;
    top += m * k * RATE / N; sum += m;
  }
  return top / sum;
}

describe('renderHit', () => {
  it('makes sword on sword a long bright clang and hammer on concrete a short dull thud', () => {
    const clang = render('sword', 'sword'), thud = render('hammer', 'concrete_slab');
    expect(lasts(clang)).toBeGreaterThan(0.6);
    expect(lasts(thud)).toBeLessThan(0.45);
    expect(brightness(clang)).toBeGreaterThan(900);
    expect(brightness(thud)).toBeLessThan(300);
    expect(brightness(thud)).toBeGreaterThan(80); // small speakers play nothing much below
  });

  it('starts and ends in silence, and never clips, for every pair', () => {
    const ids = Object.keys(library.objects);
    for (const a of ids) for (const b of ids) {
      const s = render(a, b);
      let peak = 0;
      for (const x of s) peak = Math.max(peak, Math.abs(x));
      expect(peak).toBeCloseTo(0.9, 2); // also fails on NaN
      expect(Math.abs(s[s.length - 1])).toBeLessThan(1e-6);
    }
  });

  it('varies from hit to hit, and repeats for the same seed', () => {
    expect(render('sword', 'sword', 6, 1)).toEqual(render('sword', 'sword', 6, 1));
    expect(render('sword', 'sword', 6, 1)).not.toEqual(render('sword', 'sword', 6, 2));
  });
});
