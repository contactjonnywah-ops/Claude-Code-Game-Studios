// Fear: the meter, its states, decay and the scare formula from design/game-brief.md
// ("Scare value"). Pure TypeScript, tested in tests/unit/fear.test.ts.

export type ScareType = 'sound' | 'sight' | 'touch' | 'temperature' | 'smell' | 'illusion';

/** An ability, as in data/abilities.json. */
export interface Ability {
  id: string; name: string; key: string; types: ScareType[];
  cost: number; baseFear: number; suspicion: number; cooldown: number; duration: number;
}

/** The fear tuning from data/config.json. */
export interface FearTuning {
  comboWindow: number; comboStep: number; comboMax: number;
  stateBonus: number; decayPerSecond: number; decayDelay: number;
}

/** What a victim's fear remembers between scares. */
export interface Mind {
  fear: number;
  asleep: boolean;
  /** How often each scare (ability on one target) has landed on this victim tonight. */
  uses: Record<string, number>;
  /** Recent scares, for combos: type and time (seconds). */
  recent: { types: ScareType[]; t: number }[];
  lastScareAt: number;
}

export const FEAR_MAX = 100;
/** Fear states and the fear each starts at (brief: Calm 0–19 … Petrified 80–99). */
export const FEAR_STATES = [['Calm', 0], ['Uneasy', 20], ['Scared', 40], ['Terrified', 60], ['Petrified', 80]] as const;
export type FearState = (typeof FEAR_STATES)[number][0] | 'Dead';

export function newMind(): Mind {
  return { fear: 0, asleep: false, uses: {}, recent: [], lastScareAt: -Infinity };
}

export function fearState(fear: number): FearState {
  if (fear >= FEAR_MAX) return 'Dead';
  let s: FearState = 'Calm';
  for (const [name, from] of FEAR_STATES) if (fear >= from) s = name;
  return s;
}

/** The parts of the formula, so the HUD can say why a scare was big or small. */
export interface ScareResult {
  gain: number; typeMod: number; freshness: number; combo: number; stateMod: number; woke: boolean;
}

/**
 * fear gain = base × type modifier × fear match × freshness × combo × state modifier,
 * divided by the victim's resolve.
 *
 * - type modifier: the best of the ability's types in the victim's type modifiers (default 1);
 *   a sleeping victim takes no Sight.
 * - fear match: phobias arrive in Milestone 4, so 1 for now.
 * - freshness: halves for each earlier landing of the same scare (`scareKey`: ability + target).
 * - combo: +comboStep for each different scare type landed within comboWindow, up to comboMax.
 * - state modifier: stateBonus if the victim is alone, in the dark or just woken.
 */
export function resolveScare(
  mind: Mind, ability: Ability, scareKey: string, t: number,
  victim: { resolve: number; typeModifiers: Partial<Record<ScareType, number>>; alone: boolean; dark: boolean },
  tun: FearTuning,
): ScareResult {
  const typeMod = Math.max(...ability.types.map(ty => (mind.asleep && ty === 'sight' ? 0 : victim.typeModifiers[ty] ?? 1)));
  const woke = mind.asleep && typeMod > 0;
  const freshness = 0.5 ** (mind.uses[scareKey] ?? 0);
  const others = new Set(mind.recent.filter(r => t - r.t <= tun.comboWindow).flatMap(r => r.types));
  for (const ty of ability.types) others.delete(ty);
  const combo = Math.min(tun.comboMax, 1 + tun.comboStep * others.size);
  const stateMod = victim.alone || victim.dark || woke ? tun.stateBonus : 1;
  // [GUESS] the brief calls resolve "how hard they are to scare (fear gain multiplier)": we divide,
  // so a resolve above 1 means less fear.
  const gain = (ability.baseFear * typeMod * freshness * combo * stateMod) / victim.resolve;
  return { gain, typeMod, freshness, combo, stateMod, woke };
}

/** Lands a resolved scare on the mind: fear goes up (to 100 at most), the scare is remembered. */
export function applyScare(mind: Mind, ability: Ability, scareKey: string, t: number, r: ScareResult): void {
  if (r.typeMod === 0) return; // not perceived: does not count as used either
  mind.fear = Math.min(FEAR_MAX, mind.fear + r.gain);
  mind.uses[scareKey] = (mind.uses[scareKey] ?? 0) + 1;
  mind.recent.push({ types: ability.types, t });
  mind.recent = mind.recent.filter(x => t - x.t <= 60);
  mind.lastScareAt = t;
  if (r.woke) mind.asleep = false;
}

/** Fear drains slowly once decayDelay seconds pass with no scare; the dead stay dead. */
export function decayFear(mind: Mind, t: number, dt: number, tun: FearTuning): void {
  if (mind.fear >= FEAR_MAX || t - mind.lastScareAt < tun.decayDelay) return;
  mind.fear = Math.max(0, mind.fear - tun.decayPerSecond * dt);
}
