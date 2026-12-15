// Final Destination prototype: the hazards in the house, drawn and animated. Rules are in
// src/game/hazards.ts; main.ts decides when one springs. Every mesh is made once at load and
// kept (none added or freed during play), so the phone rules hold.

import * as THREE from 'three';
import type { HazardDef, Outcome } from './game/hazards';
import { propModel, treeProps } from './models';

/** One hazard in the house: its object, and what has happened to it tonight. */
export interface HazardProp {
  def: HazardDef;
  /** Pivot at the object's base, on the edge it falls over. */
  root: THREE.Group;
  /** Floating mark shown when Mortimer is near an unprimed hazard. */
  mark: THREE.Sprite;
  /** Faint spectral glow on a primed hazard (its residue). */
  aura: THREE.Sprite;
  primed: boolean;
  spent: boolean;
  anim: { kind: Outcome | 'prime'; t: number } | null;
}

const mat = (color: string, extra: Partial<THREE.MeshStandardMaterialParameters> = {}): THREE.MeshStandardMaterial =>
  new THREE.MeshStandardMaterial({ color, roughness: 0.7, ...extra });
const box = (w: number, h: number, d: number, m: THREE.Material, y = h / 2): THREE.Mesh => {
  const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m);
  b.position.y = y; b.castShadow = true; b.receiveShadow = true;
  return b;
};

let markMat: THREE.SpriteMaterial | undefined, auraMat: THREE.SpriteMaterial | undefined;
function sprites(): { mark: THREE.SpriteMaterial; aura: THREE.SpriteMaterial } {
  if (!markMat || !auraMat) {
    const c = document.createElement('canvas'); c.width = c.height = 64;
    const g = c.getContext('2d')!;
    g.fillStyle = 'rgba(170,120,255,0.95)'; g.beginPath(); g.arc(32, 32, 28, 0, Math.PI * 2); g.fill();
    g.lineWidth = 4; g.strokeStyle = '#1e1033'; g.stroke();
    g.font = '34px sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText('⚙️', 32, 35);
    markMat = new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(c), depthTest: false, transparent: true });
    const a = document.createElement('canvas'); a.width = a.height = 64;
    const h = a.getContext('2d')!, grad = h.createRadialGradient(32, 32, 0, 32, 32, 32);
    grad.addColorStop(0, 'rgba(255,255,255,1)'); grad.addColorStop(1, 'rgba(255,255,255,0)');
    h.fillStyle = grad; h.fillRect(0, 0, 64, 64);
    auraMat = new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(a), color: '#a070ff', blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, opacity: 0.5 });
  }
  return { mark: markMat, aura: auraMat };
}

/** The object itself, built facing +Z with its base at the origin. */
function build(look: HazardDef['look']): { body: THREE.Object3D; height: number } {
  const g = new THREE.Group();
  if (look === 'clock') {
    const wood = mat('#5a3418');
    g.add(box(0.5, 2.0, 0.34, wood));
    const face = new THREE.Mesh(new THREE.CircleGeometry(0.17, 24), mat('#f3ead2'));
    face.position.set(0, 1.65, 0.175); g.add(face);
    const pend = box(0.04, 0.5, 0.02, mat('#c9a04a', { metalness: 0.6 }), 0.9); pend.position.z = 0.18; g.add(pend);
    return { body: g, height: 2.0 };
  }
  if (look === 'bookcase') {
    g.add(box(1.0, 1.8, 0.32, mat('#6b4a2a')));
    const spines = ['#7a1f1f', '#1f3a7a', '#2a5a2a', '#8a6a1a', '#4a2a5a'];
    for (let r = 0; r < 4; r++) for (let i = 0; i < 6; i++) {
      const b = box(0.12, 0.3, 0.05, mat(spines[(r * 3 + i) % spines.length]), 0.2 + r * 0.42); b.position.x = -0.38 + i * 0.15; b.position.z = 0.15; g.add(b);
    }
    return { body: g, height: 1.8 };
  }
  if (look === 'toaster') {
    const t = box(0.28, 0.2, 0.16, mat('#c8ccd2', { metalness: 0.7, roughness: 0.3 }), 0.92 + 0.1); g.add(t);
    const cord = box(0.02, 0.02, 0.5, mat('#222'), 0.93); cord.position.set(0.12, 0, -0.2); g.add(cord);
    return { body: g, height: 1.2 };
  }
  if (look === 'skate') {
    const model = propModel(treeProps.skate, 0.2); // KayKit roller skate, else drawn here
    if (model) { model.traverse(o => { o.castShadow = true; }); g.add(model); return { body: g, height: 0.2 }; }
    const s = box(0.12, 0.06, 0.3, mat('#c0392b'), 0.07); g.add(s);
    for (const [x, z] of [[-0.05, -0.1], [0.05, -0.1], [-0.05, 0.1], [0.05, 0.1]]) {
      const w = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 0.03, 10), mat('#eee'));
      w.rotation.z = Math.PI / 2; w.position.set(x, 0.03, z); g.add(w);
    }
    return { body: g, height: 0.15 };
  }
  // A puddle of bathwater.
  const p = new THREE.Mesh(new THREE.CircleGeometry(0.6, 24), mat('#8fc8ff', { transparent: true, opacity: 0.55, roughness: 0.05, metalness: 0.2 }));
  p.rotation.x = -Math.PI / 2; p.position.y = 0.012; p.receiveShadow = true; g.add(p);
  return { body: g, height: 0.05 };
}

/** Builds every hazard of the house onto its floor's group. */
export function buildHazards(defs: HazardDef[], levels: { group: THREE.Group }[], touch: boolean): HazardProp[] {
  const { mark, aura } = sprites();
  return defs.map(def => {
    const { body, height } = build(def.look);
    const root = new THREE.Group();
    // Tall things fall over the edge of their base on the push side.
    const tall = def.look === 'clock' || def.look === 'bookcase';
    const edge = new THREE.Vector3(def.push[0], 0, def.push[1]).multiplyScalar(tall ? 0.17 : 0);
    root.position.set(def.at[0] + edge.x, 0, def.at[1] + edge.z);
    body.position.sub(edge);
    body.rotation.y = def.rot ?? 0;
    root.add(body);
    // Hidden until primed: the skate is left there, the water sloshed out.
    root.visible = !(def.look === 'skate' || def.look === 'puddle');
    const m = new THREE.Sprite(mark); m.scale.setScalar(touch ? 0.7 : 0.5); m.renderOrder = 5; m.visible = false;
    m.position.set(def.at[0], height + 0.45, def.at[1]);
    const a = new THREE.Sprite(aura); a.scale.setScalar(Math.max(0.9, height * 0.9)); a.visible = false;
    a.position.set(def.at[0], Math.max(0.3, height * 0.5), def.at[1]);
    levels[def.floor].group.add(root, m, a);
    return { def, root, mark: m, aura: a, primed: false, spent: false, anim: null };
  });
}

/** Tips the pivot toward the push direction by angle (radians). */
function tip(p: HazardProp, angle: number): void {
  const [x, z] = p.def.push;
  p.root.rotation.set(z * angle, 0, -x * angle);
}

/** Starts the animation for priming or for how it sprang. */
export function animate(p: HazardProp, kind: Outcome | 'prime'): void {
  p.anim = { kind, t: 0 };
  if (kind === 'prime') p.root.visible = true;
}

/**
 * One frame: marks show near Mortimer, primed hazards glow faintly, and falls, rocks and slides
 * play out. ghost is where Mortimer is; reach is how near he must be to see the marks.
 */
export function updateHazards(list: HazardProp[], dt: number, ghost: { x: number; z: number; floor: number }, reach: number, t: number): void {
  for (const p of list) {
    const d = Math.hypot(p.def.at[0] - ghost.x, p.def.at[1] - ghost.z);
    p.mark.visible = !p.primed && !p.spent && p.def.floor === ghost.floor && d <= reach;
    if (p.mark.visible) p.mark.position.y += Math.sin(t * 3) * 0.002;
    p.aura.visible = p.primed && !p.spent;
    if (p.aura.visible) p.aura.material.opacity = 0.35 + 0.15 * Math.sin(t * 2.5);
    const tall = p.def.look === 'clock' || p.def.look === 'bookcase';
    if (!p.anim) { if (p.primed && tall) tip(p, 0.04 + 0.015 * Math.sin(t * 5)); continue; }
    const a = p.anim; a.t += dt;
    if (a.kind === 'hit') {
      if (tall) tip(p, Math.min(1.45, 1.45 * (a.t / 0.6) ** 2));
      else if (p.def.look === 'skate') { p.root.position.x += p.def.push[0] * dt * 3; p.root.position.z += p.def.push[1] * dt * 3; if (a.t > 0.8) p.root.visible = false; }
      if (a.t > 1) p.anim = null;
    } else if (a.kind === 'near-miss') {
      if (tall) tip(p, 0.18 * Math.sin(a.t * 14) * Math.max(0, 1 - a.t));
      if (a.t > 1.2) { p.anim = null; if (tall) tip(p, 0); }
    } else if (a.kind === 'noticed') {
      // Put right: the skate picked up, the water mopped, the clock pushed back.
      if (p.def.look === 'skate' || p.def.look === 'puddle') p.root.scale.setScalar(Math.max(0.01, 1 - a.t));
      if (tall) tip(p, 0);
      if (a.t > 1) { p.anim = null; if (!tall && p.def.look !== 'toaster') p.root.visible = false; }
    } else if (a.t > 0.4) p.anim = null; // primed: it simply appears
  }
}
