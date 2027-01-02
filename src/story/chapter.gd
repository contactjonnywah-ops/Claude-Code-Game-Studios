extends Node3D
## Chapter 1: he wakes at his farm, follows the song of his daughter over two valleys, and loses.
## What happens where is written in assets/data/chapter1.json; this plays it.
## The browser version in prototypes/ stays the measure for how it should look and feel.

const DATA := "res://assets/data/chapter1.json"
const FAR := 2.4
const LIE := 7             ## that many of the dead stay when he walks on

var rules := FightRules.new()
var world: Valley
var fx: Effects
var score := Score.new()
var hero := Hero.new()
var foe: Ronin             ## the one he faces
var pack := Pack.new()
var controls := Controls.new()
var menu := Menu.new()
var camera := Camera3D.new()
var film := ColorRect.new()
var look := Vector2.ZERO    ## yaw and pitch
var manual := false         ## a test moves the clock itself
var story: Dictionary
var against := "ronin"      ## and who he practises with: a name from `kinds` in assets/data/fight.json
var at_part := -1           ## which part of the story; -1: practice or the title page
var here: Dictionary        ## that part
var cranes: Array[int] = []
var prayed: Array[int] = []
var fallen := 0
var played := 0.0
var shots: Array = []       ## pictures still to be shown before he can go on

var _men: Array[Ronin] = []
var _more: Array = []
var _arrows: Array[Arrow] = []
var _folk: Array[Figure] = []
var _paper: Array[PaperCrane] = []
var _title := true
var _wait := 0.0
var _count := 0
var _far := FAR
var _at := Vector3.ZERO
var _fight := 0.0
var _hurt := 0.0
var _over := -1.0
var _lost := 0.0
var _next := -1.0           # seconds until the next part begins
var _found := 0
var _down := 0
var _sung := 0.0
var _idle := 0.0
var _nearest := INF
var _blow := 0.0
var _duel := {}
var _calm := 9.0
var _shot := 0.0
var _after := Callable()
var _drown := -1.0
var _stood := 0.0
var _black := 0.0           # holds the picture dark
var _cast: Array[Dictionary] = [] # who plays in the scene that is shown: who, speed
var _strayed := 0.0         # seconds until he is shown his sword again
var _horses: Array[Horse] = []
var _rode := false          # the riders of this part have come
var _kegs: Array[Keg] = []
var _embers: Array[Dictionary] = [] # grass that burns where powder went off
var _rocks: Array[Boulder] = []
var _next_rock := .6
var _shake := 0.0
var _drift := Vector3.ZERO  # how fast what the camera looks at is moving
var _beside := 1.0          # how much of the way to his shoulder there is room for it
var _clear := 1.0
var _kill := KillCamera.new()
var _stark := false         # the last blow is shown as a print
var _bars := 0.0            # 1: the black bars of the film are in
var _wear: Array


func _ready() -> void:
	Keys.lay(); Settings.read(); Settings.apply(get_viewport()); rules.mode = Settings.values.mode
	story = JSON.parse_string(FileAccess.get_file_as_string(DATA)); _wear = JSON.parse_string(FileAccess.get_file_as_string("res://assets/common/folk_wear.json"))
	process_mode = PROCESS_MODE_PAUSABLE
	world = Valley.new(0); fx = Effects.new(world); add_child(world); add_child(fx); add_child(score); add_child(hero); add_child(camera)
	camera.fov = 52; camera.near = .08; camera.far = 320; camera.make_current()
	var canvas := CanvasLayer.new(); add_child(canvas)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = load("res://src/shaders/film.gdshader"); film.material = m
	canvas.add_child(film); canvas.add_child(controls); canvas.add_child(menu)
	m.set_shader_parameter("linear", float(get_viewport().use_hdr_2d))
	controls.pause.connect(_halt); menu.restarted.connect(begin); menu.resumed.connect(_on); menu.begun.connect(start)
	menu.changed.connect(func() -> void: rules.mode = Settings.values.mode; world.quality(); world.look(camera.position, true); _develop()); _develop()
	Input.joy_connection_changed.connect(func(_d: int, there: bool) -> void: if not there: _halt())
	controls.hero = hero; controls.rules = rules; controls.camera = camera
	controls.cut.connect(_cut); controls.heavy.connect(func() -> void: if _free(): hero.heavy()); controls.dodge.connect(func() -> void: if _free(): hero.dodge())
	controls.jump.connect(_jump); controls.sneak.connect(func() -> void: if _free(): hero.sneak()); controls.let_loose.connect(_let_loose)
	hero.died.connect(func() -> void: _over = 0.0); hero.drowned.connect(_sink)
	hero.ready_at(rules, world, fx, world.inside(Vector3(48.33, 0, 10.33)), 2.05); hero.foes = _men; hero.kegs = _kegs; pack.men = _men; pack.beat = score.until_beat; hero.took.connect(_has_taken); hero.stole.connect(func(_f: Ronin) -> void: score.sting("stealth")); hero.threw.connect(func(h: Horse) -> void: add_child(h); _horses.append(h))
	start("title")


## The film as he wants it: light, contrast, grain, dark edges
func _develop() -> void:
	var how := Settings.film()
	for k: String in how: film.material.set_shader_parameter(k, how[k])
	camera.fov = Settings.PLAIN_VIEW if _kill.on or shots or _title else Settings.values.view


## The title page, a game from the start or from where he was, or practice
func start(what: String) -> void:
	_kill.stop(); _print(false); get_tree().paused = false; _title = what == "title"; controls.visible = not _title; hero.visible = not _title; menu._home = false; menu.hide()
	match what:
		"title":
			_empty(); _land(0); at_part = -1; world.part(0, "Night", story.fires); menu.title(not Save.read().is_empty()); _black = 0.0; controls.dark = 1.0
		"practice": practice(); _on()
		"new": Save.forget(); cranes.clear(); prayed.clear(); fallen = 0; played = 0.0; _raid(); _on()
		"on":
			var s := Save.read()
			if s.is_empty(): start("new"); return
			cranes = s.cranes; prayed = s.prayed; fallen = s.fallen; played = s.time; enter(s.part, false); _on()


## The night it happened: they ride in, she sings, and one of them has heard her. What they do is only heard.
func _raid() -> void:
	enter(0, true); hero.kneeling = true
	if manual: return
	raid()


## The opening as it is shown: the raid, black, and how he wakes
func raid() -> void:
	for p in _paper: p.visible = false
	score.line(story.song[0], .4, -6.0); _scene(story.scenes.raid, _wakes)


func _wakes() -> void:
	var from: Array = here.from; hero.position = world.inside(Vector3(from[0], 0, from[1])); hero.yaw = from[2]; hero.kneeling = true; hero.visible = true; look = Vector2(from[2], .12)
	for p in _paper: p.visible = true
	score.hush(); _black = 3.2; controls.dark = 1.0
	if not manual: for q: Array in [[.3, "kiai", -9.0], [.7, "thud", -4.0], [1.1, "cut", -8.0], [1.3, "ouch", -4.0], [1.9, "thud", -2.0]]: get_tree().create_timer(q[0]).timeout.connect(func() -> void: fx.sound(q[1], q[2]))
	var all: Array = story.scenes.wakes.shots.duplicate(true); all[0].seconds += _black; show_shots(all)


func _free() -> bool:
	return shots.is_empty() and _black <= 0.0 and _over < 0.0 and not _title


func _halt() -> void:
	if _title: return
	controls.let_go(); menu.open()


func _on() -> void:
	if not Settings.phone() and DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	# another window in front, or the console's own menu: the fight waits
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not manual: _halt()


func _land(n: int) -> void:
	if world.land == n: return
	world.queue_free(); world = Valley.new(n); add_child(world); fx.world = world; hero.world = world; fx.clear()


func _empty() -> void:
	_dismiss()
	if hero.horse: hero.horse.queue_free(); hero.horse = null; hero._lift(Vector3.ZERO); hero.state = "ground"
	for f in _men: f.queue_free()
	for a in _arrows: a.queue_free()
	for h in _horses: h.queue_free()
	_set_kegs([]); _men.clear(); _arrows.clear(); _horses.clear(); _more.clear(); foe = null; controls.foe = null; _duel = {}; pack.next = null


## Once more from where this part began: everybody in it is alive again, and the dead are gone
func begin() -> void:
	if at_part < 0: practice()
	else: enter(at_part, false)


## Part k of the story. `on`: he walks into it; else he is set down where it begins
func enter(k: int, on: bool) -> void:
	var was := at_part; at_part = k; here = story.parts[k]; var from: Array = here.from; var moved := world.land != int(here.land)
	_land(int(here.land)); world.part(k, here.sky, story.fires)
	if on and not moved and was >= 0:
		# the dead of earlier fights go first, and whoever he has left far behind
		for f: Ronin in _men.duplicate(): if f.alive() and f.position.distance_to(hero.position) > 45.0: _men.erase(f); f.queue_free()
		for f: Ronin in _men.duplicate(): if _men.size() > LIE and not f.alive(): _men.erase(f); f.queue_free()
	else:
		_empty(); fx.clear()
		hero.ready_at(rules, world, fx, world.inside(Vector3(from[0], 0, from[1])), from[2]); hero.state = "ground"; hero.soak = 0.0; hero.gore = 0.0; hero.high = 0.0; hero.low = false; hero.guard = -1.0; hero.step = -1.0; hero._vel = Vector3.ZERO; hero._kite.visible = false
		look = Vector2(from[2], .12); _at = hero.position + Vector3(0, 1.45, 0); hero.safe = hero.position
	hero.full = false
	hero.most = rules.data.hero_health + prayed.size(); hero.health = hero.most; hero.has_kite = k > 1; hero.weak = here.get("slow", false); hero.kneeling = false
	if hero.weak: hero.health = 1.0; hero.gore = .6
	for f in _men: if f.hidden and f.state == "wait": f.hidden = false; f.visible = false; f.health = 0.0; f.state = "dead"
	hero.bare = here.get("takes", {}).get("what", "") == "sword"; _strayed = 0.0
	_over = -1.0; _next = -1.0; _found = 0; _down = 0; _wait = 2.0; _nearest = INF; _idle = 0.0; _stood = 0.0; _more = here.get("more", []).duplicate(); _drown = -1.0; shots = []; _after = Callable(); _dismiss(); hero.visible = true; _rode = false
	if _kill.on: _kill.stop(); fx._still = 0.0; fx._slow = 0.0
	_set_kegs(here.get("kegs", [])); _next_rock = rules.data.boulder.first
	for q: Dictionary in here.get("men", []): _post(q)
	if here.get("boss", false): _post({ at = here.at, kind = "raizo", near = 9.0 })
	_people(); Save.write({ part = k, cranes = cranes, prayed = prayed, fallen = fallen, time = played })
	if here.has("starts") and on: controls.say(here.starts)
	if here.has("shots"): show_shots(here.shots, (func() -> void: _finish()) if here.id == "last" else Callable())
	if here.id == "last": score.line(story.song[0], 2.4, -7.0); score.line(story.song[3], 8.5, -9.0)
	_camera(1.0); world.look(camera.position, true)


func _man(q: Dictionary, at: Vector3) -> Ronin:
	var f: Ronin = Rider.new() if q.get("kind", "") == "rider" else Ronin.new(q.get("kind", "ronin")); add_child(f)
	f.ready_at(rules, world, fx, hero, world.inside(at), _count); _count += 1
	if q.has("hp"): f.health = q.hp
	if q.has("cuts") and f.kind in ["ronin", "duelist"]: f.cuts = q.cuts
	f.set_meta("part", at_part); f.near = q.get("near", 7.5); f.pack = pack; f.away = q.has("away"); f.looks = q.has("looks"); f.sits = q.has("sits"); f.hidden = q.has("hide"); f.named = q.has("name")
	f.fell.connect(_fell.bind(f)); f.looses.connect(_loose); f.warns.connect(score.cue); f.spares.connect(score.spare); _men.append(f)
	return f


## In a battle he gets a second wind with every fourth man
func _fell(f: Ronin) -> void:
	_last_blow(f)
	if at_part < 0: return
	fallen += 1; _down += 1
	if here.has("more") and _down % int(rules.data.second_wind) == 0 and hero.health < hero.most: hero.health += 1.0; fx.sound("don", -8.0)


## The end of a fight, or of somebody with a name, is seen from outside. Never while a blow or an arrow is on its way to him.
func _last_blow(f: Ronin) -> void:
	var up: Array[Ronin] = _men.filter(func(o: Ronin) -> bool: return o != f and o.alive())
	if hero.state in ["exec", "dead"] or _arrows or up.any(func(o: Ronin) -> bool: return o.state == "attack" or o.draw > 0.0): return
	if not f.named and (up or _more): return
	var size := get_viewport().get_visible_rect().size
	if _kill.begin(rules.data.film, world, hero, f, _men, f.named, look.x, size.x / size.y, _room): fx.hold(.05, rules.data.film.slow, rules.data.film.slow_by); score.sting("kill")


## Riders come out of the dark once he is near enough to where he goes. Whoever waits there leaves them to it.
func _ambush(d: float, left: Array[Ronin]) -> void:
	if not here.has("riders"): return
	if not _rode and d < here.riders_at:
		_rode = true; fx.sound("odaiko", -4.0)
		for f in left: f.near = 0.0
		for k in here.riders.size():
			var q: Dictionary = here.riders[k]; var f := _man(q, Vector3(q.at[0], 0, q.at[1])) as Rider
			f.threw.connect(func(h: Horse) -> void: h.tired = not story.get("riding", false); add_child(h); _horses.append(h)); f.charge(q.late, 1.0 if k % 2 else -1.0)
	elif _rode and not left.any(func(f: Ronin) -> bool: return f.kind == "rider"):
		for f in left: f.near = Ronin.NEAR


## Somebody who is there from the beginning
func _post(q: Dictionary) -> void:
	var f := _man(q, Vector3(q.at[0], 0, q.at[1])); var to := hero.position - f.position
	if q.has("face"): to = Vector3(q.face[0], 0, q.face[1]) - f.position
	f.waits(atan2(to.x, to.z) + (PI if q.has("away") and not q.has("face") else 0.0))
	f.woke.connect(func() -> void:
		if at_part < 0: return
		for o in _men:
			if o != f and o.state == "wait" and not o.hidden and (o.position.distance_to(f.position) < 9.0 if f.away or here.get("apart", false) else true): o.wake(false))


func _loose(by: Ronin) -> void:
	var a := Arrow.new(by, by.position + by.forward() * .5 + Vector3(0, 1.45, 0), hero.position + Vector3(0, 1.15, 0) + hero._vel * .15, rules.data.arrow_speed); add_child(a); _arrows.append(a); fx.sound("dodge", -4.0, 1.5)


## Whoever else is there in this part, and the cranes that nobody has found
func _people() -> void:
	for f: Node in _folk + _paper + get_tree().get_nodes_in_group("crane"): f.queue_free()
	_folk.clear(); _paper.clear()
	for q: Dictionary in story.people:
		if int(q.land) != world.land or (q.when as String)[at_part] != "1": continue
		for w: Dictionary in _wear:
			if w.clip != q.who + "_" + q.pose: continue
			var f := Figure.new(w.body); add_child(f); f.wear(w.wear, w.bare, w.seed); f.mat.set_shader_parameter("gore", w.gore); f.play(w.clip, 0.0); f.yaw = 0.0
			f.position = Vector3(q.at[0], world.height(q.at[0], q.at[1]), q.at[1]); f.advance(0); _folk.append(f); break
	for k in story.cranes.size():
		var c: Dictionary = story.cranes[k]
		if k in cranes or c.given or int(c.land) != world.land or k == 2 and at_part < 9: continue
		var p := PaperCrane.new(); p.position = Vector3(c.at[0], world.height(c.at[0], c.at[1]) + c.high, c.at[1]); p.set_meta("k", k); p.add_to_group("crane"); p.scale *= float(c.get("size", 1.0)); add_child(p); _paper.append(p)


## One swordsman after another, at the farm
func practice() -> void:
	at_part = -1; here = {}; _land(0); _empty(); fx.clear(); _people_none(); world.part(0, "Night", story.fires); _count = 0; _over = -1.0; _wait = 0.0; shots = []
	var way := 2.2
	hero.ready_at(rules, world, fx, world.slide(Vector3(48, 0, 9), Vector3.ZERO), way)
	hero.state = "ground"; hero.soak = 0.0; hero.gore = 0.0; hero.guard = -1.0; hero.step = -1.0; hero.high = 0.0; hero.weak = false; hero.low = false; hero.kneeling = false; hero.has_kite = false; hero.bare = false; hero.full = rules.data.full.practice
	look = Vector2(way, .12); _at = hero.position + Vector3(0, 1.45, 0)
	_come(6.5)
	_camera(1.0)
	world.look(camera.position, true)


func _people_none() -> void:
	for f: Node in _folk + _paper + get_tree().get_nodes_in_group("crane"): f.queue_free()
	_folk.clear(); _paper.clear()


## A new man walks in from where he is to be seen, and only from where he can come straight to him
func _come(far: float) -> void:
	var at := world.slide(hero.position, -hero.forward() * 2.0)
	for k in 72:
		var a := look.x + (k % 24 + 1) / 2 * (1 if k % 2 else -1) * TAU / 24
		var p: Vector3 = hero.position + Vector3(sin(a), 0, cos(a)) * far * (1.0 - .3 * (k / 24))
		if world.wall(p.x, p.z) > .8 and world.clear(p, hero.position): at = p; break
	foe = Ronin.new(against); add_child(foe); foe.full = rules.data.full.practice; foe.ready_at(rules, world, fx, hero, world.inside(at, .3), _count); _count += 1
	foe.fell.connect(func() -> void: _wait = rules.data.next_foe); foe.fell.connect(_fell.bind(foe)); foe.warns.connect(score.cue); foe.spares.connect(score.spare); foe.beat = score.until_beat
	_men.append(foe)
	if _men.size() > 4: _men.pop_front().queue_free()
	hero.foe = foe; controls.foe = foe


func _process(dt: float) -> void:
	if not manual: tick(dt)


## One picture's worth of the game
func tick(dt: float) -> void:
	dt = minf(dt, .05)
	if _title: _title_page(dt); return
	if at_part >= 0: played += dt
	if _black > 0.0: _black -= dt
	controls.busy = not shots.is_empty()
	var f := Vector3(sin(look.x), 0, cos(look.x)); var r := Vector3(-f.z, 0, f.x); var free := _free()
	hero.stick = r * controls.stick.x + f * controls.stick.y if free else Vector3.ZERO; hero.hurry = controls.hurry; hero.block(controls.blocking and free)
	_face()
	if shots and hero.horse: hero.get_off()
	if foe and foe.mounted: hero._slide = 0.0 # he stands his ground: a step forward would carry him past the horse
	hero.tick(dt)
	pack.look = look.x; pack.late = maxi(at_part, 0)
	if hero.state == "hurt": pack.mercy()
	if shots.is_empty(): pack.tick(dt)
	if shots.is_empty() or shots[0].get("live", false): for m in _men: m.tick(dt)
	for a in _arrows:
		a.tick(dt, hero, world, fx)
		if a.gone: a.queue_free()
	for h in _horses.duplicate():
		if h.bolt(dt, world, hero.position, camera, rules.data.horse.lingers): _horses.erase(h); h.queue_free()
	_powder(dt); _tumble(dt)
	_arrows = _arrows.filter(func(a: Arrow) -> bool: return not a.gone)
	if at_part < 0: _practise(dt)
	elif shots.is_empty(): _tell(dt)
	_ends(dt)
	RenderingServer.global_shader_parameter_set("walker", hero.position)
	_clear = lerpf(_clear, 4.0 if hero.state == "climb" else 1.0, 1.0 - exp(-dt * 4.0)); RenderingServer.global_shader_parameter_set("clearing", _clear) # what comes down the rock has to be seen
	RenderingServer.global_shader_parameter_set("walker2", foe.position if foe else Vector3(0, -99, 0))
	_sounds(dt)
	if shots: _kill.stop(); _show(dt)
	elif _kill.on:
		pack.mercy(); _kill.tick(minf(.1, dt / maxf(Engine.time_scale, .001)), camera)
		if not _kill.on: _at = hero.position + Vector3(0, 1.45, 0); _camera(dt)
	else: _camera(dt)
	_frame(minf(.1, dt / maxf(Engine.time_scale, .001)))
	world.look(camera.position)


## The last blow as a print: red, black people, white blood. The plants are left out of it, or they would cut up the black shapes
func _print(on: bool) -> void:
	if on == _stark: return
	_stark = on; RenderingServer.global_shader_parameter_set("stark", float(on)); world.grove.visible = not on; controls.still = on


## The bars slide in for a fight, a killing blow and a scene, and out again when he walks on
func _frame(real: float) -> void:
	var fights := _men.any(func(f: Ronin) -> bool: return f.alive() and f.state != "wait" and f.position.distance_to(hero.position) < 14.0)
	_bars = move_toward(_bars, float(Settings.values.bars == "always" or Settings.values.bars == "fights" and (fights or _kill.on or not shots.is_empty())), real * 1.6)
	camera.fov = Settings.PLAIN_VIEW if _kill.on or not shots.is_empty() else Settings.values.view
	film.material.set_shader_parameter("bars", rules.data.film.bars * smoothstep(0.0, 1.0, _bars)); film.material.set_shader_parameter("death", float(_kill.red())); _print(_kill.red())


func _title_page(dt: float) -> void:
	_sung += dt; controls.dark = 0.0
	var a := .9 + sin(_sung * .035) * .16; var p := Vector3(50, 0, 8) + Vector3(sin(a), 0, cos(a)) * 11.5
	camera.position = Vector3(p.x, maxf(world.height(p.x, p.z), world.height(50, 8)) + 1.5, p.z); camera.look_at(Vector3(50, world.height(50, 8) + 2.3, 8))
	film.material.set_shader_parameter("hurt", 0.0); score.tick({ "title": 1.0 }, dt); world.look(camera.position)


## Whom he faces: near, awake, and where he is told to go
func _face() -> void:
	var best := INF; var was := foe; foe = null; var way := atan2(hero.stick.x, hero.stick.z) if hero.stick.length() > .3 else hero.yaw
	for f in _men:
		if not f.alive() or f.state == "wait" and at_part >= 0: continue
		var d := f.position - hero.position; var l := Vector2(d.x, d.z).length()
		if l > 22.0 and at_part >= 0: continue
		var s := l + absf(wrapf(atan2(d.x, d.z) - way, -PI, PI)) * 1.6 - (1.2 if f == was else 0.0)
		if s < best: best = s; foe = f
	if at_part < 0 and foe == null: foe = was if was else _men.back() if _men else null
	hero.foe = foe
	controls.foe = pack.next if pack.next and pack.next.cutting() >= 0.0 else foe
	for f in _men: if f.mounted and f.cutting() >= 0.0: controls.foe = f


func _practise(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0: _come(13.0)
	# he can lose his way when the hero climbs off somewhere: then another comes
	_lost = _lost + dt if foe and foe.alive() and hero.state != "dead" and not world.clear(foe.position, hero.position) else 0.0
	if _lost > 7.0:
		_lost = 0.0; _men.erase(foe); foe.queue_free(); _come(13.0)


func _off(q: Array) -> float:
	return Vector2(q[0] - hero.position.x, q[1] - hero.position.z).length()


## Where he has to go now
func goal() -> Array:
	if here.has("finds"): return here.finds[mini(_found, here.finds.size() - 1)]
	if here.id == "farm" and not 0 in cranes: return story.cranes[0].at
	return here.get("goal", here.from)


func alert() -> Array[Ronin]:
	return _men.filter(func(f: Ronin) -> bool: return f.alive() and f.state != "wait")


## Who of this part still lives. Men he has slipped past earlier do not count
func _of_part() -> Array[Ronin]:
	return _men.filter(func(f: Ronin) -> bool: return f.alive() and f.get_meta("part", -1) == at_part)


## Where part k is: its first man, or where it leads
func _place(k: int) -> Array:
	var q: Dictionary = story.parts[k]
	return q.men[0].at if q.has("men") else q.finds[0] if q.has("finds") else q.get("goal", q.from)


## Whether he may leave part k behind without having done what is there
func _may_pass(k: int) -> bool:
	var q: Dictionary = story.parts[k]
	if q.get("must", false) or q.get("boss", false): return false
	if not q.has("men") or q.get("slip", false): return true
	return k == at_part and q.has("trap") and _of_part().all(func(f: Ronin) -> bool: return f.state == "wait")


## The part he has come to. Whoever takes his own way finds the story there, not where he left it.
func _reached() -> int:
	var far := at_part
	for k in range(at_part + 1, story.parts.size()):
		if int(story.parts[k].land) != world.land or not _may_pass(k - 1): break
		if _off(_place(k)) < float(story.parts[k].get("reach", story.reach)): far = k
	return far


## He steps up to what sticks there and pulls it out, seen from the side
func _grab(q: Dictionary) -> void:
	# `grip` and `way`: the middle of the hilt and where the blade points, when it lies at a slant; else it sticks upright at `at`
	var where := Vector3(q.grip[0], q.grip[1], q.grip[2]) if q.has("grip") else Vector3(q.at[0], world.height(q.at[0], q.at[2]) + q.at[1], q.at[2])
	if hero.take(q.what, where, Vector3(q.way[0], q.way[1], q.way[2]) if q.has("way") else Vector3.DOWN):
		show_shots(q.shots, func() -> void:
			if world.thing(int(q.thing)).visible: _has_taken(q.what) # whoever disturbed him: without it the story does not go on
			_go_on())


## One picture of a scene, from places in the world. What moves in it goes on moving
func _pic(eye: Vector3, to: Vector3, at: Vector3, seconds: float) -> Dictionary:
	var q := func(p: Vector3) -> Array: return [p.x, p.y - world.height(p.x, p.z), p.z]
	return { eye = q.call(eye), to = q.call(to), look = q.call(at), seconds = seconds, say = "", live = true }


## It is in his hand now and no longer there
func _has_taken(what: String) -> void:
	if here.has("takes"): world.thing(int(here.takes.thing)).visible = false
	if what == "sword": hero.bare = false


## What the story waits for
func _tell(dt: float) -> void:
	var up := alert().filter(func(f: Ronin) -> bool: return f.position.distance_to(hero.position) < 30.0); var fighting := not up.is_empty(); var left := _of_part()
	_calm = 0.0 if up.any(func(f: Ronin) -> bool: return f.position.distance_to(hero.position) < 18.0) else _calm + dt
	hero.calm = _calm > 2.5 and hero.guard < 0.0 and hero.state != "attack"
	if hero.state == "dead" or _over >= 0.0: return
	_cranes(fighting); _duels(dt)
	if shots: return
	if _next >= 0.0:
		_next -= dt
		if _next < 0.0: _go_on()
		return
	var g := goal(); var d := _off(g)
	for q in story.shrines.size():
		if int(story.shrines[q].land) == world.land and not q in prayed and _off(story.shrines[q].at) < 1.9 and hero.state == "ground":
			prayed.append(q); hero.most += 1.0; hero.health = hero.most; hero.kneeling = true; fx.sound("bell", -6.0); _keep()
	if here.get("boss", false): _losing(dt); return
	# the men in the grass get up when he is in their midst, and for nothing else
	if here.has("trap") and left.any(func(f: Ronin) -> bool: return f.hidden) and (d < here.trap or left.any(func(f: Ronin) -> bool: return f.hidden and hero._flat(f) < 1.8)):
		var n := 0
		for f in left: if f.hidden: f.wake(n == 0); f._think = 1.2 + .5 * n; n += 1
		fx.sound("odaiko", -2.0)
		if here.has("shots_trap"): show_shots(here.shots_trap); return
	# more of them come as long as there are any: first one falls, then the next
	if _more and fighting or _more and left.is_empty() and here.has("men"):
		_wait -= dt
		if _wait <= 0.0 and left.size() < int(here.get("alive", 3)): _wait = randf_range(1.0, 2.2); _call()
	_ambush(d, left)
	# whom he has to meet first is where the wind blows to
	if left and not here.has("trap") and not here.get("slip", false): var at := left[0].position; _lead(_off([at.x, at.z]), [at.x, at.z], fighting, dt)
	else: _lead(d, g, fighting, dt)
	if here.has("takes"):
		var to: Array = here.goal; var off := _off(to)
		if off < here.r and hero.state == "ground" and not fighting: _grab(here.takes); return
		_strayed -= dt
		if here.get("must", false):
			# without his sword he goes nowhere: it is shown to him where it is
			if off > 15.0 and _strayed <= 0.0:
				_strayed = 20.0; show_shots([here.takes.shots[0]])
			return
	if not fighting:
		var far := _reached()
		if far > at_part: enter(far, true); return
	if here.has("takes"): return
	var there: bool = d < here.get("r", 2.5) and hero.state in ["ground", "ride"]
	if here.has("riders") and not _rode: return
	if here.has("men"):
		if here.get("slip", false) and there and not fighting: pass
		elif left or _more: return
	elif not there: return
	if here.has("finds"):
		if not there: return
		_found += 1; fx.sound("ka", -10.0)
		if _found < here.finds.size(): return
	_next = 1.4 if here.has("men") else .5


func _call() -> void:
	var q: Dictionary = _more.pop_front(); var best: Array = here.doors[0]; var most := -INF
	for o: Array in here.doors:
		# out of his sight, and not from the end of the world
		var to := Vector3(o[0], 0, o[1]) - hero.position; var l := Vector2(to.x, to.z).length(); var s := absf(wrapf(atan2(to.x, to.z) - look.x, -PI, PI)) * 5.0 - absf(l - 13.0) + randf() * 3.0
		if s > most: most = s; best = o
	var f := _man(q, Vector3(best[0], 0, best[1])); f.state = "stalk"; f._think = 1.5; fx.sound("grunt", -10.0)


func _keep() -> void:
	Save.write({ part = at_part, cranes = cranes, prayed = prayed, fallen = fallen, time = played })


## The end of a part, and the next one
func _go_on() -> void:
	var h := here
	if h.has("crane"): _take(int(h.crane))
	var went := _after; var shown := not shots.is_empty()
	if h.has("line"): score.line(story.song[int(h.line)], .2, -8.0)
	if h.has("drum"): fx.sound("odaiko", 0.0)
	if h.has("ends"): controls.say(h.ends)
	var on := func() -> void:
		if h.has("shots_end"): show_shots(h.shots_end, _step_on)
		else: _step_on()
	if not shown: on.call(); return
	_after = func() -> void:
		if went.is_valid(): went.call()
		on.call()


func _step_on() -> void:
	var k := at_part + 1
	if k >= story.parts.size(): _finish(); return
	if int(story.parts[k].land) != world.land or story.parts[k].id in ["fire", "last"]:
		# over the pass: it gets dark, and then he is there
		_black = 1.2; controls.dark = 1.0
	enter(k, true)
	if story.parts[k].id in ["fire", "last"]: enter(k, false)


func _finish() -> void:
	Save.forget(); start("title"); menu._show(menu._makers)


func _take(k: int) -> void:
	if k in cranes: return
	cranes.append(k); score.hush(); score.line(story.song[k], .15, -5.0); _keep()
	for p in _paper.duplicate():
		if p.get_meta("k") == k: _paper.erase(p); _picks(p)


## One of her cranes is found: it is seen from close by, and he bends down to it
func _picks(p: PaperCrane) -> void:
	var to := p.position - hero.position; to.y = 0.0; var u := to.normalized() if to.length() > .1 else hero.forward(); var n := Vector3(u.z, 0, -u.x)
	hero._vel = Vector3.ZERO; hero.yaw = atan2(u.x, u.z); hero.low = false; hero.kneeling = p.position.y - world.height(p.position.x, p.position.z) < 1.0
	if hero.position.distance_to(p.position) < .75: hero.position = world.slide(hero.position, u * -.5)
	var e := p.position + Vector3(0, .16, 0)
	show_shots([_pic(e + u * .95 + n * .45 + Vector3(0, .10, 0), e + u * .75 + n * .35 + Vector3(0, .06, 0), e - u * .12 + Vector3(0, .05, 0), 2.6)], p.queue_free)


## Whoever walks up to one that nobody guards takes it
func _cranes(fighting: bool) -> void:
	if fighting or hero.state != "ground" or _men.any(func(f: Ronin) -> bool: return f.hidden and f.alive()): return
	for p in _paper: if Vector2(p.position.x - hero.position.x, p.position.z - hero.position.z).length() < 1.4: _take(p.get_meta("k")); return


## Which way: nobody says it. When he has come no nearer for a while, leaves and dust blow there.
func _lead(d: float, g: Array, fighting: bool, dt: float) -> void:
	if fighting or hero.state == "climb": _idle = 0.0; _blow = 0.0; return
	if d < _nearest - .5 or d > _nearest + 13.0: _nearest = d; _idle = minf(_idle, 4.0)
	else: _idle += dt
	if _idle > (9.0 if at_part < 2 else 20.0): _idle = 0.0; _blow = 1.8; fx.sound("swing2", -18.0, .5)
	if _blow > 0.0:
		_blow -= dt; var to := Vector3(g[0] - hero.position.x, 0, g[1] - hero.position.z).normalized()
		for k in 2: fx.leaf(hero.position - to * 2.5 + Vector3(randf_range(-1.6, 1.6), randf_range(.3, 1.9), randf_range(-1.6, 1.6)), to)


## The fight he cannot win. It is over when he falls, or when his sword breaks.
func _losing(dt: float) -> void:
	if _men.any(func(f: Ronin) -> bool: return f.kind == "raizo" and f.state != "wait"): _stood += dt
	if _stood > rules.data.raizo.end and hero.state == "ground": fx.sparks(hero.position + Vector3(0, 1.2, 0), Vector3.UP, 40); fx.sound("clank", 0.0); hero.health = 0.0; hero.mend(); hero.state = "dead"; hero.play("dead", .08); hero.died.emit()


func _lost_it() -> void:
	var big: Ronin = null
	for f in _men: if f.kind == "raizo": big = f
	var a := hero.position; var b := big.position if big else a + hero.forward() * 3.0; var u := Vector3(b.x - a.x, 0, b.z - a.z).normalized(); var n := Vector3(u.z, 0, -u.x); var m := (a + b) * .5
	var pic := func(eye: Vector3, to: Vector3, at: Vector3, high: float, up: float, s: float, text: String) -> Dictionary: return { eye = [eye.x, high, eye.z], to = [to.x, high, to.z], look = [at.x, up, at.z], seconds = s, say = text }
	hero.health = 1.0; hero.mend(); hero.state = "ground"; hero.kneeling = true; hero.play("kneel", .6)
	show_shots([pic.call(a - u * 2.4 + n, a - u * 2.1 + n, b, 1.2, 1.7, 3.4, "Raizo: You stood longer than the lord did." if _stood > 50.0 else "Raizo: She said you were strong."), pic.call(m + n * 5.0, m + n * 4.4, m, 1.1, 1.1, 3.0, "Raizo: Burn it. Bring the girl.")], _step_on)


func _ends(dt: float) -> void:
	if _drown >= 0.0:
		_drown += dt
		if _drown > 1.1:
			_drown = -1.0; hero.mend(); hero.visible = true; hero.position = world.inside(hero.safe); hero.high = 0.0; hero._vel = Vector3.ZERO; hero.state = "ground"; hero.health -= 1.0; hero.t = 0.0; hero._kite.visible = false; hero.play("stance", 0.0); _at = hero.position + Vector3(0, 1.45, 0)
			if hero.health <= 0.0: begin()
	if _over >= 0.0:
		_over += dt
		if here.get("boss", false):
			if _over > 1.6: _over = -1.0; _lost_it()
		elif _over > 4.0: begin()
	var goal_ := smoothstep(2.6, 3.8, _over) if _over >= 0.0 and not here.get("boss", false) else 1.0 if _black > 0.0 else smoothstep(0.0, .8, _drown) if _drown >= 0.0 else 0.0
	controls.dark = maxf(goal_, controls.dark - dt * .7)
	_hurt = maxf(0.0, _hurt - dt * .8)
	if hero.state in ["hurt", "dead"]: _hurt = 1.0
	film.material.set_shader_parameter("hurt", _hurt)


func _sink() -> void:
	if _drown < 0.0: _drown = 0.0; hero.visible = false; hero.state = "gone"; fx.sound("thud", -4.0, .7); fx.sound("spray", 0.0, .5)


func _sounds(dt: float) -> void:
	var sky: String = here.get("sky", "Night"); var want := { "insects": 0.0 if "Storm" in sky or "Snow" in sky or _duel else .9 if hero.state != "dead" else .3, "wind": clampf(Valley.SKIES[sky][3] * .55, .2, 1.0), "rain": float("Storm" in sky) }
	var near_fire := INF
	for f: Dictionary in world._fires: near_fire = minf(near_fire, hero.position.distance_to(f.at))
	want["fire"] = clampf(1.0 - near_fire / 14.0, 0.0, 1.0)
	var water := 0.0
	for k in 8:
		var p := hero.position + Vector3(sin(k * TAU / 8), 0, cos(k * TAU / 8)) * (4.0 if k % 2 else 9.0)
		if world.kind(p.x, p.z) == Valley.Kind.WATER: water = maxf(water, .8 if k % 2 else .4)
	want["river"] = water
	if world.land == 0: want["falls"] = clampf(1.0 - Vector2(hero.position.x + 7.0, hero.position.z + 18.7).length() / 34.0, 0.0, 1.0)
	var up := alert().filter(func(f: Ronin) -> bool: return f.position.distance_to(hero.position) < 16.0).size() if at_part >= 0 else int(foe != null and foe.alive() and foe.position.distance_to(hero.position) < 7.0)
	if hero.state != "dead" and not _duel:
		# one song for every fight, and none without one. Where the last one begins to go wrong it stops
		if up and not (here.get("boss", false) and _stood > rules.data.raizo.quiet): want["battle"] = 1.0
	score.tick(want, dt)


# ---------------------------------------------------------------- horses, powder, rocks

## Beside a horse that stands there he gets on; anywhere else he jumps
func _jump() -> void:
	if not _free(): return
	if hero.state in ["ground", "air"] and not hero.weak:
		for h in _horses:
			if h.waits() and hero._flat(h) < rules.data.horse.near: _horses.erase(h); hero.mount(h); return
	hero.jump()


func _set_kegs(at: Array) -> void:
	for q in _kegs: q.queue_free()
	for q in _embers: q.fire.queue_free()
	for q in _rocks: q.queue_free()
	_kegs.clear(); _embers.clear(); _rocks.clear()
	for q: Array in at:
		var k := Keg.new(); k.position = world.inside(Vector3(q[0], 0, q[1])); k.rotation.y = q[0] * 7.0; k._drum.position.y = .32; add_child(k); _kegs.append(k)


func _powder(dt: float) -> void:
	var R: Dictionary = rules.data.keg; var men: Array = [hero] + _men.filter(func(f: Ronin) -> bool: return f.alive() and f.state != "wait")
	for q: Keg in _kegs.duplicate():
		if not q in _kegs: continue
		for a in _arrows: if a.position.distance_to(q.position + Vector3(0, .35, 0)) < .6: q.light(.12, fx)
		if q.tick(dt, _men, world, fx): _blast(q); continue
		if q._v.length() > 1.0: continue
		for f: Figure in men: # nobody walks through it
			var d := f.position - q.position; var l := Vector2(d.x, d.z).length()
			if l < .5 and l > .01 and absf(d.y) < .7 and not (f == hero and hero.state == "ride"): f.position = world.slide(f.position, Vector3(d.x, 0, d.z) / l * (.5 - l), .3)
	for e: Dictionary in _embers.duplicate():
		e.t += dt; e.wait -= dt; e.fire.left = 1.0 - smoothstep(R.burns - 3.0, R.burns, e.t) + 3.2 * exp(-e.t * 6.0)
		if e.t > R.burns: e.fire.queue_free(); _embers.erase(e); continue
		if e.t > R.burns - 2.0: continue
		var at: Vector3 = e.fire.position
		if e.wait <= 0.0 and hero.state in ["ground", "attack", "hurt"] and Vector2(hero.position.x - at.x, hero.position.z - at.z).length() < .75: e.wait = 1.6; hero.hurt(1.0, (hero.position - at + Vector3(.01, 0, 0)).normalized())
		for f: Figure in men: # they go round it
			var d := f.position - at; d.y = 0; if f != hero and d.length() < 1.5 and d.length() > .01: f.position = world.slide(f.position, d.normalized() * dt * 3.0, .3)


## What stands near is thrown through the air, the hero as well
func _blast(q: Keg) -> void:
	var R: Dictionary = rules.data.keg; var at := q.position; _kegs.erase(q); q.queue_free(); fx.blast(at); _shake = 1.0
	for o in _kegs: if o.position.distance_to(at) < R.chain: o.light(randf_range(.10, .26), fx)
	var fire := Fire.new(.75); fire.position = at; add_child(fire); _embers.append({ fire = fire, t = 0.0, wait = 1.2 })
	if _embers.size() > 3: _embers.pop_front().fire.queue_free()
	var away := func(p: Vector3) -> Vector3: var d := Vector3(p.x - at.x, 0, p.z - at.z); return d.normalized() if d.length() > .1 else Vector3.RIGHT
	for f: Ronin in _men.duplicate():
		var l := f.position.distance_to(at)
		if l > R.blast or not f.alive(): continue
		var k := 1.0 - .45 * l / float(R.blast); f.flung((away.call(f.position) as Vector3) * R.fling * k + Vector3(0, (3.6 if f.kind == "brute" else 6.0) * k, 0), R.damage, 1.0 - l / float(R.blast))
	if hero.position.distance_to(at) < R.hurts and hero.state != "dead":
		if hero.state == "dodge" and hero.step >= 0.0 and hero.step < rules.data.dodge_safe + .1: hero._push += (away.call(hero.position) as Vector3) * 4.0
		else: hero.hurt(1.0, (away.call(hero.position) as Vector3) * 1.5)
	# whoever is about has heard that
	for f in _men: if f.alive() and f.state == "wait" and not f.hidden and f.position.distance_to(at) < 26.0: f.wake(false)


## While he climbs, the men at the top send rocks down on him
func _tumble(dt: float) -> void:
	for b: Boulder in _rocks.duplicate():
		b.tick(dt, hero, world, fx, rules.data.boulder)
		if b.gone: _rocks.erase(b); b.queue_free()
	if not here.get("boulders", false) or not shots.is_empty(): return
	var up := _men.size() > 1 and _men.all(func(f: Ronin) -> bool: return f.alive() and hero._flat(f) > 4.4)
	if hero.state != "climb" or not up: _next_rock = maxf(_next_rock, .8); return
	_next_rock -= dt
	if _next_rock > 0.0: return
	# every third one comes straight at him, the others pass beside him
	var n := randi() % 3; var way := Boulder.way(world, hero.position, 0.0 if n == 0 else [1.0, -1.0].pick_random() * (.4 if n == 1 else 1.9))
	if way.size() < 9: _next_rock = .5; return
	_next_rock = rules.data.boulder.every + randf() * .7; var b := Boulder.new(way); add_child(b); _rocks.append(b); fx.sound("heavy", -9.0, .5); fx.sound("thud", -6.0, .5); Settings.rumble(.15, .3, .15)


# ---------------------------------------------------------------- the sword held, and let go

func _cut() -> void:
	# behind a man who knows of nothing this becomes a quiet end: Hero.prey
	if _free(): hero.cut()


## He walks up to a man with the sword held. The drum strikes three times, evenly; the fourth stroke is his.
func _duels(dt: float) -> void:
	controls.patient = not _duel.is_empty()
	if _duel.is_empty():
		for f in _men:
			if f.kind == "ronin" and f.state == "wait" and not f.away and not f.hidden and not (hero.low and f.unaware()) and f.position.distance_to(hero.position) < f.near + 4.0:
				controls.patient = true
				if controls.holding() > .17 and hero.state == "ground" and alert().is_empty():
					_duel = { f = f, t = 0.0, n = 0 }; f.state = "face"; f.play("e_stance", .3); hero.low = false; fx.sound("odaiko", -2.0)
				return
		return
	var f: Ronin = _duel.f; _duel.t += dt; var gap: float = rules.data.drum_gap
	hero.yaw = lerp_angle(hero.yaw, atan2(f.position.x - hero.position.x, f.position.z - hero.position.z), 1.0 - exp(-dt * 14.0)); f.yaw = hero.yaw + PI; hero.stick = Vector3.ZERO; hero.calm = true
	if _duel.n < 3 and _duel.t > 1.0 + gap * _duel.n: fx.sound("taiko", -5.0 + 2.0 * _duel.n, 1.0 - .1 * _duel.n); Settings.rumble(0.0, .25 + .15 * _duel.n, .08); _duel.n += 1
	if not f.alive() or hero.state != "ground" or f.position.distance_to(hero.position) > 12.0: _duel = {}; f.state = "wait"; f.wake()
	elif _duel.t > 1.0 + gap * 3.0 + rules.data.late: _too_late(f)


func _let_loose() -> void:
	if _duel.is_empty(): return
	var off: float = _duel.t - 1.0 - rules.data.drum_gap * 3.0; var f: Ronin = _duel.f
	if not rules.on_the_fourth(off): _too_late(f); return
	_duel = {}; hero.calm = false; hero._slide = 0.0; hero._begin("draw"); hero._slide = clampf(f.position.distance_to(hero.position) - 1.2, 0.0, 8.0); f.health = 1.0; f.state = "open"; f.t = 0.0
	fx.hold(.10, .5, .3)
	for o in _men: if o != f and o.state == "wait" and not o.hidden and o.position.distance_to(f.position) < 12.0: o.wake(false); o._think = 2.0


func _too_late(f: Ronin) -> void:
	_duel = {}; f.state = "wait"; f.wake(); f._begin("dash"); pack.next = f


# ---------------------------------------------------------------- pictures

## Short pictures without him being able to move; `then` comes after them
func show_shots(list: Array, then := Callable()) -> void:
	shots = list.duplicate(); _after = then; _shot = 0.0; controls.let_go(); controls._skip = 0.0
	if shots[0].get("say", ""): controls.say(shots[0].say, shots[0].seconds)


## A scene with people who are only there for it: `cast` (kind, at, yaw, speed in metres a second), where he stands meanwhile, and its pictures
func _scene(q: Dictionary, then: Callable) -> void:
	for c: Dictionary in q.get("cast", []):
		var f: Ronin = Rider.new() if c.kind == "rider" else Ronin.new(c.kind); add_child(f); f.ready_at(rules, world, fx, hero, world.inside(Vector3(c.at[0], 0, c.at[1])), _cast.size() + 1); f.yaw = c.yaw
		f.play("e_ride" if f is Rider else "e_idle" if f.has("e_idle") else "e_stance", 0.0); _cast.append({ who = f, speed = c.speed })
	if q.has("hero"): hero.position = world.inside(Vector3(q.hero[0], 0, q.hero[1])); hero.yaw = q.hero[2]; hero.kneeling = false
	_act(.01); show_shots(q.shots, func() -> void: _dismiss(); then.call())


func _act(dt: float) -> void:
	for c in _cast:
		var f: Ronin = c.who; f.position = world.slide(f.position, f.forward() * c.speed * dt, .4)
		if f is Rider:
			for k in (f as Rider).horse.gallop(dt, c.speed): var l := f.position.distance_to(camera.position); if l < 30.0: fx.sound("thud", lerpf(-9.0, -26.0, l / 30.0), 1.3)
			(f as Rider)._lift((f as Rider).horse.bob)
		f.advance(dt)


func _dismiss() -> void:
	for c in _cast: c.who.queue_free()
	_cast.clear()


func _show(dt: float) -> void:
	_act(dt); _shot += dt; var q: Dictionary = shots[0]; var u := clampf(_shot / q.seconds, 0.0, 1.0)
	var put := func(a: Array) -> Vector3: return Vector3(a[0], world.height(a[0], a[2]) + a[1], a[2])
	camera.position = (put.call(q.eye) as Vector3).lerp(put.call(q.to), smoothstep(0.0, 1.0, u)); camera.look_at(put.call(q.look))
	if controls.skipped(dt): shots = [q]; _shot = INF; _black = 0.0
	if _shot < q.seconds: return
	_shot = 0.0; shots.pop_front()
	if shots:
		if shots[0].get("say", ""): controls.say(shots[0].say, shots[0].seconds)
		return
	controls._skip = 0.0; controls.let_go(); _at = hero.position + Vector3(0, 1.45, 0)
	if _after.is_valid(): var then := _after; _after = Callable(); then.call()


func _camera(dt: float) -> void:
	if hero.theft and hero.theft.t < 0.0:
		var size := get_viewport().get_visible_rect().size
		if _kill.steal(rules.data.film, world, hero, _men, size.x / size.y, _room): _kill.tick(0.0, camera); return
	var near := foe != null and foe.alive() and foe.position.distance_to(hero.position) < 9.0 and hero.state in ["ground", "attack", "dodge", "hurt"] and _duel.is_empty()
	var coming := foe is Rider and (foe as Rider).coming() and foe.position.distance_to(hero.position) < 24.0 and hero.state == "ground"
	_fight = move_toward(_fight, float(near or coming), dt * 1.2)
	look.x -= controls.turn.x; look.y = clampf(look.y + controls.turn.y, -.45, 1.1)
	# with him in a fight it turns by itself, slowly, so that both are seen
	if (near or coming) and controls.turn == Vector2.ZERO:
		var to := foe.position - hero.position; var off := wrapf(atan2(to.x, to.z) - look.x, -PI, PI)
		if absf(off) > .22: look.x += clampf(off - signf(off) * .22, -1, 1) * minf(1.0, dt * 2.6)
		look.y = lerpf(look.y, .16, minf(1.0, dt * .8))
	elif hero.state in ["climb", "glide", "ride"] and controls.turn == Vector2.ZERO:
		look.x += wrapf(hero.yaw - look.x, -PI, PI) * minf(1.0, dt * .9); look.y = lerpf(look.y, .30 if hero.state == "glide" else .14 if hero.state == "ride" else -.12, minf(1.0, dt * .8))
	controls.turn = Vector2.ZERO
	# it follows him as something that has weight: where he starts, stops or is set down elsewhere it does not jerk
	var to := hero.position + Vector3(0, .95 if hero.low or hero.kneeling or hero.weak else 2.15 if hero.state == "ride" else 1.45, 0); var lag := _at - to; var gain := (_drift + lag * 20.0) * dt; _at = to + (lag + gain) * exp(-dt * 20.0); _drift = (_drift - gain * 20.0) * exp(-dt * 20.0)
	var back := -Vector3(sin(look.x) * cos(look.y), -sin(look.y), cos(look.x) * cos(look.y))
	var side := Vector3(-cos(look.x), 0, sin(look.x)) * .55; _beside = lerpf(_beside, clampf(_room(_at + side), 0.0, 1.0), 1.0 - exp(-dt * 10.0))
	var from := _at + side * _beside
	# as far back as nothing stands in between
	var more := pack.men.reduce(func(n: int, f: Ronin) -> int: return n + int(f.alive() and f.state != "wait" and f.position.distance_to(hero.position) < 9.0), 0) as int
	var want: float = FAR + .9 * _fight + .35 * clampi(more - 1, 0, 3) + (2.6 if hero.state == "glide" else 1.9 if hero.state == "ride" else 1.5 if hero.state == "climb" else .4 if hero.state == "air" else 0.0)
	# and it feels to both sides, so that it comes nearer before something is in between, and not in one jump
	var free := _behind(from, back, want); var soon := free
	for a: float in [.10, -.10, .22, -.22, .36, -.36, .52, -.52, .72, -.72]: soon = minf(soon, _behind(_at + side.rotated(Vector3.UP, a) * _beside, back.rotated(Vector3.UP, a), want, .45) + absf(a) * 1.6)
	_far = minf(free, lerpf(_far, soon, 1.0 - exp(-dt * (11.0 if soon < _far else 2.6))))
	camera.position = from + back * _far
	camera.look_at(from + back * -3.0)
	if _shake > 0.0: _shake -= dt; camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * .10 * _shake


## How far back from `from` nothing stands in the way, at most `want` metres; it looks every `step` metres
func _behind(from: Vector3, back: Vector3, want: float, step := .2) -> float:
	var shut := func(l: float) -> bool: var p := from + back * (l + .15); return _room(p) < .1 or world.height(p.x, p.z) > p.y - .25
	var free := .4
	while free < want and not shut.call(free): free += step
	if free >= want: return want
	var a := maxf(.4, free - step); var b := free
	for k in 5:
		var m := (a + b) * .5
		if shut.call(m): b = m
		else: a = m
	return a


## How free it is there for a camera: water and rock are not in its way, houses are
func _room(p: Vector3) -> float:
	return world.wall(p.x, p.z) * 2.0 if world.kind(p.x, p.z) == Valley.Kind.THING and p.y < world.height(p.x, p.z) + 3.2 else 1.0
