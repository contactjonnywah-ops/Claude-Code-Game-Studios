/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- bloom: bright things (muzzle flashes, fire, neon, hatch lamps, spotlit floors) glow ----------
// The scene renders into a half-float target; a bright-pass picks out what is over the threshold, it is blurred at quarter
// size, and the final pass adds the glow back and applies the tone mapping. CFG.bloom.on = false renders straight to screen.
const BL = CFG.bloom;
const fsTri = new T.BufferGeometry(); fsTri.setAttribute('position', new T.Float32BufferAttribute([-1, -1, 0, 3, -1, 0, -1, 3, 0], 3));
const postCam = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1), postScene = new T.Scene(), postQuad = new T.Mesh(fsTri); postQuad.frustumCulled = false; postScene.add(postQuad);
const VS = 'varying vec2 vUv; void main() { vUv = position.xy * 0.5 + 0.5; gl_Position = vec4(position.xy, 0.0, 1.0); }';
const rtOpt = { type: T.HalfFloatType, depthBuffer: false };
const rtScene = new T.WebGLRenderTarget(1, 1, { type: T.HalfFloatType, magFilter: T.NearestFilter, minFilter: T.NearestFilter });
const rtA = new T.WebGLRenderTarget(1, 1, rtOpt), rtB = new T.WebGLRenderTarget(1, 1, rtOpt);
const brightMat = new T.ShaderMaterial({ uniforms: { tex: { value: null }, th: { value: BL.threshold } }, vertexShader: VS, depthTest: false, depthWrite: false,
  fragmentShader: 'uniform sampler2D tex; uniform float th; varying vec2 vUv; void main() { vec3 c = texture2D(tex, vUv).rgb; float l = max(c.r, max(c.g, c.b)); gl_FragColor = vec4(c * smoothstep(th, th + 0.5, l), 1.0); }' });
const blurMat = new T.ShaderMaterial({ uniforms: { tex: { value: null }, dir: { value: new T.Vector2() } }, vertexShader: VS, depthTest: false, depthWrite: false,
  fragmentShader: 'uniform sampler2D tex; uniform vec2 dir; varying vec2 vUv; void main() { vec3 c = texture2D(tex, vUv).rgb * 0.227; for (int i = 1; i < 5; i++) { float w = i == 1 ? 0.195 : i == 2 ? 0.122 : i == 3 ? 0.054 : 0.016; c += (texture2D(tex, vUv + dir * float(i)).rgb + texture2D(tex, vUv - dir * float(i)).rgb) * w; } gl_FragColor = vec4(c, 1.0); }' });
const compMat = new T.ShaderMaterial({ uniforms: { tex: { value: null }, glow: { value: null }, k: { value: BL.strength } }, vertexShader: VS, depthTest: false, depthWrite: false, toneMapped: true,
  fragmentShader: 'uniform sampler2D tex; uniform sampler2D glow; uniform float k; varying vec2 vUv; void main() { gl_FragColor = vec4(texture2D(tex, vUv).rgb + texture2D(glow, vUv).rgb * k, 1.0);\n#include <tonemapping_fragment>\n#include <colorspace_fragment>\n}' });
const _sz = new T.Vector2();
function pass(mat, target) { postQuad.material = mat; renderer.setRenderTarget(target); renderer.render(postScene, postCam); }
function renderFrame() {
  if (!BL.on) { renderer.render(scene, camera); return; }
  renderer.getDrawingBufferSize(_sz); const w = Math.max(1, _sz.x), h = Math.max(1, _sz.y), qw = Math.max(1, w >> 2), qh = Math.max(1, h >> 2);
  if (rtScene.width !== w || rtScene.height !== h) { rtScene.setSize(w, h); rtA.setSize(qw, qh); rtB.setSize(qw, qh); }
  renderer.setRenderTarget(rtScene); renderer.render(scene, camera); // linear, before tone mapping
  brightMat.uniforms.tex.value = rtScene.texture; pass(brightMat, rtA);
  for (let i = 0; i < BL.passes; i++) { blurMat.uniforms.tex.value = rtA.texture; blurMat.uniforms.dir.value.set(BL.radius / qw, 0); pass(blurMat, rtB);
    blurMat.uniforms.tex.value = rtB.texture; blurMat.uniforms.dir.value.set(0, BL.radius / qh); pass(blurMat, rtA); }
  compMat.uniforms.tex.value = rtScene.texture; compMat.uniforms.glow.value = rtA.texture; compMat.uniforms.k.value = BL.strength; pass(compMat, null);
}
