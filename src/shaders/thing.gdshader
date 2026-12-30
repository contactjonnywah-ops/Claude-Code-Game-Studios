shader_type spatial;
render_mode cull_disabled;
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2DArray stuff : filter_linear_mipmap_anisotropic, repeat_enable;
varying flat float kind;
varying float glow;

void vertex() {
	kind = CUSTOM0.x * 255.;
	glow = CUSTOM0.y;
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	vec3 c = COLOR.rgb * COLOR.rgb;
	ROUGHNESS = .95;
	SPECULAR = .25;
	if (kind < 12.) {
		int i = int(kind + .5);
		vec4 s = texture(stuff, vec3(UV, float(i)));
		c *= pow(max(s.r * 2., .02), i == 5 ? 1.2 : 1.6) * 1.12;
		vec2 lean = (s.ba * 2. - 1.) * (i == 5 ? .8 : 1.15);
		NORMAL = normalize(NORMAL + TANGENT * lean.x + BINORMAL * lean.y);
		ROUGHNESS = 1. - s.g * .5;
	}
	ALBEDO = stock(c);
	ALBEDO *= mix(.85, 2., smoothstep(.05, .30, ALBEDO.g)); // plaster, straw and paper catch the moon, wood does not
	EMISSION = stock(COLOR.rgb) * glow * 4.5;
}
