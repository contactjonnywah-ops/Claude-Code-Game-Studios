// Run: npm install --no-save acorn playwright && node build.mjs
// Writes TownStudio.rbxmx from the Luau files here, the generator in ../index.html (translated) and the surfaces that page paints.
import { readFileSync, writeFileSync } from 'node:fs';
import { chromium } from 'playwright';
import { cut, html, files, luau } from './generator.mjs';
import { LEVELS, squeeze } from './squeeze.mjs';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8');

const T = +html.match(/TEX = (\d+)/)[1], BIG = ['wood', 'block', 'tile', 'thatch'], KINDS = [...BIG, 'stone', 'plaster', 'cobble', 'dirt'];
const browser = await chromium.launch(), page = await browser.newPage(); await page.setContent('<canvas></canvas>');
const painted = await page.evaluate(([code, kinds, T]) => { const paint = new Function(`${code};return paintTown;`)(); return kinds.map(k => { const d = paint(k), grey = [], sum = [0, 0, 0]; for (let i = 0; i < T * T; i++) { grey.push(d[i * 4 + 1]); for (const c of [0, 1, 2]) sum[c] += d[i * 4 + c]; } return { grey, tint: sum.map(s => s / sum[1]) }; }); }, [`${files[0].code};const TEX = ${T};${cut('/* ---------- Plain surfaces, painted once', 'function paintSurface')}`, KINDS, T]); await browser.close();
const pictures = KINDS.map((k, p) => { const { grey: g, tint } = painted[p], step = BIG.includes(k) ? 1 : 2, n = T / step, grey = []; for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { let s = 0; for (let j = 0; j < step; j++) for (let i = 0; i < step; i++) s += g[(y * step + j) * T + x * step + i]; grey.push(Math.round(s / step / step / 255 * (LEVELS - 1))); } return { size: n, grey, row: `{ "${k}", ${n}, ${tint.map(v => v.toFixed(4))} }` }; });
const text = squeeze(pictures).replaceAll(']', '~'), parts = text.match(/[^]{1,150000}/g);

const item = (type, name, source, inside = '') => { if (source.includes(']]>')) throw new Error(`${name} must not contain ]]>`); if (source.length > 199000) throw new Error(`${name} is too long for one script`); return `<Item class="${type}" referent="${name}"><Properties><string name="Name">${name}</string><ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties>${inside}</Item>`; };
const picture = [item('ModuleScript', 'Pictures', `-- Written by build.mjs: the painted surfaces, packed\nreturn { list = { ${pictures.map(p => p.row).join(', ')} }, text = { ${parts.map((_, i) => `require(script.Part${i + 1})`).join(', ')} } }\n`, parts.map((t, i) => item('ModuleScript', `Part${i + 1}`, `return [==[${t}]==]\n`)).join(''))];
const modules = [...['Lists', 'Shape', 'Solid', 'Surface', 'Land', 'Ground', 'Upload', 'Build', 'Town'].map(n => [n, read(`${n}.luau`)]), ...Object.entries(luau())].map(([n, s]) => item('ModuleScript', n, s));
const shared = ['Data', 'Place', 'Protect', 'Ui'].map(n => item('ModuleScript', n, read(`../../wildbound-plugins/src/Core/${n}.luau`)).replace('referent="', 'referent="Core')).join('');
writeFileSync(new URL('TownStudio.rbxmx', import.meta.url), `<roblox version="4">${item('Script', 'TownStudio', read('plugin.luau'), [...modules, ...picture].join('') + `<Item class="Folder" referent="Core"><Properties><string name="Name">Core</string></Properties>${shared}</Item>`)}</roblox>\n`);
console.log('TownStudio.rbxmx written');
