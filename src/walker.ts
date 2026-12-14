// Anyone who walks the house: victims, the priest, the ghost hunter. Paths go room to room
// through doorways and up the stairs (game/routine.ts); every walker has a Fright meter.

import * as THREE from 'three';
import { newMind, type Mind } from './game/fear';
import { roomPath, type Door, type Waypoint } from './game/routine';
import { roomAt, type HouseData } from './world';
import type { PersonModel } from './models';
import type { Physics } from './physics';
import type { Pathfinder } from './navigation';
import { Ragdoll, type RagdollState } from './ragdoll';
import { flightsOf, onStairs, stairHeight } from './game/stairs';

/** How a walker looks: shirt, hair and trouser colours, plus any extra kit (a collar, a backpack). */
export interface Look { shirt: string; hair: string; legs?: string; extra?: (body: THREE.Group) => void }

export class Walker {
  readonly mind: Mind = newMind();
  pos: THREE.Vector3;
  room: string;
  readonly body = new THREE.Group();
  protected path: Waypoint[] = [];
  protected hairMat: THREE.MeshStandardMaterial;
  /** Limb pivots for the walk cycle and poses: [left leg, right leg, left arm, right arm]. */
  protected limbs: THREE.Group[] = [];
  private stride = 0;
  /** A rigged 3D model in place of the code-drawn body, when there is one. */
  protected model: PersonModel | null = null;
  private clip: THREE.AnimationAction | undefined;
  private flail: THREE.AnimationAction | undefined;
  /** Path planning around furniture, when there is some (main.ts); without it they walk door to door. */
  nav: Pathfinder | null = null;
  /** The physics world, when there is one: lets them fall over. */
  physics: Physics | null = null;
  /** Their body gone limp (tripped, or dead on the stairs), or null on their feet. */
  protected ragdoll: Ragdoll | null = null;
  /** Getting back up: the pose they lay in, blended back to standing over `of` seconds. */
  private rising: { left: number; of: number; pose: Map<THREE.Object3D, THREE.Quaternion>; hips?: THREE.Vector3 } | null = null;
  /** Speed over the last step (m/s), and its direction. */
  private speedNow = 0;
  /** Seconds running flat out without a break, and seconds stuck against furniture. */
  private runFor = 0;
  private stuckFor = 0;
  private heading = new THREE.Vector3(0, 0, 1);
  /** A one-off reaction (a startle) and the seconds it has left. */
  private shot = { name: '', left: 0 };

  constructor(protected house: HouseData, protected doors: Door[], room: string, spot: number[], look: Look) {
    this.room = room;
    this.pos = new THREE.Vector3(spot[0], Math.max(0, this.floorOf(room)) * house.floorHeight, spot[1]);
    // Stylised-realism people, Sims-like proportions: about 1.75 m, rounded limbs on hip and
    // shoulder pivots so they can walk, flail and freeze.
    const skin = new THREE.MeshStandardMaterial({ color: '#efc8a4', roughness: 0.6 });
    const shirt = new THREE.MeshStandardMaterial({ color: look.shirt, roughness: 0.8 });
    const trousers = new THREE.MeshStandardMaterial({ color: look.legs ?? '#3a3a44', roughness: 0.85 });
    const shoe = new THREE.MeshStandardMaterial({ color: '#2a2420', roughness: 0.5 });
    this.hairMat = new THREE.MeshStandardMaterial({ color: look.hair, roughness: 0.9 });
    const add = (m: THREE.Mesh, parent: THREE.Object3D = this.body): THREE.Mesh => { m.castShadow = true; parent.add(m); return m; };
    const limb = (x: number, y: number, len: number, r: number, mat: THREE.Material, end: THREE.Mesh): THREE.Group => {
      const pivot = new THREE.Group();
      pivot.position.set(x, y, 0);
      add(new THREE.Mesh(new THREE.CapsuleGeometry(r, len, 4, 10), mat), pivot).position.y = -len / 2 - r * 0.5;
      end.position.y = -len - r;
      add(end, pivot);
      this.body.add(pivot);
      return pivot;
    };
    for (const x of [-0.1, 0.1]) {
      const foot = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.07, 0.24), shoe);
      foot.geometry.translate(0, 0, 0.05);
      this.limbs.push(limb(x, 0.88, 0.7, 0.075, trousers, foot));
    }
    for (const x of [-0.29, 0.29]) this.limbs.push(limb(x, 1.42, 0.5, 0.055, shirt, new THREE.Mesh(new THREE.SphereGeometry(0.06, 10, 8), skin)));
    const torso = add(new THREE.Mesh(new THREE.CapsuleGeometry(0.21, 0.42, 4, 14), shirt));
    torso.position.y = 1.17; torso.scale.set(1.05, 1, 0.68);
    const hips = add(new THREE.Mesh(new THREE.CapsuleGeometry(0.17, 0.08, 4, 12), trousers));
    hips.position.y = 0.9; hips.scale.set(1.1, 1, 0.75);
    add(new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.07, 0.12, 10), skin)).position.y = 1.52;
    const head = add(new THREE.Mesh(new THREE.SphereGeometry(0.15, 18, 14), skin));
    head.position.y = 1.67; head.scale.set(0.92, 1.08, 0.98);
    const eye = new THREE.MeshStandardMaterial({ color: '#1a1410', roughness: 0.3 });
    for (const x of [-0.05, 0.05]) add(new THREE.Mesh(new THREE.SphereGeometry(0.02, 8, 6), eye)).position.set(x, 1.69, 0.135);
    const hair = add(new THREE.Mesh(new THREE.SphereGeometry(0.162, 18, 10, 0, Math.PI * 2, 0, Math.PI / 1.9), this.hairMat));
    hair.position.set(0, 1.7, -0.015); hair.rotation.x = -0.25;
    look.extra?.(this.body);
  }

  floorOf(room: string): number {
    return this.house.floors.findIndex(f => f.rooms.some(r => r.name === room));
  }

  /** The floor they stand on now (mid-stairs counts as the nearer floor). */
  get floor(): number { return Math.round(this.pos.y / this.house.floorHeight); }

  /** True while there is somewhere left to walk. */
  get walking(): boolean { return this.path.length > 0; }

  /** Plans a path to a spot in a room, through doorways and stairs. */
  goTo(room: string, spot: number[]): void {
    const via = roomPath(this.doors, r => this.floorOf(r), this.room, room) ?? [];
    const floor = this.floorOf(room), end = this.nav ? this.nav.stopFor(floor, { x: spot[0], z: spot[1] }) : { x: spot[0], z: spot[1] };
    const stops: Waypoint[] = [...via, { x: end.x, z: end.z, floor }];
    this.path = this.nav ? this.around(stops) : stops;
  }

  /** Walks to a spot on the floor they are on, around furniture (no room-to-room planning). */
  walkTo(x: number, z: number): void {
    const stop = { x, z, floor: this.floor };
    this.path = this.nav ? this.around([stop]) : [stop];
  }

  /** Each stretch between stops on one floor, routed around walls and furniture; stairs straight. */
  private around(stops: Waypoint[]): Waypoint[] {
    const out: Waypoint[] = [];
    let at = { x: this.pos.x, z: this.pos.z, floor: this.floor };
    for (const p of stops) {
      if (p.floor === at.floor) out.push(...this.nav!.route(p.floor, at, p).map(q => ({ x: q.x, z: q.z, floor: p.floor })));
      else out.push(p);
      at = p;
    }
    return out;
  }

  /** Walks straight to points (outside the house, say). */
  goStraight(...points: Waypoint[]): void { this.path = points; }

  stop(): void { this.path = []; }

  /** Swaps the code-drawn body for a rigged model (its clips drive it). */
  protected useModel(m: PersonModel): void {
    for (const c of this.body.children) c.visible = false;
    this.body.add(m.root);
    this.model = m;
  }

  /** The clip to hold while standing still: subclasses choose by mood and activity. */
  protected pose(): string { return 'Idle'; }

  /** True when a run should throw the arms in the air. */
  protected flailing(): boolean { return false; }

  /** Plays a one-off reaction (from anims.ts) over whatever they are doing while still. */
  protected reactWith(name: string): void {
    const a = this.model?.actions.get(name);
    if (a) this.shot = { name, left: a.getClip().duration };
  }

  /** Keeps the model's clip playing while they do not move (frozen, dead, or a cutscene). */
  hold(dt: number): void { this.animate(dt, 0, 0); }

  /** Fades to a clip, leaving it alone if it is already playing. */
  private playClip(a: THREE.AnimationAction | undefined): void {
    if (!a || a === this.clip) return;
    this.clip?.fadeOut(0.25);
    a.reset().fadeIn(0.25).play();
    this.clip = a;
  }

  /** Walk or run while moving (arms flung up in a panic), a reaction, or the pose for now. */
  private animate(dt: number, moved: number, speed: number): void {
    const m = this.model;
    if (!m || this.ragdoll) return;
    this.shot.left -= dt;
    const running = moved > 0 && speed > 2, panic = running && this.flailing() && m.actions.has('RunLegs');
    const name = moved > 0 ? (panic ? 'RunLegs' : running ? 'Run' : 'Walk') : this.shot.left > 0 ? this.shot.name : this.pose();
    this.playClip(m.actions.get(name) ?? m.actions.get('Idle'));
    const flail = panic ? m.actions.get('Flail') : undefined;
    if (flail !== this.flail) {
      this.flail?.fadeOut(0.2);
      flail?.reset().fadeIn(0.2).play();
      this.flail = flail;
    }
    // Getting up: bones no clip names go back to rest, so the blend below has a target for them.
    if (this.rising) for (const [b, { q, p }] of m.rest) { b.quaternion.copy(q); b.position.copy(p); }
    m.mixer.update(dt);
    if (this.rising) {
      // Blend from the pose they lay in back to the animation.
      const r = this.rising, k = 1 - Math.max(0, (r.left -= dt) / r.of);
      for (const [o, q] of r.pose) o.quaternion.copy(q.clone().slerp(o.quaternion, k));
      const hips = m.bones.get('Hips');
      if (hips && r.hips) hips.position.lerpVectors(r.hips, hips.position.clone(), k);
      if (r.left <= 0) this.rising = null;
    }
  }

  /** Where a limp body's hips are now, or null on their feet. */
  get fallen(): THREE.Vector3 | null { return this.ragdoll?.hips ?? null; }

  /** For checks: the ragdoll's strength and lean, or null. */
  get ragdollInfo(): { strength: number; lean: number; hips: number } | null { return this.ragdoll?.info ?? null; }

  /** True while a staggering body still fights for balance. */
  get balancing(): boolean { return !!this.ragdoll?.balancing; }

  /** True while their body is limp. */
  get limp(): boolean { return !!this.ragdoll; }

  /** The clips playing now and their weights, for checks. */
  get clips(): string[] { return this.model ? [...this.model.actions].filter(([, a]) => a.isRunning()).map(([n, a]) => `${n}:${a.getEffectiveWeight().toFixed(2)}`) : []; }

  /** True while they run (fast enough to shove things and trip). */
  get running(): boolean { return this.speedNow > 2; }

  /**
   * Physics takes the body, shoved by push (m/s) on top of how they were moving. strength 0 is a
   * limp fall; above it they fight to keep their feet (an active ragdoll).
   */
  fall(push: THREE.Vector3, strength = 0, sweep = 0): void {
    if (!this.physics || this.ragdoll) return;
    this.model?.mixer.stopAllAction();
    this.clip = this.flail = undefined;
    this.shot.left = 0;
    this.rising = null;
    // Out of any solid furniture first (sat at the table, say), so the body isn't born inside it.
    const c = this.physics.clear(this.pos.x, this.pos.z, this.pos.y);
    this.pos.x = c.x; this.pos.z = c.z;
    this.body.position.copy(this.pos); // the body may not have been drawn since they last moved
    const vel = this.heading.clone().multiplyScalar(this.speedNow);
    this.ragdoll = new Ragdoll(this.physics, this.body, this.model?.bones ?? null, vel, push, strength, sweep);
  }

  /**
   * One step of the ragdoll. A rig's muscles aim for a pose the animation gives: arms windmilling
   * while they fight for balance, braced once they lose it.
   */
  protected ragdollStep(dt: number): RagdollState {
    const r = this.ragdoll, m = this.model;
    if (!r) return 'down';
    let target: Map<string, THREE.Quaternion> | undefined;
    if (m) {
      const act = m.actions.get(r.balancing ? 'Windmill' : 'Brace');
      if (act && !act.isRunning()) { m.mixer.stopAllAction(); act.reset().play(); }
      for (const [b, { q, p }] of m.rest) { b.quaternion.copy(q); b.position.copy(p); }
      m.mixer.update(dt);
      this.body.updateMatrixWorld(true);
      target = Ragdoll.relative(m.bones);
    }
    return r.step(dt, target);
  }

  /** Gets up where they fell: on the floor (or tread) under their hips, the pose blending back. */
  protected standUp(): void {
    const r = this.ragdoll;
    if (!r) return;
    const at = r.hips;
    const st = onStairs(flightsOf(this.house.stairs), at.x, at.z, this.floor);
    // Their own floor, or the one below if they fell down the stairwell: never up onto the next
    // floor because the body came to rest on top of the furniture.
    const fh = this.house.floorHeight, below = at.y < this.floor * fh - fh / 2;
    const y = st ? stairHeight(st.flight, st.k, fh) : Math.max(0, this.floor - (below ? 1 : 0)) * fh;
    const spot = this.physics ? this.physics.clear(at.x, at.z, y) : at; // never up inside the furniture
    this.pos.set(spot.x, y, spot.z);
    const pose = new Map<THREE.Object3D, THREE.Quaternion>();
    this.model?.root.traverse(o => { if ((o as THREE.Bone).isBone) pose.set(o, o.quaternion.clone()); });
    const hips = this.model?.bones.get('Hips');
    const lay = hips?.position.clone();
    for (const [b, { q, p }] of this.model?.rest ?? []) { b.quaternion.copy(q); b.position.copy(p); }
    r.dispose();
    this.ragdoll = null;
    this.model?.mixer.stopAllAction();
    this.clip = this.flail = undefined;
    this.body.quaternion.identity();
    this.body.rotation.y = Math.atan2(this.heading.x, this.heading.z);
    if (this.model) this.rising = { left: this.physics!.d.ragdoll.get_up_time, of: this.physics!.d.ragdoll.get_up_time, pose, hips: lay };
    this.path = [];
    const here = roomAt(this.house.floors[this.floor]?.rooms ?? [], this.pos.x, this.pos.z);
    if (here) this.room = here.name;
  }

  /** Poses the limp body from physics; call after the body is placed. */
  protected drawLimp(): void { this.ragdoll?.apply(); }

  /** Swings arms and legs by distance walked; at rest they hang straight. */
  protected swing(moved: number): void {
    this.stride += moved * 5;
    const a = moved > 0 ? Math.sin(this.stride) * 0.55 : 0;
    const [ll, rl, la, ra] = this.limbs;
    ll.rotation.x = a; rl.rotation.x = -a; la.rotation.x = -a * 0.8; ra.rotation.x = a * 0.8;
    la.rotation.z = ra.rotation.z = 0;
  }

  /** Arms up in terror (a frozen or fleeing victim). */
  protected panic(t: number): void {
    if (this.model) return; // the model's own clips show the terror
    const [, , la, ra] = this.limbs;
    la.rotation.x = ra.rotation.x = Math.PI * 0.85 + Math.sin(t * 20) * 0.1;
    la.rotation.z = -0.3; ra.rotation.z = 0.3;
  }

  /**
   * Keeps a walker out of solid furniture: a step that would end inside it slides along its side
   * instead (paths only know doorways). A runner already at full pelt who meets it head-on is let
   * through to the physics, which staggers them. Someone setting out from inside it (risen from
   * the dining table), arriving at a seat beside it, or stuck for steer_stuck seconds walks on.
   */
  private steer(from: THREE.Vector3, dt: number, speed: number): void {
    const ph = this.physics;
    const running = speed > 2;
    this.runFor = running ? this.runFor + dt : 0;
    if (!ph || !this.path.length) return;
    const end = this.path[this.path.length - 1];
    if (this.path.length === 1 && Math.hypot(end.x - this.pos.x, end.z - this.pos.z) < ph.d.steer_arrive) return;
    if (ph.blocked(from.x, from.z, from.y) || this.stuckFor > ph.d.steer_stuck) { this.stuckFor = 0; return; }
    const c = ph.clear(this.pos.x, this.pos.z, this.pos.y);
    const out = new THREE.Vector3(c.x - this.pos.x, 0, c.z - this.pos.z);
    if (out.lengthSq() < 1e-8) return;
    const step = new THREE.Vector3(this.pos.x - from.x, 0, this.pos.z - from.z).normalize();
    const headOn = -step.dot(out.clone().normalize()) > Math.cos((ph.d.steer_head_on_deg * Math.PI) / 180);
    if (running && headOn && this.runFor > ph.d.steer_run_up) return; // straight into it: the physics trips or bumps them
    this.pos.x = c.x; this.pos.z = c.z;
    const made = Math.hypot(this.pos.x - from.x, this.pos.z - from.z);
    this.stuckFor = made < speed * dt * 0.25 ? this.stuckFor + dt : 0;
  }

  /** Moves along the path at speed; true once there is nothing left to walk. */
  protected walk(dt: number, speed: number): boolean {
    if (!this.path.length) { this.speedNow = 0; this.swing(0); this.animate(dt, 0, speed); return true; }
    // A model finishes its startle before it sets off.
    if (this.model && this.shot.left > 0) { this.animate(dt, 0, speed); return false; }
    const from = this.pos.clone();
    let budget = speed * dt;
    while (this.path.length && budget > 0) {
      const w = this.path[0];
      const to = new THREE.Vector3(w.x, w.floor * this.house.floorHeight, w.z);
      const d = this.pos.distanceTo(to);
      if (d <= budget) { this.pos.copy(to); this.path.shift(); budget -= d; }
      else { this.body.rotation.y = Math.atan2(to.x - this.pos.x, to.z - this.pos.z); this.pos.lerp(to, budget / d); budget = 0; }
    }
    this.steer(from, dt, speed);
    const moved = this.pos.distanceTo(from);
    this.speedNow = dt > 0 ? moved / dt : 0;
    if (moved > 1e-4) this.heading.subVectors(this.pos, from).setY(0).normalize();
    this.swing(moved);
    this.animate(dt, moved, speed);
    const here = roomAt(this.house.floors[this.floor]?.rooms ?? [], this.pos.x, this.pos.z);
    if (here) this.room = here.name;
    return !this.path.length;
  }
}
