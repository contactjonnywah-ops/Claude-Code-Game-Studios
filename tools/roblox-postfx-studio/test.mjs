// Run: node test.mjs [colour | roblox | app | start]   All parts when none is named; they can run side by side. Needs Playwright, and for "roblox": npm install --no-save luau-web
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
const file = new URL('./index.html', import.meta.url), html = readFileSync(file, 'utf8'), want = p => !process.argv[2] || process.argv[2] === p;
const cut = (a, b) => html.slice(html.indexOf(a), html.indexOf(b, html.indexOf(a)));
const luau = id => cut(`<script type="text/plain" id="${id}">`, '</script>').replace(/^<script[^>]*>\n/, ''), runtime = luau('runtime'), rig = luau('rig'), body = s => s.replace(/^--!strict\n/, '').replace(/--\[\[[\s\S]*?\]\]/g, '');
const js = new Function('RUNTIME', 'RIG', `${cut('const TAU =', '\nconst RUNTIME')}${cut('/* ---------- Settings.', '/* ---------- Plants.')}${cut('/* ---------- Roblox export', '/* ---------- The app')}
  return { FIELDS, START, LUTS, LOOKS, MOMENTS, S, conform, look, grader, bake, strip, fit, corrected, parseCube, parseStrip, cubeText, b64, unb64, lookTable, lua, exportModel, plainGrade, luma }`)(runtime, rig);
const far = (a, b) => a.reduce((m, v, i) => Math.max(m, Math.abs(v - b[i])), 0);

if (want('colour')) {
  const plain = js.bake(js.grader(js.conform({}))), at = (r, g, b) => (b * 1024 + g * 32 + r) * 3;
  assert.equal(far(plain, js.bake(c => c)), 0, 'the starting look must not change colours');
  assert.deepEqual([...plain.slice(at(31, 0, 0), at(31, 0, 0) + 3)], [255, 0, 0]); assert.deepEqual([...js.strip(plain).slice((31 * 1024 + 31 * 32) * 4, (31 * 1024 + 31 * 32) * 4 + 4)], [0, 255, 255, 255], 'green goes down, blue goes right');
  for (const name in js.LOOKS) {
    const p = js.look(name), d = js.bake(js.grader(p)), f = js.fit(p);
    assert.deepEqual(js.conform(JSON.parse(JSON.stringify(p))), p, `${name} must survive saving`); for (const k in js.LOOKS[name]) assert.deepEqual(p[k], js.LOOKS[name][k], `${name}: ${k} is out of range or not a setting`);
    assert.equal(far(js.parseStrip(js.strip(d), 1024, 32), d), 0); assert.ok(far(js.parseCube(js.cubeText(d, name)), d) <= 1); assert.equal(far(js.unb64(js.b64(d)), d), 0); assert.ok(f.error < .2, `${name}: fit ${f.error}`);
  }
  for (const [k, f] of Object.entries(js.FIELDS)) if (typeof f[3] === 'number') for (const v of [f[3], f[4]]) assert.ok(js.bake(js.grader(js.conform({ [k]: v, lut: 'Teal and orange', bands: k === 'bands' ? v : 3, split: k === 'split' ? v : .5 }))).length === 98304);
  const easy = js.conform({ saturation: -1 }); assert.ok(js.fit(easy).error < .01, 'grey can be made without a LUT'); // the fit finds what the old sliders can do exactly
  const steps = new Set(Array.from({ length: 200 }, (_, i) => js.grader(js.conform({ bands: 4, bandSoft: 0, shadeMix: 0 }))([i / 199, i / 199, i / 199])[0].toFixed(3))); assert.ok(steps.size >= 4 && steps.size < 20, `four bands gave ${steps.size} tones`);
  for (const soft of [0, .5, 1]) { let last = 0; const g = js.grader(js.conform({ bands: 5, bandSoft: soft })); for (let i = 0; i <= 400; i++) { const y = js.luma(g([i / 400, i / 400, i / 400])); assert.ok(y > last - .002, 'bands must never go darker as light rises'); last = Math.max(last, y); } }
  for (const bad of [null, 5, [], { exposure: 'x', bloom: NaN, lut: '__proto__', ambient: 'red', moments: 7, own: 'zz', tone: 'constructor' }]) assert.deepEqual({ ...js.conform(bad) }, { ...js.conform({}) });
  for (const bad of ['', 'LUT_3D_SIZE 2\n0 0 0', 'LUT_1D_SIZE 4', 'LUT_3D_SIZE 999']) assert.throws(() => js.parseCube(bad)); assert.throws(() => js.parseStrip([], 100, 32));
  console.log('colour: ok');
}

if (want('roblox')) { // the exported script, run in real Luau against a stand-in for Roblox
  const { LuauState } = await import('luau-web'), state = await LuauState.createAsync(), run = async (name, flags = '') => {
    const p = js.look(name), text = js.exportModel(p), lut = text.match(/<string name="Value">([^<]*)</)[1], code = `
      local clock, log, signal, spawned = 100, {}, {}, {} local flags = { ${flags} }
      local os = { clock = function() return clock end } local warn = function(t) log.warn = t end
      local V = {} V.__index = function(v, k) return if k == "Magnitude" then math.sqrt(v.X^2 + v.Y^2 + v.Z^2) else nil end V.__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }, V) end
      local Vector3 = { new = function(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end } local Vector2 = { new = function(x, y) return { X = x, Y = y } end, zero = { X = 0, Y = 0 } }
      local C = {} C.__index = C function C.Lerp(a, b, t) return setmetatable({ R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t }, C) end
      local Color3 = { new = function(r, g, b) return setmetatable({ R = r, G = g, B = b }, C) end } Color3.fromHex = function(t) assert(#t == 7) return Color3.new(tonumber(t:sub(2, 3), 16) / 255, tonumber(t:sub(4, 5), 16) / 255, tonumber(t:sub(6, 7), 16) / 255) end
      local UDim2 = { new = function(...) return { ... } end, fromScale = function(...) return { ... } end, fromOffset = function(...) return { ... } end } local NumberSequence = { new = function(a, b) assert(a >= 0 and a <= 1) return { a, b } end }
      local Random = { new = function() return { NextNumber = function() return math.random() end } end } local Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. "." .. n end }) end })
      local RaycastParams = { new = function() return {} end } local Content = { fromObject = function(o) return o end, fromUri = function(u) return u end }
      local function find(self, test) for _, c in self.kids do if test(c) then return c end end return nil end
      local M = {} local function make(class) return setmetatable({ data = { Name = class, ClassName = class, AbsoluteSize = { X = 1280, Y = 720 } }, kids = {}, class = class }, M) end
      local methods = { GetChildren = function(s) return s.kids end, IsA = function(s, n) return s.class == n or n == "PostEffect" and s.class:find("Effect") ~= nil or n == "PVInstance" and s.class == "Model" end, FindFirstChildOfClass = function(s, n) return find(s, function(c) return c.class == n end) end, FindFirstChild = function(s, n) return find(s, function(c) return c.Name == n end) end, WaitForChild = function(s, n) return assert(find(s, function(c) return c.Name == n end), n) end,
        GetAttribute = function(s, n) return s.data["@" .. n] end, Destroy = function(s) s.dead = true end, IsDescendantOf = function() return true end, GetPivot = function(s) return { Position = s.data.at } end }
      M.__index = function(s, k) return if s.data[k] ~= nil then s.data[k] else methods[k] end
      M.__newindex = function(s, k, v) log[s.class .. "." .. k] = true if flags.nolut and k == "ColorLutContent" then error("no such property") end s.data[k] = v if k == "Parent" and v then table.insert(v.kids, s) end end
      local Instance = { new = make } local task = { spawn = function(f) table.insert(spawned, coroutine.create(f)) end, wait = function() coroutine.yield() end }
      local Lighting = make("Lighting") Lighting.data.ExposureCompensation = .5 local old = make("BloomEffect") old.Parent = Lighting old.data.Enabled = true
      local cam = make("Camera") cam.data.CFrame = { Position = Vector3.new(0, 5, 0) } local char = make("Model") char.data.at = Vector3.new(0, 5, 12) local tree = make("Model") tree.data.at = Vector3.new(9, 0, 0)
      local gui = make("PlayerGui") local player = make("Player") player.data.Character = char gui.Parent = player
      local workspace = make("Workspace") workspace.data.CurrentCamera = cam workspace.data.Raycast = function() return flags.cave end
      local services = { Lighting = Lighting, Players = { LocalPlayer = player, GetPlayers = function() return { player } end }, CollectionService = { GetTagged = function(_, t) assert(t == "Outline") return { tree } end }, RunService = { RenderStepped = { Connect = function(_, f) signal.step = f end } },
        AssetService = { CreateEditableImage = function(_, o) if flags.noimage then error("not allowed") end return { Size = o.Size, WritePixelsBuffer = function(s, _, z, b) assert(buffer.len(b) == z.X * z.Y * 4) s.pixels = b end } end } }
      local game = { IsLoaded = function() return true end, GetService = function(_, n) return assert(services[n], n) end }
      local script = make("Script") script.data["@UseLut"] = ${flags.includes('sliders') ? 'false' : 'true'} script.data["@LutId"] = 0 script.data["@FlipLut"] = false
      local look = make("ModuleScript") look.data.Name = "Look" look.Parent = script local lutText = make("StringValue") lutText.data.Name = "Lut" lutText.data.Value = ${JSON.stringify(lut)} lutText.Parent = script
      local play = make("BindableEvent") play.data.Name = "Play" play.data.Event = { Connect = function(_, f) signal.play = f end } play.Parent = script
      local rig = make("ModuleScript") rig.data.Name = "Rig" rig.Parent = script
      local require = function(m) if m == rig then return (function() ${body(rig)} end)() end assert(m == look) return ${js.lua(js.lookTable(p))} end
      do ${body(runtime)} end
      for _, c in spawned do assert(coroutine.resume(c)) end
      local function wait(s) for _ = 1, math.round(s * 60) do clock += 1 / 60 signal.step(1 / 60) end end
      local function get(class, extra) return find(Lighting, function(c) return c.class == class and c ~= old and (not extra or c.data[extra] ~= nil) end) end
      wait(.1) local calm = Lighting.ExposureCompensation local extra = find(Lighting, function(c) return c.class == "ColorCorrectionEffect" and c.data.Enabled == false end) assert(extra)
      signal.play("Power up") wait(.2) local mid, on = Lighting.ExposureCompensation, extra.Enabled wait(3) local after = Lighting.ExposureCompensation assert(extra.Enabled == false)
      signal.play("Underwater", 60) wait(20) assert(extra.Enabled) signal.play("Underwater", 0) wait(1) assert(not extra.Enabled, "a held moment must end") signal.play("nope") assert(log.warn)
      local colour = find(Lighting, function(c) return c.class == "ColorCorrectionEffect" and c ~= extra end) local lut = colour and colour.data.ColorLutContent local hl = 0 for _, c in workspace.kids do if c.class == "Folder" then hl = #c.kids end end
      local function pixel(x, y) return if lut then buffer.readu32(lut.pixels, (y * 1024 + x) * 4) else -1 end wait(4) local names = {} for k in log do table.insert(names, k) end table.sort(names)
      return table.concat({ tostring(old.Enabled), calm, mid, after, tostring(on), hl, pixel(5 * 32 + 9, 20), if colour then colour.data.TintColor and colour.data.TintColor.B or -1 else -2, Lighting.ExposureCompensation, Lighting.ClockTime or -1 }, "|"), table.concat(names, " ")`;
    const [line, names] = await state.loadstring(code, 'postfx', true)(), [old, calm, mid, after, on, lines, pixel, tint, cave, clock] = line.split('|'); return { p, d: js.bake(js.grader(p)), old, calm: +calm, mid: +mid, after: +after, on, lines: +lines, pixel: +pixel, tint: +tint, cave: +cave, clock: +clock, names };
  };
  const seen = new Set(); for (const name in js.LOOKS) {
    const r = await run(name), i = (5 * 1024 + 20 * 32 + 9) * 3; for (const n of r.names.split(' ')) seen.add(n); assert.equal(r.old, 'false', 'the place\'s own bloom must be switched off'); assert.ok(Math.abs(r.calm - .5 - r.p.exposure) < 1e-3 && Math.abs(r.after - r.calm) < 1e-3 && r.on === 'true'); assert.ok(r.mid > r.calm + .5, `${name}: a moment changes exposure`); assert.equal(r.lines, r.p.outline ? 2 : 0); if (r.p.world) assert.equal(r.clock, r.p.clock);
    if (js.plainGrade(r.p)) assert.equal(r.pixel, -1); else assert.equal(r.pixel, (r.d[i] | r.d[i + 1] << 8 | r.d[i + 2] << 16 | 255 << 24) >>> 0, `${name}: Roblox and the preview must use the same colours`);
  }
  for (const flag of ['nolut = true', 'noimage = true', 'sliders = true']) { const r = await run('Golden hour', flag); assert.ok(Math.abs(r.tint - js.fit(r.p).q[5]) < 1e-3, `${flag}: falls back to the sliders`); }
  const cave = await run('Neon night', 'cave = true'); assert.ok(Math.abs(cave.cave - .5 - cave.p.exposure - cave.p.adapt) < .02, 'eyes adapt under a roof'); if (process.env.NAMES) console.log([...seen].join(' ')); console.log('roblox: ok');
}

const open = async (extra = {}, script) => { const { chromium } = createRequire('/opt/')('playwright'), b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] }), c = await b.newContext({ viewport: { width: 1000, height: 600 }, ...extra }), pg = await c.newPage(), errors = []; pg.on('pageerror', e => errors.push(e.message)); pg.on('console', m => /WebGL|GL_INVALID/.test(m.text()) && !/GPU stall/.test(m.text()) && errors.push(m.text())); if (script) await pg.addInitScript(script); await pg.goto(file.href); return { b, pg, errors }; };
const ready = pg => pg.waitForFunction(() => window.POSTFX?.ready(), null, { timeout: 90000 });

if (want('app')) {
  const { b, pg, errors } = await open(); await ready(pg); const get = f => pg.evaluate(f), down = async sel => { const [d] = await Promise.all([pg.waitForEvent('download'), pg.click(sel)]); return readFileSync(await d.path()); };
  await pg.click('#panel .card:nth-child(4)'); assert.equal(await get(() => POSTFX.P.name), 'Cel comic'); await pg.click('#undo'); assert.equal(await get(() => POSTFX.P.name), 'Painterly wilds'); await pg.click('#redo'); assert.equal(await get(() => POSTFX.P.bands), 4);
  for (const t of ['light', 'colour', 'cel', 'lens', 'moments', 'export']) { await pg.click('#tab-' + t); assert.ok(await get(() => document.querySelectorAll('#panel input, #panel button').length) > 1); assert.deepEqual(await get(() => [...document.querySelectorAll('#panel input, #panel select')].filter(e => !e.labels?.length && !e.ariaLabel).map(e => e.id)), []); }
  const model = String(await down('#rbx')), png = await down('#lutpng'), cube = String(await down('#lutcube')), json = await down('#json'); assert.ok(model.startsWith('<roblox') && model.includes('RunContext">2<')); assert.deepEqual([png.readUInt32BE(16), png.readUInt32BE(20)], [1024, 32]);
  const pick = async (sel, name, buffer) => { const [c] = await Promise.all([pg.waitForEvent('filechooser'), pg.click(sel)]); await c.setFiles({ name, mimeType: 'application/octet-stream', buffer }); await pg.waitForTimeout(700); };
  const expected = await get(() => POSTFX.b64(POSTFX.bake(POSTFX.grader(POSTFX.P)))); await pg.click('#tab-colour'); await pick('#addlut', 'mine.png', png); assert.equal(await get(() => POSTFX.P.lut + POSTFX.P.ownName), 'Your ownmine'); assert.equal(await get(() => POSTFX.P.own), expected, 'an exported LUT picture must come back unchanged');
  await pick('#addlut', 'mine.cube', Buffer.from(cube)); assert.equal(await get(() => POSTFX.P.lut), 'Your own'); await pick('#addlut', 'bad.cube', Buffer.from('hello')); assert.match(await pg.textContent('#say'), /not a complete/);
  await pg.click('#tab-export'); await pick('text=Open project', 'a.json', json); assert.equal(await get(() => POSTFX.P.name), 'Cel comic');
  /* The preview must show the baked colours: a flat grey picture has to come out as the LUT says */
  const shot = async () => { await pg.waitForTimeout(900); const buf = (await pg.locator('#gl').screenshot()).toString('base64'); return pg.evaluate(async s => { const i = new Image(); i.src = 'data:image/png;base64,' + s; await i.decode(); const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const g = c.getContext('2d'); g.drawImage(i, 0, 0); return [...g.getImageData(i.width / 2, i.height / 3, 1, 1).data].slice(0, 3); }, buf); };
  const flat = await get(() => { const c = document.createElement('canvas'); c.width = 64; c.height = 36; const g = c.getContext('2d'); g.fillStyle = 'rgb(165,99,66)'; g.fillRect(0, 0, 64, 36); return c.toDataURL().split(',')[1]; }); await pick('#views button:nth-child(4)', 'flat.png', Buffer.from(flat, 'base64'));
  for (const q of [{}, { lut: 'Teal and orange' }, { lut: 'Cross process', bands: 5 }]) { await pg.evaluate(q => POSTFX.P = { ...q, bloom: 0, rays: 0 }, q); const got = await shot(), should = js.grader(js.conform(q))([165 / 255, 99 / 255, 66 / 255]).map(v => v * 255); assert.ok(far(got, should) < 7, `${JSON.stringify(q)}: shown ${got}, expected ${should.map(Math.round)}`); }
  await pg.click('#views button:nth-child(1)'); await pg.click('#compare'); await pg.focus('#split'); await pg.keyboard.press('ArrowLeft'); assert.ok(Math.abs(await get(() => POSTFX.ui.split) - .47) < .001); await pg.waitForTimeout(600); await pg.evaluate(() => { POSTFX.P = POSTFX.look('Noir'); }); await pg.click('#tab-light'); await pg.focus('#bloom'); await pg.keyboard.press('ArrowRight'); await pg.waitForTimeout(700); await pg.reload(); await ready(pg); assert.equal(await get(() => POSTFX.P.name + POSTFX.P.bloom), 'Noir0.62', 'work is kept between visits');
  assert.deepEqual(errors, []); await b.close(); console.log('app: ok');
}

if (want('start')) await Promise.all([ // places where graphics or storage are limited
  ['no bright-light pictures', {}, () => { const g = WebGL2RenderingContext.prototype, o = g.getExtension; g.getExtension = function (n) { return /color_buffer/.test(n) ? null : o.call(this, n); }; }, null],
  ['phone without storage', { viewport: { width: 390, height: 800 }, isMobile: true, hasTouch: true }, () => Object.defineProperty(window, 'localStorage', { get() { throw new Error('blocked'); } }), null],
  ['no WebGL2', {}, () => { const o = HTMLCanvasElement.prototype.getContext; HTMLCanvasElement.prototype.getContext = function (t, ...a) { return t === 'webgl2' ? null : o.call(this, t, ...a); }; }, /WebGL2 turned off/],
  ['refused shader', {}, () => { const g = WebGL2RenderingContext.prototype; g.getShaderParameter = () => false; g.getShaderInfoLog = () => ''; }, /refused the scene shader \(no reason given\)/],
].map(async ([name, extra, script, message]) => { const { b, pg, errors } = await open(extra, script); if (message) { await pg.waitForSelector('#fail'); assert.match(await pg.textContent('#fail'), message); } else { await ready(pg); assert.equal(await pg.$('#fail'), null); assert.deepEqual(errors, []); assert.ok(await pg.evaluate(() => document.documentElement.scrollWidth <= innerWidth && document.getElementById('gl').getBoundingClientRect().height > 200)); await pg.screenshot({ path: process.env.SHOTS ? `${process.env.SHOTS}/${name}.png` : undefined }); } await b.close(); console.log(`start, ${name}: ok`); }));
