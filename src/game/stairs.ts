// The flight of stairs as a slope between the ground floor and the next: how far up it a point
// is, the height there, and the stairwell to leave open in the floor above. Pure, tested in
// tests/unit/stairs.test.ts. The house file gives the flight: from (bottom) to (top), width, steps.

/** A flight of stairs from the house file. */
export interface Flight { from: number[]; to: number[]; width: number; steps: number }

/**
 * How far up the flight (x, z) is, 0 at the bottom edge to 1 at the top, or null when the point
 * is off the stairs (beside them, or before or past either end).
 */
export function stairProgress(s: Flight, x: number, z: number): number | null {
  const dx = s.to[0] - s.from[0], dz = s.to[1] - s.from[1], len = Math.hypot(dx, dz);
  const ux = dx / len, uz = dz / len;
  const along = (x - s.from[0]) * ux + (z - s.from[1]) * uz;
  const across = -(x - s.from[0]) * uz + (z - s.from[1]) * ux;
  if (Math.abs(across) > s.width / 2 || along < 0 || along > len) return null;
  return along / len;
}

/** Height above the ground floor at progress k: the treads rise in whole steps. */
export function stairHeight(s: Flight, k: number, floorHeight: number): number {
  return (Math.min(s.steps, Math.ceil(k * s.steps)) / s.steps) * floorHeight;
}

/** The floor someone on the stairs counts as being on: the upper floor past halfway. */
export const stairFloor = (k: number): number => (k >= 0.5 ? 1 : 0);

/**
 * The stairwell to cut from the floor above, as [x, z, width, depth]: the flight's footprint
 * except its top tread, which meets the upper floor.
 */
export function stairwell(s: Flight): number[] {
  const k = (s.steps - 1) / s.steps;
  const ex = s.from[0] + (s.to[0] - s.from[0]) * k, ez = s.from[1] + (s.to[1] - s.from[1]) * k;
  const alongX = Math.abs(s.to[0] - s.from[0]) > Math.abs(s.to[1] - s.from[1]);
  const half = s.width / 2;
  const x0 = alongX ? Math.min(s.from[0], ex) : s.from[0] - half, x1 = alongX ? Math.max(s.from[0], ex) : s.from[0] + half;
  const z0 = alongX ? s.from[1] - half : Math.min(s.from[1], ez), z1 = alongX ? s.from[1] + half : Math.max(s.from[1], ez);
  return [x0, z0, x1 - x0, z1 - z0];
}

/** A rectangle [x, z, w, d] with a hole cut out, as up to four rectangles that cover the rest. */
export function rectMinus(r: number[], hole: number[]): number[][] {
  const [x, z, w, d] = r, [hx, hz, hw, hd] = hole;
  const ix0 = Math.max(x, hx), iz0 = Math.max(z, hz), ix1 = Math.min(x + w, hx + hw), iz1 = Math.min(z + d, hz + hd);
  if (ix0 >= ix1 || iz0 >= iz1) return [r];
  const out = [
    [x, z, w, iz0 - z],                 // in front of the hole, full width
    [x, iz1, w, z + d - iz1],           // behind it, full width
    [x, iz0, ix0 - x, iz1 - iz0],       // left of it
    [ix1, iz0, x + w - ix1, iz1 - iz0], // right of it
  ];
  return out.filter(([, , a, b]) => a > 1e-6 && b > 1e-6);
}
