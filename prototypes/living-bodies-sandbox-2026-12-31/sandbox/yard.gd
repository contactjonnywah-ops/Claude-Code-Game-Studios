# PROTOTYPE - NOT FOR PRODUCTION
class_name Yard
extends RefCounted
## The sandbox as numbers: ground, tall things, water, fires, branches, platforms that move, pendulums and what can be
## climbed. It runs without a picture; YardDraw shows it. What is lower than STEP_UP lies in one map of heights; what is
## taller is a Solid: a wall for who stands beside it, ground for who stands on it.

const HALF_X := 23.0
const HALF_Z := 18.0
const CELL := .05                       ## metres between two heights
const STEP_UP := .42                    ## taller than that nobody just walks up
const NEAR := 3.0                       ## how far wall() looks
const BIN := 2.0
const DRY := -1e6
const PIT := 1.0                        ## how deep the pit of the course is

## Kinds of ground: how well a foot holds (1 dry) and how fast he gets on
const KINDS := {
	floor = { grip = 1.0, pace = 1.0, tint = Color(.40, .41, .43) }, grass = { grip = .95, pace = .95, tint = Color(.32, .42, .24) },
	sand = { grip = .75, pace = .72, tint = Color(.66, .58, .42) }, mud = { grip = .42, pace = .60, tint = Color(.27, .20, .15) },
	ice = { grip = .22, pace = 1.0, tint = Color(.66, .80, .90) }, gravel = { grip = .85, pace = .85, tint = Color(.48, .46, .44) },
	hill = { grip = .95, pace = .95, tint = Color(.36, .44, .27) }, wood = { grip = 1.0, pace = 1.0, tint = Color(.50, .38, .25) },
	pool = { grip = .9, pace = 1.0, tint = Color(.55, .62, .66) },
}


## Something tall
class Solid:
	var name := ""
	var at := Vector2.ZERO              ## its middle, x and z
	var half := Vector2.ONE             ## half its size; round: x is the radius
	var round := false
	var top := 1.0
	var base := -2.0
	var go := Vector3.ZERO              ## how fast it moves now
	var path: Array[Vector2] = []       ## from, to
	var time := 8.0                     ## seconds there and back
	var shift := 0.0
	var rests := 0.0                    ## seconds it still stands at this end
	var kind := "wood"
	## Metres to its side, below zero inside
	func far(x: float, z: float) -> float:
		if round: return Vector2(x - at.x, z - at.y).length() - half.x
		var a := absf(x - at.x) - half.x; var b := absf(z - at.y) - half.y
		return maxf(a, b) if a < 0.0 or b < 0.0 else sqrt(a * a + b * b)


## A ball on a rope
class Pendulum:
	var pivot := Vector3.ZERO
	var long := 2.6
	var ball := .28
	var swing := 1.0                    ## radians to each side
	var time := 2.8
	var shift := 0.0
	var across := Vector3.FORWARD       ## the way it swings
	var at := Vector3.ZERO
	var go := Vector3.ZERO
	func place(t: float) -> Vector3:
		var a := swing * sin(TAU * t / time + shift); return pivot + (across * sin(a) + Vector3.DOWN * cos(a)) * long


var clock := 0.0
var solids: Array[Solid] = []
var movers: Array[Solid] = []           ## those of the solids that move
var pendulums: Array[Pendulum] = []
var things: Array[BendyThing] = []      ## branches, reeds, a curtain, bars
var bars: Array[BendyThing] = []        ## he crawls under these; nobody thinks of ducking there
var fires: Array[Dictionary] = []       ## see LivingFlames.fire()
var pools: Array[Dictionary] = []       ## { rect: Rect2 (x, z), level }
var climbs: Array[Dictionary] = []      ## see ClimbSense: { name, kind, foot, out, top, wide, holds }
var beams: Array[Array] = []             ## [one end, the other]: narrow ways that path() does not find by itself
var zones: Array[Dictionary] = []       ## { name, rect, kind }: kinds of ground
var signs: Array[Array] = []            ## [words, where]
var course: Array[Dictionary] = []      ## the way through the assault course, for YardMan

var _h := PackedFloat32Array()
var _nx := int(HALF_X * 2.0 / CELL) + 1
var _nz := int(HALF_Z * 2.0 / CELL) + 1
var _bins := {}
var _way := AStarGrid2D.new()


func _init() -> void:
	_h.resize(_nx * _nz); _ground(); _stand(); _assault(); _sort(); _find_ways(); tick(0.0)


# ---------------------------------------------------------------- building it

## Sets the height in a rectangle. `f`: (x, z, the height there now) -> height
func _lay(r: Rect2, f: Callable) -> void:
	var i0 := maxi(0, ceili((r.position.x + HALF_X) / CELL - .01)); var i1 := mini(_nx - 1, floori((r.end.x + HALF_X) / CELL + .01)); var j0 := maxi(0, ceili((r.position.y + HALF_Z) / CELL - .01)); var j1 := mini(_nz - 1, floori((r.end.y + HALF_Z) / CELL + .01))
	for j in range(j0, j1 + 1): for i in range(i0, i1 + 1): var n := j * _nx + i; _h[n] = f.call(i * CELL - HALF_X, j * CELL - HALF_Z, _h[n])


func _flat(r: Rect2, y: float) -> void: _lay(r, func(_x: float, _z: float, _y: float) -> float: return y)


func _solid(name: String, at: Vector2, half: Vector2, top: float, kind := "wood", round := false) -> Solid:
	var o := Solid.new(); o.name = name; o.at = at; o.half = half; o.top = top; o.kind = kind; o.round = round; solids.append(o); return o


func _zone(name: String, r: Rect2, kind: String) -> void: zones.append({ name = name, rect = r, kind = kind })


## Kinds of ground in the west, pool and fire in the east, steps and the like in the north
func _ground() -> void:
	var n := FastNoiseLite.new(); n.seed = 4; n.frequency = 1.1
	var lanes := ["grass", "sand", "mud", "ice", "gravel"]
	for k in lanes.size():
		var r := Rect2(-22.0, -7.5 + k * 3.0, 12.0, 3.0); _zone(lanes[k], r, lanes[k]); signs.append([lanes[k], Vector3(-22.4, 1.3, r.get_center().y)])
		var tall: float = [.03, .10, .035, 0.0, .06][k]; var fine: float = [1.6, .55, 2.4, 1.0, 5.0][k]
		if tall > 0.0: _lay(r, func(x: float, z: float, _y: float) -> float: return tall * (.5 + .5 * n.get_noise_2d(x * fine, z * fine)) * smoothstep(0.0, .5, minf(minf(x - r.position.x, r.end.x - x), minf(z - r.position.y, r.end.y - z))))
	# a hill with a steep and an easy side
	var hill := Rect2(-22.0, -17.0, 9.0, 8.0); _zone("hill", hill, "hill"); signs.append(["hill", Vector3(-17.5, 2.6, -13.0)])
	_lay(hill, func(x: float, z: float, _y: float) -> float: var d := Vector2((x + 17.5) / 4.5, (z + 13.0) / 4.0).length(); return 1.5 * smoothstep(1.0, .15, d) + .04 * n.get_noise_2d(x * 2.0, z * 2.0) * smoothstep(1.0, .8, d))
	# steps up and down again
	var up := Rect2(-10.0, -16.0, 6.4, 2.6); _zone("steps", up, "wood"); signs.append(["steps", Vector3(-6.8, 1.9, -16.2)])
	_lay(up, func(x: float, _z: float, _y: float) -> float: return .16 * clampf(floorf(minf(x + 10.0, -3.6 - x) / .32) + 1.0, 0.0, 6.0))
	_sides(up, false, "ns", .96)
	# hurdles
	signs.append(["hurdles", Vector3(1.2, 1.5, -16.2)])
	for k in 4: _hurdle(-2.2 + k * 2.2, -16.0, 2.6, .18 + .07 * k)
	# a beam to balance on, with a step at each end
	var beam := Rect2(-9.0, -11.6, 9.0, 1.2); _zone("balance beam", beam, "wood"); signs.append(["balance beam", Vector3(-4.5, 1.6, -12.0)])
	_flat(Rect2(-9.0, -11.5, .5, 1.0), .16); _flat(Rect2(-8.5, -11.5, .7, 1.0), .32); _flat(Rect2(-7.8, -11.1, 6.6, .2), .34); _flat(Rect2(-1.2, -11.5, .7, 1.0), .32); _flat(Rect2(-.5, -11.5, .5, 1.0), .16)
	beams.append([Vector3(-9.3, 0, -11), Vector3(.3, 0, -11)])
	# posts to go round
	signs.append(["posts", Vector3(4.5, 2.8, -11.9)])
	for k in 5: _solid("post", Vector2(2.6 + k * 1.15, -11.0 + (.55 if k % 2 else -.55)), Vector2(.14, .14), 2.5, "wood", true)
	# the pool: an easy slope at one end, over his head at the other
	var pool := Rect2(12.0, -6.0, 9.0, 7.0); _zone("pool", Rect2(11.6, -6.4, 9.8, 7.8), "pool"); pools.append({ rect = pool, level = -.10 }); signs.append(["pool", Vector3(16.5, 1.4, -6.6)])
	_lay(pool, func(x: float, _z: float, _y: float) -> float: return -2.2 * smoothstep(12.0, 18.0, x) - .06)
	_sides(pool, true, "nse", 0.0)
	# a fire near it
	fires.append(LivingFlames.fire(Vector3(8.8, 0, 3.6), .45)); signs.append(["fire", Vector3(8.8, 1.7, 3.6)])


func _hurdle(x: float, z: float, wide: float, tall: float) -> void:
	_zone("bar", Rect2(x - .05, z, .10, wide), "wood"); _flat(Rect2(x - .05, z, .10, wide), tall)


## The tower with two ladders and the climbing wall, branches, reeds and a curtain
func _stand() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 11
	var tower := _solid("tower", Vector2(15.0, -13.5), Vector2(3.0, 2.0), 3.0); signs.append(["tower: ladder and climbing wall", Vector3(15.0, 4.4, -13.5)])
	_ladder("ladder", Vector3(12.0, 0, -13.5), Vector3.LEFT, tower.top)
	_rock("climbing wall", Vector3(15.2, 0, -11.5), Vector3.BACK, tower.top, 4.4, r)
	var ledge := _solid("low wall", Vector2(7.6, -14.8), Vector2(1.3, .30), 1.15, "floor"); signs.append(["low wall", Vector3(7.6, 2.0, -15.2)])
	_edge("low wall", Vector3(7.6, 0, -14.5), Vector3.BACK, ledge.top, 2.2); _edge("low wall, far side", Vector3(7.6, 0, -15.1), Vector3.FORWARD, ledge.top, 2.2)
	signs.append(["branches, reeds, curtain", Vector3(-5.0, 2.6, 8.4)])
	for k in 3: var side := -1.0 if k % 2 else 1.0; _branch(-8.0 + k * 1.5, 8.0, side, 1.5 - .12 * k)
	things.append(BendyThing.reeds(Vector3(-3.0, 0, 8.0), 1.7, 22, 1.8, 3)); things.append(BendyThing.curtain(Vector3(-1.2, 2.1, 8.0), 1.7, 9, 1.35))
	_turn_quarter(things[-2], Vector3(-3.0, 0, 8.0)); _turn_quarter(things[-1], Vector3(-1.2, 0, 8.0))
	_solid("post", Vector2(-1.2, 7.05), Vector2(.07, .07), 2.15, "wood", true); _solid("post", Vector2(-1.2, 8.95), Vector2(.07, .07), 2.15, "wood", true)


## A branch that hangs over a way along x, from one side
func _branch(x: float, z: float, side: float, y: float) -> void:
	things.append(BendyThing.branch(Vector3(x, y - .05, z + side * 1.15), Vector3(x, y, z - side * .35))); _solid("trunk", Vector2(x, z + side * 1.2), Vector2(.11, .11), 2.6, "wood", true)


## Reeds and curtains are made across z; here he comes along x
static func _turn_quarter(t: BendyThing, mid: Vector3) -> void:
	for r in t.rods:
		var d := r.root - mid; r.root = mid + Vector3(d.z, d.y, -d.x)
		for j in r.rest.size(): r.rest[j] = Vector3(r.rest[j].z, r.rest[j].y, -r.rest[j].x)
		r.place()


func _ladder(name: String, foot: Vector3, out: Vector3, top: float) -> void:
	var o := { name = name, kind = "ladder", foot = foot, out = out, top = top, wide = .44, holds = [] as Array[Vector3] }
	climbs.append(o)


## A wall with holds, near enough to each other that there is always a next one
func _rock(name: String, foot: Vector3, out: Vector3, top: float, wide: float, r: RandomNumberGenerator) -> void:
	var o := { name = name, kind = "rock", foot = foot, out = out, top = top, wide = wide, holds = [] as Array[Vector3] }; var side := Vector3.UP.cross(out)
	var y := .28
	while y < top - .05:
		var x := -wide * .5 + .15
		while x < wide * .5: o.holds.append(foot + side * (x + r.randf_range(-.07, .07)) + Vector3.UP * (y + r.randf_range(-.06, .06))); x += .34
		y += .30
	climbs.append(o)


## A wall low enough to get his hands on top
func _edge(name: String, foot: Vector3, out: Vector3, top: float, wide: float) -> void: climbs.append({ name = name, kind = "edge", foot = foot, out = out, top = top, wide = wide, holds = [] as Array[Vector3] })


## From west to east along the south side
func _assault() -> void:
	const Z := 13.5
	var x0 := -21.0; signs.append(["assault course", Vector3(x0, 2.6, Z - 2.2)]); _zone("course", Rect2(x0 - .8, Z - 1.6, 43.0, 3.2), "gravel")
	_go(x0 + .2, Z, { name = "start" })
	for k in 3: _hurdle(x0 + 1.8 + k * 1.7, Z - 1.5, 3.0, .20 + .07 * k)
	_go(-15.0, Z, { name = "hurdles", run = true })
	# under a bar, then on all fours under a net of bars
	things.append(BendyThing.beam(Vector3(-14.0, 1.46, Z - 1.6), Vector3(-14.0, 1.46, Z + 1.6))); _go(-13.0, Z, { name = "low bar" })
	_go(-12.6, Z, { name = "gets down", posture = 2 }); for k in 3: bars.append(BendyThing.beam(Vector3(-11.8 + k * .8, .98, Z - 1.6), Vector3(-11.8 + k * .8, .98, Z + 1.6), .03))
	_go(-9.3, Z, { name = "crawls" }); _go(-9.0, Z, { name = "gets up", posture = 0 })
	# a pit with platforms that go to and fro
	var pit := Rect2(-7.6, Z - 1.6, 6.8, 3.2); _flat(pit, -PIT); _zone("pit", pit, "mud"); pools.append({ rect = pit, level = -PIT + .30 }); _sides(pit, true, "nwes", 0.0); _sides(Rect2(-7.6, Z + 1.6, 6.8, 1.6), true, "sw", 0.0)
	# out of the pit: a slope on the south side
	_lay(Rect2(-7.6, Z + 1.6, 6.8, 1.6), func(x: float, _z: float, _y: float) -> float: return minf(0.0, -PIT + PIT * clampf((x + 6.6) / 4.4, 0.0, 1.0)))
	for k in 2:
		var o := _solid("platform", Vector2(0, Z), Vector2(.75, .75), 0.0); o.base = -.14; o.time = 13.0; o.shift = 0.0 if k == 0 else PI
		var from := -6.75 + 3.4 * k; o.path = [Vector2(from, Z), Vector2(from + 1.7, Z)]; movers.append(o)
	_go(-7.95, Z, { name = "waits for the platform", board = movers[0] }); _go(0, Z, { name = "rides", ride = movers[0], board = movers[1] }); _go(0, Z, { name = "rides", ride = movers[1], land = -.55 }); _go(-.2, Z, { name = "platforms" })
	# three pendulums over a narrow way
	for k in 3:
		var p := Pendulum.new(); p.pivot = Vector3(1.5 + k * 2.45, 3.6, Z); p.time = 3.6 + .25 * k; p.shift = k * 1.9; pendulums.append(p)
		_go(p.pivot.x - .95, Z, { name = "waits for the pendulum", swing = p }); _go(p.pivot.x + .72, Z, { name = "past it", pace = 2.3 })
	for q: float in [1.5, 6.4]: for s: float in [-2.7, 2.7]: _solid("post", Vector2(q, Z + s), Vector2(.09, .09), 3.6, "wood", true)
	# over a wall
	var w := _solid("wall", Vector2(8.6, Z), Vector2(.28, 1.6), 1.55, "floor"); _edge("wall", Vector3(8.32, 0, Z), Vector3.LEFT, w.top, 2.6); _edge("wall, far side", Vector3(8.88, 0, Z), Vector3.RIGHT, w.top, 2.6)
	_go(8.32, Z, { name = "climbs the wall", climb = climbs.size() - 2 }); _go(9.7, Z, { name = "jumps down", drop = true })
	# a beam over a ditch
	var ditch := Rect2(11.2, Z - 1.6, 4.2, 3.2); _flat(ditch, -.38); _flat(Rect2(11.2, Z - .1, 4.2, .2), 0.0); _go(10.9, Z, { name = "to the beam", tight = true }); _go(15.8, Z, { name = "balances", slow = true })
	# branches, and out over a net of ropes
	_branch(17.0, Z, 1.0, 1.42); _branch(18.4, Z, -1.0, 1.36)
	_go(19.8, Z, { name = "branches" }); _go(21.0, Z, { name = "done", last = true }); signs.append(["finish", Vector3(21.0, 2.4, Z - 2.0)])


func _go(x: float, z: float, more: Dictionary) -> void: more.at = Vector3(x, 0, z); course.append(more)


## Tall things by where they are, so that nobody asks them all
func _sort() -> void:
	for o in solids:
		if o in movers: continue
		var r := Rect2(o.at - o.half * Vector2.ONE, o.half * 2.0) if not o.round else Rect2(o.at - Vector2(o.half.x, o.half.x), Vector2(o.half.x, o.half.x) * 2.0); r = r.grow(NEAR)
		for i in range(floori(r.position.x / BIN), floori(r.end.x / BIN) + 1): for j in range(floori(r.position.y / BIN), floori(r.end.y / BIN) + 1):
			var key := i * 1000 + j; if not _bins.has(key): _bins[key] = [] as Array[Solid]
			_bins[key].append(o)


# ---------------------------------------------------------------- asking it

## Height of what lies lowest there
func low(x: float, z: float) -> float:
	var a := clampf((x + HALF_X) / CELL, 0.0, _nx - 1.001); var b := clampf((z + HALF_Z) / CELL, 0.0, _nz - 1.001)
	var i := int(a); var j := int(b); a -= i; b -= j; var n := j * _nx + i
	return lerpf(lerpf(_h[n], _h[n + 1], a), lerpf(_h[n + _nx], _h[n + _nx + 1], a), b)


## Height of the ground for somebody at the height `up`: the top of a tall thing only if he is not below it
func ground(x: float, z: float, up: float) -> float:
	var y := low(x, z); var all: Variant = _bins.get(floori(x / BIN) * 1000 + floori(z / BIN))
	if all: for o: Solid in all: if o.top > y and o.top <= up + STEP_UP and o.far(x, z) <= 0.0: y = o.top
	if x > -9.0 and x < 0.0 and z > 11.0: for o in movers: if o.top > y and o.top <= up + .38 and o.far(x, z) <= 0.0: y = o.top # from below it is no step
	return y


## Metres to the nearest thing too tall for somebody at the height `up`. `but`: he wants to get close to this one
func wall(x: float, z: float, up: float, but: Solid = null) -> float:
	var d := minf(NEAR, minf(HALF_X - absf(x), HALF_Z - absf(z)) - .1); var all: Variant = _bins.get(floori(x / BIN) * 1000 + floori(z / BIN))
	if all: for o: Solid in all: if o.top > up + STEP_UP: d = minf(d, o.far(x, z) + (1.3 if o == but else 0.0))
	return d


## Where the ground itself stands up like a wall: the sides of a pool, a pit or the steps. [from, to, the way up, its highest]
var cliffs: Array[Array] = []


func _sides(r: Rect2, inside: bool, which: String, high: float) -> void:
	var s := 1.0 if inside else -1.0; var a := r.position; var b := r.end
	for c in which: cliffs.append({ "n": [a, Vector2(b.x, a.y), Vector2(0, -s), high], "s": [Vector2(a.x, b.y), b, Vector2(0, s), high], "w": [a, Vector2(a.x, b.y), Vector2(-s, 0), high], "e": [Vector2(b.x, a.y), b, Vector2(s, 0), high] }[c])


## Metres to the nearest of them that is too high from `up`
func cliff(x: float, z: float, up: float) -> float:
	var d := NEAR; var p := Vector2(x, z)
	for c in cliffs:
		if up >= float(c[3]) - STEP_UP or (p - c[0]).dot(c[2]) > .2: continue
		var q := Geometry2D.get_closest_point_to_segment(p, c[0], c[1]); var far_ := p.distance_to(q); if far_ > 1.2 or far_ >= d: continue
		q += (c[2] as Vector2) * .08; if low(q.x, q.y) > up + STEP_UP: d = far_
	return d


func kind(x: float, z: float) -> Dictionary:
	var o: Dictionary = KINDS.floor
	for q in zones: if (q.rect as Rect2).has_point(Vector2(x, z)): o = KINDS[q.kind]
	return o


func surface(x: float, z: float) -> float:
	for q in pools: if (q.rect as Rect2).has_point(Vector2(x, z)): return q.level
	return DRY


## The tall thing whose top he stands on, or null
func under(p: Vector3) -> Solid:
	for o in solids: if absf(o.top - p.y) < .3 and o.far(p.x, p.z) < .05: return o
	return null


## Everything in it goes on by `dt` seconds. `men`: LivingMovers that touch the branches
func tick(dt: float, men: Array = []) -> void:
	clock += dt
	for o in movers:
		var turn := TAU * clock / o.time + o.shift; var s := .5 - .5 * cos(turn); o.rests = maxf(0.0, .70 - wrapf(turn, -PI * .5, PI * .5)) / TAU * o.time; s = smoothstep(.12, .88, s); var to := o.path[0].lerp(o.path[1], s); o.go = Vector3(to.x - o.at.x, 0, to.y - o.at.y) / dt if dt > 0.0 else Vector3.ZERO; o.at = to
	for p in pendulums: var was := p.at; p.at = p.place(clock); p.go = (p.at - was) / dt if dt > 0.0 else Vector3.ZERO
	if dt > 0.0: for t in things + bars: t.tick(dt, men)


# ---------------------------------------------------------------- finding a way

func _find_ways() -> void:
	_way.region = Rect2i(0, 0, int(HALF_X * 4.0), int(HALF_Z * 4.0)); _way.cell_size = Vector2(.5, .5); _way.offset = Vector2(.25 - HALF_X, .25 - HALF_Z); _way.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; _way.update()
	for i in _way.region.size.x: for j in _way.region.size.y:
		var p := _way.get_point_position(Vector2i(i, j)); var y := low(p.x, p.y); var steep := 0.0
		for d: Vector2 in [Vector2(.5, 0), Vector2(-.5, 0), Vector2(0, .5), Vector2(0, -.5)]: for s: float in [.5, 1.0]: steep = maxf(steep, absf(low(p.x + d.x * s, p.y + d.y * s) - y))
		if wall(p.x, p.y, y) < .30 or steep > .36: _way.set_point_solid(Vector2i(i, j))
		elif surface(p.x, p.y) > y: _way.set_point_weight_scale(Vector2i(i, j), 2.5)
		for c in cliffs: var e := Geometry2D.get_closest_point_to_segment(p, c[0], c[1]); var n: Vector2 = c[2] * .1; if p.distance_to(e) < .4 and absf(low(e.x + n.x, e.y + n.y) - low(e.x - n.x, e.y - n.y)) > STEP_UP: _way.set_point_solid(Vector2i(i, j)) # not along an edge
		for f in fires: if Vector2(f.at.x, f.at.z).distance_to(p) < .9: _way.set_point_solid(Vector2i(i, j))
		for o in movers: if y < o.base - .3 and absf(p.y - o.path[0].y) < o.half.y + .35 and p.x > o.path[0].x - o.half.x - .35 and p.x < o.path[1].x + o.half.x + .35: _way.set_point_weight_scale(Vector2i(i, j), 5.0) # nor in the pit where the platforms come by
		for o in pendulums: if absf(p.x - o.pivot.x) < .75 and absf(p.y - o.pivot.z) < 3.3: _way.set_point_solid(Vector2i(i, j)) # nobody walks under it who can go round


## Corners on the way from one place to another, both on the lowest ground
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	for q in beams:
		if absf(to.z - q[0].z) < .30 and to.x > q[0].x + .6 and to.x < q[1].x - .6 and absf(from.z - to.z) + maxf(0.0, maxf(q[0].x - from.x, from.x - q[1].x)) > .25:
			var way := path(from, q[0] if from.x < to.x else q[1]); way.append(Vector3(to.x, 0, q[0].z)); return way
	var a := _cell(from); var b := _cell(to); var o := PackedVector3Array()
	if a == b or a.x < 0 or b.x < 0: o.append(to); return o
	var all := _way.get_point_path(a, b, true); var here := from
	for k in range(1, all.size()):
		var next := Vector3(all[k].x, 0, all[k].y)
		if not clear(here, next): here = Vector3(all[k - 1].x, 0, all[k - 1].y); o.append(here)
	o.append(to); return o


## The nearest place to this one where somebody can stand
func beside(p: Vector3) -> Vector3:
	if _can_stand(p): return p
	for k in 24 * 16:
		var q := p + Vector3(sin(k * TAU / 24.0), 0, cos(k * TAU / 24.0)) * .25 * (1 + k / 24)
		if absf(q.x) < HALF_X - .8 and absf(q.z) < HALF_Z - .8 and _can_stand(q): return q
	return p


## Not in a tower or a post, not on the rim of a drop, not where a pendulum comes by
func _can_stand(p: Vector3) -> bool:
	for o in solids: if o.top > .5 and o.path.is_empty() and o.far(p.x, p.z) < .30: return false
	for o in movers: if absf(p.z - o.path[0].y) < o.half.y + .35 and p.x > o.path[0].x - o.half.x - .35 and p.x < o.path[1].x + o.half.x + .35: return false
	for o in pendulums: if absf(p.x - o.pivot.x) < .7 and absf(p.z - o.pivot.z) < 3.0: return false
	var y := low(p.x, p.z)
	for d: Vector2 in [Vector2(.35, 0), Vector2(-.35, 0), Vector2(0, .35), Vector2(0, -.35)]: if absf(low(p.x + d.x, p.z + d.y) - y) > .5: return false
	return true


func _cell(p: Vector3) -> Vector2i:
	var c := Vector2i(int((p.x + HALF_X) * 2.0), int((p.z + HALF_Z) * 2.0)).clamp(Vector2i.ZERO, _way.region.size - Vector2i.ONE); var best := Vector2i(-1, -1); var least := 99.0; var y := low(p.x, p.z)
	for i in range(-3, 4): for j in range(-3, 4):
		var q := c + Vector2i(i, j)
		if not _way.is_in_boundsv(q) or _way.is_point_solid(q): continue
		var at := _way.get_point_position(q); var d := Vector2(i, j).length() + (50.0 if absf(low(at.x, at.y) - y) > STEP_UP else 0.0) # not up on the rim when he is down there
		if d < least: least = d; best = q
	return best


## Nothing between them that he has to go round
func clear(a: Vector3, b: Vector3) -> bool:
	var long := Vector2(b.x - a.x, b.z - a.z).length(); var n := ceili(long / .3)
	for k in range(0, n + 1):
		var p := a.lerp(b, float(k) / maxi(n, 1)); var c := Vector2i(int((p.x + HALF_X) * 2.0), int((p.z + HALF_Z) * 2.0))
		if _way.is_in_boundsv(c) and (_way.is_point_solid(c) or _way.get_point_weight_scale(c) > 1.0) and k > 1 and k < n - 1: return false
	return true


## What there is to climb to the top of `o`
func climbs_to(o: Solid) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for c in climbs: var p: Vector3 = c.foot - c.out * .1; if o.far(p.x, p.z) < .02: all.append(c)
	return all


## And the other way round: what `c` leads up to
func solid_of(c: Dictionary) -> Solid:
	var p: Vector3 = c.foot - c.out * .1
	for o in solids: if absf(o.top - c.top) < .01 and o.far(p.x, p.z) < .02: return o
	return null
