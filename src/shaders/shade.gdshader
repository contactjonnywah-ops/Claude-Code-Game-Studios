shader_type spatial;
render_mode cull_disabled, unshaded, world_vertex_coords;
// Only the shadow of a tree, a bush or a rock. Nobody sees the plant itself, so it does without most of what
// plant.gdshader does: no gusts, fewer leaves, and those are solid and smaller instead of see-through cards.
// Solid is the point: a card that is mostly holes has to be looked up dot by dot, and a wood has many of them
// one behind another. That was a third of the time for a whole picture.
uniform float height = 1.;
uniform float low = 1.;
uniform float stone = 0.;
uniform float least = .45;   // the share of leaves
uniform float solid = .38;   // and how large each is, as a share of its card
global uniform float wind;
global uniform vec3 moon;      // towards it
const float OFF = .22;       // leaves cast their shadow from this share of the height further down, so that the crown keeps its light

void vertex() {
	if (COLOR.a >= .002) {
		vec3 foot = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.)).xyz;
		VERTEX = foot + (VERTEX - foot) * step(COLOR.a, least) * (1. + CUSTOM0.w * (1. / least - 1.)) * mix(solid, 1., stone);
		if (stone < .5) VERTEX -= moon * height * length(MODEL_MATRIX[1].xyz) * OFF;
	}
	if (low < .5 && stone < .5) VERTEX.xz += vec2(.94, .34) * wind * COLOR.g * (.6 + sin(TIME * 1.1 + MODEL_MATRIX[3].x) * .5) * height * .05;
}
