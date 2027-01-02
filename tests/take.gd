extends "res://tests/look.gd"
## He pulls out what sticks there: godot --path . -s tests/take.gd -- <folder> <sword|kite> [own|side|front] [every nth picture]
## `own`: with the scene's own pictures

func run() -> void:
	await process_frame; var a := OS.get_cmdline_user_args(); game.fx.set_process(false); game.controls.set_process(false); game.controls.set_process_input(false); game.start("new"); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var k := 0; while game.story.parts[k].get("takes", {}).get("what", "") != a[1]: k += 1
	game.enter(k, false); game.shots = []; game._black = 0.0; only = PackedStringArray(); var H: Hero = game.hero; var q: Dictionary = game.here.takes; var at := Vector3(q.at[0], game.world.height(q.at[0], q.at[2]) + q.at[1], q.at[2]); var how: String = a[2] if a.size() > 2 else "side"; var every := int(a[3]) if a.size() > 3 else 8
	var whole: Dictionary = game.here; game.here = whole.duplicate(); game.here.erase("takes") # the story does not begin it by itself here
	var hilt := at; var way := Vector3.DOWN
	if a[1] == "sword": hilt = Vector3(51.87, 17.33, 6.52); way = Vector3(.66, -.11, -.74)
	var d := H.position - at; d.y = 0; H.position = game.world.inside(at + d.normalized() * 1.9); H.yaw = atan2(-d.x, -d.z); game.look = Vector2(H.yaw, .1); game._at = H.position + Vector3(0, 1.45, 0); on(.3)
	var came := [-1.0]; H.took.connect(func(_w: String) -> void: came[0] = H.t; game.world.thing(int(q.thing)).visible = false)
	if how == "own": H.take(q.what, hilt, way); game.show_shots(q.shots, game._go_on)
	else: print("began ", H.take(q.what, hilt, way)); game.hero.bare = a[1] == "sword"
	var n := 0; var far := 0.0
	for j in 330:
		game.tick(1.0 / 60); game.fx._process(1.0 / 60); Engine.time_scale = 1.0
		if H._act and a[1] == "sword" and H.t > .36 and came[0] < 0.0: far = maxf(far, H.pose()[57].origin.distance_to(hilt))
		if j % every == 0:
			if how != "own": var m: Vector3 = at if not H._act else (H._wants.spot as Vector3) if H._wants else H.position; var f := atan2(at.x - m.x, at.z - m.z) if m != at else H.yaw; var out := Basis(Vector3.UP, f) * (Vector3(-2.6, 0, .5) if how == "side" else Vector3(-1.0, 0, 2.6)); m.y = game.world.height(m.x, m.z); game.camera.position = m + out + Vector3(0, 1.3, 0); game.camera.look_at(m + Vector3(0, 1.0, 0))
			await shot("f%04d" % n); n += 1
		if H.state == "ground" and came[0] >= 0.0 and H.t > .7: break
	print("T %d pictures, free after %.2f s, wood at most %.3f m from the place, %s bare %s" % [n, came[0], far, H.state, H.bare]); quit()
