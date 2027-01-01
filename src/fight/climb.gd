class_name Climb
extends RefCounted
## How he goes up a rock. Nothing of it is recorded: each hand and each foot takes hold of the rock as it is there, and stays
## on that hold until he has gone past it. One hand or foot moves at a time, the next one only when that one has nearly
## arrived: a hand, the foot across from it, the other hand, the other foot. His trunk hangs between them, and as steep as the rock is.

const P := LivingBody.Part
const L := preload("res://addons/living_bodies/living_body.gd")
const HANDS := 2                ## limbs 0 and 1 are the feet, 2 and 3 the hands; left before right
const MIDDLE := .55             ## metres from where he counts as being, up the rock, to the place under his hips
const FAR := [Vector2(.18, -.62), Vector2(.35, .80)] ## where a foot and a hand like to be from there: aside, and up the rock
const LEG := Gait.BONE * 1.985
const ARMS := Gait.ARM * 1.985
const FINGERS := .085           ## from the wrist to what the hand holds
const LEAP := .34               ## seconds a leap lasts
const SOLE := Vector3(0, -.10, .165) ## from the ankle to the tip of the sandal
const ORDER := { 3: 0, 0: 2, 2: 1, 1: 3 } ## who follows whom

var touched := 0                ## how many hands and feet have taken hold in this picture
var flex: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var holds: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] ## what each of them holds, or is on its way to
var swing: Array[float] = [0.0, 0.0, 0.0, 0.0] ## 0 to 1: on its way; from 1 on it holds

var _ground: Callable
var _rest: Array[Transform3D]   # how what he carries sits on him
var _on: Dictionary
var _start: Array[Transform3D]  # where all of him was when he reached for the rock
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _long: Array[float] = [.30, .36, .20, .26] # seconds each takes on its way
var _arc := .10
var _n := Vector3.UP
var _u := Vector3.FORWARD
var _hips: Vector3
var _seat: Quaternion
var _ribs: Quaternion
var _look: Quaternion
var _v := Vector3.ZERO
var _last := 1
var age := 0.0                 ## seconds since he took hold of the rock
var _leaps := false
var _haste := 0.0               # 1: in a leap, and for a moment after it: his hips keep up with him
var _dice := RandomNumberGenerator.new()


## `start`: all his parts in the world as he reaches for it. `rest`, `on`: a pose with the sword away, seen from himself, and which part each
## carried thing hangs on. `ground`: height of the rock at x, z
func _init(start: Array[Transform3D], rest: Array[Transform3D], on: Dictionary, ground: Callable, at: Vector3) -> void:
	_start = start; _rest = rest; _on = on; _ground = ground; _dice.seed = 7
	_hips = start[P.PELVIS].origin; _seat = _turn(start[P.PELVIS]); _ribs = _turn(start[P.CHEST]); _look = _turn(start[P.HEAD])
	_feel(at, 1.0); var mid := _onto(at + _u * MIDDLE)
	for k in 4: _from[k] = start[P.FOOT_L + k].origin if k < HANDS else start[P.HAND_L + k - HANDS].origin; holds[k] = _onto(mid + _wish(k))


static func _turn(m: Transform3D) -> Quaternion:
	return m.basis.orthonormalized().get_rotation_quaternion()


## The place on the rock nearest to `p`
func _onto(p: Vector3) -> Vector3:
	for k in 5:
		var f: float = p.y - _ground.call(p.x, p.z); var g := _tilt(p, .12); p -= Vector3(-g.x, 1, -g.y) * f / (1.0 + g.length_squared())
	return Vector3(p.x, _ground.call(p.x, p.z), p.z)


func _tilt(p: Vector3, r: float) -> Vector2:
	return Vector2(_ground.call(p.x + r, p.z) - _ground.call(p.x - r, p.z), _ground.call(p.x, p.z + r) - _ground.call(p.x, p.z - r)) / (2.0 * r)


# Which way the rock looks where his body is, and which way is up it
func _feel(at: Vector3, much: float) -> void:
	var g := _tilt(at, .5); var up := Vector3(g.x, 0, g.y)
	if up.length() > .05: var q := at + up.normalized() * .9 / sqrt(1.0 + g.length_squared()); g = g * .5 + _tilt(q, .5) * .5
	_n = _n.slerp(Vector3(-g.x, 1, -g.y).normalized(), much).normalized()
	var flat := Vector3(-_n.x, 0, -_n.z); if flat.length() < .04: flat = _u
	_u = (flat - _n * flat.dot(_n)).normalized()


# From under his hips to where hand or foot `k` would best be
func _wish(k: int) -> Vector3:
	var f: Vector2 = FAR[k / 2]; return _n.cross(_u) * f.x * (1.0 - 2.0 * (k % 2)) + _u * f.y


## One picture. `at`: where he counts as being, on the rock; `v`: metres a second along it; `leap`: how fast he throws himself,
## and ZERO when he does not.
## Gives back all his parts in the world
func tick(dt: float, at: Vector3, v: Vector3, leap := Vector3.ZERO) -> Array[Transform3D]:
	age += dt; touched = 0; _feel(at, 1.0 - exp(-dt * 8.0)); _v = _v.lerp(v, 1.0 - exp(-dt * 10.0))
	var mid := _onto(at + _u * MIDDLE); var steep := smoothstep(.70, 1.25, acos(clampf(_n.y, -1, 1))); var side := _n.cross(_u) # to his left
	var flies := leap != Vector3.ZERO
	if flies and not _leaps:
		# both hands at once, the feet push off a moment later
		for k in 4: _go(k, mid + _wish(k) + leap * LEAP, .37 if k >= HANDS else .36); swing[k] = 0.0 if k >= HANDS else -.20
		_arc = .16
	_leaps = flies; _haste = 1.0 if flies else move_toward(_haste, 0.0, dt * 4.0)
	for k in 4:
		if swing[k] >= 1.0: continue
		swing[k] += dt / _long[k]
		if swing[k] >= 1.0: touched += 1; _arc = .09
	if not flies: _next(mid, v)
	# ---- the trunk: it hangs between what holds it
	var mean := Vector3.ZERO; var feet := 0.0
	for k in 4: mean += (_now(k) - mid - _wish(k)) * .25
	for k in 2: feet += (_now(k) - mid - _wish(k)).dot(_u) * .5
	var breath := sin(age * 2.3) * (1.0 - minf(1.0, _v.length() * 2.0)); var off := lerpf(.47, .37, steep) + (.08 if flies else 0.0) + breath * .006
	var busy := _busy(); var lean := 0.0; if busy >= 0 and busy < 4: lean = -(1.0 - 2.0 * (busy % 2)) * (.055 if busy < HANDS else .040) # away from what lets go
	var to := mid + _n * off + _u * clampf(feet * .35, -.10, .10) + side * (lean + clampf(mean.dot(side) * .7, -.10, .10))
	_hips = _hips.lerp(to, 1.0 - exp(-dt * (13.0 + 40.0 * _haste)))
	var back := lerpf(.10, .15, steep); var spine := (_u * cos(back) + _n * sin(back)).normalized(); var stand := Basis(side, spine, side.cross(spine))
	var high := clampf((_now(2) - _now(3)).dot(_u), -.5, .5); var low := clampf((_now(0) - _now(1)).dot(_u), -.5, .5); var calm := 1.0 - exp(-dt * 9.0)
	_ribs = _ribs.slerp((Basis(_n, -high * .42) * Basis(_u, -high * .34) * Basis(side, breath * .012) * stand).get_rotation_quaternion(), calm)
	_seat = _seat.slerp((Basis(_n, -low * .30) * Basis(_u, high * .16) * stand).get_rotation_quaternion(), calm)
	# he looks at what he reaches for, else where he goes; hanging still, here and there
	var eye := -_n * .8 + _v.limit_length(1.0) * .5 + _u * .25
	if busy >= HANDS: eye = (holds[busy] - _hips - _ribs * Vector3(0, .71, 0)).normalized() + _u * .1
	elif _v.length() < .15: eye += side * .7 * sin(age * .55) + _u * .35 * sin(age * .37 + 1.0)
	eye = eye.normalized(); var ahead := -_n; var off_ := ahead.angle_to(eye); if off_ > .75: eye = ahead.slerp(eye, .75 / off_)
	var x := spine.cross(eye).normalized(); _look = _look.slerp(Basis(x, eye.cross(x), eye).get_rotation_quaternion(), 1.0 - exp(-dt * 6.0))
	return _body(mid, side, steep, smoothstep(0.0, .38, age))


# Which limb is on its way; the one that has longer to go
func _busy() -> int:
	var o := -1
	for k in 4: if swing[k] < 1.0 and (o < 0 or swing[k] < swing[o]): o = k
	return o


func _next(mid: Vector3, v: Vector3) -> void:
	var on := 0; var least := 1.0
	for k in 4: if swing[k] < 1.0: on += 1; least = minf(least, swing[k])
	if on > 1 or least < .62: return
	var fast := v.length(); var best := -1; var most := .13 if fast > .1 else .20; var t := clampf(.40 / (.55 + fast), .17, .42)
	for k in 4:
		if swing[k] < 1.0: continue
		var off := mid + _wish(k) - holds[k]; off -= _n * off.dot(_n); var much := off.length()
		if fast > .1: much = off.dot(v / fast) + .3 * much + (.10 if ORDER[_last] == k else 0.0)
		if _root(k).distance_to(_wrist(k, holds[k])) > (LEG if k < HANDS else ARMS) * 1.01: much += .5
		if much > most: most = much; best = k
	if best < 0: return
	_go(best, mid + _wish(best) + (v * (t + .15)).limit_length(.46) + (_n.cross(_u) * _dice.randf_range(-.05, .05) + _u * _dice.randf_range(-.05, .04)), t); _last = best


func _go(k: int, to: Vector3, t: float) -> void:
	_from[k] = _now(k); holds[k] = _onto(to); swing[k] = 0.0; _long[k] = t


# Where hand or foot `k` is now: the hold, not the wrist
func _now(k: int) -> Vector3:
	if swing[k] >= 1.0: return holds[k]
	var u := clampf(swing[k], 0.0, 1.0); var w := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	return _from[k].lerp(holds[k], w) + _n * _arc * pow(sin(PI * w), .8) * (1.0 if k >= HANDS else .8)


func _root(k: int) -> Vector3:
	var out := 1.0 - 2.0 * (k % 2)
	if k < HANDS: return _hips + _seat * Vector3(out * .10, -.03, 0)
	# a shoulder goes up with its arm
	var sho := _hips + _ribs * Vector3(out * .19, .46, 0); return sho + _u * .045 * smoothstep(.0, .4, (_now(k) - sho).dot(_u))


# Where wrist or ankle is when the hand or the tip of the sandal is at `p`
func _wrist(k: int, p: Vector3) -> Vector3:
	if k >= HANDS: return p - _fingers(k) * FINGERS + _n * .035
	return p - _foot(k) * SOLE


func _fingers(k: int) -> Vector3:
	return (_u - _n.cross(_u) * .22 * (1.0 - 2.0 * (k % 2)) - _n * .10).normalized()


# A foot stands on its toes: nearly level on a wall, along the rock where that is flat, and turned out a little
func _foot(k: int) -> Basis:
	var tilt := minf(acos(clampf(_n.y, -1, 1)) * .62, .50); var flat := Vector3(-_n.x, 0, -_n.z); flat = flat.normalized() if flat.length() > .03 else _u
	flat = flat.rotated(Vector3.UP, .30 * (1.0 - 2.0 * (k % 2))); var z := flat * cos(tilt) + Vector3.UP * sin(tilt); var x := Vector3.UP.cross(z).normalized()
	var held := Basis(x, z.cross(x), z); if swing[k] >= 1.0 or swing[k] <= 0.0: return held
	return held * Basis(Vector3.RIGHT, .55 * sin(PI * swing[k])) # on its way the toes hang


func _body(mid: Vector3, side: Vector3, steep: float, on: float) -> Array[Transform3D]:
	var ends: Array[Vector3] = []
	for k in 4: ends.append(_wrist(k, _now(k)))
	# what holds does not let go: his hips come along
	for r in 4:
		for k in 4:
			if swing[k] < 1.0: continue
			var d := ends[k] - _root(k); var far := d.length() - (LEG if k < HANDS else ARMS)
			if far > 0.0: _hips += d.normalized() * far * .5
	var p := PackedVector3Array(); p.resize(L.COUNT); p[L.HEAD] = _hips + _ribs * Vector3(0, .70, .02)
	for k in 4:
		var e := k % 2; var out := side * (1.0 - 2.0 * e); var root := _root(k); var end := root + (ends[k] - root).limit_length(LEG if k < HANDS else ARMS)
		if k < HANDS:
			p[L.HIP_L + e] = root; p[L.ANK_L + e] = end; p[L.TOE_L + e] = end + _foot(k) * L.TOE
			p[L.KNE_L + e] = _clear(root, end, Gait.BONE, out * lerpf(.55, .95, steep) + _u * .45 - _n * lerpf(.35, .05, steep), mid, .10)
		else:
			p[L.SHO_L + e] = root; p[L.HAN_L + e] = end; p[L.ELB_L + e] = _clear(root, end, Gait.ARM, out * .55 - _u * .75 + _n * .30, mid, .07)
	p[L.TIP] = p[L.HAN_R]
	var o: Array[Transform3D] = []; o.resize(P.CLOTH + 1); var plain := L.limbs(p, flex)
	o[P.PELVIS] = Transform3D(Basis(_seat), _hips); o[P.CHEST] = Transform3D(Basis(_ribs), _hips); o[P.HEAD] = Transform3D(Basis(_look), p[L.HEAD])
	for q: Array in Gait.HANGS: for e in 2: o[q[0] + e] = Transform3D(plain[q[0] + e], p[q[1] + e])
	# palms on the rock, fingers up it
	for e in 2: o[P.HAND_L + e].basis = L.turned(L.ARM * Vector3(1.0 - 2.0 * e, 1, 1), _fingers(HANDS + e), -_n)
	var blow := Basis(Vector3.ZERO, Vector3.ZERO, -_v * .05 + Vector3.DOWN * .03 * steep); o[P.CLOTH] = Transform3D(blow, Vector3.ZERO)
	if on < 1.0: for q in P.CLOTH: o[q] = Figure._between(_start[q], o[q], on)
	for q in range(P.CLOTH + 1, _rest.size()):
		var g: Transform3D = o[_on[q]] * _rest[_on[q]].affine_inverse() * _rest[q]; o.append(Figure._mixed(_start[q], g, on) if on < 1.0 else g)
	return o


# The joint between two bones, towards `to`, but not into the rock
func _clear(a: Vector3, b: Vector3, bone: float, to: Vector3, mid: Vector3, room: float) -> Vector3:
	var j := Gait._bend(a, b, bone, to)
	for r in 5:
		if (j.y - _ground.call(j.x, j.z)) * _n.y > room: break
		to = to.normalized() + _n * .35; j = Gait._bend(a, b, bone, to)
	return j
