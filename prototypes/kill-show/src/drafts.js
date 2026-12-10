/* PROTOTYPE - NOT FOR PRODUCTION */
// A set's editor draft (localStorage 'killshow-level-<name>') keeps its pieces where they were when it was saved. When the set's size
// has changed since (in the file, as BIG CHOPPER'S COOKOFF did), fitDraft moves them to fit the room it has now: pieces near a wall
// keep their distance to it, the rest scale toward the centre. A draft records the size it was saved at (size: [hx, hz]); an older
// one without it is judged by its pieces: any past the walls means it was laid out in a bigger room. A set with a rev (layout revision)
// ignores drafts saved against another rev.
'use strict';
function fitDraft(d, L) {
  if (!d || !Array.isArray(d.items) || !L) return d; if (L.rev && d.rev !== L.rev) return null; /* the file's layout was redone since: an older draft no longer applies */
  const P = d.props || {}, hx = P.hx || L.hx, hz = P.hz || L.hz, at = (it) => (it[0] === 'arcWall' ? [6, 7] : it[0] === 'ring' ? null : [1, 2]);
  let [ox, oz] = d.size || [0, 0];
  if (!d.size) { for (const it of d.items) { const k = at(it); if (k && typeof it[k[0]] === 'number') { ox = Math.max(ox, Math.abs(it[k[0]])); oz = Math.max(oz, Math.abs(it[k[1]] || 0)); } }
    const o = Math.max(ox - hx, oz - hz) > 0 ? Math.ceil(Math.max(ox, oz) / 5) * 5 : 0; ox = o ? o * hx / Math.max(hx, hz) : hx; oz = o ? o * hz / Math.max(hx, hz) : hz; } // one old size for both sides
  if (ox === hx && oz === hz) return d;
  const m = (v, H0, H1) => (Math.abs(v) > H0 - 10 ? Math.sign(v) * +(H1 - (H0 - Math.abs(v))).toFixed(2) : +(v * H1 / H0).toFixed(2));
  return Object.assign({}, d, { size: [hx, hz], items: d.items.map((it) => { const k = at(it); if (!k || typeof it[k[0]] !== 'number') return it; const c = it.slice(); c[k[0]] = m(it[k[0]], ox, hx); c[k[1]] = m(it[k[1]] || 0, oz, hz); return c; }) });
}
