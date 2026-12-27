// Run: npm install --no-save acorn && node build.mjs
// Writes TreeStudio.rbxmx from the Luau files here, what players get in ../game, the generator in ../index.html (translated), the pictures that page paints, and what it shares with Town Studio and the Wildbound plugins.
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { js, luau, painter } from './generator.mjs';
import { LEVELS, squeeze } from '../../roblox-town-studio/plugin/squeeze.mjs';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), town = '../../roblox-town-studio/plugin/', core = '../../wildbound-plugins/src/Core/';

/* Each picture as grey squares: what a square holds (red, green, blue or alpha), and how much smaller it is kept than it was painted */
const { chromium } = createRequire(import.meta.url)('playwright'), browser = await chromium.launch(), page = await browser.newPage(); await page.setContent('<p>'); await page.addScriptTag({ content: `window.paint = (() => { ${painter} })(); window.text = d => { let s = ''; for (let i = 0; i < d.length; i += 8192) s += String.fromCharCode(...d.subarray(i, i + 8192)); return btoa(s); };` });
const painted = async (fn, kind) => Buffer.from(await page.evaluate(([fn, kind]) => text(paint[fn](kind, 3)), [fn, kind]), 'base64'), squares = {};
const pack = (name, d, W, plan) => squares[name] = plan.flatMap(([c, by]) => Array.from({ length: W / 512 }, (_, side) => { const n = 512 / by, grey = []; for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { let s = 0; for (let j = 0; j < by; j++) for (let i = 0; i < by; i++) s += d[((y * by + j) * W + side * 512 + x * by + i) * 4 + c]; grey.push(Math.round(s / by / by / 255 * (LEVELS - 1))); } return { key: `${c}${side}`, size: n, grey }; }));
for (const kind of Object.keys(js.LEAVES)) pack(kind, await painted('paintLeaves', kind), 1024, [[0, 2], [3, 1], ...kind === 'blossom' ? [[1, 2]] : []]);
for (const kind of new Set(Object.values(js.WOODS).map(w => w.skin))) pack(kind, await painted('paintBark', kind), 512, [[0, 1], [1, 2], [2, 2]]);
await browser.close();

const item = (type, name, source, inside = '', ref = name) => { if (source.includes(']]>')) throw new Error(`${name} must not contain ]]>`); if (source.length > 199000) throw new Error(`${name} is too long for one script`); return `<Item class="${type}" referent="${ref}"><Properties><string name="Name">${name}</string><ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties>${inside}</Item>`; };
const folder = (name, inside) => `<Item class="Folder" referent="${name}"><Properties><string name="Name">${name}</string></Properties>${inside}</Item>`;
const pictures = Object.entries(squares).map(([name, list]) => item('ModuleScript', name, `-- Written by build.mjs: a painted picture, packed\nreturn { list = { ${list.map(s => `{ "${s.key}", ${s.size} }`).join(', ')} }, text = [==[${squeeze(list).replaceAll(']', '~')}]==] }\n`, '', `Picture${name}`)).join('');
const modules = [...['Lists', 'Shape', 'Surface', 'Upload'].map(n => [n, read(`${town}${n}.luau`)]), ['Patch', read('../../roblox-build-studio/plugin/Patch.luau')], ...['Code', 'Tree', 'Brush', 'Game'].map(n => [n, read(`${n}.luau`)]), ...['Shapes', 'Fell', 'Chop'].map(n => [n, read(`../game/${n}.luau`)]), ...Object.entries(luau())].map(([n, s]) => item('ModuleScript', n, s)).join('');
const shared = ['ChangeLog', 'Data', 'Place', 'Protect', 'Record', 'Source', 'Ui'].map(n => item('ModuleScript', n, read(`${core}${n}.luau`), '', `Core${n}`)).join('');
writeFileSync(new URL('TreeStudio.rbxmx', import.meta.url), `<roblox version="4">${item('Script', 'TreeStudio', read('plugin.luau'), `${modules}${folder('Pictures', pictures)}${folder('Core', shared)}`)}</roblox>\n`);
console.log('TreeStudio.rbxmx written');
