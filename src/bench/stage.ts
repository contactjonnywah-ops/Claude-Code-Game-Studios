// The bench itself: a striker over a target, and the swings and drags that bring them together.
// It is a stand-in for a game: all it does with the impact system is report contacts.

import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { ImpactSystem, makeRng, type HitPlan, type ImpactLibrary, type ScrapePlan } from '../impact';
import { empty, strikerModel, targetModel } from './models';

const FLOOR = -0.62, REST = 0.34, SWING = 0.15, REBOUND = 0.4; // metres and seconds
const SCRAPE_PER_SPEED = 0.4, SLOWEST_SCRAPE = 0.3; // a scrape runs at a share of the strike speed
const UP = new THREE.Vector3(0, 1, 0);

type Move =
  | { kind: 'rest' }
  | { kind: 'swing'; t: number; speed: number }
  | { kind: 'rebound'; t: number }
  | { kind: 'scrape'; speed: number }
  | { kind: 'drag'; to: THREE.Vector3 };

/** What the readout shows about the last contact. */
export type Outcome = { kind: 'hit'; speed: number; plan: HitPlan | null } | { kind: 'scrape'; speed: number; plan: ScrapePlan | null };

export class Stage {
  readonly impacts: ImpactSystem;
  readonly renderer: THREE.WebGLRenderer;
  readonly camera = new THREE.PerspectiveCamera(36, 1, 0.05, 30);
  onContact: (outcome: Outcome) => void = () => {};
  private readonly scene = new THREE.Scene();
  private readonly striker = new THREE.Group();
  private readonly target = new THREE.Group();
  private readonly spot = new THREE.Vector3();
  private readonly rng: () => number;
  private move: Move = { kind: 'rest' };
  private targetId = '';

  constructor(canvas: HTMLCanvasElement, library: ImpactLibrary, seed: number) {
    this.rng = makeRng(seed + 1);
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFShadowMap;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.scene.background = new THREE.Color('#1d2023');
    this.scene.fog = new THREE.Fog('#1d2023', 3, 8); // hides the floor's far edge
    const pmrem = new THREE.PMREMGenerator(this.renderer);
    this.scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
    this.scene.environmentIntensity = 0.45;
    const lamp = new THREE.SpotLight('#fff1dc', 26, 0, 0.6, 0.6);
    lamp.position.set(-1.1, 2.4, 1.1);
    lamp.castShadow = true;
    lamp.shadow.mapSize.set(1024, 1024);
    lamp.shadow.bias = -0.0005;
    const floor = new THREE.Mesh(new THREE.PlaneGeometry(40, 40), new THREE.MeshStandardMaterial({ color: '#34383c', roughness: 0.9 }));
    floor.rotation.x = -Math.PI / 2;
    floor.position.y = FLOOR;
    floor.receiveShadow = true;
    const stand = new THREE.Mesh(new THREE.BoxGeometry(0.9, 0.42, 0.55), new THREE.MeshStandardMaterial({ color: '#41464b', roughness: 0.7 }));
    stand.position.y = FLOOR + 0.21;
    stand.castShadow = stand.receiveShadow = true;
    this.scene.add(lamp, floor, stand, this.striker, this.target);
    for (const x of [-0.38, 0.38]) { // the posts that hold the target
      const post = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.16, 0.06), stand.material);
      post.position.set(x, -0.13, 0);
      this.scene.add(post);
    }
    this.impacts = new ImpactSystem({ scene: this.scene, library, rng: makeRng(seed), floorY: FLOOR });
  }

  get busy(): boolean { return this.move.kind !== 'rest'; }

  /** Shows a pair, and clears what the last one left. */
  setPair(library: ImpactLibrary, striker: string, target: string): void {
    this.targetId = target;
    this.impacts.clear();
    empty(this.striker); empty(this.target);
    this.striker.add(strikerModel(library, striker));
    this.target.add(targetModel(library, target));
    this.striker.userData.impact = striker;
    this.target.userData.impact = target;
    this.move = { kind: 'rest' };
    this.spot.set(0, 0, 0);
    this.pose(REST);
  }

  /** Swings at a spot on the target, or near its middle. */
  strike(speed: number, at?: THREE.Vector3): void {
    this.liftOff();
    const narrow = this.narrow;
    this.spot.copy(at ?? new THREE.Vector3((this.rng() - 0.5) * 0.5, 0, narrow ? 0 : (this.rng() - 0.5) * 0.3));
    if (narrow) this.spot.z = 0;
    this.move = { kind: 'swing', t: 0, speed };
  }

  /** Draws the striker across the target from left to right. */
  scrape(speed: number): void {
    this.liftOff();
    this.spot.set(-this.reach, 0, 0);
    this.move = { kind: 'scrape', speed: Math.max(SLOWEST_SCRAPE, speed * SCRAPE_PER_SPEED) };
  }

  /** Holds the striker against the target, following a pointer. */
  dragTo(at: THREE.Vector3): void {
    const to = at.clone();
    if (this.narrow) to.z = 0;
    if (this.move.kind === 'drag') this.move.to.copy(to);
    else { this.spot.copy(to); this.move = { kind: 'drag', to }; }
  }

  endDrag(): void { if (this.move.kind === 'drag') this.liftOff(); }

  /** The spot on the target's top under a point of the view (-1 to 1), or null. */
  pick(x: number, y: number): THREE.Vector3 | null {
    const ray = new THREE.Raycaster();
    ray.setFromCamera(new THREE.Vector2(x, y), this.camera);
    const at = ray.ray.intersectPlane(new THREE.Plane(UP, 0), new THREE.Vector3());
    if (!at || Math.abs(at.x) > (this.narrow ? this.reach + 0.1 : 0.65) || Math.abs(at.z) > (this.narrow ? 0.12 : 0.45)) return null;
    return at;
  }

  resize(width: number, height: number, ratio: number): void {
    this.renderer.setPixelRatio(ratio);
    this.renderer.setSize(width, height, false);
    this.camera.aspect = width / height;
    // Step back on a narrow view, so the whole target stays in it.
    this.camera.position.set(0.75, 1.0, 2.0).multiplyScalar(Math.max(1, 1.25 / this.camera.aspect));
    this.camera.lookAt(0, -0.06, 0);
    this.camera.updateProjectionMatrix();
  }

  step(dt: number): void {
    this.advance(dt);
    this.impacts.update(dt, this.camera);
  }

  draw(): void {
    this.scene.updateMatrixWorld();
    this.renderer.render(this.scene, this.camera);
  }

  /** The target is a blade: contacts stay on its edge. */
  private get narrow(): boolean { return this.targetId === 'sword'; }
  private get reach(): number { return this.narrow ? 0.34 : 0.5; }

  private advance(dt: number): void {
    const m = this.move;
    if (m.kind === 'swing') {
      m.t = Math.min(1, m.t + dt / SWING);
      this.pose(REST * (1 - m.t ** 2));
      if (m.t === 1) {
        const velocity = new THREE.Vector3(0, -m.speed, 0);
        const plan = this.impacts.hit({ a: this.striker, b: this.target, point: this.spot, normal: UP, velocity });
        this.move = { kind: 'rebound', t: 0 };
        this.onContact({ kind: 'hit', speed: m.speed, plan });
      }
    } else if (m.kind === 'rebound') {
      m.t = Math.min(1, m.t + dt / REBOUND);
      this.pose(REST * (1 - (1 - m.t) ** 3));
      if (m.t === 1) this.move = { kind: 'rest' };
    } else if (m.kind === 'scrape') {
      this.slide(new THREE.Vector3(this.spot.x + m.speed * dt, 0, 0), dt);
      if (this.spot.x >= this.reach) this.liftOff();
    } else if (m.kind === 'drag') {
      this.slide(this.spot.clone().lerp(m.to, 0.5), dt);
    }
  }

  private slide(to: THREE.Vector3, dt: number): void {
    const velocity = to.clone().sub(this.spot).divideScalar(dt);
    this.spot.copy(to);
    this.pose(0);
    const plan = this.impacts.scrape({ a: this.striker, b: this.target, point: this.spot, normal: UP, velocity });
    if (plan) this.onContact({ kind: 'scrape', speed: velocity.length(), plan });
  }

  private liftOff(): void { if (this.move.kind !== 'rest') this.move = { kind: 'rebound', t: 0 }; }

  private pose(height: number): void {
    this.striker.position.set(this.spot.x, height, this.spot.z);
    this.striker.rotation.x = -height * 0.9; // raised, it leans back towards the hand
    this.striker.updateMatrixWorld();
    this.target.updateMatrixWorld();
  }
}
