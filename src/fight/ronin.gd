class_name Ronin
extends Figure
## Whoever stands in his way: swordsman, spearman, archer, the man with the board, the kanabo, the
## sickle, or Raizo. What sets them apart is written in assets/data/fight.json under `kinds`.

signal fell
signal woke
signal looses(by: Ronin)
signal warns(parry: bool, left: float)   ## a blow is on its way and lands in `left` seconds; `parry`: it can be turned aside
signal spares                             ## the blow he had announced does not come

const NEAR := 7.5          ## metres at which he comes, unless the story says otherwise

var hero: Hero
var pack: Pack             ## who may strike now; null: he always may
var beat: Callable         ## like Pack.beat, for one who fights without a pack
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
var _heed := 0.0           # where he turned to, because he heard something there
var _stir := 0.0           # seconds for which he still looks there
var held := false          ## the hero has him from behind: he notices nothing more
var shy := 0.0             ## seconds in which he gives ground
var draw := 0.0            ## 1: the string is all the way back

var _think := 1.4
var _lax := .5
var _side := 1.0
var _swap := 2.0
var _vel := Vector3.ZERO
var _push := Vector3.ZERO
var _struck := false
var _held_back := 0.0      # seconds he holds this blow back so that it lands on the beat
var _ripe := 0.0           # seconds he has been ready to strike and only waits for the beat
var _warned := false
var _soak := 0.0
var _taken := 0            # cuts in a row that he had no answer to
var _count := 0
var _open := 1.25
var _pool := 0.0
var _face := 0.0
var _boards := 0
var _rest := 0.8
var _size := 1.0
var _made_for := ""         # the movement he waits in for which the quiet kill is ready
var _steps: Footwork       # his feet while he is close to the hero
var _went := Vector3.ZERO  # how fast he really goes, metres a second
var _makes := false        # he is making room for somebody beside him
var _round := 0.0          # which way he goes round what stands between them, as an angle
var severed: Severed       ## what a blade took off him
static var _gaits := {}    # his stride, for each kind of body


func _init(what := "ronin") -> void:
	kind = what
	super(_body(what))
	if not _gaits.has(_who): _gaits[_who] = Gait.armed(_info, load("res://assets/common/%s_moves.res" % _who), "e_stance", HUNG.get(_who, []), _who in ["ronin", "duelist"]); _gaits[_who].apart = _apart(_gaits[_who].rest, _gaits[_who].size)
	_info = _gaits[_who].info; mat.set_shader_parameter("moves", _gaits[_who].moves)


# How far to the side and ahead of the middle his left foot stands in his stance, for legs of BONE
static func _apart(rest: Array[Transform3D], size: float) -> Vector2:
	var d := (rest[LivingBody.Part.FOOT_L].origin - rest[LivingBody.Part.FOOT_R].origin) * .5; var x := rest[LivingBody.Part.CHEST].basis.x; x.y = 0.0; x = x.normalized()
	return Vector2(maxf(.16, d.dot(x) / size), clampf(d.dot(x.cross(Vector3.UP)) / size, -.24, .24))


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
	return state == "wait" and alive() and not hidden and not held and (away and heard < 1.0 or hero.low and absf(_off()) > 1.6)


func _off() -> float:
	return wrapf(atan2(hero.position.x - position.x, hero.position.z - position.z) - yaw, -PI, PI)


func wake(loud := true) -> void:
	if state != "wait" or held: return
	state = "stalk"; t = 0.0; heard = 1.0; hidden = false; visible = true; _think = randf_range(.7, 1.6)
	play("e_stance", .3)
	if loud: fx.sound("kiai", -8.0)
	woke.emit()


## Seconds into his cut, or below zero when he is not cutting or still holds it back: the closing ring asks for it.
## Counted from its end, so it says when the blade really arrives
func cutting() -> float:
	return (rules.foe_contact(cut) - _lands() if _keeps_time() else t) if state == "attack" and not _struck else -1.0


func _begin(c: String) -> void:
	state = "attack"; cut = c; t = 0.0; _struck = false; guard = false; _held_back = _wait_for_beat(c); _ripe = 0.0
	_warned = true; warns.emit(rules.data.foe[c].parry, _lands())
	play("e_" + rules.data.foe[c].get("clip", c), .14, 1.0, 0.0, true)


## The end nobody else hears
## `tone`: how much of his strength is still in his muscles as he goes down, 0 to 1
func fall_quietly(by: Hero, tone := 1.0) -> void:
	health = 0.0; state = "dead"; t = 0.0; held = false; _push = Vector3.ZERO; _soak = .6; if hat: hat.resting = false
	fx.sound("thud", -15.0, .8)
	if _loose(): _drop(position, Vector3.ZERO, true); body._going *= tone # as fast as he was going, and nothing more
	else: play("e_die3", .08, 1.0, .35, true)
	fell.emit()


## While he is held from behind his parts are where that movement has them; `before`: a thirtieth of a second ago
func held_in(parts: Array[Transform3D], before: Array[Transform3D]) -> void:
	state = "wait"; advance(0.0); place(parts); _before = before


## His hat has been pushed off his head and is there now, and was there `every`-th of a second ago
func hat_flies(now: Transform3D, before: Transform3D, every: float) -> void:
	var h: Array = rules.data.body.hat; hat = WornHat.new(now, h[0], h[1], h[2], world.height, _beside); hat.worn = false; hat.resting = true
	hat._v.fill((now.origin - before.origin) * every); put_hat(now)


## Blood soaks his cloth, so much more of it
func bleeds(much: float) -> void:
	_soak = minf(.8, _soak + much)


func struck(by: Hero, move: String) -> void:
	var m: Dictionary = rules.data.hero[move]
	var n := position - by.position; n.y = 0; n = n.normalized()
	var mine := state == "attack" and not _struck
	var heavy: bool = m.get("heavy", false)
	if state == "wait": wake(false)
	# nobody lets himself be cut to pieces: after two he has his blade in the way again
	if up() and state == "reel" and not heavy and _taken >= (1 if kind == "duelist" else 2): guard = true; state = "clash"; _taken = 0
	if guard and up() and state in ["stalk", "clash"] and absf(_off()) < 1.3 and (not heavy or _boards > 0):
		var at := blade()[0].lerp(blade()[1], .5) if _boards == 0 else position + Vector3(0, 1.1, 0) - n * .5
		if heavy:
			_boards -= 1; fx.sound("heavy", -2.0); Settings.rumble(.6, .8, .15)
			if _boards == 0: _opened(1.6, n)
			return
		fx.sparks(at, -n, 16); fx.sound("clank" if _boards == 0 else "thud", -3.0); fx.hold(rules.data.hit_stop * .8); Settings.rumble(.4, .1, .08)
		if _loose(): _jar(at, n)
		state = "clash"; t = 0.0; _push = n * 2.4; play("e_clash", .04, 1.0, 0.0, true)
		return
	# cut down in the last moment before his own blow: it counts double
	var late: bool = mine and rules.foe_contact(cut) - t < rules.data.counter_time * rules.data.modes[rules.mode].time
	health -= m.damage * (2 if late else 1)
	if full: _wound(_place(by.blade()[0], by.blade()[1]), rules.data.full["heavy" if heavy else "light"])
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
		if _loose(): _drop(_cut_at(by), side.normalized() * rules.data.body["heavy" if heavy else "light"])
		else: play(m.dies, .06, 1.0, rules.contact(move) if has(m.dies) else 0.0, true)
		var off := Severed.choose(rules.data.sever, move, heavy, late, pack == null or not pack.men.any(func(f: Ronin) -> bool: return f.alive())) if _loose() else ""
		if off: _loses(off, side, n)
		# out of his chest, towards whoever cut him, and a little the way the blade went
		else: _gush(_cut_at(by) - n * .15, (side + n * -1.0).slide(n).normalized() * .45 - n * .75 + Vector3.UP * .55, rules.data.blood["heavy" if heavy else "light"])
		if pack: pack.mourn(self)
		fell.emit()
		return
	fx.sound("hurt", -8.0); fx.hold(rules.data.hit_stop * (1.5 if late else 1.0))
	# the big ones feel it and go on
	if known.get("firm", false) and not late and not heavy and state != "open": _push = n * .8; return
	if kind == "raizo" and state != "open": _push = n * 1.2; return
	_taken = _taken + 1 if state == "reel" else 1
	if _loose(): _ache(_cut_at(by), side.normalized() * rules.data.body["heavy" if heavy else "light"], heavy)
	guard = false; t = 0.0; _push = n * (3.6 if heavy else 2.2)
	state = "open" if heavy or late else "reel"; _open = .8
	play("e_open" if state == "open" else "e_reel", .05, 1.0, 0.0, true)


## Blood shoots out of him at `at`, and the place goes with his chest as he falls. `how`: seconds, metres a second
func _gush(at: Vector3, out: Vector3, how: Array) -> void:
	var held := func() -> Transform3D: return body.parts[LivingBody.Part.CHEST] if body else Transform3D(Basis(Vector3.UP, yaw), position)
	var chest: Transform3D = held.call(); var where := chest.affine_inverse() * at; var way := chest.basis.inverse() * out.normalized(); var q := randf_range(.8, 1.2)
	fx.gush(func() -> Array: var now_: Transform3D = held.call(); return [now_ * where, now_.basis * way], how[0] * q, how[1] * q)


## Powder tears a limb off whoever stood close: an arm of one, a leg of the next, on the side it was on. On top of it he is torn in two
func _torn(push: Vector3, near: float) -> void:
	var how: Dictionary = rules.data.sever.powder; var off := Vector3(push.x, 0, push.z).normalized()
	if near < how.tears: return
	var side := "_l" if (Basis(Vector3.UP, yaw) * Vector3.RIGHT).dot(off) < 0.0 else "_r"
	_loses("waist" if near >= how.halves else ("arm" if nth % 2 else "leg") + side, push.normalized(), off, rules.data.sever.merged(how, true))


## The blade takes `what` off him: one of Severed.CUTS. `way`: where the blade went; `off`: away from whoever struck
func _loses(what: String, way: Vector3, off: Vector3, how: Dictionary = rules.data.sever) -> void:
	severed = Severed.take(self, what, way, off, how); fx.sound("sever", -1.0); _soak = minf(_soak, .25)
	var much: Array = how.blood["neck" if what == "head" else "limb" if what != "waist" else "waist"]
	fx.gush(func() -> Array: return _stump(what), much[0], much[1]); fx.gush(func() -> Array: return severed.wound() if is_instance_valid(severed) else [], much[2], much[3])


# Where the blood leaves him, and which way
func _stump(what: String) -> Array:
	return Severed.place(what, body.parts) if body else []


## Where on his trunk the blade goes through
func _cut_at(by: Hero) -> Vector3:
	var b := by.blade()
	return Geometry3D.get_closest_points_between_segments(b[0], b[1], position + Vector3(0, .95, 0) * _size, position + Vector3(0, 1.45, 0) * _size)[1]


## Powder or a horse throws him: `push` in metres a second. `near`: how near the powder was, 1 under his feet, 0 as far as it reaches; a horse is none
func flung(push: Vector3, damage: float, near := 0.0) -> void:
	if not alive(): return
	if state == "wait": wake(false)
	hidden = false; health -= damage; _soak = .8; guard = false; draw = 0.0; t = 0.0
	if kind == "raizo": health = maxf(health, 1.0)
	fx.blood(position + Vector3(0, 1, 0), push, .8)
	if health > 0.0:
		var off := Vector3(push.x, 0, push.z)
		if _loose(): _ache(position + Vector3(0, 1.2, 0), off.limit_length(rules.data.body.heavy), true)
		fx.sound("hurt", -6.0); _opened(rules.data.open_time, Vector3.ZERO); _push = off * .7; return
	state = "dead"; _push = Vector3.ZERO; fx.sound("die", -5.0)
	_embody(); man = null; body.die(true); body.fling(push)
	if _loose() and Effects.bloody() > 0.0: _torn(push, near)
	if pack: pack.mourn(self)
	fell.emit()


## Whoever has a body of his own, on foot or out of the saddle, has weight and muscles; only Raizo still plays his recordings
func _loose() -> bool:
	return _who in MADE


func _rival() -> Figure: return hero
func _afoot() -> bool: return not mounted
func _speed() -> Vector3: return _vel if state == "stalk" else Vector3.ZERO


func lies() -> bool:
	return body.resting if body and state == "dead" else clip.begins_with("e_die") and done()


## The points of him that somebody else can lie on
func outline() -> PackedVector3Array:
	return body.points if body else LivingBody.outline(pose().slice(0, 18), position)


func _opened(seconds: float, n: Vector3) -> void:
	if n and full: _stagger(position + Vector3(0, 1.25, 0) * _size, n * rules.data.full.opened)
	elif n and _loose(): _jar(blade()[0], n)
	state = "open"; t = 0.0; _open = seconds; _push = n * 2.4; guard = false; play("e_open", .05, 1.0, 0.0, true)


func tick(dt: float) -> void:
	var slow := (_arm() * _lingers()) if state == "attack" else 1.0
	t += dt * slow
	var to := hero.position - position; to.y = 0
	var l := to.length(); var face := atan2(to.x, to.z)
	var go := Vector3.ZERO
	var turn := func(q: float) -> void: yaw += clampf(wrapf(face - yaw, -PI, PI), -q * dt, q * dt)
	match state:
		"wait": _wait(dt, l)
		"stalk": face += _round; turn.call(6.0); go = _shoot(dt, l) if kind == "archer" else _stalk(dt, l)
		"attack": go = _attack(dt * slow, l, turn)
		"clash":
			turn.call(5.0)
			if t > .22 and up():
				if l < 3.0 and randf() < .55 and "back" in [cuts[0], cuts[-1]] + (["back"] if kind == "ronin" else []) and _may(): _begin("back")
				else: _settle()
		"reel":
			if t > .5 and up(): _settle()
		"open":
			if t > _open and up(): _settle()
		"dead":
			if not body: go = carried(time, time + dt) / maxf(dt, .0001)
			# what runs out of him
			if t > rules.data.blood.pool[0] and _pool == 0.0:
				_pool = 1.0; var from := body.parts[LivingBody.Part.CHEST].origin if body else position; fx.pool(from.x, from.z, randf_range(rules.data.blood.pool[1], rules.data.blood.pool[2]), rules.data.blood.pool[3])
	_push *= exp(-dt * 6.0)
	if state == "stalk" and lame(): _let_go(_vel)
	_aims = go if state == "stalk" else Vector3.ZERO
	var was := position
	if state != "wait" and not (body and state == "dead") and (man == null or _ease > 0.0): position = world.slide(position, (go + _push + (pack.apart(self) if pack and alive() else Vector3.ZERO)) * dt, .3)
	_went = (position - was) / maxf(dt, .0001)
	mat.set_shader_parameter("soak", _soak * Effects.bloody())
	_tread(dt); advance(dt * slow)
	if _size != 1.0: scale = Vector3.ONE * _size
	_plant(dt)
	if body: _flesh(dt, state == "dead", state == "attack", pack.men if pack else [])
	if state == "attack" and not up(): state = "reel"; t = 0.0 # he fell in the middle of it
	if hat: _hat(dt, state == "dead")
	if severed: severed.tick(dt)
	if _warned and (state != "attack" or _struck):
		_warned = false
		if not _struck: spares.emit()


## His feet find the ground, uphill and down
func _tread(dt: float) -> void:
	var a := Basis(Vector3.UP, yaw) * Vector3(.3, 0, 0); var b := forward() * .3; var p := position
	var to := Vector2(world.height(p.x + a.x, p.z + a.z) - world.height(p.x - a.x, p.z - a.z), world.height(p.x + b.x, p.z + b.z) - world.height(p.x - b.x, p.z - b.z)) / .6
	slope = slope.lerp(to.limit_length(.5), 1.0 - exp(-dt * 14.0))


## How he goes at `_vel`: with long strides where he is headed, and near the hero with short steps whichever way
func _goes() -> void:
	var s := _vel.length(); var along := _vel.dot(forward()); var going := clip.begins_with("go_"); var legs: float = _gaits[_who].size * _size; var R := rules.data
	if s > (.7 if going else 1.2 if _near() else .25) and along > s * (.75 if going else .9):
		var n := "walk" if Gait.pace(s / legs) == "walk" else "jog"; var left := pose()[LivingBody.Part.FOOT_L].origin - pose()[LivingBody.Part.FOOT_R].origin if not going else Vector3.ZERO
		mat.set_shader_parameter("fists", Vector2(1, 0) if n != "walk" and _who in ["ronin", "duelist"] else FISTS.get(_who, Vector2.ZERO))
		# he goes on with the foot that is behind
		play("go_" + n, .25, Gait.rate(n, s / legs), fposmod(time, Gait.PICTURES / FPS) if going else 0.0 if left.dot(forward()) >= 0.0 else Gait.PICTURES / FPS * .5)
		return
	mat.set_shader_parameter("fists", FISTS.get(_who, Vector2.ZERO))
	if s < .25 or _near(): play("e_stance", .25); return
	var side := _vel.dot(Vector3(forward().z, 0, -forward().x)); var c := ("e_walk_f" if along > 0.0 else "e_walk_b") if absf(side) < absf(along) else "e_walk_l" if side > 0.0 else "e_walk_r"
	play(c, .25, clampf(s / R.foe_walk[c], .4, 1.9))


## Near enough that one looks at his feet
func _near() -> bool:
	return is_inside_tree() and position.distance_squared_to(hero.position) < rules.data.foe_steps * rules.data.foe_steps


## In his stance his feet are put down one by one, whichever way he goes or turns
func _plant(dt: float) -> void:
	if state != "stalk" or clip != "e_stance" or man or not _near():
		if _steps and _placed and clip == "e_stance": play(clip, .25, 1.0, time, true); advance(0.0)
		_steps = null; return
	if _steps == null: _steps = Footwork.new(pose(), world.height, _gaits[_who].apart, _gaits[_who].size * _size)
	place(_steps.tick(dt, recorded(), _went))


## Sees in front of him, hears what runs, and is sure after a while
func _wait(dt: float, l: float) -> void:
	# while the hero has somebody from behind, nobody else gets any wiser
	if hidden or held or hero.state in ["dead", "exec"]: return
	if _made_for != clip and l < 20.0 and kind != "rider" and not QuietKill.soon(self).has("made"): _made_for = clip
	var R := rules.data
	if not away:
		# he looks where the hero should come from; who comes bent down from behind is not noticed
		if l < near and absf(hero.position.y - position.y) < 5.0 and not unaware(): wake()
		return
	_stir -= dt; yaw += clampf(wrapf((_heed if _stir > 0.0 else _face + (1.1 * sin(t * .55 + nth) if looks else 0.0)) - yaw, -PI, PI), -1.6 * dt, 1.6 * dt)
	if l > 14.0: heard = maxf(0.0, heard - dt * .4); return
	var level := absf(hero.position.y - position.y) < 3.0
	var seen: bool = level and hero.state != "climb" and absf(_off()) < R.sees.cone and l < (R.sees.sneak if hero.low else R.sees.walk) and world.clear(position, hero.position)
	var v := hero._vel.length()
	var hears: bool = level and hero.state == "ground" and not hero.low and v > .8 and l < (R.hears.run if v > R.hears.loud else R.hears.walk)
	var was := heard
	heard = clampf(heard + dt * ((.75 if hero.low else 1.5) * (1.0 + maxf(0.0, 1.0 - l / 4.0) * 2.0) * (R.steal.hush if hero.hushed < R.steal.after else 1.0) if seen else (1.5 if v > R.hears.loud else .55) if hears else -.4), 0.0, 1.0)
	if was < .35 and heard >= .35:
		# something was there: he turns, but not all the way, and after a while back again
		fx.sound("ka", -20.0); sits = false; _stir = R.steal.stir; _heed = yaw + _off() * .6
		if has("e_idle"): play("e_idle", .5)
	if heard >= 1.0: wake()


func _may() -> bool:
	return pack == null or pack.may(self)


func _settle() -> void:
	state = "stalk"; t = 0.0
	_think = randf_range(.9, 1.9) * rules.data.modes[rules.mode].think; _lax = 0.0
	guard = randf() < .5 * (1.0 - maxf(wounds[0], wounds[1]))
	if pack: pack.done(self)


# An arm that hurts is a slow arm
func _arm() -> float:
	return 1.0 - rules.data.full.slow * maxf(wounds[0], wounds[1])


func _keeps_time() -> bool:
	return _beat().is_valid()


func _beat() -> Callable:
	return pack.beat if pack else beat


# Seconds he has to hold a blow back so that it lands on the beat: never so many that it becomes another blow
func _wait_for_beat(c: String) -> float:
	if not _keeps_time(): return 0.0
	var by := rules.foe_contact(c) / _arm(); return clampf(_beat().call(by) - by, 0.0, rules.data.beat.hold)


# He holds it back while he raises the blade, softly into it and out of it again; the last of the way goes as fast as ever.
# The time it takes to get as far as `t`, and with it how fast he moves there
func _raise() -> float:
	var at := rules.foe_contact(cut); return maxf(at - rules.data.beat.last, at * .6)


func _lingers() -> float:
	var w := _raise(); return 1.0 if _held_back == 0.0 or t >= w else 1.0 / (1.0 + _held_back * _arm() / w * (1.0 - cos(TAU * t / w)))


# Seconds until his blow lands
func _lands() -> float:
	var u := clampf(t / _raise(), 0.0, 1.0); return (rules.foe_contact(cut) - t) / _arm() + _held_back * (1.0 - u + sin(TAU * u) / TAU)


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
	var want := Vector3.ZERO; _round = 0.0; var ring: Dictionary = R.ring; var room := pack.room(self) if pack and l < 12.0 else 0.0; var left := Basis(Vector3.UP, yaw).x
	if hero.state == "dead": want = Vector3.ZERO
	elif shy > 0.0 and l < 6.0: want = forward() * -2.6 * s
	elif l > keep[1] + out: want = _way(-room * ring.turn) * (2.4 if l < 6.0 + out else 4.3) * s
	elif l < keep[0] + out: want = forward() * (-1.7 if shaft == 0.0 else -2.8) * s
	# he makes room for the others, and otherwise goes round as he likes, but not up to them
	if hero.state != "dead" and l <= keep[1] + out:
		_makes = absf(room) > (.05 if _makes else .25)
		if _makes: want = want * .7 - left * signf(room) * lerpf(.9, ring.hurry, absf(room)) * s
		elif want == Vector3.ZERO and _side * room <= 0.0: want = left * _side * (1.1 if turn_ else 1.5)
	_vel = _vel.lerp(want, 1.0 - exp(-dt * 7.0))
	_goes()
	if _think < 0.0 and turn_ and up() and (pack == null or pack.open(self)) and l < keep[1] + .8 and hero.state != "dead" and hero.up() and hero.high < 1.0 and absf(hero.position.y - position.y) < 1.8:
		# rather than hold the blade up long he waits a moment before he begins
		var c: String = "butt" if shaft > 0.0 and l < shaft else cuts[_count % cuts.size()]; _ripe += dt
		if _wait_for_beat(c) <= R.beat.near or _ripe > R.beat.hold: _begin(c); _count += 1
	return _vel


## Straight at him, or along the wall when something is in between: then he looks where he goes. `aside`: the angle by which he comes round
func _way(aside := 0.0) -> Vector3:
	var f := hero.position - position; f.y = 0.0; f = f.normalized(); var to := f.rotated(Vector3.UP, aside); var q := position + to * 1.1
	if aside and world.wall(q.x, q.z) > .4: _round = aside; return to
	for a: float in [0.0, .6, -.6, 1.2, -1.2, 1.9, -1.9]:
		var d := f.rotated(Vector3.UP, a * (1.0 if nth % 2 else -1.0)); var p := position + d * 1.1
		if world.wall(p.x, p.z) > .4: _round = a * (1.0 if nth % 2 else -1.0); return d
	return f


## Where to get further off from the hero: straight back or aslant, whatever has room
## and still lets him shoot. Nothing when he is cornered
func _off_from() -> Vector3:
	var b := -forward()
	for a: float in [0.0, .6, -.6, 1.2, -1.2]:
		var d := b.rotated(Vector3.UP, a * (1.0 if nth % 2 else -1.0)); var half := position + d * .55; var p := position + d * 1.1
		if world.wall(p.x, p.z) > .4 and world.wall(half.x, half.z) > .3 and _aims_free(p) and _aims_free(half): return d
	return Vector3.ZERO


## Whether an arrow gets to the hero. What he only leans against does not stop it
func _aims_free(from := position) -> bool:
	var to := hero.position - from; to.y = 0.0; var lean := minf(to.length(), rules.data.lean); var way := to.normalized()
	for k in 3:
		var p := from + way * lean * (k + 1) / 3.0
		if world.wall(p.x, p.z) < 0.0: return false
	return world.clear(from + way * lean, hero.position)


## The archer keeps away, draws, holds his breath and looses. With no way back left he looses at whatever distance it is
func _shoot(dt: float, l: float) -> Vector3:
	var R := rules.data; var want := Vector3.ZERO; var free := _aims_free(); _round = 0.0
	if hero.state == "dead": draw = 0.0; play("e_stance", .3); return Vector3.ZERO
	if draw <= 0.0:
		_rest -= dt
		var back := _off_from() if l < known.keep[0] and free else Vector3.ZERO
		if back: want = back * 2.6
		elif l > known.keep[1] or not free: want = _way() * 2.8
		elif _rest <= 0.0 and _may(): draw = .001; fx.sound("draw", -12.0, 1.3); play("e_aim", .2, 1.0, 0.0, true)
		_vel = _vel.lerp(want, 1.0 - exp(-dt * 7.0))
		if draw <= 0.0: _goes()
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
