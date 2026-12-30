extends SceneTree
## Thumbs on the glass, in real time: walking, looking, a cut, the heavy one, a step, a block.
## godot --headless --path . -s tests/touch.gd

var bad := 0


func _check(ok: bool, what: String) -> void:
	print("ok  " if ok else "FAILED ", what); bad += int(not ok)


func _touch(i: int, at: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = at; e.pressed = on; root.push_input(e, true)


func _wait(s: float) -> void: await create_timer(s, true, false, true).timeout


func _initialize() -> void:
	var g: Node3D = load("res://src/story/chapter.tscn").instantiate(); Save.path = "user://test.json"; root.add_child(g); await process_frame; g.start("practice")
	await _wait(.6)
	var H: Hero = g.hero; var c: Controls = g.controls; var m := c._marks(); var was := H.position
	g.foe.position += Vector3(0, 0, 30); g.foe.near = 0.0; g.foe.state = "wait" # he would strike back in the middle of it
	_touch(0, Vector2(300, 750), true)
	var d := InputEventScreenDrag.new(); d.index = 0; d.position = Vector2(300, 600); d.relative = Vector2(0, -150); root.push_input(d, true)
	await _wait(.6); _check(H.position.distance_to(was) > .8, "the left thumb walks him"); _touch(0, Vector2.ZERO, false)
	var yaw: float = g.look.x; _touch(1, Vector2(1300, 300), true)
	d = InputEventScreenDrag.new(); d.index = 1; d.position = Vector2(1000, 300); d.relative = Vector2(-300, 0); root.push_input(d, true)
	await _wait(.1); _check(absf(g.look.x - yaw) > .3, "the right thumb looks round"); _touch(1, Vector2.ZERO, false)
	await _wait(.4); _touch(2, m.cut[0], true); await _wait(.05); _touch(2, m.cut[0], false)
	await _wait(.05); _check(H.state == "attack" and H.move != "cleave", "a tap cuts")
	await _wait(1.2); _touch(2, m.cut[0], true); await _wait(.32); _check(H.move == "cleave", "holding gives the heavy one"); _touch(2, m.cut[0], false)
	await _wait(1.4); _touch(3, m.dodge[0], true); await _wait(.05); _check(H.state == "dodge", "a step aside"); _touch(3, m.dodge[0], false)
	await _wait(1.0); _touch(4, m.block[0], true); await _wait(.3); _check(H.guard > .1, "a block is held"); _touch(4, m.block[0], false)
	await _wait(.2); _check(H.guard < 0.0, "and let go")
	quit(bad)
