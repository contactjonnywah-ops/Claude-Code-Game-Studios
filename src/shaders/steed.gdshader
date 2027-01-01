shader_type spatial;
render_mode cull_disabled;
#include "res://src/shaders/common.gdshaderinc"
// The horse: straw, leather and cord, with the pictures of its model
uniform sampler2D skin_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_rough : filter_linear_mipmap_anisotropic;
uniform float light = 1.;

void fragment() {
	vec3 c = texture(skin_color, UV).rgb;
	ALBEDO = stock(c) * light;
	NORMAL_MAP = texture(skin_normal, UV).rgb;
	ROUGHNESS = max(texture(skin_rough, UV).g, .7);
	SPECULAR = .25;
	if (stark > .5) { ALBEDO = vec3(0.); SPECULAR = 0.; EMISSION = MARK * vec3(.55 * pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.), 0., 1.); }
}
