// Final Destination prototype (design doc: "Scared to Death: Final Destination redesign"). A
// contract names exactly how the victim must die; Mortimer primes hazards around the house and
// frightens the victim into them. Pure rules, tested in tests/unit/hazards.test.ts; the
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

/** Pay multiplier and star cap for each verdict (data/hazards.json payout). */
export interface Payout { mult: number; maxStars: number }

/** The sentence for this attempt: a fixed one by id, else picked by the roll (0-1). */
export function pickSentence(list: Sentence[], roll: number, id?: string | null): Sentence {
  return list.find(s => s.id === id) ?? list[Math.min(list.length - 1, Math.floor(roll * list.length))];
}
