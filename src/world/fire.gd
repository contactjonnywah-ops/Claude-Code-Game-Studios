class_name Fire
extends Node3D
## A fire on the ground: flames that always face the eye, sparks, and a light that is never still.

const FLAMES := 3

var _light := OmniLight3D.new()
var _size := 1.0
var _t := 0.0


## `size`: about how many times as big as a camp fire
func _init(size := 1.0) -> void:
	_size = size; _t = randf() * 9.0
	var shader: Shader = load("res://src/shaders/flame.gdshader")
	for k in FLAMES:
		var q := QuadMesh.new(); q.size = Vector2(.9, 1.35) * size * (1.0 - .18 * k); q.center_offset = Vector3(0, q.size.y * .46, 0)
		var m := ShaderMaterial.new(); m.shader = shader; m.set_shader_parameter("seed", k * 3.7 + _t)
		var i := MeshInstance3D.new(); i.mesh = q; i.material_override = m; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.position = Vector3(sin(k * 2.1), 0, cos(k * 2.1)) * .16 * size; add_child(i)
	var p := GPUParticles3D.new(); var w := ParticleProcessMaterial.new(); var s := QuadMesh.new(); var hot := StandardMaterial3D.new()
	w.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; w.emission_sphere_radius = .3 * size; w.direction = Vector3.UP; w.spread = 18.0
	w.initial_velocity_min = .8; w.initial_velocity_max = 2.4; w.gravity = Vector3(.35, .5, 0); w.turbulence_enabled = true; w.turbulence_noise_strength = 1.2
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hot.albedo_color = Color(4, 3.4, 2.6); hot.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	s.size = Vector2.ONE * .018; s.material = hot; p.process_material = w; p.draw_pass_1 = s; p.amount = 22; p.lifetime = 2.2; p.position.y = .4 * size; add_child(p)
	_light.position.y = 1.0 * size; _light.omni_range = 9.0 * sqrt(size); _light.omni_attenuation = 1.3; _light.light_color = Color(1, .72, .45)
	_light.distance_fade_enabled = true; _light.distance_fade_begin = 50.0; add_child(_light)


func _process(dt: float) -> void:
	_t += dt
	_light.light_energy = Valley.LIGHT * _size * (1.25 + .22 * sin(_t * 11.0) + .18 * sin(_t * 17.3 + 1.0) + .15 * sin(_t * 5.1))
