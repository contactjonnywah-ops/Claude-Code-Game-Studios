// Anyone who walks the house: victims, the priest, the ghost hunter. Paths go room to room
// through doorways and up the stairs (game/routine.ts); every walker has a Fright meter.

import * as THREE from 'three';
import { newMind, type Mind } from './game/fear';
import { roomPath, type Door, type Waypoint } from './game/routine';
import { roomAt, type HouseData } from './world';

/** How a walker looks: placeholder capsule people until Milestone 7. */
export interface Look { shirt: string; hair: string; legs?: string; extra?: (body: THREE.Group) => void }

export class Walker {
  readonly mind: Mind = newMind();
  pos: THREE.Vector3;
  room: string;
  readonly body = new THREE.Group();
  protected path: Waypoint[] = [];
  protected hairMat: THREE.MeshStandardMaterial;

  constructor(protected house: HouseData, protected doors: Door[], room: string, spot: number[], look: Look) {
    this.room = room;
    this.pos = new THREE.Vector3(spot[0], Math.max(0, this.floorOf(room)) * house.floorHeight, spot[1]);
    const skin = new THREE.MeshStandardMaterial({ color: '#efc8a4', roughness: 0.6 });
    this.hairMat = new THREE.MeshStandardMaterial({ color: look.hair, roughness: 0.9 });
    const torso = new THREE.Mesh(new THREE.CapsuleGeometry(0.22, 0.55, 4, 12), new THREE.MeshStandardMaterial({ color: look.shirt }));
    torso.position.y = 0.95;
    const legs = new THREE.Mesh(new THREE.BoxGeometry(0.34, 0.6, 0.2), new THREE.MeshStandardMaterial({ color: look.legs ?? '#3a3a44' }));
    legs.position.y = 0.3;
    const head = new THREE.Mesh(new THREE.SphereGeometry(0.17, 16, 12), skin);
    head.position.y = 1.52;
    const hair = new THREE.Mesh(new THREE.SphereGeometry(0.18, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2.2), this.hairMat);
    hair.position.y = 1.55;
    for (const m of [torso, legs, head, hair]) { m.castShadow = true; this.body.add(m); }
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

  /** Moves along the path at speed; true once there is nothing left to walk. */
  protected walk(dt: number, speed: number): boolean {
    if (!this.path.length) return true;
    let budget = speed * dt;
    while (this.path.length && budget > 0) {
      const w = this.path[0];
      const to = new THREE.Vector3(w.x, w.floor * this.house.floorHeight, w.z);
      const d = this.pos.distanceTo(to);
      if (d <= budget) { this.pos.copy(to); this.path.shift(); budget -= d; }
      else { this.body.rotation.y = Math.atan2(to.x - this.pos.x, to.z - this.pos.z); this.pos.lerp(to, budget / d); budget = 0; }
    }
    const here = roomAt(this.house.floors[this.floor]?.rooms ?? [], this.pos.x, this.pos.z);
    if (here) this.room = here.name;
    return !this.path.length;
  }
}
