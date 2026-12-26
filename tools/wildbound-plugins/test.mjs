// Run: npm install --no-save luau-web && node build.mjs && node test.mjs [part]   Runs the built plugins in a stand-in for Studio.
// KIT=path to the plugin kit's reference/src also checks them against the game's real data.
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { LuauState } from 'luau-web';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), bare = s => s.replace(/--\[\[[\s\S]*?\]\]/g, ''), want = process.argv[2];
const load = file => { const root = { kids: [] }, stack = [root], sources = {}; // the built file, as a tree
  for (const m of read(file).matchAll(/<Item class="(\w+)"|<string name="Name">([^<]*)<|<!\[CDATA\[([\s\S]*?)\]\]>|(<\/Item>)/g)) { const top = stack.at(-1); if (m[1]) { const n = { class: m[1], kids: [] }; top.kids.push(n); stack.push(n); } else if (m[2] != null) top.name = m[2]; else if (m[3] != null) sources[top.name] = m[3]; else stack.pop(); }
  const shape = n => `{ c = "${n.class}", n = "${n.name}", k = {${n.kids.map(shape)}} }`, top = root.kids[0];
  return `${Object.entries(sources).map(([n, s]) => `loaders["${n}"] = function(script) ${bare(s)}\nend`).join('\n')}
    local function build(t) local o = make(t.c) o.Name = t.n for _, k in t.k do build(k).Parent = o end return o end local pluginScript = build(${shape(top)}) local core = pluginScript.Core
    local function start() go(function() loaders["${top.name}"](pluginScript) end) end\n`; };
const kit = process.env.KIT, game = f => readFileSync(`${kit}/${f}.lua`, 'utf8'), long = s => `[====[\n${s.replace(/\r/g, '')}]====]`;
const real = kit ? ['Mainland', 'Caves', 'BattleScene', 'WildZones'].map(n => `REAL.${n} = function(script) ${bare(readFileSync(`${kit}/GameCore/Data/${n}.lua`, 'utf8'))}\nend`).join('\n') : '';
const extra = { painter: read('test_land.luau'), looks: read('test_light.luau'), dresser: `${read('test_light.luau')}\n${read('test_frames.luau')}` };
const run = async (name, file, script, more = out => out) => { if (want && want !== name) return; const state = await LuauState.createAsync(), t = Date.now(); const code = `${read('test_studio.luau')}\n${extra[name] ?? ''}\n${load(file)}\nlocal REAL = {}\n${real}\n${read(script)}`; const out = (await state.loadstring(code, name, true)().catch(e => { const at = +String(e).match(/:(\d+):(?!.*:\d+:)/s)?.[1]; throw new Error(`${name}: ${e}\n${code.split('\n')[at - 1]?.slice(0, 600)}`); }))[0]; console.log(`${name}: ok, ${await more(out)} (${((Date.now() - t) / 1000).toFixed(1)} s)`); return out; };
await run('doctor', 'MapDoctor.rbxmx', 'test_doctor.luau');
await run('painter', 'GroundPainter.rbxmx', 'test_painter.luau');
await run('intake', 'ModelIntake.rbxmx', 'test_intake.luau');
await run('dresser', 'SetDresser.rbxmx', 'test_dresser.luau');
await run('core', 'MapDoctor.rbxmx', 'test_core.luau', async out => { const [log] = out.split('\u0001'), s = await LuauState.createAsync(); // the log is real Luau, and gives the old and new text back exactly
  const [t] = await s.loadstring(`local l = (function() ${log} end)() return table.concat({ #l, l[1].what, l[1].old, l[1].new, l[1].script, l[1].when, l[2].new }, "|")`, 'log', true)(); assert.equal(t, '2|the "pop" sound|1 -- 50% (sure)|7 -- 60%\n(%1)|ReplicatedStorage.Config|2026-12-27 14:05|C = 5'); return 'edits, log, undo, data, protected land'; });
if (kit && existsSync(kit)) await run('real', 'MapDoctor.rbxmx', 'test_real.luau');
if (kit && existsSync(kit)) { const files = ['ZoneLooks', 'DayCycle'], old = files.map(n => game(`GameCore/Data/${n}`).replace(/\r/g, ''));
  extra.looks += `\nlocal TEXT = { ${files.map((n, i) => `${n} = ${long(old[i])}`).join(', ')} }\nlocal SKY = function() ${bare(game('StarterPlayerScripts/ZoneSky.client'))}\nend\n${files.map((n, i) => `local READ_${n} = function(script) ${bare(old[i])}\nend`).join('\n')}`;
  await run('looks', 'ZoneLookStudio.rbxmx', 'test_looks.luau', async out => { const [words, looks, day] = out.split('\u0001'), s = await LuauState.createAsync(); // the saved files are real Luau, and only what was tuned is different
    const flat = async t => JSON.parse((await s.loadstring(`local Color3 = { fromHex = function(h) return h end } local out = {} local function walk(v, at) if type(v) == "table" then for k, x in v do walk(x, at .. "/" .. tostring(k)) end elseif type(v) ~= "function" then table.insert(out, string.format("%q:%q", at, tostring(v))) end end walk((function() ${bare(t)} end)(), "") return "{" .. table.concat(out, ",") .. "}"`, 'saved', true)())[0]);
    const differ = async (a, b) => { const x = await flat(a), y = await flat(b); return Object.keys({ ...x, ...y }).filter(k => x[k] !== y[k]).sort().map(k => `${k.slice(1)} ${x[k]} ${y[k]}`); };
    assert.deepEqual(await differ(old[0], looks), ['zones/forest/air/Density 0.48 0.3', 'zones/forest/air/StartDistance 200 380', 'zones/forest/bloom/Intensity undefined 1', 'zones/forest/bloom/Size undefined 40', 'zones/forest/bloom/Threshold undefined 1.5', 'zones/forest/drift/motes/1/rise undefined 0.5', 'zones/forest/light/ColorShift_Top F6EDC4 406080']); assert.deepEqual(await differ(old[1], day), ['looks/dusk/Brightness/1 0.85 1.5']); assert.equal(looks.split('\n').filter((l, i) => l !== old[0].split('\n')[i]).length, 3); return words; }); }
if (kit && existsSync(kit)) { const old = game('GameCore/Data/Mainland').replace(/\r/g, ''); extra.data = `${read('test_light.luau')}\n${read('test_frames.luau')}\nlocal TEXT = ${long(old)}`;
  await run('data', 'WorldDataEditor.rbxmx', 'test_data.luau', async out => { const [words, now] = out.split('\u0001'), s = await LuauState.createAsync(); // one of each kind was moved: only those numbers differ, and the file is real Luau
    const flat = async t => JSON.parse((await s.loadstring(`local out = {} local function walk(v, at) if type(v) == "table" then for k, x in v do walk(x, at .. "/" .. tostring(k)) end elseif type(v) ~= "function" then table.insert(out, string.format("%q:%q", at, tostring(v))) end end local M = (function() ${bare(t)} end)() assert(M.zoneAt(-572, 452) == "meadow") walk(M, "") return "{" .. table.concat(out, ",") .. "}"`, 'saved', true)())[0]);
    const a = await flat(old), b = await flat(now), differ = Object.keys({ ...a, ...b }).filter(k => a[k] !== b[k]).sort().map(k => `${k.slice(1)} ${a[k]} ${b[k]}`);
    assert.deepEqual(differ, ['areas/meadow/2/1 252 312', 'areas/meadow/2/2 -764 -724', 'bridges/2/1 1383.3 1423.3', 'bridges/2/2 -1045.8 -1015.8', 'bridges/2/3 8.5 20', 'bridges/2/4 1608 1648', 'bridges/2/5 -963.2 -933.2', 'bridges/2/6 10.3 20', 'forage/fern/3/1 5108 5128', 'forage/fern/3/2 908 928', 'posts/ruins/1 4788.8 4808.8', 'posts/ruins/2 4934.8 4944.8', 'signs/2/2 1070.6 1090.6', 'signs/2/3 -4130.3 -4110.3', 'signs/2/4 0.42 0.17', 'signs/2/5 -0.91 -0.99', 'trees/fern/170/1 ' + a['/trees/fern/170/1'] + ' ' + (+a['/trees/fern/170/1'] + 30), 'trees/fern/170/2 ' + a['/trees/fern/170/2'] + ' ' + (+a['/trees/fern/170/2'] - 10)]);
    assert.equal(now.split('\n').filter((l, i) => l !== old.split('\n')[i]).length, 6); return words; }); }
process.exit(0);
