// Shared by everything in the picture. `chroma` 0 = chapter 1, black and white; 1 = the world in colour.
global uniform float chroma;
// 1: a killing blow is shown as a print in three colours: red behind, people black, blood white. People and blood are then only
// marked, people in blue (with red for a thin edge), blood in green, and the film makes the print of it
global uniform float stark;
const float MARK = 1.5;
const vec3 STOCK = vec3(.34, .47, .19); // how the film sees colours

vec3 stock(vec3 c) { return mix(vec3(dot(c, STOCK)), c, chroma); }

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float grain2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f *= f * (3. - 2. * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// what hangs between the lens and the hero gives way, so that he is always seen
bool gives_way(vec3 at, vec3 eye, vec3 hero, float wide, vec2 px) {
	vec3 e = hero + vec3(0., 1., 0.) - eye, q = at - eye;
	float u = dot(q, e) / max(dot(e, e), 1e-4);
	return u < .97 && hash2(floor(px)) > smoothstep(.5, 1.3, length(q - e * u) / max(u, .3) / wide) + .12;
}
