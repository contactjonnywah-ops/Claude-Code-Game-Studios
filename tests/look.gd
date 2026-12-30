extends SceneTree
## Plays a short scene by itself and keeps pictures: godot --path . -s tests/look.gd -- <folder> [name,name…]

var game: Node3D
var out := ""
var only: PackedStringArray


func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; only = a[1].split(",") if a.size() > 1 else PackedStringArray()
	seed(4); RenderingServer.render_loop_enabled = false
	game = load("res://src/farm/farm_fight.tscn").instantiate(); game.manual = true; root.add_child(game)
	run.call_deferred()


func on(n: float) -> void:
	for k in int(n * 60): game.tick(1.0 / 60); game.fx._process(1.0 / 60); Engine.time_scale = 1.0


func shot(n: String) -> void:
	if only.size() and not n in only and not ("men" in only and "_" in n): return
	game.world.look(game.camera.position, true); game.controls.dark = 0.0
	RenderingServer.render_loop_enabled = true
	for k in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n]); RenderingServer.render_loop_enabled = false; print(n, " ", game.hero.state, " ", game.foe.state)


func run() -> void:
	await process_frame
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
