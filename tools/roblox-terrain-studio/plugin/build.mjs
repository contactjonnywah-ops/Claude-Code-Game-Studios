// Run: node build.mjs   Writes TerrainStudio.rbxmx from the Luau files here and the presets in ../index.html.
import { readFileSync, writeFileSync } from 'node:fs';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), html = read('../index.html');
const cut = (a, b) => { const i = html.indexOf(a), j = html.indexOf(b, i); if (i < 0 || j < 0) throw new Error(`index.html no longer has "${a}"`); return html.slice(i, j); };
const { FORMS, GLOBAL, FORM, BIOMES, PRESETS, preset } = new Function(`${cut('const NY = ', '/* ---------- Generator')}\n${cut('/* ---------- Project', '/* ---------- Volume state')}\nreturn { FORMS, GLOBAL, FORM, BIOMES, PRESETS, preset };`)();

const blend = (a, b) => '#' + [1, 3, 5].map(i => Math.round((parseInt(a.slice(i, i + 2), 16) + parseInt(b.slice(i, i + 2), 16)) / 2).toString(16).padStart(2, '0')).join('');
const data = JSON.stringify({ // lists, because Luau tables do not keep their order
  presets: Object.keys(PRESETS).map(n => [n, preset(n)]), forms: Object.entries(FORMS).map(([k, v]) => [k, ...v]), global: GLOBAL, form: FORM,
  biomes: Object.entries(BIOMES).map(([k, [name, a, b, c, d, ...rest]]) => [k, name, [blend(a, b), blend(c, d), ...rest.slice(0, 4)]]), // lava keeps Roblox's own colour
});
const item = (type, name, source, inside = '') => { if (source.includes(']]>')) throw new Error(`${name} must not contain ]]>`); return `<Item class="${type}" referent="${name}"><Properties><string name="Name">${name}</string><ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties>${inside}</Item>`; };
writeFileSync(new URL('TerrainStudio.rbxmx', import.meta.url), `<roblox version="4">${item('Script', 'TerrainStudio', read('plugin.luau'), item('ModuleScript', 'Generator', read('Generator.luau')) + item('ModuleScript', 'Data', `-- Written by build.mjs\nreturn [==[${data}]==]\n`))}</roblox>\n`);
