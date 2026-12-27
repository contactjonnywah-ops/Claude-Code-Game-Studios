// The people generator of ../index.html, cut out of the page: as JavaScript to compare with, and translated to Luau for the plugin.
import { readFileSync } from 'node:fs';
import { translate } from '../../roblox-town-studio/plugin/luau.mjs';
const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8');
const MARKS = { lib: '/* Units are Roblox studs.', kit: '/* ---------- Shapes: each one', skins: '/* ---------- Skins: smooth', folk: '/* ---------- What there is to choose', paint: '/* ---------- One painted picture', moves: '/* ---------- How they move', code: '/* ---------- A person as a short line', end: '/* ---------- Graphics card' }, names = Object.keys(MARKS);
const at = names.map(n => { const i = html.indexOf(MARKS[n]); if (i < 0) throw new Error(`index.html no longer has "${MARKS[n]}"`); return i; });
export const files = names.slice(0, -1).map((name, i) => ({ name, code: html.slice(at[i], at[i + 1]) }));
export const js = new Function(files.map(f => f.code).join('\n') + '\nreturn { someone, drawFolk, brushwork, moves, codeOf, whoFrom, JOBS };')();
export const luau = () => translate(files.filter(f => f.name !== 'code')).files;
