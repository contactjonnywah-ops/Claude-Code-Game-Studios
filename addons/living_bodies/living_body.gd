class_name LivingBody
extends LoosePoints
## A body with weight, muscles and joints that stop where joints stop.
## Alive, his muscles follow a pose given with follow(): a blow numbs them, he sways, steps to keep his
## balance, holds the wound, or goes down on a knee and gets up. Dead, they let go, and he comes to rest
## on whatever is there: a slope, a wall, somebody else.

enum Part { PELVIS, CHEST, HEAD, ARM_L, ARM_R, FOREARM_L, FOREARM_R, THIGH_L, THIGH_R, SHIN_L, SHIN_R, SLEEVE_L, SLEEVE_R, HAND_L, HAND_R, FOOT_L, FOOT_R, CLOTH }
enum { HIP_L, HIP_R, SHO_L, SHO_R, HEAD, ELB_L, ELB_R, HAN_L, HAN_R, KNE_L, KNE_R, ANK_L, ANK_R, TOE_L, TOE_R, TIP, COUNT }

const ROLL := 1.2                       ## how far the thigh rolls in the hip once he has let go: the tangent of it
const HELD := .17                       ## and as long as his muscles hold it
const TOE := Vector3(0, -.06, .15)      ## of the foot, from the ankle
const SHIN := Vector3(.028, -.429, .012) ## of the left ankle from the knee, and about the knee from the hip
const ARM := Vector3(.232, -.174, 0)    ## of the left elbow from the shoulder, and of the hand from the elbow
const WAIST := .70                      ## radians the shoulders turn on the hips
const TURN := .16                       ## radians a knee may turn round its thigh within one picture
const ROLL_IN := 1.48                   ## radians the upper arm rolls in the shoulder, the hand towards the belly; less behind him
const ROLL_OUT := 1.20                  ## and away from it; a little more with the arm raised
const PALM_UP := 1.48                   ## radians a forearm turns from the thumb on top: supination
const PALM_DOWN := 1.31                 ## and pronation
const WRIST := Vector2(1.13, .44)       ## radians a wrist bends to the palm or the back of the hand, and sideways
const STRAIN := .35                     ## radians a hand that keeps a sword up on his feet may go past that: recorded swordsmen do
const HEFT: Array[float] = [11, 11, 11, 11, 5, 2.4, 2.4, 1.3, 1.3, 5, 5, 2.2, 2.2, .8, .8, .9]
const THICK: Array[float] = [.12, .12, .10, .10, .12, .05, .05, .045, .045, .07, .07, .06, .06, .035, .035, .012]
## How firmly each point follows the pose
const FIRM: Array[float] = [34, 34, 30, 30, 30, 26, 26, 30, 34, 20, 20, 60, 60, 50, 50, 34]
## What of him somebody else can lie on: from, to, how thick
const LIMBS: Array = [[HIP_L, SHO_L, .11], [HIP_R, SHO_R, .11], [HIP_L, SHO_R, .11], [SHO_L, HEAD, .09], [HIP_L, KNE_L, .085], [HIP_R, KNE_R, .085], [KNE_L, ANK_L, .06], [KNE_R, ANK_R, .06]]
## part, the part it hangs on, the point it starts at and the point it reaches for
const CHAIN: Array = [[Part.HEAD, Part.CHEST, -1, HEAD], [Part.ARM_L, Part.CHEST, SHO_L, ELB_L], [Part.ARM_R, Part.CHEST, SHO_R, ELB_R], [Part.FOREARM_L, Part.ARM_L, ELB_L, HAN_L], [Part.FOREARM_R, Part.ARM_R, ELB_R, HAN_R], [Part.THIGH_L, Part.PELVIS, HIP_L, KNE_L], [Part.THIGH_R, Part.PELVIS, HIP_R, KNE_R], [Part.SHIN_L, Part.THIGH_L, KNE_L, ANK_L], [Part.SHIN_R, Part.THIGH_R, KNE_R, ANK_R], [Part.FOOT_L, Part.SHIN_L, ANK_L, TOE_L], [Part.FOOT_R, Part.SHIN_R, ANK_R, TOE_R], [Part.HAND_R, Part.FOREARM_R, HAN_R, TIP]]

var parts: Array[Transform3D] = []      ## where he is as transforms, ready to draw
var heap: Array[PackedVector3Array] = [] ## those who lie there already
var alive := false                      ## follows a pose
var age := 0.0                          ## seconds since he died
var kneel := 0.0                        ## 1: down on one knee
var sore := 0.0                         ## seconds for which he still holds the wound
var steps := 0                          ## how many he took to keep his balance
var held := HELD                        ## how far his thighs roll now; swimming takes more
var down := false                       ## led, and falling, lying or getting up: his ankles are as limp as the rest
var led := false                        ## a LivingMover puts his feet and keeps his balance: see lead()
var heft: Array[float] = HEFT           ## what each point weighs; next to nothing where a limb is gone
var gone: Array[Vector3i] = []          ## a point that is gone, the one it was cut off at, the one before that

var _tune := { "hold": .28, "grip": 1.1, "brake": 1.2, "calm": .09, "longest": 9.0, "wake": 3.2, "stride": .15, "dying": .7, "topple": 1.5 }
var _down := false
var _seat: Basis
var _ribs: Basis
var _hang: Vector3
var _reach: Array[Vector3] = []
var _own: Array[Basis] = []             # how each part differed from limbs() in the pose he came from
var _flex: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] # which way his knees and elbows look
var _pose := PackedVector3Array()       # as given
var _aim := PackedVector3Array()        # and what he makes of it
var _aim_v := PackedVector3Array()
var afoot := 0.0                        ## 1: led, and on his feet
var _firm := PackedFloat32Array()       # led: how much of each muscle is asked for
var _will := PackedFloat32Array()       # what each muscle does right now, 0 to 1
var _numb := PackedFloat32Array()
var _wound := Vector3(0, .25, .15)      # as his chest sees it
var _held := 0.0
var _eased := 0.0                       # 0 to 1: how far these limits have taken hold since he was struck
var _dt := 0.0                          # how long this picture lasts
var _turn_r := 0.0                      # how far the forearm of his sword hand is turned while he is down
var _free := 0.0                        # 1: he is down or dead, and his arms and hands turn only as far as joints let them
var _brace := false
var _going := 0.0                       # what is left of a dying man, 1 to 0
var _plant: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _swing: Array[float] = [1.0, 1.0]
var _knee := -1


## `now` and `before`: his parts in the world, now and a thirtieth of a second ago
func _init(now: Array[Transform3D], before: Array[Transform3D], tip: Vector3, tune: Dictionary, ground: Callable, wall: Callable) -> void:
	_tune.merge(tune, true); grip = _tune.grip; _heft = PackedFloat32Array(HEFT); _thick = PackedFloat32Array(THICK)
	parts = now.duplicate(); points = outline(now, tip); _set_out(ground, wall)
	var was := outline(before, tip); was[TIP] = points[TIP] + was[HAN_R] - points[HAN_R]
	for k in COUNT: _v[k] = ((points[k] - was[k]) * 30.0).limit_length(5.0)
	_will.resize(COUNT); _numb.resize(COUNT); _aim = points.duplicate(); _aim_v.resize(COUNT)
	for e in 2: _plant[e] = points[ANK_L + e]
	_tie()
	_ribs = _torso(points, false).inverse() * parts[Part.CHEST].basis; _seat = _torso(points, true).inverse() * parts[Part.PELVIS].basis
	_hang = parts[Part.PELVIS].basis.inverse() * (parts[Part.PELVIS].origin - (points[HIP_L] + points[HIP_R]) * .5)
	for c: Array in CHAIN: _reach.append((parts[c[0]].basis.inverse() * (points[c[3]] - _root(points, c))).normalized())
	var plain := limbs(points, _flex); plain[Part.HEAD] = parts[Part.CHEST].basis.orthonormalized()
	for q in parts.size(): _own.append(plain[q].inverse() * parts[q].basis.orthonormalized() if plain.has(q) else Basis())


## The points of somebody in this pose
static func outline(q: Array[Transform3D], tip: Vector3) -> PackedVector3Array:
	var o := PackedVector3Array()
	for k: int in [Part.THIGH_L, Part.THIGH_R, Part.ARM_L, Part.ARM_R, Part.HEAD, Part.FOREARM_L, Part.FOREARM_R, Part.HAND_L, Part.HAND_R, Part.SHIN_L, Part.SHIN_R, Part.FOOT_L, Part.FOOT_R]: o.append(q[k].origin)
	o.append(q[Part.FOOT_L] * TOE); o.append(q[Part.FOOT_R] * TOE); o.append(tip)
	return o


## A blow. `push`: metres a second for what is hit; the rest of him feels less of it.
## `hold`: seconds for which he holds the wound, if he can reach it
func hit(where: Vector3, push: Vector3, hold := 0.0) -> void:
	resting = false; _still = 0.0
	for k in TIP:
		var near := exp(-points[k].distance_squared_to(where) / .12)
		_v[k] += push * lerpf(.12, 1.0, near)
		if k < KNE_L: _numb[k] = maxf(_numb[k], minf(.95, push.length() * .30) * lerpf(.8, 1.0, near))
	if hold <= 0.0: return
	var w := parts[Part.CHEST].affine_inverse() * where
	_wound = Vector3(clampf(w.x, -.12, .14), clampf(w.y, .06, .36), .15); sore = hold; _held = 0.0


## All of him is thrown at once: powder, or a horse. `spin`: the head goes faster than the feet by that part
func fling(push: Vector3, spin := .25) -> void:
	resting = false; _still = 0.0
	for k in COUNT: _v[k] += push * (1.0 + spin * clampf((points[k].y - points[HIP_L].y) * 1.6, -1.0, 1.0)); _numb[k] = .95


## Alive: this is what he wants to look like by now. Call it before tick, once a picture
func follow(now: Array[Transform3D], tip: Vector3, dt: float) -> void:
	var o := outline(now, tip)
	for k in COUNT: _aim_v[k] = ((o[k] - _pose[k]) / dt).limit_length(6.0) if alive and dt > 0.0 else Vector3.ZERO
	if not alive: for e in 2: _plant[e] = points[ANK_L + e]
	_pose = o; _aim = o.duplicate(); alive = true; resting = false


## Alive and led: where each of his points should be by now, and how firmly he goes there, 0 to 1.
## `fast`: how fast these places move, if that is not what lies between the last two
func lead(to: PackedVector3Array, firm: PackedFloat32Array, dt: float, fast := PackedVector3Array()) -> void:
	for k in COUNT: _aim_v[k] = fast[k] if fast else ((to[k] - _pose[k]) / dt).limit_length(9.0) if led and dt > 0.0 else Vector3.ZERO
	_pose = to.duplicate(); _aim = to.duplicate(); _firm = firm; alive = true; led = true; resting = false


## How fast he goes as a whole
func going() -> Vector3:
	var o := Vector3.ZERO; var all := 0.0
	for k in COUNT: o += _v[k] * heft[k]; all += heft[k]
	return o / all


## His muscles let go: the legs first, then the back, the arms last
func die(brace := false) -> void:
	if alive: _going = 1.0; for k in COUNT: _aim_v[k] = Vector3.ZERO
	alive = false; led = false; age = 0.0; _brace = brace; _still = 0.0; _down = false; kneel = 0.0; sore = maxf(sore, 1.5) if sore > 0.0 else 0.0
	for c in _a.size(): if _soft[c] > 0.0: _long[c] = points[_a[c]].distance_to(points[_b[c]])


## Nothing of the blow is left to see
func calm() -> bool:
	return alive and sore <= 0.0 and kneel < .02 and _shock() < .06 and _swing[0] >= 1.0 and _swing[1] >= 1.0


func _shock() -> float:
	return maxf(maxf(_numb[HIP_L], _numb[HIP_R]), maxf(_numb[SHO_L], _numb[SHO_R]))


func _tie() -> void:
	var far := func(a: int, b: int, c: int) -> float: return points[a].distance_to(points[b]) + points[b].distance_to(points[c])
	for q: Array in [[HIP_L, HIP_R], [SHO_L, SHO_R], [HEAD, SHO_L], [HEAD, SHO_R], [SHO_L, ELB_L], [SHO_R, ELB_R], [ELB_L, HAN_L], [ELB_R, HAN_R], [HIP_L, KNE_L], [HIP_R, KNE_R], [KNE_L, ANK_L], [KNE_R, ANK_R], [ANK_L, TOE_L], [ANK_R, TOE_R], [HAN_R, TIP]]: _link(q[0], q[1])
	# the trunk turns and bends a little, and no more
	var back := ((points[SHO_L] + points[SHO_R]) * .5).distance_to((points[HIP_L] + points[HIP_R]) * .5)
	for q: Array in [[SHO_L, HIP_L, .96, 1.12], [SHO_R, HIP_R, .96, 1.12], [SHO_L, HIP_R, 1.04, 1.18], [SHO_R, HIP_L, 1.04, 1.18]]:
		_link(q[0], q[1], LEAST, back * q[2]); _link(q[0], q[1], MOST, back * q[3])
	for q: int in [HIP_L, HIP_R]: _link(HEAD, q, LEAST, back * 1.22)
	for e: int in 2:
		# joints fold only so far
		_link(HIP_L + e, ANK_L + e, LEAST, far.call(HIP_L + e, KNE_L + e, ANK_L + e) * .42); _link(SHO_L + e, HAN_L + e, LEAST, far.call(SHO_L + e, ELB_L + e, HAN_L + e) * .34)
		_link(SHO_L + e, KNE_L + e, LEAST, back * .72); _link(KNE_L + e, TOE_L + e, LEAST, points[KNE_L + e].distance_to(points[ANK_L + e]) * .95); _link(KNE_L + e, TOE_L + e, MOST, points[KNE_L + e].distance_to(points[ANK_L + e]) * 1.25)
		# nor do his limbs go through him
		_link(ELB_L + e, SHO_R - e, LEAST, back * .5); _link(HAN_L + e, HIP_R - e, LEAST, .17); _link(HAN_L + e, HIP_L + e, LEAST, .15); _link(HAN_L + e, SHO_R - e, LEAST, .15); _link(HAN_L + e, HEAD, LEAST, .19); _link(ELB_L + e, HIP_L + e, LEAST, .16)
		# what is left in the muscles
		_link(HIP_L + e, ANK_L + e, SAME, -1.0, 34.0); _link(SHO_L + e, KNE_L + e, SAME, -1.0, 26.0); _link(SHO_L + e, HAN_L + e, SAME, -1.0, 16.0); _link(ELB_L + e, HIP_L + e, SAME, -1.0, 12.0)
	for q: Array in [[KNE_L, KNE_R, .13], [ANK_L, ANK_R, .11], [KNE_L, ANK_R, .12], [KNE_R, ANK_L, .12], [HAN_L, HAN_R, .07]]: _link(q[0], q[1], LEAST, q[2])
	_link(ELB_R, TIP, LEAST, points[HAN_R].distance_to(points[TIP]) * .85)


## Goes on by `dt` seconds. Slow motion stays smooth: what lies between two steps is drawn between them
func tick(dt: float) -> void:
	if resting or dt <= 0.0: return
	_dt = dt; _left = minf(_left + dt, .1); _feel(); _want(dt); _free = move_toward(_free, float(down or not alive), dt * 5.0); _eased = minf(1.0, _eased + dt * 6.0)
	while _left >= STEP: _left -= STEP; _step()
	_draw(_left / STEP)


## What his muscles try to do in this picture
func _want(dt: float) -> void:
	if not alive:
		if _going <= 0.0: return
		_going = maxf(0.0, _going - dt / _tune.dying)
	var fresh := exp(-dt * _tune.wake); sore = maxf(0.0, sore - dt); _held += dt
	for k in COUNT: _numb[k] *= fresh; _will[k] = (1.0 - _numb[k]) * (1.0 - _numb[k])
	if alive and led:
		for k in COUNT: _will[k] *= _firm[k]
		return
	if alive: _balance(dt)
	else:
		# the legs give first, so he sinks before he falls
		var legs := smoothstep(.45, 1.0, _going); var back := smoothstep(.1, .8, _going)
		for k in COUNT: _will[k] *= legs * legs if k < SHO_L or k >= KNE_L and k < TIP else back * .5
		topple(_tune.topple * (1.0 - _going)); for k: int in [SHO_L, SHO_R, HEAD]: _aim[k] -= _shift(); _will[k] = minf(_will[k], .25)
	var chest := parts[Part.CHEST]; var hold := smoothstep(.05, .30, _held) * smoothstep(0.0, .5, sore)
	if hold > 0.0:
		var shift := _shift()
		_aim[HAN_L] = _aim[HAN_L].lerp(chest * _wound - shift, hold); _will[HAN_L] = lerpf(_will[HAN_L], 1.0 if alive else _going, hold); _will[ELB_L] *= 1.0 - .8 * hold
		var ahead := chest.basis.z; ahead.y = 0.0
		for k: int in [SHO_L, SHO_R, HEAD]: _aim[k] += (ahead * .07 + Vector3(0, -.03, 0)) * hold
	if _brace and _going > .1 and not _down:
		# going down, he puts out the free hand
		var go := (_v[SHO_L] + _v[SHO_R]) * .5
		if go.y < -.9: var to := points[SHO_L] + Vector3(go.x, 0, go.z).normalized() * .22; to.y = _ground.call(to.x, to.z) + .05; _aim[HAN_L] = to - _shift(); _will[HAN_L] = .7


## Nothing holds his trunk up any more: it goes over the way it has begun to, `by` radians further than it is, and the head with it
func topple(by: float) -> void:
	var g := _torso(points, false); var hips := (points[HIP_L] + points[HIP_R]) * .5; var mid := (points[SHO_L] + points[SHO_R]) * .5; var u := (mid - hips).normalized()
	# what leans already goes on that way, and so does who is struck high; struck low, he folds over the blow. Else he goes on his face
	var v := (_v[SHO_L] + _v[SHO_R] - _v[HIP_L] - _v[HIP_R]) * .5 + going() * .2; var way := Vector3(v.x, 0, v.z) * .4 + Vector3(u.x, 0, u.z) * 2.0 + Vector3(g.z.x, 0, g.z.z) * .15; way -= u * way.dot(u); if way.length() < .01: return
	var turn := Basis(u.cross(way.normalized()).normalized(), minf(by, maxf(0.0, 1.65 - u.angle_to(Vector3.UP))))
	for k: int in [SHO_L, SHO_R, HEAD]: _aim[k] = hips + turn * (points[k] - hips)


## How far his hips are from where the pose has them: the rest of him goes with them
func _shift() -> Vector3:
	return (points[HIP_L] + points[HIP_R] - _aim[HIP_L] - _aim[HIP_R]) * .5


## Feet stay where they are until his weight has left them; then one of them goes after it
func _balance(dt: float) -> void:
	var away := _shift(); away.y = 0.0
	var go := (_v[HIP_L] + _v[HIP_R] + _v[SHO_L] + _v[SHO_R]) * .25; go.y = 0.0
	var f := _torso(_aim, true); var ahead := Vector3(f.z.x, 0, f.z.z).normalized(); var reels := _shock() > .06
	if kneel < .02: _knee = -1
	elif _knee < 0: _knee = 0 if (_aim[ANK_L] - _aim[ANK_R]).dot(ahead) < 0.0 else 1
	# once the blow is over and he walks, his feet walk with him
	var pace := _aim_v[HIP_L] + _aim_v[HIP_R]; pace.y = 0.0; var walks := not reels and kneel < .02 and pace.length() > .8
	var to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]; var worst := -1; var most: float = _tune.stride
	for e in 2:
		var a := _aim[ANK_L + e]; var up: float = a.y - _ground.call(a.x, a.z)
		var w := a + (away + go * .16 if reels else Vector3.ZERO)
		if e == _knee: w = (_aim[HIP_L + e] + away) - ahead * .40 * kneel; up = lerpf(up, .09, kneel)
		w.y = _ground.call(w.x, w.z) + up; to[e] = w
		var off := Vector2(w.x - _plant[e].x, w.z - _plant[e].z).length()
		if walks: _swing[e] = 1.0; _plant[e] = _plant[e].move_toward(w, (_aim_v[ANK_L + e].length() + 2.0) * dt); continue
		if _swing[e] >= 1.0 and off > most: most = off; worst = e
		# when all is quiet his feet do what the pose does
		if not reels and off < .09 and _swing[e] >= 1.0: _plant[e] = w
	if worst >= 0 and _swing[1 - worst] >= 1.0: _swing[worst] = 0.0; _from[worst] = _plant[worst]; steps += 1
	for e in 2:
		var lift := Vector3.ZERO
		if _swing[e] < 1.0:
			_swing[e] = minf(1.0, _swing[e] + dt / .22); _plant[e] = _from[e].lerp(to[e], smoothstep(0.0, 1.0, _swing[e])); lift.y = sin(_swing[e] * PI) * .09
		var toe := _aim[TOE_L + e] - _aim[ANK_L + e]; _aim[ANK_L + e] = _plant[e] + lift; _aim[TOE_L + e] = _aim[ANK_L + e] + toe
		_will[KNE_L + e] *= .35 * (1.0 - kneel)
		if e == _knee:
			var k := _plant[e] + ahead * .38; k.y = _ground.call(k.x, k.z) + THICK[KNE_L]
			_aim[KNE_L + e] = _aim[KNE_L + e].lerp(k - _shift(), kneel); _will[KNE_L + e] = maxf(_will[KNE_L + e], kneel * .5)
			_aim[TOE_L + e] = _aim[TOE_L + e].lerp(_plant[e] + ahead * .10 + Vector3(0, -.05, 0), kneel)
	if kneel > 0.0:
		var low := maxf(minf(_plant[0].y, _plant[1].y), (_plant[0].y + _plant[1].y) * .5 - .06) - .08 + .50
		for k: int in [HIP_L, HIP_R]:
			var drop := maxf(0.0, _aim[k].y - low) * kneel
			for q: int in ([k, SHO_L + k, ELB_L + k, HAN_L + k] + ([HEAD, TIP] if k == HIP_R else [])): _aim[q].y -= drop
		for k: int in [SHO_L, SHO_R, HEAD]: _aim[k] += (ahead * .16 + Vector3(0, -.04, 0)) * kneel


func _step() -> void:
	var h := STEP; var p := points; var v := _v
	if not alive: age += h
	var mean := Vector3.ZERO; var all := 0.0
	for k in COUNT: mean += v[k] * heft[k]; all += heft[k]
	mean /= all
	var brake := 1.0 - exp(-_tune.brake * (3.0 if _down else 1.0) * h)
	_last = p.duplicate(); var was := p.duplicate(); var moved := alive or _going > 0.0; var shift := _shift() if moved and not led else Vector3.ZERO
	for k in COUNT:
		var u := mean + (v[k] - mean).limit_length(13.0) * (1.0 - brake); var will := _will[k] if moved else 0.0
		if will > .001:
			var w := FIRM[k] * will; var to := _aim[k]
			if k >= SHO_L and k < ANK_L or k == TIP: to += shift
			u += (((to - p[k]) * w + (_aim_v[k] - v[k]) * 1.8) * w).limit_length(260.0) * h
		u.y -= 9.81 * (1.0 - will) * h; p[k] += u * h
	_hold(p, 0.0 if moved else exp(-pow(age / _tune.hold, 2.0))); _joints(p)
	if not alive or down:
		# which way knees and elbows look goes by time and not by pictures, or he would fall otherwise in slow motion
		limbs(p, _flex, TURN / 3.0)
		# a shoulder is a stop and no spring: it puts him right and hardly throws him. Less than half, and he creeps against it and never rests
		var g := _torso(p, false); var so := p.duplicate()
		for e in 2: _shoulder(p, e, g)
		for k: int in [SHO_L, SHO_R, ELB_L, ELB_R, HAN_L, HAN_R]: was[k] += (p[k] - so[k]) * .5
	# a foot is light and hangs on a strong joint: it does not trail behind the ankle
	if alive and afoot > 0.0: for e in 2: p[TOE_L + e] = p[TOE_L + e].lerp(p[ANK_L + e] + _aim[TOE_L + e] - _aim[ANK_L + e], .5 * afoot * afoot * _will[TOE_L + e])
	if _touch(p, was) < HEAD: _down = true
	_lie_on(p, was)
	for g in gone: p[g.x] = p[g.y] + (p[g.y] - p[g.z]).normalized() * .002; was[g.x] = p[g.x] - p[g.y] + was[g.y]
	var fast := 0.0
	for k in COUNT:
		v[k] = (p[k] - was[k]) / h
		if k != TIP: fast = maxf(fast, v[k].length_squared())
	if alive: _down = false; return
	_still = _still + h if fast < _tune.calm * _tune.calm * (1.0 + maxf(0.0, age - 3.0) * 4.0) and _down else 0.0
	if _still > .25 or age > _tune.longest and _down: resting = true


## Two points put right, never at a jump: a joint is a stop, not a spring
func _part(p: PackedVector3Array, a: int, b: int, by: Vector3, most := .006) -> void:
	var s := heft[b] / (heft[a] + heft[b]); by = by.limit_length(most)
	p[a] -= by * s; p[b] += by * (1.0 - s)


## Knees bend one way, legs spread only so far, arms do not go round the back
func _joints(p: PackedVector3Array) -> void:
	var f := _torso(p, true); var g := _torso(p, false)
	for e in 2:
		var side := 1.0 - 2.0 * e
		var d := p[KNE_L + e] - p[HIP_L + e]; var l := d.length(); d /= maxf(l, 1e-4); var by := Vector3.ZERO
		var z := d.dot(f.z); var x := d.dot(f.x) * side; var y := d.dot(f.y)
		if z < -.34: by += f.z * (-.34 - z)
		if x < -.30: by += f.x * (-.30 - x) * side
		elif x > .72: by += f.x * (.72 - x) * side
		if y > .12: by += f.y * (.12 - y)
		if by != Vector3.ZERO: _part(p, HIP_L + e, KNE_L + e, by * l * .3); d = (p[KNE_L + e] - p[HIP_L + e]).normalized()
		# where the knee looks, once the thigh has swung from hanging down to where it is
		var turn := (d - f.y) / maxf(1.0 - f.y.dot(d), .05)
		var ahead := f.z - turn * f.z.dot(d); var out := f.x - turn * f.x.dot(d)
		# the shin folds back, and to the side as far as the hip lets the thigh roll
		var s := p[ANK_L + e] - p[KNE_L + e]; var bend := -s.dot(ahead); var wry := s.dot(out)
		var roll := held if alive else lerpf(ROLL, held, _going)
		if absf(wry) > maxf(bend, 0.0) * roll:
			# it swings round the thigh and keeps its bend: made shorter, a folded leg would fold up for good
			var edge := (out * signf(wry) * roll - ahead).normalized(); var along := s.dot(edge); var wide := sqrt(wry * wry + bend * bend); by = edge * wide * smoothstep(0.0, .4, along / maxf(wide, 1e-4)) - out * wry + ahead * bend
			if not alive or down:
				# even a knee that was thrown right round comes back, the way it is nearer
				var is_ := atan2(wry, bend); var past := is_ - clampf(is_, -atan(roll), atan(roll)); var to := is_ - clampf(past, -.35, .35); by = (out * sin(to) - ahead * cos(to)) * wide - out * wry + ahead * bend
			var much := by.length()
			if much > .02: _part(p, KNE_L + e, ANK_L + e, by * (1.0 - .02 / much) * .5, .02) # quicker than a leg swings, or it is past the stop
		d = p[ELB_L + e] - p[SHO_L + e]; l = maxf(d.length(), 1e-4); z = d.dot(g.z) / l
		if z < -.6: _part(p, SHO_L + e, ELB_L + e, g.z * (-.6 - z) * l * .4, .02 if down or not alive else .006)
		# an ankle bends up a little and down a lot, and hardly to the side. On his feet he sees to that himself
		if alive and not down or _flex[e] == Vector3.ZERO or _thick[TOE_L + e] < 0.0: continue # or it is gone
		d = (p[KNE_L + e] - p[HIP_L + e]).normalized(); s = (p[ANK_L + e] - p[KNE_L + e]).normalized(); var flex := (_flex[e] - d * _flex[e].dot(d)).normalized()
		var front := (flex * s.dot(d) - d * s.dot(flex)).normalized(); var left := front.cross(s); var toe := p[TOE_L + e] - p[ANK_L + e]; l = maxf(toe.length(), 1e-4); toe /= l
		var may := (front * maxf(toe.dot(front), .33) + s * clampf(toe.dot(s), -.05, .94) + left * clampf(toe.dot(left), -.40, .40)).normalized()
		if may.distance_squared_to(toe) > 1e-4: _part(p, ANK_L + e, TOE_L + e, (may - toe) * l * .3, .012)
	# shoulders turn on the hips, but not right round
	var over := (p[HIP_L] - p[HIP_R]).slide(g.y).signed_angle_to(g.x, g.y); over -= clampf(over, -WAIST, WAIST)
	if over != 0.0:
		var by := g.z * clampf(over, -.5, .5) * .02
		p[SHO_L] += by; p[SHO_R] -= by; p[HIP_L] -= by; p[HIP_R] += by
	# a head goes back and to the side as far as a neck lets it
	var n := p[HEAD] - (p[SHO_L] + p[SHO_R]) * .5; var tall := maxf(n.length(), 1e-4); var up := n.dot(g.y) / tall
	if up < .6:
		var by := g.y * (.6 - up) * tall * .3
		_part(p, SHO_L, HEAD, by * .5); _part(p, SHO_R, HEAD, by * .5)


## How an upper arm along `u` looks when it is not rolled: where the crease of the elbow looks, and the way to the belly
static func crease(g: Basis, u: Vector3, e: int) -> Array[Vector3]:
	var out := g.x * (1.0 - 2.0 * e); var swing := Quaternion((-g.y + out * .02).normalized(), u.normalized()); return [swing * g.z, swing * -out]


## The upper arm rolls in the shoulder only so far, and the forearm goes with it; behind him hardly at all to the inside
func _shoulder(p: PackedVector3Array, e: int, g: Basis) -> void:
	var out := g.x * (1.0 - 2.0 * e); var d := p[ELB_L + e] - p[SHO_L + e]; var l := maxf(d.length(), 1e-4); var u := d / l; var z := u.dot(g.z); var x := u.dot(out)
	# an arm that goes back goes past his side, not across his back; to cross his chest it has to come up in front of it
	var least := .10 if z < -.05 else lerpf(.10, -.15 - .65 * maxf(z, 0.0), clampf((z + .05) * 5.0, 0.0, 1.0))
	if x < least: _part(p, SHO_L + e, ELB_L + e, out * (least - x) * l * .4 * smoothstep(0.0, .15, least - x), .02)
	var s := p[HAN_L + e] - p[ELB_L + e]; s -= u * s.dot(u); var wide := s.length(); if wide < .02: return
	var c := crease(g, u, e); var roll := atan2(s.dot(c[1]), s.dot(c[0])); var high := smoothstep(.85, .99, u.dot(g.y)) * .5
	var may := clampf(roll, -ROLL_OUT - .35 * smoothstep(-.5, .2, u.dot(g.y)) - high, lerpf(ROLL_IN, .45, smoothstep(.0, .45, -z)) + high)
	if is_equal_approx(roll, may): return
	# it swings round the upper arm and keeps its bend, the firmer the further it is past the stop
	var by := (roll - may); var to := may + signf(by) * maxf(absf(by) - .35, 0.0)
	_part(p, ELB_L + e, HAN_L + e, ((c[0] * cos(to) + c[1] * sin(to)) * wide - s) * .5 * smoothstep(0.0, .3, absf(by)), .02)


## A hand against its forearm, no further than the forearm turns and the wrist bends. Nought is the thumb on the side of the crease of the elbow
## `strain`: radians more
static func wrist(hand: Quaternion, e: int, strain := 0.0) -> Quaternion:
	var out := 1.0 - 2.0 * e; var along := (ARM * Vector3(out, 1, 1)).normalized(); if hand.w < 0.0: hand = -hand
	var by := wrapf(2.0 * atan2(Vector3(hand.x, hand.y, hand.z).dot(along), hand.w), -PI, PI); var bend := Quaternion(along, by).inverse() * hand
	by = clampf(by * out, -PALM_UP - strain, PALM_DOWN + strain) * out
	if bend.w < 0.0: bend = -bend
	var a := bend.get_angle(); if a < .001: return Quaternion(along, by)
	# about the thumb it bends a lot, about the palm a little
	var v := bend.get_axis() * a; var flat := Vector3.BACK.cross(along); var most := Vector2(WRIST.x, lerpf(WRIST.y, WRIST.x, strain / STRAIN)); var k := (Vector2(v.z, v.dot(flat)) / most).limit_length(1.0) * most; v = Vector3.BACK * k.x + flat * k.y
	return Quaternion(along, by) * (Quaternion(v.normalized(), v.length()) if v.length() > .001 else Quaternion.IDENTITY)


## Those who lie there
func _lie_on(p: PackedVector3Array, was: PackedVector3Array) -> void:
	for o in heap:
		if o[HIP_L].distance_squared_to(p[HIP_L]) > 7.0: continue
		for limb: Array in LIMBS:
			var a := o[limb[0]]; var d := o[limb[1]] - a; var long := maxf(d.length_squared(), 1e-6)
			for k in TIP:
				var off := p[k] - a; off -= d * clampf(off.dot(d) / long, 0.0, 1.0)
				var room: float = limb[2] + THICK[k]; var l := off.length()
				if l >= room or heft[k] < .01: continue
				# up rather than sideways, and never at a jump
				_press(p, was, k, (off / maxf(l, .01) + Vector3.UP * .6).normalized(), minf((room - l) * .5, .006))
				if k < HEAD: _down = true


## Which way his chest looks, or his hips, which go half with the legs
static func _torso(p: PackedVector3Array, hips: bool) -> Basis:
	var y := (p[SHO_L] + p[SHO_R] - p[HIP_L] - p[HIP_R]).normalized()
	if hips: y = (y + ((p[HIP_L] - p[KNE_L]).normalized() + (p[HIP_R] - p[KNE_R]).normalized()) * .2).normalized()
	var x := p[HIP_L] - p[HIP_R] if hips else p[SHO_L] - p[SHO_R]
	x = (x - y * x.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


static func _root(p: PackedVector3Array, c: Array) -> Vector3:
	return (p[SHO_L] + p[SHO_R]) * .5 if c[2] < 0 else p[c[2]]


## Which way a part looks when its own line `rest` points along `d` and its front `f`
static func turned(rest: Vector3, d: Vector3, f: Vector3) -> Basis:
	d = d.normalized(); f = (f - d * f.dot(d)).normalized(); rest = rest.normalized(); var g := (Vector3.BACK - rest * rest.z).normalized()
	return Basis(d, f, d.cross(f)) * Basis(rest, g, rest.cross(g)).transposed()


## Which way arms, legs and feet are turned, from the points alone: nothing adds up from one picture to the next.
## `flex` remembers which way knees and elbows look, for when they are straight, and turns by no more than `most` radians
static func limbs(p: PackedVector3Array, flex: Array[Vector3], most := PI) -> Dictionary:
	var o := {}; var hips := _torso(p, true); var ribs := _torso(p, false)
	for q in 4:
		var e := q % 2; var leg := q < 2; var out := Vector3(1.0 - 2.0 * e, 1, 1); var f := hips if leg else ribs
		var a := (p[KNE_L + e] - p[HIP_L + e] if leg else p[ELB_L + e] - p[SHO_L + e]).normalized(); var b := (p[ANK_L + e] - p[KNE_L + e] if leg else p[HAN_L + e] - p[ELB_L + e]).normalized()
		# a bent joint shows where it looks; a straight one looks where the trunk does, once the thigh has swung to where it is
		var fold := a * b.dot(a) - b if leg else b - a * b.dot(a); var to := f.z - (a - f.y) * (f.z.dot(a) / maxf(1.0 - f.y.dot(a), .05)) if leg else crease(ribs, a, e)[0]
		to = fold + (to - a * to.dot(a)).normalized() * .25 * (1.0 - smoothstep(.1, .5, fold.length()))
		if flex[q] != Vector3.ZERO:
			var was := flex[q] - a * flex[q].dot(a); var off := was.angle_to(to)
			if was.length() > .05 and off > most: to = was.rotated(a, most if a.dot(was.cross(to)) >= 0.0 else -most)
		flex[q] = (to - a * to.dot(a)).normalized()
		# the lower half folds round the joint, and its front goes with it
		var front := flex[q] * b.dot(a) - a * b.dot(flex[q]); var rest := (SHIN if leg else ARM) * out
		if leg:
			o[Part.THIGH_L + e] = turned(rest, a, flex[q]); o[Part.SHIN_L + e] = turned(rest, b, front)
			# a foot hinges on the shin like a door: its left is the left of the shin
			var z := (p[TOE_L + e] - p[ANK_L + e]).normalized(); var x := front.cross(b); x = (x - z * x.dot(z)).normalized(); var toe := TOE.normalized(); var y := (Vector3.UP - toe * toe.y).normalized()
			o[Part.FOOT_L + e] = Basis(x, z.cross(x), z) * Basis(y.cross(toe), y, toe).transposed()
		else:
			o[Part.ARM_L + e] = turned(rest, a, flex[q])
			for k: int in [Part.FOREARM_L, Part.SLEEVE_L, Part.HAND_L]: o[k + e] = turned(rest, b, front)
	return o


## From points to parts
func _draw(on: float) -> void:
	var p := points.duplicate()
	for k in COUNT: p[k] = _last[k].lerp(points[k], on)
	parts[Part.PELVIS].basis = _torso(p, true) * _seat; parts[Part.CHEST].basis = _torso(p, false) * _ribs
	var middle := (p[HIP_L] + p[HIP_R]) * .5 + parts[Part.PELVIS].basis * _hang
	parts[Part.PELVIS].origin = middle; parts[Part.CHEST].origin = middle
	var plain := limbs(p, _flex if alive and not down else _flex.duplicate(), TURN); plain[Part.HEAD] = parts[Part.CHEST].basis.orthonormalized()
	for q: int in plain:
		# what was odd about the roll of his arms when he was struck, and how he held his free hand, he loses as he goes down
		if _free > 0.0 and (q >= Part.ARM_L and q <= Part.FOREARM_R or q >= Part.SLEEVE_L and q <= Part.HAND_L): _own[q] = Basis(_own[q].orthonormalized().get_rotation_quaternion().slerp(Quaternion((ARM).normalized(), .35) if q == Part.HAND_L else Quaternion.IDENTITY, 1.0 - exp(-_dt * 5.0 * _free)))
		parts[q].basis = plain[q] * _own[q]
	for k in CHAIN.size():
		var c: Array = CHAIN[k]; var i: int = c[0]; parts[i].origin = p[HEAD] if i == Part.HEAD else p[c[2]]
		# head and sword hand swing to where they point
		if i == Part.HAND_R and _free > 0.0:
			# down, the forearm turns with the sword as far as it can, and only the rest is left to the wrist
			var fore: Basis = plain[Part.FOREARM_R]; var along := (ARM * Vector3(-1, 1, 1)).normalized(); var to := fore.inverse() * (p[TIP] - p[HAN_R]).normalized(); to -= along * to.dot(along); var is_ := _reach[k] - along * _reach[k].dot(along)
			if is_.length() > .2: _turn_r = lerp_angle(_turn_r, is_.signed_angle_to(to, along) if to.length() > .05 else _turn_r, (1.0 - exp(-_dt * 17.0)) * smoothstep(.1, .5, to.length())); parts[i].basis = Basis(parts[i].basis.orthonormalized().get_rotation_quaternion().slerp((fore * Basis(along, clampf(_turn_r, -PALM_DOWN, PALM_UP))).get_rotation_quaternion(), _free))
			else: _turn_r = 0.0
		if i == Part.HEAD or i == Part.HAND_R: parts[i].basis = (Basis(Quaternion((parts[i].basis * _reach[k]).normalized(), (p[c[3]] - _root(p, c)).normalized())) * parts[i].basis).orthonormalized()
	if _free > 0.0:
		# a free hand lies flat on what it touches, as far as the wrist lets it
		var up: float = p[HAN_L].y - _ground.call(p[HAN_L].x, p[HAN_L].z); var lies := (1.0 - smoothstep(.06, .14, up)) * _free
		if lies > 0.0:
			var n := Vector3(_ground.call(p[HAN_L].x - .1, p[HAN_L].z) - _ground.call(p[HAN_L].x + .1, p[HAN_L].z), .2, _ground.call(p[HAN_L].x, p[HAN_L].z - .1) - _ground.call(p[HAN_L].x, p[HAN_L].z + .1)).normalized()
			var on_ := p[HAN_L] - p[ELB_L]; on_ -= n * on_.dot(n); var r := ARM.normalized(); var u := (Vector3.UP - r * r.y).normalized()
			if on_.length() > .03: on_ = on_.normalized(); parts[Part.HAND_L].basis = Basis(parts[Part.HAND_L].basis.orthonormalized().get_rotation_quaternion().slerp((Basis(on_, n, on_.cross(n)) * Basis(r, u, r.cross(u)).transposed()).get_rotation_quaternion(), lies))
	for e in 2:
		var fore: Basis = plain[Part.FOREARM_L + e]; var is_ := (fore.inverse() * parts[Part.HAND_L + e].basis.orthonormalized()).get_rotation_quaternion(); parts[Part.HAND_L + e].basis = fore * Basis(is_.slerp(wrist(is_, e, STRAIN * (1.0 - _free)), _eased))
	parts[Part.HAND_L].origin = p[HAN_L]; parts[Part.SLEEVE_L].origin = p[ELB_L]; parts[Part.SLEEVE_R].origin = p[ELB_R]
