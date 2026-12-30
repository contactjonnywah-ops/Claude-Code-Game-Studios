shader_type canvas_item;
// The film the story is printed on: a light meter, light that spreads, contrast, grain, a dark edge, only blood in colour
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2D seen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float key = .05;      // the world is lit four times too brightly (Valley.LIGHT); this takes it back
uniform float iris = .78;
uniform float gamma = 1.42;
uniform float grain = .035;
uniform float edge = .26;
uniform float bars = 0.;      // share of the height that is black, above and below
uniform float death = 0.;     // 1: a killing blow is shown
uniform float hurt = 0.;
uniform float flash = 0.;
uniform float raw = 0.;       // 1: leave screen values in the picture, for a test that saves it without a screen
uniform float linear = 0.;    // 1: the picture comes and goes as light, not as screen values (desktops and consoles)

vec3 shine(vec3 c) { return mix(pow(max(c, vec3(0.)), vec3(2.2)), max(c, vec3(0.)), linear); }
float spill(vec2 u, float lod) { return clamp(dot(shine(textureLod(seen, u, lod).rgb), STOCK) * .25 - .55, 0., 1.5); }

varying flat float open;
void vertex() {
	// how bright the whole picture is, measured once for each picture: the middle counts most
	// shortcut: phones get a fixed exposure and no glow, their renderer damages the blurred copies of the picture; try again with a newer Godot
	open = .7;
	if (linear > .5) {
		float ev = 0., all = 0.;
		for (int j = 0; j < 3; j++) for (int i = 0; i < 5; i++) {
			vec2 q = (vec2(float(i), float(j)) + .5) / vec2(5., 3.);
			float w = 1. - .8 * length(q - .5);
			ev += log2(max(dot(shine(textureLod(seen, q, 6.).rgb), STOCK) * .25, .002)) * w; all += w;
		}
		open = exp2(iris + .2 * death - ev / all * .72) * key;
	}
}

void fragment() {
	vec2 e = SCREEN_UV;
	if (e.y < bars || e.y > 1. - bars) {
		COLOR = vec4(0., 0., 0., 1.);
	} else {
		vec3 c = textureLod(seen, e, 0.).rgb;
		vec2 px = SCREEN_PIXEL_SIZE;
		vec3 round = (textureLod(seen, e + vec2(px.x, 0), 0.).rgb + textureLod(seen, e - vec2(px.x, 0), 0.).rgb + textureLod(seen, e + vec2(0, px.y), 0.).rgb + textureLod(seen, e - vec2(0, px.y), 0.).rgb) * .25;
		c = shine(max(c + (c - round) * .25, vec3(0.))); // a crisp print
		float l = dot(c, STOCK), red = (1. - chroma) * smoothstep(.62, .85, 1. - max(c.g, c.b) / max(c.r, 1e-4)) * smoothstep(.004, .02, c.r);
		// light spreads in the film: very bright things wear a ring
		float near = linear > .5 ? dot(shine(textureLod(seen, e, 4.).rgb), STOCK) : .17 / open;
		float x = open * (l + (linear > .5 ? 4. * (spill(e, 2.) * .06 + spill(e, 3.5) * .10 + spill(e, 5.) * .16) : 0.));
		// lifted a little where all around is dark, as they did it in the lab
		x *= mix(1., clamp(pow((open * near + .03) / .20, -.22), .75, 1.55), .8) * (1. + flash);
		float g = gamma + .15 * death, y = pow(x, g);
		y = clamp((y / (y + pow(.20, g)) - .05) * 1.13, 0., 1.);
		vec3 o = mix(vec3(y) * vec3(1., .992, .968), c * (y / max(l, 1e-4)), chroma);
		o += (hash2(floor(FRAGCOORD.xy / 1.5) + fract(TIME * 7.13) * 91.) - .5) * grain * (.35 + 2.6 * y * (1. - y));
		vec2 v = (e - .5) * vec2(1., .92);
		o *= 1. - (edge + .34 * death) * smoothstep(.16, .62, dot(v, v) * 1.55);
		o = mix(o, vec3(.80, .045, .03) * (.42 + smoothstep(0., .75, y)), red);
		o *= 1. - .85 * hurt * smoothstep(.05, .30, dot(v, v)); // pain: the edges of the world go dark
		o = max(o, vec3(0.));
		COLOR = vec4(mix(o, pow(o, vec3(2.2)), linear * (1. - raw)), 1.);
	}
}
