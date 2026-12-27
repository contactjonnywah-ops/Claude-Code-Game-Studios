// Run: npm install --no-save acorn && node build.mjs
// Writes TownsfolkStudio.rbxmx from the Luau files here, the generator in ../index.html (translated), and what it shares with Town Studio and the Wildbound plugins.
import { readFileSync, writeFileSync } from 'node:fs';
import { luau } from './generator.mjs';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), town = '../../roblox-town-studio/plugin/', core = '../../wildbound-plugins/src/Core/';
const item = (type, name, source, inside = '', ref = name) => { if (source.includes(']]>')) throw new Error(`${name} must not contain ]]>`); if (source.length > 199000) throw new Error(`${name} is too long for one script`); return `<Item class="${type}" referent="${ref}"><Properties><string name="Name">${name}</string><ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties>${inside}</Item>`; };
const moves = read('Moves.luau'); if (moves.includes(']==]')) throw new Error('Moves.luau must not contain ]==]');
const modules = [['Lists', read(`${town}Lists.luau`)], ['Upload', read(`${town}Upload.luau`)], ['Folk', read('Folk.luau')], ['Moves', `-- The script that goes into the place, as text\nreturn [==[\n${moves}]==]\n`], ...Object.entries(luau()).filter(([n]) => n !== 'moves')].map(([n, s]) => item('ModuleScript', n, s));
const shared = ['ChangeLog', 'Data', 'Place', 'Record', 'Source', 'Ui'].map(n => item('ModuleScript', n, read(`${core}${n}.luau`), '', `Core${n}`)).join('');
writeFileSync(new URL('TownsfolkStudio.rbxmx', import.meta.url), `<roblox version="4">${item('Script', 'TownsfolkStudio', read('plugin.luau'), `${modules.join('')}<Item class="Folder" referent="Core"><Properties><string name="Name">Core</string></Properties>${shared}</Item>`)}</roblox>\n`);
console.log('TownsfolkStudio.rbxmx written');
