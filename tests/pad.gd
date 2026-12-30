extends SceneTree
## Plays with a controller in real time, and goes through the pause page with it.
## godot --headless --path . -s tests/pad.gd

var bad := 0


func _check(ok: bool, what: String) -> void:
	print("ok  " if ok else "FAILED ", what); bad += int(not ok)


func _button(b: JoyButton, on: bool) -> void:
	var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = on; e.pressure = float(on); Input.parse_input_event(e)


func _tap(b: JoyButton) -> void:
	_button(b, true); await _wait(.06); _button(b, false); await _wait(.06)


func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new(); e.axis = a; e.axis_value = v; Input.parse_input_event(e)


func _wait(s: float) -> void: await create_timer(s, true, false, true).timeout


func _initialize() -> void:
	var kept := Settings.values.duplicate()
	var g: Node3D = load("res://src/story/chapter.tscn").instantiate(); Save.path = "user://test.json"; root.add_child(g); await process_frame; g.start("practice")
	await _wait(.6)
	var H: Hero = g.hero; var was := H.position; g.foe.position += Vector3(0, 0, 30); g.foe.near = 0.0; g.foe.state = "wait" # he would strike back in the middle of it
	_axis(JOY_AXIS_LEFT_Y, -1); await _wait(.5); _check(H.position.distance_to(was) > .8, "the left stick walks him")
	_button(JOY_BUTTON_LEFT_STICK, true); await _wait(.1); _button(JOY_BUTTON_LEFT_STICK, false); _check(g.controls.hurry, "pressing it makes him run")
	_axis(JOY_AXIS_LEFT_Y, 0); await _wait(.2); _check(not g.controls.hurry, "and he stops running when he stops")
	var yaw: float = g.look.x; _axis(JOY_AXIS_RIGHT_X, 1); await _wait(.3); _axis(JOY_AXIS_RIGHT_X, 0); _check(absf(g.look.x - yaw) > .3, "the right stick looks round")
	_button(JOY_BUTTON_X, true); await _wait(.05); _button(JOY_BUTTON_X, false); await _wait(.06); _check(H.state == "attack", "West cuts")
	await _wait(1.2); _button(JOY_BUTTON_Y, true); await _wait(.08); _check(H.move == "cleave", "North is the heavy one"); _button(JOY_BUTTON_Y, false)
	await _wait(1.4); _button(JOY_BUTTON_B, true); await _wait(.06); _check(H.state == "dodge", "East steps aside"); _button(JOY_BUTTON_B, false)
	await _wait(1.0); _button(JOY_BUTTON_LEFT_SHOULDER, true); await _wait(.3); _check(H.guard > .1, "the shoulder blocks"); _button(JOY_BUTTON_LEFT_SHOULDER, false)
	await _wait(.2); _check(H.guard < 0.0, "and lets go")
	await _tap(JOY_BUTTON_START); _check(paused and g.menu.visible, "Start stops the game")
	await _tap(JOY_BUTTON_DPAD_DOWN); await _tap(JOY_BUTTON_A); _check(g.menu._second.visible, "down and South open the settings")
	var mode: String = Settings.values.mode; await _tap(JOY_BUTTON_DPAD_RIGHT); _check(Settings.values.mode != mode and g.rules.mode == Settings.values.mode, "right changes how hard it is")
	await _tap(JOY_BUTTON_B); await _tap(JOY_BUTTON_B); _check(not paused, "East goes back to the game")
	var t: float = H.time; await _wait(.2); _check(H.time != t, "which goes on")
	Settings.values = kept; Settings.write()
	quit(bad)
