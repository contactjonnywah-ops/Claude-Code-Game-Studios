// Run: npm install --no-save luau-web acorn && node build.mjs && node test.mjs [rocks [1 | 2 | kind] | limits [1 to 8] | plugin | game | paint | paintgame | edits]   The parts can run side by side.
// rocks: the plugin makes the browser's rocks, and they break the same way. limits: the smallest and largest fit Roblox's meshes and their pictures. plugin, game: the built plugin's buttons, elsewhere and in Wildbound, and a rock that comes apart, in Studio and for players.
// paint, paintgame: a set of variations, and the brush, elsewhere and in Wildbound.
// edits: put into the game's own script, and taken out again to the letter. Needs KIT=path to the plugin kit's reference/src.
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { LuauState } from 'luau-web';
import { js, luau } from './generator.mjs';
const near = f => readFileSync(new URL(f, import.meta.url), 'utf8'), [part, only] = process.argv.slice(2);
const run = async (code, name) => { if (process.env.DUMP) writeFileSync(process.env.DUMP, code); const state = await LuauState.createAsync(), [out] = await state.loadstring(code, name, true)(); return out; };

const sum = a => { let s = 0; a.forEach((v, i) => s += v * (i % 7 + 1)); return s; };
async function rocks() {
  const all = Object.keys(js.ROCKS), kinds = only === '1' || only === '2' ? all.filter((_, i) => i % 2 == only - 1) : only ? [only] : all;
  const out = await run(`local loaded, script = {}, { Parent = setmetatable({}, { __index = function(_, k) return k end }) } local function mod(n, f) loaded[n] = f(function(m) return loaded[m] end) end
    mod("Lists", function(require) ${near('../../roblox-town-studio/plugin/Lists.luau')} end) mod("core", function(require) ${luau().core} end) local S, all = loaded.Lists.town, {}
    local function add(o, m) local a, n = 0, 0 for _, q in m.v do for _, x in q do a += x * (n % 7 + 1) n += 1 end end local b = 0 for i, x in m.i do b += x * ((i - 1) % 7 + 1) end for _, x in { #m.v, a, #m.i, b } do table.insert(o, x) end end
    for _, kind in { ${kinds.map(k => `"${k}"`)} } do local g = S.grow(S.design(kind, 3)) local o = { g.top, #g.solids, #g.ores }
      for _, s in g.solids do add(o, s.mesh) end for _, m in g.ores do add(o, m) end
      local b = S.Break.new(g, S.LANDS.slope, 5) b:crack() table.insert(o, #b.list) for _, p in b.list do add(o, p.m) table.insert(o, p.V) end
      for i = 1, 5 do b:strike({ g.d.width / 2, 2, 0 }) for _ = 1, 4 do b:step(1 / 30) end for _, q in b.b do if not q.held then table.insert(o, q.x + 2 * q.y + 3 * q.z + q.qx + 2 * q.qw) end end end
      table.insert(all, table.concat(o, " ")) end return table.concat(all, "\\n")`, 'rocks');
  out.split('\n').forEach((row, k) => { const kind = kinds[k], g = js.grow(js.design(kind, 3)), want = [g.top, g.solids.length, g.ores.length], add = m => want.push(m.v.length, sum(m.v.flat()), m.i.length, sum(m.i));
    g.solids.forEach(s => add(s.mesh)); g.ores.forEach(add); const b = new js.Break(g, js.LANDS.slope, 5); b.crack(); want.push(b.list.length); for (const p of b.list) { add(p.m); want.push(p.V); } const still = want.length;
    for (let i = 0; i < 5; i++) { b.strike([g.d.width / 2, 2, 0]); for (let j = 0; j < 4; j++) b.step(1 / 30); for (const q of b.b) if (!q.held) want.push(q.x + 2 * q.y + 3 * q.z + q.qx + 2 * q.qw); }
    const got = row.split(' ').map(Number); assert.equal(got.length, want.length, `${kind}: ${got.length} numbers, not ${want.length}`); got.forEach((v, i) => assert.ok(Math.abs(v - want[i]) < (i >= still ? .05 : 1e-3 * Math.max(1, Math.abs(want[i]))), `${kind}: number ${i} of ${want.length} is ${v}, not ${want[i]}`)); });
  console.log(`rocks: the same as in the browser: ${kinds.join(', ')}`);
}

const other = near('../../roblox-postfx-studio/plugin/test_studio.luau'), json = other.slice(other.indexOf('local JSON = {}'), other.indexOf('local game = make'));
const [more, tests] = near('test_plugin.luau').split('--- the plugin'), before = `${near('../../wildbound-plugins/test_studio.luau')}\n${json}\n${near('../../roblox-tree-studio/plugin/test_plugin.luau').split('--- the plugin')[0].replaceAll('Tree Studio', 'Rock Studio')}\n${more}`;
function built() { // the plugin, taken out of its file
  const root = { kids: [] }, stack = [root], sources = {};
  for (const m of near('RockStudio.rbxmx').matchAll(/<Item class="(\w+)"|<string name="Name">([^<]*)<|<!\[CDATA\[([\s\S]*?)\]\]>|(<\/Item>)/g)) { const top = stack.at(-1); if (m[1]) { const n = { class: m[1], kids: [] }; top.kids.push(n); stack.push(n); } else if (m[2] != null) top.name = m[2]; else if (m[3] != null) sources[(['Core', 'Pictures'].includes(stack.at(-2).name) ? `${stack.at(-2).name}/` : '') + top.name] = m[3]; else stack.pop(); }
  const shape = n => `{ c = "${n.class}", n = "${n.name}", k = {${n.kids.map(shape)}} }`;
  return `${Object.entries(sources).map(([n, s]) => `loaders["${n}"] = function(script) ${s}\nend`).join('\n')}\nlocal function build(t) local o = make(t.c) o.Name = t.n for _, k in t.k do build(k).Parent = o end return o end local pluginScript = build(${shape(root.kids[0])})\n`;
}
async function limits() { // small, and everything at its most: Roblox takes 20,000 triangles a mesh, and every corner needs a place in the picture that no other chart has
  const kinds = Object.keys(js.ROCKS).filter((_, i) => !only || i % 8 == only - 1);
  console.log(`limits: ok, ${await run(`local GAME, PAINT, ALLOWED = false, false, false\n${before}\n${built()} local Shapes = require(pluginScript.Shapes) local S, worst = Shapes.S, 0
    for _, kind in { ${kinds.map(k => `"${k}"`)} } do for _, most in { false, true } do local d = S.design(kind, 7) for key, s in S.SLIDERS do if most and (s[6] == "shape" or s[6] == "ore") and key ~= "lean" and key ~= "depth" and key ~= "round" then d[key] = s[3] elseif not most and (key == "width" or key == "height" or key == "detail" or key == "amount") then d[key] = s[2] end end if most then d.pieces = 36 d.ores = if kind == "rock" then "drops" else d.ores end
      local g = Shapes.grow(Shapes.clean(d)) local list = Shapes.pieces(g, S.shatter(g)) local stone, clear = Shapes.whole(g) assert(#list > 0)
      for i, sheet in { stone, clear or stone } do worst = math.max(worst, #sheet.tris / 3) assert(#sheet.tris / 3 <= 20000, \`{kind}: {#sheet.tris / 3} triangles in sheet {i}\`) for _, c in sheet.corners do assert(c[7] >= 0 and c[7] <= 1 and c[8] >= 0 and c[8] <= 1, "outside the picture") end end
      for _, p in list do assert(#p.sheet.tris / 3 <= 20000, "a piece is too big") for _, c in p.sheet.corners do assert(c[7] >= 0 and c[7] <= 1 and c[8] >= 0 and c[8] <= 1, "a piece outside the picture") end end
      local N = 256 local owner = buffer.create(N * N * 2) local n = 0 -- whole triangles of the charts, by the middle of the picture's points
      for _, s in g.solids do local v, t = s.mesh.v, s.mesh.i if not v[1][14] then continue end for i = 1, #t, 3 do n = n % 60000 + 1 local A, B, C = v[t[i] + 1], v[t[i + 1] + 1], v[t[i + 2] + 1] local x, y = (A[14] + B[14] + C[14]) / 3, (A[15] + B[15] + C[15]) / 3 assert(y < 1 - 24 / 1024, "a chart in the strips")
        local area = (B[14] - A[14]) * (C[15] - A[15]) - (B[15] - A[15]) * (C[14] - A[14]) if math.abs(area) < 1e-9 then continue end
        for px = math.ceil(math.min(A[14], B[14], C[14]) * N), math.floor(math.max(A[14], B[14], C[14]) * N) do for py = math.ceil(math.min(A[15], B[15], C[15]) * N), math.floor(math.max(A[15], B[15], C[15]) * N) do local X, Y = px / N, py / N
          local p, q = ((B[14] - X) * (C[15] - Y) - (B[15] - Y) * (C[14] - X)) / area, ((C[14] - X) * (A[15] - Y) - (C[15] - Y) * (A[14] - X)) / area if p > 1e-3 and q > 1e-3 and p + q < 1 - 1e-3 then local at = (py * N + px) * 2 assert(buffer.readu16(owner, at) == 0, \`{kind}: two charts in one place\`) buffer.writeu16(owner, at, n) end end end end end
    end end return \`at most {worst} triangles: ${kinds.join(', ')}\``, 'limits')}`);
}
async function plugin(game, paint = false) {
  console.log(`${paint ? 'brush' : 'plugin'} ${game ? 'in Wildbound' : 'elsewhere'}: ok, ${await run(`local GAME, PAINT, ALLOWED = ${game}, ${paint}, false\n${before}\n${built()}${tests}`, 'plugin')}`);
}
async function edits() {
  const kit = process.env.KIT; if (!kit) return console.log('edits: needs KIT=path to reference/src'); const text = s => `"${s.replace(/[\\"]/g, '\\$&').replaceAll('\n', '\\n')}"`, old = readFileSync(`${kit}/StarterPlayerScripts/GameCoreClient.client.lua`, 'utf8').replace(/\r/g, '');
  const now = await run(`local GAME, ALLOWED = true, false\n${before}\n${built()} services.StarterPlayer = make("StarterPlayer") services.StarterPlayer.Parent = game folder("StarterPlayerScripts", services.StarterPlayer)
    local old, o = ${text(old)}, make("Script") o.Name, o.Source, o.Parent = "GameCoreClient", old, services.StarterPlayer.StarterPlayerScripts
    local Game = require(pluginScript.Game) local why = Game.install() assert(why == nil, why) assert(Game.installed()) local now = o.Source assert(Game.update() == nil) why = Game.remove() assert(why == nil, why) assert(o.Source == old, "it was not put back") assert(not Game.installed()) return now`, 'edits');
  assert.notEqual(now, old); (await LuauState.createAsync()).loadstring(now, 'GameCoreClient', true); console.log('edits: ok, 1 script edited, still valid, and put back to the letter');
}
if (!part || part === 'rocks') await rocks(); if (!part || part === 'limits') await limits(); if (!part || part === 'plugin') await plugin(false); if (!part || part === 'game') await plugin(true); if (!part || part === 'paint') await plugin(false, true); if (!part || part === 'paintgame') await plugin(true, true); if (!part || part === 'edits') await edits();
process.exit(0);
