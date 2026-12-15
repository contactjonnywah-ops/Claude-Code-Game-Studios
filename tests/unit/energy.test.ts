// Vitest: energy, tiers and the night clock.
import { describe, expect, it } from 'vitest';
import night from '../../data/night.json';
import { costAt, earnFromScare, isDaybreak, isWitching, newEnergy, periodAt, rangeFor, spend, tierFor, trickle, type Night } from '../../src/game/energy';

const n = night as Night;

describe('night clock', () => {
  it('has the brief\'s periods and multipliers', () => {
    expect([21, 23.9, 24, 27, 27.99, 28, 29, 29.99].map(h => periodAt(n, h).energy)).toEqual([1, 1, 1.5, 2, 2, 1.5, 0.5, 0.5]);
    expect(isWitching(n, 27.5)).toBe(true);
    expect(isWitching(n, 28)).toBe(false);
  });
  it('the sun rises at 6:00 am', () => {
    expect(isDaybreak(n, 29.99)).toBe(false);
    expect(isDaybreak(n, 30)).toBe(true);
  });
  it('cuts costs by 25% in the witching hour only', () => {
    expect(costAt(n, 20, 26)).toBe(20);
    expect(costAt(n, 20, 27.5)).toBe(15);
  });
});

describe('energy', () => {
  it('starts at 20 and tier 1', () => {
    const e = newEnergy(n);
    expect(e.current).toBe(20);
    expect(tierFor(n, e.earned)).toBe(1);
  });
  it('earns fear gain × the hour\'s multiplier, into current and earned', () => {
    const e = newEnergy(n);
    expect(earnFromScare(n, e, 10, 27.5)).toBe(20);
    expect(e.current).toBe(40);
    expect(e.earned).toBe(20);
  });
  it('spending never lowers the tier', () => {
    const e = newEnergy(n);
    earnFromScare(n, e, 100, 21);
    expect(tierFor(n, e.earned)).toBe(2);
    expect(spend(e, 110)).toBe(true);
    expect(tierFor(n, e.earned)).toBe(2);
    expect(spend(e, 1000)).toBe(false);
    expect(e.current).toBe(10);
  });
  it('unlocks tiers at 80, 200, 320 and 520 earned (playtest fixes, 2026-12-15)', () => {
    expect([0, 79, 80, 200, 319, 320, 519, 520].map(x => tierFor(n, x))).toEqual([1, 1, 2, 3, 3, 4, 4, 5]);
  });
  it('trickles 1 energy every 6 seconds', () => {
    const e = newEnergy(n);
    for (let i = 0; i < 25 * 60; i++) trickle(n, e, 1 / 60);
    expect(e.current).toBe(24);
  });
  it('range is 4 m at tier 1, +2 m a tier', () => {
    expect([1, 2, 3].map(t => rangeFor(n, t))).toEqual([4, 6, 8]);
  });
});
