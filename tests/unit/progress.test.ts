// Vitest: campaign progress and settings (Milestone 8).
import { describe, expect, it } from 'vitest';
import settings from '../../data/settings.json';
import { nextContract, readSettings, starTotal, unlocked, type ContractInfo, type Settings } from '../../src/game/progress';

const make = (n: number): ContractInfo[] => Array.from({ length: n }, (_, i) => ({ id: `c${i + 1}`, number: i + 1, title: `C${i + 1}`, next: i + 1 < n ? `c${i + 2}` : null }));
const cs = make(3);
const defaults = settings.defaults as Settings;

describe('campaign progress', () => {
  it('opens the first contract, and each one after the last is completed', () => {
    expect(cs.map(c => unlocked(cs, {}, c.id))).toEqual([true, false, false]);
    expect(cs.map(c => unlocked(cs, { c1: 1 }, c.id))).toEqual([true, true, false]);
  });
  it('Continue goes to the first open contract not yet done, else the last', () => {
    expect(nextContract(cs, {}).id).toBe('c1');
    expect(nextContract(cs, { c1: 2 }).id).toBe('c2');
    expect(nextContract(cs, { c1: 2, c2: 1, c3: 3 }).id).toBe('c3');
  });
  it('counts stars out of three per contract', () => {
    expect(starTotal(cs, { c1: 2, c3: 3 })).toEqual({ got: 5, of: 9 });
  });
});

describe('settings', () => {
  it('fall back to the defaults for anything missing or wrong', () => {
    expect(readSettings(defaults, null)).toEqual(defaults);
    expect(readSettings(defaults, { volume: 'loud', quality: 'ultra', ambient: false })).toEqual({ ...defaults, ambient: false });
  });
  it('keep volume between 0 and 1', () => {
    expect(readSettings(defaults, { volume: 3 }).volume).toBe(1);
    expect(readSettings(defaults, { volume: -1 }).volume).toBe(0);
  });
  it('keep the mixer levels between 0 and 1 and the subtitle size to a known one', () => {
    const s = readSettings(defaults, { voice: 2, effects: -0.5, ambience: 0.3, subtitles: false, subtitleSize: 'huge' });
    expect([s.voice, s.effects, s.ambience, s.subtitles, s.subtitleSize]).toEqual([1, 0, 0.3, false, defaults.subtitleSize]);
    expect(readSettings(defaults, { subtitleSize: 'large' }).subtitleSize).toBe('large');
  });
});
