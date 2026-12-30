extends SceneTree
## What the story promises, played in its own world: godot --headless --path . -s tests/story.gd

var bad := 0
var g: Node3D


func _check(ok: bool, what: String) -> void:
	print("ok  " if ok else "FAILED ", what); bad += int(not ok)


func on(s: float) -> void:
	for k in int(s * 60): g.tick(1.0 / 60); g.fx._process(1.0 / 60); Engine.time_scale = 1.0


func beside(f: Ronin, d: Vector3) -> void:
	g.hero.position = g.world.inside(f.position + d); g.hero.yaw = atan2(-d.x, -d.z); g.look.x = g.hero.yaw


func _initialize() -> void:
	seed(5); g = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://story.json"; root.add_child(g); await process_frame
	g.fx.set_process(false); g.controls.set_process(false); g.start("new"); var H: Hero = g.hero; var c: Controls = g.controls
	# the first crane, and that it is kept
	_check(H.kneeling and g._men.is_empty(), "he wakes kneeling, and nobody is there")
	H.position = g.world.inside(Vector3(g.story.cranes[0].at[0], 0, g.story.cranes[0].at[1])); on(.1); _check(0 in g.cranes and Save.read().cranes == [0], "walking up to the crane takes it, and it is kept")
	# from behind
	g.enter(2, false); var f: Ronin = g._men[0]; f.health = 4.0; beside(f, -f.forward() * 1.6); H.low = true; on(.1); g._cut(); _check(not f.alive() and g._men[1].state == "wait", "from behind it is quiet: the other one hears nothing")
	# the stand-off
	for late: bool in [false, true]:
		g.enter(3, false); f = g._men[0]; for o: Ronin in g._men: o.near = 2.0
		beside(f, f.forward() * 4.0); c._down = .3; on(.05); _check(not g._duel.is_empty(), "with the sword held they face each other")
		var full := f.health; on(1.0 + 3.0 * g.rules.data.drum_gap - (.05 if not late else .7)); c._down = -1.0; g._let_loose(); on(.6)
		if late: _check(f.health == full and f.state != "face", "let go too early, he comes instead")
		else: _check(not f.alive(), "let go on the fourth beat, one cut is enough")
	# his death, and once more from the start of the part
	g.enter(13, false); for o: Ronin in g._men: o.wake()
	g._men[0].health = 0.0; H.health = 1.0; g._men[1].position = H.position + H.forward() * 1.5; H.struck(g._men[1], "over"); _check(H.state == "dead", "he can fall"); on(4.3)
	_check(H.health == H.most, "he stands again"); _check(g._men.size() == g.here.men.size() and g._men.all(func(o: Ronin) -> bool: return o.alive()), "and everybody of that part with him, without the dead of before")
	# shrine
	var q: Array = g.story.shrines[0].at; g.enter(7, false); H.position = g.world.inside(Vector3(q[0], 0, q[1])); on(.1); _check(H.most == 6.0, "a prayer makes him stronger")
	# water, and the kite
	g.enter(6, false); H.safe = H.position; H.drowned.emit(); on(1.5); _check(H.state == "ground" and H.health == H.most - 1.0 and H.visible, "the river gives him back, a little weaker")
	g.enter(12, false); H.position = g.world.inside(Vector3(7.67, 0, -25.33)); var y := H.position.y; H.jump(); on(.4); H.jump(); _check(H.state == "glide", "a second jump opens the kite")
	g.look.x = 0.2; c.stick = Vector2(0, 1); on(2.0); _check(H.state != "glide" or y - H.position.y < 4.0, "and it carries him"); c.stick = Vector2.ZERO
	# pictures can be skipped only by holding
	g.enter(27, false); _check(not g.shots.is_empty(), "the end is shown"); c._held[1] = "skip"; on(.3); _check(not g.shots.is_empty(), "a touch does not skip it"); on(.6); _check(g._title, "holding does")
	Save.forget(); quit(mini(bad, 1))
