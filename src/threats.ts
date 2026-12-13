// The people Suspicion brings to the house (design/game-brief.md, Threats): a priest who
// blesses rooms and then performs the rite, and a ghost hunter with an EMF meter and a spirit
// trap. Both walk like victims, can be scared, and flee the house at Fright 100.

import * as THREE from 'three';
import { roomPath, type Door } from './game/routine';
import { Walker } from './walker';
import type { HouseData } from './world';

export interface VisitorData { name: string; resolve: number; shirt: string; hair: string }

export type VisitorMode = 'away' | 'entering' | 'working' | 'fleeing' | 'gone';

/** A priest or a hunter: called by phone, arrives through the front door, leaves the same way. */
export class Visitor extends Walker {
  mode: VisitorMode = 'away';
  /** What the HUD says they are up to. */
  doing = 'On the way';
  arriveAt = Infinity;

  constructor(readonly data: VisitorData, house: HouseData, doors: Door[], protected speed: () => number, look: (b: THREE.Group) => void) {
    super(house, doors, house.exit.room, house.exit.outside, { shirt: data.shirt, hair: data.hair, extra: look });
    this.body.visible = false;
  }

  get present(): boolean { return this.mode === 'entering' || this.mode === 'working' || this.mode === 'fleeing'; }

  /** Phoned: on the way, arriving at `at` (game seconds). */
  call(at: number): void {
    if (this.mode === 'away' && this.arriveAt === Infinity) this.arriveAt = at;
  }

  /** Too frightened to stay: out of the front door. */
  flee(): void {
    if (!this.present || this.mode === 'fleeing') return;
    this.mode = 'fleeing';
    this.doing = 'Fleeing the house!';
    this.goTo(this.house.exit.room, this.house.exit.door);
    const [x, z] = this.house.exit.outside;
    this.path.push({ x, z, floor: 0 });
  }

  /** One step; `work` runs once they are inside and not fleeing. */
  update(dt: number, now: number, work: () => void): void {
    if (this.mode === 'away' && now >= this.arriveAt) {
      this.mode = 'entering';
      this.doing = 'Arriving';
      this.body.visible = true;
      const [x, z] = this.house.exit.door;
      this.goStraight({ x, z, floor: 0 });
    }
    if (!this.present) return;
    if (this.mind.fear >= 100) this.flee();
    const arrived = this.walk(dt, this.speed() * (this.mode === 'fleeing' ? 1.8 : 1));
    if (this.mode === 'entering' && arrived) { this.room = this.house.exit.room; this.mode = 'working'; }
    else if (this.mode === 'fleeing' && arrived) { this.mode = 'gone'; this.body.visible = false; this.doing = 'Gone'; }
    else if (this.mode === 'working') work();
  }

  roomCentre(room: string): number[] {
    const r = this.house.floors[this.floorOf(room)].rooms.find(x => x.name === room)!.rect;
    return [r[0] + r[2] / 2, r[1] + r[3] / 2];
  }
}

export interface PriestTuning { blessSeconds: number; roomsBeforeRite: number }

/** Blesses rooms nearest first, then performs the rite wherever the poltergeist is. */
export class Priest extends Visitor {
  readonly blessed: string[] = [];
  /** True once the rite has begun: the exorcism bar fills while the ghost is in range. */
  rite = false;
  private target: string | null = null;
  private timer = 0;

  constructor(data: VisitorData, house: HouseData, doors: Door[], speed: () => number, private tun: () => PriestTuning) {
    super(data, house, doors, speed, body => {
      const collar = new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.025, 6, 16), new THREE.MeshStandardMaterial({ color: '#ffffff' }));
      collar.rotation.x = Math.PI / 2; collar.position.y = 1.36;
      const book = new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.22, 0.05), new THREE.MeshStandardMaterial({ color: '#6b1a1a' }));
      book.position.set(0.25, 1.0, 0.12);
      body.add(collar, book);
    });
  }

  /** Each step at work: bless the next room, or hunt the ghost's room for the rite. */
  work(dt: number, ghostRoom: string | undefined): void {
    if (!this.rite && this.blessed.length >= this.tun().roomsBeforeRite) this.rite = true;
    if (this.rite) {
      this.timer -= dt;
      if (this.timer <= 0 && ghostRoom && ghostRoom !== this.room) { this.goTo(ghostRoom, this.roomCentre(ghostRoom)); this.timer = 3; }
      this.doing = 'Performing the rite';
      return;
    }
    if (!this.target) {
      this.target = this.nextRoom();
      if (!this.target) { this.rite = true; return; }
      this.goTo(this.target, this.roomCentre(this.target));
      this.timer = this.tun().blessSeconds;
      this.doing = `Heading to bless the ${this.target.toLowerCase()}`;
    }
    if (this.walking) return;
    this.doing = `Blessing the ${this.target.toLowerCase()}`;
    this.timer -= dt;
    if (this.timer <= 0) { this.blessed.push(this.target); this.target = null; }
  }

  /** The nearest room not yet blessed, by doorways from here. */
  private nextRoom(): string | null {
    const rooms = this.house.floors.flatMap(f => f.rooms.map(r => r.name)).filter(r => !this.blessed.includes(r));
    const steps = (r: string): number => roomPath(this.doors, x => this.floorOf(x), this.room, r)?.length ?? 99;
    return rooms.sort((a, b) => steps(a) - steps(b))[0] ?? null;
  }
}

export interface HunterTuning { armSeconds: number; patrolSeconds: number; gearFailSeconds: number }

/** Patrols; when the EMF meter picks the poltergeist up, sets the spirit trap there. */
export class Hunter extends Visitor {
  trap: { x: number; z: number; floor: number; armedAt: number } | null = null;
  gearFailedAt = -Infinity;
  private goal: { x: number; z: number; floor: number } | null = null;
  private timer = 0;
  private patrol = 0;

  constructor(data: VisitorData, house: HouseData, doors: Door[], speed: () => number, private tun: () => HunterTuning) {
    super(data, house, doors, speed, body => {
      const pack = new THREE.Mesh(new THREE.BoxGeometry(0.34, 0.45, 0.2), new THREE.MeshStandardMaterial({ color: '#3d4a2a' }));
      pack.position.set(0, 1.0, -0.22);
      const lamp = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.05, 0.06, 8), new THREE.MeshStandardMaterial({ color: '#fff6c0', emissive: '#fff6c0' }));
      lamp.rotation.x = Math.PI / 2; lamp.position.set(0, 1.62, 0.16);
      body.add(pack, lamp);
    });
  }

  /** The EMF meter spikes: go there and set the trap. */
  detect(at: { x: number; z: number; floor: number }): void {
    if (this.mode !== 'working') return;
    this.goal = at;
    const room = this.house.floors[at.floor].rooms.find(r => at.x > r.rect[0] && at.x < r.rect[0] + r.rect[2] && at.z > r.rect[1] && at.z < r.rect[1] + r.rect[3]);
    if (room) this.goTo(room.name, [at.x, at.z]);
    this.doing = 'Following the EMF readings';
  }

  /** Each step at work: walk to a detection and drop the trap, or patrol room to room. */
  work(dt: number, now: number): void {
    if (this.goal && !this.walking) {
      this.trap = { ...this.goal, armedAt: now + this.tun().armSeconds };
      this.goal = null;
      this.doing = 'Setting the spirit trap';
      return;
    }
    if (this.goal) return;
    this.timer -= dt;
    if (this.timer > 0 || this.walking) return;
    const rooms = this.house.floors.flatMap(f => f.rooms.map(r => r.name));
    const next = rooms[this.patrol++ % rooms.length];
    this.goTo(next, this.roomCentre(next));
    this.timer = this.tun().patrolSeconds;
    this.doing = 'Sweeping the house with an EMF meter';
  }

  /** The trap is broken: overconfident hunters take it badly. */
  breakTrap(now: number): void {
    this.trap = null;
    this.gearFailedAt = now;
    this.doing = 'Staring at his broken trap';
  }

  gearFailed(now: number): boolean { return now - this.gearFailedAt < this.tun().gearFailSeconds; }
}
