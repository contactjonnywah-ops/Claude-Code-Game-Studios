// PROTOTYPE - NOT FOR PRODUCTION
// Rewrites the asset list F in index.html with each file's real size (KB) and a short content hash: node tools/stamp-assets.cjs
// The loader keys its download cache on that hash, so a changed asset is always fetched fresh and an unchanged one never is.
// Run it after changing any file under assets/ or vendor/.
const fs = require('fs'), crypto = require('crypto'), P = 'index.html'; let s = fs.readFileSync(P, 'utf8');
s = s.replace(/const F = \[(\[.*?\])\]/, (m, body) => 'const F = [' + [...body.matchAll(/\['([^']+)', \d+(?:, '[0-9a-f]+')?\]/g)].map(([, f]) => { const b = fs.readFileSync(f);
  return `['${f}', ${Math.round(b.length / 1024)}, '${crypto.createHash('sha256').update(b).digest('hex').slice(0, 12)}']`; }).join(',') + ']');
fs.writeFileSync(P, s); console.log(s.match(/const F = \[.*?\]\]/)[0].slice(0, 300));
