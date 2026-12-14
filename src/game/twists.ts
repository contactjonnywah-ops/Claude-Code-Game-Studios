// Act two's client requirements: a contract's "twist" changes the rules of the night
// (design/game-brief.md, Campaign outline: "Later acts ... introduce contracts with twists").
// Pure, tested in tests/unit/twists.test.ts; main.ts applies them.

/** A contract's twist, as in data/contracts/*.json. Every field is optional. */
export interface Twist {
  /** Short heading for the case file and the HUD, e.g. "Client requirement: just the husband". */
  label?: string;
  /** One line explaining the rule to the player. */
  rule?: string;
  /** Victim ids who must survive the night: if one is scared to death, the contract fails. */
  spare?: string[];
  /** The highest power tier allowed tonight, whatever energy is earned. */
  maxTier?: number;
  /** The contract must be done by this hour (25 = 1 am), not dawn. */
  deadline?: number;
  /** Scare types that may not be used tonight (an ability with any of them is banned). */
  bannedTypes?: string[];
  /** Ability ids that may not be used tonight. */
  banned?: string[];
  /** Victims can only be scared to death in this room; anywhere else their fright stops at deathCap. */
  deathRoom?: string;
  /** Fright gains in the death room are multiplied by this (it is where they feel least safe). */
  roomBonus?: number;
  /** The most times any one ability may be used tonight. */
  maxUses?: number;
}

/** Fright stops here outside the death room (just short of Dead at 100). */
export const deathCap = 99;

/** The bits of an ability a twist looks at. */
export interface TwistAbility { id: string; tier: number; types: string[] }

/** Why a twist forbids this ability now, or null when it is allowed. uses counts tonight's uses by id. */
export function forbidden(t: Twist | undefined, a: TwistAbility, uses: Record<string, number>): null | 'banned' | 'tier' | 'used' {
  if (!t) return null;
  if (t.banned?.includes(a.id) || a.types.some(ty => t.bannedTypes?.includes(ty))) return 'banned';
  if (t.maxTier !== undefined && a.tier > t.maxTier) return 'tier';
  if (t.maxUses !== undefined && (uses[a.id] ?? 0) >= t.maxUses) return 'used';
  return null;
}

/** The power tier reached, held at the twist's cap. */
export function cappedTier(t: Twist | undefined, tier: number): number {
  return t?.maxTier !== undefined ? Math.min(tier, t.maxTier) : tier;
}

/** The hour the night ends for this contract: the twist's deadline if it is earlier than dawn. */
export function endHour(t: Twist | undefined, dawn: number): number {
  return t?.deadline !== undefined ? Math.min(t.deadline, dawn) : dawn;
}

/** Whether this victim is one to scare to death (not one the client wants spared). */
export function isTarget(t: Twist | undefined, id: string): boolean {
  return !t?.spare?.includes(id);
}

/** Fright after the twist: held below Dead outside the death room. */
export function capFright(t: Twist | undefined, fear: number, room: string | undefined): number {
  return t?.deathRoom && room !== t.deathRoom ? Math.min(fear, deathCap) : fear;
}

/** The fright multiplier for a scare landing in this room (the death room's bonus, else 1). */
export function roomMult(t: Twist | undefined, room: string | undefined): number {
  return t?.deathRoom && room === t.deathRoom ? t.roomBonus ?? 1 : 1;
}
