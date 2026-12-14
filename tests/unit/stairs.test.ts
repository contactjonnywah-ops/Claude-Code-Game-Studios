// Vitest: the stairs as a slope between floors (src/game/stairs.ts, data/house.json stairs).
import { describe, expect, it } from 'vitest';
import house from '../../data/house.json';
import { flightsOf, onStairs, rectMinus, rectMinusAll, stairFloor, stairHeight, stairProgress, stairwell, wellsOn, type Flight } from '../../src/game/stairs';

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

describe('several flights (a tower)', () => {
  const up0: Flight = { from: [0.5, 4], to: [0.5, 0.8], width: 0.9, steps: 12 };
  const up1: Flight = { from: [4.5, 0.8], to: [4.5, 4], width: 0.9, steps: 12, floor: 1 };
  const up2: Flight = { from: [0.5, 4], to: [0.5, 0.8], width: 0.9, steps: 12, floor: 2 };
  const all = [up0, up1, up2];
  it('lists none, one or many', () => {
    expect(flightsOf(undefined)).toEqual([]);
    expect(flightsOf(up0)).toEqual([up0]);
    expect(flightsOf(all)).toHaveLength(3);
  });
  it('finds the flight for the floor you are on, even where flights stack', () => {
    expect(onStairs(all, 0.5, 2.4, 0)?.flight).toBe(up0);
    expect(onStairs(all, 0.5, 2.4, 1)?.flight).toBe(up0); // coming down from floor 1
    expect(onStairs(all, 0.5, 2.4, 2)?.flight).toBe(up2); // same spot, two storeys up
    expect(onStairs(all, 4.5, 2.4, 2)?.flight).toBe(up1);
    expect(onStairs(all, 2.5, 2.4, 1)).toBeNull();
  });
  it('counts height and floor from the flight’s own storey', () => {
    expect(stairHeight(up2, 1, 3)).toBe(9);
    expect(stairFloor(0.6, up1)).toBe(2);
    expect(stairFloor(0.4, up1)).toBe(1);
  });
  it('cuts each floor’s stairwells from the flights coming up through it', () => {
    expect(wellsOn(all, 0)).toHaveLength(0);
    expect(wellsOn(all, 2)).toEqual([stairwell(up1)]);
    expect(rectMinusAll([0, 0, 5, 5], wellsOn(all, 1)).reduce((a, r) => a + r[2] * r[3], 0)).toBeCloseTo(25 - stairwell(up0)[2] * stairwell(up0)[3]);
  });
});
