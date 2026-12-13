// A victim's pet (design/game-brief.md, "Has pets"): it pads after its owner, senses the
// poltergeist and barks, which raises Suspicion and frightens anyone in the room with it.

import * as THREE from 'three';

/** A pet from a victim file: kind (dog or cat), name and coat colour. */
export interface PetData { kind: 'dog' | 'cat'; name: string; color: string }

export class Pet {
  readonly body = new THREE.Group();
  readonly pos = new THREE.Vector3();
  /** When it can bark again (game seconds). */
  nextBark = 0;
  private wag = 0;
  private yap = 0;

  constructor(readonly data: PetData, start: THREE.Vector3) {
    const coat = new THREE.MeshStandardMaterial({ color: data.color, roughness: 0.9 });
    const dark = new THREE.MeshStandardMaterial({ color: new THREE.Color(data.color).multiplyScalar(0.55), roughness: 0.9 });
    const s = data.kind === 'dog' ? 1 : 0.7;
    const box = (w: number, h: number, d: number, x: number, y: number, z: number, m = coat): THREE.Mesh => {
      const b = new THREE.Mesh(new THREE.BoxGeometry(w * s, h * s, d * s), m);
      b.position.set(x * s, y * s, z * s); b.castShadow = true; this.body.add(b); return b;
    };
    box(0.32, 0.24, 0.6, 0, 0.36, 0);
    const head = box(0.24, 0.22, 0.24, 0, 0.52, 0.36);
    for (const x of [-0.08, 0.08]) {
      const ear = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.1, 0.04), dark);
      ear.position.set(x, 0.13, 0);
      head.add(ear);
    }
    for (const [x, z] of [[-0.11, 0.22], [0.11, 0.22], [-0.11, -0.22], [0.11, -0.22]]) box(0.07, 0.26, 0.07, x, 0.13, z, dark);
    const tail = box(0.05, 0.05, 0.26, 0, 0.46, -0.38, dark);
    tail.name = 'tail';
    this.pos.copy(start);
    this.body.position.copy(start);
  }

  get floor(): number { return Math.round(this.pos.y / 3); }

  /** Pads along half a metre behind its owner; it sits when they stop. */
  follow(owner: THREE.Vector3, dt: number, speed: number): void {
    const to = owner.clone(), d = to.clone().sub(this.pos);
    d.y = 0;
    const far = d.length();
    if (far > 0.7) {
      this.pos.addScaledVector(d.normalize(), Math.min(far - 0.6, speed * dt));
      this.body.rotation.y = Math.atan2(d.x, d.z);
    }
    this.pos.y = owner.y;
    this.wag += dt * (far > 0.7 ? 14 : 5);
    this.yap = Math.max(0, this.yap - dt);
    this.body.position.set(this.pos.x, this.pos.y + Math.abs(Math.sin(this.yap * 30)) * 0.08, this.pos.z);
    const tail = this.body.getObjectByName('tail');
    if (tail) tail.rotation.y = Math.sin(this.wag) * 0.6;
  }

  /** Jumps about for a moment: barking. */
  bark(): void { this.yap = 0.6; }
}
