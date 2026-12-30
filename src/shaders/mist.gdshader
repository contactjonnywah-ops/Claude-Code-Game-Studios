shader_type fog;
// Mist that lies on the ground in banks. The men near the camera stand clear, the wood behind them sinks away
uniform sampler2D land : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float cells = 340.;
uniform float step_ = .5;
uniform float thick = .02;   // for each metre
uniform float low = 1.5;     // metres up to which it is dense
global uniform float wind;

void fog() {
	vec3 w = WORLD_POSITION;
	float h = w.y - textureLod(land, (w.xz / step_ + cells * .5 + .5) / cells, 0.).r;
	vec2 q = w.xz * .0315 - vec2(TIME * .0036, TIME * .0014) * (1. + wind * 3.);
	float body = textureLod(noise, q, 0.).r * .65 + textureLod(noise, q * 2.7, 0.).a * .35;
	DENSITY = thick * (.10 + 1.9 * smoothstep(.34, .74, body)) * exp(-max(h, 0.) / low) * smoothstep(-2., 0., h) * (.12 + .88 * smoothstep(1.3, 14., distance(w, OBJECT_POSITION)));
	ALBEDO = vec3(1.);
}
