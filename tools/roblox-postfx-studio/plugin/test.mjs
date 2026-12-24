// Run: npm install --no-save luau-web && node test.mjs [colours | commands]   Checks PostFXStudio.rbxmx: that its colours are those of ../index.html,
// and that the commands, undo, preview and panel work in a stand-in for Studio. Set API=path to a class list to check every property name too.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { LuauState } from 'luau-web';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), html = read('../index.html'), want = p => !process.argv[2] || process.argv[2] === p;
const cut = (a, b) => html.slice(html.indexOf(a), html.indexOf(b, html.indexOf(a)));
const js = new Function(`${cut('const TAU =', '\nconst RUNTIME')}${cut('/* ---------- Settings.', '/* ---------- Plants.')} return { FIELDS, LUTS, LOOKS, conform, look, grader, bake, b64, fit };`)();
const lua = v => v == null ? 'nil' : typeof v === 'string' ? JSON.stringify(v).replace(/\\u([0-9a-f]{4})/g, '\\u{$1}') : Array.isArray(v) ? `{${v.map(lua)}}` : typeof v === 'object' ? `{${Object.entries(v).map(([k, x]) => `[${JSON.stringify(k)}]=${lua(x)}`)}}` : String(v);
const bare = s => s.replace(/^--!strict\n/, '').replace(/--\[\[[\s\S]*?\]\]/g, '');
const same = (a, b, what) => { const A = Buffer.from(a, 'base64'), B = Buffer.from(b, 'base64'); let worst = 0; for (let i = 0; i < A.length; i++) worst = Math.max(worst, Math.abs(A[i] - B[i])); assert.equal(A.length, B.length, what); assert.ok(worst <= 1, `${what}: ${worst} steps apart`); };

if (want('colours')) {
  const state = await LuauState.createAsync(), own = js.bake(js.grader(js.conform({ temp: .4, bands: 3 }))), r = (s => () => (s = s * 16807 % 2147483647) / 2147483647)(77);
  const cases = [...Object.keys(js.LOOKS).map(js.look), ...Object.keys(js.LUTS).map(lut => js.conform({ lut, lutMix: .9 })), js.conform({ own: js.b64(own), lut: 'Your own', saturation: .2 })];
  for (let i = 0; i < 16; i++) cases.push(js.conform(Object.fromEntries(Object.entries(js.FIELDS).filter(([, f]) => ['colour', 'cel'].includes(f[0]) && typeof f[3] === 'number').map(([k, f]) => [k, f[3] + (f[4] - f[3]) * r()]).map(([k, v]) => [k, k === 'bands' ? Math.round(v) : v])))); // every number at once, anywhere in its range
  const out = await state.loadstring(`local Colour = (function() ${bare(read('Colour.luau'))} end)() local own, out = Colour.decode("${js.b64(own)}"), {}
    for i, p in ${lua(cases.map(({ own, ...p }) => p))} do local q, off = Colour.fit(p, own) table.insert(out, Colour.encode(Colour.bake(Colour.grader(p, own))) .. "|" .. table.concat(q, ",") .. "|" .. off) end return table.concat(out, "\\n")`, 'colours', true)();
  out[0].split('\n').forEach((line, i) => { const [lut, , off] = line.split('|'), p = cases[i]; same(lut, js.b64(js.bake(js.grader(p))), p.name + ' ' + p.lut + ' ' + i); assert.ok(Math.abs(off - js.fit(p).error) < .004, `fit ${i}: ${off} and ${js.fit(p).error}`); });
  console.log(`colours: ok, ${cases.length} looks match`);
}

if (want('commands')) {
  const root = { kids: [] }, stack = [root]; // the built file, as a tree
  for (const m of read('PostFXStudio.rbxmx').matchAll(/<Item class="(\w+)"|<string name="Name">([^<]*)<|<!\[CDATA\[([\s\S]*?)\]\]>|<bool name="Disabled">(\w+)<|(<\/Item>)/g)) { const top = stack.at(-1); if (m[1]) { const n = { class: m[1], kids: [] }; top.kids.push(n); stack.push(n); } else if (m[2] != null) top.name = m[2]; else if (m[3] != null) top.source = m[3]; else if (m[4]) top.disabled = m[4] === 'true'; else stack.pop(); }
  const sources = {}, shape = n => { if (n.source) sources[n.name] = n.source; return `{ c = "${n.class}", n = "${n.name}", off = ${!!n.disabled}, k = {${n.kids.map(shape)}} }`; }, tree = shape(root.kids[0]);
  const state = await LuauState.createAsync(), code = `${read('test_studio.luau').replace('local API = nil', () => process.env.API ? `local API = ${lua(JSON.parse(readFileSync(process.env.API)).c)}` : 'local API = nil')}
    ${Object.entries(sources).map(([n, s]) => `loaders.${n} = function(script) ${bare(s)}\nend`).join('\n')}
    loadPlugin(${tree})
    ${read('test_commands.luau')}`;
  const [lut, project, help] = (await state.loadstring(code, 'commands', true)())[0].split('\u0001'); same(lut, js.b64(js.bake(js.grader(js.conform({ ...js.LOOKS['Golden hour'], bloom: 1.2, temp: .1 })))), 'LUT in the place');
  const q = js.conform(JSON.parse(project).project); assert.equal(q.lut, 'Golden film'); assert.equal(q.temp, .1); assert.equal(q.moments.Hit, .5); // the browser app can open what a command saves
  for (const k in js.FIELDS) assert.ok(help.includes(`\n${k}: `), `help does not name ${k}`); if (process.env.HELP) console.log(help); console.log(`commands: ok, help is ${help.length} letters`);
}
