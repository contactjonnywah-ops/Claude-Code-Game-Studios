shader_type spatial;
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2DArray stuff : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 pal[9];
uniform vec3 light;
uniform vec3 dark;
uniform float puddles = 1.;
uniform float yard = 0.;       // 1: the valley with the lord's yard
const vec2 ROUND[7] = { vec2(-13, 32), vec2(13, 32), vec2(-13, -6), vec2(13, -6), vec2(32, 34), vec2(-36, -20), vec2(-32, 44) };
varying vec3 w;
varying vec4 mb;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz * 3.;
	mb = CUSTOM0;
	TANGENT = vec3(1, 0, 0);
	BINORMAL = vec3(0, 0, 1);
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.)).xyz);
	float turf = smoothstep(.35, .65, mb.w), steep = smoothstep(.80, .60, n.y);
	vec4 far = texture(noise, w.xz * .0041), mid = texture(noise, w.xz * .021 + w.y * .013), near = texture(noise, w.xz * .09);
	vec3 rock = mix(pal[3], pal[2], mid.r);
	vec3 c = rock * COLOR.g + pal[4] * .85 * COLOR.b + pal[5] * COLOR.a + pal[6] * mb.x + pal[7] * mb.y + pal[8] * mb.z;
	float t = COLOR.g + COLOR.b + COLOR.a + mb.x + mb.y + mb.z;
	c = t > .01 ? c / t : rock;
	c = mix(c, mix(dark, light, .15 + .7 * mid.r) * (.75 + .5 * near.g), turf);
	c *= .72 + .56 * far.g;
	c *= c;
	c *= mix(.62, .34, turf); // damp from the night; between the blades it is darkest
	// trodden earth lies in patches of soil and small stones; cliffs are rock, from the side
	vec2 u = steep > .5 ? (abs(n.x) > abs(n.z) ? w.zy : w.xy) / 5. : w.xz / 6.;
	float layer = steep > .5 ? 0. : (mid.g > .55 && turf < .5 ? 2. : 1.);
	vec4 s = texture(stuff, vec3(u, layer));
	float close = smoothstep(45., 12., length(VERTEX)); // from afar one would see the same picture over and over
	c *= mix(1., pow(max(s.r * 2., .02), 1.3) * 1.1, close);
	vec2 lean = (s.ba * 2. - 1.) * close;
	vec3 side = steep > .5 ? (abs(n.x) > abs(n.z) ? vec3(0, lean.y, lean.x) : vec3(lean, 0)) : vec3(lean.x, 0, lean.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(n + side * mix(1.1, .5, turf), 0.)).xyz);
	// the lord's yard: gravel, raked in lines, and in rings round the lanterns and the pines
	vec2 y = w.xz - vec2(-140., -78.);
	float raked = yard * smoothstep(53., 51., max(abs(y.x), abs(y.y))) * smoothstep(4.6, 5.4, abs(y.x));
	if (raked > 0.) {
		float a = y.y, e = 1e9;
		for (int i = 0; i < 7; i++) {
			float d = distance(y, ROUND[i]);
			if (d < e) { e = d; if (d < 7.6) a = d; }
		}
		float f = a * 4.6 + (texture(noise, w.xz * .05).r - .5) * 1.2, W = clamp(1.6 - fwidth(f) * .8, 0., 1.);
		float l = sin(f) * W * (1. - smoothstep(.35, .0, abs(e - 7.6)));
		c = mix(c, vec3(dot(c, vec3(.33))) * (1.5 + .85 * l), raked);
	}
	// damp hollows are darker and gleam; where it is flat, water stands in them
	float damp = (1. - turf) * (1. - steep) * smoothstep(.50, .66, far.a * .45 + mid.r * .55);
	ALBEDO = stock(c) * mix(1., .6, damp);
	float pool = (1. - turf) * smoothstep(.975, .992, n.y) * smoothstep(.535, .57, far.a * .45 + mid.r * .55 + (near.g - .5) * .06 - s.r * .03 - raked * (.02 + .10 * near.a)) * puddles; // gravel drains
	// water mirrors little from above and much from the side
	ALBEDO = mix(ALBEDO, vec3(.12 + .86 * pow(1. - clamp(dot(normalize((VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz), VIEW), 0., 1.), 2.2)), pool);
	METALLIC = pool;
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz), pool));
	ROUGHNESS = mix(mix(1. - s.g * .25, .38, damp), .05, pool);
	SPECULAR = mix(mix(.25, .5, damp), .7, pool);
	AO = UV.x;
	AO_LIGHT_AFFECT = .5;
}
