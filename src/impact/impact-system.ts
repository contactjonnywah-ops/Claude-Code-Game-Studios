// The one class a game talks to: report a contact, and the right sound, particles and mark follow.
//
//   const impacts = new ImpactSystem({ scene, library: parseLibrary(json) });
//   sword.userData.impact = 'sword';                                   // an id from the library
//   impacts.attachAudio(context, context.destination);                 // once a user gesture came
//   impacts.hit({ a: sword, b: 'stone_slab', point, normal, velocity }); // when a contact begins
//   impacts.scrape({ a: sword, b: 'stone_slab', point, normal, velocity }); // each frame it lasts
//   impacts.update(dt, camera);                                        // once a frame

import * as THREE from 'three';
import { ImpactAudio } from './audio';
import { planHit, planScrape, resolveBody, type Body, type HitPlan, type ScrapePlan } from './blend';
import type { ImpactLibrary } from './library';
import { ImpactMarks } from './marks';
import { ImpactParticles } from './particles';
import { makeRng, type Rng } from './rng';

/** An id from the library, or an Object3D that has one (or whose parent has) in `userData.impact`. */
export type ImpactTarget = string | THREE.Object3D;

/** Two things touching, in world space. */
export interface Contact {
  a: ImpactTarget;
  b: ImpactTarget;
  point: THREE.Vector3;
  /** The surface's unit normal at the point. Either way round: it is turned to face `a`. */
  normal: THREE.Vector3;
  /** The velocity of `a` as seen from `b`, in metres a second. */
  velocity: THREE.Vector3;
}

export interface ImpactOptions {
  scene: THREE.Object3D;
  library: ImpactLibrary;
  /** Randomness for the variation between hits; seeded by default. */
  rng?: Rng;
  /** The height debris lands on. Without it, debris falls until it fades. */
  floorY?: number;
}

const TRAIL_STEP = 0.05; // metres of scraping per stretch of trail
const STRONGER = 1.5; // within the repeat guard, only a hit this much stronger gets through

interface Side { body: Body; node: THREE.Object3D | null; key: string }
interface Scrape {
  key: string; a: Side; b: Side; plan: ScrapePlan | null; seen: number;
  point: THREE.Vector3; normal: THREE.Vector3; velocity: THREE.Vector3;
  /** Where the last stretch of trail ended, in the marked object's own space. */
  from: THREE.Vector3 | null; on: THREE.Object3D | null; owed: Map<string, number>;
}

const finite = (v: THREE.Vector3): boolean => Number.isFinite(v.x + v.y + v.z);

/** Turns contacts into sound, particles and marks. */
export class ImpactSystem {
  readonly particles: ImpactParticles;
  readonly marks: ImpactMarks;
  audio: ImpactAudio | null = null;
  private library: ImpactLibrary;
  private readonly rng: Rng;
  private time = 0;
  private readonly recent = new Map<string, { time: number; strength: number }>();
  private readonly scrapes = new Map<string, Scrape>();
  private readonly warned = new Set<string>();

  constructor(options: ImpactOptions) {
    this.library = options.library;
    this.rng = options.rng ?? makeRng(1);
    this.particles = new ImpactParticles(options.library.settings.max_particles, this.rng, options.floorY);
    this.marks = new ImpactMarks(this.rng);
    options.scene.add(this.particles.group, this.marks.group);
  }

  /** Turns sound on. Call it with a context that a click, key or touch has started. */
  attachAudio(context: AudioContext, output: AudioNode): void { this.audio = new ImpactAudio(context, output, this.rng); }

  /** Swaps the library, or takes up edits made to the current one. */
  setLibrary(library: ImpactLibrary): void {
    this.library = library;
    this.audio?.clearCache();
  }

  /** Reports that a contact has begun. Returns what it produced, or null when nothing was due. */
  hit(contact: Contact): HitPlan | null {
    const sides = this.read(contact);
    if (!sides) return null;
    const { a, b, normal } = sides, s = this.library.settings;
    const into = contact.velocity.dot(normal), slide = contact.velocity.clone().addScaledVector(normal, -into);
    const plan = planHit(this.library, a.body, b.body, Math.abs(into), slide.length());
    if (!plan) return null;

    // Physics engines report a resting contact again and again: let one through.
    const key = [a.key, b.key].sort().join('|'), last = this.recent.get(key);
    if (last && this.time - last.time < s.repeat_seconds && plan.strength < last.strength * STRONGER) return null;
    this.recent.set(key, { time: this.time, strength: plan.strength });

    this.audio?.playHit(`${a.body.id}|${b.body.id}`, plan.sound, contact.point, s.max_voices);
    for (const d of plan.debris) this.particles.spawn(d, d.count, contact.point, normal, slide, plan.strength, s.max_particles);
    if (plan.mark) {
      const onA = plan.mark.on === 'a';
      this.marks.stamp(plan.mark, onA ? a.node : b.node, contact.point, onA ? normal.clone().negate() : normal, slide, s.max_marks);
    }
    return plan;
  }

  /**
   * Reports that two things are sliding. Call it every frame while they touch: the scrape ends by
   * itself when the calls stop. `pressure`, 0 to 1, is how hard they are held together.
   */
  scrape(contact: Contact, pressure = 1): ScrapePlan | null {
    const sides = this.read(contact);
    if (!sides) return null;
    const { a, b, normal } = sides;
    const slide = contact.velocity.clone().addScaledVector(normal, -contact.velocity.dot(normal));
    const plan = planScrape(this.library, a.body, b.body, slide.length(), pressure);
    const key = `${a.key}|${b.key}`;
    let live = this.scrapes.get(key);
    if (!live) {
      if (!plan) return null;
      live = { key, a, b, plan, seen: 0, point: new THREE.Vector3(), normal: new THREE.Vector3(), velocity: new THREE.Vector3(), from: null, on: null, owed: new Map() };
      this.scrapes.set(key, live);
    }
    live.a = a; live.b = b; live.plan = plan; live.seen = this.time; // the library may have changed since
    live.point.copy(contact.point); live.normal.copy(normal); live.velocity.copy(slide);
    if (plan) this.audio?.setScrape(key, plan.sound, contact.point, this.library.settings.max_scrapes);
    else this.audio?.stopScrape(key);
    this.extendTrail(live);
    return plan;
  }

  /** Moves everything on by `dt` seconds. The camera, when given, is where the sound is heard from. */
  update(dt: number, camera?: THREE.Camera): void {
    this.time += dt;
    const s = this.library.settings;
    for (const live of this.scrapes.values()) {
      if (this.time - live.seen > s.scrape_release_seconds) { this.endScrape(live); continue; }
      if (!live.plan) continue;
      for (const d of live.plan.debris) { // counts are per second, so part-particles are carried over
        const id = `${d.kind}|${d.color}`, owed = (live.owed.get(id) ?? 0) + d.count * dt, whole = Math.floor(owed);
        live.owed.set(id, owed - whole);
        if (whole) this.particles.spawn(d, whole, live.point, live.normal, live.velocity, live.plan.intensity * 0.6, s.max_particles);
      }
    }
    for (const [key, r] of this.recent) if (this.time - r.time > s.repeat_seconds) this.recent.delete(key);
    this.particles.update(dt);
    if (camera && this.audio) {
      const at = camera.getWorldPosition(new THREE.Vector3()), turn = camera.getWorldQuaternion(new THREE.Quaternion());
      this.audio.setListener(at, new THREE.Vector3(0, 0, -1).applyQuaternion(turn), new THREE.Vector3(0, 1, 0).applyQuaternion(turn));
    }
  }

  get scrapeCount(): number { return this.scrapes.size; }

  /** Removes every particle and mark, and ends every scrape. */
  clear(): void {
    for (const live of this.scrapes.values()) this.endScrape(live);
    this.particles.clear();
    this.marks.clear();
  }

  /** Lets go of everything, when a level closes. */
  dispose(): void {
    this.clear();
    this.particles.dispose();
    this.marks.dispose();
  }

  private endScrape(live: Scrape): void {
    this.audio?.stopScrape(live.key);
    this.scrapes.delete(live.key);
  }

  private extendTrail(live: Scrape): void {
    const mark = live.plan?.mark;
    if (!mark) { live.from = null; return; }
    const side = mark.on === 'a' ? live.a : live.b, node = side.node;
    const local = (p: THREE.Vector3): THREE.Vector3 => (node ? node.worldToLocal(p.clone()) : p.clone());
    if (!live.from || live.on !== node) { live.from = local(live.point); live.on = node; return; }
    const from = node ? node.localToWorld(live.from.clone()) : live.from;
    if (from.distanceTo(live.point) < TRAIL_STEP) return;
    this.marks.trail(mark, node, from, live.point, mark.on === 'a' ? live.normal.clone().negate() : live.normal, this.library.settings.max_marks);
    live.from = local(live.point);
  }

  private read(contact: Contact): { a: Side; b: Side; normal: THREE.Vector3 } | null {
    if (!finite(contact.point) || !finite(contact.normal) || !finite(contact.velocity) || contact.normal.lengthSq() === 0) {
      this.warnOnce('a contact had a missing or non-finite point, normal or velocity');
      return null;
    }
    const a = this.side(contact.a), b = this.side(contact.b);
    if (!a || !b) return null;
    const normal = contact.normal.clone().normalize();
    if (normal.dot(contact.velocity) > 1e-6) normal.negate(); // `a` moves into the surface
    return { a, b, normal };
  }

  private side(target: ImpactTarget): Side | null {
    let id: unknown = target;
    if (typeof target !== 'string') {
      let at: THREE.Object3D | null = target;
      while (at && at.userData.impact === undefined) at = at.parent;
      id = at?.userData.impact;
    }
    const body = typeof id === 'string' ? resolveBody(this.library, id) : null;
    if (!body) { this.warnOnce(`nothing in the library is called ${JSON.stringify(id)}`); return null; }
    const node = typeof target === 'string' ? null : target;
    return { body, node, key: node?.uuid ?? body.id };
  }

  private warnOnce(message: string): void {
    if (this.warned.has(message)) return;
    this.warned.add(message);
    console.warn(`ImpactSystem: ${message}; the contact was ignored`);
  }
}
