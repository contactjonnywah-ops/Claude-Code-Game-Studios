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
  const intro = introPose(); renderFrame2(); if (intro) introRestore();
}
function renderFrame2() {
  renderer.render(scene, camera); if (!BL.on) return;
  renderer.getDrawingBufferSize(_sz); const w = Math.max(1, _sz.x), h = Math.max(1, _sz.y), qw = Math.max(1, w >> 2), qh = Math.max(1, h >> 2);
  if (!fbTex || fbTex.image.width !== w || fbTex.image.height !== h) { if (fbTex) fbTex.dispose(); fbTex = new T.FramebufferTexture(w, h); rtA.setSize(qw, qh); rtB.setSize(qw, qh); }
  renderer.copyFramebufferToTexture(_zero, fbTex);
  brightMat.uniforms.tex.value = fbTex; brightMat.uniforms.th.value = BL.threshold; pass(brightMat, rtA);
  for (let i = 0; i < BL.passes; i++) { blurMat.uniforms.tex.value = rtA.texture; blurMat.uniforms.dir.value.set(BL.radius / qw, 0); pass(blurMat, rtB);
    blurMat.uniforms.tex.value = rtB.texture; blurMat.uniforms.dir.value.set(0, BL.radius / qh); pass(blurMat, rtA); }
  const ac = renderer.autoClear; renderer.autoClear = false; addMat.uniforms.glow.value = rtA.texture; addMat.uniforms.k.value = BL.strength; pass(addMat, null); renderer.autoClear = ac;
}
