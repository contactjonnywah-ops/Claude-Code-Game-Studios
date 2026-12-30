shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
// A man and everything he carries. `moves` holds every position of every part: a row is a moment,
// three points are one part. Two moments of one movement are blended, and that with another movement.
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2D moves : filter_nearest, repeat_disable;
uniform sampler2DArray stuff : filter_linear_mipmap, repeat_enable;
uniform vec3 now = vec3(0.);   // first row, second row, how far between
uniform vec3 was = vec3(0.);   // the movement he comes from
uniform float fresh = 1.;      // 1: only the new one
uniform vec3 robe = vec3(.36, .355, .34);
uniform vec3 pants = vec3(.24, .235, .24);
uniform vec3 trim = vec3(.15, .14, .16);
uniform vec3 hair = vec3(.17, .13, .12);
uniform vec3 scarf = vec3(.47, .45, .42);
uniform bool loose = false;    // he falls by his own weight: his parts come from `live` instead
uniform vec4 live[96];
uniform bool lost = false;     // his hat has come off and lies at `hat`
uniform vec4 hat[3];
uniform float seed = 9.;
uniform float soak = 0.;       // blood from his own wound
uniform float gore = 0.;       // blood of others, thrown over him
uniform int hidden = -1;       // a carried part that is put away
uniform float bare = 0.;       // 1: no straw on his head
uniform float rim = .16;       // a thin line of light keeps him off the dark
const vec3 J[18] = { vec3(0), vec3(0), vec3(0, .71, .02), vec3(.19, .46, 0), vec3(-.19, .46, 0), vec3(.422, .286, 0), vec3(-.422, .286, 0), vec3(.10, -.03, 0), vec3(-.10, -.03, 0), vec3(.128, -.459, .012), vec3(-.128, -.459, .012), vec3(.422, .286, 0), vec3(-.422, .286, 0), vec3(.638, .124, 0), vec3(-.638, .124, 0), vec3(.150, -.888, 0), vec3(-.150, -.888, 0), vec3(0) };
varying vec3 B;
varying flat vec4 own;  // colour of a carried thing, or part in .w
varying flat float mat;
varying float deep;

vec4 cell(int part, int k, float row) { return texelFetch(moves, ivec2(part * 3 + k, int(row + .5)), 0); }
mat4 part_at(int q) {
	mat4 m = mat4(1.);
	if (loose) {
		for (int k = 0; k < 3; k++) m[k] = live[q * 3 + k];
		return m;
	}
	for (int k = 0; k < 3; k++) {
		m[k] = mix(cell(q, k, now.x), cell(q, k, now.y), now.z);
		if (fresh < 1.) m[k] = mix(mix(cell(q, k, was.x), cell(q, k, was.y), was.z), m[k], fresh);
	}
	return m;
}

void vertex() {
	B = VERTEX;
	mat = UV.x;
	mat4 M = mat4(vec4(0), vec4(0), vec4(0), vec4(0));
	vec4 s = CUSTOM1 / max(dot(CUSTOM1, vec4(1)), 1e-4);
	for (int i = 0; i < 4; i++) {
		if (s[i] <= 0.) continue;
		int q = int(CUSTOM0[i] * 255. + .5);
		mat4 m = part_at(q);
		if (q < 18) for (int k = 0; k < 3; k++) m[k].w -= dot(m[k].xyz, J[q]);
		M += m * s[i];
	}
	// straw, edge and cord; sandals are straw too
	if (lost && int(CUSTOM0[0] * 255. + .5) == 2 && (abs(mat - 4.) < .5 || abs(mat - 11.) < .5)) for (int k = 0; k < 3; k++) { M[k] = hat[k]; M[k].w -= dot(hat[k].xyz, J[2]); }
	if (int(CUSTOM0[0] * 255. + .5) == hidden || bare > .5 && abs(mat - 4.) < .5) M = mat4(vec4(0, 0, 0, 0), vec4(0, 0, 0, 1.), vec4(0), vec4(0));
	vec4 at = vec4(VERTEX, 1.);
	VERTEX = (at * M).xyz;
	NORMAL = normalize((vec4(NORMAL, 0.) * M).xyz);
	if (mat > 99.) {
		own = COLOR;
		deep = 1.;
	} else {
		own = vec4(0, 0, 0, UV.y);
		deep = COLOR.r;
		if (COLOR.g > 0.) {
			mat4 lag = part_at(17);
			VERTEX += vec3(lag[0].z, lag[1].z, lag[2].z) * COLOR.g;
		}
	}
}

void fragment() {
	int k = int(mat + .5);
	vec3 n = NORMAL, c = vec3(.1);
	float gloss = 0., layer = 7., wide = .058, bump = 1., x = abs(B.x);
	float age = grain2(B.xy * vec2(9., 7.) + seed * 5. + B.z * 6.);
	if (k > 99) {
		c = own.rgb;
		float hi = max(c.r, max(c.g, c.b)), gray = (hi - min(c.r, min(c.g, c.b))) / max(hi, .02);
		// a blade is steel, all else is wood, cord or straw
		if (gray < .16 && hi > .42) gloss = .8;
		layer = -1.;
	} else if (k == 0) {
		c = robe * (.80 + .34 * age);
		if (B.z > 0. && x < .13 && B.y > .19 && x < .227 * (B.y - .20)) c = vec3(.62, .435, .34) * .8;
	} else if (k == 1) {
		c = (seed > 8.5 && B.y > -.075 && (x > .05 || B.z < 0.) ? robe : pants) * (.82 + .30 * age);
		c = mix(c, vec3(.36, .29, .21), .55 * smoothstep(.20, .0, B.y + .86) * step(B.y, -.5));
	} else if (k == 2 || k == 12) {
		c = vec3(.60, .42, .33);
		// nobody in this story shows a face: under the straw and over the cloth there is only darkness
		if (k == 12 || own.w > .5 && B.y > .56) { c = vec3(.013); layer = -1.; }
	} else if (k == 3 || k == 14) {
		float a = atan(B.x, B.z - .01);
		c = hair * (.5 + .72 * grain2(vec2(a * 46., B.y * 5.)));
		layer = -1.; gloss = .15;
	} else if (k == 4) {
		c = vec3(.70, .57, .33); layer = 11.; wide = .17; bump = 1.5;
	} else if (k == 5) {
		float f = fract((B.y < -.38 ? B.y + (B.x - sign(B.x) * .14) * .38 : B.y + x) * 21.);
		c = vec3(.74, .69, .58) * (.70 + .30 * f) * (.82 + .25 * age); wide = .075;
	} else if (k == 6) c = trim * 1.1;
	else if (k == 7) { c = vec3(.125, .115, .13) * (.6 + .8 * step(.2, fract(B.y * 19.))); gloss = .5; layer = 10.; wide = .21; }
	else if (k == 8) c = vec3(.42, .03, .036);
	else if (k == 9) { c = vec3(.78, .62, .30); gloss = .8; layer = -1.; }
	else if (k == 10) c = scarf * (.80 + .32 * age);
	else if (k == 11) { c = vec3(.34, .27, .19); layer = -1.; }
	else { c = vec3(.17, .16, .18); gloss = .4; layer = -1.; }
	if (!FRONT_FACING) c *= .45;
	if (layer >= 0.) {
		vec3 px = dFdx(B), py = dFdy(B), a = abs(cross(px, py));
		vec2 u = (a.z >= a.x && a.z >= a.y ? B.xy : a.x > a.y ? B.zy : B.xz) / wide;
		vec4 s = texture(stuff, vec3(u, layer));
		float near = smoothstep(9., 3., -VERTEX.z);
		c *= mix(1., pow(max(s.r * 2., .02), .8) * 1.05, near);
		n = normalize(n + (vec3(s.ba * 2. - 1., 0.)) * near * .55 * bump);
	}
	c *= c;
	c = stock(c);
	float red = 0.;
	if (k < 99 && own.w < .5 && soak > .02) {
		float d = length((B - vec3(0., .30, 0.)) * vec3(1., .75, .6));
		red = smoothstep(.02, -.02, d + grain2(B.xy * 26. + B.z * 17.) * .10 - .06 - .24 * soak);
	}
	if (gore > .03) {
		float s = grain2(B.xy * 34. + B.z * 21.) * .65 + grain2(B.xy * 95. + B.z * 60.) * .35, front = smoothstep(-.10, .08, B.z);
		red = max(red, smoothstep(.80 - .30 * gore * front, .84 - .30 * gore * front, s));
	}
	ALBEDO = mix(c, vec3(.19, .002, .004), red * .92);
	NORMAL = n;
	METALLIC = gloss > .7 ? .7 : 0.;
	ROUGHNESS = mix(.92, .28, max(gloss, red * .6));
	SPECULAR = .35;
	AO = smoothstep(.0, .75, deep);
	AO_LIGHT_AFFECT = .6;
	float edge = pow(1. - clamp(dot(n, VIEW), 0., 1.), 3.);
	EMISSION = (c * 2.2 + .03) * edge * rim * mix(.2, 1., deep) * (.5 + .5 * n.y);
}
