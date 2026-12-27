// Run: npm install --no-save acorn && node build.mjs
// Writes RoomFurnisher.rbxmx from the Luau files here and what it shares with Town Studio (drawing, surfaces, uploads) and the Wildbound plugins.
import { readFileSync, writeFileSync } from 'node:fs';
import { luau } from '../../roblox-town-studio/plugin/generator.mjs';
const read = f => readFileSync(new URL(f, import.meta.url), 'utf8'), town = '../../roblox-town-studio/plugin/', core = '../../wildbound-plugins/src/Core/', { lib, kit } = luau();
const item = (type, name, source, inside = '', ref = name) => { if (source.includes(']]>')) throw new Error(`${name} must not contain ]]>`); if (source.length > 199000) throw new Error(`${name} is too long for one script`); return `<Item class="${type}" referent="${ref}"><Properties><string name="Name">${name}</string><ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties>${inside}</Item>`; };
// the painted surfaces, as Town Studio's build packed them
const pictures = /<Item class="ModuleScript" referent="Pictures">[\s\S]*?<\/Item><\/Item>/.exec(read(`${town}TownStudio.rbxmx`))[0];
const modules = [...['Pieces', 'Models', 'Room', 'Layout'].map(n => [n, read(`${n}.luau`)]), ...['Lists', 'Shape', 'Surface', 'Upload', 'Build'].map(n => [n, read(`${town}${n}.luau`)]), ['lib', lib], ['kit', kit]].map(([n, s]) => item('ModuleScript', n, s));
const shared = ['Meshes', 'Record', 'Ui'].map(n => item('ModuleScript', n, read(`${core}${n}.luau`), '', `Core${n}`)).join('');
writeFileSync(new URL('RoomFurnisher.rbxmx', import.meta.url), `<roblox version="4">${item('Script', 'RoomFurnisher', read('plugin.luau'), `${modules.join('')}${pictures}<Item class="Folder" referent="Core"><Properties><string name="Name">Core</string></Properties>${shared}</Item>`)}</roblox>\n`);
console.log('RoomFurnisher.rbxmx written');
