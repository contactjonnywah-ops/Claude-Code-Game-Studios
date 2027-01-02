class_name Effects
extends Node3D
## What a blow leaves behind: blood in the air and on the ground, sparks, sounds, a moment of stillness.

const BLOTS := 512
const THREADS := 3000     ## as many threads, drops and wisps of blood can be in the air
enum Of { DROP, THREAD, MIST }

var world: Valley:
	set(w): world = w; _lay()
var _blots := MultiMesh.new()
var _blot := 0
var _blot_paint := ShaderMaterial.new()
var _thread_paint := ShaderMaterial.new()
var _threads := MultiMesh.new()
var _thread := 0
var _now := 0.0            # seconds, as slowly as the fight runs
var _falls: Array[Array] = [] # what is still in the air and will leave a blot: when, x, z, size, which way
var _wounds: Array[Dictionary] = [] # what blood still shoots out of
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
	var sheet := PlaneMesh.new(); sheet.size = Vector2.ONE; sheet.subdivide_width = 5; sheet.subdivide_depth = 5
	_blot_paint.shader = load("res://src/shaders/blot.gdshader"); _field(_blots, sheet, _blot_paint, BLOTS, true); _lay()
	_thread_paint.shader = load("res://src/shaders/spray.gdshader"); _thread_paint.render_priority = 1; _field(_threads, QuadMesh.new(), _thread_paint, THREADS, false)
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


## The blots lie on the ground of the valley he is in
func _lay() -> void:
	if world and world.ground_picture(): _blot_paint.set_shader_parameter("ground", world.ground_picture()); _blot_paint.set_shader_parameter("every", world.step())


## How much of it the player wants to see: 0 none, 1 as in the films
static func bloody() -> float:
	return { "off": 0.0, "less": .45 }.get(Settings.values.blood, 1.0)


## One thread, drop or wisp, thrown from `at` with `v` metres a second, `wide` metres from its middle to its side
func _throw(at: Vector3, v: Vector3, wide: float, of: Of, lasts: float, late := 0.0) -> void:
	var drag := 3.2 if of == Of.MIST else .7
	_threads.set_instance_transform(_thread, Transform3D(Basis(v, Vector3(_now + late, lasts, wide), Vector3(randf(), of, drag)), at)); _thread = (_thread + 1) % THREADS


## Where something thrown comes down, and when: [seconds, place, speed there]; nothing when it takes too long
func _comes_down(at: Vector3, v: Vector3) -> Array:
	var p := at
	for k in 40:
		v.y -= 9.8 * .05; v *= 1.0 - .7 * .05; p += v * .05
		if p.y <= world.height(p.x, p.z): return [(k + 1) * .05, p, v]
	return []


func _spill(at: Vector3, v: Vector3, size: float, late := 0.0) -> void:
	var q := _comes_down(at, v)
	if q: _falls.append([_now + late + q[0], q[1].x, q[1].z, size, q[2]])


## A cut: a sheet of it torn off along the way the blade went
func blood(at: Vector3, along: Vector3, much: float) -> void:
	much *= bloody()
	if much <= 0.0: return
	var way := along.normalized(); var across := way.cross(Vector3.UP).normalized(); var over := across.cross(way)
	for k in int(46 * much):
		# the sheet: fast in its middle, slow at its edges, and all of it nearly in one plane
		var a := randfn(0.0, .34); var v := (way * cos(a) + over * sin(a)) * randf_range(2.2, 7.5) * (1.1 - absf(a) * .6) + across * randfn(0.0, .35) + Vector3(0, .5, 0); var late := randf() * .05
		var thread := randf() < .62
		_throw(at + v * .012, v, randf_range(.012, .030) if thread else randf_range(.004, .010), Of.THREAD if thread else Of.DROP, randf_range(.35, .8) if thread else 1.1, late)
		if randf() < .42: _spill(at, v, randf_range(.07, .24), late)
	for k in int(10 * much): _throw(at, way * randf_range(.8, 3.5) + Vector3(randfn(0, .5), randfn(.3, .4), randfn(0, .5)), randf_range(.05, .11), Of.MIST, randf_range(.35, .7), randf() * .06)


## Blood shoots out of a wound under pressure, as in the old films: it pulses, and dies down within `seconds`.
## `from` gives the place and the way out of the body, [] once there is nobody left. `force`: metres a second at first
func gush(from: Callable, seconds: float, force: float) -> void:
	if bloody() <= 0.0: return
	_wounds.append({ from = from, t = 0.0, long = seconds * lerpf(.4, 1.0, bloody()), force = force, left = 0.0, seed = randf() * 99.0 })
	if _wounds.size() > 8: _wounds.pop_front()


func _bleed(dt: float) -> void:
	for w in _wounds:
		var q: Array = w.from.call() if w.from.is_valid() else []; w.t += dt
		if q.is_empty() or w.t > w.long: w.t = INF; continue
		var left: float = 1.0 - w.t / w.long; var beat := .62 + .38 * pow(.5 + .5 * cos(w.t * TAU * 2.1), 1.5); var press: float = pow(left, .7) * beat
		w.left += dt * (220.0 + 620.0 * press) * bloody(); var n := int(w.left); w.left -= n; var out: Vector3 = q[1].normalized()
		var across := out.cross(Vector3(.1, .3, .9)).normalized(); var over := across.cross(out)
		for k in n:
			var late := -randf() * dt; var s: float = w.t + late
			# the jet wanders a little and frays at its edge
			var wind := across * (sin(s * 9.0 + w.seed) * .07 + randfn(0.0, .055 + .05 * (1.0 - press))) + over * (sin(s * 13.0 + w.seed * 2.0) * .06 + randfn(0.0, .07))
			var v: Vector3 = (out + wind) * w.force * press * randf_range(.72, 1.06); var kind := randf()
			if kind < .66: _throw(q[0], v, randf_range(.014, .042) * (.6 + .5 * press), Of.THREAD, randf_range(.5, 1.0), late)
			elif kind < .90: _throw(q[0], v * 1.05 + Vector3(randfn(0, .4), randfn(0, .4), randfn(0, .4)), randf_range(.004, .012), Of.DROP, 1.4, late)
			else: _throw(q[0] + out * .05, v * .8, randf_range(.05, .12) * (.5 + press), Of.MIST, randf_range(.5, 1.0), late)
			if randf() < .07: _spill(q[0], v, randf_range(.10, .42) * (.6 + .5 * press), late)
	_wounds = _wounds.filter(func(w: Dictionary) -> bool: return w.t < INF)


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
	for k in int(22 * bloody()):
		var at := blade[0].lerp(blade[1], randf_range(.35, 1.0)); var v := swing.normalized() * randf_range(2.5, 7.0) + Vector3(randfn(0, .3), randf_range(0, 1.4), randfn(0, .3))
		_throw(at, v, randf_range(.004, .009) if k % 3 else randf_range(.010, .018), Of.DROP if k % 3 else Of.THREAD, .9)
		if k % 2: _spill(at, v, randf_range(.05, .13))


func sparks(at: Vector3, away: Vector3, n: int) -> void:
	for k in n:
		_sparks.append({ p = at, v = (away * randf_range(.5, 3.5) + Vector3(randf_range(-1, 1), randf_range(-.4, 1.4), randf_range(-1, 1)) * 2.6), t = randf_range(.12, .38) })
	_flash.position = at + Vector3(0, .1, 0); _flash.light_energy = minf(8.0, n * .35)


## A blot on the ground, `size` metres wide, splashed the way `v` it came
func blot(x: float, z: float, size: float, v := Vector3.ZERO) -> void:
	if bloody() <= 0.0: return
	var way := Vector3(v.x, 0, v.z); var fast := way.length(); way = way / fast if fast > .2 else Vector3.BACK.rotated(Vector3.UP, randf() * TAU)
	var long := clampf(1.0 + fast / maxf(1.5, absf(v.y)) * .55, 1.0, 2.6)
	_mark(x, z, Basis(way.cross(Vector3.DOWN) * size * 1.5, Vector3.UP, way * size * 1.5 * long), Color(randf(), _now, 0, 0))


## The pool that spreads under somebody who lies there, in `seconds`
func pool(x: float, z: float, size: float, seconds: float) -> void:
	if bloody() > 0.0: _mark(x, z, Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * size * lerpf(.6, 1.0, bloody())), Color(randf(), _now, 1, seconds))


func _mark(x: float, z: float, b: Basis, how: Color) -> void:
	_blots.set_instance_transform(_blot, Transform3D(b, Vector3(x, world.height(x, z), z))); _blots.set_instance_custom_data(_blot, how); _blot = (_blot + 1) % BLOTS


func clear() -> void:
	for k in BLOTS: _blots.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * .0001), Vector3(0, -50, 0)))
	_falls.clear(); _wounds.clear(); for k in THREADS: _threads.set_instance_transform(k, Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO))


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
	_now += dt; _bleed(dt); _blot_paint.set_shader_parameter("now", _now); _thread_paint.set_shader_parameter("now", _now)
	for q in _falls: if q[0] <= _now: blot(q[1], q[2], q[3], q[4])
	_falls = _falls.filter(func(q: Array) -> bool: return q[0] > _now)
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
