// The 3D models from data/models.json, loaded once before the house is built. The files are
// imported as URLs, so the single-file build inlines them. Anything without a model keeps the
// shapes drawn in code.

import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import * as SkeletonUtils from 'three/examples/jsm/utils/SkeletonUtils.js';
import defs from '../data/models.json';

const files = import.meta.glob<string>('../assets/models/*.glb', { eager: true, query: '?url', import: 'default' });
type Loaded = { scene: THREE.Group; clips: THREE.AnimationClip[] };
const loaded = new Map<string, Loaded>();

/** Loads every model the data names; a file that fails to load is skipped (the code shapes stay). */
export async function loadModels(): Promise<void> {
  const loader = new GLTFLoader();
  const names = new Set<string>([...Object.values(defs.furniture), ...Object.values(defs.people).map(p => p.file), defs.ghost.file]);
  await Promise.all([...names].map(async name => {
    const url = files[`../assets/models/${name}`];
    if (!url) return;
    try {
      const g = await loader.loadAsync(url);
      g.scene.traverse(o => { if ((o as THREE.Mesh).isMesh) { o.castShadow = true; o.receiveShadow = true; } });
      loaded.set(name, { scene: g.scene, clips: g.animations });
    } catch (e) { console.warn(`Model ${name} did not load`, e); }
  }));
}

/** A copy of a model scaled so its bounding box is height tall, standing on y = 0, centred. */
function placed(src: THREE.Object3D, height: number): THREE.Group {
  const copy = SkeletonUtils.clone(src);
  const box = new THREE.Box3().setFromObject(copy), size = box.getSize(new THREE.Vector3());
  const k = height / size.y;
  copy.scale.setScalar(k);
  copy.position.set(-(box.min.x + size.x / 2) * k, -box.min.y * k, -(box.min.z + size.z / 2) * k);
  const g = new THREE.Group();
  g.add(copy);
  return g;
}

/** A furniture model stretched to fill a w × h × d box (base on y = 0), or null if there is none. */
export function furnitureModel(kind: string, w: number, d: number, h: number): THREE.Group | null {
  const m = loaded.get((defs.furniture as Record<string, string>)[kind] ?? '');
  if (!m) return null;
  const copy = m.scene.clone();
  const box = new THREE.Box3().setFromObject(copy), size = box.getSize(new THREE.Vector3());
  copy.scale.set(w / size.x, h / size.y, d / size.z);
  copy.position.set(-(box.min.x + size.x / 2) * w / size.x, -box.min.y * h / size.y, -(box.min.z + size.z / 2) * d / size.z);
  const g = new THREE.Group();
  g.add(copy);
  return g;
}

/** A person: the model, its mixer and its walk and run actions. */
export interface PersonModel { root: THREE.Group; mixer: THREE.AnimationMixer; walk?: THREE.AnimationAction; run?: THREE.AnimationAction; bones: Map<string, THREE.Bone> }

export function personModel(id: string): PersonModel | null {
  const def = (defs.people as Record<string, { file: string; height: number; walk?: string; run?: string }>)[id];
  const m = def && loaded.get(def.file);
  if (!m) return null;
  const root = placed(m.scene, def.height);
  const mixer = new THREE.AnimationMixer(root);
  const clip = (name?: string): THREE.AnimationAction | undefined => {
    const c = name ? m.clips.find(x => x.name === name) : undefined;
    return c ? mixer.clipAction(c) : undefined;
  };
  const bones = new Map<string, THREE.Bone>();
  root.traverse(o => { if ((o as THREE.Bone).isBone) bones.set(o.name.replace('mixamorig:', ''), o as THREE.Bone); });
  return { root, mixer, walk: clip(def.walk), run: clip(def.run), bones };
}

/** The poltergeist model, or null. */
export function ghostModel(): THREE.Group | null {
  const m = loaded.get(defs.ghost.file);
  return m ? placed(m.scene, defs.ghost.height) : null;
}
