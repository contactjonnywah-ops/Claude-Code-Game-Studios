// Mortimer's presence in the house (Jonny 2026-12-15: "environmental effects"): a wispy trail
// of ectoplasm when he drifts and a cold glow on the floor under him. Everything here is made
// once and reused, never added or freed during play, and none of it is a light (phone rules,
// .claude memory phone-rendering): additive sprites and one floor decal.

import * as THREE from 'three';

/** Tuning, from data/config.json. */
export interface GhostFxTuning { trailEvery: number; trailLife: number; trailSize: number; frostSize: number; frostOpacity: number }

export class GhostFx {
  private wisps: { s: THREE.Sprite; born: number; drift: THREE.Vector3 }[] = [];
  private next = 0;
  private lastEmit = -Infinity;
  /** The cold patch on the floor under him. */
  readonly frost: THREE.Mesh;

  constructor(view: THREE.Scene, glow: (color: string, size: number) => THREE.Sprite, color: string, private tune: GhostFxTuning, count = 24) {
    for (let i = 0; i < count; i++) {
      const s = glow(color, tune.trailSize);
      s.visible = false;
      s.material.opacity = 0;
      view.add(s);
      this.wisps.push({ s, born: -Infinity, drift: new THREE.Vector3() });
    }
    const c = document.createElement('canvas');
    c.width = c.height = 128;
    const g = c.getContext('2d')!, grad = g.createRadialGradient(64, 64, 4, 64, 64, 64);
    grad.addColorStop(0, 'rgba(210,235,255,0.9)'); grad.addColorStop(0.45, 'rgba(150,200,255,0.35)'); grad.addColorStop(1, 'rgba(120,170,255,0)');
    g.fillStyle = grad; g.fillRect(0, 0, 128, 128);
    // A few frost cracks radiating out.
    g.strokeStyle = 'rgba(230,245,255,0.5)'; g.lineWidth = 1.5;
    for (let i = 0; i < 9; i++) {
      const a = (i / 9) * Math.PI * 2 + (i % 2) * 0.3;
      g.beginPath(); g.moveTo(64 + Math.cos(a) * 14, 64 + Math.sin(a) * 14);
      g.lineTo(64 + Math.cos(a + 0.15) * 40, 64 + Math.sin(a + 0.15) * 40); g.lineTo(64 + Math.cos(a - 0.1) * 54, 64 + Math.sin(a - 0.1) * 54); g.stroke();
    }
    this.frost = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(c), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, opacity: tune.frostOpacity }));
    this.frost.rotation.x = -Math.PI / 2;
    this.frost.scale.setScalar(tune.frostSize);
    this.frost.renderOrder = 1;
    view.add(this.frost);
  }

  /**
   * Each drawn frame. at: his hem; floorY: the floor under him; speed: metres a second; t: clock.
   * A wisp is left behind every trailEvery seconds while he moves; each rises, swells and fades.
   */
  update(at: THREE.Vector3, floorY: number, speed: number, t: number, show = true): void {
    if (show && speed > 0.3 && t - this.lastEmit >= this.tune.trailEvery) {
      this.lastEmit = t;
      const w = this.wisps[this.next];
      this.next = (this.next + 1) % this.wisps.length;
      w.born = t;
      w.s.position.set(at.x + (Math.random() - 0.5) * 0.25, at.y + Math.random() * 0.3, at.z + (Math.random() - 0.5) * 0.25);
      w.drift.set((Math.random() - 0.5) * 0.15, 0.25 + Math.random() * 0.2, (Math.random() - 0.5) * 0.15);
      w.s.visible = true;
    }
    for (const w of this.wisps) {
      if (!w.s.visible) continue;
      const k = (t - w.born) / this.tune.trailLife;
      if (k >= 1 || k < 0 || !show) { w.s.visible = false; continue; }
      w.s.position.addScaledVector(w.drift, 1 / 60);
      w.s.material.opacity = 0.55 * (1 - k) * Math.min(1, k * 6);
      w.s.scale.setScalar(this.tune.trailSize * (0.6 + k * 0.9));
    }
    this.frost.visible = show;
    this.frost.position.set(at.x, floorY + 0.015, at.z);
    (this.frost.material as THREE.MeshBasicMaterial).opacity = this.tune.frostOpacity * (0.8 + Math.sin(t * 2.3) * 0.2);
    this.frost.rotation.z = t * 0.15;
  }
}
