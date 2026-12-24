// Run: node test.mjs   (needs Playwright with Chromium installed)
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright');
const here = new URL('.', import.meta.url);

const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: 900, height: 700 } });
const errors = [];
page.on('pageerror', e => errors.push(e.message));
await page.goto(new URL('index.html', here).href);
await page.waitForFunction(() => window.FX);
await page.evaluate(() => FX.simsReady);
const run = (name, fn) => fn().then(() => console.log('ok  ', name), e => { console.error('FAIL', name, '\n    ', e.message); process.exitCode = 1; });

await run('embedded player matches FXPlayer.luau', async () =>
  assert.equal(await page.evaluate(() => FX.LUAU), readFileSync(new URL('FXPlayer.luau', here), 'utf8')));

await run('built plugin matches plugin.luau and FXPlayer.luau', async () => {
  const built = readFileSync(new URL('plugin/FXStudio.rbxmx', here), 'utf8');
  for (const f of ['plugin/plugin.luau', 'FXPlayer.luau']) assert.ok(built.includes(readFileSync(new URL(f, here), 'utf8')), `run node plugin/build.mjs: ${f} changed`);
});

await run('every preset draws particles that change the frame', async () => {
  const r = await page.evaluate(() => {
    FX.ui.playing = false;
    const gl = document.getElementById('gl').getContext('webgl2');
    const grab = (fx, t) => { FX.render(fx, t); const p = new Uint8Array(gl.drawingBufferWidth * gl.drawingBufferHeight * 4); gl.readPixels(0, 0, gl.drawingBufferWidth, gl.drawingBufferHeight, gl.RGBA, gl.UNSIGNED_BYTE, p); return p; };
    const base = grab({ duration: 1, loop: false, layers: [] }, 0);
    return FX.project.effects.map(fx => { const p = grab(fx, fx.loop ? 1 : Math.min(.4, FX.fxEnd(fx) * .2)); let d = 0; for (let i = 0; i < p.length; i += 4) if (Math.abs(p[i] - base[i]) + Math.abs(p[i + 1] - base[i + 1]) + Math.abs(p[i + 2] - base[i + 2]) > 60) d++; return [fx.name, d / (p.length / 4), FX.budget(fx).peak, gl.getError()]; });
  });
  assert.ok(r.length >= 30);
  for (const [name, changed, peak, err] of r) { assert.ok(changed > .002, `${name} changed only ${changed}`); assert.ok(peak > 0 && peak < 600, `${name} peak ${peak}`); assert.equal(err, 0); }
});

await run('scrubbing to the same time gives the same frame', async () => {
  const [a, b] = await page.evaluate(() => { const c = document.getElementById('gl'), f = FX.project.effects[8]; FX.render(f, .3); const a = c.toDataURL(); FX.render(f, .9); FX.render(f, .3); return [a, c.toDataURL()]; });
  assert.ok(a === b);
});

await run('export is valid XML within Roblox limits', async () => {
  const r = await page.evaluate(() => {
    const p = JSON.parse(JSON.stringify(FX.project)); p.ids.tex.Glow = '123'; p.effects[0].layers[0].name = 'A & B <c>'; FX.project = p;
    const d = new DOMParser().parseFromString(FX.rbxmx(FX.project.effects), 'application/xml'), ids = new Set([...d.querySelectorAll('Item')].map(i => i.getAttribute('referent')));
    const seqs = [...d.querySelectorAll('NumberSequence,ColorSequence')].map(s => { const v = s.textContent.trim().split(/\s+/).map(Number), n = s.tagName === 'NumberSequence' ? 3 : 5, t = v.filter((_, i) => i % n === 0); return v.length % n === 0 && v.every(Number.isFinite) && t.length >= 2 && t.length <= 20 && t[0] === 0 && t.at(-1) === 1 && t.every((x, i) => !i || x >= t[i - 1]); });
    return { bad: d.querySelector('parsererror')?.textContent, seqs, refs: [...d.querySelectorAll('Ref')].every(r => ids.has(r.textContent)), url: d.querySelectorAll('url')[0]?.textContent, effects: d.querySelectorAll('Item[class=Folder]').length - FX.project.effects.length - FX.project.combos.reduce((n, c) => n + 1 + c.steps.length, 1) };
  });
  assert.equal(r.bad, undefined); assert.ok(r.seqs.length > 50 && r.seqs.every(Boolean)); assert.ok(r.refs); assert.equal(r.url, 'rbxassetid://123'); assert.equal(r.effects, 1);
});

await run('mesh file is a valid GLB with every shape, both sides and outward normals', async () => {
  const r = await page.evaluate(() => {
    const g = FX.glb(), v = new DataView(g.buffer), jl = v.getUint32(12, true), j = JSON.parse(new TextDecoder().decode(g.slice(20, 20 + jl))), bin = 28 + jl;
    const read = (a, T) => { const x = j.accessors[a], n = x.count * { SCALAR: 1, VEC2: 2, VEC3: 3 }[x.type]; return new T(g.slice(bin + j.bufferViews[x.bufferView].byteOffset, bin + j.bufferViews[x.bufferView].byteOffset + n * 4).buffer); };
    return { head: [v.getUint32(0, true), v.getUint32(8, true) === g.length], shapes: Object.keys(FX.MESHES), out: j.meshes.map((m, k) => {
      const q = m.primitives[0], P = read(q.attributes.POSITION, Float32Array), N = read(q.attributes.NORMAL, Float32Array), I = read(q.indices, Uint32Array), a = j.accessors[q.attributes.POSITION]; let agree = 0, area = 0, inside = true;
      for (let i = 0; i < P.length; i++) if (P[i] < a.min[i % 3] || P[i] > a.max[i % 3]) inside = false;
      for (let i = 0; i < I.length; i += 3) { const [A, B, C] = [0, 1, 2].map(o => [...P.slice(I[i + o] * 3, I[i + o] * 3 + 3)]), u = B.map((x, n) => x - A[n]), w = C.map((x, n) => x - A[n]), n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]], l = Math.hypot(...n); if (l < 1e-7) continue; area++; if (n[0] * N[I[i] * 3] + n[1] * N[I[i] * 3 + 1] + n[2] * N[I[i] * 3 + 2] > 0) agree++; }
      return { name: m.name, tris: I.length / 3, inside, max: Math.max(...I) < P.length / 3, agree: agree / area, finite: P.every(Number.isFinite) && N.every(Number.isFinite), want: FX.MESHES[m.name].tris * (FX.MESHES[m.name].solid ? 1 : 2) };
    }) };
  });
  assert.deepEqual(r.head, [0x46546C67, true]); assert.deepEqual(r.out.map(m => m.name), r.shapes); assert.equal(r.shapes.length, 14);
  for (const m of r.out) { assert.ok(m.inside && m.max && m.finite, m.name); assert.equal(m.tris, m.want); assert.ok(m.tris < 20000); assert.ok(m.agree > .98, `${m.name} normals ${m.agree}`); }
});

await run('mesh layers and frame blending are exported, solid ones without a texture', async () => {
  const r = await page.evaluate(() => {
    const fx = FX.presets().effects.find(f => f.name === 'Titan Slam'), d = new DOMParser().parseFromString(FX.rbxmx([fx]), 'application/xml');
    const at = [...d.querySelectorAll('[name=AttributesSerialize]')].map(e => atob(e.textContent)).filter(t => t.includes('Shape'));
    return { want: fx.layers.filter(l => l.type === 'mesh').length, got: at.length, full: at.every(t => ['Size', 'Center', 'Scale', 'Tall', 'Colors', 'Copies'].every(k => t.includes(k))), decals: d.querySelectorAll('Item[class=Decal]').length, glow: fx.layers.filter(l => l.look === 'Glow').length, blend: [...d.querySelectorAll('[name=FlipbookBlendFrames]')].filter(e => e.textContent === 'true').length };
  });
  assert.equal(r.got, r.want); assert.ok(r.full); assert.equal(r.decals, r.glow); assert.equal(r.blend, 1);
});

await run('a new simulation runs, differs from the built-in one and replaces the stand-in', async () => {
  const r = await page.evaluate(async () => {
    const keep = FX.project, hash = async () => [...new Uint8Array(await crypto.subtle.digest('SHA-1', await FX.texPng('Sim Smoke')))].join(), wait = async k => { for (let i = 0; i < 600 && !FX.sims.has(k); i++) await new Promise(r => setTimeout(r, 100)); return FX.sims.has(k); };
    FX.project = FX.presets(); const shipped = await hash(), d = FX.project.textures['Sim Smoke']; d.seed = 7; const key = FX.simKey(d); FX.runSim(d, 24); const stand = await hash(), done = await wait(key), fresh = await hash(); FX.project = keep; return { stand: stand === shipped, done, differs: fresh !== shipped };
  });
  assert.deepEqual(r, { stand: true, done: true, differs: true });
});

await run('hit-stop holds the clock for real time, then continues, in loops too', async () => {
  const r = await page.evaluate(() => {
    const go = (loop, n) => { const fx = { duration: 1, loop, layers: [{ type: 'hitstop', on: true, start: .1, dur: .2, pace: 0 }] }; Object.assign(FX.ui, { t: 0, last: -1, hold: null }); for (let i = 0; i < n; i++) { FX.advance(fx, .01); FX.ui.last = FX.ui.t; } return FX.ui.t; };
    return [go(false, 20), go(false, 50), go(true, 240)];
  });
  assert.ok(Math.abs(r[0] - .1) < 1e-6, `held at ${r[0]}`); assert.ok(Math.abs(r[1] - .3) < .02, `resumed to ${r[1]}`); assert.ok(Math.abs(r[2] - 2 + 0) < .03, `looped to ${r[2]}`);
});

await run('combo presses are refused, kept, chained and dropped by the timing rules', async () => {
  const r = await page.evaluate(() => { const c = { buffer: .1, steps: [{ next: .3, window: .4 }, { next: .3, window: .4 }] }, s = { step: -1, ready: 0, expires: 0 }; return [[0], [.1], [.25], [.3], [.6], [2]].map(([t]) => [FX.press(c, s, t), !!s.queued]); });
  assert.deepEqual(r, [[0, false], [-1, false], [-1, true], [1, false], [0, false], [0, false]]);
});

await run('combos are cleaned, exported with their steps, and left out when an effect is missing', async () => {
  const r = await page.evaluate(() => {
    const p = FX.presets(), names = p.combos[0].steps.flatMap(s => [s.swing, s.hit]), q = FX.conformProject({ ...JSON.parse(JSON.stringify(p)), combos: [...p.combos, { name: '<b>', steps: [{ swing: 'Nope', at: 'x', next: -5 }, null] }] }), keep = FX.project; FX.project = p;
    const count = list => { const d = new DOMParser().parseFromString(FX.rbxmx(list), 'application/xml'); return [...d.querySelectorAll('Item[class=Folder]')].filter(e => /Buffer|Contact|Swing/.test(atob(e.querySelector(':scope > Properties > [name=AttributesSerialize]')?.textContent || ''))).length; };
    const out = { bad: q.combos[1], all: count(p.effects.filter(e => names.includes(e.name))), one: count([p.effects[0]]) }; FX.project = keep; return out;
  });
  assert.deepEqual(r.bad, { name: 'b', buffer: .25, steps: [{ swing: '', hit: '', at: .08, next: .05, window: .4 }] }); assert.equal(r.all, 4); assert.equal(r.one, 0);
});

await run('every sound renders to clean, mastered 48 kHz stereo', async () => {
  const r = await page.evaluate(async () => Promise.all(Object.entries(FX.presets().sounds).map(async ([n, p]) => {
    const b = await FX.renderPatch(p), L = b.getChannelData(0), N = L.length, v = new DataView(FX.wav(b).buffer); let bad = 0, step = 0, pk = 0;
    for (let i = 0; i < N; i++) { if (!Number.isFinite(L[i])) bad++; if (i) step = Math.max(step, Math.abs(L[i] - L[i - 1])); }
    for (let i = 44; i < v.byteLength; i += 2) pk = Math.max(pk, Math.abs(v.getInt16(i, true)));
    return { n, loop: p.loop, bad, pk, rate: v.getUint32(24, true), channels: v.getUint16(22, true), size: v.getUint32(40, true) === v.byteLength - 44, ...b.stats, target: p.loud, seam: Math.abs(L[0] - L[N - 1]) / step, end: Math.abs(L[N - 1]) };
  })));
  assert.ok(r.length >= 40);
  for (const s of r) { assert.equal(s.bad, 0, s.n); assert.equal(s.rate, 48000); assert.equal(s.channels, 2); assert.ok(s.size); assert.ok(s.pk > 1000 && s.pk < 32000, `${s.n} peak ${s.pk}`); assert.ok(s.peak <= -.99, `${s.n} true peak ${s.peak}`);
    assert.ok(s.lufs > s.target - 5.5 && s.lufs < s.target + 1, `${s.n} ${s.lufs} LUFS, wanted ${s.target}`); assert.ok(s.mono > -4, `${s.n} mono ${s.mono}`); assert.ok(s.loop ? s.seam < 1 : s.end < .001, `${s.n} clicks at the ${s.loop ? 'loop' : 'end'}`); }
});

await run('takes differ, and the same take always renders the same', async () => {
  const [a, b, c] = await page.evaluate(async () => { const p = FX.presets().sounds.Punch, d = async (q, v) => FX.wav(await FX.renderPatch(q, v)).join(); return [await d(p, 0), await d({ ...p, group: 'x' }, 0), await d(p, 1)]; });
  assert.ok(a === b); assert.ok(a !== c);
});

await run('old projects get remastered sounds but keep edited and uploaded ones', async () => {
  const r = await page.evaluate(() => {
    const old = { dur: .6, drive: 1, reverb: 0, room: .1, layers: [['square', .5, .3, 880, 110, 18000, 18000, 0], ['square', .35, .25, 440, 60, 18000, 18000, .05], ['noise', .6, .35, 200, 60, 6000, 700, 0]].map(([wave, gain, decay, f0, f1, c0, c1, delay]) => ({ wave, gain, delay, attack: .002, decay, f0, f1, filter: 'lowpass', c0, c1, q: .7, vib: 0, vibRate: 6 })) };
    const open = (p, ids) => { const q = FX.conformProject({ v: 2, effects: [{ name: 'a', layers: [] }], sounds: { Retro: p }, ids: { snd: ids } }); return [q.sounds.Retro.loud, !!q.sounds.Gunshot]; };
    return { fresh: open(old, {}), edited: open({ ...old, drive: 2 }, {}), uploaded: open(old, { Retro: '5' }) };
  });
  assert.deepEqual(r, { fresh: [-17, true], edited: [-14, true], uploaded: [-14, true] });
});

await run('export carries every uploaded take and the loop settings', async () => {
  const r = await page.evaluate(() => {
    const keep = FX.project, p = FX.presets(); p.ids.snd = { Slash: '11', 'Slash take 3': '13' }; FX.project = p;
    const d = new DOMParser().parseFromString(FX.rbxmx([p.effects[0], p.effects[3]]), 'application/xml'), snd = [...d.querySelectorAll('Item[class=Sound]')], a = snd.map(s => atob(s.parentElement.querySelector('[name=AttributesSerialize]').textContent));
    FX.project = keep; return { urls: snd.map(s => s.querySelector('url')?.textContent ?? null), loop: a.map(t => t.includes('Looped') && t.includes('Vary') && t.includes('Far')) };
  });
  assert.deepEqual(r.urls, ['rbxassetid://11', 'rbxassetid://13', 'rbxassetid://11', 'rbxassetid://13', null]); assert.ok(r.loop.every(Boolean));
});

await run('PNG decodes and keeps colour under transparent pixels', async () => {
  const r = await page.evaluate(async () => { const b = await FX.texPng('Ring'), im = await createImageBitmap(new Blob([b], { type: 'image/png' })); const raw = await new Response(new Blob([b.slice(41, b.length - 16)]).stream().pipeThrough(new DecompressionStream('deflate'))).arrayBuffer(); return [im.width, ...new Uint8Array(raw).slice(1, 5)]; });
  assert.equal(r[0], 1024); assert.equal(r[4], 0); assert.ok(r[1] > 200, `corner RGB ${r[1]}`);
});

await run('hostile or broken project files are cleaned up', async () => {
  const r = await page.evaluate(() => {
    const p = FX.conformProject({ effects: [{ name: '<img onerror=1>', layers: [{ type: 'emitter', tex: '__proto__', size: [[.5, 1e9], [.2, 'x']], life: [NaN, -4], color: [[0, 'red']] }, { type: 'constructor' }, null] }] }), l = p.effects[0].layers;
    let threw = 0; for (const bad of [null, {}, { effects: [] }]) try { FX.conformProject(bad); } catch { threw++; }
    return { name: p.effects[0].name, n: l.length, l: l[0], threw, ok: Object.hasOwn(p.textures, l[0].tex) };
  });
  assert.ok(!/[<>=]/.test(r.name)); assert.equal(r.n, 1); assert.ok(r.ok); assert.ok(r.l.life.every(v => v >= .03)); assert.equal(r.l.size.at(-1)[0], 1); assert.equal(r.threw, 3);
});

await run('every style restyles an effect and changes its texture', async () => {
  const r = await page.evaluate(async () => {
    const p = FX.presets(), before = Object.keys(p.textures).length, seen = [];
    for (const k in FX.STYLES) { const c = FX.restyle(p, p.effects[1], k); p.effects.push(c); seen.push([k, c.layers.filter(l => l.tex).every(l => p.textures[l.tex].finish === FX.STYLES[k].finish)]); }
    const again = FX.restyle(p, p.effects.at(-1), 'cel'); FX.project = p; const clean = FX.conformProject(JSON.parse(JSON.stringify(p)));
    const px = {}; for (const n of ['Ring', ...Object.values(FX.STYLES).map(s => `Ring ${s.label}`)]) px[n] = [...new Uint8Array(await crypto.subtle.digest('SHA-1', await FX.texPng(n)))].join();
    return { seen, added: Object.keys(p.textures).length - before, again: again.layers[1].tex, same: JSON.stringify(clean.effects) === JSON.stringify(p.effects), unique: new Set(Object.values(px)).size };
  });
  for (const [k, ok] of r.seen) assert.ok(ok, k); assert.equal(r.again, 'Burst Storybook cel'); assert.ok(r.same, 'restyled effects survive save and load'); assert.equal(r.unique, 8, 'ruins and crystal share one finish');
});

await run('undo restores a deleted effect', async () => {
  const n = () => page.evaluate(() => FX.project.effects.length), before = await n();
  await page.getByRole('button', { name: 'Delete effect' }).click(); assert.equal(await n(), before - 1);
  await page.getByRole('button', { name: 'Undo' }).click(); assert.equal(await n(), before);
});

await run('phone layout shows the preview and does not overflow sideways', async () => {
  await page.setViewportSize({ width: 390, height: 844 });
  const r = await page.evaluate(() => { const b = document.getElementById('gl').getBoundingClientRect(); scrollTo(0, 1200); const s = document.getElementById('gl').getBoundingClientRect(); return { w: b.width, h: b.height, stuck: s.top, page: document.documentElement.scrollWidth }; });
  assert.ok(r.w >= 380 && r.h > 300, `canvas ${r.w}x${r.h}`); assert.equal(Math.round(r.stuck), 0); assert.ok(r.page <= 390, `page width ${r.page}`);
  await page.getByRole('button', { name: 'Export to Roblox' }).click();
  assert.ok(await page.getByRole('button', { name: 'Download .rbxmx' }).evaluate(b => { const y = b.getBoundingClientRect().top; return y > 0 && y < innerHeight; }), 'export panel not in view');
});

await run('no page errors', async () => assert.deepEqual(errors, []));
await browser.close();
