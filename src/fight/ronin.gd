class_name Ronin
extends Figure
## Whoever stands in his way: swordsman, spearman, archer, the man with the board, the hammer, the
## sickle, or Raizo. What sets them apart is written in assets/data/fight.json under `kinds`.

signal fell
signal woke
signal looses(by: Ronin)

const NEAR := 7.5          ## metres at which he comes, unless the story says otherwise

var rules: FightRules
var world: Valley
var fx: Effects
var hero: Hero
var pack: Pack             ## who may strike now; null: he always may
var kind := "ronin"
var known: Dictionary      ## his entry under `kinds`
var health := 4.0
var state := "stalk"
var t := 0.0
var cut := ""
var guard := false
var nth := 0               ## which of the four manners he has
var cuts: Array = []
var near := NEAR           ## metres at which he comes
var away := false          ## expects nobody: he has to see or hear him first
var looks := false
var sits := false
var hidden := false        ## lies in the grass
var mounted := false       ## on a horse: he takes no turn among those on foot
var named := false         ## somebody the story knows
var heard := 0.0           ## 1: he knows
var shy := 0.0             ## seconds in which he gives ground
var draw := 0.0            ## 1: the string is all the way back
var body: LivingBody       ## his weight and muscles, after a blow; null: he is a recording
var hat: WornHat           ## with the body; stays behind when it has come off

var _think := 1.4
var _lax := .5
var _side := 1.0
var _swap := 2.0
var _vel := Vector3.ZERO
var _push := Vector3.ZERO
var _struck := false
var _soak := 0.0
var _taken := 0            # cuts in a row that he had no answer to
var _count := 0
var _open := 1.25
var _pool := 0.0
var _face := 0.0
var _boards := 0
var _rest := 0.8
var _size := 1.0
var _gear: Array[Transform3D] = []     # what he carries, seen from the part it hangs on
var _on: Array[int] = []
var _ease := 0.0                       # 1: the recording has him back
var _knees := 9.0                      # seconds since a blow that brings him to his knee


func _init(what := "ronin") -> void:
	kind = what
	super(_body(what))


static func _body(what: String) -> String:
	return { "archer": "bow", "rider": "ronin" }.get(what, what)


func ready_at(r: FightRules, w: Valley, e: Effects, h: Hero, at: Vector3, n: int) -> void:
	rules = r; world = w; fx = e; hero = h; position = at; nth = n; known = r.data.kinds[kind]
	health = r.data.foe_health if kind == "ronin" else known.health
	cuts = known.get("cuts", r.data.cuts[n % 4]); _boards = int(known.get("wall", 0)); _count = n
	yaw = atan2(h.position.x - at.x, h.position.z - at.z); _face = yaw; _size = known.get("size", 1.0); scale = Vector3.ONE * _size
	var robe: Vector3 = Vector3(known.robe[0], known.robe[1], known.robe[2]) if known.has("robe") else Vector3(.37, .355, .34) * [1.0, .62, .8, .45][n % 4]
	for q: Array in [["robe", robe], ["pants", Vector3(.207, .2, .215)], ["trim", Vector3(.111, .096, .096)], ["hair", Vector3(.13, .11, .11)], ["scarf", Vector3(.5, .48, .45)], ["seed", float(n % 4)]]:
		mat.set_shader_parameter(q[0], q[1])
	play("e_stance"); advance(0)


## He is there, and nothing has begun
func waits(face: float) -> void:
	state = "wait"; yaw = face; _face = face; heard = 0.0
	play("e_sit" if sits and has("e_sit") else "e_idle" if has("e_idle") else "e_stance", 0.0, randf_range(.85, 1.1), randf() * 1.5)
	visible = not hidden


func alive() -> bool:
	return health > 0.0


## Whether he has yet to notice him
func unaware() -> bool:
	return state == "wait" and not hidden and (away and heard < 1.0 or hero.low and absf(_off()) > 1.6)


func _off() -> float:
	return wrapf(atan2(hero.position.x - position.x, hero.position.z - position.z) - yaw, -PI, PI)


func wake(loud := true) -> void:
	if state != "wait": return
	state = "stalk"; t = 0.0; heard = 1.0; hidden = false; visible = true; _think = randf_range(.7, 1.6)
	play("e_stance", .3)
	if loud: fx.sound("kiai", -8.0)
	woke.emit()


## Seconds into his cut, or below zero when he is not cutting: the closing ring asks for it
func cutting() -> float:
	return t if state == "attack" and not _struck else -1.0


func _begin(c: String) -> void:
	state = "attack"; cut = c; t = 0.0; _struck = false; guard = false
	play("e_" + rules.data.foe[c].get("clip", c), .14, 1.0, 0.0, true)


## The end nobody else hears
func fall_quietly(by: Hero) -> void:
	health = 0.0; state = "dead"; t = 0.0; _push = Vector3.ZERO; yaw = by.yaw + PI; _soak = .6
	fx.blood(position + Vector3(0, 1.3, 0), by.forward(), .7); fx.sound("stab", -8.0); fx.hold(.05, .35, .5)
	if _loose(): _drop(position + Vector3(0, 1.3, 0), by.forward() * rules.data.body.quiet, true)
	else: play("e_die3", .08, 1.0, .35, true)
	fell.emit()


func struck(by: Hero, move: String) -> void:
	var m: Dictionary = rules.data.hero[move]
	var n := position - by.position; n.y = 0; n = n.normalized()
	var mine := state == "attack" and not _struck
	var heavy: bool = m.get("heavy", false)
	if state == "wait": wake(false)
	# nobody lets himself be cut to pieces: after two he has his blade in the way again
	if state == "reel" and not heavy and _taken >= (1 if kind == "duelist" else 2): guard = true; state = "clash"; _taken = 0
	if guard and state in ["stalk", "clash"] and absf(_off()) < 1.3 and (not heavy or _boards > 0):
		var at := blade()[0].lerp(blade()[1], .5) if _boards == 0 else position + Vector3(0, 1.1, 0) - n * .5
		if heavy:
			_boards -= 1; fx.sound("heavy", -2.0); Settings.rumble(.6, .8, .15)
			if _boards == 0: _opened(1.6, n)
			return
		fx.sparks(at, -n, 16); fx.sound("clank" if _boards == 0 else "thud", -3.0); fx.hold(rules.data.hit_stop * .8); Settings.rumble(.4, .1, .08)
		state = "clash"; t = 0.0; _push = n * 2.4; play("e_clash", .04, 1.0, 0.0, true)
		return
	# cut down in the last moment before his own blow: it counts double
	var late: bool = mine and rules.foe_contact(cut) - t < rules.data.counter_time * rules.data.modes[rules.mode].time
	health -= m.damage * (2 if late else 1)
	_soak = minf(.8, _soak + .3 + .1 * m.damage)
	var side := n + Vector3.UP * .35 + Basis(Vector3.UP, by.yaw) * Vector3(1 if move in ["l1", "pass", "riposte"] else -1, 0, 0) * .7
	fx.blood(position + Vector3(0, 1.25, 0), side, (1.6 if health <= 0 else 1.0) * (1.3 if heavy else 1.0))
	fx.flick(by.blade(), side)
	fx.sound("sever" if health <= 0 and heavy else "cut", -2.0); fx.sound("spray", -9.0)
	by.gore = minf(.6, by.gore + .08 * m.damage); Settings.rumble(.3, .5, .10)
	if health <= 0.0 and kind == "raizo": health = 1.0
	if health <= 0.0:
		guard = false; t = 0.0; state = "dead"; _push = Vector3.ZERO; fx.sound("die", -5.0)
		fx.hold(rules.data.hit_stop * 2.0, .5 if heavy else .3, .35)
		if _loose(): _drop(by.blade()[0].lerp(by.blade()[1], .7), side.normalized() * rules.data.body["heavy" if heavy else "light"])
		else: play(m.dies, .06, 1.0, rules.contact(move) if has(m.dies) else 0.0, true)
		if pack: pack.mourn(self)
		fell.emit()
		return
	fx.sound("hurt", -8.0); fx.hold(rules.data.hit_stop * (1.5 if late else 1.0))
	# the big ones feel it and go on
	if known.get("firm", false) and not late and not heavy and state != "open": _push = n * .8; return
	if kind == "raizo" and state != "open": _push = n * 1.2; return
	_taken = _taken + 1 if state == "reel" else 1
	if _loose(): _ache(by.blade()[0].lerp(by.blade()[1], .7), side.normalized() * rules.data.body["heavy" if heavy else "light"], heavy)
	guard = false; t = 0.0; _push = n * (3.6 if heavy else 2.2)
	state = "open" if heavy or late else "reel"; _open = .8
	play("e_open" if state == "open" else "e_reel", .05, 1.0, 0.0, true)


## Powder or a horse throws him: `push` in metres a second
func flung(push: Vector3, damage: float) -> void:
	if not alive(): return
	if state == "wait": wake(false)
	hidden = false; health -= damage; _soak = .8; guard = false; draw = 0.0; t = 0.0
	if kind == "raizo": health = maxf(health, 1.0)
	fx.blood(position + Vector3(0, 1, 0), push, .8)
	if health > 0.0: fx.sound("hurt", -6.0); _opened(rules.data.open_time, Vector3.ZERO); _push = Vector3(push.x, 0, push.z) * .7; return
	state = "dead"; _push = Vector3.ZERO; fx.sound("die", -5.0)
	# shortcut: four bodies in the air at once; raise it when a faster machine has been measured
	if pack == null or pack.men.filter(func(f: Ronin) -> bool: return f.body != null and not f.body.resting).size() < 4: _embody(); body.die(true); body.fling(push)
	else: play("e_die3", .06, 1.0, 0.0, true)
	if pack: pack.mourn(self)
	fell.emit()


## shortcut: a trial for the first ordinary ronin of a fight; raise `men` in fight.json when it holds for more
func _loose() -> bool:
	var plain := pack.men.filter(func(f: Ronin) -> bool: return f.kind == "ronin") if pack else []
	return self in plain.slice(0, int(rules.data.body.men))


## From here on he has weight and muscles, and starts in the pose he is in
func _embody() -> void:
	if body: return
	var now := pose(); var hand := now[LivingBody.Part.HAND_R]; var info: Dictionary = rules.data.body; _gear.clear(); _on.clear(); _ease = 0.0
	body = LivingBody.new(now.slice(0, 18), pose(1.0 / FPS).slice(0, 18), blade()[1], { hold = info.hold, grip = info.grip, wake = info.wake, dying = info.dying }, world.height, world.wall)
	if hat == null: hat = WornHat.new(now[LivingBody.Part.HEAD], info.hat[0], info.hat[1], info.hat[2], world.height, world.wall)
	for q in range(18, now.size()):
		# everything hangs on his sword hand or on his belt
		_on.append(LivingBody.Part.HAND_R if now[q].origin.distance_to(hand.origin) < .12 else LivingBody.Part.PELVIS)
		_gear.append(now[_on[-1]].affine_inverse() * now[q])


## Hurt, but on his feet. `where` the blade met him, and how fast that part of him is thrown
func _ache(where: Vector3, push: Vector3, heavy: bool) -> void:
	_embody(); body.follow(pose().slice(0, 18), blade()[1], 0.0); body.hit(where, push * rules.data.body.hurt, rules.data.body.sore); _knees = 0.0 if heavy else 9.0; _ease = 0.0


## His muscles let go
func _drop(where: Vector3, push: Vector3, quiet := false) -> void:
	_embody()
	if not quiet: body.follow(pose().slice(0, 18), blade()[1], 0.0)
	body.hit(where, push, 0.0 if quiet or push.length() > 3.0 else 2.0); body.die(push.length() > 3.0)


## One picture of him while he has a body
func _flesh(dt: float) -> void:
	var dead := state == "dead"; var now: Array[Transform3D] = []
	if body.resting and hat.resting: return
	body.heap.clear()
	if pack: for f in pack.men: if f != self and f.state == "dead" and f.position.distance_squared_to(position) < 9.0 and f.lies(): body.heap.append(f.outline())
	if not dead:
		now = pose(); body.follow(now.slice(0, 18), blade()[1], dt)
		var k: Array = rules.data.body.kneel; _knees += dt; body.kneel = smoothstep(k[0], k[1], _knees) * (1.0 - smoothstep(k[2], k[3], _knees))
	body.tick(dt)
	var all := body.parts.duplicate(); all[LivingBody.Part.CLOTH] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for k in _gear.size(): all.append(all[_on[k]] * _gear[k])
	if dead: var hips := body.parts[0].origin; position = Vector3(hips.x, world.height(hips.x, hips.z), hips.z)
	else:
		# before he strikes, and when the pain is over, the recording has him back
		if state == "attack" or body.calm(): _ease += dt / .16
		if _ease >= 1.0: body = null; mat.set_shader_parameter("loose", false); return
		if _ease > 0.0: for q in all.size(): if q != LivingBody.Part.CLOTH: all[q] = _between(all[q], now[q], smoothstep(0.0, 1.0, _ease))
	put(all)


static func _between(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return Transform3D(Basis(a.basis.x.lerp(b.basis.x, k), a.basis.y.lerp(b.basis.y, k), a.basis.z.lerp(b.basis.z, k)), a.origin.lerp(b.origin, k))


## On his head, or wherever it went
func _hat(dt: float) -> void:
	if body: hat.heap.assign([body.points] + body.heap)
	if body or not hat.worn: hat.tick(dt, body.parts[LivingBody.Part.HEAD] if body else hat.at)
	if not hat.worn and (state != "dead" or not body.resting or not hat.resting): put_hat(hat.at)


func lies() -> bool:
	return body.resting if body and state == "dead" else clip.begins_with("e_die") and done()


## The points of him that somebody else can lie on
func outline() -> PackedVector3Array:
	return body.points if body else LivingBody.outline(pose().slice(0, 18), position)


func _opened(seconds: float, n: Vector3) -> void:
	state = "open"; t = 0.0; _open = seconds; _push = n * 2.4; guard = false; play("e_open", .05, 1.0, 0.0, true)


func tick(dt: float) -> void:
	t += dt
	var to := hero.position - position; to.y = 0
	var l := to.length(); var face := atan2(to.x, to.z)
	var go := Vector3.ZERO
	var turn := func(q: float) -> void: yaw += clampf(wrapf(face - yaw, -PI, PI), -q * dt, q * dt)
	match state:
		"wait": _wait(dt, l)
		"stalk": turn.call(6.0); go = _shoot(dt, l) if kind == "archer" else _stalk(dt, l)
		"attack": go = _attack(dt, l, turn)
		"clash":
			turn.call(5.0)
			if t > .22:
				if l < 3.0 and randf() < .55 and "back" in [cuts[0], cuts[-1]] + (["back"] if kind == "ronin" else []) and _may(): _begin("back")
				else: _settle()
		"reel":
			if t > .5: _settle()
		"open":
			if t > _open: _settle()
		"dead":
			if not body: go = carried(time, time + dt) / maxf(dt, .0001)
			# what runs out of him
			if t > 1.2 and _pool < 1.0:
				_pool += dt * .5
				if fmod(_pool, .12) < dt * .5: fx.blot(position.x + randf_range(-.35, .35), position.z + randf_range(-.35, .35), .3 + _pool * .7)
	_push *= exp(-dt * 6.0)
	if state != "wait" and not (body and state == "dead"): position = world.slide(position, (go + _push + (pack.apart(self) if pack and alive() else Vector3.ZERO)) * dt, .3)
	mat.set_shader_parameter("soak", _soak)
	advance(dt)
	if _size != 1.0: scale = Vector3.ONE * _size
	if body: _flesh(dt)
	if hat: _hat(dt)


## Sees in front of him, hears what runs, and is sure after a while
func _wait(dt: float, l: float) -> void:
	if hidden or hero.state == "dead": return
	var R := rules.data
	if looks: yaw = _face + 1.1 * sin(t * .55 + nth)
	if not away:
		if l < near and absf(hero.position.y - position.y) < 5.0: wake()
		return
	if l > 14.0: heard = maxf(0.0, heard - dt * .4); return
	var level := absf(hero.position.y - position.y) < 3.0
	var seen: bool = level and hero.state != "climb" and absf(_off()) < R.sees.cone and l < (R.sees.sneak if hero.low else R.sees.walk) and world.clear(position, hero.position)
	var v := hero._vel.length()
	var hears: bool = level and hero.state == "ground" and not hero.low and v > .8 and l < (R.hears.run if v > 5.0 else R.hears.walk)
	var was := heard
	heard = clampf(heard + dt * ((.75 if hero.low else 1.5) * (1.0 + maxf(0.0, 1.0 - l / 4.0) * 2.0) if seen else (1.5 if v > 5.0 else .55) if hears else -.4), 0.0, 1.0)
	if was < .35 and heard >= .35:
		fx.sound("ka", -20.0); sits = false; looks = false
		if has("e_idle"): play("e_idle", .5)
	if heard >= .35: yaw += clampf(_off(), -1.6 * dt, 1.6 * dt)
	if heard >= 1.0: wake()


func _may() -> bool:
	return pack == null or pack.may(self)


func _settle() -> void:
	state = "stalk"; t = 0.0
	_think = randf_range(.9, 1.9) * rules.data.modes[rules.mode].think; _lax = 0.0
	guard = randf() < .5
	if pack: pack.done(self)


func _stalk(dt: float, l: float) -> Vector3:
	var R := rules.data; var s: float = R.foe_speed; var keep: Array = known.keep
	_think -= dt; _lax -= dt; _swap -= dt
	if _lax <= 0.0: _lax = randf_range(.6, 1.5); guard = randf() < known.get("guard", R.foe_guard) and l < 4.5
	if _boards > 0: guard = true
	var shaft: float = known.get("shaft", 0.0)
	if shaft > 0.0: guard = l > shaft
	if _swap <= 0.0: _swap = randf_range(1.4, 3.4); _side = [1.0, -1.0, 0.0].pick_random()
	# whoever has not the turn stays further out and goes round
	var turn_ := _may(); var out := pack.out(self) if pack else 0.0; shy -= dt
	var want := Vector3.ZERO; var clip_ := "e_stance"
	if hero.state == "dead": want = Vector3.ZERO
	elif shy > 0.0 and l < 6.0: want = forward() * -2.6 * s; clip_ = "e_walk_b"
	elif l > keep[1] + out: want = _way() * (2.4 if l < 6.0 + out else 4.3) * s; clip_ = "e_walk_f"
	elif l < keep[0] + out: want = forward() * (-1.7 if shaft == 0.0 else -2.8) * s; clip_ = "e_walk_b"
	elif _side != 0.0: want = Basis(Vector3.UP, yaw) * Vector3(_side * (1.1 if turn_ else 1.5), 0, 0); clip_ = "e_walk_l" if _side > 0 else "e_walk_r"
	_vel = _vel.lerp(want, 1.0 - exp(-dt * 7.0))
	play(clip_ if _vel.length() > .25 else "e_stance", .25, clampf(_vel.length() / R.foe_walk, .5, 1.9) if clip_ != "e_stance" else 1.0)
	if _think < 0.0 and turn_ and l < keep[1] + .8 and hero.state != "dead" and hero.high < 1.0 and absf(hero.position.y - position.y) < 1.8:
		_begin("butt" if shaft > 0.0 and l < shaft else cuts[_count % cuts.size()]); _count += 1
	return _vel


## Straight at him, or along the wall when something is in between
func _way() -> Vector3:
	var f := forward()
	for a: float in [0.0, .6, -.6, 1.2, -1.2, 1.9, -1.9]:
		var d := f.rotated(Vector3.UP, a * (1.0 if nth % 2 else -1.0)); var p := position + d * 1.1
		if world.wall(p.x, p.z) > .4: return d
	return f


## The archer keeps away, draws, holds his breath and looses
func _shoot(dt: float, l: float) -> Vector3:
	var R := rules.data; var want := Vector3.ZERO; var clip_ := "e_walk_f"; var free := world.clear(position, hero.position)
	if hero.state == "dead": draw = 0.0; play("e_stance", .3); return Vector3.ZERO
	if draw <= 0.0:
		_rest -= dt
		if l < known.keep[0] and free: want = forward() * -2.6; clip_ = "e_walk_b"
		elif l > known.keep[1] or not free: want = _way() * 2.8
		elif _rest <= 0.0 and _may(): draw = .001; fx.sound("draw", -12.0, 1.3); play("e_aim", .2, 1.0, 0.0, true)
		_vel = _vel.lerp(want, 1.0 - exp(-dt * 7.0))
		if draw <= 0.0: play(clip_ if _vel.length() > .3 else "e_stance", .25, clampf(_vel.length() / R.foe_walk, .5, 1.7))
		return _vel
	draw += dt / R.draw_time
	if draw >= 1.0:
		draw = 0.0; _rest = randf_range(1.8, 3.2) * R.modes[rules.mode].think; play("e_loose", .05, 1.0, 0.0, true)
		if l < 24.0: looses.emit(self)
		if pack: pack.done(self)
	return Vector3.ZERO


func _attack(dt: float, l: float, turn: Callable) -> Vector3:
	var m: Dictionary = rules.data.foe[cut]; var at := rules.foe_contact(cut)
	if t < at - .13: turn.call(7.0)
	if t - dt < at - .36 and t >= at - .36: fx.sound("kiai" if not m.parry else "grunt", -7.0)
	if t - dt < at - .05 and t >= at - .05: fx.sound("swing2", -8.0)
	if not _struck and t >= at:
		_struck = true
		if absf(hero.position.y - position.y) < 1.8:
			match hero.struck(self, cut):
				FightRules.Answer.PARRIED, FightRules.Answer.PERFECT:
					_opened(rules.data.open_time * (.45 if kind == "raizo" else 1.0), -forward()); fx.sound("hurt", -12.0)
					if pack: pack.done(self)
					return Vector3.ZERO
	if t > rules.foe_length(cut):
		if m.has("next") and l < 4.0: _begin(m.next)
		else: _settle()
	# he comes in with the blow, as near as his weapon wants him
	return forward() * (7.5 if t > at - .28 else 2.1) if t < at and l > m.get("keep", 1.6) else Vector3.ZERO
