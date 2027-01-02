extends RefCounted
## The controls page tells the truth: every key that does something is on it, in the row of what it does. A test gives back what is wrong, or nothing.

const ROW := { "forward": "Walk", "left": "Walk", "back": "Walk", "right": "Walk", "run": "Run", "cut": "Cut", "heavy": "Heavy cut", "block": "Block", "dodge": "Step aside", "jump": "Jump, climb", "sneak": "Sneak", "pause": "Pause" }
const MOUSE := { MOUSE_BUTTON_LEFT: "mouse_left", MOUSE_BUTTON_RIGHT: "mouse_right", MOUSE_BUTTON_MIDDLE: "*or its wheel" }


func test_every_key_stands_in_its_row() -> String:
	var rows := {}; var bad := PackedStringArray()
	for r: Array in Menu.KEYS: rows[r[0]] = r[2]
	for what: String in Keys.KEY:
		for k: Key in Keys.KEY[what]:
			var n := "Esc" if k == KEY_ESCAPE else OS.get_keycode_string(k)
			if not n in rows.get(ROW[what], []): bad.append("%s is not in the row %s" % [n, ROW[what]])
	for what: String in Keys.MOUSE:
		if not MOUSE[Keys.MOUSE[what]] in rows[ROW[what]]: bad.append("the mouse is missing in the row %s" % ROW[what])
	return ", ".join(bad)
