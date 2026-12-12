/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- bloom: bright things (muzzle flashes, fire, neon, lamps) glow ----------
// The scene renders to the screen exactly as without bloom; that frame is copied into a texture, a bright-pass keeps what is
// over the threshold (by luminance), it is blurred at quarter size and added back over the screen. CFG.bloom.on = false skips it.
const BL = CFG.bloom;
const fsTri = new T.BufferGeometry(); fsTri.setAttribute('position', new T.Float32BufferAttribute([-1, -1, 0, 3, -1, 0, -1, 3, 0], 3));
const postCam = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1), postScene = new T.Scene(), postQuad = new T.Mesh(fsTri); postQuad.frustumCulled = false; postScene.add(postQuad);
const VS = 'varying vec2 vUv; void main() { vUv = position.xy * 0.5 + 0.5; gl_Position = vec4(position.xy, 0.0, 1.0); }';
const rtOpt = { depthBuffer: false }, rtA = new T.WebGLRenderTarget(1, 1, rtOpt), rtB = new T.WebGLRenderTarget(1, 1, rtOpt);
let fbTex = null;
const mat = (frag, extra = {}) => new T.ShaderMaterial(Object.assign({ vertexShader: VS, fragmentShader: frag, depthTest: false, depthWrite: false, toneMapped: false }, extra));
const brightMat = mat('uniform sampler2D tex; uniform float th; varying vec2 vUv; void main() { vec3 c = texture2D(tex, vUv).rgb; float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); gl_FragColor = vec4(c * smoothstep(th, 1.0, l), 1.0); }', { uniforms: { tex: { value: null }, th: { value: 0 } } });
const blurMat = mat('uniform sampler2D tex; uniform vec2 dir; varying vec2 vUv; void main() { vec3 c = texture2D(tex, vUv).rgb * 0.227; for (int i = 1; i < 5; i++) { float w = i == 1 ? 0.195 : i == 2 ? 0.122 : i == 3 ? 0.054 : 0.016; c += (texture2D(tex, vUv + dir * float(i)).rgb + texture2D(tex, vUv - dir * float(i)).rgb) * w; } gl_FragColor = vec4(c, 1.0); }', { uniforms: { tex: { value: null }, dir: { value: new T.Vector2() } } });
const addMat = mat('uniform sampler2D glow; uniform float k; varying vec2 vUv; void main() { gl_FragColor = vec4(texture2D(glow, vUv).rgb * k, 1.0); }', { uniforms: { glow: { value: null }, k: { value: 0 } }, transparent: true, blending: T.AdditiveBlending });
const _sz = new T.Vector2(), _zero = new T.Vector2();
function pass(m, target) { postQuad.material = m; renderer.setRenderTarget(target); renderer.render(postScene, postCam); }
function renderFrame() {
  renderFrame2();
}
// ---------- the grade (CFG.post): god rays, colour grade, vignette, grain, fringe ----------
// Rays: the bright pass is blurred radially toward the strongest light in view (screen space), so light streams out past whatever
// stands in front of it. The composite then draws the frame once more with bloom and rays added, graded (saturation, contrast, a cool
// lift in the shadows and a warm gain in the highlights), a vignette, a little film grain and a slight colour fringe toward the edges.
const PP = CFG.post, rtR = new T.WebGLRenderTarget(1, 1, rtOpt);
const raysMat = mat(`uniform sampler2D tex; uniform vec2 c; uniform float dens; uniform float decay; varying vec2 vUv;
  void main() { vec2 d = (vUv - c) * dens / 32.0, uv = vUv; float w = 1.0; vec3 sum = vec3(0.0);
    for (int i = 0; i < 32; i++) { uv -= d; sum += texture2D(tex, uv).rgb * w; w *= decay; } gl_FragColor = vec4(sum / 12.0, 1.0); }`, { uniforms: { tex: { value: null }, c: { value: new T.Vector2() }, dens: { value: 0 }, decay: { value: 0 } } });
const compMat = mat(`uniform sampler2D scn; uniform sampler2D bloom; uniform sampler2D rays; uniform float kB; uniform float kR; uniform float sat; uniform float con;
  uniform vec3 lift; uniform vec3 gain; uniform float vig; uniform float grain; uniform float ca; uniform float t; uniform vec2 res; uniform sampler2D heat; uniform float kH; varying vec2 vUv;
  float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
  void main() { vec2 d = vUv - 0.5; float r2 = dot(d, d);
    float hz = kH > 0.0 ? texture2D(heat, vUv - vec2(0.0, 0.03)).a + 0.7 * texture2D(heat, vUv - vec2(0.0, 0.08)).a + 0.4 * texture2D(heat, vUv - vec2(0.0, 0.14)).a : 0.0; /* heat haze: the air shimmers above fire */
    vec2 uv = vUv + min(hz, 1.0) * kH * vec2(sin(vUv.y * 80.0 + t * 7.0) + 0.5 * sin(vUv.x * 130.0 - t * 5.0), cos(vUv.x * 60.0 + t * 6.0) + 0.5 * sin(vUv.y * 110.0 + t * 9.0));
    vec3 c = vec3(texture2D(scn, uv + d * ca * r2).r, texture2D(scn, uv).g, texture2D(scn, uv - d * ca * r2).b);
    c += texture2D(bloom, vUv).rgb * kB + texture2D(rays, vUv).rgb * kR;
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); c = mix(vec3(l), c, sat); c = (c - 0.5) * con + 0.5;
    c = c * mix(vec3(1.0), gain, smoothstep(0.3, 1.0, l)) + lift * (1.0 - smoothstep(0.0, 0.45, l));
    c *= 1.0 - vig * smoothstep(0.08, 0.5, r2);
    c += (h(floor(vUv * res) + t) - 0.5) * grain; gl_FragColor = vec4(clamp(c, 0.0, 1.0), 1.0); }`,
  { uniforms: { scn: { value: null }, bloom: { value: null }, rays: { value: null }, kB: { value: 0 }, kR: { value: 0 }, sat: { value: 1 }, con: { value: 1 }, lift: { value: new T.Vector3() }, gain: { value: new T.Vector3() }, vig: { value: 0 }, grain: { value: 0 }, ca: { value: 0 }, t: { value: 0 }, res: { value: new T.Vector2() }, heat: { value: null }, kH: { value: 0 } } });
const _lp = new T.Vector3(), _cd = new T.Vector3();
function rayLight() { // the strongest light in front of the camera, on screen or just off it: { x, y, k } in uv, or null
  const r = (typeof roomAt === 'function' && roomAt(camera.position.x, camera.position.z)) || active; if (!r) return null; camera.getWorldDirection(_cd);
  let best = null, bk = 0; const cand = (x, y, z, p) => { _lp.set(x, y, z); const dist = _lp.distanceTo(camera.position); if (dist < 1) return; if (_lp.clone().sub(camera.position).normalize().dot(_cd) < 0.25) return;
    _lp.project(camera); if (Math.abs(_lp.x) > 1.3 || Math.abs(_lp.y) > 1.3) return; const k = p / (1 + dist * 0.06) * (1.3 - Math.max(Math.abs(_lp.x), Math.abs(_lp.y))); if (k > bk) { bk = k; best = { x: _lp.x * 0.5 + 0.5, y: _lp.y * 0.5 + 0.5, k: Math.min(1, k) }; } };
  for (const l of r.lights || []) cand(l.x, l.y, l.z, l.power); for (const c of r.cones || []) cand(c.x, CFG.wallH, c.z, 2.5); return best; }
// ---------- FX kit (vendor/three-fx.js): volumetric smoke, fire, sparks, blood mist; drawn with the scene's depth, before bloom ----------
const FXC = CFG.fxkit, FXK = new FXKIT.EffectsRenderer(renderer, { samples: 0, flashLights: 3, maxSmoke: FXC.maxSmoke }); // no MSAA: the game renders without it
FXKIT.environmentFromLights(null, HEMI); FXK.smoke.set({ floor: 0, ceiling: CFG.ceilH }); FXK.smoke.setRender({ volume: { steps: FXC.steps, resolution: FXC.res, maxVolumes: FXC.volumes } });
if (matchMedia('(pointer: coarse)').matches) FXK.smoke.setRender({ mode: 'sprites' }); // phones and tablets: billboard smoke, no ray-marching
function fxFrame(dt) { FV.t.value += dt * CFG.firevol.speed; FXK.update(dt, camera); FXK.render(scene, camera); }
// the volumetric fire (src/firevol.js) is ray-marched at a fraction of the screen's resolution, then laid over it (premultiplied), slightly blurred
const rtF = new T.WebGLRenderTarget(1, 1, rtOpt), fireComp = mat('uniform sampler2D tex; uniform vec2 px; varying vec2 vUv; void main() { gl_FragColor = 0.25 * (texture2D(tex, vUv + px) + texture2D(tex, vUv - px) + texture2D(tex, vUv + vec2(px.x, -px.y)) + texture2D(tex, vUv - vec2(px.x, -px.y))); }', { uniforms: { tex: { value: rtF.texture }, px: { value: new T.Vector2() } }, transparent: true, blending: T.CustomBlending, blendSrc: T.OneFactor, blendDst: T.OneMinusSrcAlphaFactor });
const _fcc = new T.Color();
function fireFrame() { renderer.getDrawingBufferSize(_sz); const k = FV.low ? CFG.firevol.lowRes : CFG.firevol.res, w = Math.max(1, Math.round(_sz.x * k)), h = Math.max(1, Math.round(_sz.y * k));
  if (rtF.width !== w || rtF.height !== h) { rtF.setSize(w, h); fireComp.uniforms.px.value.set(0.75 / w, 0.75 / h); } // a soft 4-tap upscale
  const mask = camera.layers.mask, bg = scene.background, ac = renderer.autoClear, ca = renderer.getClearAlpha(); renderer.getClearColor(_fcc);
  camera.layers.set(FV.layer); scene.background = null; renderer.setClearColor(0, 0); renderer.setRenderTarget(rtF); renderer.clear(); renderer.autoClear = false; renderer.render(scene, camera);
  camera.layers.mask = mask; scene.background = bg; renderer.setClearColor(_fcc, ca); pass(fireComp, null); renderer.autoClear = ac; }
let _pt = performance.now();
function renderFrame2() {
  const now = performance.now(), rdt = Math.min(0.1, (now - _pt) / 1000); _pt = now; if (typeof updateAtmos === 'function') updateAtmos(rdt);
  if (FXC.on) fxFrame(rdt); else renderer.render(scene, camera); fireFrame(); if (!BL.on && !PP.on) return;
  renderer.getDrawingBufferSize(_sz); const w = Math.max(1, _sz.x), h = Math.max(1, _sz.y), qw = Math.max(1, w >> 2), qh = Math.max(1, h >> 2);
  if (!fbTex || fbTex.image.width !== w || fbTex.image.height !== h) { if (fbTex) fbTex.dispose(); fbTex = new T.FramebufferTexture(w, h); rtA.setSize(qw, qh); rtB.setSize(qw, qh); rtR.setSize(qw, qh); }
  renderer.copyFramebufferToTexture(_zero, fbTex);
  brightMat.uniforms.tex.value = fbTex; brightMat.uniforms.th.value = BL.threshold; pass(brightMat, rtA);
  let rays = 0; const R = PP.rays; if (PP.on && R.on) { const L = rayLight(); if (L) { raysMat.uniforms.tex.value = rtA.texture; raysMat.uniforms.c.value.set(L.x, L.y); raysMat.uniforms.dens.value = R.density; raysMat.uniforms.decay.value = R.decay; pass(raysMat, rtR); rays = R.strength * L.k; } }
  for (let i = 0; i < BL.passes; i++) { blurMat.uniforms.tex.value = rtA.texture; blurMat.uniforms.dir.value.set(BL.radius / qw, 0); pass(blurMat, rtB);
    blurMat.uniforms.tex.value = rtB.texture; blurMat.uniforms.dir.value.set(0, BL.radius / qh); pass(blurMat, rtA); }
  if (!PP.on) { const ac = renderer.autoClear; renderer.autoClear = false; addMat.uniforms.glow.value = rtA.texture; addMat.uniforms.k.value = BL.strength; pass(addMat, null); renderer.autoClear = ac; return; }
  const U = compMat.uniforms, G = PP.grade; U.scn.value = fbTex; U.bloom.value = rtA.texture; U.rays.value = rtR.texture; U.kB.value = BL.on ? BL.strength : 0; U.kR.value = rays;
  U.sat.value = G.saturation; U.con.value = G.contrast; U.lift.value.fromArray(G.lift); U.gain.value.fromArray(G.gain); U.vig.value = PP.vignette; U.grain.value = PP.grain; U.ca.value = PP.fringe; U.t.value = (now / 1000) % 100; U.res.value.set(w, h); U.heat.value = rtF.texture; U.kH.value = CFG.firevol.haze;
  pass(compMat, null);
}
