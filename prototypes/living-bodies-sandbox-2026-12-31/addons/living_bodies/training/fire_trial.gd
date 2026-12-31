class_name TrainingFire
extends RefCounted
## One man and a fire, measured all the way. `plan`: posture, wounds, body, speed (along +Z), seconds, seed, steep and
## rise (the slope across and along), light ([[part, how much, from where, when], ..]), sources, waters ([{ at, radius,
## deep }]), reach (a place for his right hand), walls ([x, x] beside him), learned (for LivingFire)

const B := preload("res://addons/living_bodies/living_body.gd")

## His right hand goes out to something, whatever that is
class Reach extends LivingSense:
	var to := Vector3.ZERO
	var much := -1.0
	func shape(who: LivingMover, dt: float, _firm: PackedFloat32Array) -> void: much = minf(1.0, much + dt * 1.6); who._arm_to(1, to, Vector3.DOWN, smoothstep(0.0, 1.0, much))


var man: LivingMover
var fire: LivingFire
var plan: Dictionary
var time := 0.0
var m := { out = -1.0, deep = 0.0, pops = 0, jerk = 0.0, most = 0.0, near = 99.0, air = 0.0, fast = 0.0, stuck = 0.0, touched = 0, hand = 0.0, away = 0.0, slip = 0.0 }
var did: Array[int] = []                ## every LivingFire.Do he went through

var _was := PackedVector3Array()
var _v := PackedVector3Array()
var _near := [true, true]


func _init(plan_: Dictionary) -> void:
	plan = plan_; man = LivingMover.new(plan.get("body", TrainingTrial.built()), ground, wall); fire = LivingFire.new(plan.get("learned", {}), plan.get("seed", 1)); if plan.has("reach"): var r := Reach.new(); r.to = plan.reach; man.senses.append(r)
	man.senses.append(fire)
	for n: String in plan.get("wounds", {}): man.wounds[LivingMover.WOUNDS.find(n)] = plan.wounds[n]
	man.posture = LivingMover.POSTURES.find(plan.get("posture", "upright")) as LivingMover.Posture; man._mixed_for = []; man._learn(); man._settle()
	if man.posture != LivingMover.Posture.UPRIGHT: man._way = [[plan.posture, 1.0]]; man._begin(); for k in 90: man.tick(1.0 / 60)
	for s: Dictionary in plan.get("sources", []): fire.flames.sources.append(s)
	for w: Dictionary in plan.get("waters", []): fire.waters.append(w)
	if fire.waters: fire.flames.water = func(x: float, z: float) -> float: return -.06 if _in(x, z) else -99.0


func _in(x: float, z: float) -> bool:
	for w: Dictionary in plan.get("waters", []): if Vector2(x - w.at.x, z - w.at.z).length() < w.radius: return true
	return false


func ground(x: float, z: float) -> float:
	var y: float = x * plan.get("steep", 0.0) + z * plan.get("rise", 0.0)
	for w: Dictionary in plan.get("waters", []): y -= float(w.get("deep", .5)) * smoothstep(0.0, .8, float(w.radius) - Vector2(x - w.at.x, z - w.at.z).length())
	return y


func wall(x: float, _z: float) -> float:
	var w: Array = plan.get("walls", [-9.0, 9.0]); return minf(x - w[0], w[1] - x)


func tick(dt := 1.0 / 60) -> void:
	time += dt; man.want = Vector3(clampf(-man.at.x * .8, -.7, .7) if plan.get("lane", true) else 0.0, 0, 1).normalized() * float(plan.get("speed", 0.0)) if time > .5 else Vector3.ZERO
	for l: Array in plan.get("light", []): if time >= l[3] and time - dt < l[3]: fire.flames.light(man, l[0], l[1], man.parts[1].basis * l[2])
	man.tick(dt); _measure(dt)


func run() -> TrainingFire:
	while time < float(plan.get("seconds", 14.0)): tick()
	return self


func _measure(dt: float) -> void:
	var p := man.body.points; var least := 9.0
	if did.is_empty() or did[-1] != fire.doing: did.append(fire.doing)
	if _was.is_empty(): _was = p.duplicate(); _v.resize(p.size()); return
	for q in B.TIP:
		var v := (p[q] - _was[q]) / dt; var a := (v - _v[q]).length() / dt; _v[q] = v; m.jerk += minf(a, 250.0) * B.HEFT[q] / 83.0 * dt
		if q in [B.HAN_L, B.HAN_R] and fire.doing == LivingFire.Do.PAT: m.hand = maxf(m.hand, (v - man.go).length())
		var arm := q >= B.ELB_L and q <= B.HAN_R
		if a > 260.0 and time > 1.0 and not arm: m.pops += 1
		m.deep = maxf(m.deep, ground(p[q].x, p[q].z) - p[q].y); least = minf(least, p[q].y - ground(p[q].x, p[q].z) - B.THICK[q])
	_was = p.duplicate()
	if least > .03: m.air += dt
	var f := fire.flames; m.most = maxf(m.most, f.warmth(p[B.HEAD])); m.fast = maxf(m.fast, fire.roll.speed if fire.doing == LivingFire.Do.ROLL else 0.0)
	for s in f.sources: if float(s.get("warm", 0.0)) > 0.0: var d := man.at - (s.at as Vector3); d.y = 0.0; m.near = minf(m.near, d.length() - float(s.size) * .5)
	if f.count(): m.stuck += dt
	# what lands, seen by somebody else: the flat of the hand on the part, after it was away from it
	for e in 2:
		if fire._part < 0 or fire.doing != LivingFire.Do.PAT or fire._much[e] < .5: continue
		var palm := man.parts[B.Part.HAND_L + e] * (Vector3(.07 - .14 * e, -.05, 0) * man._size); var gap := minf(LivingFire.gap_(man, palm, fire._part), LivingFire.gap_(man, man.parts[B.Part.HAND_L + e].origin, fire._part))
		if gap < .05 and not _near[e]: m.touched += 1; _near[e] = true
		elif gap > .075: _near[e] = false


## What came of it
func report() -> Dictionary:
	var o := m.duplicate(); var f := fire.flames; o.erase("away"); o.erase("slip"); o.lit = f.count(); o.harm = 0.0
	for q in f.harm: o.harm += q
	o.strokes = fire.log_.strokes; o.landed = fire.log_.landed; o.turns = fire.log_.turns; o.noticed = fire.log_.noticed; o.end = man.doing(); o.falls = man.log_.falls; o.did = ", ".join(did.map(func(q: int) -> String: return LivingFire.NAMES[q])); return o
