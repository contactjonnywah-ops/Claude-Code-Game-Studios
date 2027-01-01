class_name TrainingTrial
extends RefCounted
## One man, one course, one try: walks, runs, jumps, is pushed, trips, and is measured all the way.
## What hurts is part of the measure: a wounded leg that bears him, a wounded head that shakes. Nobody tells him
## how to limp; limping is what is left when it should hurt less and he still wants to get there.

const B := preload("res://addons/living_bodies/living_body.gd")
## A man standing with his arms out: where the 18 parts are, seen from his hips
const REST: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0, .71, .02), Vector3(.19, .46, 0), Vector3(-.19, .46, 0), Vector3(.422, .286, 0), Vector3(-.422, .286, 0), Vector3(.10, -.03, 0), Vector3(-.10, -.03, 0), Vector3(.128, -.459, .012), Vector3(-.128, -.459, .012), Vector3(.422, .286, 0), Vector3(-.422, .286, 0), Vector3(.638, .124, 0), Vector3(-.638, .124, 0), Vector3(.150, -.888, 0), Vector3(-.150, -.888, 0), Vector3(0, 0, 0)]

var man: LivingMover
var course: TrainingCourse
var plan: Dictionary
var time := 0.0
var m := { }                            ## what was measured: see report()
var over := false
var stuck := 0.0

var _r := RandomNumberGenerator.new()
var _was := PackedVector3Array()
var _v := PackedVector3Array()
var _next_push := 3.0
var _far := 0.0
var _jumped := -9.0
var _n := 0


## How somebody is built. `long`: legs and arms; `wide`: shoulders and hips; `tall`: his trunk
static func built(long := 1.0, wide := 1.0, tall := 1.0, arms := 1.0) -> Array[Transform3D]:
	var o: Array[Transform3D] = []
	for q in REST.size():
		var p := REST[q]
		if q in [B.Part.PELVIS, B.Part.CHEST, B.Part.CLOTH]: pass
		elif q == B.Part.HEAD: p.y *= tall
		elif q in [B.Part.THIGH_L, B.Part.THIGH_R, B.Part.SHIN_L, B.Part.SHIN_R, B.Part.FOOT_L, B.Part.FOOT_R]:
			var hip := REST[B.Part.THIGH_L if p.x > 0 else B.Part.THIGH_R]; p = hip * Vector3(wide, 1, 1) + (p - hip) * long
		else:
			var sho := REST[B.Part.ARM_L if p.x > 0 else B.Part.ARM_R]; p = sho * Vector3(wide, tall, 1) + (p - sho) * long * arms
		o.append(Transform3D(Basis(), p + Vector3(0, .888 * long + .115 * long, 0)))
	return o


## `plan_`: posture, wounds, speed, course (TrainingCourse), pushes (metres a second, 0: none), jumps, seconds, seed, turn,
## body (how he is built) or man (a LivingMover that is there already)
func _init(plan_: Dictionary, learned := {}) -> void:
	plan = plan_; course = plan.course; _r.seed = plan.get("seed", 1)
	man = plan.man if plan.has("man") else LivingMover.new(plan.get("body", built()), course.ground, course.wall, learned); man.hold = course.hold; man.seen = course.seen
	var w: Dictionary = plan.get("wounds", {})
	for n: String in w: man.wounds[LivingMover.WOUNDS.find(n)] = w[n]
	man.posture = LivingMover.POSTURES.find(plan.get("posture", "upright")) as LivingMover.Posture; man._mixed_for = []; man._learn(); man._settle(); man._was = man.body.points.duplicate()
	if man.posture != LivingMover.Posture.UPRIGHT: man._way = [[plan.posture, 1.0]]; man._begin(); man._was = man.body.points.duplicate()
	for n in ["pain", "effort", "jerk", "slide", "under", "pop", "knee", "off", "danger", "moving", "ups"]: m[n] = 0.0
	m.pushes = 0; m.stations = {}


## Goes on by a sixtieth of a second. `dt` is always the same, so that every try can be repeated
func tick(dt := 1.0 / 60) -> void:
	time += dt; var way := Vector3(0, 0, 1)
	# he keeps to the middle of the lane
	var to := (way + Vector3(clampf(-man.at.x * .8, -.7, .7), 0, 0)).normalized(); man.want = to * float(plan.speed) if time > 1.2 else Vector3.ZERO
	if plan.has("turn") and time > 1.2: man.want = Vector3(sin(time * plan.turn), 0, cos(time * plan.turn)) * plan.speed
	var push: float = plan.get("pushes", 0.0)
	if push > 0.0 and time > _next_push:
		_next_push = time + _r.randf_range(2.2, 4.0)
		if man.state == LivingMover.State.ON:
			var a := _r.randf() * TAU; man.push(man.body.points[B.SHO_L].lerp(man.body.points[B.SHO_R], _r.randf_range(.2, .8)), Vector3(cos(a), 0, sin(a)) * push * _r.randf_range(.6, 1.2)); m.pushes += 1
	if plan.get("jumps", false) and time - _jumped > 1.2:
		for g in course.gaps: if man.at.z < g.x and man.at.z + maxf(man.go.z, .5) * .34 > g.x - .12 and man.jump(.26 + .10 * (g.y - g.x)): _jumped = time
		if int(time) % 6 == 0 and course.at(man.at.z) == "flat" and man.jump(): _jumped = time
	man.tick(dt); _measure(dt)
	var name := course.at(man.at.z); m.stations[name] = maxf(m.stations.get(name, 0.0), man.at.z)
	if man.at.z > _far + .15: _far = man.at.z; stuck = 0.0
	elif time > 2.0 and man.state == LivingMover.State.ON and float(plan.speed) > 0.0 and not plan.has("turn"): stuck += dt
	if man.at.z > course.long or time >= float(plan.seconds) or stuck > 7.0: over = true


func _measure(dt: float) -> void:
	var p := man.body.points; _n += 1
	if _was.is_empty(): _was = p.duplicate(); _v.resize(p.size()); return
	var on := man.state == LivingMover.State.ON; var up := on and man.posture == LivingMover.Posture.UPRIGHT; var w := man.wounds; var hurt := 0.0; var a_of := func(k: int) -> float: return (((p[k] - _was[k]) / dt - _v[k]) / dt).length()
	var a_all := 0.0; var work := 0.0
	for k in B.TIP:
		var v := (p[k] - _was[k]) / dt; var a := (v - _v[k]) / dt; a_all += minf(a.length(), 200.0) * B.HEFT[k]; work += absf((a + Vector3.UP * 9.81).dot(v)) * B.HEFT[k]
		if on and a.length() > 260.0: m.pop += 1.0
		var in_ := course.ground(p[k].x, p[k].z) - p[k].y
		if in_ > .03: m.under += dt * minf(in_, .2)
	if time > 1.3:
		m.jerk += a_all / 83.0 * dt; m.effort += work / 83.0 * dt
		# knees bent all the time are hard work, too
		if up:
			# leaning away from the leg that bears him pulls at that hip
			m.effort += maxf(0.0, (p[B.HIP_L].lerp(p[B.HIP_R], .5) - p[B.SHO_L].lerp(p[B.SHO_R], .5)).dot(man._left()) * (1.0 - 2.0 * man._stand) / man._back) * 15.0 * dt
			m.effort += maxf(0.0, .96 - (p[B.HIP_L].distance_to(p[B.ANK_L + man._stand]) / (man._leg[0] + man._leg[1]))) * 4.0 * dt
		for e in 2:
			if w[4 + e] > 0.0:
				var bears := 0.0
				if on: bears = float(man._on[e]) * (.5 if man._on[1 - e] else 1.0) * (1.0 if up else .35)
				# leaning over the leg takes load off the hip; a hand on the thigh helps a little
				var over := (p[B.SHO_L].lerp(p[B.SHO_R], .5) - p[B.HIP_L].lerp(p[B.HIP_R], .5)).dot(man._left()) * (1.0 - 2.0 * e); bears *= 1.0 - .40 * clampf(over / .09, 0.0, 1.0)
				var bent := PI - _angle(p[B.HIP_L + e], p[B.KNE_L + e], p[B.ANK_L + e])
				var held := 1.0 if minf(p[B.HAN_L].distance_to(p[B.HIP_L + e].lerp(p[B.KNE_L + e], .6)), p[B.HAN_R].distance_to(p[B.HIP_L + e].lerp(p[B.KNE_L + e], .6))) < .17 else 0.0
				hurt += w[4 + e] * (1.0 - .22 * held) * (.12 + bears * (2.2 + bent * .9) + (0.0 if up else bent * .2) + a_of.call(B.KNE_L + e) * .008)
			if w[e] > 0.0:
				var hang := (p[B.SHO_L + e] - p[B.HAN_L + e]).normalized().y; var bent := _angle(p[B.SHO_L + e], p[B.ELB_L + e], p[B.HAN_L + e])
				hurt += w[e] * (maxf(hang, 0.0) * .5 + absf(bent - 1.6) * .25 + a_of.call(B.HAN_L + e) * .012 + (1.6 if on and man._on[2 + e] and not up else 0.0))
		if w[2] > 0.0: hurt += w[2] * (a_of.call(B.HEAD) * .045 + (0.35 if p[B.HEAD].distance_to(p[B.HAN_L]) > .30 and p[B.HEAD].distance_to(p[B.HAN_R]) > .30 else 0.0))
		if w[3] > 0.0:
			var t := B._torso(p, false); var long := maxf(0.0, t.z.angle_to(B._torso(p, true).z)); var belly := (p[B.SHO_L] + p[B.SHO_R]) * .5 - t.y * man._back * .66 + t.z * .1
			hurt += w[3] * ((a_of.call(B.SHO_L) + a_of.call(B.SHO_R)) * .028 + long * .6 + absf(t.y.y - .88) * (5.0 if up else .3) + minf(belly.distance_to(p[B.HAN_L]), belly.distance_to(p[B.HAN_R])) * 1.2)
		m.pain += hurt * dt
	if on:
		# a limb that bears him must not slide
		for q in 4:
			var i: int = (B.ANK_L + q if up else B.KNE_L + q) if q < 2 else B.HAN_L + q - 2
			if man.posture == LivingMover.Posture.SITTING and q < 2: i = B.ANK_L + q
			if man._on[q] and not (up and q > 1) and man._air[q] <= 0.0:
				var d := p[i] - _was[i]; d.y = 0.0; var by := d.length() / dt - (.45 if up else .08); if by > 0.0 and by < 8.0: m.slide += by * dt
		m.danger += man._danger * dt; m.moving += dt if man.go.length() > .3 or man._v.length() > .1 else 0.0
		for e in 2: if _fold(p, e) < -.05: m.knee += dt
	else: m.off += dt
	for k in B.TIP: _v[k] = (p[k] - _was[k]) / dt
	_was = p.duplicate()


static func _angle(a: Vector3, b: Vector3, c: Vector3) -> float: return (a - b).angle_to(c - b)


## How far a knee folds the right way round; below zero it is broken
static func _fold(p: PackedVector3Array, e: int) -> float:
	var f := B._torso(p, true); var d := (p[B.KNE_L + e] - p[B.HIP_L + e]).normalized(); var turn := (d - f.y) / maxf(1.0 - f.y.dot(d), .05)
	return -(p[B.ANK_L + e] - p[B.KNE_L + e]).dot((f.z - turn * f.z.dot(d)).normalized())


## Runs it to the end
func run() -> Dictionary:
	while not over: tick()
	return report()


## What came of it, for each second or metre so that short and long tries compare
func report() -> Dictionary:
	var far := maxf(man.at.z, 0.0); var o := { far = far, whole = far / course.long, time = time, speed = far / maxf(time - 1.2, .1), falls = man.log_.falls, trips = man.log_.trips, caught = man.log_.caught, slips = man.log_.slips, steps = man.log_.steps, jumps = man.log_.jumps, pushes = m.pushes, stuck = stuck > 7.0, why = man.why }
	for n in ["pain", "effort", "jerk", "slide", "under", "pop", "knee", "off", "danger"]: o[n] = m[n] / maxf(time, .1)
	return o
