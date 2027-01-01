class_name BranchSense
extends LivingSense
## Sees what hangs or stands in his way, judges whether it gives, and gets past it without stopping: lifts a branch
## over his head or presses it aside with the better hand, parts a curtain or reeds, pushes a light door, runs
## through with his forearm before his face. Under a beam he ducks, or he goes round it. What he does not see
## hits him, and he flinches.
##
##     var sense := BranchSense.new(); sense.things = [BendyThing.branch(..)]; man.senses.append(sense)
##
## He judges by what can be seen (how thick, how long, how it is made) and by what his hand feels. He never asks a
## thing whether it gives. The numbers in START are learned: training/branches_train.gd, branches.json.

enum Way { NONE, UP, ASIDE, PART, GUARD, DUCK, TURN, AROUND, STOP }

const B := preload("res://addons/living_bodies/living_body.gd")
const LEARNED := "res://addons/living_bodies/senses/branches.json"
const SIDE := .36236                     ## cos 1.2, as wide as sees() looks
const FAR := 5.0                        ## how far he sees a twig, metres
const NOTICE := .20                     ## seconds until he knows what he sees
const STRONG := 75.0                    ## newtons he is ready to push with one arm while he walks
const RUNS := 1.9                       ## metres a second from which there is no time for a hand
const BACK := -2.5                      ## how hard he wants back from what does not give, while he still goes on: shares of his speed
const LIFTS := .12                      ## how far his forearm throws a high branch up as he runs in under it, metres
const SOLID := 60.0                      ## so much force without giving, and he knows at once, newtons
const DEEP := .62                       ## how far he can lower his head and still walk, metres for a man of LEG
## Lengths are shares of his arm unless it says otherwise
const START := {
	lead = .60,                         ## seconds before it is at arm's length his hand starts
	quick = 12.0,                       ## how hard he pulls his hand to where it should be, 1/s
	front = .72,                        ## how far before the shoulder his hand meets it
	press = .08,                        ## how far he pushes on beyond where it hung
	out = .55,                          ## how far beside the shoulder he takes it
	over = .10,                         ## how far over his head he lifts it, metres
	follow = .40,                       ## how far behind the shoulder his hand goes with it before he lets go
	slack = .10,                        ## room he leaves between its loose end and his body, metres
	slow = .85,                         ## share of his speed he keeps with a hand on it
	up_from = .78,                      ## from which share of his height on he lifts instead of pressing aside
	early = .55,                        ## seconds before a beam he begins to duck
	under = .07,                        ## room he leaves over his head, metres
	turn = .25,                         ## how far his shoulder goes with the hand, radians
	lean = .05,                         ## and how far he leans into it
	shield = .50,                       ## running: how far his forearm is before his face
	tuck = .16,                         ## running in under a branch: how far he lowers his head, metres
	toss = .20,                         ## how far his forearm then throws it up, metres
	meet = .48,                         ## and how far before his face that begins, metres
	rush = 1.4,                         ## and how much quicker his arm is then
	sink = 9.0,                         ## how fast he goes down and comes up, 1/s
	calm = 8.0,                         ## how fast trunk and hand come back, 1/s
}

var things: Array[BendyThing] = []      ## what is around him
var full: Array[bool] = [false, false]  ## this hand carries something: only the forearm is free
var n := {}                             ## the numbers he goes by
var log_ := { up = 0, aside = 0, part = 0, guard = 0, duck = 0, turn = 0, around = 0, stop = 0, flinch = 0, firm = 0 } ## what he did

var _mind := {}                         # thing -> what he thinks of it
var _job: Array[Dictionary] = [{}, {}]  # what each hand does
var _palm: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # where the hand is by now, as he sees it: left, up, ahead
var _fast: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _elbow: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
var _drop := Vector2.ZERO               # how far his head is down, and how fast it goes there
var _twist := Vector2.ZERO
var _tilt := Vector2.ZERO
var _face := [Vector2.ZERO, Vector2.ZERO]
var _startled := 9.0
var _from := 0.0                        # the side it hit him from
var _asked := Vector3.ZERO              # where he wanted to go before he saw it
var _gave := Vector3(INF, 0, 0)
var _tall := 1.8


func _init(numbers := {}) -> void:
	n = START.duplicate(); n.merge(numbers if numbers else known(), true)


## What was learned so far
static func known() -> Dictionary:
	if FileAccess.file_exists(LEARNED):
		var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEARNED))
		if o is Dictionary and o.has("numbers"): return o.numbers
	return {}


## What he is about to do with it, one word; "" while he does not mind it
func plan_for(thing: BendyThing) -> String:
	return Way.keys()[_mind[thing].way].to_lower() if _mind.has(thing) and _mind[thing].way != Way.NONE else ""


## Which hand is at it: 0 left, 1 right, -1 none
func hand_for(thing: BendyThing) -> int:
	for e in 2: if _job[e] and _job[e].thing == thing and not _job[e].back: return e
	return -1


## As he sees it: left, up from where he stands, ahead
static func _seen(man: LivingMover, p: Vector3) -> Vector3: var d := p - man.at; return Vector3(d.dot(man._left()), d.y, d.dot(man._facing()))
static func _there(man: LivingMover, q: Vector3) -> Vector3: return man.at + man._left() * q.x + Vector3.UP * q.y + man._facing() * q.z


func think(man: LivingMover, dt: float) -> void:
	if man.want != _gave: _asked = man.want
	if man.state != LivingMover.State.ON or man.dead: _drop_all(man); return
	_startled += dt; _tall = _height(man); var v := maxf(man.go.dot(man._facing()), man._v.dot(man._facing())); var slow := 1.0; var side := 0.0; var down := 0.0; var away := 0.0
	for t in things:
		var m := _notice(man, t, dt)
		if m.seen < NOTICE: continue
		var c := _seen(man, m.place)
		if m.way == Way.AROUND: _cross(man, t, m); c = _seen(man, m.place)
		elif m.way == Way.STOP: c = _cross(man, t, m)
		elif m.way == Way.NONE and m.get("again", 0.0) > 0.0: m.again -= dt; continue
		elif m.way == Way.NONE: c = _cross(man, t, m); m.again = .1 if t.rods.size() > 1 and (c == Vector3.INF or c.z > 2.8) else 0.0 # a bed of reeds not near his way: look again in a moment
		if m.past and c != Vector3.INF and c.z > 1.3 * man._size: m.past = false
		if m.way == Way.NONE and not m.past and c != Vector3.INF and c.z > -.15 and c.z < maxf(v, .3) * (float(n.lead) + .45) + _reach(man) * 1.3 + (0.0 if _soft(man, t, m, c) else 1.2): _decide(man, t, m, c, v)
		if not m.firm or m.knew < .15 or v < .05 or _drop.x > .03: m.knew += dt # he does not bend before he stands
		if m.way == Way.NONE: continue
		if c == Vector3.INF: m.way = Way.NONE; continue
		if c.z < -.9 * man._size and hand_for(t) < 0: m.way = Way.NONE; m.past = true; continue
		match m.way:
			Way.STOP: if c.z < .55 * man._size + v * .5 and _asked.dot(man._facing()) > .5 * _asked.length(): slow = 0.0 # away from it he may go
			Way.AROUND: side = _round(man, m, signf(m.shift)); slow = minf(slow, .85 if absf(side) < .10 or c.z > .8 else .4)
			Way.DUCK, Way.TURN, Way.UP: down = maxf(down, _duck(man, m, c, v) * (smoothstep(.15, .45, m.knew) if m.firm else 1.0)); if m.way == Way.TURN and c.z > -.2 and c.z < .8: away = m.from; slow = minf(slow, .7)
			Way.GUARD: if c.z > -.1: away = m.from * .4; down = maxf(down, clampf((_tall - m.low + float(n.under)) / man._size - LIFTS, n.tuck, .30) * man._size * smoothstep(.45 + v * .30, .35, c.z) * smoothstep(-.50, -.25, c.z)) if m.high else down
	for e in 2:
		if not _job[e]: continue
		_work(man, e, dt)
		if _job[e] and not _job[e].back and _job[e].way != Way.GUARD: slow = minf(slow, n.slow)
	# he shrinks from what hit him, and waits until he is low enough
	if _startled < .6: slow = minf(slow, .2); down = maxf(down, .22 * man._size)
	if down - _drop.x > .12 * man._size: slow = 0.0
	# off what does not give: a step back, or his head goes into it as he bends
	for m: Dictionary in _mind.values(): if m.firm and m.way in [Way.DUCK, Way.STOP] and _drop.x < _tall - m.low: var z := _seen(man, m.place).z; if z > 0.0 and z < .62 * man._size:
		slow = BACK if v > .05 else -.4
	down = clampf(down, 0.0, DEEP * man._size); slow = minf(slow, 1.0 - .55 * down / (DEEP * man._size)); _drop = _go_to(_drop, down, n.sink, dt)
	if _startled < .6: away = _from
	_look(man, away, dt)
	_gave = _asked * slow
	if side != 0.0: _gave = _gave.rotated(Vector3.UP, clampf(side * 5.0, -.8, .8))
	man.want = _gave
	if man.posture == LivingMover.Posture.UPRIGHT and _drop.x > .005: man._crouch = maxf(man._crouch, _bend(_drop.x / man._size).x)


func _drop_all(man: LivingMover) -> void:
	for e in 2:
		if _job[e]: _job[e].thing.let_go(man, e)
		_job[e] = {}; man.busy[e] = false
	_drop = Vector2.ZERO; _twist = Vector2.ZERO; _tilt = Vector2.ZERO; man.glance = Vector2.ZERO; _face = [Vector2.ZERO, Vector2.ZERO]


## A spring without a bounce: x where, y how fast
static func _go_to(q: Vector2, to: float, w: float, dt: float) -> Vector2:
	var u := (q.y + (to - q.x) * w * w * dt) / (1.0 + 2.0 * w * dt + w * w * dt * dt); return Vector2(q.x + u * dt, u)


## How high the top of his head is when he does nothing about it
func _height(man: LivingMover) -> float:
	if man.posture == LivingMover.Posture.UPRIGHT: return man._tall() + man._back + man._neck + .17 * man._size
	return man._p[B.HEAD].y - man.at.y + .17 * man._size + _drop.x if man._p.size() else .8 * man._size


func _reach(man: LivingMover) -> float: return man._arm[0] + man._arm[1] + BendyThing.PALM * man._size


# ---------------------------------------------------------------- seeing and judging

func _notice(man: LivingMover, t: BendyThing, dt: float) -> Dictionary:
	if not _mind.has(t): _mind[t] = { seen = 0.0, way = Way.NONE, firm = false, felt = 0.0, place = Vector3.ZERO, rod = 0, shift = 0.0, low = 9.0, high = false, left = 0.0, right = 0.0, from = 1.0, past = false, knew = 9.0 }
	var m: Dictionary = _mind[t]
	var face := t.force_on(man, "head"); var hit := face + t.force_on(man, "trunk")
	if face > 1.0 and _startled > 1.5 and hand_for(t) < 0 and m.way in [Way.NONE, Way.STOP]:
		_startled = 0.0; log_.flinch += 1
		for q in t.touched: if q.man == man and q.part == "head": var at := _seen(man, q.where); _from = -signf(at.x - _seen(man, man.body.points[B.HEAD]).x) if absf(at.x) > .01 else -1.0
	# what touches him he knows, a moment later
	if hit > 1.0 and m.seen < NOTICE: m.seen += dt * 1.5
	if m.seen >= NOTICE or t.hidden: return m
	var any := false
	# as sees(), but written out: a bed of reeds is 150 points
	var eye := man.body.points[B.HEAD]; var ahead := man.parts[B.Part.HEAD].basis.z.normalized(); var reach := FAR * (1.0 - .5 * man.wounds[2])
	for r in t.rods:
		for q in r.points:
			var way := q - eye; var long := way.length()
			if long < .3 or long < reach and ahead.dot(way) > SIDE * long: any = true; break
		if any: break
	m.seen = m.seen + dt if any else maxf(0.0, m.seen - dt); return m


## Where it crosses his way, as he sees it; INF: nowhere. Also remembers which rod, how low it hangs and the ends of it
func _cross(man: LivingMover, t: BendyThing, m: Dictionary) -> Vector3:
	var wide := man._sho + (.07 if t.rods.size() == 1 else .10) * man._size; var best := Vector3.INF; var least := 1e9; m.low = 1e9; m.left = -1e9; m.right = 1e9
	var ground := .50 * (man._leg[0] + man._leg[1]) if man.posture == LivingMover.Posture.UPRIGHT else .15 * man._size
	for i in t.rods.size():
		var r := t.rods[i]
		for j in BendyThing.JOINTS:
			for s in 4:
				var q := _seen(man, r.points[j].lerp(r.points[j + 1], (s + .5) / 4.0))
				if t.kind == BendyThing.Kind.DOOR: q.y = clampf(1.15 * man._size, t.low - man.at.y, t.high - man.at.y)
				if q.z < -.4 or q.z > FAR: continue
				m.left = maxf(m.left, q.x); m.right = minf(m.right, q.x)
				if absf(q.x) > wide or q.y < ground or q.y - r.thick[j] > _tall + .02: continue
				if absf(q.x) < .24 * man._size: m.low = minf(m.low, q.y - r.thick[j])
				var bad := absf(q.x) + absf(q.y - _tall * .8) * .3
				if bad < least: least = bad; best = q; m.rod = i
	if best != Vector3.INF: m.low = minf(m.low, best.y); m.place = _there(man, best)
	return best


## How hard he thinks it is to push there, newtons: by how thick it looks, and how far from where it is held
func _effort(man: LivingMover, t: BendyThing, m: Dictionary, c: Vector3) -> float:
	if t.rods.size() > 1: return 5.0
	if t.kind == BendyThing.Kind.DOOR: return 15.0
	var r: BendyThing.Rod = t.rods[m.rod]; var s := maxf(_there(man, c).distance_to(r.root), .15)
	return .35 * 3.0 * BendyThing.WOOD * PI * .25 * pow(r.thick[0], 4) / pow(s, 3) * .40 * man._size


func _soft(man: LivingMover, t: BendyThing, m: Dictionary, c: Vector3) -> bool: return not m.firm and _effort(man, t, m, c) < STRONG


## The next row behind this one, if there is one at arm's length already
func _next(man: LivingMover, t: BendyThing, m: Dictionary) -> BendyThing:
	var here := _seen(man, m.place).z; var best: BendyThing = null; var least := here + 1.0 * man._size
	for o in things:
		if o == t or o.rods.size() < 2 or not _mind.has(o) or _mind[o].seen < NOTICE: continue
		var z := _seen(man, o.rods[0].root).z; if z > here + .1 and z < least: least = z; best = o
	return best


func _able(man: LivingMover, e: int) -> bool: return man.wounds[e] < .5 and not (man.posture != LivingMover.Posture.UPRIGHT and man.wounds[1 - e] >= .3)


func _decide(man: LivingMover, t: BendyThing, m: Dictionary, c: Vector3, v: float) -> void:
	var root := _seen(man, t.rods[m.rod].root); var gives := _soft(man, t, m, c); var many := t.rods.size() > 1; var up := man.posture == LivingMover.Posture.UPRIGHT
	var side := signf(c.x) if many or absf(root.x) < .15 else signf(root.x); m.from = side if side else 1.0
	if gives:
		# the hand on the side where it is held: that way it folds away from him
		var e := 0 if m.from > 0.0 else 1; var runs := v > RUNS * man._beat; var free := [0, 1].filter(func(q: int) -> bool: return _able(man, q) and (not _job[q] or _job[q].back))
		if many and not runs and not full[0] and not full[1]:
			for q: int in free: _start(man, t, m, q, Way.PART, c); if free.size() < 2: _job[q].x = -(1.0 - 2.0 * q) * .20 * man._size
			if free or _able(man, 0) or _able(man, 1): return
		elif free:
			var own: bool = e in free
			if not own: e = 1 - e
			elif full[e] and not full[1 - e] and 1 - e in free: e = 1 - e; own = false
			var high: bool = c.y > float(n.up_from) * _tall or not own and c.y > .62 * _tall or not up
			if runs or full[e]: _start(man, t, m, e, Way.GUARD, c)
			else: _start(man, t, m, e, Way.UP if high and t.kind == BendyThing.Kind.BRANCH else Way.PART if many else Way.ASIDE, c)
			return
		elif _able(man, 0) or _able(man, 1): return           # a hand is free in a moment
	var need: float = _tall - m.low + float(n.under); var most := DEEP * man._size if up else .30 * man._size
	# round its end, if that is near; else under it
	var by_left := _round(man, m, 1.0); var by_right := _round(man, m, -1.0); var step := by_left if by_left < -by_right else by_right
	if not many and absf(step) < (.75 if need > most else .10 + need * .8) and c.z > .7 + absf(step): m.way = Way.AROUND; m.shift = step; log_.around += 1
	elif need <= most or gives and need <= most + .15 or c.z < .3: m.way = Way.TURN if gives else Way.DUCK; log_[["duck", "turn"][int(gives)]] += 1
	elif gives: m.way = Way.TURN; log_.turn += 1
	else: m.way = Way.STOP; log_.stop += 1


## How far he has to go to that side to get round the end of it: left is above zero
func _round(man: LivingMover, m: Dictionary, side: float) -> float:
	var room := man._sho + .22 * man._size; return maxf(m.left + room, 0.0) if side > 0.0 else minf(m.right - room, 0.0)


func _start(man: LivingMover, t: BendyThing, m: Dictionary, e: int, way: Way, c: Vector3) -> void:
	m.way = way; log_[Way.keys()[way].to_lower()] += 1; var side := 1.0 - 2.0 * e
	var x := c.x; m.high = _high({ y = c.y })
	if way in [Way.UP, Way.ASIDE]: x = clampf(side * .13 * man._size, m.right + .10, maxf(m.left - .10, m.right + .10)) if signf(m.from) == side else -side * .15 * man._size
	elif way == Way.PART: x = side * .03
	var begin := _seen(man, BendyThing.palm(man, e)); _job[e] = { thing = t, way = way, x = x, y = c.y, time = 0.0, back = false, goal = begin, on = false, since = 0.0, press = 0.0, lift = 0.0 }
	_palm[e] = begin; _fast[e] = Vector3.ZERO; var p := man.body.points; _elbow[e] = (p[B.ELB_L + e] - (p[B.SHO_L + e] + p[B.HAN_L + e]) * .5).normalized()


## How far his head has to be down by now
func _duck(man: LivingMover, m: Dictionary, c: Vector3, v: float) -> float:
	var need: float = _tall - m.low + float(n.under) if m.low > .5 * _tall else .12 * man._size
	if m.way == Way.UP:
		# what his arm does not lift, his knees do
		var e := 0 if _job[0] and _mind.get(_job[0].thing) == m else 1
		if not _job[e] or _mind.get(_job[e].thing) != m: need = maxf(0.0, need) if c.z > -.1 else 0.0
		else:
			# the line from where it is held through his hand, over the middle of his head
			var top := _tall - .30 * man._size + .93 * _reach(man); var root := _seen(man, _job[e].thing.rods[m.rod].root); var x: float = _job[e].x; var least := 9.0
			for q: float in [-.12, .12]: least = minf(least, lerpf(root.y, top, clampf((q - root.x) / (x - root.x if absf(x - root.x) > .05 else .05), 0.0, 1.3)))
			need = minf(_tall + float(n.under) - least, .30 * man._size)
	need = maxf(need, 0.0); var up := man.posture == LivingMover.Posture.UPRIGHT; var head := .10 * man._size if up else _seen(man, man._p[B.HEAD]).z
	return need * smoothstep(.30 + need * .7 + float(n.early) * maxf(v, .4), .30 + need * .7, c.z - head) * smoothstep(-.38 * man._size, -.12 * man._size, c.z - head)


## How far he goes into his knees, and how far his trunk goes over, for his head to be so much lower. For a man of LEG
static func _bend(drop: float) -> Vector2:
	var s := 0.0
	for q in 7:
		var t := s + pow(.5, q + 1); var b := t * 1.0 + t * .30 * .9; if t * .30 + .49 * (1.0 - cos(b)) + .25 * (1.0 - cos(b * .6)) < drop: s = t
	return Vector2(s * .30, s * 1.0)


# ---------------------------------------------------------------- the hands

## Where this hand should be by now
func _work(man: LivingMover, e: int, dt: float) -> void:
	var o := _job[e]; var t: BendyThing = o.thing; var m: Dictionary = _mind[t]; var side := 1.0 - 2.0 * e; var arm := _reach(man); o.time += dt
	if o.back: return
	var sho := _seen(man, man._p[B.SHO_L + e]); var c := _seen(man, m.place); var ahead := sho.z + float(n.front) * arm; var behind := sho.z - float(n.follow) * arm; var s := smoothstep(ahead, sho.z + .10, c.z)
	if o.on: o.since += dt
	if o.way in [Way.UP, Way.ASIDE]: s = minf(s, smoothstep(0.0, .30, o.since))
	var out: float = side * (man._sho + float(n.out) * arm); var g := Vector3.ZERO; var r: BendyThing.Rod = t.rods[m.rod]
	match o.way:
		Way.UP: g = Vector3(o.x, minf(lerpf(o.y, _tall - _drop.x + float(n.over), s), sho.y + .95 * arm), clampf(c.z + float(n.press) * arm, behind, ahead))
		Way.PART:
			# row after row: his hands stay before him like a bow, and part a little for each
			var next := _next(man, t, m) if c.z < ahead - .30 * man._size else null
			if next:
				var k: Dictionary = _mind[next]; var there := _cross(man, next, k)
				if there != Vector3.INF: k.way = Way.PART; k.from = m.from; o.thing = next; o.time = 0.0; o.on = false; return
			g = Vector3(lerpf(o.x, out, s), clampf(o.y, sho.y - .35 * arm, sho.y + .05), clampf(c.z + float(n.press) * arm, behind, ahead)); if t.kind == BendyThing.Kind.ROPE: g.y = clampf(g.y, r.points[-1].y - man.at.y + .15, r.root.y - man.at.y - .25)
		Way.ASIDE:
			var own := signf(m.from) == side; if not own: out = -side * .22 * man._size
			if t.kind == BendyThing.Kind.DOOR:
				# along the open door, until its edge is past him
				var x: float = _seen(man, r.root).x; if own: out = side * clampf(absf(x) - .07, man._sho + .02, absf(out))
				o.goal = Vector3(lerpf(o.x, out, smoothstep(ahead, ahead - .45, c.z)), clampf(o.y, sho.y - .6 * arm, sho.y), clampf(minf(c.z + float(n.press) * arm + r.long * .85 * smoothstep(ahead, ahead - .45, c.z), ahead), behind, ahead))
				if t.force_on(man, ["hand_l", "hand_r"][e]) > .5: o.on = true
				if c.z + r.long * .8 < behind or o.time > 6.0: _finish(man, e)
				return
			g = Vector3(lerpf(o.x, out, s), clampf(o.y, sho.y - .75 * arm, sho.y + .25), 0.0); g.z = _behind_it(man, r, g, behind if own else sho.z + .15, ahead, c, signf(m.from)) if s > 0.0 else minf(ahead, c.z + float(n.press) * arm)
		Way.GUARD:
			# the forearm before his face: he runs in under a high branch, and throws a lower one to the side
			var face := _seen(man, man._p[B.HEAD]); var before := face.z + float(n.shield) * arm; var u := smoothstep(face.z + float(n.meet) * man._size, face.z + .12, c.z)
			o.lift = u
			if _high(o): g = Vector3(face.x - side * .04, lerpf(o.y + .04, face.y + .10 * man._size, u) + u * float(n.toss) * man._size, lerpf(before, face.z + .12 * man._size, u))
			else: g = Vector3(lerpf(face.x + side * .02, side * (man._sho + .45 * arm), u), maxf(o.y + .05, face.y - .16 * man._size) + .06, lerpf(before, face.z - .10 * man._size, smoothstep(face.z + .05, face.z - .35 * man._size, c.z)))
		Way.STOP: g = _seen(man, r.near(_there(man, Vector3(o.x, o.y, ahead)))[0])
	if o.way in [Way.UP, Way.ASIDE] and not o.on and c.z < ahead: var q := _seen(man, r.near(_there(man, Vector3(o.x, o.y, sho.z + .3)))[0]); g = Vector3(q.x, q.y, clampf(q.z, sho.z, ahead))
	if o.way == Way.UP and _palm[e].y < _tall - _drop.x: g.z = maxf(g.z, _seen(man, man._p[B.HEAD]).z + .17 * man._size)
	o.goal = g
	# his hand closes on it as soon as it is there
	var hand := BendyThing.palm(man, e); var near := r.near(hand); var off: float = (near[0] as Vector3).distance_to(hand); var press := t.force_on(man, ["hand_l", "hand_r"][e]) + (t.force_on(man, ["arm_l", "arm_r"][e]) if o.way == Way.GUARD else 0.0)
	if off < .10 or press > .5: o.on = true
	if o.way in [Way.UP, Way.ASIDE] and t.kind != BendyThing.Kind.DOOR and off < .085 and not t.held.has([man, e]): t.take(man, e, m.rod)
	if o.way == Way.STOP:
		# he holds himself off it until he is low enough
		if o.time > .7 or m.way == Way.DUCK and _drop.x > _tall - m.low + .02 or m.way == Way.AROUND and o.time > .3: _finish(man, e)
		return
	# it does not give: now he knows
	var moved: float = (r.near(m.place)[0] as Vector3).distance_to(m.place)
	o.press = o.press + dt if press > 18.0 and moved < .025 and t.rods.size() == 1 else 0.0
	if o.press > (.10 if press < SOLID else .03): m.firm = true; m.knew = 0.0; m.way = Way.NONE; log_.firm += 1; t.let_go(man, e); o.way = Way.STOP; o.time = 0.0; return
	var past := c.z < behind + .06 and (_palm[e].z < behind + .12 or c.z < behind - .20 * man._size) if o.way != Way.GUARD else c.z < _seen(man, man._p[B.HEAD]).z - .32 * man._size
	# its loose end has to slide out of his hand, or it comes round at him
	if past and o.way == Way.ASIDE and off < .15 and hand.distance_to(r.root) < .85 * r.long and o.time < 4.0: past = false
	var lost: bool = o.way != Way.GUARD and o.on and off > .22 and c.z < sho.z - .10
	if past or lost or o.time > 6.0 and man.go.length() > .2: _finish(man, e)


## Running in under it, rather than past it
func _high(o: Dictionary) -> bool: return o.y > .77 * _tall


## Lets go
func _finish(man: LivingMover, e: int) -> void: _job[e].thing.let_go(man, e); _job[e].back = true; _job[e].time = 0.0


## As far back as his hand can go with a branch that is held on one side, so that its loose end stays off his body
func _behind_it(man: LivingMover, r: BendyThing.Rod, g: Vector3, behind: float, ahead: float, c: Vector3, side: float) -> float:
	var root := _seen(man, r.root); var clear := man._sho + float(n.slack)
	for q in 13:
		var z := lerpf(behind, ahead, q / 12.0); var way := Vector2(g.x - root.x, z - root.z); var along := way.length(); way /= maxf(along, .01); var left := r.long - along; var ok := z >= c.z - .25 * r.long or way.y > .3
		for s in 5:
			var a := Vector2(g.x, z) + way * maxf(left, 0.0) * s / 4.0
			if a.x * side < clear and a.y < .22: ok = false; break
		if ok: return maxf(z, minf(c.z, ahead) if way.y < .2 else z)
	return ahead


func _look(man: LivingMover, away: float, dt: float) -> void:
	var to := Vector2.ZERO; var near := 2.5
	for t: BendyThing in _mind:
		var m: Dictionary = _mind[t]; if m.way == Way.NONE or m.seen < NOTICE: continue
		var d: Vector3 = _seen(man, m.place) - _seen(man, man.body.points[B.HEAD])
		if d.z > .15 and d.z < near: near = d.z; to = Vector2(clampf(atan2(d.x + .15 * m.from, d.z), -.5, .5), clampf(-atan2(d.y, d.z) * .7, -.35, .5))
	# on all fours he looks at the ground, and up again and again to see where he goes
	if man.posture == LivingMover.Posture.CRAWLING: to.y = -.75 if near < 2.5 or fmod(man._clock, 2.2) < .9 else 0.0
	if away != 0.0: to = Vector2(-away * .75, .40)
	for q in 2: _face[q] = _go_to(_face[q], to[q], 14.0 if away else 7.0, dt)
	man.glance = Vector2(_face[0].x, _face[1].x); if man.glance.length() < .002: man.glance = Vector2.ZERO


# ---------------------------------------------------------------- his pose

func shape(man: LivingMover, dt: float, _firm: PackedFloat32Array) -> void:
	if man.state != LivingMover.State.ON or man._p.is_empty(): return
	var twist := 0.0; var tilt := 0.0; var arm := _reach(man)
	for e in 2:
		if not _job[e] or _job[e].back: continue
		var side := 1.0 - 2.0 * e; var f := clampf((_palm[e].z - _seen(man, man._p[B.SHO_L + e]).z) / arm, -.6, .8); twist -= side * float(n.turn) * f * 1.4; tilt += float(n.lean) * maxf(f, 0.0)
	for m: Dictionary in _mind.values(): if m.way == Way.TURN: var c := _seen(man, m.place); twist -= m.from * .75 * smoothstep(1.0, .35, c.z) * smoothstep(-.35, -.1, c.z)
	# his head goes back from what does not give
	for m: Dictionary in _mind.values(): if m.firm and m.knew < .5: tilt -= .30 * sin(m.knew / .5 * PI)
	if _startled < .55: var s := sin(clampf(_startled / .55, 0.0, 1.0) * PI); tilt -= .22 * s; twist += _from * .30 * s
	_twist = _go_to(_twist, twist, n.calm, dt); _tilt = _go_to(_tilt, tilt, n.calm if _startled > .6 and not _mind.values().any(func(m: Dictionary) -> bool: return m.firm and m.knew < .5) else 16.0, dt)
	var up := man.posture == LivingMover.Posture.UPRIGHT
	_lean(man, (_bend(_drop.x / man._size).y if up else _drop.x / man._back) + _tilt.x, _twist.x * (1.0 if up else .3), up)
	for e in 2: if _job[e]: _arm(man, e, dt)
	man._tip()


## Trunk, arms and head go over together, round his hips, and his hips go back a little to keep him over his feet
func _lean(man: LivingMover, over: float, turn: float, up: bool) -> void:
	if absf(over) + absf(turn) < .002: return
	var p := man._p; var f := man._facing(); var l := man._left(); var back := -f * .16 * sin(over) * man._size if up else Vector3.ZERO
	if up:
		for e in 2: p[B.HIP_L + e] += back; var ank := p[B.ANK_L + e]; var toe := p[B.TOE_L + e] - ank; man._p = p; man._shin(e, ank, f + l * (1.0 - 2.0 * e) * .12); p = man._p; p[B.TOE_L + e] = p[B.ANK_L + e] + toe
	var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5; var top := (p[B.SHO_L] + p[B.SHO_R]) * .5 + back; var by := Basis(Vector3.UP, turn) * Basis(l, over); var neck := p[B.HEAD] + back - top
	var was := [p[B.HAN_L], p[B.HAN_R]]
	for k: int in [B.SHO_L, B.SHO_R, B.ELB_L, B.ELB_R, B.HAN_L, B.HAN_R]: p[k] = hips + by * (p[k] + back - hips)
	p[B.HEAD] = (p[B.SHO_L] + p[B.SHO_R]) * .5 + Basis(l, over * .55) * neck; man._p = p
	if not up: for e in 2: if man._bears(2 + e): man._reach_(e, was[e], -f * .8 + l * (1.0 - 2.0 * e) * .6)


func _arm(man: LivingMover, e: int, dt: float) -> void:
	var o := _job[e]; var side := 1.0 - 2.0 * e; var f := man._facing(); var l := man._left() * side; var p := man._p; var size := man._size; var four := man.posture != LivingMover.Posture.UPRIGHT
	var idle := p[B.HAN_L + e]; var idle_elbow := (p[B.ELB_L + e] - (p[B.SHO_L + e] + idle) * .5).normalized(); idle += (idle - p[B.ELB_L + e]).normalized() * BendyThing.PALM * size
	man.busy[e] = four
	if four and o.back: idle = man._home(2 + e); idle.y = man._y(idle) + .06 * size
	var goal: Vector3 = _seen(man, idle) if o.back else o.goal; var w: float = n.calm if o.back else n.quick * (float(n.rush) if o.way == Way.GUARD else 1.0)
	for q in 3: var s := _go_to(Vector2(_palm[e][q], _fast[e][q]), goal[q], w, dt); _palm[e][q] = s.x; _fast[e][q] = s.y
	var pole := idle_elbow * .6 - Vector3.UP * .6 + l * .2 if o.back and _palm[e].distance_to(goal) > .15 else idle_elbow
	if not o.back:
		match o.way:
			Way.UP: pole = l * .9 - Vector3.UP * .35 + f * .25
			Way.GUARD: pole = l * .8 + f * .5 + Vector3.UP * lerpf(-.3, .6, o.lift) if _high(o) else l * .55 - Vector3.UP + f * .35
			Way.PART: pole = l - Vector3.UP * .6
			_: pole = l * .55 - Vector3.UP * .9
	_elbow[e] = _elbow[e].lerp(pole.normalized(), 1.0 - exp(-dt * (12.0 if o.back else 7.0))).normalized()
	var a := p[B.SHO_L + e]; var to := _there(man, _palm[e]); var low := man._arm[1] + BendyThing.PALM * size; to = a + (to - a).limit_length((man._arm[0] + low) * .985)
	var elbow := man._bend(a, to, man._arm[0], low, _elbow[e]); man._p[B.ELB_L + e] = elbow; man._p[B.HAN_L + e] = elbow + (to - elbow).normalized() * man._arm[1]; man._flat[e] = 0.0
	if o.back and (_palm[e].distance_to(goal) < .035 or o.time > .9):
		_job[e] = {}; man.busy[e] = false
		if four: man._hand[e] = idle; man._hand[e].y = man._y(idle); man._hoff[e] = man._hand[e]
