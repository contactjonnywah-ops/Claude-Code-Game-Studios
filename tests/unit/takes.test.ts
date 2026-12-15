import { describe, it, expect } from 'vitest';
import { nextTake } from '../../src/audio';

const TAKES = ['voice/scream-low', 'voice/scream-low-2', 'voice/scream-low-3'];

describe('nextTake', () => {
  it('never plays the same take twice running when there is another', () => {
    for (const r of [0, 0.3, 0.6, 0.99]) {
      expect(nextTake(TAKES, 'voice/scream-low-2', r)).not.toBe('voice/scream-low-2');
    }
  });
  it('reaches every other take across the random range', () => {
    const seen = new Set([0, 0.5, 0.99].map(r => nextTake(TAKES, TAKES[0], r)));
    expect(seen).toEqual(new Set(TAKES.slice(1)));
  });
  it('repeats a lone take', () => {
    expect(nextTake([TAKES[0]], TAKES[0], 0.5)).toBe(TAKES[0]);
  });
});
