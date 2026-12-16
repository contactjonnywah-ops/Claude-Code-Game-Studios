// What each scare looks like: short-lived animations on lamps, objects and the air. Each
// runs for its ability's duration (data/abilities.json). 

import * as THREE from 'three';
import type { Interactable } from './world';
import { loadable } from './game/inline';

// ---- Flipbooks: animated sprite sheets from the Brackeys VFX bundle (CC0; smoke and fire by
// Thomas Iché, electric ring and vortex by CodeManu). Files are named <name>_<cols>x<rows>.webp.
// Each sheet is one texture shared by every sprite that plays it; a sprite picks its frame in
// its own shader uniform, so nothing is uploaded to the GPU when an effect starts.
const vfxFiles = import.meta.glob<string>('../assets/vfx/*.webp', { eager: true, query: '?url', import: 'default' });
interface Sheet { tex: THREE.Texture; cols: number; rows: number }
const sheets = new Map<string, Sheet>();
/** Loads the sheets (await before play); a sheet that fails is left out and its effect falls back. */
export async function loadVfx(): Promise<void> {
  const loader = new THREE.TextureLoader();
  await Promise.all(Object.entries(vfxFiles).map(async ([path, url]) => {
    const m = /([a-z]+)_(\d+)x(\d+)\.webp$/.exec(path);
    if (!m) return;
    try {
      const tex = await loader.loadAsync(loadable(url));
      tex.colorSpace = THREE.SRGBColorSpace;
      sheets.set(m[1], { tex, cols: +m[2], rows: +m[3] });
    } catch { /* the code-drawn effect instead */ }
  }));
}
/** Whether a sheet loaded (tests and fallbacks). */
export const hasSheet = (name: string): boolean => sheets.has(name);
const FLIP_VERT = `
uniform vec2 uScale; uniform float uRot; uniform vec4 uFrame; varying vec2 vUv;
void main() {
  vec4 mv = modelViewMatrix * vec4(0.0, 0.0, 0.0, 1.0);
  vec2 p = position.xy * uScale; float c = cos(uRot), s = sin(uRot);
  mv.xy += vec2(c * p.x - s * p.y, s * p.x + c * p.y);
  gl_Position = projectionMatrix * mv;
  vUv = uFrame.xy + uv * uFrame.zw;
}`;
const FLIP_FRAG = `
uniform sampler2D uMap; uniform vec3 uColor; uniform float uOpacity; varying vec2 vUv;
void main() {
  vec4 t = texture2D(uMap, vUv);
  gl_FragColor = vec4(t.rgb * uColor, t.a * uOpacity);
  #include <colorspace_fragment>
}`;
/** How a flipbook plays: tint, additive glow, frames per second if it loops, drift per second. */
export interface FlipOpts { color?: string; additive?: boolean; fps?: number; rise?: number; opacity?: number; spin?: number; fade?: boolean }

interface Effect { until: number; tick(left: number, k: number): void; end(): void }

/** Runs scare animations against the game clock (seconds). */
export class Effects {
  private list: (Effect & { dur: number })[] = [];
  /** True when physics moves the object: a levitated one is then dropped, not set down. */
  loose?: (o: Interactable) => boolean;
  /** The camera words face; defaults to the scene's. */
  camera?: THREE.Camera;
  constructor(private view: THREE.Scene, private now: () => number) {}

  /** Takes a finished effect out of view and frees its GPU memory (geometry, material, texture).
   *  Effects used to leave these behind; over a long night phones ran out and the screen went white. */
  private drop(...objs: THREE.Object3D[]): void {
    for (const obj of objs) {
      obj.removeFromParent();
      obj.traverse(o => {
        const m = o as THREE.Mesh;
        if (!(o instanceof THREE.Sprite)) m.geometry?.dispose(); // sprites share one geometry
        for (const mat of ([] as THREE.Material[]).concat(m.material ?? [])) {
          if (mat === Effects.glowMat) continue;
          (mat as THREE.MeshBasicMaterial).map?.dispose();
          mat.dispose();
        }
      });
    }
  }

  /** A soft additive glow, shared by every effect: stands in for a light, so the scene's light count never changes. */
  private static glowMat?: THREE.SpriteMaterial;
  glow(color: string, size: number): THREE.Sprite {
    if (!Effects.glowMat) {
      const c = document.createElement('canvas');
      c.width = c.height = 64;
      const g = c.getContext('2d')!, grad = g.createRadialGradient(32, 32, 0, 32, 32, 32);
      grad.addColorStop(0, 'rgba(255,255,255,1)'); grad.addColorStop(1, 'rgba(255,255,255,0)');
      g.fillStyle = grad; g.fillRect(0, 0, 64, 64);
      Effects.glowMat = new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(c), blending: THREE.AdditiveBlending, depthWrite: false, transparent: true });
    }
    const mat = Effects.glowMat.clone(); // own colour and opacity; the texture stays shared
    mat.color.set(color);
    const sp = new THREE.Sprite(mat);
    sp.scale.setScalar(size);
    return sp;
  }

  private add(dur: number, tick: Effect['tick'], end: () => void): void {
    this.list.push({ until: this.now() + dur, dur, tick, end });
  }

  /** Advances every effect; call once a step. */
  update(): void {
    for (let i = this.list.length - 1; i >= 0; i--) {
      const e = this.list[i], left = e.until - this.now();
      if (left <= 0) { e.end(); this.list.splice(i, 1); } else e.tick(left, 1 - left / e.dur);
    }
  }

  flicker(lamp: THREE.PointLight, base: number, dur: number): void {
    this.add(dur, left => { lamp.intensity = base * (Math.sin(left * 47) > 0.2 ? 1 : 0.05); }, () => { lamp.intensity = base; });
  }

  /**
   * An animated sprite sheet at a point, facing the camera: size in metres, dur in seconds. Plays
   * through once over dur, or loops at fps. Returns null (and shows nothing) if the sheet is missing.
   */
  flipbook(name: string, at: THREE.Vector3, size: number, dur: number, o: FlipOpts = {}): THREE.Sprite | null {
    const sh = sheets.get(name);
    if (!sh) return null;
    const frames = sh.cols * sh.rows, w = 1 / sh.cols, h = 1 / sh.rows;
    const mat = new THREE.ShaderMaterial({
      vertexShader: FLIP_VERT, fragmentShader: FLIP_FRAG, transparent: true, depthWrite: false,
      blending: o.additive ? THREE.AdditiveBlending : THREE.NormalBlending,
      uniforms: {
        uMap: { value: sh.tex }, uColor: { value: new THREE.Color(o.color ?? '#ffffff') }, uOpacity: { value: o.opacity ?? 1 },
        uScale: { value: new THREE.Vector2(size, size) }, uRot: { value: Math.random() * (o.spin === undefined ? 0 : Math.PI * 2) }, uFrame: { value: new THREE.Vector4(0, 1 - h, w, h) },
      },
    });
    const sp = new THREE.Sprite(mat as unknown as THREE.SpriteMaterial);
    sp.position.copy(at);
    sp.renderOrder = 2;
    this.view.add(sp);
    const start = this.now(), base = at.y, u = mat.uniforms;
    this.add(dur, (_, k) => {
      const f = o.fps ? Math.floor((this.now() - start) * o.fps) % frames : Math.min(frames - 1, Math.floor(k * frames));
      (u.uFrame.value as THREE.Vector4).set((f % sh.cols) * w, 1 - (Math.floor(f / sh.cols) + 1) * h, w, h);
      if (o.rise) sp.position.y = base + o.rise * (this.now() - start);
      if (o.spin) u.uRot.value += o.spin / 60;
      if (o.fade !== false && o.fps) u.uOpacity.value = (o.opacity ?? 1) * Math.min(1, k * 6, (1 - k) * 4);
    }, () => this.drop(sp));
    return sp;
  }

  /**
   * Adds to `into` one still sprite per flipbook sheet, plain and additive, so renderer.compile and
   * initTexture build their shaders and upload the sheets at load (main.ts warmDeath), not the
   * first time a puff or the hell fire plays.
   */
  static warmSheets(into: THREE.Object3D): THREE.Texture[] {
    const texs: THREE.Texture[] = [];
    for (const sh of sheets.values()) {
      texs.push(sh.tex);
      for (const blending of [THREE.NormalBlending, THREE.AdditiveBlending]) {
        const mat = new THREE.ShaderMaterial({
          vertexShader: FLIP_VERT, fragmentShader: FLIP_FRAG, transparent: true, depthWrite: false, blending,
          uniforms: { uMap: { value: sh.tex }, uColor: { value: new THREE.Color() }, uOpacity: { value: 0 }, uScale: { value: new THREE.Vector2(1, 1) }, uRot: { value: 0 }, uFrame: { value: new THREE.Vector4(0, 0, 1, 1) } },
        });
        into.add(new THREE.Sprite(mat as unknown as THREE.SpriteMaterial));
      }
    }
    return texs;
  }

  /** An expanding ring on the floor: a knock, a touch. */
  ripple(at: THREE.Vector3, color: string, dur: number, size = 2.5): void {
    const ring = new THREE.Mesh(new THREE.RingGeometry(0.9, 1, 32), new THREE.MeshBasicMaterial({ color, transparent: true, side: THREE.DoubleSide }));
    ring.rotation.x = -Math.PI / 2;
    ring.position.copy(at).setY(at.y + 0.05);
    this.view.add(ring);
    this.add(dur, (_, k) => { ring.scale.setScalar(0.2 + k * size); (ring.material as THREE.MeshBasicMaterial).opacity = 1 - k; }, () => this.drop(ring));
  }

  /** A drifting haze of soft spheres: a cold spot (blue), a foul smell (green). */
  cloud(at: THREE.Vector3, color: string, dur: number): void {
    if (hasSheet('smoke')) {
      // Wisps of animated smoke in the colour, drifting up and round.
      for (let i = 0; i < 7; i++) {
        const a = (i / 7) * Math.PI * 2, r = 0.3 + (i % 3) * 0.35;
        this.flipbook('smoke', new THREE.Vector3(at.x + Math.cos(a) * r, at.y + 0.5 + (i % 2) * 0.4, at.z + Math.sin(a) * r), 1.3 + (i % 3) * 0.4, dur,
          { color, fps: 16 + i, rise: 0.35, opacity: 0.8, spin: i % 2 ? 0.4 : -0.4 });
      }
      return;
    }
    const mat = new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0, depthWrite: false });
    const puffs = Array.from({ length: 14 }, (_, i) => {
      const m = new THREE.Mesh(new THREE.SphereGeometry(0.35 + (i % 3) * 0.12, 10, 8), mat);
      m.userData.a = (i / 14) * Math.PI * 2;
      m.userData.r = 0.4 + (i % 4) * 0.35;
      this.view.add(m);
      return m;
    });
    this.add(dur, (_, k) => {
      mat.opacity = 0.35 * Math.sin(Math.PI * k);
      for (const p of puffs) {
        const a = p.userData.a + k * 2, r = p.userData.r;
        p.position.set(at.x + Math.cos(a) * r, at.y + 0.5 + k * 1.2 + (p.userData.r % 0.5), at.z + Math.sin(a) * r);
      }
    }, () => this.drop(...puffs));
  }

  /** Words in the air or on a wall: writing (stays), a whisper (floats up and fades). */
  words(text: string, at: THREE.Vector3, color: string, dur: number, opts: { yaw?: number; rise?: number; size?: number } = {}): void {
    const c = document.createElement('canvas');
    const g0 = c.getContext('2d')!;
    g0.font = 'bold 84px Georgia, serif';
    c.width = Math.max(512, Math.ceil(g0.measureText(text).width) + 48); c.height = 128;
    const g = c.getContext('2d')!;
    g.font = 'bold 84px Georgia, serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.lineWidth = 8; g.strokeStyle = 'rgba(0,0,0,0.55)'; g.strokeText(text, c.width / 2, 64);
    g.fillStyle = color; g.fillText(text, c.width / 2, 64);
    const tex = new THREE.CanvasTexture(c);
    tex.colorSpace = THREE.SRGBColorSpace;
    // Billboarded words float over everything (walls would otherwise cut them off).
    const mat = new THREE.MeshBasicMaterial({ map: tex, transparent: true, side: THREE.DoubleSide, depthWrite: false, depthTest: opts.yaw !== undefined });
    const size = opts.size ?? 1.6;
    const m = new THREE.Mesh(new THREE.PlaneGeometry(size, (size * 128) / c.width), mat);
    m.position.copy(at);
    if (opts.yaw === undefined) { m.userData.billboard = true; m.renderOrder = 10; } else m.rotation.y = opts.yaw;
    this.view.add(m);
    this.add(dur, (_, k) => {
      mat.opacity = Math.min(1, k * 20, (1 - k) * 4);
      m.position.y = at.y + (opts.rise ?? 0) * k;
      if (m.userData.billboard) m.quaternion.copy((this.camera ?? this.view.userData.camera as THREE.Camera).quaternion);
    }, () => this.drop(m));
  }

  /** Tips an object over, or stands it back up. */
  tip(o: Interactable, dur: number): void {
    const from = o.group.rotation.x, to = o.tipped ? 0 : Math.PI / 2.2;
    o.tipped = !o.tipped;
    this.add(dur, (_, k) => { o.group.rotation.x = from + (to - from) * k; }, () => { o.group.rotation.x = to; });
  }

  /** A hard jolt: a slammed cupboard. */
  jolt(o: Interactable, dur: number): void {
    const base = o.group.position.clone();
    o.busy = true;
    this.add(dur, (_, k) => { o.group.position.x = base.x + Math.sin(k * 40) * 0.06 * (1 - k); }, () => { o.group.position.copy(base); o.busy = false; });
  }

  /** An appliance switching itself on: it buzzes and glows. */
  possess(o: Interactable, dur: number): void {
    const base = o.group.position.clone();
    const light = this.glow('#7fd4ff', 1.6);
    light.position.set(0, 0.8, 0.4);
    o.group.add(light);
    o.busy = true;
    this.add(dur, (left) => {
      o.group.position.y = base.y + Math.abs(Math.sin(left * 30)) * 0.03;
      light.material.opacity = 0.55 + Math.sin(left * 23) * 0.35;
    }, () => { o.group.position.copy(base); this.drop(light); o.busy = false; });
  }

  /** Hurls an object in an arc to `to`, where it lands tipped over. */
  hurl(o: Interactable, to: THREE.Vector3, dur: number): void {
    const from = o.group.position.clone();
    o.busy = true;
    this.add(dur, (_, k) => {
      o.group.position.lerpVectors(from, to, k);
      o.group.position.y += Math.sin(Math.PI * k) * 1.4;
      o.group.rotation.z = k * 9;
    }, () => { o.group.position.copy(to); o.group.rotation.z = Math.PI / 2; o.tipped = true; o.busy = false; });
  }

  /** Lifts furniture into the air and wobbles it; then it crashes down (loose) or is set back. */
  lift(o: Interactable, dur: number): void {
    const base = o.group.position.clone(), drop = this.loose?.(o) ?? false;
    o.busy = true;
    this.add(dur, (left, k) => {
      o.group.position.y = base.y + Math.min(1, k * 5, drop ? 1 : (1 - k) * 10) * 1.1;
      o.group.rotation.z = Math.sin(left * 5) * 0.12;
    }, () => { if (!drop) { o.group.position.copy(base); o.group.rotation.z = 0; } o.busy = false; });
  }

  /** Phobia illusion: a ring of the phobia's picture swirling round the victim. */
  swarm(glyph: string, at: THREE.Vector3, dur: number): void {
    const c = document.createElement('canvas');
    c.width = c.height = 128;
    const g = c.getContext('2d')!;
    g.font = '96px sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillText(glyph, 64, 70);
    const tex = new THREE.CanvasTexture(c);
    tex.colorSpace = THREE.SRGBColorSpace;
    const mat = new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false });
    const bits = Array.from({ length: 8 }, (_, i) => { const sp = new THREE.Sprite(mat); sp.scale.setScalar(0.7); sp.userData.a = (i / 8) * Math.PI * 2; this.view.add(sp); return sp; });
    this.add(dur, (_, k) => {
      mat.opacity = Math.min(1, k * 6, (1 - k) * 4);
      for (const b of bits) {
        const a = b.userData.a + k * 7, r = 1.6 - k * 0.9;
        b.position.set(at.x + Math.cos(a) * r, at.y + 0.8 + Math.sin(a * 2) * 0.3 + k * 0.6, at.z + Math.sin(a) * r);
      }
    }, () => this.drop(...bits));
  }

  /** Apparition: the poltergeist rears up, huge and glowing, then fades. */
  apparition(at: THREE.Vector3, color: string, glow: string, dur: number): void {
    const mat = new THREE.MeshStandardMaterial({ color, emissive: glow, emissiveIntensity: 1.2, transparent: true, opacity: 0, depthWrite: false });
    const fig = new THREE.Group();
    const body = new THREE.Mesh(new THREE.ConeGeometry(0.9, 2.6, 20, 1, true), mat);
    body.position.y = 1.3;
    const head = new THREE.Mesh(new THREE.SphereGeometry(0.55, 20, 14), mat);
    head.position.y = 2.7;
    const eyeMat = new THREE.MeshBasicMaterial({ color: '#05050a' });
    for (const x of [-0.2, 0.2]) { const e = new THREE.Mesh(new THREE.SphereGeometry(0.1, 8, 6), eyeMat); e.position.set(x, 2.78, 0.48); fig.add(e); }
    const light = this.glow(glow, 4);
    light.position.y = 1.8;
    fig.add(body, head, light);
    fig.position.copy(at);
    this.view.add(fig);
    this.add(dur, (left, k) => {
      const show = Math.min(1, k * 5, (1 - k) * 4);
      mat.opacity = 0.75 * show; light.material.opacity = 0.6 * show;
      fig.scale.setScalar(0.6 + show * 0.6);
      fig.rotation.y = Math.sin(left * 3) * 0.3;
      fig.position.y = at.y + Math.sin(left * 4) * 0.1;
    }, () => this.drop(fig));
  }

  /**
   * Mortimer passes through a wall: a ring of ectoplasm ripples out across the wall where he went
   * through, a spray of glowing motes bursts out of both faces, and the wall itself glows for a
   * moment (its emissive colour, so no light is added). yaw is the wall's direction.
   */
  phase(at: THREE.Vector3, yaw: number, color: string, mats: THREE.MeshStandardMaterial[], dur = 0.9): void {
    const ringMat = new THREE.MeshBasicMaterial({ color, transparent: true, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, depthWrite: false });
    const rings = [0, 1].map(i => {
      const r = new THREE.Mesh(new THREE.RingGeometry(0.75, 1, 40), i ? ringMat.clone() : ringMat);
      r.position.copy(at);
      r.rotation.y = yaw; // the ring lies in the wall's plane
      this.view.add(r);
      return r;
    });
    const normal = new THREE.Vector3(Math.sin(yaw), 0, Math.cos(yaw));
    const motes = Array.from({ length: 18 }, (_, i) => {
      const m = this.glow(color, 0.3 + (i % 3) * 0.08);
      const side = i % 2 ? 1 : -1, spread = new THREE.Vector3(Math.cos(yaw) * (Math.random() - 0.5), (Math.random() - 0.3) * 0.9, -Math.sin(yaw) * (Math.random() - 0.5));
      m.userData.v = normal.clone().multiplyScalar(side * (0.8 + Math.random() * 0.9)).add(spread);
      m.position.copy(at);
      this.view.add(m);
      return m;
    });
    this.flipbook('vortex', at, 1.6, dur * 1.2, { color, additive: true, opacity: 0.8 });
    const glowFrom = mats.map(m => ({ m, c: m.emissive.clone(), k: m.emissiveIntensity }));
    const tint = new THREE.Color(color);
    this.add(dur, (_, k) => {
      rings.forEach((r, i) => {
        const kk = Math.max(0, k - i * 0.18) / (1 - i * 0.18);
        r.scale.setScalar(0.2 + kk * 1.3);
        (r.material as THREE.MeshBasicMaterial).opacity = (1 - kk) * 0.9;
      });
      for (const m of motes) {
        m.position.addScaledVector(m.userData.v as THREE.Vector3, 1 / 60);
        (m.userData.v as THREE.Vector3).multiplyScalar(0.96);
        m.material.opacity = 1 - k;
      }
      const w = Math.sin(Math.min(1, k * 1.6) * Math.PI) * 0.7;
      for (const g of glowFrom) { g.m.emissive.copy(g.c).lerp(tint, w); g.m.emissiveIntensity = Math.max(g.k, w); }
    }, () => {
      for (const g of glowFrom) { g.m.emissive.copy(g.c); g.m.emissiveIntensity = g.k; }
      this.drop(...rings, ...motes);
    });
  }

  /** Possess object: it shuffles around in a little circle on its own, rocking as it goes. */
  wander(o: Interactable, dur: number): void {
    const base = o.group.position.clone();
    o.busy = true;
    this.add(dur, (left, k) => {
      const a = k * Math.PI * 6, r = 0.5 * Math.min(1, k * 8, (1 - k) * 8);
      o.group.position.set(base.x + Math.sin(a) * r, base.y + Math.abs(Math.sin(left * 9)) * 0.08, base.z + (1 - Math.cos(a)) * r * 0.5);
      o.group.rotation.z = Math.sin(left * 9) * 0.15;
    }, () => { o.group.position.copy(base); o.group.rotation.z = 0; o.busy = false; });
  }
}
