# PROTOTYPE - NOT FOR PRODUCTION
class_name Sandbox
extends Node3D
## The sandbox: people with every skill they have learned so far, a yard full of things, and tools to try them with.
## Mouse, keyboard, controller and touch. See README.md; H shows the keys.

const TOOLS: Array = [["Choose / go", "Click somebody to choose them (Shift: more), then click where to go"], ["Push", "Pushes them away from you"], ["Hit", "A blow right there"], ["Throw rock", "At somebody or somewhere"], ["Shoot arrow", "At somebody or somewhere"], ["Set on fire", "A part of somebody, or a new camp fire on the ground"], ["Wound", "Worse with every click, then healed"], ["Take a limb", "Cuts the arm or leg off there"], ["Drag", "Hold and move"], ["Put right", "Whole again and on their feet"], ["Attack...", "Those chosen go for the one you click"]]
enum T { CHOOSE, PUSH, HIT, ROCK, ARROW, FIRE, WOUND, LIMB, DRAG, HEAL, ATTACK }
const NAMES: Array[String] = ["Ada", "Bo", "Cid", "Dot", "Eli", "Fay", "Gus", "Ivy", "Jun", "Kit", "Lou", "Mo", "Ned", "Ola", "Pim", "Rae", "Sol", "Tam", "Uma", "Vic"]
const SLOWS: Array[float] = [1.0, .5, .25, .1]
const TICK := 1.0 / 60                  ## the yard always goes on by this much, however fast the pictures come
const MOST := 4                         ## ticks in one picture; a device that cannot keep up gets slower, not rougher
const HELP := """
  MOUSE  Left: use the tool.  Drag left or right: turn the view.  Wheel: nearer, farther.  Middle: move the view
  TOUCH  Tap: use the tool.  One finger: turn.  Two fingers: move, pinch to zoom, twist to turn.  Tap somebody twice: follow them
         Thumb stick: moves the view; while you follow somebody it leads them, push it all the way to run
  KEYS  1 to 9, 0: tools.  W A S D: move the view.  Arrow keys: lead the one who is chosen (Shift: run)
         Space: pause.  T: slow motion.  F: follow.  R: run.  J: jump.  C: climb.  Tab: next one.  N: new one.  Delete: remove.  U: hide buttons
  CONTROLLER  Left stick: lead (left trigger: run).  Right stick: view.  A: jump.  B: crawl or stand.  X: use the tool at the middle of the screen
         Y: climb.  Shoulder buttons: other one.  D-pad: tool, zoom.  Start: pause.  Back: slow motion
"""

var yard := Yard.new()
var men: Array[YardMan] = []
var chosen: Array[YardMan] = []
var draw: YardDraw
var tool := T.CHOOSE
var power := 1.0
var speed := 1.0
var paused := false
var follows := false
var run := false
var brawl := false                      ## everybody fights whoever is nearest
var blades_cut := false
var by_hand := true                     ## false: somebody else calls step()
var camera := Camera3D.new()
var target := Vector3(0, .8, 1.0)       ## where the camera looks
var turn := .5
var tilt := .55
var far := 9.0

var _learned := LivingMover.known()
var _born := 0
var _press := Vector2.INF
var _moved := false
var _moved_at := 0.0
var _touches := {}                      # finger -> where it is, for those that began on the yard
var _finger := -1                       # the one that turns the view
var _on_stick := -1
var _thumb := Vector2.ZERO              # the stick on the screen
var _tapped := 0.0                      # when the finger came down
var _last_tap := [null, -9.0]           # [whom, when]
var _pan := Vector2.ZERO                # how fast the view slides, metres a second
var _spin := Vector2.ZERO               # goes on turning a little after the finger is gone
var _touch: SandboxTouch                # null: played with a mouse or a controller
var _dragged: YardMan
var _drag_far := 0.0
var _ms := 0.0
var _left := 0.0                       # time that has not made a whole tick yet
var _now := 0.0
var _led: YardMan                       # by the stick
var _buttons := {}
var _say := Label.new()
var _hint := Label.new()
var _help: PanelContainer
var _ui := Control.new()
var _columns: Array[ScrollContainer] = []  # tools, orders
var _row := HBoxContainer.new()


func _ready() -> void:
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 38, 0); sun.shadow_enabled = true; sun.light_energy = .5 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0; sun.directional_shadow_max_distance = 45.0; add_child(sun)
	var w := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(.66, .70, .74); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.92, .95, 1.0); e.ambient_light_energy = .45; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; w.environment = e; add_child(w)
	draw = YardDraw.new(yard); add_child(draw); camera.fov = 48; add_child(camera); camera.make_current(); _panels(); spawn(Vector3(-1, 0, 2.0)); spawn(Vector3(1.4, 0, 1.2)); chosen = [men[0]]; look(1.0)
	if DisplayServer.is_touchscreen_available(): _by_touch()


# ---------------------------------------------------------------- people

## Somebody new. Each one is built differently
func spawn(at: Vector3) -> YardMan:
	var b: Array = TrainingRoom.BUILDS[_born % TrainingRoom.BUILDS.size()]; var n := NAMES[_born % NAMES.size()] + ("" if _born < NAMES.size() else str(_born / NAMES.size() + 1)); _born += 1
	# not where somebody stands already
	for k in 40:
		var busy := yard.wall(at.x, at.z, at.y) < .4
		for o in men: busy = busy or Vector2(o.man.at.x - at.x, o.man.at.z - at.z).length() < .8
		if not busy: break
		at += Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * .45
	at.x = clampf(at.x, -Yard.HALF_X + 1.0, Yard.HALF_X - 1.0); at.z = clampf(at.z, -Yard.HALF_Z + 1.0, Yard.HALF_Z - 1.0); var m := YardMan.new(yard, at, b, n, _learned, _born); _join(m); men.append(m); m.others = men; return m


func _join(m: YardMan) -> void:
	m.tick(.001); m.fight.landed.connect(_blow.bind(m))
	m.arrows.hit.connect(func(what: ArrowSense.Wound) -> void: if what.stuck: draw.spray(what.where, .8, Color(.60, .03, .03)))


## `m` has hit somebody
func _blow(what: String, on: LivingMover, at: Vector3, place: String, m: YardMan) -> void:
	if what == "clash": draw.spray(at, 1.2, Color(1, .85, .4), 1.6); return
	if not what in ["cut", "sweep", "thrust"]: return
	draw.spray(at, 1.4, Color(.60, .03, .03))
	if blades_cut and what != "thrust" and place in ["arm", "forearm", "hand", "thigh", "shin", "foot"] and randf() < .5:
		for o in men: if o.man == on: _sever(o, at, LivingMover._flat_(on.at - m.man.at).normalized() * 1.5)


func remove(m: YardMan) -> void:
	men.erase(m); chosen.erase(m)
	for o in men: if o.foe == m: o.foe = null; o.orders.clear()
	if _led == m: _led = null


## The same one, whole again
func heal(m: YardMan, at_home := false) -> void:
	var o := m.restored(at_home); _join(o); men[men.find(m)] = o; o.others = men
	if m in chosen: chosen[chosen.find(m)] = o
	for q in men: if q.foe == m: q.foe = o
	if _led == m: _led = o


## Whoever was chosen, or everybody
func _those() -> Array[YardMan]: return chosen.duplicate() if chosen else men.duplicate()


## Goes on by one picture
func step(dt: float) -> void:
	var t := Time.get_ticks_usec(); var bodies := []
	if brawl: _pair()
	for k in men.size():
		var m := men[k]; bodies.append(m.man)
		m.tick(dt)
		while m.arrows.things.size() > 24: m.arrows.things.remove_at(0)
	yard.tick(dt, bodies); _ms = lerpf(_ms, (Time.get_ticks_usec() - t) / 1000.0, .05)
	if not by_hand: draw.show_all(men, chosen, dt)


## Everybody goes for whoever is nearest and still stands
func _pair() -> void:
	for m in men:
		if m.man.dead or m.fight.out > 0.0 or m.foe and not m.foe.man.dead and m.foe.fight.out <= 0.0: continue
		var best: YardMan; var least := 1e9
		for o in men:
			if o == m or o.man.dead or o.fight.out > 0.0: continue
			var d := o.man.at.distance_to(m.man.at) + 3.0 * men.filter(func(q: YardMan) -> bool: return q != m and q.foe == o).size()
			if d < least: least = d; best = o
		if best: m.attack(best)


# ---------------------------------------------------------------- the camera

func _process(dt: float) -> void:
	if not by_hand: return
	_keys(dt)
	if not paused: go_on(dt * speed)
	look(1.0 - exp(-dt * 8.0)); _status()


## Whole ticks for the time that has passed; what is left over is shown between the last two
func go_on(dt: float) -> void:
	_left = minf(_left + dt, TICK * MOST); var n := 0
	while _left >= TICK: _left -= TICK; n += 1; step(TICK)
	_now += n * TICK
	if n: draw.show_all(men, chosen, n * TICK); draw.keep(_now, men)
	draw.between(_now - TICK + _left)


func look(much: float) -> void:
	if follows and chosen: target = target.lerp(draw.middle(chosen[0]), much)
	var at := target + Vector3(sin(turn) * cos(tilt), sin(tilt), cos(turn) * cos(tilt)) * far
	# only while it goes with somebody does it come nearer to keep them in sight; the stick just slides it along
	if follows and chosen: at = _free(at)
	at.y = maxf(at.y, yard.low(at.x, at.z) + .25); camera.position = at; camera.look_at(target)


## Not behind or inside the tower or a wall
func _free(at: Vector3) -> Vector3:
	for o in yard.solids:
		if o.round or o in yard.movers or minf(o.half.x, o.half.y) < .3 or o.top < 1.0: continue
		var box := AABB(Vector3(o.at.x - o.half.x, o.base, o.at.y - o.half.y), Vector3(o.half.x * 2, o.top - o.base, o.half.y * 2)).grow(.2); var hit: Variant = box.intersects_segment(target, at)
		if hit and not box.has_point(target): at = target.lerp(hit, .97)
	return at


## A new angle; the view never goes under the ground or over the top
func orbit(by: Vector2) -> void: turn -= by.x; tilt = clampf(tilt + by.y, .05, 1.5)


func zoom(by: float) -> void: far = clampf(far * by, 1.8, 40.0)


## Everything at once, or back to where you were
func overview() -> void:
	if far > 30.0: far = 9.0; tilt = .45; return
	follows = false; target = Vector3(0, 0, 1); far = 36.0; tilt = .95; _press_state()


func _keys(dt: float) -> void:
	var pad := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if pad.length() > .18: turn -= pad.x * dt * 2.4; tilt = clampf(tilt + pad.y * dt * 1.8, .05, 1.5)
	if _finger < 0: orbit(_spin * dt); _spin *= exp(-dt * 7.0)
	var leads := follows and not chosen.is_empty(); var go := _held(KEY_A, KEY_D, KEY_W, KEY_S) + (Vector2.ZERO if leads else _thumb)
	if go and follows: follows = false; _press_state()
	_pan = _pan.lerp(go.limit_length(1.0) * (1.5 + far * .5), 1.0 - exp(-dt * 12.0)) if go or _pan.length() > .02 else Vector2.ZERO
	if not follows: target += Vector3(_pan.x, 0, _pan.y).rotated(Vector3.UP, turn) * dt
	# not to the very edge: behind it is only sky
	target.x = clampf(target.x, 3.0 - Yard.HALF_X, Yard.HALF_X - 3.0); target.z = clampf(target.z, 3.0 - Yard.HALF_Z, Yard.HALF_Z - 3.0)
	# the left stick or the arrow keys lead the one who is chosen
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() < .2: stick = Vector2.ZERO
	stick += _held(KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN) + (_thumb if leads else Vector2.ZERO)
	if _led and (not stick or not chosen or _led != chosen[0]): _led.steer = Vector3.INF; _led = null
	if stick and chosen:
		if not _led: _led = chosen[0]; _led.orders.clear(); _led.foe = null
		var fast := 3.1 if Input.is_physical_key_pressed(KEY_SHIFT) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > .4 or run or _thumb.length() > .92 else 1.4; _led.steer = Vector3(stick.x, 0, stick.y).limit_length(1.0).rotated(Vector3.UP, turn) * fast


static func _held(l: Key, r: Key, u: Key, d: Key) -> Vector2: return Vector2(float(Input.is_physical_key_pressed(r)) - float(Input.is_physical_key_pressed(l)), float(Input.is_physical_key_pressed(d)) - float(Input.is_physical_key_pressed(u)))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed: _finger_down(e)
	elif e.device == InputEvent.DEVICE_ID_EMULATION: return
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: far = maxf(1.8, far * .9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: far = minf(40.0, far * 1.1)
		elif e.button_index == MOUSE_BUTTON_LEFT: _left_button(e)
	elif e is InputEventMouseMotion:
		if _dragged: _dragged.carry_to = camera.project_position(e.position, _drag_far)
		elif e.button_mask & MOUSE_BUTTON_MASK_MIDDLE: _slide(e.relative)
		elif e.button_mask & MOUSE_BUTTON_MASK_RIGHT or _press != Vector2.INF and (_moved or e.position.distance_to(_press) > 14.0): _moved = true; turn -= e.relative.x * .006; tilt = clampf(tilt + e.relative.y * .006, .05, 1.5)
	elif e is InputEventKey and e.pressed and not e.echo: _key(e)
	elif e is InputEventJoypadButton and e.pressed: _pad(e.button_index)


## A finger that came down on the yard stays with the yard, whatever it passes over
func _input(e: InputEvent) -> void:
	if e is InputEventScreenDrag and _touches.has(e.index): _finger_moves(e); get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and e.index == _on_stick: _thumb = _touch.pull(e.position); get_viewport().set_input_as_handled()
	elif e is InputEventScreenTouch and not e.pressed: _finger_up(e)
	elif e is InputEventScreenTouch and (_on_stick >= 0 or _finger >= 0):
		# Godot's buttons only know the first finger
		for b: Button in _buttons.values(): if b.is_visible_in_tree() and b.get_global_rect().has_point(e.position): b.pressed.emit(); get_viewport().set_input_as_handled(); return


func _finger_down(e: InputEventScreenTouch) -> void:
	if not _touch: _by_touch()
	if _on_stick < 0 and _touch.takes(e.position): _on_stick = e.index; _thumb = _touch.pull(e.position); return
	_touches[e.index] = e.position; _spin = Vector2.ZERO
	if _touches.size() > 1: _finger = -1; _moved = true; _drop(); return
	_finger = e.index; _press = e.position; _moved = false; _tapped = Time.get_ticks_msec() / 1000.0
	if tool == T.DRAG: _grab(e.position)


func _finger_moves(e: InputEventScreenDrag) -> void:
	var was: Vector2 = _touches[e.index]; _touches[e.index] = e.position; var screen := get_viewport().get_visible_rect().size
	if _touches.size() == 1:
		if _dragged: _moved = true; _dragged.carry_to = camera.project_position(e.position, _drag_far); return
		if not _moved and e.position.distance_to(_press) < 12.0: return
		# across the screen is half way round
		var by := (e.position - was) * PI / minf(screen.x, screen.y * 1.6)
		if _moved: orbit(by); _spin = _spin.lerp((by / maxf(get_process_delta_time(), .008)).limit_length(5.0), .4)
		_moved = true; _moved_at = Time.get_ticks_msec() / 1000.0; return
	if _touches.size() > 2: return
	# two fingers hold the ground: it stays under them
	var other := Vector2.ZERO
	for k: int in _touches: if k != e.index: other = _touches[k]
	var a := was - other; var b := e.position - other
	if a.length() > 20.0 and b.length() > 20.0: zoom(a.length() / b.length()); turn += a.angle_to(b)
	if follows and chosen: return
	var by := (e.position - was) * .5 * 2.0 * far * tan(deg_to_rad(camera.fov * .5)) / screen.y; target -= Vector3(by.x, 0, by.y / maxf(sin(tilt), .35)).rotated(Vector3.UP, turn)


func _finger_up(e: InputEventScreenTouch) -> void:
	if e.index == _on_stick: _on_stick = -1; _thumb = Vector2.ZERO; _touch.pull(Vector2.INF); return
	if not _touches.erase(e.index): return
	var now := Time.get_ticks_msec() / 1000.0
	if _dragged: _drop()
	elif not _moved and not e.canceled and now - _tapped < .6: _tap(e.position, now)
	elif now - _moved_at > .08: _spin = Vector2.ZERO
	_finger = -1


func _tap(at: Vector2, now: float) -> void:
	var whom: YardMan = pick(at).man
	if tool == T.CHOOSE and whom and whom == _last_tap[0] and now - _last_tap[1] < .5: chosen = [whom]; follows = true; far = minf(far, 6.0); _press_state()
	else: use(at)
	_last_tap = [whom, now]


## The fingers have their own buttons, stick and sizes from here on
func _by_touch() -> void:
	_touch = SandboxTouch.new(self); _press_state()


func _slide(by: Vector2) -> void: follows = false; _press_state(); target -= Vector3(by.x, 0, by.y).rotated(Vector3.UP, turn) * far * .0014


func _left_button(e: InputEventMouseButton) -> void:
	if e.pressed:
		_press = e.position; _moved = false
		if tool == T.DRAG: _grab(e.position)
		return
	if _press != Vector2.INF and not _moved and not _dragged: use(e.position, e.shift_pressed)
	_press = Vector2.INF; _drop()


func _key(e: InputEventKey) -> void:
	match e.physical_keycode:
		KEY_SPACE: paused = not paused
		KEY_J: command("Jump")
		KEY_C: command("Climb")
		KEY_F: _follow()
		KEY_N: command("Add one")
		KEY_DELETE: command("Remove")
		KEY_TAB: _next_one(1)
		KEY_H: _help.visible = not _help.visible
		KEY_T: _slower()
		KEY_R: run = not run
		KEY_U: _ui.visible = not _ui.visible
		_: if e.physical_keycode >= KEY_0 and e.physical_keycode <= KEY_9: tool = (e.physical_keycode - KEY_1 if e.physical_keycode > KEY_0 else 9) as T
	_press_state()


func _pad(b: int) -> void:
	match b:
		JOY_BUTTON_A: command("Jump")
		JOY_BUTTON_B: command("Stand" if chosen and chosen[0].man.posture != LivingMover.Posture.UPRIGHT else "Crawl")
		JOY_BUTTON_X: use(get_viewport().get_visible_rect().size * .5)
		JOY_BUTTON_Y: command("Climb")
		JOY_BUTTON_LEFT_SHOULDER: _next_one(-1)
		JOY_BUTTON_RIGHT_SHOULDER: _next_one(1)
		JOY_BUTTON_DPAD_LEFT: tool = posmod(tool - 1, TOOLS.size()) as T
		JOY_BUTTON_DPAD_RIGHT: tool = posmod(tool + 1, TOOLS.size()) as T
		JOY_BUTTON_DPAD_UP: far = maxf(1.8, far * .8)
		JOY_BUTTON_DPAD_DOWN: far = minf(40.0, far * 1.25)
		JOY_BUTTON_START: paused = not paused
		JOY_BUTTON_BACK: _slower()
		JOY_BUTTON_RIGHT_STICK: _follow()
		JOY_BUTTON_LEFT_STICK: run = not run
	_press_state()


func _follow() -> void:
	follows = not follows
	if follows and chosen.is_empty() and men: chosen = [men[0]]


func _slower() -> void: speed = SLOWS[(SLOWS.find(speed) + 1) % SLOWS.size()]


func _next_one(by: int) -> void:
	if men: chosen = [men[posmod(men.find(chosen[0]) + by if chosen else 0, men.size())]]; follows = true


# ---------------------------------------------------------------- the tools

## What is there on the screen: { man (null: nobody), hit (see ArrowSense.strike), at (INF: nothing) }
func pick(screen: Vector2) -> Dictionary:
	var from := camera.project_ray_origin(screen); var way := camera.project_ray_normal(screen); var o := { man = null, hit = {}, at = Vector3.INF }; var p := from
	for k in 900:
		p += way * .06
		if absf(p.x) > Yard.HALF_X or absf(p.z) > Yard.HALF_Z: continue
		var y := yard.ground(p.x, p.z, p.y - Yard.STEP_UP + .10)
		if p.y <= y: o.at = Vector3(p.x, y, p.z); break
		if yard.wall(p.x, p.z, p.y - Yard.STEP_UP) < 0.0: o.at = p; break
	var least: float = from.distance_to(o.at) + .3 if o.at != Vector3.INF else 60.0
	for m in men:
		var s := ArrowSense.strike(m.man, from, from + way * least)
		if s and from.distance_to(s.at) < least: least = from.distance_to(s.at); o.man = m; o.hit = s; o.at = s.at
	return o


## Uses the tool there
func use(screen: Vector2, more := false) -> void:
	var o := pick(screen)
	if o.at != Vector3.INF: apply(o.man, o.at, o.hit, LivingMover._flat_(camera.project_ray_normal(screen)).normalized(), more)


## The tool on `m` (null: on the ground) at `at`; `way`: away from the one who uses it
func apply(m: YardMan, at: Vector3, hit: Dictionary, way: Vector3, more := false) -> void:
	var w := _wound_of(hit) if m else -1
	match tool:
		T.CHOOSE:
			if not m: send(at)
			elif not more: chosen = [m]
			elif m in chosen: chosen.erase(m)
			else: chosen.append(m)
		T.ROCK: throw("rock", at, m, 14.0 * sqrt(power))
		T.ARROW: throw("arrow", at, m, 42.0 * sqrt(power))
		T.FIRE:
			if m: m.fire.flames.light(m.man, _nearest_part(m, at), minf(.4 * power, 1.0), -way)
			elif yard.fires.size() < 12: yard.fires.append(LivingFlames.fire(at, .35 * sqrt(power))); draw.hearth(at)
	if not m: return
	match tool:
		T.PUSH: m.man.push(at, way * 3.2 * power)
		T.HIT:
			m.man.push(at, way * 5.0 * power); m.man.wounds[w] = minf(1.0, m.man.wounds[w] + .15 * power); m.fight.spirit -= .12 * power; m.fight._after(m.man, false, way, 2.6 * power, w)
		T.WOUND: m.man.wounds[w] = 0.0 if m.man.wounds[w] >= .99 else minf(1.0, m.man.wounds[w] + .5)
		T.LIMB: _sever(m, at, way * 1.5)
		T.HEAL: heal(m)
		T.ATTACK: for q in _those(): q.attack(m)


static func _wound_of(s: Dictionary) -> int: return 2 if s.place in ["head", "neck"] else 3 if s.side < 0 or s.place == "back" else (0 if s.place in ["shoulder", "arm", "forearm", "hand"] else 4) + int(s.side)


static func _nearest_part(m: YardMan, at: Vector3) -> int:
	var best := 1; var least := 1e9
	for q in 18: var d := m.fire.flames.middle[q].distance_to(at); if d < least: least = d; best = q
	return best


## The limb that is nearest, at the joint that is nearest
func _sever(m: YardMan, at: Vector3, push: Vector3) -> void:
	var best := -1; var level := 1; var least := .40; var p := m.man.body.points; var joints := [[LimbSense.ALL, 0], [LimbSense.MIDDLE, 1], [LimbSense.END, 2]]
	for q in 4: for j: Array in joints:
		var d := p[LimbSense.CHAINS[q][j[1]]].distance_to(at) + (.10 if j[1] == 0 else 0.0)
		if d < least and m.limbs.lost[q] < j[0]: least = d; best = q; level = j[0]
	if best >= 0: draw.spray(at, 2.0, Color(.55, .02, .02)); m.limbs.lose(m.man, LimbSense.NAMES[best], level, push)


## An arrow or a stone from where you look, so that it comes down at `at`
func throw(what: String, at: Vector3, m: YardMan, fast: float) -> void:
	var from := camera.position + Vector3.DOWN * .25; var way := at - from
	if way.length() > 14.0: from = at - way.normalized() * 14.0; way = at - from
	var t := way.length() / fast; var least := 1e9
	# it belongs to whoever it is meant for; without anybody, to the one who is nearest
	if not m: for q in men: var h := q.hips(); var d := Geometry3D.get_closest_point_to_segment(h, from, at).distance_to(h); if d < least: least = d; m = q
	if m: m.arrows.shoot(from, way / t + Vector3.UP * .5 * 9.81 * t, what)


func _grab(screen: Vector2) -> void:
	var o := pick(screen); var least := 1e9
	if not o.man: return
	_dragged = o.man
	for k in LivingBody.TIP: var d: float = _dragged.man.body.points[k].distance_to(o.at); if d < least: least = d; _dragged.carried = k
	_drag_far = (o.at - camera.position).dot(-camera.basis.z); _dragged.carry_to = o.at


func _drop() -> void:
	if _dragged: _dragged.carried = -1
	_dragged = null


## Those who are chosen go there, side by side
func send(at: Vector3) -> void:
	var those := _those()
	for k in those.size(): those[k].order({ do = "go", at = at + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * .75 * sqrt(k), run = run })


## What the buttons at the right say
func command(what: String) -> void:
	for m in _those():
		match what:
			"Stop": m.order({ do = "stay" }); brawl = false
			"Stand": m.order({ do = "posture", posture = LivingMover.Posture.UPRIGHT })
			"Sit": m.order({ do = "posture", posture = LivingMover.Posture.SITTING })
			"Crawl": m.order({ do = "posture", posture = LivingMover.Posture.CRAWLING })
			"Jump": m.man.jump(.35)
			"Climb": m.order({ do = "climb", climb = nearest_climb(m) })
			"Balance": m.order({ do = "cross", beam = 0 })
			"Swim": m.order({ do = "swim" })
			"Assault course": m.order({ do = "go", at = Vector3(-21.6, 0, 13.5), run = true }); m.order({ do = "course" }, true)
			"Sword": m.fight.sword = not m.fight.sword
			"Put right": heal(m)
	match what:
		"Remove": for m in chosen.duplicate(): remove(m)
		"Add one": chosen = [spawn(LivingMover._flat_(target))]
		"Add five": for k in 5: spawn(LivingMover._flat_(target))
		"All fight":
			brawl = not brawl
			if not brawl: for m in men: m.order({ do = "stay" })
	_press_state()


func nearest_climb(m: YardMan) -> int:
	var best := 0; var least := 1e9
	for k in yard.climbs.size(): var c := yard.climbs[k]; var d: float = (c.foot + Vector3.UP * (float(c.top) if m.man.at.y > 1.0 else 0.0)).distance_to(m.man.at); if d < least: least = d; best = k
	return best


# ---------------------------------------------------------------- buttons

func _panels() -> void:
	var layer := CanvasLayer.new(); add_child(layer); layer.add_child(_ui); _ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; var look_ := Theme.new(); look_.default_font_size = 17; _ui.theme = look_
	var left := _column(false); left.add_child(_title("Tools"))
	for k in TOOLS.size(): _button(left, TOOLS[k][0], func() -> void: tool = k as T, TOOLS[k][1], true)
	var s := HSlider.new(); s.min_value = .4; s.max_value = 2.2; s.step = .1; s.value = 1.0; s.custom_minimum_size = Vector2(150, 30); s.focus_mode = Control.FOCUS_NONE; s.value_changed.connect(func(v: float) -> void: power = v); left.add_child(_title("Strength")); left.add_child(s)
	var right := _column(true); right.add_child(_title("Orders"))
	for n: String in ["Stop", "Stand", "Sit", "Crawl", "Jump", "Climb", "Balance", "Swim", "Assault course", "Sword", "All fight"]: _button(right, n, command.bind(n), "", n == "All fight")
	var row := _row; _ui.add_child(row); row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 10); row.grow_horizontal = Control.GROW_DIRECTION_BOTH; row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_button(row, "Pause", func() -> void: paused = not paused, "Space", true); _button(row, "Slow", _slower, "T", true); _button(row, "Follow", _follow, "F", true); _button(row, "Run", func() -> void: run = not run, "R", true)
	for n: String in ["Add one", "Add five", "Remove"]: _button(row, n, command.bind(n))
	_button(row, "Everybody", func() -> void: chosen = men.duplicate(), "Choose them all"); _button(row, "Limbs off", func() -> void: blades_cut = not blades_cut, "Swords can cut off arms and legs", true); _button(row, "Deadly", func() -> void: for m in men: m.fight.deadly = not m.fight.deadly, "Swords can kill", true)
	_button(row, "Names", func() -> void: draw.names = not draw.names, "What each one thinks"); _button(row, "Help", func() -> void: _help.visible = not _help.visible, "H")
	for l: Label in [_say, _hint]:
		_ui.add_child(l); l.add_theme_color_override("font_color", Color(.08, .08, .10)); l.add_theme_color_override("font_outline_color", Color(1, 1, 1, .8)); l.add_theme_constant_override("outline_size", 6); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 10 if l == _say else 36); l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help = PanelContainer.new(); _ui.add_child(_help); var t := Label.new(); t.text = HELP; _help.add_child(t); _help.set_anchors_and_offsets_preset(Control.PRESET_CENTER); _help.grow_horizontal = Control.GROW_DIRECTION_BOTH; _help.grow_vertical = Control.GROW_DIRECTION_BOTH; _help.visible = false; _press_state()


func _column(at_right: bool) -> VBoxContainer:
	var s := ScrollContainer.new(); _columns.append(s); _ui.add_child(s); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.mouse_filter = Control.MOUSE_FILTER_STOP; s.anchor_bottom = 1.0; s.offset_top = 8; s.offset_bottom = -64; s.anchor_left = float(at_right); s.anchor_right = float(at_right); s.offset_left = -180.0 if at_right else 8.0; s.offset_right = -8.0 if at_right else 180.0
	var v := VBoxContainer.new(); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_theme_constant_override("separation", 4); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(v); return v


static func _title(t: String) -> Label: var l := Label.new(); l.text = t; l.add_theme_color_override("font_color", Color(.08, .08, .10)); return l


func _button(to: Control, text: String, does: Callable, tip := "", stays := false) -> void:
	var b := Button.new(); b.text = text; b.tooltip_text = tip; b.toggle_mode = stays; b.focus_mode = Control.FOCUS_NONE; b.mouse_filter = Control.MOUSE_FILTER_PASS if to is VBoxContainer else Control.MOUSE_FILTER_STOP; b.custom_minimum_size = Vector2(0, 38); b.pressed.connect(func() -> void: does.call(); _press_state()); to.add_child(b); _buttons[text] = b


func _press_state() -> void:
	if not _buttons.has("Help"): return
	for k in TOOLS.size(): (_buttons[TOOLS[k][0]] as Button).set_pressed_no_signal(k == tool)
	for q: Array in [["Pause", paused], ["Slow", speed < 1.0], ["Follow", follows], ["Run", run], ["All fight", brawl], ["Limbs off", blades_cut], ["Deadly", men.any(func(m: YardMan) -> bool: return m.fight.deadly)]]: (_buttons[q[0]] as Button).set_pressed_no_signal(q[1])
	_buttons["Slow"].text = "Slow" if speed >= 1.0 else "Slow x" + str(speed); _hint.text = TOOLS[tool][1]
	if _touch: _touch.show_state()


func _status() -> void: _say.text = "%d people%s   %d pictures a second   %.1f ms for them%s" % [men.size(), ", chosen: " + ", ".join(chosen.map(func(m: YardMan) -> String: return m.name)) if chosen else "", Engine.get_frames_per_second(), _ms, ""]
