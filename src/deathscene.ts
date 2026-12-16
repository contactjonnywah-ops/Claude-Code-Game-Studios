// The death scene (design/game-brief.md, "Death scene"): a cartoon leap and collapse, the
// ghost sitting up out of the body, the Grim Reaper in a puff of smoke with a clipboard, then
// his one-liner, and only then the judgement: a beam of light up to heaven or a trapdoor down to
// hell (Jonny, 2026-12-15: the line comes before the verdict). Runs on its own clock while the
// night stands still.

import * as THREE from 'three';
import { Effects } from './effects';
import type { PersonModel } from './models';

/**
 * Makes a body ethereal, as a soul: its own colours washed pale blue, glowing, see-through
 * (opacity 0 to start), casting no shadow. Returns the new materials, for fading them in. The
 * load-time warm-up (main.ts warmDeath) uses it too, so their shaders are built before play.
 */
export function etherealise(form: THREE.Object3D): THREE.MeshStandardMaterial[] {
  const pale = new THREE.Color('#cfe6ff'), mats: THREE.MeshStandardMaterial[] = [];
  form.traverse(o => {
    const mesh = o as THREE.Mesh;
    if (!mesh.isMesh) return;
    mesh.castShadow = mesh.receiveShadow = false;
    const ghostly = (m: THREE.Material): THREE.Material => {
      const g = new THREE.MeshStandardMaterial({
        map: (m as THREE.MeshStandardMaterial).map ?? null,
        color: ((m as THREE.MeshStandardMaterial).color?.clone() ?? new THREE.Color('#ffffff')).lerp(pale, 0.55),
        emissive: '#6fa8ff', emissiveIntensity: 0.55, roughness: 1, transparent: true, opacity: 0, depthWrite: false,
      });
      mats.push(g);
      return g;
    };
    mesh.material = Array.isArray(mesh.material) ? mesh.material.map(ghostly) : ghostly(mesh.material);
  });
  return mats;
}

export class DeathScene {
  time = 0;
  /** When the Reaper speaks; the verdict follows his line (its recording, or a short read). */
  static readonly LINE_AT = 4.4;
  /** How long his line stays up with no recording; the longest a recording may hold the verdict. */
  static readonly READ = 2.6; static readonly MAX_WAIT = 20;
  /** From the verdict to the end of the scene. */
  static readonly AFTER = 5.2;
  private verdictAt = DeathScene.LINE_AT + DeathScene.READ;
  get length(): number { return Math.min(this.verdictAt, DeathScene.LINE_AT + DeathScene.MAX_WAIT) + DeathScene.AFTER; }
  private fx: Effects;
  private soul = new THREE.Group();
  private reaper = new THREE.Group();
  private verdictFx = new THREE.Group();
  private flames: THREE.Mesh[] = [];
  private said = { hmm: false, line: false, smoke: false, verdict: false };
  /**
   * Called as the Reaper says his line: main.ts plays its recording and returns true if there is
   * one, then calls speaking() with its length once known. The verdict waits for it.
   */
  onLine?: () => boolean;
  /** Called as the Reaper appears in his puff of smoke (main.ts plays its sound). */
  onArrive?: () => void;
  /** The soul starts lying in the body and sits up out of it (radians about its own x). */
  private soulLie = 0;

  /** The soul's see-through materials, faded in together. */
  private soulMats: THREE.Material[] = [];

  /**
   * form: the victim's own body to rise as their soul (a fresh copy of their model, or of their
   * code-drawn body), made ethereal here; mixer: its animation, if a model (Jonny, 2026-12-14:
   * the soul is an ethereal version of them, not a generic shape).
   */
  constructor(private view: THREE.Scene, private at: THREE.Vector3, readonly verdict: 'heaven' | 'hell',
    private line: string, private onVerdict: (v: 'heaven' | 'hell') => void,
    form: THREE.Object3D | null = null, facing = 0, private mixer: THREE.AnimationMixer | null = null,
    reaperAt: THREE.Vector3 | null = null, private reaperRig: PersonModel | null = null) {
    this.fx = new Effects(view, () => this.time);
    this.fx.camera = view.userData.camera;
    if (!form) {
      // No body to copy: a pale person-shaped wisp.
      form = new THREE.Group();
      const m = new THREE.MeshStandardMaterial({ color: '#dff0ff' });
      const torso = new THREE.Mesh(new THREE.CapsuleGeometry(0.22, 0.55, 4, 12), m);
      torso.position.y = 0.95;
      const head = new THREE.Mesh(new THREE.SphereGeometry(0.17, 16, 12), m);
      head.position.y = 1.52;
      form.add(torso, head);
    }
    // Ethereal: their own colours washed pale blue, glowing, see-through, no shadow.
    this.soulMats.push(...etherealise(form));
    form.visible = true;
    this.soul.add(form);
    this.soul.position.copy(at);
    this.soul.rotation.y = facing;
    this.soulLie = -Math.PI / 2;
    // The Reaper: Jonny's rigged model (standing idle), else robe, hood, skull, scythe and clipboard.
    if (reaperRig) {
      (reaperRig.actions.get('Reap') ?? reaperRig.actions.get('Idle'))?.play();
      this.reaper.add(reaperRig.root);
    } else this.codeReaper();
    this.reaper.position.copy(reaperAt ?? at.clone().add(new THREE.Vector3(1.3, 0, 0.3)));
    this.reaper.lookAt(at.x, this.reaper.position.y, at.z);
    this.reaper.visible = false;
    view.add(this.soul, this.reaper, this.verdictFx);
  }

  /** The Reaper drawn in code, when his model is missing. */
  private codeReaper(): void {
    const robe = new THREE.MeshStandardMaterial({ color: '#141418', roughness: 0.9 });
    const body = new THREE.Mesh(new THREE.ConeGeometry(0.45, 1.7, 16), robe);
    body.position.y = 0.85;
    const hood = new THREE.Mesh(new THREE.SphereGeometry(0.24, 16, 12), robe);
    hood.position.y = 1.78;
    const skull = new THREE.Mesh(new THREE.SphereGeometry(0.15, 16, 12), new THREE.MeshStandardMaterial({ color: '#efe8d8' }));
    skull.position.set(0, 1.74, 0.1);
    const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.025, 2.2, 8), new THREE.MeshStandardMaterial({ color: '#5a3d28' }));
    pole.position.set(0.45, 1.1, 0);
    const blade = new THREE.Mesh(new THREE.TorusGeometry(0.45, 0.04, 6, 20, Math.PI * 0.6), new THREE.MeshStandardMaterial({ color: '#c8ccd4', metalness: 0.8, roughness: 0.3 }));
    blade.position.set(0.25, 2.15, 0);
    blade.rotation.z = Math.PI * 0.15;
    const board = new THREE.Mesh(new THREE.BoxGeometry(0.28, 0.36, 0.03), new THREE.MeshStandardMaterial({ color: '#8a5a2a' }));
    board.position.set(-0.28, 1.2, 0.3);
    board.rotation.x = -0.5;
    const paper = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.3, 0.01), new THREE.MeshStandardMaterial({ color: '#ffffff' }));
    paper.position.set(-0.28, 1.21, 0.32);
    paper.rotation.x = -0.5;
    this.reaper.add(body, hood, skull, pole, blade, board, paper);
  }

  get done(): boolean { return this.time >= this.length; }
  /** The camera: the Reaper turns half towards it, so he is seen addressing the soul. */
  watcher: THREE.Object3D | null = null;
  /** Whether the verdict has been shown. */
  get judged(): boolean { return this.said.verdict; }

  /** The victim's body: a cartoon leap, then a collapse. Call after the victim is drawn. */
  pose(body: THREE.Group): void {
    if (this.time < 1.2) body.position.y = this.at.y + Math.sin(Math.PI * (this.time / 1.2)) * 0.9 + (this.time > 0.9 ? 0.2 : 0);
  }

  update(dt: number): void {
    this.time += dt;
    const t = this.time;
    // The ghost sits up out of the body, confused.
    this.mixer?.update(dt);
    if (this.reaper.visible) this.reaperRig?.mixer.update(dt);
    if (this.watcher) {
      const c = this.watcher.position, r = this.reaper.position;
      const tx = (this.at.x + c.x) / 2, tz = (this.at.z + c.z) / 2;
      this.reaper.rotation.set(0, Math.atan2(tx - r.x, tz - r.z), 0);
    }
    const form = this.soul.children[0];
    form.rotation.x = this.soulLie;
    if (t > 1.3) {
      const k = Math.min(1, (t - 1.3) / 1.2);
      for (const m of this.soulMats) m.opacity = 0.55 * k;
      form.rotation.x = this.soulLie * (1 - k);
      this.soul.position.y = this.at.y + 0.2 + k * 0.1 + Math.sin(t * 3) * 0.04;
    }
    if (t > 2.6 && !this.said.smoke) {
      this.said.smoke = true;
      this.onArrive?.();
      // He arrives in a billow of grey smoke (an animated puff where the sheet loaded).
      const at = this.reaper.position.clone().setY(this.at.y + 1.1);
      if (!this.fx.flipbook('puff', at, 3.2, 1.6, { color: '#8a8a94', opacity: 0.95 })) this.fx.cloud(this.reaper.position.clone(), '#7a7a80', 1.4);
    }
    if (t > 2.9) this.reaper.visible = true;
    if (t > 3.3 && !this.said.hmm) {
      this.said.hmm = true;
      this.fx.words('Hmm…', this.reaper.position.clone().setY(this.at.y + 2.5), '#ffffff', 1.4, { size: 1 });
    }
    if (t > DeathScene.LINE_AT && !this.said.line) {
      this.said.line = true;
      if (this.onLine?.()) this.verdictAt = Infinity; // held until speaking() says how long
      else this.showLine(DeathScene.READ);
    }
    const judgeAt = Math.min(this.verdictAt, DeathScene.LINE_AT + DeathScene.MAX_WAIT);
    if (t > judgeAt && !this.said.verdict) { this.said.verdict = true; this.startVerdict(); }
    if (t > judgeAt) {
      const k = Math.min(1, (t - judgeAt) / 2.5);
      this.soul.position.y = this.at.y + 0.3 + (this.verdict === 'heaven' ? k * 5 : -k * 3.2);
      for (const f of this.flames) f.scale.y = 0.7 + Math.abs(Math.sin(t * 9 + f.position.x * 5)) * 0.6;
    }
    this.fx.update();
  }

  /** The recording of his line is this long (seconds; 0 if it failed): show it, judge after it. */
  speaking(seconds: number): void {
    if (this.verdictAt !== Infinity) return;
    const dur = Math.max(DeathScene.READ, seconds);
    this.verdictAt = Math.max(this.time, DeathScene.LINE_AT) + dur + 0.3;
    this.showLine(dur);
  }

  private showLine(dur: number): void {
    this.fx.words(this.line, this.reaper.position.clone().setY(this.at.y + 2.6), '#ffe9a8', dur, { size: 3.4 });
  }

  /**
   * A soft pool of light on the floor, drawn (additive) rather than lit. The scene used to add a
   * strong point light here, which recompiles every material mid-scene and can blow out to a white
   * screen on a phone's GPU (Jonny, 2026-12-14).
   */
  private pool(at: THREE.Vector3, color: string, r: number): THREE.Mesh {
    const c = document.createElement('canvas');
    c.width = c.height = 128;
    const g = c.getContext('2d')!, grad = g.createRadialGradient(64, 64, 0, 64, 64, 64);
    grad.addColorStop(0, 'rgba(255,255,255,0.9)'); grad.addColorStop(1, 'rgba(255,255,255,0)');
    g.fillStyle = grad; g.fillRect(0, 0, 128, 128);
    const disc = new THREE.Mesh(new THREE.PlaneGeometry(r * 2, r * 2), new THREE.MeshBasicMaterial({
      map: new THREE.CanvasTexture(c), color, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
    }));
    disc.rotation.x = -Math.PI / 2;
    disc.position.set(at.x, at.y + 0.04, at.z);
    return disc;
  }

  private startVerdict(): void {
    const at = this.at;
    if (this.verdict === 'heaven') {
      const beam = new THREE.Mesh(new THREE.CylinderGeometry(0.7, 0.9, 14, 24, 1, true),
        new THREE.MeshBasicMaterial({ color: '#fff3b0', transparent: true, opacity: 0.35, side: THREE.DoubleSide, depthWrite: false, blending: THREE.AdditiveBlending }));
      beam.position.set(at.x, at.y + 7, at.z);
      this.verdictFx.add(beam, this.pool(at, '#fff1b0', 1.6));
    } else {
      const hole = new THREE.Mesh(new THREE.CircleGeometry(0.9, 24), new THREE.MeshBasicMaterial({ color: '#120404' }));
      hole.rotation.x = -Math.PI / 2;
      hole.position.set(at.x, at.y + 0.03, at.z);
      this.verdictFx.add(hole, this.pool(at, '#ff4a10', 1.5));
      // Animated fire round the trapdoor until the scene ends; cones where the fire sheet is missing.
      const left = this.length - this.time + 0.5;
      for (let i = 0; i < 9; i++) {
        const a = (i / 9) * Math.PI * 2;
        if (this.fx.flipbook('fire', new THREE.Vector3(at.x + Math.cos(a) * 0.8, at.y + 0.45, at.z + Math.sin(a) * 0.8), 1.1, left, { additive: true, fps: 20 + i, opacity: 0.9 })) continue;
        const flame = new THREE.Mesh(new THREE.ConeGeometry(0.14, 0.6, 8), new THREE.MeshBasicMaterial({ color: i % 2 ? '#ff7a1a' : '#ffcf3a' }));
        flame.position.set(at.x + Math.cos(a) * 0.75, at.y + 0.3, at.z + Math.sin(a) * 0.75);
        this.flames.push(flame);
        this.verdictFx.add(flame);
      }
    }
    this.onVerdict(this.verdict);
  }
}
