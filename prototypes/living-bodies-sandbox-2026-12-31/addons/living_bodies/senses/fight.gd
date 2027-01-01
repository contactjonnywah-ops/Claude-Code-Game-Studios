class_name FightSense
extends LivingSense
## A fight: he keeps his distance, guards, watches, blocks or steps back, and strikes with fists, a foot or a sword.
## Whether a blow lands is not decided here: the fist, the foot or the blade has to touch the other one, and a guard
## works because the arms or the blade are in the way.
##
##     var fight := FightSense.new(); man.senses.append(fight); fight.foe = other; fight.sword = true

signal landed(what: String, on: LivingMover, at: Vector3, place: String)
signal beaten()

const B := preload("res://addons/living_bodies/living_body.gd")
const LONG := .92                       ## metres of a blade
## wind, out, back: seconds. reach: metres between the two at which he starts; push: metres a second he gives; hurt: of spirit
const MOVES := {
	jab = { wind = .10, out = .10, back = .22, reach = .82, push = 1.5, hurt = .05 }, cross = { wind = .17, out = .12, back = .30, reach = .84, push = 2.6, hurt = .11 },
	hook = { wind = .20, out = .14, back = .32, reach = .74, push = 2.6, hurt = .12 }, kick = { wind = .24, out = .15, back = .36, reach = 1.02, push = 3.0, hurt = .09 },
	shove = { wind = .16, out = .16, back = .30, reach = .70, push = 3.6, hurt = .01 },
	cut = { wind = .34, out = .17, back = .42, reach = 1.42, push = 1.5, hurt = .30 }, sweep = { wind = .32, out = .19, back = .42, reach = 1.40, push = 1.6, hurt = .27 }, thrust = { wind = .28, out = .15, back = .40, reach = 1.45, push = 1.3, hurt = .30 },
}
## what follows what, when the first one went well
const ROWS := [["jab", "cross"], ["jab", "jab", "cross"], ["jab", "cross", "hook"], ["cross", "hook"], ["jab", "kick"], ["cut", "sweep"], ["sweep", "cut"]]
const REACTS := .19                     ## seconds until he can answer what he sees

var foe: LivingMover                    ## null: peace
var sword := false
var skill := .6                         ## 0 to 1: how often he answers in time
var spirit := 1.0                       ## at 0 he is beaten
var out := 0.0                          ## seconds he still lies there after that
var deadly := false                     ## a blade kills
var move_ := ""                         ## what he does now, of MOVES
var guards := 0.0                       ## seconds he still blocks
var blade: Array[Vector3] = [Vector3.ZERO, Vector3.UP]  ## from the hilt to the point, in the world
var log_ := { struck = 0, landed = 0, blocked = 0, taken = 0 }

var _r := RandomNumberGenerator.new()
var _t := 0.0
var _hand := 0
var _done := false
var _wait := .8
var _next := ""
var _answer := -1.0
var _seen := false
var _circle := 1.0
var _row: Array = []                     # what he still has in mind after this blow
var _slip := 0.0                        # seconds his head still goes out of the way, and
var _aside := 1.0                       # to which side
var _away := 0.0
var _nears := 0.0                       # metres a second the two come together
var _far := 0.0                         # seconds he steps back
var _ready := 0.0                       # how much of the guard he holds up
var _was := Vector3.ZERO
var _was_far := Vector3.ZERO
var _aim := Vector3.ZERO
var _at := "chest"
var _dir := Vector3.UP


func _init(seed_ := 1) -> void: _r.seed = seed_; _wait = _r.randf_range(.3, 1.2); _circle = 1.0 if _r.randf() < .5 else -1.0


static func of(man: LivingMover) -> FightSense:
	for q in man.senses: if q is FightSense: return q
	return null


## On his feet, and nothing worse to think about
static func _able(man: LivingMover) -> bool: return not man.dead and man.state == LivingMover.State.ON and man.posture == LivingMover.Posture.UPRIGHT


func think(man: LivingMover, dt: float) -> void:
	if out > 0.0:
		out -= dt; if man.state == LivingMover.State.LIE: man._since = 0.0
		if out <= 0.0: spirit = .55
	for q in man.senses: if q != self and q.leads(man): move_ = ""; _ready = 0.0; return
	if not foe or not _able(man) or foe.dead or man.dead: move_ = ""; _next = ""; guards = 0.0; _ready = move_toward(_ready, 0.0, dt * 3.0); return
	var way := LivingMover._flat_(foe.at - man.at); var d := maxf(way.length(), .01); way /= d; guards = maxf(0.0, guards - dt); _slip = maxf(0.0, _slip - dt); _far = maxf(0.0, _far - dt); _ready = move_toward(_ready, 1.0 if d < 4.0 else 0.0, dt * 4.0)
	if absf(foe.at.y - man.at.y) > 1.0: return
	if d > 3.2: man.face = NAN; return
	man.face = atan2(way.x, way.z); var side := Vector3.UP.cross(way) * _circle; var keeps := (1.75 if sword else 1.15) * man._size; var down := not _able(foe)
	if down: keeps = 1.9; _next = ""; _wait = maxf(_wait, .7)
	_nears = lerpf(_nears, (man.go - foe.go).dot(way), minf(1.0, dt * 12.0)); _watch(man, d, dt)
	if move_: _strike(man, dt)
	if move_: man.want = way * (.55 if _t < MOVES[move_].wind + MOVES[move_].out and d - _nears * .2 > (1.15 if sword else .74) * man._size and move_ != "kick" else -.7 if d < (1.0 if sword else .72) * man._size else 0.0); return
	_wait -= dt
	if _far > 0.0: man.want = -way * (1.3 if d < keeps + .2 else 0.0)
	elif _next:
		var r: float = MOVES[_next].reach * lerpf(man._size, 1.0, .3); man.want = way * minf(.35 + sqrt(maxf(0.0, 1.6 * (d - r))), 1.7)
		if d - _nears * (MOVES[_next].wind + .06) < r and absf(angle_difference(man.yaw, man.face)) < .5:
			# the other one was first: mostly he lets him come and answers after
			var o := of(foe)
			if o and o.move_ and o.foe == man and _r.randf() < .85: _next = ""; _wait = MOVES[o.move_].wind + MOVES[o.move_].out + _r.randf_range(.0, .25)
			else: _begin(man, _next)
		elif _wait < -2.5: _next = ""; _wait = .5
	else:
		var far := d - keeps; man.want = way * (minf(sqrt(1.1 * maxf(0.0, far - .05)), 1.6) if far > 0.0 else maxf(far * 3.0, -1.2)) + side * (.35 if d < 2.4 and not down else 0.0)
		if _r.randf() < dt * .3: _circle = -_circle
		if _wait <= 0.0 and guards <= 0.0 and far < .5:
			_next = _choose(man); var rows := ROWS.filter(func(q: Array) -> bool: return q[0] == _next); _row = rows[_r.randi() % rows.size()].slice(1) if rows and _r.randf() < .25 + .5 * skill * spirit else []


func _choose(man: LivingMover) -> String:
	var arms: Array[int] = []; for e in 2: if man.wounds[e] < .5 and man.body.heft[B.HAN_L + e] > .01: arms.append(e)
	var legs := man.wounds[4] < .3 and man.wounds[5] < .3
	if sword and 1 in arms: return ["cut", "cut", "sweep", "thrust"][_r.randi() % 4]
	var all: Array[String] = []
	if 0 in arms: all.append_array(["jab", "jab"])
	if 1 in arms: all.append_array(["cross", "hook"])
	if arms.size() == 2: all.append("shove")
	if legs: all.append("kick")
	if all.is_empty(): return ""
	return all[_r.randi() % all.size()]


## Sees the other one start, and does something about it if he is quick enough
func _watch(man: LivingMover, d: float, dt: float) -> void:
	var o := of(foe)
	if not o or o.move_ == "" or o.foe != man:
		_seen = false; _answer = -1.0
		# he comes: hands up before there is anything to see
		if o and o._next and o.foe == man and o._nears > .5 and d < MOVES[o._next].reach + .35 and move_ == "" and guards <= 0.0 and _r.randf() < dt * 3.0 * skill: guards = .45; _next = ""
		return
	if not _seen: _seen = true; _answer = REACTS * _r.randf_range(.8, 1.7) if _r.randf() < skill and d < MOVES[o.move_].reach + .5 else -1.0
	if _answer < 0.0: return
	_answer -= dt
	if _answer < 0.0 and move_ == "":
		var how := _r.randf()
		if how < .5: guards = .55
		else: _far = .35; _slip = .38 if how < .85 and not sword else 0.0; _aside = signf(_r.randf() - .5)
		_next = ""


func _begin(man: LivingMover, what: String) -> void:
	move_ = what; _next = ""; _t = 0.0; _done = false; _was = Vector3.ZERO; log_.struck += 1; _hand = 0 if what == "jab" else 1; _wait = _r.randf_range(.15, .95) * (1.3 if sword else 1.0) * (2.0 - spirit)
	if what == "kick": _hand = 0 if man._stand == 1 else 1
	_at = "head" if what in ["jab", "cross", "hook"] and _r.randf() < .6 else "belly" if what in ["kick", "thrust"] else "chest"; _sees_it()


## Where he means to hit. He follows it with his eyes until he has hit or missed
func _sees_it() -> void:
	var p := foe.body.points; var head := p[B.HEAD]; var chest := (p[B.SHO_L] + p[B.SHO_R]) * .5; var belly := chest.lerp((p[B.HIP_L] + p[B.HIP_R]) * .5, .6)
	_aim = head if _at == "head" else belly if _at == "belly" else chest


## What of him hits: from and to, a moment ago and now
func _weapon(man: LivingMover) -> Array[Vector3]:
	var p := man.body.points
	if move_ == "kick": return [p[B.ANK_L + _hand], p[B.TOE_L + _hand] + (p[B.TOE_L + _hand] - p[B.ANK_L + _hand]) * .3]
	if move_ in ["cut", "sweep", "thrust"]: return [blade[0].lerp(blade[1], .3), blade[1]]
	var h := p[B.HAN_L + _hand]; return [h, h + (h - p[B.ELB_L + _hand]).normalized() * .10 * man._size]


func _strike(man: LivingMover, dt: float) -> void:
	_t += dt; var m: Dictionary = MOVES[move_]; var o := of(foe)
	if not _done and _t < m.wind + m.out: _sees_it()
	if _row and _t > m.wind + m.out + m.back * .45 and (man.at - foe.at).length() < MOVES[_row[0]].reach * man._size + .15 and _able(foe): _begin(man, _row.pop_front()); return
	if _t > m.wind + m.out + m.back: move_ = ""; _row = []; _far = _r.randf_range(.25, .5) if _r.randf() < .6 else 0.0
	elif _t > m.wind and _t < m.wind + m.out + .24 and not _done:
		var w := _weapon(man)
		if _was != Vector3.ZERO:
			# blade on blade
			if move_ in ["cut", "sweep", "thrust"] and o and o.sword and (o.guards > 0.0 or o.move_):
				var near := Geometry3D.get_closest_points_between_segments(w[0], w[1], o.blade[0], o.blade[1])
				if near[0].distance_to(near[1]) < .22: _done = true; log_.blocked += 1; var back := (man.at - foe.at).normalized(); man.push(man.body.points[B.HAN_R], back * .8); foe.push(foe.body.points[B.HAN_R], -back * .8); landed.emit("clash", foe, near[0], "blade"); return
			for q: Array in [[_was_far, w[1]], [w[0], w[1]], [_was.lerp(_was_far, .5), w[0].lerp(w[1], .5)]]:
				var s := ArrowSense.strike(foe, q[0], q[1])
				if s: _hit(man, m, s, o); break
		_was = w[0]; _was_far = w[1]
	elif _t <= m.wind: var w := _weapon(man); _was = w[0]; _was_far = w[1]


func _hit(man: LivingMover, m: Dictionary, s: Dictionary, o: FightSense) -> void:
	_done = true; var way := LivingMover._flat_(foe.at - man.at).normalized(); var arm: bool = s.place in ["arm", "forearm", "hand", "shoulder"]; var cuts := move_ in ["cut", "sweep", "thrust"]; var much := 1.0
	if move_ in ["hook", "sweep"]: way = (way + man._left() * (.6 if _hand == 1 else -.6)).normalized()
	if o and o.guards > 0.0 and arm: much = .35; log_.blocked += 1
	elif arm and not cuts: much = .55
	log_.landed += 1; if o: o.log_.taken += 1
	foe.push(s.at, (way + Vector3.UP * .08) * float(m.push) * much)
	var w := 2 if s.place in ["head", "neck"] else (0 if arm else 4) + int(s.side) if s.side >= 0 and s.place != "back" else 3
	foe.wounds[w] = minf(1.0, foe.wounds[w] + (.45 if cuts else .05) * much); landed.emit(move_, foe, s.at, s.place)
	if o: o.spirit -= float(m.hurt) * much * (1.6 if w == 2 else 1.0 if w == 3 else .55); o._after(foe, cuts, way, float(m.push) * much, w)


## What a blow does to the one who gets it
func _after(man: LivingMover, cut: bool, way: Vector3, hard: float, where: int) -> void:
	_wait = maxf(_wait, .3)
	if move_ and _t < MOVES[move_].wind and hard > 1.8: move_ = ""
	if hard > 1.2: _row = []
	if spirit <= 0.0 and out <= 0.0:
		if cut and deadly: man.die()
		else: out = 11.0
		move_ = ""; man._fall("beaten"); man.body.fling(way * .8, .3); beaten.emit()
	elif hard > 2.4 and where == 2 and _r.randf() < .30: man._fall("knocked down")


func shape(man: LivingMover, dt: float, _firm: PackedFloat32Array) -> void:
	if not sword and _ready < .02 or man.dead: _hold_blade(man, man._facing() * .3 + Vector3.DOWN, 9.0, dt); return
	if man.state != LivingMover.State.ON or man.posture != LivingMover.Posture.UPRIGHT: _hold_blade(man, man._facing(), 5.0, dt); return
	for q in man.senses: if q != self and q.leads(man): return
	var f := man._facing(); var l := man._left(); var z := man._size; var p := man._p; var m: Dictionary = MOVES.get(move_, {}); var s := 0.0; var pulls := 0.0
	if m: pulls = smoothstep(0.0, m.wind, _t) * (1.0 - smoothstep(m.wind, m.wind + m.out, _t)); s = clampf((_t - m.wind) / m.out, 0.0, 1.0) * (1.0 - smoothstep(m.wind + m.out + .04, m.wind + m.out + m.back, _t))
	# the hips and shoulders turn into it, and he stands a little lower
	var right := _hand == 1; var turn := 0.0; var lean := .10 * _ready
	if move_ in ["jab", "cross", "hook"]: turn = (s * (.75 if move_ != "jab" else .35) - pulls * .35) * (1.0 if right else -1.0); lean += .16 * s
	elif move_ == "shove": lean += .30 * s - .08 * pulls
	elif move_ == "kick": lean -= .34 * s + .08 * pulls
	elif move_ in ["cut", "sweep", "thrust"]: turn = s * .55 - pulls * .55; lean += .20 * s - .06 * pulls
	elif sword: turn = -.25 * _ready
	else: turn = -.30 * _ready
	if guards > 0.0: lean -= .10
	_away = move_toward(_away, float(_slip > .12 and move_ == ""), dt * (9.0 if _slip > .12 else 4.0)); lean -= .30 * _away; turn += .35 * _away * _aside
	if lean > 0.0 and foe: lean *= smoothstep(.42, .85, LivingMover._flat_(foe.body.points[B.HEAD] - p[B.HEAD]).length() / z)
	_twist(man, turn, lean, .28 * _away * _aside); p = man._p
	var top := (p[B.SHO_L] + p[B.SHO_R]) * .5; var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5; var lost: Array[bool] = [man.wounds[0] > .5, man.wounds[1] > .5]
	if move_ == "kick":
		var hip := p[B.HIP_L + _hand]; var side := l * (1.0 if _hand == 0 else -1.0); var up := maxf(pulls, s); var knee := hip + f * .30 * z + Vector3.DOWN * .30 * z; var to := _aim if _aim.distance_to(hip) < 1.6 else hip + f; to = hip + (to - hip).limit_length((man._leg[0] + man._leg[1]) * .97); var foot := p[B.ANK_L + _hand].lerp(knee, up).lerp(to, s); man._shin(_hand, foot, f + side * .1 + Vector3.UP * .5); man._toe(_hand, (f + Vector3.UP * 1.2 * up).normalized(), 0.0)
	if sword and not lost[1]: _swords(man, top, hips, f, l, pulls, s, dt); return
	var o := of(foe) if foe else null; var comes := o._weapon(foe)[1] if guards > 0.0 and o and o.move_ else Vector3.INF
	for e in 2:
		if lost[e]: continue
		var side := l * (1.0 - 2.0 * e); var high := (.02 if e == 0 else -.03) + (.10 if guards > 0.0 else 0.0); var g := top + f * ((.36 if e == 0 else .25) + (.02 if guards > 0.0 else 0.0)) * z + side * (.10 if guards > 0.0 else .13) * z + Vector3.UP * high * z; var pole := Vector3.DOWN + side * .5; var much := _ready * .95
		if move_ in ["jab", "cross", "hook"] and e == _hand:
			# the fist, not the wrist, gets there, and no further than the skin
			var to := _aim - p[B.SHO_L + e]; to = p[B.SHO_L + e] + to.normalized() * clampf(to.length() - (.13 if _at == "head" else .17) * z, .2, (man._arm[0] + man._arm[1]) * .99); g -= f * .12 * pulls * z; g = g.lerp(to, s)
			if move_ == "hook": g += side * (.26 * pulls + .30 * sin(PI * minf(s, 1.0)) * (1.0 - s * .5)) * z; pole = side + Vector3.UP * .2
			much = 1.0
		elif move_ == "shove": g = top + f * minf(.16 + .46 * s - .04 * pulls, maxf(.14, (_aim - top).dot(f) / z - .22)) * z + side * .13 * z + Vector3.DOWN * .10 * z; much = 1.0
		elif comes != Vector3.INF and (comes - (top + p[B.HEAD]) * .5).dot(side) > -.06: var on_ := p[B.HEAD] if comes.y > top.y - .05 else top.lerp(hips, .35); g = on_ + (comes - on_).limit_length(.24 * z) + side * .03
		man._arm_to(e, g, pole, much)
	man._tip()


## Turns shoulders, arms and head round his hips, and leans him
func _twist(man: LivingMover, turn: float, lean: float, over := 0.0) -> void:
	var p := man._p; var c := (p[B.HIP_L] + p[B.HIP_R]) * .5; var b := Basis(man._facing(), over) * Basis(man._left(), lean) * Basis(Vector3.UP, turn); var head := p[B.HEAD] - (p[B.SHO_L] + p[B.SHO_R]) * .5
	for q: int in [B.SHO_L, B.SHO_R, B.ELB_L, B.ELB_R, B.HAN_L, B.HAN_R]: p[q] = c + b * (p[q] - c)
	p[B.HEAD] = (p[B.SHO_L] + p[B.SHO_R]) * .5 + head; man._p = p


## Both hands on the grip, and the blade goes where the blow goes
func _swords(man: LivingMover, top: Vector3, hips: Vector3, f: Vector3, l: Vector3, pulls: float, s: float, dt: float) -> void:
	var z := man._size; var at := hips.lerp(top, .38) + f * .34 * z - l * .05; var dir := (f * .75 + Vector3.UP * .85 + l * .12).normalized(); var fast := 10.0; var walk := 1.0 - _ready
	if guards > 0.0 and move_ == "": at = hips.lerp(top, .80) + f * .36 * z - l * .10; dir = (Vector3.UP * .75 + l * .75 + f * .30).normalized(); fast = 16.0
	match move_:
		"cut": at = at.lerp(top + f * .10 * z + Vector3.UP * .26 * z - l * .10, pulls).lerp(hips.lerp(top, .35) + f * .50 * z + l * .06, s); dir = dir.lerp(Vector3.UP * .7 - f * .7, pulls).lerp(f - Vector3.UP * .25 + l * .2, s).normalized(); fast = 30.0
		"sweep": at = at.lerp(hips.lerp(top, .75) - l * .34 * z + f * .10 * z, pulls).lerp(hips.lerp(top, .60) + f * .48 * z + l * .10, s); dir = dir.lerp(-l * .8 - f * .4 + Vector3.UP * .3, pulls).lerp(f * .85 + l * .75 * smoothstep(.5, 1.0, s) - Vector3.UP * .05, s).normalized(); fast = 30.0
		"thrust": at = at.lerp(hips.lerp(top, .45) + f * .08 * z - l * .16, pulls).lerp(hips.lerp(top, .70) + f * .56 * z, s); dir = dir.lerp(f + Vector3.UP * .05, maxf(pulls, s)).normalized(); fast = 20.0
	# at rest it hangs beside him
	if walk > 0.0 and move_ == "": at = at.lerp(man._p[B.HAN_R], walk); dir = dir.lerp((Vector3.DOWN + f * .6).normalized(), walk).normalized()
	_dir = (_dir + (dir - _dir) * minf(1.0, dt * fast)).normalized() if _dir.length() > .1 else dir
	man._arm_to(1, at, Vector3.DOWN - l * .5, 1.0 if walk < 1.0 else 0.0)
	if man.wounds[0] < .5 and man.body.heft[B.HAN_L] > .01: man._arm_to(0, at - _dir * .16, Vector3.DOWN + l * .5, _ready)
	man._tip(); _hold_blade(man, _dir, 99.0, dt)


## The blade is where his right hand is
func _hold_blade(man: LivingMover, dir: Vector3, fast: float, dt: float) -> void:
	_dir = (_dir + (dir.normalized() - _dir) * minf(1.0, dt * fast)).normalized() if _dir.length() > .1 else dir.normalized(); var h := man.body.points[B.HAN_R] + _dir * .05; blade = [h, h + _dir * LONG]
