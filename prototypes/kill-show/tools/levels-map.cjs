// PROTOTYPE - NOT FOR PRODUCTION
// Draws every set from above, as the set editor shows it (pieces, doorways, stage, trapdoor spots, problems in red),
// and saves one PNG per set to tools/maps/. Usage: node tools/levels-map.cjs   (needs playwright)
const { chromium } = require('playwright'), path = require('path'), fs = require('fs');
(async () => {
  const out = path.join(__dirname, 'maps'); fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 1180, height: 900 } });
  await p.goto('file://' + path.join(__dirname, '..', 'editor.html')); await p.waitForFunction(() => typeof L !== 'undefined' && L);
  const n = await p.evaluate(() => LEVELS.length);
  for (let i = 0; i < n; i++) { const name = await p.evaluate((i) => { load(i); return L.name; }, i);
    const f = path.join(out, name.toLowerCase().replace(/^the /, '').replace(/\W+/g, '-') + '.png'); await p.locator('#cv').screenshot({ path: f }); console.log(f); }
  await b.close();
})();
