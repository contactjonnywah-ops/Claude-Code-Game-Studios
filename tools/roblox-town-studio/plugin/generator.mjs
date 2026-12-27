// The town generator of ../index.html, cut out of the page: as JavaScript to compare with, and translated to Luau for the plugin.
import { readFileSync } from 'node:fs';
import { translate } from './luau.mjs';
export const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8');
export const cut = (a, b) => { const i = html.indexOf(a), j = html.indexOf(b, i); if (i < 0 || j < 0) throw new Error(`index.html no longer has "${i < 0 ? a : b}"`); return html.slice(i, j); };
const MARKS = { lib: '/* Units are Roblox studs.', plan: '/* ---------- The land, before anyone', kit: '/* ---------- Shapes: each one', charm: '/* ---------- What the years add', rooms: '/* ---------- Walls with real holes', build: '/* ---------- Styles: what a theme', districts: '/* ---------- The buildings of the districts', walk: '/* ---------- Where you can stand', end: '/* ---------- Plants: groves' };
const names = Object.keys(MARKS); export const files = names.slice(0, -1).map((name, i) => ({ name, code: name === 'plan' ? cut(MARKS.plan, '</script>') : cut(MARKS[name], MARKS[names[i + 1]]) }));
export const js = new Function(files.map(f => f.code).join('\n') + '\nreturn { makePlan, drawTown, floorsAt, world2, rooms };')();
export const luau = () => translate(files, ['stays']).files;
