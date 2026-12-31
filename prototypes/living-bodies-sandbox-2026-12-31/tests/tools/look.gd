extends SceneTree
# strips: W="name|posture|speed|wounds|only|from|step|count|pushes|eye|do;..."  do: at:push:x:z , at:jump, at:fall, at:take:n
func _initialize() -> void: _go()
func _go() -> void:
	await process_frame
	var out: String = OS.get_cmdline_user_args()[0]; var n := 0; root.size = Vector2i(480, 400)
	for job in OS.get_environment("W").split(";", false):
		var a := job.split("|"); var r: TrainingRoom = load("res://addons/living_bodies/training/room.tscn").instantiate(); r.by_hand = false; r.plan.posture = a[1]; r.plan.speed = float(a[2]); r.plan.wounds = {}; r.plan.jumps = "jump" in a[4]
		for w in a[3].split(",", false): r.plan.wounds[w] = 1.0
		if a[4]: r.only = Array(a[4].split(",", false))
		r.hard = float(OS.get_environment("HARD")) if OS.get_environment("HARD") else .5; if OS.get_environment("SEED"): r.course_seed = int(OS.get_environment("SEED"))
		if OS.get_environment("BUILD"): r.build = int(OS.get_environment("BUILD"))
		if OS.get_environment("FIG"): r._which = int(OS.get_environment("FIG"))
		if a.size() > 9 and a[9]: var v := a[9].split_floats(","); r.eye = Vector3(v[0], v[1], v[2])
		root.add_child(r); await process_frame
		if OS.get_environment("GUESS"):
			var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("GUESS"))); for q: String in g: r.trial.man.ability[q].merge(g[q], true)
			r.trial.man._mixed_for = []; r.trial.man._learn(); r.trial.man._settle()
		var t := 0.0; var shots := 0; var next := float(a[5]); var acts := a[10].split("&", false) if a.size() > 10 else PackedStringArray(); var done := 0
		while shots < int(a[7]):
			r.tick(); t += 1.0 / 60
			while done < acts.size() and t >= float(acts[done].get_slice(":", 0)):
				var q := acts[done].split(":"); done += 1; var m := r.trial.man
				match q[1]:
					"push": m.push(m.body.points[2].lerp(m.body.points[3], .5), Vector3(float(q[2]), 0, float(q[3])))
					"jump": m.jump()
					"fall": m._fall("asked")
					"take": m.take(int(q[2]) as LivingMover.Posture)
					"stop": r.plan.speed = 0.0
			if t >= next:
				next += float(a[6]); r.look(1.0); await process_frame; await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/s_%02d%s_%02d %s.png" % [out, n, a[0], shots, r.trial.man.doing()]); shots += 1
		r.queue_free(); await process_frame; n += 1
	quit()
