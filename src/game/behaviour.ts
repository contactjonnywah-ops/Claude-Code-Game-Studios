// Behaviour scripts: small chains of actions a victim performs, chosen by their mindset and the
// situation (a scare noticed, a quiet moment, getting up after a fall...). The scripts live in
// data/behaviours.json; this file is the pure part: working out the mindset, picking a script,
// and flattening calls and random picks into a plain list of steps for the victim to play.

/** How a victim sees things right now. */
export type Mindset = 'normal' | 'worried' | 'terrified' | 'suspicious';

/** When a script can be chosen. */
export type Situation = 'scare' | 'idle' | 'recover';

/** Where a `go` step heads. */
export type Target = 'scare' | 'away' | 'around' | 'exit' | `furniture:${string}`;

/** One action. A script is a list of these, played in order. */
export type Step =
  | { say: string }
  | { clip: string; seconds: number }
  | { wait: number }
  | { go: Target; pace?: 'walk' | 'run' | 'creep' }
  | { face: 'scare' | 'away' }
  | { calm: number }
  | { avoid: true }
  | { call: string }
  | { pick: string[] };

export interface Script {
  /** Mindsets it suits. */
  mind: Mindset[];
  /** Situations it answers. */
  on: Situation[];
  /** Relative chance against the other scripts that fit. */
  weight?: number;
  steps: Step[];
}

export interface BehaviourData {
  /** Fright at or above which a victim is worried, and terrified. */
  worried_at: number;
  terrified_at: number;
  /** House Suspicion at or above which an unafraid victim turns suspicious (someone's pranking me). */
  suspicious_at: number;
  /** Seconds between chances of an idle script, and the chance each time. */
  idle_every: number;
  idle_chance: number;
  /** Creeping speed as a share of walking speed. */
  creep_pace: number;
  scripts: Record<string, Script>;
}

/**
 * The victim's mindset. Terror wins over everything; an unconvinced sceptic, or anyone calm while
 * the house's Suspicion runs high, is suspicious rather than worried.
 */
export function mindset(d: BehaviourData, fear: number, o: { sceptic?: boolean; suspicion?: number } = {}): Mindset {
  if (fear >= d.terrified_at) return 'terrified';
  if (o.sceptic) return 'suspicious';
  if (fear < d.worried_at && (o.suspicion ?? 0) >= d.suspicious_at) return 'suspicious';
  return fear >= d.worried_at ? 'worried' : 'normal';
}

/** Weighted choice of a script for the mindset and situation, or null if none fits. rand: 0..1. */
export function pickScript(d: BehaviourData, mind: Mindset, on: Situation, rand: number): string | null {
  const fits = Object.entries(d.scripts).filter(([, s]) => s.mind.includes(mind) && s.on.includes(on));
  const total = fits.reduce((n, [, s]) => n + (s.weight ?? 1), 0);
  if (!total) return null;
  let r = rand * total;
  for (const [name, s] of fits) if ((r -= s.weight ?? 1) < 0) return name;
  return fits[fits.length - 1][0];
}

/**
 * The script's steps with every `call` replaced by the called script's steps and every `pick`
 * by one of its scripts, chosen by rand(); depth stops runaway chains.
 */
export function expand(d: BehaviourData, name: string, rand: () => number, depth = 0): Exclude<Step, { call: string } | { pick: string[] }>[] {
  const s = d.scripts[name];
  if (!s || depth > 6) return [];
  return s.steps.flatMap(step => {
    if ('call' in step) return expand(d, step.call, rand, depth + 1);
    if ('pick' in step) return step.pick.length ? expand(d, step.pick[Math.min(step.pick.length - 1, Math.floor(rand() * step.pick.length))], rand, depth + 1) : [];
    return [step];
  });
}

/** Names called or picked that no script has: for checking the data. */
export function missing(d: BehaviourData): string[] {
  const out = new Set<string>();
  for (const s of Object.values(d.scripts)) for (const step of s.steps) {
    for (const n of 'call' in step ? [step.call] : 'pick' in step ? step.pick : []) if (!d.scripts[n]) out.add(n);
  }
  return [...out];
}

/** A small seeded random source (mulberry32): the same seed gives the same numbers. */
export function seeded(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
