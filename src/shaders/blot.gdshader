shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Blood on the ground: a soft-edged blot, still wet at first. One mesh, many blots.
#include "res://src/shaders/common.gdshaderinc"
varying vec2 at;
varying flat float seed;

void vertex() { at = UV * 2. - 1.; seed = INSTANCE_CUSTOM.x * 91.; }

void fragment() {
	float a = atan(at.y, at.x), r = length(at);
	float rim = .52 + .30 * (grain2(vec2(a * 1.6 + 9., seed)) - .5) + .32 * (grain2(vec2(a * 5. + 30., seed + 7.)) - .5);
	float drops = smoothstep(.74, .80, grain2(at * 7. + seed)) * step(r, .97);
	float k = max(smoothstep(rim, rim - .12, r), drops);
	if (k < .5) discard;
	ALBEDO = vec3(.17, .001, .003);
	ROUGHNESS = .25;
	SPECULAR = .5;
}
