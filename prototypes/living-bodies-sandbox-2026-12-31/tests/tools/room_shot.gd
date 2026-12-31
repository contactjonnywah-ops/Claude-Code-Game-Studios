extends SceneTree
# pictures of the sandbox. W="name|code|turn,tilt,far[,x,y,z]|from|step|count;..." ; code: r is the Sandbox, t is room_jobs.gd
func _initialize() -> void: _go()
func _go() -> void:
	await process_frame; var out: String = OS.get_cmdline_user_args()[0]; var size := OS.get_environment("SIZE").split_floats("x") if OS.get_environment("SIZE") else PackedFloat64Array([640, 480]); root.size = Vector2i(int(size[0]), int(size[1])); var n := 0
	for job in OS.get_environment("W").split(";", false):
		var a := job.split("|"); var r: Sandbox = load("res://sandbox/sandbox.tscn").instantiate(); r.by_hand = false; root.add_child(r); await process_frame; r._ui.visible = OS.get_environment("UI") != ""; r.draw.names = OS.get_environment("NAMES") != ""
		for m in r.men.duplicate(): r.remove(m)
		r._born = 0; var x := Expression.new(); if x.parse(a[1], ["r", "t"]): print("FAILED ", x.get_error_text())
		var does: Variant = x.execute([r, load("res://tests/tools/room_jobs.gd").new()]); if x.has_execute_failed(): print("FAILED ", x.get_error_text())
		var eye := a[2].split_floats(","); r.turn = eye[0]; r.tilt = eye[1]; r.far = eye[2]; r.follows = eye.size() < 6
		if eye.size() > 5: r.target = Vector3(eye[3], eye[4], eye[5])
		else: r.chosen = [r.men[0]]
		if OS.get_environment("UI") != "": r.chosen = [r.men[0]]
		var t := 0.0; var next := float(a[3]); var shots := 0
		while shots < int(a[5]):
			r.step(1.0 / 60); t += 1.0 / 60
			if does is Callable: does.call(t)
			if t >= next: next += float(a[4]); r.look(1.0); r._status(); await process_frame; await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/s_%02d%s_%04d %s.png" % [out, n, a[0], shots, r.men[0].thought().replace("/", " ").replace(":", "")]); shots += 1
		r.queue_free(); await process_frame; n += 1
	quit()
