// Anyone who walks the house: victims, the priest, the ghost hunter. Paths go room to room
// through doorways and up the stairs (game/routine.ts); every walker has a Fright meter.

import * as THREE from 'three';
import { newMind, type Mind } from './game/fear';
import { roomPath, type Door, type Waypoint } from './game/routine';
import { roomAt, type HouseData } from './world';
import type { PersonModel } from './models';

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
    this.path = [...via, { x: spot[0], z: spot[1], floor: this.floorOf(room) }];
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
    if (!m) return;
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
    m.mixer.update(dt);
  }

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

  /** Moves along the path at speed; true once there is nothing left to walk. */
  protected walk(dt: number, speed: number): boolean {
    if (!this.path.length) { this.swing(0); this.animate(dt, 0, speed); return true; }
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
    this.swing(this.pos.distanceTo(from));
    this.animate(dt, this.pos.distanceTo(from), speed);
    const here = roomAt(this.house.floors[this.floor]?.rooms ?? [], this.pos.x, this.pos.z);
    if (here) this.room = here.name;
    return !this.path.length;
  }
}
