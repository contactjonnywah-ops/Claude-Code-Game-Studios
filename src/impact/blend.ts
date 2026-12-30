// Decides what a contact produces. Pure arithmetic: no three.js, no Web Audio, no randomness, so
// the same contact always gives the same plan. Formulas: design/gdd/impact-system.md

import type { DebrisKind, ImpactLibrary, ImpactObject, MarkKind, Material, Override } from './library';

/** One side of a contact, looked up in the library. */
export interface Body { id: string; object: ImpactObject; material: Material }

/** One object's own voice in the sound. */
export interface VoicePlan { frequency: number; ringSeconds: number; brightness: number; gain: number; overtones: number[] }

export interface SoundPlan {
  /** Playback level, 0 to 1. The rest of the plan is the sound's shape. */
  gain: number;
  voices: VoicePlan[];
  /** The low knock of two masses meeting. */
  thump: { frequency: number; gain: number; seconds: number };
  /** The crack of the surfaces touching. */
  noise: { gain: number; brightness: number; seconds: number };
  /** Bits landing just after the hit: chips, or the tinkle of glass. */
  scatter: { gain: number; pitch: number; seconds: number };
}

export interface DebrisPlan { kind: Exclude<DebrisKind, 'none'> | 'spark' | 'dust'; color: string; size: number; count: number }
/** `on` is the body that is damaged. */
export interface MarkPlan { on: 'a' | 'b'; kind: Exclude<MarkKind, 'none'>; color: string; size: number }

export interface HitPlan { strength: number; sound: SoundPlan; debris: DebrisPlan[]; mark: MarkPlan | null }

export interface ScrapePlan {
  intensity: number;
  sound: { gain: number; frequency: number; bodies: { frequency: number; gain: number }[] };
  /** `count` is per second here. */
  debris: DebrisPlan[];
  mark: MarkPlan | null;
}

// The shape of the curves. The values a designer tunes are in the library.
const REFERENCE_SIZE = 0.3; // metres: an object this size sounds at its material's own pitch
const BRITTLE_WEAR = 0.7; // how much brittleness alone makes a surface shed
const EVEN_WEAR = 0.15; // two equally hard surfaces still wear each other a little
const RING_KNEE = 0.3; // seconds: a material ringing this long is half tone, half knock
const DULLEST = 0.35; // the share of brightness left when the softer side is fully soft
const THUMP_LIGHT_HZ = 230, THUMP_HEAVY_HZ = 92; // any lower and small speakers lose it
const SPARK_COLOR = '#ffb14a', SPARK_SIZE = 0.006, DUST_SIZE = 0.07;
const GENERIC: Omit<ImpactObject, 'label' | 'material'> = { size: REFERENCE_SIZE, ring: 0.5, heft: 0.5, face: 1 };

export const clamp01 = (n: number): number => Math.min(1, Math.max(0, n));
const mix = (from: number, to: number, t: number): number => from + (to - from) * t;

/** Looks up an object id or a bare material id. Null when the library has neither. */
export function resolveBody(library: ImpactLibrary, id: string): Body | null {
  if (Object.hasOwn(library.objects, id)) {
    const object = library.objects[id];
    return { id, object, material: library.materials[object.material] };
  }
  if (Object.hasOwn(library.materials, id)) {
    return { id, object: { label: id, material: id, ...GENERIC }, material: library.materials[id] };
  }
  return null;
}

/** The overrides that fit this pair, merged: one naming an object beats one naming its material. */
export function findOverride(library: ImpactLibrary, a: Body, b: Body): Partial<Override> {
  const fit = (id: string, body: Body): number => (id === body.id ? 1 : id === body.object.material ? 0 : -1);
  return library.overrides
    .map(o => {
      const [p, q] = o.pair;
      const ranks = [[fit(p, a), fit(q, b)], [fit(p, b), fit(q, a)]].filter(r => r[0] >= 0 && r[1] >= 0).map(r => r[0] + r[1]);
      return { o, rank: ranks.length ? Math.max(...ranks) : -1 };
    })
    .filter(m => m.rank >= 0)
    .sort((x, y) => x.rank - y.rank)
    .reduce<Partial<Override>>((all, m) => ({ ...all, ...m.o }), {});
}

/** 0 for a touch too light to notice, 1 at full speed. Speeds are metres a second. */
export function hitStrength(library: ImpactLibrary, normalSpeed: number, slideSpeed: number): number {
  const s = library.settings;
  const speed = Math.hypot(normalSpeed, slideSpeed * s.graze_weight);
  return clamp01((speed - s.min_speed) / (s.full_speed - s.min_speed)) ** s.strength_curve;
}

/** How much of `body` comes away when `other` hits it: brittle and softer things shed more. */
export function wear(body: Body, other: Body): number {
  return clamp01(BRITTLE_WEAR * body.material.brittleness
    + Math.max(0, other.material.hardness - body.material.hardness + EVEN_WEAR));
}

/** How readily the pair sparks, 0 to 1: a sparking material against something hard enough. */
function sparking(library: ImpactLibrary, a: Body, b: Body): number {
  const floor = library.settings.spark_min_hardness;
  const against = (hardness: number): number => clamp01((hardness - floor) / (0.9 - Math.min(floor, 0.89)));
  return Math.max(a.material.sparks * against(b.material.hardness), b.material.sparks * against(a.material.hardness));
}

const frequencyOf = (body: Body): number =>
  Math.min(8000, Math.max(30, body.material.sound.pitch * Math.sqrt(REFERENCE_SIZE / body.object.size)));

function markFor(library: ImpactLibrary, a: Body, b: Body, wearA: number, wearB: number, strength: number, kind?: MarkKind): MarkPlan | null {
  const on = wearA > wearB ? 'a' : 'b';
  const body = on === 'a' ? a : b, amount = Math.max(wearA, wearB);
  const as = kind ?? body.material.mark.kind;
  if (as === 'none' || body.material.mark.kind === 'none' && !kind || amount * strength < library.settings.mark_threshold) return null;
  return { on, kind: as, color: body.material.mark.color, size: Math.min(body.object.face, body.material.mark.size * mix(0.45, 1, strength)) };
}

/** Plans a single hit, or null when it is too light to notice. */
export function planHit(library: ImpactLibrary, a: Body, b: Body, normalSpeed: number, slideSpeed = 0): HitPlan | null {
  const strength = hitStrength(library, normalSpeed, slideSpeed);
  if (strength <= 0) return null;
  const s = library.settings, over = findOverride(library, a, b);
  const bodies = [a, b], wears = [wear(a, b), wear(b, a)];
  const softest = Math.min(a.material.hardness, b.material.hardness); // the softer side cushions both
  const edge = mix(DULLEST, 1, softest);

  // Each object rings as freely as its form and material allow.
  const ringSeconds = bodies.map(o => over.ring_seconds ?? o.material.sound.ring_seconds);
  const freedom = bodies.map((o, i) => o.object.ring * ringSeconds[i] / (ringSeconds[i] + RING_KNEE));
  const total = freedom[0] + freedom[1], tone = Math.max(...freedom);
  const brightness = bodies.map(o => clamp01((over.brightness ?? o.material.sound.brightness) * edge * mix(0.6, 1, strength)));
  const voices = bodies.map((o, i): VoicePlan => ({
    frequency: frequencyOf(o),
    ringSeconds: Math.max(0.02, ringSeconds[i] * o.object.ring * mix(0.3, 1, softest)),
    brightness: brightness[i],
    gain: total > 0 ? tone * freedom[i] / total : 0,
    overtones: o.material.sound.overtones,
  }));

  const heft = Math.max(a.object.heft, b.object.heft);
  const noise = over.noise ?? (a.material.sound.noise + b.material.sound.noise) / 2;
  const crumbler = a.material.sound.scatter * wears[0] > b.material.sound.scatter * wears[1] ? 0 : 1;
  const scatter = over.scatter ?? bodies[crumbler].material.sound.scatter * wears[crumbler];

  const debris: DebrisPlan[] = [];
  const add = (kind: DebrisPlan['kind'], color: string, size: number, amount: number): void => {
    const count = Math.round(amount * strength);
    if (count > 0) debris.push({ kind, color, size, count });
  };
  add('spark', SPARK_COLOR, SPARK_SIZE, over.sparks ?? s.sparks_per_hit * sparking(library, a, b));
  // An override's amount is the pair's total, shared out by who sheds more.
  const share = (i: number, amounts: number[], cap: number, forced?: number): number => {
    const sum = amounts[0] + amounts[1];
    return forced === undefined ? cap * amounts[i] : sum > 0 ? forced * amounts[i] / sum : 0;
  };
  const chips = bodies.map((o, i) => (o.material.debris.kind === 'none' ? 0 : o.material.debris.amount * wears[i]));
  const dusts = bodies.map((o, i) => o.material.debris.dust * wears[i]);
  bodies.forEach((o, i) => {
    const d = o.material.debris;
    if (d.kind !== 'none') add(d.kind, d.color, d.size, share(i, chips, s.debris_per_hit, over.debris));
    add('dust', d.color, DUST_SIZE, share(i, dusts, s.dust_per_hit, over.dust));
  });

  return {
    strength,
    sound: {
      gain: mix(0.12, 1, strength),
      voices,
      thump: { frequency: mix(THUMP_LIGHT_HZ, THUMP_HEAVY_HZ, heft), gain: over.thump ?? (1 - tone) * mix(0.4, 1, heft), seconds: mix(0.08, 0.24, heft) },
      noise: { gain: noise, brightness: (brightness[0] + brightness[1]) / 2, seconds: mix(0.015, 0.14, noise) },
      scatter: { gain: scatter * strength, pitch: frequencyOf(bodies[crumbler]) * 2, seconds: mix(0.15, 0.7, scatter) },
    },
    debris,
    mark: markFor(library, a, b, wears[0], wears[1], strength, over.mark),
  };
}

/** Plans one moment of a slide, or null when it is too slow to notice. `pressure` is 0 to 1. */
export function planScrape(library: ImpactLibrary, a: Body, b: Body, slideSpeed: number, pressure = 1): ScrapePlan | null {
  const s = library.settings;
  const intensity = clamp01((slideSpeed - s.scrape_min_speed) / (s.scrape_full_speed - s.scrape_min_speed)) * clamp01(pressure);
  if (intensity <= 0) return null;
  const bodies = [a, b], wears = [wear(a, b), wear(b, a)];
  const softest = Math.min(a.material.hardness, b.material.hardness);
  const roughness = (a.material.sound.noise + b.material.sound.noise) / 2;
  const bright = (a.material.sound.brightness + b.material.sound.brightness) / 2 * mix(DULLEST, 1, softest);

  const debris: DebrisPlan[] = [];
  const add = (kind: DebrisPlan['kind'], color: string, size: number, share: number): void => {
    const count = s.scrape_particles_per_second * share * intensity;
    if (count > 0) debris.push({ kind, color, size, count });
  };
  add('spark', SPARK_COLOR, SPARK_SIZE, sparking(library, a, b));
  bodies.forEach((o, i) => {
    const d = o.material.debris;
    if (d.kind !== 'none') add(d.kind, d.color, d.size * 0.5, 0.3 * d.amount * wears[i]);
    add('dust', d.color, DUST_SIZE * 0.7, 0.4 * d.dust * wears[i]);
  });

  const mark = markFor(library, a, b, wears[0], wears[1], intensity);
  return {
    intensity,
    sound: {
      gain: mix(0.1, 0.8, intensity) * mix(0.5, 1, roughness),
      frequency: mix(250, 5200, bright) * mix(0.6, 1.3, intensity),
      bodies: bodies.map(o => ({
        frequency: frequencyOf(o),
        gain: o.object.ring * o.material.sound.ring_seconds / (o.material.sound.ring_seconds + RING_KNEE),
      })),
    },
    debris,
    mark: mark && { ...mark, kind: mark.kind === 'smear' ? 'smear' : 'scratch' },
  };
}
