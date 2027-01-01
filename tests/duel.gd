extends SceneTree
## A duel in which both keep their balance by themselves (`full` in assets/data/fight.json), fought by itself:
##   godot --headless --path . -s tests/duel.gd              measures MINUTES (3) of it from SEED (1)
##   FULL=0 …                                                the same with the recorded reactions, to compare
##   FOE=brute …                                            against one of `kinds` in assets/data/fight.json
##   MERCY=1 …                                               lets him get up again and limp for a while
##   FILM=folder FROM=0 TO=12 godot --path . -s tests/duel.gd    keeps 30 pictures a second of it; SIDE=1 from beside them, without the grass
## Counts falls, limping, time on the ground, and jerks: pictures in which hips or head change their speed at once,
## and for how many pictures the point of a blade is in the ground.
## Fails when somebody strikes while he is down, leaves the ground, stands in a wall, leaps, or stays down or stuck for longer than LONG seconds.

const LONG := 12.0
const DEEP := .1           ## metres of blade in the ground that one would see
const LEAP := .3           ## and of a leap nobody could make
const JERK := .07          ## metres of sudden change within one picture

var g: Node3D
var skill := .7
var answered := ""
var tally := { falls = 0, staggers = 0, kills = 0, deaths = 0, hits = 0, jerks = 0, buried = 0, through = 0 }
var wrong: Array[String] = []
var _was := {}
var _mid := Vector3.INF
var _way := 0.0
var _far := 4.5


func _num(n: String, other: float) -> float: return float(OS.get_environment(n)) if OS.has_environment(n) else other


func _initialize() -> void:
	seed(int(_num("SEED", 1))); skill = _num("SKILL", .7); var film := OS.get_environment("FILM")
	g = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://test.json"; root.add_child(g); await process_frame
	g.rules.data.full.practice = _num("FULL", 1) > 0.0; if OS.has_environment("FOE"): g.against = OS.get_environment("FOE")
	g.start("practice"); await process_frame
	g.fx.set_process(false); g.controls.set_process(false)
	if film: await _film(film)
	else:
		for k in int(_num("MINUTES", 3) * 3600):
			_step(k)
			if wrong.size() > 5: break
			if k % 600 == 0: await process_frame
	print("seed %d full %s: %s" % [int(_num("SEED", 1)), g.hero.full, tally])
	for w in wrong.slice(0, 6): printerr("FAILED ", w)
	quit(1 if wrong else 0)


## The same hand as in tests/play.gd
func _hand(k: int) -> void:
	var H: Hero = g.hero; var F: Ronin = g.foe; var c: Controls = g.controls
	c.stick = Vector2.ZERO; c.hurry = false; c.blocking = false
	if not F.alive(): return
	# he lets a man get up, and limp a while, before he goes on
	if OS.has_environment("MERCY") and F.man and (not F.up() or F.lame() and k % 600 < 420): return
	var d := Vector2(F.position.x - H.position.x, F.position.z - H.position.z).length(); var t := F.cutting()
	if t < 0.0: answered = ""
	if t >= 0.0:
		var due: float = g.rules.foe_contact(F.cut) - t
		if answered == "": answered = "yes" if randf() < skill else "no"
		if answered == "yes" and g.rules.data.foe[F.cut].parry: c.blocking = due < .16
		elif answered == "yes" and due < .14: H.dodge(); answered = "done"
	elif d > 2.4: c.stick = Vector2(0, 1); c.hurry = d > 6
	elif k % 14 == 0 and H.stamina > 30: H.cut() if randf() < .8 else H.heavy()


func _step(k: int) -> void:
	seed(hash([int(_num("SEED", 1)), k])) # drawing uses chance as well: the same duel, filmed or not
	_hand(k); var health: float = g.hero.health; var before: Ronin = g.foe; var lived := before.alive()
	g.tick(1.0 / 60); g.fx._process(1.0 / 60); Engine.time_scale = 1.0
	if g.hero.health < health: tally.hits += 1; if g.hero.health <= 0.0: tally.deaths += 1
	if is_instance_valid(before) and lived and not before.alive(): tally.kills += 1
	for m: Figure in [g.hero, g.foe]: _look(m, k)


func _look(m: Figure, k: int) -> void:
	var at := k / 60.0; var who := "hero" if m is Hero else "ronin"; var id := m.get_instance_id(); var s: Dictionary = _was.get_or_add(id, { man = false, down = false, since = at, p = [], v = [], how = "" })
	var down := not m.up(); var alone := m.man != null
	if alone and not s.man: tally.staggers += 1
	if down and not s.down: tally.falls += 1
	if down != s.down or not m.state in ["hurt", "open", "reel"] and not down: s.since = at
	s.man = alone; s.down = down
	if down and m.state == "attack": wrong.append("%.1f %s strikes while he is down" % [at, who])
	if at - s.since > LONG: wrong.append("%.1f %s is %s %s for too long" % [at, who, m.state, m.man.doing() if m.man else ""]); s.since = at
	if not m.position.is_finite() or absf(m.position.y - g.world.height(m.position.x, m.position.z)) > .05 and not m.state in ["climb", "air", "glide"] and not s.how.begins_with("climb"): wrong.append("%.1f %s off the ground %s" % [at, who, m.position])
	elif not m.state in ["climb", "air", "glide", "dead"] and g.world.wall(m.position.x, m.position.z) < .05: wrong.append("%.1f %s in a wall %s" % [at, who, m.position])
	# his blade lies on the ground and does not go into it
	if m.body and (m.man or m.state == "dead") and m._point != Vector3.ZERO:
		var fist: Transform3D = m.body.parts[LivingBody.Part.HAND_R]; var tip := fist.origin + m._lay * (fist * m._point - fist.origin); tally.buried += int(tip.y < g.world.height(tip.x, tip.z) - DEEP)
		# and how many pictures it goes through his own trunk while he is down or dead
		if m.man == null or not m.up(): var q := m.body.points; var near := Geometry3D.get_closest_points_between_segments(fist.origin.lerp(tip, .15), tip, (q[0] + q[1]) * .5, q[4]); tally.through += int(near[0].distance_to(near[1]) < .11)
	# what is drawn: hips and head
	var p: Array = []
	if m.mat.get_shader_parameter("loose"):
		var live: PackedVector4Array = m.mat.get_shader_parameter("live")
		for q: int in [LivingBody.Part.PELVIS, LivingBody.Part.HEAD]: p.append(m.global_transform * Vector3(live[q * 3].w, live[q * 3 + 1].w, live[q * 3 + 2].w))
	else:
		var now := m.pose(); for q: int in [LivingBody.Part.PELVIS, LivingBody.Part.HEAD]: p.append(now[q].origin)
	var how := "%s/%s%s%s" % [m.state, m.clip, " alone " + m.man.doing() if m.man else " body" if m.body else "", " easing" if m.body and m._ease > 0.0 else ""]
	if s.p:
		var v := [p[0] - s.p[0], p[1] - s.p[1]]
		if s.v and maxf((v[0] - s.v[0]).length(), (v[1] - s.v[1]).length()) > JERK:
			tally.jerks += 1
			if (v[0] - s.v[0]).length() > LEAP and "alone" in how + s.how: wrong.append("%.1f %s leaps %.1f m: %s -> %s" % [at, who, (v[0] - s.v[0]).length(), s.how, how])
			if OS.has_environment("TRACE"): print("%.2f %s jerk hips %.2f head %.2f: %s -> %s" % [at, who, (v[0] - s.v[0]).length(), (v[1] - s.v[1]).length(), s.how, how])
		s.v = v
	s.p = p
	if OS.has_environment("TRACE") and how != s.how: print("%.2f %s %s" % [at, who, how])
	s.how = how


func _film(to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to); RenderingServer.render_loop_enabled = false; g.controls.dark = 0.0
	var n := 0
	for k in int(_num("TO", 12) * 60):
		_step(k)
		if k < int(_num("FROM", 0) * 60) or k % 2: continue
		if OS.has_environment("SIDE"): _beside()
		else: g.world.look(g.camera.position, true)
		g.controls.dark = 0.0; g.controls.queue_redraw(); g.film.material.set_shader_parameter("raw", 1.0); RenderingServer.render_loop_enabled = true
		await process_frame; await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_jpg("%s/%04d.jpg" % [to, n], .9); RenderingServer.render_loop_enabled = false; n += 1


## A camera beside the two of them, and nothing growing that hides their feet
func _beside() -> void:
	var a: Vector3 = g.hero.position; var b: Vector3 = g.foe.position; var mid := (a + b) * .5; var along := Vector2(b.x - a.x, b.z - a.z)
	var way := atan2(along.x, along.y) + PI / 2
	if _mid == Vector3.INF or _mid.distance_to(mid) > 8.0: _mid = mid; _way = way
	_mid = _mid.lerp(mid, .12)
	# whichever side is nearer, so that it does not run round them when they change places
	var off := wrapf(way - _way, -PI, PI); if absf(off) > PI / 2: off = wrapf(off + PI, -PI, PI)
	_way += off * .03
	var far := clampf(along.length() * .9 + 2.6, 3.8, 7.0); _far = lerpf(_far, far, .05); var at := _mid + Vector3(sin(_way), 0, cos(_way)) * _far
	g.camera.position = Vector3(at.x, maxf(g.world.height(at.x, at.z) + .7, _mid.y + 1.3), at.z); g.camera.look_at(_mid + Vector3(0, .8, 0))
	g.world.look(g.camera.position, true)
	for n in g.world.get_children(): if n is MultiMeshInstance3D: n.visible = false
