extends RefCounted
## One line of a menu: what kind it is, and that a pull on its bar chooses. A test gives back what is wrong, or nothing.


func _line(all: Array) -> MenuLine:
	var b := MenuLine.new("Word", {}, "", all); b.size = b.custom_minimum_size; return b


func test_the_choices_decide_how_a_line_is_shown() -> String:
	var wrong := ""
	for q: Array in [[[false, true], true, false], [[0, 20, 40, 60, 80, 100], false, true], [["low", "medium", "high"], false, false], [[], false, false]]:
		var b := _line(q[0])
		if b.ticks() != q[1] or b.pulls() != q[2]: wrong = "wrong kind for %s" % [q[0]]
		b.free()
	return wrong


func test_a_pull_chooses_the_nearest_step_and_says_it_once() -> String:
	var b := _line([0, 20, 40, 60, 80, 100]); var got: Array[int] = []
	b.picked.connect(func(k: int) -> void: got.append(k); b.put(k, ""))
	var bar := b._bar(); b._pull(bar.position.x + bar.size.x * .42); b._pull(bar.position.x + bar.size.x * .41); b._pull(bar.end.x + 400.0); b._pull(-50.0); b.free()
	return "" if got == [2, 5, 0] else "chose %s" % [got]


func test_every_picture_the_menu_and_the_fight_name_is_there() -> String:
	for n: String in Menu.PICTURES:
		if not ResourceLoader.exists("res://assets/ui/%s.png" % n): return n + " is missing"
	for r in Menu.KEYS:
		for what: String in r[1] + r[2]:
			if what[0] == what[0].to_lower() and what[0] != "*" and not what in Menu.PICTURES: return what + " is no picture"
	return ""
