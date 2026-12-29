// PROTOTYPE - NOT FOR PRODUCTION
/* ================= The demo itself ================= */
const { min, max, sin, cos, tan, hypot, PI } = Math, clamp = (v,a,b) => min(b,max(a,v)), lerp = (a,b,t) => a+(b-a)*t, step = (a,b,v) => { v = clamp((v-a)/(b-a),0,1); return v*v*(3-2*v); }, mix = (a,b,t) => a.map((v,i) => lerp(v,b[i],t));
const query = new URLSearchParams(location.search), $ = id => document.getElementById(id);
const unpack = async id => { const t = $(id).textContent.trim(); if (!t) return null; const b = Uint8Array.from(atob(t),c => c.charCodeAt(0)); return new Uint8Array(await new Response(new Blob([b]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer()); };
const FIELD = [34,14], TURN = .71, HALFMAP = 256; // the clearing where they fight
const L = (type,x,z,size,height,turn = 0,vary = 0) => ({ type, x, z, size, height, turn, vary });
const GLOBAL = { seed:7, ground:36, cliffs:.72, ledge:60, relief:.85, erosion:.35, scree:.4, rough:.3, water:24, snow:500, turf:.6, edge:1, sun:200, sunUp:30 };
const wood = (list,more) => { const o = World.PLANTINGS['Autumn wood'].map(q => ({ ...q, ...list[q.type] })); return [...o.filter(q => !more.some(m => m.type === q.type)),...more.map(m => ({ ...World.PLANTINGS[m.from].find(q => q.type === m.type), ...m }))]; };
/* The two lands: what the world tool makes of each, where its river runs, how the ground is changed before that, how thickly it is grown over (times what the tool plants) */
const LANDS9 = [
  { bake:'water-bake', thick:{ oak:[6,.55], birch:[5,.6], bush:[1.7,.8], fern:[2.4,.8], tall:[2.4,.45], meadow:[.75,1] }, project:{ v:2, size:128, biome:'autumn', global:GLOBAL, landforms:[L('hills',.5,.5,2,26),L('plateau',.44,0,1.0,104,0,3),L('peak',.12,.02,.75,150,0,2),L('peak',.86,.04,.95,190,0,5),L('hills',.92,.5,.7,56,0,4)], strokes:[], seed:7, wind:.5 },
    plants:() => wood({ meadow:{ light:'#a9b84e', dark:'#4f6a30' }, oak:{ light:'#e8683a', dark:'#8c2a20', accent:'#ff9a5a' } },[]), inland:0,
    ground:(x,z,y) => { const coast = (z-128-.35*x+(sin(x*.03)+sin(x*.071+2))*9)/70; return lerp(y,-15,step(-.25,1,coast)); } },
  { bake:'water-bake2', thick:{ pine:[10,.35], oak:[3.5,.7], birch:[3,.8], bush:[1.5,.8], fern:[4,.6], tall:[2.6,.5], meadow:[.75,1] }, project:{ v:2, size:128, biome:'autumn', global:{ ...GLOBAL, seed:19, ground:40 }, landforms:[L('hills',.5,.55,2,30),L('plateau',.60,0,.9,92,0,6),L('peak',.10,.04,.85,170,0,8),L('peak',.92,.10,.8,150,0,3),L('hills',.10,.8,.7,60,0,9)], strokes:[], seed:19, wind:.5 },
    plants:() => wood({ meadow:{ light:'#9aa84c', dark:'#43602f' }, oak:{ light:'#d9502f', dark:'#7c2420', accent:'#ff8a4a' } },[{ from:'Pine forest', type:'pine', light:'#5f8a55', dark:'#1f4438' }]), inland:1,
    river:{ path:[[-24,-250],[-44,-206],[-18,-160],[-34,-104],[-22,-54],[-38,0],[-28,50],[-36,100],[-62,150],[-112,190],[-172,226],[-222,252]], wide:22, flow:520, lakes:[] },
    ground:(x,z,y) => { const e = max(abs(x),abs(z)), corner = hypot(x+256,z-256), rim = 64*step(188,250,e+(sin(x*.05)+sin(z*.043+1))*7)*step(60,150,corner)*step(14,34,abs(x+30)+max(0,-200-z)*0+(z > 0 ? 40 : 0)); return lerp(max(y,24-24+4)+rim,-14,step(120,30,corner)); } },
];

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
/* The last of them: a second of two colours. Black for whoever and whatever is near, red for all that is behind them; steel, fire and blood are left pale */
const twoTone = Post.program('two colours',Post.FULL,`in vec2 t; uniform sampler2D tex,depth,mask; uniform vec2 clip; uniform float at,a,time; out vec4 o; float h(vec2 p){ return fract(sin(dot(p,vec2(12.98,78.23)))*43758.5); } float no(vec2 p){ vec2 i=floor(p),f=fract(p); f*=f*(3.-2.*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.),f.x),f.y); }
float far(vec2 q){ float z=texture(depth,q).r; return 2.*clip.x*clip.y/(clip.y+clip.x-(z*2.-1.)*(clip.y-clip.x)); }
void main(){ vec2 px=1./vec2(textureSize(tex,0)), q=t+(vec2(no(t*90.),no(t*90.+7.))-.5)*px*2.2; float d=far(q), back=smoothstep(at-.12,at+.12,d); vec3 c=max(texture(tex,q).rgb,0.); float y=dot(c,vec3(.3,.59,.11)), paper=.93+.07*no(t*vec2(textureSize(tex,0))*.22)+.03*(h(t*900.)-.5), r=length((t-vec2(.5,.62))*vec2(1.5,1.)); vec3 red=mix(vec3(.80,.055,.035),vec3(.44,.012,.02),smoothstep(.15,.85,r))*paper; vec3 ink=vec3(.028,.012,.014);
  vec3 k=mix(ink,red,back); float hot=smoothstep(1.1,2.2,y)*(1.-back); k=mix(k,vec3(.97,.93,.86),hot); k=mix(k,vec3(.97,.93,.86),smoothstep(.80,.87,texture(mask,q).r)); o=vec4(k,a); }`);
function inTwo(see, k, at) { gl.bindFramebuffer(gl.FRAMEBUFFER,null); gl.viewport(0,0,canvas.width,canvas.height); gl.disable(gl.DEPTH_TEST); gl.enable(gl.BLEND); gl.blendFuncSeparate(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ZERO,gl.ONE); twoTone({ tex:ms.tg.hdr.t, depth:ms.tg.hdr.z, mask:ms.mask.t, clip:[see.near,see.far], at, a:k, time:clock }); Post.cover(); gl.disable(gl.BLEND); }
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
const abs = Math.abs, pause = () => new Promise(r => setTimeout(r)), told = t => { DEMO.told = t; };
let landNow = -1, moving = false; async function build(n = 0) {
  const Q = LANDS9[n]; moving = true; Fight.fresh?.(); DEMO.map(n); DEMO.trees.length = 0; DEMO.bank = () => 0; DEMO.thick = Q.thick || {};
  told(n ? 'Over the pass' : 'Raising the land'); await pause(); World.begin({ ...Q.project, plants:Q.plants() }); told(n ? 'Over the pass' : 'Cutting the river'); await pause(); Object.assign(Water.LANDS.demo,RIVER,Q.river); Water.begin((x,z) => Q.ground(x,z,World.height(x,z))); const w = Water.world, bake = query.has('bake') ? null : await unpack(Q.bake);
  if (DEMO.clear) { const [fx,fz] = DEMO.clear, y0 = w.lakes[0].level+3.2; for (let c = 0; c < w.land.length; c++) { const x = (c%256+.5)*2-256, z = ((c/256|0)+.5)*2-256, d = hypot(x-fx,z-fz); if (d < 62 && hypot(x-w.lakes[0].x,z-w.lakes[0].z) > w.lakes[0].r+4) w.land[c] = lerp(y0,w.land[c],step(24,62,d)); } }
  if (bake) { const h = new Uint16Array(bake.buffer,0,65536), wet = new Float32Array(65536); for (let j = 1; j < 255; j++) for (let i = 1; i < 255; i++) { let n = 0; for (let b = -1; b < 2; b++) for (let a = -1; a < 2; a++) if (h[(j+b)*256+i+a] > 40) n++; wet[j*256+i] = n/9; } DEMO.bank = (x,z) => { const i = clamp(Math.round((x+255)/2),1,254), j = clamp(Math.round((z+255)/2),1,254); return max(wet[j*256+i],.6*max(wet[j*256+i-1],wet[j*256+i+1],wet[j*256-256+i],wet[j*256+256+i])); }; }
  for (const [x0,z0,r0,r1,high] of DEMO.level) { const at = c => [(c%256+.5)*2-256,((c/256|0)+.5)*2-256], y0 = high ?? w.at(w.land,x0,z0); for (let c = 0; c < w.land.length; c++) { const [x,z] = at(c), d = hypot(x-x0,z-z0); if (d < r1) w.land[c] = lerp(y0,w.land[c],step(r0,r1,d)); } }
  DEMO.short = (x,z) => DEMO.field(x,z) ? 1.5 : DEMO.clear ? lerp(.55,1,step(44,66,hypot(x-DEMO.clear[0],z-DEMO.clear[1]))) : 1; DEMO.open = (x,z,R) => DEMO.kept(x,z,R);
  World.carve((x,z) => w.at(w.land,x,z)); const all = World.left; while (!World.mesh()) { told(n ? 'Over the pass' : `Shaping cliffs ${Math.round(100-World.left/all*100)}%`); await pause(); } told(n ? 'Over the pass' : 'Letting in the water'); await pause(); Water.stand((x,z) => World.height(x,z),bake); Object.assign(Actors.place,{ x:FIELD[0]+7*sin(TURN), z:FIELD[1]+7*cos(TURN), turn:TURN }); [Stain.mid[0],Stain.mid[1]] = FIELD; Fight.fence(c => !w.sea[c] && w.h[c] > .35 || w.sea[c],DEMO.trees); DEMO.rest = !!bake; DEMO.inland = Q.inland; if (landNow < 0) Actors.sculpted(await unpack('body-bake')); landNow = n; banks = null; moving = false;
}
const RIVER = { ...Water.LANDS.demo }; let banks = null; /* to another land, and then. While it is made nothing moves */
DEMO.travel = (n,then) => { if (n === landNow && !moving) return void then(); moving = true; live.length = 0; demo.ready = Promise.resolve(demo.ready).then(() => n === landNow || build(n)).then(() => { moving = false; fade = 1; then(); }); };
/* ---------- Effects standing in the world ---------- */
const live = []; // { fx, at, yaw, size, t }
function cast(name, at, { yaw = 0, size = 1, style, pitch = 0, roll = 0 } = {}) { const fx = Fx.effect(name,style), a = [cos(yaw),0,-sin(yaw)], f = [sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch)], u = V.cross(f,a), x = a.map((v,i) => v*cos(roll)+u[i]*sin(roll)), y = u.map((v,i) => v*cos(roll)-a[i]*sin(roll)); const e = { fx, at, x, y, z:f, size, t:0, end:Fx.fxEnd(fx) }; live.push(e); return e; }
function effects(see) { const total = { bright:0, contrast:0, saturation:0, shake:0, tint:[1,1,1], lights:[] }; for (const e of live) { const m = new Float32Array([...e.x.map(v => v*e.size),0,...e.y.map(v => v*e.size),0,...e.z.map(v => v*e.size),0,...e.at,1]), d = V.sub(see.eye,e.at), a = Fx.render(e.fx,e.t,mul(see.vp,m),[V.dot(d,e.x)/e.size,V.dot(d,e.y)/e.size,V.dot(d,e.z)/e.size]); total.shake += a.shake; total.bright += a.cb; total.contrast += a.con; total.saturation += a.sat; total.tint = total.tint.map((v,i) => v*a.tint[i]); const warm9 = run.game && nightK() && ['Bonfire','Torch'].includes(e.fx.name) ? nightK() : 0; /* by night a fire lights a small warm ring, not the whole hill */ for (const [o,r,c] of a.lights) total.lights.push({ at:e.at.map((v,i) => v+(e.x[i]*o[0]+e.y[i]*o[1]+e.z[i]*o[2])*e.size), r:r*e.size*lerp(1.3,1.0,warm9), c:c.map((v,i) => min(3,v*v*1.1)*lerp(1,[.62,.27,.09][i],warm9)) }); } return total; }
/* ---------- One picture ---------- */
let hit = null; const moment = () => { if (!hit) return Post.calm; const m = Post.momentAt(hit.name,hit.t), g = run.game ? .35 : 1, k1 = (DEMO.calm ? .3 : 1)*min(1,hit.k)*(run.game ? mine.time.hit : 1), o = { ...m }; for (const k of ['bright','contrast','saturation','blur','exposure','vignette','lines']) o[k] = m[k]*k1*(k === 'blur' || k === 'vignette' ? g : 1); o.tint = m.tint.map(v => lerp(1,v,min(1,k1*g))); return o; };
let quality = 1, clock = 0, look = null; // set when the film starts
const gleam = Array.from({ length:4 },() => ({ at:[0,-999,0], r:1, c:[0,0,0] })); DEMO.cast = lvp => { if (run.game) Actors.cast(lvp); }; DEMO.people = use => { if (run.game) Actors.draw(use,DEMO.wet); };
DEMO.air = u => { Water.lend(u); if (u.snowed) gl.uniform1f(u.snowed,DEMO.snowed || 0); Stain.bind(u); if (u.night9) gl.uniform1f(u.night9,run.game ? nightK() : 0); if (u['lamp[0]']) { gl.uniform4fv(u['lamp[0]'],gleam.flatMap(g => [g.at[0],g.at[1]+24,g.at[2],g.r])); gl.uniform3fv(u['lampc[0]'],gleam.flatMap(g => g.c)); } };
function shot(eye, at, fov, roll = 0, focus = FIELD, R = 120, raw = false) {
  DEMO.glade = run.game && Fight.cam.film?.eye; DEMO.frame(lens(eye,at,fov,roll,raw).vp); DEMO.focus = [...focus,R]; if (run.game) Actors.live(Fight.gather(),24,Fight.lone,Fight.still(eye),eye);
  Stain.draw(); const k = min(devicePixelRatio || 1,1.5)*quality; screen(max(2,Math.round(innerWidth*k)),max(2,Math.round(innerHeight*k))); const see = lens(eye,at,fov,roll,raw), light = Water.light; Object.assign(see,{ sun:light.sun, wind:clamp(.25+Water.W.wind*.55,0,1), R, mid:[focus[0],World.height(...focus),focus[1]] }); const d = V.sub(eye,at); Object.assign(Water.cam,{ x:at[0], z:at[2], yaw:Math.atan2(d[0],d[2]), dist:min(150,hypot(...d)) });
  DEMO.sunNow = light.sun; Water.share(see); World.walker.x = focus[0]; World.walker.z = focus[1]; World.draw(see); Water.draw(DEMO.lvp); if (run.game) Actors.thrown(Fight,Fight.SPRAY,Fight.news()); if (run.game) Actors.blood(see.vp,see.eye,Fight.clock,[0,1,2].map(i => light.sunc[i]*.5+light.ambu[i]*1.2).map(v => v*2)); const steel = light.sunc.map((v,i) => .25+v*.5+light.ambu[i]*.4); if (run.game) { Actors.sheet(see.vp,Fight.lights(),steel); Leaves.draw(see.vp,see.right,see.up,light.sunc.map((v,i) => v*.55+light.ambu[i]*1.1)); } const add = effects(see); add.lights.sort((a,b) => b.c[0]+b.c[1]+b.c[2]-a.c[0]-a.c[1]-a.c[2]); gleam.forEach((g,i) => Object.assign(g,add.lights[i] || { at:[0,-999,0], r:1, c:[0,0,0] })); resolve(); const m = moment(), grey = run.game ? Fight.mono*(1-killK) : 0, from = { ...see, hero:hypot(...d) }; keepNow(from); Post.render(look,from,{ ...m, bright:m.bright+add.bright*.5, contrast:m.contrast+add.contrast*.5+grey*.12, saturation:m.saturation+add.saturation*.5-grey*.5, tint:m.tint.map((v,i) => v*lerp(1,add.tint[i],.5)) },clock); if (run.game && !DEMO.calm && Fight.twoTone > 0) inTwo(see,Fight.twoTone,hypot(...d)+7.5); if (run.game) Fight.overlay(see.vp); return add;
}

/* ---------- Weather: every number comes from the water tool, the film only says which weather and when ---------- */
const MOODS = {
  Evening:{ mix:{ clear:.8, petals:.2 }, hour:17.15, wet:0, puddle:0 }, Clouds:{ mix:{ clouds:.8, storm:.2 }, hour:17.3, wet:.1, puddle:0 }, Storm:{ mix:{ storm:1 }, hour:15.9, wet:1, puddle:.8 },
  After:{ mix:{ clear:.65, petals:.35 }, hour:16.6, wet:.8, puddle:.55 }, Day:{ mix:{ clear:1 }, hour:13.2, wet:0, puddle:0 }, Mist:{ mix:{ mist:1 }, hour:7.1, wet:.3, puddle:.2 }, Night:{ mix:{ clear:1 }, hour:23.2, wet:.15, puddle:.1 }, Black:{ mix:{ storm:.75, clear:.25 }, hour:23.2, wet:1, puddle:.7 }, Snow:{ mix:{ snow:.85, clear:.15 }, hour:8.6, wet:0, puddle:0, lies:1 },
  Dawn:{ mix:{ mist:1 }, hour:6.9, wet:.1, puddle:0 }, Morning:{ mix:{ clear:1 }, hour:8.6, wet:0, puddle:0 }, Noon:{ mix:{ clear:1 }, hour:11.6, wet:0, puddle:0 }, Wind:{ mix:{ clear:.7, clouds:.3 }, hour:14.6, wet:0, puddle:0 },
};
let mood = MOODS.Evening; const blendMood = (a,b,t) => { const mixes = {}; for (const [m,k] of [[a,1-t],[b,t]]) for (const id in m.mix) mixes[id] = (mixes[id] || 0)+m.mix[id]*k; const o = { mix:mixes }; for (const k of ['hour','wet','puddle']) o[k] = lerp(a[k],b[k],t); o.lies = lerp(a.lies || 0,b.lies || 0,t); return o; };
function setMood(m, now = false) { mood = m; DEMO.mix = Object.entries(m.mix).filter(q => q[1] > .001); DEMO.hour = m.hour; DEMO.wet = m.wet; DEMO.puddle = m.puddle; DEMO.snowed = m.lies || 0; if (now) Water.air.jump = true; }

/* ---------- Looks: settings of the post-processing tool ---------- */
const LOOKS = {
  Evening:{ ...Post.LOOKS['Golden hour'], exposure:.12, lutMix:.45, bloom:.55, bloomFrom:1.7, contrast:.12, vibrance:.2, rays:.3, vignette:.3 },
  Storm:{ exposure:.62, bloom:.7, bloomSize:40, bloomFrom:1.25, rays:.05, raySpread:.6, lut:'Bleach bypass', lutMix:.22, temp:-.2, split:.35, low:'#1c4a66', high:'#c9dcd8', contrast:.08, saturation:-.12, gamma:1.12, fade:.02, vignette:.42, vigReach:.36, pattern:'Film grain', patternMix:.14 },
  After:{ ...Post.LOOKS['Golden hour'], exposure:.16, lutMix:.35, bloom:.7, contrast:.12, vibrance:.3, rays:.4, vignette:.25 },
  Painterly:Post.LOOKS['Painterly wilds'], Noir:{ ...Post.LOOKS.Noir, exposure:.3, bars:0 }, Moonlit:Post.LOOKS.Moonlit, Clean:{ exposure:.15, contrast:.08, vibrance:.12, bloom:.4, bloomFrom:1.8 },
};
const looks = Object.fromEntries(Object.entries(LOOKS).map(([k,v]) => [k,Post.conform({ ...v, bars:0, dof:false, name:k })]));

/* ---------- The fight: what is heard and seen at each blow ---------- */
const say = (name,vol,pitch) => { if (!Fx.ui.mute) Fx.sound(name,vol*Steel.loud.fx,pitch).catch(() => {}); }, wait = []; const later = (s,f) => wait.push([s,f]);
function flash(near = false) { if (!DEMO.calm) Water.strike(); later(near ? .12 : .5+Math.random()*.7,() => say('Thunder',near ? .7 : Fight.busy ? .18 : .45,near ? 1 : .8)); }
/* Every sound of the fight: v how strong, from the side it is seen on */
function hear2(k, v, pitch, x, z, wait2 = 0) { let pan = 0; if (c) { const f = V.norm(V.sub(c.at,c.eye)), d = V.norm([x-c.eye[0],0,z-c.eye[2]]); pan = (d[2]*f[0]-d[0]*f[2])*.7; } Steel.play(k,v,pan,pitch,wait2); }
const hitAt = (name,k = 1) => { if (!hit || hit.t > .15 || k > hit.k) hit = { name, t:0, k }; };
/* k: what the fight calls it; I: where everybody is; last: the blow that ends it */
const MADE3 = { splash:['Splash',.9,.9], tumble:['Rock Fall',.8,.8] }; /* not steel, so not on the tape */
function blow(k, v, I, last, pitch = 1) {
  const tip = Actors.world(I.tx,I.ty,I.tz), hand = Actors.world(I.gx,I.gy,I.gz), at = Actors.world(I.px,I.py+1.15,I.pz), foe = Actors.world(I.nx,1.2,I.nz), yaw = I.yaw+TURN; hear2(k,v,pitch,foe[0],foe[2]);
  if (MADE3[k]) say(MADE3[k][0],MADE3[k][1]*min(1,v),MADE3[k][2]);
  if (k === 'parry') { cast('Heavy Hit',mix(tip,hand,.4),{ size:.42, yaw }); hitAt('Hit',.14); }
  if (k === 'cut' || k === 'stab') { cast('Light Hit',foe,{ size:.5, yaw }); hitAt('Hit',.2); }
  if (k === 'clean') cast('Crescent Wave',at,{ size:.55, yaw });
  if (k === 'spray' && !last) { flash(true); hitAt('Hit',.4); }
  if (k === 'ouch') hitAt('Hit',.6);
  if (last && k === 'spray') { cast('Finishing Blow',foe,{ size:.75, yaw }); const back = V.norm(V.sub(foe,at)), b = V.add(foe,back,9); cast('Lightning Strike',[b[0],World.height(b[0],b[2])+3,b[2]],{ size:1.1 }); flash(true); hitAt('Hit',.55); }
}
/* the beat of the music, and the notes that go with the fight */ DEMO.tempo = () => run.game ? Score.tempo() : null; DEMO.cue = (...a) => { if (run.game && !Fight.unsung) Score.cue(...a); }; DEMO.flash = near => { if (run.game) flash(near); }; DEMO.hush = (on,T) => Score.hush(on,T); DEMO.swell = T => { if (run.game) Score.swell(T); };
DEMO.sky = k => { skyNow = skyWas = k; run.from = run.to = MOODS[k]; run.k = 1; setMood(MOODS[k],true); };
DEMO.bolt = p => cast('Lightning Strike',[p[0],p[1]+3,p[2]],{ size:1.2 });
DEMO.blast = (p,big = 1) => { cast('Powder',[p[0],p[1]+1,p[2]],{ size:.5*big }); cast('Blast',[p[0],p[1]+1.5,p[2]],{ size:1.35*big }); for (const k of [0,1]) later(.09+k*.08,() => cast('Blast',[p[0]+(Math.random()-.5)*9,p[1]+3+k*2,p[2]+(Math.random()-.5)*9],{ size:.75*big })); later(.01,() => { say('Explosion',1,.9); say('Wood Smash',.7,.9); }); }; DEMO.fling = Leaves.fling; DEMO.plume = Leaves.plume; /* a voice, from where the man stands */ DEMO.cry = (k,v,pitch,x,z,wait2) => { if (run.game) hear2(k,v,pitch,x,z,wait2); };
Fight.heard = (k,v,pitch) => { if (run.game) blow(k,v,Fight.info(),Fight.stage === 'captain' && Fight.E.hp <= 0,pitch); };

/* ---------- Running ---------- */
const run = { game:false, pace:3.5, play:true, t:0, shot:null, yaw:2.2, pitch:.2, dist:40, focus:[...FIELD], to:MOODS.Evening, from:MOODS.Evening, k:1, flash:3, look:'Evening', strike:0, seenAt:0 };
const STRIKES = ['Lightning Strike','Black Flash','Water Burst','Autumn Gust','Ground Slam','Domain Burst','Falling Star','Ice Eruption','Ink Slash','Spirit Pillar'];
function safe(c) { const e = c.eye, y = max(World.height(e[0],e[2]),0)+1.1; if (e[1] < y) c.eye = [e[0],y,e[2]]; return c; }
function tickWorld(dt) { for (let i = wait.length; i--;) if ((wait[i][0] -= dt) <= 0) wait.splice(i,1)[0][1](); for (let i = live.length; i--;) { live[i].t += dt; if (live[i].t > live[i].end+.1) live.splice(i,1); } if (hit) { hit.t += dt; if (hit.t > 2) hit = null; } clock += dt; Water.advance(dt); if (run.game) World.press([...Fight.feet(),...Fight.wind2],dt); }
/* Between two looks, in twenty-four steps */
const between = new Map(), numbers = new WeakMap(); let nth = 0; const numberOf = p => numbers.get(p) || (numbers.set(p,++nth),nth); function mixLook(a, b, t) { const A = looks[a] || a, B = looks[b] || b; t = Math.round(clamp(t,0,1)*24)/24; if (!t || A === B) return A; if (t === 1) return B; const id = numberOf(A)+' '+numberOf(B)+' '+t; let o = between.get(id); if (!o) { if (between.size > 300) between.clear(); const h = (p,q) => '#'+[1,3,5].map(i => Math.round(lerp(parseInt(p.slice(i,i+2),16),parseInt(q.slice(i,i+2),16),t)).toString(16).padStart(2,'0')).join(''); o = { ...(t < .5 ? A : B) }; for (const k in A) if (typeof A[k] === 'number' && typeof B[k] === 'number') o[k] = lerp(A[k],B[k],t); else if (/^#[0-9a-f]{6}$/i.test(A[k]) && /^#[0-9a-f]{6}$/i.test(B[k])) o[k] = h(A[k],B[k]); if (A.dof !== B.dof) { const k = A.dof ? 1-t : t, F = A.dof ? A : B; for (const f of ['focus','radius','follow']) o[f] = F[f]; o.dof = true; for (const f of ['near','far']) o[f] = F[f]*k; } o.mixOf = [A,B,t]; between.set(id,o); } return o; }
/* The weather follows the fight: clouds as he comes near, the storm with the first blade, the sun when the Captain is dead */
const SKYS = { Evening:['Evening',4], Clouds:['Evening',9], Storm:['Storm',7], After:['After',7], Dawn:['Clean',5], Morning:['Clean',9], Noon:['Clean',9], Wind:['Clean',8], Night:['Moonlit',5], Black:['Moonlit',3], Snow:['Clean',3], Mist:['Clean',6] }; /* chapter 1 happens in the dark, and the weather still turns */ for (const k of ['Storm','Wind','Snow','Mist','Clouds']) { MOODS[k+' night'] = { ...MOODS[k], hour:23.2 }; SKYS[k+' night'] = ['Moonlit',SKYS[k][1]]; } MOODS['Storm night'].mix = { clear:.55, storm:.45 }; /* or nobody sees Raizo coming */ let skyNow = 'Evening', skyWas = 'Evening';
function turnSky(k) { if (k === skyNow) return; run.from = blendMood(run.from,run.to,run.k); run.to = MOODS[k]; run.k = 0; run.pace = SKYS[k][1]; skyWas = skyNow; skyNow = k; }
function playing(dt) {
  const real = Fight.run(dt), S = Fight.stage; turnSky(Fight.sky ? Fight.sky : S === 'quiet' ? 'After' : S === 'captain' || Fight.busy ? 'Storm' : skyNow === 'Storm' ? 'Storm' : Fight.nearest < 13 ? 'Clouds' : 'Evening'); run.k = min(1,run.k+dt/run.pace); setMood(blendMood(run.from,run.to,run.k)); look = lookNow(mixLook(SKYS[skyWas][0],SKYS[skyNow][0],run.k*1.4-.2),S === 'captain' || Fight.busy || demo.titled,dt); if (['Storm','Black','Storm night'].includes(skyNow) && run.k > .5 && (run.flash -= dt) < 0) { run.flash = 4+Math.random()*5; flash(); }
  fade = max(Fight.blink(),fade-dt*1.2,0); burn(); Stain.step(real,Fight.clock); Leaves.step(Fight.clock); tickWorld(max(real,dt*.25)); c = Fight.view(); const y = max(World.height(c.eye[0],c.eye[2]),0)+.9; if (c.eye[1] < y) c.eye[1] = y; run.focus = [c.at[0],c.at[2]];
}
/* Fires that burn as long as he is near them */
const burning = new Map(); function burn() { for (const [e,q] of burning) if (!live.includes(e)) burning.delete(e); else if (q.pos) { e.at = q.pos; e.size = q[3]*min(1,e.t*4+.3); } for (const f of Fight.fires) { const [name,x,z,size] = f; if (hypot(x-c.at[0],z-c.at[2]) > 150) continue; let n = 0; for (const [e,q] of burning) if (q === f && e.t < 2.2) n++; if (!n) burning.set(cast(name,f.pos || [x,World.height(x,z)+3*size,z],{ size }),f); } }
function title() { begin(-3); demo.titled = true; heat = 1; for (let k = 0; k < 14; k++) frame(1/30); fade = 1; }
function begin(part = -1, kept = null) { const n9 = part < 0 ? 0 : Fight.landOf(part); if (n9 !== landNow) { run.game = true; return void DEMO.travel(n9,() => begin(part,kept)); } Fight.posed = false; run.game = true; live.length = 0; hit = null; Stain.wipe(); Leaves.clear(); skyNow = skyWas = 'Evening'; heat = 0; run.from = run.to = MOODS.Evening; run.k = 1; setMood(MOODS.Evening,true); fade = 1; if (part === -3) { Fight.pose2(); skyNow = skyWas = 'Storm'; run.from = run.to = MOODS.Storm; setMood(run.to,true); } else if (part < 0) Fight.anew(); else { Fight.setOut(part,kept); skyNow = skyWas = Fight.sky; run.from = run.to = MOODS[skyNow]; setMood(run.to,true); } c = Fight.view(); Fight.use(true); }
let c = null; function frame(dt) { if (moving) return;
  if (run.game) return void (run.play && playing(dt));
  /* looking around: the valley without anybody, from where he stood */ run.k = min(1,run.k+dt/3.5); setMood(blendMood(run.from,run.to,run.k)); fade = 0; if (run.to === MOODS.Storm && (run.flash -= dt) < 0) { run.flash = 3+Math.random()*4; flash(); }
  const y = World.height(...run.focus)+4, high = innerHeight > innerWidth, ti = demo.titled, dn = ti && high ? run.dist*.34 : 0, sd = ti && !high ? run.dist*.24 : 0; /* on the title the falls stand beside the sheet of paper, or above it */ c = safe({ eye:[run.focus[0]+sin(run.yaw)*cos(run.pitch)*run.dist,y+sin(run.pitch)*run.dist,run.focus[1]+cos(run.yaw)*cos(run.pitch)*run.dist], at:[run.focus[0]-cos(run.yaw)*sd,y-dn,run.focus[1]+sin(run.yaw)*sd], fov:.8, R:clamp(run.dist*1.5,46,130), near:true }); tickWorld(dt);
}
let fade = 1, shake = 0; function show() { if (moving) return; const s = shake, j = q => (sin(clock*61+q)*.6+sin(clock*97+q*2)*.4)*s*.05, hold = .035, h = q => sin(clock*.9+q)*hold; const at = [c.at[0]+j(1)+h(0),c.at[1]+j(4)+h(2)*.6,c.at[2]+j(7)+h(4)], add = c.raw ? shot(c.eye,c.at,c.fov,c.roll,run.focus,c.R,true) : shot(c.eye,at,c.fov,(c.roll || 0)+j(9)*.1,[c.at[0],c.at[2]],c.R || 120); shake = min(3,add.shake*(180/PI)*.35+(hit ? max(0,.4-hit.t)*2*hit.k : 0)); }

Object.assign(window,{ demo:{ Fight, Stain, Leaves, Steel, Score, begin, title, World, Water, Post, Actors, Fx, DEMO, cast, live, shot, MOODS, looks, setMood, run, STRIKES, frame, show, set look(v) { look = v; }, get stats() { return World.stats; }, step(k) { pace_(k); }, get cam() { return c; }, get moving() { return moving; }, get land() { return landNow; }, get fade() { return fade; },
  advance(dt,n = 1) { for (let i = 0; i < n; i++) tickWorld(dt); }, ready:build().then(() => { look = looks.Evening; demo.done = true; }) } });
