// Stand-in models for the bench, built from the library's materials. A striker's origin is the
// spot that touches; a target's top is at y = 0. An object the bench has no model for is a ball
// when it strikes and a slab when it is struck.

import * as THREE from 'three';
import type { ImpactLibrary } from '../impact';

const LOOKS: Record<string, THREE.MeshStandardMaterialParameters> = {
  metal: { color: '#b4bcc4', metalness: 1, roughness: 0.28 },
  concrete: { color: '#8f8d87', roughness: 0.95 },
  stone: { color: '#6d6a67', roughness: 0.85 },
  wood: { color: '#9a6b3c', roughness: 0.75 },
  glass: { color: '#bfe6ea', roughness: 0.05, transparent: true, opacity: 0.38 },
  dirt: { color: '#54402c', roughness: 1 },
  flesh: { color: '#c58a74', roughness: 0.6 },
  rubber: { color: '#26272a', roughness: 0.9 },
};
const handle = new THREE.MeshStandardMaterial({ color: '#3a2a20', roughness: 0.8 });
const look = (material: string): THREE.MeshStandardMaterial => new THREE.MeshStandardMaterial(LOOKS[material] ?? { color: '#999999' });

function part(geometry: THREE.BufferGeometry, material: THREE.Material, x = 0, y = 0, z = 0): THREE.Mesh {
  const mesh = new THREE.Mesh(geometry, material);
  mesh.position.set(x, y, z);
  mesh.castShadow = mesh.receiveShadow = true;
  return mesh;
}

/** A blade along z with its edge at y = 0; the grip is at +z. */
function blade(material: THREE.Material): THREE.Group {
  const outline = new THREE.Shape([[-0.62, 0.028], [-0.54, 0], [0.4, 0], [0.4, 0.055], [-0.54, 0.055]].map(([x, y]) => new THREE.Vector2(x, y)));
  const steel = new THREE.ExtrudeGeometry(outline, { depth: 0.008, bevelEnabled: true, bevelSize: 0.004, bevelThickness: 0.006, bevelSegments: 1 });
  steel.translate(0, 0.004, -0.004).rotateY(-Math.PI / 2);
  return new THREE.Group().add(part(steel, material),
    part(new THREE.BoxGeometry(0.03, 0.17, 0.03), material, 0, 0.028, 0.415),
    part(new THREE.CylinderGeometry(0.016, 0.016, 0.18).rotateX(Math.PI / 2), handle, 0, 0.028, 0.51),
    part(new THREE.SphereGeometry(0.026), material, 0, 0.028, 0.61));
}

const STRIKERS: Record<string, (m: THREE.Material) => THREE.Group> = {
  sword: blade,
  hammer: m => new THREE.Group().add(
    part(new THREE.CylinderGeometry(0.05, 0.05, 0.07, 24), m, 0, 0.035, 0),
    part(new THREE.CylinderGeometry(0.036, 0.036, 0.08, 24), m, 0, 0.11, 0),
    part(new THREE.CylinderGeometry(0.046, 0.046, 0.06, 24), m, 0, 0.18, 0),
    part(new THREE.CylinderGeometry(0.016, 0.02, 0.55).rotateX(Math.PI / 2), handle, 0, 0.11, 0.28)),
  mallet: m => new THREE.Group().add(
    part(new THREE.CylinderGeometry(0.075, 0.075, 0.18, 28), m, 0, 0.09, 0),
    part(new THREE.CylinderGeometry(0.016, 0.02, 0.5).rotateX(Math.PI / 2), handle, 0, 0.09, 0.28)),
  club: m => new THREE.Group().add(part(new THREE.CylinderGeometry(0.022, 0.05, 0.75, 16).rotateX(-Math.PI / 2), m, 0, 0.05, 0.3)),
  bottle: m => new THREE.Group().add(
    part(new THREE.CylinderGeometry(0.045, 0.045, 0.2, 24).rotateX(Math.PI / 2), m, 0, 0.045, 0),
    part(new THREE.CylinderGeometry(0.016, 0.045, 0.09, 24).rotateX(Math.PI / 2), m, 0, 0.045, 0.145),
    part(new THREE.CylinderGeometry(0.016, 0.016, 0.08, 24).rotateX(Math.PI / 2), m, 0, 0.045, 0.22)),
};

const free = (root: THREE.Object3D): void => root.traverse(o => { if (o instanceof THREE.Mesh) o.geometry.dispose(); });

/** Empties a holder and frees its shapes. */
export function empty(holder: THREE.Object3D): void { free(holder); holder.clear(); }

export function strikerModel(library: ImpactLibrary, id: string): THREE.Group {
  const material = look(library.objects[id].material);
  if (STRIKERS[id]) return STRIKERS[id](material);
  if (id === 'fist') material.color.set('#c58a74');
  const ball = part(id === 'rock' ? new THREE.IcosahedronGeometry(0.09, 1) : new THREE.SphereGeometry(0.075, 24, 16), material, 0, 0.075, 0);
  return new THREE.Group().add(ball);
}

export function targetModel(library: ImpactLibrary, id: string): THREE.Group {
  const material = look(library.objects[id].material);
  if (id === 'sword') { // laid across the bench, edge up
    const g = blade(material);
    g.rotation.set(0, Math.PI / 2, Math.PI);
    return new THREE.Group().add(g);
  }
  const thick = library.objects[id].material === 'glass' ? 0.02 : 0.1;
  return new THREE.Group().add(part(new THREE.BoxGeometry(1.3, thick, 0.9), material, 0, -thick / 2, 0));
}
