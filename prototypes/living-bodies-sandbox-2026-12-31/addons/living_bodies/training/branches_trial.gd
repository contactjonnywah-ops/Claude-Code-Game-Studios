class_name BranchTrial
extends RefCounted
## One man, one path with things hanging in it, one try, with everything measured. The same case and seed give the same try.

const B := preload("res://addons/living_bodies/living_body.gd")
const CASES: Array[String] = ["head", "chest", "waist", "row", "run", "crawl", "low_beam", "sit", "curtain", "reeds", "door", "beam", "bough", "hurt_arm", "other_arm", "no_arms", "full", "wrong", "unseen"]
const NOTHING: Array[String] = ["above", "beside", "low"]  ## what he should leave alone

var man: LivingMover
var sense: BranchSense
var things: Array[BendyThing] = []
var plan := { posture = "upright", speed = 1.2, wounds = {}, full = [false, false], seconds = 9.0, build = [1.0, 1.0, 1.0, 1.0], start = 0.0 }
var time := 0.0
var m := { face = 0.0, body = 0.0, hits = 0.0, hold = 0.0, held = 0.0, late = 0.0, jerk = 0.0, danger = 0.0, whip = 0.0, push = 0.0 }

var _was := PackedVector3Array()
var _v := PackedVector3Array()
var _a := PackedVector3Array()
var _hit := {}
var _ticks := 0
var _mark := -1.0
var _speed := 0.0
var _far := 0.0


## `case`: one of CASES or NOTHING; `numbers`: for BranchSense, or null for a man without it
func _init(case: String, seed_: int, numbers: Variant = {}, build := []) -> void:
	var r := RandomNumberGenerator.new(); r.seed = hash(case) % 100000 + seed_ * 7919
	if build: plan.build = build
	var now: Array[Transform3D] = TrainingTrial.built.callv(plan.build); var size: float = plan.build[0]; var tall: float = 1.80 * lerpf(size, plan.build[2], .5)
	var side := 1.0 if (seed_ + hash(case)) % 2 else -1.0; var z := r.randf_range(2.8, 3.4)
	match case:
		"head", "hurt_arm", "other_arm", "no_arms", "full": things = [_twig(r, side, tall * r.randf_range(.80, .95), z)]
		"chest": things = [_twig(r, side, tall * r.randf_range(.66, .77), z)]
		"waist": things = [_twig(r, side, tall * r.randf_range(.52, .62), z)]
		"row": plan.seconds = 12.0; for q in 4: things.append(_twig(r, side * (1.0 if (q + int(r.randf() * 1.3)) % 2 else -1.0), tall * r.randf_range(.68, .95), z + q * r.randf_range(1.0, 1.4)))
		"run": plan.speed = r.randf_range(2.4, 3.0); z += 2.0; for q in 3: things.append(_twig(r, side * (1.0 if q % 2 else -1.0), tall * r.randf_range(.74, .92), z + q * 2.0, .0065))
		"crawl": plan.posture = "crawling"; plan.speed = .5; plan.seconds = 11.0; things = [_twig(r, side, size * r.randf_range(.50, .74), 2.3, .007)]
		"low_beam": plan.posture = "crawling"; plan.speed = .5; plan.seconds = 11.0; things = [BendyThing.beam(Vector3(2, size * r.randf_range(.74, .84), 2.3), Vector3(-2, size * .80, 2.3), .05)]
		"sit": plan.posture = "sitting"; plan.speed = .3; plan.seconds = 12.0; things = [_twig(r, side, size * r.randf_range(.60, .80), 1.6, .007)]
		"curtain": things = [BendyThing.curtain(Vector3(r.randf_range(-.1, .1), tall * 1.12, z), 1.3, 9, tall * r.randf_range(.5, .8))]
		"reeds": plan.speed = 1.0; for q in 4: things.append(BendyThing.reeds(Vector3(0, 0, z + q * .55), 1.5, 6, tall * r.randf_range(.95, 1.15), seed_ * 10 + q))
		"door": things = [BendyThing.door(Vector3(side * .46, .1, z), Vector3(-side * .42, .1, z))]
		"beam": things = [BendyThing.beam(Vector3(2, tall * r.randf_range(.74, .93), z), Vector3(-2, tall * .84, z), r.randf_range(.05, .09))]
		"bough": things = [BendyThing.beam(Vector3(side * 2.0, tall * r.randf_range(.45, .8), z), Vector3(side * r.randf_range(-.12, .10), tall * r.randf_range(.5, .75), z), .06)]
		"wrong": things = [BendyThing.beam(Vector3(side * 1.2, tall * .86, z), Vector3(-side * .5, tall * .86, z), .009)]
		"unseen": things = [_twig(r, side, tall * r.randf_range(.86, .93), z)]; things[0].hidden = true
		"above": things = [_twig(r, side, tall * r.randf_range(1.08, 1.2), z)]
		"beside": things = [BendyThing.branch(Vector3(side * 1.9, tall * .85, z), Vector3(side * r.randf_range(.55, .7), tall * .85, z), .009)]
		"low": things = [_twig(r, side, size * r.randf_range(.08, .16), z)]
	match case:
		"hurt_arm": plan.wounds = { ("arm_l" if side > 0 else "arm_r"): 1.0 }
		"other_arm": plan.wounds = { ("arm_r" if side > 0 else "arm_l"): 1.0 }
		"no_arms": plan.wounds = { arm_l = 1.0, arm_r = 1.0 }
		"full": plan.full = [true, true]
	var flat := func(_x: float, _z: float) -> float: return 0.0
	man = LivingMover.new(now, flat, func(_x: float, _z: float) -> float: return 9.0)
	for w: String in plan.wounds: man.wounds[LivingMover.WOUNDS.find(w)] = plan.wounds[w]
	man.posture = LivingMover.POSTURES.find(plan.posture) as LivingMover.Posture; man._mixed_for = []; man._learn(); man._settle()
	if plan.posture == "sitting": man.face = 0.0
	if man.posture != LivingMover.Posture.UPRIGHT: man._way = [[plan.posture, 1.0]]; man._begin(); man._was = man.body.points.duplicate()
	if numbers != null: sense = BranchSense.new(numbers); sense.things = things; sense.full.assign(plan.full); man.senses.append(sense)


static func _twig(r: RandomNumberGenerator, side: float, y: float, z: float, thick := 0.0) -> BendyThing:
	var from := r.randf_range(.75, 1.25); return BendyThing.branch(Vector3(side * from, y + r.randf_range(-.12, .12), z + r.randf_range(-.25, .25)), Vector3(-side * r.randf_range(.15, .55), y, z), thick if thick else r.randf_range(.0065, .0105), r.randf_range(.12, .35))


func tick(dt := 1.0 / 60) -> void:
	time += dt; _ticks += 1; var speed: float = plan.speed
	man.want = Vector3(clampf(-man.at.x * .8, -.5, .5), 0, 1).normalized() * speed if time > .8 + float(plan.start) else Vector3.ZERO
	man.tick(dt); for t in things: t.tick(dt, [man])
	_measure(dt)


func _measure(dt: float) -> void:
	var p := man.body.points
	if _was.is_empty(): _was = p.duplicate(); _v.resize(p.size()); _a.resize(p.size()); return
	var first := things[0].rods[0].points[3].z; var last := things[-1].rods[0].points[3].z; var in_ := man.at.z > first - 1.6 and man.at.z < last + .9
	if in_ and _mark < 0.0: _mark = time; _far = man.at.z
	if in_: _speed = (man.at.z - _far) / maxf(time - _mark, .2)
	var hot := {}
	for t in things:
		var on := false; var hand := sense.hand_for(t) if sense else -1
		for q in t.touched:
			var part: String = q.part; var f: float = q.force; var soft := .25 if t.rods.size() > 1 else 1.0 # stalks and cloth may brush him
			if part in ["head", "trunk"]:
				var key := [t, part]; hot[key] = true
				if part == "head": m.face += (dt * minf(f, 40.0) * .1 + dt) * soft; m.hits += soft * float(not _hit.has(key))
				else: m.body += (dt * minf(f, 60.0) * .1 + dt * .2) * soft
				if part == "trunk" and q.where.z < man.at.z - .02 and f > 1.0: m.whip += dt * soft
			elif part != "leg": on = on or hand >= 0; m.push += dt * minf(f, 300.0) * .01
		if hand >= 0 and not t.hidden:
			var c := BranchSense._seen(man, sense._mind[t].place); var d: float = c.z - BranchSense._seen(man, p[B.SHO_L + hand]).z
			if d < .62 * sense._reach(man) and d > -.15: m.hold += dt; m.held += dt * float(on)
			if d < .15 and not sense._job[hand].on: m.late += dt
	_hit = hot
	for k in B.TIP:
		var v := (p[k] - _was[k]) / dt; var a := (v - _v[k]) / dt
		if in_ and k in [B.HAN_L, B.HAN_R, B.ELB_L, B.ELB_R, B.HEAD]: m.jerk += minf((a - _a[k]).length() / dt, 9000.0) * dt * .001
		_v[k] = v; _a[k] = a
	if in_: m.danger += man._danger * dt
	_was = p.duplicate()


func over() -> bool:
	if time > float(plan.seconds) + float(plan.start): return true
	for t in things: for r in t.rods: if man.at.z < r.points[3].z + .9: return false
	return true


func run() -> Dictionary:
	while not over(): tick()
	return report()


## What came of it. `through`: he got past; `speed`: share of what he wanted, on the way through
func report() -> Dictionary:
	var o := m.duplicate(); var end := 0.0; for t in things: end = maxf(end, t.rods[0].points[3].z)
	o.through = man.at.z > end + .3; o.speed = _speed / float(plan.speed); o.falls = man.log_.falls; o.trips = man.log_.trips; o.on = o.held / o.hold if o.hold > .05 else 1.0; o.log_ = sense.log_ if sense else {}; o.time = time; return o


## How bad it was. Less is better
static func score(o: Dictionary) -> float:
	return 5.0 * minf(o.face, 1.0) + 1.2 * minf(o.hits, 3) + 1.4 * minf(o.body, 2.0) + 1.5 * minf(o.whip, .5) + 1.2 * (1.0 - o.on) + 2.0 * minf(o.late, .5) + .9 * maxf(0.0, 1.0 - o.speed) + .045 * o.jerk + .5 * o.danger + .5 * o.push + 3.0 * o.falls + 1.0 * o.trips + (0.0 if o.through else 4.0)
