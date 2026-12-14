// Vitest: the stairs as a slope between floors (src/game/stairs.ts, data/house.json stairs).
import { describe, expect, it } from 'vitest';
import house from '../../data/house.json';
import { rectMinus, stairFloor, stairHeight, stairProgress, stairwell, type Flight } from '../../src/game/stairs';

const s = house.stairs as Flight;

describe('stairs', () => {
  it('measures progress up the flight and nothing beside it', () => {
    expect(stairProgress(s, 0.55, 9.6)).toBeCloseTo(0);
    expect(stairProgress(s, 0.55, 8.0)).toBeCloseTo(0.5);
    expect(stairProgress(s, 0.55, 6.4)).toBeCloseTo(1);
    expect(stairProgress(s, 2, 8)).toBeNull();
    expect(stairProgress(s, 0.55, 9.9)).toBeNull();
  });
  it('rises in whole treads, a full floor at the top', () => {
    expect(stairHeight(s, 0, 3)).toBe(0);
    expect(stairHeight(s, 0.01, 3)).toBeCloseTo(3 / 12);
    expect(stairHeight(s, 1, 3)).toBe(3);
  });
  it('counts the upper floor from halfway up', () => {
    expect(stairFloor(0.49)).toBe(0);
    expect(stairFloor(0.5)).toBe(1);
  });
  it('leaves the stairwell open except the top tread', () => {
    const [x, z, w, d] = stairwell(s);
    expect([x, w]).toEqual([0.1, 0.9].map(v => expect.closeTo(v)));
    expect(z).toBeCloseTo(6.4 + 3.2 / 12);
    expect(z + d).toBeCloseTo(9.6);
  });
  it('cuts a hole out of a floor slab, the pieces covering the rest exactly', () => {
    const pieces = rectMinus([0, 6, 12, 4], [0.1, 6.67, 0.9, 2.93]);
    const area = pieces.reduce((a, [, , w, d]) => a + w * d, 0);
    expect(area).toBeCloseTo(48 - 0.9 * 2.93);
    expect(rectMinus([0, 0, 6, 6], [0.1, 6.67, 0.9, 2.93])).toEqual([[0, 0, 6, 6]]);
  });
});
