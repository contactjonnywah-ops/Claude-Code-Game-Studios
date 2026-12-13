// Energy, power tiers and the night clock's periods (design/game-brief.md, "Energy and the
// night clock"). Pure, tested in tests/unit/energy.test.ts.

/** data/night.json. */
export interface Night {
  start: number; end: number;
  periods: { name: string; from: number; to: number; energy: number; witching?: boolean }[];
  witchingCostCut: number; dawnWarning: number; clockPulse: number;
  energyStart: number; trickleAmount: number; trickleEvery: number;
  tiers: { name: string; at: number }[];
  rangeBase: number; rangePerTier: number;
}

/** The poltergeist's energy: what can be spent, and everything earned tonight (sets the tier). */
export interface Energy { current: number; earned: number; trickleClock: number }

export function newEnergy(n: Night): Energy {
  return { current: n.energyStart, earned: 0, trickleClock: 0 };
}

/** The period of the night at this hour (the last one once the night is over). */
export function periodAt(n: Night, hour: number): Night['periods'][number] {
  return n.periods.find(p => hour >= p.from && hour < p.to) ?? n.periods[n.periods.length - 1];
}

export const isWitching = (n: Night, hour: number): boolean => !!periodAt(n, hour).witching;

/** Ability cost now: cut during the witching hour, rounded to whole energy. */
export function costAt(n: Night, cost: number, hour: number): number {
  return Math.round(isWitching(n, hour) ? cost * (1 - n.witchingCostCut) : cost);
}

/** Power tier from total energy earned: 1 to tiers.length. Spending never lowers it. */
export function tierFor(n: Night, earned: number): number {
  let tier = 1;
  n.tiers.forEach((t, i) => { if (earned >= t.at) tier = i + 1; });
  return tier;
}

/** Ability range in metres at a tier. */
export const rangeFor = (n: Night, tier: number): number => n.rangeBase + n.rangePerTier * (tier - 1);

/** A scare's energy: fear gain × the hour's multiplier. Returns the amount earned. */
export function earnFromScare(n: Night, e: Energy, fearGain: number, hour: number): number {
  const got = fearGain * periodAt(n, hour).energy;
  e.current += got;
  e.earned += got;
  return got;
}

/** The passive trickle: trickleAmount every trickleEvery seconds. Counts as earned. */
export function trickle(n: Night, e: Energy, dt: number): void {
  e.trickleClock += dt;
  while (e.trickleClock >= n.trickleEvery) {
    e.trickleClock -= n.trickleEvery;
    e.current += n.trickleAmount;
    e.earned += n.trickleAmount;
  }
}

/** Spends energy if there is enough; false (and nothing spent) otherwise. */
export function spend(e: Energy, cost: number): boolean {
  if (e.current < cost) return false;
  e.current -= cost;
  return true;
}

/** True once the sun is up. */
export const isDaybreak = (n: Night, hour: number): boolean => hour >= n.end;
