// Vitest: what telekinesis lifts and the arc its aim line draws (src/telekinesis.ts).
import { describe, expect, it } from 'vitest';
import * as THREE from 'three';
import { arc, chooseLift, type LiftRule } from '../../src/telekinesis';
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
