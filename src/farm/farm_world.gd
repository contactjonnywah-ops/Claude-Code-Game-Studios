class_name FarmWorld
extends Node3D
## The farm at night: land, houses, plants, moon and lamps, and where one can stand.

const DIR := "res://assets/farm/"
const LIGHT := 4.0   ## everything is lit this much too brightly and the film takes it back: dark tones keep their steps
const CELL := 12.0
const YARD := Vector2(50.5, 8.0)  ## trodden short, so that a fight can be seen
## metres: seen up to, fine shape up to; share of leaves that is left from there on (the files for far away hold no more)
const RANGE := {
	"meadow": [22.0, 5.0, .45], "tall": [38.0, 6.0, .45], "fringe": [18.0, 5.0, .45], "mushroom": [12.0, 6.0, .45], "fern": [26.0, 7.0, .45],
	"bush": [70.0, 11.0, .45], "boulder": [200.0, 18.0, .45], "oak": [200.0, 15.0, .56], "birch": [200.0, 15.0, .56],
}

var start: Vector3
var _n := 0
var _step := .5
var _height: PackedFloat32Array
var _wall: PackedFloat32Array
var _cells: Array[Dictionary] = []
var _next := 0
var _detail := 1.0
var _paints: Array[Array] = []
var _moon := DirectionalLight3D.new()
var _air := Environment.new()
var _lamps: Array[OmniLight3D] = []


func _ready() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "farm.json"))
	_n = int(info.grid[0]); _step = info.grid[1]
	_height = (load(DIR + "height.res") as Texture2D).get_image().get_data().to_float32_array()
	_wall = (load(DIR + "wall.res") as Texture2D).get_image().get_data().to_float32_array()
	start = Vector3(YARD.x - 2.5, 0, YARD.y + 1.0)
	_ground(info.light)
	_plants()
	_light(info.light)
	quality()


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
	var stuff: Texture = load(DIR + "tex/stuff.png"); var noise: Texture = load(DIR + "tex/noise.png")
	var pal := PackedVector3Array()
	for c: Array in light.pal: pal.append(Vector3(c[0], c[1], c[2]))
	var m := _paint("land", { stuff = stuff, noise = noise, pal = pal, light = _v(light.light), dark = _v(light.dark) })
	_pieces(DIR + "land.res", m, false)
	_pieces(DIR + "things.res", _paint("thing", { stuff = stuff }), true)


## One node for each part of a big mesh, so that what is out of sight is not drawn
func _pieces(file: String, m: Material, shadow: bool) -> void:
	var whole: ArrayMesh = load(file)
	for k in whole.get_surface_count():
		var one := ArrayMesh.new()
		one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, whole.surface_get_arrays(k), [], {}, whole.surface_get_format(k) & (0xF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		var i := MeshInstance3D.new()
		i.mesh = one; i.material_override = m
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(i)


func _v(d: Dictionary) -> Vector3:
	return Vector3(d["0"], d["1"], d["2"])


func _plants() -> void:
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "plants.json"))
	var noise: Texture = load(DIR + "tex/noise.png")
	for kind: String in book:
		var it: Dictionary = book[kind]
		var f := FileAccess.open_compressed(DIR + "at_%s.bin" % kind, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		var a := f.get_buffer(f.get_length()).to_float32_array()
		var cells := {}
		for j in range(0, a.size(), 10):
			if it.group == "grass" and a[j + 7] > .22 and Vector2(a[j], a[j + 2]).distance_to(YARD) < 5.5 + a[j + 6] * 1.5: continue
			var key := Vector2i(floori(a[j] / CELL), floori(a[j + 2] / CELL))
			if not cells.has(key): cells[key] = PackedFloat32Array()
			var s := a[j + 3]; var c := a[j + 4]; var n := a[j + 5]
			# rows of the place matrix, then what is its own: id and rank
			cells[key].append_array(PackedFloat32Array([c * s, 0, -n * s, a[j], (a[j + 8] * c + a[j + 9] * n) * s, s, (-a[j + 8] * n + a[j + 9] * c) * s, a[j + 1], n * s, 0, c * s, a[j + 2], a[j + 6], a[j + 7], 0, 0]))
		var r: Array = RANGE[kind]
		var low: bool = it.group in ["grass", "small", "bush"]
		for k in it.parts.size():
			var part: Dictionary = it.parts[k]
			var m := _paint("plant", { tex = load(DIR + "tex/%s.png" % part.tex), noise = noise, height = it.height, low = float(low), reach = r[0], thin = r[1] * r[2], least = r[2], stone = float(part.stone), shade = .75 if low else 1.0 })
			_paints.append([m, r])
			for d: String in ["near", "far"]:
				var shape: Mesh = load(DIR + "%s%d_%s.res" % [kind, k, d])
				for key: Vector2i in cells:
					var b: PackedFloat32Array = cells[key]
					var mm := MultiMesh.new()
					mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = shape
					mm.instance_count = b.size() / 16; mm.buffer = b
					var node := MultiMeshInstance3D.new()
					node.multimesh = mm; node.material_override = m
					var shadow: bool = it.group in ["tree", "rock"] and d == "far" or it.group == "bush"
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(node)
					_cells.append({ node = node, at = Vector2((key.x + .5) * CELL, (key.y + .5) * CELL), n = mm.instance_count, far = d == "far", split = r[1], reach = r[0], grass = it.group == "grass" })


## Which cells show, and how many of their plants: called every picture, a part of them each time
func look(eye: Vector3, all := false) -> void:
	var e := Vector2(eye.x, eye.z)
	for k in (_cells.size() if all else mini(_cells.size(), 220)):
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


func _light(l: Dictionary) -> void:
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
	for k in l.lamp.size():
		var q: Array = l.lamp[k]
		var o := OmniLight3D.new()
		o.position = Vector3(q[0], q[1] - 24.0, q[2]) / 3.0
		o.omni_range = q[3] / 3.0 * 1.5; o.omni_attenuation = 1.4
		o.light_energy = float(l.lampc[k][0]) * .9 * LIGHT; o.light_color = Color(1, .8, .6)
		add_child(o); _lamps.append(o)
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
