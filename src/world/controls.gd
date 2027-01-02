class_name Controls
extends Control
## A controller, keys and a mouse, or thumbs on glass: whatever was touched last. Draws the little there
## is to see: his strength, the closing ring round a blow and, for thumbs, the marks to touch.

signal cut
signal heavy
signal dodge
signal jump
signal sneak
signal let_loose             ## the sword was held, and is let go
signal pause

const GOLD := Color(1.0, .86, .36)
const STEP := 22.0         ## from one stroke of his strength to the next

var stick := Vector2.ZERO   ## right and forward
var turn := Vector2.ZERO    ## how far to look round since last asked
var hurry := false
var blocking := false
var hero: Hero
var foe: Ronin
var rules: FightRules
var camera: Camera3D
var patient := false        ## a held sword waits instead of striking heavily
var busy := false           ## a picture is being shown: nothing but the skip mark
var still := false          ## the last blow is shown: nothing is drawn over it
var dark := 1.0             ## a black picture over everything: 1 is all black

var _move := -1
var _look := -1
var _from := Vector2.ZERO
var _held := {}             # finger -> button
var _down := -1.0           # how long the sword has been held
var _spent := false
var _touch := false
var _running := false        # the stick was pressed: he runs until he stops
var _line := ""
var _line_for := 0.0
var _skip := 0.0
var _fps := 60.0
var _worst := 0.0
var _clock := 0.0
var _font: Font = ThemeDB.fallback_font
var _ink := Ink.pictures(["strength", "strength_lost", "line", "stroke", "smear", "disc", "stick", "thumb", "do_cut", "do_dodge", "do_block", "do_jump", "do_sneak", "do_pause", "do_skip"])


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE; texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_touch = Settings.phone()


## Middle and size of each mark, from the lower right corner
func _marks() -> Dictionary:
	var c := Vector2(size.x, size.y); var u := size.y / 720.0
	return { "cut": [c - Vector2(150, 150) * u, 74.0 * u], "dodge": [c - Vector2(320, 92) * u, 54.0 * u], "block": [c - Vector2(110, 325) * u, 60.0 * u], "jump": [c - Vector2(300, 235) * u, 48.0 * u], "sneak": [Vector2(size.x * .36, size.y - 90 * u), 40.0 * u], "pause": [Vector2(size.x - 60 * u, 44 * u), 34.0 * u] }


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_touch = true
		if e.pressed: _press(e.index, e.position)
		else: _release(e.index)
	elif e is InputEventScreenDrag:
		if e.index == _move:
			var d: Vector2 = (e.position - _from) / (size.y * .13)
			if d.length() > 1.6: _from = e.position - d.normalized() * 1.6 * size.y * .13
			stick = Vector2(d.x, -d.y).limit_length(1.0); hurry = d.length() > 1.35
		elif e.index == _look: turn += e.relative / size.y * 3.4
	elif e is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: turn += e.relative * .0028 * _speed()
	elif e.is_action_type() and not e.is_echo():
		if not e is InputEventJoypadMotion or absf(e.axis_value) > .5: _touch = false
		if e is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Settings.phone(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; return
		if e.is_action_pressed("pause"): pause.emit()
		elif e.is_action_pressed("cut"): _sword(true)
		elif e.is_action_released("cut"): _sword(false)
		elif e.is_action_pressed("heavy"): heavy.emit()
		elif e.is_action_pressed("dodge"): dodge.emit()
		elif e.is_action_pressed("jump"): jump.emit()
		elif e.is_action_pressed("sneak"): sneak.emit()
		elif e.is_action_pressed("run") and e is InputEventJoypadButton: _running = true
		if e.is_action("block"): blocking = Input.is_action_pressed("block")


## How fast looking round goes, up or down as he likes it
func _speed() -> Vector2:
	return Vector2(1, -1 if Settings.values.invert else 1) * Settings.values.look / 100.0


func let_go() -> void:
	stick = Vector2.ZERO; turn = Vector2.ZERO; blocking = false; hurry = false; _running = false; _down = -1.0; _move = -1; _look = -1; _held.clear()


func _press(i: int, at: Vector2) -> void:
	if busy:
		if at.x > size.x * .7 and at.y < size.y * .25: _held[i] = "skip"
		return
	var m := _marks()
	for k: String in m:
		if at.distance_to(m[k][0]) < m[k][1] * 1.25:
			_held[i] = k
			match k:
				"cut": _sword(true)
				"dodge": dodge.emit()
				"block": blocking = true
				"jump": jump.emit()
				"sneak": sneak.emit()
				"pause": pause.emit()
			return
	if at.x < size.x * .45 and _move < 0: _move = i; _from = at
	elif _look < 0: _look = i


func _release(i: int) -> void:
	if i == _move: _move = -1; stick = Vector2.ZERO; hurry = false
	if i == _look: _look = -1
	match _held.get(i, ""):
		"cut": _sword(false)
		"block": blocking = false
	_held.erase(i)


## Short: a cut, at once on letting go. Long: the heavy one.
func _sword(on: bool) -> void:
	if on: _down = 0.0; _spent = false
	elif _down >= 0.0:
		if patient and _down > .17: let_loose.emit()
		elif not _spent: cut.emit()
		_down = -1.0


## Seconds the sword has been held down, or below zero
func holding() -> float:
	return _down


## A line somebody says, for a few seconds
func say(text: String, seconds := 4.0) -> void:
	_line = text; _line_for = seconds


## True once skip has been held long enough; a short touch does nothing
func skipped(real: float) -> bool:
	var on: bool = Input.is_action_pressed("jump") or Input.is_action_pressed("ui_accept") or "skip" in _held.values()
	_skip = _skip + real if on else 0.0
	return _skip > .7


func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, .001)
	if _down >= 0.0:
		_down += real
		if _down > rules.data.hold_for_heavy and not _spent and not patient: _spent = true; heavy.emit()
	if not _touch:
		stick = Input.get_vector("left", "right", "back", "forward")
		if stick.length() < .3: _running = false
		hurry = _running or Input.is_key_pressed(KEY_SHIFT)
		# the last part of the way the stick turns quickly, the first finely
		var r := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		turn += r * r.length() * 3.1 * real * _speed()
	_line_for -= real
	_worst = maxf(_worst, real); _clock += real
	if _clock > .5: _fps = Engine.get_frames_per_second(); _clock = 0.0; _worst = real
	queue_redraw()


func _draw() -> void:
	if size.y < 50.0 or still and dark <= 0.0: return
	var u := size.y / 720.0
	var side := maxf(40 * u, size.x * .045) # inside the part every television shows
	if _line_for > 0.0:
		var w := minf(size.x * .8, 1100 * u); var box := _font.get_multiline_string_size(_line, HORIZONTAL_ALIGNMENT_CENTER, w, int(25 * u), 2); var wide := box.x + 190 * u; var high := box.y + 70 * u
		draw_texture_rect(_ink.smear, Rect2((size.x - wide) * .5, size.y - 92 * u - _font.get_ascent(int(25 * u)) + box.y * .5 - high * .5, wide, high), false, Color(1, 1, 1, .7 * minf(1.0, _line_for * 2.0)))
		draw_multiline_string_outline(_font, Vector2((size.x - w) * .5, size.y - 92 * u), _line, HORIZONTAL_ALIGNMENT_CENTER, w, int(25 * u), 2, int(7 * u), Color(0, 0, 0, .8 * minf(1.0, _line_for * 2.0)))
		draw_multiline_string(_font, Vector2((size.x - w) * .5, size.y - 92 * u), _line, HORIZONTAL_ALIGNMENT_CENTER, w, int(25 * u), 2, Color(.95, .94, .9, minf(1.0, _line_for * 2.0)))
	if busy:
		var at := Vector2(size.x - side - 34 * u, 58 * u)
		draw_string(_font, at + Vector2(-160, 6) * u, "Hold to skip", HORIZONTAL_ALIGNMENT_RIGHT, 118 * u, int(17 * u), Color(1, 1, 1, .5))
		_mark("do_skip", at, 24 * u, Color(1, 1, 1, .6))
		if _skip > 0.0: Ink.ring(self, _ink.stroke, at, 24 * u, 9 * u, Color.WHITE, -PI / 2, TAU * minf(1.0, _skip / .7))
		if dark > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, dark))
		return
	# his strength: short strokes of a brush, and under them his breath
	for k in int(hero.most):
		draw_texture_rect(_ink["strength" if k < ceili(hero.health) else "strength_lost"], Rect2(side + (k * STEP - 8) * u, 32 * u, 41 * u, 46 * u), false)
	if hero.stamina < rules.data.stamina - 1.0:
		var line: Texture2D = _ink.line; var left := maxf(0.0, hero.stamina / rules.data.stamina); var box := Rect2(side - 4 * u, 80 * u, 130 * u, 13 * u)
		draw_texture_rect(line, box, false, Color(1, 1, 1, .2))
		draw_texture_rect_region(line, Rect2(box.position, box.size * Vector2(left, 1)), Rect2(Vector2.ZERO, line.get_size() * Vector2(left, 1)), Color(1, 1, 1, .85))
	if foe and foe.alive() and foe.cutting() >= 0.0:
		var r := rules.ring(foe.cut, foe.cutting()); var at := foe.position + Vector3(0, 1.25, 0)
		if r >= 0.0 and not camera.is_position_behind(at):
			var p := camera.unproject_position(at); var small := 30.0 * u; var parry: bool = rules.data.foe[foe.cut].parry
			# it turns to gold as it closes; all gold: now a raised sword turns the blow aside
			var gold := 1.0 - smoothstep(rules.data.parry_time / FightRules.RING, .85, r) if parry else 0.0
			var ink := Ink.IVORY.lerp(GOLD, gold); var far := small + 95 * u * r; var thick := (11.0 + 5.0 * gold if parry else 21.0) * u
			# each on a darker one, which keeps it in sight before a light wall
			for q: Array in [[Color(0, 0, 0, .35), 1.5], [ink, 1.0]]:
				Ink.ring(self, _ink.stroke, p, small, 8.0 * u * q[1], Color(q[0], q[0].a * (.6 + .4 * gold)))
				# whole: it can be turned aside. Broken: get out of its way
				if parry: Ink.ring(self, _ink.stroke, p, far, thick * q[1], Color(q[0], q[0].a * lerpf(.95 - r * .4, 1.0, gold)))
				else: for k in 8: Ink.ring(self, _ink.stroke, p, far, thick * q[1], q[0], k * TAU / 8, TAU / 15)
	var m := _marks()
	if _touch:
		for k: String in ["cut", "dodge", "block", "jump", "sneak"]:
			var held: bool = k in _held.values(); var at: Vector2 = m[k][0]; var r: float = m[k][1]
			var c := Color(1, 1, 1, .95 if held else .7); var big := r * (1.08 if held else 1.0)
			draw_texture_rect(_ink.disc, Rect2(at - Vector2.ONE * big, Vector2.ONE * big * 2.0), false, Color(1, 1, 1, .8 if held else .5)); _mark("do_" + k, at, big * (.84 if k in ["cut", "block"] else .76), c)
		if _move >= 0:
			var wide := size.y * .13; draw_texture_rect(_ink.stick, Rect2(_from - Vector2.ONE * wide, Vector2.ONE * wide * 2.0), false, Color(1, 1, 1, .35))
			_mark("thumb", _from + Vector2(stick.x, -stick.y) * wide, 26 * u, Color(1, 1, 1, .6))
		_mark("do_pause", m.pause[0], 26 * u, Color(1, 1, 1, .6))
	if Settings.values.fps: draw_string(_font, Vector2(size.x * .5 - 60 * u, 30 * u), "%d fps  %d ms" % [_fps, _worst * 1000], HORIZONTAL_ALIGNMENT_CENTER, 120 * u, int(16 * u), Color(1, 1, 1, .5))
	if dark > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, dark))


func _mark(what: String, middle: Vector2, half: float, c: Color) -> void:
	draw_texture_rect(_ink[what], Rect2(middle - Vector2.ONE * half, Vector2.ONE * half * 2.0), false, c)
