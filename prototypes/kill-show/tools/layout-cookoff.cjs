// PROTOTYPE - NOT FOR PRODUCTION
// Lays out BIG CHOPPER'S COOKOFF (50 x 50 m) in zones and writes it into assets/levels.js: node tools/layout-cookoff.cjs
// North: the oven wall. South: the butchery. East: the prep line. West: the studio side (cameras, judges). Centre: the cake,
// with a ring of counters for cover and the cardinal lanes left open (doors, and room to outrun the fire wall).
// Placeholders (plain plat / wall blocks) stand where a new model is wanted; see art/bakeoff/asset-list.md.
const fs = require('fs'), vm = require('vm'), P = 'assets/levels.js', src = fs.readFileSync(P, 'utf8'), ctx = { window: {} }; vm.runInNewContext(src, ctx);
const L = ctx.window.LEVELS, S = L.find((l) => l.name === "BIG CHOPPER'S COOKOFF"), PI = Math.PI, r6 = (v) => (v == null ? null : +v.toFixed(6));
const M = (k, x, z, h, rot, solid, y = 0, wide = null, anim, speed) => ['model', x, z, k, h, r6(rot), solid, y, wide].concat(anim ? [anim, speed] : []);
const light = (x, z, y, color, power, range, flicker = 0) => ['light', x, z, y, color, power, range, flicker];
const decal = (x, z, w, rot, img, op = 0.85) => ['decal', x, z, w, r6(rot), img, op], fx = (x, z, y, effect, rate = 1) => ['fx', x, z, y, effect, rate];
const box = (x0, x1, z0, z1, h) => ['plat', x0, x1, z0, z1, h]; // a placeholder block (takes the set's counter skin)
const it = [];
// centre: the cake, frosting on the floor, pink lights, four counters on the diagonals as cover
it.push(M('cake', 0, 0, 6.5, 0, 'round'));
for (let k = 0; k < 4; k++) { const a = PI / 4 + k * PI / 2, c = Math.cos(a), s = Math.sin(a);
  it.push(M('counter', r6(c * 11), r6(s * 11), 1.25, a + PI / 2, 'plat', 0, 4.5), decal(r6(c * 5.6), r6(s * 5.6), 4, a, 'gen:splatter', 0.55), light(r6(c * 6), r6(s * 6), 6.5, 0xff70b0, 2.2, 13)); }
// north: the oven wall; four ovens with fire in their mouths and smoke above, scorched floor, flickering orange light, coal bins between
for (const x of [-15.5, -6.5, 6.5, 15.5]) it.push(M('furnace', x, -22.6, 4.2, 0, 'block'), fx(x, -20.1, 0.9, 'blast', 1), fx(x, -22.6, 4.8, 'smoke', 0.7), decal(x, -18.8, 4, 0, 'gen:scorch', 0.8), light(x, -19.2, 2.2, 0xff6a20, 2.6, 9, 0.6));
for (const x of [-11, 11]) it.push(box(x - 1.1, x + 1.1, -24.2, -22, 1.0)); // placeholder: coal bins
it.push(M('signboard', 0, -24.2, 4.6, 0, 'none', 5.8), light(0, -21.5, 7.5, 0xffd0a0, 1.6, 10));
// south: the butchery; meat hooks swinging along the wall, meat-bag piles, chopping blocks, blood and drains, cold buzzing strip lights
for (const [x, sp] of [[-16, 0.7], [-11.5, 0.9], [-7, 0.6], [7, 0.8], [11.5, 0.65], [16, 0.85]]) it.push(M('meathooks', x, 24.6, 1.1, PI, 'none', 3.4, null, 'swing', sp));
it.push(M('meatbags', -14, 19.5, 1.4, PI * 0.9, 'plat'), M('meatbags', 14, 19.5, 1.4, PI * 1.1, 'plat'), M('meatbags', -18.5, 16.5, 1.4, PI * 0.75, 'plat'), M('meatbags', 18.5, 16.5, 1.4, PI * 1.25, 'plat'));
for (const x of [-8.5, 8.5]) it.push(box(x - 0.9, x + 0.9, 17.6, 19.4, 1.0)); // placeholder: chopping blocks
it.push(decal(-8.5, 18.5, 3.5, 0.4, 'gen:blood'), decal(8.5, 18.5, 3.5, 2.1, 'gen:blood'), decal(0, 20.5, 2.2, 0, 'gen:drain', 0.95), decal(-3, 16, 3, 1.2, 'gen:splatter', 0.7), decal(4, 22, 3, 2.6, 'gen:blood', 0.7));
for (const x of [-11, 11]) it.push(light(x, 20, 3.4, 0xb8d8ff, 1.7, 10, 0.15));
// east: the prep line; a counter run along the wall with blenders on it, stove ranges steaming, the giant rolling pin as floor cover
for (const z of [-12.5, -7, 7, 12.5]) it.push(M('counter', 22.6, z, 1.25, PI / 2, 'plat', 0, 5));
it.push(M('blender', 22.6, -12.5, 2.0, -PI / 2, 'none', 1.25), M('blender', 22.6, 12.5, 2.0, -PI / 2, 'none', 1.25), M('rollingpin', 15.5, 0, 1.1, PI / 2, 'plat'));
for (const z of [-17, 17]) it.push(box(21.2, 23.8, z - 1.4, z + 1.4, 1.1), fx(22.5, z, 1.3, 'steam', 1.2)); // placeholder: stove ranges
it.push(decal(19.5, -8.5, 3.5, 0.6, 'gen:grease', 0.75), decal(19.5, 8.5, 3.5, 2.4, 'gen:grease', 0.75), decal(14, -3, 2.5, 0.2, 'gen:splatter', 0.5));
for (const z of [-9, 9]) it.push(light(19.5, z, 3.6, 0xffe6c0, 1.8, 11));
// west: the studio side; cameras on the cake, the judges' desk, an ingredient shelf, cable tape on the floor, hard white studio light
it.push(M('tvcam', -18.5, -9.5, 2.6, null, 'block'), M('tvcam', -18.5, 9.5, 2.6, null, 'block'), M('tvcam', -14.5, -15.5, 2.6, null, 'block'), M('tvcam', 14.5, -15.5, 2.6, null, 'block'));
it.push(box(-24, -21.8, -14.5, -6.5, 1.1), box(-24.2, -23, 6.5, 14.5, 2.6)); // placeholders: judges' desk, ingredient shelf
it.push(decal(-16, -9.5, 3, 0, 'gen:hazard', 0.8), decal(-16, 9.5, 3, 0, 'gen:hazard', 0.8), decal(-20, 0, 2.5, PI / 2, 'gen:hazard', 0.6));
for (const z of [-11, 11]) it.push(light(-19, z, 4.6, 0xffffff, 2.0, 12));
// the facing of models given null: toward the centre
for (const p of it) if (p[0] === 'model' && p[5] === null) p[5] = r6(Math.atan2(-p[1], -p[2]));
Object.assign(S, { hx: 25, hz: 25, rev: 2, waves: 3, count: 0.8, corners: { style: 'round', size: 6 },
  waveMix: [{ grunt: 1, ginger: 0.5, crawler: 0.3 }, { grunt: 0.6, chef: 1, ginger: 0.35, gunner: 0.3 }, { chef: 0.7, butcher: 0.45, ginger: 0.4, grunt: 0.4 }], items: it });
const pics = ctx.window.LEVEL_IMAGES, head = src.split('\n').slice(0, src.split('\n').findIndex((l) => l.startsWith('window.'))).join('\n') + '\n', row = (o) => '{' + Object.entries(o).map(([k, v]) => JSON.stringify(k) + ': ' + JSON.stringify(v)).join(', ');
const out = head + (pics ? 'window.LEVEL_IMAGES = ' + JSON.stringify(pics) + ';\n' : '') + 'window.LEVELS = [\n' + L.map((l) => { const { items: its, ...rest } = l;
  return '  ' + row(rest) + ', "items": [\n' + its.map((p) => '    [' + p.map((v) => JSON.stringify(v)).join(', ') + '],\n').join('') + '  ]},\n'; }).join('') + '];\n';
fs.writeFileSync(P, out); console.log('pieces', it.length);
