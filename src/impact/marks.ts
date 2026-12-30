// Scratches, dents, cracks and smears left on what was hit. A mark on an Object3D is its child,
// so it moves with it. The oldest marks make way for new ones.

import * as THREE from 'three';
import type { MarkPlan } from './blend';
import type { Rng } from './rng';

const PIXELS = 128;
const LIFT = 0.0015; // metres above the surface; each mark sits a hair above the last
const LAYERS = 40;
const SCRATCH_ASPECT = 0.22; // a scratch's width as a share of its length
const SCRAPE_WIDTH = 0.3; // a scrape trail's width as a share of the material's mark size

type Draw = (g: CanvasRenderingContext2D, color: string, rng: Rng) => void;

function line(g: CanvasRenderingContext2D, points: [number, number][], width: number, style: string): void {
  g.strokeStyle = style; g.lineWidth = width; g.lineCap = 'round'; g.lineJoin = 'round';
  g.beginPath(); points.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.stroke();
}
function blob(g: CanvasRenderingContext2D, x: number, y: number, radius: number, wobble: number, rng: Rng): void {
  g.beginPath();
  for (let i = 0; i < 18; i++) {
    const turn = i / 18 * Math.PI * 2, r = radius * (1 - wobble * rng());
    g.lineTo(x + Math.cos(turn) * r, y + Math.sin(turn) * r);
  }
  g.closePath(); g.fill();
}

// Each draws centred in a PIXELS square; scratches run along x.
const DRAW: Record<MarkPlan['kind'], Draw> = {
  scratch(g, color, rng) {
    const c = PIXELS / 2;
    for (let i = 0; i < 7; i++) {
      const y = c + (rng() - 0.5) * PIXELS * 0.7, x0 = rng() * PIXELS * 0.2, x1 = PIXELS * (0.8 + 0.2 * rng());
      line(g, [[x0, y + 3], [x1, y + 3 + (rng() - 0.5) * 6]], 3, 'rgba(0,0,0,0.45)');
      line(g, [[x0, y], [x1, y + (rng() - 0.5) * 6]], 2 + rng() * 5, color);
    }
  },
  dent(g, color, rng) {
    const c = PIXELS / 2;
    g.fillStyle = 'rgba(255,255,255,0.28)'; blob(g, c + 3, c + 4, c * 0.86, 0.3, rng); // the lit lip
    g.fillStyle = color; blob(g, c, c, c * 0.78, 0.34, rng);
    g.fillStyle = 'rgba(0,0,0,0.45)'; blob(g, c - 4, c - 5, c * 0.5, 0.4, rng);
  },
  crack(g, color, rng) {
    const c = PIXELS / 2, arms = 9, ring: [number, number][] = [];
    for (let i = 0; i < arms; i++) {
      let turn = (i + 0.5 * rng()) / arms * Math.PI * 2, x = c, y = c;
      const path: [number, number][] = [[x, y]];
      for (let r = 0; r < 4; r++) {
        turn += (rng() - 0.5) * 0.5;
        const step = c * (0.16 + 0.1 * rng());
        x += Math.cos(turn) * step; y += Math.sin(turn) * step;
        path.push([x, y]);
        if (r === 1) ring.push([x, y]);
      }
      line(g, path, 1.6, color);
    }
    line(g, [...ring, ring[0]], 1, color);
    g.fillStyle = color; blob(g, c, c, 7, 0.4, rng);
  },
  smear(g, color, rng) {
    g.fillStyle = color; g.globalAlpha = 0.75;
    for (let i = 0; i < 9; i++) blob(g, PIXELS * (0.3 + 0.4 * rng()), PIXELS * (0.3 + 0.4 * rng()), PIXELS * (0.05 + 0.14 * rng()), 0.35, rng);
  },
};

/** Every mark the impact system leaves. */
export class ImpactMarks {
  /** Holds marks on things named by id only, which have no Object3D to follow. */
  readonly group = new THREE.Group();
  private readonly marks: THREE.Mesh[] = [];
  private readonly materials = new Map<string, THREE.MeshStandardMaterial>();
  private readonly plane = new THREE.PlaneGeometry(1, 1);
  private placed = 0;

  constructor(private readonly rng: Rng) {}

  get count(): number { return this.marks.length; }

  /** Leaves the mark of a hit. `out` points away from the marked surface; `slide` is the travel along it. */
  stamp(plan: MarkPlan, parent: THREE.Object3D | null, at: THREE.Vector3, out: THREE.Vector3, slide: THREE.Vector3, cap: number): void {
    const along = slide.lengthSq() > 0.01 ? slide : this.anyDirection(out);
    this.place(plan, parent, at, out, along, plan.size, plan.kind === 'scratch' ? plan.size * SCRATCH_ASPECT : plan.size, cap);
  }

  /** Leaves one stretch of a scrape's trail. */
  trail(plan: MarkPlan, parent: THREE.Object3D | null, from: THREE.Vector3, to: THREE.Vector3, out: THREE.Vector3, cap: number): void {
    const along = to.clone().sub(from), length = along.length() * 1.2; // stretches overlap, so no gaps show
    this.place(plan, parent, from.clone().add(to).multiplyScalar(0.5), out, along, length, plan.size * SCRAPE_WIDTH, cap);
  }

  /** Removes every mark. */
  clear(): void { while (this.marks.length) this.marks.pop()!.removeFromParent(); }

  dispose(): void {
    this.clear();
    this.plane.dispose();
    for (const m of this.materials.values()) { m.map?.dispose(); m.dispose(); }
    this.materials.clear();
    this.group.removeFromParent();
  }

  private place(plan: MarkPlan, parent: THREE.Object3D | null, at: THREE.Vector3, out: THREE.Vector3, along: THREE.Vector3, length: number, width: number, cap: number): void {
    while (this.marks.length >= cap) this.marks.shift()!.removeFromParent();
    const x = along.clone().addScaledVector(out, -along.dot(out));
    if (x.lengthSq() < 1e-8) x.copy(this.anyDirection(out));
    x.normalize();
    const mesh = new THREE.Mesh(this.plane, this.materialFor(plan));
    mesh.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, out.clone().cross(x), out));
    mesh.position.copy(at).addScaledVector(out, LIFT * (1 + this.placed / LAYERS));
    mesh.scale.set(length, width, 1);
    mesh.renderOrder = 1 + this.placed;
    mesh.receiveShadow = true;
    this.placed = (this.placed + 1) % LAYERS;
    this.group.add(mesh);
    if (parent) { this.group.updateWorldMatrix(true, false); parent.attach(mesh); }
    this.marks.push(mesh);
  }

  private anyDirection(out: THREE.Vector3): THREE.Vector3 {
    const v = new THREE.Vector3(this.rng() - 0.5, this.rng() - 0.5, this.rng() - 0.5);
    v.addScaledVector(out, -v.dot(out));
    return v.lengthSq() > 1e-6 ? v.normalize() : new THREE.Vector3(out.y, out.z, out.x).cross(out).normalize();
  }

  private materialFor(plan: MarkPlan): THREE.MeshStandardMaterial {
    const key = `${plan.kind}|${plan.color}`;
    let material = this.materials.get(key);
    if (!material) {
      const canvas = document.createElement('canvas');
      canvas.width = canvas.height = PIXELS;
      DRAW[plan.kind](canvas.getContext('2d')!, plan.color, this.rng);
      const map = new THREE.CanvasTexture(canvas);
      map.colorSpace = THREE.SRGBColorSpace;
      map.anisotropy = 4;
      material = new THREE.MeshStandardMaterial({ map, transparent: true, depthWrite: false, roughness: 0.7, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
      this.materials.set(key, material);
    }
    return material;
  }
}
