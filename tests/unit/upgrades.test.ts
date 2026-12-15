// Vitest: soul-credit upgrades (design/game-brief.md, "Scoring and rewards").
import { describe, expect, it } from 'vitest';
import data from '../../data/upgrades.json';
import { buy, effectsOf, newWallet, priceOf, type Upgrades } from '../../src/game/upgrades';

const ups = data as Upgrades;
const thrift = ups.upgrades.find(u => u.id === 'thrift')!;

describe('upgrades', () => {
  it('buying a level spends its price and the next level costs more', () => {
    const w = buy(ups, newWallet(thrift.prices[0]), 'thrift')!;
    expect(w.credits).toBe(0);
    expect(w.levels.thrift).toBe(1);
    expect(priceOf(thrift, w)).toBe(thrift.prices[1]);
  });
  it('refuses without enough credits, and once maxed', () => {
    expect(buy(ups, newWallet(thrift.prices[0] - 1), 'thrift')).toBeNull();
    const maxed = { ...newWallet(1e6), levels: { thrift: thrift.prices.length } };
    expect(priceOf(thrift, maxed)).toBeNull();
    expect(buy(ups, maxed, 'thrift')).toBeNull();
  });
  it('levels stack into cost, range and starting energy', () => {
    const w = { ...newWallet(), levels: { thrift: 2, reach: 1, reserve: 3 } };
    const e = effectsOf(ups, w);
    expect(e.costMult).toBeCloseTo(1 - 2 * thrift.costCut!);
    expect(e.rangeBonus).toBe(ups.upgrades.find(u => u.id === 'reach')!.rangeBonus);
    expect(e.energyBonus).toBe(3 * ups.upgrades.find(u => u.id === 'reserve')!.energyBonus!);
  });
  it('an outfit is bought once and worn straight away', () => {
    const w = buy(ups, newWallet(1000), 'ember')!;
    expect(w.wearing).toBe('ember');
    expect(buy(ups, w, 'ember')).toBeNull();
  });
});

describe('big powers bought outright (Jonny, 2026-12-15)', () => {
  it('owning a licence frees that ability from its tier; not owning it does not', () => {
    const data = { upgrades: [{ id: 'own_nightmare', name: 'Nightmare licence', text: '', prices: [1500], unlocks: 'nightmare' }], outfits: [] };
    const none = newWallet(2000);
    expect(effectsOf(data, none).unlocked).toEqual([]);
    const bought = buy(data, none, 'own_nightmare')!;
    expect(bought.credits).toBe(500);
    expect(effectsOf(data, bought).unlocked).toEqual(['nightmare']);
    expect(buy(data, bought, 'own_nightmare')).toBeNull(); // one level only
  });
});
