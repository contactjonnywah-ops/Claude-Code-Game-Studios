class_name Keys
extends RefCounted
## What each button does. Controllers are laid out like other third person sword games:
## West light, North heavy, East dodge, South jump, left shoulder block, left stick pressed to run.

const KEY := {
	"forward": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D],
	"run": [KEY_SHIFT], "cut": [KEY_J], "heavy": [KEY_F], "block": [KEY_Q], "dodge": [KEY_CTRL], "jump": [KEY_SPACE],
	"sneak": [KEY_C], "pause": [KEY_ESCAPE],
}
const PAD := {
	"cut": [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER], "heavy": [JOY_BUTTON_Y], "dodge": [JOY_BUTTON_B], "jump": [JOY_BUTTON_A],
	"block": [JOY_BUTTON_LEFT_SHOULDER], "run": [JOY_BUTTON_LEFT_STICK], "sneak": [JOY_BUTTON_RIGHT_STICK], "pause": [JOY_BUTTON_START],
}
const AXIS := {
	"forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0], "left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0], "look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"heavy": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "block": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}
const MOUSE := { "cut": MOUSE_BUTTON_LEFT, "block": MOUSE_BUTTON_RIGHT, "heavy": MOUSE_BUTTON_MIDDLE }


static func lay() -> void:
	# Godot knows only the keyboard for yes and no
	for q: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new(); e.button_index = q[1]; e.device = -1
		if not InputMap.action_has_event(q[0], e): InputMap.action_add_event(q[0], e)
	for n: String in KEY.keys() + AXIS.keys():
		if not InputMap.has_action(n): InputMap.add_action(n, .18 if AXIS.has(n) and not n in ["heavy", "block"] else .5)
		else: continue
		for k: Key in KEY.get(n, []):
			var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(n, e)
		for b: JoyButton in PAD.get(n, []):
			var e := InputEventJoypadButton.new(); e.button_index = b; e.device = -1; InputMap.action_add_event(n, e)
		if AXIS.has(n):
			var e := InputEventJoypadMotion.new(); e.axis = AXIS[n][0]; e.axis_value = AXIS[n][1]; e.device = -1; InputMap.action_add_event(n, e)
		if MOUSE.has(n):
			var e := InputEventMouseButton.new(); e.button_index = MOUSE[n]; e.device = -1; InputMap.action_add_event(n, e)
