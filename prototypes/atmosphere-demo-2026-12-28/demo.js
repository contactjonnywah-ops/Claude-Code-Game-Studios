// PROTOTYPE - NOT FOR PRODUCTION
/* ================= The demo itself ================= */
const { min, max, sin, cos, tan, hypot, PI } = Math, clamp = (v,a,b) => min(b,max(a,v)), lerp = (a,b,t) => a+(b-a)*t, step = (a,b,v) => { v = clamp((v-a)/(b-a),0,1); return v*v*(3-2*v); }, mix = (a,b,t) => a.map((v,i) => lerp(v,b[i],t));
const query = new URLSearchParams(location.search), $ = id => document.getElementById(id);
const unpack = async id => { const t = $(id).textContent.trim(); if (!t) return null; const b = Uint8Array.from(atob(t),c => c.charCodeAt(0)); return new Uint8Array(await new Response(new Blob([b]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer()); };
const FIELD = [34,14], TURN = .71, HALFMAP = 256; // the clearing where they fight
const L = (type,x,z,size,height,turn = 0,vary = 0) => ({ type, x, z, size, height, turn, vary });
const LAND = { v:2, size:128, biome:'autumn', global:{ seed:7, ground:36, cliffs:.72, ledge:60, relief:.85, erosion:.35, scree:.4, rough:.3, water:24, snow:500, turf:.6, edge:1, sun:200, sunUp:30 },
  landforms:[L('hills',.5,.5,2,26),L('plateau',.44,0,1.0,104,0,3),L('peak',.12,.02,.75,150,0,2),L('peak',.86,.04,.95,190,0,5),L('hills',.92,.5,.7,56,0,4)], strokes:[], seed:7, wind:.5 };

/* ---------- Picture targets ---------- */
const smooth_ = { n:4 }; let ms = null; function screen(w, h) {
  if (ms && ms.w === w && ms.h === h && ms.asked === smooth_.n) return; if (ms) { gl.deleteFramebuffer(ms.fb); gl.deleteRenderbuffer(ms.c); gl.deleteRenderbuffer(ms.z); gl.deleteFramebuffer(ms.colour); ms.mask.free(); } canvas.width = w; canvas.height = h; const tg = Post.targets(w,h), F = Post.HALF ? gl.RGBA16F : gl.RGBA8, most = gl.getInternalformatParameter(gl.RENDERBUFFER,F,gl.SAMPLES), n = min(smooth_.n,most.length ? max(...most) : 0);
  const fb = gl.createFramebuffer(), c = gl.createRenderbuffer(), z = gl.createRenderbuffer(), colour = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER,fb); gl.bindRenderbuffer(gl.RENDERBUFFER,c); gl.renderbufferStorageMultisample(gl.RENDERBUFFER,n,F,w,h); gl.framebufferRenderbuffer(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.RENDERBUFFER,c); gl.bindRenderbuffer(gl.RENDERBUFFER,z); gl.renderbufferStorageMultisample(gl.RENDERBUFFER,n,gl.DEPTH_COMPONENT24,w,h); gl.framebufferRenderbuffer(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.RENDERBUFFER,z);
  gl.bindFramebuffer(gl.FRAMEBUFFER,colour); gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,tg.hdr.t,0); ms = { mask:Post.target(w,h,{}), fb, c, z, colour, w, h, tg, n, asked:smooth_.n };
}
DEMO.target = () => { gl.bindFramebuffer(gl.FRAMEBUFFER,ms.fb); gl.viewport(0,0,ms.w,ms.h); gl.depthMask(true); gl.clearColor(0,0,0,1); gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT); };
DEMO.back = () => { gl.bindFramebuffer(gl.FRAMEBUFFER,ms.fb); gl.viewport(0,0,ms.w,ms.h); };
/* The last channel: 1 for open sky, which the sun rays ask for, below 0 for blood, which stays red in black and white, 0 for everything else */
const openSky = Post.program('open sky',Post.FULL,'uniform sampler2D depth,mask; out vec4 o; void main(){ ivec2 p=ivec2(gl_FragCoord.xy); o=vec4(0.,0.,0.,texelFetch(depth,p,0).r>=.9999995?1.:-texelFetch(mask,p,0).r); }');
const bloodSeen = Post.program('blood seen',Post.FULL,'uniform sampler2D tex; out vec4 o; void main(){ o=vec4(clamp(texelFetch(tex,ivec2(gl_FragCoord.xy),0).a-1.,0.,1.)); }');
function resolve() { const { w, h, tg } = ms; gl.bindFramebuffer(gl.READ_FRAMEBUFFER,ms.fb); gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER,tg.hdr.fb); gl.blitFramebuffer(0,0,w,h,0,0,w,h,gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT,gl.NEAREST); gl.bindFramebuffer(gl.FRAMEBUFFER,ms.mask.fb); gl.viewport(0,0,w,h); gl.disable(gl.DEPTH_TEST); gl.disable(gl.BLEND); bloodSeen({ tex:tg.hdr.t }); Post.cover(); gl.bindFramebuffer(gl.FRAMEBUFFER,ms.colour); gl.colorMask(false,false,false,true); openSky({ depth:tg.hdr.z, mask:ms.mask.t }); Post.cover(); gl.colorMask(true,true,true,true); }

/* ---------- Camera ---------- */
const V = { sub:(a,b) => a.map((v,i) => v-b[i]), dot:(a,b) => a[0]*b[0]+a[1]*b[1]+a[2]*b[2], cross:(a,b) => [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]], norm:a => { const l = hypot(...a) || 1; return a.map(v => v/l); }, add:(a,b,k = 1) => a.map((v,i) => v+b[i]*k) };
const mul = (a,b) => { const o = new Float32Array(16); for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) for (let k = 0; k < 4; k++) o[j*4+i] += a[k*4+i]*b[j*4+k]; return o; };
const NEAR = .6, FAR = 1500; function lens(eye, at, fov, roll = 0, raw = false) { // fov: upright, in radians, for a wide screen
  const aspect = innerWidth/innerHeight, t = tan(fov/2)*(raw ? 1 : clamp(1.2/aspect,1,1.85)), f = V.norm(V.sub(at,eye)); let r = V.norm(V.cross(f,[0,1,0])), u = V.cross(r,f); if (roll) [r,u] = [V.add(r.map(v => v*cos(roll)),u,sin(roll)),V.add(u.map(v => v*cos(roll)),r,-sin(roll))];
  const proj = new Float32Array([1/(t*aspect),0,0,0,0,1/t,0,0,0,0,(FAR+NEAR)/(NEAR-FAR),-1,0,0,2*FAR*NEAR/(NEAR-FAR),0]), vp = mul(proj,new Float32Array([r[0],u[0],-f[0],0,r[1],u[1],-f[1],0,r[2],u[2],-f[2],0,-V.dot(r,eye),-V.dot(u,eye),V.dot(f,eye),1])); const X = t*aspect; // the way back from the screen, by its own axes
  const inv = new Float32Array(16); const a = 1/NEAR, b = 1/FAR; for (let i = 0; i < 3; i++) { inv[i] = r[i]*X; inv[4+i] = u[i]*t; inv[8+i] = -(a-b)/2*eye[i]; inv[12+i] = f[i]+(a+b)/2*eye[i]; } inv[11] = -(a-b)/2; inv[15] = (a+b)/2;
  return { eye, at, vp, inv, right:r, up:u, front:f, near:NEAR, far:FAR };
}

/* ---------- Building the place ---------- */
const pause = () => new Promise(r => setTimeout(r)), told = t => { DEMO.told = t; };
async function build() {
  told('Raising the land'); await pause(); World.begin({ ...LAND, plants:World.PLANTINGS['Autumn wood'].map(q => q.type === 'meadow' ? { ...q, light:'#a9b84e', dark:'#4f6a30' } : q.type === 'oak' ? { ...q, light:'#e8683a', dark:'#8c2a20', accent:'#ff9a5a' } : q) }); told('Cutting the river'); await pause(); Water.begin((x,z) => { const y = World.height(x,z), coast = (z-128-.35*x+(sin(x*.03)+sin(x*.071+2))*9)/70; return lerp(y,-15,step(-.25,1,coast)); }); const w = Water.world, bake = query.has('bake') ? null : await unpack('water-bake');
  { const f = FIELD, y0 = w.lakes[0].level+3.2; for (let c = 0; c < w.land.length; c++) { const x = (c%256+.5)*2-256, z = ((c/256|0)+.5)*2-256, d = hypot(x-f[0],z-f[1]); if (d < 62 && hypot(x-w.lakes[0].x,z-w.lakes[0].z) > w.lakes[0].r+4) w.land[c] = lerp(y0,w.land[c],step(24,62,d)); } }
  if (bake) { const h = new Uint16Array(bake.buffer,0,65536), wet = new Float32Array(65536); for (let j = 1; j < 255; j++) for (let i = 1; i < 255; i++) { let n = 0; for (let b = -1; b < 2; b++) for (let a = -1; a < 2; a++) if (h[(j+b)*256+i+a] > 40) n++; wet[j*256+i] = n/9; } DEMO.bank = (x,z) => { const i = clamp(Math.round((x+255)/2),1,254), j = clamp(Math.round((z+255)/2),1,254); return max(wet[j*256+i],.6*max(wet[j*256+i-1],wet[j*256+i+1],wet[j*256-256+i],wet[j*256+256+i])); }; }
  for (const [x0,z0,r0,r1] of DEMO.level) { const at = c => [(c%256+.5)*2-256,((c/256|0)+.5)*2-256], y0 = w.at(w.land,x0,z0); for (let c = 0; c < w.land.length; c++) { const [x,z] = at(c), d = hypot(x-x0,z-z0); if (d < r1) w.land[c] = lerp(y0,w.land[c],step(r0,r1,d)); } }
  DEMO.short = (x,z) => DEMO.field(x,z) ? 1.5 : lerp(.55,1,step(44,66,hypot(x-FIELD[0],z-FIELD[1]))); DEMO.open = (x,z,R) => hypot(x-FIELD[0],z-FIELD[1]) < 62+R*1.5 || DEMO.kept(x,z,R);
  World.carve((x,z) => w.at(w.land,x,z)); const all = World.left; while (!World.mesh()) { told(`Shaping cliffs ${Math.round(100-World.left/all*100)}%`); await pause(); } told('Letting in the water'); await pause(); Water.stand((x,z) => World.height(x,z),bake); Object.assign(Actors.place,{ x:FIELD[0]+7*sin(TURN), z:FIELD[1]+7*cos(TURN), turn:TURN }); [Stain.mid[0],Stain.mid[1]] = FIELD; Fight.fence(c => !w.sea[c] && w.h[c] > .35 || w.sea[c],DEMO.trees); DEMO.rest = !!bake; Actors.sculpted(await unpack('body-bake')); const tape = await unpack('duel-bake'); if (tape) Actors.load(tape);
}
/* ---------- Effects standing in the world ---------- */
const live = []; // { fx, at, yaw, size, t }
function cast(name, at, { yaw = 0, size = 1, style, pitch = 0, roll = 0 } = {}) { const fx = Fx.effect(name,style), a = [cos(yaw),0,-sin(yaw)], f = [sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch)], u = V.cross(f,a), x = a.map((v,i) => v*cos(roll)+u[i]*sin(roll)), y = u.map((v,i) => v*cos(roll)-a[i]*sin(roll)); const e = { fx, at, x, y, z:f, size, t:0, end:Fx.fxEnd(fx) }; live.push(e); return e; }
function effects(see) { const total = { bright:0, contrast:0, saturation:0, shake:0, tint:[1,1,1], lights:[] }; for (const e of live) { const m = new Float32Array([...e.x.map(v => v*e.size),0,...e.y.map(v => v*e.size),0,...e.z.map(v => v*e.size),0,...e.at,1]), d = V.sub(see.eye,e.at), a = Fx.render(e.fx,e.t,mul(see.vp,m),[V.dot(d,e.x)/e.size,V.dot(d,e.y)/e.size,V.dot(d,e.z)/e.size]); total.shake += a.shake; total.bright += a.cb; total.contrast += a.con; total.saturation += a.sat; total.tint = total.tint.map((v,i) => v*a.tint[i]); for (const [o,r,c] of a.lights) total.lights.push({ at:e.at.map((v,i) => v+(e.x[i]*o[0]+e.y[i]*o[1]+e.z[i]*o[2])*e.size), r:r*e.size*1.3, c:c.map(v => min(3,v*v*1.1)) }); } return total; }
/* ---------- One picture ---------- */
let hit = null; const moment = () => { if (!hit) return Post.calm; const m = Post.momentAt(hit.name,hit.t), g = run.game ? .35 : 1, k1 = min(1,hit.k)*(run.game ? mine.time.hit : 1), o = { ...m }; for (const k of ['bright','contrast','saturation','blur','exposure','vignette','lines']) o[k] = m[k]*k1*(k === 'blur' || k === 'vignette' ? g : 1); o.tint = m.tint.map(v => lerp(1,v,min(1,k1*g))); return o; };
let quality = 1, clock = 0, look = null; // set when the film starts
let tape = -1; const gleam = Array.from({ length:4 },() => ({ at:[0,-999,0], r:1, c:[0,0,0] })); const seenNow = () => run.game || tape >= 0; DEMO.cast = lvp => { if (seenNow()) Actors.cast(lvp); }; DEMO.people = use => { if (seenNow()) Actors.draw(use,DEMO.wet); };
DEMO.air = u => { Water.lend(u); Stain.bind(u); if (u['lamp[0]']) { gl.uniform4fv(u['lamp[0]'],gleam.flatMap(g => [g.at[0],g.at[1]+24,g.at[2],g.r])); gl.uniform3fv(u['lampc[0]'],gleam.flatMap(g => g.c)); } };
function shot(eye, at, fov, roll = 0, focus = FIELD, R = 120, raw = false) {
  DEMO.glade = run.game && Fight.cam.film?.eye; DEMO.frame(lens(eye,at,fov,roll,raw).vp); DEMO.focus = [...focus,R]; if (run.game) Actors.live(Fight.gather(),24,Fight.lone,Fight.still(eye),eye); else if (tape >= 0) Actors.pose(tape,24);
  Stain.draw(); const k = min(devicePixelRatio || 1,1.5)*quality; screen(max(2,Math.round(innerWidth*k)),max(2,Math.round(innerHeight*k))); const see = lens(eye,at,fov,roll,raw), light = Water.light; Object.assign(see,{ sun:light.sun, wind:clamp(.25+Water.W.wind*.55,0,1), R, mid:[focus[0],World.height(...focus),focus[1]] }); const d = V.sub(eye,at); Object.assign(Water.cam,{ x:at[0], z:at[2], yaw:Math.atan2(d[0],d[2]), dist:min(150,hypot(...d)) });
  DEMO.sunNow = light.sun; Water.share(see); World.walker.x = focus[0]; World.walker.z = focus[1]; World.draw(see); Water.draw(DEMO.lvp); if (run.game) Actors.thrown(Fight,Fight.SPRAY,Fight.news()); else if (tape >= 0) Actors.recorded(); if (seenNow()) Actors.blood(see.vp,see.eye,run.game ? Fight.clock : Actors.info(tape).clock,[0,1,2].map(i => light.sunc[i]*.5+light.ambu[i]*1.2).map(v => v*2)); const steel = light.sunc.map((v,i) => .25+v*.5+light.ambu[i]*.4); if (run.game) Actors.sheet(see.vp,Fight.lights(),steel); else if (tape >= 0) Actors.streak(see.vp,tape,steel); const add = effects(see); add.lights.sort((a,b) => b.c[0]+b.c[1]+b.c[2]-a.c[0]-a.c[1]-a.c[2]); gleam.forEach((g,i) => Object.assign(g,add.lights[i] || { at:[0,-999,0], r:1, c:[0,0,0] })); resolve(); const m = moment(), grey = run.game ? Fight.mono*(1-killK) : 0, from = { ...see, hero:hypot(...d) }; keepNow(from); Post.render(look,from,{ ...m, bright:m.bright+add.bright*.5, contrast:m.contrast+add.contrast*.5+grey*.12, saturation:m.saturation+add.saturation*.5-grey*.5, tint:m.tint.map((v,i) => v*lerp(1,add.tint[i],.5)) },clock); if (run.game) Fight.overlay(see.vp); return add;
}

/* ---------- Weather: every number comes from the water tool, the film only says which weather and when ---------- */
const MOODS = {
  Evening:{ mix:{ clear:.8, petals:.2 }, hour:17.15, wet:0, puddle:0 }, Clouds:{ mix:{ clouds:.8, storm:.2 }, hour:17.3, wet:.1, puddle:0 }, Storm:{ mix:{ storm:1 }, hour:15.9, wet:1, puddle:.8 },
  After:{ mix:{ clear:.65, petals:.35 }, hour:16.6, wet:.8, puddle:.55 }, Day:{ mix:{ clear:1 }, hour:13.2, wet:0, puddle:0 }, Mist:{ mix:{ mist:1 }, hour:7.1, wet:.3, puddle:.2 }, Night:{ mix:{ clear:1 }, hour:23.2, wet:.15, puddle:.1 },
  Dawn:{ mix:{ mist:1 }, hour:6.9, wet:.1, puddle:0 }, Morning:{ mix:{ clear:1 }, hour:8.6, wet:0, puddle:0 }, Noon:{ mix:{ clear:1 }, hour:11.6, wet:0, puddle:0 }, Wind:{ mix:{ clear:.7, clouds:.3 }, hour:14.6, wet:0, puddle:0 },
};
let mood = MOODS.Evening; const blendMood = (a,b,t) => { const mixes = {}; for (const [m,k] of [[a,1-t],[b,t]]) for (const id in m.mix) mixes[id] = (mixes[id] || 0)+m.mix[id]*k; const o = { mix:mixes }; for (const k of ['hour','wet','puddle']) o[k] = lerp(a[k],b[k],t); return o; };
function setMood(m, now = false) { mood = m; DEMO.mix = Object.entries(m.mix).filter(q => q[1] > .001); DEMO.hour = m.hour; DEMO.wet = m.wet; DEMO.puddle = m.puddle; if (now) Water.air.jump = true; }

/* ---------- Looks: settings of the post-processing tool ---------- */
const LOOKS = {
  Evening:{ ...Post.LOOKS['Golden hour'], exposure:.12, lutMix:.45, bloom:.55, bloomFrom:1.7, contrast:.12, vibrance:.2, rays:.3, vignette:.3 },
  Storm:{ exposure:.62, bloom:.7, bloomSize:40, bloomFrom:1.25, rays:.05, raySpread:.6, lut:'Bleach bypass', lutMix:.22, temp:-.2, split:.35, low:'#1c4a66', high:'#c9dcd8', contrast:.08, saturation:-.12, gamma:1.12, fade:.02, vignette:.42, vigReach:.36, pattern:'Film grain', patternMix:.14 },
  After:{ ...Post.LOOKS['Golden hour'], exposure:.16, lutMix:.35, bloom:.7, contrast:.12, vibrance:.3, rays:.4, vignette:.25 },
  Painterly:Post.LOOKS['Painterly wilds'], Noir:{ ...Post.LOOKS.Noir, exposure:.3, bars:0 }, Moonlit:Post.LOOKS.Moonlit, Clean:{ exposure:.15, contrast:.08, vibrance:.12, bloom:.4, bloomFrom:1.8 },
};
const looks = Object.fromEntries(Object.entries(LOOKS).map(([k,v]) => [k,Post.conform({ ...v, bars:0, dof:false, name:k })]));

/* ---------- The fight: what is heard and seen at each blow. The recording says when. ---------- */
const FIGHT = [235,987], SLOW = [[276,286,.4],[385,412,.32],[526,533,.5],[671,681,.45],[828,856,.24]]; // tape frames and how fast they run
const rate = f => { let r = 1; for (const [a,b,k] of SLOW) if (f > a-3 && f < b+6) r = min(r,lerp(1,k,step(a-3,a,f)*step(b+6,b,f))); return r; };
const timeAt = new Float32Array(2000); // seconds of film from tape frame 0 to each frame
const say = (name,vol,pitch) => { if (!Fx.ui.mute) Fx.sound(name,vol,pitch).catch(() => {}); }, wait = []; const later = (s,f) => wait.push([s,f]);
function flash(near = false) { Water.strike(); later(near ? .12 : .5+Math.random()*.7,() => say('Thunder',near ? .7 : .45,near ? 1 : .8)); }
/* Every sound of the fight: v how strong, from the side it is seen on */
function hear2(k, v, pitch, x, z, wait2 = 0) { let pan = 0; if (c) { const f = V.norm(V.sub(c.at,c.eye)), d = V.norm([x-c.eye[0],0,z-c.eye[2]]); pan = (d[2]*f[0]-d[0]*f[2])*.7; } Steel.play(k,v,pan,pitch,wait2); }
const hitAt = (name,k = 1) => { if (!hit || hit.t > .15 || k > hit.k) hit = { name, t:0, k }; };
/* k: what the fight calls it; I: where everybody is; last: the blow that ends it */
function blow(k, v, I, last, pitch = 1) {
  const tip = Actors.world(I.tx,I.ty,I.tz), hand = Actors.world(I.gx,I.gy,I.gz), at = Actors.world(I.px,I.py+1.15,I.pz), foe = Actors.world(I.nx,1.2,I.nz), yaw = I.yaw+TURN; hear2(k,v,pitch,foe[0],foe[2]);
  if (k === 'parry') { cast('Heavy Hit',mix(tip,hand,.4),{ size:.42, yaw }); hitAt('Hit',.14); }
  if (k === 'cut' || k === 'stab') { cast('Light Hit',foe,{ size:.5, yaw }); hitAt('Hit',.2); }
  if (k === 'clean') cast('Crescent Wave',at,{ size:.55, yaw });
  if (k === 'spray' && !last) { flash(true); hitAt('Hit',.4); }
  if (k === 'slam') { const e = I.ey > -9 ? Actors.world(I.ex,0,I.ez) : foe; cast('Ground Slam',[e[0],e[1]+1.7,e[2]],{ size:.55 }); }
  if (k === 'dodge') cast('Dash',at,{ size:.6, yaw });
  if (k === 'ouch') hitAt('Hit',.6);
  if (last && k === (run.game ? 'spray' : 'cut')) { cast('Finishing Blow',foe,{ size:.75, yaw }); const back = V.norm(V.sub(foe,at)), b = V.add(foe,back,9); cast('Lightning Strike',[b[0],World.height(b[0],b[2])+3,b[2]],{ size:1.1 }); flash(true); hitAt('Hit',.55); }
}
/* a voice, from where the man stands */ DEMO.cry = (k,v,pitch,x,z,wait2) => { if (run.game) hear2(k,v,pitch,x,z,wait2); };
Fight.heard = (k,v,pitch) => { if (run.game) blow(k,v,Fight.info(),Fight.stage === 'captain' && Fight.E.hp <= 0,pitch); };
/* In the recording the number behind some sounds is not how strong they are */
const STRONG = ['step','land','thud','slam','don','ka','spray'], taped = ([f,k,v]) => blow(k,STRONG.includes(k) ? v : 1,Actors.info(f),f > 824 && f < 834,k === 'clean' ? 2**(v/12) : 1);
/* Moves the recording on and plays what lies between */
function roll(to) { if (to < tape) { tape = to; return; } if (Actors.tape) for (const e of Actors.tape.log) if (e[0] > tape && e[0] <= to) taped(e); tape = to; }
/* The recorded blood, up to where the recording is now */
let marked = 0; function mark(dt) { if (tape < 0) { if (marked) { marked = 0; Stain.wipe(); } return; } const T = Actors.tape, now = Actors.info(tape).clock; if (marked && T.marks[marked-1][0] > now+.02) { marked = 0; Stain.wipe(); } for (; marked < T.marks.length && T.marks[marked][0] <= now; marked++) { const [at,p,size,way,far,seed,pool,much] = T.marks[marked]; if (pool > 0) { if (now-at < pool*4) Stain.spread(p[0],p[1],size,seed,pool); else Stain.add(p[0],p[1],size,0,1,seed,pool); } else Stain.add(p[0],p[1],size,way,far,seed,pool,much); } Stain.step(dt); }

/* ---------- The film ---------- */
const P3 = (x,y,z) => Actors.world(x,y,z); /* the middle of the fight around frame f, without its jolts */ function middle(f) { const o = [0,0,0,0]; let n = 0; for (let k = -24; k <= 24; k += 4) { const I = Actors.info(clamp(f+k,FIGHT[0]-135,FIGHT[1])), w = 1+cos(k/24*PI), l = hypot(I.px-I.nx,I.pz-I.nz), e = .45*step(6.5,3.5,l); o[0] += lerp(I.px,I.nx,e)*w; o[2] += lerp(I.pz,I.nz,e)*w; o[3] += min(l,5)*w; n += w; } return o.map(v => v/n); }
/* A camera beside the fight. a: from which side, 0 is behind the hero; d: how far off in metres, h: how high, up: where it looks */
const beside = (f, a0, a1, d0, d1, h, up, fov, tilt = 0) => u => { const m = middle(f(u)), a = lerp(a0,a1,u), d = (lerp(d0,d1,u)+min(3,m[3])*.35)*(innerWidth < innerHeight ? 1.28 : 1); /* an upright phone sees less to the sides */ return { eye:P3(m[0]+sin(a)*d,h,m[2]+cos(a)*d), at:P3(m[0],up,m[2]), fov, roll:tilt, R:46, near:true }; };
const SHOTS = [], shotAt = (name,d,cam,o = {}) => SHOTS.push({ name, d, cam, look:'Evening', a:MOODS.Evening, b:MOODS.Evening, from:-1, to:-1, ...o });
function script() {
  for (let f = 1; f < timeAt.length; f++) timeAt[f] = timeAt[f-1]+1/30/rate(f-.5); const M = MOODS, ease = u => u*u*(3-2*u);
  shotAt('valley',7,u => ({ eye:mix([118,92,176],[88,70,128],ease(u)), at:mix([-4,18,-30],[-10,30,-34],u), fov:.80 }));
  shotAt('falls',5.5,u => ({ eye:mix([-2,38,12],[-13,36.5,-4],u), at:mix([-22,38,-60],[-21,52,-70],ease(u)), fov:.95 }));
  shotAt('sea',4.5,u => ({ eye:mix([20,50,-30],[4,46,-12],ease(u)), at:[-150,22,78], fov:.78 }));
  shotAt('stand-off',5,u => ({ ...beside(() => 150,-1.95,-1.8,10.5,8.5,.9,1.5,.50)(u) }),{ from:100, to:196, b:M.Clouds });
  const fight = (name,from,to,cam,o = {}) => shotAt(name,timeAt[to]-timeAt[from],null,{ from, to, fight:true, look:'Storm', a:M.Storm, b:M.Storm, ...o }) && (SHOTS.at(-1).cam = cam(u => lerp(from,to,u)));
  fight('hero',196,246,f => u => { const I = Actors.info(220), y = I.yaw; return { eye:P3(I.px+sin(y+.7)*lerp(4.4,3.6,u),.75,I.pz+cos(y+.7)*lerp(4.4,3.6,u)), at:P3(I.px,1.25,I.pz), fov:.55, R:30, near:true }; },{ a:blendMood(M.Clouds,M.Storm,.6) });
  fight('first cuts',246,312,f => beside(f,1.75,1.45,5.4,4.6,1.0,1.05,.62,.03));
  fight('second man',312,358,f => beside(f,.55,.35,4.6,4.0,1.9,1.0,.72));
  fight('breath',358,424,f => beside(f,-1.35,-1.05,4.6,3.4,.65,1.15,.60,-.05));
  fight('the Captain comes',424,514,f => u => { const I = Actors.info(f(u)), m = middle(f(u)), d = V.norm([I.ex-m[0],0,I.ez-m[2]]); return { eye:P3(m[0]-d[0]*3.6+d[2]*.9,1.15,m[2]-d[2]*3.6-d[0]*.9), at:P3(lerp(m[0],I.ex,.5),1.35,lerp(m[2],I.ez,.5)), fov:.62, R:46, near:true }; });
  fight('his weight',514,594,f => beside(f,1.9,1.55,5.0,4.4,.8,1.15,.62,.04));
  fight('close',594,690,f => beside(f,-.7,-1.0,4.0,3.6,1.6,1.1,.66,-.03));
  fight('from above',690,756,f => beside(f,2.5,2.1,8.5,7.0,5.2,.6,.60));
  fight('face to face',756,812,f => beside(f,1.15,.85,4.6,3.8,1.0,1.15,.62,-.03));
  fight('the last cut',812,878,f => beside(f,-1.75,-1.5,4.5,3.3,.55,1.2,.58,.05));
  fight('still',878,987,f => u => { const m = middle(914), e = ease(u); return { eye:P3(m[0]+sin(.5)*lerp(4.5,13,e),lerp(1.3,7.5,e),m[2]+cos(.5)*lerp(4.5,13,e)), at:P3(m[0],lerp(1.1,1.9,e),m[2]-e*1.2), fov:.66, R:70, near:true }; },{ b:blendMood(M.Storm,M.After,.55) });
  shotAt('after',9,u => ({ eye:mix([64,46,62],[78,62,92],ease(u)), at:mix([-8,38,-34],[-14,36,-44],u), fov:.78, R:90 }),{ from:987, to:987, look:'After', a:blendMood(M.Storm,M.After,.55), b:M.After, quick:3 });
  let t = 0; for (const q of SHOTS) { q.at = t; t += q.d; } SHOTS.length_ = t;
}
const tapeIn = (q,t) => { if (!q.fight) return q.from < 0 ? -1 : lerp(q.from,q.to,t/q.d); const want = timeAt[q.from]+t; let a = q.from, b = q.to; while (b-a > 1) { const m = a+b>>1; if (timeAt[m] <= want) a = m; else b = m; } return a+(want-timeAt[a])/max(1e-6,timeAt[b]-timeAt[a]); };
const shotOf = t => SHOTS.findLast(q => t >= q.at) || SHOTS[0];

/* ---------- Running ---------- */
const run = { film:true, game:false, pace:3.5, play:true, t:0, shot:null, yaw:2.2, pitch:.2, dist:40, focus:[...FIELD], to:MOODS.Evening, from:MOODS.Evening, k:1, flash:3, look:'Evening', strike:0, seenAt:0 };
const STRIKES = ['Lightning Strike','Black Flash','Water Burst','Autumn Gust','Ground Slam','Domain Burst','Falling Star','Ice Eruption','Ink Slash','Spirit Pillar'];
function safe(c) { const e = c.eye, y = max(World.height(e[0],e[2]),0)+(c.near ? 1.1 : 2); if (e[1] < y) c.eye = [e[0],y,e[2]]; return c; }
function tickWorld(dt) { for (let i = wait.length; i--;) if ((wait[i][0] -= dt) <= 0) wait.splice(i,1)[0][1](); for (let i = live.length; i--;) { live[i].t += dt; if (live[i].t > live[i].end+.1) live.splice(i,1); } if (hit) { hit.t += dt; if (hit.t > 2) hit = null; } clock += dt; Water.advance(dt); if (run.game) World.press(Fight.feet(),dt); else if (tape >= 0) { const I = Actors.info(tape), a = Actors.world(I.px,0,I.pz), b = Actors.world(I.nx,0,I.nz); World.press([[a[0],a[2],0,0],[b[0],b[2],0,0]],dt); } }
/* Between two looks, in twenty-four steps */
const between = new Map(), numbers = new WeakMap(); let nth = 0; const numberOf = p => numbers.get(p) || (numbers.set(p,++nth),nth); function mixLook(a, b, t) { const A = looks[a] || a, B = looks[b] || b; t = Math.round(clamp(t,0,1)*24)/24; if (!t || A === B) return A; if (t === 1) return B; const id = numberOf(A)+' '+numberOf(B)+' '+t; let o = between.get(id); if (!o) { if (between.size > 300) between.clear(); const h = (p,q) => '#'+[1,3,5].map(i => Math.round(lerp(parseInt(p.slice(i,i+2),16),parseInt(q.slice(i,i+2),16),t)).toString(16).padStart(2,'0')).join(''); o = { ...(t < .5 ? A : B) }; for (const k in A) if (typeof A[k] === 'number' && typeof B[k] === 'number') o[k] = lerp(A[k],B[k],t); else if (/^#[0-9a-f]{6}$/i.test(A[k]) && /^#[0-9a-f]{6}$/i.test(B[k])) o[k] = h(A[k],B[k]); if (A.dof !== B.dof) { const k = A.dof ? 1-t : t, F = A.dof ? A : B; for (const f of ['focus','radius','follow']) o[f] = F[f]; o.dof = true; for (const f of ['near','far']) o[f] = F[f]*k; } o.mixOf = [A,B,t]; between.set(id,o); } return o; }
const abs = Math.abs; /* The weather follows the fight: clouds as he comes near, the storm with the first blade, the sun when the Captain is dead */
const SKYS = { Evening:['Evening',4], Clouds:['Evening',9], Storm:['Storm',7], After:['After',7], Dawn:['Clean',5], Morning:['Clean',9], Noon:['Clean',9], Wind:['Clean',8] }; let skyNow = 'Evening', skyWas = 'Evening';
function turnSky(k) { if (k === skyNow) return; run.from = blendMood(run.from,run.to,run.k); run.to = MOODS[k]; run.k = 0; run.pace = SKYS[k][1]; skyWas = skyNow; skyNow = k; }
function playing(dt) {
  const real = Fight.run(dt), S = Fight.stage; turnSky(Fight.sky ? Fight.sky : S === 'quiet' ? 'After' : S === 'captain' || Fight.busy ? 'Storm' : skyNow === 'Storm' ? 'Storm' : Fight.nearest < 13 ? 'Clouds' : 'Evening'); run.k = min(1,run.k+dt/run.pace); setMood(blendMood(run.from,run.to,run.k)); look = lookNow(mixLook(SKYS[skyWas][0],SKYS[skyNow][0],run.k*1.4-.2),S === 'captain' || Fight.busy,dt); if (skyNow === 'Storm' && run.k > .5 && (run.flash -= dt) < 0) { run.flash = 4+Math.random()*5; flash(); }
  fade = max(Fight.blink(),fade-dt*1.2,0); burn(); Stain.step(real,Fight.clock); tickWorld(max(real,dt*.25)); c = Fight.view(); const y = max(World.height(c.eye[0],c.eye[2]),0)+.9; if (c.eye[1] < y) c.eye[1] = y; run.focus = [c.at[0],c.at[2]];
}
/* Fires that burn as long as he is near them */
const burning = new Map(); function burn() { for (const [e] of burning) if (!live.includes(e)) burning.delete(e); for (const f of Fight.fires) { const [name,x,z,size] = f; if (hypot(x-c.at[0],z-c.at[2]) > 150) continue; let n = 0; for (const [e,q] of burning) if (q === f && e.t < 2.2) n++; if (!n) burning.set(cast(name,[x,World.height(x,z)+3*size,z],{ size }),f); } }
function begin(part = -1, kept = null) { run.film = false; run.game = true; tape = -1; live.length = 0; hit = null; Stain.wipe(); marked = 0; skyNow = skyWas = 'Evening'; heat = 0; run.from = run.to = MOODS.Evening; run.k = 1; setMood(MOODS.Evening,true); fade = 1; if (part < 0) Fight.anew(); else { Fight.setOut(part,kept); skyNow = skyWas = Fight.sky; run.from = run.to = MOODS[skyNow]; setMood(run.to,true); } c = Fight.view(); Fight.use(true); }
let c = null; function frame(dt) {
  if (run.game) return void (run.play && playing(dt));
  const T = SHOTS.length_; if (run.film) { if (run.play) run.t += dt; if (run.t >= T) { run.t = 0; run.shot = null; tape = -1; live.length = 0; }
    const q = shotOf(run.t), t = run.t-q.at, u = clamp(t/q.d,0,1), jump = q !== run.shot; if (jump) { if (q.at === 0) setMood(q.a,true); run.shot = q; look = looks[q.look]; if (q.from >= 0 && q.name === 'stand-off') tape = q.from; if (q.from < 0) tape = -1; } setMood(blendMood(q.a,q.b,min(1,u*(q.quick || 1))),jump); if (q.from >= 0) roll(tapeIn(q,t)); if (q.look === 'Storm' && (run.flash -= dt) < 0) { run.flash = 2.5+Math.random()*3; flash(); }
    c = safe(q.cam(u)); fade = max(step(1.2,0,run.t),step(T-1.4,T-.1,run.t)); mark(run.play ? dt : 0); tickWorld(run.play ? dt*(q.fight ? lerp(1,rate(tape),.75) : 1) : 0);
  } else { run.k = min(1,run.k+dt/3.5); setMood(blendMood(run.from,run.to,run.k)); fade = 0; if (Actors.tape) { if (tape < FIGHT[0]) tape = FIGHT[0]; const next = tape+dt*30*rate(tape); roll(next >= FIGHT[1] ? FIGHT[0] : next); mark(dt); } if (run.to === MOODS.Storm && (run.flash -= dt) < 0) { run.flash = 3+Math.random()*4; flash(); }
    const m = middle(tape), f = P3(m[0],1.3,m[2]), q = 1-Math.exp(-dt*2.5); run.focus = [lerp(run.focus[0],f[0],q),lerp(run.focus[1],f[2],q)]; const y = World.height(...run.focus)+4; c = safe({ eye:[run.focus[0]+sin(run.yaw)*cos(run.pitch)*run.dist,y+sin(run.pitch)*run.dist,run.focus[1]+cos(run.yaw)*cos(run.pitch)*run.dist], at:[run.focus[0],y,run.focus[1]], fov:.8, R:clamp(run.dist*1.5,46,130), near:true }); tickWorld(dt); }
}
let fade = 1, shake = 0; function show() { const s = shake, j = q => (sin(clock*61+q)*.6+sin(clock*97+q*2)*.4)*s*.05, hold = c.near ? .035 : .12, h = q => sin(clock*.9+q)*hold; const at = [c.at[0]+j(1)+h(0),c.at[1]+j(4)+h(2)*.6,c.at[2]+j(7)+h(4)], add = c.raw ? shot(c.eye,c.at,c.fov,c.roll,run.focus,c.R,true) : shot(c.eye,at,c.fov,(c.roll || 0)+j(9)*.1,run.film && !c.near ? [FIELD[0]*.5,FIELD[1]] : [c.at[0],c.at[2]],c.R || 120); shake = min(3,add.shake*(180/PI)*.35+(hit ? max(0,.4-hit.t)*2*hit.k : 0)); }

Object.assign(window,{ demo:{ Fight, Stain, Steel, Score, begin, World, Water, Post, Actors, Fx, DEMO, cast, live, shot, MOODS, looks, setMood, SHOTS, run, STRIKES, frame, show, set tape(v) { tape = v; }, get tape() { return tape; }, set look(v) { look = v; }, get stats() { return World.stats; }, step(k) { pace_(k); }, get cam() { return c; }, get fade() { return fade; },
  /* jumps to second t of the film; the weather is there at once, the effects start one second before */ seek(t) { run.film = true; run.game = false; live.length = 0; hit = null; const q = shotOf(t); run.t = max(q.at,t-1); run.shot = null; if (q.from >= 0) tape = tapeIn(q,run.t-q.at); setMood(blendMood(q.a,q.b,(run.t-q.at)/q.d),true); look = looks[q.look]; run.shot = q; while (run.t < t-.001) frame(min(.0334,t-run.t)); },
  advance(dt,n = 1) { for (let i = 0; i < n; i++) tickWorld(dt); }, ready:build().then(() => { script(); look = looks.Evening; demo.done = true; }) } });
