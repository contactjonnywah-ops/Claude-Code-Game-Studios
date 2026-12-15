// Scoring and judgement (design/game-brief.md, "Win and judgement"). Pure, tested in
// tests/unit/score.test.ts.

/** data/scoring.json. */
export interface ScoringRules {
  perAbility: number; perCombo: number; perPhobiaHit: number; perFinalFright: number;
  perHourLeft: number; perCalmSuspicion: number; heavenAt: number;
  /** Bonuses scale with base pay / bonusBase, so later, better-paid contracts can still earn three stars. */
  bonusBase?: number;
}

/** What happened in the round, as the scoring needs it. */
export interface RoundStats {
  /** Different abilities that landed on the victim. */
  abilities: number; combos: number; phobiaHits: number;
  /** The fright the final scare added. */
  finalFright: number;
  /** Game hour the contract was done (21–30), and the hour the night ends. */
  finishHour: number; nightEnd: number;
  suspicion: number;
}

export interface Score { base: number; style: number; speed: number; subtlety: number; total: number; stars: number;
  /** Final Destination prototype: credits for a creative prop death. */
  creativity?: number }

/**
 * Base pay + style (variety, combos, phobia hits, the final scare's size) + speed (hours left
 * before dawn) + subtlety (Suspicion below 100), the bonuses scaled by basePay / bonusBase.
 * Stars: 1, 2 at stars[0], 3 at stars[1].
 */
export function scoreRound(r: ScoringRules, s: RoundStats, basePay: number, stars: number[]): Score {
  const k = r.bonusBase ? basePay / r.bonusBase : 1;
  const style = Math.round(k * (s.abilities * r.perAbility + s.combos * r.perCombo + s.phobiaHits * r.perPhobiaHit + s.finalFright * r.perFinalFright));
  const speed = Math.round(k * Math.max(0, s.nightEnd - s.finishHour) * r.perHourLeft);
  const subtlety = Math.round(k * Math.max(0, 100 - s.suspicion) * r.perCalmSuspicion);
  const total = basePay + style + speed + subtlety;
  return { base: basePay, style, speed, subtlety, total, stars: 1 + stars.filter(at => total >= at).length };
}

/** The Reaper's verdict from hidden Karma. */
export const verdict = (r: ScoringRules, karma: number): 'heaven' | 'hell' => (karma >= r.heavenAt ? 'heaven' : 'hell');
