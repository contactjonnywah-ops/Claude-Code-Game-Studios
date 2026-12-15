// Telekinesis: things the poltergeist holds floating in an ethereal bubble, and the aim line a
// throw will follow. Telekinesis lifts one small object; Powerful telekinesis a large one or
// several small ones (data/abilities.json lift). Throw lets go of everything held at the aim
// point. The physics (src/physics.ts grip, hurl) moves the objects; this draws the rest.

import * as THREE from 'three';
import type { Physics, Prop } from './physics';

/** Something held: the prop, its bubble, where it floats, and its bob's phase. */
interface Held { prop: Prop; bubble: THREE.Group; at: THREE.Vector3; phase: number }

/** What an ability may lift (data/abilities.json lift). */
export interface LiftRule { min_mass: number; max_mass: number; count: number; cluster: number }

/**
 * The props a lift takes near (x, z): the nearest that fits; if it is small (under solidMass) and
 * the rule allows more, other small ones within `cluster` m of it, up to `count`.
 */
export function chooseLift(found: Prop[], rule: LiftRule, solidMass: number): Prop[] {
  const first = found[0];
  if (!first) return [];
  if (first.body.mass >= solidMass || rule.count <= 1) return [first];
  const near = found.filter(p => p !== first && p.body.mass < solidMass
    && Math.hypot(p.body.position.x - first.body.position.x, p.body.position.z - first.body.position.z) <= rule.cluster);
  return [first, ...near].slice(0, rule.count);
}

/**
 * Points along a throw's arc from `from` to `to`, peaking `rise` m above the straight line: what
 * the aim line draws. n points, ends included.
 */
export function arc(from: THREE.Vector3, to: THREE.Vector3, rise: number, n: number): THREE.Vector3[] {
  return Array.from({ length: n }, (_, i) => {
    const k = i / (n - 1);
    return from.clone().lerp(to, k).setY(from.y + (to.y - from.y) * k + 4 * rise * k * (1 - k));
  });
}

/** A drag sample: where the pointer held the object (world, on its hover plane) at time t (s). */
export interface DragSample { t: number; x: number; y: number; z: number }

/**
 * The flick at the end of a drag: the average velocity (m/s) over the samples within `window` s of
 * `now`, scaled by mult and capped at max. Fewer than two samples: still.
 */
export function flickVelocity(samples: DragSample[], now: number, window: number, mult: number, max: number): THREE.Vector3 {
  const recent = samples.filter(s => now - s.t <= window);
  if (recent.length < 2) return new THREE.Vector3();
  const a = recent[0], b = recent[recent.length - 1], dt = Math.max(b.t - a.t, 1e-3);
  const v = new THREE.Vector3(b.x - a.x, b.y - a.y, b.z - a.z).multiplyScalar(mult / dt);
  return v.length() > max ? v.setLength(max) : v;
}

/** What tormenting someone with a held or flung object does (data/physics.json telekinesis.menace). */
export interface MenaceRule { radius: number; speed: number; every: number; fear: number; fearPerSpeed: number; fearMax: number }

/**
 * The fright of an object swooping at someone: none beyond radius m or slower than speed m/s;
 * otherwise fear plus fearPerSpeed per m/s over speed, more the closer it passes, up to fearMax.
 */
export function menaceFear(dist: number, speed: number, rule: MenaceRule): number {
  if (dist > rule.radius || speed < rule.speed) return 0;
  const close = 1 + 0.5 * (1 - dist / rule.radius);
  return Math.min(rule.fearMax, (rule.fear + (speed - rule.speed) * rule.fearPerSpeed) * close);
}

/** Dots in the guide line. */
const DOTS = 18;

export class Telekinesis {
  private held: Held[] = [];
  private until = 0;
  /** The guide line: a row of glowing dots along the throw's arc (thicker than a GL line, which is 1 px on most GPUs). */
  private readonly line: THREE.InstancedMesh;
  private readonly ring: THREE.Mesh;
  private readonly bubbleMat: THREE.MeshStandardMaterial;
  private readonly rimMat: THREE.MeshBasicMaterial;

  constructor(private scene: THREE.Object3D, private physics: Physics) {
    this.bubbleMat = new THREE.MeshStandardMaterial({ color: '#bff4ff', emissive: '#56d6ff', emissiveIntensity: 0.7, transparent: true, opacity: 0.14, depthWrite: false, roughness: 0.1 });
    this.rimMat = new THREE.MeshBasicMaterial({ color: '#8fe9ff', transparent: true, opacity: 0.28, side: THREE.BackSide, depthWrite: false, blending: THREE.AdditiveBlending });
    const dotMat = new THREE.MeshBasicMaterial({ color: '#9ff0ff', transparent: true, opacity: 0.95, depthTest: false });
    this.line = new THREE.InstancedMesh(new THREE.SphereGeometry(0.05, 8, 6), dotMat, DOTS);
    this.line.frustumCulled = false;
    this.line.renderOrder = 5;
    this.line.visible = false;
    this.ring = new THREE.Mesh(new THREE.RingGeometry(0.26, 0.4, 32), new THREE.MeshBasicMaterial({ color: '#9ff0ff', transparent: true, opacity: 0.85, side: THREE.DoubleSide, depthTest: false }));
    this.ring.rotation.x = -Math.PI / 2;
    this.ring.renderOrder = 5;
    this.ring.visible = false;
    scene.add(this.line, this.ring);
  }

  /** True while anything is held. */
  get holding(): boolean { return this.held.length > 0; }

  /** The props held now. */
  get props(): Prop[] { return this.held.map(h => h.prop); }

  /** Lifts props to float above their floor (floorY) until time `until`; anything held before drops. */
  lift(props: Prop[], floorY: number, until: number): void {
    this.drop();
    const tk = this.physics.d.telekinesis;
    this.held = props.map((prop, i) => {
      const b = prop.body, g = prop.piece.group;
      // Size the bubble to the object as drawn.
      const size = new THREE.Box3().setFromObject(g).getSize(new THREE.Vector3());
      const r = Math.max(0.22, size.length() / 2 + 0.08);
      const bubble = new THREE.Group();
      bubble.add(new THREE.Mesh(new THREE.SphereGeometry(r, 24, 16), this.bubbleMat), new THREE.Mesh(new THREE.SphereGeometry(r * 1.06, 24, 16), this.rimMat));
      this.scene.add(bubble);
      const at = new THREE.Vector3(b.position.x, floorY + Math.max(tk.hover, prop.half + 0.4), b.position.z);
      this.physics.grip(prop, at);
      return { prop, bubble, at, phase: i * 1.7 };
    });
    this.until = until;
  }

  /** Removes a bubble and frees its spheres (the materials are shared and kept). */
  private pop(bubble: THREE.Group): void {
    this.scene.remove(bubble);
    bubble.traverse(o => (o as THREE.Mesh).geometry?.dispose());
  }

  /** Lets go of everything: it falls where it floats. */
  drop(): void {
    for (const h of this.held) { this.physics.letGo(h.prop); this.pop(h.bubble); }
    this.held = [];
    this.line.visible = this.ring.visible = false;
  }

  /** Holds on at least until time `until` (a drag keeps the grip alive). */
  keep(until: number): void { this.until = Math.max(this.until, until); }

  /** True if p is one of the things held. */
  has(p: Prop): boolean { return this.held.some(h => h.prop === p); }

  /**
   * Moves what is held so the first object floats at `to` (the others keep their places around it),
   * and keeps it held for at least `until`: dragging it about.
   */
  steer(to: THREE.Vector3): void {
    const first = this.held[0];
    if (!first) return;
    const d = to.clone().sub(first.at);
    for (const h of this.held) h.at.add(d);
  }

  /** Flings everything held at velocity vel (m/s), tumbling: the end of a flick. Returns what flew. */
  fling(vel: THREE.Vector3): Prop[] {
    const flung = this.held.map(h => h.prop);
    for (const h of this.held) { this.physics.fling(h.prop, vel); this.pop(h.bubble); }
    this.held = [];
    this.line.visible = this.ring.visible = false;
    return flung;
  }

  /** Throws everything held at `to` (several spread a little around it); returns what was thrown. */
  throwAt(to: THREE.Vector3): Prop[] {
    const thrown = this.held.map(h => h.prop);
    this.held.forEach((h, i) => {
      const spread = i === 0 ? new THREE.Vector3() : new THREE.Vector3(Math.cos(i * 2.1), 0, Math.sin(i * 2.1)).multiplyScalar(0.35);
      this.physics.hurl(h.prop, to.clone().add(spread));
      this.pop(h.bubble);
    });
    this.held = [];
    this.line.visible = this.ring.visible = false;
    return thrown;
  }

  /**
   * Each frame: bob and draw the bubbles where the objects are, drop them when time runs out, and
   * draw the aim line to `aim` (none: hidden). snapped: the aim is locked on someone.
   */
  update(t: number, aim: THREE.Vector3 | null, snapped: boolean): void {
    if (!this.held.length) return;
    if (t >= this.until) { this.drop(); return; }
    const tk = this.physics.d.telekinesis;
    for (const h of this.held) {
      h.prop.grip?.copy(h.at).setY(h.at.y + Math.sin(t * 2.2 + h.phase) * tk.bob);
      const p = h.prop.body.position;
      h.bubble.position.set(p.x, p.y, p.z);
      const pulse = 1 + Math.sin(t * 5 + h.phase) * 0.03;
      h.bubble.scale.setScalar(pulse);
    }
    this.line.visible = this.ring.visible = !!aim;
    if (!aim) return;
    const b0 = this.held[0].prop.body.position, from = new THREE.Vector3(b0.x, b0.y, b0.z);
    const pts = arc(from, aim, Math.min(1.2, from.distanceTo(aim) * 0.18), DOTS + 1).slice(1);
    // The dots drift along the arc so the line reads as a direction.
    const m = new THREE.Matrix4(), shift = (t * 1.5) % 1;
    pts.forEach((p, i) => {
      const next = pts[Math.min(i + 1, pts.length - 1)], at = p.clone().lerp(next, shift);
      const size = 0.7 + 0.6 * (i / pts.length);
      this.line.setMatrixAt(i, m.makeScale(size, size, size).setPosition(at));
    });
    this.line.instanceMatrix.needsUpdate = true;
    (this.line.material as THREE.MeshBasicMaterial).color.set(snapped ? '#ff9f9f' : '#9ff0ff');
    (this.ring.material as THREE.MeshBasicMaterial).color.set(snapped ? '#ff9f9f' : '#9ff0ff');
    this.ring.position.set(aim.x, (snapped ? aim.y - 1.05 : aim.y) + 0.03, aim.z);
  }
}
