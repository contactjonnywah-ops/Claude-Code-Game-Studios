// PROTOTYPE - NOT FOR PRODUCTION
/* Makes the two recordings the page plays: node bake.mjs water | duel [seed] */
import fs from 'node:fs'; import path from 'node:path'; import zlib from 'node:zlib'; import { createRequire } from 'node:module'; import { here, page } from './build.mjs';
const { chromium } = createRequire('/usr/lib/node_modules/')('playwright'), what = process.argv[2];
const b = await chromium.launch({ args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'] }), p = await (await b.newContext({ viewport:{ width:320, height:200 } })).newPage(); p.on('pageerror',e => { console.log('ERR',e.message); process.exitCode = 1; });
const save = (n, b64) => { const z = zlib.gzipSync(Buffer.from(b64,'base64'),{ level:9 }); fs.writeFileSync(path.join(here,'bake',n+'.gz'),z); console.log(n,(z.length/1024).toFixed(0)+' KB'); };
const B64 = `const b64 = a => { let s = ''; for (let i = 0; i < a.length; i += 8192) s += String.fromCharCode(...a.subarray(i,i+8192)); return btoa(s); };`;
if (what === 'water') { // the river runs until it has come to rest
  const f = path.join(here,'bake','page.html'); fs.writeFileSync(f,page({ WATERBAKE:'', DUEL:'' })); await p.goto('file://'+f+'?manual=1&bake=1'); await p.evaluate('demo.ready'); for (let k = 0; k < 20; k++) await p.evaluate('demo.Water.world.awake.fill(1); void demo.Water.world.run(200)');
  save('water',await p.evaluate(`${B64} b64(demo.Water.baked())`)); fs.unlinkSync(f);
}
if (what === 'duel') { const { record } = await import('./duel.mjs'); save('duel',await record(p,B64,+(process.argv[3] || 1))); }
await b.close();
