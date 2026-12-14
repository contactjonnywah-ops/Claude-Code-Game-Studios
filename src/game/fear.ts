// Fear: the meter, its states, decay and the scare formula from design/game-brief.md
// ("Scare value"). Pure TypeScript, tested in tests/unit/fear.test.ts.

export type ScareType = 'sound' | 'sight' | 'touch' | 'temperature' | 'smell' | 'illusion';

/** An ability, as in data/abilities.json. */
export interface Ability {
  id: string; name: string; key: string; types: ScareType[]; tier?: number;
  /** The phobia this scare touches on its own (Flicker: the dark); objects can add one. */
  phobia?: string;
  cost: number; baseFear: number; suspicion: number; cooldown: number; duration: number;
  /** Nightmare: only works on a sleeper, and reaches even a heavy sleeper. */
  sleepersOnly?: boolean;
  /** Nightmare: the fear a victim it wakes is left at, at least (Petrified = 80). */
  wakeFear?: number;
}

/** The fear tuning from data/config.json. */
export interface FearTuning {
  comboWindow: number; comboStep: number; comboMax: number;
  stateBonus: number; decayPerSecond: number; decayDelay: number;
  fearMatch: number; flightMargin: number; flightScale: number; flightDecayPerSecond: number;
  /** Pacing: seconds a victim needs to settle between scares. */
  settle: number;
  /** A rushed scare (inside settle) loses up to rushDamp of its fright and adds rushFlight × its fright to Flight. */
  rushDamp: number; rushFlight: number;
  /** A scare that waits out settle lands timingBonus harder. */
  timingBonus: number;
  /** In a quiet spell Flight drains up to (1 + quietBoost) times faster, reached after quietRamp seconds. */
  quietBoost: number; quietRamp: number;
}

/** A trait from data/traits.json. */
export interface Trait {
  name: string; typeModifiers?: Partial<Record<ScareType, number>>;
  fearMult?: number; flightMult?: number; convertedMult?: number; convertTier?: number;
  wakeOnly?: ScareType[]; later?: string; counter?: string;
}

/** Who is being scared, and what the scare touches. */
export interface Target {
  resolve: number; typeModifiers: Partial<Record<ScareType, number>>; alone: boolean; dark: boolean;
  phobias?: string[]; traits?: Trait[];
  /** A phobia the scare's object touches (a doll), on top of the ability's own. */
  phobia?: string;
  /** Part of the scare just before it (a thrown thing landing): no pacing of its own. */
  chained?: boolean;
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
  /** 0–100: at 100 the victim runs for the door. */
  flight: number;
  /** A sceptic who has seen something undeniable. */
  convinced: boolean;
}

export const FEAR_MAX = 100;
/** Fear states and the fear each starts at (brief: Calm 0–19 … Petrified 80–99). */
export const FEAR_STATES = [['Calm', 0], ['Uneasy', 20], ['Scared', 40], ['Terrified', 60], ['Petrified', 80]] as const;
export type FearState = (typeof FEAR_STATES)[number][0] | 'Dead';

export function newMind(): Mind {
  return { fear: 0, asleep: false, uses: {}, recent: [], lastScareAt: -Infinity, flight: 0, convinced: false };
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
  /** The phobia it hit, if any. */
  matched?: string;
  traitMult: number;
  /** Flight the scare adds. */
  flight: number;
  /** A sleeper who did not even stir (asleep, and a type that cannot wake them). */
  slept: boolean;
  /** Pacing: 0 well spaced to 1 straight after the last scare; timing is the bonus multiplier (1 if none). */
  rush: number; timing: number;
}

/**
 * fear gain = base × type modifier × fear match × freshness × combo × state modifier × traits,
 * divided by the victim's resolve.
 *
 * - type modifier: the best of the ability's types, from the victim's profile and traits
 *   (deaf: Sound 0); a sleeping victim takes no Sight, and a heavy sleeper takes only Touch.
 * - fear match: ×fearMatch if the scare touches one of the victim's phobias.
 * - freshness: halves for each earlier landing of the same scare (`scareKey`: ability + target).
 * - combo: +comboStep for each different scare type landed within comboWindow, up to comboMax.
 * - state modifier: stateBonus if the victim is alone, in the dark or just woken.
 * - traits: fearMult (scaredy-cat ×1.5; sceptic ×0.5 until convinced, then ×1.5).
 *
 * - pacing (Jonny, 2026-12-14: timing and finesse, not spamming): rush = 1 − gap / settle (0 once
 *   settle seconds have passed since the last scare). A rushed scare's fright × (1 − rushDamp ×
 *   rush); a patient one (gap ≥ settle) × (1 + timingBonus). With rushDamp 1, rushing never
 *   earns more fright per second than waiting, and costs more energy.
 *
 * Flight: [GUESS] "more than 30 points above what the current state can handle" is read as a
 * gain above (the state's lowest fear + flightMargin); the excess × flightScale is added to
 * Flight, plus the scare's undamped fright × rushFlight × rush for crowding scares together (so
 * Flight outpaces Fright when too much happens too quickly); both × trait flightMult.
 */
export function resolveScare(mind: Mind, ability: Ability, scareKey: string, t: number, v: Target, tun: FearTuning): ScareResult {
  const traits = v.traits ?? [];
  const mod = (ty: ScareType): number => traits.reduce((m, tr) => m * (tr.typeModifiers?.[ty] ?? 1), v.typeModifiers[ty] ?? 1);
  const wakeOnly = traits.flatMap(tr => tr.wakeOnly ?? []);
  const perceivable = (ty: ScareType): boolean => !mind.asleep || !!ability.sleepersOnly || (wakeOnly.length ? wakeOnly.includes(ty) : ty !== 'sight');
  const typeMod = Math.max(...ability.types.map(ty => (perceivable(ty) ? mod(ty) : 0)));
  const slept = mind.asleep && !ability.types.some(perceivable);
  const woke = mind.asleep && typeMod > 0;
  const hits = [ability.phobia, v.phobia].find(p => p && v.phobias?.includes(p));
  const match = hits ? tun.fearMatch : 1;
  const freshness = 0.5 ** (mind.uses[scareKey] ?? 0);
  const others = new Set(mind.recent.filter(r => t - r.t <= tun.comboWindow).flatMap(r => r.types));
  for (const ty of ability.types) others.delete(ty);
  const combo = Math.min(tun.comboMax, 1 + tun.comboStep * others.size);
  const stateMod = v.alone || v.dark || woke ? tun.stateBonus : 1;
  const traitMult = traits.reduce((m, tr) =>
    m * (tr.convertedMult !== undefined ? (mind.convinced ? tr.convertedMult : tr.fearMult ?? 1) : tr.fearMult ?? 1), 1);
  // [GUESS] the brief calls resolve "how hard they are to scare (fear gain multiplier)": we divide,
  // so a resolve above 1 means less fear.
  const gap = t - mind.lastScareAt;
  const rush = v.chained ? 0 : Math.max(0, Math.min(1, 1 - gap / tun.settle));
  const timing = !v.chained && gap >= tun.settle ? 1 + tun.timingBonus : 1;
  const raw = (ability.baseFear * typeMod * match * freshness * combo * stateMod * traitMult) / v.resolve;
  const gain = raw * timing * (1 - tun.rushDamp * rush);
  const floor = FEAR_STATES.filter(([, from]) => mind.fear >= from).pop()![1];
  const excess = Math.max(0, gain - (floor + tun.flightMargin));
  const flight = (excess * tun.flightScale + raw * tun.rushFlight * rush) * traits.reduce((m, tr) => m * (tr.flightMult ?? 1), 1);
  return { gain, typeMod, freshness, combo, stateMod, woke, matched: hits, traitMult, flight, slept, rush, timing };
}

/** Lands a resolved scare on the mind: fear goes up (to 100 at most), the scare is remembered. */
export function applyScare(mind: Mind, ability: Ability, scareKey: string, t: number, r: ScareResult): void {
  if (r.typeMod === 0) return; // not perceived: does not count as used either
  mind.fear = Math.min(FEAR_MAX, mind.fear + r.gain);
  mind.uses[scareKey] = (mind.uses[scareKey] ?? 0) + 1;
  mind.recent.push({ types: ability.types, t });
  mind.recent = mind.recent.filter(x => t - x.t <= 60);
  mind.lastScareAt = t;
  mind.flight = Math.min(FEAR_MAX, mind.flight + r.flight);
  if (r.woke) { mind.asleep = false; if (ability.wakeFear !== undefined) mind.fear = Math.min(FEAR_MAX, Math.max(mind.fear, ability.wakeFear)); }
  if ((ability.tier ?? 1) >= 3) mind.convinced = true; // a sceptic has now seen the undeniable
}

/**
 * Fear drains slowly once decayDelay seconds pass with no scare; the dead stay dead. Flight drains
 * all the time, and faster the longer it is quiet: flightDecayPerSecond × (1 + quietBoost × the
 * share of quietRamp seconds since the last scare), so waiting lets Flight fall well ahead of Fright.
 */
export function decayFear(mind: Mind, t: number, dt: number, tun: FearTuning): void {
  if (mind.fear >= FEAR_MAX) return;
  const quiet = Math.max(0, Math.min(1, (t - mind.lastScareAt) / tun.quietRamp));
  mind.flight = Math.max(0, mind.flight - tun.flightDecayPerSecond * (1 + tun.quietBoost * quiet) * dt);
  if (t - mind.lastScareAt < tun.decayDelay) return;
  mind.fear = Math.max(0, mind.fear - tun.decayPerSecond * dt);
}
