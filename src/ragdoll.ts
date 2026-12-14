// Ragdolls: a person who trips, or dies on the stairs, goes limp and tumbles with physics, the
// arms flung out to break the fall, then (alive) gets back up. A rigged model gets a body per
// limb, joined at the joints; a code-drawn person falls as one stiff body. Tuning in
// data/physics.json, ragdoll.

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

interface Part { bone: THREE.Bone; body: CANNON.Body; half: number; arm: boolean }

const toCannon = (v: THREE.Vector3): CANNON.Vec3 => new CANNON.Vec3(v.x, v.y, v.z);

/** A body gone limp. step() before the physics step; apply() after the body is drawn. */
export class Ragdoll {
  private parts: Part[] = [];
  private joints: CANNON.Constraint[] = [];
  /** A code-drawn body falls as one block. */
  private block: { body: CANNON.Body; half: number } | null = null;
  private time = 0;
  private still = 0;
  /** The direction of the fall, for the arms to reach toward. */
  private dir: THREE.Vector3;

  /**
   * Starts a ragdoll from the body as it stands now. bones: a rig's bones by name (without the
   * mixamorig prefix), or null for a code-drawn body. vel: how they were moving; push: the shove
   * that knocks them over.
   */
  constructor(private physics: Physics, private body: THREE.Group, bones: Map<string, THREE.Bone> | null, vel: THREE.Vector3, push: THREE.Vector3) {
    const d = physics.d.ragdoll, world = physics.world;
    this.dir = push.clone().setY(0).normalize();
    body.updateMatrixWorld(true);
    const make = (shape: CANNON.Shape, mass: number, pos: THREE.Vector3, quat: THREE.Quaternion): CANNON.Body => {
      const b = new CANNON.Body({ mass, shape, material: physics.material, linearDamping: 0.05, angularDamping: 0.3,
        collisionFilterGroup: GROUP.ragdoll, collisionFilterMask: GROUP.world | GROUP.prop });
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
      const part: Part = { bone, body: make(shape, share * (l.r === 'torso' ? 2 : 1), centre, q), half, arm: !!l.arm };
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
    // The fall: the upper body pitches the way of the push.
    const chest = byBone.get('Spine1')!.body, head = byBone.get('Head')!.body;
    for (const b of [chest, head]) b.velocity.vadd(toCannon(push.clone().multiplyScalar(0.6)), b.velocity);
  }

  /** Where the hips (or the block's base) are now. */
  get hips(): THREE.Vector3 {
    const b = this.block?.body ?? this.parts[0].body;
    return new THREE.Vector3(b.position.x, b.position.y, b.position.z);
  }

  /** Forces for this step: arms reach out the way they are falling. True once at rest. */
  step(dt: number): boolean {
    const d = this.physics.d.ragdoll;
    this.time += dt;
    if (this.time < 0.6) for (const p of this.parts) if (p.arm) {
      p.body.applyForce(new CANNON.Vec3(this.dir.x * d.brace_torque, -d.brace_torque * 0.3, this.dir.z * d.brace_torque));
    }
    const bodies = this.block ? [this.block.body] : this.parts.map(p => p.body);
    const fast = bodies.some(b => b.velocity.length() > d.rest_speed);
    this.still = fast ? 0 : this.still + dt;
    return this.still >= d.rest_time || this.time >= d.max_time;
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
