extends "res://tests/look.gd"
## Every page of the menus and everything laid over the film: godot --path . -s tests/ui.gd -- <folder> [name,name…]


func run() -> void:
	await process_frame
	var m: Menu = game.menu; var c: Controls = game.controls; game.fx.set_process(false)
	game.start("title"); on(3.0); await shot("title"); m._show(m._makers); await shot("credits"); m._show(m._keys); await shot("keys")
	game.start("practice"); on(.5); m.open(); await shot("pause"); m._show(m._second); await shot("settings")
	m._show(m._picture); await shot("graphics"); m._show(m._film); await shot("film"); m.close()
	var H: Hero = game.hero; var F: Ronin = game.foe; H.health = 3.0; H.stamina = game.rules.data.stamina * .55
	F.position = game.world.slide(H.position + H.forward() * 2.6, Vector3.ZERO); F._think = 99; on(.8); H.stamina = game.rules.data.stamina * .55
	F._begin("over"); await _ring("ring", .7); await _ring("ring_gold", .22)
	F._begin("sweep" if "sweep" in game.rules.data.foe else "over"); await _ring("ring_broken", .5)
	c.say("Ume: They took her up by the cliff. She never stopped singing.", 9.0); on(.2); await shot("line")
	c._touch = true; c._move = 0; c._from = Vector2(330, 760); c.stick = Vector2(.5, .7); c._held[3] = "block"; on(.02); c.queue_redraw(); await shot("touch")
	c._touch = false; c.busy = true; c._skip = .4; c.queue_redraw(); await shot("skip")
	quit()


# Goes on until the ring is this wide
func _ring(n: String, wide: float) -> void:
	for k in 200:
		on(.0167); var r: float = game.rules.ring(game.foe.cut, game.foe.cutting())
		if r >= 0.0 and r <= wide: break
	game.controls.foe = game.foe; game.controls.queue_redraw(); await shot(n)
