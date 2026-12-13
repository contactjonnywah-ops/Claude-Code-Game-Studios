// Milestone 1: a grey-box house, a Sims-style orbit camera with wall cutaway, and a poltergeist
// that floats through walls. The maths is in game/rules.ts; what the checks drive is in hook.ts.
// Every tuning value is in data/config.json; the house layout is in data/house.json.

import * as THREE from 'three';
import config from '../data/config.json';
import house from '../data/house.json';
import {
  STEP, approach, cameraOffset, cameraRelative, clamp, limitOrbit, stepToward, wallFaces,
  type Orbit, type Vec2, type Wall,
} from './game/rules';
import { clock, install, manual, params } from './hook';

const v = <K extends keyof typeof config>(k: K): number => (config[k] as { value: number }).value;
const limits = { pitchMin: v('cameraPitchMin'), pitchMax: v('cameraPitchMax'), distMin: v('cameraDistMin'), distMax: v('cameraDistMax') };
type Room = [string, number, number, number, number];
type Box = [number, number, number, number, number];

// ---- House bounds, from the rooms of the ground floor -----------------------------------
const rooms0 = house.floors[0].rooms as Room[];
const bounds = {
  x0: Math.min(...rooms0.map(r => r[1])), z0: Math.min(...rooms0.map(r => r[2])),
  x1: Math.max(...rooms0.map(r => r[1] + r[3])), z1: Math.max(...rooms0.map(r => r[2] + r[4])),
};
const centre: Vec2 = { x: (bounds.x0 + bounds.x1) / 2, z: (bounds.z0 + bounds.z1) / 2 };
const floorY = (f: number): number => f * house.floorHeight;

// ---- State --------------------------------------------------------------------------------
const state = {
  floor: 0,
  ghost: { x: centre.x, z: centre.z } as Vec2,
  target: null as Vec2 | null, // a clicked point the ghost floats to
  orbit: limitOrbit({ focus: { ...centre }, yaw: v('cameraYawStart'), pitch: v('cameraPitchStart'), dist: v('cameraDistStart') }, limits) as Orbit,
  fadedWalls: 0,
};

// ---- Screen ---------------------------------------------------------------------------------
const canvas = document.querySelector<HTMLCanvasElement>('#game')!;
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
renderer.setPixelRatio(devicePixelRatio || 1);
const view = new THREE.Scene();
view.background = new THREE.Color('#14121f');
const camera = new THREE.PerspectiveCamera(45, 1, 0.1, 500);
view.add(new THREE.HemisphereLight('#d8d8ff', '#302838', 1.6));
const moon = new THREE.DirectionalLight('#ffffff', 1.8);
moon.position.set(-8, 20, 12);
view.add(moon);

const ground = new THREE.Mesh(new THREE.PlaneGeometry(200, 200), new THREE.MeshStandardMaterial({ color: '#232a22' }));
ground.rotation.x = -Math.PI / 2;
ground.position.y = -0.02;
view.add(ground);

/** One floor's meshes, so floors above the viewed one can be hidden. */
const levels = house.floors.map((fl, f) => {
  const group = new THREE.Group();
  const y = floorY(f);
  (fl.rooms as Room[]).forEach(([, x, z, w, d], i) => {
    const slab = new THREE.Mesh(new THREE.BoxGeometry(w, 0.1, d), new THREE.MeshStandardMaterial({ color: i % 2 ? '#8a8a8a' : '#9c9c9c' }));
    slab.position.set(x + w / 2, y - 0.05, z + d / 2);
    group.add(slab);
  });
  (fl.furniture as Box[]).forEach(([x, z, w, d, h]) => {
    const box = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({ color: '#6d6d75' }));
    box.position.set(x, y + h / 2, z);
    group.add(box);
  });
  const walls = (fl.walls as Wall[]).map(wall => {
    const [x1, z1, x2, z2] = wall;
    const len = Math.hypot(x2 - x1, z2 - z1) + house.wallThickness; // overlap at the corners
    const mat = new THREE.MeshStandardMaterial({ color: '#d4d0c8', transparent: true });
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(len, house.wallHeight, house.wallThickness), mat);
    mesh.position.set((x1 + x2) / 2, y + house.wallHeight / 2, (z1 + z2) / 2);
    mesh.rotation.y = -Math.atan2(z2 - z1, x2 - x1);
    group.add(mesh);
    return { wall, mat };
  });
  view.add(group);
  return { group, walls };
});

const ghost = new THREE.Mesh(
  new THREE.CapsuleGeometry(0.35, 0.6, 6, 16),
  new THREE.MeshStandardMaterial({ color: '#e8f4ff', emissive: '#6fa8ff', emissiveIntensity: 0.6, transparent: true, opacity: 0.85 }),
);
view.add(ghost);
const marker = new THREE.Mesh(new THREE.RingGeometry(0.25, 0.35, 24), new THREE.MeshBasicMaterial({ color: '#6fa8ff' }));
marker.rotation.x = -Math.PI / 2;
marker.visible = false;
view.add(marker);

const hud = document.createElement('div');
hud.style.cssText = 'position:fixed;left:12px;top:10px;color:#eee;font:14px sans-serif;pointer-events:none;line-height:1.5;text-shadow:0 1px 2px #000';
document.body.appendChild(hud);
let shown = '';
function say(html: string): void { if (html !== shown) { hud.innerHTML = html; shown = html; } }

function fit(): void {
  renderer.setSize(innerWidth, innerHeight);
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
  draw();
}

// ---- Input ---------------------------------------------------------------------------------
const down = new Set<string>(), hit = new Set<string>();
const pressed = (code: string): boolean => hit.has(code);
addEventListener('keydown', e => {
  if (!e.repeat) { down.add(e.code); hit.add(e.code); }
  if (e.code.startsWith('Arrow') || e.code.startsWith('Page')) e.preventDefault();
});
addEventListener('keyup', e => down.delete(e.code));
addEventListener('blur', () => down.clear());

let dragging = false, dragFrom = { x: 0, y: 0 };
canvas.addEventListener('contextmenu', e => e.preventDefault());
canvas.addEventListener('pointerdown', e => {
  if (e.button === 2) { dragging = true; dragFrom = { x: e.clientX, y: e.clientY }; canvas.setPointerCapture(e.pointerId); }
  if (e.button === 0 && scene === 'play') clickFloor(e.clientX, e.clientY);
});
canvas.addEventListener('pointermove', e => {
  if (!dragging) return;
  const k = v('cameraDragDegPerPixel');
  rotate(-(e.clientX - dragFrom.x) * k, (e.clientY - dragFrom.y) * k);
  dragFrom = { x: e.clientX, y: e.clientY };
});
canvas.addEventListener('pointerup', e => { if (e.button === 2) dragging = false; });
canvas.addEventListener('wheel', e => {
  e.preventDefault();
  const f = v('cameraZoomFactor');
  state.orbit = limitOrbit({ ...state.orbit, dist: state.orbit.dist * (e.deltaY > 0 ? f : 1 / f) }, limits);
}, { passive: false });

function rotate(dyaw: number, dpitch: number): void {
  state.orbit = limitOrbit({ ...state.orbit, yaw: state.orbit.yaw + dyaw, pitch: state.orbit.pitch + dpitch }, limits);
}

const ray = new THREE.Raycaster();
/** Left-click: the ghost floats to the clicked point on the viewed floor. */
function clickFloor(cx: number, cy: number): void {
  ray.setFromCamera(new THREE.Vector2((cx / innerWidth) * 2 - 1, -(cy / innerHeight) * 2 + 1), camera);
  const p = ray.ray.intersectPlane(new THREE.Plane(new THREE.Vector3(0, 1, 0), -floorY(state.floor)), new THREE.Vector3());
  if (p) state.target = clampToHouse({ x: p.x, z: p.z });
}

function clampToHouse(p: Vec2): Vec2 {
  return { x: clamp(p.x, bounds.x0, bounds.x1), z: clamp(p.z, bounds.z0, bounds.z1) };
}

// ---- Update ----------------------------------------------------------------------------------
const axis = (plus: string, minus: string): number => (down.has(plus) ? 1 : 0) - (down.has(minus) ? 1 : 0);

function play(dt: number): void {
  if (pressed('Escape')) { scene = 'pause'; return; }
  // Floors: the camera and the ghost change floor together. [GUESS] the brief does not say
  // whether Page Up/Down moves the poltergeist or only the view.
  const nf = clamp(state.floor + (pressed('PageUp') ? 1 : 0) - (pressed('PageDown') ? 1 : 0), 0, house.floors.length - 1);
  if (nf !== state.floor) { state.floor = nf; state.target = null; }

  rotate(axis('KeyQ', 'KeyE') * v('cameraRotateSpeed') * dt, 0);
  const pan = cameraRelative(axis('ArrowUp', 'ArrowDown'), axis('ArrowRight', 'ArrowLeft'), state.orbit.yaw);
  const ps = v('cameraPanSpeed') * dt;
  state.orbit = { ...state.orbit, focus: clampToHouse({ x: state.orbit.focus.x + pan.x * ps, z: state.orbit.focus.z + pan.z * ps }) };

  const move = cameraRelative(axis('KeyW', 'KeyS'), axis('KeyD', 'KeyA'), state.orbit.yaw);
  const gs = v('ghostSpeed') * dt;
  if (move.x || move.z) {
    state.target = null;
    state.ghost = clampToHouse({ x: state.ghost.x + move.x * gs, z: state.ghost.z + move.z * gs });
  } else if (state.target) {
    state.ghost = stepToward(state.ghost, state.target, gs);
    if (state.ghost.x === state.target.x && state.ghost.z === state.target.z) state.target = null;
  }

  // Cutaway: walls on the viewed floor between the camera and its focus fade out.
  let faded = 0;
  levels.forEach((lvl, f) => lvl.walls.forEach(w => {
    const fade = f === state.floor && wallFaces(w.wall, state.orbit, v('wallFadeMargin'));
    if (fade) faded++;
    w.mat.opacity = approach(w.mat.opacity, fade ? v('wallFadedOpacity') : 1, v('wallFadeSpeed'), dt);
    w.mat.depthWrite = w.mat.opacity > 0.99;
  }));
  state.fadedWalls = faded;
}

// ---- Draw ------------------------------------------------------------------------------------
let t = 0;
function draw(): void {
  const o = state.orbit, off = cameraOffset(o), y = floorY(state.floor);
  camera.position.set(o.focus.x + off.x, y + off.y, o.focus.z + off.z);
  camera.lookAt(o.focus.x, y, o.focus.z);
  levels.forEach((lvl, f) => { lvl.group.visible = f <= state.floor; });
  ghost.position.set(state.ghost.x, y + v('ghostHover') + Math.sin(t * 2) * 0.08, state.ghost.z);
  marker.visible = !!state.target;
  if (state.target) marker.position.set(state.target.x, y + 0.02, state.target.z);
  const floorName = house.floors[state.floor].name;
  say(scene === 'pause'
    ? `<b>Paused</b> · Esc to resume`
    : `<b>${floorName}</b><br>Click floor or WASD: move · Right-drag or Q/E: rotate · Wheel: zoom<br>Arrows: pan · Page Up/Down: floor · Esc: pause`);
  renderer.render(view, camera);
}

// ---- Loop: fixed step, frame time clamped ---------------------------------------------------
let scene: 'play' | 'pause' = 'play';
function step(): void {
  if (scene === 'play') { play(STEP); t += STEP; }
  else if (pressed('Escape')) scene = 'play';
  hit.clear();
}
const timer = new THREE.Timer();
timer.connect(document);
let last = clock.now(), acc = 0;
function tick(): void {
  last = clock.now();
  timer.update(last * 1000);
  acc += Math.min(timer.getDelta(), 0.25);
  while (acc >= STEP) { step(); acc -= STEP; }
  draw();
}
// A headless browser runs timers but few animation frames; tick from a timer when frames stall.
function fallback(): void { if (document.visibilityState === 'visible' && clock.now() - last > 0.1) tick(); }

install({
  get scene() { return scene; },
  get state() { return state; },
  press(code) { hit.add(code); },
  hold(code, on) { if (on) down.add(code); else down.delete(code); },
  step(n = 1, redraw = true) { for (let i = 0; i < n; i++) step(); if (redraw) draw(); },
});

if (params.get('scene') === 'pause') scene = 'pause';
addEventListener('resize', fit); fit();
if (!manual) { timer.update(clock.now() * 1000); renderer.setAnimationLoop(tick); setInterval(fallback, 50); }
