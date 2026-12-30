class_name Hero
extends Figure
## The farmer: walks, runs, steps aside, blocks and cuts. What he is told comes from the controls.

signal died

var rules: FightRules
var world: FarmWorld
var fx: Effects
var foe: Ronin           ## whom he faces; may be null

var stick := Vector3.ZERO  ## where he shall go, in the world, no longer than 1
var hurry := false
var health := 5.0
var stamina := 100.0
var state := "ground"
var t := 0.0
var move := ""
var guard := -1.0          ## seconds since the block was raised
var step := -1.0           ## seconds since a step began
var soak := 0.0
var gore := 0.0

var _block := false
var _vel := Vector3.ZERO
var _push := Vector3.ZERO
var _queue := ""
var _hit := false
var _slide := 0.0
var _rest := 9.0
var _turned := 9.0         ## seconds since he turned a cut aside
var _aim := 0.0
var _foot := 0.0


func _init() -> void:
	super("hero")


func ready_at(r: FightRules, w: FarmWorld, e: Effects, at: Vector3, way: float) -> void:
	rules = r; world = w; fx = e; position = at; yaw = way; health = r.data.hero_health; stamina = r.data.stamina
	play("stance"); advance(0)


func block(on: bool) -> void:
	_block = on


## A tap of the sword
func cut() -> void:
	match state:
		"attack": _queue = rules.after(move)
		"dodge": _queue = "pass"
		"ground": _begin(_opening())


## The sword held down
func heavy() -> void:
	if state == "ground": _begin("cleave")
	elif state == "attack": _queue = "cleave"


func dodge() -> void:
	if state == "attack" and t < rules.contact(move) + .06: _queue = "dodge"
	elif state in ["ground", "attack"]: _dodge()


func _opening() -> String:
	if _turned < 1.0: return "riposte"
	if hurry and _vel.length() > 5.5: return "lunge"
	return "l1"


func _away() -> float:
	return Vector2(foe.position.x - position.x, foe.position.z - position.z).length() if foe and foe.alive() else INF


func _to_foe() -> float:
	return atan2(foe.position.x - position.x, foe.position.z - position.z)


func _begin(m: String) -> void:
	var c: Dictionary = rules.data.hero[m]
	if stamina <= 0.0: return
	stamina -= c.cost; _rest = 0.0; state = "attack"; move = m; t = 0.0; _hit = false; _queue = ""; guard = -1.0; step = -1.0
	_aim = atan2(stick.x, stick.z) if stick.length() > .3 else yaw
	_slide = .35
	var d := _away()
	# he goes for the man in front of him unless he is plainly told to go elsewhere
	if d < 6.0 and (stick.length() < .3 or absf(wrapf(_to_foe() - _aim, -PI, PI)) < 1.2):
		_aim = _to_foe(); _slide = clampf(d - 1.35, 0.0, c.slide)
	play(c.get("clip", m), .07, 1.0, 0.0, true)


func _dodge() -> void:
	if stamina <= 0.0: return
	stamina -= rules.data.dodge_cost; _rest = 0.0; state = "dodge"; t = 0.0; step = 0.0; _queue = ""; guard = -1.0
	var way := yaw + PI if stick.length() < .2 else atan2(stick.x, stick.z)
	if _away() < 7.0: yaw = _to_foe()
	elif stick.length() >= .2: yaw = way
	var a := wrapf(way - yaw, -PI, PI)
	play("dodge_f" if absf(a) < .8 else "dodge_b" if absf(a) > 2.4 else "dodge_l" if a > 0 else "dodge_r", .06, 1.0, 0.0, true)
	fx.sound("dodge", -9.0)


## A cut of the enemy arrives. Gives back what became of it.
func struck(by: Ronin, cut_: String) -> FightRules.Answer:
	var way := atan2(by.position.x - position.x, by.position.z - position.z)
	var front := absf(wrapf(way - yaw, -PI, PI)) < 1.3
	var a := rules.answer(cut_, _away_from(by), guard, step, front, stamina)
	var n := (position - by.position); n.y = 0; n = n.normalized()
	var at := blade()[0].lerp(blade()[1], .45)
	match a:
		FightRules.Answer.PARRIED, FightRules.Answer.PERFECT:
			var fine := a == FightRules.Answer.PERFECT
			fx.sparks(at, n, 34 if fine else 22); fx.sound("parry", -2.0); fx.hold(rules.data.hit_stop * (2.6 if fine else 1.8), .45 if fine else 0.0, .4)
			Settings.rumble(.6, .5, .12); yaw = way; _turned = 0.0; state = "ground"; play("riposte", .04, 1.0, 0.0, true); _vel = Vector3.ZERO
		FightRules.Answer.BLOCKED:
			stamina -= rules.data.block_cost; _rest = 0.0; _push = n * rules.data.block_push
			fx.sparks(at, n, 10); fx.sound("block", -4.0); fx.hold(.03); Settings.rumble(.4, .1, .08)
		FightRules.Answer.HIT:
			health -= 1; soak = minf(.7, soak + .3); guard = -1.0; _push = n * 5.5; _queue = ""
			fx.blood(position + Vector3(0, 1.2, 0), n, .8); fx.sound("cut", -3.0); fx.sound("ouch", -5.0); fx.hold(.08, .25, .5); Settings.rumble(.7, 1.0, .25)
			t = 0.0; step = -1.0
			if health <= 0.0: state = "dead"; play("dead", .08); died.emit()
			else: state = "hurt"; play("hurt", .05, 1.0, 0.0, true)
	return a


func _away_from(by: Ronin) -> float:
	return Vector2(by.position.x - position.x, by.position.z - position.z).length()


func tick(dt: float) -> void:
	t += dt; _rest += dt; _turned += dt
	var R := rules.data
	if step >= 0.0: step += dt
	var go := Vector3.ZERO
	match state:
		"ground": go = _walk(dt)
		"attack": go = _attack(dt)
		"dodge":
			go = carried(time, time + dt) / maxf(dt, .0001)
			if t > .3 and _queue == "pass": _begin("pass")
			elif t > .42: _settle()
		"hurt":
			if t > .36: _settle()
	if _rest > R.stamina_wait: stamina = minf(R.stamina, stamina + R.stamina_back * dt)
	_push *= exp(-dt * 7.0)
	var to := world.slide(position, (go + _push) * dt)
	if foe and foe.alive():
		var d := to - foe.position; d.y = 0
		if d.length() < .8 and d.length() > .01: to = world.slide(foe.position + d.normalized() * .8, Vector3.ZERO)
	position = to
	mat.set_shader_parameter("soak", soak); mat.set_shader_parameter("gore", gore)
	advance(dt)


func _settle() -> void:
	state = "ground"; step = -1.0; t = 0.0
	var q := _queue; _queue = ""
	if q == "dodge": _dodge()
	elif q == "cleave": _begin("cleave")
	elif q == "l1": _begin(_opening())


func _walk(dt: float) -> Vector3:
	var R := rules.data
	if _block and _turned > .25: guard = maxf(0.0, guard) + (dt if guard >= 0.0 else 0.0)
	else: guard = -1.0
	var near := _away() < 8.0
	var l := stick.length()
	var run := hurry and l > .6 and stamina > 0.0 and guard < 0.0
	var v: float = 0.0 if l < .08 else R.guard_walk * l if guard >= 0.0 else R.sprint if run else lerpf(R.walk, R.run, smoothstep(.45, .95, l)) * minf(1.0, l * 2.2)
	if run: stamina -= R.sprint_cost * dt; _rest = 0.0
	_vel = _vel.lerp(stick.normalized() * v, 1.0 - exp(-dt * 10.0))
	var way := yaw
	if guard >= 0.0 or l < .08:
		if near: way = _to_foe()
	else: way = atan2(stick.x, stick.z)
	yaw += clampf(wrapf(way - yaw, -PI, PI), -11.0 * dt, 11.0 * dt)
	if _turned < .32: return Vector3.ZERO
	var s := _vel.length()
	if guard >= 0.0: play("guard", .08)
	elif s < .35: play("stance", .22)
	elif s < 3.2: play("slow", .2, s / 2.23)
	elif s < 6.3: play("walk_f", .16, s / 5.31)
	else: play("run", .14, s / 8.1)
	_foot += s * dt
	if s > .8 and _foot > (.78 if s < 3.2 else 1.35):
		_foot = 0.0; fx.sound("step", -17.0 if s < 3.2 else -11.0)
	return _vel


func _attack(dt: float) -> Vector3:
	var c: Dictionary = rules.data.hero[move]
	var at := rules.contact(move)
	yaw += clampf(wrapf(_aim - yaw, -PI, PI), -18.0 * dt, 18.0 * dt)
	if t - dt < at - .06 and t >= at - .06: fx.sound(c.sound, -7.0)
	if not _hit and t >= at:
		_hit = true
		if foe and foe.alive() and rules.reaches(move, _away(), wrapf(_to_foe() - yaw, -PI, PI)): foe.struck(self, move)
	if _queue and t > rules.follow(move):
		var q := _queue; _queue = ""
		if q == "dodge": state = "ground"; _dodge()
		else: _begin(q)
		return Vector3.ZERO
	if t > rules.contact(move) + .12 and _block: _settle(); return Vector3.ZERO
	if t > rules.length(move) or t > rules.follow(move) and stick.length() > .5: _settle()
	return Basis(Vector3.UP, yaw) * Vector3(0, 0, _slide / at) if t < at else Vector3.ZERO
