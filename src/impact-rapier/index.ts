// Joins a Rapier physics world to the impact system: each collision becomes a hit() and each
// sliding contact a scrape(). The impact system itself needs no physics engine; a game with
// another one writes its own version of this file.
//
//   const bridge = new RapierImpacts(world, impacts, library);
//   bridge.add(collider, crateMesh);         // crateMesh.userData.impact = 'crate'
//   bridge.step(placeModels);                // instead of world.step(); then impacts.update(dt, camera)
//
// Tested with boxes, balls, cylinders and convex hulls.

import RAPIER from '@dimforge/rapier3d-compat';
import * as THREE from 'three';
import { resolveBody, wear } from '../impact/blend';
import type { Contact, HitPlan, ImpactLibrary, ImpactSystem, ImpactTarget } from '../impact';

/** The part of the impact system the bridge uses. */
export type ImpactSink = Pick<ImpactSystem, 'hit' | 'scrape'>;

export interface RapierImpactsOptions {
  /** The force, in newtons, at which a slide presses as hard as it can. */
  fullForce?: number;
  /** Runs after each hit that produced something. */
  onHit?: (contact: Contact, plan: HitPlan) => void;
}

const CLEAR = 0.003; // metres: how far off a surface to look for something lying on it

interface Motion { linear: THREE.Vector3; angular: THREE.Vector3; centre: THREE.Vector3 }
interface Pair { first: number; second: number }

const vector = (v: RAPIER.Vector): THREE.Vector3 => new THREE.Vector3(v.x, v.y, v.z);
/** A point in a collider's own space, in the world. */
const placed = (local: RAPIER.Vector, on: RAPIER.Collider): THREE.Vector3 => {
  const turn = on.rotation();
  return vector(local).applyQuaternion(new THREE.Quaternion(turn.x, turn.y, turn.z, turn.w)).add(vector(on.translation()));
};

/** Steps the physics world and reports its contacts to the impact system. */
export class RapierImpacts {
  /** The library whose materials decide which side is marked. Set it when the impact system's changes. */
  library: ImpactLibrary;
  private readonly targets = new Map<number, ImpactTarget>();
  private readonly pairs = new Map<string, Pair>();
  private readonly events = new RAPIER.EventQueue(true);
  private readonly before = new Map<number, Motion>();
  private readonly fullForce: number;
  private readonly onHit?: (contact: Contact, plan: HitPlan) => void;

  constructor(private readonly world: RAPIER.World, private readonly impacts: ImpactSink, library: ImpactLibrary, options: RapierImpactsOptions = {}) {
    this.library = library;
    this.fullForce = options.fullForce ?? 60;
    this.onHit = options.onHit;
  }

  /** Says what a collider is: a library id, or the Object3D that carries one. Others stay silent. */
  add(collider: RAPIER.Collider, target: ImpactTarget): void {
    collider.setActiveEvents(RAPIER.ActiveEvents.COLLISION_EVENTS);
    this.targets.set(collider.handle, target);
  }

  /** Forgets a collider. Call it before removing the collider from the world. */
  remove(collider: RAPIER.Collider): void {
    this.targets.delete(collider.handle);
    for (const [key, p] of this.pairs) if (p.first === collider.handle || p.second === collider.handle) this.pairs.delete(key);
  }

  /**
   * Steps the world once. `placeModels` must copy the bodies' new positions to their Object3Ds, so
   * marks land where the contact is.
   */
  step(placeModels: () => void = () => {}): void {
    // By the end of the step a collision has already spent the speed that matters, so keep it now.
    this.before.clear();
    this.world.forEachRigidBody(b => {
      if (!b.isFixed() && !b.isSleeping()) this.before.set(b.handle, { linear: vector(b.linvel()), angular: vector(b.angvel()), centre: vector(b.worldCom()) });
    });
    this.world.step(this.events);
    placeModels();
    this.events.drainCollisionEvents((first, second, started) => {
      const key = `${first}|${second}`;
      if (!started) this.pairs.delete(key);
      else if (this.targets.has(first) && this.targets.has(second)) this.pairs.set(key, { first, second });
    });
    // Every touching pair is looked at, not only new ones: a crate that tips over slams down while
    // its edge has been touching the floor all along.
    for (const p of this.pairs.values()) this.report(p);
  }

  dispose(): void { this.events.free(); }

  /** How fast a body's surface was moving at a point, before the step. */
  private velocityAt(body: RAPIER.RigidBody | null, point: THREE.Vector3): THREE.Vector3 {
    const m = body && this.before.get(body.handle);
    return m ? m.angular.clone().cross(point.clone().sub(m.centre)).add(m.linear) : new THREE.Vector3();
  }

  private report({ first, second }: Pair): void {
    const c1 = this.world.getCollider(first), c2 = this.world.getCollider(second);
    const b1 = c1.parent(), b2 = c2.parent();
    if (!(b1 && this.before.has(b1.handle)) && !(b2 && this.before.has(b2.handle))) return; // nothing moves
    const one = this.targets.get(first)!, two = this.targets.get(second)!;
    const dt = this.world.timestep, still2 = !b2?.isDynamic(), mark2 = this.marksFirst(two, one);
    let fastest: { into: number; point: THREE.Vector3; normal: THREE.Vector3; velocity: THREE.Vector3 } | null = null;
    let impulse = 0;

    this.world.contactPair(c1, c2, (m, flipped) => {
      const normal = vector(m.normal()); // from the first to the second
      if (flipped) normal.negate();
      for (let i = 0; i < m.numContacts(); i++) {
        const push = m.contactImpulse(i), on1 = flipped ? m.localContactPoint2(i) : m.localContactPoint1(i), on2 = flipped ? m.localContactPoint1(i) : m.localContactPoint2(i);
        if (push <= 0 || !on1 || !on2) continue; // Rapier also lists what is merely near
        const p1 = placed(on1, c1), p2 = placed(on2, c2);
        if (this.isCovered(c1, c2, still2 ? p2 : p1, still2 ? normal.clone().negate() : normal, m.contactDist(i))) continue;
        // The two surfaces overlap a little by now: take the point on the one that gets the mark.
        const point = mark2 ? p2 : p1;
        const velocity = this.velocityAt(b2, point).sub(this.velocityAt(b1, point));
        const into = -velocity.dot(normal);
        impulse += push;
        if (!fastest || into > fastest.into) fastest = { into, point, normal, velocity };
      }
    });
    const at = fastest as { into: number; point: THREE.Vector3; normal: THREE.Vector3; velocity: THREE.Vector3 } | null;
    if (!at) return;
    // Debris flies towards `a`, so `a` is the loose thing that came in; of two loose things, the upper.
    const firstCame = still2 || (!!b1?.isDynamic() && at.normal.y < 0);
    const contact: Contact = firstCame
      ? { a: one, b: two, point: at.point, normal: at.normal.negate(), velocity: at.velocity.negate() }
      : { a: two, b: one, point: at.point, normal: at.normal, velocity: at.velocity };
    if (at.into > this.library.settings.min_speed) {
      const plan = this.impacts.hit(contact);
      if (plan) this.onHit?.(contact, plan);
    } else {
      this.impacts.scrape(contact, Math.min(1, impulse / dt / this.fullForce));
    }
  }

  /**
   * True when something else lies on the surface at a contact, or stands between it and what came at it.
   * `surface` is on the side that stayed put, and `out` points away from it.
   */
  private isCovered(c1: RAPIER.Collider, c2: RAPIER.Collider, surface: THREE.Vector3, out: THREE.Vector3, gap: number): boolean {
    const loose = [c1, c2].map(c => c.parent()).filter(b => b?.isDynamic()).map(b => b!.handle);
    const others = (c: RAPIER.Collider): boolean => c.handle !== c1.handle && c.handle !== c2.handle && !loose.includes(c.parent()?.handle ?? -1);
    const ray = new RAPIER.Ray(surface.clone().addScaledVector(out, CLEAR), out);
    return this.world.castRay(ray, Math.max(CLEAR, gap - CLEAR), true, RAPIER.QueryFilterFlags.EXCLUDE_SENSORS, undefined, undefined, undefined, others) !== null;
  }

  /** True when `a` wears more than `b`, and so takes the mark. */
  private marksFirst(a: ImpactTarget, b: ImpactTarget): boolean {
    const body = (t: ImpactTarget) => {
      let at: THREE.Object3D | null = typeof t === 'string' ? null : t;
      while (at && at.userData.impact === undefined) at = at.parent;
      return resolveBody(this.library, String(typeof t === 'string' ? t : at?.userData.impact));
    };
    const ra = body(a), rb = body(b);
    return !!ra && !!rb && wear(ra, rb) > wear(rb, ra);
  }
}
