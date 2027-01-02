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
	g.enter(2, false); var f: Ronin = g._men[0]; f.health = 4.0; beside(f, -f.forward() * 1.6); H.low = true; on(.1); g._cut(); _check(f.alive(), "he falls when the blade gets there, not before"); on(3.0); _check(not f.alive() and g._men[1].state == "wait", "from behind it is quiet: the other one hears nothing")
	# the stand-off
	for late: bool in [false, true]:
		g.enter(5, false); g._post({ at = [H.position.x - 2.0, H.position.z] }); f = g._men[0]; for o: Ronin in g._men: o.near = 2.0
		beside(f, f.forward() * 4.0); c._down = .3; on(.05); _check(not g._duel.is_empty(), "with the sword held they face each other")
		var full := f.health; on(1.0 + 3.0 * g.rules.data.drum_gap - (.05 if not late else .7)); c._down = -1.0; g._let_loose(); on(.6)
		if late: _check(f.health == full and f.state != "face", "let go too early, he comes instead")
		else: _check(not f.alive(), "let go on the fourth beat, one cut is enough")
	# his death, and once more from the start of the part
	g.enter(13, false); for o: Ronin in g._men: o.wake()
	g._men[0].health = 0.0; H.health = 1.0; g._men[1].position = H.position + H.forward() * 1.5; 
	for o: Ronin in g._men: o.state = "wait"; o.near = 0.0; o.away = false # awake enough not to be taken from behind
	H.low = false; H.health = 5.0; H.struck(g._men[1], "over"); _check(H.body != null and H.state == "hurt", "a blow goes through his body"); on(.6); _check(H.state == "ground" and H.body != null, "he holds the wound when he is told nothing")
	H.cut(); on(.3); _check(H.body == null and H.state == "attack", "and a cut comes before the pain")
	on(1.5); H.health = 1.0; g._men[1].position = H.position + H.forward() * 1.5; H.struck(g._men[1], "over"); _check(H.state == "dead", "he can fall"); on(3.4); _check(H.body.points[LivingBody.HIP_L].y - H.position.y < .45 and H.body.points[LivingBody.HEAD].y - H.position.y < .6, "and lies on the ground"); on(.9)
	_check(H.health == H.most and H.body == null and H.hat == null, "he stands again, whole and with his hat on"); _check(g._men.size() == g.here.men.size() and g._men.all(func(o: Ronin) -> bool: return o.alive()), "and everybody of that part with him, without the dead of before")
	# the black bars of the film
	var bars := func() -> float: return g.film.material.get_shader_parameter("bars")
	g.enter(4, false); g.shots = []; for o: Ronin in g._men: o.state = "wait"; o.position = H.position + Vector3(40, 0, 0)
	on(1.5); _check(bars.call() == 0.0, "no bars while he only walks"); var had: String = Settings.values.bars; Settings.values.bars = "always"; g._frame(1.0); _check(bars.call() > 0.05, "set to always, the bars stay while he walks"); Settings.values.bars = "off"; g._kill.on = true; g._frame(1.0); _check(bars.call() == 0.0, "set to off, there are none even for the last blow"); g._kill.on = false; Settings.values.bars = had; g._frame(0.0); g._kill.on = true; g._frame(1.0); _check(is_equal_approx(bars.call(), g.rules.data.film.bars), "bars for a killing blow"); g._kill.on = false
	g._frame(1.0); _check(bars.call() == 0.0, "and out again"); g.enter(27, false); on(1.0); _check(bars.call() > .09, "bars in a scene")
	# bamboo
	g.enter(0, false); var stem: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/valley0/bamboo.json"))[0]; _check(g.world.wall(stem[0], stem[2]) < .35, "nobody walks through bamboo")
	# a blade goes through bamboo and cloth, and all is whole again when the part begins anew
	var foot := Vector3(stem[0], g.world.height(stem[0], stem[2]), stem[2]); var swing := func(x: float) -> PackedVector3Array: return PackedVector3Array([foot + Vector3(x, 1.2, -.9), foot + Vector3(x, 1.2, .5)])
	_check(g.world.cut(swing.call(-.4), swing.call(-.35)).is_empty(), "a blade that stops short cuts nothing"); var through: Array = g.world.cut(swing.call(-.4), swing.call(.4)); _check(through.size() > 0 and through[0].what == "bamboo", "a blade cuts bamboo")
	g.world._process(.05); for k in 60: g.world._process(.05)
	_check(g.world._falling[0].still and g.world.cut(swing.call(-.4), swing.call(.4)).size() < through.size(), "the top comes down, and a stump is not cut twice")
	g.enter(13, false); _check(g.world._curtains.size() == 4 and g.world._falling.is_empty(), "the camp has curtains, and the bamboo stands again")
	var cloth: Curtain = g.world._curtains[0]; var whole := cloth.left(); var mid := cloth.global_transform * Vector3(2, 1.2, 0); var n := cloth.global_basis.z
	cloth.tear(PackedVector3Array([mid - Vector3(0, .5, 0) - n, mid + Vector3(0, .5, 0) - n]), PackedVector3Array([mid - Vector3(0, .5, 0) + n, mid + Vector3(0, .5, 0) + n])); _check(cloth.left() < whole and cloth.left() > whole / 2, "a blade opens the cloth")
	g.enter(16, false); _check(g.world._curtains.is_empty(), "no curtains outside the camp")
	# in chapter 1 the horses of the riders run off, and he cannot get on
	g.enter(11, false); var nobody: Array[Ronin] = []; g._ambush(0.0, nobody)
	var riders: Array = g._men.filter(func(o: Ronin) -> bool: return o.kind == "rider" and o.mounted); _check(riders.size() > 0, "riders come")
	if riders: riders[0]._unseat(1.0); var loose: Horse = g._horses[-1]; loose._t = 3.0; H.position = loose.position; g._jump(); _check(H.horse == null, "their horses are not for him yet")
	# chapter 2: a horse that has lost its rider: up, over a man, a cut, and down again
	g.enter(6, false); g._rode = true; for o: Ronin in g._men: o.position = H.position + Vector3(60, 0, 0); o.state = "wait"; o.near = 0.0
	var h := Horse.new(); g.add_child(h); h.position = H.position + Vector3(1, 0, 0); h.rotation.y = H.yaw; g._horses.append(h); g._jump(); _check(H.state == "air", "a horse that still runs lets nobody up"); on(1.5); h.position = H.position + Vector3(1, 0, 0); h._t = 3.0; h.speed = 0.0; g._jump(); _check(H.horse == h and H.state == "ride", "beside one that stands he gets on")
	c.stick = Vector2(0, 1); var start := H.position; on(1.5); _check(H.position.distance_to(start) > 6.0 and H._vel.length() > 6.0, "and it carries him")
	f = g._man({ kind = "spear" }, H.position + H.forward() * 4.0); f.state = "stalk"; f.position = H.position + H.forward() * 3.0; on(.6); _check(not f.alive(), "whoever stands in front goes under")
	f = g._man({}, H.position); f.state = "stalk"; f.position = H.position + Vector3(-H.forward().z, 0, H.forward().x) * 1.6 + H.forward() * 2.0; H.cut(); on(.4); _check(f.health < g.rules.data.foe_health, "from the saddle he cuts beside him"); on(.3)
	H.hurt(1.0, Vector3.RIGHT); _check(H.horse == null and H.state == "hurt" and h.get_parent() == g, "a cut that lands throws him"); c.stick = Vector2.ZERO
	# powder
	g.enter(13, false); _check(g._kegs.size() == 6, "powder in the camp"); var k: Keg = g._kegs[0]; for o: Ronin in g._men: o.position = H.position + Vector3(0, 0, 40)
	for kind: String in g.rules.data.kinds: if kind != "raizo" and kind != "rider": f = g._man({ kind = kind }, k.position); f.position = k.position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 1.6; f.state = "stalk"
	var before: int = g._men.filter(func(o: Ronin) -> bool: return o.alive()).size(); H.position = g.world.inside(k.position + Vector3(0, 0, 9)); k.light(.05, g.fx); on(.2)
	_check(k not in g._kegs and g._men.filter(func(o: Ronin) -> bool: return o.alive()).size() <= before - 5, "a keg throws whoever stands round it"); on(2.5)
	_check(g._men.all(func(o: Ronin) -> bool: return o.position.is_finite() and absf(o.position.x) < 90.0), "and they come down somewhere"); _check(g._embers.size() > 0, "the grass burns on")
	g.enter(13, false); k = g._kegs[0]; for o: Ronin in g._men: o.position = H.position + Vector3(0, 0, 40)
	H.position = k.position + Vector3(0, 0, -.9); H.yaw = 0.0; g.look.x = 0.0; var stood := k.position; H.cut(); _check(H.move == "kick", "at his feet he kicks it"); on(.6); _check(not is_instance_valid(k) or k.position.distance_to(stood) > 1.0 and k.fuse > 0.0, "it rolls, and it is lit")
	# rocks from above
	g.enter(9, false); H.position = g.world.inside(Vector3(-52.4, 0, -15.6)); H.yaw = PI; g.look.x = PI; c.stick = Vector2(0, 1); var most := 0
	for i in 20: on(.2); H.stamina = 100.0; H.health = 5.0; most = maxi(most, g._rocks.size())
	c.stick = Vector2.ZERO; _check(most > 0, "rocks come down while he climbs"); H.position.y = g.world.height(H.position.x, H.position.z); var stone := Boulder.new(Boulder.way(g.world, H.position, 0.0)); H.state = "climb"; H.health = 5.0
	for i in 240: stone.tick(1.0 / 60, H, g.world, g.fx, g.rules.data.boulder)
	_check(H.health == 4.0, "and one that meets him costs him a stroke, once"); stone.free()
	g.enter(9, false); H.position = g.world.inside(Vector3(-50, 0, -15.6)); H.yaw = PI; g.look.x = PI; c.stick = Vector2(0, 1); on(1.2)
	if H.state == "climb":
		H.stamina = 100.0; var left := H.position; c.stick = Vector2(1, 0); g._jump(); on(.34); _check(absf(H.position.x - left.x) > 1.0, "a leap to the side takes him out of the way (%.2f m)" % absf(H.position.x - left.x))
	else: _check(false, "he climbs there")
	c.stick = Vector2.ZERO
	# shrine
	var q: Array = g.story.shrines[0].at; g.enter(7, false); H.position = g.world.inside(Vector3(q[0], 0, q[1])); on(.1); _check(H.most == 6.0, "a prayer makes him stronger")
	# water, and the kite
	g.enter(6, false); H.safe = H.position; H.drowned.emit(); on(1.5); _check(H.state == "ground" and H.health == H.most - 1.0 and H.visible, "the river gives him back, a little weaker")
	g.enter(12, false); H.position = g.world.inside(Vector3(7.67, 0, -25.33)); var y := H.position.y; H.jump(); on(.4); H.jump(); _check(H.state == "glide", "a second jump opens the kite")
	g.look.x = 0.2; c.stick = Vector2(0, 1); on(2.0); _check(H.state != "glide" or y - H.position.y < 4.0, "and it carries him"); c.stick = Vector2.ZERO
	# pictures can be skipped only by holding
	g.enter(27, false); _check(not g.shots.is_empty(), "the end is shown"); c._held[1] = "skip"; on(.3); _check(not g.shots.is_empty(), "a touch does not skip it"); on(.6); _check(g._title, "holding does")
	Save.forget(); quit(mini(bad, 1))
