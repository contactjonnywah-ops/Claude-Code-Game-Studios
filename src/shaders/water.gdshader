shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// River, pool and sea. COLOR.r is depth over 1.5 m, COLOR.g foam, CUSTOM0 which way and how fast it runs.
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
global uniform float wind;
varying vec2 run;
varying vec3 at;

void vertex() {
	run = CUSTOM0.xy;
	at = VERTEX;
	VERTEX.y += (sin(at.x * .7 + TIME * 1.1) + sin(at.z * .9 - TIME * 1.4)) * .012 * (.5 + wind);
}

float high(vec2 u, float t) {
	vec2 w = run * .5;
	return texture(noise, u * .11 - w * t * .11).r * .6 + texture(noise, u * .31 - w * t * .31 + vec2(TIME * .013)).g * .4;
}

void fragment() {
	// two copies, each starting anew while the other is seen, so that the flow never tears the picture
	float a = fract(TIME * .4), b = fract(TIME * .4 + .5), k = abs(a * 2. - 1.);
	vec2 u = at.xz, e = vec2(.06, 0.);
	float h = mix(high(u, a * 2.5), high(u, b * 2.5), k), hx = mix(high(u + e.xy, a * 2.5), high(u + e.xy, b * 2.5), k), hz = mix(high(u + e.yx, a * 2.5), high(u + e.yx, b * 2.5), k);
	float speed = length(run), steep = 1. - smoothstep(.75, .97, normalize(cross(dFdy(at), dFdx(at))).y);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3((h - hx) * (4. + speed * 2.), 1., (h - hz) * (4. + speed * 2.))), 0.)).xyz);
	float foam = clamp(COLOR.g * .8 + smoothstep(1.6, 4.5, speed) * .55 + steep * .9, 0., 1.);
	foam *= smoothstep(.36, .62, h + foam * .22);
	foam = max(foam, (1. - smoothstep(.0, .09, COLOR.r)) * smoothstep(.42, .55, h) * .5);
	ALBEDO = stock(mix(vec3(.010, .016, .022), vec3(.55, .60, .64), foam));
	ROUGHNESS = mix(.06, .8, foam);
	METALLIC = 0.;
	SPECULAR = .7;
	ALPHA = clamp(smoothstep(0., .22, COLOR.r) * .55 + .42 + foam, 0., 1.);
}
