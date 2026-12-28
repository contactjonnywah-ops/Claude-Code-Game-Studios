// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Added for the demo: the water tool without its panel ================= */
const say = () => {}, tools = say, tell = say, hands = say, report = say, fill = say;
/* The land comes from the world tool. This tool then cuts the river, the pool and the coast into it. */
LANDS.demo = { name:'Demo', path:[[-6,-250],[-22,-214],[-8,-176],[-30,-140],[-26,-104],[-24,-72],[-22,-48],[-20,-22],[-40,14],[-70,40],[-84,78],[-62,112],[-54,150],[-66,212]], wide:24, flow:620, lakes:[[-21,-24,31,10]],
  raw:() => 0, zone:(x,z) => z+(fbm(x*.02,z*.02,5)-.5)*60 < -60 ? 'fern' : x < -120 ? 'forest' : 'meadow', stones:.9 };
Object.assign(P.water,{ foam:1.05, clear:1.1, mist:1.35, drift:1, glow:.8 }); Object.assign(P.shore,{ size:1.15, tide:0, spray:1.2 }); P.from = 290;
function begin(raw) { LANDS.demo.raw = raw; world = new World('demo'); }
/* Stands on the ground the world tool has meshed, with the water where it had come to rest */
function stand(top, bake) {
  for (let c = 0; c < NN; c++) world.land[c] = top(mid(c%N),mid(c/N|0)); world.settle(); world.find(); for (let c = 0; c < NN; c++) if (world.sea[c]) world.h[c] = Math.max(0,SEA-world.bed[c]);
  if (bake) { const q = new Uint16Array(bake.buffer,0,NN), s = new Int8Array(bake.buffer,NN*2,NN*2), f = new Uint8Array(bake.buffer,NN*4,NN); for (let c = 0; c < NN; c++) { world.h[c] = q[c]/512; world.u[c] = s[c]/4; world.v[c] = s[NN+c]/4; world.foam[c] = f[c]/180; } world.awake.fill(1); }
  world.ticks = 4000; looked = 4; paintLand(); paintZones(); weather(0); look(); gather(); sendWater(); buildFalls(); meets = world.meetings(); placeRocks(); for (let k = 0; k < 90; k++) { spray(1/30); carry(1/30); }
}
function baked() { const o = new Uint8Array(NN*5), q = new Uint16Array(o.buffer,0,NN), s = new Int8Array(o.buffer,NN*2,NN*2), f = new Uint8Array(o.buffer,NN*4,NN); for (let c = 0; c < NN; c++) { q[c] = clamp(Math.round(world.h[c]*512),0,65535); s[c] = clamp(Math.round(world.u[c]*4),-127,127); s[NN+c] = clamp(Math.round(world.v[c]*4),-127,127); f[c] = clamp(Math.round(world.foam[c]*180),0,255); } return o; }
/* What both tools share about light and air. The world tool sets the same numbers in its own shaders. */
let base = null; function share(see) {
  const S = P.shore; base = { ...light, sun:see.sun, vp:see.vp, eye:see.eye, time:clock, wind:W.wind, gust:air.to, skyd:air.skyd, sail:air.sail, flash:air.flash, cloud:clamp(W.cloud,0,1), brush:[0,0,0,0], show:0, surf:[S.size*(.06+air.sea.waves),S.space*(1-air.sea.chop*.22),air.surf,S.run*(.3+air.sea.waves*.95)], chop:air.sea.chop*S.swell, damp:air.damp, swell:S.swell*(.1+air.sea.waves*1.1), look:[P.water.foam,P.water.clear,P.water.ripples,P.water.glitter], glow:light.night*P.water.glow, dip:[0,0,0,0], wtop:0, rain:W.rain, right:see.right, upw:see.up, full:P.water.full, inv:see.inv, bow:air.bow, ...poolLines() };
}
const AIR = ['sunc','ambu','ambd','skyt','skyl','fogc','haze','start','low','flash','cloud','rain','gust','skyd','sail','dip','wtop'];
function lend(u) { for (const k of AIR) { const l = u[k], v = base[k]; if (!l) continue; if (typeof v === 'number') gl.uniform1f(l,v); else gl[`uniform${v.length}fv`](l,v); } if (u.markT) { gl.activeTexture(gl.TEXTURE7); gl.bindTexture(gl.TEXTURE_2D,markTex); gl.uniform1i(u.markT,7); } }
/* The water tool's own order of drawing, without its land and plants */
function draw(lvp) {
  base.lvp = lvp; const go = p => { uni(p,base); plug(p); }; gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.depthMask(true); gl.disable(gl.BLEND); go(manyProg); many.rock.draw(); gl.bindVertexArray(dropVao); go(skyProg); gl.drawArrays(gl.TRIANGLES,0,3);
  gl.enable(gl.BLEND); gl.blendFuncSeparate(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ONE,gl.ONE_MINUS_SRC_ALPHA); go(waterProg); gl.bindVertexArray(waterShape.vao); gl.drawElements(gl.TRIANGLES,waterShape.n,gl.UNSIGNED_INT,0);
  gl.depthMask(false); if (fallShape.n) { go(fallProg); gl.bindVertexArray(fallShape.vao); for (const q of [0,1]) { gl.uniform1f(fallProg.u.layer,q); gl.drawArrays(gl.TRIANGLES,0,fallShape.n); } }
  gl.blendFunc(gl.ONE,gl.ONE_MINUS_SRC_ALPHA); go(floatProg); drift.draw(); go(puffProg); puffs.draw();
  { const d = light.disc, turn = cam.yaw+Math.PI, back = step(-.25,.45,-(Math.sin(turn)*d[0]+Math.cos(turn)*d[2])/hypot(d[0],d[2])), low = step(.02,.12,d[1])*step(.88,.5,d[1])*step(.85,.45,W.cloud)*back; if (low > .01) { go(archProg); gl.bindVertexArray(dropVao); for (const p of pools) { if (p.s <= 0 || p.drop < 9) continue; const r = p.r*.9+p.drop*.28; gl.uniform4f(archProg.u.at,p.x,p.y+r*.62,p.z,r); gl.uniform1f(archProg.u.much,low*Math.min(1,.35+p.s)); gl.drawArrays(gl.TRIANGLE_STRIP,0,4); } } }
  go(dropProg); gl.bindVertexArray(dropVao); for (const [m,n] of [['rain',W.rain],['petal',W.petal]]) { if (n < .02) continue; const d = DROPS[m], much = m === 'rain' ? 15 : 5; gl.uniform4fv(dropProg.u.kind,[d[0]*(m === 'rain' ? .6 : 1),d[1]*(m === 'rain' && small ? 1.4 : 1),d[2],d[3]]); gl.uniform4fv(dropProg.u.col,m === 'petal' ? [.80,.20,.05,-1] : m === 'rain' ? [d[4],d[5],d[6],d[7]*.6] : d.slice(4,8)); gl.uniform2fv(dropProg.u.blow,air.to.map(v => v*much*W.wind)); gl.uniform2fv(dropProg.u.blown,air.blown.map(v => v*much)); gl.drawArraysInstanced(gl.TRIANGLE_STRIP,0,4,Math.round(d[8]*Math.min(1.2,n)*(small ? .6 : 1))); }
  if (air.flash > .12 && bolt.n) { go(boltProg); gl.bindVertexArray(bolt.vao); gl.drawArrays(gl.TRIANGLES,0,bolt.n); } gl.depthMask(true); gl.disable(gl.BLEND); gl.bindVertexArray(null);
}
return { begin, stand, baked, share, lend, draw, advance, strike, air, W, cam, P, get world() { return world; }, get light() { return light; }, get falls() { return falls; }, jump() { air.jump = true; weather(0); }, LANDS, IDS };
