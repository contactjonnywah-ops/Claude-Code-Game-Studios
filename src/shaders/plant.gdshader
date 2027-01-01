shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, world_vertex_coords;
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float height = 1.;
uniform float low = 1.;      // 1: grass and bushes bend from the root; 0: trees sway
uniform float reach = 40.;   // past this it is gone
uniform float thin = 12.;    // up to here every leaf is drawn
uniform float least = .4;    // the share of leaves that is left far away; those grow to fill the gaps
uniform float stone = 0.;
uniform float shade = 1.;
global uniform vec3 walker;  // who walks through it
global uniform vec3 walker2;
global uniform float wind;
global uniform float clearing; // how wide the leaves open before him
varying vec4 leaf;
varying float gust;
varying vec3 spot;

vec2 parted(vec3 at, vec3 who) {
	vec2 d = at.xz - who.xz;
	float l = length(d);
	return d / max(l, .01) * smoothstep(.75, .1, l) * step(abs(at.y - who.y), 1.5);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float far = distance(at, CAMERA_POSITION_WORLD), D = clamp(thin / max(far, .01), least, 1.);
	float s = (COLOR.a < .002 ? 1. : smoothstep(COLOR.a, COLOR.a + .1, D * 1.1)) * (1. + CUSTOM0.w * (1. / D - 1.));
	vec3 foot = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.)).xyz, p = foot + (VERTEX - foot) * s;
	gust = 0.; // a stone has none, and what is never written may be no number: one such dot blinds the film
	if (stone < .5) {
		vec2 q = at.xz * .0174 - vec2(TIME * .055, TIME * .02);
		gust = smoothstep(.3, .8, textureLod(noise, q, 0.).r * .72 + textureLod(noise, q * 3.1 + .4, 0.).a * .28);
	}
	if (low > .5 && stone < .5) {
		float w = COLOR.g * (.35 + .65 * COLOR.g);
		vec2 o = vec2(.94, .34) * wind * (gust * .95 + .1 + .13 * sin(TIME * 4. + at.x * 5. + at.z * 7. + INSTANCE_CUSTOM.x * 6.) * (.4 + gust)) * height * w * .7;
		o += (parted(at, walker) + parted(at, walker2)) * height * w * 1.3;
		float l = min(length(o) / max(height, .01), .96);
		o *= min(1., .96 * height / max(length(o), .001));
		p.xz += o;
		p.y = at.y + (p.y - at.y) * sqrt(1. - l * l);
		// it lies low close to the camera, so that he is not hidden
		p = mix(at, p, smoothstep(reach, reach * .85, far) * smoothstep(1., 4.5, distance(at + vec3(0, .5, 0), CAMERA_POSITION_WORLD)));
	} else if (stone < .5) {
		p.xz += vec2(.94, .34) * wind * COLOR.g * (gust * 2.2 + sin(TIME * 1.1 + at.x) * .5) * height * .05;
		float f = TIME * 2.6 + dot(VERTEX - at, vec3(5., 7., 3.3)) + at.x;
		p += vec3(sin(f), sin(f * 1.31 + 1.), cos(f * .83)) * COLOR.b * wind * (.02 + .05 * gust);
	}
	VERTEX = p;
	// a few corners lean nowhere: in the world's own measure that makes the shadow there no number, and one such dot blinds the film
	NORMAL = dot(NORMAL, NORMAL) > 1e-6 ? normalize(NORMAL) : vec3(0., 1., 0.);
	leaf = vec4(COLOR.rgb, INSTANCE_CUSTOM.x); spot = p;
}

void fragment() {
	if (low < .5 && stone < .5 && !IN_SHADOW_PASS && gives_way(spot, CAMERA_POSITION_WORLD, walker, clearing, FRAGCOORD.xy)) discard;
	vec4 c = texture(tex, UV);
	// sprays of leaves keep only their lightness: the other numbers are how they lean
	bool spray = stone < .5 && low < .5 && UV.y < .5;
	vec3 col = spray ? vec3(c.r) * vec3(.80, .60, .36) : c.rgb;
	if (stone < .5) {
		// not ALPHA_SCISSOR_THRESHOLD: the specialised mobile shader of 4.7.2 turns those surfaces black
		if (c.a < .42) discard;
		// leaves are lit as one soft crown, not each for itself
		NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0, 1, 0, 0)).xyz), low > .5 ? .65 : .25));
	}
	col *= col;
	// at night leaves and grass are nearly black, and men stand out before them
	if (stone < .5) { col *= .38; if (low > .5) col /= 1. + 5. * dot(col, vec3(.33)); }
	ALBEDO = stock(col) * (.7 + .6 * leaf.w) * mix(.35, 1., leaf.r) * shade * (1. + gust * .25 * leaf.g);
	ROUGHNESS = 1.;
	BACKLIGHT = stone < .5 ? ALBEDO * .5 : vec3(0.);
}
