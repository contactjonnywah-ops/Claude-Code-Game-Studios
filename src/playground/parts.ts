// What the yard's things look like, and the matching shapes for the physics engine.

import RAPIER from '@dimforge/rapier3d-compat';
import * as THREE from 'three';
import { makeRng } from '../impact';

/** One piece of a thing in data/playground_scene.json. Sizes in metres, turns in degrees. */
export interface Part {
  /** An id from data/impact_materials.json. */
  impact: string;
  shape: string;
  /** box: x, y, z. cylinder: radius, height. ball and rock: radius. blade: length, height, thickness. */
  size: number[];
  at: number[];
  turn: number[];
  mass: number;
  paint?: string;
}

/** Turns are applied roll, then pitch, then yaw, so the middle number always turns a thing in place. */
export const turned = ([x, y, z]: number[]): THREE.Quaternion =>
  new THREE.Quaternion().setFromEuler(new THREE.Euler(x * Math.PI / 180, y * Math.PI / 180, z * Math.PI / 180, 'YXZ'));

type Paint = (g: CanvasRenderingContext2D, size: number, rng: () => number) => void;
function texture(draw: Paint, repeat = 1): THREE.CanvasTexture {
  const size = 512, canvas = document.createElement('canvas');
  canvas.width = canvas.height = size;
  draw(canvas.getContext('2d')!, size, makeRng(5));
  const t = new THREE.CanvasTexture(canvas);
  t.colorSpace = THREE.SRGBColorSpace;
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.repeat.setScalar(repeat);
  t.anisotropy = 8;
  return t;
}
const speckle = (base: string, dark: string, light: string, grain: number): Paint => (g, size, rng) => {
  g.fillStyle = base; g.fillRect(0, 0, size, size);
  for (let i = 0; i < 9000; i++) {
    g.globalAlpha = 0.05 + 0.2 * rng();
    g.fillStyle = rng() < 0.5 ? dark : light;
    const r = grain * (0.4 + rng());
    g.fillRect(rng() * size, rng() * size, r, r);
  }
  g.globalAlpha = 1;
};
const planks = (count: number, frame: boolean): Paint => (g, size, rng) => {
  const tall = size / count;
  const board = (x: number, y: number, w: number, h: number): void => {
    g.save();
    g.beginPath(); g.rect(x, y, w, h); g.clip();
    g.fillStyle = `hsl(${29 + rng() * 5} ${36 + rng() * 8}% ${46 + rng() * 9}%)`; g.fillRect(x, y, w, h);
    const along = w > h;
    for (let i = 0; i < 26; i++) { // the grain
      g.strokeStyle = `rgba(60,32,10,${0.05 + 0.14 * rng()})`; g.lineWidth = 1 + rng() * 2;
      const at = rng(), bend = (rng() - 0.5) * 14;
      g.beginPath();
      if (along) { g.moveTo(x, y + at * h); g.quadraticCurveTo(x + w / 2, y + at * h + bend, x + w, y + at * h); }
      else { g.moveTo(x + at * w, y); g.quadraticCurveTo(x + at * w + bend, y + h / 2, x + at * w, y + h); }
      g.stroke();
    }
    g.strokeStyle = 'rgba(30,16,6,0.7)'; g.lineWidth = 5; g.strokeRect(x, y, w, h);
    g.restore();
  };
  for (let i = 0; i < count; i++) board(0, i * tall, size, tall);
  if (!frame) return;
  const edge = size * 0.13;
  board(0, 0, size, edge); board(0, size - edge, size, edge);
  board(0, edge, edge, size - 2 * edge); board(size - edge, edge, edge, size - 2 * edge);
  g.fillStyle = '#3a3530';
  for (const x of [edge / 2, size - edge / 2]) for (const y of [edge / 2, size - edge / 2]) { g.beginPath(); g.arc(x, y, 7, 0, 7); g.fill(); }
};

const standard = (p: THREE.MeshStandardMaterialParameters): THREE.MeshStandardMaterial => new THREE.MeshStandardMaterial(p);
const steel = (roughness: number, color = '#b9c0c6'): THREE.MeshStandardMaterial => standard({ color, metalness: 1, roughness });
/** A look for each impact id the yard uses, made when first needed and then shared. */
const LOOKS: Record<string, () => THREE.MeshStandardMaterial> = {
  concrete_slab: () => standard({ map: texture(speckle('#8b8a85', '#55544f', '#b5b4ad', 5), 4), roughness: 0.95 }),
  concrete_block: () => standard({ map: texture(speckle('#a5a39c', '#6d6b66', '#cbc9c2', 6)), roughness: 0.95 }),
  dirt_ground: () => standard({ map: texture(speckle('#5b432d', '#33241a', '#80623f', 9)), roughness: 1 }),
  wood_plank: () => standard({ map: texture(planks(4, false)), roughness: 0.75 }),
  crate: () => standard({ map: texture(planks(5, true)), roughness: 0.8 }),
  glass_pane: () => standard({ color: '#c9eef2', roughness: 0.04, metalness: 0.1, transparent: true, opacity: 0.28 }),
  steel_plate: () => steel(0.42, '#7d858c'), steel_post: () => steel(0.5, '#747b82'), sword: () => steel(0.22), hammer: () => steel(0.35, '#8b9299'),
  barrel: () => standard({ metalness: 0.55, roughness: 0.42 }),
  wooden_handle: () => standard({ color: '#4a2f1d', roughness: 0.7 }),
  rock: () => standard({ color: '#77736e', roughness: 0.9, flatShading: true }),
  ball: () => standard({ color: '#c23b2e', roughness: 0.65 }),
};
const made = new Map<string, THREE.MeshStandardMaterial>();
function look(part: Part): THREE.MeshStandardMaterial {
  const key = `${part.impact}|${part.paint ?? ''}`;
  let material = made.get(key);
  if (!material) {
    material = LOOKS[part.impact]?.() ?? standard({ color: '#999999' });
    if (part.paint) material.color.set(part.paint);
    made.set(key, material);
  }
  return material;
}

/** A rough stone: a ball of flat faces, pushed in and out. */
function rock(radius: number, seed: number): THREE.BufferGeometry {
  const g = new THREE.IcosahedronGeometry(radius, 1), p = g.attributes.position, rng = makeRng(seed);
  const moved = new Map<string, number>(); // faces repeat their corners: move each corner once
  for (let i = 0; i < p.count; i++) {
    const v = new THREE.Vector3().fromBufferAttribute(p, i), key = v.toArray().map(n => n.toFixed(4)).join();
    if (!moved.has(key)) moved.set(key, 0.78 + 0.22 * rng());
    v.multiplyScalar(moved.get(key)!);
    p.setXYZ(i, v.x, v.y * 0.85, v.z);
  }
  g.computeVertexNormals();
  return g;
}
function blade([length, height, thick]: number[]): THREE.BufferGeometry {
  const x = length / 2, y = height / 2;
  const outline = new THREE.Shape([[-x, 0], [-x + 0.09, -y], [x, -y], [x, y], [-x + 0.09, y]].map(([a, b]) => new THREE.Vector2(a, b)));
  const bevel = thick / 3;
  return new THREE.ExtrudeGeometry(outline, { depth: thick - 2 * bevel, bevelEnabled: true, bevelThickness: bevel, bevelSize: 0.012, bevelOffset: -0.012, bevelSegments: 1 })
    .translate(0, 0, bevel - thick / 2);
}

/** Builds a part's model and its physics shape, both placed within their thing. */
export function buildPart(part: Part, seed: number): { model: THREE.Mesh; shape: RAPIER.ColliderDesc } {
  const s = part.size, C = RAPIER.ColliderDesc;
  let geometry: THREE.BufferGeometry, shape: RAPIER.ColliderDesc | null;
  switch (part.shape) {
    case 'box': geometry = new THREE.BoxGeometry(s[0], s[1], s[2]); shape = C.cuboid(s[0] / 2, s[1] / 2, s[2] / 2); break;
    case 'cylinder': geometry = new THREE.CylinderGeometry(s[0], s[0], s[1], 36); shape = C.cylinder(s[1] / 2, s[0]); break;
    case 'ball': geometry = new THREE.SphereGeometry(s[0], 32, 20); shape = C.ball(s[0]); break;
    case 'blade': geometry = blade(s); shape = C.cuboid(s[0] / 2, s[1] / 2, s[2] / 2); break;
    case 'rock': geometry = rock(s[0], seed); shape = C.convexHull(geometry.attributes.position.array as Float32Array); break;
    default: throw new Error(`Playground: no shape called ${part.shape}`);
  }
  if (!shape) throw new Error(`Playground: could not build a ${part.shape}`);
  const material = look(part), model = new THREE.Mesh(geometry, material), turn = turned(part.turn);
  model.position.fromArray(part.at);
  model.quaternion.copy(turn);
  model.castShadow = !material.transparent;
  model.receiveShadow = true;
  model.userData.impact = part.impact;
  if (part.impact === 'barrel') for (const y of [-0.98, -0.34, 0.34, 0.98]) { // hoops, for the look only
    const hoop = new THREE.Mesh(new THREE.TorusGeometry(s[0], 0.011, 8, 36).rotateX(Math.PI / 2), material);
    hoop.position.y = y * s[1] / 2;
    hoop.castShadow = true;
    model.add(hoop);
  }
  shape.setTranslation(part.at[0], part.at[1], part.at[2]).setRotation(turn).setMass(part.mass);
  return { model, shape };
}
