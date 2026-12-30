class_name Figure
extends Node3D
## One man: his mesh, everything he carries, and the movements recorded for him. The graphics chip
## reads the positions straight from a picture, so any number of them costs the processor nothing.

const FPS := 30.0
const PLAIN := 16.0          ## metres from which on the simple shape does
const MADE := { "hero": "isaku", "lying": "isaku", "ronin": "ronin" } ## bodies that bring their own cloth: tools/paper-crane-export/meshy.gd
## What hangs on his body and not on his sword: from, to, and the part of LivingBody that carries it
const HUNG := { "hero": [[18, 19, 1], [20, 20, 0], [21, 56, 2], [68, 93, 1]], "ronin": [[29, 29, 0]] }
const GRIP := { "hero": 57, "ronin": 18 } ## the wood of the hilt, for hands that can close
const LIFT := { "ronin": 12.0 } ## how much brighter dark cloth is made than in its picture
const SHADER := preload("res://src/shaders/figure.gdshader")

var mesh := MeshInstance3D.new()
var mat := ShaderMaterial.new()
var yaw := 0.0
var clip := ""
var time := 0.0
var speed := 1.0
var rules: FightRules
var world: Valley
var fx: Effects
var body: LivingBody       ## his weight and muscles, after a blow; null: he is a recording
var hat: WornHat           ## with the body; stays behind when it has come off

var _who: String
var _gear: Array[Transform3D] = []     # what he carries, seen from the part it hangs on
var _on: Array[int] = []
var _ease := 0.0                       # 1: the recording has him back
var _knees := 9.0                      # seconds since a blow that brings him to his knee
var _info: Dictionary
var _fine: Mesh
var _simple: Mesh
var _was := Vector3.ZERO
var _fresh := 1.0
var _blend := .12
static var _books := {}
static var _sheets := {}           # the recorded movements once more, for the processor


## `who`: hero or ronin, after the files in assets/common
func _init(who: String) -> void:
	_who = who
	if not _books.has(who):
		_books[who] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/common/%s.json" % who))
	_info = _books[who]
	_fine = load("res://assets/common/%s.res" % who); _simple = load("res://assets/common/%s_shade.res" % who); mesh.mesh = _fine
	mat.shader = SHADER
	mat.set_shader_parameter("moves", load("res://assets/common/%s_moves.res" % who))
	mat.set_shader_parameter("stuff", load("res://assets/common/tex/stuff.png"))
	if who in MADE: for k: String in ["color", "normal", "rough"]: mat.set_shader_parameter("skin_" + k, load("res://assets/common/tex/%s_%s.png" % [MADE[who], k]))
	mat.set_shader_parameter("grip", GRIP.get(who, -1)); mat.set_shader_parameter("skin_light", LIFT.get(who, 0.0)); mesh.material_override = mat
	mesh.custom_aabb = AABB(Vector3(-3, -.5, -3), Vector3(6, 4, 6))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	var shade := mesh.duplicate() as MeshInstance3D
	shade.mesh = _simple
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(shade)


## Starts a movement, or lets it run on when it already does. `at`: seconds into it.
func play(n: String, blend := .12, how_fast := 1.0, at := 0.0, again := false) -> void:
	if not _info.clips.has(n): n = _instead(n)
	speed = how_fast
	if clip == n and not again:
		return
	if clip:
		# shortcut: a blend cut short jumps to its nearer movement; keep the mixed pose if it ever shows
		_was = _row(); _fresh = 0.0 if blend > 0.0 else 1.0
	clip = n; time = at; _blend = maxf(blend, .001)


## Not every man has every movement of his own
func _instead(n: String) -> String:
	for q: String in [n.left(n.rfind("_")) if n.count("_") > 1 else n, "e_die" if "die" in n else "e_open", "e_stance", "stance"]:
		if _info.clips.has(q): return q
	return _info.clips.keys()[0]


func has(n: String) -> bool:
	return _info.clips.has(n)


## Puts on colours: robe, trousers, trim, hair, scarf
func wear(c: Array, bare := false, seed_ := 0.0) -> void:
	for k in 5: mat.set_shader_parameter(["robe", "pants", "trim", "hair", "scarf"][k], Vector3(c[k][0], c[k][1], c[k][2]))
	mat.set_shader_parameter("bare", float(bare)); mat.set_shader_parameter("seed", seed_)


## The time is given in, so that a frozen blow freezes him too
func advance(dt: float) -> void:
	time += dt * speed
	_fresh = minf(1.0, _fresh + dt / _blend)
	mat.set_shader_parameter("now", _row())
	mat.set_shader_parameter("was", _was)
	mat.set_shader_parameter("fresh", smoothstep(0.0, 1.0, _fresh))
	rotation.y = yaw
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye: mesh.mesh = _simple if eye.global_position.distance_squared_to(global_position) > PLAIN * PLAIN else _fine


func done() -> bool:
	return time * FPS >= _info.clips[clip][1] - 1


## How far the recorded movement itself carries him between two moments, in the world
func carried(from: float, to: float) -> Vector3:
	var a := _moved(from); var b := _moved(to)
	return Basis(Vector3.UP, yaw) * Vector3(b.x - a.x, 0, b.y - a.y)


## Hilt and point of his sword in the world
func blade() -> PackedVector3Array:
	var b: Array = _info.blade.get(clip, [])
	if b.is_empty():
		return [global_position + Vector3.UP, global_position + Vector3.UP]
	var q: Array = b[mini(int(_frame()), b.size() - 1)]
	return [global_transform * Vector3(q[0], q[1], q[2]), global_transform * Vector3(q[3], q[4], q[5])]


func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


## Where every part of him is in the world, `back` seconds ago
func pose(back := 0.0) -> Array[Transform3D]:
	var tex: Texture2D = mat.get_shader_parameter("moves")
	if not _sheets.has(tex):
		var im := tex.get_image(); im.convert(Image.FORMAT_RGBAF); _sheets[tex] = [im.get_data().to_float32_array(), im.get_width()]
	var a: PackedFloat32Array = _sheets[tex][0]; var wide: int = _sheets[tex][1] * 4
	var keep := time; time = maxf(0.0, time - back * speed); var now := _row(); time = keep
	var mix_ := smoothstep(0.0, 1.0, _fresh); var o: Array[Transform3D] = []; var m := PackedFloat32Array(); m.resize(12)
	for q in wide / 12:
		for k in 12:
			var at := q * 12 + k
			m[k] = lerpf(a[int(now.x) * wide + at], a[int(now.y) * wide + at], now.z)
			if mix_ < 1.0: m[k] = lerpf(lerpf(a[int(_was.x) * wide + at], a[int(_was.y) * wide + at], _was.z), m[k], mix_)
		o.append(global_transform * Transform3D(Basis(Vector3(m[0], m[4], m[8]), Vector3(m[1], m[5], m[9]), Vector3(m[2], m[6], m[10])), Vector3(m[3], m[7], m[11])))
	return o


## From now on his parts are where they are put, in the world, and no recording moves him
func put(parts: Array[Transform3D]) -> void:
	var home := global_transform.affine_inverse(); var a := PackedVector4Array(); a.resize(288)
	for q in parts.size():
		var m := home * parts[q]
		for k in 3: a[q * 3 + k] = Vector4(m.basis.x[k], m.basis.y[k], m.basis.z[k], m.origin[k])
	mat.set_shader_parameter("live", a); mat.set_shader_parameter("loose", true)


## His hat is no longer on his head but there, in the world
func put_hat(at: Transform3D) -> void:
	var m := global_transform.affine_inverse() * at; var a := PackedVector4Array()
	for k in 3: a.append(Vector4(m.basis.x[k], m.basis.y[k], m.basis.z[k], m.origin[k]))
	mat.set_shader_parameter("hat", a); mat.set_shader_parameter("lost", true); mesh.custom_aabb = AABB(m.origin, Vector3.ZERO).merge(AABB(Vector3(-3, -.5, -3), Vector3(6, 4, 6))).grow(.4)


# ---------------------------------------------------------------- his weight

## From here on he has weight and muscles, and starts in the pose he is in
func _embody() -> void:
	var now := pose(); var info: Dictionary = rules.data.body
	if hat == null: hat = WornHat.new(now[LivingBody.Part.HEAD], info.hat[0], info.hat[1], info.hat[2], world.height, world.wall)
	if body: return
	body = LivingBody.new(now.slice(0, 18), pose(1.0 / FPS).slice(0, 18), blade()[1], { hold = info.hold, grip = info.grip, wake = info.wake, dying = info.dying }, world.height, world.wall)
	# as he holds it in this movement, not halfway there from the last one
	var keep := _fresh; _fresh = 1.0; now = pose(); _fresh = keep; _gear.clear(); _on.clear(); _ease = 0.0
	var sword := -1
	for q in range(18, now.size()):
		var on := -1
		for h: Array in HUNG.get(_who, []): if q >= h[0] and q <= h[1]: on = h[2]
		if on < 0:
			# drawn or not: its first piece tells
			if sword < 0: sword = LivingBody.Part.HAND_R if now[q].origin.distance_to(now[LivingBody.Part.HAND_R].origin) < .2 else LivingBody.Part.PELVIS
			on = sword
		_on.append(on); _gear.append(now[on].affine_inverse() * now[q])


## Hurt, but on his feet. `where` the blade met him, and how fast that part of him is thrown
func _ache(where: Vector3, push: Vector3, heavy: bool) -> void:
	_embody(); body.follow(pose().slice(0, 18), blade()[1], 0.0); body.hit(where, push * rules.data.body.hurt, rules.data.body.sore); _knees = 0.0 if heavy else 9.0; _ease = 0.0


## His muscles let go
func _drop(where: Vector3, push: Vector3, quiet := false) -> void:
	_embody()
	if not quiet: body.follow(pose().slice(0, 18), blade()[1], 0.0)
	body.hit(where, push, 0.0 if quiet or push.length() > 3.0 else 2.0); body.die(push.length() > 3.0)


## One picture of him while he has a body. `busy`: he is about something, and the recording takes him back.
## `others`: those he may come to lie on
func _flesh(dt: float, dead: bool, busy: bool, others: Array) -> void:
	var now: Array[Transform3D] = []
	if body.resting and hat.resting: return
	body.heap.clear()
	for f: Ronin in others: if f != self and f.state == "dead" and f.position.distance_squared_to(position) < 9.0 and f.lies(): body.heap.append(f.outline())
	if not dead:
		now = pose(); body.follow(now.slice(0, 18), blade()[1], dt)
		var k: Array = rules.data.body.kneel; _knees += dt; body.kneel = smoothstep(k[0], k[1], _knees) * (1.0 - smoothstep(k[2], k[3], _knees))
	body.tick(dt)
	var all := body.parts.duplicate(); all[LivingBody.Part.CLOTH] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for k in _gear.size(): all.append(all[_on[k]] * _gear[k])
	if dead: var hips := body.parts[0].origin; position = Vector3(hips.x, world.height(hips.x, hips.z), hips.z)
	else:
		# when he is about something, and when the pain is over, the recording has him back
		if busy or body.calm(): _ease += dt / .16
		if _ease >= 1.0: body = null; mat.set_shader_parameter("loose", false); return
		if _ease > 0.0: for q in all.size(): if q != LivingBody.Part.CLOTH: all[q] = _between(all[q], now[q], smoothstep(0.0, 1.0, _ease))
	put(all)


static func _between(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return Transform3D(Basis(a.basis.x.lerp(b.basis.x, k), a.basis.y.lerp(b.basis.y, k), a.basis.z.lerp(b.basis.z, k)), a.origin.lerp(b.origin, k))


## On his head, or wherever it went
func _hat(dt: float, dead: bool) -> void:
	if body: hat.heap.assign([body.points] + body.heap)
	if body or not hat.worn: hat.tick(dt, body.parts[LivingBody.Part.HEAD] if body else hat.at)
	if not hat.worn and (not dead or not body.resting or not hat.resting): put_hat(hat.at)


## Whole again, with his hat on: nothing of a blow or a fall is left
func mend() -> void:
	body = null; hat = null; mat.set_shader_parameter("loose", false); mat.set_shader_parameter("lost", false); mesh.custom_aabb = AABB(Vector3(-3, -.5, -3), Vector3(6, 4, 6))


func _frame() -> float:
	var c: Array = _info.clips[clip]
	return fposmod(time * FPS, c[3]) if c.size() > 3 else clampf(time * FPS, 0.0, c[1] - 1)


func _row() -> Vector3:
	var c: Array = _info.clips[clip]
	var f := _frame(); var i := floorf(f)
	return Vector3(c[0] + i, c[0] + minf(i + 1, c[1] - 1), f - i)


func _moved(t: float) -> Vector2:
	var m: Array = _info.clips[clip][2]
	var f := clampf(t * FPS, 0, m.size() - 1); var i := int(f); var j := mini(i + 1, m.size() - 1)
	return Vector2(m[i][0], m[i][1]).lerp(Vector2(m[j][0], m[j][1]), f - i)
