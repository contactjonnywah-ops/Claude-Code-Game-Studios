shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Bamboo: COLOR.rgb its own colour, COLOR.a 1 on a leaf, UV.x how far out on the leaf, UV.y how high its twig sits.
// INSTANCE_CUSTOM.x: how high it has been cut off
#include "res://src/shaders/common.gdshaderinc"
global uniform float wind;
uniform float from = -1.;    // the piece that came down: it begins here
varying float up;
varying flat float close;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz, p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	float cut = from < 0. ? INSTANCE_CUSTOM.x : 99.;
	if (UV.y > 0.) {
		if (UV.y > cut || UV.y < from) VERTEX = vec3(0., min(UV.y, cut), 0.);
	} else VERTEX.y = clamp(VERTEX.y, from, cut);
	p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	up = VERTEX.y;
	vec2 lean = (MODEL_MATRIX * vec4(0., clamp(CAMERA_POSITION_WORLD.y - at.y, 0., 7.), 0., 1.)).xz;
	close = smoothstep(.7, 1.7, distance(lean, CAMERA_POSITION_WORLD.xz));
	float gust = .5 + .5 * sin(TIME * .7 - dot(at.xz, vec2(.11, .05))), bend = from < 0. ? pow(clamp(up / 7., 0., 1.), 1.4) : 0.;
	p.xz += vec2(.94, .34) * wind * bend * (.10 + .32 * gust + .06 * sin(TIME * 2.1 + at.x * 3.));
	float f = TIME * 3.1 + dot(VERTEX, vec3(2.7, 1.3, 3.1)) + at.z;
	p += vec3(sin(f), sin(f * 1.31) * 1.4, cos(f * .83)) * UV.x * COLOR.a * wind * (.02 + .05 * gust);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.)).xyz;
}

void fragment() {
	if (close < 1. && hash2(floor(FRAGCOORD.xy)) > close) discard; // right before the lens it gives way
	vec3 c = COLOR.rgb * COLOR.rgb;
	if (COLOR.a < .5) {
		// a pale ring under every knot
		float k = fract(up * 2.6);
		c *= mix(1., 1.7, smoothstep(.86, .93, k)) * mix(1., .35, smoothstep(.955, .97, k)) * (.85 + .3 * hash2(vec2(floor(up * 2.6), 3.)));
	}
	ALBEDO = stock(c);
	ROUGHNESS = .8;
	BACKLIGHT = ALBEDO * .4 * COLOR.a;
}
