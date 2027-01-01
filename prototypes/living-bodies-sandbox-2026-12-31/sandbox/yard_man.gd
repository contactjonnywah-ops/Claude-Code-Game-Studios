# PROTOTYPE - NOT FOR PRODUCTION
class_name YardMan
extends RefCounted
## Somebody in the yard: a LivingMover with every sense he has, orders to follow, and somebody he may fight.

const S := LivingMover.State
const P := LivingMover.Posture
const B := preload("res://addons/living_bodies/living_body.gd")

var name := ""
var yard: Yard
var man: LivingMover
var climb := ClimbSense.new()
var water: WaterSense
var limbs := LimbSense.new()
var fire := LivingFire.new()
var arrows := ArrowSense.new()
var branches := BranchSense.new()
var balance := BalanceSense.new()
var fight: FightSense
var orders: Array[Dictionary] = []      ## { do, ... }: go, climb, course, posture, jump, swim, stay. The first is what he does
var foe: YardMan                        ## he goes and fights this one
const TALKS := .85                      ## metres between two who stand together
var others: Array[YardMan] = []         ## everybody in the yard
var steer := Vector3.INF                ## somebody leads him by hand: where to, metres a second; INF: nobody
var carried := -1                       ## of LivingBody's points: somebody drags him by it
var carry_to := Vector3.ZERO
var home := Vector3.ZERO
var build: Array = []

var _up := 0.0                          # the height he asks from
var _own := true                        # it is he who asks, not a point of his body
var _still := NAN                       # looks there for the last steps
var _near: Array[YardMan] = []
var _host: YardMan                      # who stands where he was sent
var _on: Yard.Solid                     # stands on it
var _bold := false                      # goes over an edge on purpose
var _close: Yard.Solid                  # goes right up to this
var _path := PackedVector3Array()
var _to := Vector3.INF
var _step := 0                          # of the course
var _nearest := INF; var _no_nearer := 0.0  ## how close he has come, and how long ago
var _side := 1.0
var _stuck := 0.0
var _there := false
var _since_looked := 1.0
var _missed := 0.0                      # seconds he is not on the platform he wants to be on
var _hurt_by := {}                      # what hit him a moment ago -> seconds
var _t := 0.0


func _init(yard_: Yard, at: Vector3, build_: Array = [1.0, 1.0, 1.0, 1.0], name_ := "", learned := {}, seed_ := 1) -> void:
	yard = yard_; name = name_; build = build_; home = at; _up = at.y; var body: Array[Transform3D] = TrainingTrial.built.callv(build)
	for q in body.size(): body[q].origin += Vector3(at.x, yard.ground(at.x, at.z, at.y), at.z)
	man = LivingMover.new(body, ground, wall, learned); man.hold = func(x: float, z: float) -> float: return yard.kind(x, z).grip
	man.body.asks_from = level; water = WaterSense.new(yard.surface); fire.flames.sources = yard.fires; fire.flames.water = yard.surface; fight = FightSense.new(seed_); branches.things = yard.things; man.walks_like(seed_)
	for q in yard.pools: if (q.rect as Rect2).size.x > 7.0: var r: Rect2 = q.rect; fire.waters.append({ at = Vector3(r.position.x + 3.0, 0, r.get_center().y), radius = 2.4 })
	man.senses = [climb, water, limbs, fire, arrows, branches, balance, fight]; man._settle()


# ---------------------------------------------------------------- the world as he meets it

func ground(x: float, z: float) -> float:
	# as he climbs his hands and feet go where the wall is; it does not push them away
	# a hand or foot that gets into the side of the pool or pit is not lifted to the rim
	if not _own: var g := yard.ground(x, z, _up); if g > _up + .8: return _up
	return yard.ground(x, z, _up) if _own or climb.doing == ClimbSense.Do.NOTHING else yard.low(x, z)


## Before his body asks for one of its points: what is lower than it is ground, what is taller a wall
func level(y: float) -> void: _own = false; _up = y - .30


func wall(x: float, z: float) -> float:
	if not _own: return minf(yard.wall(x, z, _up), yard.cliff(x, z, _up)) if climb.doing == ClimbSense.Do.NOTHING else Yard.NEAR
	var d := yard.wall(x, z, _up, _close)
	if not water.leads(man): d = minf(d, yard.cliff(x, z, _up))
	if _on and not _bold and minf(_on.half.x, _on.half.y) > .5 and man.go.length() < 1.9: d = minf(d, .14 - _on.far(x, z))
	for o in _near:
		if foe == o and fight.foe: continue
		if o.man.state in [S.FALL, S.LIE]:
			var a := o.man.body.points[B.HEAD]; var b := o.man.body.points[B.ANK_L]; var c := Geometry3D.get_closest_point_to_segment(Vector3(x, 0, z), Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z)); d = minf(d, Vector2(x - c.x, z - c.z).length() - .12)
		else: d = minf(d, Vector2(x - o.man.at.x, z - o.man.at.z).length() - .24)
	return d


# ---------------------------------------------------------------- orders

## A new order in place of the old ones; `more`: after them
func order(what: Dictionary, more := false) -> void:
	if not more: orders.clear(); foe = null; _reset()
	if what.has("at"): what.at.x = clampf(what.at.x, .8 - Yard.HALF_X, Yard.HALF_X - .8); what.at.z = clampf(what.at.z, .8 - Yard.HALF_Z, Yard.HALF_Z - .8)
	if what.has("at") and what.do == "go" and what.at.y < .5: what.at = yard.beside(what.at)
	orders.append(what)


func _reset() -> void: _path = PackedVector3Array(); _to = Vector3.INF; _step = 0; _bold = false; _stuck = 0.0; _nearest = INF; _no_nearer = 0.0


func attack(who: YardMan) -> void: if who != self: order({ do = "stay" }); foe = who


func hips() -> Vector3: return (man.body.points[B.HIP_L] + man.body.points[B.HIP_R]) * .5


## What is on his mind, in a few words
func thought() -> String:
	if man.dead: return "dead"
	if carried >= 0: return "put me down!"
	if fight.out > 0.0: return "knocked out"
	if man.state == S.FALL: return "falling"
	if man.state == S.LIE: return "winded"
	if fire.doing > LivingFire.Do.WARY: return "on fire: " + fire.word()
	if climb.doing != ClimbSense.Do.NOTHING: return "climbs " + ["", "up", "down", "over the edge", "down"][climb.doing]
	for w in arrows.wounds: if not w.done: return ("arrow in the " if w.stuck else "hit on the ") + w.kind + (": " + w.will if w.will else "")
	if arrows.threat: return "sees it coming"
	for q in 4: if limbs.lost[q] and not limbs.knows[q]: return "what happened?"
	var wet := water.doing(man); if wet: return {"wade": "wades", "swim": "swims", "tread": "treads water", "dive": "dives", "paddle": "paddles"}.get(wet, wet)
	if fight.foe: return "blocks" if fight.guards > 0.0 else fight.move_ if fight.move_ else "fights " + foe.name if foe else "fights"
	if fire.doing == LivingFire.Do.WARY: return "keeps away from the fire"
	if balance.narrow > .5: return "balances"
	if man.state == S.RISE: return "gets up"
	if orders and orders[0].do == "course" and _step < yard.course.size(): return yard.course[_step].name
	if limbs.gait and limbs.gait != "walk": return {"hop": "hops", "knees": "on his knees", "crawl": "crawls", "drag": "drags himself", "seat": "sits", "stump": "on a stump"}.get(limbs.gait, limbs.gait)
	return man.doing()


func tick(dt: float) -> void:
	_t += dt; _near.clear()
	_since_looked += dt
	if _since_looked > .15: _since_looked = 0.0; branches.things = yard.things.filter(_by)
	for o in others: if o != self and o.man.at.distance_squared_to(man.at) < 16.0 and absf(o.man.at.y - man.at.y) < 1.2: _near.append(o)
	_own = true; var h := hips(); var loose := man.state in [S.FALL, S.LIE]
	if climb.doing != ClimbSense.Do.NOTHING: _up = h.y - .5
	elif loose: _up = h.y - .35
	elif man.state == S.AIR: _up = man._floor + maxf(0.0, man._low - man._tall())
	else: _up = maxf(man.at.y, man._floor) if man.state == S.ON else man.at.y
	_carry(dt)
	man.body.heap.clear(); for o in _near: if o.man.state in [S.LIE, S.FALL] or loose: man.body.heap.append(o.man.body.points)
	_follow(dt); _edges(); man.tick(dt)
	for o in limbs.loose: if not o.asks_from.is_valid(): o.asks_from = level
	_own = true; _up = man.at.y; _shots(); _knocks(dt); _apart(dt); _drag(dt)


## Branches farther than he can see a twig cost time and change nothing
func _by(t: BendyThing) -> bool:
	if branches.hand_for(t) >= 0: return true
	for r in t.rods: for q: Vector3 in [r.points[0], r.points[-1]]: if q.distance_squared_to(man.at) < 49.0: return true
	return false


## Stands on something that moves: all of him goes with it
func _carry(dt: float) -> void:
	_on = yard.under(man.at) if man.state in [S.ON, S.RISE] and climb.doing == ClimbSense.Do.NOTHING or man.state == S.LIE else null
	if not _on or _on.go == Vector3.ZERO: return
	var by := _on.go * dt; man.at += by; var b := man.body
	for a: Array in [man._foot, man._off, man._to, man._hand, man._hoff, man._hto, b._plant, b._from]: for q in a.size(): a[q] += by
	b.points = _moved(b.points, by); b._last = _moved(b._last, by); b._pose = _moved(b._pose, by); b._aim = _moved(b._aim, by); man._p = _moved(man._p, by); man._was = _moved(man._was, by)


static func _moved(a: PackedVector3Array, by: Vector3) -> PackedVector3Array: return Transform3D(Basis(), by) * a


var _down_to := INF                     # the ground below the ledge he dropped off


## Nothing under him, or under the step he is on, nor half a metre on, and it is deeper than a step
func _off_a_ledge(y: float) -> bool:
	var from := man._foot[man._stand].y - man._air[man._stand]; var on := LivingMover._flat_(man.go)
	if man._stepping: y = minf(y, maxf(man._to[1 - man._stand].y, yard.ground(man.at.x + on.normalized().x * .12, man.at.z + on.normalized().z * .12, _up)))
	if from - y < .45 or from - y > 2.4 or on.length() < .15 or man._shaken > .3 or maxf(man.wounds[4], man.wounds[5]) > .5 or yard.surface(man.at.x, man.at.z) > y: return false
	for x: float in [.2, .45]: var q := man.at + on.normalized() * x; if from - yard.ground(q.x, q.z, _up) < .45: return false
	man._low += man._floor - from; man._floor = from; man.at.y = from; if on.length() < 1.2: man.go = on.normalized() * 1.2 # clear of the edge
	_down_to = yard.ground(man.at.x + on.normalized().x * .3, man.at.z + on.normalized().z * .3, _up); return true


## Over an edge with nothing under him he falls; in the air the ground he goes by is the one below him
func _edges() -> void:
	if climb.doing != ClimbSense.Do.NOTHING or water.leads(man): return
	var y := yard.ground(man.at.x, man.at.z, _up)
	if man.state != S.AIR: _down_to = INF
	if man.state == S.AIR:
		y = minf(y, _down_to)
		if absf(y - man._floor) > .01: man._low += man._floor - y; man._floor = y; man.at.y = y
	elif man.state == S.LIE: man._floor = man.at.y
	# walking off a ledge: not too high and he is steady, so he lets himself drop and lands on his feet
	elif man.state == S.ON and man.posture == P.UPRIGHT and man._leap < 0.0 and _off_a_ledge(y): man._leap_up = (.5 + .3 * minf(man.go.length(), 2.0)) * man._beat; man._launch()
	# he fell down there and now gets up: that is his floor, he cannot fall off it again
	elif man.state == S.RISE and man.at.y - y < .1: man._floor = man.at.y
	elif man.state in [S.ON, S.RISE] and man._floor - y > .55:
		var pool := yard.surface(man.at.x, man.at.z); if pool > y and man._floor - pool < .45: return
		# a gap he can stand across is no edge
		for d: Vector2 in [Vector2(.24, 0), Vector2(-.24, 0), Vector2(0, .24), Vector2(0, -.24)]: if man._floor - yard.ground(man.at.x + d.x, man.at.z + d.y, _up) < .55: return
		man._fall("over the edge")


# ---------------------------------------------------------------- what he does

func _follow(dt: float) -> void:
	man.want = Vector3.ZERO; man.face = NAN; water.given = false; _close = null; fight.foe = foe.man if foe and not foe.man.dead and foe.fight.out <= 0.0 else null
	if man.dead or climb.doing != ClimbSense.Do.NOTHING: return
	# nobody whose legs carry him goes anywhere on his seat
	if man.posture == P.SITTING and limbs.lost == [0, 0, 0, 0] and maxf(man.wounds[4], man.wounds[5]) < .7 and (steer != Vector3.INF and steer.length() > .1 or foe or not orders.is_empty() and orders[0].do in ["go", "cross", "climb", "course", "swim", "jump"]): _take(P.UPRIGHT); return
	if steer != Vector3.INF: man.want = steer * _pace(); return
	if man.state == S.LIE or man.state == S.FALL: _path = PackedVector3Array(); _to = Vector3.INF; return
	if foe and fight.foe:
		if foe.man.at.distance_to(man.at) > 3.0 or absf(foe.man.at.y - man.at.y) > 1.0: _go(foe.man.at, 2.6, dt, 2.6); _minds_the_balls()
		return
	if orders.is_empty(): return
	var o := orders[0]; var done := false
	match o.do:
		"go": done = _go(_beside(o.at), 3.1 if o.get("run", false) else 1.3, dt)
		"cross":
			var b: Array = yard.beams[o.beam]
			if not o.has("from"): o.from = b[0] if man.at.distance_to(b[0]) < man.at.distance_to(b[1]) else b[1]; o.to = b[1] if o.from == b[0] else b[0]
			if not o.has("began"):
				if _go(o.from, 1.0, dt, .35): o.began = true
			else: var d: Vector3 = o.to - man.at; man.want = LivingMover._flat_(d + Vector3(0, 0, d.z * 3.0)).normalized(); done = d.length() < .4 or _slow_to_come(dt, 9.0)
		"climb":
			var c: Dictionary = yard.climbs[o.climb]
			if _on and _on.top > .5 and _on != yard.solid_of(c): _go(c.foot + c.out, 1.3, dt); return # down from where he is first
			done = _climb(c, man.at.y < float(c.top) - .3, dt) if not o.has("began") else true
			if climb.doing != ClimbSense.Do.NOTHING: o.began = true
		"course": done = _course(dt)
		"swim":
			var at: Vector3 = [Vector3(19.2, 0, -4.0), Vector3(19.4, 0, -1.2), Vector3(16.6, 0, -.6), Vector3(16.4, 0, -4.2)][_step % 4]; if _go(at, 1.3, dt, .9): _step += 1; _path = PackedVector3Array(); _to = Vector3.INF
		"posture": _take(o.posture); done = man.state == S.ON
		"jump":
			if not o.has("began"): o.began = man.jump(o.get("high", .35)); done = not o.began
			else: done = man.state == S.ON and man._leap < 0.0
		"stay": pass
	if o.do != "course": _minds_the_balls()
	if done: orders.pop_front(); _reset()


## A ball that swings across his way: he waits until it has gone by, and steps out of its way
func _minds_the_balls() -> void:
	if man.state != S.ON: return
	for p in yard.pendulums:
		if absf(man.at.x - p.pivot.x) > 5.0 or absf(man.at.z - p.pivot.z) > 6.0: continue
		var goes := _hit_in(p, man.want); if goes > 9.0: continue
		var stays := _hit_in(p, Vector3.ZERO); var side := signf(man.at.x - p.pivot.x + .001)
		if stays > 9.0: man.face = atan2(man.want.x, man.want.z); man.want = Vector3.ZERO
		elif _hit_in(p, Vector3(side * 1.3, 0, 0)) > goes: man.face = man.yaw; man.want = Vector3(side * 1.3, 0, 0)


## Seconds until this ball would hit him if he went on like that; 99: it does not
func _hit_in(p: Yard.Pendulum, on: Vector3) -> float:
	var at := man.at; var v := LivingMover._flat_(man.go)
	for k in 15:
		v = v.move_toward(on, .6); at += v * .1; var b := p.place(yard.clock + .1 * (k + 1))
		if b.y < 2.0 * man._size and Vector2(b.x - at.x, b.z - at.z).length() < p.ball + .36: return .1 * (k + 1)
	return 99.0


func _take(p: int) -> void:
	if limbs.lost != [0, 0, 0, 0]: limbs.asked = p; return
	if man.state == S.ON and man.posture != p: man.take(p as LivingMover.Posture)


func _pace() -> float: return yard.kind(man.at.x, man.at.z).pace


## Walks there, round what is in the way, up or down what has to be climbed. True: he is there
func _go(to: Vector3, speed: float, dt: float, near := .22) -> bool:
	if man.state != S.ON: return false
	var top: Yard.Solid = null
	for s in yard.solids: if to.y > .5 and absf(s.top - to.y) < .35 and s.far(to.x, to.z) < .02: top = s
	var on := _on if _on and _on.top > .5 else null
	if on and on != top:
		var best := {}; var least := 1e9
		for c in yard.climbs_to(on): var d: float = c.foot.distance_to(to) + (9.0 if yard.pendulums.any(func(p: Yard.Pendulum) -> bool: return absf(p.pivot.x - c.foot.x) < 2.2 and absf(p.pivot.z - c.foot.z) < 3.5) else 0.0); if d < least: least = d; best = c
		if best: _climb(best, false, dt)
		return false
	if top and on != top:
		var best := {}; var least := 1e9
		for c in yard.climbs_to(top): var d: float = c.foot.distance_to(man.at); if d < least: least = d; best = c
		if best.is_empty() or not ClimbSense.can(man): return true
		_climb(best, true, dt); return false
	var d := Vector2(to.x - man.at.x, to.z - man.at.z).length()
	if d < minf(near, .07 + man.go.length() * .2): return true
	# something is in the way right there: near enough
	if d < _nearest - .05: _nearest = d; _no_nearer = 0.0
	_no_nearer += dt; if _no_nearer > 4.0 and d < 1.3: return true
	# beside a deep drop nobody runs
	if speed > 1.2: for e: float in [-.45, .45]: if yard.ground(man.at.x, man.at.z, _up) - minf(yard.low(man.at.x + e, man.at.z), yard.low(man.at.x, man.at.z + e)) > .8: speed = 1.2
	# and towards one only as fast as he can stop
	if speed > 1.2 and man.go.length() > 1.2: for e: float in [.5, .9, 1.3, 1.7]: var q := man.at + man.go.normalized() * e; if yard.ground(man.at.x, man.at.z, _up) - yard.low(q.x, q.z) > .8: speed = minf(speed, maxf(1.0, sqrt(4.0 * (e - .3)))); break
	if on: man.want = LivingMover._flat_(to - man.at).normalized() * minf(speed, .4 + d); return _slow_to_come(dt, d)
	# off his way, as after a fall into the pit: he looks for another
	_looks += dt; if _looks > 1.0: _looks = 0.0; if absf(yard.low(man.at.x, man.at.z) - _from_low) > Yard.STEP_UP and man.at.y < .1 and _path.size() and not yard.clear(man.at, _path[0]): _to = Vector3.INF
	if _to.distance_to(to) > .4 or _path.is_empty(): _to = to; _path = yard.path(man.at, to); _stuck = 0.0; _from_low = yard.low(man.at.x, man.at.z)
	var beam := false; for q in yard.beams: beam = beam or absf(to.z - q[0].z) < .30 and to.x > q[0].x + .6 and to.x < q[1].x - .6
	while _path.size() > 1 and Vector2(_path[0].x - man.at.x, _path[0].z - man.at.z).length() < (.12 if beam and _path.size() == 2 else .35): _path.remove_at(0)
	var way := LivingMover._flat_(_path[0] - man.at); if beam and _path.size() == 1: way.z *= 4.0
	# the last bit he goes sideways or backwards if he has to: turning, he would walk round and round it
	if d < .75 and _path.size() == 1:
		# but not when he is still coming round: then he finishes his turn
		if is_nan(_still): var to_it := atan2(way.x, way.z); _still = man.yaw if d < .4 or absf(angle_difference(man.yaw, to_it)) < .5 else to_it
		if _host: var h := LivingMover._flat_(_host.man.at - man.at); _still = atan2(h.x, h.z)
		# still going another way: he loses that first, or he would go round it
		var astray := LivingMover._flat_(man.go); var straight := 1.0 if astray.length() < .25 else clampf(astray.normalized().dot(way.normalized()) * 1.4 - .3, 0.0, 1.0)
		man.face = _still; man.want = way.normalized() * _stops_in(d, speed) * straight; return _slow_to_come(dt, d)
	_still = NAN
	var turned := cos(angle_difference(man.yaw, atan2(way.x, way.z))) if d < 1.6 else 1.0
	man.face = NAN if turned > .6 else atan2(way.x, way.z)
	# coming round he looks a little past it, and goes no faster than the bend allows
	if man.go.length() > .8 and absf(man._turned_by) < .1:
		var by := angle_difference(atan2(man.go.x, man.go.z), atan2(way.x, way.z)); var far_ := way.length()
		if absf(by) > .05 and absf(by) < 1.4: speed = minf(speed, maxf(2.2 * far_ / (2.0 * sin(absf(by))), .9)); way = way.rotated(Vector3.UP, clampf(by, -.5, .5) * clampf(2.0 / far_, .3, 1.0))
	man.want = way.normalized() * _stops_in(d, speed) * _pace() * clampf(turned * 1.3, .12, 1.0)
	return _slow_to_come(dt, d)


## Where somebody stands he cannot stand too: he stops before them, near enough to talk
func _beside(to: Vector3) -> Vector3:
	_host = null
	for o in _near:
		if o.man.state != S.ON or LivingMover._flat_(o.man.at - to).length() > TALKS * .9: continue
		var from := LivingMover._flat_(to - o.man.at); if from.length() < .3: from = LivingMover._flat_(man.at - o.man.at)
		_host = o; var at := o.man.at + from.normalized() * TALKS; at.y = to.y; return at
	return to


## As fast as he can go and still come to rest there
func _stops_in(d: float, speed: float) -> float: return minf(speed, maxf(sqrt(2.0 * (1.9 if speed < 2.0 else 2.6) * maxf(d - .04, 0.0)), .12))


## Somebody stands there already, or he cannot get any nearer
func _slow_to_come(dt: float, d: float) -> bool:
	_stuck = _stuck + dt if man.go.length() < .15 and man.state == S.ON else 0.0
	if _stuck > 1.2 and d < 1.3: return true
	if _stuck > 2.5 and man.posture != P.UPRIGHT: _path = PackedVector3Array(); _stuck = 0.0
	if _stuck > 2.5:
		# held up by something that is not on his map: past it on one side, next time on the other
		_stuck = 0.0; _side = -_side; var aside := man._left() * _side * 1.6; var on := man._facing() * 1.8
		var then := yard.beside(man.at + aside + on); _path = PackedVector3Array([yard.beside(man.at + aside), then]) + yard.path(then, _to)
	return false


## Up or down: goes to it, turns to it, and begins. True: he cannot
func _climb(c: Dictionary, up: bool, dt: float) -> bool:
	if not ClimbSense.can(man): return true
	if man.posture != P.UPRIGHT: _take(P.UPRIGHT); return false
	if up: _close = yard.solid_of(c)
	var out: Vector3 = c.out; var side := 0.0; var a := Vector3.UP.cross(out)
	if c.kind != "ladder": side = clampf((man.at - (c.foot as Vector3)).dot(a), -float(c.wide) * .5 + .35, float(c.wide) * .5 - .35)
	var at: Vector3 = c.foot + a * side + out * (.46 if up else -.42) * man._size
	# from the narrow top of a wall he jumps down
	if not up and c.kind == "edge" and float(c.top) < 1.7: _drop(out); return false
	var d := LivingMover._flat_(at - man.at); man.face = atan2(-out.x, -out.z)
	# one at a time: he waits a step away until it is free
	if d.length() < 2.0: for o in others: if o != self and o.climb.doing != ClimbSense.Do.NOTHING and LivingMover._flat_(o.man.at - at).length() < (1.0 if c.kind == "ladder" else 1.5): man.want = (LivingMover._flat_(at + (out if up else -out) * .9 - man.at) * 1.5).limit_length(.8); return false
	if d.length() > (.16 if up else .24):
		_bold = not up
		if up and d.length() > 1.0: man.face = NAN; _to_foot(at, dt); return false
		# on the top he walks there well away from the edge, and only the last bit backwards
		if not up and absf(d.dot(a)) > .45: var q := d - out * .6; man.face = NAN; _bold = false; man.want = q.normalized() * minf(1.2, .2 + q.length()); return false
		man.want = d.normalized() * minf(.7, .15 + d.length() * 2.0); _stuck += dt; if _stuck < 4.0: return false
	if man.go.length() > .30 or absf(angle_difference(man.yaw, man.face)) > .5 and up: return false
	_stuck = 0.0; _bold = false; climb.start(man, c, up, side); return false


var _looks := 0.0
var _from_low := 0.0                    # how deep he stood when he last looked for his way


func _to_foot(at: Vector3, dt: float) -> void:
	if _to.distance_to(at) > .4 or _path.is_empty(): _to = at; _path = yard.path(man.at, at)
	while _path.size() > 1 and Vector2(_path[0].x - man.at.x, _path[0].z - man.at.z).length() < .35: _path.remove_at(0)
	man.want = LivingMover._flat_(_path[0] - man.at).normalized() * 1.3 * _pace(); _stuck = _stuck + dt if man.go.length() < .1 else 0.0


## Off something low: he turns that way and hops down
func _drop(out: Vector3) -> void:
	_bold = true; man.face = atan2(out.x, out.z); man.want = out * .15
	if absf(angle_difference(man.yaw, man.face)) < .4 and man.state == S.ON and man._crouch < .05: # upright first
		# not down in front of a ball: it must not come by where he lands until he is on his way again
		for p in yard.pendulums:
			for k in 12: var b := p.place(yard.clock + .5 + .1 * k); var q := man.at + out * minf(1.0 + .08 * k, 1.6); if Vector2(b.x - q.x, b.z - q.z).length() < p.ball + .45: return
		# nor on top of somebody
		for o: YardMan in others: if o != self and LivingMover._flat_(o.hips() - man.at - out * .7).length() < .75 and o.man.at.y < man.at.y + .5 and o.man.state != S.LIE: return
		man._leap_up = 1.1; man._launch(); man.go = out * 1.7; _down_to = yard.ground(man.at.x + out.x * .8, man.at.z + out.z * .8, _up)


## The assault course, one thing after the other
func _course(dt: float) -> bool:
	if _step >= yard.course.size(): return true
	var c: Dictionary = yard.course[_step]; var at: Vector3 = c.at; water.given = true
	if man.state != S.ON: return false
	# he fell into the pit: up the slope at its side, and on from there
	if hips().y < .1 and man.at.x > -8.0 and man.at.x < -.5: _step = _named("platforms")
	if c.name == "platforms":
		if _walk_to(at, 1.4, dt, .4): _next()
		return false
	_missed = _missed + dt if c.has("ride") and _on != c.ride else 0.0
	if _missed > 3.0: _step = _named("waits for the platform"); _missed = 0.0; _bold = false; return false
	if c.has("posture"):
		_take(c.posture)
		if man.posture == c.posture: _next()
	elif c.has("ride"): _ride(c, dt)
	elif c.has("tight"):
		if _walk_to(at, .9, dt, .09): _next()
	elif c.has("board"):
		if _walk_to(at, 1.3, dt, .14): _wait_for(c.board)
	elif c.has("swing"):
		var p: Yard.Pendulum = c.swing
		if _walk_to(at, 1.2, dt, .16):
			# he goes when it has just passed the way
			var from := p.at - Vector3(p.pivot.x, p.at.y, p.pivot.z); man.face = PI * .5
			if from.length() < .45 and from.dot(p.go) > 0.0: _next()
	elif c.has("climb"):
		if man.at.y > 1.0: _next()
		else: if _climb(yard.climbs[c.climb], true, dt): _next()
	elif c.has("drop"):
		if man.at.y < .4: _next()
		else: _drop(Vector3.RIGHT)
	else:
		var slow: float = .7 if c.has("slow") else 1.1 if man.posture == P.CRAWLING else 2.9 if c.has("run") else float(c.get("pace", 1.4)); var d := at - man.at
		# straight ahead, or he would find a way round it all
		if c.has("pace"): slow = minf(slow, 1.0 + 1.6 * maxf(0.0, d.x)) # behind it he has to stop again
		var aside := 3.0 * maxf(0.0, absf(d.z) - .4) # farther off he first goes back to the middle
		man.want = Vector3(maxf(d.x, 1.0), 0, clampf(d.z * 2.0, -.45 - aside, .45 + aside)).normalized() * slow * _pace(); _slow_to_come(dt, 9.0); if d.x < .2 or _stuck > 2.2 and d.x < .6: _next()
	return _step >= yard.course.size()


## The last steps to a place in the course: straight, slower as he comes near. Farther away he finds his way as ever
func _walk_to(to: Vector3, speed: float, dt: float, near: float) -> bool:
	var d := LivingMover._flat_(to - man.at)
	if absf(d.z) > .9 or d.x < -1.0 or man.at.y < -.05 and not _on: return _go(to, speed, dt, near)
	_path = PackedVector3Array(); _to = Vector3.INF
	if d.length() < .7: man.face = PI * .5
	_there = d.length() < (.30 if _there else near)
	if _there: return true
	man.want = (d * 1.4).limit_length(speed) + d.normalized() * .1; _slow_to_come(dt, 0.0); return false


func _named(n: String) -> int:
	for k in yard.course.size(): if yard.course[k].name == n: return k
	return 0


func _next() -> void: _step += 1; _path = PackedVector3Array(); _to = Vector3.INF; _stuck = 0.0; _bold = false


## At the edge: until the platform is there and stands still
func _wait_for(o: Yard.Solid) -> void:
	man.want = Vector3.ZERO; man.face = PI * .5
	if absf(o.at.x - o.path[0].x) < .10 and o.rests > 1.5 and o.go.length() < .05: _bold = true; _next()


## On a platform: to its middle, then off at the other end
func _ride(c: Dictionary, _dt: float) -> void:
	var o: Yard.Solid = c.ride; man.face = PI * .5; var there := o.at.x > o.path[1].x - .05 and o.rests > 1.2 and o.go.length() < .05; var next: Yard.Solid = c.get("board")
	if there and (not next or absf(next.at.x - next.path[0].x) < .12): _next(); _bold = true; return
	var to := Vector3(o.at.x + .15, 0, o.at.y) - man.at; to.y = 0.0; man.want = to.limit_length(1.0) * (1.6 if to.length() > .12 else 0.0)


# ---------------------------------------------------------------- what happens to him

## Arrows and stones stop at what is tall
func _shots() -> void:
	for o in arrows.things:
		if o.state != ArrowSense.FLIES: continue
		if yard.wall(o.tip.x, o.tip.z, o.tip.y - Yard.STEP_UP) < 0.0: o.state = ArrowSense.LOOSE if not o.sharp else ArrowSense.LIES; o.v = -o.v * .15 if not o.sharp else Vector3.ZERO


## Pendulums, and people who fall against him
func _knocks(dt: float) -> void:
	for q: Variant in _hurt_by.keys(): _hurt_by[q] -= dt; if _hurt_by[q] <= 0.0: _hurt_by.erase(q)
	var p := man.body.points
	for o in yard.pendulums:
		if _hurt_by.has(o) or o.at.distance_squared_to(man.at) > 9.0: continue
		for k in B.TIP:
			if p[k].distance_to(o.at) < o.ball + B.THICK[k]: _hurt_by[o] = .6; man.push(p[k], o.go.limit_length(4.0) * .9); if o.go.length() > 2.6 and man.state == S.ON: man._fall("the pendulum"); break
	for o in _near:
		if o.man.state != S.FALL or _hurt_by.has(o) or man.state != S.ON: continue
		var v := o.man.body.going(); var c := o.hips()
		if v.length() > 1.0 and Vector2(c.x - man.at.x, c.z - man.at.z).length() < .5: _hurt_by[o] = 1.0; man.push(hips() + Vector3.UP * .3, LivingMover._flat_(v) * .8)


## Two who fight do not stand in each other
func _apart(dt: float) -> void:
	if man.state != S.ON: return
	for o in _near:
		if o.man.state != S.ON: continue
		var d := LivingMover._flat_(man.at - o.man.at); var far := d.length(); var room := .60 * (man._size + o.man._size) * .5
		if far >= room or far < .01: continue
		# nobody walks through anybody: what brings them together stops, and they come apart
		d /= far; var meet := (man.go - o.man.go).dot(d); man.go += d * (maxf(-meet, 0.0) * minf(1.0, dt * 14.0) + (room - far) * 34.0 * dt)


func _drag(dt: float) -> void:
	if carried < 0: return
	var b := man.body; climb.doing = ClimbSense.Do.NOTHING; if not man.dead: man.state = S.FALL; man._since = .2; man.why = "carried"
	b.resting = false; var to := (carry_to - b.points[carried]) * 9.0
	for k in B.COUNT: var w := exp(-b.points[k].distance_squared_to(b.points[carried]) / .05); b._v[k] += (to.limit_length(7.0) - b._v[k]) * minf(1.0, dt * 30.0) * w + Vector3.UP * 9.81 * dt * .2


## As new, on his feet, where he is or where he began
func restored(at_home := false) -> YardMan:
	var at := home if at_home or absf(man.at.x) > Yard.HALF_X or absf(man.at.z) > Yard.HALF_Z else man.at; var o := YardMan.new(yard, at, build, name, man.ability); o.home = home; o.others = others; o.fight.sword = fight.sword; o.fight.deadly = fight.deadly; return o
