extends RefCounted
## What a body that moves by itself promises. A test gives back what is wrong, or nothing.

const B := preload("res://addons/living_bodies/living_body.gd")
const HURT: Array[String] = ["arm_l", "arm_r", "head", "torso", "leg_l", "leg_r"]
const SPEED := { "upright": .8, "sitting": .3, "crawling": .4 }


func _trial(more: Dictionary) -> TrainingTrial:
	var plan := { course = TrainingCourse.new(0, .4, ["flat", "flat", "flat"]), speed = 1.2, seconds = 9.0 }; plan.merge(more, true)
	return TrainingTrial.new(plan)


func _wait(t: TrainingTrial, seconds: float) -> void:
	for k in int(seconds * 60): t.tick()


func test_the_same_seed_builds_the_same_course() -> String:
	var a := TrainingCourse.new(5); var b := TrainingCourse.new(5)
	for k in 400: if a.ground(.3, k * .1) != b.ground(.3, k * .1): return "another height at %.1f m" % (k * .1)
	return ""


func test_he_walks_the_whole_course_without_falling() -> String:
	var o := _trial({ course = TrainingCourse.new(0, .5), seconds = 120.0 }).run()
	return "" if o.falls == 0 and o.whole > .98 else "%d falls (%s), %.0f %% of the way" % [o.falls, o.why, o.whole * 100]


func test_he_runs_and_stops() -> String:
	var t := _trial({ speed = 3.0 }); _wait(t, 5.0); var fast := t.man.body.going().length(); t.plan.speed = 0.0; _wait(t, 3.0)
	return "" if fast > 2.3 and t.man.log_.falls == 0 and t.man.go.length() < .2 else "%.1f m/s running, %.1f after stopping, %d falls" % [fast, t.man.go.length(), t.man.log_.falls]


func test_a_push_makes_him_step_and_a_hard_one_throws_him_over() -> String:
	var bad := ""
	for hard: float in [2.0, 9.0]:
		var t := _trial({ speed = 0.0 }); _wait(t, 2.0); var steps: int = t.man.log_.steps; t.man.push(t.man.body.points[B.SHO_L], Vector3(0, 0, -hard)); _wait(t, 2.0)
		if hard < 5.0 and (t.man.log_.falls or t.man.log_.steps == steps): bad += "a small push: %d falls, %d steps; " % [t.man.log_.falls, t.man.log_.steps - steps]
		if hard > 5.0 and t.man.log_.falls == 0: bad += "a hard push does nothing"
	return bad


func test_he_gets_up_again_from_every_side_in_every_posture() -> String:
	var bad := ""
	for n: String in SPEED:
		for a in 4:
			var t := _trial({ speed = 0.0, posture = n }); _wait(t, 2.0); t.man.push(t.man.body.points[B.SHO_L], Vector3(0, 0, 5).rotated(Vector3.UP, a * PI / 2)); t.man._fall("test"); _wait(t, 12.0)
			if t.man.state != LivingMover.State.ON or t.man.posture != LivingMover.POSTURES.find(n): bad += "%s, thrown to %d: %s; " % [n, a, t.man.doing()]
	return bad


func test_every_wound_moves_in_every_posture() -> String:
	var bad := ""
	for n: String in SPEED:
		for w in HURT:
			var o := _trial({ posture = n, speed = SPEED[n], wounds = { w: 1.0 } }).run()
			if o.falls or o.far < SPEED[n] * 7.8 * .35 or o.knee > .02 or o.under > .01: bad += "%s %s: %.1f m, %d falls, knee %.2f, under %.3f; " % [n, w, o.far, o.falls, o.knee, o.under]
	return bad


func test_what_hurts_carries_less() -> String:
	var bad := ""
	for e in 2:
		var t := _trial({ speed = .8, wounds = { HURT[4 + e]: 1.0 } }); var on := [0, 0]; _wait(t, 3.0)
		for k in 300:
			t.tick()
			for q in 2: if t.man._on[q] and not t.man._on[1 - q]: on[q] += 1
		if on[e] > on[1 - e] * .9: bad += "%s bears him %d ticks, the other %d; " % [HURT[4 + e], on[e], on[1 - e]]
		var c := _trial({ posture = "crawling", speed = .4, wounds = { HURT[e]: 1.0 } }); _wait(c, 3.0)
		for k in 200:
			c.tick()
			if c.man._on[2 + e]: bad += "crawls on %s; " % HURT[e]; break
	return bad


func test_what_he_learned_is_better_than_how_he_began() -> String:
	var bad := ""
	for n: String in SPEED:
		for w in HURT:
			var was := {}
			for p: String in SPEED: was[p] = { "whole": LivingMover.START[p] }
			var plan := { course = TrainingCourse.new(0, .4, ["flat", "rubble", "flat"]), posture = n, wounds = { w: 1.0 }, speed = SPEED[n], seconds = 12.0 }
			var a := TrainingTrial.new(plan, was).run(); var b := TrainingTrial.new(plan).run()
			if b.pain / maxf(b.speed, .05) >= a.pain / maxf(a.speed, .05): bad += "%s %s hurts %.2f, before %.2f; " % [n, w, b.pain / b.speed, a.pain / a.speed]
	return bad
