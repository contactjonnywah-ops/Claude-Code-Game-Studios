// Where a person settles for an activity: which animation fits it (data/models.json activities),
// the nearest seat or bed to sit or lie on, and which way to face. Pure maths, no three.js.

/** One activities entry of data/models.json. */
export interface ActivityRule { match: string; clip: string; seat?: string[]; face?: string[]; stand_in?: string }

/** A piece of furniture as the house file gives it: at = [x, z, width, depth, height], rot in degrees. */
export interface Furn { kind: string; at: number[]; rot?: number }

/** A spot to settle at: position, and the body's turn (radians, as three.js rotation.y). */
export interface Spot { x: number; z: number; facing: number }

/** The first rule whose match (a |-separated list, case ignored) appears in the activity text. */
export function activityRule(rules: ActivityRule[], activity: string): ActivityRule | undefined {
  const text = activity.toLowerCase();
  return rules.find(r => r.match.toLowerCase().split('|').some(word => text.includes(word)));
}

/** The furniture's own frame: a world point as [across, front-back] from its centre. */
function toLocal(f: Furn, x: number, z: number): [number, number] {
  const r = ((f.rot ?? 0) * Math.PI) / 180, dx = x - f.at[0], dz = z - f.at[1];
  return [dx * Math.cos(r) - dz * Math.sin(r), dx * Math.sin(r) + dz * Math.cos(r)];
}

function toWorld(f: Furn, lx: number, lz: number): [number, number] {
  const r = ((f.rot ?? 0) * Math.PI) / 180;
  return [f.at[0] + lx * Math.cos(r) + lz * Math.sin(r), f.at[1] - lx * Math.sin(r) + lz * Math.cos(r)];
}

/** The nearest point of the furniture's footprint to (x, z). */
export function closestPoint(f: Furn, x: number, z: number): [number, number] {
  const [lx, lz] = toLocal(f, x, z), w = f.at[2] / 2, d = f.at[3] / 2;
  return toWorld(f, Math.max(-w, Math.min(w, lx)), Math.max(-d, Math.min(d, lz)));
}

/** The nearest furniture of one of the kinds whose footprint comes within reach of (x, z). */
export function nearest(furniture: Furn[], kinds: string[], x: number, z: number, reach: number): Furn | undefined {
  let best: Furn | undefined, bestD = reach;
  for (const f of furniture) {
    if (!kinds.includes(f.kind)) continue;
    const [px, pz] = closestPoint(f, x, z), d = Math.hypot(px - x, pz - z);
    if (d <= bestD) { best = f; bestD = d; }
  }
  return best;
}

/**
 * Where to sit or lie on a seat: across it as near (x, z) as fits, a little forward of its middle
 * when sitting, facing its front (the furniture's +Z, as its model faces). Lying puts the head
 * at the back, where a bed has its pillow.
 * [GUESS] margins: 0.3 m from a seat's ends, 0.35 m from a bed's sides.
 */
export function seatSpot(f: Furn, x: number, z: number, lying: boolean): Spot {
  const [lx] = toLocal(f, x, z);
  const room = Math.max(0, f.at[2] / 2 - (lying ? 0.35 : 0.3));
  const across = Math.max(-room, Math.min(room, lx));
  const [sx, sz] = toWorld(f, across, lying ? 0.05 : f.at[3] * 0.1);
  return { x: sx, z: sz, facing: ((f.rot ?? 0) * Math.PI) / 180 };
}

/**
 * Where to stand up to from a seat, best first: in front of it, beside it (either side), behind it,
 * each clear of its footprint by `room` metres (a body's radius and a little). The caller takes the
 * first that is free of walls and heavy furniture: a dining chair's front is under the table, so
 * from one they get up to the side (Jonny, 2026-12-14: no clipping into chairs on standing up).
 */
export function standSpots(f: Furn, room: number): [number, number][] {
  const w = f.at[2] / 2 + room, d = f.at[3] / 2 + room;
  return [[0, d], [-w, 0], [w, 0], [0, -d]].map(([lx, lz]) => toWorld(f, lx, lz));
}

/** The body's turn to face the nearest point of a piece of furniture. */
export function facingToward(f: Furn, x: number, z: number): number {
  const [px, pz] = closestPoint(f, x, z);
  return Math.atan2(px - x, pz - z);
}
