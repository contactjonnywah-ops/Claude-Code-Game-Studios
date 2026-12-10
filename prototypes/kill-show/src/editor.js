/* PROTOTYPE - NOT FOR PRODUCTION */
// Set editor (editor.html): a top-down view of one set from assets/levels.js. Pieces are added, dragged, rotated and typed into;
// each edit saves to localStorage 'killshow-level-<name>', which the game reads instead of the file (src/scene.js LAYOUTS).
'use strict';
const $ = (id) => document.getElementById(id), cv = $('cv'), cx = cv.getContext('2d');
const KEY = (n) => 'killshow-level-' + n, LANE = 3, EPS = 0.05;
let SNAP = (() => { try { const v = localStorage.getItem('killshow-editor-snap'); return v === null ? 0.5 : +v; } catch (e) { return 0.5; } })(); // grid snap in m (0 = off), kept per viewer
// field names and defaults per piece, in the order the game's builder takes them (assets/levels.js header)
const FIELDS = {
  crate: [['x'], ['z'], ['w', 2.6], ['h', 1.3]], plat: [['x0'], ['x1'], ['z0'], ['z1'], ['h'], ['mat', null]], stairs: [['x0'], ['x1'], ['z0'], ['z1'], ['h'], ['axis', 'x'], ['dir', 1]],
  pillar: [['x'], ['z'], ['w', 1.4], ['h', CFG.wallH]], image: [['x'], ['z'], ['w', 2], ['h', 2], ['rot', null], ['img', null], ['y', 0]], model: [['x'], ['z'], ['key', 'counter'], ['h', 1.2], ['rot', 0], ['solid', 'block'], ['y', 0], ['wide', null], ['anim', 'none'], ['speed', 1]], light: [['x'], ['z'], ['y', 3], ['color', 0xffb060], ['power', 2], ['range', 10], ['flicker', 0]],
  decal: [['x'], ['z'], ['w', 3], ['rot', 0], ['img', 'gen:blood'], ['opacity', 0.85]], fx: [['x'], ['z'], ['y', 0.2], ['effect', 'steam'], ['rate', 1]], barrel: [['x'], ['z']], barricade: [['x'], ['z'], ['axis', 'x']], camera: [['x'], ['z'], ['rot', null]], wall: [['x'], ['z'], ['sx'], ['sz'], ['h', CFG.wallH], ['angle', 0]],
  saw: [['x'], ['z'], ['axis', 'x'], ['L', null], ['speed', CFG.traps.saw.speed], ['dmg', CFG.traps.saw.dmg]], vent: [['x'], ['z'], ['cycle', CFG.traps.flame.cycle], ['dmg', CFG.traps.flame.dmg]],
  press: [['x'], ['z'], ['cycle', CFG.traps.crusher.cycle], ['dmg', CFG.traps.crusher.dmg]], sweeper: [['x'], ['z'], ['len', null], ['spin', CFG.traps.sweeper.spin], ['dmg', CFG.traps.sweeper.dmg]], // trap tuning: blank = the game's value (src/config.js traps) // traps: used only when the run deals that trap to the set
  hatch: [['x'], ['z']], popup: [['x'], ['z'], ['axis', 'x'], ['mode', 'shuffle']], pickup: [['x'], ['z'], ['kind', 'health']], pylon: [['x'], ['z'], ['rot', null]], trapdoor: [['x'], ['z']], mortar: [['x'], ['z'], ['rot', null]], speaker: [['x'], ['z'], ['rot', null]], // props; null rot faces the centre
  arcWall: [['R'], ['a0'], ['a1'], ['h', 3.2], ['t', 1], ['x', 0], ['z', 0]], spiral: [['x'], ['z'], ['r1'], ['r2'], ['H'], ['a0'], ['sweep']], ring: [['R'], ['y'], ['h']], // arcWall: a curved wall round its own centre (x, z); angles in radians, 0 = east, turning south
};
const TRAPS = ['saw', 'vent', 'press', 'sweeper', 'pylon', 'hatch', 'trapdoor', 'popup', 'mortar', 'speaker'], HAZ = new Set(['saw', 'vent', 'press', 'sweeper', 'pylon']); // a set either lists its own of a kind or gets the game's default spots
const NEW = { saw: (x, z) => ['saw', x, z, 'x', 20], vent: (x, z) => ['vent', x, z], press: (x, z) => ['press', x, z], sweeper: (x, z) => ['sweeper', x, z, 12], pylon: (x, z) => ['pylon', x, z], hatch: (x, z) => wallSnap(['hatch', x, z]), popup: (x, z) => ['popup', x, z, 'x', 'shuffle'], pickup: (x, z) => ['pickup', x, z, 'health'], trapdoor: (x, z) => ['trapdoor', x, z], mortar: (x, z) => ['mortar', x, z], speaker: (x, z) => ['speaker', x, z], crate: (x, z) => ['crate', x, z], plat: (x, z) => ['plat', x - 3, x + 3, z - 2, z + 2, 1.2], stairs: (x, z) => ['stairs', x - 3, x + 3, z - 1.5, z + 1.5, 1.2, 'x', 1],
  pillar: (x, z) => ['pillar', x, z, 1.4], arcWall: (x, z) => ['arcWall', 6, -Math.PI / 2, 0, CFG.wallH, 1, x, z], barrel: (x, z) => ['barrel', x, z], light: (x, z) => ['light', x, z, 3, 0xffb060, 2, 10, 0], decal: (x, z) => ['decal', x, z, 3, 0, 'gen:blood', 0.85], fx: (x, z) => ['fx', x, z, 0.2, 'steam', 1], model: (x, z) => ['model', x, z, 'counter', 1.2, 0, 'plat', 0], image: (x, z) => ['image', x, z, 2, 2, null, null, 0], barricade: (x, z) => ['barricade', x, z, 'x'], camera: (x, z) => ['camera', x, z], wall: (x, z) => ['wall', x, z, 6, 1, 3.2] };
const COL = { light: '#ffd060', decal: '#a04040', fx: '#a0c0ff', model: '#c09060', image: '#c0c8ff', popup: '#d07020', pickup: '#30ff60', barrel: '#b02018', barricade: '#c89030', camera: '#9098a8', hatch: '#ff3030', saw: '#ffb000', vent: '#ff6020', press: '#d8d040', sweeper: '#ff4080', pylon: '#50b0ff', trapdoor: '#ffd040', mortar: '#c06040', speaker: '#58606c', crate: '#b07a3a', plat: '#5a6a80', stairs: '#7a8aa0', pillar: '#8a8070', wall: '#9a8a7a', arcWall: '#6a6058', spiral: '#6a7058', ring: '#000' };
const ih = () => [L.inner || L.hx, L.inner || L.hz], DYN = { L: (it) => (val(it, 'axis') === 'z' ? ih()[1] : ih()[0]) * 1.2, len: () => Math.min(...ih()) * 0.55, rot: (it) => Math.atan2(-val(it, 'x'), -val(it, 'z')) }; // defaults that depend on the set, as the game works them out
const val = (it, k) => { const i = FIELDS[it[0]].findIndex((f) => f[0] === k); if (i < 0) return undefined; const v = it[i + 1]; return v === null || v === undefined ? (DYN[k] && FIELDS[it[0]][i][1] === null ? DYN[k](it) : FIELDS[it[0]][i][1]) : v; };
// the game's default trap and prop spots for this set (src/sets.js, src/dressing.js), shown faintly until the set lists its own
function defaults() { const [ix, iz] = ih(), C = [[-1, -1], [1, -1], [-1, 1], [1, 1]];
  return { saw: [['saw', 0, -0.45 * iz, 'x'], ['saw', 0, 0, 'z'], ['saw', 0, 0.45 * iz, 'x']], vent: [[-0.5, -0.4], [0, -0.55], [0.5, -0.4], [-0.5, 0.4], [0, 0.55], [0.5, 0.4]].map(([a, b]) => ['vent', a * ix, b * iz]),
    press: C.map(([a, b]) => ['press', a * 0.45 * ix, b * 0.45 * iz]), sweeper: [['sweeper', 0, 0]], pylon: C.map(([a, b]) => ['pylon', a * 0.86 * ix, b * 0.86 * iz]),
    hatch: [[0, 1], [0, -1], [1, 0], [-1, 0]].flatMap(([nx, nz]) => [-0.62, -0.3, 0.3, 0.62].map((k) => ['hatch', -nx * L.hx + (nz ? k * L.hx : 0), -nz * L.hz + (nx ? k * L.hz : 0)])),
    popup: [[1, 1], [-1, 1], [1, -1], [-1, -1]].map(([a, b]) => ['popup', a * ix * CFG.dress.barAt[0], b * iz * CFG.dress.barAt[0], a * b > 0 ? 'x' : 'z']),
    trapdoor: CFG.trapdoor.spots.slice(0, CFG.trapdoor.max).map(([a, b]) => ['trapdoor', a * ix, b * iz]), mortar: C.map(([a, b]) => ['mortar', a * (L.hx - 3), b * (L.hz - 3)]), speaker: C.map(([a, b]) => ['speaker', a * (L.hx - 1.6), b * (L.hz - 7)]) }; }
// an enemy hatch sits in an outer wall: it moves onto the nearest one; its front (the 1.6 m it opens onto) must stay at floor level or the game drops it
function wallSnap(it) { const x = val(it, 'x'), z = val(it, 'z'), dx = x / L.hx, dz = z / L.hz; if (Math.abs(dx) >= Math.abs(dz)) { setv(it, 'x', Math.sign(dx || 1) * L.hx); setv(it, 'z', Math.max(-L.hz + 1.5, Math.min(L.hz - 1.5, z))); } else { setv(it, 'z', Math.sign(dz || 1) * L.hz); setv(it, 'x', Math.max(-L.hx + 1.5, Math.min(L.hx - 1.5, x))); } return it; }
const hatchN = (it) => { const x = val(it, 'x'), z = val(it, 'z'); return Math.abs(x / L.hx) >= Math.abs(z / L.hz) ? [-Math.sign(x), 0] : [0, -Math.sign(z)]; };
const setv = (it, k, v) => { const i = FIELDS[it[0]].findIndex((f) => f[0] === k); while (it.length <= i + 1) it.push(null); it[i + 1] = v; };

// layers: each kind of piece belongs to one; a hidden layer is not drawn, picked or built in 3D, a locked one is drawn but cannot be picked (kept per viewer)
const LAYERS = { floors: ['plat', 'stairs', 'spiral', 'crate'], walls: ['wall', 'pillar', 'arcWall', 'ring'], traps: ['saw', 'vent', 'press', 'sweeper', 'pylon'], spawns: ['hatch', 'trapdoor'], decor: ['light', 'decal', 'fx'], props: ['barrel', 'barricade', 'camera', 'popup', 'pickup', 'mortar', 'speaker', 'image', 'model'], defaults: [] };
const layerOf = (t) => (t === '__default' ? 'defaults' : Object.keys(LAYERS).find((k) => LAYERS[k].includes(t)) || 'props');
let LY = (() => { try { return JSON.parse(localStorage.getItem('killshow-editor-layers')) || {}; } catch (e) { return {}; } })();
const shown = (t) => !(LY[layerOf(t)] || {}).hide, pickable = (t) => shown(t) && !(LY[layerOf(t)] || {}).lock;
let L, items, sel = new Set(), undo = [], redo = [], view = { s: 8, ox: 0, oz: 0 }, drag = null, problems = new Map();
// sets: the file's (window.LEVELS) plus ones made here ('killshow-custom-sets'). A draft holds a set's items and its options (props: size, look, colour, trap, ban), which win over the base
const lsGet = (k) => { try { return JSON.parse(localStorage.getItem(k) || 'null'); } catch (e) { return null; } }, lsSet = (k, v) => { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, JSON.stringify(v)); return true; } catch (e) { return false; } };
let customs = lsGet('killshow-custom-sets') || [], levels = [...(window.LEVELS || []), ...customs], base, props = {};
function draftObj(n) { const d = lsGet(KEY(n)); return d && Array.isArray(d.items) ? fitDraft(d, levels.find((l) => l.name === n)) : null; } // moved to fit if the set's size changed since (src/drafts.js)
function draft(n) { const d = draftObj(n); return d && d.items; }
function load(i) { V3.tx = V3.tz = 0; base = levels[i]; const d = draftObj(base.name); props = (d && d.props) || {}; L = Object.assign({}, base, props); items = JSON.parse(JSON.stringify((d && d.items) || base.items)); sel = new Set(); undo = []; redo = []; fit(); check(); reachMap(); panel(); setPanel(); draw(); if (V3.on) build3d(); }
// a kind the set decides itself (props.own): its placed pieces, even none once the last is removed; otherwise the game's default spots
const isOwn = (k) => items.some((it) => it[0] === k) || (L.own || []).includes(k);
function setOwn(k, on) { const o = new Set(L.own || []); on ? o.add(k) : o.delete(k); if (o.size) props.own = [...o].sort(); else delete props.own; L = Object.assign({}, base, props); }
function save() { for (const k of TRAPS) if (items.some((it) => it[0] === k) && !(L.own || []).includes(k)) setOwn(k, true);
  const same = JSON.stringify(items) === JSON.stringify(base.items) && !Object.keys(props).length; if (!lsSet(KEY(base.name), same ? null : { items, props, size: [L.hx, L.hz], rev: base.rev })) note('Not saved: this browser\'s storage is full. Use smaller images or Save this set as a file.'); }
function push(before = JSON.stringify(items)) { undo.push(before); if (undo.length > 100) undo.shift(); redo = []; } // every edit clears the redo list
function edited() { save(); check(); reachMap(); panel(); draw(); if (V3.on) build3d(); }

// footprints: boxes and circles in set coordinates (ring has none: it hangs above the floor)
function slantBoxes(x, z, len, t, a) { const st = Math.min(0.9, t * 0.9), e = t * 0.55, out = []; for (let s = -len / 2; s <= len / 2 + 1e-6; s += st) { const px = x + Math.cos(a) * s, pz = z + Math.sin(a) * s; out.push({ x0: px - e, x1: px + e, z0: pz - e, z1: pz + e }); } return out; }
// the room's own corner walls (Set tab: corners cut or round), as wall / curved-wall pieces in the game's places (src/scene.js roomCorners)
function roomPieces() { const C = L.corners; if (!C || (C.style !== 'cut' && C.style !== 'round')) return []; const c = Math.max(2, Math.min(C.size || 8, L.hx - 5, L.hz - 5));
  return [[1, 1], [-1, 1], [-1, -1], [1, -1]].map(([sx, sz]) => { if (C.style === 'round') { const a0 = sx > 0 ? (sz > 0 ? 0 : -Math.PI / 2) : sz > 0 ? Math.PI / 2 : Math.PI; return ['arcWall', c, a0, a0 + Math.PI / 2, CFG.wallH, 1, sx * (L.hx - c), sz * (L.hz - c)]; }
    const ax = sx * L.hx, az = sz * (L.hz - c), bx = sx * (L.hx - c), bz = sz * L.hz; return ['wall', (ax + bx) / 2, (az + bz) / 2, Math.hypot(bx - ax, bz - az) + 1, 1, CFG.wallH, Math.atan2(bz - az, bx - ax)]; }); }
function shape(it) {
  const t = it[0], B = (x0, x1, z0, z1) => ({ x0: Math.min(x0, x1), x1: Math.max(x0, x1), z0: Math.min(z0, z1), z1: Math.max(z0, z1) });
  if (t === 'crate' || t === 'pillar') { const w = val(it, 'w') / 2, x = val(it, 'x'), z = val(it, 'z'); return { boxes: [B(x - w, x + w, z - w, z + w)], circles: [] }; }
  if (t === 'plat' || t === 'stairs') return { boxes: [B(val(it, 'x0'), val(it, 'x1'), val(it, 'z0'), val(it, 'z1'))], circles: [] };
  if (t === 'wall' && val(it, 'angle')) return { boxes: slantBoxes(val(it, 'x'), val(it, 'z'), val(it, 'sx'), val(it, 'sz'), val(it, 'angle')), circles: [] }; // at an angle: a chain of boxes, as the game collides it
  if (t === 'wall') { const x = val(it, 'x'), z = val(it, 'z'), a = val(it, 'sx') / 2, b = val(it, 'sz') / 2; return { boxes: [B(x - a, x + a, z - b, z + b)], circles: [] }; }
  if (t === 'arcWall') { const R = val(it, 'R'), t2 = val(it, 't') * 0.55, ox = val(it, 'x'), oz = val(it, 'z'), bx = []; for (let a = val(it, 'a0'); a <= val(it, 'a1') + 1e-6; a += Math.min(0.9, val(it, 't') * 0.9) / R) { const x = ox + Math.cos(a) * R, z = oz + Math.sin(a) * R; bx.push(B(x - t2, x + t2, z - t2, z + t2)); } return { boxes: bx, circles: [] }; }
  if (t === 'saw') { const x = val(it, 'x'), z = val(it, 'z'), h = val(it, 'L') / 2; return { boxes: [val(it, 'axis') === 'z' ? B(x - 0.95, x + 0.95, z - h, z + h) : B(x - h, x + h, z - 0.95, z + 0.95)], circles: [] }; }
  const SQ = { vent: 2.1, press: 3.9, trapdoor: 2.8, mortar: 1.2, speaker: 1.5 }; if (SQ[t]) { const w = SQ[t] / 2, x = val(it, 'x'), z = val(it, 'z'); return { boxes: [B(x - w, x + w, z - w, z + w)], circles: [] }; }
  if (t === 'model') { const D = (window.MODEL_DIMS || {})[val(it, 'key')] || [1, 1, 1], k = val(it, 'wide') ? val(it, 'wide') / D[0] : val(it, 'h') / D[1], w = D[0] * k, d = D[2] * k, a = val(it, 'rot') || 0, c = Math.abs(Math.cos(a)), sn = Math.abs(Math.sin(a)), x = val(it, 'x'), z = val(it, 'z');
    if (val(it, 'solid') === 'round') return { boxes: [], circles: [{ x, z, r: Math.max(w, d) / 2 * 0.92 }] }; const bw = (w * c + d * sn) / 2, bd = (w * sn + d * c) / 2; return { boxes: [B(x - bw, x + bw, z - bd, z + bd)], circles: [] }; }
  if (t === 'barrel') return { boxes: [], circles: [{ x: val(it, 'x'), z: val(it, 'z'), r: 0.45 }] };
  if (t === 'light' || t === 'fx') return { boxes: [], circles: [{ x: val(it, 'x'), z: val(it, 'z'), r: 0.45 }] };
  if (t === 'decal') { const x = val(it, 'x'), z = val(it, 'z'), a = val(it, 'w') / 2; return { boxes: [B(x - a, x + a, z - a, z + a)], circles: [] }; }
  if (t === 'image') return { boxes: [], circles: [{ x: val(it, 'x'), z: val(it, 'z'), r: Math.max(0.5, val(it, 'w') / 2) }] };
  if (t === 'popup') { const x = val(it, 'x'), z = val(it, 'z'), a = CFG.dress.barL / 2, along = val(it, 'axis') !== 'z'; return { boxes: [along ? B(x - a, x + a, z - 0.4, z + 0.4) : B(x - 0.4, x + 0.4, z - a, z + a)], circles: [] }; }
  if (t === 'pickup') return { boxes: [], circles: [{ x: val(it, 'x'), z: val(it, 'z'), r: 0.4 }] };
  if (t === 'barricade') { const x = val(it, 'x'), z = val(it, 'z'), a = CFG.dress.barL / 2, along = val(it, 'axis') !== 'z'; return { boxes: [along ? B(x - a, x + a, z - 0.45, z + 0.45) : B(x - 0.45, x + 0.45, z - a, z + a)], circles: [] }; }
  if (t === 'camera') { const x = val(it, 'x'), z = val(it, 'z'); return { boxes: [B(x - 0.55, x + 0.55, z - 0.55, z + 0.55)], circles: [] }; }
  if (t === 'hatch') { const [nx, nz] = hatchN(it), fx = val(it, 'x') + nx * 1.6, fz = val(it, 'z') + nz * 1.6; return { boxes: [B(fx - 1.3, fx + 1.3, fz - 1.3, fz + 1.3)], circles: [] }; } // its front, kept clear
  if (t === 'sweeper' || t === 'pylon') return { boxes: [], circles: [{ x: val(it, 'x'), z: val(it, 'z'), r: t === 'sweeper' ? 1.2 : 0.6 }] };
  if (t === 'spiral') return { boxes: [], circles: [{ x: val(it, 'x'), z: val(it, 'z'), r: val(it, 'r2') }] };
  return { boxes: [], circles: [] };
}
const bb = (a, b) => a.x0 < b.x1 - EPS && a.x1 > b.x0 + EPS && a.z0 < b.z1 - EPS && a.z1 > b.z0 + EPS;
const bc = (b, c) => { const dx = Math.max(b.x0 - c.x, 0, c.x - b.x1), dz = Math.max(b.z0 - c.z, 0, c.z - b.z1); return dx * dx + dz * dz < (c.r - EPS) ** 2; };
const cc = (a, b) => Math.hypot(a.x - b.x, a.z - b.z) < a.r + b.r - EPS;
function touch(A, B) { for (const a of A.boxes) { for (const b of B.boxes) if (bb(a, b)) return true; for (const c of B.circles) if (bc(a, c)) return true; }
  for (const a of A.circles) { for (const b of B.boxes) if (bc(b, a)) return true; for (const c of B.circles) if (cc(a, c)) return true; } return false; }
const PROPS = new Set(['barrel', 'barricade', 'camera', 'pickup', 'model']); // cover props
const FLOOR = new Set(['plat', 'stairs', 'spiral']); // walkable pieces may meet and stack at different heights
const DETAIL = ['light', 'decal', 'fx'], ghost = (it) => DETAIL.includes(it[0]) || (it[0] === 'model' && /^(none|shell)$/.test(val(it, 'solid'))); // decoration, or a whole-arena shell (its own collision): never clashes // decoration only: never clashes
const pairs = (a, b) => a !== 'image' && b !== 'image' && (a === 'pickup' || b === 'pickup' ? SOLID.has(a) || SOLID.has(b) : true) && (a === 'hatch' || b === 'hatch' ? FLOOR.has(a) || FLOOR.has(b) : true) && !(FLOOR.has(a) && FLOOR.has(b)) && !(HAZ.has(a) && HAZ.has(b) && a !== b) && !(a === b && (a === 'pylon' || a === 'saw')); // saw lanes may cross // two different traps never share a set
function lanes() { const w = CFG.doorW / 2, hx = L.hx, hz = L.hz; return [{ n: 'north door', b: { x0: -w, x1: w, z0: -hz, z1: -hz + LANE } }, { n: 'south door', b: { x0: -w, x1: w, z0: hz - LANE, z1: hz } },
  { n: 'west door', b: { x0: -hx, x1: -hx + LANE, z0: -w, z1: w } }, { n: 'east door', b: { x0: hx - LANE, x1: hx, z0: -w, z1: w } }]; }
// what the editor sees: each piece's overlaps (solid pieces against anything), doorway, out-of-room and on-stage problems (stairs meeting a platform edge-on are fine)
function setWarnings() { const w = [], hk = isOwn('hatch'), tk = isOwn('trapdoor'), nh = items.filter((it) => it[0] === 'hatch').length, nt = items.filter((it) => it[0] === 'trapdoor').length;
  if (hk && tk && !nh && !nt) w.push('No spawn points: enemies will climb out of the open floor. Add a hatch or trapdoor, or use the defaults (Selected panel of any spawn, or Build tab).');
  return w; }
function check() {
  problems = new Map(); const S = items.map(shape), add = (i, m) => { if (!problems.has(i)) problems.set(i, []); problems.get(i).push(m); };
  const RP = roomPieces(), stage = { boxes: [], circles: [{ x: 0, z: 0, r: CFG.models.stageD / 2 }] }, room = { x0: -L.hx, x1: L.hx, z0: -L.hz, z1: L.hz };
  items.forEach((it, i) => { const s = S[i]; if (!s.boxes.length && !s.circles.length) return;
    for (let j = i + 1; j < items.length; j++) if (pairs(it[0], items[j][0]) && !ghost(it) && !ghost(items[j]) && touch(s, S[j])) { add(i, `overlaps #${j + 1} ${items[j][0]}`); add(j, `overlaps #${i + 1} ${it[0]}`); }
    if (!DETAIL.includes(it[0])) for (const l of lanes()) if (touch(s, { boxes: [l.b], circles: [] })) add(i, `in the ${l.n} doorway`);
    if (pairs(it[0], 'wall') && !/^(hatch|image)$/.test(it[0]) && RP.some((q) => touch(s, shape(q)))) add(i, 'hits a corner wall of the room');
    if (s.boxes.some((b) => b.x0 < room.x0 - EPS || b.x1 > room.x1 + EPS || b.z0 < room.z0 - EPS || b.z1 > room.z1 + EPS) || s.circles.some((c) => Math.abs(c.x) + c.r > L.hx + EPS || Math.abs(c.z) + c.r > L.hz + EPS)) add(i, 'leaves the room');
    if (L.stage !== false && !/^(arcWall|sweeper|hatch|pickup|image|light|decal|fx)$/.test(it[0]) && touch(s, stage)) add(i, 'on the stage');
    if (it[0] === 'trapdoor') { const x = val(it, 'x'), z = val(it, 'z'); if (Math.abs(x) <= 3 || Math.abs(z) <= 3) add(i, 'on a centre line (the game skips it: keep 3 m off)'); if (Math.hypot(x, z) <= CFG.models.stageD / 2 + 2) add(i, 'too near the stage (the game skips it)'); } });
  const ul = $('probs'), pb = $('pbadge'); ul.className = problems.size ? '' : 'none'; pb.textContent = problems.size ? `⚠ ${problems.size} problem${problems.size > 1 ? 's' : ''}` : '✓ No problems'; pb.className = problems.size ? 'bad' : 'ok';
  const warn = setWarnings(); if (warn.length) { pb.textContent = `⚠ ${problems.size + warn.length} problem${problems.size + warn.length > 1 ? 's' : ''}`; pb.className = 'bad'; ul.className = ''; }
  ul.innerHTML = warn.map((w) => `<li>${w}</li>`).join('') + (problems.size || warn.length ? '' : '<li>None found.</li>') + [...problems].map(([i, m]) => `<li><a href="#" data-i="${i}" style="color:inherit">#${i + 1} ${items[i][0]}</a>: ${[...new Set(m)].join(', ')}</li>`).join('');
  ul.querySelectorAll('a').forEach((a) => (a.onclick = (e) => { e.preventDefault(); sel = new Set([+a.dataset.i]); panel(); draw(); }));
}

// reach: which floor the player can walk to from the doors (steps up to CFG.player.step), which only by jumping (jump peak + step), and which not at all
// It mirrors the game's floors (src/scene.js floorIn) and solids; the stage is a 0.3 m step. Gravity 22 is the game's (src/vote.js gravity()).
let reach = null, showReach = false, showPaths = false; const SOLID = new Set(['wall', 'pillar', 'arcWall', 'mortar', 'speaker', 'barricade', 'camera']);
function heightAt(it, x, z) { const t = it[0];
  if (t === 'crate' || t === 'plat') { const b = shape(it).boxes[0]; return x > b.x0 && x < b.x1 && z > b.z0 && z < b.z1 ? val(it, 'h') : 0; }
  if (t === 'stairs') { const b = shape(it).boxes[0]; if (!(x > b.x0 && x < b.x1 && z > b.z0 && z < b.z1)) return 0; const h = val(it, 'h'), n = Math.ceil(h / 0.4), ax = val(it, 'axis') === 'x', d = val(it, 'dir');
    let f = ax ? (x - b.x0) / (b.x1 - b.x0) : (z - b.z0) / (b.z1 - b.z0); if (d < 0) f = 1 - f; return h * Math.min(n, Math.floor(f * n) + 1) / n; }
  if (t === 'barrel') return Math.hypot(x - val(it, 'x'), z - val(it, 'z')) < 0.45 ? 1.1 : 0;
  if (t === 'model') { const b = shape(it).boxes[0]; return b && x > b.x0 && x < b.x1 && z > b.z0 && z < b.z1 ? val(it, 'y') + val(it, 'h') : 0; }
  if (t === 'spiral') { const dx = x - val(it, 'x'), dz = z - val(it, 'z'), r = Math.hypot(dx, dz); if (r < val(it, 'r1') || r > val(it, 'r2')) return 0; const T = Math.PI * 2, u = ((Math.atan2(dz, dx) - val(it, 'a0')) % T + T) % T; return u < val(it, 'sweep') ? val(it, 'H') * u / val(it, 'sweep') : val(it, 'H'); }
  return 0; }
function reachMap() {
  if (!showReach && !showPaths) { reach = null; $('reachInfo').textContent = ''; return; }
  const G = 0.5, nx = Math.round(L.hx * 2 / G), nz = Math.round(L.hz * 2 / G), N = nx * nz, h = new Float32Array(N), solid = new Uint8Array(N), RAD = CFG.player.radius;
  const STEP = CFG.player.step, JUMP = CFG.player.jump ** 2 / (2 * 22) + STEP, floors = items.filter((it) => /^(crate|plat|stairs|spiral|barrel)$/.test(it[0]) || (it[0] === 'model' && val(it, 'solid') === 'plat')), walls = [...items, ...roomPieces()].filter((it) => SOLID.has(it[0]) || (it[0] === 'model' && /^(block|round)$/.test(val(it, 'solid')))).flatMap((it) => shape(it).boxes.length ? shape(it).boxes : shape(it).circles.map((c) => ({ x0: c.x - c.r * 0.8, x1: c.x + c.r * 0.8, z0: c.z - c.r * 0.8, z1: c.z + c.r * 0.8 })));
  for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const x = -L.hx + (i + 0.5) * G + 0.013, z = -L.hz + (j + 0.5) * G + 0.013, c = j * nx + i; // nudged off exact piece edges
    solid[c] = walls.some((b) => b.x0 < x + RAD && b.x1 > x - RAD && b.z0 < z + RAD && b.z1 > z - RAD) ? 1 : 0;
    let y = Math.hypot(x, z) < CFG.models.stageD / 2 - 0.2 ? (L.stageH ?? CFG.models.stageH) : 0; for (const it of floors) y = Math.max(y, heightAt(it, x, z)); h[c] = y; }
  const seeds = []; for (const l of lanes()) for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const x = -L.hx + (i + 0.5) * G, z = -L.hz + (j + 0.5) * G, c = j * nx + i; if (!solid[c] && h[c] < 0.01 && x > l.b.x0 && x < l.b.x1 && z > l.b.z0 && z < l.b.z1) seeds.push(c); }
  const flood = (lim) => { const seen = new Uint8Array(N), q = seeds.slice(); q.forEach((c) => (seen[c] = 1));
    for (let k = 0; k < q.length; k++) { const c = q[k], i = c % nx, j = (c / nx) | 0; for (const [a, b] of [[i + 1, j], [i - 1, j], [i, j + 1], [i, j - 1]]) { if (a < 0 || b < 0 || a >= nx || b >= nz) continue; const n = b * nx + a; if (seen[n] || solid[n] || h[n] - h[c] > lim) continue; seen[n] = 1; q.push(n); } } return seen; };
  const walk = flood(STEP), any = flood(JUMP); let open = 0, w = 0, jmp = 0; for (let c = 0; c < N; c++) if (!solid[c]) { open++; if (walk[c]) w++; else if (any[c]) jmp++; }
  // spawn paths: a breadth-first search out from the stage over floor an enemy can walk (up or down one step at a time), traced back from every spawn the game would use
  const mid = Math.floor(nz / 2) * nx + Math.floor(nx / 2), par = new Int32Array(N).fill(-2); par[mid] = -1; { const q = [mid]; for (let k = 0; k < q.length; k++) { const c = q[k], i = c % nx, j = (c / nx) | 0;
    for (const [a, b] of [[i + 1, j], [i - 1, j], [i, j + 1], [i, j - 1]]) { if (a < 0 || b < 0 || a >= nx || b >= nz) continue; const n = b * nx + a; if (par[n] !== -2 || solid[n] || Math.abs(h[n] - h[c]) > STEP) continue; par[n] = c; q.push(n); } } }
  const cellAt = (x, z) => Math.max(0, Math.min(nz - 1, Math.floor((z + L.hz) / G))) * nx + Math.max(0, Math.min(nx - 1, Math.floor((x + L.hx) / G))), D = defaults(), own = (k) => (isOwn(k) ? items.filter((it) => it[0] === k) : D[k]);
  const spawns = [...own('hatch').map((it) => { const [a, b] = hatchN(it); return [val(it, 'x') + a * 1.5, val(it, 'z') + b * 1.5, 'hatch']; }).filter(([x, z]) => h[cellAt(x, z)] < 0.01),
    ...own('trapdoor').map((it) => [val(it, 'x'), val(it, 'z'), 'trapdoor']).filter(([x, z]) => Math.abs(x) > 3 && Math.abs(z) > 3 && Math.hypot(x, z) > CFG.models.stageD / 2 + 2 && h[cellAt(x, z)] < 0.01)];
  const paths = spawns.map(([x, z, k]) => { let c = cellAt(x, z); if (par[c] === -2) return { x, z, k, pts: null }; const pts = []; while (c >= 0) { pts.push([-L.hx + (c % nx + 0.5) * G, -L.hz + (((c / nx) | 0) + 0.5) * G]); c = par[c]; } return { x, z, k, pts }; });
  reach = { G, nx, nz, walk, any, solid, paths }; const lost = paths.filter((p) => !p.pts).length; $('reachInfo').textContent = (showReach ? `${Math.round(w / open * 100)}% walkable, ${Math.round(jmp / open * 100)}% only by jumping (amber), ${Math.round((open - w - jmp) / open * 100)}% unreachable (red). ` : '') + (showPaths ? `${paths.length} spawns in use` + (lost ? `; ${lost} cannot walk to the middle (red X).` : ', all reach the middle.') : '');
}

// view: world (set metres, x east, z south) to canvas pixels
function fit() { const r = cv.getBoundingClientRect(); view.s = Math.min(r.width / (L.hx * 2 + 8), r.height / (L.hz * 2 + 8)); view.ox = 0; view.oz = 0; }
const toS = (x, z) => [cv.width / 2 / dpr + (x - view.ox) * view.s, cv.height / 2 / dpr + (z - view.oz) * view.s];
const toW = (px, pz) => [(px - cv.width / 2 / dpr) / view.s + view.ox, (pz - cv.height / 2 / dpr) / view.s + view.oz];
let dpr = 1;
function draw() {
  const r = cv.getBoundingClientRect(); dpr = window.devicePixelRatio || 1; if (cv.width !== Math.round(r.width * dpr) || cv.height !== Math.round(r.height * dpr)) { cv.width = Math.round(r.width * dpr); cv.height = Math.round(r.height * dpr); }
  cx.setTransform(dpr, 0, 0, dpr, 0, 0); cx.fillStyle = '#0d0a0a'; cx.fillRect(0, 0, r.width, r.height);
  const s = view.s, rect = (b, fill, stroke, lw = 1) => { const [a, c] = toS(b.x0, b.z0); cx.beginPath(); cx.rect(a, c, (b.x1 - b.x0) * s, (b.z1 - b.z0) * s); if (fill) { cx.fillStyle = fill; cx.fill(); } if (stroke) { cx.lineWidth = lw; cx.strokeStyle = stroke; cx.stroke(); } };
  const circ = (x, z, rad, fill, stroke, lw = 1, dash) => { const [a, c] = toS(x, z); cx.beginPath(); cx.arc(a, c, rad * s, 0, Math.PI * 2); cx.setLineDash(dash || []); if (fill) { cx.fillStyle = fill; cx.fill(); } if (stroke) { cx.lineWidth = lw; cx.strokeStyle = stroke; cx.stroke(); } cx.setLineDash([]); };
  rect({ x0: -L.hx, x1: L.hx, z0: -L.hz, z1: L.hz }, '#' + (L.col >>> 0).toString(16).padStart(6, '0') + '18');
  cx.lineWidth = 1; for (let g = Math.ceil(-L.hx); g <= L.hx; g++) { const [a, b] = toS(g, -L.hz), [, d] = toS(g, L.hz); cx.strokeStyle = g % 5 ? '#ffffff0c' : '#ffffff22'; cx.beginPath(); cx.moveTo(a, b); cx.lineTo(a, d); cx.stroke(); }
  for (let g = Math.ceil(-L.hz); g <= L.hz; g++) { const [a, b] = toS(-L.hx, g), [c] = toS(L.hx, g); cx.strokeStyle = g % 5 ? '#ffffff0c' : '#ffffff22'; cx.beginPath(); cx.moveTo(a, b); cx.lineTo(c, b); cx.stroke(); }
  // outer walls with the four door gaps and their lanes
  const w = CFG.doorW / 2; cx.strokeStyle = '#d8c8b8'; cx.lineWidth = 4; cx.beginPath();
  for (const [x0, z0, x1, z1] of [[-L.hx, -L.hz, L.hx, -L.hz], [-L.hx, L.hz, L.hx, L.hz], [-L.hx, -L.hz, -L.hx, L.hz], [L.hx, -L.hz, L.hx, L.hz]]) { const hz = z0 === z1, m = 0;
    const p = hz ? [[x0, z0, m - w, z1], [m + w, z0, x1, z1]] : [[x0, z0, x1, m - w], [x0, m + w, x1, z1]]; for (const [a, b, c, d] of p) { const [A, B] = toS(a, b), [C, D] = toS(c, d); cx.moveTo(A, B); cx.lineTo(C, D); } }
  cx.stroke(); for (const l of lanes()) rect(l.b, '#60ff8018', '#60ff8060');
  for (const q of roomPieces()) { cx.strokeStyle = '#d8c8b8'; cx.lineWidth = 4; cx.beginPath(); if (q[0] === 'arcWall') { const [a, b] = toS(q[6], q[7]); cx.arc(a, b, q[1] * s, q[2], q[3]); } else { const hl = (q[3] - 1) / 2, [a, b] = toS(q[1] - Math.cos(q[6]) * hl, q[2] - Math.sin(q[6]) * hl), [c2, d2] = toS(q[1] + Math.cos(q[6]) * hl, q[2] + Math.sin(q[6]) * hl); cx.moveTo(a, b); cx.lineTo(c2, d2); } cx.stroke(); } // the room's corner walls
  if (L.inner) rect({ x0: -L.inner, x1: L.inner, z0: -L.inner, z1: L.inner }, null, '#ffffff30');
  if (L.stage !== false) circ(0, 0, CFG.models.stageD / 2, '#ffffff10', '#ffffff40', 1, [4, 4]);
  const D = defaults(); cx.setLineDash([3, 4]); if (shown('__default')) for (const k of TRAPS) if (!isOwn(k) && shown(k)) for (const g of D[k]) { const sh = k === 'hatch' ? { boxes: [hatchN(g)[1] ? { x0: g[1] - 1.1, x1: g[1] + 1.1, z0: g[2] - 0.4, z1: g[2] + 0.4 } : { x0: g[1] - 0.4, x1: g[1] + 0.4, z0: g[2] - 1.1, z1: g[2] + 1.1 }], circles: [] } : shape(g); for (const b of sh.boxes) rect(b, null, COL[k] + '70'); for (const c of sh.circles) circ(c.x, c.z, c.r, null, COL[k] + '70'); cx.setLineDash([3, 4]); } cx.setLineDash([]);
  if (showPaths && reach) for (const p of reach.paths) { if (!p.pts) { const [a, b] = toS(p.x, p.z); cx.strokeStyle = '#ff2020'; cx.lineWidth = 3; cx.beginPath(); cx.moveTo(a - 6, b - 6); cx.lineTo(a + 6, b + 6); cx.moveTo(a + 6, b - 6); cx.lineTo(a - 6, b + 6); cx.stroke(); continue; }
    cx.strokeStyle = p.k === 'hatch' ? '#ff606090' : '#ffd04090'; cx.lineWidth = 2; cx.beginPath(); p.pts.forEach(([x, z], k) => { const [a, b] = toS(x, z); k ? cx.lineTo(a, b) : cx.moveTo(a, b); }); cx.stroke(); }
  if (showReach && reach) { const { G, nx, nz, walk, any, solid } = reach; for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; if (solid[c] || walk[c]) continue;
    const [a, b] = toS(-L.hx + i * G, -L.hz + j * G); cx.fillStyle = any[c] ? '#ffb02070' : '#ff203080'; cx.fillRect(a, b, G * s + 0.5, G * s + 0.5); } }
  // pieces, lowest first so platforms sit under crates
  items.forEach((it, i) => { if (!shown(it[0])) return; const t = it[0], bad = problems.has(i), on = sel.has(i), sh = shape(it), stroke = on ? '#fff' : bad ? '#ff3a2a' : '#00000080', lw = on ? 2.5 : bad ? 2 : 1, fill = bad ? '#ff3a2a90' : COL[t] + 'd0';
    if (t === 'ring') { circ(0, 0, val(it, 'R'), null, on ? '#fff' : '#ffffff50', on ? 2 : 1, [2, 6]); return; }
    if (t === 'spiral') { const x = val(it, 'x'), z = val(it, 'z'); circ(x, z, val(it, 'r2'), fill, stroke, lw); circ(x, z, val(it, 'r1'), '#0d0a0a', stroke, 1); return; }
    if (t === 'arcWall') { const R = val(it, 'R'), [a, b] = toS(val(it, 'x'), val(it, 'z')); cx.beginPath(); cx.arc(a, b, R * s, val(it, 'a0'), val(it, 'a1')); cx.lineWidth = Math.max(2, val(it, 't') * s); cx.strokeStyle = bad ? '#ff3a2a' : on ? '#fff' : COL.arcWall; cx.stroke(); return; }
    if (t === 'hatch') { const [nx, nz] = hatchN(it), x = val(it, 'x'), z = val(it, 'z'), b = sh.boxes[0]; rect(b, bad ? '#ff3a2a40' : '#ff303018', on ? '#fff' : bad ? '#ff3a2a' : '#ff303060', on ? 2 : 1);
      rect(nz ? { x0: x - 1.1, x1: x + 1.1, z0: z - 0.4, z1: z + 0.4 } : { x0: x - 0.4, x1: x + 0.4, z0: z - 1.1, z1: z + 1.1 }, bad ? '#ff3a2a' : COL.hatch, on ? '#fff' : '#000', on ? 2 : 1); return; }
    if (t === 'decal') { const im = decalImg(val(it, 'img')), x = val(it, 'x'), z = val(it, 'z'), w = val(it, 'w') * s, [px, pz] = toS(x, z); cx.save(); cx.translate(px, pz); cx.rotate(val(it, 'rot')); cx.globalAlpha = val(it, 'opacity');
      if (im) cx.drawImage(im, -w / 2, -w / 2, w, w); cx.globalAlpha = 1; cx.strokeStyle = on ? '#fff' : bad ? '#ff3a2a' : '#ffffff30'; cx.lineWidth = on ? 2 : 1; cx.strokeRect(-w / 2, -w / 2, w, w); cx.restore(); return; }
    if (t === 'light') { const x = val(it, 'x'), z = val(it, 'z'), col = '#' + (val(it, 'color') >>> 0).toString(16).padStart(6, '0'); circ(x, z, val(it, 'range'), col + '10', col + '50', 1, [4, 4]); circ(x, z, 0.45, col, on ? '#fff' : '#000', on ? 2 : 1); return; }
    if (t === 'fx') { const x = val(it, 'x'), z = val(it, 'z'), [px, pz] = toS(x, z); circ(x, z, 0.45, '#a0c0ff80', on ? '#fff' : '#a0c0ff', on ? 2 : 1); if (s > 4) { cx.fillStyle = '#fff'; cx.font = 'bold 10px system-ui'; cx.textAlign = 'center'; cx.textBaseline = 'bottom'; cx.fillText(val(it, 'effect'), px, pz - 8); } return; }
    if (t === 'image') { const a = val(it, 'rot'), x = val(it, 'x'), z = val(it, 'z'), hw = val(it, 'w') / 2, ux = Math.cos(a), uz = -Math.sin(a), [p1, q1] = toS(x - ux * hw, z - uz * hw), [p2, q2] = toS(x + ux * hw, z + uz * hw), [px, pz] = toS(x, z);
      cx.strokeStyle = on ? '#fff' : COL.image; cx.lineWidth = on ? 5 : 4; cx.beginPath(); cx.moveTo(p1, q1); cx.lineTo(p2, q2); cx.stroke(); cx.strokeStyle = '#fff'; cx.lineWidth = 2; cx.beginPath(); cx.moveTo(px, pz); cx.lineTo(px + Math.sin(a) * 1.2 * s, pz + Math.cos(a) * 1.2 * s); cx.stroke();
      const im = thumb(val(it, 'img')); if (im && s > 4) cx.drawImage(im, px - 10, pz - 24, 20, 20); return; } // a picture: a bar across its width, a tick toward its face
    if (t === 'model' && val(it, 'solid') === 'shell') { const b = sh.boxes[0]; cx.setLineDash([10, 6]); rect(b, null, on ? '#fff' : '#c09060', on ? 2.5 : 1.5); cx.setLineDash([]); const [px, pz] = toS(b.x0 + 1, b.z0 + 1); cx.fillStyle = '#c09060'; cx.font = 'bold 11px system-ui'; cx.textAlign = 'left'; cx.textBaseline = 'top'; cx.fillText('shell: ' + val(it, 'key'), px, pz); return; } // a whole-arena model: its outline
    if (TRAPS.includes(t) || PROPS.has(t)) { for (const b of sh.boxes) rect(b, fill, stroke, lw); for (const c of sh.circles) circ(c.x, c.z, c.r, fill, stroke, lw);
      const x = val(it, 'x'), z = val(it, 'z'), [px, pz] = toS(x, z); if (t === 'sweeper') circ(x, z, val(it, 'len') + 0.8, null, COL.sweeper + 'a0', 1, [6, 4]);
      if (t === 'saw') circ(x, z, 0.95, '#c8ced8', '#000', 1);
      if (FIELDS[t].some((f) => f[0] === 'rot')) { const a = val(it, 'rot'), q = 1.2 * s; cx.strokeStyle = '#fff'; cx.lineWidth = 2; cx.beginPath(); cx.moveTo(px, pz); cx.lineTo(px + Math.sin(a) * q, pz + Math.cos(a) * q); cx.stroke(); }
      if (s > 4) { cx.fillStyle = '#000'; cx.font = 'bold 10px system-ui'; cx.textAlign = 'center'; cx.textBaseline = 'middle'; cx.fillText({ model: String(val(it, 'key')).slice(0, 9), trapdoor: 'TRAP', barrel: '', barricade: 'COVER', camera: 'CAM', popup: val(it, 'mode') === 'up' ? 'UP' : 'POP', pickup: { health: '+', ammo: 'A', gun: 'G' }[val(it, 'kind')] }[t] ?? t.slice(0, 4).toUpperCase(), px, pz + (t === 'saw' ? 0 : 0)); } return; }
    if (t === 'wall' && val(it, 'angle')) { const a = val(it, 'angle'), x = val(it, 'x'), z = val(it, 'z'), hl = val(it, 'sx') / 2, ht = val(it, 'sz') / 2, ux = Math.cos(a), uz = Math.sin(a); cx.beginPath();
      for (const [p, q] of [[-hl, -ht], [hl, -ht], [hl, ht], [-hl, ht]]) { const [m, n] = toS(x + ux * p - uz * q, z + uz * p + ux * q); cx.lineTo(m, n); } cx.closePath(); cx.fillStyle = fill; cx.fill(); cx.lineWidth = lw; cx.strokeStyle = stroke; cx.stroke(); return; } // a wall at an angle
    const b = sh.boxes[0]; rect(b, fill, stroke, lw);
    if (t === 'stairs') { const ax = val(it, 'axis'), d = val(it, 'dir'), n = Math.ceil(val(it, 'h') / 0.4); cx.strokeStyle = '#00000060'; cx.lineWidth = 1; cx.beginPath();
      for (let k = 1; k < n; k++) { if (ax === 'x') { const [A, B] = toS(b.x0 + (b.x1 - b.x0) * k / n, b.z0), [, D] = toS(0, b.z1); cx.moveTo(A, B); cx.lineTo(A, D); } else { const [A, B] = toS(b.x0, b.z0 + (b.z1 - b.z0) * k / n), [C] = toS(b.x1, 0); cx.moveTo(A, B); cx.lineTo(C, B); } } cx.stroke();
      const [mx, mz] = toS((b.x0 + b.x1) / 2, (b.z0 + b.z1) / 2), ux = ax === 'x' ? d : 0, uz = ax === 'z' ? d : 0, len = Math.min(b.x1 - b.x0, b.z1 - b.z0, 3) * s * 0.4 + (ax === 'x' ? (b.x1 - b.x0) : (b.z1 - b.z0)) * s * 0.2;
      cx.strokeStyle = '#fff'; cx.lineWidth = 2; cx.beginPath(); cx.moveTo(mx - ux * len, mz - uz * len); cx.lineTo(mx + ux * len, mz + uz * len); cx.lineTo(mx + ux * len - (ux * 6 - uz * 5), mz + uz * len - (uz * 6 + ux * 5)); cx.moveTo(mx + ux * len, mz + uz * len); cx.lineTo(mx + ux * len - (ux * 6 + uz * 5), mz + uz * len - (uz * 6 - ux * 5)); cx.stroke(); }
    const h = t === 'wall' || t === 'pillar' ? null : val(it, 'h') ?? null; if (h != null && s > 5) { const [mx, mz] = toS((b.x0 + b.x1) / 2, (b.z0 + b.z1) / 2); cx.fillStyle = '#fff'; cx.font = '11px system-ui'; cx.textAlign = 'center'; cx.textBaseline = 'middle'; cx.fillText(+h.toFixed(2) + 'm', mx, mz + (t === 'stairs' ? 12 : 0)); } });
  drawGizmo();
  if (SC.on && SC.at) circ(SC.at[0], SC.at[1], Math.max(0.5, +$('scR').value || 3), '#80ff8010', '#80ff80c0', 1.5, [5, 4]); // the scatter brush
  if (drag && drag.box) { const [a, b] = toS(Math.min(drag.x, drag.x2), Math.min(drag.z, drag.z2)); cx.setLineDash([5, 4]); cx.strokeStyle = '#fff'; cx.lineWidth = 1; cx.strokeRect(a, b, Math.abs(drag.x2 - drag.x) * s, Math.abs(drag.z2 - drag.z) * s); cx.setLineDash([]); }
}

// side panel: the selected piece's numbers, or the group tools when several are selected
const one = () => (sel.size === 1 ? [...sel][0] : -1);
function layersPanel() { $('layers').innerHTML = Object.keys(LAYERS).map((k) => { const v = LY[k] || {}; return `<span>${k}</span><label><input type="checkbox" data-ly="${k}" data-f="hide"${v.hide ? '' : ' checked'}> show</label>` + (k === 'defaults' ? '<span></span>' : `<label><input type="checkbox" data-ly="${k}" data-f="lock"${v.lock ? ' checked' : ''}> lock</label>`); }).join('');
  $('layers').querySelectorAll('[data-ly]').forEach((c) => (c.onchange = () => { const k = c.dataset.ly, f = c.dataset.f, v = (LY[k] = LY[k] || {}); v[f] = f === 'hide' ? !c.checked : c.checked;
    for (const i of [...sel]) if (!pickable(items[i][0])) sel.delete(i); try { localStorage.setItem('killshow-editor-layers', JSON.stringify(LY)); } catch (e) {} panel(); draw(); if (V3.on) build3d(); })); }
function listPieces() { const U = $('plist'); $('pcount').textContent = items.length;
  U.innerHTML = items.map((it, i) => { const x = val(it, 'x') ?? (val(it, 'x0') + val(it, 'x1')) / 2, z = val(it, 'z') ?? (val(it, 'z0') + val(it, 'z1')) / 2, at = isFinite(x) && isFinite(z) ? ` <span class="help">${+x.toFixed(1)}, ${+z.toFixed(1)}</span>` : '';
    return `<li data-i="${i}" class="${sel.has(i) ? 'on' : ''}${pickable(it[0]) ? '' : ' off'}">${problems.has(i) ? '<b style="color:#ff6050">!</b> ' : ''}#${i + 1} ${it[0]}${at}</li>`; }).join('');
  U.querySelectorAll('li').forEach((li) => (li.onclick = (e) => { const i = +li.dataset.i; if (!pickable(items[i][0])) return; if (e.shiftKey) sel.has(i) ? sel.delete(i) : sel.add(i); else sel = new Set([i]); panel(); draw(); if (V3.on) build3d(); }));
  const on = U.querySelector('.on'); if (on && on.scrollIntoViewIfNeeded) on.scrollIntoViewIfNeeded(); }
function panel() {
  for (const k of [...sel]) if (!items[k]) sel.delete(k); // drop picks that no longer exist
  listPieces(); $('selbox').hidden = !sel.size; const P = $('props'), i = one(); // the inspector shows only while something is selected
  if (sel.size > 1) { P.innerHTML = `<b style="grid-column:1/3">${sel.size} pieces selected</b><div class="row" style="grid-column:1/3"><button data-g="fx">Flip ↔</button><button data-g="fz">Flip ↕</button><button data-g="r">Turn 90°</button></div>`
      + '<div class="row" style="grid-column:1/3"><button data-g="mx">Mirror copy ↔</button><button data-g="mz">Mirror copy ↕</button></div><div class="row" style="grid-column:1/3"><button data-g="c">Copy</button><button data-g="d">Delete</button></div>';
    const list = [...sel].map((k) => items[k]), POS = /^(x|z|x0|x1|z0|z1|img|mat)$/, common = FIELDS[list[0][0]].map((f) => f[0]).filter((k) => !POS.test(k) && list.every((it) => FIELDS[it[0]].some((f) => f[0] === k)));
    const OPTS = { axis: ['x', 'z'], mode: ['shuffle', 'up'], kind: ['health', 'ammo', 'gun'], dir: ['1', '-1'], solid: ['block', 'round', 'plat', 'shell', 'none'], anim: ['none', 'spin', 'bob', 'swing', 'sway'], effect: ['steam', 'smoke', 'fire', 'blast', 'sparks'], key: Object.keys(window.MODEL_DIMS || {}).sort() }; // fields every selected piece shares: set one for all of them (blank = they differ)
    if (common.length) P.innerHTML += `<b style="grid-column:1/3;margin-top:6px">Set for all ${sel.size}</b>` + common.map((k) => { const vs = list.map((it) => String(val(it, k))), same = vs.every((v) => v === vs[0]) ? vs[0] : '';
      return `<label for="mf-${k}">${k}</label>` + (OPTS[k] ? `<select id="mf-${k}" data-mk="${k}">${same ? '' : '<option value="" selected>mixed</option>'}${OPTS[k].map((o) => `<option${o === same ? ' selected' : ''}>${o}</option>`).join('')}</select>` : `<input id="mf-${k}" data-mk="${k}" type="number" step="${/rot|sweep/.test(k) ? 0.05 : 0.1}" value="${same === '' ? '' : +(+same).toFixed(4)}" placeholder="mixed">`); }).join('');
    P.querySelectorAll('[data-mk]').forEach((e) => (e.onchange = () => { const k = e.dataset.mk; if (e.value === '') return; const v = OPTS[k] && k !== 'dir' ? e.value : +e.value; if (typeof v === 'number' && !isFinite(v)) return; push(); for (const it of list) setv(it, k, v); edited(); }));
    P.querySelectorAll('[data-g]').forEach((b) => (b.onclick = () => group(b.dataset.g))); return; }
  if (i < 0) { P.innerHTML = '<span class="help" style="grid-column:1/3">Click a piece to select it; drag on empty floor to box-select, Shift-click to add.</span>'; return; }
  const it = items[i]; P.innerHTML = `<b style="grid-column:1/3">#${i + 1} ${it[0]}</b>` + FIELDS[it[0]].filter((f) => f[0] !== 'mat').map(([k]) => { const v = val(it, k);
    return k === 'axis' ? `<label for="f-axis">${it[0] === 'stairs' ? 'rises along' : 'runs along'}</label><select id="f-axis" data-k="axis"><option${v === 'x' ? ' selected' : ''}>x</option><option${v === 'z' ? ' selected' : ''}>z</option></select>`
      : k === 'key' ? `<label for="f-key">model</label><select id="f-key" data-k="key">${Object.keys(window.MODEL_DIMS || {}).sort().map((o) => `<option${v === o ? ' selected' : ''}>${o}</option>`).join('')}</select>`
      : k === 'solid' ? `<label for="f-solid">solid</label><select id="f-solid" data-k="solid">${['block', 'round', 'plat', 'shell', 'none'].map((o) => `<option${v === o ? ' selected' : ''}>${o}</option>`).join('')}</select>`
      : k === 'mode' ? `<label for="f-mode">each wave</label><select id="f-mode" data-k="mode"><option value="shuffle"${v !== 'up' ? ' selected' : ''}>random up/down</option><option value="up"${v === 'up' ? ' selected' : ''}>always up</option></select>`
      : k === 'kind' ? `<label for="f-kind">gives</label><select id="f-kind" data-k="kind">${['health', 'ammo', 'gun'].map((o) => `<option${v === o ? ' selected' : ''}>${o}</option>`).join('')}</select>`
      : k === 'img' && it[0] === 'decal' ? `<label for="f-dimg">picture</label><span class="row"><select id="f-dimg" data-k="img">${Object.keys(DECAL_GEN).map((g) => `<option value="gen:${g}"${v === 'gen:' + g ? ' selected' : ''}>${g}</option>`).join('')}${Object.entries(Object.assign({}, FILE_IMG, LIB)).map(([id, q]) => `<option value="${id}"${v === id ? ' selected' : ''}>${String(q.name || id).replace(/[<"]/g, '')}</option>`).join('')}</select><button id="f-img" title="Import or pick from the image library">…</button></span>`
      : k === 'color' ? `<label for="f-color">colour</label><input id="f-color" data-k="color" type="color" value="#${(v >>> 0).toString(16).padStart(6, '0')}">`
      : k === 'anim' ? `<label for="f-anim">motion</label><select id="f-anim" data-k="anim">${['none', 'spin', 'bob', 'swing', 'sway'].map((o) => `<option${v === o ? ' selected' : ''}>${o}</option>`).join('')}</select>`
      : k === 'effect' ? `<label for="f-effect">effect</label><select id="f-effect" data-k="effect">${['steam', 'smoke', 'fire', 'sparks', 'blast'].map((o) => `<option${v === o ? ' selected' : ''}>${o}</option>`).join('')}</select>`
      : k === 'img' ? `<span>picture</span><span class="row" style="align-items:center">${imgSrc(v) ? `<img src="${imgSrc(v)}" alt="" style="width:28px;height:28px;object-fit:contain;flex:none">` : ''}<button id="f-img">${imgSrc(v) ? 'Change' : 'Choose image'}</button></span>`
      : k === 'dir' ? `<label for="f-dir">toward</label><select id="f-dir" data-k="dir"><option value="1"${v > 0 ? ' selected' : ''}>+ (east / south)</option><option value="-1"${v < 0 ? ' selected' : ''}>− (west / north)</option></select>`
      : `<label for="f-${k}">${k}</label><input id="f-${k}" data-k="${k}" type="number" step="${/^a|sweep|rot/.test(k) ? 0.05 : 0.5}" value="${+(+v).toFixed(4)}">`; }).join('')
    + '<div class="row" style="grid-column:1/3"><button data-g="mx">Mirror copy ↔</button><button data-g="mz">Mirror copy ↕</button></div><button id="del" style="grid-column:1/3">Delete piece</button>';
  P.querySelectorAll('[data-k]').forEach((e) => (e.onchange = () => { const k = e.dataset.k, txt = /^(axis|mode|kind|key|solid|anim|effect|img)$/.test(k), v = k === 'color' ? parseInt(e.value.slice(1), 16) : txt ? e.value : +e.value; if (!txt && !isFinite(v)) return; push(); setv(items[i], k, v); edited(); }));
  P.querySelectorAll('[data-g]').forEach((b) => (b.onclick = () => group(b.dataset.g)));
  if (TRAPS.includes(it[0])) { const k = it[0], extra = document.createElement('div'); extra.className = 'row'; extra.style.gridColumn = '1/3';
    extra.innerHTML = (k === 'hatch' ? '<button id="swap">Make it a trapdoor</button>' : k === 'trapdoor' ? '<button id="swap">Make it a wall hatch</button>' : '') + `<button id="usedef" title="Remove every ${k} you placed and let the game place them">Use the game's ${k} spots</button>`; P.insertBefore(extra, $('del'));
    if ($('swap')) $('swap').onclick = () => { push(); const x = val(it, 'x'), z = val(it, 'z'); if (k === 'hatch') { const [a, b] = hatchN(it); items[i] = ['trapdoor', snap(x + a * 4), snap(z + b * 4)]; } else items[i] = wallSnap(['hatch', x, z]); edited(); }; // a hatch becomes a trapdoor 4 m in front of it; a trapdoor a hatch on the nearest wall
    $('usedef').onclick = () => { push(); items = items.filter((q) => q[0] !== k); setOwn(k, false); sel = new Set(); edited(); }; }
  $('del').onclick = del; if ($('f-img')) $('f-img').onclick = async () => { const id = await pickImage(); if (id) { push(); setv(items[i], 'img', id); edited(); libPanel(); } };
}
function del() { if (!sel.size) return; push(); items = items.filter((_, i) => !sel.has(i)); sel = new Set(); edited(); }
function hit(x, z) {
  for (let i = items.length - 1; i >= 0; i--) { const it = items[i], t = it[0]; if (!pickable(t)) continue;
    if (t === 'ring') { if (Math.abs(Math.hypot(x, z) - val(it, 'R')) < 0.6) return i; continue; }
    if (t === 'arcWall') { const ox = x - val(it, 'x'), oz = z - val(it, 'z'), d = Math.hypot(ox, oz), a = (Math.atan2(oz, ox) + Math.PI * 4) % (Math.PI * 2), a0 = val(it, 'a0'), a1 = val(it, 'a1'), inA = [a, a + Math.PI * 2, a - Math.PI * 2].some((u) => u >= a0 && u <= a1);
      if (Math.abs(d - val(it, 'R')) < val(it, 't') / 2 + 0.3 && inA) return i; continue; }
    const s = shape(it); if (s.boxes.some((b) => x >= b.x0 && x <= b.x1 && z >= b.z0 && z <= b.z1) || s.circles.some((c) => Math.hypot(x - c.x, z - c.z) <= c.r)) return i; }
  return -1;
}
function moveBy(it, dx, dz) { const t = it[0];
  if (t === 'plat' || t === 'stairs') { setv(it, 'x0', val(it, 'x0') + dx); setv(it, 'x1', val(it, 'x1') + dx); setv(it, 'z0', val(it, 'z0') + dz); setv(it, 'z1', val(it, 'z1') + dz); }
  else if (t !== 'ring') { setv(it, 'x', val(it, 'x') + dx); setv(it, 'z', val(it, 'z') + dz); if (t === 'hatch') wallSnap(it); } }
// one transform for turning and flipping: f maps a point about the pivot (px, pz); kind is 'r' (90° clockwise), 'fx' (mirror east-west) or 'fz' (mirror north-south)
function xform(it, kind, px, pz) {
  const t = it[0], f = (x, z) => (kind === 'r' ? [px - (z - pz), pz + (x - px)] : kind === 'fx' ? [2 * px - x, z] : [x, 2 * pz - z]), r6 = (v) => +v.toFixed(6);
  if (t === 'plat' || t === 'stairs') { const [a, b] = f(val(it, 'x0'), val(it, 'z0')), [c, d] = f(val(it, 'x1'), val(it, 'z1'));
    setv(it, 'x0', Math.min(a, c)); setv(it, 'x1', Math.max(a, c)); setv(it, 'z0', Math.min(b, d)); setv(it, 'z1', Math.max(b, d));
    if (t === 'stairs') { const ax = val(it, 'axis'), dir = val(it, 'dir'); // the way the stairs rise turns or flips with them: +x → +z → −x → −z
      if (kind === 'r') { if (ax === 'x') setv(it, 'axis', 'z'); else { setv(it, 'axis', 'x'); setv(it, 'dir', -dir); } } else if ((kind === 'fx') === (ax === 'x')) setv(it, 'dir', -dir); } return; }
  if (t === 'arcWall' || t === 'ring') { if (t === 'ring') return; const a0 = val(it, 'a0'), a1 = val(it, 'a1'), [cxn, czn] = f(val(it, 'x'), val(it, 'z')); setv(it, 'x', r6(cxn)); setv(it, 'z', r6(czn)); // a curved wall: its centre moves, its arc turns or flips
    const [n0, n1] = kind === 'r' ? [a0 + Math.PI / 2, a1 + Math.PI / 2] : kind === 'fx' ? [Math.PI - a1, Math.PI - a0] : [-a1, -a0]; setv(it, 'a0', r6(n0)); setv(it, 'a1', r6(n1)); return; }
  const [x, z] = f(val(it, 'x'), val(it, 'z')); setv(it, 'x', r6(x)); setv(it, 'z', r6(z)); if (t === 'hatch') wallSnap(it);
  if (t === 'wall' && val(it, 'angle')) { const a = val(it, 'angle'); setv(it, 'angle', r6(kind === 'r' ? a + Math.PI / 2 : kind === 'fx' ? Math.PI - a : -a)); } // an angled wall keeps its length and turns
  else if (t === 'wall' && kind === 'r') { const a = val(it, 'sx'); setv(it, 'sx', val(it, 'sz')); setv(it, 'sz', a); }
  if ((t === 'saw' || t === 'barricade' || t === 'popup') && kind === 'r') setv(it, 'axis', val(it, 'axis') === 'x' ? 'z' : 'x');
  if (t === 'spiral' && kind === 'r') setv(it, 'a0', r6(val(it, 'a0') + Math.PI / 2)); // a spiral keeps its winding when flipped (the game only winds one way)
  if (FIELDS[t].some((q) => q[0] === 'rot') && it[FIELDS[t].findIndex((q) => q[0] === 'rot') + 1] != null) { const a = val(it, 'rot'), [vx, vz] = f(px + Math.sin(a), pz + Math.cos(a)); setv(it, 'rot', r6(Math.atan2(vx - px, vz - pz))); } }
function bounds(list) { let x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9; for (const it of list) { const s = shape(it); for (const b of s.boxes) { x0 = Math.min(x0, b.x0); x1 = Math.max(x1, b.x1); z0 = Math.min(z0, b.z0); z1 = Math.max(z1, b.z1); }
  for (const c of s.circles) { x0 = Math.min(x0, c.x - c.r); x1 = Math.max(x1, c.x + c.r); z0 = Math.min(z0, c.z - c.r); z1 = Math.max(z1, c.z + c.r); } } return x0 > x1 ? null : { x0, x1, z0, z1 }; }
function centre(list) { let x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9; for (const it of list) { const s = shape(it); for (const b of s.boxes) { x0 = Math.min(x0, b.x0); x1 = Math.max(x1, b.x1); z0 = Math.min(z0, b.z0); z1 = Math.max(z1, b.z1); }
  for (const c of s.circles) { x0 = Math.min(x0, c.x - c.r); x1 = Math.max(x1, c.x + c.r); z0 = Math.min(z0, c.z - c.r); z1 = Math.max(z1, c.z + c.r); } } return x0 > x1 ? [0, 0] : [snap((x0 + x1) / 2), snap((z0 + z1) / 2)]; }
// group tools: flip or turn the selection about its own centre, mirror-copy it across the set's centre line, copy, delete
let clip = null; try { clip = JSON.parse(localStorage.getItem('killshow-editor-clip') || 'null'); } catch (e) {}
function group(g) {
  const idx = [...sel].sort((a, b) => a - b), list = idx.map((i) => items[i]); if (!list.length) return;
  if (g === 'c') { clip = JSON.parse(JSON.stringify(list)); try { localStorage.setItem('killshow-editor-clip', JSON.stringify(clip)); } catch (e) {} note(`Copied ${list.length} piece(s). Ctrl+V pastes them, in this set or another.`); return; }
  if (g === 'd') return del();
  push();
  if (g === 'mx' || g === 'mz') { const add = list.map((it) => { const c = JSON.parse(JSON.stringify(it)); xform(c, g === 'mx' ? 'fx' : 'fz', 0, 0); return c; }).filter((c, k) => JSON.stringify(c) !== JSON.stringify(list[k]) && !items.some((o) => JSON.stringify(o) === JSON.stringify(c))); // skip copies that land on themselves or on an identical piece
    sel = new Set(add.map((_, k) => items.length + k)); items.push(...add); }
  else { const [px, pz] = centre(list); for (const it of list) xform(it, g, px, pz); }
  edited();
}
function paste() { if (!clip || !clip.length) return; push(); const add = JSON.parse(JSON.stringify(clip)); sel = new Set(add.map((_, k) => items.length + k)); items.push(...add); edited(); note(`Pasted ${add.length} piece(s) where they were; drag to place.`); }
let noteT = 0; function note(m) { $('tip').textContent = m; noteT = performance.now() + 2500; }

// transform gizmo: round the selection a dashed frame, a move grip in the middle, a turn knob above it and, for one resizable piece,
// handles on its corners and edges (or its ends); a toolbar over it turns, flips, duplicates and deletes. Handles snap to 0.5 m (Shift: free).
const RESIZE = new Set(['plat', 'stairs', 'wall', 'crate', 'pillar']), FACING = (t) => FIELDS[t].some((f) => f[0] === 'rot'); let handles = [];
function gizmoBox() { const b = bounds([...sel].map((i) => items[i]).filter(Boolean)); if (!b) return null; const [a, c] = toS(b.x0, b.z0), [d, e] = toS(b.x1, b.z1); return { b, sx0: a, sz0: c, sx1: d, sz1: e, mx: (a + d) / 2, mz: (c + e) / 2 }; }
function drawGizmo() {
  handles = []; const G = sel.size && !(drag && drag.box) ? gizmoBox() : null, tb = $('gz'); if (!G) { tb.style.display = 'none'; return; }
  if (V3.on) { tb.style.display = 'flex'; tb.style.left = '10px'; tb.style.top = '10px'; return; } // in 3D the toolbar waits in the corner
  const { sx0, sz0, sx1, sz1, mx, mz } = G; cx.setLineDash([4, 3]); cx.strokeStyle = '#ffffffb0'; cx.lineWidth = 1; cx.strokeRect(sx0 - 4, sz0 - 4, sx1 - sx0 + 8, sz1 - sz0 + 8); cx.setLineDash([]);
  const knob = (k, x, z, shape, col) => { handles.push({ k, x, z }); cx.beginPath(); shape === 'c' ? cx.arc(x, z, 6, 0, Math.PI * 2) : cx.rect(x - 5, z - 5, 10, 10); cx.fillStyle = col; cx.fill(); cx.strokeStyle = '#000'; cx.lineWidth = 1.5; cx.stroke(); };
  cx.strokeStyle = '#ffffffb0'; cx.beginPath(); cx.moveTo(mx, sz0 - 4); cx.lineTo(mx, sz0 - 26); cx.stroke(); knob('rot', mx, sz0 - 30, 'c', '#60c0ff');
  knob('move', mx, mz, 'c', '#ffffff'); cx.strokeStyle = '#000'; cx.lineWidth = 1.5; cx.beginPath(); cx.moveTo(mx - 3, mz); cx.lineTo(mx + 3, mz); cx.moveTo(mx, mz - 3); cx.lineTo(mx, mz + 3); cx.stroke();
  const i = one(), it = items[i]; if (it) { const t = it[0];
    if (t === 'wall' && val(it, 'angle')) { const a = val(it, 'angle'), hl = val(it, 'sx') / 2; for (const e of [-1, 1]) { const [p, q] = toS(val(it, 'x') + Math.cos(a) * hl * e, val(it, 'z') + Math.sin(a) * hl * e); knob('wend' + e, p, q, 's', '#ffd040'); } }
    else if (t === 'arcWall') { const ox = val(it, 'x'), oz = val(it, 'z'), R = val(it, 'R'), am = (val(it, 'a0') + val(it, 'a1')) / 2; for (const [k, a] of [['arc0', val(it, 'a0')], ['arc1', val(it, 'a1')], ['arcR', am]]) { const [p, q] = toS(ox + Math.cos(a) * R, oz + Math.sin(a) * R); knob(k, p, q, k === 'arcR' ? 'c' : 's', '#ffd040'); } }
    else if (RESIZE.has(t)) for (const [hx, hz] of [[0, 0], [1, 0], [0, 1], [1, 1], [0.5, 0], [0.5, 1], [0, 0.5], [1, 0.5]]) { if ((t === 'crate' || t === 'pillar') && (hx === 0.5 || hz === 0.5)) continue;
      knob('r' + hx + ',' + hz, sx0 + (sx1 - sx0) * hx, sz0 + (sz1 - sz0) * hz, 's', '#ffd040'); }
    if (t === 'saw') { const ax = val(it, 'axis') !== 'z'; for (const e of [-1, 1]) { const [a, b] = toS(val(it, 'x') + (ax ? e * val(it, 'L') / 2 : 0), val(it, 'z') + (ax ? 0 : e * val(it, 'L') / 2)); knob('saw' + e, a, b, 's', '#ffd040'); } }
    if (t === 'sweeper') { const [a, b] = toS(val(it, 'x') + val(it, 'len') + 0.8, val(it, 'z')); knob('len', a, b, 's', '#ffd040'); }
    if (t === 'spiral') { const [a, b] = toS(val(it, 'x') + val(it, 'r2'), val(it, 'z')); knob('r2', a, b, 's', '#ffd040'); } }
  const r = cv.getBoundingClientRect(); tb.style.display = 'flex'; tb.style.left = Math.max(4, Math.min(r.width - tb.offsetWidth - 4, mx - tb.offsetWidth / 2)) + 'px'; const mb = $('mapbar').getBoundingClientRect(), left = parseFloat(tb.style.left), hits = sz0 - 72 < mb.bottom - r.top + 4 && left + tb.offsetWidth > mb.left - r.left && left < mb.right - r.left;
  tb.style.top = (hits ? Math.min(r.height - 40, sz1 + 14) : Math.max(4, sz0 - 72)) + 'px'; // above the selection, or below it if that would hit the map toolbar
}
function gizmoDown(e, x, z) {
  const h = handles.find((q) => Math.hypot(q.x - e.offsetX, q.z - e.offsetY) < 9); if (!h) return false;
  const G = gizmoBox(), b = G.b; drag = { handle: h.k, x, z, b, cx: (b.x0 + b.x1) / 2, cz: (b.z0 + b.z1) / 2, orig: [...sel].map((k) => [k, JSON.stringify(items[k])]), before: JSON.stringify(items), moved: false }; return true;
}
function gizmoMove(d, x, z, free) {
  if (!d.moved) { push(d.before); d.moved = true; } const fresh = () => d.orig.map(([k, o]) => { items[k] = JSON.parse(o); return items[k]; });
  if (d.handle === 'move') { const dx = snap(x - d.x, free), dz = snap(z - d.z, free); for (const it of fresh()) moveBy(it, dx, dz); }
  else if (d.handle === 'rot') { const list = fresh(), a = Math.atan2(z - d.cz, x - d.cx), a0 = Math.atan2(d.z - d.cz, d.x - d.cx);
    if (list.length === 1 && list[0][0] === 'wall') { let r = Math.atan2(z - d.cz, x - d.cx) + Math.PI / 2; if (!free) r = Math.round(r / (Math.PI / 12)) * Math.PI / 12; r = +(((r % (2 * Math.PI)) + 3 * Math.PI) % (2 * Math.PI) - Math.PI).toFixed(4); // a wall turns freely to any angle (15° steps)
      if (Math.abs(r) < 1e-3 || Math.abs(Math.abs(r) - Math.PI) < 1e-3) r = 0; setv(list[0], 'angle', r); }
    else if (list.length === 1 && FACING(list[0][0])) { let r = Math.atan2(x - d.cx, z - d.cz); if (!free) r = Math.round(r / (Math.PI / 12)) * Math.PI / 12; setv(list[0], 'rot', +r.toFixed(4)); } // a facing piece turns freely toward the cursor (15° steps)
    else { const n = ((Math.round((a - a0) / (Math.PI / 2)) % 4) + 4) % 4, px = snap(d.cx), pz = snap(d.cz); for (let k = 0; k < n; k++) for (const it of list) xform(it, 'r', px, pz); } } // boxes turn in quarter-turns
  else { const it = fresh()[0], t = it[0], sn = (v) => snap(v, free);
    if (d.handle.startsWith('r') && RESIZE.has(t)) { const [hx, hz] = d.handle.slice(1).split(',').map(Number), b = Object.assign({}, d.b);
      if (hx === 0) b.x0 = Math.min(sn(x), b.x1 - 0.5); if (hx === 1) b.x1 = Math.max(sn(x), b.x0 + 0.5); if (hz === 0) b.z0 = Math.min(sn(z), b.z1 - 0.5); if (hz === 1) b.z1 = Math.max(sn(z), b.z0 + 0.5);
      if (t === 'plat' || t === 'stairs') { setv(it, 'x0', b.x0); setv(it, 'x1', b.x1); setv(it, 'z0', b.z0); setv(it, 'z1', b.z1); }
      else if (t === 'wall') { setv(it, 'x', (b.x0 + b.x1) / 2); setv(it, 'z', (b.z0 + b.z1) / 2); setv(it, 'sx', b.x1 - b.x0); setv(it, 'sz', b.z1 - b.z0); }
      else { const w = Math.max(b.x1 - b.x0, b.z1 - b.z0), fx = hx === 0 ? d.b.x1 : d.b.x0, fz = hz === 0 ? d.b.z1 : d.b.z0; // crates and pillars stay square, from the opposite corner
        setv(it, 'w', w); setv(it, 'x', fx + (hx === 0 ? -w / 2 : w / 2)); setv(it, 'z', fz + (hz === 0 ? -w / 2 : w / 2)); } }
    else if (d.handle.startsWith('saw')) { const e = +d.handle.slice(3), ax = val(it, 'axis') !== 'z', c = ax ? val(it, 'x') : val(it, 'z'), far = c - e * val(it, 'L') / 2, near = sn(ax ? x : z), L = Math.max(2, Math.abs(near - far));
      setv(it, ax ? 'x' : 'z', (near + far) / 2); setv(it, 'L', L); }
    else if (d.handle.startsWith('wend')) { const e = +d.handle.slice(4), a = val(it, 'angle'), hl = val(it, 'sx') / 2, fx = val(it, 'x') - Math.cos(a) * hl * e, fz = val(it, 'z') - Math.sin(a) * hl * e, nx = sn(x), nz = sn(z), L2 = Math.max(0.5, Math.hypot(nx - fx, nz - fz));
      if (L2 > 0.5) { setv(it, 'sx', +L2.toFixed(3)); setv(it, 'x', +((nx + fx) / 2).toFixed(3)); setv(it, 'z', +((nz + fz) / 2).toFixed(3)); let na = Math.atan2((nz - fz) * e, (nx - fx) * e); if (Math.abs(na) < 1e-3) na = 1e-3; setv(it, 'angle', +na.toFixed(4)); } } // drag an end: the other end stays put
    else if (d.handle === 'arcR') setv(it, 'R', Math.max(1, sn(Math.hypot(x - val(it, 'x'), z - val(it, 'z')))));
    else if (d.handle === 'arc0' || d.handle === 'arc1') { const T2 = Math.PI * 2; let g = Math.atan2(z - val(it, 'z'), x - val(it, 'x')); if (!free) g = Math.round(g / (Math.PI / 12)) * Math.PI / 12; const a0 = val(it, 'a0'), a1 = val(it, 'a1'); // the arc's ends, 15° steps
      if (d.handle === 'arc0') setv(it, 'a0', +(a1 - ((((a1 - g) % T2) + T2) % T2 || T2)).toFixed(6)); else setv(it, 'a1', +(a0 + ((((g - a0) % T2) + T2) % T2 || T2)).toFixed(6)); }
    else if (d.handle === 'len') setv(it, 'len', Math.max(2, sn(Math.hypot(x - val(it, 'x'), z - val(it, 'z')) - 0.8)));
    else if (d.handle === 'r2') setv(it, 'r2', Math.max(val(it, 'r1') + 0.5, sn(Math.hypot(x - val(it, 'x'), z - val(it, 'z'))))); }
  check(); panel(); draw();
}
function turn(n) { if (!sel.size) return; push(); if (sel.size === 1) { for (let k = 0; k < n; k++) rotate(items[one()]); } else { const list = [...sel].map((i) => items[i]), [px, pz] = centre(list); for (let k = 0; k < n; k++) for (const it of list) xform(it, 'r', px, pz); } edited(); }
function dup() { if (!sel.size) return; push(); const add = [...sel].map((i) => { const c = JSON.parse(JSON.stringify(items[i])); moveBy(c, 2, 2); return c; }); sel = new Set(add.map((_, j) => items.length + j)); items.push(...add); edited(); }
$('gz').innerHTML = [['ccw', '⟲', 'Turn left 90° (Shift+R)'], ['cw', '⟳', 'Turn right 90° (R)'], ['fx', '⇋', 'Flip left–right'], ['fz', '⇵', 'Flip top–bottom'], ['dup', '⧉', 'Duplicate (D)'], ['del', '✕', 'Delete (Del)']].map(([k, g, t]) => `<button data-z="${k}" title="${t}" aria-label="${t}">${g}</button>`).join('');
$('gz').querySelectorAll('button').forEach((b) => (b.onclick = () => { const k = b.dataset.z; if (k === 'cw') turn(1); else if (k === 'ccw') turn(3); else if (k === 'dup') dup(); else if (k === 'del') del(); else { if (sel.size === 1) { push(); const it = items[one()], [px, pz] = centre([it]); xform(it, k, px, pz); edited(); } else group(k); } }));

// prefabs: a selection saved under a name (in this browser) and stamped anywhere, centred on the view
let PREFABS = lsGet('killshow-prefabs') || {};
function prefabPanel() { const names = Object.keys(PREFABS).sort(); $('prefabs').innerHTML = names.length ? names.map((n) => `<span class="row" style="flex-wrap:nowrap"><button data-pf="${encodeURIComponent(n)}" title="Stamp it in the middle of the view">${n.replace(/[<"]/g, '')} <span class="help">(${PREFABS[n].length})</span></button><button data-pfx="${encodeURIComponent(n)}" title="Delete this prefab" aria-label="Delete prefab ${n.replace(/[<"]/g, '')}" style="flex:none">✕</button></span>`).join('') : '<span class="help">None yet: select some pieces and save them.</span>';
  $('prefabs').querySelectorAll('[data-pf]').forEach((b) => (b.onclick = () => { const add = JSON.parse(JSON.stringify(PREFABS[decodeURIComponent(b.dataset.pf)])); push(); for (const it of add) moveBy(it, snap(view.ox), snap(view.oz)); sel = new Set(add.map((_, k) => items.length + k)); items.push(...add); edited(); }));
  $('prefabs').querySelectorAll('[data-pfx]').forEach((b) => (b.onclick = async () => { const n = decodeURIComponent(b.dataset.pfx); if (!(await ask(`Delete the prefab "${n}"?`, undefined, 'Delete'))) return; delete PREFABS[n]; lsSet('killshow-prefabs', PREFABS); prefabPanel(); })); }
$('pfsave').onclick = async () => { const list = [...sel].map((i) => items[i]).filter((it) => it[0] !== 'hatch'); if (!list.length) return note('Select some pieces first.');
  const n = ((await ask('Name for this prefab:', 'my prefab', 'Save')) || '').trim().slice(0, 40); if (!n) return; const [cx0, cz0] = centre(list), copy = JSON.parse(JSON.stringify(list)); for (const it of copy) moveBy(it, -cx0, -cz0);
  PREFABS[n] = copy; if (!lsSet('killshow-prefabs', PREFABS)) return note('Not saved: browser storage is full.'); prefabPanel(); note(`Saved "${n}" (${copy.length} pieces).`); };
// scatter brush: each click (or drag step) drops a few decoration pieces at random inside the brush, turned and sized at random; Shift-click clears that kind inside it
const SC = { on: false, at: null, last: null };
function scatterOptions() { const keys = Object.keys(window.MODEL_DIMS || {}).sort(); $('scKind').innerHTML = '<optgroup label="Models (decoration)">' + keys.map((k) => `<option value="model:${k}">${k}</option>`).join('') + '</optgroup><optgroup label="Floor decals">' + Object.keys(DECAL_GEN).map((g) => `<option value="decal:gen:${g}">${g}</option>`).join('') + '</optgroup>'; }
function scatterAt(x, z, erase) { const [kind, ...rest] = $('scKind').value.split(':'), key = rest.join(':'), R0 = Math.max(0.5, +$('scR').value || 3), n = Math.max(1, Math.min(20, +$('scN').value || 3)), size = Math.max(0.1, +$('scH').value || 1);
  const match = (it) => (kind === 'model' ? it[0] === 'model' && val(it, 'key') === key : it[0] === 'decal' && val(it, 'img') === key) && Math.hypot(val(it, 'x') - x, val(it, 'z') - z) <= R0;
  if (erase) { const before = items.length; items = items.filter((it) => !match(it)); if (items.length !== before) sel = new Set(); return; }
  for (let k = 0; k < n; k++) { const a = Math.random() * 6.283, d = Math.sqrt(Math.random()) * R0, px = +(x + Math.cos(a) * d).toFixed(2), pz = +(z + Math.sin(a) * d).toFixed(2), sz = +(size * (0.75 + Math.random() * 0.5)).toFixed(2), rot = +(Math.random() * 6.283).toFixed(3);
    items.push(kind === 'model' ? ['model', px, pz, key, sz, rot, 'none', 0] : ['decal', px, pz, sz * 2, rot, key, 0.85]); } }
$('scOn').onclick = () => { SC.on = !SC.on; $('scOn').classList.toggle('on', SC.on); $('scOn').textContent = SC.on ? 'Scatter brush: ON (click the map)' : 'Scatter brush: off'; cv.style.cursor = SC.on ? 'copy' : ''; draw(); };

// mouse: left picks and drags (on empty floor it draws a selection box), Shift adds to the selection, right drags the view, wheel zooms
const snap = (v, free) => (free || !SNAP ? +v.toFixed(2) : Math.round(v / SNAP) * SNAP);
cv.addEventListener('contextmenu', (e) => e.preventDefault());
cv.addEventListener('pointerdown', (e) => { cv.setPointerCapture(e.pointerId); const [x, z] = toW(e.offsetX, e.offsetY);
  if (e.button === 2 || e.button === 1 || panMode || spaceDown) { drag = { pan: true, px: e.offsetX, pz: e.offsetY, ox: view.ox, oz: view.oz }; return; }
  if (SC.on && e.button === 0) { push(); scatterAt(x, z, e.shiftKey); SC.last = [x, z]; drag = { scatter: true, erase: e.shiftKey }; edited(); return; } // the scatter brush paints instead of picking
  if (testPick && e.button === 0) { testPick = false; save(); location.href = `index.html?set=${encodeURIComponent(L.name)}&at=${snap(x)},${snap(z)}&wave=${$('testwave').value}`; return; } // test from here
  if (gizmoDown(e, x, z)) return;
  const i = hit(x, z);
  if (i < 0 && shown('__default')) { const D = defaults(); for (const k of TRAPS) { if (isOwn(k) || !pickable(k)) continue; const j = D[k].findIndex((g) => { const sh = k === 'hatch' ? { boxes: [hatchN(g)[1] ? { x0: g[1] - 1.1, x1: g[1] + 1.1, z0: g[2] - 0.6, z1: g[2] + 0.6 } : { x0: g[1] - 0.6, x1: g[1] + 0.6, z0: g[2] - 1.1, z1: g[2] + 1.1 }], circles: [] } : shape(g);
      return sh.boxes.some((b) => x >= b.x0 && x <= b.x1 && z >= b.z0 && z <= b.z1) || sh.circles.some((c) => Math.hypot(x - c.x, z - c.z) <= c.r); });
    if (j >= 0) { adopt(k, j); note(`The game's ${k} spots are now pieces you can move, change or delete.`); const n = [...sel][0]; drag = { x, z, orig: [[n, JSON.stringify(items[n])]], before: JSON.stringify(items), moved: false }; return; } } } // a dashed default: take that kind over, select the one clicked
  if (i < 0) { if (!e.shiftKey) sel = new Set(); drag = { box: true, x, z, x2: x, z2: z, add: e.shiftKey }; panel(); draw(); return; }
  if (e.shiftKey) { sel.has(i) ? sel.delete(i) : sel.add(i); panel(); draw(); return; }
  if (!sel.has(i)) sel = new Set([i]); panel(); draw();
  drag = { x, z, orig: [...sel].map((k) => [k, JSON.stringify(items[k])]), before: JSON.stringify(items), moved: false }; });
cv.addEventListener('pointermove', (e) => { const [x, z] = toW(e.offsetX, e.offsetY); SC.at = [x, z]; if (SC.on) draw(); if (drag && drag.scatter) { const st = Math.max(1, (+$('scR').value || 3) * 0.8); if (Math.hypot(x - SC.last[0], z - SC.last[1]) > st) { scatterAt(x, z, drag.erase); SC.last = [x, z]; check(); draw(); } return; } if (performance.now() > noteT) $('tip').textContent = `x ${x.toFixed(1)}  z ${z.toFixed(1)}`;
  if (!drag) return; if (drag.pan) { view.ox = drag.ox - (e.offsetX - drag.px) / view.s; view.oz = drag.oz - (e.offsetY - drag.pz) / view.s; draw(); return; }
  if (drag.box) { drag.x2 = x; drag.z2 = z; draw(); return; }
  if (drag.handle) { gizmoMove(drag, x, z, e.shiftKey); return; }
  const dx = snap(x - drag.x, e.shiftKey), dz = snap(z - drag.z, e.shiftKey); if (!drag.moved && !dx && !dz) return;
  if (!drag.moved) { push(drag.before); drag.moved = true; }
  for (const [k, o] of drag.orig) { const it = JSON.parse(o); moveBy(it, dx, dz); items[k] = it; } check(); draw(); });
cv.addEventListener('pointerup', () => {
  if (drag && drag.scatter) { drag = null; edited(); return; }
  if (drag && drag.handle) { if (drag.moved) edited(); drag = null; return; }
  if (drag && drag.box) { const b = { x0: Math.min(drag.x, drag.x2), x1: Math.max(drag.x, drag.x2), z0: Math.min(drag.z, drag.z2), z1: Math.max(drag.z, drag.z2) };
    if (b.x1 - b.x0 > 0.2 || b.z1 - b.z0 > 0.2) items.forEach((it, i) => { if (pickable(it[0]) && touch(shape(it), { boxes: [b], circles: [] })) sel.add(i); }); drag = null; panel(); draw(); return; }
  if (drag && drag.moved) edited(); drag = null; });
cv.addEventListener('wheel', (e) => { e.preventDefault(); const [x, z] = toW(e.offsetX, e.offsetY); view.s = Math.max(2, Math.min(80, view.s * (e.deltaY < 0 ? 1.15 : 1 / 1.15)));
  const [x2, z2] = toW(e.offsetX, e.offsetY); view.ox += x - x2; view.oz += z - z2; draw(); }, { passive: false });
let panMode = false, spaceDown = false; // map panning: the Pan button, or hold Space and drag (right or middle drag always pans)
addEventListener('keyup', (e) => { if (e.code === 'Space') { spaceDown = false; cv.style.cursor = panMode ? 'grab' : ''; } });
function zoomBy(f) { view.s = Math.max(2, Math.min(80, view.s * f)); draw(); }
addEventListener('keydown', (e) => { if (!$('helpdlg').hidden) { if (e.key === 'Escape') $('helpdlg').hidden = true; return; } if (/INPUT|SELECT/.test(document.activeElement.tagName) || !$('dlg').hidden || !$('pick').hidden || (V3.on && V3.eye)) return;
  if (e.code === 'Space' && !V3.on) { e.preventDefault(); spaceDown = true; cv.style.cursor = 'grab'; return; } const k = e.key.toLowerCase(), mod = e.ctrlKey || e.metaKey;
  if (mod && (k === 'y' || (k === 'z' && e.shiftKey))) { e.preventDefault(); doRedo(); return; }
  if (mod && k === 'z') { e.preventDefault(); doUndo(); return; }
  if (mod && k === 'a') { e.preventDefault(); sel = new Set(items.map((_, i) => i).filter((i) => pickable(items[i][0]))); panel(); draw(); return; }
  if (mod && k === 'v') { e.preventDefault(); paste(); return; }
  if (k === 'escape') { sel = new Set(); panel(); draw(); return; }
  if (!sel.size) { if (k.startsWith('arrow') && !V3.on) { e.preventDefault(); const st = 40 / view.s; view.ox += k === 'arrowleft' ? -st : k === 'arrowright' ? st : 0; view.oz += k === 'arrowup' ? -st : k === 'arrowdown' ? st : 0; draw(); } return; } // nothing selected: arrows pan the map
  if (mod && k === 'c') { e.preventDefault(); group('c'); return; }
  if (k === 'delete' || k === 'backspace') { e.preventDefault(); del(); }
  else if (k === 'r') turn(e.shiftKey ? 3 : 1);
  else if (k === 'd') dup();
  else if (k.startsWith('arrow')) { e.preventDefault(); push(); for (const i of sel) moveBy(items[i], k === 'arrowleft' ? -(SNAP || 0.1) : k === 'arrowright' ? (SNAP || 0.1) : 0, k === 'arrowup' ? -(SNAP || 0.1) : k === 'arrowdown' ? (SNAP || 0.1) : 0); edited(); } });
function doRedo() { if (!redo.length) return; undo.push(JSON.stringify(items)); items = JSON.parse(redo.pop()); sel = new Set([...sel].filter((i) => i < items.length)); edited(); }
function doUndo() { if (!undo.length) return; redo.push(JSON.stringify(items)); items = JSON.parse(undo.pop()); sel = new Set([...sel].filter((i) => i < items.length)); edited(); }
function rotate(it) { const t = it[0];
  if (t === 'plat' || t === 'stairs') { const mx = (val(it, 'x0') + val(it, 'x1')) / 2, mz = (val(it, 'z0') + val(it, 'z1')) / 2, hw = (val(it, 'x1') - val(it, 'x0')) / 2, hd = (val(it, 'z1') - val(it, 'z0')) / 2;
    setv(it, 'x0', mx - hd); setv(it, 'x1', mx + hd); setv(it, 'z0', mz - hw); setv(it, 'z1', mz + hw);
    if (t === 'stairs') { const ax = val(it, 'axis'), d = val(it, 'dir'); if (ax === 'x') setv(it, 'axis', 'z'); else { setv(it, 'axis', 'x'); setv(it, 'dir', -d); } } } // 90° clockwise: +x → +z → −x → −z
  else if (t === 'wall' && val(it, 'angle')) setv(it, 'angle', +(val(it, 'angle') + Math.PI / 2).toFixed(6));
  else if (t === 'wall') { const a = val(it, 'sx'); setv(it, 'sx', val(it, 'sz')); setv(it, 'sz', a); }
  else if (t === 'arcWall') { setv(it, 'a0', +(val(it, 'a0') + Math.PI / 2).toFixed(6)); setv(it, 'a1', +(val(it, 'a1') + Math.PI / 2).toFixed(6)); }
  else if (t === 'saw' || t === 'barricade' || t === 'popup') setv(it, 'axis', val(it, 'axis') === 'x' ? 'z' : 'x');
  else if (FIELDS[t].some((f) => f[0] === 'rot')) setv(it, 'rot', +((val(it, 'rot') + Math.PI / 2) % (Math.PI * 2)).toFixed(4));
  else if (t === 'spiral') setv(it, 'a0', +(val(it, 'a0') + Math.PI / 2).toFixed(6)); }
addEventListener('resize', draw);

// file: write a whole assets/levels.js with every set's saved edits, laid out like the original
const HEAD = "// The nine sets as data, in run order: size, look and a list of pieces placed relative to the set centre (x east, z south, metres).\n// Pieces: ['crate', x, z, w?, h?]  ['plat', x0, x1, z0, z1, h, mat?]  ['stairs', x0, x1, z0, z1, h, axis, dir]  ['pillar', x, z, w?, h?]\n//   ['wall', x, z, sx, sz, h?, angle?] (an angle turns it: sx is then its length, sz its thickness)  ['arcWall', R, a0, a1, h?, t?, x?, z?] (round its own centre)  ['spiral', x, z, r1, r2, H, a0, sweep]  ['ring', R, y, h]   (null = the default; '@stairMat' = stair material)\n// Traps and props (each kind replaces the game's default spots once a set lists one): ['saw', x, z, axis, length?, speed?, damage?]  ['vent', x, z, cycle?, damage?]\n//   ['press', x, z, cycle?, damage?]  ['sweeper', x, z, armLength?, spin?, damage?]   (a blank tuning value is the game's, src/config.js traps)\n//   ['pylon', x, z, rot?]  ['hatch', x, z] (enemy door, snapped to the nearest outer wall)  ['trapdoor', x, z]  ['mortar', x, z, rot?]  ['speaker', x, z, rot?]   (rot null = faces the centre)\n// 3D set pieces: ['model', x, z, key, h, rot, solid, y, wide?] (key from assets/models.js, h m tall, bottom y m up, wide m across if set; solid 'block' | 'round' | 'plat' | 'none',\n//   or 'shell': a whole-arena model with doorways cut at the set's doors, its mesh stopping shots and a height map of it for walking)\n// Detail (decoration, no collision): ['light', x, z, y, colour, power, range, flicker]  ['decal', x, z, size, rot, image, opacity] (image: a library id or a built-in 'gen:blood' etc.)\n//   ['fx', x, z, y, 'steam'|'smoke'|'fire'|'sparks', rate]   models also take [..., anim 'spin'|'bob'|'swing'|'sway', speed] after wide\n// Cover props: ['barrel', x, z]  ['barricade', x, z, axis]  ['camera', x, z, rot?]  ['popup', x, z, axis, 'shuffle'|'up'] (rises with the waves; replaces the default four)\n//   ['pickup', x, z, 'health'|'ammo'|'gun'] (health and ammo restocked as the set starts; a gun spot holds the set's hidden gun)\n//   ['image', x, z, w, h, rot?, imageId, y] (a flat standing picture from the editor's image library; the LEVEL_IMAGES list below carries the ones these sets use)\n// \"test\" keeps a set out of normal runs (play it by name: ?set=NAME); \"stage\": false leaves out the centre stage; \"boss\": \"chopper\" brings Big Chopper (src/chopperfight.js).\n// \"own\" lists the kinds above a set decides itself even with none placed (so removing every hatch means no hatches). A set may also carry \"trap\" (always that trap, or \"none\"), \"ban\" (traps it is never dealt), \"waves\", \"count\" (enemies \u00d7), \"champ\" (champion's wave, 0 = none),\n//   \"mix\" (its own enemy weights), \"skin\" (surface images: { floor, wall, plat: { img, m } }), \"corners\" ({ style: 'cut' | 'round', size } walls across the room's corners), and a mood: \"bright\" (light \u00d7), \"fog\" and \"spot\" (colours), \"fogFar\" (m), \"dark\" (dims the fill light).\n// Built by buildSet() in src/scene.js; checked by tools/levels-check.cjs; drawn from above by tools/levels-map.cjs. Edit in the in-game level editor or by hand.\n";
// set options: size, look and colour, and which trap the set gets (random / a fixed one / none) or never gets
const HZ_NAMES = { saw: 'saw lanes', flame: 'flame vents', crusher: 'presses', sweeper: 'sweeper', shock: 'shock floor' }, TEXES = [...new Set((window.LEVELS || []).map((l) => l.tex))];
// surface images: shrunk to at most 512 px and stored as JPEG in the set (props.skin), so they travel with saves, set files and Export
const SURF = { floor: 'floor', wall: 'walls', plat: 'platforms & stairs' }, SURF_M = { floor: 4, wall: 4, plat: 2 };
// the image library: every imported picture once, by id, shared by all sets ('killshow-images'); an exported levels.js carries the ones its sets use (window.LEVEL_IMAGES)
let LIB = lsGet('killshow-images') || {}; const FILE_IMG = window.LEVEL_IMAGES || {}, THUMB = {};
const imgSrc = (id) => (LIB[id] || FILE_IMG[id] || {}).src, skinSrc = (S) => S && (S.src || imgSrc(S.img));
const DIMG = {}; function decalImg(id) { const src = decalSrc(id) || imgSrc(id); if (!src) return null; if (!DIMG[id]) { DIMG[id] = new Image(); DIMG[id].onload = () => draw(); DIMG[id].src = src; } return DIMG[id].complete ? DIMG[id] : null; } // a decal's picture for the map
function thumb(id) { const src = imgSrc(id); if (!src) return null; if (!THUMB[id]) { THUMB[id] = new Image(); THUMB[id].onload = () => draw(); THUMB[id].src = src; } return THUMB[id].complete ? THUMB[id] : null; }
function addImage(src, name) { const id = 'i' + Date.now().toString(36) + (Math.random() * 1e6 | 0).toString(36); LIB[id] = { src, name: String(name || 'image').slice(0, 40) };
  if (!lsSet('killshow-images', LIB)) { delete LIB[id]; note('Not saved: this browser\'s storage is full. Delete unused images from the library.'); return null; } libPanel(); return id; }
function usedIds(sets) { const ids = new Set(); for (const [p, its] of sets) { for (const S of Object.values((p && p.skin) || {})) if (S && S.img) ids.add(S.img); for (const it of its || []) if (it[0] === 'image' && it[6]) ids.add(it[6]); } return ids; }
const allSets = () => levels.map((l) => { const d = l === base ? { items, props } : draftObj(l.name) || {}; return [Object.assign({}, l, d.props || {}), d.items || l.items]; });
function importFiles(files) { return Promise.all([...files].map(async (f) => { const src = await shrink(f); return src ? addImage(src, f.name.replace(/\.[^.]+$/, '')) : null; })); }
function libPanel() { const all = Object.assign({}, FILE_IMG, LIB), used = usedIds(allSets());
  $('lib').innerHTML = Object.keys(all).length ? Object.entries(all).map(([id, v]) => `<figure><img src="${v.src}" alt="${(v.name || '').replace(/"/g, '')}" title="${(v.name || '').replace(/"/g, '')}">${LIB[id] && !used.has(id) ? `<button data-rm="${id}" title="Remove from the library" aria-label="Remove ${(v.name || '').replace(/"/g, '')}">✕</button>` : ''}</figure>`).join('') : '<span class="help">No images yet.</span>';
  $('lib').querySelectorAll('[data-rm]').forEach((b) => (b.onclick = () => { delete LIB[b.dataset.rm]; lsSet('killshow-images', LIB); libPanel(); })); }
// pick an image from the library (or import a new one): resolves to its id, or null
function pickImage() { return new Promise((res) => { const D = $('pick'), all = Object.assign({}, FILE_IMG, LIB), end = (v) => { D.hidden = true; res(v); };
  $('pickGrid').innerHTML = Object.entries(all).map(([id, v]) => `<button data-id="${id}" title="${(v.name || '').replace(/"/g, '')}"><img src="${v.src}" alt="${(v.name || '').replace(/"/g, '')}"></button>`).join('') || '<span class="help">The library is empty: import an image.</span>';
  $('pickGrid').querySelectorAll('[data-id]').forEach((b) => (b.onclick = () => end(b.dataset.id)));
  $('pickNew').onclick = () => { const f = $('libfile'); f.multiple = false; f.onchange = async () => { const ids = await importFiles(f.files); f.value = ''; end(ids[0] || null); }; f.click(); };
  $('pickNo').onclick = () => end(null); D.onkeydown = (e) => { if (e.key === 'Escape') end(null); e.stopPropagation(); }; D.hidden = false; $('pickNo').focus(); }); }
$('libadd').onclick = () => { const f = $('libfile'); f.multiple = true; f.onchange = async () => { await importFiles(f.files); f.value = ''; }; f.click(); };
function shrink(file) { return new Promise((res) => { const u = URL.createObjectURL(file), im = new Image(); im.onload = () => { const k = Math.min(1, 512 / Math.max(im.width, im.height)), c = document.createElement('canvas');
  c.width = Math.max(1, Math.round(im.width * k)); c.height = Math.max(1, Math.round(im.height * k)); c.getContext('2d').drawImage(im, 0, 0, c.width, c.height); URL.revokeObjectURL(u); res(/png|gif|webp/.test(file.type) ? c.toDataURL('image/png') : c.toDataURL('image/jpeg', 0.85)); }; // PNGs keep their transparency for cut-outs
  im.onerror = () => { URL.revokeObjectURL(u); res(null); }; im.src = u; }); }
function setPanel() {
  const P = $('setp'), ban = L.ban || [], custom = customs.some((c) => c.name === base.name);
  P.innerHTML = `<label for="s-w">width m</label><input id="s-w" type="number" min="20" max="100" step="2" value="${L.hx * 2}"><label for="s-d">depth m</label><input id="s-d" type="number" min="20" max="100" step="2" value="${L.hz * 2}">`
    + `<label for="s-tex">look</label><select id="s-tex">${TEXES.map((t) => `<option${t === L.tex ? ' selected' : ''}>${t}</option>`).join('')}</select>`
    + `<b style="grid-column:1/3;margin-top:6px">Surfaces</b>` + Object.entries(SURF).map(([k, n]) => { const S = (L.skin || {})[k];
      return `<span>${n}</span><span class="row" style="align-items:center">${S ? `<img src="${skinSrc(S)}" alt="" style="width:28px;height:28px;object-fit:cover;border-radius:3px;flex:none"><input data-skm="${k}" type="number" min="0.5" max="40" step="0.5" value="${S.m || 4}" title="metres per tile" aria-label="${n} metres per tile" style="width:56px;flex:none"><button data-skx="${k}" title="Back to the set's look">✕</button>` : ''}<button data-sk="${k}">${S ? 'Change' : 'Choose image'}</button></span>`; }).join('')
    + `<label for="s-corner">corners</label><span class="row"><select id="s-corner">${['square', 'cut', 'round'].map((o) => `<option value="${o}"${((L.corners || {}).style || 'square') === o ? ' selected' : ''}>${{ square: 'square', cut: 'cut (diagonal)', round: 'round' }[o]}</option>`).join('')}</select><input id="s-csize" type="number" min="2" max="40" step="1" value="${(L.corners || {}).size || 8}" title="corner size, m" aria-label="corner size in metres" style="width:60px;flex:none"></span>`
    + `<label for="s-col">light</label><input id="s-col" type="color" value="#${(L.col >>> 0).toString(16).padStart(6, '0')}">`
    + `<label for="s-trap">trap</label><select id="s-trap"><option value="">random</option><option value="none"${L.trap === 'none' ? ' selected' : ''}>none</option>${Object.entries(HZ_NAMES).map(([k, n]) => `<option value="${k}"${L.trap === k ? ' selected' : ''}>always ${n}</option>`).join('')}</select>`
    + (L.trap ? '' : `<span class="help">never</span><span>${Object.entries(HZ_NAMES).map(([k, n]) => `<label style="display:block"><input type="checkbox" data-ban="${k}"${ban.includes(k) ? ' checked' : ''}> ${n}</label>`).join('')}</span>`);
  const MIX = ['grunt', 'gunner', 'crawler', 'bloater', 'riot', 'bomber', 'ginger', 'chef', 'butcher'], mix = L.mix, op = (v, o) => o.map(([a, t]) => `<option value="${a}"${String(v ?? '') === String(a) ? ' selected' : ''}>${t}</option>`).join('');
  P.innerHTML += `<b style="grid-column:1/3;margin-top:6px">Waves</b><label for="s-waves">waves</label><select id="s-waves">${op(L.waves, [['', 'auto (2 + 1 per 3 sets)'], ...[1, 2, 3, 4, 5, 6].map((n) => [n, n])])}</select>`
    + `<label for="s-count">enemies ×</label><input id="s-count" type="number" min="0.25" max="4" step="0.25" value="${L.count || 1}">`
    + `<label for="s-champ">champion</label><select id="s-champ">${op(L.champ, [['', 'auto (every third set)'], [0, 'none'], ...[1, 2, 3, 4, 5, 6].map((n) => [n, 'on wave ' + n])])}</select>`
    + `<label for="s-mixon">line-up</label><select id="s-mixon"><option value="">auto (grows over the run)</option><option value="1"${mix ? ' selected' : ''}>this set's own</option></select>`
    + (mix ? MIX.map((k) => `<label for="m-${k}">${k}</label><input id="m-${k}" data-mix="${k}" type="number" min="0" max="10" step="0.1" value="${mix[k] || 0}">`).join('') : '')
    + `<label for="s-stageh">stage height m</label><input id="s-stageh" type="number" min="0.3" max="3" step="0.1" value="${L.stageH ?? CFG.models.stageH}">` + `<b style="grid-column:1/3;margin-top:6px">Mood</b><label for="s-bright">brightness</label><input id="s-bright" type="range" min="0.2" max="2" step="0.1" value="${L.bright || 1}">`
    + `<label for="s-fog">fog colour</label><input id="s-fog" type="color" value="#${((L.fog ?? 0x070303) >>> 0).toString(16).padStart(6, '0')}">`
    + `<label for="s-fogfar">fog reach m</label><input id="s-fogfar" type="number" min="30" max="300" step="10" value="${L.fogFar || CFG.light.fogFar}">`
    + `<label for="s-spot">spotlights</label><input id="s-spot" type="color" value="#${((L.spot ?? 0xfff0d8) >>> 0).toString(16).padStart(6, '0')}">`
    + `<label for="s-dark">dark style</label><input id="s-dark" type="checkbox"${L.dark ? ' checked' : ''}>`;
  const set = (k, v) => { if (v === undefined || v === '' || (Array.isArray(v) && !v.length) || JSON.stringify(v) === JSON.stringify(base[k])) delete props[k]; else props[k] = v; L = Object.assign({}, base, props); save(); check(); reachMap(); setPanel(); draw(); };
  $('s-w').onchange = () => { const v = Math.max(10, Math.min(50, Math.round(+$('s-w').value / 2))); if (L.inner) props.inner = Math.min(L.inner, v, L.hz); set('hx', v); };
  $('s-d').onchange = () => { const v = Math.max(10, Math.min(50, Math.round(+$('s-d').value / 2))); if (L.inner) props.inner = Math.min(L.inner, v, L.hx); set('hz', v); };
  const skinSet = (k, v) => { const sk = Object.assign({}, L.skin); if (v) sk[k] = v; else delete sk[k]; set('skin', Object.keys(sk).length ? sk : undefined); };
  P.querySelectorAll('[data-sk]').forEach((b) => (b.onclick = async () => { const id = await pickImage(); if (id) { skinSet(b.dataset.sk, { img: id, m: ((L.skin || {})[b.dataset.sk] || {}).m || SURF_M[b.dataset.sk] }); libPanel(); } }));
  P.querySelectorAll('[data-skx]').forEach((b) => (b.onclick = () => skinSet(b.dataset.skx, null)));
  P.querySelectorAll('[data-skm]').forEach((e) => (e.onchange = () => skinSet(e.dataset.skm, Object.assign({}, L.skin[e.dataset.skm], { m: Math.max(0.5, +e.value || 4) }))));
  const corners = () => set('corners', $('s-corner').value === 'square' ? undefined : { style: $('s-corner').value, size: Math.max(2, Math.min(40, +$('s-csize').value || 8)) }); $('s-corner').onchange = corners; $('s-csize').onchange = corners;
  $('s-tex').onchange = () => set('tex', $('s-tex').value); $('s-col').onchange = () => set('col', parseInt($('s-col').value.slice(1), 16));
  $('s-trap').onchange = () => set('trap', $('s-trap').value || undefined);
  $('s-waves').onchange = () => set('waves', +$('s-waves').value || undefined); $('s-count').onchange = () => set('count', +$('s-count').value === 1 ? undefined : +$('s-count').value || undefined);
  $('s-champ').onchange = () => set('champ', $('s-champ').value === '' ? undefined : +$('s-champ').value);
  $('s-mixon').onchange = () => set('mix', $('s-mixon').value ? { grunt: 1, gunner: 0.3, crawler: 0.2, bloater: 0.15, riot: 0.15, bomber: 0.15 } : undefined);
  P.querySelectorAll('[data-mix]').forEach((e) => (e.onchange = () => { const m = Object.assign({}, L.mix); m[e.dataset.mix] = Math.max(0, +e.value || 0); set('mix', m); }));
  if ($('s-stageh')) $('s-stageh').onchange = () => { const v = Math.max(0.3, Math.min(3, +$('s-stageh').value)); set('stageH', v === CFG.models.stageH ? undefined : v); };
  $('s-bright').onchange = () => set('bright', +$('s-bright').value === 1 ? undefined : +$('s-bright').value); $('s-fogfar').onchange = () => set('fogFar', +$('s-fogfar').value === CFG.light.fogFar ? undefined : +$('s-fogfar').value);
  $('s-fog').onchange = () => set('fog', parseInt($('s-fog').value.slice(1), 16)); $('s-spot').onchange = () => set('spot', parseInt($('s-spot').value.slice(1), 16)); $('s-dark').onchange = () => set('dark', $('s-dark').checked || undefined);
  P.querySelectorAll('[data-ban]').forEach((c) => (c.onchange = () => set('ban', [...P.querySelectorAll('[data-ban]:checked')].map((e) => e.dataset.ban))));
  $('delset').style.display = custom ? '' : 'none'; $('reset').textContent = custom ? 'Clear set' : 'Reset to file';
}
function listSets(i) { $('set').innerHTML = levels.map((l, k) => `<option value="${k}">${l.name}${customs.includes(l) ? ' (new)' : draft(l.name) ? ' (edited)' : ''}</option>`).join(''); $('set').value = i; }
// in-page questions (the artifact viewer turns the browser's own prompt / confirm boxes into a separate message): text, a default for a name box, and the OK label; resolves to the text, true, or null
function ask(msg, def, ok = 'OK') { const D = $('dlg'), I = $('dlgIn'); $('dlgMsg').textContent = msg; I.hidden = def === undefined; I.value = def ?? ''; $('dlgOk').textContent = ok; D.hidden = false; (def === undefined ? $('dlgOk') : I).focus(); I.select();
  return new Promise((res) => { const end = (v) => { D.hidden = true; $('dlgOk').onclick = $('dlgNo').onclick = I.onkeydown = D.onkeydown = null; res(v); };
    $('dlgOk').onclick = () => end(def === undefined ? true : I.value); $('dlgNo').onclick = () => end(null); D.onkeydown = (e) => { if (e.key === 'Escape') end(null); if (e.key === 'Enter') $('dlgOk').click(); e.stopPropagation(); }; }); }
$('newset').onclick = async () => { const n = ((await ask('Name for the new set:', 'THE NEW SET', 'Create')) || '').trim().toUpperCase().slice(0, 24); if (!n) return;
  if (levels.some((l) => l.name === n)) { note('A set is already called ' + n + '.'); return; }
  const c = { name: n, tex: 'concrete', col: 0xff4040, hx: 30, hz: 30, items: [] }; customs.push(c); levels.push(c); lsSet('killshow-custom-sets', customs); listSets(levels.length - 1); load(levels.length - 1); };
$('dupset').onclick = async () => { const n = ((await ask('Name for the copy:', (L.name + ' COPY').slice(0, 24), 'Duplicate')) || '').trim().toUpperCase().slice(0, 24); if (!n) return;
  if (levels.some((l) => l.name === n)) { note('A set is already called ' + n + '.'); return; } const { items: _, ...b } = Object.assign({}, base, props), c = Object.assign(b, { name: n, items: [] });
  customs.push(c); levels.push(c); lsSet('killshow-custom-sets', customs); lsSet(KEY(n), { items: JSON.parse(JSON.stringify(items)), props: {} }); listSets(levels.length - 1); load(levels.length - 1); note(`${n} made from ${base.name}.`); };
$('delset').onclick = async () => { if (!customs.includes(base) || !(await ask(`Delete ${base.name}? This cannot be undone.`, undefined, 'Delete'))) return; customs = customs.filter((c) => c !== base); levels = levels.filter((l) => l !== base);
  lsSet('killshow-custom-sets', customs); lsSet(KEY(base.name), null); listSets(0); load(0); };
function levelsJs() {
  const head = '/* PROTOTYPE - NOT FOR PRODUCTION */\n' + HEAD;
  const row = (o) => '{' + Object.entries(o).map(([k, v]) => JSON.stringify(k) + ': ' + JSON.stringify(v)).join(', ');
  const used = usedIds(allSets()), pics = {}; for (const id of used) if (imgSrc(id)) pics[id] = LIB[id] || FILE_IMG[id];
  return head + (used.size ? 'window.LEVEL_IMAGES = ' + JSON.stringify(pics) + ';\n' : '') + 'window.LEVELS = [\n' + levels.map((l) => { const d = l === base ? { items, props } : draftObj(l.name) || {}, { items: it0, ...rest } = Object.assign({}, l, d.props || {}), it = d.items || it0;
    return '  ' + row(rest) + ', "items": [\n' + it.map((p) => '    [' + p.map((v) => JSON.stringify(v)).join(', ') + '],\n').join('') + '  ]},\n'; }).join('') + '];\n';
}
$('export').onclick = () => { const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([levelsJs()], { type: 'text/javascript' })); a.download = 'levels.js'; document.body.appendChild(a); a.click(); a.remove(); };
$('undo').onclick = doUndo; $('redo').onclick = doRedo;
// one set as its own file: base settings, options and pieces, to share or back up; importing makes it a new set (renamed if the name is taken)
$('setout').onclick = () => { const { items: _, ...rest } = Object.assign({}, base, props), a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([JSON.stringify(Object.assign(rest, { items, images: Object.fromEntries([...usedIds([[props, items]])].filter(imgSrc).map((id) => [id, LIB[id] || FILE_IMG[id]])) }), null, 1)], { type: 'application/json' }));
  a.download = L.name.toLowerCase().replace(/\W+/g, '-') + '.killset.json'; document.body.appendChild(a); a.click(); a.remove(); };
$('setin').onclick = () => $('setfile').click();
$('setfile').onchange = async () => { const f = $('setfile').files[0]; $('setfile').value = ''; if (!f) return; let d; try { d = JSON.parse(await f.text()); } catch (e) { note('That file is not a set.'); return; }
  if (!d || !Array.isArray(d.items) || !(d.hx > 0) || !(d.hz > 0)) { note('That file is not a set.'); return; }
  for (const [id, v] of Object.entries(d.images || {})) if (v && typeof v.src === 'string' && v.src.startsWith('data:image/') && !LIB[id]) LIB[id] = { src: v.src, name: String(v.name || 'image').slice(0, 40) }; lsSet('killshow-images', LIB); libPanel();
  let n = String(d.name || 'IMPORTED SET').toUpperCase().slice(0, 24), k = 2; while (levels.some((l) => l.name === n)) n = String(d.name).toUpperCase().slice(0, 20) + ' ' + k++;
  const c = { name: n, tex: TEXES.includes(d.tex) ? d.tex : 'concrete', col: +d.col || 0xff4040, hx: Math.min(50, Math.max(10, +d.hx)), hz: Math.min(50, Math.max(10, +d.hz)), items: [] }; if (d.inner) c.inner = +d.inner;
  const opts = {}; for (const key of ['trap', 'ban', 'waves', 'count', 'champ', 'mix', 'bright', 'stageH', 'fog', 'fogFar', 'spot', 'dark', 'skin', 'corners', 'own']) if (d[key] !== undefined) opts[key] = d[key];
  const ok = d.items.filter((it) => Array.isArray(it) && FIELDS[it[0]]); customs.push(c); levels.push(c); lsSet('killshow-custom-sets', customs); lsSet(KEY(n), { items: ok, props: opts }); listSets(levels.length - 1); load(levels.length - 1);
  note(`Imported ${n}: ${ok.length} pieces.`); };
$('reachT').onchange = () => { showReach = $('reachT').checked; reachMap(); draw(); };
$('pathT').onchange = () => { showPaths = $('pathT').checked; reachMap(); draw(); };
$('reset').onclick = async () => { if (!(await ask(`Put ${L.name} back to the version in assets/levels.js? Your edits to this set, its options included, are lost.`, undefined, 'Reset'))) return; push(); items = JSON.parse(JSON.stringify(base.items)); props = {}; L = Object.assign({}, base); sel = new Set(); setPanel(); fit(); edited(); };
let testPick = false; $('testat').onclick = () => { testPick = !testPick; $('testat').classList.toggle('on', testPick); note(testPick ? 'Click on the map where you want to start.' : ''); if (V3.on) show3d(false); };
$('play').onclick = () => { save(); location.href = 'index.html?set=' + encodeURIComponent(L.name); };
$('back').onclick = () => { location.href = 'index.html'; };
$('pal3').innerHTML = DETAIL.map((k) => `<button data-k="${k}" style="border-color:${COL[k]}80">${{ fx: 'effect' }[k] || k}</button>`).join('');
$('pal').innerHTML = Object.keys(NEW).filter((k) => !TRAPS.includes(k) && !DETAIL.includes(k)).map((k) => `<button data-k="${k}">${{ arcWall: 'curved wall', plat: 'platform' }[k] || k}</button>`).join('');
$('pal2').innerHTML = TRAPS.map((k) => `<button data-k="${k}" style="border-color:${COL[k]}80">${k}</button>`).join('');
function adopt(k, pick = -1) { const D = defaults(), at = items.length; push(); items.push(...D[k].map((g) => g.map((v) => (typeof v === 'number' ? Math.round(v * 2) / 2 : v)))); setOwn(k, true); sel = pick >= 0 ? new Set([at + pick]) : new Set(); edited(); }
$('mine').onclick = () => { const add = TRAPS.filter((k) => !isOwn(k)); if (!add.length) return; for (const k of add) adopt(k); };
document.querySelectorAll('#pal button, #pal2 button, #pal3 button').forEach((b) => (b.onclick = async () => { const k = b.dataset.k, id = k === 'image' ? await pickImage() : null; if (k === 'image' && !id) return; push(); const it = NEW[k](snap(view.ox), snap(view.oz)); if (id) setv(it, 'img', id); items.push(it); sel = new Set([items.length - 1]); edited(); libPanel(); }));
$('set').onchange = () => load(+$('set').value);
{ const q = new URLSearchParams(location.search).get('set'), i = Math.max(0, levels.findIndex((l) => l.name === q)); listSets(i); layersPanel(); libPanel(); prefabPanel(); scatterOptions();
  // side tabs (the last one used is remembered), the problems badge opens Check, and the help window (shown once on a first visit)
  const tab = (t) => { for (const b of document.querySelectorAll('#tabs [data-tab]')) b.setAttribute('aria-selected', b.dataset.tab === t); for (const p of document.querySelectorAll('[data-panel]')) p.hidden = p.dataset.panel !== t; try { localStorage.setItem('killshow-editor-tab', t); } catch (e) {} };
  document.querySelectorAll('#tabs [data-tab]').forEach((b) => (b.onclick = () => tab(b.dataset.tab))); let t0 = 'build'; try { t0 = localStorage.getItem('killshow-editor-tab') || 'build'; } catch (e) {} tab(t0);
  $('pbadge').onclick = () => tab('check'); $('helpb').onclick = () => { $('helpdlg').hidden = false; $('helpok').focus(); }; $('helpok').onclick = () => { $('helpdlg').hidden = true; };
  try { if (!localStorage.getItem('killshow-editor-seen')) { localStorage.setItem('killshow-editor-seen', '1'); $('helpb').click(); } } catch (e) {} requestAnimationFrame(() => load(i)); }

// 3D preview: the set built from plain boxes (heights true to the game, problems in red); drag to orbit, right-drag to pan, wheel to zoom,
// or Eye level: drag to look, WASD to walk at the player's eye height over the set's floors
const HEIGHT = new Set(['crate', 'plat', 'stairs', 'pillar', 'wall', 'arcWall']);
const V3 = { on: false, eye: false, R: null, S: null, cam: null, yaw: 0.6, pitch: 0.75, dist: 80, tx: 0, tz: 0, ex: 0, ez: 0, keys: {} };
function build3d() {
  const T = THREE, S = new T.Scene(), M = {}, mat = (c, o) => M[c + (o || '')] || (M[c + (o || '')] = new T.MeshLambertMaterial({ color: c, transparent: !!o, opacity: o || 1 }));
  S.background = new T.Color(0x0d0a0a); S.add(new T.HemisphereLight(0xfff0e0, 0x302020, 1.1)); const sun = new T.DirectionalLight(0xffffff, 1.2); sun.position.set(30, 60, 20); S.add(sun);
  let tgt = S; const box = (x0, x1, y0, y1, z0, z1, m) => { const b = new T.Mesh(new T.BoxGeometry(Math.max(0.02, x1 - x0), Math.max(0.02, y1 - y0), Math.max(0.02, z1 - z0)), m); b.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2); tgt.add(b); return b; };
  const cyl = (x, z, r, y0, y1, m, open) => { const c = new T.Mesh(new T.CylinderGeometry(r, r, y1 - y0, 24, 1, !!open), m); c.position.set(x, (y0 + y1) / 2, z); tgt.add(c); return c; };
  const SK = L.skin || {}, TX = {}, skin = (k, w, h, fb) => { const S = SK[k], src = skinSrc(S); if (!src) return fb; if (!TX[k]) { TX[k] = new T.TextureLoader().load(src); TX[k].colorSpace = T.SRGBColorSpace; TX[k].wrapS = TX[k].wrapT = T.RepeatWrapping; }
    const t = TX[k].clone(); t.repeat.set(Math.max(w, 0.1) / (S.m || 4), Math.max(h, 0.1) / (S.m || 4)); t.needsUpdate = true; return new T.MeshLambertMaterial({ map: t }); }; // imported surfaces, as the game tiles them
  box(-L.hx, L.hx, -0.1, 0, -L.hz, L.hz, skin('floor', L.hx * 2, L.hz * 2, mat(0x2a2426))); const grid = new T.GridHelper(Math.max(L.hx, L.hz) * 2, Math.max(L.hx, L.hz) * 2 / 2, 0x554444, 0x332828); grid.position.y = 0.01; S.add(grid);
  const W = CFG.wallH, d = CFG.doorW / 2, wm = mat(0x6a5a50); // outer walls with their door gaps
  const wmx = skin('wall', L.hx + 1 - d, W, wm), wmz = skin('wall', L.hz - d, W, wm); for (const s of [-1, 1]) { box(-L.hx - 1, -d, 0, W, s * L.hz, s * L.hz + s, wmx); box(d, L.hx + 1, 0, W, s * L.hz, s * L.hz + s, wmx); box(s * L.hx, s * L.hx + s, 0, W, -L.hz, -d, wmz); box(s * L.hx, s * L.hx + s, 0, W, d, L.hz, wmz); }
  if (L.stage !== false) cyl(0, 0, CFG.models.stageD / 2, 0, L.stageH ?? CFG.models.stageH, mat(0x403838));
  for (const q of roomPieces()) { if (q[0] === 'arcWall') { for (const b of shape(q).boxes) box(b.x0, b.x1, 0, W, b.z0, b.z1, wm); } else { const m = new T.Mesh(new T.BoxGeometry(q[3], W, 1), wm); m.position.set(q[1], W / 2, q[2]); m.rotation.y = -q[6]; S.add(m); } } // the room's corner walls
  V3.groups = []; items.forEach((it, i) => { if (!shown(it[0])) return; const t = it[0], bad = problems.has(i), c = (k) => mat(bad ? 0xff3020 : parseInt(COL[k].slice(1), 16)), sh = shape(it), b = sh.boxes[0]; tgt = new T.Group(); tgt.userData.i = i; S.add(tgt); V3.groups[i] = tgt;
    if (t === 'crate' || t === 'plat') box(b.x0, b.x1, 0, val(it, 'h'), b.z0, b.z1, t === 'plat' && !bad ? skin('plat', b.x1 - b.x0, b.z1 - b.z0, c(t)) : c(t));
    else if (t === 'stairs') { const sm = bad ? c(t) : skin('plat', b.x1 - b.x0, b.z1 - b.z0, c(t)), h = val(it, 'h'), n = Math.ceil(h / 0.4), ax = val(it, 'axis') === 'x', dir = val(it, 'dir'); for (let k = 0; k < n; k++) { let f0 = k / n, f1 = (k + 1) / n; if (dir < 0) [f0, f1] = [1 - f1, 1 - f0];
      ax ? box(b.x0 + (b.x1 - b.x0) * f0, b.x0 + (b.x1 - b.x0) * f1, 0, h * (k + 1) / n, b.z0, b.z1, sm) : box(b.x0, b.x1, 0, h * (k + 1) / n, b.z0 + (b.z1 - b.z0) * f0, b.z0 + (b.z1 - b.z0) * f1, sm); } }
    else if (t === 'wall' && val(it, 'angle')) { const m = new T.Mesh(new T.BoxGeometry(val(it, 'sx'), val(it, 'h'), val(it, 'sz')), bad ? c(t) : skin('wall', val(it, 'sx'), val(it, 'h'), c(t))); m.position.set(val(it, 'x'), val(it, 'h') / 2, val(it, 'z')); m.rotation.y = -val(it, 'angle'); tgt.add(m); }
    else if (t === 'pillar' || t === 'wall') box(b.x0, b.x1, 0, val(it, 'h'), b.z0, b.z1, bad ? c(t) : skin('wall', Math.max(b.x1 - b.x0, b.z1 - b.z0), val(it, 'h'), c(t)));
    else if (t === 'arcWall') for (const q of sh.boxes) box(q.x0, q.x1, 0, val(it, 'h'), q.z0, q.z1, c(t));
    else if (t === 'spiral') { const x = val(it, 'x'), z = val(it, 'z'), r1 = val(it, 'r1'), r2 = val(it, 'r2'), N = 32; for (let k = 0; k < N; k++) { const u = (k + 0.5) / N * Math.PI * 2, a = val(it, 'a0') + u, rm = (r1 + r2) / 2;
      const hh = heightAt(it, x + Math.cos(a) * rm, z + Math.sin(a) * rm), seg = new T.Mesh(new T.BoxGeometry(r2 - r1, Math.max(0.05, hh), rm * Math.PI * 2 / N + 0.05), c(t)); seg.position.set(x + Math.cos(a) * rm, hh / 2, z + Math.sin(a) * rm); seg.rotation.y = -a; tgt.add(seg); } }
    else if (t === 'ring') cyl(0, 0, val(it, 'R'), val(it, 'y') - val(it, 'h') / 2, val(it, 'y') + val(it, 'h') / 2, mat(0x8a7060), true).material.side = T.DoubleSide;
    else if (t === 'barrel') cyl(val(it, 'x'), val(it, 'z'), 0.45, 0, 1.1, c(t));
    else if (t === 'model' && val(it, 'solid') === 'shell') { /* the arena shell is not drawn in the block preview */ }
    else if (t === 'model') { const y0 = val(it, 'y'), y1 = y0 + val(it, 'h'); if (sh.circles.length) cyl(sh.circles[0].x, sh.circles[0].z, sh.circles[0].r, y0, y1, c(t)); else box(b.x0, b.x1, y0, y1, b.z0, b.z1, val(it, 'solid') === 'none' ? mat(0xc09060, 0.45) : c(t)); }
    else if (t === 'light') { const col = val(it, 'color'), sp = new T.Mesh(new T.SphereGeometry(0.25, 10, 8), new T.MeshBasicMaterial({ color: col })), pl = new T.PointLight(col, val(it, 'power'), val(it, 'range'), 1.4); sp.position.set(val(it, 'x'), val(it, 'y'), val(it, 'z')); pl.position.copy(sp.position); tgt.add(sp, pl); }
    else if (t === 'decal') { const src = decalSrc(val(it, 'img')) || imgSrc(val(it, 'img')); if (src) { const q = new T.TextureLoader().load(src); q.colorSpace = T.SRGBColorSpace; const m = new T.Mesh(new T.PlaneGeometry(val(it, 'w'), val(it, 'w')), new T.MeshLambertMaterial({ map: q, transparent: true, opacity: val(it, 'opacity'), depthWrite: false })); m.rotation.set(-Math.PI / 2, 0, val(it, 'rot')); m.position.set(val(it, 'x'), 0.03, val(it, 'z')); tgt.add(m); } }
    else if (t === 'fx') { const m = new T.Mesh(new T.ConeGeometry(0.3, 0.8, 8), mat(0xa0c0ff, 0.7)); m.position.set(val(it, 'x'), val(it, 'y') + 0.4, val(it, 'z')); tgt.add(m); }
    else if (t === 'image') { const src = imgSrc(val(it, 'img')), w = val(it, 'w'), h = val(it, 'h'), m = new T.Mesh(new T.PlaneGeometry(w, h), src ? new T.MeshLambertMaterial({ map: (() => { const q = new T.TextureLoader().load(src); q.colorSpace = T.SRGBColorSpace; return q; })(), transparent: true, alphaTest: 0.4, side: T.DoubleSide }) : mat(0xc0c8ff, 0.5));
      m.position.set(val(it, 'x'), val(it, 'y') + h / 2, val(it, 'z')); m.rotation.y = val(it, 'rot'); tgt.add(m); }
    else if (t === 'barricade') box(b.x0, b.x1, 0, CFG.dress.barH, b.z0, b.z1, c(t));
    else if (t === 'popup') box(b.x0, b.x1, 0, CFG.dress.barH, b.z0, b.z1, mat(bad ? 0xff3020 : 0xd07020, val(it, 'mode') === 'up' ? 1 : 0.45));
    else if (t === 'pickup') { const m = box(val(it, 'x') - 0.25, val(it, 'x') + 0.25, 0, 0.5, val(it, 'z') - 0.25, val(it, 'z') + 0.25, mat({ health: 0x30ff60, ammo: 0xffb000, gun: 0xffd040 }[val(it, 'kind')])); m.position.y = floorH(val(it, 'x'), val(it, 'z')) + 0.5; }
    else if (t === 'camera' || t === 'mortar' || t === 'speaker') box(b.x0, b.x1, 0, { camera: 2.2, mortar: 1.6, speaker: 3.2 }[t], b.z0, b.z1, c(t));
    else if (t === 'pylon') cyl(val(it, 'x'), val(it, 'z'), 0.5, 0, 3.4, c(t));
    else if (t === 'hatch') { const [nx, nz] = hatchN(it), x = val(it, 'x'), z = val(it, 'z'); nz ? box(x - 1.1, x + 1.1, 0, 3, z - 0.2, z + 0.2, c(t)) : box(x - 0.2, x + 0.2, 0, 3, z - 1.1, z + 1.1, c(t)); }
    else if (t === 'sweeper') { cyl(val(it, 'x'), val(it, 'z'), 1.2, 0, 1.5, c(t)); cyl(val(it, 'x'), val(it, 'z'), val(it, 'len') + 0.8, 0.4, 0.8, mat(0xff4080, 0.25), true).material.side = T.DoubleSide; }
    else if (t === 'press') box(b.x0, b.x1, 0, CFG.wallH + 1.5, b.z0, b.z1, mat(bad ? 0xff3020 : 0xd8d040, 0.35));
    else if (b) box(b.x0, b.x1, 0, t === 'saw' ? 0.9 : 0.12, b.z0, b.z1, mat(bad ? 0xff3020 : parseInt(COL[t].slice(1), 16), t === 'saw' ? 0.5 : 1)); });
  tgt = S; V3.hh = null; { const i = one(), it = items[i]; if (it && HEIGHT.has(it[0]) && V3.groups[i]) { const bx = new T.Box3().setFromObject(V3.groups[i]), c = bx.getCenter(new T.Vector3()); // drag the knob up or down to set its height
    const k = new T.Mesh(new T.SphereGeometry(0.35, 14, 10), new T.MeshBasicMaterial({ color: 0xffd040, depthTest: false })); k.renderOrder = 9; k.position.set(c.x, bx.max.y + 0.6, c.z); S.add(k); V3.hh = k; } }
  for (const i of sel) if (V3.groups[i] && V3.groups[i].children.length) { const h = new T.BoxHelper(V3.groups[i], 0xffffff); h.userData.sel = i; S.add(h); V3.groups[i].userData.helper = h; } // the selection, outlined
  V3.S = S;
}
function floorH(x, z) { let y = L.stage !== false && Math.hypot(x, z) < CFG.models.stageD / 2 - 0.2 ? (L.stageH ?? CFG.models.stageH) : 0; for (const it of items) if (/^(crate|plat|stairs|spiral|barrel)$/.test(it[0]) || (it[0] === 'model' && val(it, 'solid') === 'plat')) y = Math.max(y, heightAt(it, x, z)); return y; }
function frame3d() {
  if (!V3.on) return; requestAnimationFrame(frame3d); const T = THREE, el = $('v3'), w = el.clientWidth, h = el.clientHeight;
  if (!V3.R) { V3.R = new T.WebGLRenderer({ canvas: el, antialias: true }); V3.cam = new T.PerspectiveCamera(60, 1, 0.1, 600); }
  V3.R.setPixelRatio(window.devicePixelRatio || 1); V3.R.setSize(w, h, false); V3.cam.aspect = w / h; V3.cam.updateProjectionMatrix();
  if (V3.eye) { const k = V3.keys, sp = 0.18, fx = Math.sin(V3.yaw), fz = Math.cos(V3.yaw); // walk: W/S along the view, A/D sideways
    V3.ex += ((k.w ? 1 : 0) - (k.s ? 1 : 0)) * -fx * sp + ((k.d ? 1 : 0) - (k.a ? 1 : 0)) * -fz * sp; V3.ez += ((k.w ? 1 : 0) - (k.s ? 1 : 0)) * -fz * sp + ((k.a ? 1 : 0) - (k.d ? 1 : 0)) * -fx * sp;
    V3.ex = Math.max(-L.hx + 0.5, Math.min(L.hx - 0.5, V3.ex)); V3.ez = Math.max(-L.hz + 0.5, Math.min(L.hz - 0.5, V3.ez)); const y = floorH(V3.ex, V3.ez) + CFG.player.eye;
    V3.cam.position.set(V3.ex, y, V3.ez); V3.cam.lookAt(V3.ex - fx * Math.cos(V3.pitch), y + Math.sin(V3.pitch), V3.ez - fz * Math.cos(V3.pitch)); }
  else { const p = Math.max(0.1, Math.min(1.5, V3.pitch)); V3.cam.position.set(V3.tx + Math.sin(V3.yaw) * Math.cos(p) * V3.dist, Math.sin(p) * V3.dist, V3.tz + Math.cos(V3.yaw) * Math.cos(p) * V3.dist); V3.cam.lookAt(V3.tx, 0, V3.tz); }
  V3.R.render(V3.S, V3.cam);
}
function show3d(on) { V3.on = on; $('v3').style.display = on ? 'block' : 'none'; for (const b of ['zin', 'zout', 'zfit', 'pan']) $(b).style.display = on ? 'none' : ''; draw(); $('t3d').textContent = on ? 'Back to the plan' : '3D view'; $('eye').style.display = on ? '' : 'none'; if (on) { build3d(); frame3d(); } }
$('t3d').onclick = () => show3d(!V3.on);
$('snap').value = String(SNAP); $('snap').onchange = () => { SNAP = +$('snap').value; try { localStorage.setItem('killshow-editor-snap', SNAP); } catch (e) {} };
$('zin').onclick = () => zoomBy(1.25); $('zout').onclick = () => zoomBy(0.8); $('zfit').onclick = () => { fit(); draw(); };
$('pan').onclick = () => { panMode = !panMode; $('pan').classList.toggle('on', panMode); cv.style.cursor = panMode ? 'grab' : ''; };
$('eye').onclick = () => { V3.eye = !V3.eye; $('eye').textContent = V3.eye ? 'Orbit' : 'Eye level'; if (V3.eye) { V3.ex = 0; V3.ez = L.hz - 4; V3.yaw = 0; V3.pitch = -0.05; } else { V3.pitch = 0.75; V3.yaw = 0.6; } };
{ const el = $('v3'); let d = null; el.addEventListener('contextmenu', (e) => e.preventDefault());
  // orbit view: click a piece to select it (Shift adds), drag it to move it over the floor (0.5 m snap, Shift free); drag empty space to orbit
  const ray = new THREE.Raycaster(), floor = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0), at = (e) => { const r = el.getBoundingClientRect(); ray.setFromCamera({ x: (e.clientX - r.left) / r.width * 2 - 1, y: -(e.clientY - r.top) / r.height * 2 + 1 }, V3.cam); return ray; };
  const onFloor = (e) => at(e).ray.intersectPlane(floor, new THREE.Vector3());
  const pick = (e) => { for (const h of at(e).intersectObjects(V3.groups.filter((g, i) => g && pickable(items[i][0])), true)) { let o = h.object; while (o && o.userData.i === undefined) o = o.parent; if (o) return o.userData.i; } return -1; };
  el.addEventListener('pointerdown', (e) => { el.setPointerCapture(e.pointerId); d = { x: e.clientX, y: e.clientY, x0: e.clientX, y0: e.clientY, pan: e.button !== 0 };
    if (V3.eye || e.button !== 0) return;
    if (V3.hh && at(e).intersectObject(V3.hh).length) { const it = items[one()], n = V3.cam.getWorldDirection(new THREE.Vector3()).setY(0).normalize(); // a vertical plane through the knob, facing the camera
      Object.assign(d, { lift: true, it: one(), h0: val(it, 'h'), plane: new THREE.Plane().setFromNormalAndCoplanarPoint(n, V3.hh.position), y0: V3.hh.position.y, before: JSON.stringify(items), moved: false }); return; }
    const i = pick(e);
    if (i >= 0) { if (e.shiftKey) sel.has(i) ? sel.delete(i) : sel.add(i); else if (!sel.has(i)) sel = new Set([i]); panel(); draw(); build3d(); const p = onFloor(e); if (p && sel.has(i)) Object.assign(d, { move: true, p, before: JSON.stringify(items), moved: false, dx: 0, dz: 0 }); } });
  el.addEventListener('pointermove', (e) => { if (!d) return; const dx = e.clientX - d.x, dy = e.clientY - d.y; d.x = e.clientX; d.y = e.clientY;
    if (d.lift) { const p = at(e).ray.intersectPlane(d.plane, new THREE.Vector3()); if (!p) return; const h = Math.max(0.1, Math.min(CFG.wallH * 2, d.h0 + (e.shiftKey ? +(p.y - d.y0).toFixed(2) : Math.round((p.y - d.y0) * 10) / 10)));
      if (h !== val(items[d.it], 'h')) { if (!d.moved) { push(d.before); d.moved = true; } setv(items[d.it], 'h', +h.toFixed(2)); build3d(); panel(); $('tip').textContent = `height ${+h.toFixed(2)} m`; } return; } // 0.1 m steps (Shift: free)
    if (d.move) { const p = onFloor(e); if (!p) return; d.dx = snap(p.x - d.p.x, e.shiftKey); d.dz = snap(p.z - d.p.z, e.shiftKey); d.moved = d.moved || d.dx !== 0 || d.dz !== 0;
      for (const i of sel) { const g = V3.groups[i]; if (g) { g.position.set(d.dx, 0, d.dz); if (g.userData.helper) g.userData.helper.update(); } } return; }
    if (d.pan && !V3.eye) { const k = V3.dist / 500, c = Math.cos(V3.yaw), s = Math.sin(V3.yaw); V3.tx -= (dx * c - dy * s) * k; V3.tz -= (-dx * s - dy * c) * k; }
    else { V3.yaw -= dx * 0.006; V3.pitch = V3.eye ? Math.max(-1.2, Math.min(1.2, V3.pitch - dy * 0.006)) : V3.pitch + dy * 0.006; } });
  el.addEventListener('pointerup', (e) => { if (d && d.lift) { if (d.moved) edited(); d = null; return; } if (d && d.move && d.moved) { push(d.before); for (const i of sel) moveBy(items[i], d.dx, d.dz); edited(); }
    else if (d && !d.move && !d.pan && !V3.eye && Math.hypot(e.clientX - d.x0, e.clientY - d.y0) < 4 && sel.size) { sel = new Set(); panel(); draw(); build3d(); } d = null; }); // a click on empty space clears the selection
  el.addEventListener('wheel', (e) => { e.preventDefault(); V3.dist = Math.max(8, Math.min(250, V3.dist * (e.deltaY < 0 ? 0.9 : 1.1))); }, { passive: false });
  addEventListener('keydown', (e) => { if (V3.on && V3.eye) V3.keys[e.key.toLowerCase()] = true; }); addEventListener('keyup', (e) => { V3.keys[e.key.toLowerCase()] = false; }); }
