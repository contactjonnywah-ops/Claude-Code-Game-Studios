// Run: npm install --no-save luau-web && node test.mjs [plants | plugin | preset name]   Checks that the Luau files make the same land and plants as
// ../index.html, and that planting that land follows its rules. The parts can run side by side.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { LuauState } from 'luau-web';
const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8'), cut = (a, b) => html.slice(html.indexOf(a), html.indexOf(b, html.indexOf(a)));
const js = new Function(`let project;${cut('const TAU =', '/* ---------- Plants. Every type')}${cut('/* ---------- Plants. Every type', '/* ---------- Pictures of your own')}${cut('/* ---------- Plantings', '/* ---------- GL')}
  return { TYPES, buildPlant, land: (name, strokes) => { project = preset(name); project.size = 128; project.strokes = strokes; project.global.turf = .7; N = 128; P = 129; const r = terrain()(project, () => {}); base = r.D; D = base.slice(); hint = r.hint; paint = new Uint8Array(D.length); replay(); return { project, D, paint }; } };`)();
const luau = f => readFileSync(new URL(f, import.meta.url), 'utf8').replace(/--\[\[[\s\S]*?\]\]/g, '');
const strokes = ['raise', 'lower', 'smooth', 'flatten', 'cliff', 'dig', 'paint'].map((tool, i) => ({ tool, r: 9, k: .6, mat: 4, y: 40, at: [24 + i * 13, 24, 60, 26 + i * 13, 25.5, 63.5] }));
const lua = v => v == null ? 'nil' : typeof v === 'string' ? JSON.stringify(v) : Array.isArray(v) ? `{${v.map(lua)}}` : typeof v === 'object' ? `{${Object.entries(v).map(([k, x]) => `[${JSON.stringify(k)}]=${lua(x)}`)}}` : String(v);
const names = ['plants', 'plugin'].includes(process.argv[2]) ? [] : process.argv[2] ? [process.argv[2]] : ['Twin peaks', 'Volcano', 'Caldera lake', 'Red mesas', 'Glacier valley', 'Sea cliffs']; // together these use every landform
for (const name of names) {
  const a = js.land(name, strokes), state = await LuauState.createAsync(), Q = 129 * 129, g = a.project.global;
  const code = `local Generator = (function() ${luau('Generator.luau')} end)()
    local map = Generator.build(${lua(a.project)}, function() end) local out = {}
    for i = 0, ${Q * 129 - 1} do local d = buffer.readf32(map.D, i * 4) if math.abs(d) < 3 then table.insert(out, i .. ":" .. string.format("%.3f", d) .. ":" .. buffer.readu8(map.paint, i)) end end
    local palette, count = { 1, 2, 3, 4, 5, 6, 7, air = 0 }, {} for x = 0, 96, 32 do for z = 0, 96, 32 do local c, h = Generator.voxels(map, ${lua(g)}, palette, x, z, 32) if c then for i = 1, 32 do for y = 1, h do for k = 1, 32 do local m = c.SolidMaterial[i][y][k] if m ~= 0 then count[m] = (count[m] or 0) + 1 end if c.LiquidOccupancy[i][y][k] > 0 then count[8] = (count[8] or 0) + 1 end end end end end end end
    local n = {} for i = 1, 8 do n[i] = tostring(count[i] or 0) end return table.concat(out, " ") .. "|" .. table.concat(n, ",")`;
  const [text] = await state.loadstring(code, 'generator', true)(), [near, counts] = text.split('|');
  let worst = 0, off = 0, n = 0, paint = 0; const seen = new Uint8Array(a.D.length);
  for (const s of near.split(' ')) { const [i, d, p] = s.split(':').map(Number), e = Math.abs(d - a.D[i]); seen[i] = 1; n++; worst = Math.max(worst, e); if (e > .05) off++; if (p !== a.paint[i]) paint++; }
  for (let i = 0; i < a.D.length; i++) if (!seen[i] && Math.abs(a.D[i]) < 2.9) off++;
  console.log(`${name}: ${n} surface points, ${off} differ, worst ${worst.toFixed(3)}; soft, rock, earth, sand, snow, basalt, lava, water = ${counts}`);
  assert.ok(n > 10000); assert.equal(paint, 0); assert.ok(off / n < .01, `${name}: the two generators no longer agree`);
}

if (!process.argv[2] || process.argv[2] === 'plants') {
  const state = await LuauState.createAsync(), flora = `local Flora = (function() ${luau('Flora.luau')} end)()`;
  for (const [type, t] of Object.entries(js.TYPES)) {
    const plant = { type, vary: 3, height: 1.2, width: .9, full: 1.1, leaf: .9, bend: 1.1, fine: 1.3, wild: .9 }, { p, i: tris } = js.buildPlant(plant, t.group === 'rock')[0].mesh, box = [0, 1, 2].map(k => { let lo = 1e9, hi = -1e9; for (let i = k; i < p.length; i += 3) { lo = Math.min(lo, p[i]); hi = Math.max(hi, p[i]); } return [lo, hi]; });
    const [text] = await state.loadstring(`${flora} local out = {} for _, part in Flora.build(${lua(plant)}, ${lua(t.d)}) do local m, low, high = part.mesh, part.mesh.P[1], part.mesh.P[1] for i, p in m.P do assert(p == p and math.abs(vector.magnitude(m.N[i]) - 1) < .02, "bad point") low, high = vector.min(low, p), vector.max(high, p) end for _, k in m.T do assert(m.P[k], "bad triangle") end table.insert(out, table.concat({ #m.T / 3, low.X, low.Y, low.Z, high.X, high.Y, high.Z }, ",")) end return table.concat(out, "|")`, type, true)();
    for (const part of text.split('|')) assert.ok(+part.split(',')[0] > 0 && +part.split(',')[0] < 20000, `${type}: triangles`);
    const [count, ...ends] = text.split('|')[0].split(',').map(Number); assert.equal(count, tris.length / 3, `${type}: triangle count`);
    ends.forEach((v, i) => assert.ok(Math.abs(v - box[i % 3][+(i > 2)]) < .01, `${type}: size`));
  }
  console.log(`${Object.keys(js.TYPES).length} plant shapes agree`);
  // Planting on a made-up map: a lawn at 40 studs with a cliff down to rock at x = -6
  const { project } = js.land('High plateau', []), types = Object.fromEntries(Object.entries(js.TYPES).map(([k, t]) => [k, { label: t.label, group: t.group, per: t.per, patch: t.patch, art: t.art, size: t.d }]));
  const [text] = await state.loadstring(`${flora} local script, require = { Parent = { WaitForChild = function() end } }, function() return Flora end local Planter = (function() ${luau('Planter.luau')} end)()
    local project, types = ${lua(project)}, ${lua(types)} for _, p in project.plants do p.tex = {} end
    local function look(x, y, z, depth) local h = if x < -6 then 40 else 0 if y < h or y - depth > h then return nil end return h, vector.create(0, 1, 0), if x < -6 then Planter.SOFT else Planter.OTHER end
    local kinds = Planter.kinds(project, types) local function plan() return Planter.plan(project, types, kinds, { x = -128, z = -128, size = 256, top = 300 }, look, function() end) end
    local a, b, count = plan(), plan(), {} assert(a.patches > 200 and a.patches == b.patches) for i, tile in a.tiles do assert(tile.data == b.tiles[i].data, "planting must repeat exactly") end
    for _, q in a.singles do assert(q.x < -6 or types[kinds[q.kind].plant.type].group == "rock", "only rocks stand on bare rock") end
    local edge = 0 for _, tile in a.tiles do assert(tile.x < 0, "grass on bare rock") for i = 0, tile.count - 1 do local at = i * 8 local g = at // 3 * 4 + 1 local v = 0 for k = g, g + 3 do v = v * 64 + string.byte(tile.data, k) - 48 end local kind = v // 256 ^ (2 - at % 3) % 256 assert(kinds[kind], "unknown kind") if kinds[kind].use == "edge" then edge += 1 assert(tile.x == -32, "edge grass away from the cliff") end end end assert(edge > 30, "no edge grass: " .. edge)
    return a.patches .. " patches, " .. edge .. " along the cliff, " .. #a.singles .. " trees, bushes and rocks"`, 'planter', true)();
  console.log(text);
}
if (!process.argv[2] || process.argv[2] === 'plugin') { // the built plugin's buttons and brushes, in Wildbound and anywhere else
  const near = f => readFileSync(new URL(f, import.meta.url), 'utf8'), other = near('../../roblox-postfx-studio/plugin/test_studio.luau'), json = other.slice(other.indexOf('local JSON = {}'), other.indexOf('local game = make'));
  const root = { kids: [] }, stack = [root], sources = {};
  for (const m of near('WorldStudio.rbxmx').matchAll(/<Item class="(\w+)"|<string name="Name">([^<]*)<|<!\[CDATA\[([\s\S]*?)\]\]>|(<\/Item>)/g)) { const top = stack.at(-1); if (m[1]) { const n = { class: m[1], kids: [] }; top.kids.push(n); stack.push(n); } else if (m[2] != null) top.name = m[2]; else if (m[3] != null) sources[(stack.at(-2).name === 'Core' ? 'Core/' : '') + top.name] = m[3].replace(/--\[\[[\s\S]*?\]\]/g, ''); else stack.pop(); }
  const shape = n => `{ c = "${n.class}", n = "${n.name}", k = {${n.kids.map(shape)}} }`;
  for (const game of [true, false]) { const state = await LuauState.createAsync(), [text] = await state.loadstring(`${near('../../wildbound-plugins/test_studio.luau')}\n${json}\nlocal GAME, Random, Vector2 = ${game}, { new = function() return {} end }, { new = pack }\n${Object.entries(sources).map(([n, s]) => `loaders["${n}"] = function(script) ${s}\nend`).join('\n')}
    local function build(t) local o = make(t.c) o.Name = t.n for _, k in t.k do build(k).Parent = o end return o end local pluginScript = build(${shape(root.kids[0])}) local function start() go(function() loaders.WorldStudio(pluginScript) end) end\n${near('test_plugin.luau')}`, 'plugin', true)(); console.log(`plugin ${game ? 'in Wildbound' : 'elsewhere'}: ok, ${text}`); }
}
process.exit(0);
