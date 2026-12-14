// Plans walking paths within a floor around walls, the stairwell and solid furniture where it stands
// now (game/nav.ts does the searching). Walls and stairs are fixed, so each floor's grid of them is
// built once; furniture is added afresh for every route because physics can shove it about.

import { copyGrid, findPath, grid, blockBox, blockSegment, isBlocked, nearestFree, type Grid, type Pt } from './game/nav';
import { baseOf, flightsOf, stairwell } from './game/stairs';
import type { HouseData } from './world';

/** Grid size and elbow room, from data/physics.json `nav`. */
export interface NavTuning { cell: number; wall_pad: number; furniture_pad: number; stair_foot: number }

export class Pathfinder {
  private floors: Grid[] = [];

  /** boxes(y): solid furniture on floor height y as [minX, minZ, maxX, maxZ] (Physics.solidBoxes). */
  constructor(private house: HouseData, private t: NavTuning, private boxes: (y: number) => number[][] = () => []) {
    const flights = flightsOf(house.stairs);
    house.floors.forEach((f, i) => {
      const r = f.rooms.map(x => x.rect);
      const g = grid(Math.min(...r.map(q => q[0])), Math.min(...r.map(q => q[1])),
        Math.max(...r.map(q => q[0] + q[2])), Math.max(...r.map(q => q[1] + q[3])), t.cell);
      for (const w of f.walls) blockSegment(g, { x: w[0], z: w[1] }, { x: w[2], z: w[3] }, t.wall_pad);
      for (const s of flights) {
        const [sx, sz, sw, sd] = stairwell(s);
        if (baseOf(s) === i - 1) blockBox(g, sx, sz, sx + sw, sz + sd, 0); // the hole the stairs come up through
        if (baseOf(s) === i) {
          // Under and beside the flight, leaving its foot open to step onto.
          const upZ = s.to[1] < s.from[1], upX = Math.abs(s.to[0] - s.from[0]) > Math.abs(s.to[1] - s.from[1]);
          const foot = t.stair_foot;
          if (upX) blockBox(g, sx + (s.to[0] > s.from[0] ? foot : 0), sz, sx + sw - (s.to[0] > s.from[0] ? 0 : foot), sz + sd, 0);
          else blockBox(g, sx, sz + (upZ ? 0 : foot), sx + sw, sz + sd - (upZ ? foot : 0), 0);
        }
      }
      this.floors[i] = g;
    });
  }

  /**
   * The points to walk through from `from` to `to` on one floor, ending at `to`. Falls back to
   * heading straight there when there is no way round (a doorway blocked by a toppled wardrobe).
   */
  route(floor: number, from: Pt, to: Pt): Pt[] { return this.plan(floor, from, to) ?? [to]; }

  /**
   * Where to stop for a spot: the spot itself, or, when it lies inside furniture (a routine spot
   * on the dinner table), the nearest place beside it. A spot in a wall (a doorway's edge) stays.
   */
  stopFor(floor: number, to: Pt): Pt {
    const base = this.floors[floor];
    if (!base || isBlocked(base, to)) return to;
    const g = this.furnished(floor);
    return isBlocked(g, to) ? nearestFree(g, to) ?? to : to;
  }

  private furnished(floor: number): Grid {
    const g = copyGrid(this.floors[floor]);
    for (const b of this.boxes(floor * this.house.floorHeight)) blockBox(g, b[0], b[1], b[2], b[3], this.t.furniture_pad);
    return g;
  }

  /** True where someone could stand: clear of walls, the stairwell and heavy furniture. */
  free(floor: number, p: Pt): boolean { return !!this.floors[floor] && !isBlocked(this.furnished(floor), p); }

  /** The planned path, or null when there is no way through. */
  plan(floor: number, from: Pt, to: Pt): Pt[] | null {
    const base = this.floors[floor];
    if (!base) return null;
    return findPath(this.furnished(floor), from, to);
  }
}
