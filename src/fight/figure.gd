class_name Figure
extends Node3D
## One man: his mesh, everything he carries, and the movements recorded for him. The graphics chip
## reads the positions straight from a picture, so any number of them costs the processor nothing.

const FPS := 30.0
const SHEATH := { "ronin": 29, "duelist": 29, "shield": 37, "spear": 26, "brute": 27, "chain": 27, "bow": 32 }  ## his scabbard, a rod along its y
const LOOSE := 1.7            ## how far it turns in the belt
const SINK := .18            ## on a slope he stands lower by that part of it, or the leg downhill would grow; the shader has it too
const TRUNK := .17            ## metres from the middle of his trunk that his own blade keeps when he is down
const SOLE := .035            ## metres his soles are thinner than the recordings take them to be: so much lower he is drawn while he stands
const PLAIN := 16.0          ## metres from which on the simple shape does
const MADE := { "hero": "isaku", "lying": "isaku", "ronin": "ronin", "duelist": "basket", "spear": "armor", "shield": "armor", "brute": "big", "bow": "archer", "chain": "ninja" } ## bodies that bring their own cloth: tools/paper-crane-export/meshy.gd
## What hangs on his body and not on his sword: from, to, and the part of LivingBody that carries it
const HUNG := { "hero": [[18, 19, 1], [20, 20, 0], [21, 56, 2], [68, 93, 1]], "ronin": [[29, 29, 0]], "duelist": [[29, 29, 0]], "spear": [[26, 27, 0]],
	"shield": [[18, 25, 13], [37, 37, 0]], "brute": [[27, 28, 0]], "bow": [[31, 31, 1], [32, 33, 0]], "chain": [[24, 24, 13], [27, 28, 0], [29, 35, 13]] }
const GRIP := { "hero": 57, "ronin": 18, "duelist": 18, "spear": 25, "shield": 26, "brute": 24, "chain": 25 } ## the wood of the hilt or the shaft, for hands that can close
const REACH := { "spear": 1.3, "brute": 1.0, "chain": .5 } ## metres from the middle of it a hand may hold on to it; for a hilt .2
const FISTS := { "shield": Vector2(1, 0), "bow": Vector2(1, 1), "chain": Vector2(1, 0) } ## left, right: closed round something that is no shaft
const LONG := { "spear": 1.9, "brute": 1.1, "chain": .5, "bow": .8 } ## and how far what has no blade goes beyond his right hand
const BARE := ["hero", "ronin"] ## whose models have a face to be hidden; the others wear cloth or a basket over it
const LIFT := { "ronin": 12.0, "spear": 18.0, "shield": 18.0, "brute": 13.0, "bow": 13.0, "chain": 13.0, "duelist": 6.0 } ## how much brighter dark cloth is made than in its picture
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
var slope := Vector2.ZERO  ## how the ground rises to his left and ahead of him: his feet go with it
var full := false          ## a blow takes all of him, not only his muscles: he staggers, falls, gets up and limps by himself
var man: LivingMover       ## has him while he does; null: he moves as recorded
var wounds := PackedFloat32Array([0, 0, 0, 0, 0, 0]) ## how bad, 0 to 1, each of LivingMover.WOUNDS is
var hat: WornHat           ## with the body; stays behind when it has come off

var _who: String
var _gear: Array[Transform3D] = []     # what he carries, seen from the part it hangs on
var _on: Array[int] = []
var _grip: SwordHold
var _point := Vector3.ZERO             # of his blade, seen from the hand that holds it; ZERO: it is not drawn
var _lay := Quaternion.IDENTITY        # how the sword turns in his fist so that the blade lies on the ground, not in it
var _rests := Quaternion.IDENTITY       # the share of it that the ground has
var _aside := 0.0                      # 0 to 1: how far the blade is turned away from him, so that he does not lie on it with it through him
var _turns_out := 0.0                       # 1 or -1: to which side of his trunk
var _slack := 0.0                      # 1: he is down, and his scabbard hangs as it likes
var _aims := Vector3.ZERO              # while he goes by himself: where to, metres a second
var _ease := 0.0                       # 1: the recording has him back
var _knees := 9.0                      # seconds since a blow that brings him to his knee
var _info: Dictionary
var _fine: Mesh
var _shade: MeshInstance3D
var _low := 1.0                        # 1: his soles are on the ground
var _simple: Mesh
var _was := Vector3.ZERO
var _fresh := 1.0
var _tail := Vector3.INF               # the end of his scabbard, once he has let go of everything
var _swings := Vector3.ZERO
var _held: Array[Transform3D] = []     # where he was when a blend was cut short, seen from himself
var _blend := .12
var _cliff := false                    # he was on a rock when he died
var _before: Array[Transform3D] = []   # and a thirtieth of a second before, when that is known: how fast he goes
var _placed: Array[Transform3D] = []   # where his parts were put last, in the world, while he is neither recorded nor has a body: see place()
static var _learned := {}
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
	mat.set_shader_parameter("masked", not who in BARE); mat.set_shader_parameter("grip", GRIP.get(who, -1)); mat.set_shader_parameter("reach", REACH.get(who, .2)); mat.set_shader_parameter("fists", FISTS.get(who, Vector2.ZERO)); mat.set_shader_parameter("skin_light", LIFT.get(who, 0.0)); mesh.material_override = mat
	mesh.custom_aabb = AABB(Vector3(-3, -.5, -3), Vector3(6, 4, 6))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	var shade := mesh.duplicate() as MeshInstance3D; _shade = shade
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
		# cut short on the way from one movement to another, he goes on from where he is
		var here: Array[Transform3D] = []
		if _placed:
			# he was not recorded until now: the recording takes him from where he is
			rotation.y = yaw; var home := _home().affine_inverse()
			if blend > 0.0: for m in _placed: here.append(home * m)
			_placed = []; mat.set_shader_parameter("loose", body != null)
		elif _fresh < 1.0 and blend > 0.0: here = _seen()
		_held = here
		if _held and not mat.get_shader_parameter("loose"): _send(_held)
		mat.set_shader_parameter("broken", not _held.is_empty()); _was = _row(); _fresh = 0.0 if blend > 0.0 else 1.0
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
	mat.set_shader_parameter("fresh", smoothstep(0.0, 1.0, _fresh)); mat.set_shader_parameter("slope", slope)
	rotation.y = yaw; _stand()
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye: mesh.mesh = _simple if eye.global_position.distance_squared_to(global_position) > PLAIN * PLAIN else _fine


# Whoever stands or walks has his soles on the ground; lying, riding or on a rock he is where he is
func _stand() -> void:
	var high := 1.0 if body == null else smoothstep(.35, .75, body.parts[LivingBody.Part.PELVIS].origin.y - position.y)
	_low = move_toward(_low, 1.0 if _afoot() and (_who in MADE or _who == "raizo") else 0.0, .1); var y := -SOLE * _low * high * (1.14 if _who == "raizo" else 1.0)
	if not is_equal_approx(mesh.position.y, y): mesh.position.y = y; _shade.position.y = y


func _afoot() -> bool: return true


func done() -> bool:
	return time * FPS >= _info.clips[clip][1] - 1


## How far the recorded movement itself carries him between two moments, in the world
func carried(from: float, to: float) -> Vector3:
	var a := _moved(from); var b := _moved(to)
	return Basis(Vector3.UP, yaw) * Vector3(b.x - a.x, 0, b.y - a.y)


## Hilt and point of his sword in the world
func blade() -> PackedVector3Array:
	var b: Array = _info.blade.get(clip, [])
	if b.is_empty() and LONG.has(_who):
		# a shaft does not lie across the fist the way a hilt does: it points where it points
		var p := pose(); var h := p[LivingBody.Part.HAND_R]; var way := h.basis.z.normalized()
		if GRIP.has(_who): var y := p[GRIP[_who]].basis.y.normalized(); way = y if y.dot(way) > 0.0 else -y
		return [h.origin, h.origin + way * LONG[_who]]
	if b.is_empty():
		return [_home().origin + Vector3.UP, _home().origin + Vector3.UP]
	var q: Array = b[mini(int(_frame()), b.size() - 1)]
	return [_home() * Vector3(q[0], q[1], q[2]), _home() * Vector3(q[3], q[4], q[5])]


func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


# Where he is in the world, also while he is in none yet
func _home() -> Transform3D:
	return global_transform if is_inside_tree() else transform


## Where every part of him is in the world, `back` seconds ago
func pose(back := 0.0) -> Array[Transform3D]:
	return _placed.duplicate() if _placed else recorded(back)


## The same as the recording has it, also when he is somewhere else by now
func recorded(back := 0.0) -> Array[Transform3D]:
	var o := _seen(back); var home := _home()
	for q in o.size():
		o[q].origin.y += _rise(o[q].origin); o[q] = home * o[q]
	return o


## How much higher the slope puts this point of him: his feet all of it, his trunk nothing
func _rise(p: Vector3) -> float:
	var low := 1.0 - smoothstep(.1, .95, p.y)
	return slope.dot(Vector2(p.x, p.z)) * low - SINK * slope.length() * (1.0 - low)


## The same as recorded, seen from himself, as if the ground were flat
func _seen(back := 0.0) -> Array[Transform3D]:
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
			if mix_ < 1.0 and not _held: m[k] = lerpf(lerpf(a[int(_was.x) * wide + at], a[int(_was.y) * wide + at], _was.z), m[k], mix_)
		var t := Transform3D(Basis(Vector3(m[0], m[4], m[8]), Vector3(m[1], m[5], m[9]), Vector3(m[2], m[6], m[10])), Vector3(m[3], m[7], m[11]))
		o.append(_mixed(_held[q], t, mix_) if mix_ < 1.0 and _held else t)
	return o


## From now on his parts are where they are put, in the world, and no recording moves him
func put(parts: Array[Transform3D]) -> void:
	var home := _home().affine_inverse(); var o: Array[Transform3D] = []
	for m in parts: o.append(home * m)
	_send(o); mat.set_shader_parameter("loose", true)


## The same for a movement that is worked out picture by picture, until the next play(). A blow he feels goes on top of it
func place(parts: Array[Transform3D]) -> void:
	_placed = parts; _before = []; put(parts)


func _send(parts: Array[Transform3D]) -> void:
	var a := PackedVector4Array(); a.resize(288)
	for q in parts.size():
		var m := parts[q]
		for k in 3: a[q * 3 + k] = Vector4(m.basis.x[k], m.basis.y[k], m.basis.z[k], m.origin[k])
	mat.set_shader_parameter("live", a)


## His hat is no longer on his head but there, in the world
func put_hat(at: Transform3D) -> void:
	var m := _home().affine_inverse() * at; var a := PackedVector4Array()
	for k in 3: a.append(Vector4(m.basis.x[k], m.basis.y[k], m.basis.z[k], m.origin[k]))
	mat.set_shader_parameter("hat", a); mat.set_shader_parameter("lost", true); mesh.custom_aabb = AABB(m.origin, Vector3.ZERO).merge(AABB(Vector3(-3, -.5, -3), Vector3(6, 4, 6))).grow(.4)


# ---------------------------------------------------------------- on his own feet

## Out of the recording: from here on he keeps his balance himself, from the pose he is in. `speed` he has, metres a second
func _let_go(speed: Vector3) -> void:
	if man: return
	_embody()
	if _learned.is_empty(): _learned = LivingMover.known()
	var info: Dictionary = rules.data.body
	man = LivingMover.new(body.parts, world.height, _room, _learned); man.adopt(speed); body = man.body
	body._tune.merge({ hold = info.hold, grip = info.grip, wake = info.wake, dying = info.dying }, true)
	_grip = SwordHold.new(); man.senses.append(_grip); _ease = 0.0


## Struck or thrown back: what becomes of it is up to his feet
func _stagger(where: Vector3, push: Vector3) -> void:
	_let_go(_speed()); man.wounds = wounds.duplicate(); man.push(where, push); _ease = 0.0


## How fast he goes as he is told, metres a second
func _speed() -> Vector3: return Vector3.ZERO


## Metres to the next wall for somebody on his own feet; the other man is one
func _room(x: float, z: float) -> float:
	var r := _rival(); var w: float = world.wall(x, z)
	return w if r == null or not r.up() else minf(w, Vector2(x - r.position.x, z - r.position.z).length() - .22)


func _rival() -> Figure: return null


## Metres to the next wall for somebody who falls. Who falls off a rock has none in it: he goes down it
func _beside(x: float, z: float) -> float:
	return 9.0 if _cliff and world.kind(x, z) != Valley.Kind.THING else world.wall(x, z)


## Stands by himself, or as recorded: not on his way down, lying, or getting up
func up() -> bool:
	return man == null or man.state == LivingMover.State.ON


## A leg is so bad that he limps
func lame() -> bool:
	return full and maxf(wounds[4], wounds[5]) > .25


## Which part of him a blade from `a` to `b` goes through: an index of LivingMover.WOUNDS
func _place(a: Vector3, b: Vector3) -> int:
	const L := preload("res://addons/living_bodies/living_body.gd"); var p: PackedVector3Array = body.points if body else L.outline(pose().slice(0, 18), position); var best := 3; var least := INF
	for q: Array in [[0, L.SHO_L, L.ELB_L], [0, L.ELB_L, L.HAN_L], [1, L.SHO_R, L.ELB_R], [1, L.ELB_R, L.HAN_R], [2, L.HEAD, L.HEAD], [3, L.SHO_L, L.HIP_L], [3, L.SHO_R, L.HIP_R], [4, L.HIP_L, L.KNE_L], [4, L.KNE_L, L.ANK_L], [5, L.HIP_R, L.KNE_R], [5, L.KNE_R, L.ANK_R]]:
		var near := Geometry3D.get_closest_points_between_segments(a, b, p[q[1]], p[q[2]] + Vector3(0, .001, 0)); var d: float = near[0].distance_to(near[1]) - L.THICK[q[1]]
		if d < least: least = d; best = q[0]
	return best


func _wound(place: int, much: float) -> void:
	wounds[place] = minf(1.0, wounds[place] + much)


## One picture of him on his own feet. The recording goes with him, so that it can have him back wherever he stands
func _alone(now: Array[Transform3D], look: float, dt: float) -> void:
	var p := LivingBody.outline(now.slice(0, 18), blade()[1]); var ahead := LivingBody._torso(p, true).z; var twist := wrapf(atan2(ahead.x, ahead.z) - yaw, -PI, PI)
	var off := (p[LivingBody.HIP_L] + p[LivingBody.HIP_R]) * .5 - position; var was := yaw
	_grip.wish = p; man.wounds = wounds.duplicate(); man.want = _aims; man.face = look + twist; man.tick(dt)
	if _ease > 0.0: return
	yaw = man.yaw - twist; off = off.rotated(Vector3.UP, yaw - was); position = Vector3(man.at.x - off.x, 0, man.at.z - off.z); position.y = world.height(position.x, position.z); rotation.y = yaw


# ---------------------------------------------------------------- his weight

## From here on he has weight and muscles, and starts in the pose he is in
func _embody() -> void:
	var now := pose(); var info: Dictionary = rules.data.body
	if hat == null: hat = WornHat.new(now[LivingBody.Part.HEAD], info.hat[0], info.hat[1], info.hat[2], world.height, _beside)
	if body: return
	body = LivingBody.new(now.slice(0, 18), (_before if _placed and _before else pose(1.0 / FPS)).slice(0, 18), blade()[1], { hold = info.hold, grip = info.grip, wake = info.wake, dying = info.dying }, world.height, _beside)
	if _cliff: body.step = 9.0; hat.step = 9.0
	# as he holds it in this movement, not halfway there from the last one
	var keep := _fresh; _fresh = 1.0; now = pose(); var end := blade()[1]; _fresh = keep; _gear.clear(); _on.clear(); _ease = 0.0; _lay = Quaternion.IDENTITY; _rests = _lay; _slack = 0.0; _aside = 0.0; _turns_out = 0.0; _point = now[LivingBody.Part.HAND_R].affine_inverse() * end
	var sword := -1
	for q in range(18, now.size()):
		var on := -1
		for h: Array in HUNG.get(_who, []): if q >= h[0] and q <= h[1]: on = h[2]
		if on < 0:
			# drawn or not: its first piece tells
			if sword < 0: sword = LivingBody.Part.HAND_R if LONG.has(_who) or now[q].origin.distance_to(now[LivingBody.Part.HAND_R].origin) < .2 else LivingBody.Part.PELVIS
			on = sword
		_on.append(on); _gear.append(now[on].affine_inverse() * now[q])
	if sword != LivingBody.Part.HAND_R: _point = Vector3.ZERO


## Hurt, but on his feet. `where` the blade met him, and how fast that part of him is thrown
func _ache(where: Vector3, push: Vector3, heavy: bool) -> void:
	if full: _stagger(where, push * rules.data.full.push); return
	_embody(); body.follow(pose().slice(0, 18), blade()[1], 0.0); body.hit(where, push * rules.data.body.hurt, rules.data.body.sore); _knees = 0.0 if heavy else 9.0; _ease = 0.0


## Steel stopped by steel: it runs up his arms, and he feels it down to his feet
func _jar(where: Vector3, way: Vector3) -> void:
	if man: man.push(where, way * rules.data.body.jar); _ease = 0.0; return
	_embody(); body.follow(pose().slice(0, 18), blade()[1], 0.0); body.hit(where, way * rules.data.body.jar); _ease = 0.0


## His muscles let go
func _drop(where: Vector3, push: Vector3, quiet := false) -> void:
	_embody()
	if man: man.die(); man = null
	elif not quiet: body.follow(pose().slice(0, 18), blade()[1], 0.0)
	_placed = []; body.hit(where, push, 0.0 if quiet or push.length() > 3.0 else 2.0); body.die(push.length() > 3.0)


## One picture of him while he has a body. `busy`: he is about something, and the recording takes him back.
## `others`: those he may come to lie on
func _flesh(dt: float, dead: bool, busy: bool, others: Array) -> void:
	var now: Array[Transform3D] = []
	if body.resting and hat.resting: return
	body.heap.clear()
	for f: Ronin in others: if f != self and f.state == "dead" and f.position.distance_squared_to(position) < 9.0 and f.lies(): body.heap.append(f.outline())
	if man and not dead: _alone(pose(), atan2(_rival().position.x - position.x, _rival().position.z - position.z) if _rival() else yaw, dt); now = pose()
	elif not dead:
		now = pose(); body.follow(now.slice(0, 18), blade()[1], dt)
		var k: Array = rules.data.body.kneel; _knees += dt; body.kneel = smoothstep(k[0], k[1], _knees) * (1.0 - smoothstep(k[2], k[3], _knees))
	if man == null: body.tick(dt)
	var all := body.parts.duplicate(); all[LivingBody.Part.CLOTH] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	if dead: var hips := body.parts[0].origin; position = Vector3(hips.x, world.height(hips.x, hips.z), hips.z)
	else:
		# when he is about something, and when the pain is over, the recording has him back
		if up() and (busy or _ease > 0.0 and man or (man._shaken <= 0.0 and not lame() and man.go.distance_to(_speed()) < rules.data.full.steady if man else body.calm())): _ease += dt / (.24 if man else .16)
		# he loses his balance on the way back into it: the fall has him, or the two would part
		elif man and not up(): _ease = maxf(0.0, _ease - dt / .1)
		if _ease >= 1.0:
			body = null; man = null; mat.set_shader_parameter("loose", false)
			if _placed: put(_placed)
			elif _held: _send(_held)
			return
		if _ease > 0.0: for q in LivingBody.Part.CLOTH: all[q] = _between(all[q], now[q], smoothstep(0.0, 1.0, _ease))
	if man or dead: _rest_blade(all[LivingBody.Part.HAND_R], dt); _slack = move_toward(_slack, float(dead or not up()), dt * 3.0)
	# what he carries stays in the hand, whichever way the hand turns back
	for k in _gear.size():
		var g := _gear[k]
		if _ease > 0.0 and not dead: g = _mixed(g, now[_on[k]].affine_inverse() * now[18 + k], smoothstep(0.0, 1.0, _ease))
		g = all[_on[k]] * g
		if (man or dead) and _on[k] == LivingBody.Part.HAND_R: var fist: Vector3 = all[_on[k]].origin; var q := Basis(Quaternion.IDENTITY.slerp(_lay, 1.0 - smoothstep(0.0, 1.0, _ease))); g = Transform3D(q * g.basis, fist + q * (g.origin - fist))
		all.append(g)
	if SHEATH.has(_who):
		var worn: Transform3D = all[SHEATH[_who]]
		if dead: all[SHEATH[_who]] = _dangle(worn, dt)
		elif _slack > 0.0: all[SHEATH[_who]] = _between(worn, _dangle(worn, dt), smoothstep(0.0, 1.0, _slack))
		else: _tail = Vector3.INF
	put(all)


## The ground is harder than his grip: a blade that would go into it turns in his fist until it lies on it
func _rest_blade(fist: Transform3D, dt: float) -> void:
	_rests = _rests.slerp(Quaternion.IDENTITY, 1.0 - exp(-dt * 6.0)); var held_ := fist * _point - fist.origin; var long := held_.length(); _lay = _rests
	if _point == Vector3.ZERO or long < .1: return
	# a hand that bears him on the ground has the sword lying under it, not pointing at the sky
	var flat := Vector3(held_.x, 0, held_.z); var lies := _slack * (1.0 - smoothstep(.12, .30, fist.origin.y - world.height(fist.origin.x, fist.origin.z))) * smoothstep(.05, .30, flat.length() / long); var hug := Quaternion.IDENTITY
	if LONG.has(_who) and not man:
		# a shaft is too heavy for a dead hand: wherever it points, it tips over, away from him
		var out := fist.origin - body.points[LivingBody.HIP_L]; out.y = 0.0; flat += out.normalized() * long * .3; lies = _slack
	if lies > 0.0: hug = hug.slerp(Quaternion(held_.normalized(), _above((flat.normalized() + Vector3.DOWN) * long * .7, fist.origin).normalized()), lies); held_ = hug * held_
	var aside := _off_him(held_, fist.origin, dt); var way := _rests * (aside * held_)
	var over := _above(way, fist.origin); if over != way: _rests = Quaternion(way.normalized(), over.normalized()) * _rests
	_lay = _rests * aside * hug


## The blade `way` from his fist as the ground lets it lie
func _above(way: Vector3, fist: Vector3) -> Vector3:
	var long := way.length(); var flat := Vector3(way.x, 0, way.z); flat = flat.normalized() if flat.length() > .02 * long else forward(); var least := -1.0
	for k: float in [.35, .7, 1.0]: var p := fist + flat * long * k; least = maxf(least, (world.height(p.x, p.z) + .03 - fist.y) / (long * k))
	least = clampf(least, -1.0, .9)
	return way if way.y / long >= least else (flat * sqrt(1.0 - least * least) + Vector3.UP * least) * long


## Down, his blade does not go through his own trunk: it turns in his fist, out on the side his hand is nearer to
func _off_him(way: Vector3, fist: Vector3, dt: float) -> Quaternion:
	var p := body.points; var hips := (p[LivingBody.HIP_L] + p[LivingBody.HIP_R]) * .5; var head := p[LivingBody.HEAD]; var need := 0.0; var out := (head - hips).cross(Vector3.UP); if out.length() < .1: out = forward().cross(Vector3.UP)
	out = out.normalized(); _turns_out = 1.0 if (fist - Geometry3D.get_closest_point_to_segment_uncapped(fist, hips, head)).dot(out) + .04 * _turns_out > 0.0 else -1.0; out *= _turns_out
	var from := way.normalized(); var turn := Quaternion(from, out) if from.dot(out) > -.999 else Quaternion(Vector3.UP, PI)
	var free := func(k: float) -> bool:
		var to := _above(Quaternion.IDENTITY.slerp(turn, k) * way, fist); var near := Geometry3D.get_closest_points_between_segments(fist + to * .15, fist + to, hips, head); return near[0].distance_to(near[1]) > TRUNK
	if man and up(): _aside = maxf(0.0, _aside - dt * 2.5)
	elif free.call(_aside):
		# back only as far as nothing of him is in the way: under him and beside him are both free, but not what lies between
		var less := maxf(0.0, _aside - dt * 2.0); if free.call(less): _aside = less
	else:
		need = _aside
		while need < 1.0 and not free.call(need): need += .08
		_aside = move_toward(_aside, minf(need, 1.0), dt * 14.0)
	return Quaternion.IDENTITY.slerp(turn, _aside)


## The empty scabbard is only stuck through his belt: when he lies, it lies too
func _dangle(m: Transform3D, dt: float) -> Transform3D:
	var root := m.origin - m.basis.y * .25; var stiff := m.basis.y * .75; var long := stiff.length()
	if _tail == Vector3.INF: _tail = root + stiff; _swings = Vector3.ZERO
	var was := _tail; _swings = (_swings + Vector3(0, -9.81, 0) * dt) * exp(-dt * 3.0); _tail += _swings * dt
	for k in 2:
		_tail = root + (_tail - root).normalized() * long; _tail.y = maxf(_tail.y, world.height(_tail.x, _tail.z) + .03)
	var off := stiff.angle_to(_tail - root)
	if off > LOOSE: _tail = root + stiff.rotated(stiff.cross(_tail - root).normalized(), LOOSE)
	if dt > 0.0: _swings = ((_tail - was) / dt).limit_length(6.0)
	var turn := Basis(Quaternion(stiff.normalized(), (_tail - root).normalized()))
	return Transform3D(turn * m.basis, root + turn * (m.origin - root))


static func _between(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return Transform3D(Basis(a.basis.orthonormalized().get_rotation_quaternion().slerp(b.basis.orthonormalized().get_rotation_quaternion(), k)).scaled_local(a.basis.get_scale().lerp(b.basis.get_scale(), k)), a.origin.lerp(b.origin, k))


static func _mixed(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return Transform3D(Basis(a.basis.x.lerp(b.basis.x, k), a.basis.y.lerp(b.basis.y, k), a.basis.z.lerp(b.basis.z, k)), a.origin.lerp(b.origin, k))


## On his head, or wherever it went
func _hat(dt: float, dead: bool) -> void:
	if body: hat.heap.assign([body.points] + body.heap)
	if body or not hat.worn: hat.tick(dt, body.parts[LivingBody.Part.HEAD] if body else hat.at)
	if not hat.worn and (not dead or not body.resting or not hat.resting): put_hat(hat.at)


## Whole again, with his hat on: nothing of a blow or a fall is left
func mend() -> void:
	_placed = []; _cliff = false; _tail = Vector3.INF; body = null; man = null; wounds.fill(0.0); hat = null; mat.set_shader_parameter("loose", false); mat.set_shader_parameter("lost", false); mesh.custom_aabb = AABB(Vector3(-3, -.5, -3), Vector3(6, 4, 6))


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
