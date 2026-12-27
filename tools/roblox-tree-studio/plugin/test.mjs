// Run: npm install --no-save luau-web acorn && node build.mjs && node test.mjs [trees [wood] | plugin | game | paint | paintgame | edits]   The parts can run side by side.
// trees: the plugin grows the browser's trees, and they fall the same way. plugin, game: the built plugin's buttons, elsewhere and in Wildbound, and a tree that is chopped, falls and comes apart.
// paint, paintgame: a set of variations, and the brush, elsewhere and in Wildbound.
// edits: put into the game's own scripts, and taken out again to the letter. Needs KIT=path to the plugin kit's reference/src.
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { LuauState } from 'luau-web';
import { js, luau } from './generator.mjs';
const near = f => readFileSync(new URL(f, import.meta.url), 'utf8'), [part, only] = process.argv.slice(2);
const run = async (code, name) => { if (process.env.DUMP) writeFileSync(process.env.DUMP, code); const state = await LuauState.createAsync(), [out] = await state.loadstring(code, name, true)(); return out; };

async function trees() {
  const woods = only ? [only] : Object.keys(js.WOODS), own = luau(), sum = a => { let s = 0; a.forEach((v, i) => s += v * (i % 7 + 1)); return s; };
  const out = await run(`local loaded, script = {}, { Parent = setmetatable({}, { __index = function(_, k) return k end }) } local function mod(n, f) loaded[n] = f(function(m) return loaded[m] end) end
    mod("Lists", function(require) ${near('../../roblox-town-studio/plugin/Lists.luau')} end) mod("core", function(require) ${own.core} end) local S, all = loaded.Lists.town, {}
    local function sum(a) local s = 0 for i, v in a do s += v * ((i - 1) % 7 + 1) end return s end
    for _, w in { ${woods.map(w => `"${w}"`)} } do local g = S.grow(S.design(w, 3)) local f = S.Fall.new(g, S.LANDS.slope) local o = { g.top, #g.cards, #f.b }
      for _, m in { S.trunkMesh(g, f.pieces, 1), S.branchMesh(g, 1), S.leafMesh(g) } do for _, x in { #m.v, sum(m.v), #m.i, sum(m.i) } do table.insert(o, x) end end
      f.fine = 4 f:fell(f.pieces[1], { y = 2.4, n = 1, marks = {}, seed = 7 }, { -1, 0 }) for i = 1, 24 do f:step(1 / 30, 0.5) if i % 8 == 0 then local b = f.b[2] for _, x in { b.x, b.y, b.z, b.qx, b.qy, b.qz, b.qw } do table.insert(o, x) end end end
      table.insert(all, table.concat(o, " ")) end return table.concat(all, "\\n")`, 'trees');
  out.split('\n').forEach((row, k) => { const w = woods[k], g = js.grow(js.design(w, 3)), f = new js.Fall(g, js.LANDS.slope), want = [g.top, g.cards.length, f.b.length];
    for (const m of [js.trunkMesh(g, f.pieces, 1), js.branchMesh(g, 1), js.leafMesh(g)]) want.push(m.v.length, sum(m.v), m.i.length, sum(m.i));
    f.fine = 4; f.fell(f.pieces[0], { y: 2.4, n: 1, marks: [], seed: 7 }, [-1, 0]); for (let i = 1; i < 25; i++) { f.step(1 / 30, .5); if (i % 8 === 0) { const b = f.b[1]; want.push(b.x, b.y, b.z, b.qx, b.qy, b.qz, b.qw); } }
    const got = row.split(' ').map(Number); assert.equal(got.length, want.length); got.forEach((v, i) => assert.ok(Math.abs(v - want[i]) < (i > 14 ? .02 : 1e-3 * Math.max(1, Math.abs(want[i]))), `${w}: number ${i} is ${v}, not ${want[i]}`)); });
  console.log(`trees: the same as in the browser: ${woods.join(', ')}`);
}

const other = near('../../roblox-postfx-studio/plugin/test_studio.luau'), json = other.slice(other.indexOf('local JSON = {}'), other.indexOf('local game = make')), studio = `${near('../../wildbound-plugins/test_studio.luau')}\n${json}\n`;
function built() { // the plugin, taken out of its file
  const root = { kids: [] }, stack = [root], sources = {};
  for (const m of near('TreeStudio.rbxmx').matchAll(/<Item class="(\w+)"|<string name="Name">([^<]*)<|<!\[CDATA\[([\s\S]*?)\]\]>|(<\/Item>)/g)) { const top = stack.at(-1); if (m[1]) { const n = { class: m[1], kids: [] }; top.kids.push(n); stack.push(n); } else if (m[2] != null) top.name = m[2]; else if (m[3] != null) sources[(['Core', 'Pictures'].includes(stack.at(-2).name) ? `${stack.at(-2).name}/` : '') + top.name] = m[3]; else stack.pop(); }
  const shape = n => `{ c = "${n.class}", n = "${n.name}", k = {${n.kids.map(shape)}} }`;
  return `${Object.entries(sources).map(([n, s]) => `loaders["${n}"] = function(script) ${s}\nend`).join('\n')}\nlocal function build(t) local o = make(t.c) o.Name = t.n for _, k in t.k do build(k).Parent = o end return o end local pluginScript = build(${shape(root.kids[0])})\n`;
}
async function plugin(game, paint = false) {
  const [before, after] = near('test_plugin.luau').split('--- the plugin');
  console.log(`${paint ? 'brush' : 'plugin'} ${game ? 'in Wildbound' : 'elsewhere'}: ok, ${await run(`${studio}local GAME, PAINT, ALLOWED = ${game}, ${paint}, false\n${before}\n${built()}${after}`, 'plugin')}`);
}
async function edits() {
  const kit = process.env.KIT; if (!kit) return console.log('edits: needs KIT=path to reference/src'); const text = s => `"${s.replace(/\r/g, '').replace(/[\\"]/g, '\\$&').replaceAll('\n', '\\n')}"`;
  const files = [['ServerScriptService', 'Forest', `${kit}/ServerScriptService/Forest.lua`], ['StarterPlayerScripts', 'GameCoreClient', `${kit}/StarterPlayerScripts/GameCoreClient.client.lua`]].map(f => [...f.slice(0, 2), readFileSync(f[2], 'utf8').replace(/\r/g, '')]);
  const out = (await run(`${studio}local GAME, ALLOWED = true, false\n${near('test_plugin.luau').split('--- the plugin')[0]}\n${built()} for _, n in { "ServerScriptService", "StarterPlayer" } do services[n] = make(n) services[n].Parent = game end folder("StarterPlayerScripts", services.StarterPlayer) folder("TreeModels", services.ServerStorage)
    local scripts = { ${files.map(([, n, s]) => `{ "${n}", ${text(s)} }`).join(', ')} } for i, s in scripts do local o = make("Script") o.Name, o.Source, o.Parent = s[1], s[2], if i == 1 then services.ServerScriptService else services.StarterPlayer.StarterPlayerScripts s[3] = o end
    local Game = require(pluginScript.Game) local why = Game.install() assert(why == nil, why) assert(Game.installed()) local now = { scripts[1][3].Source, scripts[2][3].Source } assert(Game.update() == nil) why = Game.remove() assert(why == nil, why) for _, s in scripts do assert(s[3].Source == s[2], s[1] .. " was not put back") end assert(not Game.installed()) return table.concat(now, "\\u{1}")`, 'edits')).split('\u0001');
  const state = await LuauState.createAsync(); out.forEach((s, i) => { assert.notEqual(s, files[i][2]); state.loadstring(s, files[i][1], true); }); console.log('edits: ok, 2 scripts edited, still valid, and put back to the letter');
}
if (!part || part === 'trees') await trees(); if (!part || part === 'plugin') await plugin(false); if (!part || part === 'game') await plugin(true); if (!part || part === 'paint') await plugin(false, true); if (!part || part === 'paintgame') await plugin(true, true); if (!part || part === 'edits') await edits();
process.exit(0);
