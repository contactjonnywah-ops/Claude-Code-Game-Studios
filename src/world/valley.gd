class_name Valley
extends Node3D
## One of the two valleys at night: land, water, houses, plants, moon and lamps, and where one can stand.

enum Kind { FREE, ROCK, WATER, THING }

const DIR := "res://assets/common/"
const LIGHT := 4.0   ## everything is lit this much too brightly and the film takes it back: dark tones keep their steps
const CELL := 12.0
const SHADOWED := .45  ## of the leaves cast a shadow, each of them a larger one
const SOME := .7       ## of the leaves: a shape between the full one and the simple one
## metres: seen up to, fine shape up to; share of leaves that is left from there on (the files for far away hold no more)
const RANGE := {
	"meadow": [22.0, 5.0, .45], "tall": [38.0, 6.0, .45], "fringe": [18.0, 5.0, .45], "mushroom": [12.0, 6.0, .45], "fern": [26.0, 7.0, .45],
	"bush": [70.0, 11.0, .45], "boulder": [200.0, 18.0, .45], "oak": [200.0, 15.0, .56], "birch": [200.0, 15.0, .56], "pine": [200.0, 15.0, .62],
}

## what each sky does: haze begins and ends (metres), light of the moon, wind, what falls, ground mist for each metre and how high it lies
const SKIES := {
	"Night": [9.0, 95.0, 1.0, .6, "", .05, 1.3], "Mist night": [3.0, 48.0, .8, .25, "", .14, 2.6], "Wind night": [10.0, 110.0, 1.05, 1.5, "", .04, 1.2],
	"Clouds night": [6.0, 80.0, .7, .9, "", .07, 1.6], "Snow night": [4.0, 60.0, .9, .5, "snow", .07, 1.5], "Storm night": [4.0, 62.0, .6, 1.7, "rain", .08, 2.0],
}

var land := 0
var _dir := ""
var _n := 0
var _step := .5
var _height: PackedFloat32Array
var _wall: PackedFloat32Array
var _kind: PackedByteArray
var grove := Grove.new()   ## all plants
var _moon := DirectionalLight3D.new()
var _air := Environment.new()
var _mist := FogVolume.new()
var _dust := GPUParticles3D.new()
var _stems: Array[Dictionary] = []  # bamboo: where each stands, and which plant of the grove it is
var _falling: Array[Dictionary] = []
var _curtains: Array[Curtain] = []
var _lamps: Array[OmniLight3D] = []
var _whens: Array[Array] = []
var _things: Array[MeshInstance3D] = []  # every piece of things.res, in its order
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
	grove.height = height; add_child(grove)
	_plants()
	_bamboo()
	grove.shadows()
	_light(info)
	quality()


## Sets out what stands there in this part of the story, which fires burn, and the weather
func part(k: int, sky: String, fires: Array) -> void:
	for w in _whens: w[0].visible = w[1] == "" or (w[1] as String)[k] == "1"
	for f in _fires: f.node.queue_free()
	_fires.clear()
	for q: Dictionary in fires:
		if (q.when as String)[k] != "1": continue
		var at := Vector3(q.at[0], 0, q.at[1]); at.y = height(at.x, at.z) + q.get("high", 0.0)
		var f := Fire.new(clampf(q.size, .5, 4.0 if q.has("high") else 2.5)); f.position = at; add_child(f); _fires.append({ node = f, at = at })
	_mend(k)
	weather(sky)


func weather(sky: String) -> void:
	_sky = SKIES.get(sky, SKIES["Night"])
	_air.fog_depth_begin = _sky[0]; _air.fog_depth_end = _sky[1]; _moon.light_energy = .80 * LIGHT * _sky[2]
	var veil := smoothstep(80.0, 48.0, _sky[1]); _air.sky.sky_material.set_shader_parameter("veil", veil)
	_dust.amount_ratio = clampf(_sky[3] / 1.7, .15, 1.0); _dust.emitting = _sky[4] == "" and Settings.level().mist; _dust.visible = _dust.emitting
	_mist.material.set_shader_parameter("thick", _sky[5]); _mist.material.set_shader_parameter("low", _sky[6])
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


## One piece of what stands there, by its number in things.res
func thing(k: int) -> MeshInstance3D:
	return _things[k]


## Height of the ground
func height(x: float, z: float) -> float:
	return _grid(_height, x, z)


## The same heights as a picture, one dot for every step() metres
func ground_picture() -> Texture2D:
	return load(_dir + "height.res")


func step() -> float:
	return _step if _step > 0.0 else .5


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
	var m := _paint("land", { yard = float(land), stuff = stuff, noise = noise, pal = pal, light = _v(light.light.light), dark = _v(light.light.dark) })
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
		if when: _whens.append([i, when[k]]); _things.append(i)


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
			var near: Mesh = load(DIR + "%s%d_near.res" % [kind_, k]); var far: Mesh = load(DIR + "%s%d_far.res" % [kind_, k]); var stone: bool = it.group == "rock"
			var shapes: Array[Mesh] = [near, far]; var shares := PackedFloat32Array([1.0, r[2]])
			if not stone: shapes.insert(1, Grove.fewer(near, SOME)); shares.insert(1, SOME)
			var casts: bool = it.group in ["tree", "rock", "bush"]; var dark := _paint("shade", { height = it.height, low = float(low), stone = float(part_.stone), least = SHADOWED }) if casts else null
			var g := grove.kind(shapes, shares, m, Grove.fewer(far, SHADOWED) if casts else null, dark, r[0], r[1], r[1] * r[2], it.group == "grass"); g.name = kind_ + str(k)
			if it.group in ["grass", "small"]:
				var squares := {}
				for c: Array in where[kind_]: Grove.sorted(all, int(c[2]), int(c[2] + c[3]), squares)
				for q: Vector2i in squares: g.place(squares[q], it.height * .5, it.height)
			else:
				var size := near.get_aabb().merge(far.get_aabb())
				for c: Array in where[kind_]:
					for i in range(int(c[2]), int(c[2] + c[3])):
						var one := all.slice(i * 16, i * 16 + 16); var b := Basis(Vector3(one[0], one[4], one[8]), Vector3(one[1], one[5], one[9]), Vector3(one[2], one[6], one[10]))
						var box := Transform3D(b, Vector3(one[3], one[7], one[11])) * size; g.place(one, maxf(box.size.x, box.size.z) * .5, box.size.y)


## Stems with leaves, each a little different. Where each stands: foot, and from there to its tip (metres)
func _bamboo() -> void:
	var paint := _paint("bamboo", {}); var shapes: Array[Mesh] = []; var cells := {}; var n := 0
	for k in 4: shapes.append(_stem(k))
	for q: Array in JSON.parse_string(FileAccess.get_file_as_string(_dir + "bamboo.json")):
		var s: float = q[4] / 7.0; var turn := n * 2.4
		var key := Vector3i(floori(q[0] / CELL), floori(q[2] / CELL), n % 4); n += 1
		if not cells.has(key): cells[key] = []
		cells[key].append(Transform3D(Basis(Vector3(cos(turn) * s, 0, -sin(turn) * s), Vector3(q[3], q[4], q[5]) / 7.0, Vector3(sin(turn) * s, 0, cos(turn) * s)), Vector3(q[0], q[1], q[2])))
		# nobody walks through a stem
		var i := roundi(q[0] / _step + _n * .5); var j := roundi(q[2] / _step + _n * .5)
		for v in range(j - 2, j + 3):
			for u in range(i - 2, i + 3):
				var o := v * _n + u; _wall[o] = minf(_wall[o], Vector2((u - _n * .5) * _step - q[0], (v - _n * .5) * _step - q[2]).length() - .08)
	var kinds: Array[Grove.Kind] = []
	for k in 4: kinds.append(grove.kind([shapes[k]] as Array[Mesh], PackedFloat32Array([1.0]), paint, shapes[k], paint, 75.0, 75.0, 75.0, false))
	for key: Vector3i in cells:
		var k := kinds[key.z]; var plants := PackedFloat32Array(); var tall := 0.0
		for w: Transform3D in cells[key]:
			var b := w.basis; var o := w.origin; tall = maxf(tall, b.y.length() * 7.0)
			_stems.append({ kind = k, place = k.n.size(), n = plants.size() / 16, mesh = shapes[key.z], stands = w, paint = paint, cut = false })
			plants.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, 99.0, 0.0, 0.0, 0.0])
		k.place(plants, 3.0, tall)


## Cuts a stem at this height of its own, or lets it stand again
func _shorten(s: Dictionary, y: float) -> void:
	s.cut = y < 99.0; grove.alter(s.kind, s.place, s.n, y)


## One stem of 7 m
static func _stem(seed_: int) -> Mesh:
	var r := RandomNumberGenerator.new(); r.seed = 71 + seed_; var t := SurfaceTool.new(); t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tone := Color(.44, .52, .30, 0).lerp(Color(.60, .62, .42, 0), r.randf()); var put := func(p: Vector3, n: Vector3, c: Color, out := 0.0, twig := 0.0) -> void: t.set_color(c); t.set_normal(n); t.set_uv(Vector2(out, twig)); t.add_vertex(p)
	for k in 6:
		var a := Vector3(cos(k * TAU / 6), 0, sin(k * TAU / 6)); var b := Vector3(cos((k + 1) * TAU / 6), 0, sin((k + 1) * TAU / 6)); var up := Vector3(0, 1.4, 0)
		for j in 5:
			var w := .062 * (1.0 - .11 * j); var v := .062 * (1.0 - .11 * (j + 1))
			for q: Array in [[a * w + up * j, a], [b * v + up * (j + 1), b], [b * w + up * j, b], [a * w + up * j, a], [a * v + up * (j + 1), a], [b * v + up * (j + 1), b]]: put.call(q[0], q[1], tone)
	for k in 26:
		var u := .40 + .60 * (k + r.randf()) / 26.0; var p := Vector3(0, u * 7.0, 0); var a := r.randf() * TAU; var out := Vector3(cos(a), .25, sin(a)); var tip := p + out * (2.6 - 1.7 * u) * (.7 + r.randf() * .6) * .18; var side := out.cross(Vector3.UP).normalized() * .009
		for q: Vector3 in [p - side, p + side, tip]: put.call(q, Vector3.UP, tone, 0.0, p.y)
		for i in 5:
			var e := a + (i - 2) * .55 + r.randf() * .3; var d := Vector3(cos(e), -.55 - r.randf() * .7, sin(e)).normalized(); var w := d.cross(Vector3.UP).normalized(); var n := w.cross(d).normalized(); n = n if n.y > 0 else -n
			w *= .037 + r.randf() * .017; var l := d * (.4 + r.randf() * .33); var g := .75 + r.randf() * .6; var c := Color(.30 * g, .42 * g, .20 * g, 1)
			for q: Array in [[tip, 0.0], [tip + l * .3 + w, .3], [tip + l, 1.0], [tip, 0.0], [tip + l, 1.0], [tip + l * .3 - w, .3]]: put.call(q[0], n, c, q[1], p.y)
	return t.commit()


## A blade goes from `was` to `now` (hilt and point of each). Gives back where it went through something: at, and what it was
func cut(was: PackedVector3Array, now: PackedVector3Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []; var way := now[1] - was[1]; way.y = 0
	for s in _stems:
		if s.cut or absf(s.stands.origin.x - now[1].x) > 2.0 or absf(s.stands.origin.z - now[1].z) > 2.0: continue
		var back: Transform3D = s.stands.affine_inverse(); var tall: float = s.stands.basis.y.length()
		for k in 36:
			var u := (k % 9 + 2) / 10.0; var f := (k / 9 + 1) / 4.0
			var p := back * (was[0].lerp(now[0], f)).lerp(was[1].lerp(now[1], f), u)
			# a hand's breadth beside the stem counts; it leaves a stump a man can see
			if Vector2(p.x, p.z).length() * tall > .24 or p.y * tall < .6 or p.y > 5.0: continue
			var y := clampf(p.y, .9 / tall, 1.5 / tall); _shorten(s, y)
			var top := MeshInstance3D.new(); top.mesh = s.mesh; top.material_override = s.paint.duplicate(); top.material_override.set_shader_parameter("from", y); top.transform = s.stands; add_child(top)
			var at: Vector3 = s.stands * Vector3(0, y, 0); var to := way.normalized() if way.length() > .01 else Vector3.RIGHT
			_falling.append({ node = top, stands = s.stands, at = at, axis = Vector3.UP.cross(to).normalized(), to = to, a = .05, v = .35, t = 0.0, down = at.y - height(at.x, at.z), still = false })
			if _falling.size() > 14: _falling.pop_front().node.queue_free()
			out.append({ at = at, what = "bamboo" }); break
	for c in _curtains:
		if c.tear(was, now): out.append({ at = now[1], what = "cloth" })
	return out


## What was cut comes down by its own weight, over the stump
func _process(dt: float) -> void:
	for f in _falling:
		if f.still: continue
		f.t += dt; f.v += 5.5 * sin(f.a) * dt; f.a += f.v * dt; var drop := minf(f.down - .06, 2.4 * f.t * f.t)
		var foot: Vector3 = f.at + f.to * .25 * minf(1.0, f.t) - Vector3(0, drop, 0)
		# it lies along the ground, up hill or down
		var far: Vector3 = foot + f.to * 3.0; var flat_ := PI / 2 - atan2(height(far.x, far.z) + .1 - foot.y, 3.0)
		if f.a >= flat_: f.a = flat_; f.still = f.down - .06 <= drop
		f.node.transform = Transform3D(Basis(f.axis, f.a), foot) * Transform3D(Basis.IDENTITY, -f.at) * f.stands


## Bamboo stands again and the curtains are whole when a part of the story begins
func _mend(k: int) -> void:
	for f in _falling: f.node.queue_free()
	_falling.clear()
	for s in _stems:
		if s.cut: _shorten(s, 99.0)
	for c in _curtains: c.queue_free()
	_curtains.clear(); var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_dir + "curtains.json"))
	if k < book.from or k > book.to: return
	var paint := _paint("curtain", { noise = load(DIR + "tex/noise.png") })
	for q: Array in book.lines:
		var c := Curtain.new(Vector3(q[0], height(q[0], q[1]), q[1]), Vector3(q[2], height(q[2], q[3]), q[3]), paint); add_child(c); _curtains.append(c)


## Dust the wind drags over open ground
func _blows() -> void:
	var p := ParticleProcessMaterial.new(); p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(16, .4, 16); p.gravity = Vector3.ZERO
	p.direction = Vector3(.94, .02, .34); p.spread = 6.0; p.initial_velocity_min = 1.4; p.initial_velocity_max = 3.2; p.scale_min = .6; p.scale_max = 1.5
	var fade := Gradient.new(); fade.offsets = PackedFloat32Array([0.0, .3, .7, 1.0]); fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new(); ramp.gradient = fade; p.color_ramp = ramp
	var soft := Gradient.new(); soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)]); var round_ := GradientTexture2D.new(); round_.gradient = soft; round_.fill = GradientTexture2D.FILL_RADIAL; round_.fill_from = Vector2(.5, .5); round_.fill_to = Vector2(.5, 0)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true; m.albedo_texture = round_; m.albedo_color = Color(1.0, 1.05, 1.1, .16)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.proximity_fade_enabled = true; m.proximity_fade_distance = .7; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 2.0; m.distance_fade_max_distance = 6.0
	var quad := QuadMesh.new(); quad.size = Vector2(3.6, 1.0); quad.material = m; _dust.process_material = p; _dust.draw_pass_1 = quad; _dust.amount = 26; _dust.lifetime = 6.0; _dust.preprocess = 4.0; _dust.visibility_aabb = AABB(Vector3(-30, -8, -30), Vector3(60, 16, 60)); _dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_dust)


## Called every picture: what is around him, and the plants that are in sight. `all`: he is suddenly somewhere else
func look(eye: Vector3, all := false) -> void:
	_falls.position = eye + Vector3(0, 6, 0); _mist.position = eye; _dust.position = Vector3(eye.x, height(eye.x, eye.z) + .5, eye.z)
	if all: grove.again()
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	grove.look(Transform3D(c.global_basis if c else Basis.IDENTITY, eye), c.get_frustum().slice(2) if c else [] as Array[Plane])


## Takes over what the settings say: how far plants show, shadows, shade in corners, mist in the light
func quality() -> void:
	var l := Settings.level()
	grove.detail = l.detail; grove.again()
	for k in grove.kinds:
		if k.name.is_empty(): continue
		for o in k.sets: o.material_override.set_shader_parameter("reach", k.reach * l.detail); o.material_override.set_shader_parameter("thin", k.thin * l.detail)
	_moon.directional_shadow_mode = { 2: DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 4: DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS }[l.splits] if not Settings.phone() else DirectionalLight3D.SHADOW_ORTHOGONAL
	_moon.directional_shadow_max_distance = l.far if not Settings.phone() else 28.0
	_moon.directional_shadow_split_1 = .25 if l.splits == 2 else .1   # sharp near him, coarse far off
	_moon.directional_shadow_blend_splits = true
	for o in _lamps: o.shadow_enabled = l.ao
	_air.ssao_enabled = l.ao; _air.ssao_radius = .8; _air.ssao_intensity = 1.5; _air.ssao_light_affect = .25
	_air.ssr_enabled = l.mirror; _air.ssr_max_steps = 64; _air.ssr_fade_in = .1; _air.ssr_fade_out = .2; _air.ssr_depth_tolerance = .3
	_air.ssil_enabled = l.light; _air.ssil_intensity = .8
	_air.volumetric_fog_enabled = l.mist; _dust.visible = l.mist and _dust.emitting
	_air.volumetric_fog_density = .002; _air.volumetric_fog_length = 70.0; _air.volumetric_fog_ambient_inject = .5
	_air.volumetric_fog_anisotropy = .55; _air.volumetric_fog_sky_affect = 0.0


func _light(info: Dictionary) -> void:
	var l: Dictionary = info.light
	var sun := _moon
	var from := _v(l.sun)
	# a little lower than in the browser: long shadows across the yard
	from = Vector3(from.x * 3.0, from.y * .85, from.z * 2.0).normalized()
	sun.look_at_from_position(from, Vector3.ZERO, Vector3.RIGHT)
	sun.light_color = Color(.86, .93, 1)
	sun.shadow_enabled = true
	sun.shadow_bias = .05; sun.shadow_normal_bias = 1.4; sun.shadow_blur = 1.2
	add_child(sun); RenderingServer.global_shader_parameter_set("moon", from)
	_mist.size = Vector3(140, 50, 140); _mist.material = _paint("mist", { land = load(_dir + "height.res"), noise = load(DIR + "tex/noise.png"), cells = float(_n), step_ = _step }); add_child(_mist)
	for q: Array in info.lamps:
		var o := OmniLight3D.new()
		o.position = Vector3(q[0], q[1], q[2]); o.omni_range = 7.5; o.omni_attenuation = 1.4
		o.light_energy = .9 * LIGHT; o.light_color = Color(1, .8, .6); o.distance_fade_enabled = true; o.distance_fade_begin = 45.0; o.distance_fade_length = 10.0
		add_child(o); _lamps.append(o)
	var p := ParticleProcessMaterial.new(); p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(13, 1, 13); p.gravity = Vector3.ZERO
	var quad := QuadMesh.new(); var wet := StandardMaterial3D.new()
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; wet.albedo_color = Color(1.1, 1.15, 1.25, .30); wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = wet; _falls.process_material = p; _falls.draw_pass_1 = quad; _falls.emitting = false; _falls.visibility_aabb = AABB(Vector3(-16, -16, -16), Vector3(32, 32, 32)); _falls.preprocess = .5
	add_child(_falls); _blows()
	var env := _air
	var sky := Sky.new()
	sky.sky_material = _paint("night", { noise = load(DIR + "tex/noise.png"), high = Vector3.ONE * .012 * LIGHT, horizon = Vector3(.12, .16, .24) * LIGHT, air = Vector3(.231, .260, .315) * LIGHT })
	sky.radiance_size = Sky.RADIANCE_SIZE_32; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.8, .9, 1); env.ambient_light_energy = .24 * LIGHT
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(.55, .62, .75); env.fog_light_energy = .42 * LIGHT
	env.fog_depth_begin = 9.0; env.fog_depth_end = 95.0; env.fog_depth_curve = .85; env.fog_density = .80
	env.fog_sky_affect = .08; env.fog_sun_scatter = .15
	var we := WorldEnvironment.new(); we.environment = env
	add_child(we)
