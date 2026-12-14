// Vitest: the fear meter and scare formula (design/game-brief.md, "Scare value").
import { describe, expect, it } from 'vitest';
import abilities from '../../data/abilities.json';
import config from '../../data/config.json';
import traitsData from '../../data/traits.json';
import { applyScare, decayFear, fearState, newMind, resolveScare, type Ability, type Trait } from '../../src/game/fear';

const traits = traitsData as unknown as Record<string, Trait>;

const tun = {
  comboWindow: config.comboWindow.value, comboStep: config.comboStep.value, comboMax: config.comboMax.value,
  stateBonus: config.stateBonus.value, decayPerSecond: config.fearDecayPerSecond.value, decayDelay: config.fearDecayDelay.value,
  fearMatch: config.fearMatch.value, flightMargin: config.flightMargin.value, flightScale: config.flightScale.value, flightDecayPerSecond: config.flightDecayPerSecond.value,
  // Pacing off here, so the formula's other parts can be checked alone; 'pacing' below turns it on.
  settle: config.scareSettleSeconds.value, rushDamp: 0, rushFlight: 0, timingBonus: 0, quietBoost: 0, quietRamp: config.flightQuietRamp.value,
};
/** The game's own tuning, pacing included. */
const paced = { ...tun, rushDamp: config.rushDamp.value, rushFlight: config.rushFlight.value, timingBonus: config.timingBonus.value, quietBoost: config.flightQuietBoost.value };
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

describe('Milestone 4: phobias, traits and Flight', () => {
  const levitate = { ...nudge, id: 'levitate', types: ['sight' as const], baseFear: 60, tier: 3 };
  it('a phobia doubles the scare: the ability\'s own (flicker: the dark) or its object\'s (a doll)', () => {
    const v = { ...plain, phobias: ['the_dark', 'dolls'] };
    expect(resolveScare(newMind(), flicker, 'f', 0, v, tun).gain).toBe(flicker.baseFear * tun.fearMatch);
    expect(resolveScare(newMind(), flicker, 'f', 0, v, tun).matched).toBe('the_dark');
    expect(resolveScare(newMind(), nudge, 'n', 0, { ...v, phobia: 'dolls' }, tun).gain).toBe(nudge.baseFear * tun.fearMatch);
    expect(resolveScare(newMind(), nudge, 'n', 0, v, tun).gain).toBe(nudge.baseFear);
  });
  it('deaf ignores Sound; blind ignores Sight but feels the rest more', () => {
    expect(resolveScare(newMind(), knock, 'k', 0, { ...plain, traits: [traits.deaf] }, tun).gain).toBe(0);
    expect(resolveScare(newMind(), flicker, 'f', 0, { ...plain, traits: [traits.blind] }, tun).gain).toBe(0);
    expect(resolveScare(newMind(), knock, 'k', 0, { ...plain, traits: [traits.blind] }, tun).gain).toBe(knock.baseFear * 1.25);
  });
  it('a sceptic takes half until they witness tier 3, then one and a half', () => {
    const m = newMind(), v = { ...plain, traits: [traits.sceptic] };
    expect(resolveScare(m, knock, 'k', 0, v, tun).traitMult).toBe(0.5);
    applyScare(m, levitate, 'l', 0, resolveScare(m, levitate, 'l', 0, v, tun));
    expect(resolveScare(m, knock, 'k', 100, v, tun).traitMult).toBe(1.5);
  });
  it('a heavy sleeper is woken only by Touch', () => {
    const m = { ...newMind(), asleep: true }, v = { ...plain, traits: [traits.heavy_sleeper] };
    const r = resolveScare(m, knock, 'k', 0, v, tun);
    expect(r.gain).toBe(0);
    expect(r.slept).toBe(true);
    expect(resolveScare(m, { ...knock, types: ['touch'] }, 't', 0, v, tun).woke).toBe(true);
  });
  it('small scares add no Flight; a scare far beyond the state adds the excess, double for a scaredy-cat', () => {
    expect(resolveScare(newMind(), knock, 'k', 0, plain, tun).flight).toBe(0);
    const excess = levitate.baseFear - (0 + tun.flightMargin);
    expect(resolveScare(newMind(), levitate, 'l', 0, plain, tun).flight).toBe(excess * tun.flightScale);
    const scaredy = resolveScare(newMind(), levitate, 'l', 0, { ...plain, traits: [traits.scaredy_cat] }, tun);
    expect(scaredy.flight).toBe((levitate.baseFear * 1.5 - tun.flightMargin) * tun.flightScale * 2);
    // Already Terrified (60+), the same scare is within what they can handle.
    expect(resolveScare({ ...newMind(), fear: 65 }, levitate, 'l', 0, plain, tun).flight).toBe(0);
  });
  it('Flight drains over time', () => {
    const m = { ...newMind(), flight: 10 };
    decayFear(m, 0, 4, tun);
    expect(m.flight).toBeCloseTo(10 - 4 * tun.flightDecayPerSecond, 9);
  });
});

describe('Nightmare (tier 5)', () => {
  const nightmare = byId('nightmare');
  it('reaches even a heavy sleeper and leaves them Petrified', () => {
    const m = { ...newMind(), asleep: true }, v = { ...plain, traits: [traits.heavy_sleeper] };
    const r = resolveScare(m, nightmare, 'nightmare', 0, v, tun);
    expect(r.slept).toBe(false);
    applyScare(m, nightmare, 'nightmare', 0, r);
    expect(m.asleep).toBe(false);
    expect(fearState(m.fear)).toBe('Petrified');
  });
  it('does not lower fear that is already higher', () => {
    const m = { ...newMind(), asleep: true, fear: 90 };
    applyScare(m, nightmare, 'nightmare', 0, resolveScare(m, nightmare, 'nightmare', 0, plain, tun));
    expect(m.fear).toBeGreaterThan(90);
  });
});

describe('pacing (timing and finesse, not spamming)', () => {
  const settled = (t: number) => ({ ...newMind(), lastScareAt: t });
  it('rewards a scare that waits for the victim to settle', () => {
    const r = resolveScare(settled(0), knock, 'k', paced.settle, plain, paced);
    expect(r.rush).toBe(0);
    expect(r.gain).toBeCloseTo(knock.baseFear * (1 + paced.timingBonus), 9);
  });
  it('a scare straight after another frightens less and sends Flight up faster than Fright', () => {
    const r = resolveScare(settled(10), knock, 'k', 10, plain, paced);
    expect(r.rush).toBe(1);
    expect(r.gain).toBeCloseTo(knock.baseFear * (1 - paced.rushDamp), 9);
    expect(r.flight).toBeGreaterThan(r.gain);
  });
  it('half way through settling, half the rush', () => {
    expect(resolveScare(settled(0), knock, 'k', paced.settle / 2, plain, paced).rush).toBeCloseTo(0.5, 9);
  });
  it('a chained scare (a thrown thing landing) has no pacing of its own', () => {
    const r = resolveScare(settled(10), knock, 'k', 10, { ...plain, chained: true }, paced);
    expect(r.rush).toBe(0);
    expect(r.timing).toBe(1);
    expect(r.flight).toBe(0);
  });
  it('Flight drains faster the longer it is quiet; Fright barely moves', () => {
    const fresh = { ...newMind(), fear: 50, flight: 50, lastScareAt: 0 };
    decayFear(fresh, 0, 1, paced);
    const quiet = { ...newMind(), fear: 50, flight: 50, lastScareAt: 0 };
    decayFear(quiet, paced.quietRamp, 1, paced);
    expect(50 - quiet.flight).toBeCloseTo((50 - fresh.flight) * (1 + paced.quietBoost), 9);
    expect(50 - quiet.flight).toBeGreaterThan(50 - quiet.fear);
  });
});
