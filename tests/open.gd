extends SceneTree
## That the story goes on whichever way he walks, and that nothing begins before it should: godot --headless --path . -s tests/open.gd

var bad := 0
var g: Node3D


func _check(ok: bool, what: String) -> void:
	print("ok  " if ok else "FAILED ", what); bad += int(not ok)


func on(s: float) -> void:
	for k in int(s * 60): g.tick(1.0 / 60); g.fx._process(1.0 / 60); Engine.time_scale = 1.0


## He is suddenly there, and nobody has seen him come
func put(x: float, z: float) -> void:
	g.hero.position = g.world.inside(Vector3(x, 0, z)); g.hero._vel = Vector3.ZERO


## Until nothing is shown any more
func watched() -> void:
	for k in 40:
		if g.shots.is_empty(): return
		on(.5)


func _initialize() -> void:
	seed(5); g = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://open.json"; root.add_child(g); await process_frame
	g.fx.set_process(false); g.controls.set_process(false); g.start("new"); var H: Hero = g.hero; var parts: Array = g.story.parts
	# the farm
	var c: Array = g.story.cranes[0].at; var p: Node3D = g._paper[0]; var far := Vector2(H.position.x - c[0], H.position.z - c[1]).length(); var ahead := Vector2(sin(H.yaw), cos(H.yaw)).dot(Vector2(c[0] - H.position.x, c[1] - H.position.z) / far)
	_check(p.visible and far < 3.5 and ahead > .9, "the crane lies before him when he wakes (%.1f m)" % far)
	put(c[0], c[1]); on(.1); _check(0 in g.cranes and not g.shots.is_empty(), "he takes it, and that is shown"); watched()
	_check(g.here.has("takes") and H.get("bare") == true, "he has no sword yet"); var q: Array = g.here.goal
	put(q[0], q[1]); on(.1); _check(H.state == "take", "at the sword he pulls it out of the wood"); watched(); on(1.0); _check(H.get("bare") == false and g.at_part == 1, "and has it")
	q = g.here.goal; put(q[0], q[1]); on(.1); _check(H.state == "take", "and so the kite"); watched(); on(1.0); _check(H.has_kite and g.at_part == 2, "which he has then")
	# the camp of the two watchmen stands on the ground
	for f: Dictionary in g.world._fires: if Vector2(f.at.x - 42.0, f.at.z - 25.0).length() < 6.0: _check(g.world.slope(f.at.x, f.at.z).length() < .3, "the small camp stands on level ground (%.2f)" % g.world.slope(f.at.x, f.at.z).length())
	# past them without a fight, and past every corner up to the bridge
	put(20.0, 30.0); on(4.0); _check(g.at_part >= 3, "who goes past the watchmen is not held up (part %d)" % g.at_part)
	put(-5.0, 31.0); on(4.0); _check(g.here.id == "river", "the man at the bridge waits for whoever comes, by whatever way (%s)" % g.here.id)
	_check(g._men.filter(func(f: Ronin) -> bool: return f.alive() and f.get_meta("part", -1) == g.at_part).size() == 1, "he waits alone")
	for k in range(3, 8): if k != 6: _check(not parts[k].has("men") and not parts[k].has("more"), "nobody in the village or behind the bridge: %s" % parts[k].id)
	# the men by the fire are still alive, and the story does not wait for them
	var alone: Ronin = null
	for f: Ronin in g._men: if f.named and f.alive(): alone = f
	if alone: put(-20.0, 24.0); alone.health = 0.0; alone.state = "dead"; alone.fell.emit(); on(3.0)
	_check(g.here.id == "stray", "one fight won is enough to go on (%s)" % g.here.id); on(2.0); _check(g.alert().is_empty(), "and nobody comes after it")
	# the grass
	g.enter(8, false); var men: Array = g._men.filter(func(f: Ronin) -> bool: return f.hidden); _check(men.size() == 4, "four lie in the grass")
	var loud: Ronin = g._man({}, H.position + Vector3(4, 0, 0)); loud.state = "stalk"; on(1.0); _check(men.all(func(f: Ronin) -> bool: return f.state == "wait"), "a fight somewhere else does not call them"); loud.health = 0.0; loud.state = "dead"; loud.queue_free(); g._men.erase(loud)
	put(-45.0, 21.0); on(.5); _check(men.all(func(f: Ronin) -> bool: return f.state == "wait"), "nor does he when he only comes near")
	put(-45.0, 14.5); on(.2); _check(men.all(func(f: Ronin) -> bool: return f.state != "wait" and f.visible), "in their midst they all get up"); _check(not g.shots.is_empty(), "and that is shown"); watched(); _check(H.health == H.most, "nobody strikes before he can answer")
	# in the second land men he has slipped past do not hold up the story either
	g.enter(16, false); put(28.0, 44.0); on(3.0); _check(g.at_part == 17, "past the men in the wood"); g.enter(18, true)
	for f: Ronin in g._men: if f.alive() and f.get_meta("part", -1) == 18: f.health = 0.0; f.state = "dead"
	g._more.clear(); on(3.0); _check(g.at_part == 19, "and the fight in the village ends although they live (part %d)" % g.at_part)
	Save.forget(); quit(mini(bad, 1))
