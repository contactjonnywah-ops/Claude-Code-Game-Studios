// Builds the house, its furniture and the garden from data/house.json, in a stylised-realism
// look: wallpaper per room, wood/tile/carpet floors, warm ceiling lights. No image assets:
// every texture is drawn on a canvas here.

import * as THREE from 'three';
import type { Wall } from './game/rules';
import { furnitureModel, propModel, treeProps } from './models';
import { loadable } from './game/inline';
import { flightsOf, rectMinusAll, wellsOn, baseOf, type Flight } from './game/stairs';

/**
 * A house's set piece (Jonny, 2026-12-14: each house gets its own scareable feature): the one big
 * scare the Set piece power plays on this object, once a night. types are its scare types (they
 * count for fright and for a twist's banned types); look is how the object moves (an effects.ts
 * move); emoji swarms round it, flicker flickers the room's lights, sounds are ability sounds.
 */
export interface SetPiece {
  name: string; text: string; types: string[]; look: 'jolt' | 'possess' | 'wander' | 'lift';
  emoji?: string; flicker?: boolean; sounds?: string[]; phobia?: string;
}
export interface RoomData { name: string; rect: number[]; floor: string; floorColor: string; wallColor: string }
export interface FurnitureData {
  kind: string; at: number[]; color: string; rot?: number; y?: number; affords?: string[];
  /** A phobia this object touches (a doll), and what inspecting it reveals. */
  phobia?: string; reveals?: string; text?: string;
  /** This house's set piece, if it is this object. */
  setpiece?: SetPiece;
}
export interface FloorData { name: string; rooms: RoomData[]; walls: number[][]; furniture: FurnitureData[] }
export interface HouseData {
  wallHeight: number; wallThickness: number; floorHeight: number;
  exteriorColor: string; wallCapColor: string; lampColor: string; lampIntensity: number;
  /**
   * Outside: the front path, trees [x, z, size] and hedges [x, z, w, d, h, colour?] (a hedge with a
   * colour is a wall, a rock or a jetty). ground: 'grass' (the default), 'paving', 'rock' or 'water'.
   */
  garden: { path: number[]; trees: number[][]; hedges: (number | string)[][]; ground?: 'grass' | 'paving' | 'rock' | 'water' };
  /** None (one storey), a flight, or a flight per storey (game/stairs.ts). */
  stairs?: Flight | Flight[];
  frontDoor: { at: number[]; width: number; height: number; color: string; rot?: number };
  exit: { room: string; door: number[]; outside: number[] };
  floors: FloorData[];
}

/** A wall whose opacity the cutaway drives. */
export interface WallMesh { wall: Wall; mesh: THREE.Mesh; mats: THREE.MeshStandardMaterial[] }
/** An object some abilities work on (the brief's Interactable): affords names them. */
export interface Interactable {
  group: THREE.Group; floor: number; room: string; tipped: boolean; id: string; kind: string; affords: string[]; busy: boolean;
  phobia?: string; clue?: { reveals: string; text: string }; setpiece?: SetPiece;
}
/** A piece of furniture as built: its group (base at the group's origin) and its house-file entry. */
export interface Piece { group: THREE.Group; furn: FurnitureData; floor: number; obj?: Interactable }
export interface Level { group: THREE.Group; walls: WallMesh[]; lamps: Map<string, THREE.PointLight>; objects: Interactable[]; pieces: Piece[] }

// ---- Canvas textures --------------------------------------------------------------------
// Surface detail from the Screaming Brain Studios Tiny Texture Pack (CC0), stored as grey images
// centred on mid-grey and laid over the room's own colour (overlay), so every room keeps its
// colour from the house file. Without them the patterns below are drawn in code.
const detailFiles = import.meta.glob<string>('../assets/textures/*.png', { eager: true, query: '?url', import: 'default' });
const detail = new Map<string, HTMLImageElement>();
/** Loads the detail images; call (and await) before building a house. One that fails is skipped. */
export async function loadTextures(): Promise<void> {
  await Promise.all(Object.entries(detailFiles).map(async ([path, url]) => {
    const img = new Image();
    img.src = loadable(url);
    try { await img.decode(); detail.set(path.replace(/^.*\/|\.png$/g, ''), img); } catch { /* code pattern instead */ }
  }));
}
/** The room's colour with a detail image over it, or null when that image is missing. */
function detailed(kind: string, color: string): THREE.CanvasTexture | null {
  const img = detail.get(kind);
  if (!img) return null;
  return canvasTexture((g, s) => {
    g.fillStyle = color; g.fillRect(0, 0, s, s);
    g.globalCompositeOperation = 'overlay';
    g.drawImage(img, 0, 0, s, s);
    g.globalCompositeOperation = 'source-over';
  });
}
function canvasTexture(draw: (g: CanvasRenderingContext2D, s: number) => void, size = 256): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = c.height = size;
  draw(c.getContext('2d')!, size);
  const t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 4;
  return t;
}
// Fixed pseudo-random so the house looks the same every load (and in screenshots).
function noise(seed: number): () => number {
  let s = seed;
  return () => ((s = (s * 16807) % 2147483647) / 2147483647);
}
function shade(hex: string, k: number): string {
  return `#${new THREE.Color(hex).multiplyScalar(k).getHexString()}`;
}
const textures: Record<string, (color: string) => THREE.CanvasTexture> = {
  wood: color => detailed('wood', color) ?? canvasTexture((g, s) => {
    const r = noise(7), plank = s / 8;
    for (let i = 0; i < 8; i++) {
      g.fillStyle = shade(color, 0.85 + r() * 0.3); g.fillRect(0, i * plank, s, plank);
      for (let k = 0; k < 6; k++) { g.fillStyle = 'rgba(0,0,0,0.06)'; g.fillRect(0, i * plank + r() * plank, s, 1); }
      g.fillStyle = 'rgba(0,0,0,0.35)'; g.fillRect(0, i * plank, s, 1.5);
      g.fillRect(((i * 97) % 8) * (s / 8) + r() * 20, i * plank, 1.5, plank);
    }
  }),
  tile: color => detailed('tile', color) ?? canvasTexture((g, s) => {
    const r = noise(3), n = 4, t = s / n;
    for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) { g.fillStyle = shade(color, 0.95 + r() * 0.1); g.fillRect(i * t, j * t, t, t); }
    g.fillStyle = 'rgba(80,80,80,0.45)';
    for (let i = 0; i <= n; i++) { g.fillRect(i * t - 1, 0, 2, s); g.fillRect(0, i * t - 1, s, 2); }
  }),
  carpet: color => canvasTexture((g, s) => {
    const r = noise(11);
    g.fillStyle = color; g.fillRect(0, 0, s, s);
    for (let i = 0; i < 4000; i++) { g.fillStyle = `rgba(${r() > 0.5 ? '255,255,255' : '0,0,0'},0.05)`; g.fillRect(r() * s, r() * s, 2, 2); }
  }),
  grass: color => detailed('grass', color) ?? canvasTexture((g, s) => {
    const r = noise(5);
    g.fillStyle = color; g.fillRect(0, 0, s, s);
    for (let i = 0; i < 3000; i++) { g.fillStyle = shade(color, 0.7 + r() * 0.6); g.fillRect(r() * s, r() * s, 1.5, 4); }
  }),
};

// ---- Furniture: simple shaped grey boxes in the room's colours ---------------------------
type Part = [number, number, number, number, number, number, string?]; // x, y, z, w, h, d (local, unit = 1), colour
function parts(kind: string, w: number, d: number, h: number, c: string): Part[] {
  const dark = shade(c, 0.7), leg = 0.05;
  const legs = (top: number): Part[] => [[-1, -1], [1, -1], [-1, 1], [1, 1]].map(([sx, sz]) =>
    [sx * (w / 2 - leg), top / 2, sz * (d / 2 - leg), leg, top, leg, dark] as Part);
  switch (kind) {
    case 'sofa': case 'armchair': return [
      [0, h * 0.25, 0.05, w, h * 0.5, d - 0.1], [0, h * 0.62, -d / 2 + 0.12, w, h * 0.76, 0.24, dark],
      [-w / 2 + 0.1, h * 0.38, 0, 0.2, h * 0.76, d, dark], [w / 2 - 0.1, h * 0.38, 0, 0.2, h * 0.76, d, dark],
      [0, h * 0.55, 0.08, w - 0.42, 0.12, d - 0.3, shade(c, 1.15)],
    ];
    case 'bed': return [
      [0, 0.15, 0, w, 0.3, d, '#5a3d28'], [0, 0.4, 0.05, w - 0.08, 0.2, d - 0.1, '#f4f1ea'],
      [0, 0.53, 0.25, w - 0.04, 0.06, d - 0.5, c], [0, 0.6, -d / 2 + 0.3, w * 0.7, 0.14, 0.35, '#ffffff'],
      [0, 0.55, -d / 2 + 0.04, w, 1.1, 0.08, '#5a3d28'],
    ];
    case 'table': case 'desk': return [[0, h - 0.03, 0, w, 0.06, d], ...legs(h - 0.06)];
    case 'chair': return [[0, 0.45, 0, w, 0.05, d], [0, 0.7, -d / 2 + 0.03, w, 0.5, 0.05], ...legs(0.45)];
    case 'counter': return [[0, h / 2 - 0.02, 0, w, h - 0.04, d], [0, h - 0.02, 0.02, w + 0.04, 0.04, d + 0.04, '#5c5550']];
    case 'tv': return [[0, 0.25, 0, w, 0.5, d], [0, 0.5 + 0.36, 0, w * 0.85, 0.66, 0.06, '#111318']];
    case 'fridge': return [[0, h / 2, 0, w, h, d], [w / 2 - 0.08, h * 0.6, d / 2 + 0.02, 0.03, 0.5, 0.03, '#888']];
    case 'bath': return [[0, h / 2, 0, w, h, d], [0, h - 0.06, 0, w - 0.16, 0.04, d - 0.16, '#a8d4e6']];
    case 'wardrobe': return [[0, h / 2, 0, w, h, d], [0, h / 2, d / 2 + 0.01, 0.02, h - 0.1, 0.02, dark]];
    case 'nightstand': return [[0, h / 2, 0, w, h, d], [0, h + 0.15, 0, 0.18, 0.3, 0.18, '#f3e3b5']];
    case 'plant': return [[0, 0.2, 0, w * 0.6, 0.4, d * 0.6, '#9b5a3a'], [0, 0.4 + (h - 0.4) / 2, 0, w, h - 0.4, d, c]];
    case 'doll': return [[0, h * 0.3, 0, w, h * 0.6, d], [0, h * 0.8, 0, w * 0.8, h * 0.4, d * 0.9, '#f8e6dc'], [0, h * 0.97, 0, w * 0.85, h * 0.1, d, '#6b3a1e']];
    case 'rug': return [[0, 0.01, 0, w, 0.02, d], [0, 0.015, 0, w - 0.3, 0.02, d - 0.3, shade(c, 1.25)]];
    default: return [[0, h / 2, 0, w, h, d]];
  }
}
const matCache = new Map<string, THREE.MeshStandardMaterial>();
function mat(color: string, roughness = 0.75): THREE.MeshStandardMaterial {
  const key = color + roughness;
  if (!matCache.has(key)) matCache.set(key, new THREE.MeshStandardMaterial({ color, roughness }));
  return matCache.get(key)!;
}
function furniture(f: FurnitureData, y: number): THREE.Group {
  const [x, z, w, d, h] = f.at;
  const g = new THREE.Group();
  const model = furnitureModel(f.kind, w, d, h); // a Meshy model where data/models.json has one
  if (model) g.add(model);
  else for (const [px, py, pz, pw, ph, pd, pc] of parts(f.kind, w, d, h, f.color)) {
    const m = new THREE.Mesh(new THREE.BoxGeometry(pw, ph, pd), mat(pc ?? f.color, f.kind === 'fridge' || f.kind === 'bath' ? 0.3 : 0.75));
    m.position.set(px, py, pz);
    m.castShadow = m.receiveShadow = f.kind !== 'rug';
    g.add(m);
  }
  g.position.set(x, y + (f.y ?? 0), z);
  g.rotation.y = ((f.rot ?? 0) * Math.PI) / 180;
  return g;
}

// ---- House -------------------------------------------------------------------------------
/** The room containing a point on a floor's plan, if any. */
export function roomAt(rooms: RoomData[], x: number, z: number): RoomData | undefined {
  return rooms.find(({ rect: [rx, rz, rw, rd] }) => x > rx && x < rx + rw && z > rz && z < rz + rd);
}

/** Builds every floor of the house into view; floors are returned so they can be hidden. */
export function buildHouse(view: THREE.Scene, house: HouseData): Level[] {
  return house.floors.map((fl, f) => {
    const group = new THREE.Group();
    const y = f * house.floorHeight;
    const lamps = new Map<string, THREE.PointLight>();
    for (const room of fl.rooms) {
      const [x, z, w, d] = room.rect;
      // The floor above the stairs leaves the stairwell open, so you can see and walk up through it.
      for (const [px, pz, pw, pd] of rectMinusAll(room.rect, wellsOn(flightsOf(house.stairs), f))) {
        const tex = (textures[room.floor] ?? textures.carpet)(room.floorColor);
        tex.repeat.set(pw / 2, pd / 2);
        const slab = new THREE.Mesh(new THREE.BoxGeometry(pw, 0.1, pd), new THREE.MeshStandardMaterial({ map: tex, roughness: room.floor === 'tile' ? 0.35 : 0.8 }));
        slab.position.set(px + pw / 2, y - 0.05, pz + pd / 2);
        slab.receiveShadow = true;
        group.add(slab);
      }
      const lamp = new THREE.PointLight(house.lampColor, house.lampIntensity, 0, 2);
      lamp.position.set(x + w / 2, y + house.wallHeight - 0.3, z + d / 2);
      group.add(lamp);
      lamps.set(room.name, lamp);
    }
    const level: Level = { group, walls: [], lamps, objects: [], pieces: [] };
    fl.furniture.forEach(furn => addObject(level, house, f, furn));
    for (const s of flightsOf(house.stairs)) if (baseOf(s) === f) group.add(stairs(house, s));
    if (f === 0) frontDoor(level, house);
    const walls = (fl.walls as Wall[]).map(wall => {
      const [x1, z1, x2, z2] = wall;
      const len = Math.hypot(x2 - x1, z2 - z1) + house.wallThickness; // overlap at the corners
      const angle = -Math.atan2(z2 - z1, x2 - x1);
      const mx = (x1 + x2) / 2, mz = (z1 + z2) / 2, nx = Math.sin(angle), nz = Math.cos(angle);
      // Each side of the wall wears the wallpaper of the room it faces; outside is the exterior.
      const side = (k: number): string => roomAt(fl.rooms, mx + nx * k * 0.3, mz + nz * k * 0.3)?.wallColor ?? house.exteriorColor;
      const cap = new THREE.MeshStandardMaterial({ color: house.wallCapColor, transparent: true });
      const mats = [cap, cap, cap, cap, side(1), side(-1)].map(c =>
        typeof c === 'string' ? new THREE.MeshStandardMaterial({ color: c, roughness: 0.9, transparent: true }) : c);
      const mesh = new THREE.Mesh(new THREE.BoxGeometry(len, house.wallHeight, house.wallThickness), mats);
      mesh.position.set(mx, y + house.wallHeight / 2, mz);
      mesh.rotation.y = angle;
      mesh.castShadow = mesh.receiveShadow = true;
      group.add(mesh);
      return { wall, mesh, mats };
    });
    view.add(group);
    level.walls = walls;
    return level;
  });
}

/** Adds a piece of furniture to a floor; it becomes an Interactable if anything affords it. */
export function addObject(level: Level, house: HouseData, floor: number, furn: FurnitureData): Interactable | undefined {
  const g = furniture(furn, floor * house.floorHeight);
  level.group.add(g);
  const room = roomAt(house.floors[floor].rooms, furn.at[0], furn.at[1])?.name;
  const piece: Piece = { group: g, furn, floor };
  level.pieces.push(piece);
  if (!room || !(furn.affords || furn.reveals)) return undefined;
  const o: Interactable = {
    group: g, floor, room, tipped: false, id: `${floor}:${level.objects.length}:${furn.kind}`, kind: furn.kind,
    affords: furn.affords ?? [], busy: false, phobia: furn.phobia, setpiece: furn.setpiece,
    clue: furn.reveals ? { reveals: furn.reveals, text: furn.text ?? '' } : undefined,
  };
  level.objects.push(o);
  piece.obj = o;
  return o;
}

/** The front door in the hall doorway: Slam it to lock a fleeing victim in. */
function frontDoor(level: Level, house: HouseData): void {
  const { at: [x, z], width, height, color } = house.frontDoor;
  const g = new THREE.Group();
  const panel = new THREE.Mesh(new THREE.BoxGeometry(width, height, 0.06), new THREE.MeshStandardMaterial({ color, roughness: 0.7 }));
  panel.position.y = height / 2;
  panel.castShadow = true;
  const knob = new THREE.Mesh(new THREE.SphereGeometry(0.04, 8, 6), mat('#c9a24a', 0.3));
  knob.position.set(width / 2 - 0.12, 1, 0.05);
  g.add(panel, knob);
  g.position.set(x, 0, z);
  g.rotation.y = ((house.frontDoor.rot ?? 0) * Math.PI) / 180; // a door in a side wall turns with it
  level.group.add(g);
  level.objects.push({ group: g, floor: 0, room: house.exit.room, tipped: false, id: 'front-door', kind: 'door', affords: ['slam', 'knock'], busy: false });
}

/** A straight flight of steps from its storey up to the next. */
function stairs(house: HouseData, s: Flight): THREE.Group {
  const { from: [x0, z0], to: [x1, z1], width, steps } = s;
  const g = new THREE.Group();
  const rise = house.floorHeight / steps, run = Math.hypot(x1 - x0, z1 - z0) / steps;
  const angle = Math.atan2(x1 - x0, z1 - z0);
  for (let i = 0; i < steps; i++) {
    const k = (i + 0.5) / steps;
    const step = new THREE.Mesh(new THREE.BoxGeometry(width, rise * (i + 1), run), mat('#6b4a2c'));
    step.position.set(x0 + (x1 - x0) * k, baseOf(s) * house.floorHeight + (rise * (i + 1)) / 2, z0 + (z1 - z0) * k);
    step.rotation.y = angle;
    step.castShadow = step.receiveShadow = true;
    g.add(step);
  }
  return g;
}

/** Lawn, a front path, hedges and a few trees around the house. */
/** bare: leafless trees (the old piles, data/models.json props.bareTrees). */
export function buildGarden(view: THREE.Scene, house: HouseData, bare = false): void {
  const ground = house.garden.ground ?? 'grass';
  const look: Record<string, [string, string, number]> = { grass: ['grass', '#4d6b38', 1], paving: ['tile', '#7a7872', 0.9], rock: ['grass', '#6a6a5a', 1], water: ['tile', '#2a5a7a', 0.25] };
  const [kind, colour, rough] = look[ground] ?? look.grass;
  const grass = textures[kind](colour);
  grass.repeat.set(40, 40);
  const lawn = new THREE.Mesh(new THREE.PlaneGeometry(120, 120), new THREE.MeshStandardMaterial({ map: grass, roughness: rough }));
  lawn.rotation.x = -Math.PI / 2;
  const rs = house.floors[0].rooms.map(r => r.rect);
  lawn.position.set((Math.min(...rs.map(r => r[0])) + Math.max(...rs.map(r => r[0] + r[2]))) / 2, -0.11, (Math.min(...rs.map(r => r[1])) + Math.max(...rs.map(r => r[1] + r[3]))) / 2);
  lawn.receiveShadow = true;
  view.add(lawn);
  const [px, pz, pw, pd] = house.garden.path;
  const path = new THREE.Mesh(new THREE.BoxGeometry(pw, 0.04, pd), textured('tile', '#b5ab9a', pw, pd));
  path.position.set(px, -0.09, pz);
  path.receiveShadow = true;
  view.add(path);
  for (const [x, z, w, d, h, c] of house.garden.hedges as [number, number, number, number, number, string?][]) {
    const hedge = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat(c ?? '#36592c', 1));
    hedge.position.set(x, h / 2 - 0.1, z);
    hedge.castShadow = hedge.receiveShadow = true;
    view.add(hedge);
  }
  house.garden.trees.forEach(([x, z, s], i) => {
    // KayKit trees (bare ones at the old piles), varied by position; else trunk and crown in code.
    const tree = propModel(bare ? treeProps.bareTree : treeProps.trees[(i * 7 + Math.round(x * 3 + z)) % treeProps.trees.length], treeProps.treeHeight * s);
    if (tree) {
      tree.position.set(x, -0.1, z);
      tree.rotation.y = (i * 2.4) % (Math.PI * 2);
      // KayKit's daylight greens, dimmed for a night garden (a copy, so the shared material is untouched).
      tree.traverse(o => {
        o.castShadow = true;
        const m = o as THREE.Mesh;
        if (m.isMesh) { m.material = (m.material as THREE.MeshStandardMaterial).clone(); (m.material as THREE.MeshStandardMaterial).color.multiplyScalar(treeProps.treeShade); }
      });
      view.add(tree);
      return;
    }
    const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.12 * s, 0.18 * s, 1.6 * s, 8), mat('#5a3d28', 1));
    trunk.position.set(x, 0.8 * s - 0.1, z);
    const crown = new THREE.Mesh(new THREE.IcosahedronGeometry(1.2 * s, 1), new THREE.MeshStandardMaterial({ color: '#3d6b30', roughness: 1, flatShading: true }));
    crown.position.set(x, 2.2 * s, z);
    trunk.castShadow = crown.castShadow = true;
    view.add(trunk, crown);
  });
}
function textured(kind: string, color: string, w: number, d: number): THREE.MeshStandardMaterial {
  const t = textures[kind](color);
  t.repeat.set(w, d);
  return new THREE.MeshStandardMaterial({ map: t, roughness: 0.9 });
}
