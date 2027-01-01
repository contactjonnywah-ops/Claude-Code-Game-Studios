extends RefCounted
## What a man who loses a hand, an arm, a foot or a leg promises. A test gives back what is wrong, or nothing.

const B := preload("res://addons/living_bodies/living_body.gd")
const MIXED: Array[Dictionary] = [{ "leg_l": 1 }, { "leg_r": 2 }, { "leg_l": 3 }, { "arm_r": 1 }, { "arm_l": 2 }, { "arm_r": 3 }, { "arm_l": 1, "arm_r": 1 }, { "arm_l": 3, "arm_r": 2 }, { "leg_l": 1, "leg_r": 1 }, { "leg_l": 2, "leg_r": 3 }, { "arm_l": 1, "leg_l": 1 }, { "arm_l": 1, "leg_r": 1 }, { "arm_r": 2, "leg_r": 2 }, { "arm_r": 3, "leg_l": 2 }]


func _trial(more: Dictionary) -> LimbsTrial:
	var plan := { course = TrainingCourse.new(0, .3, ["flat", "flat", "flat", "flat"]), speed = 1.0, seconds = 40.0, lost = {} }; plan.merge(more, true)
	return LimbsTrial.new(plan)


func _wait(t: TrainingTrial, seconds: float) -> void:
	for k in int(seconds * 60): t.tick()


func test_with_every_limb_there_he_moves_exactly_as_before() -> String:
	var plan := { course = TrainingCourse.new(0, .4, ["flat", "rubble"]), speed = 1.2, seconds = 9.0, pushes = 1.5 }; var a := TrainingTrial.new(plan); var b := TrainingTrial.new(plan); b.man.senses.append(LimbSense.new())
	for k in 360:
		a.tick(); b.tick()
		if a.man.body.points != b.man.body.points: return "another pose after %.2f s" % (k / 60.0)
	return ""


func test_what_is_gone_weighs_touches_and_bears_nothing() -> String:
	var bad := ""
	for lost in MIXED:
		var t := _trial({ lost = lost, when = 2.0 }); _wait(t, 5.0); var heavy := 0.0; var gone := 0.0
		for q in B.TIP: heavy += t.man.body.heft[q]; gone += B.HEFT[q]
		if t.ghost > 0.0: bad += "%s: something that is gone is used for %.2f s; " % [lost, t.ghost]
		if heavy > gone - .4 * lost.size(): bad += "%s weighs %.1f of %.1f kg; " % [lost, heavy, gone]
		if t.limbs.loose.size() != lost.size(): bad += "%s: %d parts lie there; " % [lost, t.limbs.loose.size()]
	return bad


func test_a_leg_lost_under_load_lets_him_fall_to_that_side() -> String:
	var bad := ""
	for e in 2: for level in [2, 3]:
		var t := _trial({ lost = { LimbSense.NAMES[e]: level }, when = 2.0, speed = 0.0, blow = 0.0 }); _wait(t, 4.0); var side := 1.0 - 2.0 * e
		if not t.fell or t.fell_to * side < .05: bad += "%s %d: %s, %.2f m; " % [LimbSense.NAMES[e], level, "fell" if t.fell else "stood", t.fell_to * side]
	return bad


func test_he_understands_by_looking_and_not_without() -> String:
	var bad := ""
	for blind in [0.0, 1.0]:
		var t := _trial({ lost = { "arm_l": 2, "arm_r": 2 }, when = 2.0, speed = 0.0, wounds = { "head": blind } }); _wait(t, 4.2); var saw := t.limbs.knows[2] and t.limbs.knows[3]
		if saw != (blind == 0.0): bad += "%s, after 2.2 s he %s; " % ["blind" if blind else "seeing", "knows" if saw else "does not know"]
	return bad


func test_a_blow_or_a_limb_on_the_ground_is_no_loss() -> String:
	var t := _trial({ speed = 0.0 }); _wait(t, 2.0); t.man.push(t.man.body.points[B.HAN_L], Vector3(1.2, 0, 0)); t.limbs.loose.append(LooseLimb.new(t.man.body, [B.ELB_L, B.HAN_L], Vector3(0, 0, 1), t.man._ground, t.man._wall)); _wait(t, 3.0)
	return "" if t.limbs.gait == "" and t.man.gaze == Vector3.ZERO and t.limbs._grip == 0.0 else "he looks for a loss that is none"


func test_he_tries_what_is_gone_at_most_twice() -> String:
	var bad := ""
	for lost: Dictionary in [{ "arm_l": 2 }, { "leg_r": 2 }, { "arm_r": 1 }]:
		var t := _trial({ lost = lost, when = 2.0, seconds = 60.0 }); _wait(t, 14.0); var early := t.limbs.tries.duplicate(); _wait(t, 10.0); var most: int = early.max()
		if most < 1 or most > 2 or early != t.limbs.tries: bad += "%s: %s, later %s; " % [lost, early, t.limbs.tries]
	return bad


func test_the_other_hand_takes_the_stump() -> String:
	var bad := ""
	for e in 2:
		var t := _trial({ lost = { LimbSense.NAMES[2 + e]: 2 }, when = 2.0, speed = 0.0 }); _wait(t, 3.9); var off := t.man.body.points[B.HAN_R - e].distance_to(t.limbs.stump(t.man, 2 + e))
		if off > .20: bad += "%s: his hand is %.2f m away; " % [LimbSense.NAMES[2 + e], off]
	return bad


func test_he_moves_again_after_every_loss_early() -> String: return _again(MIXED.slice(0, 7))
func test_he_moves_again_after_every_loss_late() -> String: return _again(MIXED.slice(7))


func _again(some: Array[Dictionary]) -> String:
	var bad := ""
	for lost in some:
		var t := _trial({ lost = lost, when = 2.0 }); while not t.over and t.moved_again < 0.0: t.tick()
		if t.moved_again < 0.0: bad += "%s: %s, %.1f m; " % [lost, t.limbs.gait, t.man.at.z]
	return bad


func test_asked_for_what_he_cannot_do_he_does_what_he_can() -> String:
	var bad := ""
	for q: Array in [[{ "leg_l": 2, "leg_r": 2 }, 0, ["walk", "hop", "stump"], false], [{ "leg_l": 3 }, 0, ["hop"], true], [{ "arm_l": 3, "arm_r": 3 }, 2, ["crawl"], false], [{ "arm_l": 3, "arm_r": 3, "leg_l": 3, "leg_r": 3 }, 2, ["seat"], true]]:
		var t := _trial({ lost = q[0], posture = "sitting", speed = .3 }); _wait(t, 3.0); t.man.take(q[1]); _wait(t, 5.0)
		if (t.limbs.gait in q[2]) != q[3] or t.man.state == LivingMover.State.FALL: bad += "%s asked for %d: %s; " % [q[0], q[1], t.limbs.gait]
	return bad


func test_other_builds_move_on_too() -> String:
	var bad := ""
	for body: Array in [[.62, .72, .78], [1.14, 1.0, 1.04], [.92, 1.3, 1.08]]:
		for lost: Dictionary in [{ "leg_l": 1 }, { "arm_r": 2, "leg_r": 2 }, { "leg_l": 2, "leg_r": 2 }]:
			var t := _trial({ lost = lost, body = TrainingTrial.built.callv(body) }); _wait(t, 9.0); var o := t.report()
			if o.far < .8 or o.under > .01 or o.falls > 1: bad += "%s %s: %.1f m, %d falls, under %.3f; " % [body, lost, o.far, o.falls, o.under]
	return bad


func test_the_first_time_he_does_not_get_up_on_one_leg() -> String:
	var t := _trial({ lost = { "leg_l": 2 }, when = 2.0, speed = .8, seconds = 40.0 }); var tried := false; var low := 0.0; var hopped := false
	while not t.over and not hopped:
		t.tick(); tried = tried or t.man.why == "one leg did not get him up"
		if tried and t.limbs.gait == "crawl" and t.man.state == LivingMover.State.ON: low += 1.0 / 60
		hopped = tried and t.limbs.gait == "hop" and t.man.state == LivingMover.State.ON
	return "" if tried and low > 2.0 and hopped else "tried in vain: %s, crawled %.1f s, hopped later: %s" % [tried, low, hopped]


func test_he_crawls_on_three_when_he_can() -> String:
	var bad := ""
	for q: Array in [[{ "arm_l": 1 }, "crawl"], [{ "arm_r": 3 }, "crawl"], [{ "leg_l": 2 }, "crawl"], [{ "arm_l": 3, "arm_r": 3 }, "knees"]]:
		var t := _trial({ lost = q[0], posture = "crawling", speed = .4 }); _wait(t, 5.0)
		if t.limbs.gait != q[1]: bad += "%s: %s; " % [q[0], t.limbs.gait]
	return bad
