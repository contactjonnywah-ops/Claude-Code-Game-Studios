// Run: npm install --no-save luau-web acorn && node build.mjs && node test.mjs [pieces | parts | hill 0 | hill 1 | hill 2 | cliff 0 ... | tree 0 ... | plugin]
// pieces: every piece can be drawn and keeps to its size. parts: rooms of ordinary parts. hill, cliff, tree: a third of the open buildings of a town of Town Studio. plugin: the built plugin's buttons.
import { readFileSync, writeFileSync } from 'node:fs';
import { LuauState } from 'luau-web';
import { luau } from '../../roblox-town-studio/plugin/generator.mjs';
const near = f => readFileSync(new URL(f, import.meta.url), 'utf8'), town = '../../roblox-town-studio/plugin/', [part, third] = process.argv.slice(2);
const run = async (code, name) => { if (process.env.DUMP) return writeFileSync(process.env.DUMP, `local function main() ${code}\nend print(main())`); const state = await LuauState.createAsync(), [out] = await state.loadstring(code, name, true)(); console.log(out); };
const world = `${near('../../wildbound-plugins/test_studio.luau')}\n${near('test_world.luau')}\n`;
const mods = list => `local loaded = {} do local script = { Parent = setmetatable({}, { __index = function(_, k) return k end }) } local function mod(n, f) loaded[n] = f(function(m) return loaded[m] end) end\n${Object.entries(list).map(([n, s]) => `mod("${n}", function(require) ${s}\nend)`).join('\n')} end\n`;
const own = ['Pieces', 'Room', 'Layout'], from = (dir, names) => Object.fromEntries(names.map(n => [n, near(`${dir}${n}.luau`)]));

const pieces = () => { const { lib, kit } = luau(); return run(`${world}${mods({ ...from(town, ['Lists']), lib, kit, ...from(town, ['Shape']), ...from('', own) })} local Pieces, Layout, L = loaded.Pieces, loaded.Layout, loaded.Lists local seen, n, most = {}, 0, 0
  local function look(id) if seen[id] then return end seen[id] = true n += 1 local p = assert(Pieces.get(id), id) assert(#Pieces.title(id) > 2) local low, high, tris = { 1e9, 1e9, 1e9 }, { -1e9, -1e9, -1e9 }, 0 local chunks = loaded.Shape.meshes(Pieces.draw(id), {}) assert(#chunks <= 2, id .. " is more than a mesh and its glow")
    for _, c in chunks do tris += #c.tris / 3 for _, v in c.corners do for k = 1, 3 do assert(v[k] == v[k]) low[k], high[k] = math.min(low[k], v[k]), math.max(high[k], v[k]) end end end most = math.max(most, tris) assert(tris < 2500, id .. " " .. tris)
    local tall = if p.flue and string.find(id, ":") then tonumber(string.match(id, "%d+")) else p.h + 1.5 assert(high[2] < tall + 0.15 and low[2] > -0.8, id .. " height") assert(math.max(-low[1], high[1]) < p.w / 2 + 0.4 and math.max(-low[3], high[3]) < p.d / 2 + 0.7, id .. " is wider than it says") assert(chunks[1].key == loaded.Shape.meshes(Pieces.draw(id), {})[1].key) end
  for name, p in Pieces.P do if p.goods then for _, g in Pieces.goodsFor(name) do look(name .. ":" .. g[1]) end else look(name) if p.flue then look(name .. ":13") end end end
  for _, e in L.entries(Layout.ROOMS) do local r = e[2] for _, list in { r.first, r.more, r.hang, { r.rug } } do for _, id in list do look(id) end end if r.counter then look("counter:" .. r.counter) look("counterS:" .. r.counter) end end
  for name, kind in { ["Feed store"] = "feed", ["Tool store"] = "tools", ["Equipment store"] = "gear", ["Hall of Heroes"] = "heroes", Observatory = "science", ["Creature research lab"] = "lab", Alchemist = "alchemy", Forge = "forge", Blacksmith = "forge", ["Crafting shop"] = "crafts", Architect = "architect", Jeweller = "jewels", ["League of Explorers"] = "guild", Tavern = "tavern", ["Expeditions office"] = "maps", ["Town hall"] = "hall", ["Domed temple"] = "temple", Inn = "tavern", Bakery = "bakery", Bookshop = "books", ["Toy shop"] = "toys", Clockmaker = "clocks", ["Hat maker"] = "hats", ["Map maker"] = "maps", ["Boot maker"] = "tailor", ["Tea house"] = "tea", Shop = "grocer", Cottage = "home", ["Town house"] = "home", ["Training hall"] = "training", ["Trophy shop"] = "heroes", Glassblower = "jewels", ["Lens grinder"] = "science", Carpenter = "crafts", Fishmonger = "fish", Potter = "potter", ["Candle maker"] = "candles" } do assert(Layout.kindFor(name) == kind, name .. " is a " .. Layout.kindFor(name)) end
  return "pieces: " .. n .. " drawn, at most " .. most .. " triangles"`, 'pieces'); };
const rooms = (theme, third) => run(`${world}${mods({ ...from(town, ['Lists']), ...luau(), ...from(town, ['Shape', 'Solid', 'Town']), ...from('', own) })} local THEME, SEED, FROM, STEP, L_KINDS = "${theme}", 1, ${third}, 3, { "home", "feed", "forge", "tavern", "temple", "books", "bakery", "lab" } ${near('test_rooms.luau')}`, theme);
const plugin = () => {
  const root = { kids: [] }, stack = [root], sources = {};
  for (const m of near('RoomFurnisher.rbxmx').matchAll(/<Item class="(\w+)"|<string name="Name">([^<]*)<|<!\[CDATA\[([\s\S]*?)\]\]>|(<\/Item>)/g)) { const top = stack.at(-1); if (m[1]) { const n = { class: m[1], kids: [] }; top.kids.push(n); stack.push(n); } else if (m[2] != null) top.name = m[2]; else if (m[3] != null) sources[top.name] = m[3]; else stack.pop(); }
  const shape = n => `{ c = "${n.class}", n = "${n.name}", k = {${n.kids.map(shape)}} }`;
  return run(`${world}${Object.entries(sources).map(([n, s]) => `loaders["${n}"] = function(script) ${s}\nend`).join('\n')}
    local function build(t) local o = make(t.c) o.Name = t.n for _, k in t.k do build(k).Parent = o end return o end local pluginScript = build(${shape(root.kids[0])}) local function start() go(function() loaders.RoomFurnisher(pluginScript) end) end\n${near('test_plugin.luau')}`, 'plugin');
};
const all = { pieces, parts: () => rooms('parts', 0), plugin }; for (const t of ['hill', 'cliff', 'tree']) all[t] = async () => { for (const k of third ? [third] : [0, 1, 2]) await rooms(t, k); };
for (const n of part ? [part] : Object.keys(all)) await all[n]();
process.exit(0);
