class_name ArrowTrial
extends RefCounted
## One man and the arrows shot at him, measured. Used to teach, to test and to look at ArrowSense.
## `plan`: posture, speed, wounds, body, seed, seconds, helmet, sense (false: he has none),
## shots: [{ at (seconds), place ("thigh_l", "chest" ...), way (radians round him the arrow comes from: 0 ahead, PI / 2 his left),
## speed, far, kind, off (metres it goes wide: to his left, up), sure (true: it is steered, so that it hits a leg that swings) }]

const B := preload("res://addons/living_bodies/living_body.gd")
const PLACES: Array[String] = ["head", "neck", "shoulder_l", "shoulder_r", "arm_l", "arm_r", "forearm_l", "forearm_r", "hand_l", "hand_r", "chest", "belly", "back", "thigh_l", "thigh_r", "shin_l", "shin_r", "foot_l", "foot_r"]
const H := 1.0 / 60

var t: TrainingTrial
var man: LivingMover
var sense: ArrowSense
var plan: Dictionary
var time := 0.0
var shot: Array[ArrowSense.Thing] = []
var m := { jerk = 0.0, hurt = 0.0, through = 0.0, open = 0.0, danger = 0.0, moved = 0.0, onset = -1.0, fast = 0.0, load = 0.0, whip = 0.0, turn = 0.0, away = 0.0, grip = 0.0, gripped = 0.0, deepest = 0.0, bent = 0.0, trunk = 0.0, first = -1.0 }

var _next := 0
var _was := PackedVector3Array()
var _v := PackedVector3Array()
var _parts: Array[Transform3D] = []
var _hit_at := -1.0
var _hit_from := Vector3.ZERO
var _hit_go := Vector3.ZERO
var _nock := Vector3.INF
var _head := Vector3.ZERO


func _init(plan_: Dictionary, numbers := {}) -> void:
	plan = plan_; var p := { course = plan.get("course", TrainingCourse.new(1, .3, ["flat", "flat", "flat", "flat"])), speed = 0.0, seconds = 1e9, posture = "upright" }; p.merge(plan, true); t = TrainingTrial.new(p); man = t.man
	if plan.get("sense", true): sense = ArrowSense.new(numbers); sense.helmet = plan.get("helmet", false); man.senses.append(sense)
	else: sense = ArrowSense.new(numbers); sense.learned = {}


## Where to aim for that place
func spot(place: String) -> Vector3:
	var p := man.body.points; var e := 1 if place.ends_with("_r") else 0; var f := B._torso(p, false); var top := (p[B.SHO_L] + p[B.SHO_R]) * .5; var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5
	match place.trim_suffix("_l").trim_suffix("_r"):
		"head": return man.parts[B.Part.HEAD] * (Vector3(0, .055, .02) * man._size)
		"neck": return top.lerp(p[B.HEAD], .55)
		"shoulder": return p[B.SHO_L + e] - f.y * .015
		"arm": return p[B.SHO_L + e].lerp(p[B.ELB_L + e], .6)
		"forearm": return p[B.ELB_L + e].lerp(p[B.HAN_L + e], .5)
		"hand": return man.parts[B.Part.HAND_L + e] * (Vector3(.05 * (1.0 - 2.0 * e), -.04, 0) * man._size)
		"chest", "back": return hips.lerp(top, .70) + f.x * .03
		"belly": return hips.lerp(top, .30)
		"thigh": return p[B.HIP_L + e].lerp(p[B.KNE_L + e], .55)
		"shin": return p[B.KNE_L + e].lerp(p[B.ANK_L + e], .5)
	return man.parts[B.Part.FOOT_L + e] * (Vector3(0, -.055, .06) * man._size)


## Shoots so that it gets there if he goes on as he does
func shoot(s: Dictionary) -> ArrowSense.Thing:
	var speed: float = s.get("speed", 48.0); var way: float = s.get("way", 0.0) + man.yaw; var out := Vector3(sin(way), 0, cos(way)); var far: float = s.get("far", 14.0); var to := spot(s.place); var off: Vector2 = s.get("off", Vector2.ZERO); var kind: String = s.get("kind", "arrow"); var drag: float = ArrowSense.KINDS[kind].drag
	to += man._left() * off.x + Vector3.UP * off.y; var from := to + out * far + Vector3.UP * float(s.get("high", .3)); var long := (exp(drag * far) - 1.0) / (drag * speed) if drag * far < 3.0 else far / speed
	to += man.go * long; var v := (to - from) / long + Vector3.UP * .5 * LivingMover.G * long; v = v.normalized() * v.length() * (drag * far / (1.0 - exp(-drag * far)) if drag * far < 3.0 else 1.0); return sense.shoot(from, v, kind)


func tick() -> void:
	time += H; var shots: Array = plan.get("shots", [])
	while _next < shots.size() and time >= float(shots[_next].at): shot.append(shoot(shots[_next])); _next += 1
	for k in shot.size():
		var o := shot[k]
		if shots[k].get("sure", false) and o.state == ArrowSense.FLIES and not o.passed: var to := spot(shots[k].place) - o.tip; if to.length() < 6.0 and to.dot(o.v) > 0.0: o.v = o.v.length() * (to + man.go * to.length() / o.v.length()).normalized()
	if man.senses.is_empty(): for o in sense.things: if o.state == ArrowSense.FLIES: sense._fly(_ghost(), o, H)
	t.tick(H); _measure()


## Without the sense arrows fly by as if he were not there
func _ghost() -> LivingMover: man.dead = true; _alive.call_deferred(); return man
func _alive() -> void: man.dead = false


func run() -> Dictionary:
	while time < float(plan.get("seconds", 7.0)): tick()
	return report()


func _measure() -> void:
	var p := man.body.points
	if _was.is_empty(): _was = p.duplicate(); _v.resize(p.size()); _parts = man.parts.duplicate(); _head = man.parts[B.Part.HEAD].basis.z; return
	var w: ArrowSense.Wound = sense.wounds[0] if sense.wounds else null; var after := w.t if w else -1.0; var a_all := 0.0; var on := man.state in [LivingMover.State.ON, LivingMover.State.RISE]
	for k in B.TIP:
		var v := (p[k] - _was[k]) / H; var a := ((v - _v[k]) / H).length()
		if after > .08 or time > 1.5 and after < 0.0: a_all += minf(a, 300.0) * B.HEFT[k]
		if k in [B.HAN_L, B.HAN_R] and after > .3 and on: m.fast = maxf(m.fast, (v - man.body.going()).length())
		_v[k] = v
	var turn := _head.angle_to(man.parts[B.Part.HEAD].basis.z) / H; _head = man.parts[B.Part.HEAD].basis.z
	if on: m.turn = maxf(m.turn, turn)
	if time > 1.5: m.jerk += a_all / 83.0 * H; m.danger += man._danger * H
	if w:
		var s := man.parts[w.thing.part] if w.stuck else Transform3D(); var at := s * w.thing.local.origin if w.stuck else p[B.HEAD]
		if _hit_at < 0.0: _hit_at = time; _hit_from = at; _hit_go = man.go; m.first = at.distance_to(p[B.HEAD])
		if after < .60 and after > .02:
			var by := at - _hit_from - _hit_go * after; m.moved = maxf(m.moved, by.length()); m.away = maxf(m.away, by.dot(-w.from))
			if m.onset < 0.0 and by.length() > .012 and after > .05: m.onset = after
		if after > .5:
			var end := s * (w.thing.local * Vector3(0, 0, .3)) if w.stuck else Vector3.INF
			if _nock != Vector3.INF and w.stuck and on: m.whip = maxf(m.whip, ((end - _nock) / H - man.body.going()).length())
			_nock = end
			if w.group == "leg" and on and man.posture == LivingMover.Posture.UPRIGHT: m.load += float(man._on[w.side]) * (.5 if man._on[1 - w.side] else 1.0) * w.bad * H
		if after > .8 and after < 3.5 and w.hand >= 0 and w.stuck:
			var near := grip_far(w); m.open += clampf(near - .06, 0.0, .4) * H
			if near < .06: m.gripped += H
		if on: var up := B._torso(p, false).y; m.trunk = maxf(m.trunk, up.angle_to(Vector3.UP) if man.posture == LivingMover.Posture.UPRIGHT else 0.0); m.bent += up.angle_to(Vector3.UP) * H if man.posture == LivingMover.Posture.UPRIGHT else 0.0
		var deep := through(); m.through += deep * H; m.deepest = maxf(m.deepest, deep)
	_was = p.duplicate(); _parts = man.parts.duplicate()


## From the middle of his palm to the shaft
func grip_far(w: ArrowSense.Wound) -> float:
	var best := INF
	for e in 2:
		if w.group == "arm" and e == w.side: continue
		var q := man.parts[B.Part.HAND_L + e] * (ArrowSense.PALM * Vector3(1.0 - 2.0 * e, 1, 1) * man._size); best = minf(best, q.distance_to(Geometry3D.get_closest_point_to_segment(q, w.thing.tip - w.thing.dir * w.thing.deep, w.thing.nock())))
	return best


## How deep any limb is in any shaft that sticks in him, as he is drawn: skin and hands
func through() -> float:
	var worst := 0.0
	for w in sense.wounds:
		if not w.stuck: continue
		var o := w.thing; var here := man.parts[o.part] * o.local; var out := here.basis.z.normalized(); var root := here.origin + out * (o.deep + .03); var end := here.origin + out * o.long; worst = maxf(worst, man._y(end) - end.y)
		for s in ArrowSense.shapes(man):
			if s[5] == o.part or s[0] == "trunk" and o.part in [B.Part.CHEST, B.Part.PELVIS] or s[0] in ["neck", "head"] and w.kind in ["head", "neck"] or ArrowSense._joined(s[5], o.part): continue
			if s[0] == "hand":
				var h := man.parts[s[5]].affine_inverse(); var mid := ArrowSense.PALM * Vector3(1.0 - 2.0 * s[1], 1, 1); worst = maxf(worst, ArrowSense._out_of_hand(h * root / man._size - mid, h * end / man._size - mid).length() - .004)
			else: worst = maxf(worst, ArrowSense._inside(s, root, end) - .012)
	return worst


## What came of it
func report() -> Dictionary:
	var o := m.duplicate(); var w: ArrowSense.Wound = sense.wounds[0] if sense.wounds else null; o.falls = man.log_.falls; o.why = man.why; o.doing = man.doing(); o.far = man.at.z; o.hits = sense.log_.hits; o.log = sense.log_
	if w: o.place = w.place; o.bad = w.bad; o.known = w.known; o.known_at = w.known_at; o.held_at = w.held_at; o.will = w.will; o.hand = w.hand; o.done = w.done; o.short = w.grip.get("short", 0.0); o.snapped = w.thing.snapped
	return o
