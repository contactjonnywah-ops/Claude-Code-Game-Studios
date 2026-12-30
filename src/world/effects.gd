class_name Effects
extends Node3D
## What a blow leaves behind: blood in the air and on the ground, sparks, sounds, a moment of stillness.

const BLOTS := 384

var world: Valley
var _blots := MultiMesh.new()
var _blot := 0
var _drops: Array[Dictionary] = []
var _flying := MultiMesh.new()
var _sparks: Array[Dictionary] = []
var _glints := MultiMesh.new()
var _leaves: Array[Dictionary] = []
var _drift := MultiMesh.new()
var _flash := OmniLight3D.new()
var _chips: Array[Dictionary] = []
var _bits := MultiMesh.new()
var _boom := OmniLight3D.new()
var _cloud := GPUParticles3D.new()
var _sounds := {}
var _voices: Array[AudioStreamPlayer] = []
var _turn := 0
var _still := 0.0
var _slow := 0.0
var _slow_by := .35


func _init(w: Valley) -> void:
	world = w


func _ready() -> void:
	var quad := QuadMesh.new(); quad.orientation = PlaneMesh.FACE_Y; quad.size = Vector2.ONE
	var blot := ShaderMaterial.new(); blot.shader = load("res://src/shaders/blot.gdshader")
	_field(_blots, quad, blot, BLOTS, true)
	var drop := SphereMesh.new(); drop.radius = .5; drop.height = 1.0; drop.radial_segments = 6; drop.rings = 3
	var red := StandardMaterial3D.new(); red.albedo_color = Color(.55, .004, .01); red.roughness = .25
	_field(_flying, drop, red, 400, false)
	var glint := BoxMesh.new(); glint.size = Vector3.ONE
	var hot := StandardMaterial3D.new(); hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hot.albedo_color = Color(1.9, 1.75, 1.5)
	_field(_glints, glint, hot, 160, false)
	var scrap := QuadMesh.new(); scrap.size = Vector2(1, .6); var dry := StandardMaterial3D.new(); dry.albedo_color = Color(.30, .30, .28); dry.cull_mode = BaseMaterial3D.CULL_DISABLED
	_field(_drift, scrap, dry, 120, false)
	_flash.omni_range = 5.0; _flash.light_energy = 0.0; _flash.light_color = Color(1, .92, .8)
	add_child(_flash)
	var splinter := BoxMesh.new(); splinter.size = Vector3(1, .5, .7); var dull := StandardMaterial3D.new(); dull.albedo_color = Color(.12, .11, .10); _field(_bits, splinter, dull, 160, false)
	_boom.omni_range = 18.0; _boom.light_energy = 0.0; _boom.light_color = Color(1, .8, .55); add_child(_boom)
	var w := ParticleProcessMaterial.new(); w.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; w.emission_sphere_radius = .7; w.direction = Vector3.UP; w.spread = 75.0; w.initial_velocity_min = 1.0; w.initial_velocity_max = 4.5; w.damping_min = 2.0; w.damping_max = 3.5; w.gravity = Vector3(.2, .5, .1); w.angle_min = -180.0; w.angle_max = 180.0
	var grow := Curve.new(); grow.max_value = 2.0; grow.add_point(Vector2(0, .4)); grow.add_point(Vector2(.3, 1.4)); grow.add_point(Vector2(1, 2)); var size := CurveTexture.new(); size.curve = grow; w.scale_curve = size
	_cloud.process_material = w; _cloud.draw_pass_1 = puff(Color(.34, .34, .34, .5), 1.5); _cloud.amount = 26; _cloud.lifetime = 2.6; _cloud.one_shot = true; _cloud.explosiveness = .95; _cloud.emitting = false; _cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _cloud.visibility_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 14, 18)); add_child(_cloud)
	for f in ResourceLoader.list_directory("res://assets/audio/"):
		var n := f.get_basename()
		if n.contains("_"):
			var k := n.left(n.rfind("_"))
			if not _sounds.has(k): _sounds[k] = []
			_sounds[k].append(load("res://assets/audio/" + f))
	for k in 14:
		var v := AudioStreamPlayer.new(); add_child(v); _voices.append(v)


func _field(m: MultiMesh, shape: Mesh, paint: Material, n: int, own: bool) -> void:
	m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = own; m.mesh = shape; m.instance_count = n
	for k in n: m.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * .0001), Vector3(0, -50, 0)))
	var i := MultiMeshInstance3D.new()
	i.multimesh = m; i.material_override = paint; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-90, -20, -90), Vector3(180, 80, 180))
	add_child(i)


## One of the recordings of that name, never quite the same
func sound(n: String, db := -6.0, pitch := 1.0) -> void:
	if not _sounds.has(n): return
	_turn = (_turn + 1) % _voices.size()
	var v := _voices[_turn]
	v.stream = _sounds[n].pick_random(); v.volume_db = db; v.pitch_scale = pitch * randf_range(.95, 1.05); v.play()


## Everything stands still for a moment, then runs slowly for another
func hold(still: float, slow := 0.0, by := .35) -> void:
	_still = maxf(_still, still); _slow = maxf(_slow, slow); _slow_by = by


func blood(at: Vector3, along: Vector3, much: float) -> void:
	for k in int(26 * much):
		var v := along.normalized() * randf_range(1.0, 5.5) + Vector3(randf_range(-1, 1), randf_range(-.2, 1.6), randf_range(-1, 1)) * 1.3
		_drops.append({ p = at + v * .015, v = v, s = randf_range(.006, .017) * (1.0 + .4 * float(randf() < .15)) })
	if _drops.size() > 400: _drops = _drops.slice(_drops.size() - 400)


## Leaves and dust that the wind takes `along`: nobody says which way, but it blows there
func leaf(at: Vector3, along: Vector3) -> void:
	_leaves.append({ p = at, v = along * randf_range(4.5, 7.5) + Vector3(0, randf_range(-.2, .7), 0), t = randf_range(1.6, 2.8), a = randf() * TAU })


## A soft round picture that always faces the eye, for smoke and dust; it fades in and out
static func puff(c: Color, wide: float) -> QuadMesh:
	var soft := Gradient.new(); soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)]); var round_ := GradientTexture2D.new(); round_.gradient = soft; round_.fill = GradientTexture2D.FILL_RADIAL; round_.fill_from = Vector2(.5, .5); round_.fill_to = Vector2(.5, 0)
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = round_; m.albedo_color = c; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.proximity_fade_enabled = true; m.proximity_fade_distance = .6; m.vertex_color_use_as_albedo = true
	var q := QuadMesh.new(); q.size = Vector2.ONE * wide; q.material = m; return q


## Splinters of wood or stone, `size` metres long at most
func chips(at: Vector3, push: Vector3, n: int, size: float) -> void:
	for k in n: _chips.append({ p = at + Vector3(randf_range(-.2, .2), randf_range(0, .2), randf_range(-.2, .2)), v = push * randf_range(.4, 1.2) + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * push.length() * .7, s = size * randf_range(.3, 1.0), a = randf() * TAU, t = randf_range(1.2, 2.4) })
	if _chips.size() > 160: _chips = _chips.slice(_chips.size() - 160)


## Powder goes off
func blast(at: Vector3) -> void:
	sound("odaiko", 3.0, .55); sound("heavy", 3.0, .5); sound("thud", 3.0, .5); Settings.rumble(1.0, 1.0, .35)
	chips(at + Vector3(0, .3, 0), Vector3(0, 6.5, 0), 46, .16); sparks(at + Vector3(0, .4, 0), Vector3.UP, 70); _boom.position = at + Vector3(0, 1.2, 0); _boom.light_energy = 26.0 * Valley.LIGHT; _cloud.position = at + Vector3(0, .5, 0); _cloud.restart(); hold(.05, .45, .4)


## A line of drops flicked off the blade
func flick(blade: PackedVector3Array, swing: Vector3) -> void:
	for k in 12:
		_drops.append({ p = blade[0].lerp(blade[1], randf_range(.4, 1.0)), v = swing.normalized() * randf_range(2.5, 6.0) + Vector3(0, randf_range(0, 1.2), 0), s = randf_range(.005, .011) })


func sparks(at: Vector3, away: Vector3, n: int) -> void:
	for k in n:
		_sparks.append({ p = at, v = (away * randf_range(.5, 3.5) + Vector3(randf_range(-1, 1), randf_range(-.4, 1.4), randf_range(-1, 1)) * 2.6), t = randf_range(.12, .38) })
	_flash.position = at + Vector3(0, .1, 0); _flash.light_energy = minf(8.0, n * .35)


## A blot on the ground, as wide as `size` metres
func blot(x: float, z: float, size: float) -> void:
	var y := world.height(x, z)
	var n := Vector3(world.height(x - .3, z) - world.height(x + .3, z), .6, world.height(x, z - .3) - world.height(x, z + .3)).normalized()
	var a := Vector3(1, 0, 0).rotated(Vector3.UP, randf() * TAU)
	var t := (a - n * a.dot(n)).normalized()
	_blots.set_instance_transform(_blot, Transform3D(Basis(t * size * randf_range(.7, 1.3), n * size, t.cross(n) * size), Vector3(x, y + .012 + .00003 * _blot, z)))
	_blots.set_instance_custom_data(_blot, Color(randf(), 0, 0))
	_blot = (_blot + 1) % BLOTS


func clear() -> void:
	for k in BLOTS: _blots.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * .0001), Vector3(0, -50, 0)))


func _process(dt: float) -> void:
	# the stillness is counted in real time
	var real := dt / maxf(Engine.time_scale, .001)
	_still -= real
	if _still <= 0.0: _slow -= real
	Engine.time_scale = .04 if _still > 0.0 else _slow_by if _slow > 0.0 else 1.0
	_flash.light_energy = maxf(0.0, _flash.light_energy - real * 45.0); _boom.light_energy *= exp(-real * 6.0)
	for c in _chips:
		c.t -= dt; c.v.y -= 12.0 * dt; c.p += c.v * dt; c.a += dt * c.v.length() * 3.0; var low := world.height(c.p.x, c.p.z) + .02
		if c.p.y < low: c.p.y = low; c.v = Vector3(c.v.x * .4, absf(c.v.y) * .3, c.v.z * .4)
	_chips = _chips.filter(func(c: Dictionary) -> bool: return c.t > 0.0)
	for k in _chips.size(): _bits.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(_chips[k].a, _chips[k].a * .7, 0)).scaled(Vector3.ONE * _chips[k].s * minf(1.0, _chips[k].t * 3.0)), _chips[k].p))
	_bits.visible_instance_count = _chips.size()
	var keep: Array[Dictionary] = []
	for d in _drops:
		d.v.y -= 12.0 * dt; d.v *= 1.0 - .8 * dt; d.p += d.v * dt
		if d.p.y <= world.height(d.p.x, d.p.z):
			if randf() < .6: blot(d.p.x, d.p.z, d.s * randf_range(6.0, 15.0))
		else: keep.append(d)
	_drops = keep
	for k in _flying.instance_count:
		if k < _drops.size():
			var d := _drops[k]; var l: float = d.v.length()
			_flying.set_instance_transform(k, Transform3D(_along(d.v, d.s, d.s * (1.0 + l * .45)), d.p))
	_flying.visible_instance_count = _drops.size()
	var left: Array[Dictionary] = []
	for s in _sparks:
		s.t -= dt; s.v.y -= 7.0 * dt; s.v *= 1.0 - 2.5 * dt; s.p += s.v * dt
		if s.t > 0.0: left.append(s)
	_sparks = left.slice(0, 160)
	for k in _sparks.size():
		var s := _sparks[k]
		_glints.set_instance_transform(k, Transform3D(_along(s.v, .005, .012 + s.v.length() * .018), s.p))
	_glints.visible_instance_count = _sparks.size()
	var blown: Array[Dictionary] = []
	for l in _leaves:
		l.t -= dt; l.a += dt * 7.0; l.p += (l.v + Vector3(sin(l.a), cos(l.a * .7), cos(l.a)) * .8) * dt; l.p.y = maxf(l.p.y, world.height(l.p.x, l.p.z) + .05)
		if l.t > 0.0: blown.append(l)
	_leaves = blown.slice(0, 120)
	for k in _leaves.size(): _drift.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(_leaves[k].a, _leaves[k].a * 1.3, 0)).scaled(Vector3.ONE * .045 * minf(1.0, _leaves[k].t * 2.0)), _leaves[k].p))
	_drift.visible_instance_count = _leaves.size()


func _along(v: Vector3, wide: float, long: float) -> Basis:
	var y := v.normalized() if v.length() > .01 else Vector3.UP
	var x := y.cross(Vector3(.3, .1, .9)).normalized()
	return Basis(x * wide, y * long, x.cross(y) * wide)
