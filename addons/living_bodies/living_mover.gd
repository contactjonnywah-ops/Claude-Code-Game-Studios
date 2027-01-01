class_name LivingMover
extends RefCounted
## Moves a LivingBody without any recording: he stands, walks, runs, jumps, sits and shuffles, crawls, trips,
## catches himself, falls and gets up again. Wounds change how he does all of it.
##
## Upright he is a weight on a stiff leg that would fall over by itself: only where he puts his next foot keeps
## him up. If that place is out of reach, he falls. How he moves in detail is not written here but learned, in
## `reactions.json` (training/train.gd); lengths there are for a leg of LEG metres and grow with him.

enum Posture { UPRIGHT, SITTING, CRAWLING }
enum State { ON, AIR, FALL, LIE, RISE }

const POSTURES: Array[String] = ["upright", "sitting", "crawling"]
const WOUNDS: Array[String] = ["arm_l", "arm_r", "head", "torso", "leg_l", "leg_r"]
const LEARNED := "res://addons/living_bodies/reactions.json"
const LEG := .86
const G := 9.81
const B := preload("res://addons/living_bodies/living_body.gd")
## Before anything is learned. What each number does: training/README.md
const START := {
	upright = { pace = 1.35, time = .52, both = .18, width = .13, bend = .035, lift = .07, lean = .04, swing = .30, bow = .05, limp = 0.0, lurch = 0.0, tilt = 0.0, sway = 0.0, hold = 0.0, drag = 0.0, flail = .8, crouch = .25, reach = .90, quick = .24, care = .5, hurry = .4, brace = .7, land = .22, rise = 1.0 },
	sitting = { pace = .32, time = 1.1, width = .20, lift = .07, lean = -.35, bow = .05, tilt = 0.0, sway = 0.0, hold = 0.0, drag = 0.0, push = .5, tuck = .34, rise = 1.0 },
	crawling = { pace = .55, time = .95, both = .62, width = .15, lift = .05, lean = 0.0, bow = .3, tilt = 0.0, sway = .02, hold = 0.0, drag = 0.0, reach = .06, dip = 0.0, rise = 1.0 },
}

var body: LivingBody
var parts: Array[Transform3D] = []      ## ready to draw, like LivingBody.parts
var state := State.ON
var posture := Posture.UPRIGHT
var at := Vector3.ZERO                  ## where he is: on the ground, below his weight
var go := Vector3.ZERO                  ## how fast his weight moves
var yaw := 0.0
var spry := 1.0                         ## how freely he turns, stops and starts, 0 to 1; a sense that wants care lowers it for this picture
var want := Vector3.ZERO                ## where he wants to go, metres a second
var face := NAN                         ## looks there whatever way he goes; NAN: where he goes
var wounds := PackedFloat32Array([0, 0, 0, 0, 0, 0]) ## how bad each of WOUNDS is, 0 to 1
var ability: Dictionary                 ## what he has learned: { posture: { "whole": {..}, wound: {..} } }
var hold := Callable()                  ## hold(x, z): 1 dry ground, 0 ice
var seen := Callable()                  ## seen(z): false where he does not notice what lies there
var log_ := { steps = 0, trips = 0, caught = 0, falls = 0, slips = 0, jumps = 0, rises = 0 } ## what happened to him
var senses: Array[LivingSense] = []     ## what he notices and reacts to, the first one that leads moves him
var gaze := Vector3.ZERO                ## a sense turns his head that way, as far as its length says, 0 to 1; ZERO: he looks ahead
var busy: Array[bool] = [false, false]  ## a sense uses this hand: on all fours it does not bear him
var glance := Vector2.ZERO              ## a sense turns his face: to his left, and down, radians
var dead := false
var heavy := 1.0                        ## how much of his weight his legs carry: less than 1 in water
var why := ""                           ## what made him fall last

var k := {}                             # what he does now: the learned numbers, mixed by his wounds and to his size
var _mixed_for := []
var _ground: Callable
var _wall: Callable
var _size := 1.0                        # of him against LEG
var _beat := 1.0                        # his own pendulum against that of LEG
var _leg: Array[float] = [.0, .0]       # thigh, shin
var _arm: Array[float] = [.0, .0]
var _hip := .1
var _sho := .19
var _back := .49
var _neck := .25
var _sole := .10                        # the ankle over the ground
var _foot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # ankles where they stand, y on the ground
var _off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]    # where the one in the air left
var _to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]     # and where it goes
var _hand: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # crawling and sitting: where his hands are on the ground
var _hoff: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hto: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _air: Array[float] = [0.0, 0.0, 0.0, 0.0]              # how high each limb is over its ground: feet, hands
var _on: Array[bool] = [true, true, true, true]            # which limbs bear him
var _stand := 0                         # the foot he stands on
var _t := 0.0                           # seconds into this step
var _long := .5                         # how long it takes
var _stepping := false
var _clear := 0.0                       # how high the foot has to go this time
var _lock := false
var _tripped := 0.0
var _shaken := 0.0                      # seconds he still feels a push or a trip
var _danger := 0.0                      # how far he is from being in balance, 0 to 1
var _v := Vector3.ZERO                  # the speed he is after
var _phase := 0.0                       # crawling and sitting: 0 to 1
var _low := 0.0                         # height of his hips over `at`
var _low_v := 0.0
var _floor := 0.0                       # the ground he goes by, smoothed
var _pitch := 0.0                       # of his trunk, with its own swing
var _roll := 0.0
var _pitch_v := 0.0
var _roll_v := 0.0
var _strides := 0.0                     # 0..1: a leap off one foot, the other ahead
var _high := false                      # a jump from standing, not in his stride
var _up := 0.0                          # speed upwards in a jump
var _crouch := 0.0
var _running := false
var _wind := 0.0                        # 0..1: bent for a jump from standing, or taking up the fall of one
var _push := 0.0                        # 0..1: up on his toes as he pushes off, and toes down in the air
var _throw := 0.0                       # what his arms do in it: back below 0, ahead above
var _leap := -1.0                       # seconds into getting ready for a jump
var _leap_up := 0.0
var _clock := 0.0
var _since := 0.0                       # seconds in this state
var _rec := ""                          # the recording he gets up by, "" for none
var _out := 0.0                         # seconds until he stands by himself again
var _rec_t := 0.0                       # where in it he is, seconds
var _rec_at := Vector3.ZERO             # where its ground is
var _rec_side := 1.0                    # -1: he does it the other way round, left for right
var _way: Array[Array] = []             # getting up or down: [what, seconds]
var _was := PackedVector3Array()        # where a change of posture began
static var GAIT: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://addons/living_bodies/gait.json"))
## Recorded getting up, see tests/tools/make_rises.py
static var RISES: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://addons/living_bodies/rises.json"))
var style := { time = 1.0, arm = 1.0, left = 1.0, lean = 0.0, bob = 1.0, rock = 1.0, out = .12, odd = 0.0, who = 0.0 } ## see walks_like()
var _calm := 0.0                        # 1: he walks as in gait.json; 0: something hurts or disturbs him, and he does as he learned
var _before := Vector3.ZERO            # how far his hips are ahead of where he is reckoned to be
var _sure := 9.0                       # seconds he has had even ground around him
var _glides := false                    # nothing disturbs him: his weight goes where he plans, and his feet follow. Otherwise he balances
var _acc := Vector3.ZERO
var _steep := 0.0                       # 0 to 1: how steeply it goes up or down before him
var _due := 9.0                         # when the foot in the air has to be down at the latest
var _round := 0.0                       # how far he still has to turn, to the left more than 0
var _low_to := 0.0                      # how high his hips were meant to be a tick ago
var _first := false                     # the first step from standing is a short one
var _fore := 1.0                        # 1: he walks the way he faces
var _still := 0.0                       # how much he just stands there
var _healthy := {}                      # his numbers when nothing hurts
var _mixed_time := .39                  # and the time of a step with his wounds
var _own_time := .39
var _both := 0.0
var _runs_ := 0.0                       # how much of his stride is a run
var _tip_to: Array[float] = [0.0, 0.0]  # each foot, radians, toes down
var _arm_at: Array[Vector2] = [Vector2(0, .3), Vector2(0, .3)] # each arm: forward, elbow
var _arm_v: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _gains := Vector3.ZERO              # how he speeds up, smoothed
var _turns := 0.0                       # 1: he turns sharply, or did a moment ago
var _spin := 0.0                        # radians a second he turns now
var _ahead := 0.0                       # how much further his eyes are already
var _toes: Array[float] = [0.0, 0.0]    # where each foot points, seen from where he faces
var _p := PackedVector3Array()          # the pose he is after
var _flex: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] # which way knees and elbows look
var rolls := true                       ## kept for senses that ask for it: shins and forearms always keep their front now
var _sole_down := 1.0                   # 1: his soles are on the ground and lie flat on it
var _flat: Array[float] = [0.0, 0.0]    # hands flat on the ground
var _slid := 0.0
var _turned_by := 0.0


## `now`: his 18 parts, as for LivingBody. `learned`: from a file; empty: LEARNED, or what he starts with
func _init(now: Array[Transform3D], ground: Callable, wall: Callable, learned := {}) -> void:
	_ground = ground; _wall = wall
	var p := B.outline(now, now[B.Part.HAND_R].origin)
	var far := func(a: int, b: int) -> float: return p[a].distance_to(p[b])
	_leg = [far.call(B.HIP_L, B.KNE_L), far.call(B.KNE_L, B.ANK_L)]; _arm = [far.call(B.SHO_L, B.ELB_L), far.call(B.ELB_L, B.HAN_L)]
	_hip = far.call(B.HIP_L, B.HIP_R) * .5; _sho = far.call(B.SHO_L, B.SHO_R) * .5
	_back = ((p[B.SHO_L] + p[B.SHO_R]) * .5).distance_to((p[B.HIP_L] + p[B.HIP_R]) * .5); _neck = p[B.HEAD].distance_to((p[B.SHO_L] + p[B.SHO_R]) * .5)
	_size = (_leg[0] + _leg[1]) / LEG; _beat = sqrt(_size); _sole = .10 * _size
	var ahead := B._torso(p, true).z; yaw = atan2(ahead.x, ahead.z); at = (p[B.HIP_L] + p[B.HIP_R]) * .5; at.y = _ground.call(at.x, at.z); _floor = at.y
	ability = learned if learned else known()
	body = B.new(now, now, p[B.HAN_R] + (p[B.HAN_R] - p[B.ELB_R]).normalized() * .1, { grip = .9 }, ground, wall); parts = body.parts.duplicate()
	_learn(); _low = _tall(); _settle()


## Goes on from the middle of something else, `speed` metres a second: his feet and hips stay where they are
func adopt(speed: Vector3) -> void:
	var p := body.points; go = _flat_(speed); _v = go; _low = (p[B.HIP_L].y + p[B.HIP_R].y) * .5 - at.y; _low_to = _low
	for e in 2:
		_foot[e] = _flat_(p[B.ANK_L + e]); _foot[e].y = _y(_foot[e]); _off[e] = _foot[e]; _to[e] = _foot[e]
		var toe := p[B.TOE_L + e] - p[B.ANK_L + e]; _toes[e] = clampf(wrapf(atan2(toe.x, toe.z) - yaw, -PI, PI), -.75, .75)
	for q in B.COUNT: body._v[q] = go


## What was learned so far, or START
static func known() -> Dictionary:
	if FileAccess.file_exists(LEARNED):
		var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEARNED))
		if o is Dictionary and o.has("ability"): return o.ability
	return { "upright": { "whole": START.upright }, "sitting": { "whole": START.sitting }, "crawling": { "whole": START.crawling } }


## What is happening to him, in one word
func doing() -> String:
	if state == State.ON: return ["walk" if _stepping and not _runs() else "run" if _stepping else "stand", "shuffle" if want.length() > .02 else "sit", "crawl" if want.length() > .02 else "on all fours"][posture]
	return ["", "jump", "fall", "lie", "get up"][state]


## Pushed or struck at `where`, that part of him thrown at `push` metres a second. All of him feels it
func push(where: Vector3, push_: Vector3) -> void:
	var was := body.going(); body.hit(where, push_ * .5); var by := (body.going() - was) * 2.0; go += Vector3(by.x, 0, by.z); _shaken = 1.2
	var high := clampf((where.y - (at.y + _low)) / _back, -1.0, 1.3); var f := _facing()
	_pitch_v += push_.dot(f) * high * .9; _roll_v += push_.dot(_left()) * high * .7
	if state == State.ON and posture != Posture.UPRIGHT and by.length() > .75: _fall("pushed over")


## Gets ready and jumps, `high` metres. Only from his feet, with two legs that bear him
func jump(high := .35) -> bool:
	if state != State.ON or posture != Posture.UPRIGHT or _leap >= 0.0 or maxf(wounds[4], wounds[5]) > .4 or wounds[3] > .6: return false
	_leap = 0.0; _leap_up = sqrt(2.0 * G * high * _size); return true


## Sits down, goes on all fours or stands up. He takes his time
func take(new: Posture) -> void:
	if state != State.ON or new == posture: return
	_way = []; want = Vector3.ZERO
	if posture == Posture.UPRIGHT: _way.append(["squat", .7] if new == Posture.SITTING else ["kneel", .7])
	elif posture == Posture.SITTING: _way.append(["squat", .9]); if new == Posture.CRAWLING: _way.append(["kneel", .6])
	elif new == Posture.SITTING: _way.append(["kneel", .7]); _way.append(["squat", .5])
	else: _way.append(["kneel", .8])
	_way.append([POSTURES[new], .8]); _begin()


## His muscles give in for good
func die() -> void:
	dead = true; body.die(false); state = State.LIE; _since = -1e9


## His own way of walking: how he differs from the stride in gait.json. The same number is always the same person
func walks_like(who: int) -> void:
	var o := RandomNumberGenerator.new(); o.seed = who * 7919 + 13
	style = { time = o.randf_range(.94, 1.07), arm = o.randf_range(.70, 1.30), left = o.randf_range(.88, 1.12), lean = o.randf_range(-.025, .03), bob = o.randf_range(.8, 1.2), rock = o.randf_range(.5, 1.7), out = o.randf_range(.04, .20), odd = o.randf_range(.6, 1.4), who = float(who) }


## What a wound adds to one of his learned numbers
func _more(what: String) -> float: return k[what] - float(_healthy.get(what, k[what]))


## A place in his stride (0 to 1, from one heel strike to the next of that foot) read from gait.json, walking or running
func _stride(what: String, at_: float) -> float:
	var x := fposmod(at_, 1.0) * 20.0; var n := int(x); var o := 0.0; var s := x - n
	for way in 2:
		var w := _runs_ if way else 1.0 - _runs_
		if w < .01: continue
		var c: Array = GAIT["run" if way else "walk"][what]
		o += w * cubic_interpolate(c[n % 20], c[(n + 1) % 20], c[(n + 19) % 20], c[(n + 2) % 20], s)
	return o


## Where that foot is in its stride now
func _where(e: int) -> float: return clampf(_t / maxf(_long, .05), 0.0, 1.0) * .5 + (0.0 if e == _stand else .5)


## A number that is a little different with every step, -1 to 1
func _uneven(what: int) -> float: return (fposmod(sin(log_.steps * 12.9898 + what * 78.233 + float(style.who) * 3.7) * 43758.5453, 1.0) * 2.0 - 1.0) * float(style.odd)


## 1: nothing hurts him, 0: he turns and stops like somebody who is hurt
func _nimble() -> float:
	var hurt := 0.0
	for q in wounds: hurt = maxf(hurt, q)
	return spry * (1.0 - smoothstep(.1, .6, hurt))


## Turns towards `look`: eyes first, then the shoulders, then the rest of him. `most`: radians a second
func _turn_to(look: float, most: float, dt: float) -> void:
	var off := wrapf(look - yaw, -PI, PI); var quick := lerpf(9.0, 34.0, _nimble()); _round = off
	if _glides and posture == Posture.UPRIGHT:
		# his hips turn no further than his feet let them: the leg that is in the way has to come round first
		var apart := (_foot[0] - _foot[1]) / _size; var ahead := apart.dot(_facing())
		# right about he goes the way his legs already open
		if absf(off) > 2.6 and absf(_spin) < .4 and ahead * off > .06: off -= signf(off) * TAU; _round = off
		elif absf(off) > 2.2 and off * _spin < 0.0 and absf(_spin) > .4: off -= signf(off) * TAU; _round = off
		if _stepping and _v.length() > .4 * _beat: most = minf(most, lerpf(float(GAIT.numbers.turn), float(GAIT.numbers.turn_run), _runs_)); quick = minf(quick, float(GAIT.numbers.turn_quick))
		if ahead * off > 0.0: most *= lerpf(.06, 1.0, smoothstep(float(GAIT.numbers.gap) * .5, float(GAIT.numbers.gap) * 1.5, apart.dot(_left()) - absf(ahead) * .12))
	# as fast as he can still stop in time
	_spin = move_toward(_spin, signf(off) * minf(minf(most, absf(off) * 9.0), sqrt(1.4 * quick * absf(off))), quick * dt); yaw += _spin * dt; _turns = maxf(_turns, smoothstep(.6, 1.6, absf(_spin)) * _nimble())
	_ahead = lerpf(_ahead, clampf(off, -1.1, 1.1) * _nimble(), 1.0 - exp(-dt * 11.0))


func _facing() -> Vector3: return Vector3(sin(yaw), 0, cos(yaw))
func _left() -> Vector3: return Vector3(cos(yaw), 0, -sin(yaw))
func _runs() -> bool: return _running
func _y(p: Vector3) -> float: return _ground.call(p.x, p.z)


## Ground he can walk on without a thought: steps and slopes are, an edge ahead or beside him is not
func _goes_on(on_: Vector3) -> bool:
	var y := _y(at); var l := Vector3(on_.z, 0, -on_.x) * .35 * _size
	for q in 9:
		var p := at + on_ * (.12 * q) * _size; var now := _y(p)
		if absf(now - y) > .22 * _size: return false
		y = now
		if q % 4 == 0 and maxf(absf(_y(p + l) - y), absf(_y(p - l) - y)) > .24 * _size: return false
	return true


## The ground as he sees it
func _sees(p: Vector3) -> float:
	if seen.is_valid() and not seen.call(p.z):
		for d in [.2, -.2, .3, -.3]: if seen.call(p.z + d): return _ground.call(p.x, p.z + d)
	return _ground.call(p.x, p.z)


## The learned numbers for the wounds he has now
func _learn() -> void:
	var key := [posture, wounds.duplicate()]
	if key == _mixed_for: return
	_mixed_for = key; var a: Dictionary = ability[POSTURES[posture]]; k = START[POSTURES[posture]].duplicate(); k.merge(a.whole, true); var whole := k.duplicate(); _own_time = whole.get("time", .39); _healthy = whole; _mixed_time = _own_time
	for n: String in k:
		var most := 0.0
		for w in 6:
			var own: Dictionary = a.get(WOUNDS[w], {})
			if wounds[w] <= 0.0 or not own.has(n): continue
			var by: float = (own[n] - whole[n]) * wounds[w]
			# two wounds do not add up to more than the worse of them, unless they pull apart
			if by * most < 0.0: most += by
			elif absf(by) > absf(most): most = by
		k[n] = whole[n] + most
	_mixed_time = k.get("time", .39)


## How high his hips are when he simply stands
func _tall() -> float: return (_leg[0] + _leg[1]) * (1.0 - k.bend if k.has("bend") else .96) + _sole


## Puts everything where it is when he does nothing
func _settle() -> void:
	var f := _facing(); var l := _left(); _phase = 0.0; _t = 0.0; _stepping = false; go = Vector3.ZERO; _v = Vector3.ZERO; _on = [true, true, true, true]; _air = [0.0, 0.0, 0.0, 0.0]; _leap = -1.0; _crouch = 0.0; _pitch = 0.0; _roll = 0.0; _pitch_v = 0.0; _roll_v = 0.0; _tripped = 0.0; _toes = [0.0, 0.0]
	for e in 2:
		var side := 1.0 - 2.0 * e
		match posture:
			Posture.UPRIGHT: _foot[e] = at + l * side * maxf(k.width * .5 * _size, _hip * .8); _hand[e] = _foot[e]
			_: _foot[e] = _home(e); _hand[e] = _home(2 + e)
		_foot[e].y = _y(_foot[e]); _hand[e].y = _y(_hand[e]); _off[e] = _foot[e]; _to[e] = _foot[e]; _hoff[e] = _hand[e]; _hto[e] = _hand[e]
	_low = _rest_low()


func _rest_low() -> float:
	return [_tall(), .12 * _size + .01, minf(_leg[0] * .97 + .07, _leg[0] * .99 + .07) - k.get("dip", 0.0) * _size][posture]


## Goes on by `dt` seconds
func tick(dt: float) -> void:
	if dt <= 0.0: return
	# he learned to move at 60 ticks a second and stumbles at much less
	if dt > 1.0 / 45: var n := ceili(dt * 60.0 - .01); for q in n: tick(dt / n)
	if dt > 1.0 / 45: return
	var was := yaw
	_clock += dt; _since += dt; _shaken = maxf(0.0, _shaken - dt); _learn()
	var firm := PackedFloat32Array(); firm.resize(B.COUNT); firm.fill(1.0)
	for q in senses: q.think(self, dt)
	var led: LivingSense = null
	for q in senses: if not led and not dead and q.leads(self): led = q
	body.down = not led and state in [State.FALL, State.LIE, State.RISE]
	if led: led.move(self, dt, firm)
	else: _go(dt, firm)
	# a foot on the ground stays as it is while he turns over it, as far as his hip lets it
	for e in 2: _toes[e] = clampf(_toes[e] - wrapf(yaw - was, -PI, PI), -.75, .75) if state == State.ON and posture == Posture.UPRIGHT else 0.0
	gaze = Vector3.ZERO; spry = 1.0; _turns = move_toward(_turns, 0.0, dt * 1.2)
	if state != State.ON or led: _spin = 0.0; _ahead = move_toward(_ahead, 0.0, dt * 4.0)
	if not dead: for q in senses: q.shape(self, dt, firm)
	if not dead: body.lead(_p, firm, dt, _drift() if state in [State.FALL, State.LIE] else PackedVector3Array())
	body.afoot = move_toward(body.afoot, float(state == State.ON and posture == Posture.UPRIGHT and not led), dt * 3.0); body.tick(dt); _dress()


## His own movement, by the state he is in
func _go(dt: float, firm: PackedFloat32Array) -> void:
	# lying and getting up his thighs roll in the hip, as in anybody
	body.held = move_toward(body.held, B.HELD if state == State.ON or state == State.AIR else .6, dt * 2.0)
	# he lands like flesh, not like a plank
	var limp := state == State.FALL or state == State.LIE; body.bounce = float(GAIT.numbers.fall_bounce) if limp else 0.0; body.slides = move_toward(body.slides, float(GAIT.numbers.fall_slide) if limp else 1.0, dt * 3.0)
	match state:
		State.ON:
			if posture == Posture.UPRIGHT:
				_walk(dt); _upright(dt)
				# a runner braces his hips and knees against the swing of his legs
				if _glides: for q: int in [B.HIP_L, B.HIP_R, B.KNE_L, B.KNE_R, B.SHO_L, B.SHO_R]: firm[q] += float(GAIT.numbers.brace) * _runs_ * _calm
			else: _creep(dt); if posture == Posture.SITTING: _seated(dt)
			else: _fours(dt)
		State.AIR: _fly(dt); _upright(dt)
		State.FALL: _tumble(dt, firm)
		State.LIE: _lie(dt, firm)
		State.RISE: _rise(dt, firm)


# ---------------------------------------------------------------- upright

func _walk(dt: float) -> void:
	var n: Dictionary = GAIT.numbers
	# a wound does not take him out of his stride, it changes it: see _more()
	var calm := spry * (1.0 - smoothstep(0.0, .4, _shaken)) * (1.0 - smoothstep(.3, .7, _danger)) * float(_tripped <= 0.0 and _leap < 0.0 and _crouch < .08) * (1.0 - smoothstep(1.14, 1.26, k.time / _mixed_time))
	_fore = move_toward(_fore, smoothstep(.1, .7, _v.normalized().dot(_facing())) if _v.length() > .3 else 1.0, dt * 8.0)
	# near an edge he watches his step, and for a while after
	if int(_clock * 60.0) % 4 == 0:
		_sure = maxf(_sure, 0.0) + 4.0 / 60.0 if _goes_on(_v.normalized() if _v.length() > .2 else _facing()) else 0.0
	# the step he is taking he finishes first
	calm *= float(_sure > 0.3 or _glides and _stepping and (_running or _t > dt))
	var off_plan := (go - _v).length() / _beat; var on_plan := _glides
	_glides = calm > .5 and (off_plan < .7 if _glides else _danger < .2 and (off_plan < (1.6 if _running and _shaken <= 0.0 else .35) or go.length() < _v.length() + .1 and absf(go.dot(_left())) < .35))
	if _glides and not on_plan: _v = go; _acc = Vector3.ZERO # from how he really moves now
	# out of his stride: the foot in the air goes on from where it is, as a step of its own
	if on_plan and not _glides and _stepping and _t > _both and not _running: _off[1 - _stand] = _foot[1 - _stand]; _t = minf(_t, k.both * k.time * _beat); _lock = false; _clear = 0.0
	_calm = move_toward(_calm, calm, dt * (2.5 if calm > _calm else 9.0)); _runs_ = move_toward(_runs_, float(_running), dt * 3.5)
	var tall := (_leg[0] + _leg[1]) * 1.12; var w := sqrt(G * heavy / tall); var f := _facing()
	# how fast he may go with what hurts him; he does not start or stop at once
	var most: float = k.pace * _beat; var hurt := 0.0
	for q in wounds: hurt = maxf(hurt, q)
	if hurt < .3: most = 5.0 * _beat
	var free := _nimble()
	var aim := want.limit_length(most); aim.y = 0.0
	if k.sway > 0.0: aim += _left() * sin(_clock * 2.1) * k.sway * minf(1.0, aim.length())
	aim = _steer(aim); var look := face if not is_nan(face) else atan2(aim.x, aim.z) if aim.length() > .2 else yaw; var off := absf(wrapf(look - yaw, -PI, PI))
	# thrown harder than a step or two can catch, he turns that way and runs it off
	var thrown := not _glides and (_danger > .4 or (go - _v).length() > 1.4 * _beat) and free > .5 and maxf(absf(go.dot(_left())), (go - _v).dot(f)) > float(n.thrown) * _beat
	if thrown: look = atan2(go.x, go.z); off = absf(wrapf(look - yaw, -PI, PI)); _v = _v.move_toward(go, dt * 9.0)
	# he slows down for a sharp turn
	if is_nan(face): aim *= lerpf(1.0, .30, free * smoothstep(.7, 2.0, off) * smoothstep(.5, 1.5, go.length() / _beat))
	# and only speeds up again once he no longer drifts sideways
	if is_nan(face): aim *= 1.0 - .9 * free * smoothstep(.6, 1.4, absf(go.dot(_left())) / _beat)
	var more := aim - _v; var across := _left() * more.dot(_left()); var hasty := maxf(aim.length(), _v.length()) > 1.8 * _beat; var rush := lerpf(lerpf(2.4 if hasty else 1.4, n.start_run if hasty else n.start, _calm), 4.2, free * smoothstep(.6, 1.2, off))
	_gains = _gains.lerp((more - across).limit_length(rush * _beat * .12) / .12, 1.0 - exp(-dt * 7.0))
	if _glides and (is_nan(face) or absf(wrapf(atan2(aim.x, aim.z) - look, -PI, PI)) < .4 and aim.length() > .1):
		# he goes the way he faces, slower the more he still has to come round: a curve, not a slide
		more = f * aim.length() * maxf(lerpf(.12, .30, free), pow(maxf(cos(off * .5), 0.0), 2.5)) - _v
	if _glides:
		# up to speed and down again along a smooth curve
		var brakes := aim.length() < _v.length(); var hard: float = (n.brake_run if brakes else n.start_run) if hasty else (n.brake if brakes else n.start)
		_acc = _acc.move_toward((more * 9.0).limit_length(maxf(hard, 4.2 * smoothstep(.6, 1.2, off)) * _beat), float(n.jerk) * dt); _v += _acc * dt
	else: _acc = Vector3.ZERO; _v += (more - across).limit_length(rush * _beat * dt) + across.limit_length(lerpf(.8, 3.0, free) * _beat * dt)
	var beside := _v.dot(_left()) if not _glides else 0.0; var lose := beside - clampf(beside, -.32 * _beat, .32 * _beat); _v -= _left() * (lose if free < .5 else clampf(lose, -4.0 * _beat * dt, 4.0 * _beat * dt))
	if _v.length() > go.length() + 1.0 * _beat: _v = _v.limit_length(go.length() + 1.0 * _beat)
	var pace := maxf(go.length() / _beat, .3); # running the other way, he brakes before he comes round
	_turn_to(look, lerpf(minf(1.6, (2.4 if _running else 1.0) / pace), minf(4.4, 4.6 / pace) * (1.0 - .8 * smoothstep(1.7, 2.2, off) * smoothstep(1.3, 2.2, pace)), free) if not thrown else float(n.thrown_turn), dt)
	# between walking and running he changes at a landing, and not back at once
	if not _stepping or _t <= dt: _running = _stepping and (_v.length() > (1.45 if _running else 1.75) * _beat or _running and free > .5 and (go.length() > 1.4 * _beat or (_flat_(at) - _flat_(_foot[_stand])).length() > .55 * (_leg[0] + _leg[1]))) and maxf(wounds[4], wounds[5]) < .3
	if _glides and _stepping: _running = maxf(aim.length(), _v.length()) > (1.45 if _running else 1.7) * _beat and _v.length() > .7 * _beat and maxf(wounds[4], wounds[5]) < .3 if _t <= dt else _running
	var runs := _running; var other := 1 - _stand
	var xi := at + go / w; xi.y = 0.0
	if _leap >= 0.0 and not _stepping and _v.length() < .5 * _beat:
		# from standing, as people do it: down with the arms back, then up through the toes with the arms ahead
		_leap += dt; var deep: float = GAIT.numbers.jump_deep; var down: float = GAIT.numbers.jump_down; var up := sqrt(maxf(_leap_up * _leap_up - .24 * G * _size, 1.6 * G * .1)); var long := clampf(2.0 * (deep + .09) * _size / up, .12, .40); var q := clampf((_leap - down) / long, 0.0, 1.0)
		_wind = smoothstep(0.0, down, _leap) * (1.0 - q * q); _crouch = deep * _wind; _push = smoothstep(.45, 1.0, q); _throw = lerpf(-1.0 * smoothstep(0.0, down, _leap), 1.0, smoothstep(0.0, .9, q))
		if q >= 1.0: _leap_up = up; _crouch = 0.0; _launch(); return
	elif _leap >= 0.0:
		_leap += dt; _crouch = move_toward(_crouch, .24 if not _stepping else .13, dt * (1.6 if not _stepping else .8))
		if _leap > (.20 if not _stepping else .12) and (not _stepping or _t > _long * .62): _launch(); return
	else:
		_wind = move_toward(_wind, 0.0, dt * 2.0); _push = move_toward(_push, 0.0, dt * 12.0); _throw *= exp(-dt * 7.0)
		_crouch = move_toward(_crouch, _danger * k.crouch * .5 + (.10 if _tripped > 0.0 else 0.0), dt * (.5 if _crouch > .12 else 1.0))
	if not _stepping:
		_long = k.time * _beat
		# on both feet: he leans against what pushes him, as far as his soles reach
		var mid := (_foot[0] + _foot[1]) * .5; mid.y = 0.0; var p := _within(xi + (xi - mid) * .9); _drive(p, w, dt, [0, 1])
		var out := _flat_(xi - _within(xi)).length(); _danger = move_toward(_danger, clampf(out / .12, 0.0, 1.0), dt * 6.0)
		var askew := absf((_foot[0] - _foot[1]).dot(_left())) < _hip or absf((_foot[0] - _foot[1]).dot(f)) > .2 * _size
		if _v.length() > .06 or out > .015 or askew and go.length() < .1 and _since > .6 or maxf(absf(_toes[0]), absf(_toes[1])) > .45: _stepping = true; _first = true; _stand = 0 if _choose(xi) == 1 else 1; _begin_step(1 - _stand)
		return
	_t += dt
	# a leg that hurts bears him for a shorter time
	var limp: float = 1.0 - k.limp * wounds[4 + _stand] + .35 * k.limp * wounds[4 + other]
	# somebody healthy takes his time over a step, less the faster he goes; what slows his learned steps slows these too
	var own: float = n.time * style.time * k.time / _own_time * pow(1.3 / clampf(maxf(_v.length(), aim.length()) / _beat, .7, 2.2), .40) * lerpf(1.0, .78, smoothstep(.35, .9, (aim - go).length() / _beat)) * (1.0 + .03 * _uneven(1))
	var time: float = lerpf(k.time, k.time if runs else own, _calm)
	var base: float = time * _beat * (1.0 - .30 * smoothstep(.8, 2.5, absf(_spin))) * (1.0 - k.hurry * _danger * minf(1.0, _shaken * 2.0)) * limp * (1.0 - .20 * clampf(_v.length() / _beat - 1.2, 0.0, .8) - .05 * clampf(_v.length() / _beat - 2.0, 0.0, 2.0)); var both: float = 0.0 if runs else lerpf(k.both, n.both, _calm) * base; _both = both
	var bears: float = base * (.62 if runs else 1.0)          # running, he flies for the rest
	if _tripped <= 0.0 and not _lock: _long = base
	var stance := _flat_(_foot[_stand]); var side := 1.0 - 2.0 * other; var l := _left()
	var ahead := f if _v.length() < .1 else _v.normalized(); var target: Vector3; var soon := Callable()
	if _glides and not _lock:
		# how many steps a second go with this speed
		var quick := maxf(maxf(_v.length(), aim.length() * .8) / _beat, 1.4 * float(aim.length() < .3)); # the last step, and one that only puts his feet right, is a quick one
		_long = maxf((1.0 / (float(n.run_steps) + .08 * quick) if runs else 1.0 / (float(n.steps) + float(n.steps_more) * quick + maxf(quick - 1.2, 0.0) * .7)) * style.time * k.time / _own_time * _beat * limp * (1.0 + .02 * _uneven(1)) * (.78 if _first else 1.0) * lerpf(1.0, .68, smoothstep(.5, 1.6, absf(_round)) * _nimble()) * (1.0 - float(n.climb_steps) * _steep * (1.0 - _runs_)), _t)
		# the leg he stands on trails too far: down with the other
		if not runs and (_flat_(at) - stance).length() > .42 * (_leg[0] + _leg[1]) and (_flat_(at) - stance).dot(go) > 0.0: _due = minf(_due, _t + .10)
		_long = maxf(minf(_long, _due), _t)
		both = 0.0 if runs else minf(n.both * _long, maxf(_both, _t)) if _t > _both and _both > 0.0 else n.both * _long; bears = _long * float(n.bears); _both = both
	var left_ := maxf(_long - _t, 0.0)
	if _glides:
		var on := not runs or _t < bears; _on = [_stand == 0 and on or _t < both, _stand == 1 and on or _t < both, false, false]
		go = go.move_toward(_v, dt * 7.0); at = _keep_out(at + go * dt); _tilt_with(_acc * .5, dt); _danger = move_toward(_danger, 0.0, dt * 6.0)
		if not on:
			# in the air the foot he pushed off with comes up behind him
			var q := _where(_stand); _foot[_stand] += go * dt + f * (_stride("back", q) - _stride("back", q - dt / _long * .5)) * _size
			_foot[_stand] = _beside(_stand, _foot[_stand], f.rotated(Vector3.UP, _toes[_stand]), -l * side)
			_foot[_stand].y = _y(_foot[_stand]) + _stride("lift", q) * .01 * _size; _air[_stand] = _foot[_stand].y - _y(_foot[_stand])
		# the foot comes down where his weight passes over it halfway through its time on the ground
		var then := _v + _acc * left_
		if then.dot(_v) < 0.0 and aim.length() < .1: then = Vector3.ZERO
		if _acc.dot(_v) > 0.0: then = then.limit_length(maxf(aim.length(), _v.length()))
		var bends := signf(_round) * minf(absf(_round), clampf(_spin * signf(_round) * left_, 0.0, 1.2)); then = then.rotated(Vector3.UP, bends); target = _flat_(at) + (_v + then) * .5 * left_ + then * (bears if runs else _long + both) * .5 + l.rotated(Vector3.UP, bends) * side * (.03 if runs else float(n.width) * .5 + _more("width") * .3) * _size + l * side * _hip * .25 * float(aim.length() < .1)
	elif runs:
		var on := _t < bears; _on = [_stand == 0 and on, _stand == 1 and on, false, false]
		if on: _drive(stance + _sole_shift(xi - stance, .03), w, dt, [_stand])
		else:
			# in the air: the foot he pushed off with comes after him
			at += go * dt; _foot[_stand] = _beside(_stand, _foot[_stand] + go * dt * .55 + Vector3.UP * dt * .9 * _size, f.rotated(Vector3.UP, _toes[_stand]), -l * side); _air[_stand] = _foot[_stand].y - _y(_foot[_stand])
		# where he will be, and how fast, when that foot comes down
		var still := maxf(bears - _t, 0.0); var x := _flat_(at) - stance; var then := go * cosh(w * still) + x * w * sinh(w * still); var there := stance + x * cosh(w * still) + go / w * sinh(w * still) + then * minf(left_, _long - bears)
		target = there + then / w * tanh(w * bears * .5) + (then - _v) * .27 + l * (then - _v).dot(l) * .08 + l * side * .05 * _size
		_danger = move_toward(_danger, clampf(((go - _v).length() - .5) * .6, 0.0, 1.0), dt * 6.0)
	else:
		var two := _t < both; _on = [two or _stand == 0, two or _stand == 1, false, false]
		# the way his weight goes when every step is like the last: `b` from the foot to it as the foot comes down
		var e := exp(w * _long); var j := e * (1.0 - exp(-w * both * .5)); var wide: Vector3 = l * side * lerpf(k.width, n.width + _more("width") * .6 + .008 * _uneven(2), _calm) * _size
		var b: Vector3 = _v * _long * (1.0 - j) / (e - 1.0) - wide * (1.0 + j) / (e + 1.0)
		var held := exp(w * maxf(_t - both * .5, 0.0)); var start := _v * _long * (1.0 - j) / (e - 1.0) + wide * (1.0 + j) / (e + 1.0)
		var ref := stance + start * exp(w * _t) + (_v * _long - wide) * (exp(w * _t) - held)
		var err := _flat_(xi - ref); var p := stance + _sole_shift(err * 1.5, .09); var sole := p
		if _t < both: p = _flat_(_off[other]).lerp(p, smoothstep(0.0, 1.0, (_t - dt * .5) / maxf(both, .01)))
		_drive(p, w, dt, [_stand])
		_danger = move_toward(_danger, clampf((absf(err.dot(l)) - .04) / .14 + (absf(err.dot(ahead)) - (.08 if _shaken > 0.0 else .22)) / .22, 0.0, 1.0), dt * 7.0)
		xi = _flat_(at + go / w); var far: float = k.reach * (_leg[0] + _leg[1])
		# out of reach if he waits: then the foot comes down sooner
		var least: float = maxf(k.quick * _beat - _t, 0.0); var wait := left_
		for q in 12:
			var early := clampf(both * .5 - _t, 0.0, wait); var x2 := p + (xi - p) * exp(w * early); target = sole + (x2 - sole) * exp(w * (wait - early)) - b
			if (target - _flat_(at + go * wait)).length() < far * .80 and (target - stance).length() < far or wait <= least: break
			wait = maxf(least, wait * .8 if wait > .02 and q < 10 else 0.0)
		# pushed over the leg he stands on, he puts the other down at once: the one after that can go wide
		if (target - stance).dot(l) * side < -.03 * _size and _t > both: wait = minf(wait, least)
		if wait < left_ - .001 and not _lock: _long = _t + wait
		# a shorter step has to come down sooner, a longer one later
		soon = func(to: Vector3) -> void:
			var there := (_flat_(to) + b - sole).dot(ahead); var here := (xi - sole).dot(ahead)
			if here > .02 and there > here and _t > both: _long = _t + clampf(log(there / here) / w, minf(least, left_), left_ + .10 * _beat)
	# a turn he means to make is no loss of balance
	if _shaken <= 0.0: _danger = minf(_danger, lerpf(1.0, .15, _turns))
	# hardly ever across the leg he stands on, never longer than his legs
	var away := (target - stance).dot(l) * side; var least_ := .07 * _size * (1.0 - _danger)
	if _glides:
		# beside the other foot, the way his hips will be when it comes down
		var out := l.rotated(Vector3.UP, signf(_round) * minf(absf(_round), clampf(_spin * signf(_round) * left_, 0.0, 1.2))) * side; var apart := (target - stance).dot(out); target += out * (clampf(apart, float(n.gap) * _size, maxf(.30 * _size, (_flat_(at) + go * left_ - stance).dot(out) + .20 * _size)) - apart); target = _beside(other, target, l.cross(Vector3.UP).rotated(Vector3.UP, clampf(_spin * left_, -.5, .5)), out)
	elif away < least_: target += l * side * (least_ - away)
	if not _glides: target = _beside(other, target, ahead if ahead.dot(_facing()) > .7 else _facing(), l * side)
	var reach_: float = (k.reach * (1.0 + (.7 if runs else 0.0))) * (_leg[0] + _leg[1]); target = stance + (target - stance).limit_length(reach_)
	if not _lock:
		_to[other] = _foothold(target, ahead)
		if soon.is_valid() and _flat_(_to[other] - target).length() > .02: soon.call(_to[other])
		if _t > _long * .85 and _danger < .3: _lock = true
	_swing(other, both, runs, dt); _toes[other] = lerpf(_toes[other], clampf(_spin * (left_ + float(n.turn_toe) * _calm * smoothstep(.3, .8, _v.length())), -.6, .6), 1.0 - exp(-dt * lerpf(16.0, 4.0 + 20.0 * smoothstep(.3, .9, _t / maxf(_long, .05)), _calm))) if _t > both else _toes[other]
	# the foot that comes down this moment under him holds him too
	var held_by := minf((_flat_(at) - stance).length(), (_flat_(at - _to[other])).length() if _t > _long - .05 else 9.0)
	if held_by > .78 * (_leg[0] + _leg[1]) and not runs or _low + at.y - minf(at.y, minf(_foot[0].y - _air[0], _foot[1].y - _air[1])) < .45 * _tall(): _fall("too far over his foot"); return
	if absf(_pitch) > 1.15 or absf(_roll) > 1.0: _fall("thrown over"); return
	if _t >= _long: _land(other)


## In which order: the foot that is freer goes first
func _choose(xi: Vector3) -> int:
	if _glides and absf(_round) > .4: return 0 if _round > 0.0 else 1 # the foot on the inside opens the turn
	var l := _left(); var lean := (xi - _flat_((_foot[0] + _foot[1]) * .5)).dot(l) + _v.dot(l) * .2
	if absf(lean) > .02: return 0 if lean > 0.0 else 1
	return 0 if (_foot[0] - _foot[1]).dot(_facing()) < 0.0 else 1


func _begin_step(e: int) -> void:
	_t = 0.0; _off[e] = _foot[e]; _to[e] = _foot[e]; _lock = false; _clear = 0.0; _due = 9.0; log_.steps += 1


func _land(e: int) -> void:
	_foot[e] = _to[e]; _foot[e].y = _y(_foot[e]); _air[e] = 0.0; _stand = e; if _air[1 - e] <= 0.0: _foot[1 - e].y = _y(_foot[1 - e]); _slid = 0.0
	if _tripped > 0.0:
		_tripped -= 1.0
		if _tripped <= 0.0: log_.caught += 1
	var w := sqrt(G * heavy / ((_leg[0] + _leg[1]) * 1.12)); var xi := _flat_(at + go / w)
	# nothing more to do: he stands
	if _v.length() < .05 and go.length() < .22 and (xi - _within(xi)).length() < .02 and absf((_foot[0] - _foot[1]).dot(_facing())) < .18 * _size: _stepping = false; _on = [true, true, false, false]; _since = 0.0; return
	_first = false; _begin_step(1 - e)


## The sole reaches a little further than the ankle
func _sole_shift(by: Vector3, long: float) -> Vector3:
	var f := _facing(); var l := _left(); long *= _size
	return f * clampf(by.dot(f), -long * .6, long) + l * clampf(by.dot(l), -.035 * _size, .035 * _size)


## The place under his feet nearest to there
func _within(p: Vector3) -> Vector3:
	var a := _flat_(_foot[0]); var b := _flat_(_foot[1]); var q := Geometry3D.get_closest_point_to_segment(_flat_(p), a, b)
	return q + _sole_shift(_flat_(p) - q, .10)


static func _flat_(p: Vector3) -> Vector3: return Vector3(p.x, 0, p.z)


## His weight goes away from the point he presses on. What the ground does not hold lets the foot slip
func _drive(p: Vector3, w: float, dt: float, feet: Array) -> void:
	var a := (_flat_(at) - _flat_(p)) * w * w; var wet: float = hold.call(_foot[feet[0]].x, _foot[feet[0]].z) if hold.is_valid() else 1.0
	var most := .85 * wet * G * heavy; var much := a.length()
	if much > most:
		var over := a * (1.0 - most / much); a -= over
		for e: int in feet: _foot[e] -= over * dt * .10
		_slid += over.length() * dt * .10
		if _slid > .10: log_.slips += 1; _slid = -.2; _shaken = .8; _pitch_v -= a.dot(_facing()) * .1
	go += a * dt; at += go * dt; at = _keep_out(at); _tilt_with(a, dt)


## Not into a wall
func _keep_out(p: Vector3) -> Vector3:
	var room := .27 * _size; var d: float = _wall.call(p.x, p.z)
	if d >= room: return p
	var n := Vector3(_wall.call(p.x + .05, p.z) - _wall.call(p.x - .05, p.z), 0, _wall.call(p.x, p.z + .05) - _wall.call(p.x, p.z - .05))
	if n.length_squared() < 1e-8: return p
	n = n.normalized(); var into := go.dot(n)
	if into < 0.0:
		go -= n * into * 1.1
		if into < -1.0: _shaken = 1.0; _pitch_v += -into * .8 * signf(-n.dot(_facing()))
	return p + n * (room - d if room - d < .08 else .03) # got up right at a wall: he comes away from it, not in one go


## Looks ahead: goes round what stands in his way, and slower where the ground rises or falls
func _steer(aim: Vector3) -> Vector3:
	var v := aim.length()
	if v < .05: return aim
	var d := aim / v; var far := (.9 + .5 * v) * _size; var steep := 0.0; var y := _foot[_stand].y - _air[_stand]
	for s in 3: steep = maxf(steep, absf(_sees(at + d * (.25 + .22 * s) * _size) - y) / (.8 + .2 * s))
	_steep = lerpf(_steep, maxf(smoothstep(.10, .30, steep / _size), smoothstep(.05, .15, absf(_foot[0].y - _air[0] - _foot[1].y + _air[1]) / _size) * float(_stepping)), .2)
	v *= 1.0 - maxf(k.get("care", .5), float(GAIT.numbers.climb) * float(_glides and v < 1.7 * _beat)) * smoothstep(.10, .34, steep / _size)
	if _wall.call(at.x, at.z) > far + .5: _turned_by = 0.0; return d * v
	var most := -99.0; var by := 0.0; var tight := 0.0
	for turn: float in [0.0, .2, -.2, .4, -.4, .65, -.65, .95, -.95, 1.3, -1.3]:
		var q := d.rotated(Vector3.UP, turn); var bad := 0.0
		for s in 6: var x := .2 + far * s / 6.0; var a := at + q * x; bad += maxf(0.0, .40 * _size - _wall.call(a.x, a.z)) * (1.6 - x / far)
		var good := -bad * 6.0 - absf(turn) * .5 - (go.angle_to(q) * .6 if go.length() > .6 else 0.0) - absf(turn - _turned_by) * .35 - (1.5 if turn * _turned_by < 0.0 else 0.0) # the side he chose he keeps
		if good > most: most = good; by = turn; tight = bad
		# what is only beside his way does not concern him
		if turn == 0.0 and bad <= 0.0: break
	# he slows down for what he has to go round or squeeze past
	_turned_by = by; var slow := maxf(1.5 * _beat, .8 * v) if tight <= .1 else 1.5 * _beat; v = minf(v, lerpf(maxf(v, slow), slow, clampf(tight * 3.0 + absf(by) * 1.6, 0.0, 1.0))); return d.rotated(Vector3.UP, by) * v * (1.0 - .45 * absf(by))


## Trunk and hips swing with what drives him
func _tilt_with(a: Vector3, dt: float) -> void:
	var f := _facing(); var l := _left()
	var p_to: float = k.lean + clampf(_v.dot(f) / _beat * .035, -.1, .16) + (.10 if _runs() else 0.0); var r_to := 0.0
	var n: Dictionary = GAIT.numbers
	# he leans into it when he speeds up, back when he stops, and into a turn
	p_to = lerpf(p_to, lerpf(float(n.lean), float(n.lean_run), _runs_) + _more("lean") + float(style.lean) + clampf(_v.dot(f) / _beat * .02, -.03, .06) + clampf(_gains.dot(f) * float(n.into), -.12, .16), _calm); r_to = clampf(go.dot(f) * _spin * float(n.turn_in), -.20, .20) * _calm
	_pitch_v += ((p_to - _pitch) * 46.0 - _pitch_v * 9.0 - a.dot(f) * .25) * dt; _roll_v += ((r_to - _roll) * 46.0 - _roll_v * 9.0 - a.dot(l) * .10) * dt
	_pitch += _pitch_v * dt; _roll += _roll_v * dt


## Near where the foot should go he looks for a place where it stands well
func _foothold(p: Vector3, ahead: Vector3) -> Vector3:
	var best := p; var least := 1e9; var here := _foot[_stand].y; var busy := _danger > .6
	for q: float in [0.0, .07, -.07, .14, -.14, .21, -.22, -.31, .30, .38, .46]:
		if (busy or q >= .30) and least < 1.0: break # in a hurry the first that holds him will do, and only over a gap does he reach far
		var c := p + ahead * q * _size; var y := _sees(c); var toe := _sees(c + _facing() * .14 * _size); var heel := _sees(c - _facing() * .06 * _size)
		var bad := absf(q) * (.8 if q > 0.0 else 1.6) + maxf(absf(toe - y), absf(heel - y)) * 6.0 + minf(maxf(0.0, absf(y - here) - .21 * _size) * (9.0 if _glides and not _running else 3.0), .30 if not _glides or _running else .9) + maxf(0.0, .2 - _wall.call(c.x, c.z)) * 6.0
		if y < here - .45 * _size: bad += 1.0 # not into a hole when there is anything else
		if y > here - _air[_stand] + .5 * _size: bad += 1.0 # nor onto what is higher than his knee
		if bad < least: least = bad; best = c
	best.y = _y(best)
	# deeper than his leg is long: no foothold at all. Then as far that way as there is ground
	here -= _air[_stand]
	if best.y < here - .75 * _size:
		for q: float in [.85, .7, .55, .4, .25]:
			var c := _flat_(_foot[_stand]).lerp(p, q); c.y = _y(c); if c.y > here - .45 * _size: return c
	return best


## The foot in the air
func _swing(e: int, both: float, runs: bool, _dt: float) -> void:
	var lame := wounds[4 + e]; var s := clampf((_t - both) / maxf(_long - both, .05), 0.0, 1.0); var on := s * s * (3.0 - 2.0 * s); on = lerpf(on, s, .35)
	if _glides: var x := s * 20.0; var q := mini(int(x), 19); on = lerpf(on, lerpf(lerpf(GAIT.walk.go[q], GAIT.walk.go[q + 1], x - q), lerpf(GAIT.run.go[q], GAIT.run.go[q + 1], x - q), float(runs)), _calm * _fore * minf(1.0, _v.length() / (.9 * _beat)))
	var own := _calm * _fore * minf(1.0, _v.length() / (.9 * _beat)); var a := _off[e]; var b := _to[e]; a.y = lerpf(a.y, _y(a), own); var p := a.lerp(b, on) # running it is in the air already: the height is in the stride
	if s > .0 and not _lock or _clear == 0.0:
		var need := 0.0
		for q in range(1, 9): var c := a.lerp(b, q / 9.0); need = maxf(need, (maxf(_sees(c), _sees(c + _facing() * .17 * _size) if _glides and q < 8 else -1e9) - lerpf(a.y, b.y, q / 9.0)) / maxf(sin(PI * pow(q / 9.0, .8)), .6)) # near the ends of the step what he sees under the foot holds it up
		_clear = maxf(_clear, need)
	var lift: float = (k.lift * (1.0 - k.drag * lame) + (.10 if runs else 0.0)) * _size + _clear + (.12 * _size if _tripped > 0.0 else 0.0)
	p.y = lerpf(a.y, b.y, clampf(on, 0.0, 1.0)) + lerpf(lift * sin(PI * pow(s, .8)), _stride("lift", .5 + clampf(_t / maxf(_long, .05), 0.0, 1.0) * .5) * .01 * _size * (1.0 - .6 * lame) + _clear * sin(PI * pow(s, .8)), own); var low := maxf(_sees(p), _sees(p + _facing() * .13 * _size)) + (.02 * _size if s > .1 and s < .9 else 0.0); p.y = maxf(p.y, low if s > 0.0 else p.y)
	# round the leg he stands on, not through it
	var out := _left() * (1.0 - 2.0 * e); var by := p - _foot[1 - e]; var room: float = float(GAIT.numbers.gap) * _size * (1.0 - smoothstep(.18, .40, absf(by.dot(_facing())) / _size)) * (1.0 - smoothstep(.8, 1.0, s) * float(not _glides)); p += out * maxf(room - by.dot(out), 0.0) * smoothstep(0.0, .15, s)
	p = _beside(e, p, _facing().rotated(Vector3.UP, _toes[e]), out)
	_foot[e] = p; _air[e] = p.y - _y(p)
	# something he did not see holds the foot back
	var tip := p + _facing() * .15 * _size
	if s > .12 and s < .93 and _y(tip) > p.y + .015 and _tripped <= 0.0: _trip(e, s)


## `p`, moved along `out` until foot `e`, pointing along `way`, is clear of the foot he stands on
func _beside(e: int, p: Vector3, way: Vector3, out: Vector3) -> Vector3:
	var o := _foot[1 - e]; var to := _facing().rotated(Vector3.UP, _toes[1 - e]); var a := Vector2(o.x, o.z); var a2 := Vector2(to.x, to.z) * _size; var b2 := Vector2(way.x, way.z) * _size
	var apart: float = .10 * _size * smoothstep(.02, .08, k.width) # on a beam one foot goes before the other
	for q in 8:
		var b := Vector2(p.x, p.z); var c := Geometry2D.get_closest_points_between_segments(a - a2 * .06, a + a2 * .18, b - b2 * .06, b + b2 * .18); var short := apart - c[0].distance_to(c[1])
		if short <= .001: break
		p += out * maxf(short, .01)
	return p


## Caught early, he lifts the foot over it; caught late, he puts it down and saves himself with the other
func _trip(e: int, s: float) -> void:
	log_.trips += 1; _tripped = 2.0; _shaken = 1.6; _pitch_v += go.length() * 1.5; var f := _facing()
	if s < .5: _off[e] = _foot[e]; _long += .10 * _beat; _t = lerpf(_t, _long * .2, .5); _clear = .16 * _size
	else:
		_to[e] = _foot[e] - f * .04; _lock = true; _land(e); _clear = .16 * _size
	go *= .93


func _launch() -> void:
	_high = _push > .5; _strides = clampf((go.length() - .2) / .8, 0.0, 1.0) * float(_stepping and not _high); _leap = -1.0; state = State.AIR; _since = 0.0; _up = _leap_up; log_.jumps += 1; _on = [false, false, false, false]
	for e in 2: _off[e] = _foot[e]


## Nothing under him: he goes where he was thrown, and gets his feet ready
func _fly(dt: float) -> void:
	at += go * dt; at = _keep_out(at); var f := _facing(); var l := _left(); _up -= G * dt; _low += _up * dt; _crouch = move_toward(_crouch, .16, dt * .6)
	var fall := maxf((_up + sqrt(maxf(_up * _up + 2.0 * G * maxf(_low - _tall() * .93, 0.0), 0.0))) / G, .01); var air := clampf(_since / .12, 0.0, 1.0); var ends := smoothstep(.22, .02, fall)
	for e in 2:
		var side := 1.0 - 2.0 * e; var step := (.16 if e == _stand else -.06) * minf(go.length(), 2.0)
		var under := at + go * fall * .9 + f * step + l * side * .10 * _size; var hips := at + Vector3.UP * (_low + _floor - at.y)
		var q := at + f * (step + .02) + l * side * .10 * _size; q.y = hips.y - (_leg[0] + _leg[1]) * lerpf(.72, .90, ends) - _sole
		if _strides > 0.0:
			# the knee he swung goes ahead and comes down first, the leg he pushed with stays behind and follows
			var done := clampf(_since / (_since + fall), 0.0, 1.0); var first := e != _stand; var fore := (.30 if first else lerpf(-.42, -.16, done)) * _strides * _size; var far := lerpf(lerpf(.66, .97, smoothstep(.35, 1.0, done)), lerpf(.96, .74, done), float(not first))
			var own := at + f * fore + l * side * .10 * _size; own.y = hips.y - sqrt(maxf(pow((_leg[0] + _leg[1]) * far, 2.0) - fore * fore, .04)) - _sole; own = _off[e].lerp(own, smoothstep(0.0, .12 if not first else .2, _since)); own.y = maxf(own.y, _y(own)); q = q.lerp(own, _strides)
		if _high: q += _flat_(f) * lerpf(-.16, .05, smoothstep(.35, .12, fall)) * _size; q.y = hips.y - (_leg[0] + _leg[1]) * (.93 - .13 * smoothstep(.0, .12, _since) * smoothstep(.02, .25, fall)) - _sole
		q = _off[e].lerp(q, air); q = q.lerp(Vector3(under.x, q.y, under.z), ends * .7); q.y = maxf(q.y, _y(q)); _foot[e] = q; _air[e] = q.y - _y(q); _to[e] = q
	if _high: _push = smoothstep(.10, .25, fall); _throw = lerpf(_throw, .55, dt * 5.0)
	_pitch += (k.lean + .12 - _pitch) * dt * 5.0; _roll -= _roll * dt * 5.0
	var near: Array[float] = [_air[0] if _y(_foot[0]) < _floor + .45 else 9.0, _air[1] if _y(_foot[1]) < _floor + .45 else 9.0] # the ledge behind him is no landing
	if minf(near[0], near[1]) > 8.0 and _since > .4 and _y(at) > _floor + .45: near = [_air[0], _air[1]] # along the rim he comes down on it again
	if _up < 0.0 and minf(near[0], near[1]) < .012:
		state = State.ON; _since = 0.0; _crouch = clampf(-_up * k.land * .22, .05, .34); _low_v = _up * (.8 if _high else lerpf(.35, .85, smoothstep(2.0, 3.5, -_up / _beat))); _stepping = true; _stand = 0 if near[0] < near[1] else 1
		for e in 2: _foot[e].y = _y(_foot[e]); _air[e] = 0.0
		_floor = minf(_foot[0].y, _foot[1].y); _begin_step(1 - _stand); _shaken = .4; _pitch_v += .8
		if _high and go.length() < .5: _stepping = false; _wind = .75; _shaken = 0.0; _pitch_v -= .8; _push = 0.0
		_high = false
		if -_up > 6.5 * _beat: _fall("landed too hard")


## Everything over his feet
func _upright(dt: float) -> void:
	var f := _facing(); var l := _left(); var w := _stand; var flying := state == State.AIR; var runs := _runs() and _stepping
	var s := clampf(_t / maxf(_long, .05), 0.0, 1.0) if _stepping else 0.0; var walk := minf(1.0, _v.length() / (.9 * _beat)) if _stepping else 0.0
	var lame := wounds[4 + w] if _stepping else 0.0; var beat := sin(s * PI); var n: Dictionary = GAIT.numbers; var own := _calm * walk * _fore
	# his hips are over the middle of the step, not behind it
	_before = _before.lerp(_v * lerpf(n.ahead, n.ahead_run, _runs_) / _beat * _calm if _stepping and not flying else Vector3.ZERO, 1.0 - exp(-dt * 9.0))
	for e in 2:
		var to := -deg_to_rad(_stride("foot", _where(e))) * own * (1.0 - .65 * wounds[4 + e]) if _stepping else 0.0
		_tip_to[e] = move_toward(_tip_to[e], to, dt * (18.0 if _stepping else 4.0))
	# hips: as high as the legs let them be, and lower when he has to save himself
	if not flying:
		var tall := lerpf(_tall(), (_leg[0] + _leg[1]) * (1.0 - float(n.bend) - _more("bend") * .5) + _sole, _calm)
		# highest over the leg he stands on, lowest between two steps
		if _stepping and not runs: tall -= float(n.bob) * float(style.bob) * _size * own * minf(1.6, pow(_v.length() / (1.3 * _beat), 2.0)) * (.5 + .5 * cos(TAU * (_t - _both * .5) / maxf(_long, .05)))
		var best: float = tall + .12 * _size * _push - _crouch * _size - (.045 * _size * sin(clampf(s / .62, 0.0, 1.0) * PI) if runs else 0.0) + (.05 * _size * sin(clampf((s - .62) / .38, 0.0, 1.0) * PI) if runs else 0.0) - .035 * _size * lame * k.lurch * 3.0 * beat
		if _glides and _stepping:
			var q := s * 10.0; var i := int(q) % 10; var j := (i + 1) % 10; var high := lerpf(lerpf(GAIT.walk.hips[i], GAIT.walk.hips[j], q - int(q)), lerpf(GAIT.run.hips[i], GAIT.run.hips[j], q - int(q)), _runs_)
			best = lerpf(best, high * _size - _more("bend") * .5 * (_leg[0] + _leg[1]) - _crouch * _size - .035 * _size * lame * k.lurch * 3.0 * beat, own)
		var ground := 1e9; var legs := (_leg[0] + _leg[1]) * (.998 if _glides and _stepping else .992)
		for e in 2:
			if _glides and _stepping and not runs and e != w and _t > _both:
				# a foot on its way lets the hips down little by little to where it can reach the ground
				var tip := deg_to_rad(_stride("foot", 0.0)); var gap := _flat_(_to[e] - at - _before - go * maxf(_long - _t, 0.0) - l * (1.0 - 2.0 * e) * _hip).length()
				ground = minf(ground, _to[e].y + _sole + .05 * _size * sin(absf(tip)) * own + sqrt(legs * legs - minf(gap * gap, .36 * legs * legs)) + (1.0 - s) * .30 * _size); continue
			if _air[e] > 0.0 and (runs or e != w and _stepping and s < .75 and _air[e] > .03): continue
			var off := _flat_(_foot[e] - at - _before - l * (1.0 - 2.0 * e) * _hip); var away := off.length()
			# the heel behind him comes up as far as his hips need it to
			if _glides and _stepping and off.dot(f) < -.15 * _size:
				for q in 10:
					var tip := _tip_to[e]
					if tip > .9 or (away - .13 * _size * (1.0 - cos(tip))) ** 2.0 + (_floor + best - _foot[e].y - _sole - .13 * _size * sin(tip)) ** 2.0 <= legs * legs: break
					_tip_to[e] = maxf(tip, 0.0) + .06
			var rise := .13 * _push * _size + lerpf(.09 * smoothstep(.12, .42, away / legs), .13 * sin(absf(_tip_to[e])) * (1.0 if _tip_to[e] > 0.0 else .4), own) * _size; away -= .13 * _size * own * (1.0 - cos(_tip_to[e]))
			# what counts under a foot on its way is where it comes down, not the gap it passes over
			var under := _foot[e].y - _air[e]
			if e != w and _stepping and (not _glides or _air[e] > .005): under = maxf(under, minf(_to[e].y, _foot[w].y))
			ground = minf(ground, under + _sole + rise + sqrt(maxf(legs * legs - away * away, .04)))
		if _glides and _stepping:
			# up and down steps his hips go evenly: halfway between his feet as one comes down, over the one he stands on in between
			var on := _foot[w].y - _air[w]; var back := _y(_off[1 - w]); var next := _to[1 - w].y
			# running downhill he is down at the height of the lower foot before it lands
			var a_ := back if s < .5 else on; var b_ := on if s < .5 else next; var u := s + .5 if s < .5 else s - .5
			if b_ < a_: u = lerpf(u, smoothstep(0.0, n.sinks, u), _runs_)
			_floor = lerpf(_floor, lerpf(a_, b_, u), 1.0 - exp(-dt * 30.0))
		else: _floor = lerpf(_floor, _foot[w].y - _air[w] if _stepping else minf(_foot[0].y, _foot[1].y), 1.0 - exp(-dt * 9.0))
		# the edge of a step under him is no jump for his hips
		var was := at.y; at.y = _y(at); var bears := _foot[w].y - _air[w]
		if _stepping and at.y < bears - .45 * _size: at.y = bears # over a gap he is carried by the foot he stands on
		was = at.y - was if _stepping else 0.0; _low -= was; _low_to -= was; var to := minf(_floor + best, ground) - at.y
		if _glides and _stepping:
			# as planned at once; only what comes suddenly is evened out
			var slip := _low - _low_to; var most := lerpf(.7, 1.6, _runs_) * dt; var step := clampf(to - _low_to, -most, most); slip -= to - _low_to - step; slip *= exp(-dt * (16.0 if slip > 0.0 or _runs_ > .5 else 8.0)); _low_v = step / dt; _low = to + slip
		elif _leap >= 0.0 and _wind + _push > 0.0: _low_v = (to - _low) * 40.0; _low += (to - _low) * (1.0 - exp(-dt * 40.0))
		else:
			var firm := lerpf(420.0 if to < _low else 160.0, 900.0, own); _low_v += ((to - _low) * firm - _low_v * 2.0 * sqrt(firm) * .9) * dt; _low += _low_v * dt
		_low_to = to; _low = minf(_low, ground - at.y + .02)
	else: at.y = _floor
	var hips := at + _before + Vector3.UP * _low; var turn := 0.0
	if _stepping: turn = lerpf(clampf((_foot[0] - _foot[1]).dot(f) / _size, -.8, .8) * .22, cos(TAU * _where(0)) * lerpf(n.pelvis, n.pelvis_run, _runs_) * walk, _calm)
	var side := 1.0 - 2.0 * w; var bad := wounds[5] - wounds[4]; var tilt: float = -k.tilt * _sided() + k.lurch * lame * beat * -side
	hips += l * side * .018 * _size * beat * walk - f * .10 * _size * _wind
	# standing, he breathes, shifts from one leg to the other and looks about a little
	_still = move_toward(_still, float(_calm > .98 and not _stepping and not flying and float(Array(wounds).max()) < .02), dt * (.8 if _calm > .98 else 6.0)); var c := _clock + float(style.who) * 3.1
	var over := smoothstep(-.35, .35, sin(c * .42) + .3 * sin(c * .17)) * 2.0 - 1.0; hips += (l * over * .022 - Vector3.UP * absf(over) * .004) * _size * _still; var air := sin(c * 1.5) * .014 * _still
	var pel := Basis(Vector3.UP, yaw - turn + _ahead * .25 * _calm) * Basis(Vector3.BACK, .05 * side * beat * walk * -1.0 - .035 * over * _still + tilt * -.25 - _roll * .4) * Basis(Vector3.RIGHT, _pitch * .35 + .45 * _wind)
	var bow: float = k.sway * sin(_clock * 2.1 + 1.0) * .8
	var rib := Basis(Vector3.UP, yaw + turn * lerpf(.7, lerpf(n.chest, n.chest_run, _runs_), _calm) + _ahead * .40) * Basis(Vector3.BACK, tilt - _roll + bow + float(n.rock) * float(style.rock) * side * beat * own + .03 * over * _still) * Basis(Vector3.RIGHT, _pitch - air + _danger * .10 + _crouch * .9 + .45 * _wind)
	var head := Basis(Vector3.UP, yaw + _ahead * .8 + (.16 * smoothstep(-.3, .3, sin(c * .31)) - .08 + .05 * sin(c * .73)) * _still) * Basis(Vector3.BACK, (tilt + bow) * .3 + wounds[2] * .25 * k.hold) * Basis(Vector3.RIGHT, k.bow + _pitch * .4 + _crouch * .3)
	_trunk(hips, pel, rib, head)
	for e in 2:
		# the heel rises when he leaves the foot behind
		var side_ := 1.0 - 2.0 * e; var hip := _p[B.HIP_L + e]; var ank := _foot[e] + Vector3.UP * _sole; var d := _flat_(ank - hip); var back := maxf(0.0, -d.dot(f)); var heel := smoothstep(.12, .45, back / (_leg[0] + _leg[1]))
		var swing := smoothstep(.0, .06, _air[e]) if e != w or flying else 0.0; heel = maxf(heel, swing * (1.0 - s) * .8 if not flying else lerpf(.35, .9 if e == w else .1, _strides))
		var pitch := heel * .85 - (.25 * smoothstep(.6, 1.0, s) if e != w and _stepping and not runs else 0.0); var toe := (f + l * side_ * float(style.out)).normalized().rotated(Vector3.UP, _toes[e])
		var by := Vector3.UP * sin(maxf(pitch, 0.0)) * .13 * _size + f * (1.0 - cos(pitch)) * .13 * _size if swing < .5 else Vector3.ZERO; pitch = lerpf(pitch, _tip_to[e], _calm); pitch = lerpf(pitch, 1.0, _push)
		# he rolls over the heel as it comes down and over the toes as it leaves
		ank += by.lerp((Vector3.UP * sin(pitch) + toe * (1.0 - cos(pitch))) * .13 * _size if pitch > 0.0 else Vector3.UP * sin(-pitch) * .05 * _size, _calm)
		_shin(e, ank, (f + toe).rotated(Vector3.UP, _ahead * .5 * _calm) + l * side_ * .25 * _calm); _toe(e, (toe * cos(pitch) + Vector3.DOWN * sin(pitch)), -.06 + .06 * maxf(pitch, 0.0))
	# a foot in the air keeps clear of the other shin, and the knees of each other: they go out a little
	if not flying:
		var room := .122 + .06 * _runs_ * smoothstep(.3, 1.5, absf(_spin)) # turning at a run his muscles come late
		for e in 2:
			if _air[e] < .01: continue
			var o := 1 - e; var out := l * (1.0 - 2.0 * e); var ank := _p[B.ANK_L + e]; var toe := _p[B.TOE_L + e] - ank; var flat := _flat_(toe).normalized() * _size; var wide := .0
			var there := _p[B.ANK_L + o] - Vector3.UP * .05 * _size; var its := _flat_(_p[B.TOE_L + o] - _p[B.ANK_L + o]).normalized() * _size
			for q in 8:
				var foot := ank + out * wide - Vector3.UP * .05 * _size; var near := Geometry3D.get_closest_points_between_segments(foot - flat * .03, foot + flat * .15, _p[B.KNE_L + o], _p[B.ANK_L + o]); var short := room * _size - near[0].distance_to(near[1])
				near = Geometry3D.get_closest_points_between_segments(foot - flat * .03, foot + flat * .15, there - its * .03, there + its * .15); short = maxf(short, (room - .007) * _size - near[0].distance_to(near[1]))
				if short <= .001: break
				wide += maxf(short, .01)
			if wide > 0.0: _shin(e, ank + out * wide, (_p[B.KNE_L + e] - _p[B.HIP_L + e].lerp(ank, .5)).normalized()); _p[B.TOE_L + e] = _p[B.ANK_L + e] + toe
		for q in 4:
			var tight := 0.0
			for ab in 4:
				var a := ab / 2; var b := ab % 2
				var near := Geometry3D.get_closest_points_between_segments(_p[B.HIP_L].lerp(_p[B.KNE_L], .35) if a == 0 else _p[B.KNE_L], _p[B.KNE_L] if a == 0 else _p[B.ANK_L], _p[B.HIP_R].lerp(_p[B.KNE_R], .35) if b == 0 else _p[B.KNE_R], _p[B.KNE_R] if b == 0 else _p[B.ANK_R])
				tight = maxf(tight, (.124 - .017 * (a + b) + .018) * _size - near[0].distance_to(near[1]))
			if tight <= .0: break
			for e in 2: _shin(e, _p[B.ANK_L + e], (_p[B.KNE_L + e] - _p[B.HIP_L + e].lerp(_p[B.ANK_L + e], .5)).normalized() + l * (1.0 - 2.0 * e) * tight * 14.0)
	# arms swing against the legs, and go out when he loses his balance
	for e in 2:
		var side_ := 1.0 - 2.0 * e; var step := clampf((_foot[1 - e] - _foot[e]).dot(f) / _size, -.7, .7) * (1.0 if _stepping or flying else 0.0)
		var a: float = step * k.swing * (2.1 if runs else 1.5); var fold := 1.45 if runs else .28 + maxf(a, 0.0) * .8; var wide: float = .10 + _danger * k.flail * (1.1 + .3 * sin(_clock * 9.0 + e * 2.0)) + (.7 - .5 * _strides if flying and not _high else 0.0)
		a += _danger * k.flail * .5 - _pitch * .3; 
		if _calm > 0.0 and _stepping and not flying: var q := _where(e); a = lerpf(a, deg_to_rad(_stride("arm", q)) * float(style.arm) * (float(style.left) if e == 0 else 2.0 - float(style.left)) * walk * _fore - _pitch * .5, _calm); fold = lerpf(fold, deg_to_rad(lerpf(16.0, _stride("elbow", q), walk)), _calm)
		# an arm hangs from the shoulder: it comes a little late, and swings on when he stops
		var arm := Vector2(a, fold); var slack := lerpf(15.0, 28.0, _runs_); _arm_v[e] += ((arm - _arm_at[e]) * slack * slack - _arm_v[e] * slack * 1.3) * dt; _arm_at[e] += _arm_v[e] * dt; arm = arm.lerp(_arm_at[e], _calm)
		if _throw: arm = arm.lerp(Vector2(-1.15, .15) if _throw < 0.0 else Vector2(2.1, .55), absf(_throw)); wide += .12 * absf(_throw)
		_free_arm(e, rib, arm.x, wide, maxf(arm.y, .05))
	_nurse(rib, 1.0 - .75 * maxf(_danger, 1.0 if flying else 0.0))
	_tip()


## Which side the hurt is on: 1 left, -1 right
func _sided() -> float:
	var o := maxf(wounds[0], wounds[4]) - maxf(wounds[1], wounds[5]); return signf(o) if absf(o) > .05 else 0.0


# ---------------------------------------------------------------- building a pose

func _trunk(hips: Vector3, pel: Basis, rib: Basis, head: Basis) -> void:
	if _p.size() != B.COUNT: _p.resize(B.COUNT)
	var top := hips + (pel.y * .25 + rib.y * .75).normalized() * _back
	for e in 2: var side := 1.0 - 2.0 * e; _p[B.HIP_L + e] = hips + pel.x * side * _hip; _p[B.SHO_L + e] = top + rib.x * side * _sho
	_p[B.HEAD] = top + (rib.y * .35 + head.y * .65).normalized() * _neck


## Where a joint is between two ends
static func _bend(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := b - a; var l := clampf(d.length(), absf(l1 - l2) + .01, (l1 + l2) * .9995); d = d.normalized(); var x := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l)
	var n := pole - d * pole.dot(d); n = n.normalized() if n.length_squared() > 1e-6 else d.cross(Vector3.RIGHT).normalized()
	return a + d * x + n * sqrt(maxf(l1 * l1 - x * x, 0.0))


func _shin(e: int, ank: Vector3, pole: Vector3) -> void:
	var a := _p[B.HIP_L + e]; ank = a + (ank - a).limit_length((_leg[0] + _leg[1]) * .999); _p[B.ANK_L + e] = ank; _p[B.KNE_L + e] = _bend(a, ank, _leg[0], _leg[1], pole)


func _toe(e: int, d: Vector3, low: float) -> void:
	_p[B.TOE_L + e] = _p[B.ANK_L + e] + (d * .15 + Vector3.UP * low).normalized() * B.TOE.length()


func _reach_(e: int, to: Vector3, pole: Vector3) -> void:
	var a := _p[B.SHO_L + e]; to = a + (to - a).limit_length((_arm[0] + _arm[1]) * .995); _p[B.HAN_L + e] = to; _p[B.ELB_L + e] = _bend(a, to, _arm[0], _arm[1], pole)


## An arm with nothing to do: `a` forward, `wide` out, `fold` in the elbow
func _free_arm(e: int, rib: Basis, a: float, wide: float, fold: float) -> void:
	var side := 1.0 - 2.0 * e; var down := Basis(Vector3.UP, yaw) * Vector3(0, -1, 0); var f := _facing(); var l := _left() * side
	var up := (down * cos(a) + f * sin(a)); up = (up * cos(wide) + l * sin(wide)).normalized(); var elb := _p[B.SHO_L + e] + up * _arm[0]
	var low := (down * cos(a + fold) + f * sin(a + fold)); low = (low * cos(wide * .6) + l * sin(wide * .6) - l * .12 * (1.0 - wide)).normalized()
	_p[B.ELB_L + e] = elb; _p[B.HAN_L + e] = elb + low * _arm[1]; _flat[e] = 0.0


func _arm_to(e: int, to: Vector3, pole: Vector3, much: float) -> void:
	if much <= 0.0: return
	var h := _p[B.HAN_L + e].lerp(to, much); var was := (_p[B.ELB_L + e] - (_p[B.SHO_L + e] + _p[B.HAN_L + e]) * .5); _reach_(e, h, was.normalized().lerp(pole.normalized(), much))


## What he does with his hands about what hurts. A hurt arm is carried, the free hand helps
func _nurse(rib: Basis, much: float, free := [true, true]) -> void:
	var top := (_p[B.SHO_L] + _p[B.SHO_R]) * .5; var h: float = k.hold * much
	for e in 2:
		var bad := wounds[e] * h; var side := 1.0 - 2.0 * e; var out := rib.x * side
		if bad > 0.0:
			_arm_to(e, top - rib.y * _back * .52 + rib.z * .19 * _size + out * .02, out * .5 - rib.y - rib.z * .3, bad)
			if free[1 - e] and wounds[1 - e] < .3: _arm_to(1 - e, top - rib.y * _back * .60 + rib.z * .21 * _size + out * .11 * _size, -out * .7 - rib.y, bad * .9)
	var spare := 0 if wounds[0] < .3 and free[0] else 1 if wounds[1] < .3 and free[1] else -1
	if spare < 0: return
	var o := rib.x * (1.0 - 2.0 * spare)
	if wounds[3] > 0.0: _arm_to(spare, top - rib.y * _back * .66 + rib.z * .16 * _size + o * .01, o - rib.y * .4, wounds[3] * h)
	elif wounds[2] > 0.0: _arm_to(spare, _p[B.HEAD] + rib.z * .13 * _size + o * .15 * _size + Vector3.UP * .03, o - rib.y * .3, wounds[2] * h)
	else:
		for e in 2:
			if wounds[4 + e] <= 0.0: continue
			var by := e if wounds[e] < .3 and free[e] else 1 - e
			if free[by] and wounds[by] < .3: _arm_to(by, _p[B.HIP_L + e].lerp(_p[B.KNE_L + e], .62) + _facing() * .07 * _size + _left() * (1.0 - 2.0 * by) * .05, rib.x * (1.0 - 2.0 * by) - rib.z * .6, wounds[4 + e] * h)


func _tip() -> void: _p[B.TIP] = _p[B.HAN_R] + (_p[B.HAN_R] - _p[B.ELB_R]).normalized() * .1


# ---------------------------------------------------------------- on all fours, and sitting

## Where a limb rests when he does not move. 0, 1: feet (knees when he crawls); 2, 3: hands
func _home(q: int) -> Vector3:
	var side := 1.0 - 2.0 * (q % 2); var f := _facing(); var l := _left(); var w: float = k.width * _size
	if posture == Posture.CRAWLING: return at + l * side * w * (.8 if q < 2 else 1.05) + f * ((-.02 * _size) if q < 2 else _back * .97)
	var lame := wounds[4 + q] if q < 2 else 0.0
	return at + (l * side * _hip * 1.25 + f * lerpf(k.tuck * _size + _leg[0] * .55, (_leg[0] + _leg[1]) * .95, maxf(k.drag * lame, 0.0))) if q < 2 else at + l * side * (_sho + .10 * _size) - f * .20 * _size


## Which limbs he can put weight on
func _bears(q: int) -> bool:
	if q < 2: return wounds[4 + q] < .5
	var helps := 0 if wounds[0] < .3 else 1
	if wounds[q - 2] >= .3 or busy[q - 2]: return false
	return not (q - 2 == helps and k.hold > .5 and maxf(wounds[2], wounds[3]) > .3)


## Moves from limb to limb. Every limb that bears him stays where it is until its turn comes
func _creep(dt: float) -> void:
	var aim := want.limit_length(k.pace * _beat); aim.y = 0.0; aim = _steer(aim); _v = _v.move_toward(aim, 1.2 * dt); var v := _v.length(); var f := _facing()
	var turn := face if not is_nan(face) else atan2(aim.x, aim.z) if aim.length() > .05 else yaw
	# sitting, he shuffles away backwards, and keeps his eyes on what he leaves
	if posture == Posture.SITTING and is_nan(face) and aim.length() > .05: turn += PI
	_turn_to(turn, lerpf(1.2, 2.1, _nimble()), dt)
	go = go.move_toward(Vector3.ZERO, dt * 5.0) if _shaken > 0.0 else Vector3.ZERO
	var long: float = k.time * _beat; var moves := v > .02 or absf(wrapf(turn - yaw, -PI, PI)) > .1
	var was := _phase; _danger = move_toward(_danger, clampf(go.length() * 1.2, 0.0, 1.0), dt * 5.0)
	if moves: _phase = fposmod(_phase + dt / long, 1.0)
	elif _phase > 0.0: _phase = 0.0 if _phase + dt / long >= 1.0 else _phase + dt / long
	var mean := 1.0
	if posture == Posture.SITTING:
		# he only moves while his seat is off the ground
		var a := _lifts(_phase); mean = a / .318
	at += (_v * mean + go) * dt; at = _keep_out(at)
	var able := 0; for q in 4: if _bears(q): able += 1
	for q in 4:
		var e := q % 2; var free := not _bears(q); var home := _home(q); var span := _swing_of(q); var s := (_phase - span.x) / span.y; var foot := q < 2
		var a := _foot[e] if foot else _hand[e]
		if free and foot:
			# a leg that does not work is pulled along
			a = home if posture == Posture.SITTING else at - f * .10 * _size + _left() * (1.0 - 2.0 * e) * k.width * _size
			a.y = _y(a); _foot[e] = a; _air[q] = 0.0; _on[q] = false; continue
		if free: _on[q] = false; continue
		if s >= 0.0 and s <= 1.0 and (moves or _phase > 0.0):
			if _on[q]: _on[q] = false; if foot: _off[e] = a
			else: _hoff[e] = a
			var to := home + _v * long * (1.0 - span.y) * .5; to = home + (to - home).limit_length(.30 * _size); var from := _off[e] if foot else _hoff[e]; var on := smoothstep(0.0, 1.0, s)
			to.y = _y(to); a = from.lerp(to, on); var need := 0.0
			for c in range(1, 5): need = maxf(need, _y(from.lerp(to, c / 5.0)) - lerpf(from.y, to.y, c / 5.0))
			_air[q] = (k.lift * _size + need) * sin(PI * s); a.y = lerpf(from.y, to.y, on) + _air[q]; a.y = maxf(a.y, _y(a))
		else:
			if not _on[q]: _on[q] = true; _air[q] = 0.0
			a.y = _y(a)
			if _flat_(a - home).length() > .42 * _size and not moves: a = home; a.y = _y(a)
		if foot: _foot[e] = a
		else: _hand[e] = a


## When in the round a limb is in the air: from, how long
func _swing_of(q: int) -> Vector2:
	if posture == Posture.SITTING: return Vector2(.52, .20) if q >= 2 else Vector2(.74, .20)
	var few := 0; for n in 4: if _bears(n): few += 1
	var long: float = 1.0 - k.both
	if few == 4: return Vector2([0.0, .5, .5 + k.reach, k.reach][q], long)
	# on three limbs or fewer, one after the other
	var turn := 0; for n: int in [0, 2, 1, 3]:
		if n == q: break
		if _bears(n): turn += 1
	return Vector2(float(turn) / few, minf(long, .9 / few))


## How far his seat is off the ground, 0 to 1
func _lifts(s: float) -> float: return sin(clampf(s / .5, 0.0, 1.0) * PI) if s < .5 else 0.0


func _seated(dt: float) -> void:
	var f := _facing(); var l := _left(); _roll -= _roll * minf(1.0, dt * 4.0); _pitch_v += (-_pitch * 40.0 - _pitch_v * 8.0) * dt; _pitch += _pitch_v * dt; at.y = _y(at); _floor = at.y
	var up := _lifts(_phase); var helps := 0 if _bears(2) else 1; var one := _bears(2) != _bears(3); _low = lerpf(_low, .12 * _size + .01 + up * k.lift * _size, minf(1.0, dt * 14.0))
	var hips := at + Vector3.UP * _low; var way := (1.0 - 2.0 * helps) if one else 0.0; var ache := .02 * sin(_clock * 2.6)
	var tilt: float = -way * (.10 + k.tilt) - _roll + k.sway * sin(_clock * 1.7); var pitch: float = k.lean + _pitch + up * k.push * -.3 + ache * (1.0 + 2.0 * wounds[3])
	# on a slope he leans against it
	var rise: float = (_y(at + f * .3) - _y(at - f * .3)) / .6; pitch -= clampf(rise, -.5, .5) * .5; var rib := Basis(Vector3.UP, yaw + way * .18) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, pitch)
	_trunk(hips, Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt * .4) * Basis(Vector3.RIGHT, pitch * .6), rib, Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt * .4 + wounds[2] * .25 * k.hold) * Basis(Vector3.RIGHT, k.bow))
	for e in 2:
		var side := 1.0 - 2.0 * e; _shin(e, _foot[e] + Vector3.UP * (_sole if _bears(e) or k.drag < .5 else _sole * .8), Vector3.UP * 2.0 + l * side * .35 + f * .3); _toe(e, (f + Vector3.UP * .45 + l * side * .2).normalized(), 0.0)
		_free_arm(e, rib, .5, .1, .9)
		if _bears(2 + e): _reach_(e, _hand[e] + Vector3.UP * .05, -f - l * side * .2 + Vector3.UP * .1); _flat[e] = 1.0 - clampf(_air[2 + e] / .04, 0.0, 1.0)
		elif wounds[e] < .3: _flat[e] = 0.0
	_nurse(rib, 1.0, [not _bears(2), not _bears(3)]); _tip()


func _fours(dt: float) -> void:
	var f := _facing(); var l := _left(); _pitch_v += (-_pitch * 40.0 - _pitch_v * 8.0) * dt; _pitch += _pitch_v * dt; _roll -= _roll * minf(1.0, dt * 4.0); at.y = _y(at)
	# hips over the knees, shoulders over the hands
	var ky := 0.0; var hy := 0.0; var n := 0; var c := 0
	for e in 2:
		ky += _foot[e].y - _air[e]
		if _bears(2 + e): hy += _hand[e].y - _air[2 + e]; c += 1
	ky *= .5; hy = hy / c if c else _y(at + f * _back)
	_low = lerpf(_low, ky - at.y + _leg[0] * .955 + .06 * _size - k.dip * _size, minf(1.0, dt * 10.0)); _floor = at.y
	var one := _bears(2) != _bears(3); var good := 0 if _bears(2) else 1; var way := (1.0 - 2.0 * good) if one else 0.0; var sway: float = k.sway * sin(_phase * TAU) + wounds[2] * .03 * sin(_clock * 1.9)
	var hips := at + Vector3.UP * _low + l * (sway + way * .03) * _size; var sho: float = hy + (_arm[0] + _arm[1]) * .93 + .05 - k.dip * 1.6 * _size + k.lean * .3 * _size
	if c == 0: sho = hy + .22 * _size
	var steep := asin(clampf((sho - hips.y) / _back, -.8, .8)); var tilt: float = -way * (.10 + k.tilt) + sway * 1.2 - _roll
	var pitch := PI * .5 - steep + _pitch * .3; var twist := sin(_phase * TAU) * .06 * minf(1.0, _v.length() * 3.0)
	var rib := Basis(Vector3.UP, yaw - twist) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, pitch); var pel := Basis(Vector3.UP, yaw + twist) * Basis(Vector3.BACK, tilt * .3) * Basis(Vector3.RIGHT, pitch)
	_trunk(hips, pel, rib, Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt + wounds[2] * .15 * sin(_clock * 1.9)) * Basis(Vector3.RIGHT, .75 + k.bow))
	for e in 2:
		var side := 1.0 - 2.0 * e; var hip := _p[B.HIP_L + e]
		if _bears(e):
			var kn := _foot[e] + Vector3.UP * .07 * _size; kn = hip + (kn - hip).normalized() * _leg[0]; _p[B.KNE_L + e] = kn
			var a := kn - f * _leg[1] * .97 - l * side * .02; a.y = _y(a) + .06 * _size + _air[e] * .5; _p[B.ANK_L + e] = kn + (a - kn).normalized() * _leg[1]; _toe(e, (-f + Vector3.DOWN * .35).normalized(), 0.0)
		else:
			# trails behind him, almost straight
			var long: float = (_leg[0] + _leg[1]) * lerpf(.80, .97, k.drag); var a := at - f * long * .93 + l * side * _hip * 1.4; a.y = _y(a) + .06 * _size; _shin(e, a, Vector3.DOWN + l * side * .8); _toe(e, (-f + l * side * .4).normalized(), 0.0)
			_p[B.KNE_L + e].y = maxf(_p[B.KNE_L + e].y, _y(_p[B.KNE_L + e]) + .07 * _size)
		if _bears(2 + e): _reach_(e, _hand[e] + Vector3.UP * .05 * _size, -f * .8 + l * side * .6); _flat[e] = 1.0 - clampf(_air[2 + e] / .04, 0.0, 1.0)
		else: _reach_(e, _p[B.SHO_L + e] + Vector3.DOWN * _arm[0] * .7 + f * .1 - l * side * .08, -f + l * side * .3); _flat[e] = 0.0
	_nurse(rib, 1.0, [not _bears(2), not _bears(3)]); _tip()


# ---------------------------------------------------------------- down, and up again

func _fall(what: String) -> void:
	if state == State.FALL or state == State.LIE: return
	why = what; state = State.FALL; _since = 0.0; log_.falls += 1; _stepping = false; _on = [false, false, false, false]; _tripped = 0.0; _leap = -1.0


## As fast as he goes already
func _drift() -> PackedVector3Array:
	var o := PackedVector3Array(); var v := body.going(); o.resize(B.COUNT); o.fill(v); return o


## Going down: the legs give, the hands go where he will hit, the chin goes to the chest
func _tumble(_dt: float, firm: PackedFloat32Array) -> void:
	var p := body.points; var f := B._torso(p, false); var v := body.going(); var mid := (p[B.SHO_L] + p[B.SHO_R]) * .5; _p = p.duplicate()
	var brace: float = k.get("brace", .7); var way := _flat_(v); way = way.normalized() if way.length() > .15 else _flat_(f.z).normalized(); var onto := way.dot(f.z)
	for q in B.COUNT: firm[q] = .06
	for e in 2:
		firm[B.HIP_L + e] = .10; firm[B.SHO_L + e] = .12; var side := f.x * (1.0 - 2.0 * e)
		# knees give a little
		var hip := p[B.HIP_L + e]; var a := p[B.ANK_L + e]; _p[B.KNE_L + e] = _bend(hip, hip + (a - hip).limit_length((_leg[0] + _leg[1]) * .86), _leg[0], _leg[1], f.z); firm[B.KNE_L + e] = .18
		var able := 1.0 - .8 * wounds[e]; var high := mid.y - _y(mid)
		if high > .16:
			var to := p[B.SHO_L + e] + way * .30 * _size + side * .12 + Vector3.DOWN * .4 * _size; to.y = maxf(to.y, _y(to) + .04)
			if onto < -.2: to = p[B.SHO_L + e] + way * .22 * _size + side * .28 * _size + Vector3.DOWN * .35 * _size; to.y = maxf(to.y, _y(to) + .04)
			_reach_(e, to, side - f.z * .4); firm[B.HAN_L + e] = brace * able; firm[B.ELB_L + e] = brace * .5 * able
	if onto > .3: _sprawl(f, firm)
	_p[B.HEAD] = mid + (f.y + f.z * (.45 if onto < 0.3 else -.25)).normalized() * _neck; firm[B.HEAD] = .30
	# his back does not hold him up while his legs give: shoulders and head go over with him, until they are down
	var tips := smoothstep(0.0, .12, _since) * smoothstep(.25, .55, mid.y - _y(mid))
	if tips > 0.0:
		var chin := _p[B.HEAD] - mid; body._aim = _p; body.topple(float(GAIT.numbers.fall_tip)); var to := body._aim
		for q: int in [B.SHO_L, B.SHO_R]: _p[q] = to[q]; firm[q] = lerpf(firm[q], float(GAIT.numbers.fall_tips), tips)
		_p[B.HEAD] = to[B.HEAD].lerp((to[B.SHO_L] + to[B.SHO_R]) * .5 + chin, .5)
	_tip_of(firm)
	at = _flat_((p[B.HIP_L] + p[B.HIP_R]) * .5); at.y = _y(at)
	if _since > .5 and v.length() < .35 and p[B.HIP_L].y - _y(p[B.HIP_L]) < .45 * _size and mid.y - _y(mid) < .45 * _size or _since > 3.0: state = State.LIE; _since = 0.0


## On his face the legs go out behind him, or he would stay there with his seat in the air
func _sprawl(f: Basis, firm: PackedFloat32Array) -> void:
	var p := body.points; var mid := (p[B.SHO_L] + p[B.SHO_R]) * .5; var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5
	if f.z.y > -.35 and mid.y - _y(mid) > .9 * _size or hips.y - _y(hips) < .16 * _size and maxf(p[B.ANK_L].y - _y(p[B.ANK_L]), p[B.ANK_R].y - _y(p[B.ANK_R])) < .22 * _size: return
	var back := _flat_(hips - mid); back = back.normalized() if back.length() > .1 else -_facing()
	for e in 2:
		var side := f.x * (1.0 - 2.0 * e); var kn := p[B.HIP_L + e] + back * _leg[0] * .96 + side * .05; kn.y = _y(kn) + .08; var a := kn + back * _leg[1] * .96 + side * .04; a.y = _y(a) + .07
		_p[B.KNE_L + e] = kn; _p[B.ANK_L + e] = a; _p[B.TOE_L + e] = a + (back + Vector3.DOWN * .3).normalized() * .15; firm[B.KNE_L + e] = .22; firm[B.ANK_L + e] = .14 + .40 * smoothstep(.12, .28, (p[B.ANK_L + e].y - _y(p[B.ANK_L + e])) / _size); firm[B.TOE_L + e] = .10


func _tip_of(firm: PackedFloat32Array) -> void: _tip(); firm[B.TIP] = firm[B.HAN_R]


## Down. He gets his breath back, longer when he is hurt
func _lie(_dt: float, firm: PackedFloat32Array) -> void:
	_p = body.points.duplicate(); firm.fill(.04); go = Vector3.ZERO; var hurt := 0.0; var f := B._torso(_p, false)
	if f.z.y < -.35: _sprawl(f, firm)
	for q in wounds: hurt = maxf(hurt, q)
	if not dead and _since > float(GAIT.numbers.lie) + .6 * hurt and body.going().length() < .25: _get_up()


## From his back he sits up, from his belly he goes on all fours
func _get_up() -> void:
	var p := body.points; var f := B._torso(p, false); var along := _flat_((p[B.SHO_L] + p[B.SHO_R] - p[B.HIP_L] - p[B.HIP_R]) * .5); var back := f.z.y > 0.0; log_.rises += 1
	if along.length() < .1: along = _facing() * (-1.0 if back else 1.0)
	yaw = atan2(-along.x, -along.z) if back else atan2(along.x, along.z); at = _flat_((p[B.HIP_L] + p[B.HIP_R]) * .5); at.y = _y(at); go = Vector3.ZERO; _v = Vector3.ZERO
	var first := Posture.SITTING if back else Posture.CRAWLING; _way = [[POSTURES[first], 1.0]]
	if posture == Posture.UPRIGHT: _way.append(["squat" if back else "kneel", .8]); _way.append(["upright", .8])
	elif posture != first: _way.append(["squat" if back else "kneel", .7]); _way.append(["kneel" if back else "squat", .5]); _way.append([POSTURES[posture], .7])
	_begin(body.gone.is_empty())


## `hurt`: he goes by a recording even if something hurts him
func _begin(hurt := false) -> void:
	_rec = ""; _out = 0.0; _as_recorded(hurt)
	state = State.RISE; _since = 0.0; _was = body.points.duplicate(); _stepping = false; _low_v = 0.0


## He gets up in one go, as a recorded person did, from the moment that is most like the way he is now,
## left for right if that is nearer or spares an arm that hurts
func _as_recorded(hurt: bool) -> void:
	if _way[-1][0] != "upright" or not hurt and (maxf(maxf(wounds[0], wounds[1]), maxf(wounds[4], wounds[5])) > .25 or maxf(wounds[2], wounds[3]) > .5): return
	for q in 8: if absf(_y(at + _facing().rotated(Vector3.UP, q * PI / 4.0) * .75 * _size) - _y(at)) > .40 * _size: return # the recorded one had level ground all round
	var p := body.points; var f := B._torso(p, false); var x := Basis(_left(), Vector3.UP, _facing()); var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5; var least := 1e9
	for n: String in ["belly"] if f.z.y < -.1 or posture == Posture.CRAWLING else ["back"]:
		var rows: Array = RISES[n]
		for q in int(rows.size() * .5):
			for side: float in [1.0, -1.0]:
				# the right arm of the recorded one does the work
				var c: Array = rows[q]; var h := _of(c, 0, side) * LEG * _size; var other := int(side < 0.0); var off := wounds[1 - other] * .6
				for w: Array in [[B.ANK_L, 18], [B.ANK_R, 33], [B.HAN_L, 27], [B.HAN_R, 42]]: off += (x.inverse() * (p[w[0]] - hips) - (_of(c, w[1] + (15 if w[1] < 33 else -15) * other, side) * LEG * _size - h)).length()
				off += 2.0 * absf(hips.y - _y(hips) - h.y) + 1.5 * (x.inverse() * f.y - _of(c, 9, side)).length()
				if off < least: least = off; _rec = n; _rec_t = q * float(RISES.dt); _rec_side = side; _rec_at = hips - x * h
	_rec_at.y = _y(hips); _way = [["upright", 1.0]]


## Three numbers of a row, as left, up, ahead. `side` -1: seen in a mirror
static func _of(c: Array, q: int, side := 1.0) -> Vector3: return Vector3(c[q + 2] * side, c[q + 1], c[q])


## The pose of recording `_rec` at `_rec_t`, with his own lengths
func _hold_recorded() -> void:
	var rows: Array = RISES[_rec]; var z := LEG * _size; var t := clampf(_rec_t / float(RISES.dt), 0.0, rows.size() - 1.001); var i := int(t); var x := Basis(_left(), Vector3.UP, _facing())
	var near: Array = [rows[maxi(i - 1, 0)], rows[i], rows[i + 1], rows[mini(i + 2, rows.size() - 1)]]
	var c := func(q: int) -> Vector3: return x * _of(near[1], q, _rec_side).cubic_interpolate(_of(near[2], q, _rec_side), _of(near[0], q, _rec_side), _of(near[3], q, _rec_side), t - i)
	var set_ := func(q: int) -> Vector3: var g: Vector3 = _rec_at + c.call(q) * z; g.y += _y(g) - _rec_at.y; return g
	# low down he lies along the slope, and straightens as he comes up
	var low := 1.0 - smoothstep(.45, .95, _of(near[1], 0).y); var far := .55 * _size; var rises := Vector3(_y(_rec_at - Vector3.RIGHT * far) - _y(_rec_at + Vector3.RIGHT * far), 2.0 * far, _y(_rec_at - Vector3.BACK * far) - _y(_rec_at + Vector3.BACK * far)).normalized()
	var lies := Basis(Quaternion(Vector3.UP, Vector3.UP.slerp(rises, low).normalized()))
	var turn := func(u: Vector3, f: Vector3) -> Basis: u = lies * u.normalized(); f = lies * f; var l := u.cross(f).normalized(); return Basis(l, u, l.cross(u))
	var rib: Basis = turn.call(c.call(9), c.call(12)); var mid: Vector3 = (set_.call(18) + set_.call(33)) * .5; var hips: Vector3 = _rec_at + c.call(0) * z; hips.y += lerpf(_y(mid), _y(hips), low) - _rec_at.y
	_trunk(hips, turn.call(c.call(3), c.call(6)), rib, turn.call(c.call(15), rib.z))
	for e in 2:
		var q := 18 + 15 * (e if _rec_side > 0.0 else 1 - e); var ank: Vector3 = set_.call(q); ank.y = maxf(ank.y, _y(ank) + .06 * _size); _shin(e, ank, c.call(q + 6)); _toe(e, c.call(q + 3), 0.0); _reach_(e, set_.call(q + 9), c.call(q + 12)); _flat[e] = 0.0
	# he needs his hands to get off the ground; once he is up they go to what hurts
	_nurse(rib, smoothstep(.45, .8, _rec_t / ((rows.size() - 1) * float(RISES.dt)))); _tip()


## When each part of him wakes, as shares of the time he takes to come to: the head first, the hips last
const WAKES: Array[Vector2] = [Vector2(.40, 1), Vector2(.40, 1), Vector2(.22, .90), Vector2(.22, .90), Vector2(0, .70), Vector2(.14, .78), Vector2(.14, .78), Vector2(.08, .70), Vector2(.18, .80), Vector2(.28, .92), Vector2(.36, 1), Vector2(.30, .95), Vector2(.38, 1), Vector2(.30, .95), Vector2(.38, 1), Vector2(.18, .80)]


## Up in one go: into the recording, along it, and out of it on his feet
func _rise_recorded(dt: float, firm: PackedFloat32Array) -> void:
	var n: Dictionary = GAIT.numbers; var long: float = (RISES[_rec].size() - 1) * float(RISES.dt); var hurt := 0.0
	for q in wounds: hurt = maxf(hurt, q)
	# nobody gets up twice in the same way
	var own := fposmod(sin(log_.rises * 12.9898 + _rec_at.x * 3.1 + _rec_at.z * 7.7) * 43758.5453, 1.0) * 2.0 - 1.0
	var into := float(n.rise_into) * (1.0 + .35 * hurt) * (1.0 + .12 * own); var x := clampf(_since / into, 0.0, 1.0)
	_rec_t = minf(_rec_t + dt * lerpf(.10, 1.0, smoothstep(.35, 1.0, x)) / (_beat * (1.0 + float(n.rise_hurt) * hurt)) * float(n.rise_rate) * (1.0 - .08 * own), long)
	# who fell beside a wall comes away from it on his way up
	for q: int in [B.HIP_L, B.HIP_R, B.HEAD]: _rec_at += _flat_(_keep_out(body.points[q]) - body.points[q]).limit_length(dt * .8)
	_hold_recorded()
	for q in B.COUNT:
		var by := smoothstep(WAKES[q].x, WAKES[q].y, x); var far := _flat_(_p[q] - _was[q]).length(); _p[q] = _was[q].lerp(_p[q], by)
		# hands and feet leave the ground on their way
		if q >= B.ANK_L and q <= B.TOE_R or q == B.HAN_L or q == B.HAN_R: _p[q].y += sin(by * PI) * minf(far * .2, .08)
		_p[q].y = maxf(_p[q].y, _y(_p[q]) + B.THICK[q] * .8); firm[q] = lerpf(.05, 1.0, smoothstep(0.0, .6, by))
	if _out <= 0.0 and _rec_t < long - .35: at = _flat_((_p[B.HIP_L] + _p[B.HIP_R]) * .5); at.y = _y(at); return
	if _out > 0.0:
		_out -= dt; var from := _p.duplicate(); _upright(dt); var by := smoothstep(0.0, 1.0, 1.0 - _out / .5)
		for q in B.COUNT: _p[q] = from[q].lerp(_p[q], by)
		if _out <= 0.0: _rec = ""; _way = []; state = State.ON; _since = 0.0
		return
	# he is on his own feet before the recording has quite come to rest
	_out = .5; posture = Posture.UPRIGHT; _mixed_for = []; _learn(); var feet := [_p[B.ANK_L], _p[B.ANK_R]]; at = _flat_((feet[0] + feet[1]) * .5); at.y = _y(at); _settle()
	for e in 2: _foot[e] = feet[e]; _foot[e].y = _y(_foot[e]); _off[e] = _foot[e]; _to[e] = _foot[e]


## One pose after the other, with his weight kept over what bears him
func _rise(dt: float, firm: PackedFloat32Array) -> void:
	if _rec and _way.size() == 1: _rise_recorded(dt, firm); return # unless something else told him how
	var what: String = _way[0][0]; var long: float = _way[0][1] * k.rise * _beat * (1.0 + .5 * maxf(wounds[3], maxf(wounds[4], wounds[5])))
	if _since - dt <= 0.0: _was = body.points.duplicate(); _station(what)
	_hold_pose(what, dt); var s := smoothstep(0.0, 1.0, clampf(_since / long, 0.0, 1.0)); var hips := (_was[B.HIP_L] + _was[B.HIP_R]) * .5; var to := (_p[B.HIP_L] + _p[B.HIP_R]) * .5
	for q in B.COUNT:
		# hands and feet leave the ground on their way
		var a := _was[q].lerp(_p[q], s); var moved := _flat_(_p[q] - _was[q]).length()
		if q >= B.ANK_L and q <= B.TOE_R or q == B.HAN_L or q == B.HAN_R: a.y += sin(s * PI) * minf(moved * .22, .10)
		a.y = maxf(a.y, _y(a) + B.THICK[q]); _p[q] = a
	var soft := smoothstep(0.0, .35, _since); if _way.size() > 1 or hips.y < to.y: for q in B.COUNT: firm[q] = lerpf(.1, 1.0, soft)
	if _since < long * (.8 if _way.size() > 1 else 1.0): return # already on to the next before he quite stops
	_way.pop_front(); _since = 0.0
	if _way: _was = body.points.duplicate(); return
	state = State.ON; _since = 0.0


## Before each of these poses: where his weight goes
func _station(what: String) -> void:
	var f := _facing()
	match what:
		"squat":
			if posture_low() and (_p[B.ANK_L] - at).dot(f) > .2: at += f * ((_p[B.ANK_L] + _p[B.ANK_R]) * .5 - at).dot(f)
		"kneel": pass
		_:
			var new := Posture.values()[POSTURES.find(what)] as Posture
			if new == Posture.SITTING and _way.size() == 1 and body.points[B.HIP_L].y - at.y > .3: at -= f * .42 * _size
			if new == Posture.UPRIGHT and what == "upright": at += f * .04
			posture = new; _mixed_for = []; _learn(); at.y = _y(at); _settle()
	# not into the wall he lies beside
	for q in 20: at = _keep_out(at)
	at.y = _y(at)


func posture_low() -> bool: return body.points[B.HIP_L].y - _y(body.points[B.HIP_L]) < .45 * _size


func _hold_pose(what: String, dt: float) -> void:
	var f := _facing(); var l := _left()
	match what:
		"upright": _upright(dt)
		"sitting": _seated(dt)
		"crawling": _fours(dt)
		"squat", "kneel":
			var kneels := what == "kneel"; var hips := at + Vector3.UP * (.50 if kneels else .40) * _size - f * (.0 if kneels else .16) * _size; var lean := .45 if kneels else .75
			var rib := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean); _trunk(hips, Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean * .5), rib, Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, .25))
			# the better leg goes ahead and does the work
			var lead := 0 if wounds[4] <= wounds[5] else 1
			for e in 2:
				var side := 1.0 - 2.0 * e; var a := at + l * side * (_hip + .03)
				if kneels: a += f * ((.26 if e == lead else -.36) * _size)
				a.y = _y(a) + _sole
				if kneels and e != lead:
					var kn := at + l * side * _hip * 1.1 + f * .04; kn.y = _y(kn) + .07 * _size; kn = _p[B.HIP_L + e] + (kn - _p[B.HIP_L + e]).normalized() * _leg[0]; _p[B.KNE_L + e] = kn; _p[B.ANK_L + e] = kn + (a - kn).normalized() * _leg[1]; _toe(e, (f + Vector3.DOWN).normalized(), 0.0)
				else: _shin(e, a, f + l * side * .25); _toe(e, f, -.06)
				# a hand on the knee, the other to the ground
				_free_arm(e, rib, .5, .15, .6)
				if e == lead and kneels: _reach_(e, _p[B.KNE_L + e] + Vector3.UP * .06 - f * .05, l * side - f)
				elif not kneels and wounds[e] < .3: var g := at - f * .24 * _size + l * side * .30 * _size; g.y = _y(g) + .05; _reach_(e, g, -f + l * side * .3)
			_nurse(rib, 1.0); _tip()


# ---------------------------------------------------------------- from points to parts

## Every part from the points themselves, so that no limb turns further round its own line with every step
func _dress() -> void:
	var p := body.points.duplicate(); var on := body._left / LoosePoints.STEP
	for q in B.COUNT: p[q] = body._last[q].lerp(p[q], on)
	# a foot that came a little late is still drawn beside the other shin, not in it
	if state == State.ON and posture == Posture.UPRIGHT:
		for e in 2:
			if _air[e] < .01: continue
			var toe := p[B.TOE_L + e] - p[B.ANK_L + e]; var flat := _flat_(toe).normalized() * _size; var sole := p[B.ANK_L + e] - Vector3.UP * .05 * _size
			var near := Geometry3D.get_closest_points_between_segments(sole - flat * .03, sole + flat * .15, p[B.KNE_R - e], p[B.ANK_R - e]); var short := .095 * _size - near[0].distance_to(near[1])
			if short > 0.0: p[B.ANK_L + e] += _flat_(near[0] - near[1]).normalized() * minf(short * 1.1, .04); p[B.TOE_L + e] = p[B.ANK_L + e] + toe
	parts = body.parts.duplicate(); var g := B._torso(p, false); var limb := B.limbs(p, _flex, B.TURN); var stands := state == State.ON and posture == Posture.UPRIGHT or state == State.AIR
	_sole_down = move_toward(_sole_down, float(stands), .1)
	for q: int in limb: parts[q].basis = limb[q]
	for e in 2:
		var side := 1.0 - 2.0 * e; var out := Vector3(side, 1, 1); var ends := { B.Part.THIGH_L: B.HIP_L, B.Part.SHIN_L: B.KNE_L, B.Part.FOOT_L: B.ANK_L, B.Part.ARM_L: B.SHO_L, B.Part.FOREARM_L: B.ELB_L, B.Part.SLEEVE_L: B.ELB_L }
		for q: int in ends: parts[q + e].origin = p[ends[q] + e]
		if _sole_down > 0.0: var foot := B.Part.FOOT_L + e; parts[foot].basis = Basis(parts[foot].basis.get_rotation_quaternion().slerp(_foot_at(p[B.TOE_L + e] - p[B.ANK_L + e], _flex[e]).get_rotation_quaternion(), _sole_down))
		var low := parts[B.Part.FOREARM_L + e].basis
		var flat := low
		if _flat[e] > .01:
			var up := body._floor_up[B.HAN_L + e]; var ahead := _facing() if posture == Posture.CRAWLING else (_left() * side * .8 - _facing() * .4); ahead = (ahead - up * ahead.dot(up)).normalized(); var r := (B.ARM * out).normalized(); var n := (Vector3.UP - r * r.y).normalized()
			flat = Basis(low.get_rotation_quaternion().slerp((Basis(ahead, up, ahead.cross(up)) * Basis(r, n, r.cross(n)).transposed()).get_rotation_quaternion(), _flat[e]))
		if flat != low: flat = low * Basis(B.wrist((low.inverse() * flat).get_rotation_quaternion(), e))
		parts[B.Part.HAND_L + e] = Transform3D(flat, p[B.HAN_L + e])
	var top := (p[B.SHO_L] + p[B.SHO_R]) * .5; var up_ := (p[B.HEAD] - top).normalized(); var look := g.z.lerp(_facing().rotated(Vector3.UP, _ahead), .5 if state == State.ON else 0.0); look = (look - up_ * look.dot(up_)).normalized()
	parts[B.Part.HEAD] = Transform3D(Basis(up_.cross(look), up_, look), p[B.HEAD])
	if gaze != Vector3.ZERO: look = look.slerp(gaze.normalized(), minf(gaze.length(), 1.0)); var x_ := up_.cross(look).normalized(); parts[B.Part.HEAD].basis = Basis(x_, look.cross(x_), look)
	elif glance != Vector2.ZERO: parts[B.Part.HEAD].basis = Basis(up_, glance.x) * parts[B.Part.HEAD].basis * Basis(Vector3.RIGHT, glance.y)


## The same for those who draw something on a limb
const DOWN_ := B.SHIN
const ARM_ := B.ARM
static func _turned(rest: Vector3, d: Vector3, f: Vector3) -> Basis: return B.turned(rest, d, f)


## The front of the lower half of a limb, when that of the upper half is `flex`: it folds round the joint
static func _front(a: Vector3, h: Vector3, flex: Vector3) -> Vector3:
	a = a.normalized(); var c := a.dot(h.normalized()); return flex * c - a * h.normalized().dot(flex - a * flex.dot(a))


## A foot flat on the ground
static func _foot_at(t: Vector3, knee: Vector3) -> Basis:
	var z := t.normalized(); var y := knee.cross(z); y = z.cross(-y) if y.length_squared() > .02 else Vector3.UP
	# the sole looks down when the shin comes from above
	var x := (Vector3.UP if absf(z.y) < .9 else knee).cross(z).normalized(); y = z.cross(x)
	var rest := B.TOE.normalized(); var ry := (Vector3.UP - rest * rest.y).normalized()
	return Basis(x, y, z) * Basis(ry.cross(rest), ry, rest).transposed()
