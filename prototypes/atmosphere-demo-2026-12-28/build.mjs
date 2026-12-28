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
const lamps = `uniform sampler2D bloodT; uniform vec3 bloodAt; vec2 bloodOn(vec2 p){ vec2 q=(p-bloodAt.xy)/bloodAt.z+.5; vec2 b=texture(bloodT,q).rg; return any(greaterThan(abs(q-.5),vec2(.495)))?vec2(0):b; }
uniform vec4 lamp[4]; uniform vec3 lampc[4]; vec3 lamps(vec3 w,vec3 n){ vec3 s=vec3(0); for(int i=0;i<4;i++){ vec3 d=lamp[i].xyz-w; float l=length(d), f=max(0.,1.-l/max(lamp[i].w,.01)); s+=lampc[i]*f*f*(.3+.7*max(0.,dot(n,d/max(l,.01)))); } return s; }\n`;
const common = waterCommon.replaceAll('${HALF-60}','196').replaceAll('${HALF-3}','253').replaceAll('${SIZE}','512').replace('(22.-p.y)',`(22.-p.y+${LIFT}.)`);
if (common.includes('${')) throw new Error('The water shaders hold a number this build does not know');
world = swapCut(world,'const COMMON = `','/* Two shadow maps:','const COMMON = `uniform float plain;\n'+common+blow+lamps+'`;\n');
world = swap(world,["const waterProg = program('water'","const waterProg = 0 && program('water'"],["const skyProg = program('sky'","const skyProg = 0 && program('sky'"],
  // blood soaks the ground and runs down the blades
  ['vec3 q=paint(c*mix(.36,1.06,ao*ao),n,v,shade(w+g*.5),0.,mid.a);','vec2 bl=bloodOn(w.xz)*smoothstep(.35,.65,g.y); if(bl.x>.01) bl.x=smoothstep(.30,.64,bl.x+(texture(noise,w.xz*.61).r-.5)*.5+(texture(noise,w.xz*2.3).r-.5)*.3); c=mix(c,mix(vec3(.21,.002,.008),vec3(.09,.001,.005),bl.y),bl.x*.96); vec3 q=paint(c*mix(.36,1.06,ao*ao),n,v,shade(w+g*.5),0.,mid.a); if(bl.x>.02) q+=bl.x*(.3+bl.y)*(sunc*pow(max(dot(n,normalize(v+sun)),0.),70.)*.5+sky(reflect(-v,n))*.10*pow(1.-max(dot(n,v),0.),2.));'],
  ['float s=shade(w+n*.35);','if(turf){ vec2 bl=bloodOn(w.xz); float coat=bl.x*smoothstep(.30,.62,texture(noise,w.xz*.83+w.y*.21).r+bl.y*.35+x.x*.12); q=mix(q,mix(vec3(.24,.002,.009),vec3(.11,.001,.005),bl.y*.8),coat*.95); } float s=shade(w+n*.35);'],
  ['solids.push(','DEMO.trees.push([x,z,0,stone ? 0 : t.d.height*plant.height*s]); solids.push('],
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

/* ---------- The fight itself, live: the grey room without its room, its drawing and its sounds ---------- */
let fight = cut(room,'const CONFIG = {','/* ---------- Sound: made here')+cut(room,'let drawing = false; const put','const mul = (a,b)')+cut(room,'/* ---------- What lies over the picture','/* ---------- Tuning ---------- */')+cut(room,'const tidy = () =>','/* ---------- Go ---------- */');
fight = fight.replaceAll('</script>','').replaceAll('<script>',''); fight = swap(fight,[" try { const s = JSON.parse(localStorage.getItem('grey-room-8') || '{}'); for (const g of Object.values(CONFIG)) for (const k in g) if (Number.isFinite(s[k])) tune[k] = Math.min(g[k][3],Math.max(g[k][2],s[k])); } catch {}",'']);
fight = swapCut(fight,'const SOLID = [];','/* ---------- Input:',"const RINGS = [], DRAFT = { x:1e9, z:0, r:1, top:0 }, RINGSIZE = 1, HOME = [0,0,-2], REACH = 30;\n");
fight = swapCut(fight,'const fits = (p,n,t,size,far) =>','function bleed(dt)',''); fight = swapCut(fight,'function drawRoom() {','for (const b of bits)','/*').replace(/\/\*for \(const b of bits\).*\n/,'\n');
{ const a = find(fight,'function camera(dt'), b = find(fight,'const tall = () =>'); fight = fight.slice(0,a)+fight.slice(a,b).replace(/\bnear\(/g,'sight(')+fight.slice(b); }
if (!fight.includes('P.p[0] > 58')) throw new Error('The grey room has changed'); fight = fight.replaceAll(' && P.p[0] > 58','');
fight = swap(fight,['soft:6, floor:2','soft:6, floor:0'],['START = [0,0,27]','START = [0,0,17]'],['GANG = [0,1,2,3,4,4,4].map','GANG = [0,0,0,0,0,0,0].map'],["{ at:[-4,0,8], cuts:['over','over','side'], tells:'Slow cuts from above. Good for learning to turn a blade aside' }","{ at:[0,0,-2], cuts:['over','side','twin','over','thrust'], tells:'Three of them. One comes at a time' }"],
  ['POSTS.forEach((_,k) => { const w = GANG.filter(f => f.post === k);','0 && POSTS.forEach((_,k) => { const w = GANG.filter(f => f.post === k);'],['P.p[2]-POSTS[f.post].at[2]) < 12.5','P.p[2]-POSTS[f.post].at[2]) < 45'],
  ["if (E.st === 'dead') { if (E.t > 14)","if (E.st === 'gone') return; if (E.st === 'dead') { if (0)"],['&& P.p[1] < 9 && P.p[1] > .5;','&& P.p[1] < 9;'],['E.p = add(E.p,E.v,dt); const c = sub(E.p,HOME)','E.p = inside(add(E.p,E.v,dt)); const c = sub(E.p,HOME)'],['wardenPose(E.stop > 0',"if (E.st !== 'gone') wardenPose(E.stop > 0"],
  ["if (P.p[0] > 55) { reborn([64,2.2,-4],PI/2); wake(); } else { reborn([0,.1,19],PI); gang(); } cam.yaw = P.yaw; say('Once more.',2);",'again();'],["near(add(P.p,UP,.4),2.2).d > 1.3 && took('jump')","0 && took('jump')"],['if (chest.d < .62 &&','if (0 && chest.d < .62 &&'],["P.st === 'air' ? 'Glide' : 'Jump'","'Jump'"],
  ["P.hp > 0 && P.p[0] > 60 && E.hp > 0","P.hp > 0 && E.hp > 0 && E.st !== 'gone'"],["if (P.p[1] > 15) return `Jump off, then ${J} again to glide`; if (P.p[2] < -12 && P.p[0] < 26) return 'Push against any wall to climb it';",''],['return P.p[2] > 24 && clock < 14 ?',"return round === 1 && stage === 'men' && clock-began < 12 ?"],
  ["sound(W.blunt ? 'bash' : 'cut',combo.n,good)","sound(W.blunt ? 'bash' : m.shape === 'stab' ? 'stab' : 'cut',good ? 1 : .7)"],["sound('cut',2,true); sound('swing2');","sound('pull');"],["cutd,.1,true); sound('sever'); }","cutd,.1,true); sound('thud',.6); }"],['const typing = e => /^(INPUT|BUTTON)$/.test(e.target.tagName) && !document.getElementById(\'panel\').hidden;','const typing = () => !awake;'],
  ["[['Climb to the flag',goals.climb,1],['Glide through the rings',goals.rings,3],['Turn blades aside',goals.turn,3],['Beat the three together',goals.gang,1],['Beat the Captain',goals.warden,1]]",'[]'],["addEventListener('contextmenu',e => e.preventDefault());","addEventListener('contextmenu',e => awake && e.preventDefault());"],['function pad(dt) { let g; if (padOff) return;','function pad(dt) { let g; if (padOff || !awake) return;']);
{ const play = read('play.js'), first = cut(play,'const SIZE = 3','\n'); fight = first+'\n'+fight+play.replace(first,''); } // what the fight draws on must be there before it starts

/* ---------- Combat effects and their sounds ---------- */
const fxAll = tool('fx'); let fx = cut(fxAll,'/* ---------- Data model: one default','/* ---------- GL helpers')+cut(fxAll,"const HDR = !!(gl.getExtension",'/* ---------- Fluid solver for smoke')+cut(fxAll,'const simKey = d =>','const simDB = ')+cut(fxAll,'function simUpload(key, src)','/* The texture for a simulation')+cut(fxAll,'/* ---------- Animation: every frame','/* ---------- Renderer ---------- */').replace(cut(fxAll,'/* Budget estimate: worst moment','/* ---------- Renderer ---------- */'),'')
  +cut(fxAll,'const fxProg = program(','const downProg = program(')+cut(fxAll,'const meshProg = program(','const sceneVao = ')+'const fxVao = gl.createVertexArray(), fxBuf = gl.createBuffer(); gl.bindVertexArray(fxVao); gl.bindBuffer(gl.ARRAY_BUFFER,fxBuf); [[3,0],[2,12],[4,20],[1,36]].forEach(([n,o],i) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i,n,gl.FLOAT,false,40,o); });\n'+cut(fxAll,'/* ---------- Sound engine','/* ---------- Files ---------- */');
fx = swap(fx,['float a=t.a*col.a; o=vec4(t.rgb*col.rgb*a,a*(1.-e)); }','float a=t.a*col.a; o=vec4(min(pow(t.rgb*col.rgb,vec3(2.2)),vec3(9.))*a,a*(1.-e)); }'],['float a=t.a*col.a; o=vec4(t.rgb*col.rgb*a,a); return; }','float a=t.a*col.a; o=vec4(min(pow(t.rgb*col.rgb,vec3(2.2)),vec3(9.))*a,a); return; }'],["live(); });\n","});\n"],[' thumbs.clear(); drawAll();','']);
const fxDraw = cut(fxAll,'  vn = 0; const draws = [], solids = [];','  gl.bindFramebuffer(gl.FRAMEBUFFER,tg.ms); gl.viewport(0,0,w,h); gl.enable(gl.DEPTH_TEST);')+'  const ls = amb.lights.slice(0,8); DEMO.back(); gl.enable(gl.DEPTH_TEST);\n'+cut(fxAll,'  const mu = meshProg.u, drawMesh = d =>','  gl.depthMask(true); gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST);').replace('+ui.day','.35');
fx += read('fx.js').replace('%%DRAW%%',() => fxDraw); const dust = cut(cut(fxAll,'id="sim-dust">','</script>'),'>').slice(1).trim();

/* ---------- The page ---------- */
const scope = (name, code) => `/* ===== ${name} ===== */\nconst ${name} = (() => {\n${code}\n})();\n`;
const page = (extra = {}) => { const f = n => { try { return fs.readFileSync(path.join(here,'bake',n)).toString('base64'); } catch { return ''; } }; let html = read('page.html'); const parts = { WATER:scope('Water',water), WORLD:scope('World',world), POST:scope('Post',post), ACTORS:scope('Stain',read('stain.js'))+scope('Actors',actors)+scope('Steel',read('sound.js'))+scope('Fight',fight), FX:scope('Fx',fx), DUST:dust, DEMO:read('demo.js'), APP:read('app.js'), WATERBAKE:f('water.gz'), DUEL:f('duel.gz'), ...extra }; for (const k in parts) html = html.replace('%%'+k+'%%',() => parts[k]); return html; };
if (process.argv[1] === fileURLToPath(import.meta.url)) { fs.writeFileSync(path.join(here,'index.html'),page()); console.log('index.html',(fs.statSync(path.join(here,'index.html')).size/1e6).toFixed(2)+' MB'); }
export { page, here, swap };
