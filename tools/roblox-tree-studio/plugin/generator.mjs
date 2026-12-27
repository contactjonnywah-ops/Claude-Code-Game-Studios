// The tree generator and the physics of ../index.html, cut out of the page: as JavaScript to compare with, and translated to Luau for the plugin and the game.
import { readFileSync } from 'node:fs';
import { translate } from '../../roblox-town-studio/plugin/luau.mjs';
const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8');
export const cut = (from, to) => { const a = html.indexOf(from), b = html.indexOf(to, a); if (a < 0 || b < 0) throw new Error(`index.html no longer has "${a < 0 ? from : to}"`); return html.slice(a, b); };
const code = cut('/* @core */', '/* @page */').replace("'use strict';", '');
export const painter = `${code}\n${cut('/* ---------- Pictures ---------- */', 'function texture(px')}\nreturn { paintLeaves, paintBark };`; // needs a browser
export const js = new Function(`${code}\nreturn { design, grow, Fall, Litter, LANDS, WOODS, SLIDERS, CROWNS, LEAVES, trunkMesh, branchMesh, leafMesh, rankCards };`)();
export const luau = () => translate([{ name: 'core', code }], [], true).files;
