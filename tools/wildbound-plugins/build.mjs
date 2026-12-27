// Run: node build.mjs   Writes one .rbxmx for each plugin in src, with its own copy of the shared code in src/Core.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
const src = new URL('src/', import.meta.url), names = dir => readdirSync(new URL(dir, src)).filter(f => f.endsWith('.luau')).sort();
const item = (type, name, dir, file, inside = '') => { const source = file ? readFileSync(new URL(dir + file, src), 'utf8') : null; if (source?.includes(']]>')) throw new Error(`${file} must not contain ]]>`);
  return `<Item class="${type}" referent="${dir}${name}"><Properties><string name="Name">${name}</string>${source == null ? '' : `<ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString>`}</Properties>${inside}</Item>`; };
const borrowed = { GroundPainter: item('ModuleScript', 'Generator', '../../roblox-world-studio/plugin/', 'Generator.luau'), // World Studio's shaping brushes
  BattleStageDirector: item('ModuleScript', 'Creatures', 'CreatureWorkshop/', 'Creatures.luau'), ReleaseCheck: item('ModuleScript', 'Sounds', 'SoundDesk/', 'Sounds.luau') };
const modules = dir => names(dir).filter(f => f !== 'plugin.luau').map(f => item('ModuleScript', f.slice(0, -5), dir, f)).join('');
for (const { name } of readdirSync(src, { withFileTypes: true }).filter(d => d.isDirectory() && d.name !== 'Core'))
  writeFileSync(new URL(`${name}.rbxmx`, import.meta.url), `<roblox version="4">${item('Script', name, `${name}/`, 'plugin.luau', modules(`${name}/`) + (borrowed[name] ?? '') + item('Folder', 'Core', 'Core/', null, modules('Core/')))}</roblox>\n`);
