extends "res://tests/look.gd"
## A quiet kill, seen by its own camera: godot --path . -s tests/theft.gd -- <folder> <part> <man> [metres behind him] [film|moments] [plan]
## `film` keeps thirty pictures a second as the player sees it, `side` twelve moments from one side

func run() -> void:
	await process_frame; var a := OS.get_cmdline_user_args(); game.fx.set_process(false); game.controls.set_process(false); game.controls.set_process_input(false); game.start("new"); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; game.enter(int(a[1]), false); game.shots = []; game._black = 0.0; only = PackedStringArray()
	var f: Ronin = game._men[int(a[2])]; var H: Hero = game.hero; var far := float(a[3]) if a.size() > 3 else 3.2; var how: String = a[4] if a.size() > 4 else "film"; if a.size() > 5: game._kill._nth = int(a[5])
	H.position = game.world.inside(f.position - f.forward() * far, .3); H.yaw = atan2(f.position.x - H.position.x, f.position.z - H.position.z); H.sneak(); game.look = Vector2(H.yaw, .12); game._at = H.position + Vector3(0, .95, 0); on(.5)
	var n := 0; var real := 0.0; var next := 0.0; var late := -1.0; var k := 0
	while k < 1500:
		k += 1; var step: float = (1.0 / 60) * Engine.time_scale; game.controls.stick = Vector2(0, 1) if H.state == "ground" and late < 0.0 else Vector2.ZERO
		if H.state == "ground" and late < 0.0 and H._flat(f) < 2.2: game._cut()
		game.tick(step); game.fx._process(step); real += 1.0 / 60
		if H.state == "exec": late = 0.0
		elif late >= 0.0: late += 1.0 / 60
		if late > 1.2: break
		if how == "side":
			if H.theft and H.theft.t >= next:
				var out := Basis(Vector3.UP, H.yaw) * Vector3(-2.3, 0, .35); var m := H.position + H.forward() * .3; var keep := Engine.time_scale
				game._kill.stop(); game.film.material.set_shader_parameter("death", 0.0); game._print(false); game.camera.position = m + out + Vector3(0, 1.25, 0); game.camera.look_at(m + Vector3(0, .95, 0)); await shot("m%02d" % n); n += 1; next += .2; Engine.time_scale = keep
		elif k % (2 if how == "film" else 5) == 0: var keep := Engine.time_scale; await shot("f%04d" % n); n += 1; Engine.time_scale = keep
	print("T %d pictures, %.1f s, %s" % [n, real, f.state]); quit()
