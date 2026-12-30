shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
uniform float seed = 0.;

void vertex() { // it stands upright and turns to the eye
	vec3 up = vec3(0., 1., 0.), side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.), vec4(up, 0.), vec4(cross(side, up), 0.), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x * 2. - 1., 1. - UV.y);
	float t = TIME * 1.9 + seed;
	float n = grain2(vec2(p.x * 2.6 + seed, p.y * 2.4 - t * 1.6)) * .6 + grain2(vec2(p.x * 6., p.y * 5. - t * 3.1) + seed) * .4;
	float x = abs(p.x + (n - .5) * p.y * .9);
	float body = 1. - smoothstep(.0, .62 * (1. - p.y) + .05, x + p.y * .25 * n);
	body *= smoothstep(1., .35, p.y + n * .45) * smoothstep(0., .06, p.y);
	vec3 c = mix(vec3(1.2, .30, .05), vec3(2.6, 2.0, 1.1), smoothstep(.25, .85, body));
	ALBEDO = stock(c) * body * 1.9;
}
