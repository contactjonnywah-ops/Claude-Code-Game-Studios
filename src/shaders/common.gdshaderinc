// Shared by everything in the picture. `chroma` 0 = chapter 1, black and white; 1 = the world in colour.
global uniform float chroma;
const vec3 STOCK = vec3(.34, .47, .19); // how the film sees colours

vec3 stock(vec3 c) { return mix(vec3(dot(c, STOCK)), c, chroma); }

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float grain2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f *= f * (3. - 2. * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
