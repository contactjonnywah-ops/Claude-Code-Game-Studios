# PROTOTYPE - NOT FOR PRODUCTION
class_name SandboxTouch
extends Control
## What a phone gets on top of the sandbox: a thumb stick, buttons for the view, and panels that fold away.

const REACH := 56.0                     ## of the stick, in units; one unit is about one CSS pixel
const FOLDED: Array[String] = ["Run", "Add one", "Add five", "Remove", "Everybody", "Limbs off", "Deadly", "Names", "Help"]

var room: Sandbox

var _knob := Vector2.ZERO
var _held := false
var _more := HFlowContainer.new()
var _view := VBoxContainer.new()
var _tools: Button
var _orders: Button
var _more_button: Button


func _init(room_: Sandbox) -> void:
	room = room_; mouse_filter = Control.MOUSE_FILTER_IGNORE; var ui := room._ui; ui.add_child(self); ui.move_child(self, 0); set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in 2:
		var s := room._columns[k]; s.offset_top = 54; s.visible = false; (s.get_child(0).get_child(0) as Control).hide()
	_tools = _head("Tools", 0); _orders = _head("Orders", 1)
	_more_button = _fold(room._row, "More", _more); ui.add_child(_more); _more.anchor_right = 1.0; _more.anchor_top = 1.0; _more.anchor_bottom = 1.0; _more.offset_left = 8; _more.offset_right = -8; _more.offset_top = -62; _more.offset_bottom = -62; _more.grow_vertical = Control.GROW_DIRECTION_BEGIN; _more.alignment = FlowContainer.ALIGNMENT_CENTER; _more.mouse_filter = Control.MOUSE_FILTER_IGNORE; _more.hide()
	for n in FOLDED: (room._buttons[n] as Button).reparent(_more)
	ui.add_child(_view); _view.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); _view.offset_right = -10; _view.offset_bottom = -66; _view.grow_horizontal = Control.GROW_DIRECTION_BEGIN; _view.grow_vertical = Control.GROW_DIRECTION_BEGIN
	room._button(_view, "+", room.zoom.bind(.75)); room._button(_view, "-", room.zoom.bind(1.0 / .75)); room._button(_view, "Yard", room.overview)
	for b: Button in room._buttons.values(): b.custom_minimum_size.y = 42
	for b: Button in _view.get_children(): b.custom_minimum_size = Vector2(56, 48)
	for l: Label in [room._say, room._hint]: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.anchor_left = 0; l.anchor_right = 1; l.offset_left = 130; l.offset_right = -130; l.add_theme_font_size_override("font_size", 14)
	room._say.hide(); room._hint.offset_top = 12
	var help := room._help.get_child(0) as Label; help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; help.text = TIPS
	room.get_window().size_changed.connect(_fit); _fit()


const TIPS := """Tap: use the tool
One finger: turn the view
Two fingers: move it, pinch to zoom, twist to turn
Tap somebody twice: follow them

Thumb stick: moves the view. While you follow somebody it leads them; push it all the way to run.

+ and -: nearer, farther. Yard: see everything, and back."""


## One unit is about one CSS pixel, however big the screen is and whichever way it is held
func _fit() -> void:
	var w := room.get_window(); var base := minf(w.size.x / 1280.0, w.size.y / 720.0); w.content_scale_factor = clampf(DisplayServer.screen_get_scale() / maxf(base, .05), .5, 6.0)
	(room._help.get_child(0) as Label).custom_minimum_size.x = minf(420.0, w.size.x / DisplayServer.screen_get_scale() - 40.0)


func _head(what: String, k: int) -> Button:
	var h := HBoxContainer.new(); room._ui.add_child(h); h.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if k else Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 8)
	if k: h.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return _fold(h, what, room._columns[k])


## A button that opens one panel and closes the others
func _fold(to: Control, what: String, panel: Control) -> Button:
	room._button(to, what, func() -> void:
		var open := not panel.visible
		for p: Control in [room._columns[0], room._columns[1], _more]: p.visible = p == panel and open
		, "", true)
	return room._buttons[what]


func show_state() -> void:
	var t: String = Sandbox.TOOLS[room.tool][0]
	# a tool is chosen: out of the way with the list
	if _tools.text != t: _tools.text = t; room._columns[0].hide()
	_tools.set_pressed_no_signal(room._columns[0].visible); _orders.set_pressed_no_signal(room._columns[1].visible); _more_button.set_pressed_no_signal(_more.visible)
	if room.tool == Sandbox.T.CHOOSE: room._hint.text = "Tap somebody to choose them, then tap where to go"
	_view.visible = not room._columns[1].visible and not _more.visible; queue_redraw()


func _middle() -> Vector2: return Vector2(28 + REACH, size.y - 78 - REACH)


## Is there a stick, and does a finger there take it?
func takes(at: Vector2) -> bool: return not room._columns[0].visible and not _more.visible and at.distance_to(_middle()) < REACH * 1.5


## The finger is there now (INF: gone); gives back how far the stick is pushed, 0 to 1
func pull(at: Vector2) -> Vector2:
	_held = at != Vector2.INF; _knob = ((at - _middle()) / REACH).limit_length(1.0) if _held else Vector2.ZERO; queue_redraw()
	var much := _knob.length(); return Vector2.ZERO if much < .15 else _knob / much * (much - .15) / .85


func _draw() -> void:
	if room._columns[0].visible or _more.visible: return
	var m := _middle(); var leads := room.follows and not room.chosen.is_empty()
	draw_circle(m, REACH, Color(.1, .1, .12, .28)); draw_arc(m, REACH, 0, TAU, 48, Color(1, 1, 1, .55), 2.0, true); draw_circle(m + _knob * REACH, 25.0, Color(1.0, .75, .2, .9) if leads else Color(1, 1, 1, .8 if _held else .6))
	draw_string(get_theme_default_font(), m + Vector2(-90, -REACH - 8), "Lead " + room.chosen[0].name if leads else "Move view", HORIZONTAL_ALIGNMENT_CENTER, 180, 14, Color(.08, .08, .10))
