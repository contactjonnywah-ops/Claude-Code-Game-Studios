// The rock generator, the breaking and the painted stone of ../index.html, cut out of the page: as JavaScript to compare with, and translated to Luau for the plugin and the game.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { translate } from '../../roblox-town-studio/plugin/luau.mjs';
const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8');
const cut = (from, to) => { const a = html.indexOf(from), b = html.indexOf(to, a); if (a < 0 || b < 0) throw new Error(`index.html no longer has "${a < 0 ? from : to}"`); return html.slice(a, b); };
const code = cut('/* @core */', '/* ---------- The brush: ') // (the plugin has a brush of its own)
  .replace("'use strict';", '');
export const painter = `${code}\n${cut('function paper(w,h)', 'function texture(px')}\n${cut('function paintStone(', '/* ---------- Buffers')}\nreturn { paintStone };`; // needs a browser
export const js = new Function(`${code}\nreturn { design, grow, shatter, seam, Break, LANDS, ROCKS, SLIDERS, COLOURS, BODIES, ORES, MINES };`)();
export const luau = () => translate([{ name: 'core', code }], [], true).files;
/* The painted stone, packed: the text of one module for each kind. Tone in full size, light strokes and cracks in half */
export async function pictures() {
  const { chromium } = createRequire(import.meta.url)('playwright'), { LEVELS, squeeze } = await import('../../roblox-town-studio/plugin/squeeze.mjs');
  const browser = await chromium.launch(), page = await browser.newPage(), out = {}; await page.setContent('<p>');
  await page.addScriptTag({ content: `window.paint = (() => { ${painter} })(); window.text = d => { let s = ''; for (let i = 0; i < d.length; i += 8192) s += String.fromCharCode(...d.subarray(i, i + 8192)); return btoa(s); };` });
  for (const kind of new Set(Object.values(js.ROCKS).map(w => w.skin))) {
    const d = Buffer.from(await page.evaluate(k => text(paint.paintStone(k, 3)), kind), 'base64');
    const list = [[0, 1], [1, 2], [2, 2]].map(([c, by]) => { const n = 512 / by, grey = []; for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { let s = 0; for (let j = 0; j < by; j++) for (let i = 0; i < by; i++) s += d[((y * by + j) * 512 + x * by + i) * 4 + c]; grey.push(Math.round(s / by / by / 255 * (LEVELS - 1))); } return { key: String(c), size: n, grey }; });
    out[kind] = `-- Written by build.mjs: a painted picture, packed\nreturn { list = { ${list.map(s => `{ "${s.key}", ${s.size} }`).join(', ')} }, text = [==[${squeeze(list).replaceAll(']', '~')}]==] }\n`;
  }
  await browser.close(); return out;
}
