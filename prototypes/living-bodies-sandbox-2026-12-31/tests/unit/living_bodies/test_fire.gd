extends RefCounted
## What a man does about fire. A test gives back what is wrong, or nothing.

const B := preload("res://addons/living_bodies/living_body.gd")
const P := B.Part
const ALL_OVER := [[P.CHEST, .5, Vector3.BACK, 1.0], [P.SLEEVE_L, .4, Vector3.BACK, 1.0], [P.THIGH_L, .5, Vector3.BACK, 1.0], [P.PELVIS, .5, Vector3.FORWARD, 1.0]]


func _all_over(more := {}) -> TrainingFire:
	var plan := { light = ALL_OVER, seconds = 22.0 }; plan.merge(more, true); return TrainingFire.new(plan).run()


func test_without_a_fire_he_moves_exactly_as_before() -> String:
	var a := TrainingFire.new({ speed = 1.2 }); var b := TrainingFire.new({ speed = 1.2 }); b.man.senses.clear()
	for k in 300:
		a.tick(); b.tick()
		if a.man.body.points != b.man.body.points: return "another pose after %d pictures" % k
	return ""


func test_he_knows_a_fire_from_what_only_shines() -> String:
	var bad := ""; var ahead := Vector3(.2, 0, 3.0)
	var things := { fire = [LivingFlames.fire(ahead, .5), true], torch = [{ at = ahead, size = .3, warm = 1.0, glow = .8, flicker = .8, smoke = .15 }, true], lantern = [{ at = ahead, size = .4, warm = .02, glow = .8, flicker = .05 }, false], banner = [{ at = ahead, size = .8, glow = .2, flicker = .7 }, false], sunlit_water = [{ at = ahead, size = .8, glow = .9, flicker = .5 }, false], steam = [{ at = ahead, size = .6, smoke = .9, flicker = .3 }, false] }
	for n: String in things:
		var t := TrainingFire.new({ sources = [things[n][0]] }); for k in 90: t.tick()
		if (t.fire.knows[0] > .5) != things[n][1]: bad += "%s: %.1f sure it is a fire; " % [n, t.fire.knows[0]]
	return bad


func test_he_does_not_mind_what_he_cannot_see_or_what_is_far() -> String:
	var bad := ""
	for at: Vector3 in [Vector3(0, 0, -3.5), Vector3(0, 0, 14)]:
		var t := TrainingFire.new({ sources = [LivingFlames.fire(at, .4)] }); for k in 120: t.tick()
		if t.man.at.length() > .05 or t.fire.doing != LivingFire.Do.CALM: bad += "a fire at %s: %s; " % [at, t.fire.word()]
	return bad


func test_he_goes_round_a_fire_and_never_through_it() -> String:
	var bad := ""
	for x: float in [-.3, 0.0, .3]:
		var t := TrainingFire.new({ speed = 1.3, seconds = 9.0, sources = [LivingFlames.fire(Vector3(x, 0, 4.5), .5)] }).run()
		if t.fire.flames.count() or t.m.near < .25 or t.man.at.z < 6.0: bad += "at %.1f: %.2f m from it, %.1f m on, %d parts alight; " % [x, t.m.near, t.man.at.z, t.fire.flames.count()]
	return bad


func test_a_hand_comes_back_from_something_hot() -> String:
	var at := Vector3(-.2, 1.0, .42); var t := TrainingFire.new({ sources = [{ at = at, size = .1, skin = .06 }], reach = at }); var from := -1.0
	for k in 300:
		t.tick()
		if t.fire._pull[1] >= 0.0 and from < 0.0: from = t.time
		if from >= 0.0 and t.time > from + .35: var d := t.man.body.points[B.HAN_R].distance_to(at); return "" if d > .16 else "still %.2f m from it" % d
	return "he never felt it"


func test_he_pats_out_every_part_with_blows_that_land() -> String:
	var bad := ""
	for part: int in [P.SLEEVE_L, P.SLEEVE_R, P.CHEST, P.THIGH_L, P.THIGH_R, P.SHIN_L, P.SHIN_R, P.HEAD, P.PELVIS, P.HAND_L, P.HAND_R]:
		var t := TrainingFire.new({ light = [[part, .3, Vector3(0, 1, .2) if part == P.HEAD else Vector3.BACK, .6]], seconds = 9.0 }).run(); var o := t.report()
		if o.lit or o.landed < 3 or o.touched < o.landed * .5 or o.noticed < .3 or o.noticed > 1.2 or LivingFire.Do.ROLL in t.did or o.falls or t.fire.doing != LivingFire.Do.CALM: bad += "%s: noticed %.1f, landed %d (%d seen) of %d, %d burn, %s; " % [P.keys()[part], o.noticed, o.landed, o.touched, o.strokes, o.lit, o.did]
	return bad


func test_he_stamps_out_a_burning_foot() -> String:
	var bad := ""
	for e in 2:
		var o := TrainingFire.new({ light = [[P.FOOT_L + e, .25, Vector3.BACK, .6]], seconds = 9.0 }).run().report()
		if o.lit or o.landed < 3 or o.falls: bad += "foot %d: %d stamps, %d burn; " % [e, o.landed, o.lit]
	return bad


func test_he_pats_sitting_and_on_all_fours_and_with_a_bad_arm() -> String:
	var bad := ""
	for plan: Dictionary in [{ posture = "sitting", part = P.SHIN_L }, { posture = "crawling", part = P.SLEEVE_R }, { posture = "upright", part = P.CHEST, wounds = { "arm_l": 1.0 } }, { posture = "upright", part = P.THIGH_R, wounds = { "arm_r": 1.0 } }]:
		plan.merge({ light = [[plan.part, .28, Vector3.BACK, .5]], seconds = 9.0 }); var o := TrainingFire.new(plan).run().report()
		if o.lit or o.landed < 3: bad += "%s %s: %d landed, %d burn, %s; " % [plan.posture, P.keys()[plan.part], o.landed, o.lit, o.did]
	return bad


func test_burning_all_over_he_drops_and_rolls_right_round_until_it_is_out() -> String:
	var bad := ""
	for n: String in LivingMover.POSTURES:
		var t := _all_over({ posture = n }); var o := t.report()
		if o.lit or o.turns < 1.0 or o.deep > .03 or o.air > .4 or t.man.state != LivingMover.State.ON: bad += "%s: %.1f turns, %d burn, %.2f deep, %.1f s in the air, %s; " % [n, o.turns, o.lit, o.deep, o.air, o.end]
	return bad


func test_he_rolls_to_either_side_and_on_a_slope() -> String:
	var bad := ""
	for walls: Array in [[-9.0, 1.2], [-1.2, 9.0]]:
		for steep: float in [0.0, .15]:
			var t := _all_over({ walls = walls, steep = steep }); var o := t.report()
			if o.lit or o.turns < 1.0 or o.deep > .03: bad += "walls %s, slope %.2f: %.1f turns, %d burn, %.2f deep; " % [walls, steep, o.turns, o.lit, o.deep]
	return bad


func test_nothing_but_the_ground_can_spin_him() -> String:
	var man := LivingMover.new(TrainingTrial.built(), func(_x: float, _z: float) -> float: return -99.0, func(_x: float, _z: float) -> float: return 9.0); var roll := LivingRoll.new(); var firm := PackedFloat32Array(); firm.resize(B.COUNT); var turn := Basis(Vector3.RIGHT, -PI * .5); var p := man.body.points; var most := 0.0
	for q in p.size(): p[q] = turn * p[q]
	man.body.points = p; man.body._last = p.duplicate(); man.body._v.fill(Vector3.ZERO); roll.learned = LivingFire.new().roll.learned; roll.begin(1.0)
	for k in 24:
		roll.move(man, 1.0 / 60, firm); man.body.lead(man._p, firm, 1.0 / 60, man._drift()); man.body.tick(1.0 / 60)
		# rolling on the ground his spin is about 10 kg m2/s
		var mid := Vector3.ZERO; var spin := Vector3.ZERO; for q in B.COUNT: mid += man.body.points[q] * B.HEFT[q] / 83.4
		for q in B.COUNT: spin += (man.body.points[q] - mid).cross(man.body._v[q] - man.body.going()) * B.HEFT[q]
		most = maxf(most, spin.length())
	return "" if most < 1.5 and man.body.going().y < -3.0 else "in the air he spins with %.1f and falls at %.1f m/s" % [most, man.body.going().y]


func test_with_water_near_he_runs_for_it_and_without_he_does_not() -> String:
	var t := _all_over({ waters = [{ at = Vector3(1.0, 0, 5.0), radius = 1.6, deep = .4 }] }); var far := _all_over({ waters = [{ at = Vector3(0, 0, 40.0), radius = 1.6, deep = .4 }] })
	return "" if LivingFire.Do.RUN in t.did and t.report().lit == 0 and LivingFire.Do.RUN not in far.did else "near: %s; far: %s" % [t.report().did, far.report().did]


func test_what_burnt_hurts_afterwards_and_the_rest_does_not() -> String:
	var t := TrainingFire.new({ light = [[P.SHIN_L, .75, Vector3.BACK, .5]], seconds = 12.0 }).run(); var w := t.man.wounds
	return "" if w[4] > .1 and w[4] > w[5] and w[2] == 0.0 else "wounds %s" % [w]
