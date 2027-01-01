class_name WaterSense
extends LivingSense
## Water: he sees it, chooses where to go through it, wades, swims, dives, treads water and climbs out again.
##
##   var water := WaterSense.new(surface, flow); mover.senses.append(water)
##
## `surface(x, z)` is how high the water stands there, anything below the ground where there is none; `flow(x, z)`
## how fast it goes. Water carries and brakes each limb by how much of it is under and how fast it moves through it.
## How fast he wades, how far he leans, when a current sweeps him away and how fast he swims are not given: they come
## out of that. How he moves his limbs is learned, in water.json (training/water_train.gd).

enum Way { DRY, WADE, SWIM, CLIMB }

const B := preload("res://addons/living_bodies/living_body.gd")
const LEARNED := "res://addons/living_bodies/senses/water.json"
const RHO := 1000.0
const WALLED: Array[int] = [B.HAN_L, B.HAN_R, B.KNE_L, B.KNE_R, B.ANK_L, B.ANK_R, B.TOE_L, B.TOE_R]
const HEAVY := 75.0                     ## kilograms of a man with legs of LivingMover.LEG metres
## How deep the water is, for legs of LEG metres, where each number of `wade` holds. Between them it blends
const DEPTHS: Array[float] = [.05, .15, .45, .90, 1.20]
## From: two points and two more, between their middles; [from, to, bits], width, kilograms of him (share), density
const FLESH: Array = [
	[B.HIP_L, B.HIP_R, B.SHO_L, B.SHO_R, -.2, 1.05, 6, .32, .497, .905], [B.SHO_L, B.SHO_R, B.HEAD, B.HEAD, .5, 1.6, 2, .15, .081, 1.08],
	[B.SHO_L, B.SHO_L, B.ELB_L, B.ELB_L, .0, 1.0, 2, .09, .028, 1.05], [B.SHO_R, B.SHO_R, B.ELB_R, B.ELB_R, .0, 1.0, 2, .09, .028, 1.05],
	[B.ELB_L, B.ELB_L, B.HAN_L, B.HAN_L, .0, 1.25, 2, .085, .022, 1.08], [B.ELB_R, B.ELB_R, B.HAN_R, B.HAN_R, .0, 1.25, 2, .085, .022, 1.08],
	[B.HIP_L, B.HIP_L, B.KNE_L, B.KNE_L, .1, 1.0, 3, .15, .10, 1.04], [B.HIP_R, B.HIP_R, B.KNE_R, B.KNE_R, .1, 1.0, 3, .15, .10, 1.04],
	[B.KNE_L, B.KNE_L, B.ANK_L, B.ANK_L, .0, 1.0, 3, .11, .0465, 1.07], [B.KNE_R, B.KNE_R, B.ANK_R, B.ANK_R, .0, 1.0, 3, .11, .0465, 1.07],
	[B.ANK_L, B.ANK_L, B.TOE_L, B.TOE_L, .0, 1.4, 1, .09, .0145, 1.07], [B.ANK_R, B.ANK_R, B.TOE_R, B.TOE_R, .0, 1.4, 1, .09, .0145, 1.07]]
## Before anything is learned
const START := {
	wade = {
		time = [.54, .58, .72, 1.0, 1.15], both = [.18, .18, .20, .22, .20], width = [.13, .15, .18, .22, .24], bend = [.035, .04, .05, .06, .10], lift = [.10, .12, .10, .09, .10],
		out = [.05, .20, .40, .60, .75], sweep = [.0, .05, .10, .22, .24], twist = [.0, .04, .12, .22, .12], bounce = [.0, .0, .0, .02, .07],
	},
	stroke = { time = 2.3, pull = .28, back = .20, kick = .38, snap = .18, wide = .55, deep = .50, frog = .55, pitch = 1.40, rise = .38, hands = .42 },
	tread = { time = 1.0, kick = .17, open = .20, low = .64, scull = .80, sweep = .20, deep = .30, pitch = .12 },
	paddle = { time = .90, long = .42, deep = .42, kick = .20, pitch = 1.0, low = .84 },
}
## How strong he is: what he puts into wading at a walk, watts, and how far he can lean against the water, metres a metre
const POWER := 34.0
const LEAN := .42
const HOLDS := .62                      ## of what weighs on his feet: more than that and they slip
const HAND := .030                      ## square metres of a hand held flat against the water, and what goes with it
const FOOT := .034
const AIR := 28.0                       ## seconds he can hold his breath while he works

var surface: Callable
var flow := Callable()
var clear := .7                         ## how well one sees the bottom: 0 mud, 1 a mountain stream
var dares := true                       ## goes into deep water if that is where he wants to go
var given := false                      ## his way is over the water, not through it: he does not look for another
var under := 0.0                        ## he dives: how deep he wants his head, metres. He comes up when he needs air
var tired := 0.0                        ## 0 to 1: the more, the more he paddles
var tune: Dictionary
var way := Way.DRY
var depth := 0.0                        ## of the water where he is, metres
var wet := 0.0                          ## 0 to 1: it still runs off him
var air := 1.0                          ## what is left of his breath
var gasp := 0.0                         ## 1: just came up
var notes := { swept = 0, plunges = 0, climbs = 0, stops = 0, probes = 0 } ## what happened to him
var splashes: Array[Array] = []         ## this picture: [where, how hard, metres a second], for whoever draws water
var ahead := 9.0                        ## metres to the water he sees on his way, and
var deepest := 0.0                      ## how deep he thinks it is there
var lean := Vector3.ZERO                ## how far he leans against the water, metres at the hips
var work := 0.0                         ## watts he puts into the water now

var _p := PackedVector3Array()          # the pose he was after a moment ago
var _was := PackedVector3Array()
var _off := PackedVector3Array()        # what is left of the pose he had when he began something else
var _off_v := PackedVector3Array()
var _new := false
var _asked := Vector3.ZERO
var _gave := Vector3.INF
var _face := NAN
var _gave_face := NAN
var _mine := {}                         # numbers of man.k that were changed
var _of := {}
var _share := 0.0                       # of his weight that the water carries
var _force := Vector3.ZERO              # newtons
var _gone := 0.0                        # seconds he could not hold his ground
var _turn := 0.0
var _heads := 0.0
var _aside := 0.0                       # how far to one side he goes round, metres
var _next := 0.0                        # how deep it is within his next two steps
var _balked := 0.0
var _guess := 0.0                       # the deepest he saw, for where he does not look
var _next_look := 0.0
var _edge := 0.0                        # seconds he waits at the edge
var _probed := 0.0
var _dry_for := 9.0
var _high := [false, false]             # lifts this foot clear of the water
var _step := -1
var _bank := 0.0                        # seconds the edge he climbs over still counts
var _wipe := -1.0                       # seconds into wiping his face
var _posture := -1
var _t := 0.0
# swimming
var _y := 0.0
var _vel := Vector3.ZERO
var _pitch := 0.0
var _pitch_v := 0.0
var _roll := 0.0
var _ph := 0.0
var _tr := 0.0
var _go := 0.0                          # 0 treads water, 1 swims
var _dog := 0.0
var _rise := 0.0
var _sunk := 0.0                        # metres from his head up to the surface
# climbing out
var _lip := Vector3.ZERO
var _in := Vector3.ZERO
var _since := 0.0
var _from := Vector3.ZERO
var _from_pitch := 0.0


func _init(surface_: Callable, flow_ := Callable(), learned := {}) -> void:
	surface = surface_; flow = flow_; tune = START.duplicate(true)
	var o: Variant = learned
	if learned.is_empty() and FileAccess.file_exists(LEARNED): o = JSON.parse_string(FileAccess.get_file_as_string(LEARNED))
	if o is Dictionary: for q: String in o: if tune.has(q): tune[q].merge(o[q], true)


## What he does in the water, in one word; empty when he is not in it
func doing(man: LivingMover) -> String:
	match way:
		Way.WADE: return "" if man.state != LivingMover.State.ON else "wade"
		Way.SWIM: return "dive" if not _breathes(man) and _sunk > .25 else "tread" if _go < .4 else "paddle" if _dog > .5 else "swim"
		Way.CLIMB: return "climb out"
	return ""


## His mouth is above the water
func _breathes(man: LivingMover) -> bool:
	var h := man.body.points[B.HEAD]; return h.y > float(surface.call(h.x, h.z)) - .02


func _flows(p: Vector3) -> Vector3: return flow.call(p.x, p.z) if flow.is_valid() else Vector3.ZERO
func _deep(p: Vector3, man: LivingMover) -> float: return maxf(0.0, float(surface.call(p.x, p.z)) - man._y(p))
func _kilos(man: LivingMover) -> float: return HEAVY * pow(man._size, 3.0)


## A number of `wade` at this depth
func _at(n: String, d: float) -> float:
	var l: Array = tune.wade[n]
	if d <= DEPTHS[0]: return l[0]
	for q in range(1, DEPTHS.size()): if d < DEPTHS[q]: return lerpf(l[q - 1], l[q], smoothstep(DEPTHS[q - 1], DEPTHS[q], d))
	return l[-1]


# ---------------------------------------------------------------- what water does

## Goes over every bit of him: what the water carries (share of his weight), its force on what moves through it (newtons)
## and what he puts into that (watts). `go`: how fast each point moves; one alone: all of him
func soak(man: LivingMover, p: PackedVector3Array, go: PackedVector3Array) -> Dictionary:
	var up := 0.0; var force := Vector3.ZERO; var watts := 0.0; var kg := _kilos(man); var one := go.size() == 1; var c := _flows(p[B.HIP_L]); var level: float = surface.call(p[B.HIP_L].x, p[B.HIP_L].z); var area := 0.0
	for l: Array in FLESH:
		var a := (p[l[0]] + p[l[1]]) * .5; var b := (p[l[2]] + p[l[3]]) * .5; var n: int = l[6]; var d := b - a; var long: float = d.length() * (l[5] - l[4]); var axis := d.normalized(); var wide: float = l[7] * man._size; var r := wide * (.35 if n == 6 else .5)
		var va := go[0] if one else (go[l[0]] + go[l[1]]) * .5; var vb := go[0] if one else (go[l[2]] + go[l[3]]) * .5; var tall: float = r * sqrt(maxf(0.0, 1.0 - axis.y * axis.y)) + long / n * .5 * absf(axis.y) + .01
		for q in n:
			var on := lerpf(l[4], l[5], (q + .5) / n); var sub := clampf((level - a.y - d.y * on) / (2.0 * tall) + .5, 0.0, 1.0)
			if sub <= 0.0: continue
			# the chest holds the air
			var dense: float = lerpf(1.02, .79, q / 5.0) if n == 6 else l[9]
			up += sub * l[8] / n / dense
			var u := va.lerp(vb, on) - c; var across := u - axis * u.dot(axis); var s: float = wide * long / n * sub
			area += s; var f: Vector3 = -across * across.length() * .5 * RHO * 1.0 * s - axis * u.dot(axis) * u.length() * .5 * RHO * .07 * s
			force += f; watts += absf(f.dot(u + c))
	return { up = up, force = force, watts = watts, area = area, kg = kg, level = level }


## A hand or a foot that pushes the way he wants to go: flat against the water, or slicing through it at a slant
static func _blade(u: Vector3, want: Vector3, area: float) -> Vector3:
	var v := u.length()
	if v < .01: return Vector3.ZERO
	var d := u / v; var back := maxf(0.0, -d.dot(want)); var side := want - d * want.dot(d)
	return (-d * lerpf(.12, 1.7, back) + side * .9) * .5 * RHO * area * v * v


## Loose or held, every point of him feels the water
func _loose(man: LivingMover, dt: float) -> void:
	var b := man.body; var size := man._size; var hard := 0.0; var where := Vector3.ZERO
	for k in B.COUNT:
		var p := b.points[k]; var level: float = surface.call(p.x, p.z); var r := B.THICK[k] * 1.4
		if level <= p.y - r or level < man._y(p) + .01: continue
		var sub := clampf((level - p.y) / (2.0 * r) + .5, 0.0, 1.0); var held := b._will[k] if b.alive else 0.0; var u := b._v[k] - _flows(p)
		# kilograms of water he pushes aside for each of his own, and how much of it he meets
		var float_: float = [1.02, 1.02, 1.17, 1.17, .92][k] if k <= B.HEAD else .95; var area: float = (.075 if k < B.HEAD else .035 if k == B.HEAD else .022 if k < B.KNE_L else .036 if k < B.ANK_L else .02) * size * size
		if k == B.TIP: area = .0
		var slow := .5 * RHO * area * sub * u.length() / (B.HEFT[k] * pow(size, 3.0)) * dt
		b._v[k] += Vector3.UP * 9.81 * float_ * sub * (1.0 - held) * dt - u * slow / (1.0 + slow)
		if absf(p.y - level) < .12 and u.length() > hard and (k == B.HIP_L or k >= B.HAN_L): hard = u.length(); where = Vector3(p.x, level, p.z)
	if hard > .9: splashes.append([where, clampf((hard - .7) * .35, 0.0, 1.0), hard])


# ---------------------------------------------------------------- what he notices and wants

func think(man: LivingMover, dt: float) -> void:
	_t += dt; _give_back(man); splashes.clear(); man.heavy = 1.0; man.body.held = B.HELD
	if man.want != _gave: _asked = man.want
	if not (is_nan(man.face) and is_nan(_gave_face) or man.face == _gave_face): _face = man.face
	man.want = _asked; man.face = _face
	if man.dead: way = Way.DRY; depth = _deep(man.at, man); return
	var level: float = surface.call(man.at.x, man.at.z); var d := _deep(man.at, man); depth = d; var r := d / man._size; var s := LivingMover.State
	var wading := r > .01
	_breathe(man, dt)
	if way == Way.SWIM or way == Way.CLIMB: man._leap = -1.0
	elif wading and man.state in [s.AIR, s.FALL, s.LIE] and (man.state != s.FALL or man._since > .7) and _swims_now(man, level): _begin_swim(man)
	elif wading and man.state in [s.FALL, s.LIE]: _come_up(man, dt)
	elif man.state == s.AIR and wading:
		_level_air(man); if man._low + man._floor - level < .6 * man._size and man._up < 0.0: man._up -= man._up * minf(.9, 1.3 * absf(man._up) * d * dt)
	elif man.state == s.RISE and wading: _tell(man, "bow", minf(man.k.bow, lerpf(0.0, -.55, smoothstep(.12, .4, r))))
	elif man.state == s.ON:
		way = Way.WADE if wading else Way.DRY; _see(man, dt); _choose(man, dt); _drop(man)
		if man.posture == LivingMover.Posture.UPRIGHT and man.state == s.ON:
			if wading or wet > .02: _wade(man, r, dt)
			if r > 1.30: _begin_swim(man)
			elif r > .45 and _wall_ahead(man, .5): _begin_climb(man)
			elif r < .20 and _posture > 0 and _dry_for > .0 and man.state == s.ON and man.go.length() < .6: man.take(_posture as LivingMover.Posture); _posture = -1
		elif r > (.55 if man.posture == LivingMover.Posture.SITTING else .36):
			# over his head as he is: he stands up, or swims when it is deep enough
			if _posture < 0: _posture = man.posture
			if r > .85: _begin_swim(man)
			else: man.take(LivingMover.Posture.UPRIGHT)
		elif wading: _slow_low(man, r)
	if way != Way.SWIM and way != Way.CLIMB and man.state != s.ON: way = Way.WADE if wading else Way.DRY
	_gave = man.want; _gave_face = man.face


func leads(_man: LivingMover) -> bool: return way == Way.SWIM or way == Way.CLIMB


func move(man: LivingMover, dt: float, firm: PackedFloat32Array) -> void:
	if way == Way.CLIMB: _climb(man, dt, firm)
	else: _swim(man, dt, firm)


func _tell(man: LivingMover, n: String, x: float) -> void:
	if not man.k.has(n): return
	if not _mine.has(n): _mine[n] = man.k[n]
	man.k[n] = x


func _give_back(man: LivingMover) -> void:
	if is_same(_of, man.k): for n: String in _mine: man.k[n] = _mine[n]
	_mine.clear(); _of = man.k


func _breathe(man: LivingMover, dt: float) -> void:
	if _breathes(man):
		if air < .93 and gasp <= 0.0 and air < .98: gasp = clampf((1.0 - air) * 4.0, .35, 1.0); _wipe = 0.0
		air = minf(1.0, air + dt * .5); gasp = maxf(0.0, gasp - dt * .22)
	else: air = maxf(0.0, air - dt / AIR * (1.0 + float(way != Way.SWIM))); _wipe = -1.0
	var top := man.body.points[B.SHO_L]; var in_ := float(surface.call(top.x, top.z)) > top.y; var some := clampf(depth / (1.3 * man._size), 0.0, 1.0)
	wet = minf(1.0, maxf(wet, 1.0 if in_ else some)) if depth > .0 else maxf(0.0, wet - dt / 25.0)
	_dry_for = 0.0 if depth > .25 else _dry_for + dt


## How deep the water looks there. Only what he sees counts, or what he stands in: -1 where he cannot tell
func _believes(man: LivingMover, p: Vector3) -> float:
	var level: float = surface.call(p.x, p.z); var g := man._y(p)
	if level < g + .015: return 0.0
	var away := (p - man.at).length()
	if away > .6 and not LivingSense.sees(man, Vector3(p.x, level, p.z), 7.0): return -1.0
	# he sees the bottom only so far down; what is dark is deep
	return minf(level - g, .35 + 1.5 * clear + maxf(0.0, .5 - away))


## Looks along his way and to the sides: where is water, and where is it shallower
func _see(man: LivingMover, dt: float) -> void:
	_next_look -= dt
	if _next_look > 0.0: return
	_next_look = .12; ahead = 9.0; deepest = 0.0; var go := _asked; go.y = 0.0
	if go.length() < .05: _turn = 0.0; _aside = 0.0; return
	var dir := go.normalized(); var best := 1e9; var by := 0.0; var guess := maxf(_guess, depth); _guess = 0.0; var side := Vector3(dir.z, 0, -dir.x); var size := man._size
	# ways that all get him equally far, each a little more to one side
	for off: float in [0.0, .6, -.6, 1.2, -1.2, 2.0, -2.0, 3.0, -3.0]:
		var bad := 0.0; var last := guess; var next := 0.0
		for n in 12:
			var x := .35 + n * .42; var c := man.at + (dir * x + side * off * smoothstep(0.0, absf(off) * 1.1 + .6, x)) * size; var d := _believes(man, c)
			d = last if d < 0.0 else d; last = d; _guess = maxf(_guess, d); d /= size; if x < 1.5: next = maxf(next, d)
			if man._wall.call(c.x, c.z) < .3: bad += 3.0 / (1.0 + x)
			bad += (pow(d, 1.6) * 1.2 + (1.2 if d > 1.25 else 0.0)) / (3.0 + x)
			if off == 0.0 and d > .01 and ahead > 8.0: ahead = x
			if off == 0.0 and x < ahead + 1.2: deepest = maxf(deepest, d)
		bad += absf(off) * .06 + absf(off - _aside) * .08
		if bad < best: best = bad; by = off; _next = next
	if ahead > 8.0 and depth <= 0.0 and deepest <= 0.0: by = 0.0 # no water anywhere: not his business
	_aside = by; _heads = clampf(atan(by * 1.4 / (absf(by) * 1.1 + .6)), -.9, .9)


## Slower before water, a foot first where he cannot tell how deep it is, and round the deep part if he sees one
func _choose(man: LivingMover, dt: float) -> void:
	var v := _asked; v.y = 0.0; var fast := v.length(); var r := depth / man._size
	if fast < .05 or given: _turn = 0.0; return
	_turn = lerpf(_turn, _heads, minf(1.0, dt * 3.0)); v = v.rotated(Vector3.UP, _turn)
	fast = minf(fast, lerpf(9.0, 1.15, smoothstep(.10, .42, maxf(_next, r))) * man._beat)
	if ahead < 5.0 and r < .2 and deepest > .18:
		var slow := lerpf(1.7, .75, smoothstep(.18, .7, deepest)) * man._beat; fast = minf(fast, sqrt(slow * slow + 1.7 * maxf(0.0, ahead - .9)))
		if deepest > .4 and ahead < .55 and r < .10 and _probed < .9:
			# the first foot feels for the ground
			if _probed <= 0.0: notes.probes += 1
			_probed += dt; fast = minf(fast, .28)
	elif r < .02 and ahead > 3.0: _probed = 0.0
	# nothing to change: not even the last digit
	if _turn == 0.0 and fast == _asked.length() and _asked.y == 0.0: return
	man.want = v.normalized() * fast


## Deep water beyond an edge: he stops, looks, and then jumps, or stays if he does not dare
func _drop(man: LivingMover) -> void:
	if man.posture != LivingMover.Posture.UPRIGHT: return
	var dir := _asked; dir.y = 0.0; var here := man._y(man.at); var on := man.go * .10
	if dir.length() > .05 and depth < .4:
		dir = dir.normalized()
		for x: float in [.25, .45, .65, .9, 1.3, 1.7]:
			var c := man.at + dir * x * man._size; var level: float = surface.call(c.x, c.z); var fall := here - man._y(c)
			if fall < .5 or level < man._y(c) + .7 or not LivingSense.sees(man, Vector3(c.x, level, c.z), 7.0, 1.9): continue
			if _edge <= 0.0: notes.stops += 1
			_edge += 1.0 / 60
			if _edge > 1.1 and dares and x < .4 and man.go.length() < .35:
				_edge = 0.0; notes.plunges += 1; man.go = dir * 1.75 * man._beat; man._leap_up = 1.9 * man._beat; man._floor = here; man._launch(); _level_air(man); return
			man.want = Vector3.ZERO if x < .3 or _edge > 1.0 and not dares else dir * (.45 if x < 1.0 else .9); return
	_edge = 0.0
	# nothing under him any more, nor where his foot comes down: a gap he steps over does not count
	var next := man.at + on; var steps := man._stepping and man._y(man._to[1 - man._stand]) > here - .5
	if not steps and man._y(next) < here - .5 and _deep(next, man) > .3: man._floor = here; man._leap_up = 0.0; man._launch(); man.at = next; _level_air(man)


## In the air over water: how high he is, counted from the ground now under him
func _level_air(man: LivingMover) -> void:
	var g := man._y(man.at); man._low += man._floor - g; man._floor = g


func _swims_now(man: LivingMover, level: float) -> bool:
	var p := man.body.points; var mid := (p[B.HIP_L] + p[B.HIP_R] + p[B.SHO_L] + p[B.SHO_R]) * .25; var d := _deep(mid, man) / man._size
	return (d > .95 or d > .5 and _too_strong(man)) and mid.y < level + .10 * man._size


## The stream here would take his feet away again
func _too_strong(man: LivingMover) -> bool: return depth * _flows(man.at).length() > .95 * man._size * man._beat


## A steep bank ahead that no step gets him over
func _wall_ahead(man: LivingMover, far: float) -> bool:
	var dir := _asked; dir.y = 0.0
	if dir.length() < .05: return false
	dir = dir.normalized(); var here := man._y(man.at)
	var many := ceili(far * man._size / .11)
	for q in many:
		var c := man.at + dir * far * man._size * (q + 1.0) / many; var y := man._y(c)
		if y - man._y(c - dir * .12) > .45 * man._size and y > float(surface.call(man.at.x, man.at.z)) - .3 and y > here + .5 * man._size:
			for k in 12: if man._y(c - dir * .01) > y - .2: c -= dir * .01
			_in = dir; _lip = Vector3(c.x, y, c.z); return true
	return false


## Fallen where he can stand: he does not lie there, he comes up for air
func _come_up(man: LivingMover, dt: float) -> void:
	way = Way.WADE; var h := man.body.points[B.HEAD]; var level: float = surface.call(h.x, h.z)
	if h.y > level - .05 and depth < .25: return
	_rise += dt
	if depth > .95 * man._size: return
	if _rise < .45 or man.body.going().length() > 1.3 + _flows(man.at).length(): return
	_rise = 0.0; var was := man.posture; man._get_up()
	if man.posture == LivingMover.Posture.UPRIGHT and depth > .42 * man._size: man._way = [["kneel", .75], ["upright", .9]]
	elif was != LivingMover.Posture.UPRIGHT and depth > .4 * man._size: _posture = was; man._way = [["kneel", .75], ["upright", .9]]


# ---------------------------------------------------------------- wading

## On all fours or sitting in shallow water: lighter, and slower
func _slow_low(man: LivingMover, r: float) -> void:
	_tell(man, "pace", man.k.pace * (1.0 - .45 * smoothstep(.03, .4, r))); _tell(man, "time", man.k.time * (1.0 + .25 * smoothstep(.03, .4, r)))
	if man.posture == LivingMover.Posture.CRAWLING: _tell(man, "bow", minf(man.k.bow, .3) - .8 * smoothstep(.12, .34, r)); _tell(man, "dip", 0.0); _tell(man, "lean", maxf(man.k.lean, 0.0))


func _wade(man: LivingMover, r: float, dt: float) -> void:
	var k := man.k; var p := man.body.points; var on := smoothstep(.0, .10, r); var kg := _kilos(man); var c := _flows(man.at)
	var o := soak(man, p, PackedVector3Array([man.go])); _share = lerpf(_share, o.up, minf(1.0, dt * 8.0)); man.heavy = clampf(1.0 - _share, .16, 1.0)
	# the numbers for this depth instead of those for dry land, on top of what his wounds make of them
	var base: Dictionary = man.ability.upright.whole
	for n: String in ["time", "both", "width", "bend", "lift"]: _tell(man, n, k[n] + (_at(n, r) - float(base.get(n, LivingMover.START.upright[n]))) * on)
	if man._running: _tell(man, "time", lerpf(k.time, float(base.get("time", .5)) * 1.12, .85 * on))
	_tell(man, "swing", k.swing * (1.0 - .8 * smoothstep(.3, .9, r))); _tell(man, "care", k.care * (1.0 - .5 * on)); _tell(man, "quick", k.quick * (1.0 + 1.0 * smoothstep(.4, 1.1, r))); _tell(man, "limp", k.limp * man.heavy)
	# soaked clothes
	_tell(man, "time", k.time * (1.0 + .10 * wet * (1.0 - on))); _tell(man, "lean", k.lean + .05 * wet * (1.0 - on))
	# a foot lifted clear costs his leg's weight, a dragged one the water it pushes aside
	if man._stepping and man._stand != _step:
		_step = man._stand; var e := 1 - _step; var v := maxf(man._v.length(), .3) * 2.1; var sunk := minf(depth, .55 * man._size)
		var drag: float = .5 * RHO * 1.1 * (.10 * sunk + .012) * man._size * v * v * man._v.length() * man.k.time; var raise := 75.0 * .16 * 9.81 * (depth + .10) * .62 * (1.0 + maxf(0.0, r - .30) * 6.0)
		_high[e] = depth > .03 and raise < drag * 1.25 and r < .55 and man.wounds[4 + e] < .4 and man.wounds[3] < .6
	if on > 0.0 and _high[1 - man._stand]: _tell(man, "lift", maxf(man.k.lift, (depth + .07) / man._size))
	# as fast as his strength and his weight on the ground let him
	var kd: float = .5 * RHO * o.area * (1.0 + .7 * smoothstep(1.0, .5, r)); var ask := man.want; ask.y = 0.0; var fast := ask.length(); var hurt := 0.0
	for q in man.wounds: hurt = maxf(hurt, q)
	var strong := POWER * pow(man._size, 3.5) * pow(clampf(fast / (1.3 * man._beat), .5, 2.4), 2.0) * (1.0 - .55 * hurt) * (1.0 - .4 * tired); var grip := minf(LEAN, HOLDS) * man.heavy * kg * 9.81
	if fast > .02 and r > .03:
		var least := 0.0; var most := 1.0
		for q in 9:
			var s := (least + most) * .5; var u := ask * s - c; var f := kd * u.length() * u.length(); var against_ := kd * u.length() * maxf(0.0, u.dot(ask) / fast)
			if against_ * fast * s < strong and f < maxf(grip * .85, kd * c.length_squared() * 1.05): least = s
			else: most = s
		fast *= least; ask *= least; var worn := 1.0 - .12 * wet * (1.0 - on); fast = minf(fast, lerpf(5.0, 1.9, smoothstep(.10, .30, r)) * man._beat) * worn; ask = ask.normalized() * fast
	# across a current he turns half against it and goes sideways, a little down the stream
	var pull := kd * c.length_squared() / maxf(grip, 1.0); var against := smoothstep(.12, .55, pull)
	_balked = _balked + dt if pull > .3 and _asked.length() > .2 and fast < .1 else maxf(0.0, _balked - dt * .3)
	if _balked > 3.0 and dares: ask = _asked.normalized() * .35; fast = .35
	if against > .01 and is_nan(_face) and fast > .02:
		var to := ask.normalized(); var up := -c.normalized(); var side := to - up * to.dot(up)
		if to.dot(up) > -.75 and side.length() > .3:
			man.face = lerp_angle(atan2(to.x, to.z), atan2(up.x, up.z), .62 * against); ask = ask.limit_length(lerpf(1.6, .55, against) * man._beat); ask = (ask + c.normalized() * .05 * against).limit_length(ask.length())
	elif against > .01 and is_nan(_face) and man.go.length() < .3: man.face = atan2(-c.x, -c.z)
	man.want = ask
	# what the water does to him: he leans against what lasts, and gives way to what comes at once
	var u := man._v - c; _force = -u * u.length() * kd; var hips := man._tall(); var need := -_force / maxf(kg * 9.81 * man.heavy, 1.0) * hips
	var to_ := need.limit_length(LEAN * hips); lean += (to_ - lean) * (1.0 - exp(-dt * 3.2)); lean.y = 0.0
	var meets := man.go - c; var left := (-meets * meets.length() * kd + lean / hips * kg * 9.81 * man.heavy) / kg; left.y = 0.0
	man.go += left.limit_length(9.0) * dt; var extra := man.go - man._v; extra.y = 0.0; man.go -= extra * minf(.5, kd * .9 / kg * dt)
	man._danger = maxf(man._danger, .30 * smoothstep(.7, 1.0, need.length() / (LEAN * hips)))
	var lost := need.length() > LEAN * hips * 1.02 or kd * c.length_squared() > HOLDS * man.heavy * kg * 9.81
	_gone = _gone + dt if lost else maxf(0.0, _gone - dt * 2.0)
	if _gone > .7:
		_gone = 0.0; notes.swept += 1; man.go += c * .5
		if r > .7: _begin_swim(man)
		else: man._fall("swept off his feet")


## After he walked: the pose of a man in water
func shape(man: LivingMover, dt: float, _firm: PackedFloat32Array) -> void:
	if man.state == LivingMover.State.ON and man.posture == LivingMover.Posture.UPRIGHT and way == Way.WADE and man._p.size() == B.COUNT: _waded(man, depth / man._size, dt)
	elif way != Way.WADE: lean = lean.move_toward(Vector3.ZERO, dt * .5)
	if way == Way.DRY and man.state == LivingMover.State.ON and man._p.size() == B.COUNT:
		if lean.length() > .001: _tip_over(man, lean)
		_wiped(man, dt)
	if man._p.size() == B.COUNT: _smooth(man, dt); _off_the_wall(man, dt)
	if depth > .0 or float(surface.call(man.body.points[B.HIP_L].x, man.body.points[B.HIP_L].z)) > man.body.points[B.ANK_L].y: _loose(man, dt)


## All of him tips from the ankles
func _tip_over(man: LivingMover, by: Vector3) -> void:
	var p := man._p; var base := man.at.y; var hips := man._low
	for q in B.COUNT:
		if q >= B.KNE_L and q <= B.TOE_R: continue
		var h := clampf((p[q].y - base) / hips, 0.0, 1.9); p[q] += by * h - Vector3.UP * (by.length_squared() / hips * .5) * minf(h, 1.0)
	man._p = p
	for e in 2:
		var pole := p[B.KNE_L + e] - (p[B.HIP_L + e] + p[B.ANK_L + e]) * .5; var toe := p[B.TOE_L + e] - p[B.ANK_L + e]; man._shin(e, p[B.ANK_L + e], pole.normalized() * .5 + man._facing()); man._p[B.TOE_L + e] = man._p[B.ANK_L + e] + toe


func _waded(man: LivingMover, r: float, dt: float) -> void:
	var f := man._facing(); var l := man._left(); var s := clampf(man._t / maxf(man._long, .05), 0.0, 1.0) if man._stepping else 0.0; var size := man._size; var level: float = surface.call(man.at.x, man.at.z)
	# he bounces from step to step, lighter the deeper he is in
	var hop := _at("bounce", r) * size * sin(s * PI) * smoothstep(.1, .5, man._v.length() / man._beat) * (1.0 - .7 * maxf(man.wounds[4], man.wounds[5])); var toes := smoothstep(.95, 1.25, r) * .06 * size; var up := hop + toes
	if up > .001:
		for q in B.KNE_L: man._p[q].y += up
		man._p[B.TIP].y += up
		for e in 2:
			var tip := man._p[B.TOE_L + e]; var ank := man._p[B.ANK_L + e] + Vector3.UP * minf(up, .13 * size); man._shin(e, ank, f + l * (1.0 - 2.0 * e) * .15); ank = man._p[B.ANK_L + e]
			var d := tip - ank; man._p[B.TOE_L + e] = ank + d.normalized() * B.TOE.length()
	# feet come up first, then forward, then down: the shin goes in and out of the water steeply
	var e_ := 1 - man._stand
	if man._stepping and _high[e_] and man._air[e_] > .02:
		var back := sin(s * PI) * .10 * size; man._shin(e_, man._p[B.ANK_L + e_] - f * back * (1.0 - s), f + l * (1.0 - 2.0 * e_) * .15)
		var a := man._p[B.ANK_L + e_]; man._p[B.TOE_L + e_] = a + (f + Vector3.DOWN * lerpf(.9, .1, s)).normalized() * B.TOE.length()
	_tip_over(man, lean)
	# the trunk turns against the legs, and the arms help
	var swing := clampf((man._foot[0] - man._foot[1]).dot(f) / (.5 * size), -1.0, 1.0) if man._stepping else 0.0; var mid := (man._p[B.SHO_L] + man._p[B.SHO_R]) * .5; var turn := Basis(Vector3.UP, _at("twist", r) * swing)
	for q: int in [B.SHO_L, B.SHO_R, B.ELB_L, B.ELB_R, B.HAN_L, B.HAN_R]: man._p[q] = mid + turn * (man._p[q] - mid)
	var arms := smoothstep(.10, .55, r); var skim := smoothstep(.72, 1.0, r); var scull := smoothstep(1.0, 1.22, r); var chest := B._torso(man._p, false)
	for e in 2:
		var side := 1.0 - 2.0 * e; var able := 1.0 - smoothstep(.1, .5, man.wounds[e]); var sho := man._p[B.SHO_L + e]; var wide := _at("out", r) * size; var sweep := _at("sweep", r) * size
		if able <= 0.0 or arms <= 0.0: continue
		var beat := swing * side; var round_ := _t * TAU / 1.25 + e * PI * .15
		# held out for balance; at the surface; sculling below it
		var hand := sho + l * side * wide * .8 + f * (.14 * size - sweep * beat) - Vector3.UP * (.34 + .05 * beat) * size
		var flat := sho + l * side * wide * .62 + f * (.30 * size - sweep * beat * 1.1); flat.y = maxf(level + (.05 + .03 * absf(beat)) * size, sho.y - .40 * size)
		var stir := sho + l * side * (.36 + .14 * cos(round_)) * size + f * (.30 + .10 * sin(round_)) * size; stir.y = level - (.10 + .04 * sin(round_ * 2.0)) * size
		hand = hand.lerp(flat, skim).lerp(stir, scull); hand += l * side * man._danger * .12
		man._arm_to(e, hand, l * side + Vector3.UP * lerpf(-.5, .35, skim) - f * .5, arms * able * (1.0 - .8 * _hold_of(man, e)))
	_gasps(man, dt, mid); _wiped(man, dt)


## How much this hand is needed at what hurts
func _hold_of(man: LivingMover, e: int) -> float:
	var spare := 0 if man.wounds[0] < .3 else 1
	return man.k.get("hold", 0.0) * maxf(man.wounds[3], man.wounds[2]) * float(e == spare) * .8


## Out of breath: the chin goes up and the chest heaves
func _gasps(man: LivingMover, _dt: float, mid: Vector3) -> void:
	if gasp <= 0.0: return
	var h := gasp * (.5 + .5 * sin(_t * 7.5)); var f := man._facing(); man._p[B.HEAD] = mid + (man._p[B.HEAD] - mid).slerp((Vector3.UP - f * .25).normalized() * man._neck, .45 * gasp)
	for q: int in [B.SHO_L, B.SHO_R, B.HEAD]: man._p[q].y += h * .022 * man._size


## Once he stands safely he wipes the water from his eyes
func _wiped(man: LivingMover, dt: float) -> void:
	if _wipe < 0.0 or _wipe > 1.5 or way == Way.SWIM or depth > 1.05 * man._size or man.state != LivingMover.State.ON or man.posture != LivingMover.Posture.UPRIGHT: return
	_wipe += dt; var e := 1 if man.wounds[1] < .3 else 0
	if man.wounds[e] >= .3: return
	var x := smoothstep(0.0, .45, _wipe) * smoothstep(1.5, 1.05, _wipe); var c := B._torso(man._p, false); var side := 1.0 - 2.0 * e; var down := smoothstep(.45, 1.0, _wipe)
	man._arm_to(e, man._p[B.HEAD] + man._facing() * .16 * man._size + c.x * side * .03 + Vector3.UP * lerpf(.10, -.06, down) * man._size, c.x * side - Vector3.UP * .4, x)


## Whatever he did before runs out softly in what he does now
func _smooth(man: LivingMover, dt: float) -> void:
	if _new or _off.size() != B.COUNT:
		if _off.size() != B.COUNT: _off.resize(B.COUNT); _off_v.resize(B.COUNT)
		if _new: for q in B.COUNT: _off[q] = man.body.points[q] - man._p[q]; _off_v[q] = (man.body._v[q] - (_vel if way == Way.SWIM else man.go)).limit_length(3.0)
		_new = false
	if _off[0].length_squared() + _off[B.HAN_L].length_squared() + _off[B.ANK_L].length_squared() + _off[B.ANK_R].length_squared() + _off[B.HAN_R].length_squared() < 1e-6: return
	var w := 6.0; var e := exp(-w * dt)
	for q in B.COUNT:
		var x := _off[q]; var b := _off_v[q] + x * w; _off[q] = (x + b * dt) * e; _off_v[q] = (_off_v[q] - b * w * dt) * e; man._p[q] += _off[q]


## Climbing out he goes round the edge, not through it: hands and feet stay before the bank until they are over it
func _off_the_wall(man: LivingMover, dt: float) -> void:
	_bank = 1.5 if way == Way.CLIMB or way == Way.SWIM and _asked.length() > .05 and _wall_ahead(man, 1.4) else maxf(0.0, _bank - dt)
	if _bank <= 0.0 or way == Way.SWIM and _bank < 1.5: return
	for q in WALLED:
		var past: float = (man._p[q] - _lip).dot(_in) + .14 * man._size; var may: float = maxf(0.0, (man._p[q].y - _lip.y - .04 * man._size) * 4.0)
		if past > may and past < 1.0 * man._size: man._p[q] -= _in * (past - may)


# ---------------------------------------------------------------- swimming

func _begin_swim(man: LivingMover) -> void:
	var p := man.body.points; way = Way.SWIM; _new = true; _rise = 0.0; _gone = 0.0; var f := B._torso(p, false)
	if man.state != LivingMover.State.ON and man.state != LivingMover.State.AIR and Vector2(f.z.x, f.z.z).length() > .3: man.yaw = atan2(f.z.x, f.z.z)
	man.state = LivingMover.State.ON
	if man.posture != LivingMover.Posture.UPRIGHT: _posture = man.posture; man.posture = LivingMover.Posture.UPRIGHT; man._mixed_for = []; man._learn()
	man.at = LivingMover._flat_((p[B.HIP_L] + p[B.HIP_R]) * .5); man.at.y = man._y(man.at); _y = (p[B.HIP_L].y + p[B.HIP_R].y) * .5; _vel = man.body.going(); _pitch = clampf(acos(clampf(f.y.y, -1.0, 1.0)) * (1.0 if f.y.dot(man._facing()) > 0.0 else -1.0), -1.2, 1.5); _pitch_v = 0.0; _roll = 0.0; _ph = .62; _go = 0.0; _was = PackedVector3Array(); man._stepping = false; man._leap = -1.0; man._danger = 0.0; lean = Vector3.ZERO; man._pitch = 0.0; man._roll = 0.0


func _end_swim(man: LivingMover) -> void:
	way = Way.WADE; _new = true; man.at.y = man._y(man.at); man._mixed_for = []; man._learn(); man._settle(); man._low = clampf(_y - man.at.y, .5 * man._tall(), man._tall() + .1); man._low_v = clampf(_vel.y, -.5, .5); man.go = Vector3(_vel.x, 0, _vel.z).limit_length(.9); man._v = man.go; man._floor = man.at.y; man._pitch = clampf(_pitch, 0.0, .5); man._since = 0.0; man.body.held = B.HELD; _share = .6


## Between points in time, round and round: where a hand or foot is at `x`, 0 to 1. `l`: [time, place]
static func _path(l: Array, x: float) -> Vector3:
	var n := l.size(); x = fposmod(x, 1.0); var i := n - 1
	for q in n: if l[q][0] <= x: i = q
	if x < l[0][0]: i = n - 1; x += 1.0
	var at := func(q: int) -> float: return l[posmod(q, n)][0] + floorf(float(q) / n)
	var a: Vector3 = l[i][1]; var b: Vector3 = l[(i + 1) % n][1]; var t0: float = at.call(i); var t1: float = at.call(i + 1); var h := maxf(t1 - t0, .001)
	var ma: Vector3 = (b - l[posmod(i - 1, n)][1]) / maxf(t1 - at.call(i - 1), .001); var mb: Vector3 = (l[(i + 2) % n][1] - a) / maxf(at.call(i + 2) - t0, .001); var s := clampf((x - t0) / h, 0.0, 1.0)
	# where he holds still he holds still
	if a.distance_to(b) < .03: ma = Vector3.ZERO; mb = Vector3.ZERO
	elif a.distance_to(l[posmod(i - 1, n)][1]) < .03: ma = Vector3.ZERO
	elif b.distance_to(l[(i + 2) % n][1]) < .03: mb = Vector3.ZERO
	return a * (2.0 * s * s * s - 3.0 * s * s + 1.0) + ma * h * (s * s * s - 2.0 * s * s + s) + b * (3.0 * s * s - 2.0 * s * s * s) + mb * h * (s * s * s - s * s)


func _swim(man: LivingMover, dt: float, _firm: PackedFloat32Array) -> void:
	man.body.held = .75; var size := man._size; var kg := _kilos(man); var hips := Vector3(man.at.x, _y, man.at.z); var level: float = surface.call(hips.x, hips.z); var c := _flows(hips); var w := man.wounds; var d := depth / size
	var ask := _asked; ask.y = 0.0; var fast := ask.length(); var f := man._facing(); var kick: Dictionary = tune.stroke; var tread: Dictionary = tune.tread; var dog: Dictionary = tune.paddle
	# he wants to get where he wants to go, not where the stream takes him: he aims against it
	if fast > .05 and c.length() > .05: var off := (c - ask.normalized() * c.dot(ask.normalized())) * .8; ask = (ask.normalized() * .75 - off.limit_length(.5)).normalized() * fast
	var sunk := level - man.body.points[B.HEAD].y; _sunk = sunk
	var down := under if air > .28 else 0.0
	var turn := wrapf((atan2(ask.x, ask.z) if fast > .05 else man.yaw) - man.yaw, -PI, PI)
	man.yaw += clampf(turn * 2.0, -1.3, 1.3) * dt * smoothstep(0.0, .5, 1.0 - absf(sunk) * .0); f = man._facing()
	var wants_go := smoothstep(.10, .45, fast) * smoothstep(1.5, .7, absf(turn)) * (0.0 if sunk > .45 and down <= 0.0 or gasp > .25 and _go < .5 or gasp > .55 else 1.0)
	# where he can stand he gets his feet down
	var ground := man._y(hips); var stands := d < (.35 if _too_strong(man) else 1.17) and down <= 0.0
	if stands or gasp > .55 and down <= 0.0: wants_go = 0.0
	_go = move_toward(_go, wants_go, dt / 1.1); var hurt := maxf(maxf(w[2], w[3]), minf(w[0], w[1])); _dog = move_toward(_dog, 1.0 if hurt > .5 or tired > .6 else 0.0, dt)
	var one := clampf(maxf(w[0], w[1]) - minf(w[0], w[1]), 0.0, 1.0) * (1.0 - _dog); var good := 0 if w[0] < w[1] else 1
	# how he lies in the water
	var lies := lerpf(kick.pitch, dog.pitch, _dog); var steep := clampf((down - sunk) * 1.4, -1.0, 1.0) if down > 0.0 or sunk > .5 and down > 0.0 else 0.0
	if down > 0.0: lies = 1.45 + steep * .75
	elif sunk > .35: lies = .35
	var pitch := lerpf(tread.pitch, lies, smoothstep(0.0, 1.0, _go)); var pulls := sin(clampf(_ph / kick.pull, 0.0, 1.0) * PI) * _go * (1.0 - _dog)
	pitch -= .32 * one * _go * float(down <= 0.0) + pulls * kick.rise * float(down <= 0.0); _pitch_v += ((pitch - _pitch) * 14.0 - _pitch_v * 6.6) * dt; _pitch += _pitch_v * dt
	var roll := (.60 * one * _go * (2.0 * good - 1.0) if one > .3 else 0.0) + _dog * _go * .12 * sin(_tr * TAU); _roll += (roll - _roll) * minf(1.0, dt * 3.0)
	# time goes by faster when he has to work harder
	var low := clampf((sunk + .06) * 3.0, -.3, .8) if down <= 0.0 else 0.0; var eager := clampf(.75 + .25 * fast / .9, .8, 1.2) * (1.0 - .2 * hurt) * (1.0 - .2 * tired)
	_ph = fposmod(_ph + dt / (float(kick.time) * man._beat) * eager * (1.0 + maxf(low, 0.0) * .4), 1.0); _tr = fposmod(_tr + dt / (lerpf(tread.time, dog.time, _dog * _go) * man._beat) * (1.0 + low * .45), 1.0)
	var rib := Basis(Vector3.UP, man.yaw) * Basis(Vector3.BACK, _roll) * Basis(Vector3.RIGHT, _pitch); var pel := Basis(Vector3.UP, man.yaw) * Basis(Vector3.BACK, _roll) * Basis(Vector3.RIGHT, lerpf(_pitch * .8, _pitch + .05 * _go + pulls * .10, _go))
	# the face comes out for a breath with the pull, and goes in when he glides
	var glide := smoothstep(.55, .72, _ph) * smoothstep(1.02, .95, _ph) * _go * (1.0 - _dog) * (1.0 - one) * (1.0 - w[2]); var nod := .05 + glide * .55 + (_pitch * .55 if down > 0.0 else 0.0) - gasp * .3 - _go * .10 * _dog - .30 * one * _go
	if _go < .98:
		var kicks := _tr * TAU; var some := (1.0 - _go) * (1.0 - _dog * .5); rib = Basis(Vector3.UP, .17 * sin(kicks + .4) * some) * rib * Basis(Vector3.BACK, .11 * sin(kicks) * some) * Basis(Vector3.RIGHT, .07 * sin(kicks * 2.0) * some); pel = Basis(Vector3.UP, -.20 * sin(kicks) * some) * pel * Basis(Vector3.BACK, -.15 * sin(kicks + .3) * some)
	man._trunk(hips + Vector3.UP * .022 * size * sin(_tr * TAU * 2.0) * (1.0 - _go), pel, rib, Basis(Vector3.UP, man.yaw) * Basis(Vector3.BACK, _roll * .35) * Basis(Vector3.RIGHT, nod))
	var arm := (man._arm[0] + man._arm[1]); var leg := (man._leg[0] + man._leg[1])
	for e in 2:
		var side := 1.0 - 2.0 * e; var out := Vector3(side, 1, 1); var sho := man._p[B.SHO_L + e]; var hip := man._p[B.HIP_L + e]; var bad := smoothstep(.2, .7, w[e])
		var tp := _tr * TAU + e * PI
		# hands: the stroke, the paddle and the scull
		var far := _path(_hands(kick), _ph); var pad := _path([[0.0, Vector3(.04, .85, .30)], [.30, Vector3(.04, .42, .30 + dog.deep)], [.55, Vector3(.10, .02, .42)], [.80, Vector3(.05, .42, .22)]], _tr + e * .5)
		var to := sho + rib * (far.lerp(pad, _dog) * out) * arm
		if one > .3 and e == good: to = sho + rib * (_path([[0.0, Vector3(.10, .95, .10)], [.18, Vector3(.20, .60, .45)], [.36, Vector3(.10, -.10, .55)], [.55, Vector3(.05, .20, .35)], [.72, Vector3(.08, .93, .12)]], _ph) * out) * arm
		var st := _t * TAU / float(tread.scull) / man._beat; var hand := sho + Basis(Vector3.UP, man.yaw) * (Vector3((.42 + tread.sweep * 1.2 * cos(st + e * .5)) * side, 0, .58 + .12 * sin(st + e * .5)) * arm); hand.y = minf(level - (tread.deep * .6 + .06 * sin(st + e * .5)) * size, sho.y - .12 * size)
		if sunk > .15: hand = sho + rib * (Vector3((.75 - .45 * cos(st * .6)) * side, .55 * cos(st * .6) - .1, .25) * arm)
		if maxf(w[0], w[1]) > .3 and e == good and hurt > .5: hand = hand.lerp(sho + rib * Vector3(.2 * side, -.4, .5) * arm, .0)
		to = hand.lerp(to, smoothstep(0.0, 1.0, _go)); man._reach_(e, to, rib.x * side - rib.y * .3 - rib.z * .25 * _go)
		if bad > 0.0: man._arm_to(e, sho + rib * Vector3(-side * .16, -.42, .32) * size * .8, rib.x * side - rib.y, bad)
		man._flat[e] = 0.0
		# legs
		var lame := smoothstep(.2, .7, w[4 + e]); var frog := _path(_feet(kick), _ph)
		if one > .3: # a scissor kick, lying half on his side
			frog = _path([[0.0, Vector3(.06, -.96, .0)], [.28, Vector3(.06, -.95, .0)], [.48, Vector3(.10, -.50, .10)], [.60, Vector3(.10, -.80, .42 * (1.0 if e != good else -.45))], [.74, Vector3(.06, -.96, .0)]], _ph)
		var beat := _path([[0.0, Vector3(.08, -.82, dog.kick * 1.1)], [.45, Vector3(.08, -.98, -.05)], [.72, Vector3(.10, -dog.low, -dog.kick)]], _tr + e * .5); var foot := frog.lerp(beat, _dog) * out
		var egg := Vector3((tread.open + tread.kick * cos(tp * side)) * side, -tread.low - .15 * sin(tp * side + .6), .14 + tread.kick * sin(tp * side) * side)
		foot = egg.lerp(foot, smoothstep(0.0, 1.0, _go)); foot = foot.lerp(Vector3(.08 * side, -.985, .02 + .03 * sin(_t * 2.0)), lame); var ank := hip + pel * foot * leg; var gy := man._y(ank)
		if ank.y < gy + man._sole: ank.y = gy + man._sole
		man._shin(e, ank, pel.z * 1.0 + pel.x * side * lerpf(.85, lerpf(1.3 * smoothstep(.98, .6, foot.length()), .2, _dog), _go) * (1.0 - lame * .7))
		var flex := smoothstep(.95, .6, foot.length()) * (1.0 - _dog * _go) * (1.0 - lame); var shin := (man._p[B.ANK_L + e] - man._p[B.KNE_L + e]).normalized(); man._toe(e, (shin * lerpf(1.0, .1, flex) + pel.z * lerpf(.25, 1.0, flex) + pel.x * side * .5 * flex).normalized(), 0.0)
	man._tip(); _push(man, dt, fast, down, sunk, low, c, kg)
	# out onto the bank, or down on his feet
	if fast > .05 and _wall_ahead(man, 1.0) and absf(turn) < .6 and sunk < .1: _begin_climb(man); return
	if stands and _pitch < .5 and _y - ground > .60 * size and gasp < .8: _end_swim(man)


func _hands(k: Dictionary) -> Array:
	var pull: float = k.pull; return [[0.0, Vector3(.08, .97, .10)], [pull * .45, Vector3(k.wide, .66, .10 + k.deep * .5)], [pull * .8, Vector3(k.wide * .72, .16, .12 + k.deep * .72)], [pull * 1.08, Vector3(.10, .10, .42)], [maxf(k.hands, pull * 1.08 + .1), Vector3(.07, .90, .16)], [maxf(k.hands, pull * 1.08 + .1) + .12, Vector3(.07, .97, .10)]]


func _feet(k: Dictionary) -> Array:
	var a: float = k.back; var b: float = maxf(k.kick, a + .10); var s: float = k.snap; return [[0.0, Vector3(-.055, -.997, 0)], [a * .7, Vector3(-.055, -.997, 0)], [b, Vector3(.30, -.44, -.02)], [b + s * .45, Vector3(k.frog, -.70, .0)], [minf(b + s, .93), Vector3(-.055, -.997, 0)]]


## Water carries, brakes and drives him: all of it from how his limbs move
func _push(man: LivingMover, dt: float, fast: float, down: float, sunk: float, low: float, c: Vector3, kg: float) -> void:
	var p := man._p
	if _was.size() != B.COUNT: _was = p.duplicate(); for q in B.COUNT: _was[q] = p[q] - _vel * dt
	var v := PackedVector3Array(); v.resize(B.COUNT); for q in B.COUNT: v[q] = ((p[q] - _was[q]) / dt).limit_length(6.0)
	_was = p.duplicate(); var o := soak(man, p, v); _share = o.up; var force: Vector3 = o.force; var watts: float = o.watts; var size := man._size; var level: float = o.level; var f := man._facing()
	# which way his hands and feet push: on, and up as much as he needs
	var up := clampf((sunk + .10) * 5.0, 0.0, 1.0) if down <= 0.0 else 0.0; var dir := (f * _go * float(fast > .05) + Vector3.UP * lerpf(1.0, .35 + .5 * absf(_roll), _go) * up).normalized()
	if down > 0.0: dir = Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, _pitch) * Vector3.UP
	for e in 4:
		var q := (B.HAN_L if e < 2 else B.ANK_L) + e % 2; var wound := man.wounds[e if e < 2 else e + 2]; var sub := clampf((level - p[q].y) / .08 + .5, 0.0, 1.0)
		var u := (v[q] if e < 2 else (v[q] + v[B.TOE_L + e % 2]) * .5) - c; var b := _blade(u, dir, (HAND if e < 2 else FOOT) * size * size * sub * (1.0 - smoothstep(.2, .7, wound))); force += b; watts += absf(b.dot(u))
	work = lerpf(work, watts, minf(1.0, dt * 3.0)); _force = force
	var a := force / (kg * 1.08) + Vector3.UP * 9.81 * (_share - 1.0) / 1.08; _vel += a.limit_length(60.0) * dt
	if gasp <= 0.0 and work > 90.0: tired = minf(1.0, tired + dt * .004)
	_y += _vel.y * dt; man.go = Vector3(_vel.x, 0, _vel.z); man.at += man.go * dt; man.at = man._keep_out(man.at); _vel.x = man.go.x; _vel.z = man.go.z
	# steep banks stop him, and the ground carries him: he pushes off from it
	var low_ := man._y(man.at) + lerpf((man._leg[0] + man._leg[1]) * (.86 if _pitch < .8 and depth < 1.2 * size else .62) + man._sole, .16, clampf(_pitch / 1.3, 0.0, 1.0))
	for q: float in [.22, .34]:
		for s: Vector3 in [f, -f, man._left(), -man._left()]:
			var t := man.at + s * q * size
			if man._y(t) > maxf(_y - .25 * size, man._y(man.at) + .5): var into := man.go.dot(s); if into > 0.0: man.go -= s * into; man.at -= s * minf(dt * .6, .01); _vel.x = man.go.x; _vel.z = man.go.z
	if _y < low_: _vel.y = maxf(_vel.y, (low_ - _y) * 6.0 + (.9 if sunk > .3 and _pitch < .7 else 0.0)); _y = lerpf(_y, low_, .25)
	man.at.y = man._y(man.at); man._low = _y - man.at.y; man._v = man.go; man._on = [false, false, false, false]; man._floor = man.at.y; man._since = 0.0


# ---------------------------------------------------------------- out over an edge

func _begin_climb(man: LivingMover) -> void:
	if way != Way.SWIM: _pitch = man._pitch; _y = man.at.y + man._low
	way = Way.CLIMB; _new = true; notes.climbs += 1; _since = 0.0; var g := man._y(_lip + _in * .3)
	_lip = Vector3(_lip.x, g, _lip.z); _from = Vector3(man.at.x, _y, man.at.z); _from_pitch = _pitch; _go = 0.0


## Hands on the edge, a dip, a heave with a kick, the hips over it, a knee, and up
func _climb(man: LivingMover, dt: float, _firm: PackedFloat32Array) -> void:
	man.body.held = .5; var size := man._size; var hurt := 0.0; for q in man.wounds: hurt = maxf(hurt, q)
	_since += dt / (man._beat * (1.0 + .45 * hurt + .3 * tired)); var t := _since; var n := _in; var began := t; var want := atan2(n.x, n.z); man.yaw += wrapf(want - man.yaw, -PI, PI) * minf(1.0, dt * 5.0); var level: float = surface.call(_from.x, _from.z)
	# hips: seconds, how far before the edge, how high over it, how far he bends forward
	var start := _from - _lip; var before := start.dot(n); var late := clampf(-before - .4, 0.0, .6); t -= late; var line: Array = [[-late, before, start.y, _from_pitch], [.55, -.30 * size, minf(level - _lip.y - .46 * size, -.35 * size), .10], [.85, -.31 * size, minf(level - _lip.y - .60 * size, -.45 * size), .02], [1.55, -.23 * size, .02 * size, .80], [2.0, -.10 * size, .16 * size, 1.15], [2.6, .10 * size, .42 * size, .95], [3.1, .22 * size, .50 * size, .55]]
	var h := line[-1] as Array; for q in line.size() - 1: if t < line[q + 1][0]: var a: Array = line[q]; var b: Array = line[q + 1]; var s := smoothstep(0.0, 1.0, (t - a[0]) / (b[0] - a[0])); h = [0, lerpf(a[1], b[1], s), lerpf(a[2], b[2], s), lerpf(a[3], b[3], s)]; break
	var l := man._left(); var side_off := (_from - _lip).dot(l); var mid := _lip + l * side_off; var hips: Vector3 = mid + n * h[1]; hips.y = _lip.y + h[2]; var was := Vector3(man.at.x, _y, man.at.z); _y = hips.y
	man.at = LivingMover._flat_(hips); man.at.y = man._y(man.at); man.go = (hips - was) / dt; _vel = man.go; man.go.y = 0.0; man._low = hips.y - man.at.y; _pitch = h[3]
	man._trunk(hips, Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, _pitch * .55), Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, _pitch), Basis(Vector3.UP, man.yaw) * Basis(Vector3.RIGHT, .1 - gasp * .3)); var f := man._facing(); var lead := 0 if man.wounds[4] <= man.wounds[5] else 1
	for e in 2:
		var side := 1.0 - 2.0 * e; var put := mid + l * side * .24 * size + n * .10 * size + Vector3.UP * .05; put = put.lerp(put + n * .25 * size, smoothstep(1.9, 2.5, t)); var able := 1.0 - smoothstep(.2, .6, man.wounds[e])
		man._reach_(e, put, -f * .8 + l * side * .6 + Vector3.UP * .2)
		if able < 1.0: man._arm_to(e, man._p[B.SHO_L + e] + (f * .2 - l * side * .14 - Vector3.UP * .35) * size, l * side, 1.0 - able)
		man._flat[e] = able * smoothstep(.45, .6, t)
		if began < .45: man._arm_to(e, put + Vector3.UP * .10 * size - n * .12 * size, -f * .8 + l * side * .6, 1.0 - smoothstep(.2, .45, began))
		# the legs kick, then one knee comes over the edge and the other after it
		var kick := sin(t * 9.0 + e * PI) * .16 * smoothstep(.4, .8, t) * smoothstep(2.0, 1.5, t); var hang := man._p[B.HIP_L + e] + (Vector3.DOWN * .84 - n * (.10 + .30 * smoothstep(1.2, 1.7, t)) + f * kick + l * side * .05) * size
		var over := smoothstep(1.75, 2.35, t) if e == lead else smoothstep(2.25, 2.95, t); var knee := mid + l * side * .12 * size + n * (.30 if e == lead else .14) * size + Vector3.UP * .07 * size
		# up first, and only then over it
		var hip := man._p[B.HIP_L + e]; man._shin(e, hang, f + l * side * .25 + Vector3.DOWN * .4); var kn := man._p[B.KNE_L + e]; var shank := (hang - kn).normalized().slerp((-n + Vector3.DOWN * .06).normalized(), smoothstep(0.0, .7, over)); var on := smoothstep(.3, 1.0, over)
		kn = Vector3(lerpf(kn.x, knee.x, on), lerpf(kn.y, knee.y + sin(over * PI) * .10 * size, smoothstep(0.0, .55, over)), lerpf(kn.z, knee.z, on)) + l * side * sin(over * PI) * .14 * size; kn = hip + (kn - hip).normalized() * man._leg[0]
		if over > .3: kn.y = maxf(kn.y, man._y(kn) + .07 * size); shank.y = maxf(shank.y, (man._y(kn + shank * man._leg[1]) + .06 * size - kn.y) / man._leg[1])
		man._p[B.KNE_L + e] = kn; man._p[B.ANK_L + e] = kn + shank.normalized() * man._leg[1]
		var shin := (man._p[B.ANK_L + e] - man._p[B.KNE_L + e]).normalized(); man._toe(e, (shin * .7 + f * .4 * (1.0 - over)).normalized(), 0.0)
	man._tip()
	if t >= 3.1: way = Way.DRY; man.state = LivingMover.State.ON; man.at.y = man._y(man.at); man.go = Vector3.ZERO; man._v = Vector3.ZERO; man._way = [["kneel", .45], ["upright", .8]]; man.body.held = B.HELD; man._begin(); _new = true
