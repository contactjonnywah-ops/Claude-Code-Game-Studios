// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: the combat effects tool without its panel ================= */
function toast(t) { console.warn(t); } const ui = { mute:true, speed:1, playing:true }, lib = presets(), project = lib, torch2 = lib.effects.push((q => ({ ...q, name:'Torch', layers:q.layers.filter(l => !['Stones','Fire'].includes(l.name)).map(l => ({ ...l, offset:l.offset && l.offset.map(v => v*.35) })) }))(lib.effects.find(q => q.name === 'Bonfire'))), now = new Map(); // name and style -> effect
function simTex(def) { return sims.get(simKey(def)) || sims.get(SHIPPED.dust); }
function effect(name, style) { const key = name+'|'+(style || ''); let e = now.get(key); if (!e) { const f = lib.effects.find(q => q.name === name); if (!f) throw new Error('No effect called '+name); now.set(key,e = style ? restyle(project,f,style) : f); } return e; }
/* M: where the effect stands, a 4 x 4 with its size in it. eye: seen from the effect's own space. */
function render(fx, T, vp, eye) {
  const amb = ambient(fx,T);
%%DRAW%%  gl.depthMask(true); gl.disable(gl.BLEND); gl.bindVertexArray(null); return amb;
}
/* Sounds: made once by the tool's own sound engine, then kept */
const made = new Map(); async function sound(name, vol = 1, pitch = 1) { if (ui.mute) return null; const p = lib.sounds[name]; if (!p) throw new Error('No sound called '+name); const take = p.variations > 1 ? Math.floor(Math.random()*p.variations) : 0, t = performance.now(), buf = await renderPatch(p,take); made.set(name,1); return performance.now()-t < 250 || p.loop ? playBuf(buf,vol,pitch) : null; }
const warm = names => Promise.all(names.flatMap(n => Array.from({ length:Math.max(1,lib.sounds[n].variations || 1) },(_,v) => renderPatch(lib.sounds[n],v))));
return { effect, render, ambient, fxEnd, sound, warm, ui, simsReady, hush, fade:v => fadeVoice(v), get audio() { return actx; }, start() { ui.mute = false; if (!actx) { actx = new AudioContext({ latencyHint:'balanced' }); /* 'interactive' leaves a busy phone no time: the sound drops out */ const again = () => { if (!ui.mute && !document.hidden && actx.state !== 'running') actx.resume().catch(() => {}); }; actx.onstatechange = again; for (const e of ['pointerdown','touchend','keydown','focus']) addEventListener(e,again,true); document.addEventListener('visibilitychange',again); /* a call, a headset or another app may have stopped it */ } return actx.resume(); }, names:lib.effects.map(e => e.name), sounds:Object.keys(lib.sounds), set density(v) { density = v; } };
