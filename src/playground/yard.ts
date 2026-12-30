// The yard: the physics world, the things in it, and the hand that grabs and throws them. The
// impact effects come only from the bridge in src/impact-rapier/: nothing here calls hit().

import RAPIER from '@dimforge/rapier3d-compat';
import * as THREE from 'three';
import { RapierImpacts, type ImpactSink, type RapierImpactsOptions } from '../impact-rapier';
import type { ImpactLibrary } from '../impact';
import { buildPart, turned, type Part } from './parts';

export interface ThingData { id: string; at: number[]; turn: number[]; fixed: boolean; friction: number; bounce: number; parts: Part[] }
/** data/playground_scene.json. Metres, kilograms, seconds, newtons. */
export interface SceneData {
  gravity: number;
  /** The force at which a slide sounds its loudest. */
  full_force: number;
  hand_speed: number;
  throw_speed: number;
  /** Thrown rocks kept; past this the oldest goes. */
  max_thrown: number;
  camera: { position: number[]; target: number[] };
  bodies: ThingData[];
}

interface Thing { id: string; body: RAPIER.RigidBody; colliders: RAPIER.Collider[]; model: THREE.Group }
interface Hold { thing: Thing; hand: RAPIER.RigidBody; joint: RAPIER.ImpulseJoint; grip: THREE.Vector3; plane: THREE.Plane; to: THREE.Vector3 }

const SUBSTEPS = 2; // two short steps a frame, so fast things overlap less before they are caught
const SETTLE_STEPS = 240; // the things come to rest, unheard, before the player sees them
const REACH = { x: 4.2, low: 0.06, high: 2.8, back: -3.3, front: 4.2 }; // where the hand may go
const STRETCH = 0.3; // metres the hand may get ahead of what it holds, so it cannot force it through a wall
const HELD_DAMPING = 4, FREE_DAMPING = 0.15;
const FLING = 0.8; // the share of an upward flick that sends a thing away from the camera
const ROCK_FROM = new THREE.Vector3(0.3, 1.8, 4.1);
const AIMS = [[-0.4, 1.0, -1.9], [2.1, 1.0, -1.7], [-2.7, 0.6, -2.0]].map(a => new THREE.Vector3().fromArray(a)); // window, crates, barrels

export class Yard {
  private readonly world: RAPIER.World;
  private readonly bridge: RapierImpacts;
  private readonly things: Thing[] = [];
  private readonly thrown: Thing[] = [];
  private hold: Hold | null = null;
  private throws = 0;
  private settled = false;

  constructor(private readonly scene: THREE.Object3D, private readonly data: SceneData, impacts: ImpactSink, library: ImpactLibrary, onHit: RapierImpactsOptions['onHit']) {
    this.world = new RAPIER.World({ x: 0, y: -data.gravity, z: 0 });
    const heard: ImpactSink = {
      hit: c => (this.settled ? impacts.hit(c) : null),
      scrape: (c, pressure) => (this.settled ? impacts.scrape(c, pressure) : null),
    };
    this.bridge = new RapierImpacts(this.world, heard, library, { fullForce: data.full_force, onHit });
    // Unseen and unlabelled, so silent: they only keep things in the yard.
    for (const [x, y, z, w, h, d] of [[0, 2, 5, 6, 4, 0.4], [0, 5.4, 0.5, 6, 0.4, 6], [-5, 3, 0.5, 0.31, 3, 6], [5, 3, 0.5, 0.31, 3, 6], [0, 3, -4, 6, 3, 0.31]]) {
      this.world.createCollider(RAPIER.ColliderDesc.cuboid(w, h, d).setTranslation(x, y, z));
    }
    data.bodies.forEach((b, i) => this.add(b, i));
    for (let i = 0; i < SETTLE_STEPS; i++) this.substep(1 / 120);
    this.settled = true;
  }

  get count(): number { return this.things.length; }
  get holding(): string | null { return this.hold?.thing.id ?? null; }

  /** Where a thing is, for the checks. */
  positionOf(id: string): THREE.Vector3 | null { return this.things.find(t => t.id === id)?.model.position.clone() ?? null; }

  step(dt: number): void { for (let i = 0; i < SUBSTEPS; i++) this.substep(dt / SUBSTEPS); }

  /** The loose thing a ray meets first, or null. */
  find(ray: THREE.Raycaster): { thing: Thing; point: THREE.Vector3 } | null {
    const [first] = ray.intersectObjects(this.things.map(t => t.model), true);
    if (!first) return null;
    const thing = this.things.find(t => { let at: THREE.Object3D | null = first.object; while (at && at !== t.model) at = at.parent; return !!at; });
    return thing && !thing.body.isFixed() ? { thing, point: first.point } : null;
  }

  /** Takes hold of what is under the ray. False when there is nothing loose there. */
  grab(ray: THREE.Raycaster, camera: THREE.Camera): boolean {
    this.release();
    const found = this.find(ray);
    if (!found) return false;
    const { thing, point } = found, grip = thing.model.worldToLocal(point.clone());
    const hand = this.world.createRigidBody(RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(point.x, point.y, point.z));
    const joint = this.world.createImpulseJoint(RAPIER.JointData.spherical({ x: 0, y: 0, z: 0 }, grip), hand, thing.body, true);
    thing.body.setAngularDamping(HELD_DAMPING);
    const plane = new THREE.Plane().setFromNormalAndCoplanarPoint(camera.getWorldDirection(new THREE.Vector3()), point);
    this.hold = { thing, hand, joint, grip, plane, to: point.clone() };
    return true;
  }

  /** Moves the hand to where the ray crosses the plane it holds in. */
  drag(ray: THREE.Raycaster): void {
    const { hold } = this;
    if (!hold || !ray.ray.intersectPlane(hold.plane, hold.to)) return;
    hold.to.set(THREE.MathUtils.clamp(hold.to.x, -REACH.x, REACH.x), THREE.MathUtils.clamp(hold.to.y, REACH.low, REACH.high), THREE.MathUtils.clamp(hold.to.z, REACH.back, REACH.front));
  }

  /** Moves the held thing away from the camera, or nearer with a negative distance. */
  push(distance: number, ray: THREE.Raycaster): void {
    if (!this.hold) return;
    this.hold.plane.constant -= distance;
    this.drag(ray);
  }

  /** Lets go. The thing keeps its speed, and an upward flick also sends it away from the camera. */
  release(): void {
    const { hold } = this;
    if (!hold) return;
    this.hold = null;
    const { body } = hold.thing, v = body.linvel(), speed = new THREE.Vector3(v.x, v.y, v.z);
    const away = hold.plane.normal.clone().setY(0).normalize();
    speed.addScaledVector(away, FLING * Math.max(0, speed.y)).clampLength(0, this.data.throw_speed * 1.3);
    this.world.removeImpulseJoint(hold.joint, true);
    this.world.removeRigidBody(hold.hand);
    body.setLinvel(speed, true);
    body.setAngularDamping(FREE_DAMPING);
  }

  /** Throws a rock into the yard: at the window, the crates and the barrels in turn. */
  throwRock(): void {
    const n = this.throws++;
    const rock: ThingData = { id: `thrown_${n}`, at: ROCK_FROM.toArray(), turn: [0, n * 50, 0], fixed: false, friction: 0.7, bounce: 0.15,
      parts: [{ impact: 'rock', shape: 'rock', size: [0.12], at: [0, 0, 0], turn: [0, 0, 0], mass: 3 }] };
    const thing = this.add(rock, 100 + n), to = AIMS[n % AIMS.length].clone().sub(ROCK_FROM), time = to.length() / this.data.throw_speed;
    const velocity = to.divideScalar(time).setY(to.y + this.data.gravity * time / 2); // up a little, to land on the aim
    thing.body.setLinvel(velocity, true);
    thing.body.setAngvel({ x: -5, y: 1, z: 2 }, true);
    this.thrown.push(thing);
    if (this.thrown.length > this.data.max_thrown) this.remove(this.thrown.shift()!);
  }

  dispose(): void {
    this.release();
    for (const t of [...this.things]) this.remove(t);
    this.bridge.dispose();
    this.world.free();
  }

  private add(data: ThingData, seed: number): Thing {
    const turn = turned(data.turn), [x, y, z] = data.at;
    const desc = (data.fixed ? RAPIER.RigidBodyDesc.fixed() : RAPIER.RigidBodyDesc.dynamic()).setTranslation(x, y, z).setRotation(turn).setAngularDamping(FREE_DAMPING).setCcdEnabled(!data.fixed);
    const body = this.world.createRigidBody(desc), model = new THREE.Group();
    const thing: Thing = { id: data.id, body, colliders: [], model };
    model.userData.fixed = data.fixed;
    data.parts.forEach((p, i) => {
      const part = buildPart(p, seed * 10 + i);
      const collider = this.world.createCollider(part.shape.setFriction(data.friction).setRestitution(data.bounce), body);
      model.add(part.model);
      this.bridge.add(collider, part.model);
      thing.colliders.push(collider);
    });
    this.scene.add(model);
    this.things.push(thing);
    this.place(thing);
    return thing;
  }

  private remove(thing: Thing): void {
    if (this.hold?.thing === thing) this.release();
    this.things.splice(this.things.indexOf(thing), 1);
    for (const c of thing.colliders) this.bridge.remove(c);
    this.world.removeRigidBody(thing.body);
    // Marks left on it share a shape with other marks; three.js uploads that again when next drawn.
    thing.model.traverse(o => { if (o instanceof THREE.Mesh) (o.geometry as THREE.BufferGeometry).dispose(); });
    thing.model.removeFromParent();
  }

  private substep(dt: number): void {
    this.world.timestep = dt;
    this.moveHand(dt);
    this.bridge.step(() => this.things.forEach(t => { if (!t.body.isFixed() && !t.body.isSleeping()) this.place(t); }));
  }

  private place(t: Thing): void {
    const p = t.body.translation(), q = t.body.rotation();
    t.model.position.set(p.x, p.y, p.z);
    t.model.quaternion.set(q.x, q.y, q.z, q.w);
    t.model.updateMatrixWorld();
  }

  private moveHand(dt: number): void {
    const { hold } = this;
    if (!hold) return;
    const now = hold.hand.translation(), from = new THREE.Vector3(now.x, now.y, now.z);
    const next = hold.to.clone().sub(from).clampLength(0, this.data.hand_speed * dt).add(from);
    const grip = hold.thing.model.localToWorld(hold.grip.clone());
    next.sub(grip).clampLength(0, STRETCH).add(grip);
    hold.hand.setNextKinematicTranslation(next);
  }
}
