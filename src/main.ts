// Milestones 1–2: the house, a Sims-style orbit camera with wall cutaway, a poltergeist that
// floats through walls, and one victim to scare to death with three tier-1 scares. The maths
// is in game/; what the checks drive is in hook.ts. Every tuning value is in data/config.json;
// the house is data/house.json, scares data/abilities.json, the victim data/victims/.

import * as THREE from 'three';
import config from '../data/config.json';
import abilitiesData from '../data/abilities.json';
import house from '../data/house.json';
import victimData from '../data/victims/gerald_finch.json';
import { applyScare, decayFear, fearState, resolveScare, type Ability, type FearTuning } from './game/fear';
import { NIGHT_START, formatTime, type Door } from './game/routine';
import {
  STEP, approach, cameraOffset, cameraRelative, clamp, limitOrbit, stepToward, wallFaces,
  type Orbit, type Vec2,
} from './game/rules';
import { clock, install, manual, params } from './hook';
import { Victim, type VictimData } from './victim';
import { buildGarden, buildHouse, roomAt, type HouseData, type Nudgeable } from './world';

const v = <K extends keyof typeof config>(k: K): number => (config[k] as { value: number }).value;
const limits = { pitchMin: v('cameraPitchMin'), pitchMax: v('cameraPitchMax'), distMin: v('cameraDistMin'), distMax: v('cameraDistMax') };

// ---- House bounds, from the rooms of the ground floor -----------------------------------
const rects = house.floors[0].rooms.map(r => r.rect);
const bounds = {
  x0: Math.min(...rects.map(r => r[0])), z0: Math.min(...rects.map(r => r[1])),
  x1: Math.max(...rects.map(r => r[0] + r[2])), z1: Math.max(...rects.map(r => r[1] + r[3])),
};
const centre: Vec2 = { x: (bounds.x0 + bounds.x1) / 2, z: (bounds.z0 + bounds.z1) / 2 };
const floorY = (f: number): number => f * house.floorHeight;
const abilities = abilitiesData as (Ability & { target: 'room' | 'object' })[];
const fearTuning = (): FearTuning => ({
  comboWindow: v('comboWindow'), comboStep: v('comboStep'), comboMax: v('comboMax'),
  stateBonus: v('stateBonus'), decayPerSecond: v('fearDecayPerSecond'), decayDelay: v('fearDecayDelay'),
});

// ---- State --------------------------------------------------------------------------------
const state = {
  floor: 0,
  ghost: { x: centre.x, z: centre.z } as Vec2,
  target: null as Vec2 | null, // a clicked point the ghost floats to
  orbit: limitOrbit({ focus: { ...centre }, yaw: v('cameraYawStart'), pitch: v('cameraPitchStart'), dist: v('cameraDistStart') }, limits) as Orbit,
  fadedWalls: 0,
  /** Seconds since 9:00 pm. */
  t: 0,
  /** When each ability can be used again (state.t). */
  ready: {} as Record<string, number>,
  won: false,
};
const hour = (): number => Math.min(NIGHT_START + 9, NIGHT_START + state.t / v('hourSeconds'));

// ---- Screen ---------------------------------------------------------------------------------
const canvas = document.querySelector<HTMLCanvasElement>('#game')!;
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
renderer.setPixelRatio(devicePixelRatio || 1);
const view = new THREE.Scene();
view.background = new THREE.Color('#1b2236');
view.fog = new THREE.Fog('#1b2236', 40, 90);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFShadowMap;
const camera = new THREE.PerspectiveCamera(45, 1, 0.1, 500);
view.add(new THREE.HemisphereLight('#b8c4ff', '#3a3040', 1.1));
const moon = new THREE.DirectionalLight('#c8d4ff', 1.4);
moon.position.set(-10, 22, 14);
moon.target.position.set(6, 0, 5);
moon.castShadow = true;
moon.shadow.mapSize.set(2048, 2048);
Object.assign(moon.shadow.camera, { left: -16, right: 16, top: 16, bottom: -16, near: 1, far: 70 });
moon.shadow.bias = -0.0005;
view.add(moon, moon.target);

const levels = buildHouse(view, house as HouseData);
const lampBase = (house as HouseData).lampIntensity;
const victim = new Victim(victimData as VictimData, house as HouseData, house.doors as Door[], () => ({
  walk: v('victimSpeed'), run: v('victimRunSpeed'), investigate: v('investigateSeconds'), fallAsleep: v('fallAsleepSeconds'),
}));
view.add(victim.body);
buildGarden(view, house as HouseData);

const ghost = new THREE.Mesh(
  new THREE.CapsuleGeometry(0.35, 0.6, 6, 16),
  new THREE.MeshStandardMaterial({ color: '#e8f4ff', emissive: '#6fa8ff', emissiveIntensity: 0.6, transparent: true, opacity: 0.85 }),
);
ghost.add(new THREE.PointLight('#8fbaff', 2, 4, 2)); // the ghost's own eerie glow
view.add(ghost);
const marker = new THREE.Mesh(new THREE.RingGeometry(0.25, 0.35, 24), new THREE.MeshBasicMaterial({ color: '#6fa8ff' }));
marker.rotation.x = -Math.PI / 2;
marker.visible = false;
view.add(marker);

const hud = document.createElement('div');
hud.style.cssText = 'position:fixed;left:12px;top:10px;color:#eee;font:14px sans-serif;pointer-events:none;line-height:1.5;text-shadow:0 1px 2px #000';
document.body.appendChild(hud);
function panel(css: string): HTMLDivElement {
  const d = document.createElement('div');
  d.style.cssText = `position:fixed;color:#eee;font:14px sans-serif;pointer-events:none;text-shadow:0 1px 2px #000;${css}`;
  document.body.appendChild(d);
  return d;
}
const card = panel('right:12px;top:10px;width:260px;background:rgba(20,18,30,0.78);padding:10px 12px;border-radius:8px;line-height:1.4');
const bar = panel('left:50%;bottom:14px;transform:translateX(-50%);display:flex;gap:8px');
const label = panel('transform:translate(-50%,-100%);text-align:center;font-size:12px;white-space:nowrap');
const toast = panel('left:50%;top:14px;transform:translateX(-50%);font-size:16px;background:rgba(20,18,30,0.7);padding:4px 12px;border-radius:6px');
const banner = panel('inset:0;display:flex;align-items:center;justify-content:center;flex-direction:column;font-size:34px;text-align:center');
const shown = new Map<HTMLElement, string>();
function say(el: HTMLElement, html: string): void { if (shown.get(el) !== html) { el.innerHTML = html; shown.set(el, html); } }
let toastUntil = 0;
function note(text: string): void { say(toast, text); toastUntil = state.t + 2.5; }
const fearColour = (f: number): string => `hsl(${120 - f * 1.2},70%,50%)`;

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

// ---- Scares -----------------------------------------------------------------------------------
interface Effect { until: number; tick(left: number): void; end(): void }
const effects: Effect[] = [];
const ghostRoom = (): string | undefined => roomAt(house.floors[state.floor].rooms, state.ghost.x, state.ghost.z)?.name;
const near = (o: Nudgeable): number => Math.hypot(o.group.position.x - state.ghost.x, o.group.position.z - state.ghost.z);

/** Uses an ability where the poltergeist is; returns what happened, for the HUD and the checks. */
function useAbility(a: (typeof abilities)[number]): string {
  if (state.won) return 'done';
  if ((state.ready[a.id] ?? 0) > state.t) { note(`${a.name} is recharging`); return 'cooldown'; }
  let room = ghostRoom(), at: Vec2 = { ...state.ghost }, key: string;
  if (a.target === 'object') {
    const objs = levels[state.floor].nudgeables.filter(o => near(o) <= v('abilityRange')).sort((p, q) => near(p) - near(q));
    if (!objs.length) { note(`Nothing to nudge within ${v('abilityRange')} m`); return 'no-target'; }
    const o = objs[0];
    room = o.room; at = { x: o.group.position.x, z: o.group.position.z }; key = `${a.id}:${o.id}`;
    nudge(o, a.duration);
  } else {
    if (!room) { note('Float into a room first'); return 'no-target'; }
    key = `${a.id}:${room}`;
    if (a.id === 'flicker') flicker(levels[state.floor].lamps.get(room)!, a.duration);
    else ripple(at, a.duration);
  }
  state.ready[a.id] = state.t + a.cooldown;
  // [GUESS] a victim notices a scare only in the same room as its effect.
  if (victim.mode === 'dead' || victim.room !== room || victim.floor !== state.floor) { note('Nobody noticed'); return 'unseen'; }
  const r = resolveScare(victim.mind, a, key, state.t, {
    resolve: victimData.resolve, typeModifiers: victimData.type_modifiers, alone: true, dark: false,
  }, fearTuning());
  if (r.typeMod === 0) { note(`${victimData.name.split(' ')[0]} is asleep and didn't see it`); return 'asleep'; }
  applyScare(victim.mind, a, key, state.t, r);
  victim.react(at);
  const bits = [r.freshness < 1 && 'stale', r.combo > 1 && `combo ×${r.combo}`, r.woke && 'woken!'].filter(Boolean).join(', ');
  note(`+${r.gain.toFixed(1)} fear${bits ? ` (${bits})` : ''}`);
  if (fearState(victim.mind.fear) === 'Dead') state.won = true;
  return 'scared';
}

function flicker(lamp: THREE.PointLight, dur: number): void {
  effects.push({ until: state.t + dur, tick: left => { lamp.intensity = lampBase * (Math.sin(left * 47) > 0.2 ? 1 : 0.05); }, end: () => { lamp.intensity = lampBase; } });
}
function ripple(at: Vec2, dur: number): void {
  const ring = new THREE.Mesh(new THREE.RingGeometry(0.9, 1, 32), new THREE.MeshBasicMaterial({ color: '#cfe0ff', transparent: true, side: THREE.DoubleSide }));
  ring.rotation.x = -Math.PI / 2;
  ring.position.set(at.x, floorY(state.floor) + 0.05, at.z);
  view.add(ring);
  effects.push({
    until: state.t + dur,
    tick: left => { const k = 1 - left / dur; ring.scale.setScalar(0.2 + k * 2.5); (ring.material as THREE.MeshBasicMaterial).opacity = 1 - k; },
    end: () => view.remove(ring),
  });
}
function nudge(o: Nudgeable, dur: number): void {
  const from = o.group.rotation.x, to = o.tipped ? 0 : Math.PI / 2.2;
  o.tipped = !o.tipped;
  effects.push({ until: state.t + dur, tick: left => { o.group.rotation.x = to + (from - to) * (left / dur); }, end: () => { o.group.rotation.x = to; } });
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
    const o = approach(w.mats[4].opacity, fade ? v('wallFadedOpacity') : 1, v('wallFadeSpeed'), dt);
    for (const m of w.mats) { m.opacity = o; m.depthWrite = o > 0.99; }
    w.mesh.castShadow = o > 0.99; // a faded wall stops blocking the moonlight
  }));
  state.fadedWalls = faded;

  for (const a of abilities) if (pressed(a.key)) useAbility(a);
  for (let i = effects.length - 1; i >= 0; i--) {
    const e = effects[i], left = e.until - state.t;
    if (left <= 0) { e.end(); effects.splice(i, 1); } else e.tick(left);
  }
  state.t += dt;
  victim.update(dt, hour());
  decayFear(victim.mind, state.t, dt, fearTuning());
}

// ---- Draw ------------------------------------------------------------------------------------
function drawVictimHud(): void {
  const m = victim.mind, f = m.fear, st = fearState(f);
  const status = m.asleep ? 'Asleep' : victim.doing;
  say(card, `<div style="font-size:13px;opacity:.8">${formatTime(hour())} · Contract 1</div>
    <div style="font-size:17px;margin-top:4px"><b>${victimData.name}</b>, ${victimData.age}</div>
    <div style="font-size:12px;opacity:.85;margin:2px 0 6px">${victimData.bio}</div>
    <div>Fear <b>${Math.floor(f)}</b> · ${st}</div>
    <div style="height:8px;background:#333;border-radius:4px;overflow:hidden"><div style="height:100%;width:${f}%;background:${fearColour(f)}"></div></div>
    <div style="margin-top:6px;font-size:13px">${status}</div>`);
  say(bar, abilities.map((a, i) => {
    const wait = Math.max(0, (state.ready[a.id] ?? 0) - state.t);
    return `<div style="background:rgba(20,18,30,0.8);padding:6px 10px;border-radius:6px;opacity:${wait ? 0.5 : 1}">
      <b>${i + 1}</b> ${a.name}${wait ? ` <span style="opacity:.8">${wait.toFixed(0)}s</span>` : ''}</div>`;
  }).join(''));
  const head = victim.body.position.clone().add(new THREE.Vector3(0, victim.mind.asleep || victim.mode === 'dead' ? 0.8 : 2, 0)).project(camera);
  const onScreen = victim.body.visible && head.z < 1;
  label.style.left = `${((head.x + 1) / 2) * innerWidth}px`;
  label.style.top = `${((1 - head.y) / 2) * innerHeight}px`;
  say(label, onScreen ? `${victimData.name.split(' ')[0]}${m.asleep ? ' 💤' : ''}<div style="width:60px;height:5px;background:#333;margin:2px auto 0"><div style="height:100%;width:${f}%;background:${fearColour(f)}"></div></div>` : '');
  if (state.t > toastUntil) say(toast, '');
  toast.style.display = shown.get(toast) ? 'block' : 'none';
  say(banner, state.won ? `<div><b>${victimData.name} was scared to death!</b></div><div style="font-size:18px;margin-top:8px">Contract complete. The Reaper arrives in Milestone 6.</div>` : '');
}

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
  say(hud, `<b>${floorName}</b><br>Click floor or WASD: move · Right-drag or Q/E: rotate · Wheel: zoom<br>Arrows: pan · Page Up/Down: floor · Esc: pause`);
  victim.draw(t);
  victim.body.visible = victim.floor <= state.floor;
  drawVictimHud();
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

/** For checks: teleport the ghost, set fear, use an ability by id. */
Object.assign(window, { debug: {
  ghost(x: number, z: number, floor = state.floor) { state.ghost = { x, z }; state.floor = floor; state.target = null; },
  fear(f: number) { victim.mind.fear = f; },
  use(id: string) { return useAbility(abilities.find(a => a.id === id)!); },
  victimAt() { return { x: victim.pos.x, z: victim.pos.z }; },
} });

install({
  get scene() { return scene; },
  get state() { return { ...state, victim: { fear: victim.mind.fear, state: fearState(victim.mind.fear), mode: victim.mode, room: victim.room, floor: victim.floor, asleep: victim.mind.asleep, doing: victim.doing } }; },
  press(code) { hit.add(code); },
  hold(code, on) { if (on) down.add(code); else down.delete(code); },
  step(n = 1, redraw = true) { for (let i = 0; i < n; i++) step(); if (redraw) draw(); },
});

if (params.get('scene') === 'pause') scene = 'pause';
addEventListener('resize', fit); fit();
if (!manual) { timer.update(clock.now() * 1000); renderer.setAnimationLoop(tick); setInterval(fallback, 50); }
