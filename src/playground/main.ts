// The Impact Playground page: camera, pointer, buttons and sound around the yard.

import RAPIER from '@dimforge/rapier3d-compat';
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import config from '../../data/config.json';
import materials from '../../data/impact_materials.json';
import sceneData from '../../data/playground_scene.json';
import { audioContext, clock, install, manual, seedFrom } from '../hook';
import { ImpactSystem, makeRng, parseLibrary, type Contact, type HitPlan, type ImpactTarget } from '../impact';
import { softLimit } from './sound';
import { Yard, type SceneData } from './yard';

const STEP = 1 / 60, LOG_LINES = 4, WORTH_SAYING = 0.12, DEPTH_PER_NOTCH = 0.0025;
// A thin sword is hard to point at, so a near miss still grabs. Pixels around the pointer.
const NEAR_MISS = [[0, 0], [0, -9], [0, 9], [-9, 0], [9, 0], [-14, -14], [14, -14], [-14, 14], [14, 14]];
const el = <T extends HTMLElement>(id: string): T => document.getElementById(id) as T;
const canvas = el<HTMLCanvasElement>('game'), data: SceneData = sceneData, library = parseLibrary(materials);

// ---- The view -----------------------------------------------------------------------------
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFShadowMap;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
// Evening: sparks add their light to what is behind them, so a sunlit yard would wash them out.
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(46, 1, 0.05, 40);
scene.background = new THREE.Color('#1c2229');
scene.environment = new THREE.PMREMGenerator(renderer).fromScene(new RoomEnvironment(), 0.04).texture;
scene.environmentIntensity = 0.22;
const lamp = new THREE.DirectionalLight('#ffdcae', 0.95);
lamp.position.set(-3, 6.5, 5);
lamp.castShadow = true;
lamp.shadow.mapSize.set(2048, 2048);
Object.assign(lamp.shadow.camera, { left: -6, right: 6, top: 6, bottom: -6, near: 1, far: 16 });
lamp.shadow.bias = -0.0004;
lamp.shadow.normalBias = 0.02;
scene.add(lamp, new THREE.HemisphereLight('#9db4cc', '#4a423a', 0.4));

const impacts = new ImpactSystem({ scene, library, rng: makeRng(seedFrom(config.seed)), floorY: 0 });
// The tool does not mark its spark material as see-through, so three.js draws the sparks among the
// solid things, and whatever is drawn after them hides them.
for (const o of impacts.particles.group.children) {
  if (o instanceof THREE.InstancedMesh && o.material.blending === THREE.AdditiveBlending) o.material.transparent = true;
}
let yard: Yard, hits = 0;

// ---- Sound: started by the first gesture, as browsers require -------------------------------
let context: AudioContext | null = null, output: GainNode | null = null, muted = false;
const level = (): number => (muted ? 0 : config.volume.value);
function startAudio(): void {
  if (!context) {
    context = audioContext();
    output = new GainNode(context, { gain: level() });
    output.connect(softLimit(context));
    impacts.attachAudio(context, output);
  }
  if (context.state === 'suspended') void context.resume();
}

// ---- What just hit what ---------------------------------------------------------------------
function report({ a, b, velocity }: Contact, plan: HitPlan): void {
  hits++;
  if (plan.strength < WORTH_SAYING) return;
  const name = (t: ImpactTarget): string => library.objects[(t as THREE.Object3D).userData.impact].label;
  const still = (t: ImpactTarget): boolean => !!(t as THREE.Object3D).parent?.userData.fixed;
  const [mover, other] = still(a) ? [b, a] : [a, b]; // what moved is named first
  const line = document.createElement('li');
  line.textContent = `${name(mover)} on ${name(other).toLowerCase()}, ${velocity.length().toFixed(1)} m/s`;
  el('log').append(line);
  while (el('log').children.length > LOG_LINES) el('log').firstElementChild!.remove();
}

// ---- Buttons and keys -----------------------------------------------------------------------
function reset(): void {
  yard?.dispose();
  impacts.clear();
  el('log').replaceChildren();
  hits = 0;
  yard = new Yard(scene, data, impacts, library, report);
}
function toggleMute(): void {
  muted = !muted;
  if (output) output.gain.value = level();
  el('mute').setAttribute('aria-pressed', `${muted}`);
}
const throwRock = (): void => { startAudio(); yard.throwRock(); };
const KEYS: Record<string, () => void> = { Space: throwRock, KeyR: reset, KeyM: toggleMute };

// ---- Pointer: on a loose thing it grabs, anywhere else it turns the camera ------------------
const ray = new THREE.Raycaster();
let pointer: number | null = null;
function aim(e: PointerEvent | WheelEvent, [dx, dy] = NEAR_MISS[0]): THREE.Raycaster {
  const r = canvas.getBoundingClientRect();
  ray.setFromCamera(new THREE.Vector2((e.clientX + dx - r.left) / r.width * 2 - 1, 1 - (e.clientY + dy - r.top) / r.height * 2), camera);
  return ray;
}
function listen(): void {
  // These come before the camera's own listeners, so a grab can switch those off first.
  canvas.addEventListener('pointerdown', e => {
    if (e.pointerType === 'mouse') startAudio(); // a touch only counts as a gesture when it lifts
    if (pointer !== null || e.button !== 0 || !NEAR_MISS.some(miss => yard.grab(aim(e, miss), camera))) return;
    pointer = e.pointerId;
    orbit.enabled = false;
    canvas.setPointerCapture(e.pointerId);
    canvas.classList.add('held');
  });
  canvas.addEventListener('pointermove', e => {
    if (e.pointerId === pointer) yard.drag(aim(e));
    else if (pointer === null && e.pointerType === 'mouse' && e.buttons === 0) canvas.classList.toggle('over', NEAR_MISS.some(miss => yard.find(aim(e, miss))));
  });
  const letGo = (e: PointerEvent): void => {
    startAudio();
    if (e.pointerId !== pointer) return;
    pointer = null;
    yard.release();
    orbit.enabled = true;
    canvas.classList.remove('held');
  };
  canvas.addEventListener('pointerup', letGo);
  canvas.addEventListener('pointercancel', letGo);
  canvas.addEventListener('wheel', e => { if (pointer !== null) { e.preventDefault(); yard.push(-e.deltaY * DEPTH_PER_NOTCH, aim(e)); } }, { passive: false });
  addEventListener('keydown', e => {
    if (e.repeat || e.ctrlKey || e.metaKey || e.altKey || !KEYS[e.code]) return;
    if ((e.target as HTMLElement).closest('button') && e.code === 'Space') return; // the button has its own use for it
    e.preventDefault();
    KEYS[e.code]();
  });
  el('throw').addEventListener('click', throwRock);
  el('reset').addEventListener('click', reset);
  el('mute').addEventListener('click', toggleMute);
}
let orbit: OrbitControls;

// ---- Loop -------------------------------------------------------------------------------------
function step(): void { yard.step(STEP); impacts.update(STEP, camera); }
function draw(): void { orbit.update(); renderer.render(scene, camera); }
function fit(): void {
  const { innerWidth: w, innerHeight: h } = window;
  renderer.setPixelRatio(Math.min(devicePixelRatio || 1, 2));
  renderer.setSize(w, h, false);
  camera.aspect = w / h;
  camera.fov = w < h ? 68 : 46; // a tall screen needs a wider view to show the yard
  camera.updateProjectionMatrix();
  draw();
}

async function start(): Promise<void> {
  await RAPIER.init();
  reset();
  listen();
  camera.position.fromArray(data.camera.position);
  orbit = new OrbitControls(camera, canvas);
  orbit.target.fromArray(data.camera.target);
  Object.assign(orbit, { enablePan: false, minDistance: 2.5, maxDistance: 7.2, minPolarAngle: 0.5, maxPolarAngle: 1.5, minAzimuthAngle: -0.65, maxAzimuthAngle: 0.65 });
  addEventListener('resize', fit);
  fit();
  el('status').textContent = '';

  const timer = new THREE.Timer();
  timer.connect(document); // time spent in a hidden tab is skipped
  let owed = 0;
  install({
    scene: 'yard',
    get state() {
      const { particles, marks, scrapeCount, audio } = impacts;
      const at = (id: string): { x: number; y: number; z: number; px: number; py: number } | null => {
        const p = yard.positionOf(id);
        if (!p) return null;
        const seen = p.clone().project(camera);
        return { x: p.x, y: p.y, z: p.z, px: (seen.x + 1) / 2 * innerWidth, py: (1 - seen.y) / 2 * innerHeight };
      };
      return {
        hits, things: yard.count, holding: yard.holding, particles: particles.count(), sparks: particles.count('spark'), marks: marks.count,
        scrapes: scrapeCount, voices: audio?.voiceCount ?? 0, at: Object.fromEntries(data.bodies.filter(b => !b.fixed).map(b => [b.id, at(b.id)])),
      };
    },
    press(code) { KEYS[code]?.(); },
    hold() { /* the yard has no held keys */ },
    step(n = 1, drawn = true) { for (let i = 0; i < n; i++) step(); if (drawn) draw(); },
  });
  if (manual) return;
  renderer.setAnimationLoop(() => {
    timer.update(clock.now() * 1000);
    owed += Math.min(timer.getDelta(), 0.1); // a stall never fast-forwards
    while (owed >= STEP) { step(); owed -= STEP; }
    draw();
  });
}
start().catch((e: Error) => { el('status').textContent = `The playground could not start. ${e.message}`; });
