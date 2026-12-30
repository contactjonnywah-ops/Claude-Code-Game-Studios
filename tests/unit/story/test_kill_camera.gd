extends RefCounted
## What the pictures of a killing blow promise. A test gives back what is wrong, or nothing.

var film: Dictionary = FightRules.new().data.film


func test_no_picture_looks_up_under_a_hat() -> String:
	for n: String in film.shots:
		var s: Array = film.shots[n]
		if s[1] < 1.6 or s[1] <= s[2]: return "%s stands at %.2f and looks at %.2f" % [n, s[1], s[2]]
	return ""


func test_on_a_slope_it_stands_over_the_higher_man() -> String:
	for up: float in [1.0, -1.0]:
		var p := KillCamera.place(film.shots.side, Vector3.ZERO, Vector3(0, up, 2), 1.0, 1.78)
		if p[0].y < maxf(0.0, up) + 1.6: return "eye at %.2f" % p[0].y
	return ""


func test_every_plan_names_pictures_there_are_and_fills_the_time() -> String:
	for w: String in film.plans:
		for p: Array in film.plans[w]:
			var sum := 0.0
			for q: Array in p:
				if not film.shots.has(q[0]): return "no picture called " + q[0]
				sum += q[1]
			if absf(sum - 1.0) > .001 or p.size() > 3: return "%s: %s" % [w, p]
	return ""


func test_both_men_are_in_every_picture_that_shows_both() -> String:
	var a := Vector3(3, 0, 1); var b := Vector3(3, 0, 3)
	for n: String in film.shots:
		for side: float in [1.0, -1.0]:
			var p := KillCamera.place(film.shots[n], a, b, side, 16.0 / 9.0); var way := (p[1] - p[0]).normalized()
			for m: Vector3 in [b] if film.shots[n][7] > 0 else [a, b]:
				var off := rad_to_deg(way.angle_to(m + Vector3.UP - p[0]))
				if off > 40.0: return "%s: a man is %d degrees off the middle" % [n, off]
	return ""
