// Sparks, chips, shards, splinters, droplets and dust. Every kind is one instanced draw, and all
// kinds share one cap, so a pile-up of contacts costs a fixed amount.

import * as THREE from 'three';
import type { DebrisPlan } from './blend';
import type { Rng } from './rng';

const DUST_PALER = 0.45;

type SolidKind = Exclude<DebrisPlan['kind'], 'dust'>;

interface Particle {
  position: THREE.Vector3; velocity: THREE.Vector3; spin: THREE.Vector3; rotation: THREE.Euler;
  color: THREE.Color; size: number; age: number; life: number;
}

/** How each kind moves. Speeds are metres a second at full strength, lives in seconds. */
const MOTION: Record<DebrisPlan['kind'], { speed: number; spread: number; life: number; gravity: number; drag: number; bounce: number }> = {
  spark: { speed: 5.5, spread: 0.9, life: 0.55, gravity: 7, drag: 1.2, bounce: 0.45 },
  chip: { speed: 2.8, spread: 0.8, life: 1.6, gravity: 9.8, drag: 0.3, bounce: 0.35 },
  shard: { speed: 2.6, spread: 1.1, life: 1.8, gravity: 9.8, drag: 0.4, bounce: 0.25 },
  splinter: { speed: 2.4, spread: 0.9, life: 1.5, gravity: 9.8, drag: 1.2, bounce: 0.2 },
  droplet: { speed: 2.2, spread: 0.7, life: 1, gravity: 9.8, drag: 0.2, bounce: 0 },
  dust: { speed: 0.7, spread: 1.3, life: 1.3, gravity: -0.15, drag: 2.6, bounce: 0 },
};

const chipShape = (): THREE.BufferGeometry => new THREE.DodecahedronGeometry(0.5, 0).scale(1, 0.65, 0.8);
function shardShape(): THREE.BufferGeometry {
  const g = new THREE.CylinderGeometry(0.6, 0.6, 0.08, 3);
  return g.scale(0.6, 1, 1.3);
}
const SOLIDS: Record<SolidKind, () => [THREE.BufferGeometry, THREE.Material]> = {
  // Unlit, additive and beyond white: a spark is its own light.
  spark: () => [new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false })],
  chip: () => [chipShape(), new THREE.MeshStandardMaterial({ roughness: 0.95, flatShading: true })],
  shard: () => [shardShape(), new THREE.MeshStandardMaterial({ roughness: 0.08, metalness: 0.1, transparent: true, opacity: 0.7, flatShading: true })],
  splinter: () => [new THREE.BoxGeometry(0.16, 0.12, 1.4), new THREE.MeshStandardMaterial({ roughness: 0.9 })],
  droplet: () => [new THREE.SphereGeometry(0.5, 8, 6), new THREE.MeshStandardMaterial({ roughness: 0.25 })],
};

// Dust, for WebGLRenderer. Soft round points that grow and fade; one texture-free fragment.
const DUST_VERTEX = /* glsl */ `
  attribute vec3 tint; attribute float width; attribute float alpha;
  uniform float pixelsPerUnit;
  varying vec3 vTint; varying float vAlpha;
  void main() {
    vTint = tint; vAlpha = alpha;
    vec4 seen = modelViewMatrix * vec4(position, 1.0);
    gl_Position = projectionMatrix * seen;
    gl_PointSize = width * pixelsPerUnit / max(-seen.z, 0.01);
  }`;
const DUST_FRAGMENT = /* glsl */ `
  varying vec3 vTint; varying float vAlpha;
  void main() {
    float soft = smoothstep(0.5, 0.0, length(gl_PointCoord - 0.5));
    gl_FragColor = vec4(vTint, vAlpha * soft);
    #include <colorspace_fragment>
  }`;

const scratch = { matrix: new THREE.Matrix4(), turn: new THREE.Quaternion(), scale: new THREE.Vector3(), color: new THREE.Color(), dir: new THREE.Vector3(), Z: new THREE.Vector3(0, 0, 1) };

/** Every particle the impact system throws. */
export class ImpactParticles {
  readonly group = new THREE.Group();
  private readonly live = new Map<DebrisPlan['kind'], Particle[]>();
  private readonly meshes = new Map<SolidKind, THREE.InstancedMesh>();
  private readonly dust: THREE.Points<THREE.BufferGeometry, THREE.ShaderMaterial>;

  /** `capacity` is the most the library may ask for; `floorY` is where debris lands, if anywhere. */
  constructor(private readonly capacity: number, private readonly rng: Rng, private readonly floorY = -Infinity) {
    for (const kind of Object.keys(SOLIDS) as SolidKind[]) {
      const mesh = new THREE.InstancedMesh(...SOLIDS[kind](), capacity);
      mesh.setColorAt(0, new THREE.Color()); // makes the colour buffer before the first compile
      mesh.count = 0;
      mesh.frustumCulled = false; // instances move anywhere, and the bounds would be stale
      mesh.castShadow = kind !== 'spark' && kind !== 'shard';
      this.meshes.set(kind, mesh);
      this.live.set(kind, []);
      this.group.add(mesh);
    }
    this.live.set('dust', []);
    const g = new THREE.BufferGeometry();
    for (const [name, width] of [['position', 3], ['tint', 3], ['width', 1], ['alpha', 1]] as const) {
      g.setAttribute(name, new THREE.BufferAttribute(new Float32Array(capacity * width), width).setUsage(THREE.DynamicDrawUsage));
    }
    g.setDrawRange(0, 0);
    this.dust = new THREE.Points(g, new THREE.ShaderMaterial({
      vertexShader: DUST_VERTEX, fragmentShader: DUST_FRAGMENT, uniforms: { pixelsPerUnit: { value: 1 } }, transparent: true, depthWrite: false,
    }));
    this.dust.frustumCulled = false;
    this.dust.onBeforeRender = (renderer, _scene, camera) => {
      this.dust.material.uniforms.pixelsPerUnit.value = renderer.getDrawingBufferSize(new THREE.Vector2()).y * camera.projectionMatrix.elements[5] / 2;
      this.dust.material.uniformsNeedUpdate = true;
    };
    this.group.add(this.dust);
  }

  /** How many are alive, in all or of one kind. */
  count(kind?: DebrisPlan['kind']): number {
    return kind ? this.live.get(kind)!.length : [...this.live.values()].reduce((n, list) => n + list.length, 0);
  }

  /** Throws one plan's particles off a surface. Past `cap` alive in all, the rest are dropped. */
  spawn(plan: DebrisPlan, count: number, at: THREE.Vector3, normal: THREE.Vector3, slide: THREE.Vector3, strength: number, cap: number): void {
    const room = Math.min(cap, this.capacity) - this.count(), m = MOTION[plan.kind], rng = this.rng, { dir } = scratch;
    const base = new THREE.Color(plan.color);
    if (plan.kind === 'dust') base.lerp(new THREE.Color('#ffffff'), DUST_PALER); // fine powder is paler than what it came from
    for (let i = 0; i < Math.min(count, room); i++) {
      dir.set(rng() * 2 - 1, rng() * 2 - 1, rng() * 2 - 1).normalize().multiplyScalar(m.spread).add(normal);
      const into = dir.dot(normal);
      if (into < 0.05) dir.addScaledVector(normal, 0.05 - into); // never down through the surface
      const speed = m.speed * (0.35 + 0.65 * strength) * (0.35 + 0.8 * rng());
      this.live.get(plan.kind)!.push({
        position: at.clone().addScaledVector(normal, 0.004),
        velocity: dir.normalize().clone().multiplyScalar(speed).addScaledVector(slide, 0.35 * rng()),
        spin: new THREE.Vector3(rng() - 0.5, rng() - 0.5, rng() - 0.5).multiplyScalar(26),
        rotation: new THREE.Euler(rng() * 6.3, rng() * 6.3, rng() * 6.3),
        color: base.clone().multiplyScalar(plan.kind === 'spark' ? 1 : 0.75 + 0.4 * rng()),
        size: plan.size * (0.45 + 0.9 * rng()),
        age: 0,
        life: m.life * (0.5 + 0.7 * rng()),
      });
    }
  }

  /** Moves everything and rewrites the instance buffers. */
  update(dt: number): void {
    for (const [kind, list] of this.live) {
      const m = MOTION[kind], slow = Math.exp(-m.drag * dt);
      let kept = 0;
      for (const p of list) {
        p.age += dt;
        if (p.age >= p.life) continue;
        p.velocity.multiplyScalar(slow).y -= m.gravity * dt;
        p.position.addScaledVector(p.velocity, dt);
        p.rotation.set(p.rotation.x + p.spin.x * dt, p.rotation.y + p.spin.y * dt, p.rotation.z + p.spin.z * dt);
        const floor = this.floorY + p.size * 0.3;
        if (kind !== 'dust' && p.position.y < floor) {
          p.position.y = floor;
          p.velocity.set(p.velocity.x * 0.6, Math.abs(p.velocity.y) * m.bounce, p.velocity.z * 0.6);
          p.spin.multiplyScalar(0.5);
        }
        list[kept++] = p;
      }
      list.length = kept;
      if (kind === 'dust') this.writeDust(list); else this.writeSolid(kind, list);
    }
  }

  /** Removes every particle. */
  clear(): void {
    for (const list of this.live.values()) list.length = 0;
    this.update(0);
  }

  dispose(): void {
    for (const mesh of this.meshes.values()) { mesh.geometry.dispose(); (mesh.material as THREE.Material).dispose(); mesh.dispose(); }
    this.dust.geometry.dispose();
    this.dust.material.dispose();
    this.group.removeFromParent();
  }

  private writeSolid(kind: SolidKind, list: Particle[]): void {
    const mesh = this.meshes.get(kind)!, { matrix, turn, scale, color, dir, Z } = scratch;
    list.forEach((p, i) => {
      const left = 1 - p.age / p.life;
      if (kind === 'spark') { // a streak along its path, cooling as it goes
        const speed = p.velocity.length();
        turn.setFromUnitVectors(Z, dir.copy(p.velocity).divideScalar(speed || 1));
        scale.set(p.size * 0.7, p.size * 0.7, Math.max(p.size, speed * 0.022));
        color.copy(p.color).multiplyScalar(3 * left ** 1.5);
      } else {
        turn.setFromEuler(p.rotation);
        scale.setScalar(p.size * Math.min(1, left * 5)); // shrinks away at the end
        color.copy(p.color);
      }
      mesh.setMatrixAt(i, matrix.compose(p.position, turn, scale));
      mesh.setColorAt(i, color);
    });
    mesh.count = list.length;
    mesh.instanceMatrix.needsUpdate = true;
    mesh.instanceColor!.needsUpdate = true;
  }

  private writeDust(list: Particle[]): void {
    const g = this.dust.geometry, { position, tint, width, alpha } = g.attributes as Record<string, THREE.BufferAttribute>;
    list.forEach((p, i) => {
      const t = p.age / p.life;
      position.setXYZ(i, p.position.x, p.position.y, p.position.z);
      tint.setXYZ(i, p.color.r, p.color.g, p.color.b);
      width.setX(i, p.size * (1 + 3.2 * Math.sqrt(t)));
      alpha.setX(i, 0.42 * (1 - t) ** 1.4);
    });
    g.setDrawRange(0, list.length);
    for (const a of [position, tint, width, alpha]) a.needsUpdate = true;
  }
}
