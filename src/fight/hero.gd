class_name Hero
extends Figure
## Isaku: walks, runs, sneaks, climbs, glides, steps aside, blocks and cuts. What he is told comes from the controls.

signal died
signal drowned

var rules: FightRules
var world: Valley
var fx: Effects
var foe: Ronin           ## whom he faces; may be null
var foes: Array[Ronin] = [] ## everybody his blade can meet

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
var most := 5.0            ## how much he can bear; every shrine adds one
var high := 0.0            ## metres above the ground
var low := false           ## bent down, going softly
var calm := false          ## nobody near: the sword is away and he does not hurry
var has_kite := false
var weak := false          ## burnt and half blind: he can only drag himself along
var kneeling := false
var safe := Vector3.ZERO   ## where he last stood well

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
var _fall := 0.0           # upwards, metres a second
var _reach := 0.0
var _spurt := 0.0          # a leap up the rock
var _kite := MeshInstance3D.new()
var _edge := PackedVector3Array() # where his blade was a moment ago


func _init() -> void:
	super("hero")
	mat.set_shader_parameter("scarf", Vector3(.74, .71, .65)) # its loose ends are what one sees of him in the dark
	_kite.mesh = load("res://assets/common/kite.res"); var m := ShaderMaterial.new(); m.shader = load("res://src/shaders/thing.gdshader"); _kite.material_override = m; _kite.visible = false; add_child(_kite)


func ready_at(r: FightRules, w: Valley, e: Effects, at: Vector3, way: float) -> void:
	rules = r; world = w; fx = e; position = at; yaw = way; most = r.data.hero_health; health = most; stamina = r.data.stamina
	play("stance"); advance(0)


func block(on: bool) -> void:
	_block = on


## A tap of the sword
func cut() -> void:
	match state:
		"attack": _queue = rules.after(move)
		"dodge": _queue = "pass"
		"ground": _begin(_opening())
		"air": pass


## The sword held down
func heavy() -> void:
	if state == "ground": _begin("cleave")
	elif state == "attack": _queue = "cleave"


func dodge() -> void:
	if state in ["climb", "glide"]: _let_go(); return
	if weak: return
	if state == "attack" and t < rules.contact(move) + .06: _queue = "dodge"
	elif state in ["ground", "attack"]: _dodge()


## A jump, a leap up the rock, or the kite
func jump() -> void:
	match state:
		"ground":
			if weak: return
			kneeling = false; state = "air"; t = 0.0; high = .02; _fall = rules.data.jump; low = false; guard = -1.0; play("air", .1); fx.sound("dodge", -14.0)
		"air":
			if has_kite and t > .22: state = "glide"; t = 0.0; play("glide", .22); fx.sound("draw", -10.0, .6); _fall = maxf(_fall, -1.0)
		"glide": _let_go()
		"climb":
			if stamina > 12.0 and _spurt <= 0.0: stamina -= 12.0; _spurt = .34; fx.sound("grunt", -16.0)


func sneak() -> void:
	if state == "ground" and not weak: low = not low; kneeling = false


func _let_go() -> void:
	if state == "climb":
		var g := world.slope(position.x, position.z); var n := Vector3(-g.x, 0, -g.y).normalized()
		_vel = n * 3.0; high = .4; _fall = 1.0
	state = "air"; t = 0.0; play("air", .15)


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
	if stamina <= 0.0 or weak: return
	low = false; kneeling = false; calm = false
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
	low = false; kneeling = false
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
	var m: Dictionary = rules.data.foe[cut_]; var l := _away_from(by)
	if state in ["dead", "exec"] or high > 1.0 and cut_ != "arrow": return FightRules.Answer.MISSED
	# a point that has gone past him, or is beside him, meets nobody
	if l < m.get("least", 0.0): return FightRules.Answer.MISSED
	var a := rules.answer(cut_, l, guard, step, front, stamina)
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
			health -= m.get("damage", 1); soak = minf(.7, soak + .3); guard = -1.0; _push = n * 5.5; _queue = ""
			fx.blood(position + Vector3(0, 1.2, 0), n, .8); fx.sound("cut", -3.0); fx.sound("ouch", -5.0); fx.hold(.08, .25, .5); Settings.rumble(.7, 1.0, .25)
			t = 0.0; step = -1.0; low = false; kneeling = false
			if state in ["climb", "glide", "air"] and health > 0.0: _let_go(); return a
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
		"air", "glide": _fly(dt); return
		"climb": _climb(dt); return
		"exec":
			if t > .9: _settle()
	if _rest > R.stamina_wait: stamina = minf(R.stamina, stamina + R.stamina_back * dt)
	_push *= exp(-dt * 7.0)
	var to := world.slide(position, (go + _push) * dt)
	for f in foes:
		if not f.alive() or f.hidden: continue
		var d := to - f.position; d.y = 0
		if d.length() < .8 and d.length() > .01: to = world.slide(f.position + d.normalized() * .8, Vector3.ZERO)
	# the ground falls away under him, or he walks up against rock
	if state == "ground" and stick.length() > .5 and not weak:
		var p := position + stick.normalized() * .75
		if world.kind(p.x, p.z) == Valley.Kind.ROCK and world.height(p.x, p.z) > position.y + .35: _reach += dt
		else: _reach = 0.0
		if _reach > .16 and stamina > 10.0: _grab(p); advance(dt); return
	if state == "ground" and world.wall(to.x, to.z) > .3: safe = to
	position = to
	mat.set_shader_parameter("soak", soak); mat.set_shader_parameter("gore", gore)
	advance(dt); _through(dt)


## His blade goes through what stands in its way: bamboo and cloth
func _through(dt: float) -> void:
	if state != "attack" or absf(t - rules.contact(move)) > .16: _edge.clear(); return
	var now := blade()
	if _edge and _edge[1].distance_to(now[1]) > rules.data.cuts_from * dt:
		for q in world.cut(_edge, now):
			var way := (now[1] - _edge[1]).normalized()
			if q.what == "cloth": fx.sound("dodge", -8.0, .7); continue
			fx.sound("block", -5.0, .6); fx.hold(.02); Settings.rumble(.3, .1, .06)
			for k in 9: fx.leaf(q.at + Vector3(randf_range(-.4, .4), randf_range(0, 2.2), randf_range(-.4, .4)), way * .3)
	_edge = now


func _grab(p: Vector3) -> void:
	_reach = 0.0; state = "climb"; t = 0.0; high = 0.0; low = false; _spurt = 0.0; position = Vector3(p.x, world.height(p.x, p.z), p.z); play("climb", .18); fx.sound("step", -8.0)


## On the rock: the stick goes up, down and across, and it costs strength
func _climb(dt: float) -> void:
	var g := world.slope(position.x, position.z); var steep := g.length(); var up := Vector3(g.x, 0, g.y).normalized() if steep > .01 else forward()
	yaw += clampf(wrapf(atan2(up.x, up.z) - yaw, -PI, PI), -7.0 * dt, 7.0 * dt)
	_spurt -= dt; var v: float = rules.data.climb * (3.4 if _spurt > 0.0 else 1.0)
	# up is towards the rock, whichever way the picture looks; across is across
	var side := Vector3(-up.z, 0, up.x); var rise := stick.dot(up); var across := stick.dot(side)
	if _spurt > 0.0: rise = 1.0
	var go := up * rise * v / sqrt(1.0 + steep * steep) + side * across * v * .8
	var moving := stick.length() > .15 or _spurt > 0.0
	if moving: stamina -= rules.data.climb_cost * dt * (.4 if rise < -.2 else 1.0)
	# hanging still he gets his breath back, slowly
	else: stamina = minf(rules.data.stamina, stamina + rules.data.cling_back * dt)
	_rest = 0.0
	var to := position + go * dt
	match world.kind(to.x, to.z):
		Valley.Kind.THING: to = position
		Valley.Kind.WATER: drowned.emit(); return
		Valley.Kind.FREE:
			to = world.inside(to, .4); position = position.lerp(Vector3(to.x, world.height(to.x, to.z), to.z), .5); state = "ground"; t = 0.0; _vel = up * 1.5; play("stance", .25); advance(dt); return
	position = Vector3(to.x, world.height(to.x, to.z), to.z)
	play("climb" if moving else "cling", .2, clampf(stick.length() * 1.1 * (2.0 if _spurt > 0.0 else 1.0), .3, 2.2) if moving else 1.0)
	_foot += dt * float(moving)
	if _foot > .55: _foot = 0.0; fx.sound("step", -15.0, 1.2)
	if stamina <= 0.0: _let_go()
	advance(dt)


## In the air, falling or under the kite
func _fly(dt: float) -> void:
	var R := rules.data; var glide := state == "glide"
	if glide:
		_vel = _vel.lerp((stick.normalized() if stick.length() > .2 else forward()) * R.glide * (1.0 if stick.length() > .2 else .8), 1.0 - exp(-dt * 1.7)); _fall = lerpf(_fall, -R.glide_sink, 1.0 - exp(-dt * 3.0))
	else:
		_vel = _vel.lerp(stick * maxf(3.4, _vel.length()), 1.0 - exp(-dt * 1.6)); _fall -= R.gravity * dt
	var way := atan2(_vel.x, _vel.z)
	if _vel.length() > .6: yaw += clampf(wrapf(way - yaw, -PI, PI), -5.0 * dt, 5.0 * dt)
	var y := position.y + _fall * dt; var to := position + _vel * dt
	var here := world.kind(to.x, to.z)
	if here == Valley.Kind.THING and y < world.height(to.x, to.z) + 3.0 or absf(to.x) > 82.0 or absf(to.z) > 82.0: to = position; _vel *= -.1
	var h := world.height(to.x, to.z)
	position = Vector3(to.x, maxf(y, h), to.z); high = position.y - h; _kite.visible = glide
	# the first time the wind opens it for him: so he finds out that he has it
	if not glide and has_kite and _fall < -10.5 and high > 3.0: state = "glide"; t = 0.0; play("glide", .22); fx.sound("draw", -10.0, .6)
	if y <= h and _fall <= 0.0 or y < h - .4:
		_kite.visible = false; high = 0.0
		match world.kind(to.x, to.z):
			Valley.Kind.WATER: drowned.emit(); return
			Valley.Kind.ROCK:
				if stamina > 8.0: _grab(position)
				else: _vel = -Vector3(world.slope(to.x, to.z).x, 0, world.slope(to.x, to.z).y).normalized() * 4.0; high = .05; _fall = 0.0
			_:
				position = world.inside(position, .35); state = "ground"; t = 0.0; fx.sound("step", -5.0); fx.sound("thud", -14.0)
				if _fall < -13.0: health -= 1.0; state = "hurt"; play("hurt", .05); fx.sound("ouch", -6.0); if health <= 0.0: state = "dead"; play("dead", .08); died.emit()
				else: play("stance", .12)
	mat.set_shader_parameter("hidden", _slots() - 1)
	advance(dt)


func _slots() -> int:
	return int(_info.slots)


## Comes up behind somebody who does not know that he is there
func quiet(f: Ronin) -> void:
	state = "exec"; t = 0.0; low = false; yaw = atan2(f.position.x - position.x, f.position.z - position.z); position = world.slide(f.position - forward() * 1.15, Vector3.ZERO)
	play("riposte", .1, 1.0, 0.0, true); f.fall_quietly(self)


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
	var run := hurry and l > .6 and stamina > 0.0 and guard < 0.0 and not weak
	if run: low = false
	if l > .15: kneeling = false
	var ease_: float = R.calm if calm else 1.0
	var v: float = 0.0 if l < .08 else R.guard_walk * l if guard >= 0.0 else 1.25 * l if weak else R.sneak * l if low else R.sprint * lerpf(1.0, ease_, .6) if run else lerpf(R.walk, R.run * ease_, smoothstep(.45, .95, l)) * minf(1.0, l * 2.2)
	if run: stamina -= R.sprint_cost * dt; _rest = 0.0
	_vel = _vel.lerp(stick.normalized() * v, 1.0 - exp(-dt * 10.0))
	var way := yaw
	if guard >= 0.0 or l < .08:
		if near: way = _to_foe()
	else: way = atan2(stick.x, stick.z)
	yaw += clampf(wrapf(way - yaw, -PI, PI), -11.0 * dt, 11.0 * dt)
	if _turned < .32: return Vector3.ZERO
	var s := _vel.length()
	mat.set_shader_parameter("hidden", _slots() - 1 if (calm or low or weak) and guard < 0.0 else -1)
	if guard >= 0.0: play("guard", .08)
	elif kneeling: play("kneel", .5)
	elif low or weak: play("sneak_f" if s > .3 else "sneak", .25, clampf(s / 2.0, .5, 1.3) if s > .3 else 1.0)
	elif s < .35: play("sheathed" if calm else "stance", .22)
	elif s < 3.2: play("slow", .2, s / 2.23)
	elif s < 6.3: play("walk_f", .16, s / 5.31)
	else: play("run", .14, s / 8.1)
	_foot += s * dt
	if s > .8 and _foot > (.78 if s < 3.2 else 1.35):
		_foot = 0.0; fx.sound("step", -26.0 if low else -17.0 if s < 3.2 else -11.0)
	return _vel


func _attack(dt: float) -> Vector3:
	mat.set_shader_parameter("hidden", -1)
	var c: Dictionary = rules.data.hero[move]
	var at := rules.contact(move)
	yaw += clampf(wrapf(_aim - yaw, -PI, PI), -18.0 * dt, 18.0 * dt)
	if t - dt < at - .06 and t >= at - .06: fx.sound(c.sound, -7.0)
	if not _hit and t >= at:
		_hit = true
		for f: Ronin in foes.duplicate():
			if f.alive() and not f.hidden and absf(f.position.y - position.y) < 1.6 and rules.reaches(move, _away_from(f), wrapf(atan2(f.position.x - position.x, f.position.z - position.z) - yaw, -PI, PI)): f.struck(self, move)
	if _queue and t > rules.follow(move):
		var q := _queue; _queue = ""
		if q == "dodge": state = "ground"; _dodge()
		else: _begin(q)
		return Vector3.ZERO
	if t > rules.contact(move) + .12 and _block: _settle(); return Vector3.ZERO
	if t > rules.length(move) or t > rules.follow(move) and stick.length() > .5: _settle()
	return Basis(Vector3.UP, yaw) * Vector3(0, 0, _slide / at) if t < at else Vector3.ZERO
