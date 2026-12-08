/* PROTOTYPE - NOT FOR PRODUCTION */
// ---------- set-piece 3D models (assets/models.js): the user's Meshy models, built once and shared by every copy ----------
// model(key) -> { g, mat, min, max, size } or null when the asset is missing (callers keep their old box/cylinder then).
const MODELS = {};
function model(k) {
  if (k in MODELS) return MODELS[k]; const D = (window.AI_MODELS || {})[k]; if (!D) return (MODELS[k] = null);
  const b = (x, A) => new A(Uint8Array.from(atob(x), (c) => c.charCodeAt(0)).buffer), g = new T.BufferGeometry(), R = D.ref && model(D.ref); // ref: a part of another model (same vertices, its own triangles)
  if (R) for (const a of ['position', 'normal', 'uv']) g.setAttribute(a, R.g.getAttribute(a));
  else { g.setAttribute('position', new T.BufferAttribute(b(D.pos, Float32Array), 3)); g.setAttribute('normal', new T.BufferAttribute(b(D.nrm, Float32Array), 3)); g.setAttribute('uv', new T.BufferAttribute(b(D.uv, Float32Array), 2)); }
  g.setIndex(new T.BufferAttribute(b(D.idx, D.idx32 ? Uint32Array : Uint16Array), 1)); g.computeBoundingSphere();
  let mat = R && R.mat; if (!mat) { const t = new T.TextureLoader().load(D.tex); t.flipY = false; t.colorSpace = T.SRGBColorSpace;
    mat = new T.MeshLambertMaterial({ map: t, emissiveMap: t, emissive: CFG.models.selfLit, side: T.DoubleSide }); } // a little self-lit so they read in the dark studios
  return (MODELS[k] = { g, mat, min: D.min, max: D.max, size: D.max.map((v, i) => v - D.min[i]) });
}
const HIDDEN = new T.MeshBasicMaterial({ visible: false }); // for boxes kept only as colliders and bullet stops
// A model fitted to sx * sy * sz (its own axes), centred on parent's origin and turned ry; for things that already move (barriers, press heads).
function modelIn(k, parent, sx, sy, sz, ry = 0) {
  const M = model(k); if (!M) return null; const kx = sx / M.size[0], ky = sy / M.size[1], kz = sz ? sz / M.size[2] : kx, m = new T.Mesh(M.g, M.mat), o = new T.Group();
  m.scale.set(kx, ky, kz); m.position.set(-(M.min[0] + M.size[0] / 2) * kx, -(M.min[1] + M.size[1] / 2) * ky, -(M.min[2] + M.size[2] / 2) * kz); o.add(m); o.rotation.y = ry; parent.add(o); return o;
}
// Place a model fitted to a box: sx wide (x), sy tall, sz deep (z; null keeps the x scale), standing on y, centred on x/z, turned ry.
function placeModel(k, x, y, z, sx, sy, sz, ry = 0) {
  const M = model(k); if (!M) return null; const kx = sx / M.size[0], ky = sy / M.size[1], kz = sz ? sz / M.size[2] : kx;
  const m = new T.Mesh(M.g, M.mat), o = new T.Group(); m.scale.set(kx, ky, kz);
  m.position.set(-(M.min[0] + M.size[0] / 2) * kx, -M.min[1] * ky, -(M.min[2] + M.size[2] / 2) * kz); o.add(m); o.position.set(x, y, z); o.rotation.y = ry; scene.add(o); return o;
}
