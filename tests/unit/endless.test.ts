import { describe, expect, it } from 'vitest';
import { afterNight, endlessNight, newRun, runOrder, type BaseContract, type EndlessTuning } from '../../src/game/endless';
import tuning from '../../data/endless.json';

const contracts = Object.values(import.meta.glob<BaseContract>('../../data/contracts/*.json', { eager: true, import: 'default' }));
const tune = tuning as EndlessTuning;
const SEED = 12345;

describe('endless mode', () => {
  it('uses every campaign house once before any repeats', () => {
    const ids = Array.from({ length: contracts.length }, (_, i) => endlessNight(contracts, i + 1, SEED, tune).base);
    expect(new Set(ids).size).toBe(contracts.length);
    const lap2 = Array.from({ length: contracts.length }, (_, i) => endlessNight(contracts, contracts.length + i + 1, SEED, tune).base);
    expect(new Set(lap2).size).toBe(contracts.length);
    expect(lap2[0]).not.toBe(ids[ids.length - 1]);
  });

  it('starts in act one houses and works up to act three', () => {
    const act = (n: number): number => (contracts.find(c => c.id === endlessNight(contracts, n, SEED, tune).base) as { act?: number }).act ?? 1;
    const acts = Array.from({ length: contracts.length }, (_, i) => act(i + 1));
    expect(acts).toEqual([...acts].sort((a, b) => a - b));
    expect(acts[0]).toBe(1);
  });

  it('is the same night for the same seed, and a different order for another seed', () => {
    expect(endlessNight(contracts, 5, SEED, tune)).toEqual(endlessNight(contracts, 5, SEED, tune));
    expect(runOrder(contracts, SEED).map(c => c.id)).not.toEqual(runOrder(contracts, SEED + 1).map(c => c.id));
  });

  it('keeps the house and household of the contract it borrows', () => {
    const n = endlessNight(contracts, 2, SEED, tune), base = contracts.find(c => c.id === n.base)!;
    expect(n.house).toBe(base.house);
    expect(n.victims ?? n.victim).toEqual(base.victims ?? base.victim);
    expect(n.id).toBe('endless-2');
    expect(n.next).toBe('endless-3');
  });

  it('leaves the tutorial and the campaign letters behind', () => {
    for (let n = 1; n <= contracts.length; n++) {
      const night = endlessNight(contracts, n, SEED, tune) as unknown as Record<string, unknown>;
      expect(night.tutorial ?? night.letter ?? night.epilogue).toBeUndefined();
    }
  });

  it('gets harder each night: resolve, pay and threats rise', () => {
    const one = endlessNight(contracts, 1, SEED, tune), ten = endlessNight(contracts, 10, SEED, tune);
    expect(one.resolveMult).toBe(1);
    expect(ten.resolveMult).toBeGreaterThan(1);
    expect(endlessNight(contracts, 99, SEED, tune).resolveMult).toBe(tune.resolveMax);
    const base10 = contracts.find(c => c.id === ten.base)!;
    expect(ten.basePay).toBeGreaterThan(base10.basePay);
    expect(ten.arrive?.hunter).toBeLessThanOrEqual(tune.hunterHour);
    expect(ten.arrive?.priest).toBeDefined();
    expect(endlessNight(contracts, 99, SEED, tune).arrive?.hunter).toBeGreaterThanOrEqual(Math.min(tune.hunterEarliest, ...contracts.map(c => c.arrive?.hunter ?? Infinity)));
  });

  it('brings no threats on the first nights unless the house had them anyway', () => {
    for (const n of [1, 2]) {
      const night = endlessNight(contracts, n, SEED, tune), base = contracts.find(c => c.id === night.base)!;
      expect(night.arrive?.hunter).toBe(base.arrive?.hunter);
    }
  });

  it('raises a use cap as clients toughen, so a late audit can still be won', () => {
    const nights = Array.from({ length: 40 }, (_, i) => endlessNight(contracts, i + 1, SEED, tune));
    for (const n of nights) if (n.twist?.maxUses !== undefined) {
      const own = (contracts.find(c => c.id === n.base)?.twist as { maxUses?: number } | undefined)?.maxUses ?? tune.twists.find(t => t.label && n.twist!.label.startsWith(t.label))?.maxUses;
      expect(n.twist.maxUses).toBe(Math.ceil(own! * n.resolveMult));
    }
    const audit = nights.find(n => n.base === '12_the_audit' && n.resolveMult > 1)!;
    expect(audit.twist!.maxUses).toBeGreaterThan(2);
    expect(audit.twist!.label).toContain(`raised to ${audit.twist!.maxUses}`);
  });

  it('banks a win and ends the run on a loss, keeping the best', () => {
    let run = newRun(SEED);
    run = afterNight(run, true, 900);
    run = afterNight(run, true, 1100);
    expect(run).toMatchObject({ night: 3, score: 2000, over: false });
    run = afterNight(run, false, 0);
    expect(run).toMatchObject({ over: true, best: 2000, bestNights: 2 });
    expect(afterNight(run, true, 500)).toBe(run);
    expect(newRun(1, run)).toMatchObject({ night: 1, score: 0, best: 2000, bestNights: 2, over: false });
  });
});
