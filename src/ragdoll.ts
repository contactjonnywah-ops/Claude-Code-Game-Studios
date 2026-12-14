// Ragdolls: a body that physics moves. Alive, it is an active ragdoll in the manner of Endorphin:
// muscles drive each limb toward a target pose (arms windmilling for balance), the torso fights to
// stay upright, and a trailing foot steps under the body when it is knocked off balance. Past a
// tipping point strength gives out: the arms reach out to break the fall, the body goes down, and
// later gets back up. Dead, it is limp (a fall down the stairs). A rigged model gets a body per
// limb, joined at the joints; a code-drawn person falls as one stiff body. Tuning in
// data/physics.json, ragdoll and active.

import * as CANNON from 'cannon-es';
import * as THREE from 'three';
import { GROUP, type Physics } from './physics';

/** One limb: the bone it drives, the bone its far end reaches, its parent limb and thickness. */
const LIMBS: { bone: string; end: string; parent?: string; r: 'limb' | 'torso' | 'head'; arm?: boolean }[] = [
  { bone: 'Hips', end: 'Spine1', r: 'torso' },
  { bone: 'Spine1', end: 'Neck', parent: 'Hips', r: 'torso' },
  { bone: 'Head', end: 'HeadTop_End', parent: 'Spine1', r: 'head' },
  { bone: 'LeftArm', end: 'LeftForeArm', parent: 'Spine1', r: 'limb', arm: true },
  { bone: 'LeftForeArm', end: 'LeftHand', parent: 'LeftArm', r: 'limb', arm: true },
  { bone: 'RightArm', end: 'RightForeArm', parent: 'Spine1', r: 'limb', arm: true },
  { bone: 'RightForeArm', end: 'RightHand', parent: 'RightArm', r: 'limb', arm: true },
  { bone: 'LeftUpLeg', end: 'LeftLeg', parent: 'Hips', r: 'limb' },
  { bone: 'LeftLeg', end: 'LeftFoot', parent: 'LeftUpLeg', r: 'limb' },
  { bone: 'RightUpLeg', end: 'RightLeg', parent: 'Hips', r: 'limb' },
  { bone: 'RightLeg', end: 'RightFoot', parent: 'RightUpLeg', r: 'limb' },
];

interface Part { bone: THREE.Bone; body: CANNON.Body; half: number; arm: boolean; parent: Part | null }

/** What a ragdoll is doing: keeping its feet, down and still, or back in balance. */
export type RagdollState = 'active' | 'down' | 'recovered';

const toCannon = (v: THREE.Vector3): CANNON.Vec3 => new CANNON.Vec3(v.x, v.y, v.z);

const boneName = (p: Part): string => p.bone.name.replace(/^mixamorig:?/, '');

/** A body physics moves. step() before the physics step; apply() after the body is drawn. */
export class Ragdoll {
  private parts: Part[] = [];
  private joints: CANNON.Constraint[] = [];
  /** A code-drawn body falls as one block. */
  private block: { body: CANNON.Body; half: number } | null = null;
  private time = 0;
  private still = 0;
  /** Muscle strength, 0 limp to 1; it drains while they lean too far. */
  private strength: number;
  /** True once strength has given out: going down, arms braced. */
  private gaveUp: boolean;
  private calm = 0;
  private stepAt = -Infinity;
  private lastFoot = '';
  /** Each body's own direction that pointed up as they stood (bones are not drawn upright). */
  private upright = new Map<CANNON.Body, CANNON.Vec3>();
  /** Dead weight: no muscles at all (a body that died). */
  private limpOnly: boolean;
  /** The direction of the fall, for the arms to reach toward. */
  private dir: THREE.Vector3;

  /**
   * Starts a ragdoll from the body as it stands now. bones: a rig's bones by name (without the
   * mixamorig prefix), or null for a code-drawn body. vel: how they were moving; push: the shove
   * that knocks them over; strength: balance to start with (0 limp); sweep: m/s the legs are
   * caught and pulled back against the push (a trip), while the upper body carries on.
   */
  constructor(private physics: Physics, private body: THREE.Group, bones: Map<string, THREE.Bone> | null, vel: THREE.Vector3, push: THREE.Vector3, strength = 0, sweep = 0) {
    const d = physics.d.ragdoll, world = physics.world;
    this.strength = strength;
    this.gaveUp = strength <= physics.d.active.give_up;
    this.limpOnly = strength <= 0;
    this.dir = push.clone().setY(0).normalize();
    body.updateMatrixWorld(true);
    const make = (shape: CANNON.Shape, mass: number, pos: THREE.Vector3, quat: THREE.Quaternion): CANNON.Body => {
      const b = new CANNON.Body({ mass, shape, material: physics.material, linearDamping: 0.05, angularDamping: 0.3,
        collisionFilterGroup: GROUP.ragdoll, collisionFilterMask: GROUP.world | GROUP.prop | GROUP.solid });
      b.position.copy(toCannon(pos));
      b.quaternion.set(quat.x, quat.y, quat.z, quat.w);
      b.velocity.copy(toCannon(vel.clone().add(push)));
      world.addBody(b);
      return b;
    };
    const rigged = bones && LIMBS.every(l => bones.has(l.bone) && bones.has(l.end));
    if (!rigged) {
      const half = 0.85, q = body.getWorldQuaternion(new THREE.Quaternion());
      const centre = new THREE.Vector3(0, half, 0).applyQuaternion(q).add(body.getWorldPosition(new THREE.Vector3()));
      const b = make(new CANNON.Box(new CANNON.Vec3(0.22, half, 0.14)), d.mass, centre, q);
      // Topple: the top goes with the push, the feet stay.
      b.angularVelocity.set(this.dir.z * 4, 0, -this.dir.x * 4);
      this.block = { body: b, half };
      return;
    }
    const radius = { limb: d.limb_radius, torso: d.torso_radius, head: d.head_radius };
    const byBone = new Map<string, Part>();
    const share = d.mass / LIMBS.length;
    for (const l of LIMBS) {
      const bone = bones.get(l.bone)!, end = bones.get(l.end)!;
      const a = bone.getWorldPosition(new THREE.Vector3()), b = end.getWorldPosition(new THREE.Vector3());
      const half = Math.max(0.05, a.distanceTo(b) / 2);
      // A body's frame is its bone's: Mixamo bones point along +Y to their child.
      const q = bone.getWorldQuaternion(new THREE.Quaternion());
      const shape = l.r === 'head' ? new CANNON.Sphere(radius.head) : new CANNON.Box(new CANNON.Vec3(radius[l.r], half, radius[l.r]));
      const centre = new THREE.Vector3(0, half, 0).applyQuaternion(q).add(a);
      const mass = share * (l.r === 'torso' ? 2 : 1);
      const part: Part = { bone, body: make(shape, mass, centre, q), half, arm: !!l.arm, parent: l.parent ? byBone.get(l.parent)! : null };
      this.parts.push(part);
      byBone.set(l.bone, part);
      if (l.parent) {
        const parent = byBone.get(l.parent)!;
        const pivot = toCannon(a);
        const c = new CANNON.ConeTwistConstraint(parent.body, part.body, {
          pivotA: parent.body.pointToLocalFrame(pivot), pivotB: new CANNON.Vec3(0, -half, 0),
          axisA: parent.body.vectorToLocalFrame(toCannon(b.clone().sub(a).normalize())), axisB: new CANNON.Vec3(0, 1, 0),
          angle: (d.joint_angle_deg * Math.PI) / 180, twistAngle: (d.twist_angle_deg * Math.PI) / 180, collideConnected: false,
        });
        world.addConstraint(c);
        this.joints.push(c);
      }
    }
    for (const p of this.parts) this.upright.set(p.body, p.body.quaternion.inverse().vmult(new CANNON.Vec3(0, 1, 0)));
    // The fall: the upper body pitches the way of the push.
    const chest = byBone.get('Spine1')!.body, head = byBone.get('Head')!.body;
    for (const b of [chest, head]) b.velocity.vadd(toCannon(push.clone().multiplyScalar(0.6)), b.velocity);
    if (sweep > 0) for (const p of this.parts) if (/Leg$/.test(boneName(p))) p.body.velocity.copy(toCannon(this.dir.clone().multiplyScalar(-sweep)));
  }

  /** Where the hips (or the block's base) are now. */
  get hips(): THREE.Vector3 {
    const b = this.block?.body ?? this.parts[0].body;
    return new THREE.Vector3(b.position.x, b.position.y, b.position.z);
  }

  /** For checks: strength left and the chest's lean from upright (degrees). */
  get info(): { strength: number; lean: number; hips: number } {
    const lean = (b?: CANNON.Body): number => b ? +(Math.acos(Math.min(1, b.quaternion.vmult(this.upright.get(b) ?? new CANNON.Vec3(0, 1, 0)).y)) * 180 / Math.PI).toFixed(1) : 0;
    return { strength: +this.strength.toFixed(2), lean: lean(this.parts[0]?.body), hips: lean(this.parts[1]?.body) };
  }

  /** True while it has the strength to fight for balance (the target pose is then Windmill, else Brace). */
  get balancing(): boolean { return !this.gaveUp; }

  /**
   * The target pose for the muscles: each limb bone's rotation relative to its parent limb's bone,
   * read from a skeleton the animation has just posed.
   */
  static relative(bones: Map<string, THREE.Bone>): Map<string, THREE.Quaternion> {
    const out = new Map<string, THREE.Quaternion>();
    for (const l of LIMBS) {
      if (!l.parent) continue;
      const b = bones.get(l.bone), p = bones.get(l.parent);
      if (!b || !p) continue;
      out.set(l.bone, p.getWorldQuaternion(new THREE.Quaternion()).invert().multiply(b.getWorldQuaternion(new THREE.Quaternion())));
    }
    return out;
  }

  /**
   * One step of control before the physics step: muscles toward the target pose, balance, catch
   * steps, and the strength draining or returning. Reports when they are down and still, or have
   * kept their feet.
   */
  step(dt: number, target?: Map<string, THREE.Quaternion>): RagdollState {
    const d = this.physics.d.ragdoll, a = this.physics.d.active;
    this.time += dt;
    const bodies = this.block ? [this.block.body] : this.parts.map(p => p.body);
    if (this.block) return this.rest(dt, bodies) ? 'down' : 'active';

    const hips = this.parts[0], chest = this.parts[1];
    const up = (b: CANNON.Body): THREE.Vector3 => { const v = b.quaternion.vmult(this.upright.get(b) ?? new CANNON.Vec3(0, 1, 0)); return new THREE.Vector3(v.x, v.y, v.z); };
    // Lean is the hips' tilt: the chest follows them through its muscles.
    const lean = Math.acos(Math.min(1, up(hips.body).y)) * 180 / Math.PI;

    // Strength drains while they lean past the tipping point, and returns while they hold it.
    if (!this.gaveUp) {
      this.strength = lean > a.lose_angle_deg ? this.strength - a.decay * dt : Math.min(1, this.strength + a.regain * dt);
      if (this.strength <= a.give_up) { this.gaveUp = true; this.strength = 0; }
    }
    const s = this.strength;
    // Balance needs more than half-strength muscles: a shaken body steadies itself far worse.
    const grip = s * s;

    // Muscles: each limb toward the target pose relative to its parent body, a damped spring
    // whose torque the parent takes back (so a body cannot lift itself by its own limbs).
    if (target && !this.limpOnly) for (const p of this.parts) {
      const rel = target.get(boneName(p));
      if (!rel || !p.parent) continue;
      const k = this.gaveUp ? (p.arm || boneName(p) === 'Head' ? a.protect : 0) : s;
      if (k <= 0) continue;
      const pq = p.parent.body.quaternion, want = new THREE.Quaternion(pq.x, pq.y, pq.z, pq.w).multiply(rel);
      this.spring(p.body, want, a.joint_freq, k, p.parent.body);
    }
    if (!this.gaveUp && s > 0) {
      // Balance: the hips steered upright (a hand of god, as active-ragdoll games use;
      // their heading is left free), and most of the body's weight carried while the feet are down.
      for (const p of [hips]) {
        const u = up(p.body), turn = new THREE.Quaternion().setFromUnitVectors(u, new THREE.Vector3(0, 1, 0));
        const q = p.body.quaternion, want = turn.multiply(new THREE.Quaternion(q.x, q.y, q.z, q.w));
        this.spring(p.body, want, a.balance_freq, grip, undefined, true);
      }
      const feet = this.feet();
      const ground = Math.min(feet[0].y, feet[1].y);
      // ...and stacked over the feet: hips and chest drift back over the midpoint between them.
      const mid = feet[0].clone().add(feet[1]).multiplyScalar(0.5), pull = Math.min(1, a.balance_blend * grip);
      for (const p of [hips, chest]) {
        const v = p.body.velocity;
        v.x += ((mid.x - p.body.position.x) * a.balance_pull - v.x) * pull;
        v.z += ((mid.z - p.body.position.z) * a.balance_pull - v.z) * pull;
      }
      if (hips.body.position.y - ground < a.stand_height * 1.15) {
        for (const p of this.parts) p.body.applyForce(new CANNON.Vec3(0, p.body.mass * this.physics.d.gravity * a.hip_assist * grip, 0));
      }
      this.catchStep(dt, feet);
    }
    if (this.time < 0.6 && this.gaveUp && !this.limpOnly) for (const p of this.parts) if (p.arm) {
      p.body.applyForce(new CANNON.Vec3(this.dir.x * d.brace_torque, -d.brace_torque * 0.3, this.dir.z * d.brace_torque));
    }

    // Kept their feet: upright and slowing for a moment.
    const slow = bodies.every(b => b.velocity.length() < d.rest_speed * 4);
    this.calm = !this.gaveUp && lean < a.recover_angle_deg && slow ? this.calm + dt : 0;
    if (this.calm >= a.recover_time && this.time > 0.4) return 'recovered';
    if (this.time >= d.max_time && !this.gaveUp) { this.gaveUp = true; this.strength = 0; } // too long wobbling: down they go
    return this.gaveUp && this.rest(dt, bodies) ? 'down' : 'active';
  }

  /** True once the bodies have lain still for rest_time (or the clock ran out). */
  private rest(dt: number, bodies: CANNON.Body[]): boolean {
    const d = this.physics.d.ragdoll;
    const fast = bodies.some(b => b.velocity.length() > d.rest_speed);
    this.still = fast ? 0 : this.still + dt;
    return this.still >= d.rest_time || this.time >= d.max_time * 2;
  }

  /**
   * Turns body toward want (world) at a velocity level: its spin relative to its parent is blended
   * toward the spin that would close the gap at freq, by blend × strength k each step. Steering
   * velocities, not torques, keeps light limbs stable at 60 steps a second.
   */
  private spring(body: CANNON.Body, want: THREE.Quaternion, freq: number, k: number, parent?: CANNON.Body, onlyTilt = false): void {
    const q = body.quaternion, err = want.clone().multiply(new THREE.Quaternion(q.x, q.y, q.z, q.w).invert());
    if (err.w < 0) err.set(-err.x, -err.y, -err.z, -err.w);
    const angle = 2 * Math.acos(Math.min(1, err.w)), sin = Math.sqrt(Math.max(0, 1 - err.w * err.w));
    const axis = sin > 1e-4 ? new THREE.Vector3(err.x / sin, err.y / sin, err.z / sin) : new THREE.Vector3();
    const pw = parent?.angularVelocity ?? new CANNON.Vec3(), w = body.angularVelocity;
    const blend = Math.min(1, k * (onlyTilt ? this.physics.d.active.balance_blend : this.physics.d.active.joint_blend));
    const tx = pw.x + axis.x * angle * freq, ty = pw.y + axis.y * angle * freq, tz = pw.z + axis.z * angle * freq;
    w.x += (tx - w.x) * blend;
    if (!onlyTilt) w.y += (ty - w.y) * blend;
    w.z += (tz - w.z) * blend;
  }

  /** Where the feet are: the lower ends of the shins. */
  private feet(): THREE.Vector3[] {
    return ['LeftLeg', 'RightLeg'].map(n => {
      const p = this.parts.find(q => boneName(q) === n)!, b = p.body;
      const end = b.pointToWorldFrame(new CANNON.Vec3(0, p.half, 0));
      return new THREE.Vector3(end.x, end.y, end.z);
    });
  }

  /** A catch step: when the hips are past the feet, the trailing foot swings under them. */
  private catchStep(dt: number, feet: THREE.Vector3[]): void {
    const a = this.physics.d.active, hips = this.parts[0].body;
    if (this.time - this.stepAt < a.step_cooldown) return;
    const mid = feet[0].clone().add(feet[1]).multiplyScalar(0.5);
    const off = new THREE.Vector3(hips.position.x - mid.x, 0, hips.position.z - mid.z);
    if (off.length() < a.step_dist) return;
    const dir = off.clone().normalize();
    // The foot furthest behind the lean steps (alternating when they are level).
    const behind = feet.map(f => new THREE.Vector3(f.x - hips.position.x, 0, f.z - hips.position.z).dot(dir));
    let side = behind[0] < behind[1] ? 'Left' : 'Right';
    if (Math.abs(behind[0] - behind[1]) < 0.05) side = this.lastFoot === 'Left' ? 'Right' : 'Left';
    this.lastFoot = side;
    this.stepAt = this.time;
    for (const n of [`${side}UpLeg`, `${side}Leg`]) {
      const b = this.parts.find(q => boneName(q) === n)!.body;
      b.velocity.set(hips.velocity.x + dir.x * a.step_speed, a.step_lift * (n.endsWith('UpLeg') ? 0.5 : 1), hips.velocity.z + dir.z * a.step_speed);
    }
    void dt;
  }

  /** Poses the bones (or the stiff body) from the physics bodies. Call after the body is placed. */
  apply(): void {
    if (this.block) {
      const b = this.block.body, q = new THREE.Quaternion(b.quaternion.x, b.quaternion.y, b.quaternion.z, b.quaternion.w);
      this.body.quaternion.copy(q);
      this.body.position.set(b.position.x, b.position.y, b.position.z).sub(new THREE.Vector3(0, this.block.half, 0).applyQuaternion(q));
      return;
    }
    this.body.updateMatrixWorld(true);
    for (const p of this.parts) {
      const b = p.body, world = new THREE.Quaternion(b.quaternion.x, b.quaternion.y, b.quaternion.z, b.quaternion.w);
      const parent = p.bone.parent!;
      const parentQ = parent.getWorldQuaternion(new THREE.Quaternion());
      p.bone.quaternion.copy(parentQ.invert().multiply(world));
      if (p === this.parts[0]) {
        const base = new THREE.Vector3(b.position.x, b.position.y, b.position.z).sub(new THREE.Vector3(0, p.half, 0).applyQuaternion(world));
        p.bone.position.copy(parent.worldToLocal(base));
      }
      p.bone.updateMatrixWorld(true);
    }
  }

  /** Takes the bodies out of the world (getting up, or the round is over). */
  dispose(): void {
    for (const c of this.joints) this.physics.world.removeConstraint(c);
    for (const b of this.block ? [this.block.body] : this.parts.map(p => p.body)) this.physics.world.removeBody(b);
  }
}
