// node test.mjs <wood>   one wood: slider extremes, triangles, chopping, falling and splitting on every ground
// node test.mjs page     the page itself: start, chop, fall, split, code, phone
import fs from 'node:fs'; import path from 'node:path'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), html = fs.readFileSync(path.join(here,'index.html'),'utf8'), what = process.argv[2] || 'hardwood';
let bad = 0; const ok = (good, text) => { if (!good) { bad++; console.log('FAIL',text); } };

if (what !== 'page') {
  const code = html.slice(html.indexOf('/* @core */'),html.indexOf('/* @page */')); if (code.length < 1e4) throw Error('the core markers are gone');
  const m = new Function(code+';return { SLIDERS, CROWNS, LEAVES, WOODS, LANDS, design, grow, Fall, trunkMesh, branchMesh, leafMesh, hypot }')(), LIMIT = 20000; // Roblox: triangles in one MeshPart
  const cut = (f, g, p, y) => { const c = g.axis(y); return f.strike({ piece:p, y, angle:0, p:[c[0]+g.radius(y),y,c[2]] },[1,0]); };
  const check = (o, name) => { const g = m.grow(o), f = new m.Fall(g,m.LANDS.flat), parts = { trunk:m.trunkMesh(g,f.pieces), branches:m.branchMesh(g), leaves:m.leafMesh(g) };
    for (const k in parts) { ok(parts[k].v.every(Number.isFinite),`${name}: ${k} has a broken corner`); ok(parts[k].i.length/3 <= LIMIT,`${name}: ${k} has ${parts[k].i.length/3} triangles`); }
    for (let k = 0; k < o.hits; k++) { cut(f,g,f.pieces[0],Math.min(2.6,o.height*.1)); for (let i = 0; i < 4; i++) f.step(1/60,1); } for (let i = 0; i < 60; i++) f.step(1/60,1); ok(f.b.every(b => Number.isFinite(b.x+b.y+b.z+b.ax)),`${name}: the fall broke`); return parts; };
  const base = m.design(what,1); let most = 0; const count = p => most = Math.max(most,...Object.values(p).map(q => q.i.length/3)); count(check(base,what));
  for (const k in m.SLIDERS) for (const v of m.SLIDERS[k].slice(1,3)) count(check({ ...base, [k]:v },`${what} ${k} ${v}`));
  for (const side of [1,2]) count(check({ ...base, ...Object.fromEntries(Object.entries(m.SLIDERS).map(([k,s]) => [k,s[side]])) },`${what} everything ${side === 1 ? 'least' : 'most'}`));
  for (const crown in m.CROWNS) count(check({ ...base, crown },`${what} ${crown}`)); for (const leaves in m.LEAVES) count(check({ ...base, leaves },`${what} ${leaves}`));
  for (const land in m.LANDS) { const o = m.design(what,3), g = m.grow(o), f = new m.Fall(g,m.LANDS[land]), name = `${what} on ${land}`, high = b => b.y-f.ground(b.x,b.z);
    const energy = () => f.b.reduce((s,b) => { if (!b.im) return s; const a = b.wx*b.ax+b.wy*b.ay+b.wz*b.az; return s+.5/b.im*(b.vx**2+b.vy**2+b.vz**2)+.5*((b.wx**2+b.wy**2+b.wz**2-a*a)/b.iT+a*a/b.iA)+f.G/b.im*high(b); },0);
    for (let k = 0; k < o.hits; k++) { ok(!f.down,`${name}: fell before its last strike`); cut(f,g,f.pieces[0],2.6); for (let i = 0; i < 30; i++) f.step(1/60,.5); } ok(f.down,`${name}: did not fall`);
    const start = energy(); let peak = 0, t = 0; while (t < 14 && f.step(1/60,.5)) { t += 1/60; peak = Math.max(peak,energy()/start); } ok(peak < 1.12,`${name}: gains energy, ${peak.toFixed(2)}`);
    const trunk = f.b[1]; ok(Math.abs(trunk.ay) < .75,`${name}: the trunk stands, ${trunk.ay.toFixed(2)}`); ok(m.hypot(trunk.vx,trunk.vy,trunk.vz) < (land === 'flat' ? .5 : 4),`${name}: the trunk is still moving`);
    const all = f.b.reduce((s,b) => s+b.cards.length,0), left = f.b.reduce((s,b) => s+b.left*b.cards.length,0)/all; ok(left > .2 && left < .9,`${name}: ${Math.round(left*100)}% of the leaves are left`);
    const far = Math.max(...f.b.map(b => m.hypot(b.x,b.z))); ok(far < 75,`${name}: something flew ${far.toFixed(0)} studs`);
    const n = f.pieces.length; for (let c = 0; c < 2; c++) { const p = f.pieces.reduce((a,b) => b.y1-b.y0 > a.y1-a.y0 ? b : a); for (let k = 0; k < Math.ceil(o.hits*.6); k++) { const o = cut(f,g,p,(p.y0+p.y1)/2); for (let i = 0; i < 20; i++) f.step(1/60,.5); if (o.split) break; } } ok(f.pieces.length === n+2,`${name}: ${f.pieces.length} pieces after two cuts`);
    for (let i = 0; i < 240; i++) f.step(1/60,.5); for (const p of f.pieces) { const b = f.b[p.id]; ok(b.r*Math.sqrt(Math.max(0,1-b.ay*b.ay))-high(b) < .5,`${name}: a log sank`); }
    console.log(name,'peak',peak.toFixed(2),'rest',t.toFixed(1),'leaves',left.toFixed(2),'far',far.toFixed(0)); }
  console.log('most triangles in one part',most);
} else {
  let pw; try { pw = createRequire('/usr/lib/node_modules/')('playwright'); } catch { pw = createRequire(import.meta.url)('playwright'); }
  const b = await pw.chromium.launch({ args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'] });
  for (const phone of [false,true]) { const name = phone ? 'phone' : 'desktop', p = await b.newPage({ viewport:phone ? { width:390, height:800 } : { width:1100, height:760 }, hasTouch:phone }); p.on('pageerror',e => ok(false,`${name}: ${e.message}`)); p.on('console',m => { if (m.type() === 'error') ok(false,`${name}: ${m.text()}`); });
    await p.goto('file://'+path.join(here,'index.html')); await p.waitForFunction(() => window.TREE,{ timeout:20000 });
    const r = await p.evaluate(() => { const T = window.TREE; T.still = true; T.use({ wood:'cherry', seed:4 }); T.run(.1); const full = T.fall.b.reduce((s,b) => s+b.left*b.cards.length,0), n = T.d.hits; T.swing(); T.run(.6); const loose = T.litter.l.length; for (let i = 1; i < n; i++) { T.swing(); T.run(.4); } const down = T.fall.down; T.run(4); const a = T.fall.pieces.length; for (let i = 0; i < n; i++) { T.swing(); T.run(.3); }
      const text = atob(T.code().slice(6)), px = new Uint8Array(4), gl = document.querySelector('canvas').getContext('webgl2'); T.draw(1/60); gl.readPixels(20,20,1,1,gl.RGBA,gl.UNSIGNED_BYTE,px); return { full, loose, down, a, more:T.fall.pieces.length, text, px:[...px], wide:document.documentElement.scrollWidth-innerWidth }; });
    ok(r.loose > 5,`${name}: a strike shook ${r.loose} leaves loose`); ok(r.down,`${name}: the tree stands`); ok(r.more > r.a,`${name}: the log did not split`); ok(r.px[0]+r.px[1]+r.px[2] > 30,`${name}: the picture is black`); ok(r.wide <= 0,`${name}: wider than the screen`); ok(/cherry/.test(r.text),`${name}: no code`); console.log(name,JSON.stringify(r).slice(0,300)); await p.close(); }
  await b.close();
}
console.log(what,bad ? `${bad} FAILED` : 'PASS'); process.exit(bad ? 1 : 0);
