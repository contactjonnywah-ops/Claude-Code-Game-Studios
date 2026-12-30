shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The cloth walls of a camp: five widths sewn together, a crest on them, and somebody has struck the crest out with a wet brush.
// UV: along the cloth and down it, both in heights of the cloth. UV2.x: 0 at a pole, 1 in the middle
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float hung = 1.;     // 0: it has fallen
uniform vec4 slits[32];      // where a blade went through, from and to, in metres along and down
uniform int many = 0;
varying vec3 w;
global uniform vec3 walker;
global uniform vec3 walker2;
global uniform float wind;

// how far the cloth stands out from its line
float out_(vec3 at, vec3 n, float free_) {
	float t = TIME * 1.7 - (at.x * .94 + at.z * .34) * .48;
	float o = wind * .22 * (.55 + .55 * sin(t) + .28 * sin(t * 2.7 + at.y * 1.5)) * free_;
	for (int k = 0; k < 2; k++) {
		vec3 d = at - (k == 0 ? walker : walker2);
		if (abs(d.y - .9) > 1.2) continue;
		float side = dot(d, n), near = smoothstep(.75, .15, length(d.xz - n.xz * side)); // whoever goes through takes it with him
		o += (side > 0. ? 1. : -1.) * max(0., .42 - abs(side)) * near * min(1., free_ * 3.);
	}
	return o * hung;
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz, n = normalize(MODEL_MATRIX[2].xyz), a = normalize(MODEL_MATRIX[0].xyz);
	float f = UV2.x, o = out_(at, n, f);
	float dx = (out_(at + a * .12, n, f) - o) / .12, dy = (out_(at - vec3(0., .12, 0.), n, f) - o) / .12;
	VERTEX.z += o;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	NORMAL = normalize(vec3(-dx, dy, 1.));
}

void fragment() {
	vec2 m = UV * 2.2;
	for (int k = 0; k < many; k++) {
		vec2 a = slits[k].xy, b = slits[k].zw - a, d = m - a - b * clamp(dot(m - a, b) / max(dot(b, b), 1e-6), 0., 1.);
		if (length(d) < .004 + .05 * pow(texture(noise, m * .5).r, 2.)) discard;
	}
	// between the lens and the hero it gives way, so that he is always seen
	vec3 e = walker + vec3(0., 1., 0.) - CAMERA_POSITION_WORLD, q = w - CAMERA_POSITION_WORLD;
	float u = dot(q, e) / max(dot(e, e), 1e-4);
	if (u < .97 && hash2(floor(FRAGCOORD.xy)) > smoothstep(.5, 1.3, length(q - e * u) / max(u, .3)) + .12) discard;
	vec2 t = UV, g = vec2((fract(t.x / 1.12) - .5) * 1.12, t.y - .42) * 1.25;
	float l = length(g), ink = smoothstep(.012, .0, abs(l - .225) - .026) + smoothstep(.012, .0, l - .20) * smoothstep(.012, .0, abs(abs(g.y) - .105 * step(.052, abs(g.y))) - .030);
	vec2 s = vec2(dot(g, vec2(.87, .5)), dot(g, vec2(-.5, .87)));
	float dry = texture(noise, vec2(s.x * .35, s.y * 3.1) + floor(t.x / 1.12) * .37).r;
	ink = max(ink * .8, smoothstep(.015, .0, abs(s.y + .03 * sin(s.x * 7.)) - .055 * smoothstep(.36, .20, abs(s.x))) * smoothstep(.30, .46, dry + .25 * smoothstep(.1, -.3, s.x)));
	vec3 c = mix(vec3(.80, .77, .68) * (.93 + .10 * texture(noise, t * 1.7).r) * (1. - .22 * smoothstep(.012, .0, abs(fract(t.y * 5. + .5) - .5) / 5.)), vec3(.13, .12, .12), clamp(ink, 0., 1.) * .62);
	c *= 1. - .25 * smoothstep(.86, 1., t.y + .1 * texture(noise, t * .6).g);
	ALBEDO = stock(c * c);
	ROUGHNESS = 1.;
	BACKLIGHT = ALBEDO * .8; // fires behind it shine through
}
