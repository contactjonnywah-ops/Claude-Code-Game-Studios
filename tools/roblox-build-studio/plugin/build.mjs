// Run: npm install --no-save acorn playwright && node build.mjs
// Writes BuildStudio.rbxmx from the Luau files here, what players get in ../game, the generator in ../index.html (translated) and the surfaces that page paints, and what it shares with Town Studio and the Wildbound plugins.
import { readFileSync, writeFileSync } from 'node:fs';
import { chromium } from 'playwright';
import { files, html, luau } from './generator.mjs';
import { LEVELS, squeeze } from '../../roblox-town-studio/plugin/squeeze.mjs';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), town = '../../roblox-town-studio/plugin/', core = '../../wildbound-plugins/src/Core/';

const T = +html.match(/TEX = (\d+)/)[1], KINDS = ['wood', 'stone', 'plaster'], from = html.indexOf('function paintSurface'), paint = html.slice(from, html.indexOf('/* ----------', from));
const browser = await chromium.launch(), page = await browser.newPage(); await page.setContent('<canvas></canvas>');
const painted = await page.evaluate(([code, kinds, T]) => { const paint = new Function(`${code};return paintSurface;`)(); return kinds.map(k => { const d = paint(k), grey = [], sum = [0, 0, 0]; for (let i = 0; i < T * T; i++) { grey.push(d[i * 4 + 1]); for (const c of [0, 1, 2]) sum[c] += d[i * 4 + c]; } return { grey, tint: sum.map(s => s / sum[1]) }; }); }, [`${files[0].code};const TEX = ${T};${paint}`, KINDS, T]); await browser.close();
const pictures = KINDS.map((k, p) => { const { grey: g, tint } = painted[p], step = k === 'wood' ? 1 : 2, n = T / step, grey = []; for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { let s = 0; for (let j = 0; j < step; j++) for (let i = 0; i < step; i++) s += g[(y * step + j) * T + x * step + i]; grey.push(Math.round(s / step / step / 255 * (LEVELS - 1))); } return { size: n, grey, row: `{ "${k}", ${n}, ${tint.map(v => v.toFixed(4))} }` }; });
const text = squeeze(pictures).replaceAll(']', '~'), parts = text.match(/[^]{1,150000}/g);

const item = (type, name, source, inside = '', ref = name) => { if (source.includes(']]>')) throw new Error(`${name} must not contain ]]>`); if (source.length > 199000) throw new Error(`${name} is too long for one script`); return `<Item class="${type}" referent="${ref}"><Properties><string name="Name">${name}</string><ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties>${inside}</Item>`; };
const doors = read('Doors.luau'); if (doors.includes(']==]')) throw new Error('Doors.luau must not contain ]==]');
const picture = item('ModuleScript', 'Pictures', `-- Written by build.mjs: the painted surfaces, packed\nreturn { list = { ${pictures.map(p => p.row).join(', ')} }, text = { ${parts.map((_, i) => `require(script.Part${i + 1})`).join(', ')} } }\n`, parts.map((t, i) => item('ModuleScript', `Part${i + 1}`, `return [==[${t}]==]\n`)).join(''));
const modules = [...['Lists', 'Shape', 'Surface', 'Upload', 'Build'].map(n => [n, read(`${town}${n}.luau`)]), ...['Solid', 'House', 'Site', 'Patch', 'Game'].map(n => [n, read(`${n}.luau`)]), ['Doors', `-- The script that goes into the place, as text\nreturn [==[\n${doors}]==]\n`], ...Object.entries(luau())].map(([n, s]) => item('ModuleScript', n, s));
const shared = ['ChangeLog', 'Data', 'Place', 'Protect', 'Record', 'Source', 'Ui'].map(n => item('ModuleScript', n, read(`${core}${n}.luau`), '', `Core${n}`)).join('');
const players = ['Pieces', 'Rules', 'Earth', 'Server', 'Draw', 'Client'].map(n => item('ModuleScript', n, read(`../game/${n}.luau`), '', `Players${n}`)).join(''), folder = (name, inside) => `<Item class="Folder" referent="${name}"><Properties><string name="Name">${name}</string></Properties>${inside}</Item>`;
writeFileSync(new URL('BuildStudio.rbxmx', import.meta.url), `<roblox version="4">${item('Script', 'BuildStudio', read('plugin.luau'), `${modules.join('')}${picture}${folder('Core', shared)}${folder('Players', players)}`)}</roblox>\n`);
console.log('BuildStudio.rbxmx written');
