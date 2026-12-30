extends Node3D
## The first test in Godot: the farm at night, the farmer, and one swordsman after another.
## The browser version in prototypes/ stays the measure for how it should look and feel.

const FAR := 2.4

var rules := FightRules.new()
var world := FarmWorld.new()
var fx := Effects.new(world)
var hero := Hero.new()
var foe: Ronin
var controls := Controls.new()
var menu := Menu.new()
var camera := Camera3D.new()
var film := ColorRect.new()
var look := Vector2.ZERO    ## yaw and pitch
var manual := false         ## a test moves the clock itself

var _men: Array[Ronin] = []
var _wait := 0.0
var _count := 0
var _far := FAR
var _at := Vector3.ZERO
var _fight := 0.0
var _hurt := 0.0
var _over := -1.0
var _lost := 0.0


func _ready() -> void:
	Keys.lay(); Settings.read(); Settings.apply(get_viewport()); rules.mode = Settings.values.mode
	process_mode = PROCESS_MODE_PAUSABLE
	add_child(world); add_child(fx); add_child(hero); add_child(camera)
	camera.fov = 52; camera.near = .08; camera.far = 260; camera.make_current()
	var canvas := CanvasLayer.new(); add_child(canvas)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new(); m.shader = load("res://src/shaders/film.gdshader"); film.material = m
	canvas.add_child(film); canvas.add_child(controls); canvas.add_child(menu)
	m.set_shader_parameter("linear", float(get_viewport().use_hdr_2d))
	if get_viewport().use_hdr_2d: m.set_shader_parameter("key", .80)
	controls.pause.connect(_halt); menu.restarted.connect(begin); menu.resumed.connect(_on)
	menu.changed.connect(func() -> void: rules.mode = Settings.values.mode; world.quality(); world.look(camera.position, true))
	Input.joy_connection_changed.connect(func(_d: int, there: bool) -> void: if not there: _halt())
	_on()
	controls.hero = hero; controls.rules = rules; controls.camera = camera
	controls.cut.connect(hero.cut); controls.heavy.connect(hero.heavy); controls.dodge.connect(hero.dodge)
	hero.died.connect(func() -> void: _over = 0.0)
	begin()


func _halt() -> void:
	controls.let_go(); menu.open()


func _on() -> void:
	if not Settings.phone() and DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	# another window in front, or the console's own menu: the fight waits
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not manual: _halt()


func begin() -> void:
	for f in _men: f.queue_free()
	_men.clear(); foe = null; _count = 0; _over = -1.0; _wait = 0.0; fx.clear()
	var way := 2.2
	hero.ready_at(rules, world, fx, world.slide(world.start, Vector3.ZERO), way)
	hero.state = "ground"; hero.soak = 0.0; hero.gore = 0.0; hero.guard = -1.0; hero.step = -1.0
	look = Vector2(way, .12); _at = hero.position + Vector3(0, 1.45, 0)
	_come(6.5)
	_camera(1.0)
	world.look(camera.position, true)


## A new man walks in from where he is to be seen, and only from where he can come straight to him
func _come(away: float) -> void:
	var at := world.slide(hero.position, -hero.forward() * 2.0)
	for k in 72:
		var a := look.x + (k % 24 + 1) / 2 * (1 if k % 2 else -1) * TAU / 24
		var p: Vector3 = hero.position + Vector3(sin(a), 0, cos(a)) * away * (1.0 - .3 * (k / 24))
		if world.wall(p.x, p.z) > .8 and world.clear(p, hero.position): at = p; break
	at.y = world.height(at.x, at.z)
	foe = Ronin.new(); add_child(foe); foe.ready_at(rules, world, fx, hero, at, _count); _count += 1
	foe.fell.connect(func() -> void: _wait = rules.data.next_foe)
	_men.append(foe)
	if _men.size() > 4: _men.pop_front().queue_free()
	hero.foe = foe; controls.foe = foe


func _process(dt: float) -> void:
	if not manual: tick(dt)


## One picture's worth of the game
func tick(dt: float) -> void:
	dt = minf(dt, .05)
	var f := Vector3(sin(look.x), 0, cos(look.x)); var r := Vector3(-f.z, 0, f.x)
	hero.stick = r * controls.stick.x + f * controls.stick.y; hero.hurry = controls.hurry; hero.block(controls.blocking)
	hero.tick(dt)
	for m in _men: m.tick(dt)
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0: _come(13.0)
	# he can lose his way when the farmer climbs off somewhere: then another comes
	_lost = _lost + dt if foe.alive() and hero.state != "dead" and not world.clear(foe.position, hero.position) else 0.0
	if _lost > 7.0:
		_lost = 0.0; _men.erase(foe); foe.queue_free(); _come(13.0)
	if _over >= 0.0:
		_over += dt
		if _over > 4.0: begin()
	controls.dark = smoothstep(2.6, 3.8, _over) if _over >= 0.0 else maxf(0.0, controls.dark - dt * .7)
	_hurt = maxf(0.0, _hurt - dt * .8)
	if hero.state in ["hurt", "dead"]: _hurt = 1.0
	film.material.set_shader_parameter("hurt", _hurt)
	RenderingServer.global_shader_parameter_set("walker", hero.position)
	RenderingServer.global_shader_parameter_set("walker2", foe.position)
	fx.drums(foe.alive() and hero.state != "dead" and foe.position.distance_to(hero.position) < 7.0, dt)
	_camera(dt); world.look(camera.position)


func _camera(dt: float) -> void:
	var near := foe != null and foe.alive() and foe.position.distance_to(hero.position) < 9.0
	_fight = move_toward(_fight, float(near), dt * 1.2)
	look.x -= controls.turn.x; look.y = clampf(look.y + controls.turn.y, -.25, .9)
	# with him in a fight it turns by itself, slowly, so that both are seen
	if near and controls.turn == Vector2.ZERO:
		var to := foe.position - hero.position; var off := wrapf(atan2(to.x, to.z) - look.x, -PI, PI)
		if absf(off) > .22: look.x += clampf(off - signf(off) * .22, -1, 1) * minf(1.0, dt * 2.6)
		look.y = lerpf(look.y, .16, minf(1.0, dt * .8))
	controls.turn = Vector2.ZERO
	_at = _at.lerp(hero.position + Vector3(0, 1.45, 0), 1.0 - exp(-dt * 11.0))
	var back := -Vector3(sin(look.x) * cos(look.y), -sin(look.y), cos(look.x) * cos(look.y))
	var side := Vector3(-cos(look.x), 0, sin(look.x)) * .55
	var from := _at + side * minf(1.0, maxf(0.0, world.wall(_at.x + side.x, _at.z + side.z)) * 2.0)
	# as far back as nothing stands in between
	var want := FAR + .9 * _fight; var free := .4
	while free < want:
		var p := from + back * (free + .15)
		if world.wall(p.x, p.z) < .22 or world.height(p.x, p.z) > p.y - .25: break
		free += .12
	free = minf(free, want)
	_far = free if free < _far else lerpf(_far, free, 1.0 - exp(-dt * 3.0))
	camera.position = from + back * _far
	camera.look_at(from + back * -3.0)
