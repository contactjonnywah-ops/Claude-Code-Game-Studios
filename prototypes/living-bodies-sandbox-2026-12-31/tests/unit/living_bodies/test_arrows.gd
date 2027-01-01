extends RefCounted
## What a man promises when he is shot at. A test gives back what is wrong, or nothing.

const B := preload("res://addons/living_bodies/living_body.gd")
const FRONT := 0.0
const LEFT := PI / 2
const BEHIND := PI
## Which way an arrow reaches that place without meeting something else first
const OPEN_FROM := { chest = [FRONT], belly = [FRONT], back = [BEHIND], head = [FRONT, LEFT, BEHIND, -LEFT], neck = [FRONT, LEFT, BEHIND, -LEFT] }


func _shot(place: String, way := FRONT, more := {}, plan := {}) -> ArrowTrial:
	var shot := { at = 2.0, place = place, way = way, sure = true, far = 9.0 }; shot.merge(more, true); var p := { shots = [shot], seconds = 7.0 }; p.merge(plan, true)
	return ArrowTrial.new(p)


func _until_hit(o: ArrowTrial) -> void:
	while o.sense.wounds.is_empty() and o.time < 4.0: o.tick()


func _wait(o: ArrowTrial, seconds: float) -> void:
	for n in int(seconds * 60): o.tick()


## Where he differs from a man without this sense, in the same place with the same wishes
func _like_nobody_shot(o: ArrowTrial, plan: Dictionary, seconds: float) -> float:
	var q := plan.duplicate(); q.sense = false; q.shots = []; var twin := ArrowTrial.new(q); var off := 0.0
	while o.time < seconds:
		o.tick(); twin.tick()
		for k in B.COUNT: off = maxf(off, o.man.body.points[k].distance_to(twin.man.body.points[k]))
		off = maxf(off, o.man.parts[B.Part.HEAD].basis.z.angle_to(twin.man.parts[B.Part.HEAD].basis.z))
	return off


func test_he_feels_where_it_went_in() -> String:
	var bad := ""
	for place in ArrowTrial.PLACES:
		var side := 1.0 if place.ends_with("_l") else -1.0
		for way: float in OPEN_FROM.get(place.trim_suffix("_l").trim_suffix("_r"), [FRONT, side * LEFT, BEHIND]):
			var o := _shot(place, way); _until_hit(o)
			if o.sense.wounds.is_empty() or o.sense.wounds[0].place != place: bad += "%s from %d: %s; " % [place, rad_to_deg(way), o.sense.wounds[0].place if o.sense.wounds else "nothing"]
			elif o.sense.wounds[0].from.angle_to(Vector3(sin(way), 0, cos(way))) > .15: bad += "%s: he thinks it came from elsewhere; " % place
	return bad


func test_an_arrow_shoves_him_no_harder_than_an_arrow_can() -> String:
	var bad := ""
	for place in ["chest", "head", "forearm_l", "thigh_r"]:
		var o := _shot(place); _until_hit(o); var fast := o.man.body.going().length(); _wait(o, .05)
		if fast > .08 or o.man.go.length() > .08: bad += "%s: %.2f m/s" % [place, maxf(fast, o.man.go.length())]
	return bad


func test_he_flinches_as_fast_as_a_nerve_lets_him_and_no_faster() -> String:
	var bad := ""
	for place in ["arm_l", "hand_r", "forearm_l", "chest", "thigh_l"]:
		var group: String = ArrowSense.GROUPS[place.trim_suffix("_l").trim_suffix("_r")]
		if ArrowSense.new().learned[group].onset < .08 or ArrowSense.new().learned[group].onset > .16: bad += "%s starts after %.2f s; " % [group, ArrowSense.new().learned[group].onset]
		var o := _shot(place); _until_hit(o); var before := o.man._p.duplicate(); _wait(o, .07); var early := 0.0; for k in B.COUNT: early = maxf(early, o.man._p[k].distance_to(before[k]))
		_wait(o, .30); var later := 0.0; for k in B.COUNT: later = maxf(later, o.man._p[k].distance_to(before[k]))
		if early > .015 or later < .05: bad += "%s: %.3f m too early, %.3f m in the end; " % [place, early, later]
	return bad


func test_he_looks_at_it_and_knows_what_it_is_or_feels_for_it_behind_him() -> String:
	var bad := ""
	for place in ["chest", "arm_l", "thigh_r", "forearm_r", "belly", "back"]:
		var o := _shot(place, BEHIND if place == "back" else FRONT); _until_hit(o); var w := o.sense.wounds[0]; _wait(o, .25)
		if w.known: bad += "%s: he knew it at once; " % place
		_wait(o, 1.5)
		if w.known != "arrow" or w.known_at < .35 or w.known_at > 1.4: bad += "%s: '%s' after %.2f s; " % [place, w.known, w.known_at]
		if place == "back" and w.held_at < 0.0: bad += "he never felt for it"
	return bad


func test_his_hand_finds_the_shaft_and_nothing_goes_through_it() -> String:
	var bad := ""
	for place in ["chest", "belly", "neck", "shoulder_l", "arm_r", "forearm_l", "hand_r", "thigh_l"]:
		var o := _shot(place); var r := o.run()
		if r.held_at < 0.0 or r.held_at > 1.3 or r.gripped < 1.0: bad += "%s: held after %.2f s, for %.2f s; " % [place, r.held_at, r.gripped]
		if r.through > .03: bad += "%s: %.3f m s through the shaft; " % [place, r.through]
	return bad


func test_on_all_fours_one_hand_stays_on_the_ground() -> String:
	var bad := ""
	for place in ["arm_l", "back", "thigh_r"]:
		var o := _shot(place, BEHIND, {}, { posture = "crawling" }); _until_hit(o); var none := 0
		for n in 240: o.tick(); none += int(o.man.state == LivingMover.State.ON and minf(o.man.body.points[B.HAN_L].y, o.man.body.points[B.HAN_R].y) > .14)
		if none > 20: bad += "%s: %.1f s on his knees alone; " % [place, none / 60.0]
	return bad


func test_the_shaft_stays_as_it_went_in() -> String:
	var bad := ""
	for place in ["shin_l", "forearm_r", "thigh_l", "chest"]:
		var o := _shot(place); _until_hit(o); var w := o.sense.wounds[0]; var was := Vector3.ZERO
		for n in 120:
			o.tick(); var d := (o.man.parts[w.thing.part].basis * w.thing.local.basis).z
			if was != Vector3.ZERO and d.angle_to(was) > .30: bad += "%s: %d degrees in one frame; " % [place, rad_to_deg(d.angle_to(was))]; break
			was = d
	return bad


func test_the_wound_is_the_one_he_has_learned_to_live_with() -> String:
	var bad := ""
	for q: Array in [["arm_l", 0], ["hand_r", 1], ["neck", 3], ["belly", 3], ["thigh_l", 4], ["foot_r", 5]]:
		var o := _shot(q[0]); _wait(o, 4.5)
		for n in 6: if (o.man.wounds[n] > .3) != (n == q[1]): bad += "%s: %s %.1f; " % [q[0], LivingMover.WOUNDS[n], o.man.wounds[n]]
	return bad


func test_what_does_not_hurt_does_not_move_him() -> String:
	var bad := ""
	for kind in ["leaf", "twig"]:
		var plan := { speed = 0.0, shots = [{ at = 2.0, place = "chest", kind = kind, speed = 5.0, far = .7, sure = true }] }; var o := ArrowTrial.new(plan); var off := _like_nobody_shot(o, plan, 6.0)
		if off > 1e-4 or o.sense.wounds: bad += "%s: %.3f m; " % [kind, off]
		if o.sense.log_.touched != 1: bad += "%s did not touch him; " % kind
	return bad


func test_he_does_not_duck_what_he_cannot_see_or_what_goes_elsewhere() -> String:
	var bad := ""
	for q: Array in [["from behind", BEHIND, 0.0], ["wide", FRONT, 1.8]]:
		var plan := { shots = [{ at = 2.0, place = "head", way = q[1], far = 26.0, off = Vector2(q[2], 0) }] }; var o := ArrowTrial.new(plan); var off := _like_nobody_shot(o, plan, 2.45 if q[2] == 0.0 else 5.0)
		if off > 1e-4: bad += "%s: %.3f m; " % [q[0], off]
	return bad


func test_he_ducks_one_he_sees_coming_in_time() -> String:
	var bad := ""
	var o := _shot("head", FRONT, { far = 30.0, sure = false }); _wait(o, 5.0)
	if o.sense.log_.ducks != 1 or o.sense.wounds: bad += "from 30 m: %d ducks, %d hits; " % [o.sense.log_.ducks, o.sense.wounds.size()]
	o = _shot("head", FRONT, { far = 6.0, sure = false }, { helmet = true }); _wait(o, 5.0)
	if o.sense.wounds.is_empty(): bad += "nobody ducks one from 6 m"
	return bad


func test_one_that_just_misses_makes_him_start() -> String:
	var o := _shot("head", BEHIND, { sure = false, off = Vector2(.28, 0) }); _wait(o, 2.0); var tall := o.man._p[B.HEAD].y; _wait(o, .15); var low := o.man._p[B.HEAD].y; for n in 40: o.tick(); low = minf(low, o.man._p[B.HEAD].y)
	return "" if o.sense.log_.starts == 1 and o.sense.wounds.is_empty() and low < tall - .06 else "%d starts, ducks %.3f m" % [o.sense.log_.starts, tall - low]


func test_with_nothing_in_the_air_he_is_as_he_was() -> String:
	var bad := ""
	for n: String in ["upright", "sitting", "crawling"]:
		var plan := { posture = n, speed = .8, wounds = { leg_l = .7 } }; var off := _like_nobody_shot(ArrowTrial.new(plan), plan, 6.0)
		if off > 0.0: bad += "%s: %.4f m; " % [n, off]
	return bad


func test_he_leaves_it_in_and_pulls_out_only_what_hangs_in_the_skin() -> String:
	var bad := ""; var o := _shot("arm_l", LEFT); _wait(o, 6.0)
	if not o.sense.wounds[0].stuck or o.sense.wounds[0].thing.snapped: bad += "a deep one: gone; "
	o = _shot("thigh_l", FRONT, { speed = 14.0 }); _wait(o, 7.0)
	if o.sense.wounds.is_empty() or o.sense.wounds[0].stuck: bad += "a shallow one: still there; "
	o = _shot("thigh_l", -LEFT * .55, { speed = 34.0 }, { speed = 1.2 }); _wait(o, 7.0)
	if o.sense.wounds and o.sense.wounds[0].place == "thigh_l" and not o.sense.wounds[0].thing.snapped: bad += "one between his legs as he walks: not broken off"
	return bad


func test_everywhere_in_every_posture_and_for_every_build_he_comes_to_rest() -> String:
	var bad := ""; var n := 0
	for posture: String in ["upright", "sitting", "crawling"]:
		for place in ArrowTrial.PLACES:
			n += 1; var way: float = [FRONT, LEFT, BEHIND, -LEFT][n % 4]; var hurt := { LivingMover.WOUNDS[n % 6]: 1.0 } if n % 3 == 0 else {}
			var o := _shot(place, way, {}, { posture = posture, body = TrainingTrial.built.callv(TrainingRoom.BUILDS[n % 5]), wounds = hurt }); _wait(o, 11.0)
			for k in B.COUNT: if not o.man.body.points[k].is_finite(): bad += "%s %s: lost; " % [posture, place]; break
			if o.sense.wounds.is_empty(): bad += "%s %s: missed; " % [posture, place]
			elif not o.sense.calm() or o.man.state != LivingMover.State.ON: bad += "%s %s from %d: %s, %s; " % [posture, place, rad_to_deg(way), o.man.doing(), "calm" if o.sense.calm() else "not done"]
	return bad


func test_one_after_the_other() -> String:
	var o := ArrowTrial.new({ speed = 1.2, shots = [{ at = 2.0, place = "arm_l", way = LEFT, sure = true }, { at = 3.2, place = "thigh_r", way = -LEFT, sure = true }, { at = 6.0, place = "back", way = BEHIND, sure = true }] }); _wait(o, 16.0); var got := []
	for w in o.sense.wounds: got.append(w.kind)
	return "" if got == ["arm", "thigh", "back"] and o.man.state == LivingMover.State.ON and o.man.wounds[0] > .5 and o.man.wounds[5] > .5 and o.man.wounds[3] > .5 else "%s, %s" % [got, o.man.doing()]
