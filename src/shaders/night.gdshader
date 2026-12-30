shader_type sky;
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 high = vec3(.012);
uniform vec3 horizon = vec3(.16);

void sky() {
	float h = max(EYEDIR.y, 0.);
	vec3 c = mix(horizon, high, pow(h, .52));
	vec2 u = EYEDIR.xz / (h + .18) * .12 + TIME * .0006;
	float n = texture(noise, u).r * .65 + texture(noise, u * 2.7).g * .35;
	c += horizon * smoothstep(.45, .85, n) * .55 * smoothstep(.0, .25, h);
	if (LIGHT0_ENABLED) {
		float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.);
		c += horizon * (pow(s, 6.) * .5 + pow(s, 90.) * 1.2);
		c = mix(c, vec3(1.6), smoothstep(.99925, .99945, s));
	}
	COLOR = stock(c);
}
