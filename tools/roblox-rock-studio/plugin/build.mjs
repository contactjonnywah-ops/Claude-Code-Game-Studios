// Run: npm install --no-save acorn && node build.mjs   (needs Playwright's browser for the painted stone)
// Writes RockStudio.rbxmx from the Luau files here, what players get in ../game, the generator in ../index.html (translated), the stone that page paints, and what it shares with Tree Studio, Town Studio and the Wildbound plugins.
import { readFileSync, writeFileSync } from 'node:fs';
import { luau, pictures } from './generator.mjs';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), town = '../../roblox-town-studio/plugin/', tree = '../../roblox-tree-studio/plugin/', core = '../../wildbound-plugins/src/Core/';
const item = (type, name, source, inside = '', ref = name) => { if (source.includes(']]>')) throw new Error(`${name} must not contain ]]>`); if (source.length > 199000) throw new Error(`${name} is too long for one script`); return `<Item class="${type}" referent="${ref}"><Properties><string name="Name">${name}</string><ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties>${inside}</Item>`; };
const folder = (name, inside) => `<Item class="Folder" referent="${name}"><Properties><string name="Name">${name}</string></Properties>${inside}</Item>`;
const stone = Object.entries(await pictures()).map(([name, text]) => item('ModuleScript', name, text, '', `Picture${name}`)).join('');
const modules = [...['Lists', 'Shape', 'Surface', 'Upload'].map(n => [n, read(`${town}${n}.luau`)]), ['Patch', read('../../roblox-build-studio/plugin/Patch.luau')], ...['Code', 'Brush'].map(n => [n, read(`${tree}${n}.luau`)]), ...['Paint', 'Rock', 'Smash', 'Game'].map(n => [n, read(`${n}.luau`)]), ...['Shapes', 'Crumble'].map(n => [n, read(`../game/${n}.luau`)]), ...Object.entries(luau())].map(([n, s]) => item('ModuleScript', n, s)).join('');
const shared = ['ChangeLog', 'Data', 'Place', 'Protect', 'Record', 'Source', 'Ui'].map(n => item('ModuleScript', n, read(`${core}${n}.luau`), '', `Core${n}`)).join('');
writeFileSync(new URL('RockStudio.rbxmx', import.meta.url), `<roblox version="4">${item('Script', 'RockStudio', read('plugin.luau'), `${modules}${folder('Pictures', stone)}${folder('Core', shared)}`)}</roblox>\n`);
console.log('RockStudio.rbxmx written');
