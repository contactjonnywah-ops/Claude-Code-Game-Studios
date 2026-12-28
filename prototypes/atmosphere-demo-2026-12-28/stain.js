// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Blood on the ground: one picture of the valley floor, seen from above =================
   Red: how much blood lies there. Green: how thick. The ground, the grass and the rocks look themselves up in it. */
const PX = 2048, SPAN = 256, MOST = 4096; // shortcut: 8 dots to a stud and 256 studs across, a larger valley needs more than one picture
const tex = gl.createTexture(), fb = gl.createFramebuffer(), vao = gl.createVertexArray(), buf = gl.createBuffer(), data = new Float32Array(MOST*8); let n = 0, dirty = 0, wiped = true, now = 0; const mid = [0,0], later = [], pools = [];
gl.activeTexture(gl.TEXTURE8); gl.bindTexture(gl.TEXTURE_2D,tex); gl.texStorage2D(gl.TEXTURE_2D,8,gl.RG8,PX,PX); for (const [k,v] of [[gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR],[gl.TEXTURE_MAG_FILTER,gl.LINEAR],[gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE],[gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D,k,v);
gl.bindFramebuffer(gl.FRAMEBUFFER,fb); gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,tex,0); gl.bindFramebuffer(gl.FRAMEBUFFER,null);
gl.bindVertexArray(vao); gl.bindBuffer(gl.ARRAY_BUFFER,buf); gl.bufferData(gl.ARRAY_BUFFER,data.byteLength,gl.DYNAMIC_DRAW); for (const i of [0,1]) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i,4,gl.FLOAT,false,32,i*16); gl.vertexAttribDivisor(i,1); } gl.bindVertexArray(null);
/* The outline of a splash is the grey room's own */
const dab = World.program('blood on the ground',`layout(location=0) in vec4 a; layout(location=1) in vec4 b; uniform vec3 at; out vec2 q; flat out vec4 k; void main(){ q=vec2(gl_VertexID&1,gl_VertexID>>1)*2.-1.; vec2 T=vec2(cos(a.w),sin(a.w)), w=a.xy+T*q.x*a.z*b.x+vec2(-T.y,T.x)*q.y*a.z; k=vec4(b.y,0.,b.z,b.w); gl_Position=vec4((w-at.xy)/at.z,0,1); }`,
  `in vec2 q; flat in vec4 k; out vec4 o; void main(){ float r=length(q), a=atan(q.y,q.x), s=k.x*40., d; if(k.z<0.) d=(.75-r)*2.; else { float e=k.z>0.?.80+.07*sin(a*3.+s)+.05*sin(a*5.-s*1.7)+.02*sin(a*11.+s):.52+.09*sin(a*2.+s)+.06*sin(a*5.-s*2.)+.035*sin(a*9.+s*3.); d=(e-r)*3.; if(k.z<=0.) for(int i=0;i<7;i++){ float f=float(i)*2.4+s, R=.62+.32*fract(sin(f*12.9)*43758.5), z=.03+.07*fract(sin(f*78.2)*12543.1); d=max(d,(z-length(q-vec2(cos(f),sin(f))*R))*6.); } } float f=max(fwidth(d),.06); o=vec4(smoothstep(-f,f,d)*k.w,smoothstep(0.,1.2,d)*(k.z>0.?1.:.45)*k.w,0,1); }`);
/* One splash. x, z and size in studs; way: which way it flew; far: how long it is drawn out; pool: seconds it goes on spreading, below 0 a single drop */
function add(x, z, size, way = 0, far = 1, seed = Math.random(), pool = 0, much = 1) { if (n < MOST) { data.set([x,z,size,way,far,seed,pool,much],n*8); n++; } }
function spread(x, z, size, seed, T) { pools.push({ x, z, size, seed, T, t:0 }); }
/* Drops that are still in the air: they mark the ground when they come down */
const fall = (at, ...v) => later.push([at,v]);
function step(dt, clock) { if (clock !== undefined) now = clock; for (let i = later.length; i--;) if (later[i][0] <= now) { add(...later[i][1]); later[i] = later[later.length-1]; later.pop(); } for (let i = pools.length; i--;) { const p = pools[i]; p.t += dt; add(p.x,p.z,p.size*(.22+.78*(1-Math.exp(-p.t/p.T))),0,1,p.seed,p.T); if (p.t > p.T*4) pools.splice(i,1); } }
function wipe() { wiped = true; n = later.length = pools.length = 0; }
/* Brings the picture up to date. Called before anything else of the frame is drawn */
function draw() {
  if (n || wiped) { gl.bindFramebuffer(gl.FRAMEBUFFER,fb); gl.viewport(0,0,PX,PX); if (wiped) { gl.clearColor(0,0,0,0); gl.clear(gl.COLOR_BUFFER_BIT); wiped = false; } if (n) { gl.disable(gl.DEPTH_TEST); gl.disable(gl.CULL_FACE); gl.enable(gl.BLEND); gl.blendEquation(gl.MAX); gl.useProgram(dab.p); gl.uniform3f(dab.u.at,mid[0],mid[1],SPAN/2); gl.bindVertexArray(vao); gl.bindBuffer(gl.ARRAY_BUFFER,buf); gl.bufferSubData(gl.ARRAY_BUFFER,0,data,0,n*8); gl.drawArraysInstanced(gl.TRIANGLE_STRIP,0,4,n); gl.bindVertexArray(null); gl.blendEquation(gl.FUNC_ADD); gl.disable(gl.BLEND); } n = 0; dirty ||= 1; }
  if (dirty && dirty++ > 4) { dirty = 0; gl.activeTexture(gl.TEXTURE8); gl.bindTexture(gl.TEXTURE_2D,tex); gl.generateMipmap(gl.TEXTURE_2D); }
}
function bind(u) { if (!u.bloodT) return; gl.activeTexture(gl.TEXTURE8); gl.bindTexture(gl.TEXTURE_2D,tex); gl.uniform1i(u.bloodT,8); gl.uniform3f(u.bloodAt,mid[0],mid[1],SPAN); }
/* How much of the ground is red, for the test */
function red() { const p = new Uint8Array(PX*PX*4); gl.bindFramebuffer(gl.FRAMEBUFFER,fb); gl.readPixels(0,0,PX,PX,gl.RGBA,gl.UNSIGNED_BYTE,p); gl.bindFramebuffer(gl.FRAMEBUFFER,null); let c = 0; for (let i = 0; i < p.length; i += 4) if (p[i] > 100) c++; return c*(SPAN/PX)**2; }
/* Where and when a drop of the spray comes down: s is its twelve numbers, as the shader has them */
function lands(s, i) { const y = s[i+1], vy = s[i+5], d = s[i+8], foot = s[i+10], g = 10/d; let t = .15; for (let k = 0; k < 24; k++) { const e = Math.exp(-d*t), Y = y+(vy+g)*(1-e)/d-g*t-foot; if (Y < 0 && k) break; t += Math.max(.02,Math.min(.25,Y/Math.max(1,-((vy+g)*e-g)))); } if (t > 2.6) return null; const e = (1-Math.exp(-d*t))/d; return [s[i+3]+t,s[i]+s[i+4]*e,s[i+2]+s[i+6]*e,Math.atan2(s[i+6],s[i+4])]; }
return { add, spread, fall, step, wipe, draw, bind, lands, red, mid, SPAN, get waiting() { return later.length; } };
