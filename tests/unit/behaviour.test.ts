// Vitest: behaviour scripts (data/behaviours.json, src/game/behaviour.ts).
import { describe, expect, it } from 'vitest';
import data from '../../data/behaviours.json';
import { expand, mindset, missing, pickScript, type BehaviourData, type Mindset, type Situation } from '../../src/game/behaviour';

const d = data as unknown as BehaviourData;
const tiny: BehaviourData = {
  worried_at: 20, terrified_at: 60, suspicious_at: 40, idle_every: 10, idle_chance: 0.5, creep_pace: 0.5,
  scripts: {
    a: { mind: ['normal'], on: ['scare'], weight: 3, steps: [{ say: 'a' }, { call: 'c' }] },
    b: { mind: ['normal'], on: ['scare'], weight: 1, steps: [{ say: 'b' }, { pick: ['c', 'e'] }] },
    c: { mind: [], on: [], steps: [{ wait: 1 }] },
    e: { mind: [], on: [], steps: [{ say: 'e' }] },
    loop: { mind: [], on: [], steps: [{ say: 'again' }, { call: 'loop' }] },
  },
};

describe('mindset', () => {
  it('goes normal, worried, terrified by Fright', () => {
    expect(mindset(d, 0)).toBe('normal');
    expect(mindset(d, d.worried_at)).toBe('worried');
    expect(mindset(d, d.terrified_at)).toBe('terrified');
  });
  it('makes an unconvinced sceptic suspicious, until terrified', () => {
    expect(mindset(d, d.worried_at, { sceptic: true })).toBe('suspicious');
    expect(mindset(d, d.terrified_at, { sceptic: true })).toBe('terrified');
  });
  it('makes a calm victim suspicious when house Suspicion is high, but not a worried one', () => {
    expect(mindset(d, 0, { suspicion: d.suspicious_at })).toBe('suspicious');
    expect(mindset(d, d.worried_at, { suspicion: d.suspicious_at })).toBe('worried');
  });
});

describe('pickScript', () => {
  it('chooses by weight among scripts that fit', () => {
    expect(pickScript(tiny, 'normal', 'scare', 0)).toBe('a');
    expect(pickScript(tiny, 'normal', 'scare', 0.74)).toBe('a');
    expect(pickScript(tiny, 'normal', 'scare', 0.76)).toBe('b');
  });
  it('returns null when nothing fits', () => {
    expect(pickScript(tiny, 'terrified', 'idle', 0.5)).toBeNull();
  });
});

describe('expand', () => {
  it('replaces calls and picks with their steps', () => {
    expect(expand(tiny, 'a', () => 0)).toEqual([{ say: 'a' }, { wait: 1 }]);
    expect(expand(tiny, 'b', () => 0.9)).toEqual([{ say: 'b' }, { say: 'e' }]);
  });
  it('stops a script that calls itself', () => {
    expect(expand(tiny, 'loop', () => 0).length).toBe(7);
  });
});

describe('the game\'s scripts', () => {
  it('call and pick only scripts that exist', () => {
    expect(missing(d)).toEqual([]);
  });
  it('have a scare reaction for every mindset, and recover and idle scripts', () => {
    const minds: Mindset[] = ['normal', 'worried', 'terrified', 'suspicious'];
    for (const m of minds) for (const on of ['scare', 'idle', 'recover'] as Situation[]) {
      expect(pickScript(d, m, on, 0.5), `${m} ${on}`).not.toBeNull();
    }
  });
  it('send a terrified victim running from the room', () => {
    const name = pickScript(d, 'terrified', 'scare', 0)!;
    const steps = expand(d, name, () => 0);
    expect(steps).toContainEqual({ avoid: true });
    expect(steps).toContainEqual({ go: 'away', pace: 'run' });
  });
});
