class_name Effects
extends Node3D
## What a blow leaves behind: blood in the air and on the ground, sparks, sounds, a moment of stillness.

const BLOTS := 384

var world: FarmWorld
var _blots := MultiMesh.new()
var _blot := 0
var _drops: Array[Dictionary] = []
var _flying := MultiMesh.new()
var _sparks: Array[Dictionary] = []
var _glints := MultiMesh.new()
var _flash := OmniLight3D.new()
var _sounds := {}
var _voices: Array[AudioStreamPlayer] = []
var _turn := 0
var _drums: AudioStreamPlayer
var _still := 0.0
var _slow := 0.0
var _slow_by := .35


func _init(w: FarmWorld) -> void:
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
	_flash.omni_range = 5.0; _flash.light_energy = 0.0; _flash.light_color = Color(1, .92, .8)
	add_child(_flash)
	for f in ResourceLoader.list_directory("res://assets/audio/"):
		var n := f.get_basename()
		if n.contains("_"):
			var k := n.left(n.rfind("_"))
			if not _sounds.has(k): _sounds[k] = []
			_sounds[k].append(load("res://assets/audio/" + f))
	for k in 14:
		var v := AudioStreamPlayer.new(); add_child(v); _voices.append(v)
	if AudioServer.get_bus_index("Music") < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	for n: Array in [["insects", -17.0], ["wind", -19.0], ["fight", -60.0]]:
		var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n[0]); s.loop = true
		var v := AudioStreamPlayer.new(); v.stream = s; v.volume_db = n[1]; add_child(v); v.play()
		_drums = v
	_drums.bus = "Music"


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


## The drums come in while there is a fight, and go when it is over
func drums(on: bool, dt: float) -> void:
	_drums.volume_db = move_toward(_drums.volume_db, -14.0 if on else -60.0, dt * (45.0 if on else 14.0))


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
	_flash.light_energy = maxf(0.0, _flash.light_energy - real * 45.0)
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


func _along(v: Vector3, wide: float, long: float) -> Basis:
	var y := v.normalized() if v.length() > .01 else Vector3.UP
	var x := y.cross(Vector3(.3, .1, .9)).normalized()
	return Basis(x * wide, y * long, x.cross(y) * wide)
