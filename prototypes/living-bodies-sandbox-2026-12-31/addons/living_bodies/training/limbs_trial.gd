class_name LimbsTrial
extends TrainingTrial
## A try for a man with parts missing. `plan` also has: lost = { "leg_l": level, .. }, when (seconds; 0: he has lived
## with it for long), gait (the only way he may move), blow (metres a second).
## Measured besides: load on a stump, weight outside of what bears him, limbs that slide, rubbing on the ground,
## and whether anything that is gone ever touches, bears or weighs something.

var limbs: LimbSense
var was_on := [false, false, false, false]
var moved_again := -1.0                 ## seconds until he goes on after it happened; -1: never
var ghost := 0.0                        ## how often something that is not there did something
var fell_to := 0.0                      ## metres to the side of the lost limb, a second after it was lost
var fell := false

var _hit := -1.0
var _z := 0.0
var _x := Vector3.ZERO


func _init(plan_: Dictionary, learned := {}) -> void:
	super(plan_); limbs = LimbSense.new(learned) if learned else LimbSense.new(); man.senses.append(limbs); limbs.only = plan.get("gait", "")
	for n in ["stump", "out", "rub", "slip", "hold", "head"]: m[n] = 0.0
	if plan.get("when", 0.0) <= 0.0: for n: String in plan.lost: limbs.lose(man, n, plan.lost[n], Vector3.ZERO, false)


func tick(dt := 1.0 / 60) -> void:
	if _hit < 0.0 and plan.get("when", 0.0) > 0.0 and time >= plan.when:
		_hit = time; _x = man.at
		for n: String in plan.lost:
			var side := 1.0 if n.ends_with("_l") else -1.0; limbs.lose(man, n, plan.lost[n], Vector3(-side, 0, .2) * float(plan.get("blow", 1.0)))
	super(dt)


func _measure(dt: float) -> void:
	super(dt)
	if time < 1.3 or limbs.gait == "": return
	var b := man.body; var p := b.points; var on := man.state == LivingMover.State.ON; var v := b.going(); v.y = 0.0
	if _hit > 0.0:
		if time - _hit < 1.0: fell_to = (man.at - _x).x
		if man.state == LivingMover.State.FALL and time - _hit < 2.5: fell = true
		if time - _hit < 2.0: _z = man.at.z
		elif moved_again < 0.0 and on and man.at.z > _z + .8: moved_again = time - _hit
	for g in b.gone:
		if p[g.x].distance_to(p[g.y]) > .02 or b.heft[g.x] > .01 or b._thick[g.x] > 0.0: ghost += dt
	for q in 4:
		if limbs.lost[q] == LimbSense.ALL and (man._on[q] or limbs.load_[q] > .001) or limbs.lost[q] >= LimbSense.MIDDLE and q > 1 and man._on[q] and on: if on: ghost += dt
	if not on or limbs.gait == "walk": return
	var at := PackedVector3Array(); var where := []
	for q in 4:
		var k := limbs.touches(q); var sore: float = [0.0, 1.0 if limbs.gait in ["stump", "seat"] and q < 2 else .15, .9, 0.0][limbs.lost[q]]; sore = .3 if q > 1 and sore > 0.0 else sore; m.stump += sore * limbs.load_[q] * dt
		if man._on[q]:
			at.append(LivingMover._flat_(p[k])); where.append(q)
			if was_on[q]: var d := p[k] - _last[q]; d.y = 0.0; var by := d.length() / dt - (.12 if k < B.TOE_L else .3); if by > 0.0 and by < 6.0: m.slip += by * dt
		was_on[q] = man._on[q]; _last[q] = p[k]
	if limbs.gait == "crawl":
		var c := Vector3.ZERO; var all := 0.0
		for k in B.COUNT: c += p[k] * b.heft[k]; all += b.heft[k]
		m.out += (LivingMover._flat_(c / all) - LimbSense.inside(c / all, at, .05)).length() * dt
	if limbs.gait == "drag": m.rub += limbs.load_[4] * .5 * 9.81 * v.length() * dt
	# to hold himself up on bent arms or a bent leg is work as well
	for q in 4: if man._on[q]: m.hold += limbs.load_[q] * (1.0 if q > 1 else .3 if limbs.gait in ["crawl", "knees"] else .8 * (1.0 - p[B.HIP_L + q].distance_to(p[B.ANK_L + q]) / (man._leg[0] + man._leg[1])) * 6.0) * dt if q > 1 or limbs.lost[q] < 2 else 0.0
	m.head += maxf(0.0, .16 - (p[B.HEAD].y - course.ground(p[B.HEAD].x, p[B.HEAD].z))) * dt

var _last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


func report() -> Dictionary:
	var o := super()
	for n in ["stump", "out", "rub", "slip", "hold", "head"]: o[n] = m[n] / maxf(time, .1)
	o.gait = limbs.gait; o.ghost = ghost; o.again = moved_again; o.fell = fell; o.fell_to = fell_to; o.tries = limbs.tries.duplicate(); o.knows = not false in limbs.knows; o.hops = limbs.hops
	return o


## What is bad about a try with this gait. Speed is wanted, pain, work and roughness are not
static func score(o: Dictionary, p: Dictionary) -> float:
	var slow := clampf(1.0 - o.speed / float(p.speed), 0.0, 1.0); var work: float = (o.effort + o.rub + o.hold * 1.2) / maxf(o.speed, .15)
	return 1.6 * slow * slow + .8 * slow + .7 * o.falls / (1.0 + o.pushes * .5) + 1.2 * o.stump + .022 * work + .018 * o.jerk + 1.5 * o.slip + 25.0 * o.under + .05 * o.pop + 4.0 * o.knee + 4.0 * o.out + .15 * o.danger + 6.0 * o.head + (2.0 if o.stuck else 0.0)
