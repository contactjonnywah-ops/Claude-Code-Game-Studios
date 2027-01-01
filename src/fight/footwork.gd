class_name Footwork
extends RefCounted
## His feet while he holds the sword up against somebody. They stay where they are put; when he has moved too far from one of them it
## takes a short, low step, first the one that leads, then the other after it, and they never cross. Arms and sword stay as recorded.

const P := LivingBody.Part
const L := preload("res://addons/living_bodies/living_body.gd")
const ANKLE := .11              ## height of it over the sole
const APART := Vector2(.18, .14) ## metres each foot stands at least to its side of the middle, and before or behind it

var touched := 0                ## feet that came down in this picture
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## where each stands, or is going to, on the ground
var swing: Array[float] = [1.0, 1.0] ## 0 to 1: on its way; from 1 on it stands

var _ground: Callable
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _way: Array[float] = [0.0, 0.0] # which way each points
var _way_from: Array[float] = [0.0, 0.0]
var _long := .2
var _sway := Vector3.ZERO
var _lean := Vector3.ZERO
var _v := Vector3.ZERO
var _flex: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


## `now`: all his parts in the world as he raises the sword. `ground`: its height at x, z
func _init(now: Array[Transform3D], ground: Callable) -> void:
	_ground = ground
	for e in 2: feet[e] = _down(now[P.FOOT_L + e].origin); _way[e] = _points(now, e)


# Where foot `e` belongs: as recorded, but wide enough to take a blow, the left one ahead
func _home(now: Array[Transform3D], e: int) -> Vector3:
	var mid := (now[P.FOOT_L].origin + now[P.FOOT_R].origin) * .5; var x := now[P.CHEST].basis.x; x.y = 0.0; x = x.normalized(); var z := x.cross(Vector3.UP); var out := 1.0 - 2.0 * e
	return mid + x * out * APART.x + z * out * APART.y


func _down(p: Vector3) -> Vector3:
	return Vector3(p.x, _ground.call(p.x, p.z), p.z)


func _points(now: Array[Transform3D], e: int) -> float:
	var z := now[P.FOOT_L + e].basis.z; return atan2(z.x, z.z)


## One picture. `now`: how he is recorded, in the world; `v`: how fast he really moves, metres a second. Gives back the same with legs that walk
func tick(dt: float, now: Array[Transform3D], v: Vector3) -> Array[Transform3D]:
	v.y = 0.0; touched = 0; _v = _v.lerp(v, 1.0 - exp(-dt * 14.0)); var fast := _v.length()
	for e in 2:
		if swing[e] >= 1.0: continue
		swing[e] += dt / _long
		if swing[e] >= 1.0: touched += 1
	if swing[0] >= 1.0 and swing[1] >= 1.0: _next(now, fast)
	var o := now.duplicate(); var at: Array[Vector3] = []; var up := [0.0, 0.0]
	for e in 2:
		var u := clampf(swing[e], 0.0, 1.0); var w := smoothstep(0.0, 1.0, u); var flat := _from[e].lerp(feet[e], w); var s := sin(PI * w)
		at.append(_down(flat) + Vector3.UP * (.04 * s)); up[e] = s * (1.0 - u)
	# his weight goes over the foot that stands, and he sinks a little while he goes
	var mid := (now[P.FOOT_L].origin + now[P.FOOT_R].origin) * .5; var mean := (at[0] + at[1]) * .5; var on := mean - mid; on.y = 0.0
	for e in 2: if swing[e] < 1.0: on += (at[1 - e] - at[e]).limit_length(.4) * Vector3(.07, 0, .07)
	var goal := on.limit_length(.10) * .55 + Vector3(0, -.035 * minf(1.0, fast) - .012 * sin(PI * clampf(minf(swing[0], swing[1]), 0.0, 1.0)), 0)
	_sway = _sway.lerp(goal, 1.0 - exp(-dt * 12.0)); _lean = _lean.lerp(_v.limit_length(2.0) * .045, 1.0 - exp(-dt * 7.0))
	var hips := now[P.PELVIS].origin; var tilt := Basis(Vector3.UP.cross(_lean).normalized(), _lean.length()) if _lean.length() > .001 else Basis()
	var by := Transform3D(tilt, hips + _sway - tilt * hips); var hang := now[P.PELVIS].affine_inverse()
	# nobody's leg grows: where the ground falls away he goes down with it
	for r in 3:
		for e in 2:
			var d := at[e] + Vector3.UP * ANKLE - by * now[P.THIGH_L + e].origin; var far := d.length() - Gait.BONE * 1.985
			if far > 0.0: by.origin += d.normalized() * far
	for q in o.size():
		if q == P.CLOTH: o[q].basis.z -= _v * .05
		elif q < P.CLOTH and (q in [P.THIGH_L, P.THIGH_R, P.SHIN_L, P.SHIN_R, P.FOOT_L, P.FOOT_R]): continue
		else: o[q] = by * now[q]
	var was := L.outline(now.slice(0, 18), Vector3.ZERO); var p := L.outline(o.slice(0, 18), Vector3.ZERO)
	for e in 2:
		var u := clampf(swing[e], 0.0, 1.0); var way := lerp_angle(_way_from[e], _way[e], smoothstep(0.0, 1.0, u)); var foot := Basis(Vector3.UP, way) * Basis(Vector3.RIGHT, .55 * up[e])
		var hip: Vector3 = o[P.PELVIS] * (hang * now[P.THIGH_L + e].origin); var ankle := at[e] + Vector3.UP * ANKLE + foot * Vector3(0, 0, -.11) + Basis(Vector3.UP, way) * Vector3(0, 0, .11) + Vector3.UP * .11 * sin(.55 * up[e])
		ankle = hip + (ankle - hip).limit_length(Gait.BONE * 1.99); var front := Vector3(sin(way), 0, cos(way))
		p[L.HIP_L + e] = hip; p[L.ANK_L + e] = ankle; p[L.KNE_L + e] = Gait._bend(hip, ankle, Gait.BONE, front + now[P.PELVIS].basis.x.normalized() * .18 * (1.0 - 2.0 * e)); p[L.TOE_L + e] = ankle + foot * L.TOE
		o[P.FOOT_L + e] = Transform3D(foot, ankle)
	var old := L.limbs(was, [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] as Array[Vector3]); var plain := L.limbs(p, _flex)
	for e in 2:
		for q: Array in [[P.THIGH_L, L.HIP_L], [P.SHIN_L, L.KNE_L]]: o[q[0] + e] = Transform3D(plain[q[0] + e] * (old[q[0] + e] as Basis).inverse() * now[q[0] + e].basis.orthonormalized(), p[q[1] + e])
	return o


func _next(now: Array[Transform3D], fast: float) -> void:
	var t := clampf(.24 / (.5 + fast * .6), .14, .24); var best := -1; var most := .07 if fast > .15 else .05; var ahead := _v / maxf(fast, .01)
	for e in 2:
		var off := _home(now, e) - feet[e]; off.y = 0.0; var much := off.length() + absf(wrapf(_points(now, e) - _way[e], -PI, PI)) * .22
		# the one that leads goes first
		if fast > .15: much = off.dot(ahead) + .25 * much + .05 * signf((feet[e] - feet[1 - e]).dot(ahead))
		if much > most: most = much; best = e
	if best < 0: return
	var to := _home(now, best) + (_v * (t + .13)).limit_length(.38); var other := feet[1 - best]; var side := now[P.CHEST].basis.x.normalized() * (1.0 - 2.0 * best); side.y = 0.0
	# not across the other, and not onto it
	var room := (to - other).dot(side); if room < .20: to += side * (.20 - room)
	_from[best] = feet[best]; _way_from[best] = _way[best]; _way[best] = _points(now, best); feet[best] = _down(to); swing[best] = 0.0; _long = t
