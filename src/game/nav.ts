// Walking paths around furniture: a grid over each floor with walls, the stairwell and solid
// furniture marked blocked (widened by the walker's radius), searched with A* and then pulled
// straight wherever there is a clear line. Paths between rooms still go door to door
// (routine.ts roomPath); this plans each stretch within a floor. Pure, for Vitest.

export interface Pt { x: number; z: number }

/** A blocked/free grid: cell metres square, from (x0, z0), w by h cells. */
export interface Grid { x0: number; z0: number; cell: number; w: number; h: number; blocked: Uint8Array }

/** An empty grid covering [x0, x1] × [z0, z1]. */
export function grid(x0: number, z0: number, x1: number, z1: number, cell: number): Grid {
  const w = Math.ceil((x1 - x0) / cell), h = Math.ceil((z1 - z0) / cell);
  return { x0, z0, cell, w, h, blocked: new Uint8Array(w * h) };
}

/** A copy, to add furniture to without touching the walls-only original. */
export function copyGrid(g: Grid): Grid { return { ...g, blocked: g.blocked.slice() }; }

const centre = (g: Grid, i: number, j: number): Pt => ({ x: g.x0 + (i + 0.5) * g.cell, z: g.z0 + (j + 0.5) * g.cell });
const cellOf = (g: Grid, p: Pt): [number, number] => [Math.floor((p.x - g.x0) / g.cell), Math.floor((p.z - g.z0) / g.cell)];
const inside = (g: Grid, i: number, j: number): boolean => i >= 0 && j >= 0 && i < g.w && j < g.h;

/** True where a walker standing at p would touch something (outside the grid counts as blocked). */
export function isBlocked(g: Grid, p: Pt): boolean {
  const [i, j] = cellOf(g, p);
  return !inside(g, i, j) || g.blocked[j * g.w + i] === 1;
}

/** Blocks cells whose centre is within pad of the segment (a wall). */
export function blockSegment(g: Grid, a: Pt, b: Pt, pad: number): void {
  const [i0, j0] = cellOf(g, { x: Math.min(a.x, b.x) - pad, z: Math.min(a.z, b.z) - pad });
  const [i1, j1] = cellOf(g, { x: Math.max(a.x, b.x) + pad, z: Math.max(a.z, b.z) + pad });
  const dx = b.x - a.x, dz = b.z - a.z, len2 = dx * dx + dz * dz || 1e-9;
  for (let j = Math.max(0, j0); j <= Math.min(g.h - 1, j1); j++) for (let i = Math.max(0, i0); i <= Math.min(g.w - 1, i1); i++) {
    const c = centre(g, i, j), k = Math.max(0, Math.min(1, ((c.x - a.x) * dx + (c.z - a.z) * dz) / len2));
    if (Math.hypot(c.x - (a.x + dx * k), c.z - (a.z + dz * k)) <= pad) g.blocked[j * g.w + i] = 1;
  }
}

/** Blocks a box [minX, minZ] to [maxX, maxZ], widened by pad (furniture, the stairwell). */
export function blockBox(g: Grid, minX: number, minZ: number, maxX: number, maxZ: number, pad: number): void {
  const [i0, j0] = cellOf(g, { x: minX - pad, z: minZ - pad }), [i1, j1] = cellOf(g, { x: maxX + pad, z: maxZ + pad });
  for (let j = Math.max(0, j0); j <= Math.min(g.h - 1, j1); j++) for (let i = Math.max(0, i0); i <= Math.min(g.w - 1, i1); i++) {
    const c = centre(g, i, j);
    if (c.x >= minX - pad && c.x <= maxX + pad && c.z >= minZ - pad && c.z <= maxZ + pad) g.blocked[j * g.w + i] = 1;
  }
}

/** The nearest free cell's centre to p (searching outward), or null if the grid is full. */
export function nearestFree(g: Grid, p: Pt): Pt | null {
  if (!isBlocked(g, p)) return p;
  const [ci, cj] = cellOf(g, p);
  for (let r = 1; r < Math.max(g.w, g.h); r++) {
    let best: Pt | null = null, bestD = Infinity;
    for (let j = cj - r; j <= cj + r; j++) for (let i = ci - r; i <= ci + r; i++) {
      if (Math.max(Math.abs(i - ci), Math.abs(j - cj)) !== r || !inside(g, i, j) || g.blocked[j * g.w + i]) continue;
      const c = centre(g, i, j), d = Math.hypot(c.x - p.x, c.z - p.z);
      if (d < bestD) { bestD = d; best = c; }
    }
    if (best) return best;
  }
  return null;
}

/** True when the straight line a to b crosses no blocked cell (sampled every quarter cell). */
export function clearLine(g: Grid, a: Pt, b: Pt): boolean {
  const n = Math.ceil(Math.hypot(b.x - a.x, b.z - a.z) / (g.cell / 4));
  for (let k = 0; k <= n; k++) {
    const t = n ? k / n : 0;
    if (isBlocked(g, { x: a.x + (b.x - a.x) * t, z: a.z + (b.z - a.z) * t })) return false;
  }
  return true;
}

/**
 * A walking path from `from` to `to`: the points to head for in turn, ending at `to`. A start or end
 * inside something (sitting at the table, a seat tucked under it) is left by its nearest free cell,
 * straight. Null when there is no way through.
 */
export function findPath(g: Grid, from: Pt, to: Pt): Pt[] | null {
  const a = nearestFree(g, from), b = nearestFree(g, to);
  if (!a || !b) return null;
  if (clearLine(g, a, b)) return tidy([a, b], from, to);
  const [si, sj] = cellOf(g, a), [gi, gj] = cellOf(g, b), goal = gj * g.w + gi;
  const cost = new Float32Array(g.w * g.h).fill(Infinity), came = new Int32Array(g.w * g.h).fill(-1), done = new Uint8Array(g.w * g.h);
  const open: number[] = [sj * g.w + si];
  cost[open[0]] = 0;
  const guess = (n: number): number => Math.hypot((n % g.w) - gi, Math.floor(n / g.w) - gj);
  while (open.length) {
    // The open list is small on a house floor: a linear scan for the best is quick enough.
    let bi = 0;
    for (let k = 1; k < open.length; k++) if (cost[open[k]] + guess(open[k]) < cost[open[bi]] + guess(open[bi])) bi = k;
    const n = open.splice(bi, 1)[0];
    if (n === goal) break;
    if (done[n]) continue;
    done[n] = 1;
    const i = n % g.w, j = Math.floor(n / g.w);
    for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) {
      if (!di && !dj) continue;
      const ni = i + di, nj = j + dj;
      if (!inside(g, ni, nj) || g.blocked[nj * g.w + ni]) continue;
      if (di && dj && (g.blocked[j * g.w + ni] || g.blocked[nj * g.w + i])) continue; // no cutting corners
      const m = nj * g.w + ni, c = cost[n] + (di && dj ? Math.SQRT2 : 1);
      if (c < cost[m]) { cost[m] = c; came[m] = n; open.push(m); }
    }
  }
  if (came[goal] === -1 && goal !== sj * g.w + si) return null;
  const cells: Pt[] = [];
  for (let n = goal; n !== -1; n = came[n]) cells.unshift(centre(g, n % g.w, Math.floor(n / g.w)));
  cells[0] = a;
  cells[cells.length - 1] = b;
  // Pull the path straight: from each point, skip ahead to the farthest one in clear sight.
  const out = [a];
  for (let k = 0; k < cells.length - 1;) {
    let far = k + 1;
    for (let m = cells.length - 1; m > k + 1; m--) if (clearLine(g, cells[k], cells[m])) { far = m; break; }
    out.push(cells[far]);
    k = far;
  }
  return tidy(out, from, to);
}

/** Puts back the true start and end where they were moved to a free cell, and drops the start. */
function tidy(pts: Pt[], from: Pt, to: Pt): Pt[] {
  const out = pts.slice(1);
  if (Math.hypot(pts[0].x - from.x, pts[0].z - from.z) > 1e-6) out.unshift(pts[0]); // step out first
  if (Math.hypot(out[out.length - 1].x - to.x, out[out.length - 1].z - to.z) > 1e-6) out.push(to); // then in
  return out;
}
