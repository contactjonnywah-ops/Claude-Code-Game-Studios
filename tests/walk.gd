extends SceneTree
## A hand that plays the story: finds its way, climbs, flies, fights and prays. godot --headless --path . -s tests/walk.gd -- <first part> <last part> [mode] [skill 0…1]
## Every part is begun where the one before ended. Fails when a part does not end, or somebody stands where nobody can.

const CELLS := 340
var g: Node3D
var way := AStarGrid2D.new()
var land := -1
var path: PackedVector2Array
var bad := 0
var shots := 0
var had := 0


func cell(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int(floorf(x * 2.0 + CELLS / 2.0)), 0, CELLS - 1), clampi(int(floorf(z * 2.0 + CELLS / 2.0)), 0, CELLS - 1))


func at(c: Vector2) -> Vector2:
	return (c - Vector2.ONE * (CELLS / 2.0 - .5)) / 2.0


func survey() -> void:
	land = g.world.land; way.region = Rect2i(0, 0, CELLS, CELLS); way.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; way.update()
	for i in CELLS:
		for j in CELLS:
			var p := at(Vector2(i, j)); var k: int = g.world.kind(p.x, p.y); var r: float = g.world.wall(p.x, p.y)
			if k == Valley.Kind.THING or k == Valley.Kind.WATER or absf(p.x) > 82 or absf(p.y) > 82 or k == Valley.Kind.FREE and r < .12: way.set_point_solid(Vector2i(i, j))
			else: way.set_point_weight_scale(Vector2i(i, j), 12.0 if k == Valley.Kind.ROCK else 1.0 + 6.0 * maxf(0.0, 1.0 - r))


func route(to: Array) -> void:
	var a := cell(g.hero.position.x, g.hero.position.z); var b := cell(to[0], to[1]); path.clear()
	for c: Vector2i in [a, b]:
		if way.is_point_solid(c): way.set_point_solid(c, false)
	for c in way.get_id_path(a, b, true): path.append(at(c))


func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var first := int(a[0]) if a.size() > 0 else 0; var last := int(a[1]) if a.size() > 1 else 27; var skill := float(a[3]) if a.size() > 3 else .85
	seed(11); g = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://walk%d.json" % first; root.add_child(g)
	await process_frame
	g.fx.set_process(false); g.controls.set_process(false); g.start("new")
	if a.size() > 2: g.rules.mode = a[2]
	if first: g.enter(first, false)
	var dt := 1.0 / 60; var H: Hero = g.hero; var part := first; var t := 0.0; var total := 0.0; var deaths := 0; var dead := false; var think := 0.0; var states := {}; var hits := 0; var health := 9.0; var drowned := 0; var stuck := 0.0; var here := Vector3.ZERO; var answered := ""; var resting := false
	print("part            seconds  fell  hits  drowned")
	while part <= last:
		t += dt; think -= dt; var c: Controls = g.controls; c.stick = Vector2.ZERO; c.hurry = false; c.blocking = false
		if land != g.world.land: survey()
		var D: Ronin = null; var best := INF
		for f: Ronin in g._men:
			if f.alive() and f.state != "wait" and f.position.distance_to(H.position) < best: best = f.position.distance_to(H.position); D = f
		if H.state == "dead":
			if not dead: dead = true; deaths += 1
		else: dead = false
		if H.health < health: hits += 1
		health = H.health
		if H.state == "gone" and states.get("last") != "gone": drowned += 1
		states.last = H.state; states[H.state] = true
		if D and best < 14.0 and H.state in ["ground", "attack", "dodge", "hurt"]:
			var S: Ronin = null
			for f: Ronin in g._men: if f.cutting() >= 0.0: S = f
			var arrow := false; shots += int(g._arrows.size() > had); had = g._arrows.size()
			for r: Arrow in g._arrows: arrow = arrow or r.position.distance_to(H.position) < 5.5
			if S == null: answered = ""
			elif answered == "": answered = "yes" if randf() < skill else "no"
			var due: float = g.rules.foe_contact(S.cut) - S.cutting() if S else 9.0
			if arrow and randf() < skill: c.blocking = true
			if S and answered == "yes" and g.rules.data.foe[S.cut].parry: c.blocking = due < .17
			elif S and answered == "yes": if due < .14: H.dodge(); answered = "done"
			if S == null and best < 2.3 and H.stamina > 25 and int(t * 60) % 14 == 0: H.heavy() if D.guard or randf() < .15 else H.cut()
			if best > 1.9 and not c.blocking: steer(D.position, best > 6.0, dt, think <= 0.0, [D.position.x, D.position.z])
		elif H.state != "dead":
			var G: Array = g.goal()
			# whoever waits for him has to be met first
			if g.here.has("men") and not g.here.has("trap") and not g.here.get("slip", false):
				for f: Ronin in g._men: if f.alive() and f.state == "wait" and g._off(G) < 9.0: G = [f.position.x, f.position.z]; break
			steer(Vector3(G[0], 0, G[1]), true, dt, think <= 0.0, G)
			if H.state == "air" and H.has_kite and H.t > .3 and H.high > 1.5: H.jump()
		# a rest on the rock
		if H.state == "climb" and (H.stamina < 18.0 or resting and H.stamina < 60.0): resting = true; c.stick = Vector2.ZERO
		else: resting = false
		if think <= 0.0: think = .5
		stuck = 0.0 if H.position.distance_to(here) > .6 or best < 14.0 else stuck + dt
		if stuck == 0.0: here = H.position
		if stuck > 5.0 and fmod(stuck, 2.0) < dt: g.look.x = randf() * TAU; H.jump()
		g.tick(dt); g.fx._process(dt); Engine.time_scale = 1.0
		if not H.position.is_finite() or not g._title and H.state == "ground" and (g.world.kind(H.position.x, H.position.z) == Valley.Kind.WATER or g.world.wall(H.position.x, H.position.z) < .05 or absf(H.position.y - g.world.height(H.position.x, H.position.z)) > .06): bad += 1; printerr("FAILED he stands at %s, %d" % [H.position, g.world.kind(H.position.x, H.position.z)]); if bad > 5: break
		if g.at_part != part or g._title:
			print("%2d %-10s %9.1f %5d %5d %5d   %s" % [part, g.story.parts[part].id, t, deaths, hits, drowned, "cranes %s shrines %s" % [g.cranes, g.prayed]]); total += t; part += 1; t = 0.0; deaths = 0; hits = 0; drowned = 0
			if g._title: break
		elif t > (500.0 if part == 24 else 200.0): bad += 1; printerr("FAILED part %d %s does not end: he is at %s, %s, goal %s, men %s, %d more" % [part, g.here.id, H.position, H.state, g.goal(), g._men.filter(func(f: Ronin) -> bool: return f.alive()).map(func(f: Ronin) -> String: return "%s %s %.0f,%.0f" % [f.kind, f.state, f.position.x, f.position.z]), g._more.size()]); break
		if OS.has_environment("TRACE") and int(t * 60) % 60 == 0: print("%.0f %s %s h%.1f st%.0f v%s look%.1f path%d foe %s" % [t, H.state, H.position, H.high, H.stamina, H._vel, g.look.x, path.size(), "%s %s %s" % [D.kind, D.state, D.position] if D else "-"])
		if int(t * 60) % 600 == 0: await process_frame
	print("%.1f minutes; %d arrows; seen: %s" % [total / 60.0, shots, states.keys()]); Save.forget(); quit(mini(bad, 1))


## Pushes the stick the way the path goes; looks there too, as a player would
func steer(to: Vector3, fast: bool, dt: float, again: bool, goal: Array) -> void:
	var H: Hero = g.hero
	if again: route(goal)
	while path.size() > 1 and path[0].distance_to(Vector2(H.position.x, H.position.z)) < .9: path.remove_at(0)
	var next := Vector2(to.x, to.z) if path.size() < 2 or H.state == "glide" else path[1] # no way found, or nearly there: straight at it
	var d := next - Vector2(H.position.x, H.position.z); var yaw := atan2(d.x, d.y)
	g.look.x = lerp_angle(g.look.x, yaw, minf(1.0, dt * 8.0)); var off := wrapf(yaw - g.look.x, -PI, PI)
	g.controls.stick = Vector2(-sin(off), cos(off)); g.controls.hurry = fast and H.stamina > 20.0
