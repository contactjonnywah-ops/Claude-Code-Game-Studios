class_name Menu
extends Control
## The pause page and its settings. Everything is reached with a controller, a mouse or a thumb.

signal resumed
signal restarted
signal changed
signal begun(what: String)   ## on the title page: on, new or practice

const INK := Color(.93, .92, .88)
const KEYS: Array[String] = ["", "Controller", "Keyboard and mouse",
	"Walk", "Left stick", "W A S D", "Look", "Right stick", "Mouse", "Run", "Press left stick", "Shift",
	"Cut", "X / Square, RB / R1", "Left button", "Heavy cut", "Y / Triangle, RT / R2", "F, or hold left button",
	"Block", "LB / L1, LT / L2", "Right button", "Step aside", "B / Circle", "Ctrl",
	"Jump, climb", "A / Cross", "Space", "Sneak", "Press right stick", "C"]
const MAKERS := """Sound recordings under CC BY 3.0 and 4.0, cut and mixed:
swing the katana, by busiuq
taikoset1 and taiko1, by whatsanickname4u
Wind and Insects (Crete), by iainmccurdy

All other recordings are CC0

Made with Godot Engine, godotengine.org/license"""
const ROWS: Array[Array] = [
	["Fight", "mode", ["easy", "normal", "hard"]], ["Graphics", "quality", ["low", "medium", "high"]], ["Sharpness", "scale", [50, 67, 75, 85, 100]],
	["Frame limit", "limit", [0, 30, 60, 120]], ["Vertical sync", "vsync", [false, true]], ["Full screen", "fullscreen", [false, true]], ["Frame rate shown", "fps", [false, true]],
	["Look speed", "look", [40, 60, 80, 100, 130, 160, 200]], ["Look upside down", "invert", [false, true]], ["Vibration", "rumble", [false, true]],
	["All sound", "sound", [0, 20, 40, 60, 80, 100]], ["Music", "music", [0, 20, 40, 60, 80, 100]],
]

var _first := VBoxContainer.new()
var _second := VBoxContainer.new()
var _title := VBoxContainer.new()
var _makers := VBoxContainer.new()
var _keys := VBoxContainer.new()
var _home := false          ## the title page, and no game behind it
var _dark := ColorRect.new()
var _on_with: Button


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dark.color = Color(0, 0, 0, .78); _dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(_dark)
	for box: VBoxContainer in [_first, _second, _title, _makers, _keys]:
		box.set_anchors_and_offsets_preset(PRESET_CENTER); box.grow_horizontal = GROW_DIRECTION_BOTH; box.grow_vertical = GROW_DIRECTION_BOTH
		box.add_theme_constant_override("separation", 6); add_child(box)
	_line(_first, "Resume", func() -> void: close())
	_line(_first, "Settings", func() -> void: _show(_second))
	_line(_first, "Start again from here", func() -> void: close(); restarted.emit())
	_line(_first, "Leave to the title page", func() -> void: close(); begun.emit("title"))
	if not Settings.phone(): _line(_first, "Quit", func() -> void: get_tree().quit())
	var name_ := Label.new(); name_.text = "Paper Crane"; name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; name_.add_theme_font_size_override("font_size", 92); name_.add_theme_color_override("font_color", INK); _title.add_child(name_)
	var gap := Control.new(); gap.custom_minimum_size.y = 60; _title.add_child(gap)
	_on_with = _line(_title, "Continue", func() -> void: _start("on"))
	_line(_title, "New game", func() -> void: _start("new"))
	_line(_title, "Practice", func() -> void: _start("practice"))
	_line(_title, "Settings", func() -> void: _show(_second))
	_line(_title, "Credits", func() -> void: _show(_makers))
	if not Settings.phone(): _line(_title, "Quit", func() -> void: get_tree().quit())
	var table := GridContainer.new(); table.columns = 3; table.add_theme_constant_override("h_separation", 70); table.add_theme_constant_override("v_separation", 12); _keys.add_child(table)
	for q: String in KEYS:
		var l := Label.new(); l.text = q; l.add_theme_font_size_override("font_size", 26); l.add_theme_color_override("font_color", Color(INK, .9)); table.add_child(l)
	_line(_keys, "Back", func() -> void: _show(_title if _home else _first))
	_line(_title, "Controls", func() -> void: _show(_keys)); _title.move_child(_title.get_child(-1), _on_with.get_index() + 3)
	_line(_first, "Controls", func() -> void: _show(_keys)); _first.move_child(_first.get_child(-1), 2)
	var t := Label.new(); t.text = MAKERS; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t.add_theme_font_size_override("font_size", 24); t.add_theme_color_override("font_color", Color(INK, .8)); _makers.add_child(t)
	_line(_makers, "Back", func() -> void: _show(_title))
	for r in ROWS:
		if Settings.phone() and r[1] in ["fullscreen", "vsync"]: continue
		var b := _line(_second, "", Callable()); b.pressed.connect(func() -> void: _step(b, r, 1, true)); _name(b, r)
		b.gui_input.connect(func(e: InputEvent) -> void:
			if e.is_action_pressed("ui_left"): _step(b, r, -1, false); b.accept_event()
			elif e.is_action_pressed("ui_right"): _step(b, r, 1, false); b.accept_event())
	_line(_second, "Back", func() -> void: _show(_title if _home else _first))
	hide()


func _line(box: VBoxContainer, text: String, does: Callable) -> Button:
	var b := Button.new(); b.text = text; b.flat = true; b.custom_minimum_size = Vector2(620, 50)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", Color(INK, .5)); b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_color_override("font_hover_color", INK); b.add_theme_color_override("font_pressed_color", INK); b.add_theme_color_override("font_hover_pressed_color", INK)
	var under := StyleBoxFlat.new(); under.bg_color = Color(0, 0, 0, 0); under.border_color = Color(INK, .8); under.border_width_bottom = 2
	b.add_theme_stylebox_override("focus", under)
	b.mouse_entered.connect(b.grab_focus)
	if does.is_valid(): b.pressed.connect(does)
	box.add_child(b)
	return b


func _name(b: Button, r: Array) -> void:
	var v: Variant = Settings.values[r[1]]
	var t := str(v).capitalize()
	if v is bool: t = "On" if v else "Off"
	elif r[1] == "limit": t = "None" if v == 0 else str(v)
	elif v is int: t = "%d %%" % v
	b.text = "%s   ‹ %s ›" % [r[0], t]


func _step(b: Button, r: Array, by: int, round: bool) -> void:
	var all: Array = r[2]; var k := all.find(Settings.values[r[1]]) + by
	Settings.values[r[1]] = all[posmod(k, all.size()) if round else clampi(k, 0, all.size() - 1)]
	_name(b, r); Settings.apply(get_viewport()); Settings.write(); changed.emit()


func _show(box: VBoxContainer) -> void:
	for b: VBoxContainer in [_first, _second, _title, _makers, _keys]: b.visible = b == box
	# in light instead of screen values the same veil hides less
	_dark.color.a = (.55 if box == _title else .80) if not get_viewport().use_hdr_2d else (.80 if box == _title else .94)
	for b in box.get_children():
		if b is Button and b.visible: b.grab_focus(); break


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
		if e.is_action_pressed("ui_cancel") and not _title.visible: _show(_title); get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("pause"): close(); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_cancel"):
		if _second.visible: _show(_first)
		else: close()
		get_viewport().set_input_as_handled()
