class_name LimbSense
extends LivingSense
## He loses a hand, an arm, a foot or a leg: at the wrist, elbow or shoulder, at the ankle, knee or hip.
## What is gone weighs nothing, touches nothing and bears nothing. His balance is that of the weight that is left,
## over the limbs that still stand on the ground: nobody tells him to which side he falls.
## He is startled, looks, takes hold of the stump, tries once or twice to use what is not there, and then
## moves in the way that works best with what he has: `ways` in limbs.json, measured by training/limbs_train.gd.
##
##     var limbs := LimbSense.new(); mover.senses.append(limbs)
##     limbs.lose(mover, "leg_l", LimbSense.MIDDLE, Vector3(1.5, 0, 0))

enum { WHOLE, END, MIDDLE, ALL }        ## nothing gone; hand or foot; from the elbow or knee; from the shoulder or hip
const NAMES: Array[String] = ["leg_l", "leg_r", "arm_l", "arm_r"]
const SWAY := .12                      ## radians his trunk leans over the knee that bears. Set by eye: training takes it away, a stiff trunk costs less
const REEL := .75                       ## seconds he staggers with the blow that took an arm
const REEL_SPEED := .7                  ## m/s
const FOLD := .55                       ## radians he folds over what is left of the arm
const BUCKLE := .085                    ## how far his knees give, in body sizes
const LOW := 8.0                        ## seconds he stays down after he could not get up on one leg
const TRY := .8                         ## seconds for which he uses what is not there before he takes it back
const LEARNED := "res://addons/living_bodies/senses/limbs.json"
const B := preload("res://addons/living_bodies/living_body.gd")
const G := 9.81
const NOTHING := 1e-6
## The points of each limb from the trunk outwards, and what the end that is left weighs, by level. Segment weights
## after de Leva 1996 (hand .61 %, forearm 1.62, upper arm 2.71, foot 1.37, shank 4.33, thigh 14.16), of 83 kg
const CHAINS: Array = [[B.HIP_L, B.KNE_L, B.ANK_L, B.TOE_L], [B.HIP_R, B.KNE_R, B.ANK_R, B.TOE_R], [B.SHO_L, B.ELB_L, B.HAN_L], [B.SHO_R, B.ELB_R, B.HAN_R, B.TIP]]
const LEFT := [[0, 1.86, 3.26, 2.5], [0, .8, 1.85, 10.6]]
## Before anything is learned. Lengths are for a leg of LivingMover.LEG metres
const START := {
	stump = { pace = .75, time = .48, both = .22, width = .15, bend = .05, lift = .05, lean = .10, swing = .2, bow = .15, limp = .3, lurch = .06, tilt = .05, crouch = .3, reach = .75, quick = .2, care = .6, hurry = .35 },
	hop = { pace = .75, stand = .32, air = .14, bend = .06, lean = .10, wide = .55, pump = .5, bow = .1, reach = .42, thigh = .35, tuck = .9, crouch = .3, care = .7, wind = 14.0, late = .3 },
	knees = { pace = .45, time = .48, both = .25, width = .18, lift = .05, lean = .06, swing = .3, bow = .15, reach = .42, quick = .2, hurry = .3, care = .7, wide = .25, hike = .08, bend = .03 },
	crawl = { pace = .40, time = 1.3, both = .78, width = .15, lift = .045, lean = 0.0, bow = .3, lead = .8, press = 1.2, ahead = 0.0, middle = .5, sag = .02, dart = .7, early = .30 },
	drag = { pace = .28, time = 1.4, pull = .6, prop = .5, roll = .25, stroke = .36, twist = .12, sync = 0.0, bow = .3, kick = .5 },
	seat = { pace = .28, time = 1.3, lift = .035, lean = .15, reach = .16, twist = .30, bow = .1, wide = .10, rock = .14, back = -.4 },
}
const REST := { lean = .55, side = .6, belly = .6, tuck = .75, heels = .7, half = .7, crouch = .6, prop = .6, curl = .55, seat = .7, crawl = .7, drag = .6, knees = .6, hop = .75, stump = .7, walk = .7 }

var lost: Array[int] = [0, 0, 0, 0]     ## by NAMES: WHOLE, END, MIDDLE or ALL
var gait := ""                          ## how he moves now: walk, stump, hop, knees, crawl, drag or seat; "": as ever
var asked := -1                         ## the posture somebody wants of him, a LivingMover.Posture
var loose: Array[LooseLimb] = []        ## what came off
var knows: Array[bool] = [true, true, true, true]  ## he has understood that this limb is gone
var tries: Array[int] = [0, 0, 0, 0]    ## how often he tried to use what is not there
var load_ := PackedFloat32Array([0, 0, 0, 0, 1])   ## share of his weight on each limb, and on seat or belly
var hops := 0
var only := ""                          ## he may move in no other way than this, if he can: for training
var numbers := {}                       ## what he learned: { gait: { .. } }
var ways := {}                          ## what works best: { "0310": ["hop", ..] }, limbs in the order of NAMES

var _ago: Array[float] = [99.0, 99.0, 99.0, 99.0]  # seconds since it was lost
var _shock := 0.0                       # he does not yet do anything about it
var _reel := Vector3.ZERO                # where the blow drives him
var _fails := false                     # the first time he gets up on one leg he does not manage
var _low_for := 0.0                     # he trusts the one leg only after this
var _stun := 0.0                        # he does nothing else
var _grief := 0.0                       # after a fall he sits with it first
var _wind := 0.0                        # hops he still has in him
var _spent := false
var _bad := {}                          # how often a gait let him down
var _idle := 0.0
var _falls := 0
var _queue: Array[Array] = []           # getting up or down: [pose, seconds]
var _to_gait := ""
var _was := PackedVector3Array()
var _there := Vector3.ZERO              # where his weight is once this pose is reached
var _k := {}                            # this gait's numbers
var _n := Vector3.ZERO                  # where his hips should be by now
var _aim := Vector3.ZERO
var _off := Vector3.ZERO                # his weight, seen from his hips
var _phase := 0.0
var _fly := false
var _tilt := 0.0                        # hopping: how far to his left his weight is from where it should be
var _th := 0.0
var _sunk := 0.0
var _busy: Array[bool] = [false, false] # an arm that has to do something else than hold a stump
var _wanted := Vector3.ZERO             # what somebody wants of him, while he cannot
var _held := false
var _try := {}                          # { limb, t }
var _looks := Vector3.ZERO
var _seen_for: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _side := 1.0
var _hold_on := 0.0


## `learned`: { numbers, ways } as in LEARNED; empty: what is in that file
func _init(learned := {}) -> void:
	if learned.is_empty() and FileAccess.file_exists(LEARNED):
		var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEARNED)); if o is Dictionary: learned = o
	numbers = START.duplicate(true); ways = learned.get("ways", {})
	for g: String in learned.get("numbers", {}): numbers[g].merge(learned.numbers[g], true)


## Limb `what` (see NAMES) is gone from `level` on. `push`: metres a second, as LivingMover.push.
## `fresh`: it happens now; false: he has lived with it for a while and is put into the way he moves with it
func lose(man: LivingMover, what: String, level: int, push := Vector3.ZERO, fresh := true) -> void:
	var q := NAMES.find(what)
	if level <= lost[q] or man.dead: return
	if asked < 0: asked = man.posture
	var chain: Array = CHAINS[q]; var end := _end(q, level); var cut := man.body.points[chain[end]]
	if fresh:
		var from: Array[int] = []; for c in range(end, chain.size()): if man.body.heft[chain[c]] > .01: from.append(chain[c])
		var o := LooseLimb.new(man.body, from, push * .8, man._ground, man._wall); o.limb = q; o.level = level; loose.append(o)
	var bore := man._on[q] and man.state == LivingMover.State.ON
	lost[q] = level; _cut(man.body)
	if not fresh:
		_ago[q] = 99.0; knows[q] = true; tries[q] = 2; _wind = numbers.hop.wind; _settle(man, _pick(man)); return
	_ago[q] = 0.0; knows[q] = false; tries[q] = 0; _seen_for[q] = 0.0; _shock = .45; _stun = 2.6; _wind = numbers.hop.wind; _bad = {}; _spent = false
	if q < 2: _fails = has(1 - q)
	else: _reel = LivingMover._flat_(push).limit_length(1.0) * REEL_SPEED
	if push != Vector3.ZERO: man.push(cut, push)
	if man.state != LivingMover.State.ON: return
	if q < 2 and lost[1 - q] and man.posture == LivingMover.Posture.UPRIGHT: man._fall("nothing to stand on"); return
	if gait in ["", "walk"] and man.posture == LivingMover.Posture.UPRIGHT:
		# whatever stood on that leg now hangs on the other one
		if q < 2:
			# he goes on as he went: the same speed, the same foot in the same place
			var e := 1 - q; var off := _weight(man); gait = "hop"; _keep(man); man.at += off; _off = off; _fly = man._air[e] > .01; _th = 0.0; man._stand = e; man._long = maxf(man._long - man._t, .06) if man._stepping else .1; man._off[e] = man._foot[e]; man._low_v = 0.0
			if bore: _shock = 1.0
		else: gait = "walk"
	else: _stay(man)


## Which point of its chain a limb of this level ends at
static func _end(q: int, level: int) -> int: return 3 - level if q < 2 else mini(2, 3 - level)


## True when limb `q` has its hand or foot
func has(q: int) -> bool: return lost[q] == WHOLE


## Where the stump of limb `q` ends
func stump(man: LivingMover, q: int) -> Vector3: return man.body.points[CHAINS[q][_end(q, lost[q])]]


## The points that are gone hang on the stump without weight, links or contact
func _cut(b: LivingBody) -> void:
	b.heft = B.HEFT.duplicate(); b.gone = []; b._heft = PackedFloat32Array(B.HEFT); b._thick = PackedFloat32Array(B.THICK); var off := {}
	for q in 4:
		if not lost[q]: continue
		var c: Array = CHAINS[q]; var end := _end(q, lost[q])
		b.heft[c[end]] = LEFT[0 if q < 2 else 1][lost[q]]; b._heft[c[end]] = b.heft[c[end]]
		for n in range(end + 1, c.size()): b.heft[c[n]] = NOTHING; b._heft[c[n]] = NOTHING; b._thick[c[n]] = -1e3; off[c[n]] = true; b.gone.append(Vector3i(c[n], c[n - 1], c[n - 2] if n > 1 else [B.SHO_L, B.SHO_R, B.SHO_R, B.SHO_L][q]))
	var a := b._a; var z := b._b; var how := b._how; var long := b._long; var soft := b._soft
	b._a = PackedInt32Array(); b._b = PackedInt32Array(); b._how = PackedInt32Array(); b._long = PackedFloat32Array(); b._soft = PackedFloat32Array()
	for n in a.size(): if not off.has(a[n]) and not off.has(z[n]): b._a.append(a[n]); b._b.append(z[n]); b._how.append(how[n]); b._long.append(long[n]); b._soft.append(soft[n])
	_pin(b, b.points)


## Puts what is gone where the stump ends
func _pin(b: LivingBody, p: PackedVector3Array) -> void:
	for g in b.gone: p[g.x] = p[g.y] + (p[g.y] - p[g.z]).normalized() * .002


## On a real figure: the bones of what is gone shrink to nothing. Call it once after `lose`
func show_on(rig: LivingRig) -> void:
	for q in 4: if lost[q]: rig.skeleton.set_bone_pose_scale(rig.bones[(["foot", "shin", "thigh"] if q < 2 else ["hand", "forearm", "arm"])[lost[q] - 1] + ["_l", "_r"][q % 2]], Vector3.ONE * .001)


# ---------------------------------------------------------------- what he makes of it

func think(man: LivingMover, dt: float) -> void:
	for o in loose: o.tick(dt)
	if lost == [0, 0, 0, 0] or man.dead: return
	_shock = maxf(0.0, _shock - dt); _stun = maxf(0.0, _stun - dt); _grief = maxf(0.0, _grief - dt); _hold_on = maxf(0.0, _hold_on - dt); _low_for = maxf(0.0, _low_for - dt); man._leap = -1.0
	for q in 4: _ago[q] += dt; if lost[q]: _notice(man, q, dt)
	# somebody asked for another posture
	if man.state == LivingMover.State.RISE and man._way:
		asked = LivingMover.POSTURES.find(man._way[-1][0]); man._way = []; _spent = false; _wind = _k.get("wind", numbers.hop.wind); _bad = {}
		if not _queue: man.state = LivingMover.State.ON
	_idle = _idle + dt if man.want.length() < .05 else 0.0
	if not gait in ["hop"]: _wind = minf(numbers.hop.wind, _wind + dt * .5)
	if man.state != LivingMover.State.ON: return
	if gait == "": _stay(man)
	# it stops him in his tracks
	if gait == "walk" and _stun > 0.0: _wanted = man.want; _held = true; man.want = _reel if minf(_ago[2], _ago[3]) < REEL else man.want * (.12 + .88 * smoothstep(.7, 0.0, _stun))
	if _stun > 0.0 and gait in ["hop", "walk", "stump"] and _falls == 0: return
	var to := _pick(man)
	if to != gait and not _fly and not (gait == "hop" and _shock > 0.0): _go_to(man, to)


## He understands when he has looked at it for a moment, or has felt with the other hand, or it did not bear him
func _notice(man: LivingMover, q: int, dt: float) -> void:
	if knows[q] or _ago[q] < .5: return
	var at := stump(man, q)
	if man.wounds[2] < .8 and LivingSense.sees(man, at, 3.0, 1.25): _seen_for[q] += dt
	for e in 2: if has(2 + e) and man.body.points[B.HAN_L + e].distance_to(at) < .16: _seen_for[q] += dt * .7
	if _seen_for[q] > .35 or tries[q] >= 2: knows[q] = true


## Goes on the way he moved when it happened, with what is left
func _stay(man: LivingMover) -> void:
	var now: String = gait if gait and fits(man, gait) else ["walk", "seat", "crawl"][man.posture]
	if gait == "" and now == "crawl" and fits(man, now): _enter(man, now, true); return
	if gait == "" and now == "seat": _enter(man, now, true); return
	if gait == "" and now == "walk": gait = "walk" if fits(man, "walk") else ""; if gait: return
	if not fits(man, now): _go_to(man, _pick(man))


## A limb he can put his weight on
func _able(man: LivingMover, q: int, most: int) -> bool: return lost[q] <= most and man.wounds[4 + q if q < 2 else q - 2] < .5


## Can he move like that at all with what he has
func fits(man: LivingMover, way: String) -> bool:
	var knees := int(_able(man, 0, MIDDLE)) + int(_able(man, 1, MIDDLE)); var arms := int(_able(man, 2, END)) + int(_able(man, 3, END))
	match way:
		"walk": return has(0) and has(1)
		"stump": return lost[0] + lost[1] == END and _able(man, 0, END) and _able(man, 1, END)
		"hop": return has(0) != has(1) and _able(man, 0 if has(0) else 1, WHOLE)
		"knees": return knees == 2
		"crawl": return knees > 0 and knees + arms > 2 and arms > 0
		"drag": return arms > 0 or _able(man, 0, END) or _able(man, 1, END)
	return true


## What works best for what he was asked to do
func _pick(man: LivingMover) -> String:
	if _grief > 0.0: return "seat"
	if only and fits(man, only): return only
	if asked == LivingMover.Posture.SITTING: return "seat"
	var all := order(asked); var up := asked == LivingMover.Posture.UPRIGHT
	# with nowhere to go he sits rather than lies
	if up and _idle > 2.5 and not gait in ["walk", "stump", "hop", "knees"] and (_spent or _low_for > 0.0 or not has(0) and not has(1)): return "seat"
	for w in all:
		if w in ["hop", "stump"] and (_spent or _wind <= 0.0) or w == "hop" and _low_for > 0.0: continue
		if fits(man, w) and _bad.get(w, 0) < 2: return w
	return "drag" if fits(man, "drag") else "seat"


## His gaits for a posture, best first
func order(posture: int) -> Array:
	var key := "".join(lost.map(func(q: int) -> String: return str(q))); var other := key[1] + key[0] + key[3] + key[2]
	var low: Array = ways.get(key, ways.get(other, ["crawl", "knees", "seat", "drag"]))
	# the score likes his knees best, but who can crawl and wants to be low crawls. On his knees he walks without
	# arms to bear on, or to be as upright as he can without feet
	var arms := lost[2] <= END or lost[3] <= END
	if arms and not (posture == LivingMover.Posture.UPRIGHT and maxi(lost[0], lost[1]) <= END):
		low = low.filter(func(w: String) -> bool: return w in ["crawl", "drag"]) + ["knees", "seat"]
	# an arm and the leg across from it: what is left stands on one line and tips over, the more the smaller he is
	if arms and (mini(lost[0], lost[3]) >= MIDDLE or mini(lost[1], lost[2]) >= MIDDLE): low = ["drag"] + low.filter(func(w: String) -> bool: return w != "drag")
	return (["walk"] if has(0) and has(1) else [] as Array) + ["stump", "hop"] + low if posture == LivingMover.Posture.UPRIGHT else low


## In his own way, unless he has both legs under him
func leads(man: LivingMover) -> bool:
	return lost != [0, 0, 0, 0] and not (gait in ["walk", ""] and man.state in [LivingMover.State.ON, LivingMover.State.AIR])


func move(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	_busy = [false, false]
	match man.state:
		LivingMover.State.ON: _keep(man); call("_" + gait, man, dt)
		LivingMover.State.AIR: man._fall("no legs to land on")
		LivingMover.State.FALL: _tumble(man, dt, firm)
		LivingMover.State.LIE: _lie(man, dt, firm)
		LivingMover.State.RISE: _change(man, dt, firm)
	_pin(man.body, man._p)


## After he moved: arms, stump, eyes
func shape(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	if _held: _held = false; man.want = _wanted
	if lost == [0, 0, 0, 0]: return
	if gait == "walk" and man.state == LivingMover.State.ON: _busy = [false, false]; _lopsided(man, dt)
	_arms(man, dt, firm); _look(man, dt); _pin(man.body, man._p)
	for g in man.body.gone: firm[g.x] = 0.0


## The numbers of this gait, with what else hurts him
func _keep(man: LivingMover) -> void:
	_k = numbers[gait] if numbers.has(gait) else {}
	var hurt := 0.0
	for w in man.wounds: hurt = maxf(hurt, w)
	if gait in ["stump", "knees"]:
		var k: Dictionary = LivingMover.START.upright.duplicate(); k.merge(man.ability.upright.whole, true); k.merge(_k, true); k.limp = _k.get("limp", 0.0); k.drag = 0.0; k.tilt = _k.get("tilt", 0.0); k.sway = .15 * man.wounds[2]; k.hold = 0.0; k.pace *= 1.0 - .35 * hurt; man.k = k
	elif hurt > 0.0: _k = _k.duplicate(); _k.pace *= 1.0 - .35 * hurt


## Weight that is left, seen from the middle of his hips, along the ground
func _weight(man: LivingMover) -> Vector3:
	var o := Vector3.ZERO; var all := 0.0; var p := man._p; var h := man.body.heft
	for q in B.COUNT: o += p[q] * h[q]; all += h[q]
	return LivingMover._flat_(o / all - (p[B.HIP_L] + p[B.HIP_R]) * .5)


## The place on what bears him nearest to `p`. `room`: how far a sole, knee or hand reaches round its middle
static func inside(p: Vector3, on: PackedVector3Array, room := 0.0) -> Vector3:
	p.y = 0.0; var q := p
	if on.is_empty(): return p
	var flat := PackedVector2Array(); for a in on: flat.append(Vector2(a.x, a.z))
	var at := Vector2(p.x, p.z); var best := flat[0]
	if flat.size() > 2: flat = Geometry2D.convex_hull(flat)
	if not (flat.size() > 3 and Geometry2D.is_point_in_polygon(at, flat)):
		for n in flat.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(at, flat[n], flat[n + 1]); if c.distance_squared_to(at) < best.distance_squared_to(at): best = c
		q = Vector3(best.x, 0, best.y)
	return q + (p - q).limit_length(room)


## Share of the weight on each point, when he presses on `p`: as even as that allows
static func shares(p: Vector3, on: PackedVector3Array) -> PackedFloat32Array:
	var o := PackedFloat32Array(); o.resize(on.size()); o.fill(1.0 / maxf(on.size(), 1.0))
	if on.size() < 2: return o
	var pull := Vector2.ZERO
	for turn in 8:
		var all := 0.0; var m := Vector2.ZERO; var xx := 1e-4; var zz := 1e-4; var xz := 0.0
		for n in on.size(): o[n] = exp(clampf(pull.x * (on[n].x - p.x) + pull.y * (on[n].z - p.z), -12.0, 12.0)); all += o[n]
		for n in on.size(): o[n] /= all; m += Vector2(on[n].x - p.x, on[n].z - p.z) * o[n]
		for n in on.size(): var d := Vector2(on[n].x - p.x, on[n].z - p.z) - m; xx += d.x * d.x * o[n]; zz += d.y * d.y * o[n]; xz += d.x * d.y * o[n]
		var det := xx * zz - xz * xz; pull -= Vector2(zz * m.x - xz * m.y, xx * m.y - xz * m.x) / det * .7
		pull = pull.limit_length(120.0)
	return o


## His weight, `high` over the ground, falls away from the point he presses on. He presses where it takes him to `to`,
## as far as what stands on the ground reaches. Gives back how far his weight is outside of that
func _balance(man: LivingMover, dt: float, on: PackedVector3Array, room: float, to: Vector3, high: float, gain := 1.2) -> float:
	var w := sqrt(G / maxf(high, .15)); var c := LivingMover._flat_(man.at); var v := man._v
	var xi := c + man.go / w; var p := inside(xi + (xi - to - v / w - v / (gain * w)) * gain, on, room)
	if _shock > 0.0: p = inside(c, on, room * .4)
	var a := (c - p) * w * w; var wet: float = man.hold.call(p.x, p.z) if man.hold.is_valid() else 1.0
	if on.is_empty(): a = Vector3.ZERO
	a = a.limit_length(.85 * wet * G); man.go += a * dt; man.at += man.go * dt; man.at = man._keep_out(man.at)
	_press_at = p; man._tilt_with(a, dt) if gait == "hop" else null
	return (c - inside(c, on, room)).length()

var _press_at := Vector3.ZERO


## Where he wants to go, no faster than this gait allows. True while he moves or turns
func _wants(man: LivingMover, dt: float, back := false, quick := 1.2) -> bool:
	# somebody small keeps more in reserve than his shorter pendulum asks for: at his full speed he fell
	var aim := man.want.limit_length(_k.pace * minf(man._beat, man._size)); aim.y = 0.0
	if _stun > 0.0 or _grief > 0.0: aim = Vector3.ZERO
	aim = man._steer(aim); man._v = man._v.move_toward(aim, quick * dt)
	var turn := man.face if not is_nan(man.face) else atan2(aim.x, aim.z) if aim.length() > .05 else man.yaw
	if back and is_nan(man.face) and aim.length() > .05: turn += PI
	var by := wrapf(turn - man.yaw, -PI, PI); man.yaw += clampf(by, -quick * dt, quick * dt)
	return man._v.length() > .02 or absf(by) > .1


# ---------------------------------------------------------------- on his feet

## Arms are gone, legs are not: he walks as ever, but his weight has moved. His hips go to the lighter side
## and his trunk leans to the heavier one
func _lopsided(man: LivingMover, dt: float) -> void:
	var p := man._p; var l := man._left(); _pin(man.body, p); _off = _off.lerp(_weight(man), minf(1.0, dt * 4.0)); var by := _off.dot(l); var lean := by * 2.6
	var mid := (p[B.HIP_L] + p[B.HIP_R]) * .5; var ago := minf(_ago[2] if lost[2] else 99.0, _ago[3] if lost[3] else 99.0)
	# he folds over it for a moment
	var gives := smoothstep(.10, .55, ago) * (1.0 - smoothstep(1.5, 3.0, ago)); var hunch := FOLD * smoothstep(.25, .9, ago) * (1.0 - smoothstep(2.0, 3.2, ago)) - .06 * _try_with(2) - .06 * _try_with(3); var turn := Basis(man._facing(), -lean) * Basis(l, hunch)
	for q in [B.SHO_L, B.SHO_R, B.HEAD, B.ELB_L, B.ELB_R, B.HAN_L, B.HAN_R, B.TIP]: p[q] = mid + turn * (p[q] - mid)
	var slide := l * clampf(-by * 1.3, -.05, .05) + Vector3.DOWN * BUCKLE * man._size * gives
	for q in B.TIP: if q < B.KNE_L: p[q] += slide
	for e in 2: _knee(man, e, p[B.ANK_L + e], p[B.TOE_L + e] - p[B.ANK_L + e])
	man._p = p


## The foot stays where it is, the knee goes where it has to
func _knee(man: LivingMover, e: int, ank: Vector3, toe: Vector3) -> void:
	man._shin(e, ank, man._facing() + man._left() * (1.0 - 2.0 * e) * .12); man._p[B.TOE_L + e] = man._p[B.ANK_L + e] + toe


## One foot is gone: he walks on the stump, a hand's breadth shorter on that side
func _stump(man: LivingMover, dt: float) -> void:
	var e := 0 if lost[0] else 1; var hurt := man.wounds[4 + e]; var want := man.want
	if _stun > 0.0: man.want = Vector3.ZERO
	man.want = man.want.limit_length(man.k.pace * man._beat); man.wounds[4 + e] = 1.0; man._walk(dt); man._upright(dt); man.wounds[4 + e] = hurt; man.want = want
	if man.state == LivingMover.State.ON: _shorten(man, dt, e)


func _shorten(man: LivingMover, dt: float, e: int) -> void:
	var short := .045 * man._size; var stands := man._on[e] and (man._stand == e or not man._stepping); var both := man._on[0] and man._on[1]
	_sunk = lerpf(_sunk, short if stands and not both else short * .5 if both else 0.0, 1.0 - exp(-dt * 16.0)); var p := man._p; var toes := [p[B.TOE_L] - p[B.ANK_L], p[B.TOE_R] - p[B.ANK_R]]; var anks := [p[B.ANK_L], p[B.ANK_R]]
	var roll := (1.0 - 2.0 * e) * _sunk * .9; var mid := (p[B.HIP_L] + p[B.HIP_R]) * .5; var turn := Basis(man._facing(), roll)
	for q in B.COUNT: if q < B.KNE_L or q == B.TIP: p[q] = mid + turn * (p[q] - mid) + Vector3.DOWN * _sunk
	anks[e] = man._foot[e] + Vector3.UP * .06 * man._size
	man._p = p
	for n in 2: _knee(man, n, anks[n], toes[n])
	_loads(PackedVector3Array([man._foot[0], man._foot[1]]), [0, 1], [man._on[0] and (both or man._stand == 0), man._on[1] and (both or man._stand == 1)], man.at)


func _loads(on: PackedVector3Array, which: Array, bears: Array, p: Vector3, rest := 0.0) -> void:
	var some := PackedVector3Array(); var who := []; load_.fill(0.0); load_[4] = rest
	for n in which.size(): if bears[n]: some.append(on[n]); who.append(which[n])
	var s := shares(p, some); for n in who.size(): load_[who[n]] = s[n] * (1.0 - rest)


## One leg is all he has: he stands on it with his arms out, and hops
func _hop(man: LivingMover, dt: float) -> void:
	var e := 0 if has(0) else 1; var o := 1 - e; var f := man._facing(); var l := man._left(); var size := man._size; var tall := man._leg[0] + man._leg[1]; var high: float = (tall * (1.0 - _k.bend) + man._sole) * 1.12
	var w := sqrt(G / high); man._stand = e; man._stepping = false; var moves := _wants(man, dt, false, 1.6); man._on = [not _fly and e == 0, not _fly and e == 1, false, false]; man._air[o] = 0.0; _th += dt
	var stand: float = _k.stand * man._beat * (1.0 + .16 * _odd(hops)); var foot := LivingMover._flat_(man._foot[e]); var lame := _try_with(o); var y := man._foot[e].y - man._air[e]
	if not _fly:
		man._air[e] = 0.0; man._foot[e].y = man._y(man._foot[e]); var on := PackedVector3Array([foot + f * .07 * size, foot - f * .04 * size]); var to := foot + f * .02 * size
		if lame > 0.0: to -= l * (1.0 - 2.0 * e) * .10 * size * lame
		if moves: to = LivingMover._flat_(man.at) + (man._v - man.go) * .1
		var v := man._v; if not moves: man._v = Vector3.ZERO
		_balance(man, dt, on, .035 * size, to, high, 1.6); man._v = v
		var xi := LivingMover._flat_(man.at + man.go / w); var out := (xi - inside(xi, on, .045 * size)).length(); man._danger = move_toward(man._danger, clampf(out / .10 + .15 if not moves else ((man.go - man._v).length() - .35) * 1.2, 0.0, 1.0), dt * 6.0); _tilt = lerpf(_tilt, clampf((xi - foot).dot(l) * 8.0, -1.0, 1.0), minf(1.0, dt * 8.0))
		man._crouch = move_toward(man._crouch, (_k.crouch * .5 if moves or out > .0 else 0.0) * .4, dt * 1.2)
		if _shock <= 0.0 and (moves and _th > stand or out > .012 and _th > .16): _leave(man, e, out > .05)
	else:
		var left := maxf(man._long - _th, 0.0); man.at += man.go * dt; man.at = man._keep_out(man.at); var c := LivingMover._flat_(man.at + man.go * left); var want := man._v if moves else Vector3.ZERO
		want *= 1.0 + .18 * _odd(hops + 7); want += l * .05 * _odd(hops + 3)
		var x0 := (want - man.go * cosh(w * stand)) / (w * sinh(w * stand)); var far: float = _k.reach * tall
		if not moves: x0 = -man.go / w
		var to := c - x0.limit_length(far); to.y = man._y(to)
		if _shock <= 0.0: man._to[e] = man._foothold(to, f) if moves else to
		var s := clampf(_th / maxf(man._long, .05), 0.0, 1.0); var a := man._off[e]; var b := man._to[e]; var p := a.lerp(b, smoothstep(0.0, 1.0, s)); man._air[e] = sin(PI * s) * (.05 * size + man._clear)
		p.y = maxf(lerpf(a.y, b.y, s) + man._air[e], man._y(p)); man._foot[e] = p; man._air[e] = p.y - man._y(p)
		if s >= 1.0: _fly = false; _th = 0.0; man._foot[e] = man._to[e]; man._foot[e].y = man._y(man._foot[e]); man._air[e] = 0.0; man._low_v = -.5 * G * man._long
	foot = LivingMover._flat_(man._foot[e]); var away := (LivingMover._flat_(man.at) - foot).length()
	if not _fly and away > (.42 if _shock <= 0.0 and minf(_ago[0], _ago[1]) > 1.5 else .30) * tall or absf(man._pitch) > 1.1 or absf(man._roll) > 1.0: _wind = 0.0; man._fall("one leg could not catch him"); return
	# what holds him up is a spring, and in the air nothing does
	man._floor = lerpf(man._floor, y if not _fly else man._to[e].y, 1.0 - exp(-dt * 10.0)); var best: float = tall * (1.0 - _k.bend) + man._sole - man._crouch * size
	if _fly: man._low_v -= G * dt; man._low += man._low_v * dt
	else:
		var firm := 260.0; var lift := 0.0
		if moves and _th > stand * .35: lift = .10 * size
		man._low_v += ((best + lift - man._low) * firm - man._low_v * 2.0 * sqrt(firm) * .55) * dt; man._low += man._low_v * dt
	man._low = clampf(man._low, best * .6, sqrt(maxf(pow(tall * .998, 2) - minf(away, tall * .8) * minf(away, tall * .8), .05)) + man._sole + (man._air[e] if _fly else 0.0)); man.at.y = man._floor; man._foot[o] = man.at; man._foot[o].y = man._y(man.at)
	_hop_pose(man, dt, e); load_.fill(0.0); load_[e] = 0.0 if _fly else 1.0


## No two hops are alike: -1 to 1, the same for the same hop
static func _odd(n: int) -> float: return sin(n * 2.4 + sin(n * 1.3) * 2.0)


## He pushes off
func _leave(man: LivingMover, e: int, hasty: bool) -> void:
	_fly = true; _th = 0.0; hops += 1; _wind -= 1.0; man.log_.steps += 1; man._off[e] = man._foot[e]; man._to[e] = man._foot[e]; man._clear = 0.0
	var ahead := man._v.normalized() * .35 * man._size
	for s in 4: man._clear = maxf(man._clear, man._sees(man._foot[e] + ahead * (s + 1) / 4.0) - man._foot[e].y)
	man._long = _k.air * man._beat * (1.0 + .20 * _odd(hops)) * (.9 if hasty else 1.0) + maxf(man._clear, 0.0) * .7; man._low_v = .5 * G * man._long
	if _wind <= 0.0: _spent = true
	if man._clear > .24 * man._size and _k.care > .2: _spent = true; _wind = 0.0


func _hop_pose(man: LivingMover, dt: float, e: int) -> void:
	var f := man._facing(); var l := man._left(); var side := 1.0 - 2.0 * e; var o := 1 - e; var s := clampf(_th / maxf(man._long if _fly else _k.stand, .05), 0.0, 1.0); var beat := sin(s * PI) * (1.0 if _fly else -1.0) if man._v.length() > .05 else 0.0
	var pitch: float = _k.lean + man._pitch * .6 + man._crouch * .9; var hips := man.at - _off; hips.y = man._floor + man._low
	var pel := Basis(Vector3.UP, man.yaw) * Basis(Vector3.BACK, side * .05 - man._roll * .3) * Basis(Vector3.RIGHT, pitch * .4); var rib := Basis(Vector3.UP, man.yaw) * Basis(Vector3.BACK, -side * .03 - man._roll + _tilt * .16) * Basis(Vector3.RIGHT, pitch + .05 * _odd(hops))
	man._trunk(hips, pel, rib, Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, _k.bow + pitch * .4))
	var tip := (.55 * (1.0 - s) + .1) if _fly else .75 * smoothstep(.75, 1.0, s) if man._v.length() > .05 else 0.0; var ank := man._foot[e] + Vector3.UP * (man._sole + sin(tip) * .10 * man._size)
	man._shin(e, ank, f + l * side * .1); man._toe(e, f * cos(tip) + Vector3.DOWN * sin(tip), -.06 + .06 * tip)
	_idle_leg(man, o, _k.thigh + beat * .22 + .35 * _try_with(o), _k.tuck * (1.0 - .8 * _try_with(o)))
	# each arm for itself: up on the side he leans away from, and an only arm does the work of two
	for a in 2:
		var hand := 1.0 - 2.0 * a; var alone := 1.0 if not has(3 - a) else 0.0; var wide: float = _k.wide * (.65 + .35 * absf(beat)) * (1.0 + .5 * alone) - _tilt * hand * .5 + .14 * _odd(hops + 11 * a) + man._danger * .8 * (1.0 + .25 * sin(man._clock * 9.0 + a * 2.0))
		man._free_arm(a, rib, _k.pump * (beat * (.9 if a == o else .55) + .10 * sin(man._clock * 3.1 + a * 1.7)) + .20 + .1 * _odd(hops + 5 * a), clampf(wide, .08, 1.7), .55 + .25 * absf(beat) + .1 * _odd(hops + 2 + a))
	man._tip(); _pin(man.body, man._p); _off = _off.lerp(_weight(man), minf(1.0, dt * 8.0))


## What is left of a leg that stands on nothing: `a` forward, `fold` in the knee
func _idle_leg(man: LivingMover, e: int, a: float, fold: float) -> void:
	var f := man._facing(); var side := man._left() * (1.0 - 2.0 * e); var hip := man._p[B.HIP_L + e]; var d := (Vector3.DOWN * cos(a) + f * sin(a) + side * .06).normalized(); var kn := hip + d * man._leg[0]; var s := (Vector3.DOWN * cos(a - fold) + f * sin(a - fold)).normalized()
	man._p[B.KNE_L + e] = kn; man._p[B.ANK_L + e] = kn + s * man._leg[1]; man._toe(e, (f + Vector3.DOWN * .6).normalized(), 0.0)


# ---------------------------------------------------------------- on his knees

## Both feet are gone: he walks on his knees, his trunk upright. The same balance as walking, on half the leg
func _knees(man: LivingMover, dt: float) -> void:
	var leg := man._leg.duplicate(); var low := man._low; var want := man.want; var f := man._facing(); var l := man._left(); var size := man._size
	man.want = Vector3.ZERO if _stun > 0.0 else man.want.limit_length(man.k.pace * man._beat); man._leg = [leg[0] * .76, leg[0] * .76]; man._low = man._tall(); man._walk(dt); man._leg = leg; man.want = want; man._low = low
	if man.state != LivingMover.State.ON: return
	man._running = false; var s := clampf(man._t / maxf(man._long, .05), 0.0, 1.0) if man._stepping else 0.0; var w := man._stand; var side := 1.0 - 2.0 * w; var beat := sin(s * PI) * float(man._stepping)
	man._floor = lerpf(man._floor, minf(man._foot[0].y - man._air[0], man._foot[1].y - man._air[1]), 1.0 - exp(-dt * 9.0)); man.at.y = man._floor
	var best := INF
	for e in 2:
		if man._stepping and e != w and man._air[e] > .0: continue
		var away := LivingMover._flat_(man._foot[e] - man.at + _off - l * (1.0 - 2.0 * e) * man._hip).length(); best = minf(best, man._foot[e].y - man._air[e] + .07 * size + sqrt(maxf(pow(leg[0] * .995, 2) - away * away, .02)))
	var to: float = minf(best, man._floor + .07 * size + leg[0] * (1.0 - _k.bend)) - man._floor; man._low_v += ((to - low) * 300.0 - man._low_v * 31.0) * dt; man._low = low + man._low_v * dt
	_knees_pose(man, dt, beat, side)
	_loads(PackedVector3Array([man._foot[0], man._foot[1]]), [0, 1], [man._on[0], man._on[1]], man.at)


func _knees_pose(man: LivingMover, dt: float, beat := 0.0, side := 1.0) -> void:
	var f := man._facing(); var l := man._left(); var size := man._size; var turn := clampf((man._foot[0] - man._foot[1]).dot(f) / size, -.5, .5) * .5
	var hips := man.at - _off; hips.y = man._floor + man._low; var pitch: float = _k.get("lean", .06) + man._pitch; var hike: float = _k.get("hike", .08) * beat * side
	# over the knee that bears him, more so without arms to swing
	var sway: float = SWAY * beat * side * (1.0 + .3 * (lost[2] + lost[3] if lost[2] and lost[3] else 0)); pitch += .05 * beat
	var pel := Basis(Vector3.UP, man.yaw - turn) * Basis(Vector3.BACK, hike) * Basis(Vector3.RIGHT, pitch * .4); var rib := Basis(Vector3.UP, man.yaw + turn * .8) * Basis(Vector3.BACK, -sway - man._roll) * Basis(Vector3.RIGHT, pitch + man._danger * .1)
	hips -= l * hike * -.25 * size
	man._trunk(hips, pel, rib, Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, _k.get("bow", .1) + pitch * .4))
	for e in 2: _kneels(man, e, man._foot[e] + Vector3.UP * .07 * size)
	for e in 2: var step := clampf((man._foot[1 - e] - man._foot[e]).dot(f) / size, -.6, .6) * float(man._stepping); man._free_arm(e, rib, step * _k.get("swing", .3) * 2.0 + .1, _k.get("wide", .2) + man._danger * .9, .5)
	man._tip(); _pin(man.body, man._p); _off = _off.lerp(_weight(man), minf(1.0, dt * 8.0))


## A knee on the ground at `at`, the shin behind it. Without a foot the stump is kept off the ground
func _kneels(man: LivingMover, e: int, at: Vector3, out := .02) -> void:
	var f := man._facing(); var l := man._left() * (1.0 - 2.0 * e); var hip := man._p[B.HIP_L + e]; var kn := hip + (at - hip).normalized() * man._leg[0]; man._p[B.KNE_L + e] = kn
	var a := kn - f * man._leg[1] * .96 + l * out; a.y = man._y(a) + (.06 if has(e) else .13) * man._size + maxf(at.y - man._y(at) - .07 * man._size, 0.0) * .7; man._p[B.ANK_L + e] = kn + (a - kn).normalized() * man._leg[1]; man._toe(e, (-f + Vector3.DOWN * .35).normalized(), 0.0)


# ---------------------------------------------------------------- on all that is left of four

## Which limbs he crawls on, in the order in which he moves them
func _bearing(man: LivingMover) -> Array[int]:
	var o: Array[int] = []
	for q: int in [0, 2, 1, 3]: if _able(man, q, MIDDLE if q < 2 else END): o.append(q)
	return o


func _crawl_home(man: LivingMover, q: int, few: int) -> Vector3:
	var side := 1.0 - 2.0 * (q % 2); var f := man._facing(); var l := man._left(); var w: float = _k.width * man._size; var alone := not _able(man, q ^ 1, MIDDLE if q < 2 else END)
	if alone: w *= _k.middle
	return LivingMover._flat_(_n) + l * side * w * (.8 if q < 2 else 1.05) + f * (-.02 * man._size if q < 2 else man._back * .95 + _k.ahead * man._size)


func _crawl(man: LivingMover, dt: float) -> void:
	var limbs := _bearing(man); var few := limbs.size(); var moves := _wants(man, dt); var long: float = _k.time * man._beat; var size := man._size; var f := man._facing(); var l := man._left()
	if moves: _phase = fposmod(_phase + dt / long, 1.0)
	elif _phase > 0.0: _phase = 0.0 if _phase + dt / long >= 1.0 else _phase + dt / long
	_n += man._v * dt; var wide_: float = minf(1.0 - _k.both, .92 / few); var on := PackedVector3Array(); var after := PackedVector3Array(); var soon := PackedVector3Array(); var bears := []; var where := PackedVector3Array()
	man._on = [false, false, false, false]
	for q in 4:
		var foot := q < 2; var e := q % 2
		if q not in limbs: man._air[q] = 0.0; var h := man.at; h.y = man._y(h); if foot: man._foot[e] = h
		else: man._hand[e] = h
	for i in few:
		var q := limbs[i]; var e := q % 2; var foot := q < 2; var home := _crawl_home(man, q, few); var span: float = wide_ * (_k.dart if not _able(man, q ^ 1, END if q > 1 else MIDDLE) else 1.0); var start: float = [0.0, .5, .5, 0.0][q] if few == 4 else (i + 1.0) / few - span; var s := fposmod(_phase - start, 1.0) / span; var a := man._foot[e] if foot else man._hand[e]; var from := man._off[e] if foot else man._hoff[e]
		if s < 1.0 and (moves or _phase > 0.0):
			if man._air[q] <= 0.0 and s < .5: from = a; if foot: man._off[e] = a
			else: man._hoff[e] = a
			var to := home + (man._v * long * (1.0 - span) * .5).limit_length(.26 * size); to = man._foothold(to, f) if not foot else to; to.y = man._y(to); var t := smoothstep(0.0, 1.0, s); var need := 0.0
			for c in range(1, 5): need = maxf(need, man._y(from.lerp(to, c / 5.0)) - lerpf(from.y, to.y, c / 5.0))
			after.append(LivingMover._flat_(to)); soon.append(LivingMover._flat_(to)); a = from.lerp(to, t); man._air[q] = maxf((_k.lift * size + need) * sin(PI * s), .0005); a.y = maxf(lerpf(from.y, to.y, t) + man._air[q], man._y(a))
		else:
			man._air[q] = 0.0; man._on[q] = true; a.y = man._y(a); on.append(LivingMover._flat_(a))
			# the one that goes next is no longer counted on
			if fposmod(start - _phase, 1.0) > _k.early or not moves: after.append(LivingMover._flat_(a))
		if foot: man._foot[e] = a
		else: man._hand[e] = a
		where.append(LivingMover._flat_(a)); bears.append(man._on[q])
	var to := LivingMover._flat_(_n) + _off; to = to.lerp(inside(inside(to, after), on), _k.lead)
	for q in [2, 3]: var t := _try_with(q); if t > 0.0: to = to.lerp(_crawl_home(man, q, few), .28 * t)
	_aim = _aim.lerp(to, minf(1.0, dt * 14.0)); var high := man._leg[0] + .10 * size; var out := _balance(man, dt, on, .05 * size, _aim, high, _k.press); man._danger = move_toward(man._danger, clampf(out / (.08 * size), 0.0, 1.0), dt * 6.0)
	_n = _n.lerp(LivingMover._flat_(man.at) - _off, minf(1.0, dt * 1.5)); man.at.y = man._y(man.at)
	# a limb that is on its way down will still catch him
	soon.append_array(on); var lost_ := (LivingMover._flat_(man.at) - inside(man.at, soon, .05 * size)).length()
	if lost_ > .09 * size and _shock <= 0.0 or out > .26 * size: _bad[gait] = _bad.get(gait, 0) + 1; man._fall("nothing on that side"); return
	_crawl_pose(man, dt); _loads(where, limbs, bears, _press_at)


## The point of his body that limb `q` stands on in this gait
func touches(q: int) -> int:
	if q > 1: return B.HAN_L + q - 2 if has(q) or gait == "drag" else B.ELB_L + q - 2
	return B.KNE_L + q if gait in ["crawl", "knees"] or gait == "drag" and not has(q) or lost[q] >= MIDDLE else B.ANK_L + q


## Hips over the knees, shoulders over the hands, or over the elbow where a hand is gone
func _crawl_pose(man: LivingMover, dt: float) -> void:
	var f := man._facing(); var l := man._left(); var size := man._size; var ky := 0.0; var n := 0; var arms: Array[bool] = [_able(man, 2, END), _able(man, 3, END)]
	for e in 2: if _able(man, e, MIDDLE): ky += man._foot[e].y - man._air[e]; n += 1
	ky /= maxi(n, 1); var need: Array[float] = [-1.0, -1.0]; var least := INF; var most := -INF
	for e in 2:
		if arms[e]: need[e] = man._hand[e].y - man._air[2 + e] + ((man._arm[0] + man._arm[1]) * .93 + .05 if has(2 + e) else man._arm[0] * .96 + .05); least = minf(least, need[e]); most = maxf(most, need[e])
	var sho: float = lerpf(least, most, .12) - _k.sag * size + _k.lean * .3 * size; var dip := 0.0
	for e in 2: dip = maxf(dip, _try_with(2 + e))
	sho -= dip * .06 * size; man._low = lerpf(man._low, ky - man.at.y + man._leg[0] * .955 + .06 * size, minf(1.0, dt * 9.0)); var hips := man.at - _off; hips.y = man.at.y + man._low; man._floor = man.at.y
	_sunk = lerpf(_sunk, sho, minf(1.0, dt * 9.0)) if _sunk > .05 + man.at.y - .5 and absf(_sunk - sho) < .4 else sho
	var roll := clampf((need[0] - need[1]) * .55 / man._sho, -.26, .26) if arms[0] and arms[1] else (.10 if arms[1] else -.10); for e in 2: roll -= _try_with(2 + e) * .16 * (1.0 - 2.0 * e)
	_side = lerpf(_side, roll, minf(1.0, dt * 7.0)); var steep := asin(clampf((_sunk - hips.y) / man._back, -.8, .8)); var twist := sin(_phase * TAU) * .07 * minf(1.0, man._v.length() * 4.0); var pitch := PI * .5 - steep
	var rib := Basis(Vector3.UP, man.yaw - twist) * Basis(Vector3.BACK, _side - man._roll) * Basis(Vector3.RIGHT, pitch); var pel := Basis(Vector3.UP, man.yaw + twist) * Basis(Vector3.RIGHT, pitch)
	man._trunk(hips, pel, rib, Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, .75 + _k.bow))
	for e in 2:
		var side := l * (1.0 - 2.0 * e)
		if _able(man, e, MIDDLE): _kneels(man, e, man._foot[e] + Vector3.UP * .07 * size)
		else: _trail(man, e)
		if arms[e] and has(2 + e): man._reach_(e, man._hand[e] + Vector3.UP * .05 * size, -f * .8 + side * .6); man._flat[e] = 1.0 - clampf(man._air[2 + e] / .04, 0.0, 1.0); _busy[e] = true
		elif arms[e]: _on_elbow(man, e, man._hand[e] + Vector3.UP * .05 * size)
		else: _hang(man, e, _try_with(2 + e))
	man._tip(); _pin(man.body, man._p); _off = _off.lerp(_weight(man), minf(1.0, dt * 8.0))


## He leans on the elbow, the forearm along the ground
func _on_elbow(man: LivingMover, e: int, at: Vector3, inward := .5) -> void:
	var f := man._facing(); var side := man._left() * (1.0 - 2.0 * e); var sho := man._p[B.SHO_L + e]; var elb := sho + (at - sho).normalized() * man._arm[0]; man._p[B.ELB_L + e] = elb
	var h := elb + (f - side * inward).normalized() * man._arm[1]; h.y = man._y(h) + (.045 if has(2 + e) else .09) * man._size + maxf(elb.y - man._y(elb) - .06, 0.0) * .5; man._p[B.HAN_L + e] = elb + (h - elb).normalized() * man._arm[1]; man._flat[e] = 1.0 if has(2 + e) else 0.0; _busy[e] = true


## An arm that bears nothing hangs, or what is left of it is held to his side. `much`: he reaches with it all the same
func _hang(man: LivingMover, e: int, much := 0.0) -> void:
	var f := man._facing(); var side := man._left() * (1.0 - 2.0 * e); var rib := B._torso(man._p, false); var sho := man._p[B.SHO_L + e]; var in_ := (-rib.y * .75 + rib.z * .45 + side * .12).normalized()
	var d := in_.lerp((Vector3.DOWN + f * .35).normalized(), much).normalized(); man._p[B.ELB_L + e] = sho + d * man._arm[0]; man._p[B.HAN_L + e] = man._p[B.ELB_L + e] + (d * .3 + rib.z * .7 - side * .35).lerp(d, much).normalized() * man._arm[1]; man._flat[e] = 0.0


## A leg that does not work is pulled along
func _trail(man: LivingMover, e: int) -> void:
	var f := man._facing(); var side := man._left() * (1.0 - 2.0 * e); var long := (man._leg[0] + man._leg[1]) * .93; var a := LivingMover._flat_(man._p[B.HIP_L + e]) - f * long * .9 + side * .05; a.y = man._y(a) + .07 * man._size
	man._shin(e, a, Vector3.DOWN + side * .8); man._toe(e, (-f + side * .4).normalized(), 0.0); man._p[B.KNE_L + e].y = maxf(man._p[B.KNE_L + e].y, man._y(man._p[B.KNE_L + e]) + .07 * man._size)


# ---------------------------------------------------------------- on his belly

## Forearms pull and a leg pushes, his belly stays down: elbow by elbow, rolled to the arm that does the work
func _drag(man: LivingMover, dt: float) -> void:
	var moves := _wants(man, dt); var long: float = _k.time * man._beat; var size := man._size; var f := man._facing(); var l := man._left()
	if moves: _phase = fposmod(_phase + dt / long, 1.0)
	elif _phase > 0.0: _phase = 0.0 if _phase + dt / long >= 1.0 else _phase + dt / long
	var able: Array[bool] = [_able(man, 0, MIDDLE), _able(man, 1, MIDDLE), _able(man, 2, END), _able(man, 3, END)]; var two := able[2] and able[3]; var strength := 0.0; var drive := 0.0; var mean := 0.0
	var starts: Array[float] = [.5, 0.0, 0.0, .5]
	if not two: starts = [_k.sync, _k.sync, 0.0, 0.0]
	if able[0] and able[1] and not (able[2] or able[3]): starts = [0.0, .5, 0.0, 0.0]
	for q in 4:
		if not able[q]: continue
		var power: float = ([.45, .30, .18, 0.0] if q < 2 else [.55, .45, 0.0, 0.0])[lost[q]]; strength += power; var s: float = fposmod(_phase - starts[q], 1.0) / _k.pull; drive += power * (sin(clampf(s, 0.0, 1.0) * PI) if s < 1.0 else 0.0); mean += power * _k.pull * .637
	# his arms and legs against the weight that rubs on the ground
	var go: float = minf(1.0, strength / .8) * clampf(drive / maxf(mean, .01), 0.0, 2.4) if moves else 0.0; man.go = man.go.move_toward(Vector3.ZERO, dt * 5.0) if man._shaken > 0.0 else Vector3.ZERO
	_th = lerpf(_th, go, minf(1.0, dt * 9.0)); _n += (man._v * _th + man.go) * dt; _n = man._keep_out(_n); _n.y = man._y(_n); man.at = _n; man._danger = move_toward(man._danger, 0.0, dt)
	_drag_pose(man, dt, able, starts, moves); load_.fill(0.0); var arms := 0.0
	for q in [2, 3]: if man._on[q]: load_[q] = .16 + .12 * _k.prop; arms += load_[q]
	for q in 2: if man._on[q]: load_[q] = .05; arms += .05
	load_[4] = 1.0 - arms


func _drag_pose(man: LivingMover, _dt: float, able: Array[bool], starts: Array[float], moves: bool) -> void:
	var f := man._facing(); var l := man._left(); var size := man._size; var arms := int(able[2]) + int(able[3]); var one := (1.0 if able[2] else -1.0) if arms == 1 else 0.0; var wave := sin(_phase * TAU) if moves or _phase > 0.0 else 0.0
	# rolled a little onto the arm that pulls: that hip and shoulder are down
	var roll: float = one * _k.roll + (wave * .10 if arms == 2 else 0.0); var low := .125 * size + absf(sin(roll)) * man._hip * .9; var top: float = .13 * size + _k.prop * man._arm[0] * .75 + absf(sin(roll)) * man._sho * .6; if arms == 0: top = .14 * size
	var hips := _n + Vector3.UP * low; var ahead := _n + f * man._back; var steep := asin(clampf((man._y(ahead) + top - hips.y) / man._back, -.5, .8)); var twist: float = _k.twist * wave * (1.0 if arms == 2 else -one)
	var lie := Basis(Vector3.UP, man.yaw + twist) * Basis(Vector3.RIGHT, PI * .5 - steep) * Basis(Vector3.UP, -roll); man._trunk(hips, Basis(Vector3.UP, man.yaw - twist) * Basis(Vector3.RIGHT, PI * .5 - steep * .4) * Basis(Vector3.UP, -roll * .8), lie, Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, .7 + _k.bow))
	man._on = [false, false, false, false]
	for e in 2:
		var side := l * (1.0 - 2.0 * e); var sho := man._p[B.SHO_L + e]; var s := fposmod(_phase - starts[2 + e], 1.0); var pull: float = _k.pull
		if able[2 + e]:
			var under := LivingMover._flat_(sho) + side * .02 * size; var front: Vector3 = under + f * _k.stroke * size; var a := man._hand[e]
			if not moves and _phase <= 0.0:
				if LivingMover._flat_(a - under).length() > (_k.stroke + .06) * size: a = under + f * .22 * size
				man._air[2 + e] = 0.0; man._on[2 + e] = true
			elif s < pull and man._air[2 + e] <= 0.002: man._on[2 + e] = true; man._air[2 + e] = 0.0
			else:
				var t := clampf((s - pull) / (1.0 - pull), 0.0, 1.0) if s >= pull else 1.0
				if man._air[2 + e] <= 0.002: man._hoff[e] = a
				a = man._hoff[e].lerp(front, smoothstep(0.0, 1.0, t)); man._air[2 + e] = maxf(sin(t * PI) * .07 * size, .003) if s >= pull else 0.0
			a.y = man._y(a) + man._air[2 + e]; man._hand[e] = a; man._reach_(e, a + Vector3.UP * .045 * size, side * 1.2 - f * .5 + Vector3.DOWN * .6); var elb := man._p[B.ELB_L + e]; elb.y = maxf(elb.y, man._y(elb) + .055 * size); man._p[B.ELB_L + e] = elb; man._flat[e] = float(has(2 + e)); _busy[e] = true
		else: _hang(man, e)
	for e in 2:
		var side := l * (1.0 - 2.0 * e); var hip := man._p[B.HIP_L + e]; var s := fposmod(_phase - starts[e], 1.0); var pull: float = _k.pull; var much: float = _k.kick * float(able[e] and moves)
		# drawn up beside him, then he pushes himself away from it
		var up := (1.0 - smoothstep(0.0, 1.0, s / pull) if s < pull else smoothstep(0.0, 1.0, (s - pull) / (1.0 - pull))) * much; var a := lerpf(.12, 1.25, up); var kn := hip + (-f * cos(a) + side * sin(a)).normalized() * man._leg[0]; kn.y = man._y(kn) + .075 * size; man._p[B.KNE_L + e] = kn
		var back := (-f * cos(a * .15) - side * sin(a) * .45).normalized(); var ank := kn + back * man._leg[1]; ank.y = man._y(ank) + (.06 if has(e) else .10) * size; man._p[B.ANK_L + e] = kn + (ank - kn).normalized() * man._leg[1]; man._toe(e, (-f + side * .5 * up).normalized(), 0.0)
		man._on[e] = able[e] and moves and s < pull and much > .1; man._foot[e] = man._p[B.ANK_L + e] if has(e) else kn; man._air[e] = 0.0
	man._tip(); _pin(man.body, man._p); _off = _off.lerp(_weight(man), .15)


# ---------------------------------------------------------------- on his seat

## Sitting he lifts himself on his hands and swings between them; with a leg to push he goes backwards; without
## hands he goes on one half of his seat after the other
func _seat(man: LivingMover, dt: float) -> void:
	var feet: Array[bool] = [_able(man, 0, END), _able(man, 1, END)]; var hands: Array[bool] = [_able(man, 2, WHOLE), _able(man, 3, WHOLE)]; var push := feet[0] or feet[1]; var held := hands[0] or hands[1]
	var moves := _wants(man, dt, push and held); var long: float = _k.time * man._beat; var f := man._facing(); var l := man._left(); var size := man._size; var ahead := signf(man._v.dot(f)) if man._v.length() > .02 else 1.0
	if moves: _phase = fposmod(_phase + dt / long, 1.0)
	elif _phase > 0.0: _phase = 0.0 if _phase + dt / long >= 1.0 else _phase + dt / long
	var up := 0.0; var twist := 0.0; var roll := 0.0; var speed := 0.0
	if held:
		# hands go first (.0 to .35), then he lifts and swings after them (.4 to .9)
		var s := clampf((_phase - .40) / .50, 0.0, 1.0); up = sin(s * PI); speed = up / (.50 * .637) if _phase > .4 and _phase < .9 else 0.0
	else: twist = _k.twist * sin(_phase * TAU); roll = _k.rock * cos(_phase * TAU) * float(moves); speed = absf(cos(_phase * TAU)) / .637 * .7
	man.go = man.go.move_toward(Vector3.ZERO, dt * 5.0) if man._shaken > 0.0 else Vector3.ZERO; _n += (man._v * speed + man.go) * dt; _n = man._keep_out(_n); _n.y = man._y(_n); man.at = _n; man._danger = move_toward(man._danger, 0.0, dt * 2.0); man._on = [false, false, false, false]
	_seat_pose(man, dt, up, twist, roll, feet, hands, ahead, moves)
	load_.fill(0.0); var n := 0
	for q in 4: if man._on[q]: n += 1
	for q in 4: if man._on[q]: load_[q] = lerpf(.06, .95 / n, up)
	load_[4] = 1.0 - load_[0] - load_[1] - load_[2] - load_[3]


func _seat_pose(man: LivingMover, dt: float, up: float, twist: float, roll: float, feet: Array[bool], hands: Array[bool], ahead := 1.0, moves := false, lean := NAN) -> void:
	var f := man._facing(); var l := man._left(); var size := man._size; var one := hands[0] != hands[1]; var way := (1.0 if hands[0] else -1.0) if one else 0.0; man._pitch_v += (-man._pitch * 40.0 - man._pitch_v * 8.0) * dt; man._pitch += man._pitch_v * dt; man._roll -= man._roll * minf(1.0, dt * 4.0)
	man._low = .12 * size + .01 + up * _k.lift * size; man._floor = man.at.y; var gripping := _holds(man); var pitch: float = lerpf(_k.back if feet[0] or feet[1] else -.12, _k.lean + .10, 1.0 if moves and not (feet[0] or feet[1]) else 0.0) + man._pitch if is_nan(lean) else lean
	if gripping > 0.0: pitch = lerpf(pitch, .22, gripping)
	if not (hands[0] or hands[1]) and is_nan(lean): pitch = maxf(pitch, .02)
	_side = lerpf(_side, pitch, minf(1.0, dt * 5.0)) if is_nan(lean) else pitch; pitch = _side; var tilt := way * -.08 * (1.0 - gripping) + roll - man._roll
	var rib := Basis(Vector3.UP, man.yaw - twist * .6) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, pitch); man._trunk(man.at + Vector3.UP * (man._low + absf(roll) * man._hip * .8), Basis(Vector3.UP, man.yaw + twist) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch * .5), rib, Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, _k.bow + maxf(pitch, 0.0) * .5))
	for e in 2:
		var side := l * (1.0 - 2.0 * e); var hip := man._p[B.HIP_L + e]
		if feet[e]:
			var home := _n + side * man._hip * 1.25 + f * (.33 * size + man._leg[0] * .55); var a := man._foot[e]; var s := clampf(_phase / .30 - .15, 0.0, 1.0); home += man._v * _k.time * .5
			if LivingMover._flat_(a - home).length() > .5 * size: a = home
			if moves and _phase < .36:
				if man._air[e] <= 0.0: man._off[e] = a
				a = man._off[e].lerp(home, smoothstep(0.0, 1.0, s)); man._air[e] = maxf(sin(s * PI) * .04 * size, .001)
			else: man._air[e] = 0.0; man._on[e] = true
			a.y = man._y(a) + man._air[e]; man._foot[e] = a; man._shin(e, a + Vector3.UP * (man._sole if has(e) else .06 * size), Vector3.UP * 2.0 + side * .35 + f * .3); man._toe(e, (f + Vector3.UP * .1).normalized(), -.05)
		else:
			# legs that end somewhere lie or stick out in front of him
			var fold := .22 if has(e) else .10; var kn := hip + (f + side * .28 + Vector3.UP * fold).normalized() * man._leg[0]; kn.y = maxf(kn.y, man._y(kn) + .075 * size); man._p[B.KNE_L + e] = kn; var a := kn + f * man._leg[1] + side * .02; a.y = man._y(a) + (.08 if has(e) else .10) * size; man._p[B.ANK_L + e] = kn + (a - kn).normalized() * man._leg[1]; man._toe(e, (f * .5 + Vector3.UP).normalized(), 0.0); man._foot[e] = kn; man._air[e] = 0.0
		man._free_arm(e, rib, .45, .10, .8); _busy[e] = false
		if hands[e] and gripping < .5:
			var home: Vector3 = _n + side * (man._sho + _k.wide * size) + (f * -.03 * size if ahead > 0.0 or not moves else -f * .12 * size); if feet[0] or feet[1]: home -= f * .16 * size
			var a := man._hand[e]; var s := clampf(_phase / .36, 0.0, 1.0); var to: Vector3 = home + (man._v.normalized() * _k.reach * size if moves else Vector3.ZERO)
			if LivingMover._flat_(a - home).length() > .40 * size: a = home
			if moves and _phase < .36:
				if man._air[2 + e] <= 0.0: man._hoff[e] = a
				a = man._hoff[e].lerp(to, smoothstep(0.0, 1.0, s)); man._air[2 + e] = maxf(sin(s * PI) * .06 * size, .001)
			else: man._air[2 + e] = 0.0; man._on[2 + e] = true
			a.y = man._y(a) + man._air[2 + e]; man._hand[e] = a; man._reach_(e, a + Vector3.UP * .05 * size, -f - side * .2 + Vector3.UP * .1); man._flat[e] = 1.0 - clampf(man._air[2 + e] / .04, 0.0, 1.0); _busy[e] = true
		elif hands[e]: man._hand[e] = LivingMover._flat_(man._p[B.HAN_L + e])
	man._tip(); _pin(man.body, man._p); _off = _off.lerp(_weight(man), minf(1.0, dt * 6.0))


# ---------------------------------------------------------------- down, and up again

## Gets ready to move in another way
func _enter(man: LivingMover, to: String, keep := false) -> void:
	gait = to; man.posture = LivingMover.Posture.UPRIGHT if to in ["walk", "stump", "hop"] else LivingMover.Posture.SITTING if to == "seat" else LivingMover.Posture.CRAWLING
	man._mixed_for = []; man._learn(); _keep(man); _phase = 0.0; _th = 0.0; _fly = false; _sunk = 0.0; _side = 0.0; man._crouch = 0.0
	if keep: _n = LivingMover._flat_(man.at); _off = _weight(man) if man._p.size() == B.COUNT else Vector3.ZERO; man.at += _off * float(to == "crawl"); return
	var f := man._facing(); var l := man._left(); var size := man._size; man.go = Vector3.ZERO; man._v = Vector3.ZERO; man._pitch = 0.0; man._roll = 0.0; man._pitch_v = 0.0; man._roll_v = 0.0; man._low_v = 0.0; man._danger = 0.0; man._air = [0.0, 0.0, 0.0, 0.0]; _n = LivingMover._flat_(man.at); _n.y = man._y(_n); man.at.y = _n.y; man._floor = _n.y; _off = Vector3.ZERO; man._stepping = false; man._on = [true, true, false, false]
	match to:
		"walk", "stump": man._settle(); man._low = man._tall(); man._floor = man.at.y
		"hop": var e := 0 if has(0) else 1; man._foot[e] = man.at; man._stand = e; man._low = (man._leg[0] + man._leg[1]) * (1.0 - _k.bend) + man._sole
		"knees":
			man._low = man._leg[0] * (1.0 - _k.bend) + .07 * size
			for e in 2: man._foot[e] = man.at + l * (1.0 - 2.0 * e) * man._hip; man._foot[e].y = man._y(man._foot[e])
		"crawl":
			man._low = man._leg[0] * .955 + .06 * size
			for q in 4: var h := _crawl_home(man, q, 4); h.y = man._y(h); if q < 2: man._foot[q] = h
			else: man._hand[q - 2] = h
			_side = .10 if not _able(man, 2, END) else -.10 if not _able(man, 3, END) else 0.0
		"drag": for e in 2: man._hand[e] = _n + f * (man._back + .10 * size) + l * (1.0 - 2.0 * e) * man._sho
		"seat": for e in 2: man._foot[e] = _n + l * (1.0 - 2.0 * e) * man._hip * 1.25 + f * (.33 * size + man._leg[0] * .55); man._hand[e] = _n + l * (1.0 - 2.0 * e) * (man._sho + _k.wide * size) - f * .10 * size
	for n in 4: _final(man, 1.0 / 60)
	if to in ["crawl", "knees"]: man.at = LivingMover._flat_(_n) + _off; man.at.y = _n.y; _aim = LivingMover._flat_(man.at)
	elif to == "hop": man.at = man._foot[man._stand] + f * .02 * size


## How he looks in this gait when he does nothing
func _final(man: LivingMover, dt: float) -> void:
	match gait:
		"walk": man._upright(dt)
		"stump": man._upright(dt); _shorten(man, dt, 0 if lost[0] else 1)
		"hop": man._floor = man._foot[man._stand].y; _hop_pose(man, dt, man._stand)
		"knees": _knees_pose(man, dt)
		"crawl": _crawl_pose(man, dt)
		"drag": _drag_pose(man, dt, [false, false, _able(man, 2, END), _able(man, 3, END)], [0.0, 0.0, 0.0, 0.0], false)
		"seat": _seat_pose(man, dt, 0.0, 0.0, 0.0, [_able(man, 0, END), _able(man, 1, END)], [_able(man, 2, WHOLE), _able(man, 3, WHOLE)], 1.0, false)


## Puts him into this gait without a story
func _settle(man: LivingMover, to: String) -> void:
	_to_gait = to; _queue = [[to, .9]]; man.state = LivingMover.State.RISE; man._since = 0.0; man._way = []


func _go_to(man: LivingMover, to: String) -> void:
	_to_gait = to; _queue = _route(man, to); man._way = []; man.state = LivingMover.State.RISE; man._since = 0.0; man._stepping = false; man.go = Vector3.ZERO; man._v = Vector3.ZERO


## Which poses he goes through. Without arms he rolls and rocks; with them he pushes himself up
func _route(man: LivingMover, to: String) -> Array[Array]:
	var p := man.body.points; var g := B._torso(p, false); var mid := (p[B.SHO_L] + p[B.SHO_R]) * .5; var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5; var size := man._size; var way: Array[String] = []
	var arms := int(_able(man, 2, END)) + int(_able(man, 3, END)); var hands := int(_able(man, 2, WHOLE)) + int(_able(man, 3, WHOLE)); var knees := int(_able(man, 0, MIDDLE)) + int(_able(man, 1, MIDDLE)); var feet := int(_able(man, 0, WHOLE)) + int(_able(man, 1, WHOLE)); var up := to in ["walk", "stump", "hop"]
	# over the side where less is left, so that what can push does so from above
	_down = -1.0 if lost[2] < lost[3] else 1.0 if lost[3] < lost[2] else (-1.0 if lost[0] < lost[1] else 1.0 if lost[1] < lost[0] else signf(g.x.y) * -1.0 if absf(g.x.y) > .1 else 1.0)
	if g.y.y < .55 and mid.y - man._y(mid) < .42 * size:
		var along := LivingMover._flat_(mid - hips); along = along.normalized() if along.length() > .05 else man._facing(); var back := g.z.y > .45
		if back and (to == "seat" or hands > 0 and up):
			man.yaw = atan2(-along.x, -along.z); way.append_array(["prop"] if arms else ["curl"] if knees else [] as Array[String]); way.append("seat"); if up: way.append("crouch")
		else:
			man.yaw = atan2(along.x, along.z)
			if back: way.append("side")
			if to == "seat": way.append_array(["side", "prop"] if arms and not back else ["side"] if not back else [] as Array[String])
			else:
				if back or absf(g.x.y) > .5: way.append("belly")
				if to != "drag" and arms == 0: way.append_array(["tuck", "heels"])
				if to == "knees" and arms: way.append("heels")
				if up: way.append("crouch" if knees < 2 and hands else "half")
	else:
		match gait:
			"walk", "stump", "hop", "":
				if man.posture == LivingMover.Posture.UPRIGHT or gait: way.append("half" if feet and knees == 2 and arms == 0 else "crouch" if feet else "heels")
				if arms == 0 and to in ["drag"]: way.append_array(["heels", "tuck"])
			"seat":
				if up: way.append("crouch" if feet and hands else "heels"); if not hands: way.append("half")
				elif to in ["knees"]: way.append("heels")
				elif to in ["crawl", "drag"]: way.append("lean")
			"knees", "crawl":
				if to == "drag" and arms == 0: way.append("tuck")
				elif to == "seat" and gait == "knees": way.append("heels")
				elif to == "seat": way.append("lean")
				elif up: way.append("half" if knees == 2 else "crouch")
			"drag":
				if to == "seat": way.append("lean")
				elif arms == 0 and to != "drag": way.append_array(["tuck", "heels"])
				if to == "knees" and arms: way.append("heels")
				if up: way.append("crouch" if knees < 2 else "half")
	man.at = LivingMover._flat_(hips); man.at.y = man._y(man.at); way.append(to); var o: Array[Array] = []
	for w in way: o.append([w, REST[w] + (.9 if w == "side" and _grief > 0.0 else 0.0)])
	return o

var _down := 1.0
var _goal := Vector3.ZERO


## One pose after the other
func _change(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	if _queue.is_empty(): man.state = LivingMover.State.ON; return
	var what: String = _queue[0][0]; var hurt := 0.0
	for w in man.wounds: hurt = maxf(hurt, w)
	var long: float = _queue[0][1] * man._beat * (1.0 + .5 * hurt)
	if man._since - dt <= 0.0: _was = man.body.points.duplicate(); _key(man, what)
	man.at = _goal
	if what == gait and what == _to_gait and _queue.size() == 1: _final(man, dt)
	else: _hold_key(man, what, dt)
	_goal = man.at; var s := clampf(man._since / long, 0.0, 1.0); var on := smoothstep(0.0, 1.0, s)
	# without arms he swings back once before he throws himself up
	if what in ["heels", "seat"] and not _able(man, 2, END) and not _able(man, 3, END): on -= .16 * sin(clampf(s / .4, 0.0, 1.0) * PI)
	man._p = _between(man, _was, man._p, on); var soft := smoothstep(0.0, .30, man._since)
	for q in B.COUNT: firm[q] = lerpf(.15, 1.0, soft)
	var hips := (man.body.points[B.HIP_L] + man.body.points[B.HIP_R]) * .5; man.at = Vector3(hips.x, man._y(hips), hips.z); man._on = [false, false, false, false]
	# half way up the leg that is not there should have taken over
	if _fails and what == "hop" and s > .55:
		_fails = false; _low_for = LOW; var gone_ := 0 if lost[0] else 1; man.push(stump(man, gone_), man._left() * (1.0 - 2.0 * gone_) * .5); man._fall("one leg did not get him up"); return
	if man._since < long: return
	_queue.pop_front(); man._since = 0.0
	if _queue: return
	man.at = _goal; man.state = LivingMover.State.ON; man._on = [has(0), has(1), false, false]
	if _to_gait == "walk": man._floor = man.at.y


## Between two poses: the trunk turns as one, the limbs go with it, what stays on the ground stays
func _between(man: LivingMover, a: PackedVector3Array, b: PackedVector3Array, s: float) -> PackedVector3Array:
	var fa := B._torso(a, false); var fb := B._torso(b, false); var ha := (a[B.HIP_L] + a[B.HIP_R]) * .5; var hb := (b[B.HIP_L] + b[B.HIP_R]) * .5; var o := PackedVector3Array(); o.resize(B.COUNT)
	var turn := Basis(fa.get_rotation_quaternion().slerp(fb.get_rotation_quaternion(), clampf(s, 0.0, 1.0))); var hips := ha.lerp(hb, s); hips.y += sin(clampf(s, 0.0, 1.0) * PI) * .10 * absf(fa.get_rotation_quaternion().angle_to(fb.get_rotation_quaternion())) / PI
	for q in B.COUNT:
		o[q] = hips + turn * (fa.inverse() * (a[q] - ha)).lerp(fb.inverse() * (b[q] - hb), s)
		if q in [B.ANK_L, B.ANK_R, B.HAN_L, B.HAN_R, B.KNE_L, B.KNE_R, B.ELB_L, B.ELB_R]:
			var far := LivingMover._flat_(b[q] - a[q]).length(); var low := maxf(a[q].y - man._y(a[q]), b[q].y - man._y(b[q])); var stays := smoothstep(.16, .05, far) * smoothstep(.22, .12, low); o[q] = o[q].lerp(a[q].lerp(b[q], s), stays)
			if low < .2 and stays < .5: o[q].y += sin(clampf(s, 0.0, 1.0) * PI) * minf(far * .2, .08)
		o[q].y = maxf(o[q].y, man._y(o[q]) + B.THICK[q])
	man._p = o
	for e in 2:
		if lost[e] < MIDDLE: var toe := o[B.TOE_L + e] - o[B.ANK_L + e]; var kn := o[B.KNE_L + e]; man._shin(e, o[B.ANK_L + e], kn - (o[B.HIP_L + e] + o[B.ANK_L + e]) * .5); man._p[B.TOE_L + e] = man._p[B.ANK_L + e] + toe.normalized() * B.TOE.length(); man._p[B.KNE_L + e].y = maxf(man._p[B.KNE_L + e].y, man._y(man._p[B.KNE_L + e]) + .07)
		else: man._p[B.KNE_L + e] = o[B.HIP_L + e] + (o[B.KNE_L + e] - o[B.HIP_L + e]).normalized() * man._leg[0]
		if lost[2 + e] < MIDDLE: man._reach_(e, o[B.HAN_L + e], o[B.ELB_L + e] - (o[B.SHO_L + e] + o[B.HAN_L + e]) * .5)
		else: man._p[B.ELB_L + e] = o[B.SHO_L + e] + (o[B.ELB_L + e] - o[B.SHO_L + e]).normalized() * man._arm[0]
	man._tip(); _pin(man.body, man._p); return man._p


## Before a pose: where his weight goes
func _key(man: LivingMover, what: String) -> void:
	var f := man._facing(); var p := man.body.points; man._flat = [0.0, 0.0]; man.at = LivingMover._flat_((p[B.HIP_L] + p[B.HIP_R]) * .5)
	var g := B._torso(p, false)
	# he sits up the way his chest looks, and turns aside when he sits down from his knees
	if what in ["prop", "seat", "lean"] and absf(g.z.y) < .75 and g.y.y < .5: man.yaw = atan2(g.z.x, g.z.z)
	elif what == "lean" and gait != "seat": man.yaw += _down * .9
	match what:
		"crouch", "half":
			var e := 0 if _able(man, 0, WHOLE) and (man.wounds[4] <= man.wounds[5] or not has(1)) else 1; _lead = e; var ank := p[B.ANK_L + e]
			# the foot he stands up on: where it is, if it is near enough
			var foot := LivingMover._flat_(ank); if gait == "seat" or what == "half" and gait in ["walk", "stump", "hop"] or (foot - man.at).length() > .5 * man._size or gait in ["crawl", "drag", "knees"]: foot = man.at + f * (.30 if what == "half" or gait == "seat" else .20) * man._size + man._left() * (1.0 - 2.0 * e) * .06
			f = man._facing(); _step = foot; if what == "crouch": man.at = foot - f * .14 * man._size
		"hop", "walk", "stump": if what != "hop" or _was_low(man): man.at = _step - (Vector3.ZERO if what == "hop" else f * .10 * man._size)
		"heels": if gait == "seat": man.at += f * .05
		"seat": if man.body.points[B.HIP_L].y - man._y(man.at) > .34 * man._size: man.at -= f * .30 * man._size
	man.at.y = man._y(man.at)
	if what in REST and what == _to_gait and _queue.size() == 1: _enter(man, what)
	elif what == "seat": var was := gait; _enter(man, "seat"); gait = was if was else "seat"
	_goal = man.at

var _lead := 0
var _step := Vector3.ZERO


func _was_low(man: LivingMover) -> bool: return _step.distance_to(man.at) < .8 * man._size


## The poses on the way
func _hold_key(man: LivingMover, what: String, dt: float) -> void:
	var f := man._facing(); var l := man._left(); var size := man._size; var at := man.at; var arms: Array[bool] = [_able(man, 2, END), _able(man, 3, END)]; var flat := Basis(Vector3.UP, man.yaw)
	match what:
		"belly":
			_k = numbers.drag; _n = at; for e in 2: man._hand[e] = at + f * (man._back + .10 * size) + l * (1.0 - 2.0 * e) * man._sho
			_drag_pose(man, dt, [false, false, arms[0], arms[1]], [0.0, 0.0, 0.0, 0.0], false)
		"side":
			var rib := flat * Basis(Vector3.RIGHT, PI * .5 - .10) * Basis(Vector3.UP, -_down * 1.45); man._trunk(at + Vector3.UP * .21 * size, rib, rib, rib * Basis(Vector3.RIGHT, .3))
			for e in 2:
				var under := (1.0 - 2.0 * e) * _down > 0.0; var hip := man._p[B.HIP_L + e]; var kn := hip + (-f * (.75 if under else .35) + rib.z * (.6 if under else .9)).normalized() * man._leg[0]; var a := kn + (-f * .9 - rib.z * .25).normalized() * man._leg[1]; man._p[B.KNE_L + e] = kn; man._p[B.ANK_L + e] = a; man._toe(e, (rib.z - f * .3).normalized(), 0.0)
				var h := man._p[B.SHO_L + e] + rib.z * .36 * size + f * (.05 if under else -.10) * size; h.y = man._y(h) + .06; man._reach_(e, h, -f + Vector3.UP * (0.0 if under else .5)); _busy[e] = not under and _grief <= 0.0
		"tuck", "heels":
			var low := .36 if what == "tuck" else .27; var top := .17 * size if what == "tuck" else 0.0; var pitch := PI * .5 + asin(clampf((low * size - top) / man._back, -.9, .9)) * .85 if what == "tuck" else .55; var rib := flat * Basis(Vector3.RIGHT, pitch)
			man._trunk(at + Vector3.UP * low * size, flat * Basis(Vector3.RIGHT, minf(pitch, 1.1)), rib, flat * Basis(Vector3.RIGHT, minf(pitch, 1.3) * .8))
			for e in 2:
				var side := l * (1.0 - 2.0 * e); var hip := man._p[B.HIP_L + e]; var kn := hip + f * sqrt(maxf(pow(man._leg[0], 2) - pow((low - .07) * size, 2), .01)) + side * .05; kn.y = man._y(kn) + .07 * size; _kneels(man, e, kn); if what == "heels": man._p[B.ANK_L + e].y += .01
				man._free_arm(e, rib, .5, .15, .7)
				if arms[e] and has(2 + e): var h := man._p[B.SHO_L + e] + f * .20 * size + side * .08; h.y = man._y(h) + .05; if what == "tuck" or gait in ["drag", "crawl", "seat"]: man._reach_(e, h, -f + side); _busy[e] = true
		"half", "crouch":
			var e := _lead; var o := 1 - e; var half := what == "half"; var knee := lost[o] <= MIDDLE and half; var rib := flat * Basis(Vector3.RIGHT, .45 if half else 1.0); man._trunk(at + Vector3.UP * (.50 if half else .42) * size, flat * Basis(Vector3.RIGHT, .3 if half else .6), rib, flat * Basis(Vector3.RIGHT, .35))
			var a := _step; a.y = man._y(a) + man._sole; man._shin(e, a, f + l * (1.0 - 2.0 * e) * .2); man._toe(e, f, -.06)
			if knee: var kn := at + l * (1.0 - 2.0 * o) * man._hip * 1.1 + f * .03; kn.y = man._y(kn) + .07 * size; _kneels(man, o, kn)
			elif has(o): var b := _step + l * (1.0 - 2.0 * o) * .24 * size; b.y = man._y(b) + man._sole; man._shin(o, b, f + l * (1.0 - 2.0 * o) * .2); man._toe(o, f, -.06)
			else: _idle_leg(man, o, .9, 1.2); man._p[B.KNE_L + o].y = maxf(man._p[B.KNE_L + o].y, man._y(at) + .09)
			for n in 2:
				var side := l * (1.0 - 2.0 * n); man._free_arm(n, rib, .4, .25, .7)
				if not arms[n] or not has(2 + n): continue
				if half and n == e: man._reach_(n, man._p[B.KNE_L + e] + Vector3.UP * .06 - f * .05, side - f); _busy[n] = true
				else: var h := man._p[B.SHO_L + n] + f * .10 * size + side * .10 * size; h.y = man._y(h) + .05; man._reach_(n, h, -f + side * .6); _busy[n] = true
		"prop", "lean":
			# on one elbow or hand, half way between lying and sitting
			var e := 0 if lost[2] < lost[3] else 1 if lost[3] < lost[2] else 0 if _down > 0.0 else 1; var sg := 1.0 - 2.0 * e; var was := gait; if _k.is_empty() or not _k.has("back"): _k = numbers.seat
			_n = at; _seat_pose(man, dt, 0.0, 0.0, 0.0, [_able(man, 0, END), _able(man, 1, END)], [false, false], 1.0, false, -.80 if what == "prop" else .1); gait = was
			var tilt := Basis(f, sg * -(.35 if what == "prop" else .75)); var mid := at + Vector3.UP * .12 * size
			for q in [B.SHO_L, B.SHO_R, B.HEAD, B.ELB_L, B.ELB_R, B.HAN_L, B.HAN_R]: man._p[q] = mid + tilt * (man._p[q] - mid)
			if arms[e]:
				var h := man._p[B.SHO_L + e] + l * sg * .10 * size - f * (.10 if what == "prop" else -.05) * size; h.y = man._y(h) + .05
				if has(2 + e) and what == "lean": man._reach_(e, h, -f)
				else: man._p[B.ELB_L + e] = man._p[B.SHO_L + e] + (h - man._p[B.SHO_L + e]).normalized() * man._arm[0]; var w := man._p[B.ELB_L + e] + f * man._arm[1]; w.y = man._y(w) + .06; man._p[B.HAN_L + e] = w
				_busy[e] = true
		"curl":
			var rib := flat * Basis(Vector3.RIGHT, -1.25); man._trunk(at + Vector3.UP * .14 * size, flat * Basis(Vector3.RIGHT, -1.5), rib, flat * Basis(Vector3.RIGHT, -.7))
			for e in 2: var kn := man._p[B.HIP_L + e] + (Vector3.UP * .9 - f * .25 + l * (1.0 - 2.0 * e) * .15).normalized() * man._leg[0]; man._p[B.KNE_L + e] = kn; man._p[B.ANK_L + e] = kn + (f * .8 + Vector3.UP * .5).normalized() * man._leg[1]; man._toe(e, (Vector3.UP + f * .3).normalized(), 0.0); man._free_arm(e, rib, .5, .2, .6)
		_: if what == "seat": var g := gait; gait = "seat"; _final(man, dt); gait = g
	man._tip(); _pin(man.body, man._p)


# ---------------------------------------------------------------- falling

## Going down with what is left: the arm that is there goes out, and he turns so that it meets the ground first.
## A leg that is there is a stiff post he falls over
func _tumble(man: LivingMover, _dt: float, firm: PackedFloat32Array) -> void:
	var p := man.body.points; var f := B._torso(p, false); var v := man.body.going(); var mid := (p[B.SHO_L] + p[B.SHO_R]) * .5; man._p = p.duplicate(); var size := man._size
	var brace: float = man.k.get("brace", .36); var way := LivingMover._flat_(v); way = way.normalized() if way.length() > .15 else LivingMover._flat_(f.z).normalized(); var onto := way.dot(f.z); var high := mid.y - man._y(mid)
	for q in B.COUNT: firm[q] = .06
	for e in 2:
		firm[B.HIP_L + e] = .10; firm[B.SHO_L + e] = .12
		if lost[e] < MIDDLE: var hip := p[B.HIP_L + e]; var a := p[B.ANK_L + e]; man._p[B.KNE_L + e] = man._bend(hip, hip + (a - hip).limit_length((man._leg[0] + man._leg[1]) * .90), man._leg[0], man._leg[1], f.z); firm[B.KNE_L + e] = .18
	var arm: Array[float] = [_strength(man, 2), _strength(man, 3)]
	if absf(arm[0] - arm[1]) > .3 and high > .3 * size:
		# towards the side that can catch him
		var good := 1.0 if arm[0] > arm[1] else -1.0; var out := LivingMover._flat_(f.x * good); var by := clampf(out.signed_angle_to(way, Vector3.UP), -.7, .7); var turn := Basis(Vector3.UP, by)
		for q in [B.SHO_L, B.SHO_R]: man._p[q] = mid + turn * (p[q] - mid); firm[q] = .24
	for e in 2:
		if arm[e] <= 0.0 or high < .16: continue
		var side := f.x * (1.0 - 2.0 * e); var to := p[B.SHO_L + e] + way * .30 * size + side * .12 + Vector3.DOWN * .4 * size
		if onto < -.2: to = p[B.SHO_L + e] + way * .22 * size + side * .28 * size + Vector3.DOWN * .35 * size
		to.y = maxf(to.y, man._y(to) + .04); man._reach_(e, to, side - f.z * .4); firm[B.HAN_L + e] = brace * arm[e]; firm[B.ELB_L + e] = brace * .5 * arm[e]
	if onto > .3: man._sprawl(f, firm)
	# the chin goes to the chest, and further where no arm is in front
	var tuck := .45 if onto < .3 else -.25 if arm[0] + arm[1] > .8 else .2
	man._p[B.HEAD] = mid + (f.y + f.z * tuck).normalized() * man._neck; firm[B.HEAD] = .30 + .15 * float(arm[0] + arm[1] < .5); man._tip_of(firm)
	man.at = LivingMover._flat_((p[B.HIP_L] + p[B.HIP_R]) * .5); man.at.y = man._y(man.at)
	if man._since > .5 and v.length() < .35 or man._since > 3.0: man.state = LivingMover.State.LIE; man._since = 0.0; _falls += 1; if minf(minf(_ago[0], _ago[1]), minf(_ago[2], _ago[3])) < 4.0: _grief = 6.0


## What an arm can do against a fall: a hand most, a forearm less, a stump nothing
func _strength(man: LivingMover, q: int) -> float: return [1.0, .6, 0.0, 0.0][lost[q]] * (1.0 - .8 * man.wounds[q - 2])


func _lie(man: LivingMover, _dt: float, firm: PackedFloat32Array) -> void:
	man._p = man.body.points.duplicate(); firm.fill(.04); man.go = Vector3.ZERO; var hurt := 0.0; var f := B._torso(man._p, false); var new := _grief > 0.0
	if f.z.y < -.35 and not new: man._sprawl(f, firm)
	for q in man.wounds: hurt = maxf(hurt, q)
	if new: for q in [B.HAN_L, B.HAN_R, B.ELB_L, B.ELB_R]: firm[q] = .22 * smoothstep(0.0, .4, man._since)
	if man._since > .8 + .7 * hurt + (.1 if new else 0.0) and man.body.going().length() < .25: man.log_.rises += 1; _go_to(man, _pick(man))


# ---------------------------------------------------------------- hands and eyes

## Once or twice he uses what is not there: he reaches, or steps, and nothing holds him. 0 to 1 while he does
func _try_with(q: int) -> float: return pow(sin(clampf(_try.t / TRY, 0.0, 1.0) * PI), 2.0) if _try and _try.limb == q else 0.0


func _reflex(man: LivingMover, dt: float) -> void:
	if _try:
		_try.t += dt
		if _try.t > TRY: _try = {}; _pause = 1.4
		return
	_pause = maxf(0.0, _pause - dt)
	if man.state != LivingMover.State.ON or _pause > 0.0: return
	for q in 4:
		if not lost[q] or _ago[q] < 1.1 or tries[q] >= (1 if knows[q] and tries[q] else 2): continue
		var now := false
		if q < 2: now = gait == "hop" and not _fly and (_stun < 1.2) or gait == "seat" and _grief < .8
		else: now = gait == "crawl" and man.want.length() > .05 and lost[q] >= MIDDLE or gait == "walk" and (man._danger > .5 or _ago[q] > 2.2)
		if now: _try = { limb = q, t = 0.0 }; _tried = q; tries[q] += 1; return

var _pause := 0.0
var _tried := -1


## 0 to 1: how much his hands are wanted at a stump
func _holds(man: LivingMover) -> float:
	return _grip


func _arms(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	_reflex(man, dt); var p := man._p; var rib := B._torso(p, false); var top := (p[B.SHO_L] + p[B.SHO_R]) * .5; var size := man._size; var free := 1.0 - .85 * maxf(man._danger, float(man.state == LivingMover.State.FALL)); var q := -1
	for n in 4: if lost[n] and (q < 0 or _ago[n] < _ago[q]): q = n
	if man.state == LivingMover.State.FALL: _grip = 0.0; return
	# what is left of an arm is kept close to him
	for e in 2:
		if not lost[2 + e] or _busy[e]: continue
		var side := rib.x * (1.0 - 2.0 * e); var much := smoothstep(.15, .7, _ago[2 + e]) * free * (1.0 - _try_with(2 + e)); var t := _try_with(2 + e)
		if lost[2 + e] == END:
			var to := top - rib.y * man._back * .50 + rib.z * .17 * size + side * .03
			if lost[3 - e] == END: to = top - side * .10 * size - rib.y * (.16 + .05 * e) * size + rib.z * (.13 + .05 * e) * size
			man._arm_to(e, to, side * .6 - rib.y - rib.z * .2, much)
			if t > 0.0: man._arm_to(e, p[B.SHO_L + e] + man._facing() * .50 * size + Vector3.DOWN * .10, side - rib.y, t)
		elif lost[2 + e] == MIDDLE:
			var d := (-rib.y * .92 + rib.z * .30 + side * .16).normalized().lerp((man._facing() + Vector3.DOWN * .3).normalized(), t).normalized(); man._p[B.ELB_L + e] = p[B.SHO_L + e] + (p[B.ELB_L + e] - p[B.SHO_L + e]).normalized().lerp(d, maxf(much, t)).normalized() * man._arm[0]
	# and the other hand goes to it, or both
	var keep := 7.0 if q >= 2 else 4.0; var need := smoothstep(.55, 1.1, _ago[q]) * (1.0 - smoothstep(keep, keep + 1.2, _ago[q])) if man.state != LivingMover.State.RISE else 0.0
	if man.state == LivingMover.State.RISE and _grief > 0.0 and _queue and _queue[0][0] == "side": need = 1.0
	if _grief > .3 or gait == "seat" and _idle > 1.5 and _ago[q] < 20.0: need = 1.0
	if gait in ["crawl", "drag"] and man.state == LivingMover.State.ON and man.want.length() > .05: need = 0.0
	_grip = move_toward(_grip, need, dt * 2.6); var able := _grip * free * (1.0 - _try_with(2)) * (1.0 - _try_with(3)); _pin(man.body, man._p); var end := _end(q, lost[q]); var at := man._p[CHAINS[q][end]]
	if able <= .01: return
	var before := man._p[CHAINS[q][maxi(0, end - 1)]]; var d := (at - before).normalized() if at.distance_to(before) > .05 else (rib.x * (1.0 - 2.0 * (q % 2)) - (rib.y if q < 2 else Vector3.ZERO)).normalized()
	for e in 2:
		if not has(2 + e) or _busy[e] or man.wounds[e] >= .3 or q == 2 + e: continue
		var side := rib.x * (1.0 - 2.0 * e); var to := at - d * (.05 + .06 * e) * size + (rib.z * .7 + Vector3.UP * .5).normalized() * .07 * size + side * (.03 if q < 2 else 0.0)
		if lost[q] == ALL: to = at + d * .05 * size + rib.z * .13 * size
		man._arm_to(e, to, side - rib.y * .7, able); man._flat[e] = 0.0; if man.state == LivingMover.State.LIE: firm[B.HAN_L + e] = maxf(firm[B.HAN_L + e], .25)

var _grip := 0.0


## His eyes go to it once the first fright is over, and stay until he has understood
func _look(man: LivingMover, dt: float) -> void:
	var q := -1
	for n in 4: if lost[n] and _ago[n] > .5 and _ago[n] < 6.0 and (not knows[n] or _seen_for[n] < 1.1) and (q < 0 or _ago[n] < _ago[q]): q = n
	if q >= 0 and knows[q]: _seen_for[q] += dt
	# it was not there: he looks once more
	if _try and _try.t > .3 or _pause > .7: q = _tried
	var to := Vector3.ZERO; var head := man._p[B.HEAD]
	if q >= 0 and man.state != LivingMover.State.FALL and man.wounds[2] < .8:
		var d := (stump(man, q) - head).normalized(); var ahead := LivingMover._flat_(B._torso(man._p, false).z); ahead = ahead.normalized() if ahead.length() > .3 else man._facing()
		var by := ahead.angle_to(d); to = (ahead.slerp(d, minf(1.0, 1.25 / by)) if by > .01 and by < 3.0 else ahead) * .9
	_looks = _looks.lerp(to, 1.0 - exp(-dt * 7.0)); if _looks.length() > .02: man.gaze = _looks
	if _looks.length() > .02: var top := (man._p[B.SHO_L] + man._p[B.SHO_R]) * .5; man._p[B.HEAD] = top + ((head - top).normalized() + _looks * .55).normalized() * man._neck
