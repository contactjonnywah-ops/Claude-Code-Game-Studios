extends "res://tests/speed.gd"
## powder among four men. OUT=folder N=pictures(30 a second) WHO=a,b,c,d FAR=metres,… AIM=which man the camera looks at (-1: all) SEED
func _initialize() -> void:
	var out := OS.get_environment("OUT"); var n := int(OS.get_environment("N")) if OS.has_environment("N") else 75
	seed(5); g = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://boom.json"; root.add_child(g); await process_frame
	g.start("practice"); await process_frame; g.controls.set_process(false); g.controls.dark = 0.0; g.fx.set_process(false); g.world.quality(); var H: Hero = g.hero; var w: Valley = g.world
	for m in g._men: m.queue_free()
	g._men.clear(); g.foe = null; g._wait = 999.0
	var best := 9.0; var at := H.position
	for x in range(-60, 60, 3): for z in range(-60, 60, 3):
		var y: float = w.height(x, z); var bad := 0.0
		for q_ in 12: var q := Vector3(x, 0, z) + Vector3(sin(q_ * .524), 0, cos(q_ * .524)) * (4.5 if q_ % 2 else 2.2); bad += absf(w.height(q.x, q.z) - y) + maxf(0.0, 1.0 - w.wall(q.x, q.z)) * 3.0
		if w.wall(x, z) > 1.5 and bad < best: best = bad; at = Vector3(x, y, z)
	if not OS.has_environment("LAST"): var far_: Ronin = g._man({ kind = "ronin" }, at + Vector3(0, 0, -14)); far_.state = "stalk"; far_._think = 99.0; far_.visible = false
	H.position = at + Vector3(0, 0, -9); H.visible = false
	var who := (OS.get_environment("WHO") if OS.has_environment("WHO") else "ronin,spear,brute,ronin").split(","); var far := (OS.get_environment("FAR") if OS.has_environment("FAR") else "0.9,1.5,2.2,3.1").split(","); var men: Array[Ronin] = []; var turn := float(OS.get_environment("TURN")) if OS.has_environment("TURN") else 0.0
	for k in who.size():
		var a := k * TAU / who.size() + .5 + turn; var p := at + Vector3(sin(a), 0, cos(a)) * float(far[k]); var f: Ronin = g._man({ kind = who[k] }, p); f.position = w.inside(p, .3); f.yaw = a + PI + k * 1.3; f.state = "stalk"; f._think = 99.0; f.wake(false); men.append(f); f.health = 4
	var keg: Keg = load("res://src/world/keg.gd").new(); keg.position = at; g.add_child(keg); g._kegs.append(keg)
	var aim := int(OS.get_environment("AIM")) if OS.has_environment("AIM") else -1; var eye := Vector3(1.0, 2.4, 7.2)
	for k in n:
		for j in 2:
			if k == 4 and j == 0: g._blast(keg)
			H.position = at + Vector3(0, 0, -9); g.tick(1.0 / 60); g.fx._process(1.0 / 60); g.controls.queue_redraw()
		if k == 6: for f in men: print("M %s alive %s severed %s speed %s" % [f.kind, f.alive(), f.severed.what if f.severed else "-", f.body.going().snapped(Vector3.ONE * .1) if f.body else "-"])
		if out:
			var to := at + Vector3(0, .7, 0)
			if aim >= 0: var b := men[aim]; to = b.body.parts[1].origin if b.body else b.position + Vector3.UP; g.camera.position = to + Vector3(1.0, 1.0, 2.6)
			else: g.camera.position = at + eye
			g.camera.look_at(to); w.look(g.camera.position, true); g.film.material.set_shader_parameter("raw", 1.0); g.film.material.set_shader_parameter("bars", 0.0)
			await process_frame; await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_jpg("%s/%04d.jpg" % [out, k], .92)
	quit()
