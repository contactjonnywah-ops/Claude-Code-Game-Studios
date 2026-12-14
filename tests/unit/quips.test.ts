import { describe, expect, it } from 'vitest';
import data from '../../data/mortimer.json';
import { Quips, type MortimerData } from '../../src/game/quips';

/** A fixed sequence of "random" numbers, repeating. */
const seq = (...xs: number[]): (() => number) => { let i = 0; return () => xs[i++ % xs.length]; };
const d = data as MortimerData;

describe('Mortimer quips', () => {
  it('urgent events always speak, with the victim named', () => {
    const q = new Quips(d, seq(0.99));
    expect(q.happen('start', 0, 'Gerald')).not.toBeNull();
    expect(q.happen('dead', 1, 'Gerald')).toMatch(/./);
    expect(q.now(1)).not.toContain('{name}');
  });

  it('ordinary events keep quiet within the gap since he last spoke', () => {
    const q = new Quips(d, seq(0));
    expect(q.happen('timed', 0)).not.toBeNull();
    expect(q.happen('timed', d.gap - 1)).toBeNull();
    expect(q.happen('timed', d.gap + 1)).not.toBeNull();
  });

  it('ordinary events speak only some of the time', () => {
    const q = new Quips(d, seq(0.99));
    expect(q.happen('timed', 100)).toBeNull();
  });

  it('does not repeat a line until every line for the event has been said', () => {
    const q = new Quips(d, seq(0.1, 0.7, 0.4, 0.9));
    const n = d.lines.phobia.length;
    const said = Array.from({ length: n }, () => q.pick('phobia'));
    expect(new Set(said).size).toBe(n);
  });

  it('a line stays up for show seconds', () => {
    const q = new Quips(d, seq(0));
    q.happen('priest', 10);
    expect(q.now(10 + d.show - 0.1)).not.toBeNull();
    expect(q.now(10 + d.show + 0.1)).toBeNull();
  });

  it('has lines for every urgent event and every memo outcome', () => {
    for (const e of d.urgent) expect(d.lines[e]?.length, e).toBeGreaterThan(0);
    for (const k of ['won', 'daybreak', 'fled', 'exorcised', 'trapped']) expect(d.memo[k]?.length, k).toBeGreaterThan(0);
  });
});
