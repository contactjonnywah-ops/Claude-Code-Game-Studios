extends RefCounted
## Many round one: they keep room beside each other, and nobody strikes through a friend. A test gives back what is wrong, or nothing.


# The hero in the middle, and somebody at each angle, 4 m away
func _ring(angles: Array, check: Callable) -> String:
	var hero := Hero.new(); var rules := FightRules.new(); var pack := Pack.new(); var men: Array[Ronin] = []
	for a: float in angles:
		var f := Ronin.new(); f.rules = rules; f.hero = hero; f.pack = pack; f.state = "stalk"; f.position = Vector3(sin(a), 0, cos(a)) * 4.0; men.append(f)
	pack.men = men; var wrong: String = check.call(pack, men)
	for f in men: f.free()
	hero.free(); return wrong


func test_two_side_by_side_go_apart_and_two_far_apart_stay() -> String:
	var near := _ring([0.0, .2], func(p: Pack, m: Array) -> String: return "" if p.room(m[0]) < 0.0 and p.room(m[1]) > 0.0 else "they go %.2f and %.2f" % [p.room(m[0]), p.room(m[1])])
	if near: return near
	return _ring([-.6, .6], func(p: Pack, m: Array) -> String: return "" if p.room(m[0]) == 0.0 and p.room(m[1]) == 0.0 else "they move though there is room")


func test_one_behind_the_other_choose_different_sides() -> String:
	return _ring([0.0, 0.0], func(p: Pack, m: Array) -> String: return "" if p.room(m[0]) * p.room(m[1]) < 0.0 else "both go the same way")


func test_nobody_leaves_the_picture_to_make_room() -> String:
	return _ring([1.2, 1.3], func(p: Pack, m: Array) -> String: return "" if p.room(m[1]) <= 0.0 else "he goes out of it")


func test_nobody_strikes_through_a_friend() -> String:
	return _ring([0.0, 0.0, 1.0], func(p: Pack, m: Array) -> String:
		m[0].position *= 1.5
		return "" if not p.open(m[0]) and p.open(m[1]) and p.open(m[2]) else "free: %s %s %s" % [p.open(m[0]), p.open(m[1]), p.open(m[2])])
