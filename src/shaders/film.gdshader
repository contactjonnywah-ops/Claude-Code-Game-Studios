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
			float l = dot(shine(textureLod(seen, q, 6.).rgb), STOCK) * .25;
			if (!(l >= 0. && l < 1e4)) continue; // a dot that is no number has spoilt this corner
			ev += log2(max(l, .002)) * w; all += w;
		}
		open = exp2(iris + .2 * death - ev / max(all, .1) * .72) * key;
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
		// a crisp print; but not round blood, where it would draw a white line
		c = shine(max(c + (c - round) * .25 * (1. - smoothstep(.10, .30, 1. - max(round.g, round.b) / max(round.r, 1e-4))), vec3(0.)));
		// everything else is grey: what red there is beyond that (and beyond the warm light of a fire) is blood. It is taken out
		// of the light first, so that half a dot of blood is half a dot of ground and never a bright grey
		float red = (1. - chroma) * max(0., c.r - 2.4 * max(c.g, c.b)); c.r -= red; float l = dot(c, STOCK);
		// light spreads in the film: very bright things wear a ring
		float near = linear > .5 ? dot(shine(textureLod(seen, e, 4.).rgb), STOCK) : .17 / open;
		float lift = mix(1., clamp(pow((open * near + .03) / .20, -.22), .75, 1.55), .8) * (1. + flash);
		float x = open * (l + (linear > .5 ? 4. * (spill(e, 2.) * .06 + spill(e, 3.5) * .10 + spill(e, 5.) * .16) : 0.));
		// lifted a little where all around is dark, as they did it in the lab
		x *= lift;
		float g = gamma + .15 * death, y = pow(x, g);
		y = clamp((y / (y + pow(.20, g)) - .05) * 1.13, 0., 1.);
		vec3 o = mix(vec3(y) * vec3(1., .992, .968), c * (y / max(l, 1e-4)), chroma);
		o += (hash2(floor(FRAGCOORD.xy / 1.5) + fract(TIME * 7.13) * 91.) - .5) * grain * (.35 + 2.6 * y * (1. - y));
		vec2 v = (e - .5) * vec2(1., .92);
		o *= 1. - (edge + .34 * death) * smoothstep(.16, .62, dot(v, v) * 1.55);
		// blood keeps its light and its shade; even in the dark a little of it is seen
		float b = pow(open * red * lift * 1.15, 1.15); b = b / (b + .30);
		o += vec3(.86, .030, .022) * (b * 1.05 + .10 * smoothstep(0., .02, open * red)) * (1. - (edge + .34 * death) * smoothstep(.16, .62, dot(v, v) * 1.55));
		o *= 1. - .85 * hurt * smoothstep(.05, .30, dot(v, v)); // pain: the edges of the world go dark
		if (stark > .5) {
			// the last blow: red, and nothing of the land but a shadow of it; black people; white blood
			vec3 m = shine(textureLod(seen, e, 0.).rgb); float all_ = max(m.b, 1e-3), x1 = open * dot(m, STOCK);
			float who = smoothstep(.30, .80, (m.b - m.g) / all_), blood = smoothstep(.25, .75, (m.g - max(m.r, m.b)) / max(m.g, 1e-3));
			o = vec3(.74, .022, .018) * mix(.66, 1.05, smoothstep(.0, .55, x1 / (x1 + .2)));
			o = mix(o, vec3(.34, .012, .010) * clamp(m.r / all_ * 1.8, 0., 1.), who);
			o = mix(o, vec3(.98, .96, .92) * mix(.72, 1., clamp(m.g / MARK, 0., 1.)), blood);
			o *= 1. - .42 * smoothstep(.18, .70, dot(v, v) * 1.55); o += (hash2(floor(FRAGCOORD.xy / 1.5) + fract(TIME * 7.13) * 91.) - .5) * grain * 1.2;
		}
		o = max(o, vec3(0.));
		COLOR = vec4(mix(o, pow(o, vec3(2.2)), linear * (1. - raw)), 1.);
	}
}
