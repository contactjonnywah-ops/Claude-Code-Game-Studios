// Milestone 1 rules: camera orbit maths, wall cutaway and poltergeist movement. Plain
// TypeScript with no browser or three.js in it, so Vitest runs it in Node (tests/unit/).

/** A point or direction on the ground plane, in metres (x east, z south). */
export interface Vec2 { x: number; z: number }

/** The orbit camera: it looks at focus from yaw/pitch (degrees) at dist metres. */
export interface Orbit { focus: Vec2; yaw: number; pitch: number; dist: number }

/** Camera limits, from data/config.json. */
export interface OrbitLimits { pitchMin: number; pitchMax: number; distMin: number; distMax: number }

/** A wall segment [x1, z1, x2, z2], as in data/house.json. */
export type Wall = [number, number, number, number];

/** Simulation step in seconds: motion is per second, never per frame. */
export const STEP = 1 / 60;

const RAD = Math.PI / 180;

export function clamp(v: number, lo: number, hi: number): number {
  return Math.min(hi, Math.max(lo, v));
}

/** Keeps pitch and distance in range and yaw in [0, 360). */
export function limitOrbit(o: Orbit, l: OrbitLimits): Orbit {
  return {
    focus: o.focus,
    yaw: ((o.yaw % 360) + 360) % 360,
    pitch: clamp(o.pitch, l.pitchMin, l.pitchMax),
    dist: clamp(o.dist, l.distMin, l.distMax),
  };
}

/** The camera's offset from its focus point: x, height y, z. */
export function cameraOffset(o: Orbit): { x: number; y: number; z: number } {
  const y = o.yaw * RAD, p = o.pitch * RAD;
  return { x: o.dist * Math.cos(p) * Math.sin(y), y: o.dist * Math.sin(p), z: o.dist * Math.cos(p) * Math.cos(y) };
}

/**
 * Turns WASD-style input (forward/right, each -1..1) into a ground direction relative to the
 * camera's yaw, normalised so diagonals are not faster.
 */
export function cameraRelative(forward: number, right: number, yaw: number): Vec2 {
  const y = yaw * RAD;
  const x = -Math.sin(y) * forward + Math.cos(y) * right;
  const z = -Math.cos(y) * forward - Math.sin(y) * right;
  const len = Math.hypot(x, z);
  return len > 1 ? { x: x / len, z: z / len } : { x, z };
}

/**
 * True when a wall sits on the camera's side of the focus point, so it would block the view
 * and is faded. margin (metres) keeps walls through the focus itself standing.
 */
export function wallFaces(wall: Wall, o: Orbit, margin: number): boolean {
  const mx = (wall[0] + wall[2]) / 2 - o.focus.x, mz = (wall[1] + wall[3]) / 2 - o.focus.z;
  const y = o.yaw * RAD;
  return mx * Math.sin(y) + mz * Math.cos(y) > margin;
}

/** Moves from toward to by at most maxStep metres; returns the new point. */
export function stepToward(from: Vec2, to: Vec2, maxStep: number): Vec2 {
  const dx = to.x - from.x, dz = to.z - from.z, d = Math.hypot(dx, dz);
  if (d <= maxStep) return { x: to.x, z: to.z };
  return { x: from.x + (dx / d) * maxStep, z: from.z + (dz / d) * maxStep };
}

/** Moves value toward target at rate per second (for wall fade). */
export function approach(value: number, target: number, rate: number, dt: number): number {
  return value < target ? Math.min(target, value + rate * dt) : Math.max(target, value - rate * dt);
}

/** True when moving from a to b crosses the wall segment (touching an end does not count). */
export function crossesWall(a: Vec2, b: Vec2, w: Wall): boolean {
  const side = (px: number, pz: number, qx: number, qz: number, rx: number, rz: number): number =>
    Math.sign((qx - px) * (rz - pz) - (qz - pz) * (rx - px));
  return side(w[0], w[1], w[2], w[3], a.x, a.z) * side(w[0], w[1], w[2], w[3], b.x, b.z) < 0
    && side(a.x, a.z, b.x, b.z, w[0], w[1]) * side(a.x, a.z, b.x, b.z, w[2], w[3]) < 0;
}
