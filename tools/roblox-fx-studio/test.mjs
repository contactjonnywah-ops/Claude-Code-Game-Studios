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
const run = (name, fn) => fn().then(() => console.log('ok  ', name), e => { console.error('FAIL', name, '\n    ', e.message); process.exitCode = 1; });

await run('embedded player matches FXPlayer.luau', async () =>
  assert.equal(await page.evaluate(() => FX.LUAU), readFileSync(new URL('FXPlayer.luau', here), 'utf8')));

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
    return { bad: d.querySelector('parsererror')?.textContent, seqs, refs: [...d.querySelectorAll('Ref')].every(r => ids.has(r.textContent)), url: d.querySelectorAll('url')[0]?.textContent, effects: d.querySelectorAll('Item[class=Folder]').length - FX.project.effects.length };
  });
  assert.equal(r.bad, undefined); assert.ok(r.seqs.length > 50 && r.seqs.every(Boolean)); assert.ok(r.refs); assert.equal(r.url, 'rbxassetid://123'); assert.equal(r.effects, 1);
});

await run('every sound renders to an audible, unclipped WAV', async () => {
  const r = await page.evaluate(async () => { const out = []; for (const [n, p] of Object.entries(FX.project.sounds)) { const w = FX.wav(await FX.renderPatch(p)), v = new DataView(w.buffer); let pk = 0; for (let i = 44; i < w.length; i += 2) pk = Math.max(pk, Math.abs(v.getInt16(i, true))); out.push([n, String.fromCharCode(...w.slice(0, 4)), v.getUint32(24, true), v.getUint32(40, true) === w.length - 44, pk]); } return out; });
  assert.ok(r.length >= 20);
  for (const [n, riff, rate, size, pk] of r) { assert.equal(riff, 'RIFF'); assert.equal(rate, 44100); assert.ok(size); assert.ok(pk > 25000 && pk < 32767, `${n} peak ${pk}`); }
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
