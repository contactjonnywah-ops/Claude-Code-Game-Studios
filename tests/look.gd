extends SceneTree
## Plays a short scene by itself and keeps pictures: godot --path . -s tests/look.gd -- <folder> [name,name…]

var game: Node3D
var out := ""
var only: PackedStringArray


func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; only = a[1].split(",") if a.size() > 1 else PackedStringArray()
	seed(4); RenderingServer.render_loop_enabled = false
	game = load("res://src/story/chapter.tscn").instantiate(); game.manual = true; Save.path = "user://test.json"; root.add_child(game)
	run.call_deferred()


func on(n: float) -> void:
	for k in int(n * 60): game.tick(1.0 / 60); game.fx._process(1.0 / 60); Engine.time_scale = 1.0


func shot(n: String) -> void:
	if only.size() and not n in only and not ("men" in only and "_" in n): return
	game.world.look(game.camera.position, true); game.controls.dark = 0.0
	# a saved picture has not been through the screen: without this it comes out far too dark
	game.film.material.set_shader_parameter("raw", 1.0)
	if OS.has_environment("KEY"): game.film.material.set_shader_parameter("key", float(OS.get_environment("KEY")))
	RenderingServer.render_loop_enabled = true
	for k in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n]); RenderingServer.render_loop_enabled = false; print(n, " ", game.hero.state, " ", game.foe.state if game.foe else "-")


## pNN: what he sees where a part begins; pNNm: its first man; pNNg: its end
func parts() -> void:
	game.fx.set_process(false); game.start("new")
	for n in only:
		if n.begins_with("at_"):   # at_part_x_z_yaw
			var q := n.split("_"); game.enter(int(q[1]), false); game.shots = []; game.hero.position = game.world.inside(Vector3(float(q[2]), 0, float(q[3]))); game.hero.yaw = float(q[4]); game.look = Vector2(float(q[4]), .25); game._at = game.hero.position + Vector3(0, 1.45, 0); on(.2); await shot(n); continue
		var k := int(n.substr(1, 2)); game.enter(k, false); game.shots = []
		if n.ends_with("m"):
			var f: Ronin = game._men[0]; f.hidden = false; f.visible = true; var to: Vector3 = f.position - game.hero.position; to.y = 0; game.hero.position = game.world.inside(f.position - to.normalized() * 3.4); game.look = Vector2(atan2(to.x, to.z), .1)
		if n.ends_with("g"):
			var g: Array = game.goal(); var at := Vector3(g[0], 0, g[1]); var to: Vector3 = at - game.hero.position; to.y = 0; game.hero.position = game.world.inside(at - to.normalized() * 5.0); game.hero.yaw = atan2(to.x, to.z); game.look = Vector2(game.hero.yaw, .1)
		game._at = game.hero.position + Vector3(0, 1.45, 0)
		on(.4); await shot(n)


## What moves differently: on the rock, under the kite, bent down, the stand-off, and the last pictures
func extra() -> void:
	only = PackedStringArray(); game.fx.set_process(false); game.start("new"); var H: Hero = game.hero; var c: Controls = game.controls
	game.enter(9, false); H.position = game.world.inside(Vector3(-52.4, 0, -15.6)); H.yaw = PI; game.look = Vector2(PI, .1); c.stick = Vector2(0, 1); on(2.6); await shot("climb")
	c.stick = Vector2.ZERO; game.enter(12, false); H.position = game.world.inside(Vector3(7.67, 0, -25.33)); game.look = Vector2(.2, .15); H.yaw = .2; H.jump(); on(.4); H.jump(); c.stick = Vector2(0, 1); on(1.6); await shot("glide"); c.stick = Vector2.ZERO
	game.enter(16, false); H.sneak(); c.stick = Vector2(0, 1); on(1.2); await shot("sneak"); c.stick = Vector2.ZERO
	game.enter(3, false); var f: Ronin = game._men[0]; for o: Ronin in game._men: o.near = 2.0
	H.position = game.world.inside(f.position + f.forward() * 4.0); game.look.x = f.yaw + PI; c._down = .3; on(1.4); await shot("face"); on(3.31); game._let_loose(); on(.32); await shot("drawn")
	game.enter(27, false); c.dark = 0.0; on(6.0); await shot("last"); game.start("title"); game.menu._show(game.menu._makers); on(.1); await shot("credits"); game.menu._show(game.menu._keys); on(.1); await shot("keys"); game.start("practice"); game.menu.open(); await shot("pause")


func run() -> void:
	await process_frame
	if only.size() and (only[0].begins_with("p") or only[0].begins_with("at_")): await parts(); quit(); return
	if "extra" in only: await extra(); quit(); return
	if "title" in only: game.menu.show(); on(3.0); await shot("title"); quit(); return
	game.start("practice")
	game.fx.set_process(false); game.controls.dark = 0.0
	var H: Hero = game.hero; var F: Ronin = game.foe
	on(.5); await shot("farm")
	game.controls.stick = Vector2(0, 1); on(.5); await shot("run"); game.controls.stick = Vector2.ZERO
	F.position = game.world.slide(H.position + H.forward() * 2.6, Vector3.ZERO); F._think = 99; on(.8); await shot("stand")
	F._begin("over"); on(.60); await shot("ring")
	on(.24); game.controls.blocking = true; on(.17); await shot("parry"); game.controls.blocking = false
	on(.34); H.cut(); on(.20); await shot("cut")
	on(.5); await shot("falls"); on(3.0); await shot("dead")
	if only.is_empty() or "men" in only:
		game.controls.visible = false; game._come(4.0); F = game.foe
		for q: Array in [["hero_near", H, 1.7, 1.2, 1.5], ["hero_back", H, 1.9, -2.6, 1.5], ["ronin_near", F, 1.8, .5, 1.3], ["ronin_top", F, 1.3, .3, 1.7]]:
			var m: Figure = q[1]; var a: float = m.yaw + q[3]
			game.camera.position = m.position + Vector3(sin(a) * q[2], q[4], cos(a) * q[2]); game.camera.look_at(m.position + Vector3(0, q[4] - .25, 0)); await shot(q[0])
	quit()
