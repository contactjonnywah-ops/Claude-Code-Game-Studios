// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Flames =================
   Tongues of fire with an edge, that part from each other and go out at the tip. They stand in the picture's depth, so the lens and the mist treat them like anything else. Studs, sea at 0. */
const prog = World.program('flames',`uniform mat4 vp; uniform vec3 at,right; uniform vec4 k; out vec2 q; void main(){ vec2 c=vec2(gl_VertexID&1,gl_VertexID>>1); q=vec2(c.x*2.-1.,c.y); gl_Position=vp*vec4(at+right*q.x*k.x+vec3(0,c.y*k.y,0),1); }`,
  `in vec2 q; uniform vec4 k; uniform float t9,solid; out vec4 o; float h9(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); } float n9(vec2 p){ vec2 i=floor(p),f=fract(p); f*=f*(3.-2.*f); return mix(mix(h9(i),h9(i+vec2(1,0)),f.x),mix(h9(i+vec2(0,1)),h9(i+vec2(1,1)),f.x),f.y); } float f9(vec2 p){ return n9(p)*.55+n9(p*2.03+7.)*.29+n9(p*4.1+3.)*.16; }
  void main(){ float y=q.y, t=t9+k.z; vec2 p=vec2(q.x,y); p.x+=(f9(vec2(k.z,y*1.6-t*1.25))-.5)*1.1*y+(f9(vec2(k.z+9.,y*4.-t*2.6))-.5)*.35*y;
   float big=f9(vec2(p.x*1.9+k.z*3.,y*1.5-t*1.7)), small=f9(vec2(p.x*5.5+k.z,y*2.8-t*3.1)), w=.78*pow(max(1.-y,0.),.75)*(.55+.45*smoothstep(0.,.14,y));
   float f=1.0-abs(p.x)/max(w,.01)*.90-y*.95+(big-.5)*(1.1+3.4*y)+(small-.5)*(.5+1.5*y), top=smoothstep(.98,.62,y+(big-.5)*.5), foot=smoothstep(0.,.10,y+.05-p.x*p.x*.12);
   float a=smoothstep(.0,.42,f)*top*foot; if(solid>.5){ if(a<.6) discard; o=vec4(0); return; } if(a<.01) discard;
   float heat=clamp((f*.85-.25*y+(small-.5)*.9)*foot,0.,1.4); vec3 c=mix(vec3(.80,.17,.02),vec3(1.,.74,.34),smoothstep(.05,.9,heat))*(.16+1.5*heat*heat)*k.w; o=vec4(c*a,a*(.35+.35*min(heat,1.))); }`);
const vao = gl.createVertexArray(), MOST = 14;
/* fires: { at: the foot of the flame, s: how big, seed }, near ones only. Three sheets each, one behind the other */
function draw(vp, eye, right, fires, clock) {
  const on = fires.map(f => ({ ...f, d:Math.hypot(f.at[0]-eye[0],f.at[2]-eye[2]) })).filter(f => f.d < 420).sort((a,b) => a.d-b.d).slice(0,MOST).reverse(); if (!on.length) return; const u = prog.u, back = [right[2],0,-right[0]];
  gl.useProgram(prog.p); gl.uniformMatrix4fv(u.vp,false,vp); gl.uniform3fv(u.right,right); gl.uniform1f(u.t9,clock%997); gl.bindVertexArray(vao); gl.enable(gl.BLEND); gl.blendFuncSeparate(gl.ONE,gl.ONE_MINUS_SRC_ALPHA,gl.ZERO,gl.ONE); gl.disable(gl.CULL_FACE);
  for (const solid of [0,1]) { gl.uniform1f(u.solid,solid); gl.depthMask(!!solid); if (solid) gl.colorMask(false,false,false,false); for (const f of on) for (let i = f.d > 150 ? 1 : 0; i < (f.d > 150 ? 2 : 3); i++) { const o = (i-1)*.75*f.s; gl.uniform3f(u.at,f.at[0]+back[0]*o+right[0]*(i-1)*f.s*.9,f.at[1],f.at[2]+back[2]*o+right[2]*(i-1)*f.s*.9); gl.uniform4f(u.k,f.s*(i === 1 ? 3.3 : 2.4),f.s*(i === 1 ? 9.6 : 6.4),f.seed*7.3%50+i*13.7,i === 1 ? 1 : .75); gl.drawArrays(gl.TRIANGLE_STRIP,0,4); } }
  gl.colorMask(true,true,true,true); gl.depthMask(true); gl.disable(gl.BLEND); gl.bindVertexArray(null);
}
return { draw };
