// Vitest: Milestone 1's camera, cutaway and movement maths, run in Node.
import { describe, expect, it } from 'vitest';
import config from '../../data/config.json';
import { approach, cameraOffset, cameraRelative, crossesWall, limitOrbit, stepToward, wallFaces, type Orbit } from '../../src/game/rules';

const limits = {
  pitchMin: config.cameraPitchMin.value, pitchMax: config.cameraPitchMax.value,
  distMin: config.cameraDistMin.value, distMax: config.cameraDistMax.value,
};
const orbit = (yaw: number, pitch = 45, dist = 10): Orbit => ({ focus: { x: 0, z: 0 }, yaw, pitch, dist });

describe('limitOrbit', () => {
  it('keeps pitch between the brief\'s 30° and 80°', () => {
    expect(limitOrbit(orbit(0, 5), limits).pitch).toBe(limits.pitchMin);
    expect(limitOrbit(orbit(0, 89), limits).pitch).toBe(limits.pitchMax);
  });
  it('clamps zoom and wraps yaw into 0..360', () => {
    expect(limitOrbit(orbit(0, 45, 999), limits).dist).toBe(limits.distMax);
    expect(limitOrbit(orbit(-90), limits).yaw).toBe(270);
    expect(limitOrbit(orbit(450), limits).yaw).toBe(90);
  });
});

describe('cameraOffset', () => {
  it('sits dist away from the focus, above it at the pitch angle', () => {
    const o = cameraOffset(orbit(0, 30, 10));
    expect(Math.hypot(o.x, o.y, o.z)).toBeCloseTo(10, 9);
    expect(o.y).toBeCloseTo(5, 9); // sin 30° × 10
    expect(o.x).toBeCloseTo(0, 9);
    expect(o.z).toBeGreaterThan(0); // yaw 0 looks from +z
  });
});

describe('cameraRelative', () => {
  it('W moves away from the camera, D to its right, whatever the yaw', () => {
    for (const yaw of [0, 90, 200]) {
      const off = cameraOffset(orbit(yaw));
      const fwd = cameraRelative(1, 0, yaw);
      expect(fwd.x * off.x + fwd.z * off.z).toBeLessThan(0);
      const right = cameraRelative(0, 1, yaw);
      expect(fwd.x * right.x + fwd.z * right.z).toBeCloseTo(0, 9);
    }
    const r = cameraRelative(0, 1, 0);
    expect(r.x).toBeCloseTo(1, 9); // yaw 0: camera on +z looking -z, so right is +x
  });
  it('is not faster on a diagonal', () => {
    const d = cameraRelative(1, 1, 33);
    expect(Math.hypot(d.x, d.z)).toBeCloseTo(1, 9);
  });
});

describe('wallFaces', () => {
  it('fades the wall between camera and focus, keeps the far wall', () => {
    const near: [number, number, number, number] = [-5, 4, 5, 4]; // camera at yaw 0 is on +z
    const far: [number, number, number, number] = [-5, -4, 5, -4];
    expect(wallFaces(near, orbit(0), 0.5)).toBe(true);
    expect(wallFaces(far, orbit(0), 0.5)).toBe(false);
    expect(wallFaces(far, orbit(180), 0.5)).toBe(true); // swing round and they swap
    expect(wallFaces(near, orbit(180), 0.5)).toBe(false);
  });
  it('keeps a wall through the focus standing', () => {
    expect(wallFaces([-5, 0, 5, 0], orbit(0), 0.5)).toBe(false);
  });
});

describe('stepToward and approach', () => {
  it('moves at most the step and lands exactly on the target', () => {
    const p = stepToward({ x: 0, z: 0 }, { x: 10, z: 0 }, 1);
    expect(p).toEqual({ x: 1, z: 0 });
    expect(stepToward({ x: 9.5, z: 0 }, { x: 10, z: 0 }, 1)).toEqual({ x: 10, z: 0 });
  });
  it('approach never overshoots', () => {
    expect(approach(1, 0.1, 8, 1)).toBe(0.1);
    expect(approach(0.1, 1, 1, 0.5)).toBeCloseTo(0.6, 9);
  });
});

describe('crossesWall', () => {
  const wall: [number, number, number, number] = [0, 0, 10, 0];
  it('crossing the wall counts', () => {
    expect(crossesWall({ x: 5, z: -0.1 }, { x: 5, z: 0.1 }, wall)).toBe(true);
  });
  it('moving alongside, or past its end through a doorway, does not', () => {
    expect(crossesWall({ x: 5, z: 0.1 }, { x: 6, z: 0.1 }, wall)).toBe(false);
    expect(crossesWall({ x: 11, z: -0.1 }, { x: 11, z: 0.1 }, wall)).toBe(false);
  });
});
