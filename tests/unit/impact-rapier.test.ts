// Vitest: the bridge, on the real physics engine, with the impact system replaced by a notebook.
import RAPIER from '@dimforge/rapier3d-compat';
import { beforeAll, describe, expect, it } from 'vitest';
import data from '../../data/impact_materials.json';
import { parseLibrary, type Contact } from '../../src/impact';
import { RapierImpacts, type ImpactSink } from '../../src/impact-rapier';

interface Note { kind: 'hit' | 'scrape'; step: number; contact: Contact; pressure: number }
const HALF = 0.25; // metres: half a test box
const UPRIGHT = { x: 0, y: 0, z: 0, w: 1 };

beforeAll(async () => { await RAPIER.init(); });

/** A concrete floor, its top at y = 0, and whatever `build` puts on it. */
function run(steps: number, build: (add: (desc: RAPIER.RigidBodyDesc, shape: RAPIER.ColliderDesc, id: string | null) => RAPIER.RigidBody) => void, floorFirst = true): Note[] {
  const world = new RAPIER.World({ x: 0, y: -9.81, z: 0 }), notes: Note[] = [];
  world.timestep = 1 / 120;
  let step = 0;
  const sink: ImpactSink = {
    hit: contact => { notes.push({ kind: 'hit', step, contact, pressure: 1 }); return null; },
    scrape: (contact, pressure = 1) => { notes.push({ kind: 'scrape', step, contact, pressure }); return null; },
  };
  const bridge = new RapierImpacts(world, sink, parseLibrary(data));
  const add = (desc: RAPIER.RigidBodyDesc, shape: RAPIER.ColliderDesc, id: string | null): RAPIER.RigidBody => {
    const body = world.createRigidBody(desc), collider = world.createCollider(shape, body);
    if (id) bridge.add(collider, id);
    return body;
  };
  const floor = (): unknown => add(RAPIER.RigidBodyDesc.fixed().setTranslation(0, -0.5, 0), RAPIER.ColliderDesc.cuboid(30, 0.5, 30), 'concrete_slab');
  if (floorFirst) floor();
  build(add);
  if (!floorFirst) floor();
  for (; step < steps; step++) bridge.step();
  bridge.dispose();
  world.free();
  return notes;
}
const hits = (notes: Note[]): Note[] => notes.filter(n => n.kind === 'hit');
const speedInto = ({ contact }: Note): number => Math.abs(contact.velocity.dot(contact.normal));
const at = (x: number, y: number, z = 0): RAPIER.RigidBodyDesc => RAPIER.RigidBodyDesc.dynamic().setTranslation(x, y, z);
const box = (): RAPIER.ColliderDesc => RAPIER.ColliderDesc.cuboid(HALF, HALF, HALF);

describe('RapierImpacts', () => {
  it('reports a drop once, at the speed it fell, not the speed left afterwards', () => {
    const notes = hits(run(200, add => { add(at(0, 2 + HALF), box().setRestitution(0), 'hammer'); }));
    expect(notes).toHaveLength(1);
    expect(speedInto(notes[0])).toBeGreaterThan(6); // a 2 m fall ends at 6.3 m/s
    expect(speedInto(notes[0])).toBeLessThan(6.5);
    expect(notes[0].contact.point.y).toBeCloseTo(0, 2); // on the floor, which takes the mark
  });

  it.each([true, false])('faces the normal towards a, whichever was made first (floor first: %s)', floorFirst => {
    const [note] = hits(run(200, add => { add(at(0, 1), box(), 'hammer'); }, floorFirst));
    const { a, normal } = note.contact;
    expect(normal.y).toBeCloseTo(a === 'hammer' ? 1 : -1, 3);
    expect(note.contact.velocity.dot(normal)).toBeLessThan(0);
  });

  it.each([true, false])('faces a slide\'s normal towards a too (floor first: %s)', floorFirst => {
    const slide = run(30, add => { add(at(0, HALF).setLinvel(3, 0, 0), box(), 'hammer'); }, floorFirst).find(n => n.kind === 'scrape')!;
    expect(slide.contact.normal.y).toBeCloseTo(slide.contact.a === 'hammer' ? 1 : -1, 3);
  });

  it.each([true, false])('names what came in as a, so debris flies back off the surface (floor first: %s)', floorFirst => {
    for (const desc of [at(0, 1), at(0, HALF).setLinvel(3, 0, 0)]) { // a drop, then a slide
      const [{ contact }] = run(200, add => { add(desc, box(), 'hammer'); }, floorFirst);
      expect(contact.a).toBe('hammer');
      expect(contact.normal.y).toBeCloseTo(1, 3);
    }
  });

  it.each([true, false])('names the upper of two loose things as a (upper first: %s)', upperFirst => {
    const notes = run(200, add => {
      const make = [(): unknown => add(at(0, 2), box(), 'hammer'), (): unknown => add(at(0, HALF), box(), 'crate')];
      for (const m of upperFirst ? make : make.reverse()) m();
    });
    const { a, normal } = hits(notes)[0].contact;
    expect(a).toBe('hammer');
    expect(normal.y).toBeGreaterThan(0.99);
  });

  it('is silent for a thing at rest', () => {
    const notes = run(300, add => { add(at(0, HALF), box(), 'crate'); });
    expect(hits(notes)).toEqual([]);
    expect(notes.every(n => n.contact.velocity.length() < 0.08)).toBe(true); // below the slowest scrape
  });

  it('reports a slide as a scrape at its speed, lighter for a light thing', () => {
    const slide = (mass: number): Note => run(40, add => { add(at(0, HALF).setLinvel(4, 0, 0), box().setMass(mass).setFriction(0.1), 'steel_plate'); })
      .filter(n => n.kind === 'scrape').at(-1)!;
    const heavy = slide(20), light = slide(0.5);
    expect(heavy.contact.velocity.length()).toBeGreaterThan(3);
    expect(heavy.pressure).toBeGreaterThan(light.pressure * 3);
  });

  it('does not scrape for a barrel that rolls', () => {
    const r = 0.3, speed = 2;
    const notes = run(120, add => {
      const lying = { x: Math.SQRT1_2, y: 0, z: 0, w: Math.SQRT1_2 }; // its axis along z
      add(at(0, r).setRotation(lying).setLinvel(speed, 0, 0).setAngvel({ x: 0, y: 0, z: -speed / r }), RAPIER.ColliderDesc.cylinder(0.4, r).setFriction(0.8), 'barrel');
    });
    expect(notes.length).toBeGreaterThan(50);
    expect(Math.max(...notes.map(n => n.contact.velocity.length()))).toBeLessThan(0.3);
  });

  it('hears a tall crate slam down though its edge never left the floor', () => {
    const turn = { x: 0, y: 0, z: Math.sin(-0.15), w: Math.cos(-0.15) }; // leaning past its balance
    const notes = hits(run(400, add => { add(at(0, 1.03).setRotation(turn), RAPIER.ColliderDesc.cuboid(0.15, 1, 0.15).setFriction(1).setRestitution(0), 'crate'); }));
    expect(Math.max(...notes.map(speedInto))).toBeGreaterThan(3);
  });

  it('gives the speed between two moving things', () => {
    const notes = hits(run(60, add => {
      add(at(-1, 3).setLinvel(4, 0, 0).setGravityScale(0), box(), 'barrel');
      add(at(1, 3).setLinvel(-4, 0, 0).setGravityScale(0), box(), 'barrel');
    }));
    expect(speedInto(notes[0])).toBeCloseTo(8, 1);
  });

  it.each([4, 8, 12])('hears only the thin plate, not the floor just under it, at %s m/s', speed => {
    const notes = hits(run(60, add => {
      add(RAPIER.RigidBodyDesc.fixed().setTranslation(0, 0.01, 0), RAPIER.ColliderDesc.cuboid(1, 0.01, 1), 'steel_plate');
      add(at(0, 0.6).setLinvel(0, -speed, 0).setCcdEnabled(true), RAPIER.ColliderDesc.ball(0.03).setRestitution(0.2), 'hammer');
    }));
    const struck = notes.map(n => (n.contact.a === 'hammer' ? n.contact.b : n.contact.a));
    expect(struck.length).toBeGreaterThan(0);
    expect([...new Set(struck)]).toEqual(['steel_plate']);
  });

  it.each([-60, -40, 5])('hears only the plate when a hand drives a long sword down on it, tilted %s degrees', tilt => {
    const speed = 9, half = tilt * Math.PI / 360;
    const world = new RAPIER.World({ x: 0, y: -9.81, z: 0 }), struck = new Set<string>();
    world.timestep = 1 / 120;
    const note = (c: Contact): null => { struck.add(String(c.a === 'sword' ? c.b : c.a)); return null; };
    const bridge = new RapierImpacts(world, { hit: note, scrape: note }, parseLibrary(data));
    const still = (y: number, h: number, id: string): void => bridge.add(world.createCollider(RAPIER.ColliderDesc.cuboid(3, h, 3).setTranslation(0, y, 0)), id);
    still(-0.5, 0.5, 'concrete_slab'); still(0.01, 0.01, 'steel_plate');
    const sword = world.createRigidBody(at(0, 1.2).setRotation({ x: 0, y: 0, z: Math.sin(half), w: Math.cos(half) }).setCcdEnabled(true));
    for (const [x, long, mass] of [[-0.45, 0.45, 1], [0.215, 0.024, 0.15]]) bridge.add(world.createCollider(RAPIER.ColliderDesc.cuboid(long, 0.024, 0.006).setTranslation(x, 0, 0).setMass(mass), sword), 'sword');
    const hand = world.createRigidBody(RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(0, 1.2, 0));
    world.createImpulseJoint(RAPIER.JointData.spherical({ x: 0, y: 0, z: 0 }, { x: 0, y: 0, z: 0 }), hand, sword, true);
    for (let y = 1.2, i = 0; i < 90; i++) { y = Math.max(0.1, y - speed / 120); hand.setNextKinematicTranslation({ x: 0, y, z: 0 }); bridge.step(); }
    expect([...struck]).toEqual(['steel_plate']);
    bridge.dispose(); world.free();
  });

  it('hears a crate land on the floor in a corner, tight against two walls', () => {
    const notes = hits(run(200, add => {
      add(RAPIER.RigidBodyDesc.fixed().setTranslation(-1, 1, 0), RAPIER.ColliderDesc.cuboid(1 - HALF, 2, 3).setFriction(0), 'stone_slab');
      add(RAPIER.RigidBodyDesc.fixed().setTranslation(0, 1, -1), RAPIER.ColliderDesc.cuboid(3, 2, 1 - HALF).setFriction(0), 'stone_slab');
      add(at(0, 1 + HALF), box().setRestitution(0), 'crate');
    })).filter(n => n.contact.a === 'concrete_slab' || n.contact.b === 'concrete_slab');
    expect(speedInto(notes[0])).toBeGreaterThan(4);
  });

  it('ignores colliders it was not told about', () => {
    expect(run(200, add => { add(at(0, 1), box(), null); })).toEqual([]);
  });

  it('forgets a collider that is removed mid-contact', () => {
    const world = new RAPIER.World({ x: 0, y: -9.81, z: 0 });
    const bridge = new RapierImpacts(world, { hit: () => null, scrape: () => null }, parseLibrary(data));
    const floor = world.createCollider(RAPIER.ColliderDesc.cuboid(5, 0.5, 5));
    const body = world.createRigidBody(at(0, 0.5 + HALF).setRotation(UPRIGHT)), collider = world.createCollider(box(), body);
    bridge.add(floor, 'concrete_slab'); bridge.add(collider, 'crate');
    for (let i = 0; i < 5; i++) bridge.step();
    bridge.remove(collider);
    world.removeRigidBody(body);
    expect(() => { for (let i = 0; i < 5; i++) bridge.step(); }).not.toThrow();
  });
});
