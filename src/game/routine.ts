// The night clock (just enough of it for routines; the full clock is Milestone 3), victim
// routines and room-to-room paths through doorways and stairs. Pure, tested in
// tests/unit/routine.test.ts.

/** One routine step, as in a victim file: from this time, do activity at spot in room. */
export interface RoutineStep { time: string; activity: string; room: string; spot: number[] }

/** A doorway between rooms a and b at `at`; stairs also give `to`, the far end on b's floor. */
export interface Door { a: string; b: string; at: [number, number]; to?: [number, number] }

/** A point to walk to, on a floor. */
export interface Waypoint { x: number; z: number; floor: number }

/** The night starts at 9:00 pm: game hours count from then, so 3:00 am is 30. */
export const NIGHT_START = 21;

/** "23:30" → 23.5, "01:00" → 25 (hours before noon belong to the next morning). */
export function parseTime(hhmm: string): number {
  const [h, m] = hhmm.split(':').map(Number);
  return (h < 12 ? h + 24 : h) + m / 60;
}

/** 25.5 → "1:30 am". */
export function formatTime(hour: number): string {
  const h = Math.floor(hour) % 24, m = Math.floor((hour % 1) * 60);
  return `${h % 12 || 12}:${String(m).padStart(2, '0')} ${h < 12 ? 'am' : 'pm'}`;
}

/** The step a victim should be on at this hour: the last one that has started (the first before any). */
export function currentStep(routine: RoutineStep[], hour: number): RoutineStep {
  let step = routine[0];
  for (const s of routine) if (parseTime(s.time) <= hour) step = s;
  return step;
}

/**
 * The doorway waypoints from one room to another (breadth-first, so the fewest doors), not
 * including the destination spot. floorOf names each room's floor. Null when unreachable.
 */
export function roomPath(doors: Door[], floorOf: (room: string) => number, from: string, to: string): Waypoint[] | null {
  const prev = new Map<string, { room: string; door: Door; forward: boolean }>();
  const seen = new Set([from]);
  const queue = [from];
  while (queue.length) {
    const room = queue.shift()!;
    if (room === to) break;
    for (const door of doors) {
      const forward = door.a === room;
      const next = forward ? door.b : door.b === room ? door.a : null;
      if (next && !seen.has(next)) { seen.add(next); prev.set(next, { room, door, forward }); queue.push(next); }
    }
  }
  if (!seen.has(to)) return null;
  const path: Waypoint[] = [];
  for (let r = to; r !== from;) {
    const { room, door, forward } = prev.get(r)!;
    const near = { x: door.at[0], z: door.at[1], floor: floorOf(door.a) };
    const far = door.to ? { x: door.to[0], z: door.to[1], floor: floorOf(door.b) } : { ...near, floor: floorOf(door.b) };
    path.unshift(...(forward ? [near, far] : [far, near]).filter((p, i, a) => i === 0 || p.x !== a[0].x || p.z !== a[0].z || p.floor !== a[0].floor));
    r = room;
  }
  return path;
}
