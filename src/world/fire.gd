class_name Fire
extends Node3D
## A fire on the ground: flames that always face the eye, sparks, and a light that is never still.

const FLAMES := 3

var left := 1.0            ## what is left of it, 1 to 0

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
	if size > 2.0: _smoke()
	_light.position.y = 1.0 * size; _light.omni_range = 9.0 * sqrt(size); _light.omni_attenuation = 1.3; _light.light_color = Color(1, .72, .45)
	_light.distance_fade_enabled = true; _light.distance_fade_begin = 50.0; add_child(_light)


## A whole house burning: what goes up from it is seen from far away
func _smoke() -> void:
	var p := GPUParticles3D.new(); var w := ParticleProcessMaterial.new(); w.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; w.emission_sphere_radius = 1.2; w.direction = Vector3(.3, 1, .1); w.spread = 9.0
	w.initial_velocity_min = 1.6; w.initial_velocity_max = 2.6; w.gravity = Vector3(.25, .1, .08); w.scale_min = .7; w.scale_max = 1.3; w.angle_min = -180.0; w.angle_max = 180.0
	var grow := Curve.new(); grow.max_value = 3.0; grow.add_point(Vector2(0, .5)); grow.add_point(Vector2(1, 3)); var size := CurveTexture.new(); size.curve = grow; w.scale_curve = size
	p.process_material = w; p.draw_pass_1 = Effects.puff(Color(.10, .10, .10, .34), 1.7); p.amount = 22; p.lifetime = 6.0; p.preprocess = 6.0; p.position.y = 1.6; p.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(20, 28, 20)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(p)


func _process(dt: float) -> void:
	_t += dt
	scale = Vector3.ONE * maxf(.05, left)
	_light.light_energy = Valley.LIGHT * _size * left * (1.25 + .22 * sin(_t * 11.0) + .18 * sin(_t * 17.3 + 1.0) + .15 * sin(_t * 5.1))
