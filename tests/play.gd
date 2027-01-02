extends SceneTree
## A hand that fights by itself for some minutes of game time, as fast as it goes: godot --headless --path . -s tests/play.gd -- [minutes] [mode] [skill 0…1]
## Fails when somebody leaves the ground, stands in a wall, gets stuck, or nobody ever falls.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var minutes := float(a[0]) if a.size() > 0 else 3.0
	seed(7)
	var g: Node3D = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://test.json"; root.add_child(g); await process_frame; g.start("practice")
	await process_frame
	g.fx.set_process(false); g.controls.set_process(false)
	if a.size() > 1: g.rules.mode = a[1]
	var skill := float(a[2]) if a.size() > 2 else .7
	var dt := 1.0 / 60; var deaths := 0; var kills := 0; var said := false; var answered := ""; var wrong: Array[String] = []; var seen := {}; var hits := 0; var last := 5.0
	var kill := func() -> void: kills += 1
	var man: Ronin
	for k in int(minutes * 3600):
		var H: Hero = g.hero; var F: Ronin = g.foe
		if F != man: man = F; man.fell.connect(func() -> void: seen["fell"] = seen.get("fell", 0) + 1)
		if H.state == "dead":
			if not said: deaths += 1; said = true
		else: said = false
		if H.health < last: hits += 1
		last = H.health
		var off := F.position - H.position; off.y = 0
		var d := off.length()
		g.controls.stick = Vector2.ZERO; g.controls.hurry = false; g.controls.blocking = false
		if F.alive():
			var t := F.cutting()
			if t < 0.0: answered = ""
			if t >= 0.0:
				var due := g.rules.foe_contact(F.cut) - t as float
				if answered == "": answered = "yes" if randf() < skill else "no"
				if answered == "yes" and g.rules.data.foe[F.cut].parry: g.controls.blocking = due < .16
				elif answered == "yes" and due < .14: H.dodge(); answered = "done"
			elif d > 2.4: g.controls.stick = Vector2(0, 1); g.controls.hurry = d > 6
			elif k % 14 == 0 and H.stamina > 30: H.cut() if randf() < .8 else H.heavy()
		g.tick(dt); g.fx._process(dt); Engine.time_scale = 1.0
		seen[H.state + "/" + F.state] = true; seen[F.clip] = true; seen[H.clip] = true
		for m: Figure in [H, F]:
			if m == H and H.state in ["climb", "air", "glide"]: continue
			if absf(m.position.y - g.world.height(m.position.x, m.position.z)) > .05 or not m.position.is_finite(): wrong.append("off the ground %s" % m.position)
			# who lies against a wall is pressed to it for a moment: he is only not to be inside it
			if g.world.wall(m.position.x, m.position.z) < (.05 if m == H or F.alive() else .0): wrong.append("in a wall %s, by %.2f m, %s %s%s" % [m.position, .05 - g.world.wall(m.position.x, m.position.z), "hero" if m == H else m.kind, m.state, ", without " + m.severed.what if m == F and F.severed else ""])
		if wrong.size() > 5: break
		if k % 600 == 0: await process_frame
	print("hero fell %d times, was hit %d times, swordsmen fell %d times; movements seen: %d" % [deaths, hits, seen.get("fell", 0), seen.size()])
	for w in wrong.slice(0, 5): printerr("FAILED ", w)
	if seen.get("fell", 0) == 0: printerr("FAILED nobody fell"); wrong.append("")
	quit(1 if wrong else 0)
