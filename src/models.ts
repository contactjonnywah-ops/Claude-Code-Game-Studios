// The 3D models from data/models.json, loaded once before the house is built. The files are
// imported as URLs, so the single-file build inlines them. Anything without a model keeps the
// shapes drawn in code.

import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { loadable } from './game/inline';
import * as SkeletonUtils from 'three/examples/jsm/utils/SkeletonUtils.js';
import defs from '../data/models.json';
import { CLIPS, GHOST_CLIPS, UPPER, boneKey, buildClips, inPlace, withoutBones } from './anims';

const files = import.meta.glob<string>('../assets/models/*.glb', { eager: true, query: '?url', import: 'default' });
type Loaded = { scene: THREE.Group; clips: THREE.AnimationClip[]; made?: THREE.AnimationClip[] };
const loaded = new Map<string, Loaded>();

/** Loads every model the data names; a file that fails to load is skipped (the code shapes stay). */
export async function loadModels(): Promise<void> {
  const loader = new GLTFLoader();
  const names = new Set<string>([...Object.values(defs.furniture as Record<string, FurnitureDef>).map(fileOf), ...Object.values(defs.people).map(p => p.file), defs.ghost.file, defs.reaper.file, ...defs.props.trees, defs.props.bareTree, defs.props.skate]);
  await Promise.all([...names].map(async name => {
    const url = files[`../assets/models/${name}`];
    if (!url) return;
    try {
      const g = await loader.loadAsync(loadable(url));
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

/** A single model scaled to height metres, standing on y = 0 and centred (trees, the skate), or null. */
export function propModel(file: string, height: number): THREE.Group | null {
  const m = loaded.get(file);
  return m ? placed(m.scene, height) : null;
}
/** The garden tree models (data/models.json props). */
export const treeProps = defs.props;

/** data/models.json furniture: a file, or a file with tile (repeat it along a long box). */
type FurnitureDef = string | { file: string; tile?: boolean };
const fileOf = (f: FurnitureDef): string => (typeof f === 'string' ? f : f.file);

/**
 * A furniture model stretched to fill a w × h × d box (base on y = 0), or null if there is none.
 * A tiled one (kitchen counters) is laid side by side along the box's width, each copy keeping
 * roughly the model's own proportions, rather than one copy stretched long.
 */
export function furnitureModel(kind: string, w: number, d: number, h: number): THREE.Group | null {
  const def = (defs.furniture as Record<string, FurnitureDef>)[kind];
  const m = def && loaded.get(fileOf(def));
  if (!m) return null;
  const box = new THREE.Box3().setFromObject(m.scene), size = box.getSize(new THREE.Vector3());
  const n = typeof def === 'object' && def.tile ? Math.max(1, Math.round((w / d) / (size.x / size.z))) : 1;
  const g = new THREE.Group(), cw = w / n;
  for (let i = 0; i < n; i++) {
    const copy = m.scene.clone();
    copy.scale.set(cw / size.x, h / size.y, d / size.z);
    copy.position.set(-(box.min.x + size.x / 2) * cw / size.x - w / 2 + cw * (i + 0.5), -box.min.y * h / size.y, -(box.min.z + size.z / 2) * d / size.z);
    g.add(copy);
  }
  return g;
}

/** A person: the model, its mixer, its clips by name (Walk, Run, RunLegs, Death and those of anims.ts), and whether each loops. */
export interface PersonModel {
  root: THREE.Group; mixer: THREE.AnimationMixer; actions: Map<string, THREE.AnimationAction>; bones: Map<string, THREE.Bone>;
  /** Each bone's bind pose, to return to after a ragdoll (clips leave bones they don't name alone). */
  rest: Map<THREE.Bone, { q: THREE.Quaternion; p: THREE.Vector3 }>;
}

type PersonDef = { file: string; height: number; clips?: Record<string, string> };

export function personModel(id: string): PersonModel | null {
  return riggedModel((defs.people as Record<string, PersonDef>)[id]);
}

/** The Grim Reaper for the death scene (same rig as the people, so their clips work), or null. */
export const reaperModel = (): PersonModel | null => riggedModel(defs.reaper);

function riggedModel(def: PersonDef | undefined): PersonModel | null {
  const m = def && loaded.get(def.file);
  if (!m) return null;
  // The code-written clips are built once per rig, against the untouched source in its bind pose.
  m.made ??= buildClips(m.scene);
  const root = placed(m.scene, def.height);
  const mixer = new THREE.AnimationMixer(root);
  const actions = new Map<string, THREE.AnimationAction>();
  const add = (name: string, clip: THREE.AnimationClip, loop: boolean): void => {
    const a = mixer.clipAction(clip);
    if (!loop) { a.setLoop(THREE.LoopOnce, 1); a.clampWhenFinished = true; }
    actions.set(name, a);
  };
  for (const c of m.made) add(c.name, c, CLIPS[c.name].loop);
  for (const [name, src] of Object.entries(def.clips ?? {})) {
    const c = m.clips.find(x => x.name === src);
    if (!c) continue;
    if (name === 'Death') add(name, inPlace(c), false);
    else add(name, c, true);
    if (name === 'Run') add('RunLegs', withoutBones(c, UPPER), true);
  }
  const bones = new Map<string, THREE.Bone>();
  const rest = new Map<THREE.Bone, { q: THREE.Quaternion; p: THREE.Vector3 }>();
  root.traverse(o => {
    if (!(o as THREE.Bone).isBone) return;
    bones.set(boneKey(o.name), o as THREE.Bone);
    rest.set(o as THREE.Bone, { q: o.quaternion.clone(), p: o.position.clone() });
  });
  return { root, mixer, actions, bones, rest };
}

/** Mortimer: his model, its mixer and his clips (src/anims.ts GHOST_CLIPS), or null with no model. */
export interface GhostModel { root: THREE.Group; mixer: THREE.AnimationMixer; actions: Map<string, THREE.AnimationAction> }
export function ghostModel(): GhostModel | null {
  const m = loaded.get(defs.ghost.file);
  if (!m) return null;
  if (!m.made) {
    // His rig's bones are numbered: name them (data/models.json ghost.bones) so the clips can find them.
    const names = (defs.ghost as { bones?: Record<string, string> }).bones ?? {};
    m.scene.traverse(o => { if ((o as THREE.Bone).isBone && names[o.name]) o.name = names[o.name]; });
    m.made = buildClips(m.scene, Object.keys(GHOST_CLIPS), GHOST_CLIPS);
  }
  const root = placed(m.scene, defs.ghost.height);
  const mixer = new THREE.AnimationMixer(root);
  const actions = new Map<string, THREE.AnimationAction>();
  for (const c of m.made) {
    const a = mixer.clipAction(c);
    if (!GHOST_CLIPS[c.name].loop) { a.setLoop(THREE.LoopOnce, 1); a.clampWhenFinished = true; }
    actions.set(c.name, a);
  }
  return { root, mixer, actions };
}
