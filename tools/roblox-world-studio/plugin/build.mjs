// Run: node build.mjs   Writes WorldStudio.rbxmx from the Luau files here and the presets, plants and names in ../index.html.
import { readFileSync, writeFileSync } from 'node:fs';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), html = read('../index.html');
const cut = (a, b) => { const i = html.indexOf(a), j = html.indexOf(b, i); if (i < 0 || j < 0) throw new Error(`index.html no longer has "${a}"`); return html.slice(i, j); };
const W = new Function(`${cut('const TAU =', '/* ---------- Terrain generator')}\n${cut('/* ---------- Landscapes', '/* ---------- Volume state')}\n${cut('/* ---------- Plants. Every type', '/* ---------- Pictures of your own')}\n${cut('/* ---------- Plantings', '/* ---------- GL')}
  return { FORMS, GLOBAL, FORM, BIOMES, PRESETS, preset, TYPES, SLIDERS, PLANTINGS, SUITS, plants, usesSlider, sliderNames, colorNames, imageSlots };`)();
const { TYPES, SLIDERS } = W;

const blend = (a, b) => '#' + [1, 3, 5].map(i => Math.round((parseInt(a.slice(i, i + 2), 16) + parseInt(b.slice(i, i + 2), 16)) / 2).toString(16).padStart(2, '0')).join('');
const data = JSON.stringify({ // lists, because Luau tables do not keep their order
  presets: Object.keys(W.PRESETS).map(n => { const { skins, look, v, ...p } = W.preset(n); return [n, p]; }), forms: Object.entries(W.FORMS).map(([k, v]) => [k, ...v]), global: W.GLOBAL, form: W.FORM,
  biomes: Object.entries(W.BIOMES).map(([k, [name, a, b, c, d, ...rest]]) => [k, name, [blend(a, b), blend(c, d), ...rest.slice(0, 4)]]), // lava keeps Roblox's own colour
  plantings: Object.entries(W.PLANTINGS).map(([n, list]) => [n, W.plants(list)]), suits: W.SUITS, typeOrder: Object.keys(TYPES).filter(k => !TYPES[k].opts.hidden),
  sliders: Object.fromEntries(Object.entries(SLIDERS).map(([k, [, lo, hi, step]]) => [k, [lo, hi, step, 1]])),
  types: Object.fromEntries(Object.entries(TYPES).map(([k, t]) => [k, { label: t.label, group: t.group, per: t.per, patch: t.patch, art: t.art, size: t.d,
    sliders: Object.keys(SLIDERS).filter(s => W.usesSlider(t, s)).map(s => [s, W.sliderNames(t)[s] || SLIDERS[s][0]]), colours: Object.entries(W.colorNames(t)), slots: Object.entries(W.imageSlots(t)) }])),
});
const item = (type, name, source, more = '', inside = '') => { if (source.includes(']]>')) throw new Error(`${name} must not contain ]]>`); return `<Item class="${type}" referent="${name}"><Properties><string name="Name">${name}</string>${more}<ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties>${inside}</Item>`; };
const modules = ['Generator', 'Flora', 'Paint', 'Planter', 'Kit', 'Grass'].map(n => item('ModuleScript', n, read(`${n}.luau`))).join('');
const shared = ['Data', 'Place', 'Protect', 'Slots', 'Zones'].map(n => item('ModuleScript', n, read(`../../wildbound-plugins/src/Core/${n}.luau`)).replace('referent="', 'referent="Core')).join(''); // which land to leave alone in that game
const run = item('Script', 'Run', read('Run.luau'), '<bool name="Disabled">true</bool><token name="RunContext">2</token>'); // switched on in the copy that goes into the place; 2 = Client
writeFileSync(new URL('WorldStudio.rbxmx', import.meta.url), `<roblox version="4">${item('Script', 'WorldStudio', read('plugin.luau'), '', modules + run + `<Item class="Folder" referent="Core"><Properties><string name="Name">Core</string></Properties>${shared}</Item>` + item('ModuleScript', 'Data', `-- Written by build.mjs\nreturn [==[${data}]==]\n`))}</roblox>\n`);
