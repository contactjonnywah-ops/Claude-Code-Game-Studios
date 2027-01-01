class_name ClimbSense
extends LivingSense
## Ladders, climbing walls and walls he can get his hands on top of. He holds on with what he has: a hurt or lost arm
## stays out of it, with no good arm or no good leg he does not even start, and a hard blow makes him let go.
##
##     var climb := ClimbSense.new(); man.senses.push_front(climb)
##     climb.start(man, { kind = "ladder", foot = Vector3(..), out = Vector3.LEFT, top = 3.0, wide = .44, holds = [] }, true)
##
## `foot`: at the bottom, on the face of it; `out`: away from it, level; `top`: how high it ends; `kind`: "ladder" (a rung
## every RUNG metres), "rock" (`holds`: places in the world) or "edge" (nothing to hold but the top).

signal done(up: bool)                   ## he has got there
signal slipped                          ## or fell off

enum Do { NOTHING, UP, DOWN, OVER, BACK }   ## OVER: from the last hold on to the top; BACK: from the top to the first

const B := preload("res://addons/living_bodies/living_body.gd")
const LEARNED := "res://addons/living_bodies/senses/climb.json"
const RUNG := .30
const STRONG := 2.4                     ## metres a second: a push harder than that and he lets go
## Lengths for a leg of LivingMover.LEG. off: hips from the wall; hang: hips below the hands as he reaches; crouch: how far
## the leg is folded when that foot goes up; sway: to the side that bears him; beat: seconds for one limb; lead: how much of
## the time a hand and the other foot go together; tuck: trunk towards the wall; reach: how much of his arm he uses
const START := {
	ladder = { off = .36, beat = .52, both = .75, sway = .035, tuck = .10, reach = .86, stand = .84, lift = .05 },
	rock = { off = .33, beat = .80, both = .10, sway = .085, tuck = .06, reach = .90, stand = .82, lift = .07 },
	over = { long = 1.9, back = 1.75 },
}

var on := {}                            ## what he climbs; empty: nothing
var doing := Do.NOTHING
var tune: Dictionary
var log_ := { moves = 0, slips = 0, tops = 0 }

var _hold: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] # hands 0 1, feet 2 3: where each is
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _s: Array[float] = [1.0, 1.0, 1.0, 1.0]     # how far it is on its way, 1: it holds
var _hips := Vector3.ZERO
var _sway := 0.0
var _was := PackedVector3Array()
var _t := 0.0                           # seconds of this
var _last := -1                         # the limb that moved last
var _rest := 0.0
var _goal := 0.0                        # to which side he drifts on a wall
var _shook := 0.0
var _go := Vector3.ZERO                 # how fast his hips go
var _gap := PackedVector3Array()        # from the pose he is in to the one of what he does now
var _ease := 1.0                        # and how much of the way between them is done


func _init(learned := {}) -> void:
	tune = START.duplicate(true); var o: Variant = learned
	if learned.is_empty() and FileAccess.file_exists(LEARNED): o = JSON.parse_string(FileAccess.get_file_as_string(LEARNED))
	if o is Dictionary: for q: String in o: if tune.has(q): tune[q].merge(o[q], true)


## Which of his hands and feet he can climb with
static func able(man: LivingMover) -> Array[bool]:
	var o: Array[bool] = []
	for q in 4: var w := man.wounds[q if q < 2 else q + 2]; var end := B.HAN_L + q if q < 2 else B.ANK_L + q - 2; o.append(w < .5 and man.body.heft[end] > .01 and man.body.heft[B.ELB_L + q if q < 2 else B.KNE_L + q - 2] > .01)
	return o


## Whether he can get up there at all
static func can(man: LivingMover) -> bool:
	var a := able(man); return (a[0] or a[1]) and (a[2] or a[3]) and man.wounds[2] < .9


## He begins, from the bottom or from the top. He has to stand there already. `side`: metres to one side of the middle
func start(man: LivingMover, what: Dictionary, up := true, side := 0.0) -> bool:
	if doing != Do.NOTHING or man.state != LivingMover.State.ON or not can(man): return false
	on = what; _was = man.body.points.duplicate(); _t = 0.0; _last = -1; _s = [1.0, 1.0, 1.0, 1.0]; _goal = side; _shook = man._shaken; man.go = Vector3.ZERO; man._leap = -1.0; man._stepping = false
	var out: Vector3 = on.out; var foot := _base() + _across() * side; var here := (man.body.points[B.HIP_L] + man.body.points[B.HIP_R]) * .5; man.yaw = atan2(-out.x, -out.z); var low := man._ground.call(foot.x + out.x * .3, foot.z + out.z * .3) as float; var z := man._size
	if up:
		doing = Do.UP if on.kind != "edge" else Do.OVER; _hips = foot + out * _k().get("off", .36) * z + Vector3.UP * (low - foot.y + man._tall() * .97)
		for q in 4: _hold[q] = _near(man, _wish(man, q, _hips), q); _begin(q, man.body.points[B.HAN_L + q if q < 2 else B.ANK_L + q - 2] - (Vector3.ZERO if q < 2 else Vector3.UP * man._sole), _hold[q])
		_hips = here
		if doing == Do.OVER: _reach_top(man)
		_smooth(false); _go = Vector3.ZERO
	else:
		doing = Do.BACK; _hips = _base() + _across() * side + out * .36 * z + Vector3.UP * (float(on.top) - .55 * z)
		if on.kind == "edge": _hips.y = maxf(_hips.y, low + man._tall() * .8)
		for q in 4: _hold[q] = _near(man, _wish(man, q, _hips), q)
		if on.kind == "edge": _reach_top(man)
	return true


## Lets go
func drop(man: LivingMover, what := "lets go") -> void:
	if doing == Do.NOTHING: return
	doing = Do.NOTHING; on = {}; log_.slips += 1; man._fall(what); slipped.emit()


func _base() -> Vector3: return on.foot
func _across() -> Vector3: return Vector3.UP.cross(on.out as Vector3)     # his right, as he faces it: negative is his left
func _k() -> Dictionary: return tune.ladder if on.kind == "ladder" else tune.rock


## Both hands on the top edge
func _reach_top(man: LivingMover) -> void:
	for q in 2: _hold[q] = _base() + _across() * (_goal + (-1.0 if q == 0 else 1.0) * .21 * man._size) - (on.out as Vector3) * .07; _hold[q].y = float(on.top) + .02; _begin(q, man.body.points[B.HAN_L + q], _hold[q])


func _begin(q: int, from: Vector3, to: Vector3) -> void: _from[q] = from; _to[q] = to; _s[q] = 0.0


## Where he would like that limb, with his hips there
func _wish(man: LivingMover, q: int, hips: Vector3) -> Vector3:
	var z := man._size; var side := -1.0 if q % 2 == 0 else 1.0; var p := hips - (on.out as Vector3) * (hips - _base()).dot(on.out); var arm := man._arm[0] + man._arm[1]; var leg := man._leg[0] + man._leg[1]; var rock: bool = on.kind == "rock"
	if q < 2: return p + Vector3.UP * (man._back + arm * float(_k().reach) * .80) + _across() * side * (.24 if rock else .20) * z
	return p - Vector3.UP * (leg * float(_k().stand) * .80 + man._sole) + _across() * side * (.20 if rock else .12) * z


## The hold nearest to there that no other limb of its kind has
func _near(man: LivingMover, p: Vector3, q: int) -> Vector3:
	var other := _hold[q + 1 if q % 2 == 0 else q - 1]; var foot := _base(); var lowest := man._ground.call(foot.x + on.out.x * .3, foot.z + on.out.z * .3) as float
	if q >= 2 and p.y < lowest + .16: return Vector3(p.x, lowest, p.z) + (on.out as Vector3) * .16
	if on.kind == "ladder":
		var n := clampf(roundf((p.y - foot.y) / RUNG), 1.0, floorf((float(on.top) - foot.y) / RUNG)); var side := -1.0 if q % 2 == 0 else 1.0; var x: float = _across().dot(foot) + side * float(on.wide) * (.44 if q < 2 else .26)
		return foot + _across() * (x - _across().dot(foot)) + Vector3.UP * n * RUNG
	if on.kind == "edge": return Vector3(p.x, maxf(p.y, lowest), p.z) + (on.out as Vector3) * .06
	var best := p; var least := 1e9; var side_ := -1.0 if q % 2 == 0 else 1.0
	for h: Vector3 in on.holds:
		var d := h - p; var bad := absf(d.y) + absf(d.dot(_across())) * .8
		if h.distance_to(other) < .12: bad += 1.0
		# hands and feet do not cross
		var past := (other - h).dot(_across()) * side_; if past > -.05: bad += .3 + past
		if bad < least: least = bad; best = h
	return best


func leads(_man: LivingMover) -> bool: return doing != Do.NOTHING


func think(man: LivingMover, dt: float) -> void:
	if doing == Do.NOTHING: return
	_t += dt
	if man.dead or man.state != LivingMover.State.ON: doing = Do.NOTHING; on = {}; return
	# a push goes into his arms; too hard, and he is off
	if man._shaken > _shook + .3 or man.go.length() > .05:
		var hard := man.go.length(); _sway += man.go.dot(_across()) * .12; _rest = maxf(_rest, .7); var good := 0; for q in 4: if _s[q] >= 1.0 and able(man)[q]: good += 1
		if good == 0 and doing in [Do.UP, Do.OVER] and minf(man.body.points[B.ANK_L].y, man.body.points[B.ANK_R].y) < _base().y + .3: doing = Do.NOTHING; on = {}; return # jostled before he has a hold: he still stands
		if hard > maxf(.4, STRONG * good / 4.0 * .55): drop(man, "torn off"); return
	man.go = Vector3.ZERO; _shook = man._shaken
	if not can(man): drop(man, "cannot hold on"); return


func move(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	_rest = maxf(0.0, _rest - dt)
	match doing:
		Do.UP, Do.DOWN: _climb(man, dt)
		Do.OVER: _over(man, dt)
		Do.BACK: _back(man, dt)
	if doing == Do.NOTHING: return
	man.at = Vector3(_hips.x, 0, _hips.z); man.at.y = man._ground.call(man.at.x, man.at.z); man._floor = man.at.y; man._low = _hips.y - man.at.y
	for k in B.COUNT: firm[k] = 1.0


## One limb after the other, or a hand and the other foot together; his weight goes up over the foot that holds
func _climb(man: LivingMover, dt: float) -> void:
	var k := _k(); var z := man._size; var good := able(man); var few := 0; for q in 4: if not good[q]: few += 1
	var slow := 1.0 + .5 * few + .4 * man.wounds[3] + .3 * man.wounds[2]; var up := doing == Do.UP; var out: Vector3 = on.out
	for q in 4: if _s[q] < 1.0: _s[q] = minf(1.0, _s[q] + dt / (float(k.beat) * man._beat * slow)); _hold[q] = _to[q]
	var busy := 0; for q in 4: if _s[q] < 1.0: busy += 1
	# the next one is the one that is furthest behind
	if (busy == 0 or busy == 1 and _last >= 0 and _s[_last] > 1.0 - float(k.both) and _s[_last] < 1.0 and few == 0) and _rest <= 0.0:
		var most := .06; var next := -1; var there := Vector3.ZERO; var side := clampf((_base() + _across() * _goal - _hips).dot(_across()), -.12, .12)
		# where the holds lie badly he reaches further
		for far_: float in [.30, .48, .66]:
			if next >= 0: break
			var ahead := _hips + Vector3.UP * (far_ if up else -far_) * z + _across() * side
			for q in 4:
				if not good[q] or _s[q] < 1.0 or q == _last: continue
				if busy == 1 and (q < 2) == (_last < 2): continue
				var h := _near(man, _wish(man, q, ahead), q); var far := (h.y - _hold[q].y) * (1.0 if up else -1.0) + absf((h - _hold[q]).dot(_across())) * .3
				if q < 2 and up and h.y > float(on.top) - .02: h.y = float(on.top) - .02; far = h.y - _hold[q].y
				if far > most: most = far; next = q; there = h
		if next >= 0: _begin(next, _hold[next], there); _last = next; log_.moves += 1
		elif busy == 0: _last = -1
	# as high as the lowest arm and the feet let him
	var hold := Vector3.ZERO; var n := 0; var most_y := 1e9; var least_y := -1e9; var arm := (man._arm[0] + man._arm[1]) * float(k.reach); var leg := (man._leg[0] + man._leg[1])
	for q in 4:
		if not good[q]: continue
		if q < 2: least_y = maxf(least_y, _now(q).y - arm - man._back * .96) if _s[q] >= 1.0 or _s[q] < .15 else least_y
		else:
			var y := _now(q).y + man._sole
			if _s[q] >= 1.0: most_y = minf(most_y, y + leg * .97); hold += _now(q); n += 1
	var stand := hold / n if n else _hips; var want_y := (stand.y + man._sole + leg * float(k.stand)); want_y = clampf(want_y, least_y, maxf(least_y, most_y))
	var bears := 0.0; for q in range(2, 4): if _s[q] < 1.0: bears = 1.0 if q == 2 else -1.0
	_sway += (bears * float(k.sway) * z - _sway) * minf(1.0, dt * 5.0)
	var mid := 0.0; var m := 0; for q in 4: if good[q]: mid += (_now(q) - _base()).dot(_across()); m += 1
	var to := _base() + _across() * (mid / maxi(m, 1) + _sway) + out * float(k.off) * z; to.y = want_y; var pace := .85 / slow
	var last := _hips; _hips = _hips.move_toward(_hips.lerp(to, minf(1.0, dt * 7.0)), pace * dt); _go = (_hips - last) / dt
	_pose(man, dt, .10 + float(k.tuck))
	var lowest := man._ground.call(_hips.x, _hips.z) as float
	if up and _hips.y > float(on.top) - .42 * z - (.1 if few else 0.0) and busy == 0: doing = Do.OVER; _t = 0.0; _reach_top(man); _smooth()
	elif not up and _hips.y < lowest + man._tall() * 1.02 and _hold[2].y < lowest + .2 and _hold[3].y < lowest + .2: _stand(man, _hips)


## Where a limb is now: on its way it goes round, off the wall
func _now(q: int) -> Vector3:
	if _s[q] >= 1.0: return _hold[q]
	var s := smoothstep(0.0, 1.0, _s[q]); return _from[q].lerp(_to[q], s) + (on.out as Vector3) * sin(PI * s) * float(_k().lift) * (1.6 if q >= 2 else 1.0)


func _pose(man: LivingMover, _dt: float, lean: float, look := 0.0) -> void:
	var z := man._size; var out: Vector3 = on.out; var f := -out; var good := able(man); var r := _across(); var twist := 0.0
	for q in 2: if _s[q] < 1.0: twist = (-.16 if q == 0 else .16) * sin(PI * _s[q])
	var tilt := _sway / z * 1.1; var pel := Basis(Vector3.UP, man.yaw + twist * .3) * Basis(Vector3.BACK, tilt * .5); var rib := Basis(Vector3.UP, man.yaw + twist) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, lean)
	var next := maxf(_now(0).y, _now(1).y) - _hips.y; var head := Basis(Vector3.UP, man.yaw - twist * 1.5) * Basis(Vector3.RIGHT, look if look else (-.35 if doing == Do.UP and next > man._back + .25 else .35 if doing == Do.DOWN else -.1))
	man._trunk(_hips, pel, rib, head)
	for q in 2:
		var side := r * (-1.0 if q == 0 else 1.0)
		if good[q]: man._reach_(q, _now(q) + out * .03, side * .55 + Vector3.DOWN + out * .35)
		else: man._free_arm(q, rib, .5, .12, 1.2)
		man._flat[q] = 0.0
	for e in 2:
		var q := 2 + e; var side := r * (-1.0 if e == 0 else 1.0); var foot := _now(q)
		if not good[q]: foot = Vector3(_hips.x, _hips.y - (man._leg[0] + man._leg[1]) * .93, _hips.z) + side * .12 * z
		man._shin(e, foot + Vector3.UP * man._sole + out * (.13 * z if foot.y > man.at.y + .12 or good[q] and on.kind != "edge" and foot.y > _base().y + .12 else .0), f + side * (.9 if on.kind == "rock" else .55)); man._toe(e, (f + side * .25).normalized(), -.05)
	man._tip()


## A smooth way through places: [[when, where, how fast there], ..]; without `how fast` it follows from its neighbours, at the ends it is nothing
static func _way(keys: Array, u: float) -> Variant:
	var n := 0
	while n < keys.size() - 2 and u > float(keys[n + 1][0]): n += 1
	var a: Array = keys[n]; var b: Array = keys[n + 1]; var long: float = b[0] - a[0]; var s := clampf((u - float(a[0])) / long, 0.0, 1.0); var fast := []
	for q in 2:
		var c: Array = keys[n + q]
		if c.size() > 2: fast.append(c[2])
		elif n + q == 0 or n + q == keys.size() - 1: fast.append(c[1] * 0.0)
		else: fast.append((keys[n + q + 1][1] - keys[n + q - 1][1]) / (float(keys[n + q + 1][0]) - float(keys[n + q - 1][0])))
	var s2 := s * s; var s3 := s2 * s
	return a[1] * (2.0 * s3 - 3.0 * s2 + 1.0) + fast[0] * long * (s3 - 2.0 * s2 + s) + b[1] * (3.0 * s2 - 2.0 * s3) + fast[1] * long * (s3 - s2)


## Hands on the edge, then in one go: he pulls, gets his chest over it, a foot up, and rises on it while the other comes after
func _over(man: LivingMover, dt: float) -> void:
	var z := man._size; var out: Vector3 = on.out; var top: float = on.top; var good := able(man); var slow := 1.0 + .5 * float(not good[0] or not good[1]) + .4 * man.wounds[3]; var long: float = float(tune.over.long) * slow * man._beat
	if _t <= dt * 1.5: _from[2] = _hold[2]; _from[3] = _hold[3]; _was[0] = _hips; _was[1] = _go
	var u := clampf(_t / long, 0.0, 1.0); var side := _base() + _across() * (_goal if on.kind != "ladder" else 0.0); var lead := 1 if good[3] and man.wounds[5] <= man.wounds[4] else 0
	# in: metres past the edge, up: above it
	var place := func(in_: float, up: float, across := 0.0) -> Vector3: return side - out * in_ * z + Vector3.UP * (top - side.y + up * z) + _across() * across * z
	var hips: Vector3 = _way([[0.0, _was[0], _was[1] * long], [.30, place.call(-.20, .02)], [.50, place.call(-.05, .32)], [.70, place.call(.13, .64)], [1.0, place.call(.27, man._tall() / z)]], u); _go = (hips - _hips) / dt; _hips = hips
	var bow: float = _way([[0.0, .15], [.25, .40], [.46, .95], [.64, .80], [1.0, .06]], u); var yaw := Basis(Vector3.UP, man.yaw); var rib := yaw * Basis(Vector3.RIGHT, bow)
	man._trunk(hips, yaw * Basis(Vector3.RIGHT, bow * .5), rib, yaw * Basis(Vector3.RIGHT, _way([[0.0, -.4], [.4, .15], [.7, .25], [1.0, .05]], u)))
	for e in 2:
		var o := -1.0 if e == 0 else 1.0; var from := _from[2 + e]; var foot: Vector3
		if e == lead: foot = _way([[0.0, from], [.20, place.call(-.17, -.62, o * .12)], [.40, place.call(-.30, -.12, o * .24)], [.51, place.call(-.10, .15, o * .20)], [.63, place.call(.25, 0.0, o * .11), Vector3.ZERO], [1.0, place.call(.25, 0.0, o * .11)]], u)
		else: foot = _way([[0.0, from], [.08, from], [.30, place.call(-.17, -.70, o * .12)], [.50, place.call(-.18, -.58, o * .12)], [.68, place.call(-.32, .00, o * .22)], [.79, place.call(-.06, .15, o * .16)], [.92, place.call(.29, 0.0, o * .11), Vector3.ZERO], [1.0, place.call(.29, 0.0, o * .11)]], u)
		var flat := smoothstep(.45, .62, u) if e == lead else smoothstep(.70, .90, u)
		man._shin(e, foot + Vector3.UP * man._sole, -out + _across() * o * lerpf(.7, .12, flat) + Vector3.UP * .3 * (1.0 - flat)); man._toe(e, (-out + Vector3.DOWN * .25 * sin(PI * flat)).normalized(), lerpf(.04, -.06, flat))
	for q in 2:
		var o := -1.0 if q == 0 else 1.0; var s := smoothstep(0.0, .17, u); var h := _from[q].lerp(_to[q], s) + (out * .08 + Vector3.UP * .05) * sin(PI * s)
		man._free_arm(q, rib, -.1, .12, .35 + .5 * (1.0 - u)); man._flat[q] = 0.0
		if not good[q]: continue
		var off := smoothstep(.50 + .05 * float(q == lead), .86, u); var hangs := man._p[B.HAN_L + q]; var pole := (man._p[B.ELB_L + q] - (man._p[B.SHO_L + q] + hangs) * .5).normalized()
		# he pushes himself up on his knee
		if q == lead: hangs = hangs.lerp(man._p[B.KNE_L + q] + Vector3.UP * .06 * z, smoothstep(.54, .68, u) * (1.0 - smoothstep(.70, .92, u)))
		man._reach_(q, h.lerp(hangs, off), (out + _across() * o * .5 + Vector3.UP * .2 * s).normalized().lerp(pole, off)); man._flat[q] = smoothstep(.08, .22, u) * (1.0 - smoothstep(.46, .60, u))
	man._tip()
	if u >= 1.0: log_.tops += 1; _stand(man, hips, true)


## From the top: he turns his back to the drop, goes down on his hands and feels for the first hold
func _back(man: LivingMover, dt: float) -> void:
	var long: float = tune.over.back; var u := clampf(_t / long, 0.0, 1.0); var out: Vector3 = on.out; var z := man._size; var top: float = on.top; var side := _base() + _across() * _goal
	var a := (_was[B.HIP_L] + _was[B.HIP_R]) * .5; var b := side - out * .16 * z + Vector3.UP * (top - side.y + .46 * z); var c := side + out * .20 * z + Vector3.UP * (top - side.y + .04 * z); var hips := a.lerp(b, smoothstep(0.0, .40, u)).lerp(c, smoothstep(.35, .72, u)).lerp(_hips, smoothstep(.68, 1.0, u))
	var bow := lerpf(.1, 1.15, smoothstep(0.0, .4, u)) * (1.0 - .85 * smoothstep(.6, 1.0, u)); var yaw := Basis(Vector3.UP, man.yaw); man._trunk(hips, yaw * Basis(Vector3.RIGHT, bow * .5), yaw * Basis(Vector3.RIGHT, bow), yaw * Basis(Vector3.RIGHT, .4 * (1.0 - u)))
	var good := able(man)
	for q in 2:
		var across := _across() * (-1.0 if q == 0 else 1.0); var h := side - out * lerpf(.34, .07, smoothstep(.4, .7, u)) * z + across * .21 * z; h.y = top + .04; h = _was[B.HAN_L + q].lerp(h, smoothstep(0.0, .35, u)).lerp(_hold[q] + out * .03, smoothstep(.72 + .1 * q, .88 + .1 * q, u))
		if good[q]: man._reach_(q, h, out + across * .5); man._flat[q] = smoothstep(.2, .35, u) * (1.0 - smoothstep(.7, .8, u))
		else: man._free_arm(q, yaw, .5, .1, 1.2)
	for e in 2:
		var across := _across() * (-1.0 if e == 0 else 1.0); var from := .28 + .16 * e; var f := smoothstep(from, from + .34, u); var foot := (_was[B.ANK_L + e] - Vector3.UP * man._sole).lerp(_hold[2 + e] + out * .13 * z, f) + (out * .30 + Vector3.UP * .10) * sin(PI * f) * z
		man._shin(e, foot + Vector3.UP * man._sole, -out + across * .6); man._toe(e, (-out + across * .2).normalized(), -.05)
	man._tip(); for q in B.COUNT: man._p[q] = _was[q].lerp(man._p[q], smoothstep(0.0, .12, u))
	if u < 1.0: return
	_t = 0.0; _was = man._p.duplicate(); _last = -1; _s = [1.0, 1.0, 1.0, 1.0]
	_smooth()
	if on.kind == "edge": _stand(man, _hips); return
	doing = Do.DOWN


## Back on his own feet there, without a stop: his feet are where they have to be already
func _stand(man: LivingMover, hips: Vector3, up := false) -> void:
	var feet: Array[Vector3] = [man._p[B.ANK_L], man._p[B.ANK_R]]; var whole := able(man) == [true, true, true, true]
	doing = Do.NOTHING; on = {}; man.at = Vector3(hips.x, 0, hips.z); man._floor = hips.y - man._tall() * .5; man.at.y = man._ground.call(man.at.x, man.at.z); man.go = Vector3.ZERO; man._v = Vector3.ZERO; man.posture = LivingMover.Posture.UPRIGHT
	if whole:
		man._settle(); man._floor = man.at.y; man._low = hips.y - man.at.y; man._low_v = _go.y; man._since = 0.0
		for e in 2: feet[e].y = man._y(feet[e]); man._foot[e] = feet[e]; man._off[e] = feet[e]; man._to[e] = feet[e]
		_smooth()
	else: man._floor = man.at.y; man._low = hips.y - man.at.y; man._way = [["upright", .7]]; man._begin()
	done.emit(up)


## What he does now starts from the pose he is in
## `later`: with the next picture, this one is still the old pose
func _smooth(later := true) -> void: _ease = -1.0 if later else 0.0; _gap = PackedVector3Array()


func shape(man: LivingMover, dt: float, _firm: PackedFloat32Array) -> void:
	if _ease >= 1.0: return
	if man.state != LivingMover.State.ON: _ease = 1.0; return
	if _ease < 0.0: _ease = 0.0; return
	if _gap.is_empty(): _gap.resize(B.COUNT); for q in B.COUNT: _gap[q] = man.body._pose[q] - man._p[q]
	_ease = minf(1.0, _ease + dt / .35); var s := 1.0 - smoothstep(0.0, 1.0, _ease)
	for q in B.COUNT: man._p[q] += _gap[q] * s
