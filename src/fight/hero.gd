class_name Hero
extends Figure
## Isaku: walks, runs, sneaks, climbs, glides, steps aside, blocks and cuts. What he is told comes from the controls.

signal died
signal drowned
signal stole(f: Ronin)        ## he takes a man who knows of nothing from behind; it begins now
signal took(what: String)     ## "sword" or "kite" has just come free, and is in his hands
signal threw(horse: Horse)   ## he is out of the saddle, and the horse on its own

const STANDS := ["stance", "sheathed", "bare", "sneak"]
const SWORD := [57, 67, 20] ## the carried parts that are its hilt, first and last, and the scabbard; the blade is the last of all

static var _made := {}

var foe: Ronin           ## whom he faces; may be null
var foes: Array[Ronin] = [] ## everybody his blade can meet
var kegs: Array[Keg] = []  ## and the powder that stands about
var horse: Horse           ## under him, or null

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
var theft: QuietKill       ## how he kills somebody from behind, while he does
var _had: Ronin = null            # whom he could take a moment ago
var _sure := 0.0                  # seconds he still can
var hushed := 9.0          ## seconds since he let go of somebody he took from behind
var bare := false:         ## there is no sword on him or in his hand: he can neither cut nor block
	set(on): bare = on; mat.set_shader_parameter("away", Vector4i(SWORD[0], SWORD[1], SWORD[2], _slots() - 1) if on else Vector4i(-1, -1, -1, -1))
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
var _bent := false         # he was bent down before he took somebody from behind
var _slide := 0.0
var _rest := 9.0
var _turned := 9.0         ## seconds since he turned a cut aside
var _aim := 0.0
var _foot := 0.0
var _heel := 0.0           # how many times one came down
var _gait := ""            # walk, jog or run, while he goes by them
var _fall := 0.0           # upwards, metres a second
var _reach := 0.0
var _spurt := 0.0          # a leap up the rock
var _kite := MeshInstance3D.new()
var _edge := PackedVector3Array() # where his blade was a moment ago
var _boot: Keg             # what his foot is on its way to
var _swung := 9.0          # in the saddle: seconds since he raised the blade
var _hand := 1.0           # and on which side
var _met: Array[Ronin] = []
var _trod := {}            # whom the horse has just run into, and when
var _lean := 0.0
var _rock: Climb           # his hands and feet on it
var _steps: Footwork       # his feet while he blocks or stands
var _real := 0.0           # metres a second he really gets ahead
var _stuck := 0.0          # 1: something holds him up
var _hop := Vector3.ZERO   # from where he got on
var _wants := {}           # what he is about to pull out of where it is stuck: what, where, way, spot
var _act: Acted            # and how he does it, once he stands before it


func _init() -> void:
	super("hero")
	if _made.is_empty(): _made = MadeMoves.with(_info, load("res://assets/common/hero_moves.res"), [["ride", "walk_f"], ["ride_guard", "guard"], ["ride_right", "l1"], ["ride_left", "l2"]], "stance"); _made = Gait.add(_made, "stance", "sheathed", HUNG.hero)
	_info = _made.info; mat.set_shader_parameter("moves", _made.moves)
	mat.set_shader_parameter("scarf", Vector3(.74, .71, .65)) # its loose ends are what one sees of him in the dark
	_kite.mesh = load("res://assets/common/kite.res"); var m := ShaderMaterial.new(); m.shader = load("res://src/shaders/thing.gdshader"); _kite.material_override = m; _kite.visible = false; add_child(_kite)


func ready_at(r: FightRules, w: Valley, e: Effects, at: Vector3, way: float) -> void:
	rules = r; world = w; fx = e; position = at; yaw = way; most = r.data.hero_health; health = most; stamina = r.data.stamina
	theft = null; _leaves(); mend(); play("stance"); advance(0)


func block(on: bool) -> void:
	_block = on


## A tap of the sword
func cut() -> void:
	match state:
		"attack": _queue = rules.after(move)
		"dodge": _queue = "pass"
		"ground":
			if _steals() or bare: return
			_boot = _keg_near()
			if _boot: _begin("kick"); _aim = atan2(_boot.position.x - position.x, _boot.position.z - position.z)
			else: _begin(_opening())
		"ride": _slash()
		"air": pass


## The sword held down
func heavy() -> void:
	if state == "ride": _slash()
	elif state == "ground": if not _steals(): _begin("cleave")
	elif state == "attack": _queue = "cleave"


func dodge() -> void:
	if state in ["climb", "glide"]: _lose_hold(); return
	if state == "ride": get_off(); return
	if weak: return
	if state == "attack" and t < rules.contact(move) + .06: _queue = "dodge"
	elif state in ["ground", "attack"]: _dodge()


## A jump, a leap up the rock, or the kite
func jump() -> void:
	match state:
		"ground":
			if weak or not up(): return
			kneeling = false; state = "air"; t = 0.0; high = .02; _fall = rules.data.jump; low = false; guard = -1.0; play("air", .1); fx.sound("dodge", -14.0)
		"air":
			if has_kite and t > .22: state = "glide"; t = 0.0; play("glide", .22); fx.sound("draw", -10.0, .6); _fall = maxf(_fall, -1.0)
		"glide": _lose_hold()
		"ride":
			_vel = forward() * horse.speed * .72; get_off(); state = "air"; t = 0.0; position.y += 1.0; high = 1.0; _fall = rules.data.horse.leap; play("air", .1); fx.sound("dodge", -10.0)
		"climb":
			if stamina > 12.0 and _spurt <= 0.0: stamina -= 12.0; _spurt = Climb.LEAP; fx.sound("grunt", -16.0)


func sneak() -> void:
	if state == "ground" and not weak: low = not low; kneeling = false


func _lose_hold() -> void:
	if state == "climb":
		var g := world.slope(position.x, position.z); var n := Vector3(-g.x, 0, -g.y).normalized()
		_vel = n * 3.0; high = .4; _fall = 1.0; _rock = null; mat.set_shader_parameter("fists", Vector2.ZERO)
	state = "air"; t = 0.0; play("air", .15)


func _opening() -> String:
	if _turned < 1.0: return "riposte"
	if hurry and _vel.length() > rules.data.rushes: return "lunge"
	return "l1"


func _away() -> float:
	return Vector2(foe.position.x - position.x, foe.position.z - position.z).length() if foe and foe.alive() else INF


func _to_foe() -> float:
	return atan2(foe.position.x - position.x, foe.position.z - position.z)


func _begin(m: String) -> void:
	var c: Dictionary = rules.data.hero[m]
	if stamina <= 0.0 or weak or bare or not up(): return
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
	if stamina <= 0.0 or not up(): return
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
			Settings.rumble(.6, .5, .12); yaw = way if not horse else yaw; _turned = 0.0
			if not horse: state = "ground"; play("riposte", .04, 1.0, 0.0, true); _vel = Vector3.ZERO
		FightRules.Answer.BLOCKED:
			stamina -= rules.data.block_cost; _rest = 0.0; _push = n * rules.data.block_push
			fx.sparks(at, n, 10); fx.sound("block", -4.0); fx.hold(.03); Settings.rumble(.4, .1, .08)
		FightRules.Answer.HIT:
			fx.blood(position + Vector3(0, 1.2, 0), n, .8); fx.sound("cut", -3.0); hurt(m.get("damage", 1), n, by.blade()[0].lerp(by.blade()[1], .7) if cut_ != "arrow" else Vector3.INF)
	return a


## Whatever it was, it got him, and throws him along `n`. `where` it met him; without it, his chest
func hurt(damage: float, n: Vector3, where := Vector3.INF) -> void:
	if state in ["dead", "gone"]: return
	if horse: get_off()
	if theft: # hurt in the middle of it: the man he holds still falls
		if theft.t >= 0.0: theft.lets_go()
		theft.man.held = false; theft = null
	_leaves()
	health -= damage; soak = minf(.7, soak + .3); guard = -1.0; _push = n * 5.5; _queue = ""
	fx.sound("ouch", -5.0); fx.hold(.08, .25, .5); Settings.rumble(.7, 1.0, .25)
	t = 0.0; step = -1.0; low = false; kneeling = false; var had := state
	if state in ["climb", "glide", "air"] and health > 0.0: _lose_hold(); return
	if where == Vector3.INF: where = position + Vector3(0, 1.25, 0) - n * .15
	if full: _wound(_place(where - n * .4, where + n * .4), rules.data.full["heavy" if damage > 1.0 else "light"] * .5)
	var push: Vector3 = n * rules.data.body["heavy" if damage > 1.0 else "light"]
	if health <= 0.0: _cliff = had == "climb"; state = "dead"; hat = null; _drop(where, push); died.emit()
	else: state = "hurt"; mat.set_shader_parameter("hidden", -1); play("hurt", .05, 1.0, 0.0, true); _ache(where, push, damage > 1.0)


func _rival() -> Figure: return foe if is_instance_valid(foe) and foe.alive() else null
func _speed() -> Vector3: return _vel


func _away_from(by: Ronin) -> float:
	return Vector2(by.position.x - position.x, by.position.z - position.z).length()


func tick(dt: float) -> void:
	var now := prey(); _sure -= dt
	if now: _had = now; _sure = rules.data.steal.sure
	t += dt; _rest += dt; _turned += dt; hushed += dt
	if state == "dead" and body: mat.set_shader_parameter("soak", soak * Effects.bloody()); _live(dt); return
	var R := rules.data
	if step >= 0.0: step += dt
	if state in ["attack", "dodge"] and not up(): state = "hurt"; t = 0.0; step = -1.0; _queue = "" # he fell in the middle of it
	var go := Vector3.ZERO
	match state:
		"ground": go = _walk(dt)
		"attack": go = _attack(dt)
		"dodge":
			go = carried(time, time + dt) / maxf(dt, .0001)
			if t > .3 and _queue == "pass": _begin("pass")
			elif t > .42: _settle()
		"hurt":
			if t > .36 and up(): _settle()
		"air", "glide": _fly(dt); _live(dt); return
		"climb": _climb(dt); _live(dt); return
		"ride": _ride(dt); return
		"exec": _steal(dt); return
		"take": _take(dt); return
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
		# only when he goes right at it: who runs along a rock, or brushes past one, does not hang on it all of a sudden
		var g := world.slope(p.x, p.z); var at_it: bool = Vector2(stick.x, stick.z).normalized().dot(g.normalized()) > R.at_rock
		if at_it and world.kind(p.x, p.z) == Valley.Kind.ROCK and world.height(p.x, p.z) > position.y + .35: _reach += dt
		else: _reach = 0.0
		if _reach > .16 and stamina > 10.0: _grab(p); advance(dt); return
	if state == "ground" and world.wall(to.x, to.z) > .3: safe = to
	var went := (to - position) / maxf(dt, .0001)
	if man == null or _ease > 0.0: position = to
	# what stands in his way takes his speed, and turns him along it
	var held := state == "ground" and guard < 0.0 and _vel.length() > .3 and Vector2(went.x, went.z).length() < _vel.length() * .8
	_real = Vector2(went.x, went.z).length(); _stuck = move_toward(_stuck, float(held), dt * 7.0)
	if held: _vel = _vel.lerp(Vector3(went.x, 0, went.z), 1.0 - exp(-dt * 12.0))
	_tread(dt)
	mat.set_shader_parameter("soak", soak * Effects.bloody()); mat.set_shader_parameter("gore", gore * Effects.bloody())
	advance(dt); _plant(dt, went); _live(dt); _through(dt)


func _afoot() -> bool: return horse == null and _rock == null


## His feet find the ground, uphill and down
func _tread(dt: float) -> void:
	var a := Basis(Vector3.UP, yaw) * Vector3(.3, 0, 0); var b := forward() * .3; var p := position
	var to := Vector2(world.height(p.x + a.x, p.z + a.z) - world.height(p.x - a.x, p.z - a.z), world.height(p.x + b.x, p.z + b.z) - world.height(p.x - b.x, p.z - b.z)) / .6
	slope = slope.lerp(to.limit_length(1.0), 1.0 - exp(-dt * 14.0))


## While he blocks his feet are put down one by one, whichever way he goes or turns; and so they are when he stops or turns on the spot
func _plant(dt: float, went: Vector3) -> void:
	var stands := clip in STANDS and body == null
	if state != "ground" or man or clip != "guard" and not stands:
		_steps = null; if clip == "guard" or clip in STANDS: _placed = []
		return
	if _steps == null or _steps.plain != stands: _steps = Footwork.new(pose(), world.height, Footwork.APART, 1.0, stands)
	place(_steps.tick(dt, recorded(), went))
	for k in _steps.touched: fx.sound("step", -19.0)


## The blow he feels, and his fall. What he is told to do always comes before the pain
func _live(dt: float) -> void:
	if body: _flesh(dt, state == "dead", state != "hurt" and not (state == "ground" and clip == "stance"), foes)
	if hat and state == "dead": _hat(dt, true)


## His blade goes through what stands in its way: bamboo and cloth
func _through(dt: float) -> void:
	if state != "attack" or move == "kick" or absf(t - rules.contact(move)) > .16: _edge.clear(); return
	var now := blade()
	if _edge and _edge[1].distance_to(now[1]) > rules.data.cuts_from * dt:
		for q in world.cut(_edge, now):
			var way := (now[1] - _edge[1]).normalized()
			if q.what == "cloth": fx.sound("dodge", -8.0, .7); continue
			fx.sound("block", -5.0, .6); fx.hold(.02); Settings.rumble(.3, .1, .06)
			for k in 9: fx.leaf(q.at + Vector3(randf_range(-.4, .4), randf_range(0, 2.2), randf_range(-.4, .4)), way * .3)
	_edge = now


func _grab(p: Vector3) -> void:
	_reach = 0.0; state = "climb"; t = 0.0; high = 0.0; low = false; _spurt = 0.0; _vel = Vector3.ZERO
	# as he is drawn now, whatever had him; from here on the rock has him
	var now := pose(); if body: for q in LivingBody.Part.CLOTH: now[q] = body.parts[q]
	body = null; man = null; _steps = null; play("cling", 0.0); position = Vector3(p.x, world.height(p.x, p.z), p.z); _rock = Climb.new(now, _made.rest, _made.on, world.height, position)
	mat.set_shader_parameter("hidden", _slots() - 1); mat.set_shader_parameter("fists", Vector2(.45, .45)); _cling(0.0); fx.sound("step", -8.0)


func _cling(dt: float, leap := Vector3.ZERO) -> void:
	advance(dt); place(_rock.tick(dt, position, _vel, leap))
	for k in _rock.touched: fx.sound("step", -17.0, randf_range(1.1, 1.35))


## On the rock: the stick goes up, down and across, and it costs strength
func _climb(dt: float) -> void:
	var g := world.slope(position.x, position.z); var steep := g.length(); var up := Vector3(g.x, 0, g.y).normalized() if steep > .01 else forward()
	yaw += clampf(wrapf(atan2(up.x, up.z) - yaw, -PI, PI), -7.0 * dt, 7.0 * dt)
	# where it is less steep he goes faster, and he starts from nothing
	_spurt -= dt; var R := rules.data; var v: float = R.leap if _spurt > 0.0 else lerpf(R.scramble, R.climb, smoothstep(1.0, 2.4, steep)) * smoothstep(.05, .40, _rock.age)
	# up is towards the rock, whichever way the picture looks; across is across
	var side := Vector3(-up.z, 0, up.x); var rise := stick.dot(up); var across := stick.dot(side)
	if _spurt > 0.0 and absf(across) < .6: rise = 1.0 # a leap goes up, or to the side when he is told
	var go := up * rise * v / sqrt(1.0 + steep * steep) + side * across * v * .8
	var moving := stick.length() > .15 or _spurt > 0.0
	if moving: stamina -= rules.data.climb_cost * dt * (.4 if rise < -.2 else 1.0)
	# hanging still he gets his breath back, slowly
	else: stamina = minf(rules.data.stamina, stamina + rules.data.cling_back * dt)
	_rest = 0.0
	go.y = 0.0; var flat := Vector3(_vel.x, 0, _vel.z).lerp(go, 1.0 - exp(-dt * (30.0 if _spurt > 0.0 else 9.0)))
	var to := position + flat * dt
	match world.kind(to.x, to.z):
		Valley.Kind.THING: to = position
		Valley.Kind.WATER: drowned.emit(); return
		Valley.Kind.FREE:
			to = world.inside(to, .4); position = position.lerp(to, .5); position.y = world.height(position.x, position.z); state = "ground"; t = 0.0; _vel = up * 1.5 * signf(rise); _rock = null; mat.set_shader_parameter("fists", Vector2.ZERO); play("sheathed" if calm else "stance", .34); advance(dt); return
	to.y = world.height(to.x, to.z); _vel = (to - position) / maxf(dt, .0001); position = to
	_cling(dt, go + Vector3.UP * (go.x * g.x + go.z * g.y) if _spurt > 0.0 else Vector3.ZERO)
	if stamina <= 0.0: _lose_hold()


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
				if _fall < -13.0: hurt(1.0, forward() * .4)
				else: play("stance", .12)
	if state != "hurt": mat.set_shader_parameter("hidden", _slots() - 1)
	advance(dt)


func _slots() -> int:
	return int(_info.slots)


## Whom he could take from behind just now: the nearest who has not noticed him and does not look his way
func prey() -> Ronin:
	if state != "ground" or weak or bare or not up(): return null
	var R: Dictionary = rules.data.steal; var best: Ronin = null; var s: float = R.near
	for f in foes:
		if f.kind == "rider" or not f.unaware() or absf(f._off()) < R.off or absf(f.position.y - position.y) > 1.2: continue
		var l := _flat(f); var on := f.position.lerp(position, .5)
		if l < s and world.wall(on.x, on.z) > .05: s = l; best = f
	return best


# Who wakes between the press of the button and the cut a moment later is taken all the same, as long as he has not turned
func _steals() -> bool:
	var f := prey(); var R: Dictionary = rules.data.steal
	if f == null and _sure > 0.0 and is_instance_valid(_had) and state == "ground" and up() and _had.alive() and not _had.held and absf(_had._off()) > R.off * .7 and _flat(_had) < R.near * 1.15: f = _had
	if f: quiet(f)
	return f != null


## Comes up behind somebody who does not know that he is there
func quiet(f: Ronin) -> void:
	_bent = low; state = "exec"; t = 0.0; low = false; kneeling = false; calm = false; guard = -1.0; step = -1.0; _queue = ""; _vel = Vector3.ZERO; _push = Vector3.ZERO; body = null; man = null; _steps = null
	f.held = true; theft = QuietKill.new(self, f); stole.emit(f)


func _steal(dt: float) -> void:
	if is_instance_valid(theft.man) and theft.tick(dt): mat.set_shader_parameter("gore", gore * Effects.bloody()); return
	# down again as he was, the blade away
	theft = null; state = "ground"; t = 0.0; _rest = 0.0; hushed = 0.0; low = _bent; play("sneak" if low else "stance", .45); advance(dt)


# ---------------------------------------------------------------- pulling something out

## He steps up to what is stuck at `where` (the middle of the hilt; of the kite the place where he takes hold of it), and pulls it out.
## `what`: "sword" or "kite"; `way`: where the blade points (he stands on the side of the hilt). The state is "take" until he is done, and `took` is emitted as it comes free.
## Gives back whether he began: only on his feet, and with nothing else to do
func take(what: String, where: Vector3, way := Vector3.DOWN) -> bool:
	if state != "ground" or not up(): return false
	way = way.normalized(); var level := what == "sword" and Vector2(way.x, way.z).length() > .6; var tells: Dictionary = Acted.book()["sword_down" if what == "sword" and not level else what]; var d := -way if level else position - where; var a := atan2(d.x, d.z); var spot := world.slide(position, Vector3.ZERO)
	# where he stands best: near enough, where there is room, and rather on the side he comes from
	var best := INF
	for l: float in [0.0, .1, .2, .32]:
		for k in 1 if level else 25:
			var off := (k + 1) / 2 * .26 * (1.0 if k % 2 else -1.0); var p := Vector3(where.x + sin(a + off) * (tells.apart + l), 0, where.z + cos(a + off) * (tells.apart + l))
			if world.wall(p.x, p.z) < .12 or world.kind(p.x, p.z) != Valley.Kind.FREE: continue
			var much := absf(off) + l * 9.0
			if much < best: best = much; spot = Vector3(p.x, world.height(p.x, p.z), p.z)
	state = "take"; t = 0.0; low = false; kneeling = false; guard = -1.0; step = -1.0; _queue = ""; _push = Vector3.ZERO; body = null; man = null; _steps = null; _act = null
	_wants = { what = what, where = where, way = way, spot = spot, tells = tells, n = 0 }; return true


func _leaves() -> void:
	if not _wants.is_empty(): _wants = {}; _act = null; _kite.visible = false; _kite.transform = Transform3D.IDENTITY


func _take(dt: float) -> void:
	var w := _wants; var to: Vector3 = w.spot - position; to.y = 0.0; var far := to.length(); var face := atan2(w.where.x - w.spot.x, w.where.z - w.spot.z)
	if _act == null:
		# the last steps, as he walks
		if far > .30 and t < 4.0:
			_vel = _vel.lerp(to / far * minf(rules.data.walk, .6 + far * 1.6), 1.0 - exp(-dt * rules.data.gathers)); yaw += clampf(wrapf(atan2(to.x, to.z) - yaw, -PI, PI), -rules.data.turns * dt, rules.data.turns * dt)
			mat.set_shader_parameter("hidden", _slots() - 1); _pace(_vel.length()); _gait = ""; position = world.slide(position, _vel * dt, .1); advance(dt); return
		t = 0.0; _vel = Vector3.ZERO; mat.set_shader_parameter("fists", Vector2.ZERO); var sword: bool = w.what == "sword"
		_act = Acted.new(w.tells, _made.held if sword else _made.rest, _made.holds if sword else _made.on, _made.blade if sword else Vector3.ZERO, 1.0, world.height, pose(), w.tells.grip)
		_act.anchors = { "hilt" if sword else "kite": w.where }
		if sword: _act.anchors.way = w.way
		w.from = position; w.yaw = yaw
	var was := t - dt; var k := smoothstep(0.0, 1.0, t / float(w.tells.grip)); position = (w.from as Vector3).lerp(w.spot, k); position.y = world.height(position.x, position.z); yaw = lerp_angle(w.yaw, face, k); _act.t = t
	var shake := 0.0
	for h: Array in w.tells.heaves:
		if was < h[0] and t >= h[0]: fx.sound("grunt", -13.0 + 3.0 * w.n); w.n += 1; Settings.rumble(.2, .1, .25)
		if t > h[0] and t < h[1]: shake = .006 * smoothstep(h[0], h[1], t)
	if was < w.tells.holds and t >= w.tells.holds:
		if w.what == "sword": bare = false; mat.set_shader_parameter("hidden", -1); fx.sound("draw", -3.0); fx.sound("thud", -12.0, 1.5)
		else: fx.sound("dodge", -6.0, .6); _kite.visible = true
		for q in 7: fx.leaf(w.where + Vector3(randf_range(-.3, .3), randf_range(-.2, .3), randf_range(-.3, .3)), -forward() * .4)
		Settings.rumble(.5, .3, .15); took.emit(w.what)
	advance(dt); place(_act.parts(position, yaw, shake))
	if w.what == "kite" and _kite.visible: _shows_kite()
	if t >= w.tells.end: position = world.slide(position, forward() * float(w.tells.ends), .1); _leaves(); state = "ground"; t = 0.0; calm = true; play("sheathed", .45); advance(0.0)


# The kite between his two hands, and folded away
func _shows_kite() -> void:
	var p := pose(); var home := _home().affine_inverse(); var mid := home * ((p[LivingBody.Part.HAND_L].origin + p[LivingBody.Part.HAND_R].origin) * .5); var k: float = smoothstep(_wants.tells.end - .55, _wants.tells.end - .1, t)
	var b := Basis(Vector3.RIGHT, -1.25).scaled_local(Vector3(.34 * (1.0 - .85 * k), .34, .34 * (1.0 - .3 * k))); _kite.transform = Transform3D(b, mid + Vector3(0, .10, .08) - b * _kite.mesh.get_aabb().get_center())
	if k >= 1.0: _kite.visible = false


func _settle() -> void:
	state = "ground"; step = -1.0; t = 0.0
	var q := _queue; _queue = ""
	if q == "dodge": _dodge()
	elif q == "cleave": _begin("cleave")
	elif q == "l1": _begin(_opening())


func _walk(dt: float) -> Vector3:
	var R := rules.data
	if _block and not bare and _turned > .25: guard = maxf(0.0, guard) + (dt if guard >= 0.0 else 0.0)
	else: guard = -1.0
	var near := _away() < 8.0
	var l := stick.length()
	var run := hurry and l > .6 and stamina > 0.0 and guard < 0.0 and not weak
	if run: low = false
	if l > .15: kneeling = false
	var v: float = 0.0 if l < .08 else R.guard_walk * l if guard >= 0.0 else 1.25 * l if weak else R.sneak * l if low else (R.calm_run if calm else R.sprint) if run else lerpf(R.walk, R.stroll if calm else R.run, smoothstep(.45, .95, l)) * minf(1.0, l * 2.2)
	if run and not calm: stamina -= R.sprint_cost * dt; _rest = 0.0 # with nobody near he can run as far as he likes
	# uphill he is slower, and down he does not race either: what counts is the way along the ground
	if v > 0.0: var g := world.slope(position.x, position.z); var rise := (g.x * stick.x + g.y * stick.z) / l; v *= (1.0 - R.uphill * clampf(rise, 0.0, 1.0)) / sqrt(1.0 + rise * rise)
	_vel = _vel.lerp(stick.normalized() * v, 1.0 - exp(-dt * R.gathers)) if guard >= 0.0 else gains(_vel, stick.normalized() * v, yaw, R.weight.calm if calm else R.weight.fight, dt)
	var s := _vel.length(); var way := yaw
	if guard >= 0.0 or l < .08:
		if near: way = _to_foe()
	else: way = atan2(_vel.x, _vel.z) if s > .6 else atan2(stick.x, stick.z) # under way he looks where he goes, also along a wall
	yaw += clampf(wrapf(way - yaw, -PI, PI), -R.turns * dt, R.turns * dt)
	if _turned < .32: return Vector3.ZERO
	s = lerpf(s, minf(s, _real), _stuck) # against a wall his legs do not run on
	mat.set_shader_parameter("hidden", _slots() - 1 if (calm or low or weak or bare) and guard < 0.0 else -1)
	if guard >= 0.0: play("guard", .08)
	elif kneeling: play("kneel", .5)
	elif low or weak: play("sneak_f" if s > .3 else "sneak", .25, clampf(s / 2.0, .5, 1.3) if s > .3 else 1.0)
	elif s < .35: play("bare" if bare else "sheathed" if calm else "stance", .22)
	else: _pace(s)
	if _gait == "": mat.set_shader_parameter("fists", Vector2.ZERO)
	# a step is heard when a heel comes down; the softer movements have none that can be told
	var going := _gait != ""; var at := time * FPS / Gait.PICTURES * 2.0 if going else _foot / .78
	_foot += s * dt
	if s > .8 and guard < 0.0 and floorf(at) != _heel: fx.sound("step", -26.0 if low else -17.0 if s < 2.35 else -14.0 if s < 4.3 else -11.0)
	_heel = floorf(at); _gait = ""
	return _vel


## His speed a moment later, when he wants to have `wish` and looks towards `face`. Nobody is at full speed at once, stops dead, or runs
## backwards: he turns in a bow, and where the way goes back he stops first. `w`: metres a second he gains in a second, loses in one,
## gains above a walk, and radians a second he can bend his way
static func gains(v: Vector3, wish: Vector3, face: float, w: Array, dt: float) -> Vector3:
	var s := v.length(); var most := wish.length(); var slower: float = maxf(0.0, s - w[1] * dt)
	if most < .01: return v.normalized() * slower if slower > .02 else Vector3.ZERO
	var to := wish / most
	if s < .6: return to * minf(most, maxf(s, .03) + w[0] * dt * maxf(.1, cos(wrapf(atan2(to.x, to.z) - face, -PI, PI))))
	var u := v / s; var off := u.signed_angle_to(to, Vector3.UP)
	if absf(off) > 2.0: return u * slower
	most *= 1.0 - .22 * absf(off)
	return u.rotated(Vector3.UP, clampf(off, -w[3] * dt, w[3] * dt)) * (minf(most, s + (w[0] if s < 1.8 else w[2]) * dt) if most > s else maxf(most, slower))


# At `s` metres a second. From one pace into the next he goes on with the same foot
func _pace(s: float) -> void:
	var going: bool = clip != "walk_f" and clip.get_slice("_", 0) in Gait.PACES; _gait = Gait.pace(s, clip.get_slice("_", 0) if going else ""); var n := _gait + ("_bare" if bare else "_calm" if calm else "")
	# out of standing the foot that is behind goes first, over the one that stands
	var from := 0.0
	if not going: var p := pose(); from = (.30 if (p[LivingBody.Part.FOOT_L].origin - p[LivingBody.Part.FOOT_R].origin).dot(_vel) > 0.0 else .80) * Gait.PICTURES / FPS
	mat.set_shader_parameter("fists", Vector2.ZERO if _gait == "walk" else Vector2.ONE if bare else Vector2(0, 1) if calm else Vector2(1, 0))
	play(n, .24, Gait.rate(_gait, s), fposmod(time, Gait.PICTURES / FPS) if going else from)


func _attack(dt: float) -> Vector3:
	mat.set_shader_parameter("hidden", -1)
	var c: Dictionary = rules.data.hero[move]
	var at := rules.contact(move)
	yaw += clampf(wrapf(_aim - yaw, -PI, PI), -18.0 * dt, 18.0 * dt)
	if t - dt < at - .06 and t >= at - .06: fx.sound(c.sound, -7.0)
	if not _hit and t >= at:
		_hit = true
		if move == "kick" and is_instance_valid(_boot): _boot.kick(_kick_way(), rules.data.keg, fx); Settings.rumble(.4, .3, .1)
		for q in kegs: if q.position.distance_to(position) < 3.5 and rules.reaches(move, _flat(q), wrapf(atan2(q.position.x - position.x, q.position.z - position.z) - yaw, -PI, PI)): q.light(rules.data.keg.fuse, fx)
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


# ---------------------------------------------------------------- powder

func _flat(q: Node3D) -> float:
	return Vector2(q.position.x - position.x, q.position.z - position.z).length()


## The keg at his feet, when no man is nearer
func _keg_near() -> Keg:
	var best: Keg = null; var s: float = rules.data.keg.near; var way := atan2(stick.x, stick.z) if stick.length() > .3 else yaw
	for q in kegs:
		var l := _flat(q)
		if l < s and (l < .9 or absf(wrapf(atan2(q.position.x - position.x, q.position.z - position.z) - way, -PI, PI)) < 1.5): s = l; best = q
	if foes.any(func(f: Ronin) -> bool: return f.alive() and not f.hidden and _flat(f) < minf(1.7, s)): return null
	return best


## It rolls to a man who stands about there, else straight on
func _kick_way() -> Vector3:
	var way := atan2(stick.x, stick.z) if stick.length() > .3 else yaw; var o := Vector3(sin(way), 0, cos(way)); var best := INF
	for f in foes:
		if not f.alive() or f.hidden: continue
		var d := f.position + f._vel * .35 - _boot.position; d.y = 0; var off := absf(wrapf(atan2(d.x, d.z) - way, -PI, PI))
		if d.length() < 15.0 and off < .8 and d.length() + off * 6.0 < best: best = d.length() + off * 6.0; o = d.normalized()
	return o


# ---------------------------------------------------------------- in the saddle

## Up on a horse that has lost its rider
func mount(h: Horse) -> void:
	mend(); horse = h; var at := h.position; at.y = world.height(at.x, at.z); yaw = h.rotation.y; rotation.y = yaw; _hop = (position - at).rotated(Vector3.UP, -yaw) - Vector3(0, .9, 0); position = at
	h.get_parent().remove_child(h); h.transform = Transform3D.IDENTITY; add_child(h)
	state = "ride"; t = 0.0; low = false; kneeling = false; calm = false; guard = -1.0; step = -1.0; high = 0.0; _queue = ""; _swung = 9.0; _trod.clear(); _push = Vector3.ZERO
	mat.set_shader_parameter("hidden", -1); play("ride", .2); fx.sound("draw", -8.0); fx.sound("dodge", -10.0)


## Down again, beside it
func get_off() -> void:
	if not horse: return
	var h := horse; horse = null; var at := h.global_transform; remove_child(h); h.transform = at; h._t = 0.0; h.tired = t > rules.data.horse.tired; _lift(Vector3.ZERO); threw.emit(h)
	position = world.slide(position, Vector3(forward().z, 0, -forward().x) * .8); state = "ground"; t = 0.0; _vel = forward() * minf(3.0, h.speed); play("stance", .2)


func _lift(by: Vector3) -> void:
	for m in get_children(): if m is MeshInstance3D: m.position = by


## The stick steers. Whoever stands in front goes under
func _ride(dt: float) -> void:
	var R: Dictionary = rules.data.horse; var l := minf(1.0, stick.length()); var led := l > .15; stamina = minf(rules.data.stamina, stamina + rules.data.stamina_back * dt); _swung += dt
	guard = maxf(0.0, guard) + (dt if guard >= 0.0 else 0.0) if _block else -1.0
	var v: float = (R.reins if led else 0.0) if _block else R.gallop if led else R.walk
	var was := yaw; yaw = Horse.turned(yaw, atan2(stick.x, stick.z) if led else yaw, R.turn * dt, world, position); _lean = lerpf(_lean, clampf((yaw - was) / dt * -.12, -.28, .28), 1.0 - exp(-dt * 6.0))
	var pace := lerpf(horse.speed, v, 1.0 - exp(-dt * (1.7 if v > horse.speed else 2.6))); var to := world.slide(position, forward() * pace * dt, .5)
	if Vector2(to.x - position.x, to.z - position.z).length() < pace * dt * .6: pace *= exp(-dt * 4.0)
	position = to; _vel = forward() * pace
	for k in horse.gallop(dt, pace, _lean): fx.sound("thud", -11.0, 1.3); fx.sound("step", -9.0, .8)
	if pace > 5.0: _trample(pace)
	_past()
	if horse == null: return
	var up := smoothstep(0.0, .28, t); _lift(_hop * (1.0 - up) + Vector3(0, horse.bob + .5 * sin(PI * up), 0))
	if _swung > rules.length("saddle"): play("ride_guard" if guard >= 0.0 else "ride", .2)
	mat.set_shader_parameter("soak", soak * Effects.bloody()); mat.set_shader_parameter("gore", gore * Effects.bloody()); advance(dt)
	if t > R.tired and _swung > .6: get_off()


## Metres ahead of him, and to his right (below zero: to his left)
func _from_saddle(f: Ronin) -> Vector2:
	var d := f.position - position; var w := forward(); return Vector2(d.x * w.x + d.z * w.z, d.z * w.x - d.x * w.z)


func _trample(pace: float) -> void:
	var R: Dictionary = rules.data.horse
	for f: Ronin in foes.duplicate():
		if not f.alive() or f.hidden or f.mounted or _trod.get(f, -9.0) > t: continue
		var q := _from_saddle(f)
		if q.x < -.2 or q.x > 1.5 or absf(q.y) > .78 or absf(f.position.y - position.y) > 1.6: continue
		_trod[f] = t + 1.2; var big: bool = f.kind in ["brute", "duelist", "raizo"]; var side := Vector3(-forward().z, 0, forward().x) * (1.0 if q.y > 0.0 else -1.0)
		fx.sound("thud", 0.0, .8); fx.sound("heavy", -8.0); Settings.rumble(.7, .5, .15); horse.speed *= .45 if big else .86
		f.flung(forward() * pace * .7 + Vector3(0, 3.4, 0) + side * 2.6, minf(f.health - .5, .5) if big else R.trample)


## Up goes the blade, on the side where somebody is
func _slash() -> void:
	if _swung < rules.length("saddle") * .8: return
	var best := 7.0; var to: Ronin = null
	for f in foes:
		if f.alive() and not f.hidden and _flat(f) < best and _from_saddle(f).x > -.8: best = _flat(f); to = f
	_hand = -_hand if to == null else 1.0 if _from_saddle(to).y > 0.0 else -1.0
	_swung = 0.0; _met.clear(); play("ride_right" if _hand > 0.0 else "ride_left", .06, 1.0, 0.0, true); fx.sound("swing2", -6.0)


## The blade on its way past them
func _past() -> void:
	if absf(_swung - rules.contact("saddle")) > .11: return
	var far: float = rules.data.hero.saddle.reach
	for f: Ronin in foes.duplicate():
		var q := _from_saddle(f); var s := q.y * _hand
		if f in _met or not f.alive() or f.hidden or s < -.35 or s > far or q.x < -1.3 or q.x > 2.2 or absf(f.position.y - position.y) > 1.6: continue
		_met.append(f); f.guard = false; f.struck(self, "saddle")
