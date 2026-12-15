// Vitest: what telekinesis lifts and the arc its aim line draws (src/telekinesis.ts).
import { describe, expect, it } from 'vitest';
import * as THREE from 'three';
import { arc, chooseLift, flickVelocity, menaceFear, type LiftRule } from '../../src/telekinesis';
import type { Prop } from '../../src/physics';

const SOLID = 10;
const prop = (mass: number, x: number, z: number): Prop => ({ body: { mass, position: { x, y: 0.5, z } } } as unknown as Prop);
const simple: LiftRule = { min_mass: 0, max_mass: 9.9, count: 1, cluster: 0 };
const powerful: LiftRule = { min_mass: 0, max_mass: 60, count: 3, cluster: 2 };

describe('chooseLift', () => {
  it('lifts nothing when nothing is near', () => {
    expect(chooseLift([], simple, SOLID)).toEqual([]);
  });
  it('simple telekinesis takes the nearest one only', () => {
    const near = [prop(1, 0, 0), prop(1, 0.5, 0)];
    expect(chooseLift(near, simple, SOLID)).toEqual([near[0]]);
  });
  it('powerful telekinesis takes a big thing on its own', () => {
    const near = [prop(25, 0, 0), prop(1, 0.5, 0)];
    expect(chooseLift(near, powerful, SOLID)).toEqual([near[0]]);
  });
  it('powerful telekinesis takes a handful of small things close together, up to its count', () => {
    const near = [prop(1, 0, 0), prop(1, 1, 0), prop(30, 1, 1), prop(1, 0, 1.5), prop(1, 0, 1.8), prop(1, 5, 5)];
    expect(chooseLift(near, powerful, SOLID)).toEqual([near[0], near[1], near[3]]);
  });
});

describe('arc', () => {
  it('starts and ends on its points and rises in the middle', () => {
    const from = new THREE.Vector3(0, 1, 0), to = new THREE.Vector3(4, 1, 0);
    const pts = arc(from, to, 1, 5);
    expect(pts[0].distanceTo(from)).toBeCloseTo(0, 9);
    expect(pts[4].distanceTo(to)).toBeCloseTo(0, 9);
    expect(pts[2].y).toBeCloseTo(2, 9);
  });
});

describe('drag and flick', () => {
  const S = [{ t: 0, x: 0, y: 1, z: 0 }, { t: 0.9, x: 0, y: 1, z: 0 }, { t: 0.95, x: 0.2, y: 1, z: 0 }, { t: 1, x: 0.4, y: 1, z: 0 }];
  it('takes the flick from the last moments of the drag only', () => {
    const v = flickVelocity(S, 1, 0.12, 1, 100);
    expect(v.x).toBeCloseTo(4); // 0.4 m in 0.1 s
    expect(v.z).toBeCloseTo(0);
  });
  it('scales and caps the flick', () => {
    expect(flickVelocity(S, 1, 0.12, 2, 100).x).toBeCloseTo(8);
    expect(flickVelocity(S, 1, 0.12, 2, 5).length()).toBeCloseTo(5);
  });
  it('a held-still release does not fling', () => {
    expect(flickVelocity(S, 2, 0.12, 1, 100).length()).toBe(0);
  });
});

describe('menace', () => {
  const R = { radius: 1.4, speed: 1.2, every: 2.5, fear: 4, fearPerSpeed: 1.2, fearMax: 12 };
  it('needs the thing close and moving', () => {
    expect(menaceFear(2, 5, R)).toBe(0);
    expect(menaceFear(0.5, 0.5, R)).toBe(0);
    expect(menaceFear(0.5, 3, R)).toBeGreaterThan(0);
  });
  it('frightens more the faster and closer it swoops, up to the cap', () => {
    expect(menaceFear(0.5, 4, R)).toBeGreaterThan(menaceFear(0.5, 2, R));
    expect(menaceFear(0.2, 2, R)).toBeGreaterThan(menaceFear(1.2, 2, R));
    expect(menaceFear(0, 50, R)).toBe(R.fearMax);
  });
});
