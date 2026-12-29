uniform sampler2DArray stuffA,stuffB; uniform float stuffP;
/* one look at a surface: x how light (1 is its own colour), y how it shines, zw which way it leans */
vec4 stuffAt(float i,vec2 u){ vec4 a=texture(stuffA,vec3(u,i)), b=texture(stuffB,vec3(u,i)); return vec4(a.r*2.,a.g,(stuffP>.5?b.ba:b.rg)*2.-1.); }
/* laid on from three sides, for whatever has no seams of its own. k: how much of each side. n is bent in place */
vec2 stuffTri(float i,vec3 p,vec3 k,float bump,inout vec3 n){ vec2 r=vec2(0); vec3 d=vec3(0); if(k.y>.04){ vec4 s=stuffAt(i,p.xz); r+=s.xy*k.y; d+=vec3(s.z,0.,s.w)*k.y; } if(k.x>.04){ vec4 s=stuffAt(i,p.zy); r+=s.xy*k.x; d+=vec3(0.,s.w,s.z)*k.x; } if(k.z>.04){ vec4 s=stuffAt(i,p.xy); r+=s.xy*k.z; d+=vec3(s.z,s.w,0.)*k.z; } r/=dot(k,step(vec3(.04),k)); n=normalize(n+(d-n*dot(n,d))*bump); return r; }
/* laid on along two given directions */
vec2 stuffUV(float i,vec2 u,vec3 t,vec3 b,float bump,inout vec3 n){ vec4 s=stuffAt(i,u); n=normalize(n+(t*s.z+b*s.w)*bump); return s.xy; }
