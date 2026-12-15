// The house as a physics world (cannon-es): walls, floors and stairs are solid; loose furniture
// and props fall, tumble and get knocked over; running people shove things aside and trip over
// low clutter. Values are in data/physics.json. Ragdolls (src/ragdoll.ts) share this world.

import * as CANNON from 'cannon-es';
import * as THREE from 'three';
import physicsData from '../data/physics.json';
import { baseOf, flightsOf, rectMinusAll, wellsOn } from './game/stairs';
import type { HouseData, Interactable, Level, Piece } from './world';

/** The tuning in data/physics.json. */
export type PhysicsData = typeof physicsData;

/** Collision groups: what touches what. */
export const GROUP = { world: 1, prop: 2, person: 4, ragdoll: 8, solid: 16 } as const;

/**
 * A loose piece of furniture with its body; half is half its height (the body sits at its middle).
 * held: an effect animates it; grip: telekinesis holds it floating at that point; flying: thrown
 * (since flyingAt) and not yet landed, so it can hit someone.
 */
export interface Prop { body: CANNON.Body; piece: Piece; half: number; held: boolean; prev: CANNON.Vec3; flying?: boolean; flyingAt?: number; grip?: THREE.Vector3 }

/** Someone walking the house: a kinematic capsule that shoves props while they run. */
interface Person { body: CANNON.Body; last: THREE.Vector3 | null; tripAt: number; touching: Set<CANNON.Body>; near: Set<CANNON.Body> }

/**
 * Something knocked a person off balance: a runner tripped on a low loose object (trip) or ran
 * into a big one (bump), or a thrown object struck them (hit). dir: the way they are shoved.
 */
export interface Trip {
  who: object; kind: 'trip' | 'bump' | 'hit'; dir: THREE.Vector3;
  /** Balance left after it (stagger default when absent). */
  strength?: number;
  /** A hit's mass × speed (kg m/s): how hard it struck, for the push and the fright. */
  momentum?: number;
}

const v3 = (v: THREE.Vector3): CANNON.Vec3 => new CANNON.Vec3(v.x, v.y, v.z);

export class Physics {
  readonly world = new CANNON.World();
  readonly material: CANNON.Material;
  private props: Prop[] = [];
  /** Furniture too big for a runner to shove (fixed or heavy): checked by hand in trips(). */
  private solids: CANNON.Body[] = [];
  /** Each loose prop by its body. A prop is `flying` from a throw until it slows: only then can it hit someone. */
  private byBody = new Map<CANNON.Body, Prop>();
  private byGroup = new Map<THREE.Object3D, Prop>();
  private people = new Map<object, Person>();
  private time = 0;

  constructor(house: HouseData, levels: Level[], readonly d: PhysicsData = physicsData) {
    this.world.gravity.set(0, -d.gravity, 0);
    this.world.allowSleep = true;
    this.world.broadphase = new CANNON.SAPBroadphase(this.world);
    this.material = new CANNON.Material('house');
    this.world.defaultContactMaterial.friction = d.friction;
    this.world.defaultContactMaterial.restitution = d.restitution;

    const fixed = (shape: CANNON.Shape, pos: CANNON.Vec3, quat?: CANNON.Quaternion): void => {
      const b = new CANNON.Body({ mass: 0, type: CANNON.Body.STATIC, shape, position: pos, material: this.material,
        collisionFilterGroup: GROUP.world, collisionFilterMask: GROUP.prop | GROUP.solid | GROUP.ragdoll });
      if (quat) b.quaternion.copy(quat);
      this.world.addBody(b);
    };
    // The ground under everything, then each upper floor's slabs (the stairwell left open).
    fixed(new CANNON.Box(new CANNON.Vec3(80, 0.5, 80)), new CANNON.Vec3(6, -0.5, 5));
    house.floors.forEach((fl, f) => {
      if (f === 0) return;
      const y = f * house.floorHeight;
      for (const room of fl.rooms) {
        for (const [x, z, w, dd] of rectMinusAll(room.rect, wellsOn(flightsOf(house.stairs), f))) {
          fixed(new CANNON.Box(new CANNON.Vec3(w / 2, 0.05, dd / 2)), new CANNON.Vec3(x + w / 2, y - 0.05, z + dd / 2));
        }
      }
    });
    // Walls, from the wall meshes as built.
    for (const level of levels) for (const { mesh } of level.walls) {
      const g = mesh.geometry as THREE.BoxGeometry, p = g.parameters;
      fixed(new CANNON.Box(new CANNON.Vec3(p.width / 2, p.height / 2, p.depth / 2)), v3(mesh.position),
        new CANNON.Quaternion(mesh.quaternion.x, mesh.quaternion.y, mesh.quaternion.z, mesh.quaternion.w));
    }
    // The stairs: one solid block per tread, as world.ts draws them.
    for (const s of flightsOf(house.stairs)) {
      const { from: [x0, z0], to: [x1, z1], width, steps } = s, y0 = baseOf(s) * house.floorHeight;
      const rise = house.floorHeight / steps, run = Math.hypot(x1 - x0, z1 - z0) / steps;
      const turn = new CANNON.Quaternion().setFromAxisAngle(new CANNON.Vec3(0, 1, 0), Math.atan2(x1 - x0, z1 - z0));
      for (let i = 0; i < steps; i++) {
        const k = (i + 0.5) / steps;
        fixed(new CANNON.Box(new CANNON.Vec3(width / 2, (rise * (i + 1)) / 2, run / 2)),
          new CANNON.Vec3(x0 + (x1 - x0) * k, y0 + (rise * (i + 1)) / 2, z0 + (z1 - z0) * k), turn);
      }
    }
    // Furniture: heavy kinds are fixed, the rest are loose; kinds with no mass entry (rugs) have no body.
    const mass = d.mass_by_kind as Record<string, number>;
    for (const level of levels) for (const piece of level.pieces) {
      const m = mass[piece.furn.kind];
      if (m === undefined) continue;
      this.addPiece(piece, m);
    }
  }

  /** Gives a built piece of furniture (or a trap) a body: m = 0 fixes it in place. */
  addPiece(piece: Piece, m = (this.d.mass_by_kind as Record<string, number>)[piece.furn.kind] ?? 1): void {
    const [, , w, dd, h] = piece.furn.at, g = piece.group;
    // Large props (and fixed ones) are too heavy for a runner to shove: they run into them instead.
    const solid = m === 0 || m >= this.d.solid_mass;
    const body = new CANNON.Body({
      mass: m, type: m > 0 ? CANNON.Body.DYNAMIC : CANNON.Body.STATIC, material: this.material,
      shape: new CANNON.Box(new CANNON.Vec3(w / 2, h / 2, dd / 2)),
      collisionFilterGroup: m === 0 ? GROUP.world : solid ? GROUP.solid : GROUP.prop,
      collisionFilterMask: m > 0 ? GROUP.world | GROUP.prop | GROUP.solid | (solid ? 0 : GROUP.person) | GROUP.ragdoll : GROUP.prop | GROUP.solid | GROUP.ragdoll,
      sleepSpeedLimit: 0.15, sleepTimeLimit: 0.5, angularDamping: 0.2, linearDamping: 0.05,
    });
    body.quaternion.set(g.quaternion.x, g.quaternion.y, g.quaternion.z, g.quaternion.w);
    body.position.set(g.position.x, g.position.y + h / 2, g.position.z);
    this.world.addBody(body);
    if (solid) this.solids.push(body);
    if (m > 0) {
      body.sleep(); // furniture starts at rest until something disturbs it
      const prop: Prop = { body, piece, half: h / 2, held: false, prev: body.position.clone() };
      this.byBody.set(body, prop);
      this.props.push(prop);
      this.byGroup.set(g, prop);
    }
  }

  /**
   * A piece of furniture as it stands now: moved and turned where physics has pushed it, or
   * null when it lies knocked over (nobody sits on a toppled chair).
   */
  where<F extends { at: number[]; rot?: number }>(furn: F): F | null {
    const p = this.props.find(q => q.piece.furn === (furn as unknown));
    if (!p) return furn;
    const g = p.piece.group, up = new THREE.Vector3(0, 1, 0).applyQuaternion(g.quaternion);
    if (up.y < 0.8) return null;
    const fwd = new THREE.Vector3(0, 0, 1).applyQuaternion(g.quaternion);
    return { ...furn, at: [g.position.x, g.position.z, ...furn.at.slice(2)], rot: (Math.atan2(fwd.x, fwd.z) * 180) / Math.PI };
  }

  /**
   * Moves a standing spot (x, z at floor height y) out of any solid furniture, the shortest way,
   * so someone getting up after a fall never stands inside the dining table. extra: more room (m),
   * for a spot where they will stand and pose (a cower leans forward).
   */
  clear(x: number, z: number, y: number, extra = 0): { x: number; z: number } {
    const r = this.d.person_radius + extra, h = this.d.person_height;
    for (let pass = 0; pass < 3; pass++) {
      let moved = false;
      for (const b of this.solids) {
        b.updateAABB();
        if (b.aabb.upperBound.y < y + 0.1 || b.aabb.lowerBound.y > y + h) continue;
        const half = (b.shapes[0] as CANNON.Box).halfExtents;
        const local = b.pointToLocalFrame(new CANNON.Vec3(x, b.position.y, z));
        const px = half.x + r - Math.abs(local.x), pz = half.z + r - Math.abs(local.z);
        if (px <= 0 || pz <= 0) continue;
        if (px < pz) local.x += Math.sign(local.x || 1) * px; else local.z += Math.sign(local.z || 1) * pz;
        const out = b.pointToWorldFrame(local);
        x = out.x; z = out.z; moved = true;
      }
      if (!moved) break;
    }
    return { x, z };
  }

  /**
   * The solid furniture a person on floor height y could walk into, as boxes [minX, minZ, maxX, maxZ]
   * where it stands now (pushed aside or tipped over), for planning paths around it.
   */
  solidBoxes(y: number): number[][] {
    const out: number[][] = [];
    for (const b of this.solids) {
      b.updateAABB();
      if (b.aabb.upperBound.y < y + 0.1 || b.aabb.lowerBound.y > y + this.d.person_height) continue;
      out.push([b.aabb.lowerBound.x, b.aabb.lowerBound.z, b.aabb.upperBound.x, b.aabb.upperBound.z]);
    }
    return out;
  }

  /** True when a person standing at (x, z) on floor height y would be inside solid furniture. */
  blocked(x: number, z: number, y: number): boolean {
    const c = this.clear(x, z, y);
    return Math.hypot(c.x - x, c.z - z) > 1e-3;
  }

  /** True when the object is loose (physics moves it). */
  loose(o: Interactable): boolean { return this.byGroup.has(o.group); }

  /** Shoves an object over from the side away from `from`, at its top so it topples. */
  nudge(o: Interactable, from: { x: number; z: number }): boolean {
    const p = this.byGroup.get(o.group);
    if (!p) return false;
    const b = p.body, dir = new CANNON.Vec3(b.position.x - from.x, 0, b.position.z - from.z);
    if (dir.length() < 1e-3) dir.set(1, 0, 0);
    dir.normalize();
    b.wakeUp();
    b.applyImpulse(dir.scale(b.mass * this.d.nudge_speed), new CANNON.Vec3(0, p.half * 0.8, 0));
    return true;
  }

  /** Throws an object to land at `to` (its base) after throw_time, tumbling as it flies. */
  throw(o: Interactable, to: THREE.Vector3): boolean {
    const p = this.byGroup.get(o.group);
    if (!p) return false;
    this.hurl(p, to);
    return true;
  }

  /** Throws a prop to land at `to` (its base), quicker over short distances, tumbling as it flies. */
  hurl(p: Prop, to: THREE.Vector3): void {
    p.grip = undefined;
    const b = p.body, g = this.d.gravity;
    b.type = CANNON.Body.DYNAMIC;
    const far = Math.hypot(to.x - b.position.x, to.z - b.position.z);
    const t = Math.max(this.d.throw_time_min, Math.min(this.d.throw_time, far / this.d.throw_speed));
    const dx = to.x - b.position.x, dz = to.z - b.position.z, dy = to.y + p.half - b.position.y;
    b.wakeUp();
    p.flying = true;
    p.flyingAt = this.time;
    b.velocity.set(dx / t, dy / t + 0.5 * g * t, dz / t);
    // Spin about the axis across the line of flight, end over end.
    const len = Math.hypot(dx, dz) || 1;
    b.angularVelocity.set((dz / len) * this.d.throw_spin, 0, (-dx / len) * this.d.throw_spin);
  }

  /** Props in flight now (thrown or flung), which can hit or menace someone. */
  airborne(): Prop[] { return this.props.filter(p => p.flying); }

  /** Flings a prop at velocity vel (m/s), tumbling end over end: telekinesis let go with a flick. */
  fling(p: Prop, vel: THREE.Vector3): void {
    p.grip = undefined;
    const b = p.body;
    b.type = CANNON.Body.DYNAMIC;
    b.wakeUp();
    p.flying = true;
    p.flyingAt = this.time;
    b.velocity.set(vel.x, vel.y, vel.z);
    const len = Math.hypot(vel.x, vel.z) || 1;
    b.angularVelocity.set((vel.z / len) * this.d.throw_spin, 0, (-vel.x / len) * this.d.throw_spin);
  }

  /**
   * Loose props telekinesis could lift near (x, z) on the floor at height y: within range, weighing
   * minMass to maxMass (kg), not already held or in flight; nearest first.
   */
  liftable(x: number, z: number, y: number, range: number, minMass: number, maxMass: number): Prop[] {
    return this.props
      .filter(p => !p.held && !p.grip && !p.flying && p.body.mass >= minMass && p.body.mass <= maxMass
        && Math.abs(p.body.position.y - p.half - y) < 1.2 && Math.hypot(p.body.position.x - x, p.body.position.z - z) <= range)
      .sort((p, q) => Math.hypot(p.body.position.x - x, p.body.position.z - z) - Math.hypot(q.body.position.x - x, q.body.position.z - z));
  }

  /** Holds a prop floating with its middle at `at` (telekinesis); moving `at` moves it smoothly. */
  grip(p: Prop, at: THREE.Vector3): void {
    p.grip = at.clone();
    p.body.type = CANNON.Body.KINEMATIC;
    p.body.wakeUp();
  }

  /** Lets go of a held prop: it drops where it floats. */
  letGo(p: Prop): void {
    if (!p.grip) return;
    p.grip = undefined;
    p.body.type = CANNON.Body.DYNAMIC;
    p.body.velocity.set(0, 0, 0);
    p.body.wakeUp();
  }

  /** Registers someone who walks the house. */
  addPerson(who: object): void {
    const r = this.d.person_radius, h = this.d.person_height;
    const body = new CANNON.Body({ mass: 0, type: CANNON.Body.KINEMATIC, allowSleep: false, collisionFilterGroup: GROUP.person, collisionFilterMask: GROUP.prop });
    for (const y of [r, h / 2, h - r]) body.addShape(new CANNON.Sphere(r), new CANNON.Vec3(0, y, 0));
    body.collisionResponse = false;
    this.world.addBody(body);
    this.people.set(who, { body, last: null, tripAt: -Infinity, touching: new Set(), near: new Set() });
  }

  /**
   * Moves a person's capsule to where they stand. Only a runner shoves things (walking people
   * step round clutter, as in The Sims); anyone limp, gone or seated has no capsule.
   */
  movePerson(who: object, at: THREE.Vector3, dt: number, running: boolean): void {
    const p = this.people.get(who);
    if (!p) return;
    const b = p.body;
    if (p.last && dt > 0) b.velocity.set((at.x - p.last.x) / dt, (at.y - p.last.y) / dt, (at.z - p.last.z) / dt);
    b.position.set(at.x, at.y, at.z);
    b.collisionResponse = running;
    p.last = at.clone();
  }

  /** Advances the world one fixed step, keeps meshes and bodies in step, and reports trips. */
  step(dt: number): Trip[] {
    this.time += dt;
    // Objects an effect is animating (levitate, possess, a slam) follow their mesh, as kinematic
    // bodies whose speed carries on when the effect lets go.
    for (const p of this.props) {
      const busy = !!p.piece.obj?.busy, b = p.body, g = p.piece.group;
      if (busy) {
        if (!p.held) { b.type = CANNON.Body.KINEMATIC; b.wakeUp(); p.held = true; }
        const up = new THREE.Vector3(0, p.half, 0).applyQuaternion(g.quaternion);
        p.prev.copy(b.position);
        b.position.set(g.position.x + up.x, g.position.y + up.y, g.position.z + up.z);
        b.quaternion.set(g.quaternion.x, g.quaternion.y, g.quaternion.z, g.quaternion.w);
        b.velocity.set((b.position.x - p.prev.x) / dt, (b.position.y - p.prev.y) / dt, (b.position.z - p.prev.z) / dt);
      } else if (p.held) {
        b.type = CANNON.Body.DYNAMIC; b.wakeUp(); p.held = false;
      } else if (p.grip) {
        // Telekinesis: glide toward the grip point, turning slowly in the bubble.
        const k = this.d.telekinesis.follow;
        b.velocity.set((p.grip.x - b.position.x) * k, (p.grip.y - b.position.y) * k, (p.grip.z - b.position.z) * k);
        b.angularVelocity.set(0, this.d.telekinesis.spin, 0);
        b.wakeUp();
      }
    }
    this.world.step(dt);
    for (const p of this.props) {
      if (p.held || p.body.sleepState === CANNON.Body.SLEEPING) continue;
      const b = p.body, g = p.piece.group;
      g.quaternion.set(b.quaternion.x, b.quaternion.y, b.quaternion.z, b.quaternion.w);
      const up = new THREE.Vector3(0, p.half, 0).applyQuaternion(g.quaternion);
      g.position.set(b.position.x - up.x, b.position.y - up.y, b.position.z - up.z);
      if (p.piece.obj) p.piece.obj.tipped = up.y < p.half * 0.6;
      if (p.flying && this.time - (p.flyingAt ?? 0) > this.d.stagger.hit.min_air && b.velocity.length() < this.d.stagger.hit.landed_speed) p.flying = false; // landed
    }
    return this.trips();
  }

  /**
   * A thrown thing striking someone: the heavier and faster, the less balance it leaves them
   * (stagger.hit strength less per_momentum per kg m/s, never under min_strength).
   */
  private hit(who: object, b: CANNON.Body, v: THREE.Vector3): Trip {
    const h = this.d.stagger.hit, momentum = b.mass * v.length();
    const strength = Math.max(h.min_strength, Math.min(1, h.strength - momentum * h.per_momentum));
    return { who, kind: 'hit', dir: v.clone().setY(0).normalize(), strength, momentum };
  }

  /** People knocked off balance this step: runners into loose things, anyone into flying things. */
  private trips(): Trip[] {
    const out: Trip[] = [];
    const st = this.d.stagger;
    for (const [who, p] of this.people) {
      // Loose things touching them now; only one they were not already touching can trip or bump
      // them (not the chair they are getting up from).
      const was = p.near;
      p.near = new Set();
      for (const c of this.world.contacts) {
        const other = c.bi === p.body ? c.bj : c.bj === p.body ? c.bi : null;
        if (other) p.near.add(other);
      }
      const run0 = new THREE.Vector3(p.body.velocity.x, 0, p.body.velocity.z);
      const solid = this.intoSolid(p, run0, run0.length()); // kept up to date even while cooling down
      if (this.time - p.tripAt < this.d.trip.cooldown) continue;
      if (solid) { solid.who = who; p.tripAt = this.time; out.push(solid); continue; }
      const run = new THREE.Vector3(p.body.velocity.x, 0, p.body.velocity.z), speed = run.length();
      for (const c of this.world.contacts) {
        const other = c.bi === p.body ? c.bj : c.bj === p.body ? c.bi : null;
        if (!other || other.type !== CANNON.Body.DYNAMIC) continue;
        const flying = new THREE.Vector3(other.velocity.x, other.velocity.y, other.velocity.z);
        let hit: Trip | null = null;
        if (this.byBody.get(other)?.flying) hit = this.hit(who, other, flying);
        else if (p.body.collisionResponse && speed >= this.d.trip.min_speed && !was.has(other)) {
          other.updateAABB();
          const low = other.aabb.upperBound.y - p.body.position.y <= this.d.trip.max_height;
          if (low) hit = { who, kind: 'trip', dir: run.clone() };
          else if (other.mass >= st.bump.min_mass) hit = { who, kind: 'bump', dir: run.clone() };
        }
        if (!hit) continue;
        hit.dir.normalize();
        p.tripAt = this.time;
        out.push(hit);
        break;
      }
    }
    return out;
  }

  /**
   * A person's capsule against the big furniture people cannot shove: thrown at them, it hits; run
   * into, a low piece trips them and a tall one bumps them, harder the faster they were going.
   * Only a piece they have just come into contact with, heading into it, counts: someone getting
   * up out of an armchair is not running into it.
   */
  private intoSolid(p: Person, run: THREE.Vector3, speed: number): Trip | null {
    const st = this.d.stagger, r = this.d.person_radius, h = this.d.person_height, person = p.body, at = person.position;
    let found: Trip | null = null;
    for (const b of this.solids) {
      b.updateAABB();
      const half = (b.shapes[0] as CANNON.Box).halfExtents;
      const local = b.pointToLocalFrame(new CANNON.Vec3(at.x, b.position.y, at.z));
      const touches = !(b.aabb.upperBound.y < at.y || b.aabb.lowerBound.y > at.y + h)
        && Math.abs(local.x) <= half.x + r && Math.abs(local.z) <= half.z + r && Math.abs(local.y) <= half.y + r;
      const fresh = touches && !p.touching.has(b);
      if (touches) p.touching.add(b); else p.touching.delete(b);
      if (!fresh || found) continue;
      const flying = new THREE.Vector3(b.velocity.x, b.velocity.y, b.velocity.z);
      // Only something thrown hits them: a piece an effect shook (a knock, a slam) doesn't.
      if (this.byBody.get(b)?.flying) { found = this.hit(person, b, flying); continue; }
      if (!person.collisionResponse || speed < this.d.trip.min_speed) continue;
      const dir = run.clone().normalize();
      const toward = new THREE.Vector3(b.position.x - at.x, 0, b.position.z - at.z);
      if (toward.dot(dir) <= 0) continue; // brushing past, or moving away
      if (b.aabb.upperBound.y - at.y <= this.d.trip.max_height) { found = { who: person, kind: 'trip', dir }; continue; }
      const strength = Math.max(st.bump.solid_min, Math.min(1, st.bump.strength - (speed - this.d.trip.min_speed) * st.bump.solid_per_speed));
      found = { who: person, kind: 'bump', dir, strength };
    }
    return found;
  }
}
