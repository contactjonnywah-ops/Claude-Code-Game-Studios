class_name LivingFire
extends LivingSense
## He knows fire when he sees or feels it, keeps away from it, and does something about it when it is on him:
## pats out a small one, drops and rolls or runs for water when it is a big one. The fire itself is `flames`.
##
##     var fire := LivingFire.new(); mover.senses.append(fire)
##     fire.flames.sources.append(LivingFlames.fire(Vector3(0, 0, 4), .5))
##     fire.flames.light(mover, LivingBody.Part.SLEEVE_L)

enum Do { CALM, WARY, PAT, RUN, PANIC, DROP, ROLL, CHECK }

const B := preload("res://addons/living_bodies/living_body.gd")
const P := B.Part
const LEARNED := "res://addons/living_bodies/senses/fire.json"
const NAMES: Array[String] = ["calm", "keeps away", "pats", "runs for water", "panics", "drops", "rolls", "checks himself"]
## Before anything is learned. `see`: what makes a glow a fire: base, glow, flicker, smoke, warmth on his skin
const START := {
	see = [-2.0, 1.0, 1.0, 1.0, 1.0],
	away = { ahead = 1.2, dread = .6, bear = 1.4, turn = .5, stay = .3 },
	pat = { beat = .30, uneven = .4, high = .20, press = .015, wander = .05, swift = 6.0, fold = .85 },
}
const RANGE := {
	away = { ahead = [.6, 3.0], dread = [.1, 3.0], bear = [.8, 2.2], turn = [.1, 1.5], stay = [0.0, 1.0] },
	pat = { beat = [.20, .42], uneven = [.30, .6], high = [.15, .32], press = [-.01, .04], wander = [.03, .09], swift = [4.5, 9.0], fold = [.7, .97] },
}
const NOTICES := .30                    ## seconds he needs at least before he knows that he burns
const ENGULFED := 1.7                   ## that much fire on him (parts that burn fully), and patting is no use
const MANY := 5                         ## or that many parts
const FUSS := 1.8                       ## seconds he tries to reach his own back
const WATER := 2.6                      ## seconds of running to water he can bear; longer, he drops and rolls
const KNEEL := .42                       ## seconds down to his knees
const SHIELDS := .8                     ## kW/m2 on his face, and an arm goes up before it
const ROUNDS := 1.4                     ## turns he makes at least: he cannot see whether his back is out
const REFLEX := .09                     ## a hand pulls back that long after it is burnt

var flames := LivingFlames.new()
var waters: Array[Dictionary] = []      ## ponds and the like: { at, radius }
var doing := Do.CALM
var knows: Array[float] = []            ## how sure he is of each of flames.sources, 0 to 1
var log_ := { strokes = 0, landed = 0, turns = 0.0, burnt_hand = 0, noticed = -1.0, out = -1.0 } ## what happened to him
var roll := LivingRoll.new()
var learned: Dictionary

var _r := RandomNumberGenerator.new()
var _clock := 0.0
var _since := 0.0                       # seconds of doing this
var _lit := -1.0                        # when he caught fire
var _felt := 0.0                        # 1: he knows that he burns
var _part := -1                         # the part he pats
var _want := Vector3.ZERO               # what was asked of him before he had his own idea
var _face := NAN
var _lent := false
var _turned := 0.0                      # how far he goes round a fire
var _much: Array[float] = [.0, .0]      # how much each arm does what this sense wants
var _at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]     # and where the hand is, seen from his hips
var _pole: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
var _beat: Array[float] = [.0, .5]      # how far each hand is in its stroke, 0 to 1
var _long: Array[float] = [.25, .25]
var _high: Array[float] = [.15, .15]
var _off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _far: Array[bool] = [true, true]    # the hand was off since it last landed
var _was: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _fast: Array[float] = [.0, .0]
var _bend := 0.0                        # how far he bends down to reach
var _tilt := 0.0
var _shin := -1                         # the leg that burns below the knee: he kneels on the other
var _stamp := 0.0
var _stamps := -1
var _pull: Array[float] = [-1.0, -1.0]  # seconds since that hand was burnt; -1: not
var _wary := Vector3.ZERO               # the fire he minds most
var _shy := 0.0                         # how much he shields his face
var _look := Vector3.ZERO               # where he looks, smoothed, from his head
var _begun := PackedVector3Array()
var _spent := 0.0                       # seconds he could not reach it
var _idle := 0.0
var _least_turns := 0.0                 # log_.turns he goes on to at least
var _knees := 0.0                       # seconds until he is on his knees
var _hurts := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _firm := PackedFloat32Array()


## `learned_`: as in LEARNED; empty: read from there
func _init(learned_ := {}, seed_ := 1) -> void:
	_r.seed = seed_; learned = START.duplicate(true); var o: Dictionary = learned_ if learned_ else known()
	for n: String in o: if learned.get(n) is Dictionary: learned[n].merge(o[n], true)
	else: learned[n] = o[n]
	if learned.has("roll"): var l: Dictionary = LivingRoll.START.duplicate(); l.merge(learned.roll, true); roll.learned = l
	_firm.resize(B.COUNT)


static func known() -> Dictionary:
	var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEARNED)) if FileAccess.file_exists(LEARNED) else null
	return o if o is Dictionary else {}


## In a word or two
func word() -> String: return NAMES[doing]


func think(man: LivingMover, dt: float) -> void:
	_clock += dt; _since += dt; flames.tick(man, dt); _lent = false
	if man.dead: return
	_want = man.want; _face = man.face; _lent = true
	_recognise(man, dt); _notice(man, dt); _reflex(man, dt); _decide(man)
	match doing:
		Do.CALM, Do.WARY: _keep_away(man, dt)
		Do.PAT: _keep_away(man, dt); _slow(man)
		Do.RUN:
			var to := _pond(man).get("at", man.at) as Vector3 - man.at; to.y = 0.0; man.want = to.normalized() * 3.3; man.face = NAN
		Do.PANIC: man.want = _want.limit_length(.5); man.face = man.yaw + .9 * sin(_since * 9.0)


## What he sees glow and flicker, what smokes and what warms him: sure of it after a moment
func _recognise(man: LivingMover, dt: float) -> void:
	while knows.size() < flames.sources.size(): knows.append(0.0)
	var head := man.body.points[B.HEAD]; _wary = Vector3.INF; var worst := .15
	for k in flames.sources.size():
		var s := flames.sources[k]; var at: Vector3 = s.at + Vector3.UP * float(s.get("size", .3)) * .6; var felt := LivingFlames.from_(s, head); var sees_ := sees(man, at, 4.0 + 12.0 * float(s.get("size", .3)), 1.25)
		if sees_: knows[k] = move_toward(knows[k], float(is_fire(learned.see, s, felt)), dt / .28)
		elif felt > .9: knows[k] = move_toward(knows[k], 1.0, dt / .8)
		else: knows[k] = move_toward(knows[k], 0.0, dt / 6.0)
		var here := LivingFlames.from_(s, man.at + Vector3.UP * man._low)
		if knows[k] > .5 and here > worst: worst = here; _wary = s.at


## `see`: as in START. `felt`: kW/m2 on his face
static func is_fire(see: Array, s: Dictionary, felt: float) -> bool:
	return float(see[0]) + float(see[1]) * float(s.get("glow", 0.0)) + float(see[2]) * float(s.get("flicker", 0.0)) + float(see[3]) * float(s.get("smoke", 0.0)) + float(see[4]) * minf(felt, 2.0) > 0.0


## A flame before his eyes he sees at once; one behind him he only feels when it has come through
func _notice(man: LivingMover, dt: float) -> void:
	var most := 0.0
	for q in 18:
		if flames.burn[q] <= 0.0: continue
		var shown := .9 if sees(man, flames.spot(man, q), 3.0, 1.35) and q not in [P.HEAD] else .25; most = maxf(most, shown + flames.burn[q] * 3.0)
	if flames.count() == 0:
		if _lit >= 0.0 and doing not in [Do.DROP, Do.ROLL]: _lit = -1.0; log_.out = _clock
		_felt = move_toward(_felt, 0.0, dt * 2.0)
	else:
		if _lit < 0.0: _lit = _clock; log_.noticed = -1.0; log_.out = -1.0
		if _clock - _lit > NOTICES or flames.total() > 1.0: _felt = minf(1.0, _felt + most * dt / .45)
		if _felt >= 1.0 and log_.noticed < 0.0: log_.noticed = _clock - _lit
	# what the fire did to him stays
	var o := flames.wounds()
	for q in 6:
		if o[q] <= _hurts[q] or doing in [Do.DROP, Do.ROLL, Do.PANIC]: continue
		_hurts[q] = minf(o[q], _hurts[q] + dt * .8); man.wounds[q] = maxf(man.wounds[q], _hurts[q])


## A hand on something hot comes back by itself, before he knows why
func _reflex(man: LivingMover, dt: float) -> void:
	for e in 2:
		if _pull[e] >= 0.0: _pull[e] += dt; if _pull[e] > 1.5: _pull[e] = -1.0
		if _pull[e] >= 0.0 or doing > Do.PAT: continue
		var hand := man.body.points[B.HAN_L + e]
		for s in flames.sources:
			var d := hand.distance_to(s.at); var skin: float = s.get("skin", 0.0)
			if skin > 0.0 and d < skin + .05 or skin <= 0.0 and LivingFlames.from_(s, hand) > 9.0: _pull[e] = 0.0; _wary = s.at; log_.burnt_hand += 1; flames.harm[P.HAND_L + e] += .05; _at[e] = _seen(man, hand); break


func _go(what: Do) -> void:
	if what == doing: return
	doing = what; _since = 0.0


func _bad() -> bool: return flames.total() > ENGULFED or flames.count(.10) >= MANY


func _decide(man: LivingMover) -> void:
	var low := man.state in [LivingMover.State.FALL, LivingMover.State.LIE] or man.state == LivingMover.State.RISE and man.posture_low()
	match doing:
		Do.CALM, Do.WARY:
			if _felt >= 1.0 and flames.count() and man.state != LivingMover.State.AIR: _part = -1; _spent = 0.0; _go(Do.PANIC if _bad() else Do.PAT)
			else: _go(Do.WARY if _wary.is_finite() else Do.CALM)
		Do.PAT:
			_idle = _idle + 1.0 / 60 if flames.count() == 0 else 0.0
			if _idle > .5: _go(Do.CALM)
			if _bad() or _spent > FUSS: _go(Do.PANIC)
		Do.PANIC:
			if flames.count() == 0: _go(Do.CALM)
			elif low or man.posture != LivingMover.Posture.UPRIGHT and _since > .35: _begin_roll(man); _go(Do.ROLL if low else Do.DROP)
			elif _since > .55 and man.state == LivingMover.State.ON: _go(Do.RUN if _pond(man) else Do.DROP); if doing == Do.DROP: _begin_roll(man)
		Do.RUN:
			var pond := _pond(man, false)
			if low: _begin_roll(man); _go(Do.ROLL)
			elif flames.count() == 0: _go(Do.CALM)
			elif not pond or _since > WATER * 1.6 or man.at.distance_to(pond.at) < float(pond.radius) * .45: _begin_roll(man); _go(Do.DROP)
		Do.DROP: if _knees <= 0.0 and _since > .35 and (roll.lies > .55 or _wet(man) and flames.count() == 0) and _hips(man) < .34 * man._size or _since > 2.2: roll.begin(roll.way); _go(Do.ROLL)
		Do.ROLL: _turn_back(man)
		Do.CHECK:
			if _bad(): _begin_roll(man); _go(Do.ROLL)
			elif _since > 1.3 and (flames.count() == 0 or _since > 4.0): man.state = LivingMover.State.LIE; man._since = .75; _go(Do.CALM); _felt = 1.0 if flames.count() else 0.0


## Water he saw that is near enough
func _pond(man: LivingMover, new := true) -> Dictionary:
	for w in waters:
		var far := man.at.distance_to(w.at) - float(w.radius)
		if man.posture == LivingMover.Posture.UPRIGHT and far / 3.0 < WATER and maxf(man.wounds[4], man.wounds[5]) < .4 and (not new or sees(man, w.at, 12.0, 1.9)): return w
	return {}


# ---------------------------------------------------------------- around a fire

## Goes round what is hot, and stands back from it when it gets too warm
func _keep_away(man: LivingMover, dt: float) -> void:
	var a: Dictionary = learned.away; var near := _wary.is_finite(); var body := man.at + Vector3.UP * .9 * man._size; var warm := _feared(body) if near else 0.0; var v := man.want.length()
	var shy := clampf((_feared(man.body.points[B.HEAD]) - SHIELDS) * 3.0, 0.0, 1.0) if near else 0.0; _shy = move_toward(_shy, shy, dt / (.22 if shy > _shy else 1.2))
	if not near or man.state != LivingMover.State.ON: _turned = 0.0; return
	if v < .05:
		if warm > a.bear: var off := man.at - _wary; off.y = 0.0; man.want = off.normalized() * (.35 + .3 * minf(warm, 3.0)); man.face = atan2(-off.x, -off.z)
		return
	var d := man.want / v; var least := 1e9; var by := 0.0
	for k in range(-15, 16):
		var turn := k * .2; var way := d.rotated(Vector3.UP, turn); var bad := absf(turn) * float(a.turn) + absf(turn - _turned) * float(a.stay)
		for s in 6:
			var x: float = (s + 1) / 6.0 * float(a.ahead) * (1.0 + .5 * v); var q := body + way * x; bad += maxf(0.0, _feared(q) - a.bear) * float(a.dread); if man._wall.call(q.x, q.z) < .3: bad += 1.0
		if bad < least: least = bad; by = turn
	_turned = by; var to := d.rotated(Vector3.UP, by); var hot := _feared(body + to * .6)
	# hotter whichever way he goes: he stops short of it
	man.want = to * v * (1.0 if hot < a.bear * 1.6 or hot < warm else 0.0)


## The warmth of what he knows to be fire
func _feared(at: Vector3) -> float:
	var o := 0.0
	for k in flames.sources.size(): if knows[k] > .5: o += LivingFlames.from_(flames.sources[k], at)
	return o


# ---------------------------------------------------------------- patting

## Slower while he beats at his sleeve; he stops for a leg
func _slow(man: LivingMover) -> void:
	if _part < 0: return
	man.want *= 0.0 if _part in [P.THIGH_L, P.THIGH_R, P.SHIN_L, P.SHIN_R, P.FOOT_L, P.FOOT_R] or _behind(man, _part) else .5
	if man.posture == LivingMover.Posture.CRAWLING: man.want = Vector3.ZERO
	if _behind(man, _part) and man.posture != LivingMover.Posture.CRAWLING: man.face = man.yaw + 1.1 * signf(sin(_since * 5.2))


## On his back, where no hand gets to
func _behind(man: LivingMover, part: int) -> bool: return part == P.CHEST and flames.out(man, part).dot(B._torso(man.body.points, false).z) < -.2


func _choose(man: LivingMover) -> void:
	var most := 0.0; var best := -1
	for q in 18:
		if flames.burn[q] <= 0.0: continue
		var bad := flames.burn[q] + (.15 if q == _part else 0.0) + (.4 if q == P.HEAD else 0.0) - (.35 if _behind(man, q) else 0.0) + .5
		if bad > most: most = bad; best = q
	if best != _part: _part = best; _stamps = -1


## Can that hand do anything about it
func _free(man: LivingMover, e: int, part: int) -> bool:
	if part in [P.ARM_L + e, P.FOREARM_L + e, P.SLEEVE_L + e, P.HAND_L + e] or man.wounds[e] > .75 or _pull[e] >= 0.0 and _pull[e] < .6: return false
	return flames.burn[P.HAND_L + e] < .35


func _hands(man: LivingMover, part: int) -> Array[int]:
	var o: Array[int] = []; var near := flames.spot(man, part); var first := 0 if man.body.points[B.SHO_L].distance_to(near) + man.wounds[0] * .5 < man.body.points[B.SHO_R].distance_to(near) + man.wounds[1] * .5 else 1
	for e: int in [first, 1 - first]: if _free(man, e, part): o.append(e)
	# on all fours the other one holds him; far down only one reaches
	if o.size() > 1 and (man.posture == LivingMover.Posture.CRAWLING and doing != Do.CHECK or part >= P.THIGH_L and part <= P.SHIN_R and doing != Do.CHECK and man.posture != LivingMover.Posture.SITTING): o.resize(1)
	return o


## Quick uneven blows with the flat hand, one hand after the other where both can reach
func _beat_at(man: LivingMover, dt: float) -> void:
	_choose(man); var k: Dictionary = learned.pat; var reach_ := (man._arm[0] + man._arm[1]) * float(k.fold) + .08; var bend := 0.0; var tilt := 0.0; var use: Array[int] = []
	if _bend <= 0.0: _shin = _part - P.SHIN_L if _part in [P.SHIN_L, P.SHIN_R] else -1
	if _part >= 0:
		var n := flames.out(man, _part); var on := flames.spot(man, _part); use = _hands(man, _part); var up := man.posture == LivingMover.Posture.UPRIGHT and man.state == LivingMover.State.ON
		if _part in [P.FOOT_L, P.FOOT_R] and up: use = []; _stamp_out(man, _part - P.FOOT_L, dt)
		elif _stamps >= 0: _stamps = -1
		if use.is_empty() and _part not in [P.FOOT_L, P.FOOT_R]: _spent += dt
		if _behind(man, _part): _spent += dt
		var l := LivingFlames.line(man.body.points, _part); var along := (l[1] - l[0]).normalized() if _part != P.HEAD else B._torso(man.body.points, false).x
		# the far side of an arm he hits from the front
		if use and n.dot(man.body.points[B.SHO_L + use[0]] - on) < 0.0 and _part in [P.ARM_L, P.ARM_R, P.FOREARM_L, P.FOREARM_R]: n = (n * .5 + B._torso(man.body.points, false).z).normalized(); on = flames.middle[_part] + n * float(LivingFlames.WHERE[_part][2]) * man._size
		for q in use.size():
			var e := use[q]; var side := 1.0 - 2.0 * e; var sho := man.body.points[B.SHO_L + e]
			_beat[e] += dt / _long[e]
			if _beat[e] >= 1.0:
				_beat[e] = 0.0; _long[e] = float(k.beat) * (2.0 if use.size() > 1 else 1.0) * (1.0 + float(k.uneven) * _r.randf_range(-1.0, 1.0)); _high[e] = float(k.high) * _r.randf_range(.65, 1.3); _off[e] = along * _r.randf_range(-1.0, 1.0) * float(k.wander); log_.strokes += 1
			# up slowly, down fast, and a moment on it
			var s := _beat[e]; var lift := sin(clampf(s / .55, 0.0, 1.0) * PI * .5) if s < .55 else 1.0 - pow(clampf((s - .55) / .27, 0.0, 1.0), 2.0)
			var palm := (man.body.points[B.HAN_L + e] - man.body.points[B.ELB_L + e]).normalized() * .07 * man._size; var to := on + _off[e] + n * (_high[e] * lift - float(k.press) + .02) - palm
			if _behind(man, _part): to = sho + (B._torso(man.body.points, false) * Vector3(-side * .12, .10 if e == 0 else -.45, -.16)) * man._size + _off[e] * 2.0
			var pole := B._torso(man.body.points, false).x * side * .8 + Vector3.DOWN * .5 - n * .1
			if _part == P.HEAD: pole = B._torso(man.body.points, false).x * side + Vector3.UP * .1
			_hand_to(man, e, to, pole, dt, 1.0)
			if sho.distance_to(on) > reach_ and q == 0 and not (up and man.go.length() > .45): bend = 1.0; tilt = clampf((on - sho).dot(man._left()) * 2.0, -1.0, 1.0)
			elif sho.distance_to(on) > reach_ * .82 and q == 0: bend = -1.0
			_lands(man, e, dt)
		# an arm that burns is held out before him, so that the other can get at it
		for e in 2:
			if _part in [P.FOREARM_L + e, P.SLEEVE_L + e, P.HAND_L + e] and use: _present(man, e, dt)
			elif e not in use:
				# the other one leans on his knee, or keeps his balance while he stamps
				if up and _bend > .3 and e != (_part + 1) % 2: _hand_to(man, e, man.body.points[B.KNE_L + e] + (man._facing() * .03 + Vector3.UP * .09) * man._size, man._left() * (1.0 - 2.0 * e) - man._facing() * .3, dt, 1.0, 4.0)
				elif _stamps >= 0: _hand_to(man, e, man.body.points[B.SHO_L + e] + (man._left() * (1.0 - 2.0 * e) * .36 + Vector3.DOWN * (.26 + .06 * sin(_clock * 11.0 + e)) + man._facing() * .16) * man._size, Vector3.DOWN - man._facing(), dt, .85, 4.0)
				else: _hand_off(e, dt)
	else: for e in 2: _hand_off(e, dt)
	# bends as far as he has to, and stays as long as he needs it
	_bend = clampf(_bend + (bend * 2.6 if bend > 0.0 else 0.0 if bend < 0.0 else -1.8) * dt, 0.0, 1.0); _tilt = lerpf(_tilt, tilt * _bend, minf(1.0, dt * 6.0))


func _present(man: LivingMover, e: int, dt: float) -> void:
	var t := B._torso(man.body.points, false); var side := 1.0 - 2.0 * e; var top := (man.body.points[B.SHO_L] + man.body.points[B.SHO_R]) * .5
	var shake := Vector3(sin(_clock * 31.0), sin(_clock * 37.0 + 1.0), 0.0) * (.03 if _part == P.HAND_L + e else .012)
	_hand_to(man, e, top + t * (Vector3(side * .02, -.25, .28) * man._size + shake), t.x * side - t.y * .8, dt, 1.0)


## Only what really hits counts
func _lands(man: LivingMover, e: int, dt: float) -> void:
	var p := man.body.points; var palm := p[B.HAN_L + e] + (p[B.HAN_L + e] - p[B.ELB_L + e]).normalized() * .07 * man._size; var on := flames.middle[_part]; var gap := gap_(man, palm, _part)
	var from := palm - on; var v := (from - _was[e]) / maxf(dt, 1e-4); _was[e] = from; var down := -v.dot(from.normalized()); _fast[e] = maxf(_fast[e] * exp(-dt * 14.0), down)
	var close := .075 if _part == P.HEAD else .045
	if gap > close + .025: _far[e] = true
	elif gap < close and _far[e] and _fast[e] > .4 and _fast[e] < 20.0: _far[e] = false; log_.landed += 1; flames.pat(_part, _fast[e]); _shake(man); _fast[e] = 0.0


## The whole man shakes with every blow
func _shake(man: LivingMover) -> void: man._pitch_v += .6 * _r.randf_range(-.4, 1.0); man._roll_v += .7 * _r.randf_range(-1.0, 1.0)


## From a hand to the skin of a part
static func gap_(man: LivingMover, hand: Vector3, part: int) -> float:
	var l := LivingFlames.line(man.body.points, part)
	if part == P.HEAD: return hand.distance_to(l[0] + man.parts[part].basis.y * .05 * man._size) - float(LivingFlames.WHERE[part][2]) * man._size
	if part in [P.HAND_L, P.HAND_R]: l[0] = l[1]; l[1] += (l[1] - LivingFlames.line(man.body.points, part)[0]).normalized() * .16 * man._size
	return hand.distance_to(Geometry3D.get_closest_point_to_segment(hand, l[0], l[1])) - float(LivingFlames.WHERE[part][2]) * man._size


## A burning foot is stamped on the ground
func _stamp_out(man: LivingMover, e: int, dt: float) -> void:
	if man._stepping or man.wounds[4 + 1 - e] > .5: _spent += dt * .5; return
	if _stamps < 0: _stamps = 0; _stamp = 0.0; _long[e] = .34
	_stamp += dt / _long[e]
	if _stamp >= 1.0:
		_stamp = 0.0; _stamps += 1; _long[e] = .34 * _r.randf_range(.8, 1.3); log_.strokes += 1
		if man.body.points[B.ANK_L + e].y - man._y(man.body.points[B.ANK_L + e]) < .17 * man._size: log_.landed += 1; flames.pat(P.FOOT_L + e, 3.2)


func _stamp_high() -> float: return .20 * (sin(clampf(_stamp / .6, 0.0, 1.0) * PI * .5) if _stamp < .6 else 1.0 - pow((_stamp - .6) / .4, 2.0)) if _stamps >= 0 else 0.0


# ---------------------------------------------------------------- arms and trunk, whatever moves him

## Where a point is, seen from his hips
func _seen(man: LivingMover, p: Vector3) -> Vector3: return p - (man._p[B.HIP_L] + man._p[B.HIP_R]) * .5


## That hand goes there, no faster than a hand can
func _hand_to(man: LivingMover, e: int, to: Vector3, pole: Vector3, dt: float, much: float, rate := 7.0) -> void:
	var mid := (man.body.points[B.HIP_L] + man.body.points[B.HIP_R]) * .5
	if _much[e] <= 0.0: _at[e] = man.body.points[B.HAN_L + e] - mid; _pole[e] = pole
	_much[e] = move_toward(_much[e], much, dt * rate); _at[e] = _at[e].move_toward(to - mid, float(learned.pat.swift) * dt); _pole[e] = _pole[e].lerp(pole, minf(1.0, dt * 12.0))


func _hand_off(e: int, dt: float) -> void: _much[e] = move_toward(_much[e], 0.0, dt * 3.5)


func shape(man: LivingMover, dt: float, _firm_: PackedFloat32Array) -> void:
	if _lent: man.want = _want; man.face = _face
	if doing in [Do.DROP, Do.ROLL, Do.CHECK]:
		if doing == Do.CHECK and _part >= 0: _glance(man, flames.spot(man, _part) - man.body.points[B.HEAD])
		return
	var idle := true
	match doing:
		Do.PAT: _beat_at(man, dt); idle = false
		Do.PANIC, Do.RUN: _flail(man, dt); idle = false
		_: _shield(man, dt)
	if idle or doing != Do.PAT: _bend = move_toward(_bend, 0.0, dt * 1.8); _tilt = lerpf(_tilt, 0.0, minf(1.0, dt * 6.0)); _stamps = -1
	for e in 2: if _pull[e] >= 0.0 and doing <= Do.PAT: _snatch(man, e, dt)
	_stoop(man)
	for e in 2:
		if _much[e] <= 0.0: continue
		var mid := (man.body.points[B.HIP_L] + man.body.points[B.HIP_R]) * .5; var s := smoothstep(0.0, 1.0, _much[e]); man._arm_to(e, _around(man, mid + _at[e]), _pole[e], s); man._flat[e] *= 1.0 - s
	man._tip(); _watch(man, dt)


## Not through his own trunk and head
func _around(man: LivingMover, to: Vector3) -> Vector3:
	for q: int in [P.CHEST, P.PELVIS, P.HEAD]:
		var l := LivingFlames.line(man._p, q); var near := Geometry3D.get_closest_point_to_segment(to, l[0], l[1]) if q != P.HEAD else l[0]; var d := to - near; var room: float = float(LivingFlames.WHERE[q][2]) * man._size - .01
		if d.length() < room and d.length() > .001: to = near + d.normalized() * room
	return to


## Bends in the hips and knees, his weight kept over his feet, and lifts the foot that burns
func _stoop(man: LivingMover) -> void:
	var lifted := _stamp_high() * man._size
	if man.state != LivingMover.State.ON or _bend <= .001 and _stamps < 0: return
	var p := man._p; var up := man.posture == LivingMover.Posture.UPRIGHT; var f := man._facing(); var l := man._left(); var mid := (p[B.HIP_L] + p[B.HIP_R]) * .5; var b := smoothstep(0.0, 1.0, _bend)
	var over := Basis(f, -.30 * _tilt) * Basis(l, (1.15 if up else .75 if man.posture == LivingMover.Posture.SITTING else 0.0) * b); var k := b if _shin >= 0 and up else 0.0; var by := ((Vector3.DOWN * .30 - f * .15) * b if k <= 0.0 else (Vector3.DOWN * .37 - f * .04) * b) * man._size if up else Vector3.ZERO
	if man.posture == LivingMover.Posture.CRAWLING: return
	if _stamps >= 0: over = Basis(f, (.10 if _part == P.FOOT_R else -.10)) * Basis(l, .30); by += (l * (1.0 if _part == P.FOOT_R else -1.0) * .06 - Vector3.UP * (.05 - .25 * lifted)) * man._size
	for q in [B.SHO_L, B.SHO_R, B.HEAD, B.ELB_L, B.ELB_R, B.HAN_L, B.HAN_R]: p[q] = mid + over * (p[q] - mid) + by
	if up:
		for e in 2:
			var toe := p[B.TOE_L + e] - p[B.ANK_L + e]; var a := p[B.ANK_L + e]; p[B.HIP_L + e] += by; man._p = p
			if k > 0.0:
				# down on the other knee, the shin that burns before him
				a += (f * (.20 if e == _shin else -.24) * k + Vector3.UP * sin(k * PI) * .05) * man._size; a.y = maxf(a.y, man._y(a) + man._sole)
				if e != _shin: toe = toe.lerp((f * .7 + Vector3.DOWN).normalized() * toe.length(), k)
			if lifted > 0.0 and e == _part - P.FOOT_L: a += Vector3.UP * lifted + f * .10 * lifted
			man._shin(e, a, f + l * (1.0 - 2.0 * e) * (.12 + .35 * b)); p = man._p; p[B.TOE_L + e] = p[B.ANK_L + e] + toe
	man._p = p


## Arms out, beating the air; he does not know where to look first
func _flail(man: LivingMover, dt: float) -> void:
	var t := B._torso(man.body.points, false); var runs := doing == Do.RUN
	for e in 2:
		var side := 1.0 - 2.0 * e; var a := _clock * (13.0 + e * 2.3) + e * 1.9; var to := man.body.points[B.SHO_L + e] + t * Vector3(side * (.34 + .08 * sin(a * .7)), -.05 + .20 * sin(a) - (.1 if runs else 0.0), .20 + .13 * cos(a * .83)) * man._size
		_hand_to(man, e, to, Vector3.DOWN + t.x * side * .6, dt, .9)
	man._pitch_v += sin(_clock * 11.0) * 2.0 * dt; man._roll_v += sin(_clock * 8.3) * 3.0 * dt


## A forearm between his face and the heat
func _shield(man: LivingMover, dt: float) -> void:
	var e := -1
	if _shy > 0.0 and _wary.is_finite():
		var head := man._p[B.HEAD]; var to := _wary - head; to.y = 0.0; to = to.normalized(); var side := to.dot(man._left()); e = 0 if side - man.wounds[0] * .8 + (.25 if _much[0] > 0.0 else 0.0) > -man.wounds[1] * .8 + (.25 if _much[1] > 0.0 else 0.0) else 1
		var s := 1.0 - 2.0 * e
		# not with the hand that carries him, not from behind
		if man.wounds[e] > .8 or to.dot(man._facing()) < -.5 or man.state != LivingMover.State.ON or man.posture != LivingMover.Posture.UPRIGHT and man._on[2 + e] and man.want.length() > .05: e = -1
		else: _hand_to(man, e, head + (to * .25 + man._left() * -s * .05 + Vector3.UP * .05) * man._size, Vector3.DOWN * .7 + man._left() * s * .7 + to * .3, dt, _shy, 4.5)
	for q in 2: if q != e: _hand_off(q, dt)


## Back to his chest at once, then he shakes it
func _snatch(man: LivingMover, e: int, dt: float) -> void:
	if _pull[e] < REFLEX: return
	var t := B._torso(man.body.points, false); var side := 1.0 - 2.0 * e; var s := _pull[e]; var shake := Vector3(sin(s * 38.0), cos(s * 38.0), 0) * .045 * smoothstep(.35, .5, s) * smoothstep(1.4, 1.0, s)
	if s > 1.1: _hand_off(e, dt); return
	_hand_to(man, e, man.body.points[B.SHO_L + e] + t * (Vector3(-side * .02, -.20, .22) * man._size + shake), t.x * side - t.y - t.z * .5, dt, 1.0, 12.0); if s < .3 and man.state == LivingMover.State.ON: man._pitch_v -= 3.0 * dt


## Turns his head that way, as far as a neck turns
func _glance(man: LivingMover, to: Vector3) -> void:
	var p := man._p; var up := (p[B.HEAD] - (p[B.SHO_L] + p[B.SHO_R]) * .5).normalized(); var look := B._torso(p, false).z; look = (look - up * look.dot(up)).normalized(); to -= up * to.dot(up)
	if to.length() > .01: man.gaze = look.rotated(up, clampf(look.signed_angle_to(to, up), -1.1, 1.1))


## Looks at what burns, or at the fire he goes round
func _watch(man: LivingMover, dt: float) -> void:
	var head := man.body.points[B.HEAD]; var to := Vector3.ZERO
	if doing == Do.PAT and _part >= 0: to = flames.spot(man, _part) - head
	elif doing == Do.PANIC: to = man.body.points[B.HAN_L if fmod(_since, .5) < .25 else B.HAN_R] - head
	elif doing <= Do.WARY and _pull.max() >= 0.0: to = man.body.points[B.HAN_L if _pull[0] >= 0.0 else B.HAN_R] - head
	elif doing == Do.WARY and _shy < .5: to = _wary + Vector3.UP * .3 - head; if to.length() > 5.0: to = Vector3.ZERO
	if to: _look = _look.lerp(to.normalized(), minf(1.0, dt * 9.0)) if _look else to.normalized(); _glance(man, _look)
	else: _look = Vector3.ZERO; return
	# the neck bends with it
	var top := (man._p[B.SHO_L] + man._p[B.SHO_R]) * .5; var neck := man._p[B.HEAD] - top; var by := _look - neck.normalized() * _look.dot(neck.normalized()); if _look.y < .1 and _part != P.HEAD: man._p[B.HEAD] = top + (neck.normalized() + by * .5 * clampf(-_look.y, 0.0, 1.0)).normalized() * neck.length()


# ---------------------------------------------------------------- down, round and round

func leads(_man: LivingMover) -> bool: return doing in [Do.DROP, Do.ROLL, Do.CHECK]


func _hips(man: LivingMover) -> float: var h := (man.body.points[B.HIP_L] + man.body.points[B.HIP_R]) * .5; return h.y - man._y(h)


## Lies in water: that is enough, and he wants his face out of it
func _wet(man: LivingMover) -> bool: return flames.water.is_valid() and _hips(man) + man.at.y < float(flames.water.call(man.at.x, man.at.z))


## To the side with more room and less fire
func _begin_roll(man: LivingMover) -> void:
	var l := man._left(); var good := 0.0
	for side: float in [1.0, -1.0]:
		var free := 0.0
		for s in 6: var q := man.at + l * side * (s + 1) * .4; if man._wall.call(q.x, q.z) < .35 or flames.warmth(q + Vector3.UP * .2) > 3.0: break
		else: free += 1.0
		good += side * free
	var to := 1.0 if good > .5 else -1.0 if good < -.5 else -1.0 if man.wounds[0] > man.wounds[1] else 1.0
	if man.body.points[B.HEAD].y - man._y(man.body.points[B.HEAD]) < .5 and B._torso(man.body.points, false).z.y < 0.0: to = -to
	_begun = man.body.points.duplicate(); roll.begin(to); man._stepping = false; for e in 2: _much[e] = 0.0
	_least_turns = log_.turns + ROUNDS; _knees = KNEEL if man.state == LivingMover.State.ON and man.posture == LivingMover.Posture.UPRIGHT else 0.0; roll.calm = 0.0; roll.much = [0.0, 0.0]


## Rolls back when he comes to a wall or a fire
func _turn_back(man: LivingMover) -> void:
	var v := man.body.going(); v.y = 0.0; var ahead := man.at + v.normalized() * .55 * man._size
	if v.length() > .12 and (man._wall.call(ahead.x, ahead.z) < .28 or flames.warmth(ahead + Vector3.UP * .1) > 5.0) or roll._stuck > 2.4: log_.turns += absf(roll.turned) / TAU; roll.back(); roll.turned = 0.0; roll._stuck = 0.0


func move(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	man._on = [false, false, false, false]
	match doing:
		Do.DROP: _drop(man, dt, firm)
		Do.ROLL when _wet(man) and flames.count() == 0: man.state = LivingMover.State.LIE; man._since = 1.5; _go(Do.CALM); _felt = 0.0; man._p = man.body.points.duplicate()
		Do.ROLL:
			man.state = LivingMover.State.LIE; var done := flames.total() < .25 and flames.count(.12) == 0; roll.move(man, dt, firm, 1.0)
			# he ends on his back, to look at himself
			if done and (log_.turns + roll.turned / TAU > _least_turns or _since > 5.0) and (roll.phase > 4.7 or roll.phase < .4 or _since > 9.0): log_.turns += roll.turned / TAU; _part = -1; _go(Do.CHECK); for e in 2: _much[e] = 0.0
		Do.CHECK: _check(man, dt, firm)
	man.at = (man.body.points[B.HIP_L] + man.body.points[B.HIP_R]) * .5; man.at.y = man._y(man.at); man.go = Vector3.ZERO; man._v = Vector3.ZERO


## His knees give, he goes down on them, then forward onto his hands and flat
func _drop(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	if _knees <= 0.0: man.state = LivingMover.State.LIE; roll.move(man, dt, firm, 0.0, clampf((_hips(man) - .15) * 4.0, 0.0, 1.0)); return
	_knees -= dt; man.state = LivingMover.State.RISE; var s := 1.0 - clampf(_knees / KNEEL, 0.0, 1.0); var f := man._facing(); var z := man._size; var p := _begun; var mid := (p[B.HIP_L] + p[B.HIP_R]) * .5; var end := Vector3.ZERO
	for e in 2: end += p[B.ANK_L + e] * .5
	end += f * man._leg[1] * .85; end.y = man._y(end) + man._leg[0] * .90 + .07 * z; var hips := mid.lerp(end, smoothstep(0.0, 1.0, s)); hips.y = lerpf(mid.y, end.y, pow(s, 1.6))
	var up := (p[B.SHO_L] + p[B.SHO_R] - p[B.HIP_L] - p[B.HIP_R]).normalized(); var lean := up.dot(f); var rib := Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, lerpf(lean, .55, s)); man._trunk(hips, Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, .2 * s), rib, Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, .3 * s))
	for e in 2:
		var side := 1.0 - 2.0 * e; var a := p[B.ANK_L + e]; a.y = maxf(minf(a.y, lerpf(a.y, man._y(a) + man._sole, s * 3.0)), man._y(a) + .07 * z); man._shin(e, a, f + man._left() * side * .15); man._toe(e, f, -.06)
		var to := man._p[B.SHO_L + e] + (f * .30 + man._left() * side * .10 + Vector3.DOWN * .38) * z; man._reach_(e, (p[B.HAN_L + e] - p[B.SHO_L + e] + man._p[B.SHO_L + e]).lerp(to, smoothstep(0.0, 1.0, s)), man._left() * side - f * .5)
	man._tip(); firm.fill(1.0); if _knees <= 0.0: roll.begin(roll.way)


## On his back: lifts his head and looks down himself; a hand feels where it burnt and pats what still smoulders
func _check(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	man.state = LivingMover.State.LIE; roll.calm = move_toward(roll.calm, 1.0 if roll.lies > .6 and minf(roll.phase, TAU - roll.phase) < .9 else 0.0, dt * 1.6)
	if flames.count(): _beat_at(man, dt)
	else:
		_part = -1; var t := B._torso(man.body.points, false); var e := 0 if man.wounds[0] <= man.wounds[1] else 1; var s := clampf(_since / 1.6, 0.0, 1.0)
		var low := (man.body.points[B.SHO_L] + man.body.points[B.SHO_R]) * .5 - t.y * lerpf(.08, .42, s) * man._size + t * Vector3(.08 * sin(s * 9.0), 0, .17 + .025 * sin(_since * 14.0)) * man._size
		_hand_to(man, e, low, t.x * (1.0 - 2.0 * e) - t.y * .5, dt, 1.0, 3.0); _hand_off(1 - e, dt)
	var mid := (man.body.points[B.HIP_L] + man.body.points[B.HIP_R]) * .5
	for e in 2: roll.hands[e] = mid + _at[e]; roll.much[e] = _much[e] * roll.calm
	roll.move(man, dt, firm, clampf(1.0 - _since * 10.0, 0.0, 1.0))
