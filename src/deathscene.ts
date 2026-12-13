// The death scene (design/game-brief.md, "Death scene"): a cartoon leap and collapse, the
// ghost sitting up out of the body, the Grim Reaper in a puff of smoke with a clipboard, then
// a beam of light up to heaven or a trapdoor down to hell, and his one-liner. Runs on its own
// clock while the night stands still.

import * as THREE from 'three';
import { Effects } from './effects';

export class DeathScene {
  time = 0;
  readonly length = 10;
  private fx: Effects;
  private soul = new THREE.Group();
  private reaper = new THREE.Group();
  private verdictFx = new THREE.Group();
  private flames: THREE.Mesh[] = [];
  private said = { hmm: false, line: false, smoke: false, verdict: false };

  constructor(private view: THREE.Scene, private at: THREE.Vector3, readonly verdict: 'heaven' | 'hell',
    private line: string, private onVerdict: (v: 'heaven' | 'hell') => void) {
    this.fx = new Effects(view, () => this.time);
    this.fx.camera = view.userData.camera;
    // The victim's ghost: a pale see-through copy of a person.
    const ghostMat = new THREE.MeshStandardMaterial({ color: '#dff0ff', emissive: '#7fb0ff', emissiveIntensity: 0.5, transparent: true, opacity: 0, depthWrite: false });
    const torso = new THREE.Mesh(new THREE.CapsuleGeometry(0.22, 0.55, 4, 12), ghostMat);
    torso.position.y = 0.95;
    const head = new THREE.Mesh(new THREE.SphereGeometry(0.17, 16, 12), ghostMat);
    head.position.y = 1.52;
    this.soul.add(torso, head);
    this.soul.position.copy(at);
    this.soul.rotation.x = -Math.PI / 2;
    // The Reaper: robe, hood, skull, scythe and clipboard.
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
    this.reaper.position.copy(at).add(new THREE.Vector3(1.3, 0, 0.3));
    this.reaper.lookAt(at.x, this.reaper.position.y, at.z);
    this.reaper.visible = false;
    view.add(this.soul, this.reaper, this.verdictFx);
  }

  get done(): boolean { return this.time >= this.length; }

  /** The victim's body: a cartoon leap, then a collapse. Call after the victim is drawn. */
  pose(body: THREE.Group): void {
    if (this.time < 1.2) body.position.y = this.at.y + Math.sin(Math.PI * (this.time / 1.2)) * 0.9 + (this.time > 0.9 ? 0.2 : 0);
  }

  update(dt: number): void {
    this.time += dt;
    const t = this.time;
    // The ghost sits up out of the body, confused.
    const mat = (this.soul.children[0] as THREE.Mesh).material as THREE.MeshStandardMaterial;
    if (t > 1.3) {
      const k = Math.min(1, (t - 1.3) / 1.2);
      mat.opacity = 0.7 * k;
      this.soul.rotation.x = -Math.PI / 2 * (1 - k);
      this.soul.position.y = this.at.y + 0.2 + k * 0.1 + Math.sin(t * 3) * 0.04;
    }
    if (t > 2.6 && !this.said.smoke) { this.said.smoke = true; this.fx.cloud(this.reaper.position.clone(), '#7a7a80', 1.4); }
    if (t > 2.9) this.reaper.visible = true;
    if (t > 3.3 && !this.said.hmm) {
      this.said.hmm = true;
      this.fx.words('Hmm…', this.reaper.position.clone().setY(this.at.y + 2.5), '#ffffff', 1.4, { size: 1 });
    }
    if (t > 4.8 && !this.said.verdict) { this.said.verdict = true; this.startVerdict(); }
    if (t > 4.8) {
      const k = Math.min(1, (t - 4.8) / 2.5);
      this.soul.position.y = this.at.y + 0.3 + (this.verdict === 'heaven' ? k * 5 : -k * 3.2);
      for (const f of this.flames) f.scale.y = 0.7 + Math.abs(Math.sin(t * 9 + f.position.x * 5)) * 0.6;
    }
    if (t > 7.2 && !this.said.line) {
      this.said.line = true;
      this.fx.words(this.line, this.reaper.position.clone().setY(this.at.y + 2.6), '#ffe9a8', 2.6, { size: 3.4 });
    }
    this.fx.update();
  }

  private startVerdict(): void {
    const at = this.at;
    if (this.verdict === 'heaven') {
      const beam = new THREE.Mesh(new THREE.CylinderGeometry(0.7, 0.9, 14, 24, 1, true),
        new THREE.MeshBasicMaterial({ color: '#fff3b0', transparent: true, opacity: 0.35, side: THREE.DoubleSide, depthWrite: false, blending: THREE.AdditiveBlending }));
      beam.position.set(at.x, at.y + 7, at.z);
      const glow = new THREE.PointLight('#fff1b0', 8, 8, 2);
      glow.position.set(at.x, at.y + 2.5, at.z);
      this.verdictFx.add(beam, glow);
    } else {
      const hole = new THREE.Mesh(new THREE.CircleGeometry(0.9, 24), new THREE.MeshBasicMaterial({ color: '#120404' }));
      hole.rotation.x = -Math.PI / 2;
      hole.position.set(at.x, at.y + 0.03, at.z);
      const glow = new THREE.PointLight('#ff4a10', 8, 6, 2);
      glow.position.set(at.x, at.y + 0.5, at.z);
      this.verdictFx.add(hole, glow);
      for (let i = 0; i < 7; i++) {
        const a = (i / 7) * Math.PI * 2;
        const flame = new THREE.Mesh(new THREE.ConeGeometry(0.14, 0.6, 8), new THREE.MeshBasicMaterial({ color: i % 2 ? '#ff7a1a' : '#ffcf3a' }));
        flame.position.set(at.x + Math.cos(a) * 0.75, at.y + 0.3, at.z + Math.sin(a) * 0.75);
        this.flames.push(flame);
        this.verdictFx.add(flame);
      }
    }
    this.onVerdict(this.verdict);
  }
}
