class_name Menu
extends Control
## The pause page and its settings. Everything is reached with a controller, a mouse or a thumb.

signal resumed
signal restarted
signal changed
signal begun(what: String)   ## on the title page: on, new or practice

const INK := Ink.IVORY
## what he does, on a controller, and on keys and a mouse. Small words are pictures, capitals a key, * a word
const KEYS: Array[Array] = [
	["Walk", ["pad_left_stick"], ["W", "A", "S", "D"]], ["Look", ["pad_right_stick"], ["mouse"]], ["Run", ["pad_left_stick", "press"], ["Shift"]],
	["Cut", ["west", "*X / Square", "pad_right_shoulder"], ["J", "*or", "mouse_left"]], ["Heavy cut", ["north", "*Y / Triangle", "pad_right_trigger"], ["F", "*or hold", "mouse_left", "*or its wheel"]],
	["Block", ["pad_left_shoulder", "pad_left_trigger"], ["Q", "*or", "mouse_right"]], ["Step aside", ["east", "*B / Circle"], ["Ctrl"]], ["Jump, climb", ["south", "*A / Cross"], ["Space"]],
	["Sneak", ["pad_right_stick", "press"], ["C"]], ["Pause", ["*Start"], ["Esc"]]]
const PICTURES := ["title", "crane", "divider", "under", "arrow", "line", "handle", "box", "tick", "wall", "fight", "eye", "hand", "bell", "flute", "mountain", "film", "drop", "paper", "gate", "again",
	"press", "north", "east", "south", "west", "pad_left_stick", "pad_right_stick", "pad_left_shoulder", "pad_right_shoulder", "pad_left_trigger", "pad_right_trigger", "mouse", "mouse_left", "mouse_right", "key", "key_wide"]
const SIGNS := { "mode": "fight", "look": "eye", "rumble": "hand", "sound": "bell", "music": "flute" }
const MAKERS := """Sound recordings under CC BY 3.0 and 4.0, cut and mixed:
swing the katana, by busiuq
taikoset1 and taiko1, by whatsanickname4u
Wind and Insects (Crete), by iainmccurdy

All other recordings are CC0

Made with Godot Engine, godotengine.org/license"""
const LOW := ["low", "medium", "high"]
const YES := [false, true]
const ROWS: Array[Array] = [
	["Fight", "mode", ["easy", "normal", "hard"]], ["Look speed", "look", [40, 60, 80, 100, 130, 160, 200]], ["Look upside down", "invert", YES], ["Vibration", "rumble", YES],
	["All sound", "sound", [0, 20, 40, 60, 80, 100]], ["Music", "music", [0, 20, 40, 60, 80, 100]],
]
## how the picture is worked out: this is what costs time
const PICTURE: Array[Array] = [
	["Quality", "quality", LOW], ["Sharpness", "scale", [50, 60, 70, 80, 90, 100]], ["Shadows", "shadows", LOW], ["Plants in the distance", "plants", LOW], ["Smooth edges", "edges", ["off", "fast", "fine"]],
	["Mist in the light", "mist", YES], ["Shade in corners", "ao", YES], ["Light thrown back", "light", YES], ["Mirrors in water", "mirror", YES],
	["Cinema bars", "bars", ["off", "fights", "always"]], ["Frame limit", "limit", [0, 30, 60, 120]], ["Vertical sync", "vsync", YES], ["Full screen", "fullscreen", YES], ["Frame rate shown", "fps", YES],
]
## how the film looks: this costs nothing
const FILM: Array[Array] = [
	["Brightness", "bright", [70, 80, 90, 100, 110, 120, 130]], ["Contrast", "contrast", [70, 80, 90, 100, 110, 120, 130]], ["Film grain", "grain", [0, 50, 100, 150, 200]], ["Dark edges", "rim", [0, 50, 100, 150]],
	["Width of view", "view", [45, 52, 60, 68, 75]], ["Blood", "blood", ["off", "less", "full"]],
]

var _first := VBoxContainer.new()
var _second := VBoxContainer.new()
var _picture := VBoxContainer.new()
var _film := VBoxContainer.new()
var _rows: Array[Array] = [] # every button with a value, and its row
var _title := VBoxContainer.new()
var _makers := VBoxContainer.new()
var _keys := VBoxContainer.new()
var _home := false          ## the title page, and no game behind it
var _dark := ColorRect.new()
var _strip := TextureRect.new()
var _ink := Ink.pictures(PICTURES)
var _on_with: MenuLine


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dark.color = Color(0, 0, 0, .78); _dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(_dark)
	for box: VBoxContainer in _pages():
		box.set_anchors_and_offsets_preset(PRESET_CENTER); box.grow_horizontal = GROW_DIRECTION_BOTH; box.grow_vertical = GROW_DIRECTION_BOTH
		box.add_theme_constant_override("separation", 6); add_child(box)
	_line(_first, "Resume", func() -> void: close())
	_line(_first, "Settings", func() -> void: _show(_second))
	_line(_first, "Start again from here", func() -> void: close(); restarted.emit())
	_line(_first, "Leave to the title page", func() -> void: close(); begun.emit("title"))
	if not Settings.phone(): _line(_first, "Quit", func() -> void: get_tree().quit())
	_title.add_child(_image("crane", 150)); _title.add_child(_image("title", 200)); _title.add_child(_space(30))
	for box: VBoxContainer in [_first, _makers]: box.add_child(_image("divider", 60)); box.add_child(_space(16)); box.move_child(box.get_child(-2), 0); box.move_child(box.get_child(-1), 1)
	_on_with = _line(_title, "Continue", func() -> void: _start("on"))
	_line(_title, "New game", func() -> void: _start("new"))
	_line(_title, "Practice", func() -> void: _start("practice"))
	_line(_title, "Settings", func() -> void: _show(_second))
	_line(_title, "Credits", func() -> void: _show(_makers))
	if not Settings.phone(): _line(_title, "Quit", func() -> void: get_tree().quit())
	var table := GridContainer.new(); table.columns = 3; table.add_theme_constant_override("h_separation", 90); table.add_theme_constant_override("v_separation", 4); _keys.add_child(table)
	for r in KEYS:
		table.add_child(_word(r[0], 28, .95))
		for side: Array in [r[1], r[2]]:
			var row := HBoxContainer.new(); row.custom_minimum_size.y = 82; row.add_theme_constant_override("separation", 10); table.add_child(row)
			for what: String in side: row.add_child(_word(what.substr(1), 22, .6) if what[0] == "*" else _image(what, 82 if what.begins_with("pad") else 66) if what in _ink else _key(what))
	_line(_keys, "Back", func() -> void: _show(_title if _home else _first))
	_line(_title, "Controls", func() -> void: _show(_keys)); _title.move_child(_title.get_child(-1), _on_with.get_index() + 3)
	_line(_first, "Controls", func() -> void: _show(_keys)); _first.move_child(_first.get_child(-1), 4)
	var t := Label.new(); t.text = MAKERS; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t.add_theme_font_size_override("font_size", 24); t.add_theme_color_override("font_color", Color(INK, .8)); _makers.add_child(t)
	_line(_makers, "Back", func() -> void: _show(_title))
	# these two stand at the side, on a dark strip, so that he sees what he changes
	add_child(_strip); move_child(_strip, 1); _strip.texture = _ink.wall; _strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _strip.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE); _strip.offset_right = 1060.0
	for box: VBoxContainer in [_picture, _film]: box.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT); box.offset_left = 70.0; box.grow_horizontal = GROW_DIRECTION_END; box.grow_vertical = GROW_DIRECTION_BOTH
	for r in ROWS: _row(_second, r)
	for r in PICTURE: if not (Settings.phone() and r[1] in ["fullscreen", "vsync", "edges"]): _row(_picture, r)
	for r in FILM: _row(_film, r)
	_line(_second, "Graphics", func() -> void: _show(_picture), "mountain"); _second.move_child(_second.get_child(-1), 1)
	_line(_second, "Film look and blood", func() -> void: _show(_film), "film"); _second.move_child(_second.get_child(-1), 2)
	for box: VBoxContainer in [_picture, _film]: _line(box, "Back", func() -> void: _show(_second), "again")
	_line(_second, "Back", func() -> void: _show(_title if _home else _first), "again")
	hide()


func _pages() -> Array[VBoxContainer]:
	return [_first, _second, _title, _makers, _keys, _picture, _film]


func _image(what: String, high: float) -> TextureRect:
	var t := TextureRect.new(); t.texture = _ink[what]; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = MOUSE_FILTER_IGNORE
	t.custom_minimum_size = Vector2(high * t.texture.get_width() / t.texture.get_height(), high); return t


func _space(high: float) -> Control:
	var c := Control.new(); c.custom_minimum_size.y = high; return c


func _word(text: String, big: int, strong: float) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", big); l.add_theme_color_override("font_color", Color(INK, strong)); l.size_flags_vertical = SIZE_SHRINK_CENTER; return l


## A key with its name on it
func _key(name_: String) -> TextureRect:
	var k := _image("key" if name_.length() == 1 else "key_wide", 58); var l := _word(name_, 24, 1.0); l.add_theme_color_override("font_color", Color(.05, .05, .05))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; k.add_child(l); l.set_anchors_and_offsets_preset(PRESET_FULL_RECT); l.offset_bottom = -4; return k


func _row(box: VBoxContainer, r: Array) -> void:
	var b := _line(box, r[0], Callable(), SIGNS.get(r[1], ""), r[2]); b.pressed.connect(func() -> void: _step(r, 1, true)); _name(b, r); _rows.append([b, r])
	b.picked.connect(func(k: int) -> void: _pick(r, k))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e.is_action_pressed("ui_left"): _step(r, -1, false); b.accept_event()
		elif e.is_action_pressed("ui_right"): _step(r, 1, false); b.accept_event())


func _line(box: VBoxContainer, text: String, does: Callable, sign_ := "", all: Array = []) -> MenuLine:
	var b := MenuLine.new(text, _ink, sign_, all)
	if does.is_valid(): b.pressed.connect(does)
	box.add_child(b)
	return b


func _name(b: MenuLine, r: Array) -> void:
	var v: Variant = Settings.values[r[1]]
	var t := str(v).capitalize()
	if r[1] == "limit": t = "None" if v == 0 else str(v)
	elif r[1] == "view": t = "%d°" % v
	elif v is int: t = "%d %%" % v
	b.put(r[2].find(v), t)


func _step(r: Array, by: int, round: bool) -> void:
	var n: int = r[2].size(); var k: int = r[2].find(Settings.values[r[1]]) + by
	_pick(r, posmod(k, n) if round else clampi(k, 0, n - 1))


func _pick(r: Array, k: int) -> void:
	Settings.put(r[1], r[2][k])
	for q in _rows: _name(q[0], q[1]) # a level changes its parts, and a part the level
	Settings.apply(get_viewport()); Settings.write(); changed.emit()


func _show(box: VBoxContainer) -> void:
	for b in _pages(): b.visible = b == box
	# in light instead of screen values the same veil hides less
	_dark.color.a = (.55 if box == _title else .80) if not get_viewport().use_hdr_2d else (.80 if box == _title else .94)
	_strip.visible = box in [_picture, _film]; _strip.modulate.a = _dark.color.a
	if _strip.visible: _dark.color.a = 0.0
	for q in _rows: _name(q[0], q[1])
	for b in box.get_children():
		if b is MenuLine and b.visible: b.grab_focus(); break


## The page before the game. `kept`: there is a game to go on with
func title(kept: bool) -> void:
	_home = true; _on_with.visible = kept; show(); _show(_title); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _start(what: String) -> void:
	_home = false; hide(); begun.emit(what)


func open() -> void:
	if visible or _home: return
	show(); _show(_first); get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	hide(); get_tree().paused = false; resumed.emit()


func _input(e: InputEvent) -> void:
	if not visible: return
	if _home:
		if e.is_action_pressed("ui_cancel") and not _title.visible: _show(_second if _picture.visible or _film.visible else _title); get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("pause"): close(); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_cancel"):
		if _picture.visible or _film.visible: _show(_second)
		elif _second.visible: _show(_first)
		else: close()
		get_viewport().set_input_as_handled()
