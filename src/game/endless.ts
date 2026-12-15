// Endless mode: after act three, a run of nights in random houses, each harder than the last.
// A night reuses a campaign contract's house and household (each victim fits their own house)
// and scales it up. Pure: main.ts builds the night and keeps the run in storage.
// Tuning in data/endless.json. Tests: tests/unit/endless.test.ts.
import { seeded } from './behaviour';
import type { Twist } from './twists';

/** The bits of a campaign contract an endless night is built from. */
export interface BaseContract {
  id: string; number: number; title: string; basePay: number; stars: number[]; house?: string;
  victim?: string; victims?: string[]; needed?: number; brief?: string; twist?: Twist;
  arrive?: { priest?: number; hunter?: number };
}

/** How each night gets harder (data/endless.json). */
export interface EndlessTuning {
  /** Victims' resolve is multiplied by 1 + resolveStep x (night - 1), up to resolveMax. */
  resolveStep: number; resolveMax: number;
  /** Pay and star targets grow by payStep per night. */
  payStep: number;
  /** From this night the ghost hunter comes regardless: at hunterHour, then hunterStep hours earlier each night, never before hunterEarliest. */
  hunterFrom: number; hunterHour: number; hunterStep: number; hunterEarliest: number;
  /** The same for the priest. */
  priestFrom: number; priestHour: number; priestStep: number; priestEarliest: number;
  /** From this night a contract without its own twist gets one of these, with chance twistChance. */
  twistFrom: number; twistChance: number; twists: Twist[];
}

/** One endless night: a contract main.ts plays like any other, plus the resolve multiplier. */
export interface EndlessNight extends BaseContract {
  next: string; night: number; resolveMult: number; opening: string; base: string;
}

/** The run in progress and the best score, kept between visits. */
export interface EndlessRun { seed: number; night: number; score: number; best: number; bestNights: number; over: boolean }

/** A new run: night 1, nothing banked, the old best kept. */
export function newRun(seed: number, old?: EndlessRun | null): EndlessRun {
  return { seed: seed >>> 0, night: 1, score: 0, best: old?.best ?? 0, bestNights: old?.bestNights ?? 0, over: false };
}

/**
 * The campaign contracts in this run's order. The first lap goes act by act (shuffled within each act),
 * so the run starts in the easy houses; later laps shuffle everything. No house repeats within a lap,
 * nor across the join between laps.
 */
export function runOrder(bases: BaseContract[], seed: number, lap = 0): BaseContract[] {
  const shuffle = (list: BaseContract[], r: () => number): BaseContract[] => {
    const out = [...list].sort((a, b) => a.number - b.number);
    for (let i = out.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [out[i], out[j]] = [out[j], out[i]]; }
    return out;
  };
  const r = seeded((seed + Math.imul(lap, 0x85ebca6b)) >>> 0);
  if (lap === 0) {
    const acts = [...new Set(bases.map(actOf))].sort((a, b) => a - b);
    return acts.flatMap(act => shuffle(bases.filter(b => actOf(b) === act), r));
  }
  const out = shuffle(bases, r), before = runOrder(bases, seed, lap - 1);
  if (out.length > 1 && out[0].id === before[before.length - 1].id) [out[0], out[1]] = [out[1], out[0]];
  return out;
}
const actOf = (b: BaseContract): number => ((b as { act?: number }).act ?? 1);

/** Night n (from 1) of the run with this seed. */
export function endlessNight(bases: BaseContract[], n: number, seed: number, tune: EndlessTuning): EndlessNight {
  const lap = Math.floor((n - 1) / bases.length), base = runOrder(bases, seed, lap)[(n - 1) % bases.length], d = n - 1;
  const r = seeded((seed ^ Math.imul(n, 0x9e3779b1)) >>> 0);
  const pay = 1 + tune.payStep * d, round50 = (x: number): number => Math.round(x / 50) * 50;
  const arrive = { ...base.arrive };
  const comes = (from: number, hour: number, step: number, earliest: number, own?: number): number | undefined =>
    n < from ? own : Math.min(own ?? Infinity, Math.max(earliest, hour - step * (n - from)));
  const hunter = comes(tune.hunterFrom, tune.hunterHour, tune.hunterStep, tune.hunterEarliest, arrive.hunter);
  const priest = comes(tune.priestFrom, tune.priestHour, tune.priestStep, tune.priestEarliest, arrive.priest);
  let twist = base.twist;
  const roll = r();
  if (!twist && n >= tune.twistFrom && tune.twists.length && roll < tune.twistChance) twist = tune.twists[Math.floor(r() * tune.twists.length)];
  // A use cap was set for an ordinary client: tougher clients get more uses, or a late night can't be won.
  const resolveMult = Math.min(tune.resolveMax, 1 + tune.resolveStep * d);
  if (twist?.maxUses !== undefined && Math.ceil(twist.maxUses * resolveMult) > twist.maxUses) {
    const k = Math.ceil(twist.maxUses * resolveMult);
    twist = { ...twist, maxUses: k, label: `${twist.label} (raised to ${k} each)`, rule: `Tougher client: every power may be used ${k} times tonight, and no more.` };
  }
  // Campaign-only parts (tutorial, letters, epilogues, act headings) stay behind.
  const { tutorial: _t, letter: _l, epilogue: _e, act: _a, ...kept } = base as BaseContract & Record<string, unknown>;
  return {
    ...kept, id: `endless-${n}`, base: base.id, number: n, night: n,
    title: `Night ${n}: ${base.title}`,
    basePay: round50(base.basePay * pay), stars: base.stars.map(s => round50(s * pay)),
    twist, arrive: { ...(hunter !== undefined ? { hunter } : {}), ...(priest !== undefined ? { priest } : {}) },
    resolveMult,
    next: `endless-${n + 1}`,
    opening: n === 1 ? 'Endless shift. No letters, no epilogues, just houses until I drop. Again.' : `Night ${n}. Still dead, still working.`,
  };
}

/** The run after a night: a win banks the score and moves on; a loss ends it and may set a new best. */
export function afterNight(run: EndlessRun, won: boolean, earned: number): EndlessRun {
  if (run.over) return run;
  if (won) return { ...run, night: run.night + 1, score: run.score + earned };
  const nights = run.night - 1;
  return { ...run, over: true, best: Math.max(run.best, run.score), bestNights: Math.max(run.bestNights, nights) };
}
