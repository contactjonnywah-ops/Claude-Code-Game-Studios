shader_type canvas_item;
// The film the story is printed on: contrast, grain, a dark edge, only blood in colour
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2D seen : hint_screen_texture, filter_linear, repeat_disable;
uniform float key = .38;
uniform float gamma = 1.28;
uniform float grain = .05;
uniform float edge = .55;
uniform float hurt = 0.;
uniform float flash = 0.;
uniform float night = 2.;     // how deep the shadows of the desktop print are
uniform float raw = 0.;      // 1: leave screen values in the picture, for a test that saves it without a screen
uniform float linear = 0.;   // 1: the picture comes and goes as light, not as screen values (desktops and consoles)

void fragment() {
	vec3 c = texture(seen, SCREEN_UV).rgb;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 round = (texture(seen, SCREEN_UV + vec2(px.x, 0)).rgb + texture(seen, SCREEN_UV - vec2(px.x, 0)).rgb + texture(seen, SCREEN_UV + vec2(0, px.y)).rgb + texture(seen, SCREEN_UV - vec2(0, px.y)).rgb) * .25;
	c = max(c + (c - round) * .35, vec3(0.)); // a crisp print
	c = mix(pow(c, vec3(2.2)), c, linear);
	float l = dot(c, STOCK), red = (1. - chroma) * smoothstep(.62, .85, 1. - max(c.g, c.b) / max(c.r, 1e-4)) * smoothstep(.004, .02, c.r);
	float y = pow(l * key * (1. + flash), gamma);
	y = y / (y + pow(.20, gamma));
	vec3 o = mix(vec3(y) * vec3(1., .992, .968), c * (y / max(l, 1e-4)), chroma);
	float g = hash2(floor(FRAGCOORD.xy / 1.5) + fract(TIME * 7.13) * 91.) - .5;
	o += g * grain * (.35 + 2.6 * y * (1. - y));
	vec2 v = (SCREEN_UV - .5) * vec2(1., .92);
	o *= 1. - edge * smoothstep(.16, .62, dot(v, v) * 1.55);
	o = mix(o, vec3(.50, .022, .016) * (.30 + 1.1 * smoothstep(0., .6, c.r)), red);
	o *= 1. - .85 * hurt * smoothstep(.05, .30, dot(v, v)); // pain: the edges of the world go dark
	o = pow(max(o, vec3(0.)), vec3(mix(1., night, linear)));
	COLOR = vec4(mix(o, pow(o, vec3(2.2)), linear * (1. - raw)), 1.);
}
