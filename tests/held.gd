extends SceneTree
## Sets riders down wherever there is just room, facing anywhere. Fails when a horse stays stuck: godot --headless --path . -s tests/held.gd
func _initialize() -> void:
	seed(4); var g: Node3D = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://held.json"; root.add_child(g); await process_frame; g.start("practice"); await process_frame
	var w: Valley = g.world; var held := 0; var off := 0; var n := 0; g.hero.position = w.inside(Vector3(-29, 0, 25))
	for q in 60:
		var at := Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))
		if q == 0: at = Vector3(16.8, 0, 30.8)
		at = w.inside(at, .5)
		if w.kind(at.x, at.z) == Valley.Kind.WATER or w.wall(at.x, at.z) < .5: continue
		var f := g._man({ kind = "rider" }, at) as Rider; f.hidden = false; f.yaw = randf() * TAU; f.charge(0.0, 1.0); n += 1; f.threw.connect(func(h: Horse) -> void: h.queue_free())
		var way := 0.0; var still := 0.0; var worst := 0.0
		for k in 1200:
			var was := f.position; f.tick(1.0 / 60); g.hero.health = 5.0
			if not f.mounted: break
			still = still + 1.0 / 60 if was.distance_to(f.position) < .03 else 0.0; worst = maxf(worst, still)
		if worst > 3.0: held += 1; print("H held %.1f s at %s" % [worst, f.position])
		if not f.mounted: off += 1
		g._men.erase(f); f.queue_free()
	print("H %d riders, %d held for more than 3 s, %d got off" % [n, held, off]); quit(1 if held else 0)
