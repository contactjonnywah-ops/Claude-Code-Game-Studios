/* PROTOTYPE - NOT FOR PRODUCTION */
// ---------- set-piece 3D models (assets/models.js): the user's Meshy models, built once and shared by every copy ----------
// model(key) -> { g, mat, min, max, size } or null when the asset is missing (callers keep their old box/cylinder then).
// ---------- the 90s look for the 3D models (CFG.retro) ----------
// retroTex: the texture shrunk to retro.texSize and posterised to retro.levels per channel, drawn with hard nearest pixels.
// retroMat: vertices snapped to a coarse screen grid (they jitter as they move, PS1 style), light in hard bands and darkened
// in steps with distance (Doom's light falloff). With retro.on false both leave things as they were.
function retroTex(uri, flipY = false, size = CFG.retro.texSize) { const R = CFG.retro; if (!R.on) { const t = new T.TextureLoader().load(uri); t.flipY = flipY; t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; return t; }
  const c = document.createElement('canvas'); c.width = c.height = size; const t = new T.CanvasTexture(c); t.flipY = flipY; t.colorSpace = T.SRGBColorSpace; t.magFilter = T.NearestFilter; t.minFilter = T.NearestFilter; t.generateMipmaps = false;
  const im = new Image(); im.onload = () => { const g = c.getContext('2d'); g.drawImage(im, 0, 0, c.width, c.height); const d = g.getImageData(0, 0, c.width, c.height), a = d.data, q = 255 / (R.levels - 1);
    for (let k = 0; k < a.length; k += 4) for (let j = 0; j < 3; j++) a[k + j] = Math.round(a[k + j] / q) * q; g.putImageData(d, 0, 0); t.needsUpdate = true; }; im.src = uri; return t; }
function retroMat(m, smooth = false) { const R = CFG.retro; if (!R.on) return m; const lit = m.isMeshLambertMaterial && !smooth; // smooth: no light bands (rigged characters, whose faces the bands blotch)
  m.onBeforeCompile = (sh) => {
    sh.vertexShader = sh.vertexShader.replace('#include <project_vertex>', `#include <project_vertex>
      gl_Position.xy = floor(gl_Position.xy / gl_Position.w * vec2(${R.snap[0].toFixed(1)}, ${R.snap[1].toFixed(1)}) + 0.5) / vec2(${R.snap[0].toFixed(1)}, ${R.snap[1].toFixed(1)}) * gl_Position.w;`);
    if (lit) sh.fragmentShader = sh.fragmentShader.replace('#include <opaque_fragment>', `{ float base = max(dot(diffuseColor.rgb, vec3(0.299, 0.587, 0.114)), 0.02), f = dot(outgoingLight, vec3(0.299, 0.587, 0.114)) / base;
        float fq = floor(f * ${R.bands.toFixed(1)} + 0.5) / ${R.bands.toFixed(1)}; outgoingLight *= fq / max(f, 0.001);
        outgoingLight *= 1.0 - floor(clamp(length(vViewPosition) / ${R.fade.toFixed(1)}, 0.0, 1.0) * ${R.fadeSteps.toFixed(1)}) / ${R.fadeSteps.toFixed(1)} * ${R.fadeMax.toFixed(2)}; }
      #include <opaque_fragment>`); };
  m.customProgramCacheKey = () => 'retro' + (lit ? 'L' : 'B'); return m; }
const RETRO_STEP = () => (CFG.retro.on ? 1 / CFG.retro.fps : 0); // seconds between animation poses
const MODELS = {};
function model(k) {
  if (k in MODELS) return MODELS[k]; const D = (window.AI_MODELS || {})[k]; if (!D) return (MODELS[k] = null);
  const b = (x, A) => new A(Uint8Array.from(atob(x), (c) => c.charCodeAt(0)).buffer), g = new T.BufferGeometry(), R = D.ref && model(D.ref); // ref: a part of another model (same vertices, its own triangles)
  if (R) for (const a of ['position', 'normal', 'uv']) g.setAttribute(a, R.g.getAttribute(a));
  else { g.setAttribute('position', new T.BufferAttribute(b(D.pos, Float32Array), 3)); g.setAttribute('normal', new T.BufferAttribute(b(D.nrm, Float32Array), 3)); g.setAttribute('uv', new T.BufferAttribute(b(D.uv, Float32Array), 2)); }
  g.setIndex(new T.BufferAttribute(b(D.idx, D.idx32 ? Uint32Array : Uint16Array), 1)); g.computeBoundingSphere();
  let mat = R && R.mat; if (!mat) { const t = retroTex(D.tex, false, D.bones ? CFG.retro.charTex : CFG.retro.texSize); // characters keep a finer texture
    mat = retroMat(new T.MeshLambertMaterial({ map: t, emissiveMap: t, emissive: CFG.models.selfLit, side: T.DoubleSide })); } // a little self-lit so they read in the dark studios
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
