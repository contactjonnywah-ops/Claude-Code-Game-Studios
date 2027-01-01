extends RefCounted
## How he goes on foot. A test gives back what is wrong, or nothing.

const P := LivingBody.Part
static var _hero: Dictionary


func _clips() -> Dictionary:
	if _hero.is_empty():
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/common/hero.json")); _hero = Gait.add({ info = info, moves = load("res://assets/common/hero_moves.res") }, "stance", "sheathed", Figure.HUNG.hero)
		_hero.sheet = (_hero.moves as Texture2D).get_image()
	return _hero


func _each(check: Callable) -> String:
	var h := _clips()
	for n: String in Gait.PACES:
		for calm: String in ["", "_calm"]:
			var c: Array = h.info.clips[n + calm]; var was: Array[Transform3D] = []
			for r in Gait.PICTURES + 1:
				var now: Array[Transform3D] = []
				for q in P.CLOTH: now.append(Gait._read(h.sheet, int(c[0]) + r, q))
				var wrong: String = check.call(n, calm != "", r, now, was); was = now
				if wrong: return "%s%s, picture %d: %s" % [n, calm, r, wrong]
	return ""


func test_a_foot_on_the_ground_stays_where_it_is() -> String:
	return _each(func(n: String, _calm: bool, r: int, now: Array, was: Array) -> String:
		var g: Dictionary = Gait.PACES[n]; var u := float(r) / Gait.PICTURES
		if was.is_empty() or u > g.down - .03 or u < g.down * .3: return ""
		var slid: float = absf((now[P.FOOT_L] * Gait.ROLL).z - (was[P.FOOT_L] * Gait.ROLL).z + g.pace * g.time / Gait.PICTURES); return "" if slid < .006 else "it slides %.3f m" % slid)


func test_legs_are_as_long_as_legs_and_knees_bend_forward() -> String:
	return _each(func(_n: String, _calm: bool, _r: int, now: Array, _was: Array) -> String:
		for e in 2:
			var hip: Vector3 = now[P.THIGH_L + e].origin; var knee: Vector3 = now[P.SHIN_L + e].origin; var foot: Vector3 = now[P.FOOT_L + e].origin
			if absf(hip.distance_to(knee) - Gait.BONE) > .005 or absf(knee.distance_to(foot) - Gait.BONE) > .005: return "a bone of %.3f and %.3f m" % [hip.distance_to(knee), knee.distance_to(foot)]
			if (knee - (hip + foot) * .5).dot(Vector3(0, foot.z - hip.z, hip.y - foot.y)) < -.001: return "a knee bends backwards"
			if foot.y < .09: return "a foot is in the ground"
		return "")


func test_the_sword_points_ahead_of_him() -> String:
	var h := _clips()
	for n: String in Gait.PACES:
		for b: Array in h.info.blade[n]:
			if b[5] - b[2] < .6: return "%s: its point is only %.2f m ahead of the hilt" % [n, b[5] - b[2]]
			if b[4] < .1: return "%s: its point drags on the ground" % n
	return ""


func test_arms_swing_against_the_legs() -> String:
	var at := {}
	return _each(func(n: String, calm: bool, r: int, now: Array, _was: Array) -> String:
		var arm := P.HAND_R if calm else P.HAND_L; var leg := P.FOOT_R if calm else P.FOOT_L
		if r == 0 or r == Gait.PICTURES / 2: at[r] = [now[arm].origin.z, now[leg].origin.z]
		if r == Gait.PICTURES / 2 and (at[0][0] - at[r][0]) * (at[0][1] - at[r][1]) >= 0.0: return "%s: arm and leg of one side go together" % n
		return "")


func test_it_begins_as_it_ends() -> String:
	var h := _clips()
	for n: String in Gait.PACES:
		var c: Array = h.info.clips[n]
		for q in P.CLOTH: if not Gait._read(h.sheet, int(c[0]), q).is_equal_approx(Gait._read(h.sheet, int(c[0]) + Gait.PICTURES, q)): return "%s jumps at part %d" % [n, q]
	return ""
