extends RefCounted
## What the settings promise. A test gives back what is wrong, or nothing.


func _with(does: Callable) -> String:
	var kept := Settings.values.duplicate(); var wrong: String = does.call(); Settings.values = kept; return wrong


func test_a_level_brings_all_its_parts() -> String:
	return _with(func() -> String:
		for q: String in Settings.LEVELS:
			Settings.put("quality", q)
			for k: String in Settings.LEVELS[q]: if Settings.values[k] != Settings.LEVELS[q][k]: return "%s keeps its old %s" % [q, k]
			for k: String in ["shadow", "splits", "far", "soft", "detail", "smooth", "ao", "light", "mist", "mirror"]: if not Settings.level().has(k): return "%s does not say %s" % [q, k]
		return "")


func test_a_part_changed_by_hand_is_his_own_level() -> String:
	return _with(func() -> String:
		Settings.choose("medium"); Settings.put("shadows", "high")
		if Settings.values.quality != Settings.OWN: return "still called " + Settings.values.quality
		if Settings.level().splits != 4 or Settings.level().detail != 1.6: return "more than the shadows changed"
		Settings.put("shadows", "medium")
		return "" if Settings.values.quality == "medium" else "changed back, it is not medium again")


func test_every_row_of_the_menu_has_a_value_it_can_show() -> String:
	return _with(func() -> String:
		for r: Array in Menu.ROWS + Menu.PICTURE + Menu.FILM:
			if not Settings.values.has(r[1]): return "nothing is called " + r[1]
			for v: Variant in r[2]: if typeof(v) != typeof(Settings.values[r[1]]): return "%s cannot be %s" % [r[1], v]
			if not Settings.values[r[1]] in r[2]: return "%s begins as %s, which the menu does not offer" % [r[1], Settings.values[r[1]]]
		return "")


func test_words_nobody_knows_are_mended() -> String:
	return _with(func() -> String:
		Settings.values.quality = "ultra"; Settings.values.shadows = "none"; Settings.values.blood = "green"; Settings._mend()
		return "" if Settings.values.quality == "medium" and Settings.values.shadows == "medium" and Settings.values.blood == "full" else str(Settings.values))


func test_the_film_as_it_comes_is_the_one_that_was_made() -> String:
	return _with(func() -> String:
		for k: String in ["bright", "contrast", "grain", "rim"]: Settings.values[k] = 100
		var f := Settings.film(); return "" if is_equal_approx(f.iris, .78) and is_equal_approx(f.gamma, 1.42) and is_equal_approx(f.grain, .035) and is_equal_approx(f.edge, .26) else str(f))
