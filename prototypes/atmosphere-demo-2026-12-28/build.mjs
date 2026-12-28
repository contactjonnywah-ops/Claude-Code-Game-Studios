// PROTOTYPE - NOT FOR PRODUCTION
/* Cuts the working code out of the four tools and puts it on one page. The tools themselves are not changed.
   node build.mjs          writes index.html (and first makes bake/water.gz and bake/duel.gz if they are missing) */
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), read = f => fs.readFileSync(path.join(here,f),'utf8'), tool = n => read(`../../tools/roblox-${n}-studio/index.html`);
const LIFT = 24; // the sea of the water tool lies at 0, in the world tool it lies this many studs above the bottom of the map

/* A tool that has changed must stop the build, not give a broken page */
const find = (s, mark, from = 0) => { const i = s.indexOf(mark,from); if (i < 0) throw new Error('Not found in the tool any more: '+mark.slice(0,90)); return i; };
const cut = (s, a, b) => { const i = find(s,a); return s.slice(i,b === undefined ? undefined : find(s,b,i+a.length)); };
const swap = (s, ...pairs) => { for (const [a,b] of pairs) { const i = find(s,a); if (s.indexOf(a,i+a.length) >= 0) throw new Error('Found more than once: '+a.slice(0,90)); s = s.slice(0,i)+b+s.slice(i+a.length); } return s; };
const swapCut = (s, a, b, text) => { const i = find(s,a), j = find(s,b,i+a.length); return s.slice(0,i)+text+s.slice(j); };

/* ---------- Rain and water ---------- */
let water = cut(tool('water'),"/* @core */","/* ---------- The panel ---------- */").replace(/^\/\* @core \*\/\s*('use strict';)?/,'');
water = swapCut(water,'const $ = id =>','const lin = h =>',"const small = Math.min(innerWidth,innerHeight) < 600;\n");
water = swap(water,[', small = Math.min(innerWidth,innerHeight) < 600;',';'],
  ['vec3 tone(vec3 c){ c*=.95; c=c*(c*2.3+.07)/(c*(c*2.15+.6)+.13); return pow(c,vec3(1./2.2)); }','vec3 tone(vec3 c){ return max(c,vec3(0)); }'], // light stays light: the post-processing tool turns it into a picture
  ["['shadow',() => shadowTex]","['shadow',() => DEMO.shadow]"],
  ['const weatherOver = (id, when) =>','const weatherOver = () => ({ mix:DEMO.mix, event:null }), weatherOverOld = (id, when) =>'],
  ['function leftovers(dt, here) {','function leftovers() { air.wet = DEMO.wet; air.snowy = 0; air.swell = 1+DEMO.wet*.35; world.flow = P.water.flow*air.swell; for (let i = 0; i < markData.length; i += 4) { markData[i+1] = DEMO.puddle*255; markData[i+2] = DEMO.wet*255; markData[i+3] = DEMO.wet*70; } gl.bindTexture(gl.TEXTURE_2D,markTex); gl.texSubImage2D(gl.TEXTURE_2D,0,0,0,64,64,gl.RGBA,gl.UNSIGNED_BYTE,markData); }\nfunction leftoversOld(dt, here) {'],
  ['air.now += dt*air.speed; air.when = timeOf(air.now);','air.when = { day:0, at:DEMO.hour };'],
  ['if (W.flash > .3 && (air.next -= dt) < 0)','if (DEMO.bolts && W.flash > .3 && (air.next -= dt) < 0)'],
  ['start:cam.dist*.6','start:DEMO.start'],
  ['const rng = s =>','const rng = s =>'],
  ['o=vec4(vec3(1.,.97,1.)*min(1.,flash*1.6),0.);','o=vec4(vec3(5.,5.4,7.)*min(1.,flash*1.6),0.);'],
  ["if (looked === 3) say(''); if (looked === 2 && !stocked) { stocked = true; world.stock(cam.x,cam.z); }",''],
  ['look(); plantWeed();','look();'],
  // the world tool's far hills, behind the sky's haze and not out at sea
  ['if(v.y<0.) c=far; o=vec4(tone(c),1);','if(v.y<0.) c=far; float az=atan(v.x,v.z)/6.2832, land=smoothstep(.05,.45,-v.z+.35*v.x); for(int i=0;i<3;i++){ float f=float(i), hill=(.13-.034*f+.11*(texture(noise,vec2(az*(1.+f),.13+f*.21)).r-.4)*(1.-.2*f)+.012*texture(noise,vec2(az*8.,.5+f*.1)).r)*land; float k=smoothstep(.0025,-.0025,v.y-hill); vec3 h=mix(vec3(.13,.17,.20),vec3(.09,.12,.10),f*.5)*(sunc*.55+ambu*1.2+flash*.6); h=mix(h,far,.62-.13*f+.35*smoothstep(hill,-.02,v.y)+cloud*.12); c=mix(c,h,k*smoothstep(0.,.03,hill)); } o=vec4(tone(c),1);']);
for (const [name,next] of [['landProg','depthProg'],['depthProg','FALLING'],['manyDepth','puffProg'],['shaftProg','THINGV']]) water = swap(water,[`const ${name} = program(`,`const ${name} = 0 && program(`]);
water = swap(water,["const thingProg = program('things',THINGV,LOOKS), thingDepth = program(","const thingProg = 0, thingDepth = 0 && program("]);
const waterCommon = cut(water,'const COMMON = `','`;\n').slice('const COMMON = `'.length);
const drawAt = find(water,'let eyeNow = '), advanceAt = find(water,'let quality = 1, slow = 0, looked = 0');
const drops = cut(water,'const DROPS = {','function draw() {'), stepping = cut(water,'let quality = 1, slow = 0, looked = 0','\nfunction tick(');
water = water.slice(0,drawAt)+"let chosen = null, page = '';\n"+drops+stepping;
water += read('water.js');

/* ---------- World ---------- */
let world = cut(tool('world'),'const TAU = Math.PI*2, GOLD','/* ---------- App ---------- */');
world = swapCut(world,'const $ = id =>','/* Some phone drivers','');
const blow = cut(world,'#if SIMPLE<2\nvec2 blow','vec3 paint(');
const lamps = `uniform vec4 lamp[4]; uniform vec3 lampc[4]; vec3 lamps(vec3 w,vec3 n){ vec3 s=vec3(0); for(int i=0;i<4;i++){ vec3 d=lamp[i].xyz-w; float l=length(d), f=max(0.,1.-l/max(lamp[i].w,.01)); s+=lampc[i]*f*f*(.3+.7*max(0.,dot(n,d/max(l,.01)))); } return s; }\n`;
const common = waterCommon.replaceAll('${HALF-60}','196').replaceAll('${HALF-3}','253').replaceAll('${SIZE}','512').replace('(22.-p.y)',`(22.-p.y+${LIFT}.)`);
if (common.includes('${')) throw new Error('The water shaders hold a number this build does not know');
world = swapCut(world,'const COMMON = `','/* Two shadow maps:','const COMMON = `uniform float plain;\n'+common+blow+lamps+'`;\n');
world = swap(world,["const waterProg = program('water'","const waterProg = 0 && program('water'"],["const skyProg = program('sky'","const skyProg = 0 && program('sky'"],
  // rain darkens the ground, and puddles gather where it is flat
  ["float hot=pow(max(w7[6],0.),5.)/max(t,1e-6);",`q+=c*lamps(w,n); vec4 K=mark(w.xz); q*=1.-.42*K.b*(1.-.5*turf); { float flat_=smoothstep(.955,.992,g.y), pond=smoothstep(1.06-K.g*.62,1.10-K.g*.60,texture(noise,w.xz*.012+.31).r*.62+fine.r*.10+(1.-mid.r)*.42)*flat_*smoothstep(0.,.08,K.g)*step(${LIFT+1}.,w.y); vec2 rr=rain>.02?rings(w.xz*1.3,length(fwidth(w.xz))):vec2(0); rr+=(texture(noise,w.xz*.09-sail*.2).gb-.5)*.05; vec3 pn=normalize(vec3(rr.x*.8,1.,rr.y*.8)), R=reflect(-v,pn); R.y=abs(R.y); float f=.05+.85*pow(1.-max(dot(v,pn),0.),3.), sh2=shade(w+g*.5); q=mix(q,mix(q*.55,sky(R)*mix(.8,1.,sh2),f)+sunc*pow(max(dot(R,sun),0.),200.)*2.*sh2+lamps(w,pn)*.25,pond); q+=K.b*(1.-pond)*sky(vec3(R.x,R.y,R.z))*.16*pow(1.-max(dot(v,g),0.),3.); } float hot=pow(max(w7[6],0.),5.)/max(t,1e-6);`],
  ["o=vec4(tone(air(q,w)),al); }`);\nconst depthProg","q+=c.rgb*c.rgb*lamps(w,n); q*=1.-.28*mark(w.xz).b; o=vec4(tone(air(q,w)),al); }`);\nconst depthProg"],
  // only dry ground is planted, and the clearing stays clear
  ['const beach = water > 1 ?','const damp = DEMO.bank((x-N/2)*STUD,(z-N/2)*STUD), bare = DEMO.bare((x-N/2)*STUD,(z-N/2)*STUD,n); const beach = damp > .02 ? damp : water > 1 ?'],
  ['const worn = step(.84-lean,.72-lean,ny)*.55;','const worn = Math.max(step(.84-lean,.72-lean,ny)*.55,bare);'],
  ['|| drift(index,x,z) < t.patch*(stone ? 1.15 : .8)) continue;','|| drift(index,x,z) < t.patch*(stone ? 1.15 : .8) || DEMO.bank(x,z) > .02 || DEMO.open(x,z,R)) continue;'],
  ["|| (t.patch && drift(index,x,z)+","|| DEMO.bank(x,z) > .7 || (t.group !== 'grass' || plant.type === 'tall') && DEMO.open(x,z,0) || (t.patch && drift(index,x,z)+"],
  ['z,s*edge,Math.cos(a)','z,s*edge*DEMO.short(x,z),Math.cos(a)'],
  // drawing: the camera, the light and the target come from the demo
  ['depth = solo ? R*2.6 : 1500, ortho = (R,c,depth) => { const V = look(add(c,sun,depth*.5),c)','depth = 1500, ortho = (R,c,depth,s = sun) => { const V = look(add(c,s,depth*.5),c)'],
  ['lfar = ortho(HALF*1.45,[0,NY*STUD*.3,0],2400);','turned = !farSun || dot(farSun,sun) < .99996, lfar = ortho(HALF*1.45,[0,NY*STUD*.3,0],2400,turned ? farSun = sun : farSun);'],
  ['farOld || draw.sun !== sun.join()','farOld || turned'],[' draw.sun = sun.join();',''],
  ["gl.uniform1f(u.wind,project.wind); gl.uniform1f(u.plain,+(project.look === 'plain')); gl.uniform1f(u.haze,map ? Math.max(2800,dist*3.6) : 1300);","DEMO.air(u); gl.uniform1f(u.wind,see.wind); gl.uniform1f(u.plain,0);"],
  ["gl.uniform3f(u.walker,ui.mode === 'walk' ? walker.x : 1e6,at[1],walker.z)","gl.uniform3f(u.walker,walker.x,0,walker.z)"],
  ["plant(u,it,it.dark); if (ui.mode === 'walk') person(u);\n  gl.bindFramebuffer(gl.FRAMEBUFFER,null); gl.viewport(0,0,w,h); gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);","plant(u,it,it.dark); gl.bindVertexArray(null); DEMO.cast(lvp,LIFT);\n  DEMO.target(); DEMO.shadow = nearShadow.t; DEMO.lvp = lifted(lvp,1);"],
  ["gl.enable(gl.SAMPLE_ALPHA_TO_COVERAGE); if (ui.mode === 'walk') person(u); if (!stroke)","gl.enable(gl.SAMPLE_ALPHA_TO_COVERAGE); if (!stroke)"]);
world = swapCut(world,'let sharp = 1, reachBack = 30, walkY = null; function draw() {','  const R = solo ?',`let farSun = null; const LIFT = ${LIFT}, lifted = (m,k) => { const o = new Float32Array(m); for (let i = 0; i < 4; i++) o[12+i] += k*m[4+i]*LIFT; return o; };
/* see: { eye, at, vp, sun, wind, w, h, mid, R } with the sea at 0 */
function draw(see) {
  const up = p => [p[0],p[1]+LIFT,p[2]], solo = null, map = false, size = 0, G = project.global, sun = see.sun, eye = up(see.eye), at = up(see.at), vp = lifted(see.vp,-1), range = 1/ui.quality, dist = 100; camM = { vp, inv:null, eye };
`);
world = swap(world,['const R = solo ? size*1.1 : map ? clamp(dist*.75,150,HALF*1.2) : 150, mid = solo || map ? at : [eye[0],height(eye[0],eye[2]),eye[2]],','const R = see.R, mid = up(see.mid),']);
world = swapCut(world,'  u = use(skyProg);','\n}\n','  DEMO.people(use);');
world = world.replace('uniform1f(u.haze','uniform1f(u.haze'); world += read('world.js').replaceAll('$LIFT',LIFT);

/* ---------- Post-processing ---------- */
const postAll = tool('postfx'); let post = cut(postAll,'const TAU = Math.PI*2, GOLD','const RUNTIME = ')+cut(postAll,'/* ---------- Settings. One table drives','/* ---------- Plants. Every type');
post += cut(postAll,'const HALF = !!(gl.getExtension','const WAVE = `')+cut(postAll,"const FULL = 'out vec2 t;","const skyProg = program('sky'")+cut(postAll,'/* Bloom: bright parts','const noiseTex = (() =>')+'const white = image(1,1,new Uint8Array([255,255,255,255]));\n';
post += cut(postAll,'const linear = h =>','function daylight(p)')+cut(postAll,'let tg = null, W = 0, H = 0;','/* ---------- Roblox export ---------- */');
post = swap(post,['let photo = null, tiles = {};','let time = 0, tiles = {};']);
post = swapCut(post,'  const w = canvas.width, h = canvas.height;','  const blur2 =',"  const w = canvas.width, h = canvas.height, pic = null, L = { sun:cam.sun }, vp = cam.vp, n = cam.near, far = cam.far; gl.disable(gl.BLEND); gl.disable(gl.CULL_FACE); gl.disable(gl.DEPTH_TEST);\n");
post += read('post.js');

/* ---------- The fighters: the bodies of the grey room ---------- */
const room = read('../grey-room-spike-2026-12-28/index.html'), sprayAt = find(room,'  sprayp = program('), cubeAt = find(room,"  const cube = []; for");
const actors = `const { sin, cos, abs, max, min, hypot } = Math, PI = Math.PI, TAU = PI*2, norm = v => { const l = hypot(...v) || 1; return v.map(q => q/l); };\n`+cut(room,'function shape(name, tri)','/* a grid on a ball')+cut(room,'const lump = (e,U','const SHADE = ').replace('shapes[name] =','shapes[name] =')+'const shapes = {}, FINE = 20000;\n'
  +room.slice(cubeAt,room.indexOf('\n',cubeAt))+'\nlet sprayp, sprayV, sprayB, SPRAY = new Float32Array(FINE*12);\n'+swap(room.slice(sprayAt,find(room,'  bloodV = gl.createVertexArray()')),['sprayp = program(',"sprayp = World.program('spray',"],['uniform mat4 vp; uniform vec3 eye;','uniform mat4 vp; uniform vec3 eye;'],['in vec2 q; flat in vec4 k; out vec4 o;','in vec2 q; flat in vec4 k; out vec4 o; uniform vec3 lit;'],['o=vec4(k.rgb*a,a);','o=vec4(k.rgb*k.rgb*lit*a,a);'])+read('actors.js');

/* ---------- Combat effects and their sounds ---------- */
const fxAll = tool('fx'); let fx = cut(fxAll,'/* ---------- Data model: one default','/* ---------- GL helpers')+cut(fxAll,"const HDR = !!(gl.getExtension",'/* ---------- Fluid solver for smoke')+cut(fxAll,'const simKey = d =>','const simDB = ')+cut(fxAll,'function simUpload(key, src)','/* The texture for a simulation')+cut(fxAll,'/* ---------- Animation: every frame','/* ---------- Renderer ---------- */').replace(cut(fxAll,'/* Budget estimate: worst moment','/* ---------- Renderer ---------- */'),'')
  +cut(fxAll,'const fxProg = program(','const downProg = program(')+cut(fxAll,'const meshProg = program(','const sceneVao = ')+'const fxVao = gl.createVertexArray(), fxBuf = gl.createBuffer(); gl.bindVertexArray(fxVao); gl.bindBuffer(gl.ARRAY_BUFFER,fxBuf); [[3,0],[2,12],[4,20],[1,36]].forEach(([n,o],i) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i,n,gl.FLOAT,false,40,o); });\n'+cut(fxAll,'/* ---------- Sound engine','/* ---------- Files ---------- */');
fx = swap(fx,['float a=t.a*col.a; o=vec4(t.rgb*col.rgb*a,a*(1.-e)); }','float a=t.a*col.a; o=vec4(min(pow(t.rgb*col.rgb,vec3(2.2)),vec3(9.))*a,a*(1.-e)); }'],['float a=t.a*col.a; o=vec4(t.rgb*col.rgb*a,a); return; }','float a=t.a*col.a; o=vec4(min(pow(t.rgb*col.rgb,vec3(2.2)),vec3(9.))*a,a); return; }'],["live(); });\n","});\n"],[' thumbs.clear(); drawAll();','']);
const fxDraw = cut(fxAll,'  vn = 0; const draws = [], solids = [];','  gl.bindFramebuffer(gl.FRAMEBUFFER,tg.ms); gl.viewport(0,0,w,h); gl.enable(gl.DEPTH_TEST);')+'  const ls = amb.lights.slice(0,8); DEMO.back(); gl.enable(gl.DEPTH_TEST);\n'+cut(fxAll,'  const mu = meshProg.u, drawMesh = d =>','  gl.depthMask(true); gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST);').replace('+ui.day','.35');
fx += read('fx.js').replace('%%DRAW%%',() => fxDraw); const dust = cut(cut(fxAll,'id="sim-dust">','</script>'),'>').slice(1).trim();

/* ---------- The page ---------- */
const scope = (name, code) => `/* ===== ${name} ===== */\nconst ${name} = (() => {\n${code}\n})();\n`;
const page = (extra = {}) => { const f = n => { try { return fs.readFileSync(path.join(here,'bake',n)).toString('base64'); } catch { return ''; } }; let html = read('page.html'); const parts = { WATER:scope('Water',water), WORLD:scope('World',world), POST:scope('Post',post), ACTORS:scope('Actors',actors), FX:scope('Fx',fx), DUST:dust, DEMO:read('demo.js'), APP:read('app.js'), WATERBAKE:f('water.gz'), DUEL:f('duel.gz'), ...extra }; for (const k in parts) html = html.replace('%%'+k+'%%',() => parts[k]); return html; };
if (process.argv[1] === fileURLToPath(import.meta.url)) { fs.writeFileSync(path.join(here,'index.html'),page()); console.log('index.html',(fs.statSync(path.join(here,'index.html')).size/1e6).toFixed(2)+' MB'); }
export { page, here, swap };
