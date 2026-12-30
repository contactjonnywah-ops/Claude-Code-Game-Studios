class_name Ronin
extends Figure
## The swordsman who waits for him: comes near, circles, guards, cuts, and dies.

signal fell

var rules: FightRules
var world: FarmWorld
var fx: Effects
var hero: Hero
var health := 4.0
var state := "stalk"
var t := 0.0
var cut := ""
var guard := false
var nth := 0               ## which of the four manners he has

var _think := 1.4
var _lax := .5
var _side := 1.0
var _swap := 2.0
var _vel := Vector3.ZERO
var _push := Vector3.ZERO
var _struck := false
var _soak := 0.0
var _count := 0
var _open := 1.25
var _pool := 0.0


func _init() -> void:
	super("ronin")


func ready_at(r: FightRules, w: FarmWorld, e: Effects, h: Hero, at: Vector3, n: int) -> void:
	rules = r; world = w; fx = e; hero = h; position = at; nth = n; health = r.data.foe_health
	yaw = atan2(h.position.x - at.x, h.position.z - at.z)
	for q: Array in [["robe", Vector3(.37, .355, .34) * [1.0, .62, .8, .45][n % 4]], ["pants", Vector3(.207, .2, .215)], ["trim", Vector3(.111, .096, .096)], ["hair", Vector3(.13, .11, .11)], ["scarf", Vector3(.5, .48, .45)], ["seed", float(n % 4)]]:
		mat.set_shader_parameter(q[0], q[1])
	play("e_stance"); advance(0)


func alive() -> bool:
	return health > 0.0


## Seconds into his cut, or below zero when he is not cutting: the closing ring asks for it
func cutting() -> float:
	return t if state == "attack" and not _struck else -1.0


func _begin(c: String) -> void:
	state = "attack"; cut = c; t = 0.0; _struck = false; guard = false
	play("e_" + c, .14, 1.0, 0.0, true)


func struck(by: Hero, move: String) -> void:
	var m: Dictionary = rules.data.hero[move]
	var n := position - by.position; n.y = 0; n = n.normalized()
	var mine := state == "attack" and not _struck
	if guard and state in ["stalk", "clash"] and not m.get("heavy", false):
		var at := blade()[0].lerp(blade()[1], .5)
		fx.sparks(at, n, 16); fx.sound("clank", -3.0); fx.hold(rules.data.hit_stop * .8); Settings.rumble(.4, .1, .08)
		state = "clash"; t = 0.0; _push = n * 2.4; play("e_clash", .04, 1.0, 0.0, true)
		return
	# cut down in the last moment before his own blow: it counts double
	var late: bool = mine and rules.foe_contact(cut) - t < rules.data.counter_time * rules.data.modes[rules.mode].time
	health -= m.damage * (2 if late else 1)
	_soak = minf(.8, _soak + .3 + .1 * m.damage)
	var heavy: bool = m.get("heavy", false)
	var side := n + Vector3.UP * .35 + Basis(Vector3.UP, by.yaw) * Vector3(1 if move in ["l1", "pass", "riposte"] else -1, 0, 0) * .7
	fx.blood(position + Vector3(0, 1.25, 0), side, (1.6 if health <= 0 else 1.0) * (1.3 if heavy else 1.0))
	fx.flick(by.blade(), side)
	fx.sound("sever" if health <= 0 and heavy else "cut", -2.0); fx.sound("spray", -9.0)
	by.gore = minf(.6, by.gore + .08 * m.damage); Settings.rumble(.3, .5, .10)
	guard = false; t = 0.0; _push = n * (3.6 if heavy else 2.2)
	if health <= 0.0:
		state = "dead"; _push = Vector3.ZERO; fx.sound("die", -5.0)
		fx.hold(rules.data.hit_stop * 2.0, .5 if heavy else .3, .35)
		play(m.dies, .06, 1.0, rules.contact(move), true)
		fell.emit()
	else:
		fx.sound("hurt", -8.0); fx.hold(rules.data.hit_stop * (1.5 if late else 1.0))
		state = "open" if heavy or late else "reel"; _open = .8
		play("e_open" if state == "open" else "e_reel", .05, 1.0, 0.0, true)


func tick(dt: float) -> void:
	t += dt
	var R := rules.data
	var to := hero.position - position; to.y = 0
	var l := to.length(); var face := atan2(to.x, to.z)
	var go := Vector3.ZERO
	var turn := func(q: float) -> void: yaw += clampf(wrapf(face - yaw, -PI, PI), -q * dt, q * dt)
	match state:
		"stalk": turn.call(6.0); go = _stalk(dt, l)
		"attack": go = _attack(dt, l, turn)
		"clash":
			turn.call(5.0)
			if t > .22:
				if l < 3.0 and randf() < .55: _begin("back")
				else: _settle()
		"reel":
			if t > .5: _settle()
		"open":
			if t > _open: _settle()
		"dead":
			go = carried(time, time + dt) / maxf(dt, .0001)
			# what runs out of him
			if t > 1.2 and _pool < 1.0:
				_pool += dt * .5
				if fmod(_pool, .12) < dt * .5: fx.blot(position.x + randf_range(-.35, .35), position.z + randf_range(-.35, .35), .3 + _pool * .7)
	_push *= exp(-dt * 6.0)
	position = world.slide(position, (go + _push) * dt, .3)
	mat.set_shader_parameter("soak", _soak)
	advance(dt)


func _settle() -> void:
	state = "stalk"; t = 0.0
	_think = randf_range(.9, 1.9) * rules.data.modes[rules.mode].think; _lax = 0.0
	guard = randf() < .5


func _stalk(dt: float, l: float) -> Vector3:
	var R := rules.data; var s: float = R.foe_speed
	_think -= dt; _lax -= dt; _swap -= dt
	if _lax <= 0.0: _lax = randf_range(.6, 1.5); guard = randf() < R.foe_guard and l < 4.5
	if _swap <= 0.0: _swap = randf_range(1.4, 3.4); _side = [1.0, -1.0, 0.0].pick_random()
	var want := Vector3.ZERO; var clip_ := "e_stance"
	if hero.state == "dead": want = Vector3.ZERO
	elif l > 3.8: want = forward() * (2.4 if l < 6 else 3.6) * s; clip_ = "e_walk_f"
	elif l < 2.3: want = forward() * -1.7 * s; clip_ = "e_walk_b"
	elif _side != 0.0: want = Basis(Vector3.UP, yaw) * Vector3(_side * 1.1, 0, 0); clip_ = "e_walk_l" if _side > 0 else "e_walk_r"
	_vel = _vel.lerp(want, 1.0 - exp(-dt * 7.0))
	play(clip_ if _vel.length() > .25 else "e_stance", .25, clampf(_vel.length() / R.foe_walk, .5, 1.7) if clip_ != "e_stance" else 1.0)
	if _think < 0.0 and l < 4.6 and hero.state != "dead":
		var mine: Array = R.cuts[nth % 4]
		_begin(mine[_count % mine.size()]); _count += 1
	return _vel


func _attack(dt: float, l: float, turn: Callable) -> Vector3:
	var m: Dictionary = rules.data.foe[cut]; var at := rules.foe_contact(cut)
	if t < at - .13: turn.call(7.0)
	if t - dt < at - .36 and t >= at - .36: fx.sound("kiai" if not m.parry else "grunt", -7.0)
	if t - dt < at - .05 and t >= at - .05: fx.sound("swing2", -8.0)
	if not _struck and t >= at:
		_struck = true
		match hero.struck(self, cut):
			FightRules.Answer.PARRIED, FightRules.Answer.PERFECT:
				state = "open"; t = 0.0; _open = rules.data.open_time; _push = -forward() * 2.1; guard = false; fx.sound("hurt", -12.0)
				play("e_open", .05, 1.0, 0.0, true)
				return Vector3.ZERO
	if t > rules.foe_length(cut):
		if m.has("next") and l < 4.0: _begin(m.next)
		else: _settle()
	# he comes in with the blow
	return forward() * (7.5 if t > at - .28 else 2.1) if t < at and l > 1.6 else Vector3.ZERO
