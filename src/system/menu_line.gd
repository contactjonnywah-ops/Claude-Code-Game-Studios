class_name MenuLine
extends Button
## One line of a menu: a word to choose, or a thing to set with its value at the right.
## What can be on or off is a box to tick, what goes by steps a bar to pull, the rest stands between two arrows.

signal picked(which: int)    ## of the choices, by a pull on the bar

const SMALL := 28
const BAR := 210.0           ## how long the bar is, and how far its end is from the right
const BAR_END := 96.0

var ink: Dictionary          ## the pictures it is drawn with
var sign_ := ""              ## the picture in front of it
var choices: Array = []      ## none: a word to choose
var at := 0                  ## which of them is set
var shown := ""              ## and how that is written

var _pulls := false


func _init(word: String, pictures: Dictionary, picture := "", all: Array = [], wide := 620.0) -> void:
	text = word; ink = pictures; sign_ = picture; choices = all; flat = true; custom_minimum_size = Vector2(wide, 50)
	var left := picture != "" or all != []
	alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	var none := StyleBoxEmpty.new(); none.content_margin_left = 72.0 if left else 0.0
	for s: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]: add_theme_stylebox_override(s, none)
	add_theme_font_size_override("font_size", SMALL); add_theme_constant_override("outline_size", 8); add_theme_color_override("font_outline_color", Color(0, 0, 0, .7))
	add_theme_color_override("font_color", Color(Ink.IVORY, .6))
	for s: String in ["font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: add_theme_color_override(s, Ink.IVORY)
	mouse_entered.connect(grab_focus)


## A box to tick
func ticks() -> bool: return choices == [false, true]
## A bar to pull: numbers, and enough of them
func pulls() -> bool: return choices.size() > 3 and choices[0] is int


## Sets what it shows
func put(which: int, written: String) -> void:
	at = which; shown = written; queue_redraw()


func _bar() -> Rect2: return Rect2(size.x - BAR_END - BAR, 0, BAR, size.y)


func _gui_input(e: InputEvent) -> void:
	if not pulls(): return
	var on := _bar()
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and on.grow(16).has_point(e.position): _pulls = true; _pull(e.position.x)
		elif not e.pressed and _pulls: _pulls = false
		else: return
		accept_event()
	elif e is InputEventMouseMotion and _pulls: _pull(e.position.x); accept_event()


func _pull(x: float) -> void:
	var k := clampi(roundi((x - _bar().position.x) / BAR * (choices.size() - 1)), 0, choices.size() - 1)
	if k != at: picked.emit(k)


func _draw() -> void:
	var on := has_focus(); var c := Color(1, 1, 1, 1.0 if on else .6); var mid := size.y * .5; var font := get_theme_font("font")
	if sign_: _picture(sign_, Vector2(28, mid), 38.0, c)
	if on:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x; var left := 72.0 if alignment == HORIZONTAL_ALIGNMENT_LEFT else (size.x - w) * .5
		draw_texture_rect(ink.under, Rect2(left - 14, mid + 13, w + 44, 15), false)
	if choices.is_empty(): return
	if ticks(): _picture("tick" if at == 1 else "box", Vector2(size.x - 40 + (4.0 if at == 1 else 0.0), mid - (3.0 if at == 1 else 0.0)), 42.0 if at == 1 else 34.0, c); return
	var ink_ := Color(Ink.IVORY, c.a); var y := mid + SMALL * .36
	if pulls():
		var b := _bar(); var part := float(at) / (choices.size() - 1)
		draw_texture_rect(ink.line, Rect2(b.position.x - 8, mid - 8, BAR + 16, 16), false, Color(1, 1, 1, .22))
		draw_texture_rect_region(ink.line, Rect2(b.position.x - 8, mid - 8, (BAR + 16) * part, 16), Rect2(Vector2.ZERO, ink.line.get_size() * Vector2(part, 1)), c)
		_picture("handle", Vector2(b.position.x + BAR * part, mid), 26.0, Color.WHITE)
		draw_string(font, Vector2(size.x - 80, y), shown, HORIZONTAL_ALIGNMENT_RIGHT, 80, SMALL, ink_)
		return
	draw_string(font, Vector2(size.x - 190, y), shown, HORIZONTAL_ALIGNMENT_CENTER, 160, SMALL, ink_)
	if on:
		_picture("arrow", Vector2(size.x - 14, mid), 24.0, c)
		draw_set_transform(Vector2(size.x - 206, mid), 0.0, Vector2(-1, 1)); _picture("arrow", Vector2.ZERO, 24.0, c); draw_set_transform(Vector2.ZERO)


func _picture(what: String, middle: Vector2, big: float, c: Color) -> void:
	var s: Vector2 = ink[what].get_size(); s *= big / maxf(s.x, s.y); draw_texture_rect(ink[what], Rect2(middle - s * .5, s), false, c)
