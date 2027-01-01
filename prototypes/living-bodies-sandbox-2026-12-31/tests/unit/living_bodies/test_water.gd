extends RefCounted
## What a man in water promises. A test gives back what is wrong, or nothing.

const B := preload("res://addons/living_bodies/living_body.gd")
const HURT: Array[String] = ["arm_l", "arm_r", "head", "torso", "leg_l", "leg_r"]


func _try(stations: Array, more := {}) -> WaterTrial:
	var plan := { course = WaterCourse.new(stations), speed = 1.2, seconds = 60.0 }; plan.merge(more, true); return WaterTrial.new(plan)


func _wait(t: TrainingTrial, seconds: float) -> void:
	for k in int(seconds * 60): t.tick()


func test_without_water_he_moves_exactly_as_before() -> String:
	var plan := { course = TrainingCourse.new(3, .5, ["flat", "rubble", "ledge"]), speed = 1.3, seconds = 9.0, pushes = 1.6 }; var a := TrainingTrial.new(plan); var b := TrainingTrial.new(plan)
	b.man.senses.append(WaterSense.new(func(_x: float, _z: float) -> float: return -1e6))
	for k in 540:
		a.tick(); b.tick()
		for q in B.COUNT: if a.man.body.points[q] != b.man.body.points[q]: return "another pose after %.2f s" % (k / 60.0)
	return ""


func test_water_under_the_floor_or_a_puddle_does_not_bother_him() -> String:
	var dry := _try(["flat", "flat"], { seconds = 6.0 }).run(); var bad := ""
	for n: String in ["dry", "puddle"]:
		var t := _try([n, "flat"], { seconds = 6.0 }); var o := t.run()
		if o.far < dry.far * .93 or t.water.notes.stops or t.water.notes.probes: bad += "%s: %.1f m instead of %.1f, %s; " % [n, o.far, dry.far, t.water.notes]
	return bad


func test_he_only_heeds_water_he_sees() -> String:
	var a := _try(["flat:5", "tank:1.0"], { speed = 2.6 }); _wait(a, 3.0)
	if a.water.ahead > 5.0: return "he does not notice water before him"
	# the same, going backwards: he looks the other way
	var b := _try(["flat:5", "tank:1.0"], { speed = 1.0 }); b.man.face = PI; b.man.yaw = PI; b.man._settle()
	while b.man.at.z < 4.2 and not b.over: b.tick(); if b.water.ahead < 8.0 and b.water.depth <= 0.0: return "he notices water behind him, %.1f m" % b.water.ahead
	return ""


func test_he_slows_before_deep_water_and_feels_for_the_ground() -> String:
	var t := _try(["flat:7", "tank:1.0"], { speed = 3.0 }); var most := 0.0; var edge := 9.0
	while t.man.at.z < 7.3 and not t.over: t.tick(); most = maxf(most, t.man.go.length()); if t.man.at.z > 6.8: edge = minf(edge, t.man.go.length())
	return "" if most > 2.2 and edge < 1.6 and t.man.log_.falls == 0 else "%.1f m/s on the way, %.1f at the edge, %d falls" % [most, edge, t.man.log_.falls]


func test_he_goes_through_the_shallow_side_of_a_ford() -> String:
	var t := _try(["flat", "ford"], { aim = Vector3(0, 0, 40) }); var deep := 0.0
	while not t.over: t.tick(); deep = maxf(deep, t.water.depth)
	return "" if deep < .75 and t.report().whole > .95 else "up to %.2f m deep, %.0f %% of the way" % [deep, t.report().whole * 100]


func test_the_water_carries_him_as_it_carries_people() -> String:
	# share of his weight left on his feet, standing in water to the hip bone, the breast bone and the neck
	var bad := ""
	for q: Array in [[1.03, .40, .62], [1.25, .22, .40], [1.52, .02, .12]]:
		var t := _try(["flat"], { speed = 0.0 }); _wait(t, 1.0); var level: float = q[0]; t.water.surface = func(_x: float, _z: float) -> float: return level
		var left: float = 1.0 - t.water.soak(t.man, t.man.body.points, PackedVector3Array([Vector3.ZERO])).up
		if left < q[1] or left > q[2]: bad += "%.2f m deep: %.0f %%; " % [q[0], left * 100]
	return bad


func test_the_deeper_the_slower_until_he_swims() -> String:
	var last := 9.0; var line := ""
	for d: float in [.12, .45, .90, 1.22]:
		var t := _try(["tank:%f" % d], { speed = 1.3, from = maxf(d * 2.2, .3) + .4 }); _wait(t, 4.0); var z := t.man.at.z; _wait(t, 4.0); var v := (t.man.at.z - z) / 4.0; line += "%.2f m: %.2f m/s; " % [d, v]
		if v > last + .02 or v < .3 or d > 1.0 and v > .75 or t.man.log_.falls: return line
		last = v
	return ""


func test_he_crosses_a_pool_deeper_than_he_is_tall() -> String:
	var t := _try(["pool"]); var ways := {}
	while not t.over: t.tick(); ways[t.water.doing(t.man)] = true
	var o := t.report(); return "" if o.whole > .98 and o.falls == 0 and o.breath > .65 and o.hover < .02 and ways.has("wade") and ways.has("swim") else "%.0f %%, %d falls, breathes %.2f, hovers %.2f, %s" % [o.whole * 100, o.falls, o.breath, o.hover, ways.keys()]


func test_every_wound_gets_across_and_a_hurt_limb_does_not_work() -> String:
	var bad := ""
	for w in HURT:
		var t := _try(["tank:2.2"], { wounds = { w: 1.0 }, from = 5.6, speed = 1.0, seconds = 12.0 }); var swing := 0.0; var other := 0.0; var k := HURT.find(w); var e := k % 2
		while not t.over:
			t.tick()
			if t.time > 5.0 and k != 2 and k != 3: var tip := B.HAN_L if k < 2 else B.ANK_L; var c := t.man.body.going(); swing += (t.man.body._v[tip + e] - c).length(); other += (t.man.body._v[tip + 1 - e] - c).length()
		var o := t.report()
		if t.man.at.z < 5.6 + 2.0 or o.falls or o.breath < .45: bad += "%s: %.1f m, breathes %.2f; " % [w, t.man.at.z - 5.6, o.breath]
		if other > 0.0 and swing > other * .75: bad += "%s works %.2f of the good one; " % [w, swing / other]
		if k in [2, 3] and t.water.doing(t.man) != "paddle": bad += "%s: %s; " % [w, t.water.doing(t.man)]
	return bad


func test_treading_water_he_breathes_and_stays_where_he_is() -> String:
	var t := _try(["tank:2.4"], { speed = 0.0, from = 7.0, seconds = 99.0 }); _wait(t, 4.0); var z := t.man.at.z; var out := 0
	for k in 600: t.tick(); out += int(t.water._breathes(t.man))
	return "" if out > 590 and absf(t.man.at.z - z) < 1.0 and t.water.doing(t.man) == "tread" else "breathes %d of 600, drifts %.1f m, %s" % [out, t.man.at.z - z, t.water.doing(t.man)]


func test_he_stops_at_a_ledge_jumps_comes_up_and_climbs_out() -> String:
	var t := _try(["ledge"]); var low := 9.0; var up := false
	while not t.over: t.tick(); low = minf(low, t.man.body.points[B.HEAD].y); up = up or low < -.25 and t.water.way == WaterSense.Way.SWIM and t.water._breathes(t.man)
	var n := t.water.notes; if n.stops < 1 or n.plunges != 1 or n.climbs != 1 or not up or t.report().whole < .98: return "%s, came up %s, %.0f %%" % [n, up, t.report().whole * 100]
	var s := _try(["ledge"], { seconds = 9.0 }); s.water.dares = false; s.run()
	return "" if s.water.depth <= 0.0 and s.man.at.z < 1.5 else "he goes in although he does not dare"


func test_he_dives_and_comes_up_for_air() -> String:
	var t := _try(["tank:2.4"], { from = 6.0, speed = 1.0, seconds = 99.0 }); _wait(t, 3.0); t.water.under = 1.0; var low := 0.0
	for k in 240: t.tick(); low = minf(low, t.man.body.points[B.HEAD].y)
	t.water.under = 0.0; _wait(t, 3.0); var out := 0
	for k in 240: t.tick(); out += int(t.water._breathes(t.man))
	return "" if low < -.55 and out > 100 else "his head %.2f m under, then he breathes %d of 240" % [-low, out]


func test_he_leans_against_a_current_and_a_strong_one_sweeps_him_away() -> String:
	var t := _try(["stream:0.6:1.0"], { seconds = 40.0 }); var o := 0.0; var n := 0
	while not t.over: t.tick(); if t.water.depth > .5: o += (t.man.body.points[B.SHO_L].x + t.man.body.points[B.SHO_R].x) * .5 - (t.man.body.points[B.ANK_L].x + t.man.body.points[B.ANK_R].x) * .5; n += 1
	if n == 0 or o / n > -.08 or t.water.notes.swept or t.report().whole < .95: return "leans %.2f m, swept %d, %.0f %%" % [o / maxi(n, 1), t.water.notes.swept, t.report().whole * 100]
	var s := _try(["with:0.9:2.2"], { speed = 0.0, from = 5.0, seconds = 8.0 }); s.run(); return "" if s.water.notes.swept > 0 else "2.2 m/s at the hips does not move him"


func test_knocked_over_in_water_he_soon_breathes_again() -> String:
	var bad := ""
	for d: float in [.3, .6, 1.0, 1.2]:
		for a in 4:
			var t := _try(["tank:%f" % d], { speed = 0.0, from = 4.5, seconds = 99.0 }); _wait(t, 2.0); t.man.push(t.man.body.points[B.SHO_L], Vector3(0, 0, 4.5).rotated(Vector3.UP, a * PI / 2)); t.man._fall("test"); var under := 0.0; var worst := 0.0
			for k in 600: t.tick(); under = 0.0 if t.water._breathes(t.man) else under + 1.0 / 60; worst = maxf(worst, under)
			if worst > 3.5 or t.man.state != LivingMover.State.ON or t.man.posture != LivingMover.Posture.UPRIGHT: bad += "%.1f m, thrown to %d: %.1f s under, %s; " % [d, a, worst, t.man.doing()]
	return bad


func test_low_down_he_stays_in_the_shallows_and_rises_before_his_head_goes_under() -> String:
	var bad := ""
	for n: String in ["crawling", "sitting"]:
		var d := .28; var t := _try(["tank:%f" % d], { posture = n, speed = .3, from = 1.4, seconds = 9.0 }); var o := t.run()
		if t.man.posture != LivingMover.POSTURES.find(n) or o.breath < .99 or t.man.at.z < 2.0: bad += "%s at %.2f m: %s, breathes %.2f, %.1f m; " % [n, d, t.man.doing(), o.breath, t.man.at.z]
	var c := _try(["tank:0.8"], { posture = "crawling", speed = .5, seconds = 14.0 }); var p := c.run()
	if c.man.posture != LivingMover.Posture.UPRIGHT or p.breath < .9: bad += "crawls on in 0.8 m: breathes %.2f" % p.breath
	return bad


func test_other_builds_wade_and_swim() -> String:
	var bad := ""
	for b: Array in [[.62, .72, .78, .9], [1.14, 1.0, 1.04, 1.0], [.92, 1.3, 1.08, 1.0]]:
		var o := _try(["pool"], { body = TrainingTrial.built.callv(b), seconds = 75.0 }).run()
		if o.whole < .95 or o.falls or o.breath < .6: bad += "%s: %.0f %%, %d falls (%s), breathes %.2f; " % [b, o.whole * 100, o.falls, o.why, o.breath]
	return bad


func test_nothing_jumps_from_the_bank_to_swimming_and_back() -> String:
	var t := _try(["pool"], { speed = 1.3 }); var was := PackedVector3Array(); var v := PackedVector3Array(); v.resize(B.COUNT); var worst := 0.0; var where := ""
	while not t.over:
		t.tick(); var p := t.man.body.points
		for q in B.TIP:
			if was: var now := (p[q] - was[q]) * 60.0; var a := (now - v[q]).length() * 60.0; if a > worst and t.time > 1.5: worst = a; where = "point %d, %s at %.2f m" % [q, t.water.doing(t.man), t.water.depth]
			if was: v[q] = (p[q] - was[q]) * 60.0
		was = p.duplicate()
	return "" if worst < 330.0 else "%.0f m/s2: %s" % [worst, where]
