shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, specular_schlick_ggx;
// Blood in the air: threads that stretch and tear into beads, drops, and the fine mist round a jet.
// Each instance is thrown once and finds its own way; its matrix holds no turn but:
// x: metres a second at the start, y: when it was thrown, seconds it lasts, half its width, z: chance, kind, drag; and where it began
#include "res://src/shaders/common.gdshaderinc"
uniform float now = 0.;
const float FALLS = 9.8;
varying vec2 at;
varying flat vec3 own;   // chance, kind (0 drop, 1 thread, 2 mist), age 0…1
varying flat vec3 side;
varying flat vec3 along;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz;
	float t = now - MODEL_MATRIX[1].x, life = MODEL_MATRIX[1].y, wide = MODEL_MATRIX[1].z, drag = max(MODEL_MATRIX[2].z, .01);
	at = UV * 2. - 1.; own = vec3(MODEL_MATRIX[2].x, MODEL_MATRIX[2].y, clamp(t / max(life, .001), 0., 1.));
	if (t < 0. || t >= life) {
		VERTEX = vec3(0., 0., 10.); NORMAL = vec3(0., 0., 1.); side = vec3(1., 0., 0.); along = vec3(0., 1., 0.); // behind the lens
	} else {
		vec3 last = vec3(0., -FALLS / drag, 0.); float e = exp(-drag * t);
		vec3 q = (VIEW_MATRIX * vec4(p + last * t + (v - last) * (1. - e) / drag, 1.)).xyz, w = (VIEW_MATRIX * vec4((v - last) * e + last, 0.)).xyz;
		float fast = length(w); along = fast > .01 ? w / fast : vec3(0., 1., 0.); side = cross(q, along); side = length(side) > 1e-4 ? normalize(side) : vec3(1., 0., 0.);
		float k = own.y, grow = k > 1.5 ? 1. + 5. * own.z : k > .5 ? 1. - .35 * own.z : 1.;
		// a shutter that is open for a moment draws what is fast
		float high = k > 1.5 ? wide * grow * (1.2 + .05 * fast) : k > .5 ? wide * (2.5 + 5. * own.x) + fast * .020 : wide + fast * .007;
		VERTEX = q + along * at.y * high + side * at.x * wide * grow;
		NORMAL = normalize(-q);
	}
}

void fragment() {
	float seed = own.x * 97., k = own.y, age = own.z, a, thick; vec2 d;
	if (k > 1.5) {
		// mist
		float r = length(at); float torn = grain2(at * 2.1 + seed) * .6 + grain2(at * 5.3 + seed * 2.) * .4; a = smoothstep(1., .0, r + (torn - .5) * .9) * smoothstep(.25, .8, torn) * smoothstep(0., .06, age) * pow(1. - age, 1.5) * .34; d = at * .5; thick = .15;
	} else if (k > .5) {
		// two threads that wind round each other, torn the further they get
		a = 0.; thick = 0.; d = vec2(0.);
		for (int i = 0; i < 2; i++) {
			float s = seed + float(i) * 13.7, l = at.y * 2.2;
			float mid = (grain2(vec2(l * 1.1 + s, age * 2.)) - .5) * 1.1, w = (.10 + .42 * grain2(vec2(l * 2.6 + s * 1.7, age * 1.5))) * smoothstep(1., .55, abs(at.y)) * (i == 0 ? 1. : .6);
			w *= smoothstep(.0, .25, grain2(vec2(l * 3.4 + s * 2.3, s)) - (.10 + .55 * age));
			float x = (at.x - mid) / max(w, .001), f = max(fwidth(at.x) / max(w, .001), .02), b = 1. - smoothstep(1. - min(f, .9), 1. + f * .2, abs(x));
			b *= step(.012, w);
			if (b > a) { a = b; d = vec2(clamp(x, -1., 1.), 0.); thick = sqrt(max(0., 1. - x * x)) * min(1., w * 2.6); }
		}
	} else {
		// a drop: round in front, drawn out behind
		float y = at.y > .35 ? (at.y - .35) / .65 : (at.y - .35) / 1.35, w = at.y > .35 ? 1. : pow(max(0., 1. + y), .8); d = vec2(at.x / max(w, .05), y); float r = length(vec2(at.x / max(w, .05), max(y, 0.))), f = fwidth(r) + .02;
		a = (1. - smoothstep(1. - f, 1., r)) * step(-1., y); thick = sqrt(max(0., 1. - min(r, 1.)));
	}
	if (a < .01) discard;
	a *= smoothstep(1., .85, age);
	vec3 front = normalize(cross(side, along)); front *= sign(dot(front, VIEW) + 1e-5);
	float up = sqrt(max(.05, 1. - dot(d, d) * .9));
	NORMAL = normalize(side * d.x * .95 + along * d.y * .8 + front * up);
	// thin blood lets light through, thick blood is nearly black
	ALBEDO = mix(vec3(.40, .004, .006), vec3(.15, .001, .002), thick);
	ROUGHNESS = k > 1.5 ? 1. : .16; SPECULAR = k > 1.5 ? 0. : .5;
	BACKLIGHT = vec3(.22, .002, .003) * (1. - thick);
	if (stark > .5) { ALBEDO = vec3(0.); SPECULAR = 0.; BACKLIGHT = vec3(0.); EMISSION = vec3(0., MARK * mix(.78, 1., thick), 0.); }
	ALPHA = a;
}
