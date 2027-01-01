extends RefCounted
## What he promises about branches, curtains and beams. A test gives back what is wrong, or nothing.

const B := preload("res://addons/living_bodies/living_body.gd")
const SEEDS: Array[int] = [200, 201]    ## one from the left, one from the right


func _run(case: String, seed_: int, numbers: Variant = {}, build := []) -> Array:
	var t := BranchTrial.new(case, seed_, numbers, build); return [t.run(), t]


func test_a_branch_pushes_back_and_swings_home() -> String:
	var bad := ""; var bent := []
	for thick: float in [.007, .010]:
		var b := BendyThing.branch(Vector3(1.2, 1.5, 0), Vector3(-.3, 1.5, 0), thick); var r := b.rods[0]; var home := r.points[4]; r.still = false; b._asleep = false
		for q in 600:
			b._swing(r, LoosePoints.STEP)
			for j in 4: r.turn[j] += (r.points[4] - r.points[j]).cross(Vector3(0, 0, 8)) * pow(LoosePoints.STEP, 2) / b._soft(r, j, LoosePoints.STEP)
			r.place(); for j in 6: r.spin[j] = (r.turn[j] - r.was[j]) / LoosePoints.STEP
		bent.append(r.points[4].distance_to(home)); var over := 0.0
		for q in 360: b.tick(1.0 / 60, []); over = minf(over, r.points[4].z - home.z)
		if r.points[4].distance_to(home) > .01: bad += "%.0f mm thick it stays %.2f m off; " % [thick * 1000, r.points[4].distance_to(home)]
		if over > -.02: bad += "%.0f mm thick it does not swing past; " % (thick * 1000)
	return bad if bent[0] > bent[1] * 1.8 and bent[1] > .05 else bad + "8 N bend it %.2f and %.2f m" % bent


func test_he_lifts_or_moves_a_branch_with_the_hand_on_its_side() -> String:
	var bad := ""
	for case: String in ["head", "chest", "waist"]:
		for s in SEEDS:
			var t := BranchTrial.new(case, s); var hand := -1; var side := 0 if t.things[0].rods[0].root.x > 0.0 else 1
			while not t.over(): t.tick(); hand = maxi(hand, t.sense.hand_for(t.things[0]))
			var o := t.report()
			if o.face > .05 or o.on < .8 or not o.through or o.speed < .65 or o.falls: bad += "%s %d: face %.2f, hand on it %.2f, speed %.2f; " % [case, s, o.face, o.on, o.speed]
			if hand != side: bad += "%s %d: hand %d, the branch comes from %d; " % [case, s, hand, side]
	return bad


func test_it_springs_back_behind_him() -> String:
	var bad := ""
	for s in SEEDS:
		var t := BranchTrial.new("head", s); var r := t.things[0].rods[0]; var home := r.points.duplicate(); t.run()
		if t.man.at.z < home[6].z + .2 or t.things[0].held: bad += "he still holds it; "
		for q in 300: t.tick()
		if r.points[6].distance_to(home[6]) > .02: bad += "%.2f m from where it hung; " % r.points[6].distance_to(home[6])
	return bad


func test_what_is_not_in_his_way_changes_nothing() -> String:
	var bad := ""
	for case in BranchTrial.NOTHING:
		var a := BranchTrial.new(case, 200); var b := BranchTrial.new(case, 200, null)
		for q in 330: a.tick(); b.tick()
		if a.man.body.points != b.man.body.points: bad += "%s: he moves differently; " % case
	return bad


func test_he_never_pushes_a_beam() -> String:
	var bad := ""
	for case: String in ["beam", "bough"]:
		for s in SEEDS:
			var o: Dictionary = _run(case, s)[0]; var l: Dictionary = o.log_
			if l.up + l.aside + l.guard + l.part > 0 or o.face > .02 or not o.through: bad += "%s %d: face %.2f, past it %s, %s; " % [case, s, o.face, o.through, l]
			if case == "beam" and l.duck != 1 or case == "bough" and l.around != 1: bad += "%s %d: %s; " % [case, s, l]
	return bad


func test_he_comes_up_again_behind_a_beam() -> String:
	var t := BranchTrial.new("beam", 200); var z := t.things[0].rods[0].points[3].z
	while t.man.at.z < z + .75 and t.time < 12.0: t.tick()
	return "" if t.sense._drop.x < .06 else "%.2f m down, .75 m behind it" % t.sense._drop.x


func test_what_only_looks_like_a_branch_he_leaves_when_his_hand_feels_it() -> String:
	var bad := ""
	for s in SEEDS:
		var o: Dictionary = _run("wrong", s)[0]
		if o.log_.firm != 1 or o.log_.duck + o.log_.around < 1 or not o.through: bad += "%d: %s, past it %s; " % [s, o.log_, o.through]
	return bad


func test_a_hurt_arm_stays_out_of_it() -> String:
	var bad := ""
	for case: String in ["hurt_arm", "other_arm", "no_arms"]:
		for s in SEEDS:
			var t := BranchTrial.new(case, s); var used := [false, false]
			while not t.over():
				t.tick()
				for e in 2: if t.sense._job[e]: used[e] = true
			for e in 2: if used[e] and t.man.wounds[e] > .5: bad += "%s %d: reaches with the hurt arm; " % [case, s]
			if case == "no_arms" and t.sense.log_.turn != 1: bad += "%s %d: %s; " % [case, s, t.sense.log_]
			if case != "no_arms" and not (used[0] or used[1]): bad += "%s %d: does not use the good arm; " % [case, s]
	return bad


func test_what_he_does_not_see_hits_him_first() -> String:
	var bad := ""
	for s in SEEDS:
		var t := BranchTrial.new("unseen", s); var early := false; var felt := false
		while not t.over():
			t.tick(); felt = felt or not t.things[0].touched.is_empty(); early = early or not felt and (t.sense.plan_for(t.things[0]) != "" or t.sense._drop.x > .001)
		if early or t.sense.log_.flinch != 1: bad += "%d: knew before %s, flinched %d times; " % [s, early, t.sense.log_.flinch]
	return bad


func test_running_he_takes_the_forearm() -> String:
	var bad := ""
	for s in SEEDS:
		var o: Dictionary = _run("run", s)[0]
		if o.log_.guard < 3 or o.speed < .75 or o.falls or o.face > .12: bad += "%d: %s, speed %.2f, face %.2f, falls %d; " % [s, o.log_, o.speed, o.face, o.falls]
	return bad


func test_on_all_fours_the_hand_goes_back_to_the_ground() -> String:
	var bad := ""
	for s in SEEDS:
		var t := BranchTrial.new("crawl", s); var lifted := false
		while not t.over(): t.tick(); lifted = lifted or t.man.busy[0] or t.man.busy[1]
		for q in 90: t.tick()
		if not lifted or t.man.busy[0] or t.man.busy[1] or t.man.log_.falls: bad += "%d: lifted %s, busy %s; " % [s, lifted, t.man.busy]
	return bad


func test_reeds_and_curtains_are_parted_with_both_hands_upright() -> String:
	var bad := ""
	for case: String in ["reeds", "curtain"]:
		var t := BranchTrial.new(case, 200); var both := false; var low := 9.0
		while not t.over():
			t.tick(); both = both or t.sense.hand_for(t.things[0]) >= 0 and t.sense._job[0] and t.sense._job[1]
			if t.time > 1.0: low = minf(low, t.man.body.points[B.HEAD].y)
		var o := t.report()
		if not both or low < 1.5 or o.face > .15 or not o.through: bad += "%s: both hands %s, head down to %.2f, face %.2f, past it %s; " % [case, both, low, o.face, o.through]
	return bad


func test_other_builds_and_other_wounds_get_through() -> String:
	var bad := ""
	for b: Array in TrainingRoom.BUILDS:
		var o: Dictionary = _run("head", 203, {}, b)[0]
		if o.face > .3 or not o.through or o.falls: bad += "build %s: face %.2f, past it %s; " % [b, o.face, o.through]
	for w: String in ["head", "torso", "leg_l", "leg_r"]:
		var t := BranchTrial.new("head", 202); t.plan.seconds = 16.0; t.man.wounds[LivingMover.WOUNDS.find(w)] = 1.0; var o := t.run()
		if o.face > .3 or not o.through or o.falls: bad += "%s: face %.2f, past it %s, falls %d; " % [w, o.face, o.through, o.falls]
	return bad
