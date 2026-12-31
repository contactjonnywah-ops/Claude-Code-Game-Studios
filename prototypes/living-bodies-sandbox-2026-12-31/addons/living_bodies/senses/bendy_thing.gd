class_name BendyThing
extends RefCounted
## Something that hangs or stands in somebody's way: a branch, a rope curtain, reeds, a light door, or a beam that
## never gives way. Each rod of it is clamped at one end and bends in a few joints; it has weight and stiffness,
## pushes back on whoever pushes it, and swishes back when it is let go.
##
##     var twig := BendyThing.branch(Vector3(1.2, 1.5, 4), Vector3(-.3, 1.5, 4), .009)
##     twig.tick(delta, [man])     # after man.tick(delta), once a picture

enum Kind { BRANCH, ROPE, REED, DOOR, BEAM }

const JOINTS := 6
const SUB := 3                          ## steps in one picture
const WOOD := 7.0e9                     ## how stiff green wood is, N/m2. Nobody can see whether it really is wood
const HEAVY := 850.0                    ## and what a cubic metre of it weighs
const PALM := .09                       ## from the wrist to the middle of the hand, metres for a man of LivingMover.LEG
const SKIN := .04                       ## how thick a hand is
const B := preload("res://addons/living_bodies/living_body.gd")
## What of him it can touch: from, to, how thick, what it is called. -1: the middle of the shoulders, -2: of the hips
const LIMBS: Array = [[B.HEAD, B.HEAD, .115, "head"], [-1, -2, .135, "trunk"], [B.SHO_L, B.SHO_R, .065, "trunk"], [B.SHO_L, B.ELB_L, .05, "arm_l"], [B.SHO_R, B.ELB_R, .05, "arm_r"], [B.ELB_L, B.HAN_L, .042, "arm_l"], [B.ELB_R, B.HAN_R, .042, "arm_r"], [B.HIP_L, B.KNE_L, .075, "leg"], [B.HIP_R, B.KNE_R, .075, "leg"], [B.KNE_L, B.ANK_L, .055, "leg"], [B.KNE_R, B.ANK_R, .055, "leg"]]


class Rod:
	var root := Vector3.ZERO            ## where it is clamped
	var rest := PackedVector3Array()    ## each piece as it lies when nobody touches it
	var turn := PackedVector3Array()    ## how far each joint is bent, as an axis times an angle
	var spin := PackedVector3Array()
	var stiff := PackedFloat32Array()   ## newton metres for each radian
	var calm := PackedFloat32Array()    ## and for each radian a second
	var inert := PackedFloat32Array()
	var mass := PackedFloat32Array()    ## of each piece
	var thick := PackedFloat32Array()   ## radius of each piece
	var points := PackedVector3Array()  ## where it is now: JOINTS + 1
	var long := 0.0
	var still := true                   ## nobody has touched it, and it does not swing
	var was := PackedVector3Array()     # turn, a step ago

	func place() -> void:
		var q := Vector3.ZERO; var p := root; points[0] = p
		for j in rest.size():
			q += turn[j]; var a := q.length(); p += rest[j].rotated(q / a, a) if a > 1e-5 else rest[j]; points[j + 1] = p

	## The place on it nearest to `p`: [where, how far along, 0 to JOINTS]
	func near(p: Vector3) -> Array:
		var best := points[0]; var at := 0.0; var least := 1e9
		for j in rest.size():
			var d := points[j + 1] - points[j]; var s := clampf((p - points[j]).dot(d) / d.length_squared(), 0.0, 1.0); var c := points[j] + d * s; var l := c.distance_squared_to(p)
			if l < least: least = l; best = c; at = j + s
		return [best, at]


var kind := Kind.BRANCH
var rods: Array[Rod] = []
var low := 0.0                          ## a door: its lower and upper edge
var high := 0.0
var hidden := false                     ## in the dark, behind something: nobody sees it coming
var touched: Array[Dictionary] = []     ## in the last picture: { man, part, where, force (N, on him) }
var held := {}                          ## [man, hand 0 or 1] -> { rod, most (N), force }. See take()

var _was := {}                          # man -> his points a picture ago
var _asleep := true


## A branch from `root` to `tip`, `thick` metres in radius where it begins; `leaves`: kilograms on its outer half
static func branch(root: Vector3, tip: Vector3, thick := .009, leaves := .25, droop := .06) -> BendyThing:
	var o := BendyThing.new(); var way := tip - root; var long := way.length(); var r := Rod.new(); r.root = root
	for j in JOINTS: var t := (j + .5) / JOINTS; _piece(r, way / JOINTS + Vector3.UP * droop * long * (.5 - t) * .5, thick * lerpf(1.0, .4, t), leaves / (JOINTS - 2) if j > 1 else 0.0, WOOD)
	_done(r, .16); o.rods.append(r); return o


## Thin stalks that stand in the ground, across `wide` metres
static func reeds(mid: Vector3, wide: float, many: int, tall: float, seed_ := 1, thick := .0055) -> BendyThing:
	var o := BendyThing.new(); o.kind = Kind.REED; var n := RandomNumberGenerator.new(); n.seed = seed_
	for k in many:
		var r := Rod.new(); r.root = mid + Vector3(((k + n.randf()) / many - .5) * wide, 0, n.randf_range(-.12, .12)); var up := Vector3(n.randf_range(-.10, .10), 1, n.randf_range(-.10, .10)).normalized() * tall * n.randf_range(.88, 1.1)
		for j in JOINTS: var t := (j + .5) / JOINTS; _piece(r, up / JOINTS, thick * lerpf(1.0, .5, t), .03 if j > 1 else 0.0, WOOD)
		_done(r, .22); o.rods.append(r)
	return o


## Ropes or strips of cloth that hang side by side, `wide` metres across, `long` down from `top`
static func curtain(top: Vector3, wide: float, many: int, long: float, heavy := .22) -> BendyThing:
	var o := BendyThing.new(); o.kind = Kind.ROPE
	for k in many:
		var r := Rod.new(); r.root = top + Vector3(((k + .5) / many - .5) * wide, 0, 0)
		for j in JOINTS: _piece(r, Vector3.DOWN * long / JOINTS, .010, heavy / JOINTS, 0.0)
		_done(r, 0.0)
		for j in JOINTS: r.stiff[j] = .02; r.calm[j] = r.inert[j] * 2.2
		o.rods.append(r)
	return o


## A light door that swings both ways and falls shut by itself. `free`: its other edge when it is shut
static func door(hinge: Vector3, free: Vector3, tall := 1.9, heavy := 7.0, shut := 7.0) -> BendyThing:
	var o := BendyThing.new(); o.kind = Kind.DOOR; o.low = hinge.y; o.high = hinge.y + tall; var r := Rod.new(); r.root = hinge
	for j in JOINTS: _piece(r, (free - hinge) / JOINTS, .018, heavy / JOINTS, 0.0)
	_done(r, 0.0); r.stiff[0] = shut; r.calm[0] = 2.0 * .45 * sqrt(shut * r.inert[0]); o.rods.append(r); return o


## A beam or a thick bough. It does not give way
static func beam(a: Vector3, b: Vector3, thick := .07) -> BendyThing:
	var o := BendyThing.new(); o.kind = Kind.BEAM; var r := Rod.new(); r.root = a
	for j in JOINTS: _piece(r, (b - a) / JOINTS, thick, 0.0, WOOD)
	_done(r, .1); o.rods.append(r); return o


static func _piece(r: Rod, d: Vector3, thick: float, more: float, wood: float) -> void:
	r.rest.append(d); r.thick.append(thick); r.mass.append(PI * thick * thick * d.length() * HEAVY * float(wood > 0.0) + more); r.stiff.append(wood * PI * pow(thick, 4) * .25 / d.length()); r.turn.append(Vector3.ZERO); r.spin.append(Vector3.ZERO); r.long += d.length()


static func _done(r: Rod, calm: float) -> void:
	r.points.resize(JOINTS + 1); r.place()
	for j in JOINTS:
		var i := 0.0
		for q in range(j, JOINTS): i += r.mass[q] * ((r.points[q] + r.points[q + 1]) * .5).distance_squared_to(r.points[j])
		r.inert.append(maxf(i, 1e-4)); r.calm.append(2.0 * calm * sqrt(r.stiff[j] * i))


## Whether it can move at all. Not for his eyes: he has to judge from how it looks, see BranchSense
func gives() -> bool: return kind != Kind.BEAM


## He closes hand `e` round rod `rod`. It slips out when more than `most` newton pull at it
func take(man: LivingMover, e: int, rod: int, most := 90.0) -> void: held[[man, e]] = { rod = rod, most = most, force = 0.0 }; _asleep = false
func let_go(man: LivingMover, e: int) -> void: held.erase([man, e])


static func palm(man: LivingMover, e: int) -> Vector3:
	var p := man.body.points; return p[B.HAN_L + e] + (p[B.HAN_L + e] - p[B.ELB_L + e]).normalized() * PALM * man._size


## Newtons with which it presses on that part of him
func force_on(man: LivingMover, part: String) -> float:
	var o := 0.0
	for t in touched: if t.man == man and t.part == part: o += t.force
	return o


## Goes on by `dt` seconds. `men`: everybody who could touch it
func tick(dt: float, men: Array) -> void:
	touched.clear(); var near: Array[LivingMover] = []
	for man: LivingMover in men:
		for r in rods: if man.body.points[B.HIP_L].distance_to(r.points[JOINTS / 2]) < r.long * .5 + 1.5 * man._size: near.append(man); break
	if _asleep and not near: return
	var h := dt / SUB; var got := {}
	for s in SUB:
		if gives(): for r in rods: _swing(r, h)
		for man in near:
			var now := man.body.points; var was: PackedVector3Array = _was.get(man, now); var f := (s + 1.0) / SUB
			if not got.has(man): var none := PackedVector3Array(); none.resize(B.COUNT); got[man] = [none, {}]
			_meet(man, was, now, f, h, got[man])
		if gives():
			for r in rods:
				if r.still: continue
				for j in JOINTS: r.spin[j] = (r.turn[j] - r.was[j]) / h
	for man: LivingMover in got: _answer(man, got[man], dt)
	_was.clear(); for man in near: _was[man] = man.body.points.duplicate()
	_asleep = near.is_empty()
	for r in rods:
		if r.still: continue
		var most := 0.0; for j in JOINTS: most = maxf(most, r.spin[j].length_squared() + r.turn[j].length_squared())
		r.still = most < 1e-6 and held.is_empty(); _asleep = _asleep and r.still


func _swing(r: Rod, h: float) -> void:
	r.was = r.turn.duplicate(); var on := Vector3.ZERO; if r.still: return
	for j in JOINTS:
		var pull := Vector3.ZERO
		if kind == Kind.ROPE: for q in range(j, JOINTS): pull += ((r.points[q] + r.points[q + 1]) * .5 - r.points[j]).cross(Vector3.DOWN * 9.81 * r.mass[q])
		var m := _soft(r, j, h); var w := r.spin[j]
		var next := (w * r.inert[j] + (pull - r.turn[j] * r.stiff[j]) * h) / m
		# what hangs on a piece stays behind when that piece is thrown
		if j and kind != Kind.DOOR: next -= on * .35
		on = next - w
		if kind == Kind.DOOR: next = Vector3(0, next.y, 0) if j == 0 else Vector3.ZERO
		r.turn[j] += next * h
		if kind == Kind.DOOR and j == 0: r.turn[0].y = clampf(r.turn[0].y, -1.75, 1.75)
	r.place()


## Its weight and its stiffness in one, for a step of `h` seconds
func _soft(r: Rod, j: int, h: float) -> float: return r.inert[j] + h * r.calm[j] + h * h * r.stiff[j]


func _meet(man: LivingMover, was: PackedVector3Array, now: PackedVector3Array, f: float, h: float, got: Array) -> void:
	var p := now.duplicate(); for k in B.COUNT: p[k] = was[k].lerp(now[k], f) + got[0][k]
	var size := man._size; var bodies := []
	for l: Array in LIMBS:
		var a := (p[2] + p[3]) * .5 if l[0] == -1 else p[l[0]]; var b := (p[0] + p[1]) * .5 if l[1] == -2 else p[l[1]]
		if l[3] == "head": a += Vector3.UP * .07 * size; b -= Vector3.UP * .02 * size
		bodies.append([a, b, l[2] * size, l[3], _of(l[0], 2), _of(l[1], 0)])
	for e in 2: var d := (p[B.HAN_L + e] - p[B.ELB_L + e]).normalized(); bodies.append([p[B.HAN_L + e], p[B.HAN_L + e] + d * .15 * size, SKIN * size, ["hand_l", "hand_r"][e], [B.HAN_L + e], [B.HAN_L + e]])
	for b: Array in bodies: b.append((b[0] as Vector3).distance_to(b[1]) * .5); b.append((b[0] + b[1]) * .5)
	for n in rods.size():
		var r := rods[n]; var mid := r.points[JOINTS / 2]; var reach := r.long * .6
		for b: Array in bodies:
			var hand: int = ["hand_l", "hand_r"].find(b[3]); var grip: Dictionary = held.get([man, hand], {}) if hand >= 0 else {}; var holds: bool = grip and grip.rod == n
			if not holds and kind != Kind.DOOR and (b[7] as Vector3).distance_to(mid) > reach + b[6] + .2: continue
			if holds: _touch(man, r, -1, [palm_of(p, hand, size), palm_of(p, hand, size)] + b.slice(2, 6), h, got, grip); continue
			var half: float = r.long / JOINTS * .55 + b[6] + b[2] + r.thick[0]; half *= half
			for j in JOINTS: if kind == Kind.DOOR or r.points[j].lerp(r.points[j + 1], .5).distance_squared_to(b[7]) < half: _touch(man, r, j, b, h, got, {})


static func _of(k: int, first: int) -> Array: return [first, first + 1] if k < 0 else [k]
static func palm_of(p: PackedVector3Array, e: int, size: float) -> Vector3: return p[B.HAN_L + e] + (p[B.HAN_L + e] - p[B.ELB_L + e]).normalized() * PALM * size


## One limb and one piece of a rod: out of each other, each by its weight
func _touch(man: LivingMover, r: Rod, j: int, b: Array, h: float, got: Array, grip: Dictionary) -> void:
	var on_rod: Vector3; var on_him: Vector3
	if grip:
		var c := r.near(b[0]); on_rod = c[0]; on_him = b[0]; j = mini(int(c[1]), JOINTS - 1)
		if c[1] >= JOINTS - .001 and (on_him - on_rod).dot(r.points[JOINTS] - r.points[JOINTS - 1]) > 0.0 and on_him.distance_to(on_rod) > .07: held.erase([man, 0 if b[3] == "hand_l" else 1]); return
	else:
		var a: Vector3 = b[0]; var z: Vector3 = b[1]
		if kind == Kind.DOOR:
			if minf(a.y, z.y) > high or maxf(a.y, z.y) < low: return
			a.y = r.root.y; z.y = r.root.y
			if a.distance_squared_to(z) < 1e-6: z.y += .001
		var c := Geometry3D.get_closest_points_between_segments(r.points[j], r.points[j + 1], a, z + Vector3(0, .0005, 0)); on_rod = c[0]; on_him = c[1]
	var n := on_rod - on_him; var l := n.length(); var room: float = b[2] + r.thick[j]; var deep := room - l
	if not grip and deep <= 0.0 or l < 1e-6: return
	n /= l
	if grip and deep < 0.0: deep = maxf(deep, -.05)
	var free := 0.0; var g := PackedVector3Array(); g.resize(JOINTS)
	if gives():
		for q in j + 1:
			g[q] = (on_rod - r.points[q]).cross(n)
			if kind == Kind.DOOR: g[q] = Vector3(0, g[q].y, 0) if q == 0 else Vector3.ZERO
			free += g[q].length_squared() / _soft(r, q, h)
	# where on the limb: its ends share it
	var along: Vector3 = b[1] - b[0]; var t := clampf((on_him - b[0]).dot(along) / maxf(along.length_squared(), 1e-6), 0.0, 1.0) if not grip and kind != Kind.DOOR else .5; var ends := [[b[4], 1.0 - t], [b[5], t]]; var his := 0.0
	for q: Array in ends: for k: int in q[0]: his += pow(q[1] / q[0].size(), 2) / B.HEFT[k]
	var push := deep / maxf(free + his, 1e-6); var most: float = grip.get("most", 1e9) * h * h
	if grip and push < -most: held.erase([man, 0 if b[3] == "hand_l" else 1]); return
	r.still = false
	if gives():
		for q in j + 1: r.turn[q] += g[q] * push / _soft(r, q, h)
		r.place()
	for q: Array in ends: for k: int in q[0]: got[0][k] -= n * push * (q[1] / q[0].size()) / B.HEFT[k]
	var name: String = b[3]; var force := push / (h * h) / SUB
	if not got[1].has(name): got[1][name] = [Vector3.ZERO, on_him]
	got[1][name][0] -= n * force; got[1][name][1] = on_him


## What it does to him: his limbs give a little, and all of him feels it
func _answer(man: LivingMover, got: Array, dt: float) -> void:
	for k in B.COUNT:
		if got[0][k] == Vector3.ZERO: continue
		var d: Vector3 = got[0][k].limit_length(.05); man.body.points[k] += d; man.body._v[k] += (d / dt * (SUB if gives() else 1)).limit_length(4.0)
	for part: String in got[1]:
		var f: Vector3 = got[1][part][0]; touched.append({ man = man, part = part, where = got[1][part][1], force = f.length() })
		var by := (f * dt / 83.0).limit_length(.25); man.go += Vector3(by.x, 0, by.z); var tall := clampf((got[1][part][1].y - man.at.y - man._low) / man._back, -1.0, 1.3)
		man._pitch_v += by.dot(man._facing()) * tall * 2.0; man._roll_v += by.dot(man._left()) * tall * 1.5
