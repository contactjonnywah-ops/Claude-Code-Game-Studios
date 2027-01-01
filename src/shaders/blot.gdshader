shader_type spatial;
render_mode blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, skip_vertex_transform, specular_schlick_ggx;
// Blood on the ground: what fell there, thrown forward the way it came, and the pools that spread under the fallen.
// It lies on whatever is drawn there at ground height (read from the depth of the picture, for the land is drawn in coarser
// pieces than it is walked on), is thicker in the middle, wet at first, and dries dark from the edge.
// INSTANCE_CUSTOM: chance, when it fell, 1 for a pool, seconds until the pool is full
#include "res://src/shaders/common.gdshaderinc"
uniform float now = 0.;
uniform sampler2D ground : filter_nearest, repeat_disable; // height of the land, as people walk on it
uniform float every = .5;  // metres from one height to the next
uniform sampler2D deep_of : hint_depth_texture, filter_nearest, repeat_disable;
const float ROOM = 1.5;    // the sheet is this much larger than the blood, for what lies above or below it
varying flat vec2 mid;     // where it fell
varying flat vec4 into;    // from metres there to places on the blot
varying flat vec4 own;
varying vec3 T;
varying vec3 L;

float high(vec2 p) {
	ivec2 n = textureSize(ground, 0); vec2 u = clamp(p / every + vec2(n) * .5, vec2(0.), vec2(n) - 1.001); ivec2 i = ivec2(u); vec2 f = u - vec2(i);
	return mix(mix(texelFetch(ground, i, 0).r, texelFetch(ground, i + ivec2(1, 0), 0).r, f.x), mix(texelFetch(ground, i + ivec2(0, 1), 0).r, texelFetch(ground, i + ivec2(1, 1), 0).r, f.x), f.y);
}

void vertex() {
	own = INSTANCE_CUSTOM; mid = MODEL_MATRIX[3].xz;
	vec2 X = MODEL_MATRIX[0].xz, Z = MODEL_MATRIX[2].xz; into = 2. * vec4(X / max(dot(X, X), 1e-6), Z / max(dot(Z, Z), 1e-6));
	vec3 w = (MODEL_MATRIX * vec4(VERTEX * vec3(ROOM, 1., ROOM), 1.)).xyz;
	if (w.y > -40.) w.y = high(w.xz) + .012;
	float e = .12; vec3 n = normalize(vec3(high(w.xz - vec2(e, 0.)) - high(w.xz + vec2(e, 0.)), 2. * e, high(w.xz - vec2(0., e)) - high(w.xz + vec2(0., e))));
	VERTEX = (VIEW_MATRIX * vec4(w, 1.)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.)).xyz);
	T = normalize((VIEW_MATRIX * vec4(MODEL_MATRIX[0].xyz, 0.)).xyz); L = normalize((VIEW_MATRIX * vec4(MODEL_MATRIX[2].xyz, 0.)).xyz);
}

// how thick it lies at a place, below zero: not there
float lies(vec2 p, float s, float full) {
	float r = length(p), a = atan(p.y, p.x), h;
	if (own.z > .5) {
		// a pool runs out in tongues, slowly
		vec2 q = p * 2.1 + s; float e = (grain2(q) - .5) * .52 + (grain2(q * 2.7 + 9.) - .5) * .22 + (grain2(q * 7.) - .5) * .06;
		h = full * .80 - r + e * full;
	} else {
		// it came along +y: a round foot, thin splashes ahead of it, and small drops further on
		vec2 q = vec2(p.x, p.y + .28); r = length(q); a = atan(q.x, q.y); float ahead = .5 + .5 * cos(a);
		// its edge is uneven like spilt water; only ahead a few thin tongues run out
		vec2 u = q / max(r, .001); float soft = (grain2(u * 1.3 + s) - .5) * .20 + (grain2(u * 3.1 + s + 7.) - .5) * .09 + (grain2(q * 16. + s) - .5) * .045;
		float tongue = smoothstep(.62, .95, grain2(u * 5.5 + s * 2.)) * ahead * ahead * ahead * .34;
		h = .25 + soft + tongue - r;
		for (int i = 0; i < 9; i++) {
			float f = float(i), b = (hash2(vec2(f, s)) - .5) * 1.5, far = .36 + .80 * hash2(vec2(s, f + 3.)), big = .010 + .060 * pow(hash2(vec2(f + 7., s)), 3.);
			vec2 c = vec2(sin(b), cos(b)) * far, g = q - c; vec2 o = vec2(sin(b), cos(b)); g = vec2(dot(g, vec2(o.y, -o.x)), dot(g, o) * .55);
			h = max(h, (big - length(g)) * 1.2);
		}
		h *= 1.6;
	}
	return h;
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2. - 1., texture(deep_of, SCREEN_UV).r, 1.); v.xyz /= v.w;
	vec3 there = (INV_VIEW_MATRIX * vec4(v.xyz, 1.)).xyz; vec2 w = there.xz, at = vec2(dot(w - mid, into.xy), dot(w - mid, into.zw));
	// only the ground and what is as low as it: not the legs of whoever stands in it
	float off = there.y - high(w); off = max(off * 2.4, -off); if (max(abs(at.x), abs(at.y)) > 1.2 || off > .16) discard;
	LIGHT_VERTEX = v.xyz;
	float s = own.x * 91., t = now - own.y, full = own.z > .5 ? 1. - exp(-3. * clamp(t / max(own.w, .1), 0., 2.)) : 1., e = .02;
	float h = lies(at, s, full), f = min(fwidth(h), .08) + .004;
	float a = smoothstep(-f * .5, f + .012, h) * smoothstep(.16, .09, off);
	if (a < .01) discard;
	// the skin of the liquid bends up at its edge and is level inside
	float earth = grain2(w * 38.) * .6 + grain2(w * 90.) * .4; // the grit it lies on
	float deep = smoothstep(0., .24, h + (earth - .5) * .12), slope = exp(-max(h, 0.) * 22.);
	vec2 g = vec2(lies(at + vec2(e, 0.), s, full) - h, lies(at + vec2(0., e), s, full) - h) / e;
	g = length(g) > .001 ? g / max(length(g), 1.) : vec2(0.);
	float dry = smoothstep(20., 150., t) * (own.z > .5 ? .5 : 1.);
	vec2 bump = -g * slope * .9 + (vec2(grain2(at * 9. + s), grain2(at * 9. + s + 40.)) - .5) * .10 * (1. - deep * .7);
	NORMAL = normalize(NORMAL + T * bump.x + L * bump.y);
	ALBEDO = mix(vec3(.17, .003, .004), mix(vec3(.060, .0006, .0009), vec3(.022, .0002, .0004), smoothstep(.15, .7, h)), deep) * mix(1., .55, dry) * (.75 + .5 * earth);
	// where it is thin the earth has drunk it, and shows through
	ALPHA = a * mix(.50 + .35 * earth, .97, smoothstep(.0, .7, deep));
	ROUGHNESS = mix(mix(.50, .20, deep), .8, dry); SPECULAR = .30;
	if (stark > .5) { ALBEDO = vec3(0.); SPECULAR = 0.; EMISSION = vec3(0., MARK * mix(.80, 1., deep), 0.); ALPHA = a; }
}

// The moon glints on it, small and never white: a white shine at the edge looks like a border round the blood
void light() {
	float on = max(dot(NORMAL, LIGHT), 0.) * ATTENUATION, glint = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.), mix(220., 12., ROUGHNESS));
	DIFFUSE_LIGHT += LIGHT_COLOR * on / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * vec3(.060, .012, .010) * glint * on * (1. - ROUGHNESS);
}
