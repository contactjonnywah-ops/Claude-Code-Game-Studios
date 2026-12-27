// Run: npm install --no-save luau-web acorn && node build.mjs && node test.mjs [people | moves | plugin | game]
// people: the plugin draws the browser's people. moves: they move the same, and the game script runs. plugin, game: the built plugin's buttons, elsewhere and in Wildbound.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { LuauState } from 'luau-web';
import { js, luau } from './generator.mjs';
const near = f => readFileSync(new URL(f, import.meta.url), 'utf8'), [part] = process.argv.slice(2), jobs = Object.keys(js.JOBS);
const mods = list => `local tostring_ = tostring local function tostring(v) assert(type(v) ~= "table", "a table as text") return tostring_(v) end local loaded, script = {}, { Parent = setmetatable({}, { __index = function(_, k) return k end }) } local function mod(n, f) loaded[n] = f(function(m) return loaded[m] end) end\n${Object.entries(list).map(([n, s]) => `mod("${n}", function(require) ${s} end)`).join('\n')}\n`;
const run = async (code, name) => { const state = await LuauState.createAsync(), [out] = await state.loadstring(code, name, true)(); return out; }, close = (a, b) => Math.abs(a - b) < 1e-3 * Math.max(1, Math.abs(b));
const numbers = who => { const f = js.drawFolk(who), out = [f.tall, f.wide]; for (const n of ['body', 'head', 'right', 'left', 'lids']) for (const k of Object.keys(f.kits[n].mats).sort()) { const g = f.kits[n].mats[k]; let s = 0, t = 0; g.v.forEach((v, i) => { assert.ok(Number.isFinite(v)); s += v * (i % 7 + 1); }); g.i.forEach((v, i) => { t = (t * 31 + v + i) % 1000003; }); out.push(g.v.length, g.i.length, s, t); } return out; };

async function people() {
  const list = [1, 2, 3].flatMap(seed => jobs.map(job => [job, seed])), out = await run(`${mods({ Lists: near('../../roblox-town-studio/plugin/Lists.luau'), ...luau() })} local L = loaded.Lists local S, all = L.town, {}
    for _, e in { ${list.map(([j, s]) => `{ "${j}", ${s} }`)} } do local who, code = S.someone(e[1], e[2]), {} for i, k in S.KEYS do code[i] = tostring(who[k]) end local f = S.drawFolk(who) local o = { table.concat(code, "."), f.tall, f.wide }
      for _, n in { "body", "head", "right", "left", "lids" } do for _, m in L.entries(f.kits[n].mats) do local s, t = 0, 0 for i, v in m[2].v do s += v * ((i - 1) % 7 + 1) end for i, v in m[2].i do t = (t * 31 + v + i - 1) % 1000003 end for _, x in { #m[2].v, #m[2].i, s, t } do table.insert(o, x) end end end table.insert(all, table.concat(o, " ")) end
    local sum = 0 for i, v in S.brushwork() do sum = (sum * 31 + v) % 1000003 end table.insert(all, tostring(sum)) return table.concat(all, "\\n")`, 'people'), rows = out.split('\n');
  list.forEach(([job, seed], i) => { const who = js.someone(job, seed), [code, ...got] = rows[i].split(' '), want = numbers(who); assert.equal(code, js.codeOf(who)); assert.deepEqual(js.whoFrom(code), who); assert.equal(got.length, want.length, `${job} ${seed}`); got.forEach((g, k) => assert.ok(close(+g, want[k]), `${job} ${seed}: number ${k} is ${g}, not ${want[k]}`)); });
  assert.equal(+rows.at(-1), js.brushwork().reduce((s, v) => (s * 31 + v) % 1000003, 0)); console.log(`people: the same ${list.length} as in the browser, and the same picture`);
}

async function moves() {
  const idles = ['calm', 'wave', 'toast', 'work', 'sweep', 'play', 'read'], own = near('Moves.luau'), fn = own.slice(own.indexOf('local function jump'), own.indexOf('local function turned')), times = Array.from({ length: 60 }, (_, i) => i * .37), out = await run(`${fn} local out = {} for _, idle in { ${idles.map(i => `"${i}"`)} } do for i = 0, 59 do for _, talk in { false, true } do local o, shut = moves(idle, i * .37, 5, talk) table.insert(out, table.concat({ o.Body[1], o.Body[2], o.Body[3], o.Head[1], o.Head[2], o.Head[3], o.Right[1], o.Right[2], o.Right[3], o.Left[1], o.Left[2], o.Left[3], shut and 1 or 0 }, " ")) end end end return table.concat(out, "\\n")`, 'moves');
  const rows = out.split('\n'); let n = 0; for (const idle of idles) for (const t of times) for (const talk of [false, true]) { const o = js.moves(idle, t, 5, talk), want = [o.body, o.head, o.right, o.left].flat().concat(o.lids ? 1 : 0); rows[n++].split(' ').forEach((g, i) => assert.ok(close(+g, want[i]), `${idle} at ${t}`)); } console.log(`moves: the same ${n} poses as in the browser`);
}

async function plugin(game) {
  const other = near('../../roblox-postfx-studio/plugin/test_studio.luau'), json = other.slice(other.indexOf('local JSON = {}'), other.indexOf('local game = make')), root = { kids: [] }, stack = [root], sources = {};
  for (const m of near('TownsfolkStudio.rbxmx').matchAll(/<Item class="(\w+)"|<string name="Name">([^<]*)<|<!\[CDATA\[([\s\S]*?)\]\]>|(<\/Item>)/g)) { const top = stack.at(-1); if (m[1]) { const n = { class: m[1], kids: [] }; top.kids.push(n); stack.push(n); } else if (m[2] != null) top.name = m[2]; else if (m[3] != null) sources[(stack.at(-2).name === 'Core' ? 'Core/' : '') + top.name] = m[3]; else stack.pop(); }
  const link = /for _, folk in ipairs[\s\S]*?\nend(?=\n)/.exec(sources.TownsfolkStudio)[0], shape = n => `{ c = "${n.class}", n = "${n.name}", k = {${n.kids.map(shape)}} }`, [before, after] = near('test_plugin.luau').split('start() widget'), kit = process.env.KIT && game ? readFileSync(`${process.env.KIT}/ServerScriptService/VendorServer.server.lua`, 'utf8').replace(/\r/g, '') : '';
  const code = `${near('../../wildbound-plugins/test_studio.luau')}\n${json}\nlocal GAME, ALLOWED, VENDOR = ${game}, false, [====[\n${kit}]====]\n${before}\n${Object.entries(sources).map(([n, s]) => `loaders["${n}"] = function(script) ${s}\nend`).join('\n')}
    local function runMoves(script) ${near('Moves.luau')}\nend
    local function loadLink(text, Vendors, open) local game = game assert(text == [[${link}]], text) ${link} return true end
    local function build(t) local o = make(t.c) o.Name = t.n for _, k in t.k do build(k).Parent = o end return o end local pluginScript = build(${shape(root.kids[0])}) local function start() go(function() loaders.TownsfolkStudio(pluginScript) end) end\nstart() widget${after}`;
  if (process.env.DUMP) (await import('node:fs')).writeFileSync(process.env.DUMP, code); console.log(`plugin ${game ? 'in Wildbound' : 'elsewhere'}: ok, ${await run(code, 'plugin')}`);
}
if (!part || part === 'people') await people(); if (!part || part === 'moves') await moves(); if (!part || part === 'plugin') await plugin(false); if (!part || part === 'game') await plugin(true);
process.exit(0);
