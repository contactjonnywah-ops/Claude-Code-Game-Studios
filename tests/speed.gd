extends SceneTree
## How long a picture takes, on which setting and where. Needs a screen and nothing else running:
##   godot --path . --resolution 1920x1080 -s tests/speed.gd
##   LEVELS=low,medium,high   which settings        PLACES=field,wood   which of PLACES
##   OUT=folder               keeps a picture of each        TURN=1   turns the camera while it counts
##   SAME=12                  compares, from that many views, what is set out for him with all plants being there; and whether any dot glares
##   WITHOUT=1                also leaves out one part of the picture at a time     FX=1   tries the finer settings

## valley, where he stands, where he looks (radians)
const PLACES := { "field": [0, -46.0, 14.0, 0.0], "wood": [0, 46.0, 40.0, .8], "pines": [1, 20.0, -30.0, 0.0], "yard": [0, -46.0, -20.0, 3.1], "hill": [1, 30.0, 60.0, 3.4] }

var g: Node3D
var _yaw := 0.0


func _initialize() -> void:
	seed(5); g = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://test.json"; root.add_child(g); await process_frame
	g.start("practice"); await process_frame; g.controls.set_process(false); g.controls.dark = 0.0; g.controls.queue_redraw(); g.fx.set_process(false)
	Settings.values.vsync = false; Settings.values.limit = 0; Settings.values.scale = 100
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var env := func(n: String, other: String) -> String: return OS.get_environment(n) if OS.has_environment(n) else other
	if env.call("SAME", ""): await _same(int(env.call("SAME", ""))); quit(); return
	print(root.size, " ", RenderingServer.get_video_adapter_name()); var n := 0
	for p: String in env.call("PLACES", "field,wood,pines").split(","):
		for q: String in env.call("LEVELS", "low,medium,high").split(","):
			Settings.values.quality = q; await _stand(PLACES[p]); Settings.apply(root); g.world.quality(); g.world.look(g.camera.position, true)
			for k in 30: await process_frame
			await _say(p + " " + q)
			if env.call("OUT", ""): await _keep("%s/%s_%s.jpg" % [env.call("OUT", ""), p, q])
			if env.call("WITHOUT", ""): await _without()
			if env.call("FX", ""): await _finer()
			n += 1
	quit()


## From a few places all over both valleys: nobody must see that the rest is missing
func _same(n: int) -> void:
	Settings.values.quality = "medium"; Settings.apply(root); var worst := 0.0; root.scaling_3d_scale = 1.0; g.film.material.set_shader_parameter("raw", 1.0)
	for k in n:
		await _stand([k * 2 / n, randf_range(-60, 60), randf_range(-60, 60), randf() * TAU]); g.world.quality(); g.world.look(g.camera.position, true)
		for j in 60:
			g.world.look(g.camera.position)
			if j % 6 == 0: await process_frame
		Engine.time_scale = 0.0; var w: Valley = g.world; w.grove._finish()
		for j in 8: await process_frame
		w.grove._finish(); await RenderingServer.frame_post_draw; var a := root.get_texture().get_image(); var made: int = w.grove.kinds.reduce(func(s: int, q: Grove.Kind) -> int: return s + q.used(), 0)
		for q in w.grove.kinds: q.hid.fill(0); q.changed = true
		w.grove.height = Callable(); w.grove.look(g.camera.global_transform, [] as Array[Plane]); w.grove._finish(); var all: int = w.grove.kinds.reduce(func(s: int, q: Grove.Kind) -> int: return s + q.used(), 0)
		for j in 8: await process_frame
		await RenderingServer.frame_post_draw; var b := root.get_texture().get_image(); w.grove.height = w.height; Engine.time_scale = 1.0
		a.convert(Image.FORMAT_RGB8); b.convert(Image.FORMAT_RGB8); var d: Dictionary = a.compute_image_metrics(b, true); worst = maxf(worst, d.mean); print("S view %d: %d plants set out of %d around him; mean difference %.4f, largest %d" % [k, made, all, d.mean, d.max])
		if OS.has_environment("OUT") and d.mean > .05: a.save_jpg("%s/same_%d_a.jpg" % [OS.get_environment("OUT"), k]); b.save_jpg("%s/same_%d_b.jpg" % [OS.get_environment("OUT"), k])
	print("S worst mean difference of 255: %.4f" % worst)
	# one dot that is no number blinds the light meter of the film: seen from above, where there is most of everything, the picture must stay as bright as it was
	await _stand([0, 28.0, 15.0, 0.0]); var w: Valley = g.world; var at: Vector3 = g.hero.position; g.camera.position = at + Vector3(0, 78, .1); g.camera.look_at(at, Vector3(0, 0, -1)); w._air.fog_enabled = false; w._air.volumetric_fog_enabled = false; w.look(at + Vector3.UP * 3.0, true)
	var least := 255; var most := 0
	for k in 12:
		for j in 5: await process_frame
		await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(1, 1, Image.INTERPOLATE_LANCZOS); var l := int(im.get_pixel(0, 0).g * 255); least = mini(least, l); most = maxi(most, l)
	print("S from above: brightness %d to %d%s" % [least, most, "" if most - least < 6 else "  FAILED"])


func _stand(at: Array) -> void:
	if g.world.land != at[0]: g._land(at[0]); g.world.part(0, "Night", []); await process_frame; g.hero.visible = true
	g.hero.position = g.world.inside(Vector3(at[1], 0, at[2])); _yaw = at[3]; g.hero.yaw = _yaw; _aim(_yaw)
	RenderingServer.global_shader_parameter_set("walker", g.hero.position)


func _aim(y: float) -> void:
	var eye: Vector3 = g.hero.position + Vector3(0, 1.9, 0) - Vector3(sin(y), 0, cos(y)) * 4.0; eye.y = maxf(eye.y, g.world.height(eye.x, eye.z) + 1.0)
	g.camera.position = eye; g.camera.look_at(g.hero.position + Vector3.UP * 1.4)


func _say(what: String) -> void:
	var rid := root.get_viewport_rid(); var gpu := 0.0; var cpu := 0.0; var worst := 0.0; var n := 45; var turn := OS.has_environment("TURN"); var look := 0.0
	for k in 10: await process_frame
	var from := Time.get_ticks_usec(); var last := from
	for k in n:
		if turn: _aim(_yaw + k * .05)
		var t := Time.get_ticks_usec(); g.world.look(g.camera.position); look += (Time.get_ticks_usec() - t) / 1000.0
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid); cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0); last = Time.get_ticks_usec()
	var i := func(shadow: int, k: int) -> int: return RenderingServer.viewport_get_render_info(rid, shadow, k)
	print("C %-26s %5.1f ms (worst %5.1f)  card %5.1f  drawing %4.1f  setting out %4.2f  seen %7d in %3d  shadow %7d in %3d" % [what, (last - from) / 1000.0 / n, worst, gpu / n, cpu / n, look / n, i.call(0, 1), i.call(0, 2), i.call(1, 1), i.call(1, 2)])


func _keep(file: String) -> void:
	g.film.material.set_shader_parameter("raw", 1.0)
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_jpg(file, .93); g.film.material.set_shader_parameter("raw", 0.0)


## The same picture with and without something, in turns: a chip that grows warm slows both alike
func _differ(what: String, on: Callable, off: Callable) -> void:
	var rid := root.get_viewport_rid(); var t := [0.0, 0.0]
	for k in 6:
		var w := k % 2; (on if w else off).call()
		for j in 4: await process_frame
		for j in 10: await process_frame; t[w] += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 30.0
	off.call(); print("D %-30s %6.1f ms   (%5.1f, %5.1f)" % [what, t[1] - t[0], t[0], t[1]])


func _without() -> void:
	var w: Valley = g.world; var a: Environment = w._air; var nodes: Array = w.grove.kinds.reduce(func(all: Array, k: Grove.Kind) -> Array: return all + k.sets, []); var order := nodes.map(func(n: Node) -> int: return n.material_override.render_priority)
	if OS.has_environment("DOTS"):
		for z in [.75, .5]: await _differ("dots %.2f" % z, func() -> void: root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; root.scaling_3d_scale = z, func() -> void: root.scaling_3d_scale = 1.0)
	if OS.has_environment("EACH"):
		root.scaling_3d_scale = .5
		var some := {}
		for k: Grove.Kind in w.grove.kinds:
			for i in k.sets.size():
				if k.sets[i].visible:
					for q: String in ["grass " + str(i) if k.grass else "other " + str(i), k.name if not k.grass else "all grass"]: some.get_or_add(q, []).append(k.sets[i])
		for n: Node in w.get_children():
			if n is MeshInstance3D and n.visible and n.material_override is ShaderMaterial: some.get_or_add((n.material_override.shader.resource_path as String).get_file(), []).append(n)
		some["shadows of plants"] = w.grove.get_children().filter(func(n: GeometryInstance3D) -> bool: return n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		for q: String in some: await _differ("without " + q, func() -> void: some[q].map(func(n: Node) -> void: n.visible = false), func() -> void: some[q].map(func(n: Node) -> void: n.visible = true))
		await _differ("without shadows", func() -> void: w._moon.shadow_enabled = false, func() -> void: w._moon.shadow_enabled = true)
	if OS.has_environment("QUICK"): return
	await _differ("without moon shadow", func() -> void: w._moon.shadow_enabled = false, func() -> void: w._moon.shadow_enabled = true)
	for k: String in ["ssao_enabled", "volumetric_fog_enabled", "ssr_enabled", "ssil_enabled"]:
		if a.get(k): await _differ("without " + k, func() -> void: a.set(k, false), func() -> void: a.set(k, true))
	await _differ("without the film", func() -> void: g.film.visible = false, func() -> void: g.film.visible = true)
	await _differ("without plants", func() -> void: w.grove.visible = false, func() -> void: w.grove.visible = true)
	var still: Array[Node] = w.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)
	for shader: String in ["land", "thing", "water"]:
		var some: Array[Node] = still.filter(func(n: Node) -> bool: return n.visible and n.material_override is ShaderMaterial and (n.material_override.shader.resource_path as String).contains("/%s." % shader))
		await _differ("without " + shader, func() -> void: some.map(func(n: Node) -> void: n.visible = false), func() -> void: some.map(func(n: Node) -> void: n.visible = true))
	await _differ("without people", func() -> void: g.hero.visible = false, func() -> void: g.hero.visible = true)
	await _differ("without the world", func() -> void: g.visible = false, func() -> void: g.visible = true)


func _finer() -> void:
	var S := RenderingServer; var w: Valley = g.world; var l := Settings.level(); var was := func() -> void: Settings.apply(root); w.quality()
	var some := {
		"sky of one colour": [func() -> void: w._air.background_mode = Environment.BG_COLOR, func() -> void: w._air.background_mode = Environment.BG_SKY],
		"sky mirrored bit by bit": [func() -> void: w._air.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL, func() -> void: w._air.sky.process_mode = Sky.PROCESS_MODE_QUALITY],
		"splits not blended": [func() -> void: w._moon.directional_shadow_blend_splits = false, was],
		"2 splits": [func() -> void: w._moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, was],
		"shadow 4096": [func() -> void: S.directional_shadow_atlas_set_size(4096, true), was],
		"shadow 2048": [func() -> void: S.directional_shadow_atlas_set_size(2048, true), was],
		"soft low": [func() -> void: S.directional_soft_shadow_filter_set_quality(S.SHADOW_QUALITY_SOFT_LOW), was],
		"soft medium": [func() -> void: S.directional_soft_shadow_filter_set_quality(S.SHADOW_QUALITY_SOFT_MEDIUM), was],
		"no msaa": [func() -> void: root.msaa_3d = Viewport.MSAA_DISABLED, was],
		"fxaa": [func() -> void: root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA, was],
		"dots 0.8 fsr": [func() -> void: root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = .8, was],
		"dots 0.8 plain": [func() -> void: root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; root.scaling_3d_scale = .8, was],
		"mirror half": [func() -> void: S.environment_set_ssr_half_size(true), func() -> void: S.environment_set_ssr_half_size(false)],
		"mirror 32 steps": [func() -> void: w._air.ssr_max_steps = 32, was],
		"no mirror": [func() -> void: w._air.ssr_enabled = false, was],
		"no bounce": [func() -> void: w._air.ssil_enabled = false, was],
		"no corners": [func() -> void: w._air.ssao_enabled = false, was],
		"no mist": [func() -> void: w._air.volumetric_fog_enabled = false, was],
	}
	var only := OS.get_environment("FX")
	for q: String in some:
		if only == "1" or Array(only.split(",")).any(func(o: String) -> bool: return q.contains(o)): await _differ(q, some[q][0], some[q][1])
