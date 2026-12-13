// Vitest: the fear meter and scare formula (design/game-brief.md, "Scare value").
import { describe, expect, it } from 'vitest';
import abilities from '../../data/abilities.json';
import config from '../../data/config.json';
import { applyScare, decayFear, fearState, newMind, resolveScare, type Ability } from '../../src/game/fear';

const tun = {
  comboWindow: config.comboWindow.value, comboStep: config.comboStep.value, comboMax: config.comboMax.value,
  stateBonus: config.stateBonus.value, decayPerSecond: config.fearDecayPerSecond.value, decayDelay: config.fearDecayDelay.value,
};
const byId = (id: string): Ability => (abilities as Ability[]).find(a => a.id === id)!;
const knock = byId('knock'), flicker = byId('flicker'), nudge = byId('nudge');
const plain = { resolve: 1, typeModifiers: {}, alone: false, dark: false };

describe('fearState', () => {
  it('follows the brief\'s bands', () => {
    expect([0, 19, 20, 39, 40, 60, 80, 99.9, 100].map(fearState))
      .toEqual(['Calm', 'Calm', 'Uneasy', 'Uneasy', 'Scared', 'Terrified', 'Petrified', 'Petrified', 'Dead']);
  });
});

describe('resolveScare', () => {
  it('a first scare on a plain victim gives its base fear', () => {
    expect(resolveScare(newMind(), knock, 'knock:Hall', 0, plain, tun).gain).toBe(knock.baseFear);
  });
  it('halves each repeat of the same scare, but not a different target', () => {
    const m = newMind();
    applyScare(m, knock, 'knock:Hall', 0, resolveScare(m, knock, 'knock:Hall', 0, plain, tun));
    expect(resolveScare(m, knock, 'knock:Hall', 100, plain, tun).freshness).toBe(0.5);
    expect(resolveScare(m, knock, 'knock:Kitchen', 100, plain, tun).freshness).toBe(1);
  });
  it('combos a different type within the window, capped', () => {
    const m = newMind();
    applyScare(m, knock, 'k', 0, resolveScare(m, knock, 'k', 0, plain, tun)); // sound
    expect(resolveScare(m, flicker, 'f', 5, plain, tun).combo).toBe(1 + tun.comboStep); // sight after sound
    expect(resolveScare(m, flicker, 'f', 5 + tun.comboWindow, plain, tun).combo).toBe(1); // too late
    expect(resolveScare(m, knock, 'k2', 5, plain, tun).combo).toBe(1); // same type is no combo
    m.recent.push(...['touch', 'smell', 'temperature', 'illusion'].map(ty => ({ types: [ty as 'touch'], t: 4 })));
    expect(resolveScare(m, flicker, 'f', 5, plain, tun).combo).toBe(tun.comboMax);
  });
  it('alone, dark or just woken take the state bonus once, not stacked', () => {
    expect(resolveScare(newMind(), knock, 'k', 0, { ...plain, alone: true, dark: true }, tun).stateMod).toBe(tun.stateBonus);
  });
  it('a sleeper ignores Sight, and Sound wakes them with the bonus', () => {
    const m = { ...newMind(), asleep: true };
    expect(resolveScare(m, flicker, 'f', 0, plain, tun).gain).toBe(0);
    const r = resolveScare(m, knock, 'k', 0, plain, tun);
    expect(r.woke).toBe(true);
    expect(r.gain).toBe(knock.baseFear * tun.stateBonus);
    applyScare(m, knock, 'k', 0, r);
    expect(m.asleep).toBe(false);
  });
  it('divides by resolve and uses the best type modifier', () => {
    expect(resolveScare(newMind(), nudge, 'n', 0, { ...plain, resolve: 2 }, tun).gain).toBe(nudge.baseFear / 2);
    expect(resolveScare(newMind(), knock, 'k', 0, { ...plain, typeModifiers: { sound: 0 } }, tun).gain).toBe(0);
  });
});

describe('applyScare and decayFear', () => {
  it('caps fear at 100', () => {
    const m = { ...newMind(), fear: 98 };
    applyScare(m, knock, 'k', 0, resolveScare(m, knock, 'k', 0, plain, tun));
    expect(m.fear).toBe(100);
  });
  it('an unperceived scare changes nothing', () => {
    const m = { ...newMind(), asleep: true };
    applyScare(m, flicker, 'f', 0, resolveScare(m, flicker, 'f', 0, plain, tun));
    expect(m.uses).toEqual({});
    expect(m.fear).toBe(0);
  });
  it('decays only after the delay, never below 0, never once dead', () => {
    const m = { ...newMind(), fear: 10, lastScareAt: 0 };
    decayFear(m, tun.decayDelay - 0.1, 1, tun);
    expect(m.fear).toBe(10);
    decayFear(m, tun.decayDelay, 1, tun);
    expect(m.fear).toBeCloseTo(10 - tun.decayPerSecond, 9);
    decayFear(m, 1000, 1000, tun);
    expect(m.fear).toBe(0);
    const dead = { ...newMind(), fear: 100 };
    decayFear(dead, 1000, 10, tun);
    expect(dead.fear).toBe(100);
  });
});
