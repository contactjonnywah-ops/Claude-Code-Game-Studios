// Run: npm install --no-save luau-web && node test.mjs [preset name]   Checks that Generator.luau makes the same land as ../index.html.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { LuauState } from 'luau-web';
const html = readFileSync(new URL('../index.html', import.meta.url), 'utf8'), cut = (a, b) => html.slice(html.indexOf(a), html.indexOf(b, html.indexOf(a)));
const js = new Function(`let project;${cut('const NY = ', '/* ---------- Generator')}${cut('function terrain()', '/* ---------- Project')}${cut('/* ---------- Project', '/* ---------- Meshing')}
  return (name, strokes) => { project = preset(name); project.size = 128; project.strokes = strokes; N = 128; P = 129; const r = terrain()(project, () => {}); base = r.D; D = base.slice(); hint = r.hint; paint = new Uint8Array(D.length); replay(); return { project, D, paint, hint, w7: (...a) => weights(new Float32Array(7), ...a) }; };`)();
const strokes = ['raise', 'lower', 'smooth', 'flatten', 'cliff', 'dig', 'paint'].map((tool, i) => ({ tool, r: 9, k: .6, mat: 4, y: 40, at: [24 + i * 13, 24, 60, 26 + i * 13, 25.5, 63.5] }));
const lua = v => typeof v === 'string' ? JSON.stringify(v) : Array.isArray(v) ? `{${v.map(lua)}}` : typeof v === 'object' ? `{${Object.entries(v).map(([k, x]) => `[${JSON.stringify(k)}]=${lua(x)}`)}}` : String(v);
const names = process.argv[2] ? [process.argv[2]] : ['Twin peaks', 'Volcano', 'Caldera lake', 'Red mesas', 'Glacier valley', 'Sea cliffs']; // together these use every landform
for (const name of names) {
  const a = js(name, strokes), state = await LuauState.createAsync(), Q = 129 * 129, g = a.project.global;
  const code = `local Generator = (function() ${readFileSync(new URL('Generator.luau', import.meta.url), 'utf8').replace(/--\[\[[\s\S]*?\]\]/g, '')} end)()
    local map = Generator.build(${lua(a.project)}, function() end) local out = {}
    for i = 0, ${Q * 129 - 1} do local d = buffer.readf32(map.D, i * 4) if math.abs(d) < 3 then table.insert(out, i .. ":" .. string.format("%.3f", d) .. ":" .. buffer.readu8(map.paint, i)) end end
    local palette, count = { 1, 2, 3, 4, 5, 6, 7, air = 0 }, {} for x = 0, 96, 32 do for z = 0, 96, 32 do local c, h = Generator.voxels(map, ${lua(g)}, palette, x, z, 32) if c then for i = 1, 32 do for y = 1, h do for k = 1, 32 do local m = c.SolidMaterial[i][y][k] if m ~= 0 then count[m] = (count[m] or 0) + 1 end if c.LiquidOccupancy[i][y][k] > 0 then count[8] = (count[8] or 0) + 1 end end end end end end end
    local n = {} for i = 1, 8 do n[i] = tostring(count[i] or 0) end return table.concat(out, " ") .. "|" .. table.concat(n, ",")`;
  const [text] = await state.loadstring(code, 'generator', true)(), [near, counts] = text.split('|');
  let worst = 0, off = 0, n = 0, paint = 0; const seen = new Uint8Array(a.D.length);
  for (const s of near.split(' ')) { const [i, d, p] = s.split(':').map(Number), e = Math.abs(d - a.D[i]); seen[i] = 1; n++; worst = Math.max(worst, e); if (e > .05) off++; if (p !== a.paint[i]) paint++; }
  for (let i = 0; i < a.D.length; i++) if (!seen[i] && Math.abs(a.D[i]) < 2.9) off++;
  console.log(`${name}: ${n} surface points, ${off} differ, worst ${worst.toFixed(3)}; soft, rock, earth, sand, snow, basalt, lava, water = ${counts}`);
  assert.ok(n > 10000); assert.equal(paint, 0); assert.ok(off / n < .01, `${name}: the two generators no longer agree`);
}
process.exit(0);
