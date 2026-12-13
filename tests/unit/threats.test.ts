// Vitest: Suspicion calls, the exorcism bar and the spirit trap mini-game.
import { describe, expect, it } from 'vitest';
import threats from '../../data/threats.json';
import { callsFor, exorcism, mash, within, type ThreatRules } from '../../src/game/threats';

const rules = threats as ThreatRules;

describe('callsFor', () => {
  it('a devout household calls the priest at 40, anyone at 80', () => {
    expect(callsFor(rules, 39, 41, true)).toEqual(['priest']);
    expect(callsFor(rules, 39, 41, false)).toEqual([]);
    expect(callsFor(rules, 79, 80, false)).toEqual(['priest']);
  });
  it('a ghost hunter at 60, once', () => {
    expect(callsFor(rules, 55, 65, false)).toEqual(['hunter']);
    expect(callsFor(rules, 65, 70, false)).toEqual([]);
  });
  it('a big jump can call both', () => {
    expect(callsFor(rules, 30, 90, false)).toEqual(['priest', 'hunter']);
  });
});

describe('exorcism', () => {
  it('fills in range, drains out of range, stays 0..100', () => {
    expect(exorcism(rules, 0, true, 1)).toBe(rules.priest.exorcismPerSecond);
    expect(exorcism(rules, 10, false, 1)).toBe(10 - rules.priest.exorcismDrainPerSecond);
    expect(exorcism(rules, 1, false, 10)).toBe(0);
    expect(exorcism(rules, 99, true, 10)).toBe(100);
  });
  it('range needs the same floor', () => {
    expect(within({ x: 0, z: 0, floor: 0 }, { x: 1, z: 0, floor: 0 }, 2)).toBe(true);
    expect(within({ x: 0, z: 0, floor: 0 }, { x: 1, z: 0, floor: 1 }, 2)).toBe(false);
  });
});

describe('mash', () => {
  it('enough presses in time escapes; otherwise caught when time runs out', () => {
    expect(mash(rules, rules.hunter.mashNeeded, 1)).toBe('escaped');
    expect(mash(rules, 3, 1)).toBe('struggling');
    expect(mash(rules, 3, rules.hunter.mashSeconds)).toBe('caught');
  });
});
