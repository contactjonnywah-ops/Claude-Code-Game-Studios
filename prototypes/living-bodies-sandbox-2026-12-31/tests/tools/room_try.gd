extends SceneTree
# every tool and every order in the sandbox, without a picture: does anything break, does everybody stay in the yard
func _initialize() -> void: _go()
func _go() -> void:
	seed(4); var r: Sandbox = load("res://sandbox/sandbox.tscn").instantiate(); r.by_hand = false; root.add_child(r); await process_frame; var part := OS.get_environment("J")
	match part:
		"tools":
			for t in Sandbox.T.values():
				if t == Sandbox.T.DRAG: continue
				r.tool = t as Sandbox.T
				for place: int in [LivingBody.HEAD, LivingBody.HAN_R, LivingBody.KNE_L, LivingBody.ANK_R]:
					var m := r.men[0]; r.heal(m); m = r.men[0]; var at := m.man.body.points[place]; r.camera.position = at + Vector3(1.6, .3, 2.5); r.camera.look_at(at); var o := r.pick(r.camera.unproject_position(at)); var falls: int = m.man.log_.falls
					if not o.man: print("MISSED ", Sandbox.TOOLS[t][0], place); continue
					r.apply(o.man, o.at, o.hit, Vector3(-.5, 0, -.8)); for k in 240: r.step(1.0 / 60)
					m = r.men[0]; print("%s at %d: %s, falls %d, wounds %s, lost %s, things %d, burning %.2f" % [Sandbox.TOOLS[t][0], place, m.thought(), m.man.log_.falls - falls, m.man.wounds, m.limbs.lost, m.arrows.things.size(), Array(m.fire.flames.burn).max()])
		"orders":
			for w: String in ["Sit", "Stand", "Crawl", "Stand", "Jump", "Climb", "Balance", "Swim", "Assault course", "Stop", "Put right", "Sword", "Attack"]:
				r.chosen = r.men.duplicate(); if w == "Attack": r.chosen[0].attack(r.men[1]) 
				else: r.command(w)
				for k in 500: r.step(1.0 / 60)
				_say(r, w)
		"input":
			# as a person does it: real events
			root.size = Vector2i(1280, 720); await process_frame; await process_frame
			r.men[1].man.at = Vector3(20, 0, 8); r.heal(r.men[1]); r.look(1.0); var m := r.men[0]; await process_frame
			var click := func(at: Vector2, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = at; e.global_position = at; e.pressed = down; root.push_input(e, true)
			var move := func(at: Vector2, by: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = at; e.relative = by; e.button_mask = MOUSE_BUTTON_MASK_LEFT; root.push_input(e, true)
			var key := func(k: Key) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = true; root.push_input(e, true)
			var to := Vector3(2, 0, 1); var at := r.camera.unproject_position(to); click.call(at, true); click.call(at, false); print("click on the ground: orders ", m.orders)
			for q in 300: r.step(1.0 / 60)
			print("he is at ", m.man.at, " wanted ", to)
			var was := r.turn; click.call(at, true); move.call(at + Vector2(40, 0), Vector2(40, 0)); click.call(at + Vector2(40, 0), false); print("turned the view by ", r.turn - was, ", orders ", m.orders.size())
			key.call(KEY_9); print("tool ", r.tool, " is ", Sandbox.T.DRAG); r.look(1.0); at = r.camera.unproject_position(m.man.body.points[LivingBody.HEAD]); click.call(at, true); print("holds him by ", m.carried); move.call(at + Vector2(0, -90), Vector2(0, -90))
			for q in 90: r.step(1.0 / 60)
			print("held at height ", m.man.body.points[LivingBody.HEAD].y); click.call(at, false); print("let go: ", m.carried)
			key.call(KEY_SPACE); key.call(KEY_T); key.call(KEY_N); print("paused ", r.paused, " speed ", r.speed, " people ", r.men.size())
			(r._buttons["Remove"] as Button).pressed.emit(); print("people ", r.men.size())
		"crowd":
			for k in 8: r.spawn(Vector3(0, 0, 3))
			r.brawl = true
			for k in 10:
				for q in 300: r.step(1.0 / 60)
				_say(r, "crowd %d s" % (k * 5 + 5))
		"mix":
			# burning into the pool; arrows while running; an arrow and a lost leg; dragged away
			var m := r.men[0]; m.man.at = Vector3(9.5, 0, -2.5); r.heal(m); m = r.men[0]; m.fire.flames.light(m.man, 3, .7); m.order({ do = "swim" }); for k in 8: (func() -> void: for q in 120: r.step(1.0 / 60)).call(); print("burning, pool: ", m.thought(), " ", Array(m.fire.flames.burn).max(), " falls ", m.man.log_.falls)
			m = r.spawn(Vector3(-8, 0, 6)); m.order({ do = "go", at = Vector3(6, 0, 6), run = true })
			for k in 5:
				for q in 60: r.step(1.0 / 60)
				r.camera.position = m.hips() + Vector3(0, 1, 6); r.throw("arrow", m.man.body.points[[0, 9, 12, 4, 3][k]], m, 42)
				print("runs, arrow: ", m.thought(), " %.1f " % m.man.at.x, m.arrows.things.size(), " falls ", m.man.log_.falls)
			m.limbs.lose(m.man, "leg_l", LimbSense.MIDDLE, Vector3.RIGHT); for q in 900: r.step(1.0 / 60)
			print("leg off, arrows: ", m.thought(), " at ", m.man.at, " state ", m.man.state); m.carried = LivingBody.HAN_R
			for q in 400: m.carry_to = Vector3(m.man.at.x, 1.6, 0).lerp(Vector3(-5, 1.8, 0), q / 400.0); r.step(1.0 / 60)
			m.carried = -1; for q in 600: r.step(1.0 / 60)
			print("dragged: ", m.thought(), " ", m.hips())
	_say(r, "end"); quit()
func _say(r: Sandbox, w: String) -> void:
	print("%s: %s | %.1f ms" % [w, ", ".join(r.men.map(func(m: YardMan) -> String: return "%s (%.1f %.1f %.1f) %d" % [m.thought(), m.hips().x, m.hips().y, m.hips().z, m.man.log_.falls])), r._ms])
	for m in r.men: for p in m.man.body.points: if not p.is_finite() or p.length() > 60.0 or p.y < -4.0: print("BROKEN ", m.name, p); break
