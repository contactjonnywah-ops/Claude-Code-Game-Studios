// Run: node build.mjs   Writes PostFXStudio.rbxmx from the Luau files here and the settings, looks and game script in ../index.html.
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), html = read('../index.html');
const cut = (a, b) => { const i = html.indexOf(a), j = html.indexOf(b, i); if (i < 0 || j < 0) throw new Error(`index.html no longer has "${a}"`); return html.slice(i + a.length, j); };
const luau = id => cut(`<script type="text/plain" id="${id}">\n`, '</script>');
const { FIELDS, START, LUTS, LOOKS, MOMENTS } = new Function(`const TAU =${cut('const TAU =', '\nconst RUNTIME')}\n${cut('/* ---------- Settings. One table drives the panel, the project file and the Roblox export. ---------- */', '/* ---------- Plants.')} return { FIELDS, START, LUTS, LOOKS, MOMENTS };`)();
const kind = v => typeof v === 'boolean' ? 'boolean' : typeof v === 'number' ? 'number' : v[0] === '#' ? 'colour' : 'choice';
const data = { // lists, because Luau tables do not keep their order
  fields: Object.entries(FIELDS).map(([key, [tab, section, label, low, high, step]]) => { const k = kind(START[key]); return { key, tab, section, label, kind: k, start: START[key], ...(k === 'number' ? { low, high, step } : k === 'choice' ? { options: low || Object.keys(LUTS) } : {}) }; }),
  looks: Object.entries(LOOKS).map(([name, set]) => ({ name, set })), moments: MOMENTS,
};
const item = (type, name, source, more = '', inside = '') => { if (source?.includes(']]>')) throw new Error(`${name} must not contain ]]>`); return `<Item class="${type}" referent="${name}${type}"><Properties><string name="Name">${name}</string>${more}${source == null ? '' : `<ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString>`}</Properties>${inside}</Item>`; };
const game = item('Script', 'PostFX', luau('runtime'), '<bool name="Disabled">true</bool><token name="RunContext">2</token>', // switched on in the copy that goes into the place; 2 = Client
  item('ModuleScript', 'Rig', luau('rig')) + item('ModuleScript', 'Look', '-- Written by PostFX Studio\nreturn game:GetService("HttpService"):JSONDecode((script:WaitForChild("Settings") :: StringValue).Value)\n', '', item('StringValue', 'Settings', null)) + item('StringValue', 'Lut', null) + item('BindableEvent', 'Play', null));
const files = [read('Api.luau'), read('Colour.luau'), game, JSON.stringify(data)]; data.version = createHash('sha256').update(files.join()).digest('hex').slice(0, 8);
const api = item('ModuleScript', 'PostFXStudio', files[0], '', item('ModuleScript', 'Colour', files[1]) + game + item('ModuleScript', 'Data', `-- Written by build.mjs\nreturn [==[${JSON.stringify(data)}]==]\n`));
writeFileSync(new URL('PostFXStudio.rbxmx', import.meta.url), `<roblox version="4">${item('Script', 'PostFXStudioPlugin', read('plugin.luau'), '', api)}</roblox>\n`);
