// Vitest: scoring and the Reaper's verdict.
import { describe, expect, it } from 'vitest';
import rules from '../../data/scoring.json';
import { scoreRound, verdict, type RoundStats } from '../../src/game/score';

const stats: RoundStats = { abilities: 4, combos: 2, phobiaHits: 1, finalFright: 10, finishHour: 26, nightEnd: 30, suspicion: 40 };

describe('scoreRound', () => {
  it('adds base pay, style, speed and subtlety', () => {
    const s = scoreRound(rules, stats, 300, [500, 800]);
    expect(s.style).toBe(4 * rules.perAbility + 2 * rules.perCombo + rules.perPhobiaHit + 10 * rules.perFinalFright);
    expect(s.speed).toBe(4 * rules.perHourLeft);
    expect(s.subtlety).toBe(60 * rules.perCalmSuspicion);
    expect(s.total).toBe(300 + s.style + s.speed + s.subtlety);
  });
  it('finishing earlier and quieter pays more', () => {
    const late = scoreRound(rules, { ...stats, finishHour: 29.5 }, 300, [500, 800]);
    const loud = scoreRound(rules, { ...stats, suspicion: 95 }, 300, [500, 800]);
    const base = scoreRound(rules, stats, 300, [500, 800]);
    expect(late.total).toBeLessThan(base.total);
    expect(loud.total).toBeLessThan(base.total);
  });
  it('gives 1 to 3 stars by the contract\'s thresholds', () => {
    expect(scoreRound(rules, { ...stats, abilities: 0, combos: 0, phobiaHits: 0, finalFright: 0, finishHour: 30, suspicion: 100 }, 300, [500, 800]).stars).toBe(1);
    expect(scoreRound(rules, stats, 300, [500, 800]).stars).toBe(2);
    expect(scoreRound(rules, stats, 300, [100, 200]).stars).toBe(3);
  });
});

describe('verdict', () => {
  it('good Karma goes up, bad goes down', () => {
    expect(verdict(rules, rules.heavenAt)).toBe('heaven');
    expect(verdict(rules, rules.heavenAt - 1)).toBe('hell');
  });
});
