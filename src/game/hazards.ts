// Final Destination prototype (design doc: "Scared to Death: Final Destination redesign"). A
// contract's file requests a death; any accident with a prop counts, and creativity decides the pay.
// Mortimer primes hazards around the house and frightens the victim into them. Pure rules, tested in tests/unit/hazards.test.ts; the
// three.js side is src/hazards.ts and main.ts.

/** How rattled someone is: fright as a state that changes how careful they are, not a bar to fill. */
export type Nerve = 'calm' | 'jumpy' | 'rattled' | 'panicking';
export const NERVES: Nerve[] = ['calm', 'jumpy', 'rattled', 'panicking'];

/** Fright (0-100) at which each nerve starts (data/hazards.json nerve). */
export type NerveCuts = Record<Exclude<Nerve, 'calm'>, number>;

export function nerveOf(fear: number, cuts: NerveCuts): Nerve {
  return fear >= cuts.panicking ? 'panicking' : fear >= cuts.rattled ? 'rattled' : fear >= cuts.jumpy ? 'jumpy' : 'calm';
}
const rank = (n: Nerve): number => NERVES.indexOf(n);

/**
 * A hazard in a house. walk: springs when the victim walks into it (the skate, the wet floor);
 * flinch: springs when the victim is frightened beside it (they stagger back into the clock).
 */
export interface HazardDef {
  id: string; name: string; floor: number; room: string; at: [number, number];
  kind: 'walk' | 'flinch';
  look: 'skate' | 'clock' | 'puddle' | 'bookcase' | 'toaster';
  /** Facing of the object (radians about Y). */
  rot?: number;
  /** How close the victim must be for it to spring (metres). */
  radius: number;
  /** The nerve that makes them careless enough for it to work. One below: a near miss. Lower: they notice it. */
  needs: Nerve;
  /** Which way they are thrown, or the thing falls ([x, z]). */
  push: [number, number];
  /** What priming it does (shown to the player), and how it reads on the death certificate. */
  prime: string;
  death: string;
  /** Said on a near miss. */
  miss: string;
  /** Creativity points for a death by this hazard: the harder or sillier, the more. */
  flair: number;
}

/** What happens when a primed hazard meets the victim. */
export type Outcome = 'noticed' | 'near-miss' | 'hit';

/**
 * Careful people spot it and put it right; nearly careless enough, a near miss; careless enough,
 * it gets them. Someone already wary of this hazard needs to be one step more rattled.
 */
export function springOutcome(def: HazardDef, nerve: Nerve, wary: boolean): Outcome {
  const gap = rank(nerve) - rank(def.needs) - (wary ? 1 : 0);
  return gap >= 0 ? 'hit' : gap === -1 ? 'near-miss' : 'noticed';
}

/** The contract's death sentence: which hazards carry it out, and by what game hour. */
export interface Sentence { id: string; text: string; hazards: string[]; before: number }

/** exact: as written; late: right method, after the deadline; wrong: not on the paperwork. */
export type Verdict = 'exact' | 'late' | 'wrong';

export function judgeDeath(s: Sentence, hazardId: string, hour: number): Verdict {
  if (!s.hazards.includes(hazardId)) return 'wrong';
  return hour < s.before ? 'exact' : 'late';
}

/** The sentence for this attempt: a fixed one by id, else picked by the roll (0-1). */
export function pickSentence(list: Sentence[], roll: number, id?: string | null): Sentence {
  return list.find(s => s.id === id) ?? list[Math.min(list.length - 1, Math.floor(roll * list.length))];
}

/** How creativity points are earned (data/hazards.json creativity). */
export interface CreativityRules {
  /** Per near miss the victim survived first (counted up to maxNearMisses). */
  nearMiss: number; maxNearMisses: number;
  /** A walk hazard sprung while they were fleeing a scare: herded into it. */
  herded: number;
  /** Per other hazard rigged around the house by then (set dressing). */
  setDressing: number;
  /** The death the file requests: on time, or late. */
  requested: number; requestedLate: number;
  /** Creativity for 2 and for 3 stars (any prop death earns 1). */
  stars: [number, number];
}

/** What went into a prop death, for scoring. */
export interface DeathFacts { hazard: HazardDef; nearMisses: number; herded: boolean; otherRigged: number; request: Verdict }

export interface Creativity { total: number; parts: { label: string; points: number }[]; stars: number }

/**
 * Any prop death wins the contract; creativity decides how well it pays. The prop's own flair,
 * plus near misses first, herding them into it, other traps laid, and the death the file asked for.
 */
export function creativity(f: DeathFacts, r: CreativityRules): Creativity {
  const parts = [{ label: f.hazard.name, points: f.hazard.flair }];
  const misses = Math.min(f.nearMisses, r.maxNearMisses);
  if (misses) parts.push({ label: misses > 1 ? `${misses} near misses first` : 'A near miss first', points: misses * r.nearMiss });
  if (f.herded) parts.push({ label: 'Herded into it', points: r.herded });
  if (f.otherRigged) parts.push({ label: `Set dressing (${f.otherRigged} more rigged)`, points: f.otherRigged * r.setDressing });
  if (f.request !== 'wrong') parts.push({ label: f.request === 'exact' ? 'As the file requested' : 'As requested, but late', points: f.request === 'exact' ? r.requested : r.requestedLate });
  const total = parts.reduce((n, p) => n + p.points, 0);
  return { total, parts, stars: 1 + r.stars.filter(at => total >= at).length };
}
