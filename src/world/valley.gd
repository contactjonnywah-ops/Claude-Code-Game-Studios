class_name Valley
extends Node3D
## One of the two valleys at night: land, water, houses, plants, moon and lamps, and where one can stand.

enum Kind { FREE, ROCK, WATER, THING }

const DIR := "res://assets/common/"
const LIGHT := 4.0   ## everything is lit this much too brightly and the film takes it back: dark tones keep their steps
const CELL := 12.0
## metres: seen up to, fine shape up to; share of leaves that is left from there on (the files for far away hold no more)
const RANGE := {
	"meadow": [22.0, 5.0, .45], "tall": [38.0, 6.0, .45], "fringe": [18.0, 5.0, .45], "mushroom": [12.0, 6.0, .45], "fern": [26.0, 7.0, .45],
	"bush": [70.0, 11.0, .45], "boulder": [200.0, 18.0, .45], "oak": [200.0, 15.0, .56], "birch": [200.0, 15.0, .56], "pine": [200.0, 15.0, .62],
}

## what each sky does: mist begins and ends (metres), light of the moon, wind, what falls
const SKIES := {
	"Night": [9.0, 95.0, 1.0, .6, ""], "Mist night": [3.0, 48.0, .8, .25, ""], "Wind night": [10.0, 110.0, 1.05, 1.5, ""],
	"Clouds night": [6.0, 80.0, .7, .9, ""], "Snow night": [4.0, 60.0, .9, .5, "snow"], "Storm night": [4.0, 62.0, .6, 1.7, "rain"],
}

var land := 0
var _dir := ""
var _n := 0
var _step := .5
var _height: PackedFloat32Array
var _wall: PackedFloat32Array
var _kind: PackedByteArray
var _cells: Array[Dictionary] = []
var _next := 0
var _detail := 1.0
var _paints: Array[Array] = []
var _moon := DirectionalLight3D.new()
var _air := Environment.new()
var _lamps: Array[OmniLight3D] = []
var _whens: Array[Array] = []
var _fires: Array[Dictionary] = []
var _sky: Array = SKIES["Night"]
var _falls := GPUParticles3D.new()


func _init(n := 0) -> void:
	land = n; _dir = "res://assets/valley%d/" % n


func _ready() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_dir + "valley.json"))
	_n = int(info.grid[0]); _step = info.grid[1]
	_height = (load(_dir + "height.res") as Texture2D).get_image().get_data().to_float32_array()
	_wall = (load(_dir + "wall.res") as Texture2D).get_image().get_data().to_float32_array()
	_kind = (load(_dir + "kind.res") as Texture2D).get_image().get_data()
	_ground(info)
	_plants()
	_light(info)
	quality()


## Sets out what stands there in this part of the story, which fires burn, and the weather
func part(k: int, sky: String, fires: Array) -> void:
	for w in _whens: w[0].visible = w[1] == "" or (w[1] as String)[k] == "1"
	for f in _fires: f.node.queue_free()
	_fires.clear()
	for q: Dictionary in fires:
		if (q.when as String)[k] != "1": continue
		var at := Vector3(q.at[0], 0, q.at[1]); at.y = height(at.x, at.z)
		var f := Fire.new(clampf(q.size, .5, 2.5)); f.position = at; add_child(f); _fires.append({ node = f, at = at })
	weather(sky)


func weather(sky: String) -> void:
	_sky = SKIES.get(sky, SKIES["Night"])
	_air.fog_depth_begin = _sky[0]; _air.fog_depth_end = _sky[1]; _moon.light_energy = .62 * LIGHT * _sky[2]
	RenderingServer.global_shader_parameter_set("wind", _sky[3])
	_falls.emitting = _sky[4] != ""; _falls.visible = _falls.emitting
	if not _falls.emitting: return
	var rain: bool = _sky[4] == "rain"; var p := _falls.process_material as ParticleProcessMaterial
	p.direction = Vector3(.25, -1, .1) if rain else Vector3(.5, -1, .3); p.spread = 2.0 if rain else 25.0
	p.initial_velocity_min = 15.0 if rain else .9; p.initial_velocity_max = 18.0 if rain else 1.6
	_falls.lifetime = .8 if rain else 7.0; _falls.amount = 2600 if rain else 1500
	(_falls.draw_pass_1 as QuadMesh).size = Vector2(.007, .5) if rain else Vector2(.022, .022)
	(_falls.draw_pass_1.surface_get_material(0) as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if rain else BaseMaterial3D.BILLBOARD_PARTICLES
	_falls.restart()


func _grid(a: PackedFloat32Array, x: float, z: float) -> float:
	var u := clampf(x / _step + _n * .5, 0, _n - 1.001); var v := clampf(z / _step + _n * .5, 0, _n - 1.001)
	var i := int(u); var j := int(v); var f := u - i; var g := v - j; var k := j * _n + i
	return lerpf(lerpf(a[k], a[k + 1], f), lerpf(a[k + _n], a[k + _n + 1], f), g)


## Height of the ground
func height(x: float, z: float) -> float:
	return _grid(_height, x, z)


## Metres to the nearest wall; below zero inside one
func wall(x: float, z: float) -> float:
	return _grid(_wall, x, z)


## What is there: free ground, rock to climb, water, or a thing in the way
func kind(x: float, z: float) -> Kind:
	var i := clampi(roundi(x / _step + _n * .5), 0, _n - 1); var j := clampi(roundi(z / _step + _n * .5), 0, _n - 1)
	return _kind[j * _n + i] as Kind


## Which way is up, and how steep: the slope in metres for each metre
func slope(x: float, z: float) -> Vector2:
	return Vector2(height(x + .5, z) - height(x - .5, z), height(x, z + .5) - height(x, z - .5))


## The nearest place where one can stand
func inside(at: Vector3, room := .5) -> Vector3:
	for r in 60:
		for a in maxi(1, r * 5):
			var p := at + Vector3(sin(a * TAU / maxi(1, r * 5)), 0, cos(a * TAU / maxi(1, r * 5))) * r * .4
			if wall(p.x, p.z) > room: p.y = height(p.x, p.z); return p
	return at


## Moves a place by a step, along walls and not through them, and sets it on the ground
func slide(at: Vector3, by: Vector3, room := .35) -> Vector3:
	var p := at + Vector3(by.x, 0, by.z)
	for k in 2:
		var d := wall(p.x, p.z)
		if d >= room: break
		var g := Vector3(wall(p.x + .2, p.z) - wall(p.x - .2, p.z), 0, wall(p.x, p.z + .2) - wall(p.x, p.z - .2))
		if g.length() < .001: return Vector3(at.x, height(at.x, at.z), at.z)
		p += g.normalized() * (room - d)
	if wall(p.x, p.z) < room * .4: p = at
	p.y = height(p.x, p.z)
	return p


## Whether one can walk straight from a to b
func clear(a: Vector3, b: Vector3) -> bool:
	var n := ceili(Vector2(a.x - b.x, a.z - b.z).length() / .4)
	for k in range(1, n):
		var p := a.lerp(b, float(k) / n)
		if wall(p.x, p.z) < .35: return false
	return true


func _paint(shader: String, set_: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/shaders/%s.gdshader" % shader)
	for k: String in set_: m.set_shader_parameter(k, set_[k])
	return m


func _ground(light: Dictionary) -> void:
	_whens.clear()
	var stuff: Texture = load(DIR + "tex/stuff.png"); var noise: Texture = load(DIR + "tex/noise.png")
	var pal := PackedVector3Array()
	for c: Array in light.light.pal: pal.append(Vector3(c[0], c[1], c[2]))
	var m := _paint("land", { stuff = stuff, noise = noise, pal = pal, light = _v(light.light.light), dark = _v(light.light.dark) })
	_pieces(_dir + "land.res", m, false)
	_pieces(_dir + "things.res", _paint("thing", { stuff = stuff }), true, light.when)
	_pieces(_dir + "water.res", _paint("water", { noise = noise }), false)


## One node for each part of a big mesh, so that what is out of sight is not drawn
func _pieces(file: String, m: Material, shadow: bool, when := []) -> void:
	var whole: ArrayMesh = load(file)
	for k in whole.get_surface_count():
		var one := ArrayMesh.new()
		one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, whole.surface_get_arrays(k), [], {}, whole.surface_get_format(k) & (0xF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		var i := MeshInstance3D.new()
		i.mesh = one; i.material_override = m
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(i)
		if when: _whens.append([i, when[k]])


func _v(d: Dictionary) -> Vector3:
	return Vector3(d["0"], d["1"], d["2"])


func _plants() -> void:
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "plants.json"))
	var where: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_dir + "plants.json"))
	var noise: Texture = load(DIR + "tex/noise.png")
	var f := FileAccess.open_compressed(_dir + "plants.bin", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var all := f.get_buffer(f.get_length()).to_float32_array()
	for kind_: String in where:
		var it: Dictionary = book[kind_]; var r: Array = RANGE[kind_]; var low: bool = it.group in ["grass", "small", "bush"]
		for k in it.parts.size():
			var part_: Dictionary = it.parts[k]
			var m := _paint("plant", { tex = load(DIR + "tex/%s.png" % part_.tex), noise = noise, height = it.height, low = float(low), reach = r[0], thin = r[1] * r[2], least = r[2], stone = float(part_.stone), shade = .75 if low else 1.0 })
			_paints.append([m, r])
			for d: String in ["near", "far"]:
				var shape: Mesh = load(DIR + "%s%d_%s.res" % [kind_, k, d])
				for c: Array in where[kind_]:
					var mm := MultiMesh.new()
					mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = shape
					mm.instance_count = int(c[3]); mm.buffer = all.slice(int(c[2]) * 16, int(c[2] + c[3]) * 16)
					var node := MultiMeshInstance3D.new()
					node.multimesh = mm; node.material_override = m; node.visible = false
					var shadow: bool = it.group in ["tree", "rock"] and d == "far" or it.group == "bush"
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(node)
					_cells.append({ node = node, at = Vector2((c[0] + .5) * CELL, (c[1] + .5) * CELL), n = mm.instance_count, far = d == "far", split = r[1], reach = r[0], grass = it.group == "grass" })


## Which cells show, and how many of their plants: called every picture, a part of them each time
func look(eye: Vector3, all := false) -> void:
	var e := Vector2(eye.x, eye.z)
	_falls.position = eye + Vector3(0, 6, 0)
	for k in (_cells.size() if all else mini(_cells.size(), 500)):
		_next = (_next + 1) % _cells.size()
		var c: Dictionary = _cells[_next]
		var d := maxf(0.0, e.distance_to(c.at) - CELL * .5)
		var reach: float = c.reach * _detail; var split: float = c.split * _detail
		var show: bool = d < reach and (d >= split if c.far else d < split)
		c.node.visible = show
		if show and c.grass:
			c.node.multimesh.visible_instance_count = ceili(c.n * clampf((reach - d) / (reach * .6), .1, 1.0))


## Takes over what the settings say: how far plants show, shadows, shade in corners, mist in the light
func quality() -> void:
	var l := Settings.level()
	_detail = l.detail
	for p in _paints:
		p[0].set_shader_parameter("reach", p[1][0] * _detail); p[0].set_shader_parameter("thin", p[1][1] * p[1][2] * _detail)
	_moon.directional_shadow_mode = { 2: DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 4: DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS }[l.splits] if not Settings.phone() else DirectionalLight3D.SHADOW_ORTHOGONAL
	_moon.directional_shadow_max_distance = l.far if not Settings.phone() else 28.0
	_moon.directional_shadow_blend_splits = l.splits > 2
	for o in _lamps: o.shadow_enabled = l.ao
	_air.ssao_enabled = l.ao; _air.ssao_radius = .8; _air.ssao_intensity = 1.5; _air.ssao_light_affect = .25
	_air.ssil_enabled = l.light; _air.ssil_intensity = .8
	_air.volumetric_fog_enabled = l.mist
	_air.volumetric_fog_density = .008; _air.volumetric_fog_length = 70.0; _air.volumetric_fog_ambient_inject = .1
	_air.volumetric_fog_anisotropy = .55; _air.volumetric_fog_sky_affect = 0.0


func _light(info: Dictionary) -> void:
	var l: Dictionary = info.light
	var sun := _moon
	var from := _v(l.sun)
	# a little lower than in the browser: long shadows across the yard
	from = Vector3(from.x * 3.0, from.y * .85, from.z * 2.0).normalized()
	sun.look_at_from_position(from, Vector3.ZERO, Vector3.RIGHT)
	sun.light_energy = .62 * LIGHT
	sun.light_color = Color(.86, .93, 1)
	sun.shadow_enabled = true
	sun.shadow_bias = .05; sun.shadow_normal_bias = 1.4; sun.shadow_blur = 1.2
	add_child(sun)
	for q: Array in info.lamps:
		var o := OmniLight3D.new()
		o.position = Vector3(q[0], q[1], q[2]); o.omni_range = 7.5; o.omni_attenuation = 1.4
		o.light_energy = .9 * LIGHT; o.light_color = Color(1, .8, .6); o.distance_fade_enabled = true; o.distance_fade_begin = 45.0; o.distance_fade_length = 10.0
		add_child(o); _lamps.append(o)
	var p := ParticleProcessMaterial.new(); p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(13, 1, 13); p.gravity = Vector3.ZERO
	var quad := QuadMesh.new(); var wet := StandardMaterial3D.new()
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; wet.albedo_color = Color(1.1, 1.15, 1.25, .30); wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = wet; _falls.process_material = p; _falls.draw_pass_1 = quad; _falls.emitting = false; _falls.visibility_aabb = AABB(Vector3(-16, -16, -16), Vector3(32, 32, 32)); _falls.preprocess = .5
	add_child(_falls)
	var env := _air
	var sky := Sky.new()
	sky.sky_material = _paint("night", { noise = load(DIR + "tex/noise.png"), high = Vector3.ONE * .012 * LIGHT, horizon = Vector3(.12, .16, .24) * LIGHT })
	sky.radiance_size = Sky.RADIANCE_SIZE_32; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.8, .9, 1); env.ambient_light_energy = .34 * LIGHT
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(.55, .62, .75); env.fog_light_energy = .42 * LIGHT
	env.fog_depth_begin = 9.0; env.fog_depth_end = 95.0; env.fog_depth_curve = .85; env.fog_density = .92
	env.fog_sky_affect = .25; env.fog_sun_scatter = .15
	var we := WorldEnvironment.new(); we.environment = env
	add_child(we)
