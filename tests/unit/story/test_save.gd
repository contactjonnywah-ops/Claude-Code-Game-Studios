extends RefCounted
## How far he has come, kept and read again. A test gives back what is wrong, or nothing.

const AT := "user://unit.json"


func _broken(text: String) -> bool:
	var f := FileAccess.open(AT, FileAccess.WRITE); f.store_string(text); f.close()
	var got := Save.read(AT); Save.forget(AT); return got.is_empty()


func test_what_is_kept_comes_back() -> String:
	Save.write({ part = 9, cranes = [0, 1], prayed = [2], fallen = 31, time = 612.5 }, AT); var got := Save.read(AT); Save.forget(AT)
	return "" if got == { part = 9, cranes = [0, 1], prayed = [2], fallen = 31, time = 612.5 } else str(got)


func test_no_file_is_no_game() -> String:
	Save.forget(AT); return "" if Save.read(AT).is_empty() else "something was read"


func test_a_broken_file_is_no_game() -> String:
	for t: String in ["", "{", "[]", "{\"part\": 99}", "{\"part\": \"x\"}", "{\"part\": -1}"]:
		if not _broken(t): return "taken: " + t
	return ""


func test_every_part_has_what_it_needs() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chapter1.json")); var kinds: Dictionary = FightRules.new().data.kinds
	if d.parts.size() != Save.PARTS: return "%d parts" % d.parts.size()
	for q: Dictionary in d.parts:
		if not Valley.SKIES.has(q.sky): return "%s: no sky %s" % [q.id, q.sky]
		if not (q.has("goal") or q.has("finds") or q.id in ["lost", "last"]): return "%s leads nowhere" % q.id
		if q.has("more") and not q.has("doors"): return "%s: they come from nowhere" % q.id
		for m: Dictionary in q.get("men", []) + q.get("more", []):
			if not kinds.has(m.get("kind", "ronin")): return "%s: unknown %s" % [q.id, m.kind]
	return ""
