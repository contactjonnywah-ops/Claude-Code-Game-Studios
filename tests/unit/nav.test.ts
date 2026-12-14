// Vitest: walking paths around walls and furniture (src/game/nav.ts).
import { describe, expect, it } from 'vitest';
import { blockBox, blockSegment, clearLine, findPath, grid, isBlocked, type Grid, type Pt } from '../../src/game/nav';

const CELL = 0.2, PAD = 0.25;
/** A 10 × 6 m room. */
const room = (): Grid => grid(0, 0, 10, 6, CELL);
/** True when every leg of the walk keeps clear of blocked cells. */
const walkable = (g: Grid, from: Pt, path: Pt[]): boolean => path.every((p, i) => clearLine(g, i ? path[i - 1] : from, p) || i === 0 || i === path.length - 1);

describe('findPath', () => {
  it('goes straight across an empty room', () => {
    expect(findPath(room(), { x: 1, z: 3 }, { x: 9, z: 3 })).toEqual([{ x: 9, z: 3 }]);
  });
  it('walks round a table in the way, never through it', () => {
    const g = room();
    blockBox(g, 4, 2, 6, 4, PAD);
    const from = { x: 1, z: 3 }, to = { x: 9, z: 3 };
    const path = findPath(g, from, to)!;
    expect(path.length).toBeGreaterThan(1);
    expect(path[path.length - 1]).toEqual(to);
    expect(walkable(g, from, path)).toBe(true);
    expect(path.some(p => p.z < 2 - PAD || p.z > 4 + PAD)).toBe(true);
  });
  it('goes through the gap in a wall (a doorway)', () => {
    const g = room();
    blockSegment(g, { x: 5, z: 0 }, { x: 5, z: 2.5 }, PAD);
    blockSegment(g, { x: 5, z: 3.5 }, { x: 5, z: 6 }, PAD);
    const path = findPath(g, { x: 2, z: 1 }, { x: 8, z: 1 })!;
    expect(path).not.toBeNull();
    expect(path.some(p => Math.abs(p.z - 3) < 0.6)).toBe(true);
  });
  it('gets up from inside the table zone (a seat at the table) by the nearest free spot first', () => {
    const g = room();
    blockBox(g, 4, 2, 6, 4, PAD);
    const seat = { x: 5, z: 4.1 };
    expect(isBlocked(g, seat)).toBe(true);
    const path = findPath(g, seat, { x: 5, z: 5.5 })!;
    expect(isBlocked(g, path[0])).toBe(false);
    expect(path[path.length - 1]).toEqual({ x: 5, z: 5.5 });
  });
  it('ends at a seat inside the table zone, stepping in from the nearest free spot', () => {
    const g = room();
    blockBox(g, 4, 2, 6, 4, PAD);
    const seat = { x: 5, z: 4.1 }, path = findPath(g, { x: 1, z: 5.5 }, seat)!;
    expect(path[path.length - 1]).toEqual(seat);
    expect(isBlocked(g, path[path.length - 2])).toBe(false);
  });
  it('returns null when a wall shuts the way completely', () => {
    const g = room();
    blockSegment(g, { x: 5, z: 0 }, { x: 5, z: 6 }, PAD);
    expect(findPath(g, { x: 2, z: 3 }, { x: 8, z: 3 })).toBeNull();
  });
});
