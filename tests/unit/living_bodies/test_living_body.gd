extends RefCounted
## What a falling body promises. A test gives back what is wrong, or nothing.

const B := preload("res://addons/living_bodies/living_body.gd")
## A man standing with his arms out
const REST: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0, .71, .02), Vector3(.19, .46, 0), Vector3(-.19, .46, 0), Vector3(.422, .286, 0), Vector3(-.422, .286, 0), Vector3(.10, -.03, 0), Vector3(-.10, -.03, 0), Vector3(.128, -.459, .012), Vector3(-.128, -.459, .012), Vector3(.422, .286, 0), Vector3(-.422, .286, 0), Vector3(.638, .124, 0), Vector3(-.638, .124, 0), Vector3(.150, -.888, 0), Vector3(-.150, -.888, 0), Vector3(0, 0, 0)]


func _flat(_x: float, _z: float) -> float: return 0.0
func _steep(x: float, _z: float) -> float: return x * .84
func _open(_x: float, _z: float) -> float: return 99.0
func _by_wall(_x: float, z: float) -> float: return z + .7


func _man(ground: Callable, wall: Callable, turn := 0.0, at := Vector3.ZERO) -> LivingBody:
	var q: Array[Transform3D] = []; var b := Basis(Vector3.UP, turn)
	at.y = ground.call(at.x, at.z) + 1.0
	for r in REST: q.append(Transform3D(b, at + b * r))
	return B.new(q, q, q[B.Part.HAND_R] * Vector3(0, -.3, .85), {}, ground, wall)


## Pushes him and waits until he lies
func _fell(o: LivingBody, push: Vector3, seconds := 7.0) -> String:
	o.hit(o.points[B.SHO_L].lerp(o.points[B.SHO_R], .5), push)
	for k in int(seconds * 60):
		o.tick(1.0 / 60)
		if o.resting: break
	for p in o.points: if not p.is_finite(): return "he flew apart"
	return "" if o.resting else "he still moves after %.0f s" % seconds


func _sunk(o: LivingBody, ground: Callable) -> String:
	for k in B.COUNT:
		var p := o.points[k]
		if p.y < ground.call(p.x, p.z) - .02: return "point %d is %.2f m under the ground" % [k, ground.call(p.x, p.z) - p.y]
	return ""


func test_he_starts_in_the_pose_he_was_in() -> String:
	var o := _man(_flat, _open, .7); var was := o.parts.duplicate(); o.tick(.0001)
	for k in 17:
		if o.parts[k].origin.distance_to(was[k].origin) > .001 or not o.parts[k].basis.is_equal_approx(was[k].basis): return "part %d jumped" % k
	return ""


func test_he_falls_flat_and_lies_still() -> String:
	for push: Vector3 in [Vector3(0, 0, 2.5), Vector3(0, 0, -2.5), Vector3(2.5, 0, 0), Vector3(0, 0, .3)]:
		var o := _man(_flat, _open); var bad := _fell(o, push)
		if not bad: bad = _sunk(o, _flat)
		if not bad and o.points[B.HIP_L].y > .4: bad = "his hips are still %.2f m up" % o.points[B.HIP_L].y
		if not bad and o.points[B.HEAD].y > .55: bad = "his head is still %.2f m up" % o.points[B.HEAD].y
		if bad: return "%s: %s" % [push, bad]
	return ""


func test_he_lies_on_a_steep_slope() -> String:
	for turn: float in [0.0, 1.6, 3.1]:
		var o := _man(_steep, _open, turn); var bad := _fell(o, Vector3(1, 0, 0))
		if not bad: bad = _sunk(o, _steep)
		for k: int in [B.HIP_L, B.SHO_L, B.HIP_R, B.SHO_R]:
			var up := (o.points[k].y - o.points[k].x * .84) * .766
			if not bad and up > .5: bad = "point %d floats %.2f m over the slope" % [k, up]
		if bad: return "%.1f: %s" % [turn, bad]
	return ""


func test_a_wall_stops_him() -> String:
	var o := _man(_flat, _by_wall); var bad := _fell(o, Vector3(0, 0, -4))
	for k in B.COUNT:
		if not bad and o.points[k].z < -.72: bad = "point %d is %.2f m in the wall" % [k, -.7 - o.points[k].z]
	return bad


func test_he_lies_on_somebody_else() -> String:
	var a := _man(_flat, _open); var bad := _fell(a, Vector3(0, 0, 2.5))
	if bad: return bad
	var mid := (a.points[B.HIP_L] + a.points[B.SHO_R]) * .5
	var o := _man(_flat, _open, PI * .5, mid + Vector3(-.75, 0, 0)); o.heap = [a.points]; bad = _fell(o, Vector3(2.5, 0, 0))
	if bad: return bad
	var top := 0.0
	for k: int in B.TIP:
		for limb: Array in B.LIMBS:
			var d: float = o.points[k].distance_to(Geometry3D.get_closest_point_to_segment(o.points[k], a.points[limb[0]], a.points[limb[1]])) - limb[2]
			if d < -.03: return "point %d is %.2f m inside the other" % [k, -d]
	for k: int in [B.HIP_L, B.HIP_R, B.SHO_L, B.SHO_R]: top = maxf(top, o.points[k].y)
	return "" if top > .22 else "he lies beside him, not on him (%.2f)" % top


func test_bones_keep_their_length_and_knees_their_way() -> String:
	var o := _man(_flat, _open); var bones := [[B.HIP_L, B.KNE_L], [B.KNE_R, B.ANK_R], [B.SHO_L, B.ELB_L], [B.HIP_L, B.HIP_R], [B.ELB_R, B.HAN_R]]; var long := bones.map(func(q: Array) -> float: return o.points[q[0]].distance_to(o.points[q[1]]))
	o.hit(o.points[B.SHO_L], Vector3(3, 1, -4))
	for k in 300:
		o.tick(1.0 / 60)
		for i in bones.size():
			var l: float = o.points[bones[i][0]].distance_to(o.points[bones[i][1]])
			if absf(l - long[i]) > long[i] * .08: return "bone %d is %.2f instead of %.2f" % [i, l, long[i]]
		for e in 2:
			var shin: Vector3 = o.points[B.ANK_L + e] - o.points[B.KNE_L + e]; var ahead: Vector3 = o.parts[B.Part.THIGH_L + e].basis.z
			if shin.normalized().dot(ahead) > .35: return "a knee bends forwards by %.2f" % shin.normalized().dot(ahead)
	return ""


func test_slow_motion_ends_in_the_same_place() -> String:
	var a := _man(_flat, _open); var b := _man(_flat, _open)
	for o: LivingBody in [a, b]: o.hit(o.points[B.SHO_L], Vector3(0, 0, 3))
	for k in 60: a.tick(1.0 / 60)
	for k in 300: b.tick(1.0 / 300)
	var off := a.points[B.HEAD].distance_to(b.points[B.HEAD])
	return "" if off < .12 else "%.2f m apart" % off


## The pose of a man on his feet, for as long as his muscles work
func _stand(o: LivingBody, q: Array[Transform3D], seconds: float) -> void:
	for k in int(seconds * 60): o.follow(q, q[B.Part.HAND_R] * Vector3(0, -.3, .85), 1.0 / 60); o.tick(1.0 / 60)


func _alive() -> Array:
	var o := _man(_flat, _open); var q := o.parts.duplicate(); o.follow(q, o.points[B.TIP], 0.0); return [o, q]


func test_a_living_man_keeps_his_pose() -> String:
	var a := _alive(); var o: LivingBody = a[0]; var was := o.points.duplicate(); _stand(o, a[1], 2.0)
	for k: int in [B.HEAD, B.HIP_L, B.HAN_R, B.ANK_L]:
		if o.points[k].distance_to(was[k]) > .06: return "point %d wandered %.2f m" % [k, o.points[k].distance_to(was[k])]
	return "" if o.calm() else "he is not calm"


func test_he_sways_away_from_the_blow_and_comes_back() -> String:
	for way: float in [1.0, -1.0]:
		var a := _alive(); var o: LivingBody = a[0]; var was := o.points[B.HEAD]; o.hit(o.points[B.SHO_L].lerp(o.points[B.SHO_R], .5), Vector3(0, 0, 2.4 * way)); var most := 0.0
		for k in 30: _stand(o, a[1], 1.0 / 60); most = maxf(most, (o.points[B.HEAD].z - was.z) * way)
		if most < .08: return "his head moved only %.2f m" % most
		_stand(o, a[1], 2.5)
		if o.points[B.HEAD].distance_to(was) > .08 or not o.calm(): return "he did not come back: %.2f m" % o.points[B.HEAD].distance_to(was)
	return ""


func test_a_hard_push_makes_him_step_and_not_fall() -> String:
	var a := _alive(); var o: LivingBody = a[0]; o.hit(o.points[B.SHO_L].lerp(o.points[B.HIP_L], .5), Vector3(5, 0, 0)); _stand(o, a[1], 3.0)
	if o.steps == 0: return "he took no step"
	return "" if o.points[B.HEAD].y > 1.5 else "he fell"


func test_his_hand_goes_to_the_wound_and_leaves_it() -> String:
	var a := _alive(); var o: LivingBody = a[0]; o.hit(o.parts[B.Part.CHEST] * Vector3(.05, .25, .15), Vector3(0, 0, -2), 2.4); _stand(o, a[1], .9)
	var off := o.points[B.HAN_L].distance_to(o.parts[B.Part.CHEST] * Vector3(.05, .25, .15))
	if off > .14: return "his hand is %.2f m from it" % off
	_stand(o, a[1], 3.0)
	return "" if o.calm() else "he still holds it"


func test_he_goes_to_his_knee_and_gets_up() -> String:
	var a := _alive(); var o: LivingBody = a[0]; o.kneel = 1.0; _stand(o, a[1], 1.0); var low := minf(o.points[B.KNE_L].y, o.points[B.KNE_R].y)
	if low > .16 or o.points[B.HIP_L].y > .75: return "knee %.2f, hips %.2f m up" % [low, o.points[B.HIP_L].y]
	if o.points[B.HEAD].y < .9: return "he fell over"
	o.kneel = 0.0; _stand(o, a[1], 1.2)
	return "" if o.points[B.HIP_L].y > .9 and o.calm() else "he is not up: hips %.2f" % o.points[B.HIP_L].y


func _head(y: float, turn: Basis) -> Transform3D: return Transform3D(turn, Vector3(0, y, 0))


## Brings his head down in half a second, and gives back his hat
func _down(turn: Basis, to: float) -> WornHat:
	var hat := WornHat.new(_head(1.2, turn), .33, -.04, .17, _flat, _open)
	for k in 31: hat.tick(1.0 / 60, _head(lerpf(1.2, to, k / 30.0), turn))
	return hat


func test_the_ground_shoves_the_hat_off_from_the_side_but_not_onto_the_crown() -> String:
	if _down(Basis(Vector3.RIGHT, PI * .5), .13).worn: return "it stays on when he falls on his face"
	if _down(Basis(Vector3.BACK, PI * .5), .13).worn: return "it stays on when he falls on his side"
	if not _down(Basis(Vector3.RIGHT, PI * .94), .22).worn: return "it comes off when the ground presses it on"
	if not _down(Basis.IDENTITY, .8).worn: return "it comes off and nothing touched it"
	return ""


func test_a_lost_hat_comes_to_rest_on_the_ground() -> String:
	var turn := Basis(Vector3.RIGHT, PI * .5); var hat := _down(turn, .13)
	for k in 480: hat.tick(1.0 / 60, _head(.13, turn))
	for p in hat.points: if not p.is_finite() or p.y < -.02: return "it is in the ground"
	if not hat.resting: return "it never lies still"
	return "" if hat.at.origin.length() < 2.5 and hat.at.origin.y < .5 else "it flew to %s" % hat.at.origin


func test_a_wall_or_a_body_shoves_the_hat_off_too() -> String:
	var wall := func(x: float, _z: float) -> float: return 1.0 - x
	var hat := WornHat.new(_head(1.5, Basis.IDENTITY), .33, -.04, .17, _flat, wall)
	for k in 31: hat.tick(1.0 / 60, Transform3D(Basis.IDENTITY, Vector3(k / 30.0 * .85, 1.5, 0)))
	if hat.worn: return "a wall leaves it on"
	for k in 480: hat.tick(1.0 / 60, Transform3D(Basis.IDENTITY, Vector3(.85, 1.5, 0)))
	for p in hat.points: if p.x > 1.03: return "it went through the wall"
	# somebody lies there; the brim comes down on him well above the ground
	var other := PackedVector3Array(); other.resize(B.COUNT); other.fill(Vector3(50, 0, 50))
	other[B.HIP_L] = Vector3(-.5, .5, .3); other[B.SHO_L] = Vector3(.5, .5, .3)
	hat = WornHat.new(_head(1.2, Basis.IDENTITY), .33, -.04, .17, _flat, _open); hat.heap = [PackedVector3Array(), other]
	for k in 31:
		if hat.worn: hat.tick(1.0 / 60, _head(lerpf(1.2, .5, k / 30.0), Basis.IDENTITY))
	return "it stays on when it meets somebody" if hat.worn else ""


## A rider's legs are spread: his knees must not end up the wrong way round either
func test_a_man_with_spread_legs_falls_with_sound_knees() -> String:
	for way in 8:
		var q: Array[Transform3D] = []
		for r in REST: q.append(Transform3D(Basis(), Vector3(0, 1.5, 0) + r))
		for e in 2:
			var side := 1.0 - 2.0 * e; var knee := q[B.Part.THIGH_L + e].origin + Vector3(.26 * side, -.17, .30); q[B.Part.SHIN_L + e].origin = knee; q[B.Part.FOOT_L + e].origin = knee + Vector3(.02 * side, -.42, -.06)
		var o := B.new(q, q, q[B.Part.HAND_R] * Vector3(0, -.3, .85), {}, _flat, _open); o.die(); var bad := _fell(o, Vector3(3, 0, 0).rotated(Vector3.UP, way * PI * .25), 9.0)
		if bad: return bad
		var f := B._torso(o.points, true)
		for e in 2:
			var d := (o.points[B.KNE_L + e] - o.points[B.HIP_L + e]).normalized(); var turn := (d - f.y) / maxf(1.0 - f.y.dot(d), .05); var bend := (o.points[B.ANK_L + e] - o.points[B.KNE_L + e]).dot(f.z - turn * f.z.dot(d))
			if bend > .08: return "pushed from side %d a knee ends %.2f m the wrong way" % [way, bend]
	return ""


## However far a knee folds, the front of the shin stays on the side of the knee: past a right angle it was once drawn back to front
func test_a_folded_shin_is_not_drawn_back_to_front() -> String:
	const L := preload("res://addons/living_bodies/living_body.gd"); var pose := TrainingTrial.built(); var p := L.outline(pose, pose[L.Part.HAND_R].origin); var bad := ""
	for fold: float in [20.0, 80.0, 100.0, 130.0]:
		for e in 2:
			p[L.KNE_L + e] = p[L.HIP_L + e] + Vector3(0, 0, .42); p[L.ANK_L + e] = p[L.KNE_L + e] + Vector3(0, 0, .42).rotated(Vector3.RIGHT, deg_to_rad(fold)); p[L.TOE_L + e] = p[L.ANK_L + e] + Vector3(0, 0, .16).rotated(Vector3.RIGHT, deg_to_rad(fold - 70.0))
		var flex: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]; var o := L.limbs(p, flex); var front := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(fold))
		for q: int in [L.Part.SHIN_L, L.Part.SHIN_R]: if (o[q] as Basis).z.dot(front) < .9: bad += "folded %d: off by %d degrees; " % [fold, rad_to_deg((o[q] as Basis).z.angle_to(front))]
	return bad


## A forearm turns the palm up by 85 degrees and down by 75, and no wrist bends further than a wrist does, whatever is asked of it
func test_a_hand_turns_no_further_than_a_forearm_lets_it() -> String:
	for e in 2:
		var out := 1.0 - 2.0 * e; var along := (B.ARM * Vector3(out, 1, 1)).normalized()
		for by in range(-170, 180, 20):
			for axis: Vector3 in [Vector3.BACK, Vector3.BACK.cross(along), Vector3(.5, .6, .62).normalized()]:
				for bend: int in [0, 30, 120]:
					var q := B.wrist(Quaternion(along, deg_to_rad(by)) * Quaternion(axis, deg_to_rad(bend)), e); var turn := rad_to_deg(wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(along), q.w), -PI, PI)) * out
					if turn < -86.0 or turn > 76.0: return "arm %d, asked for %d and %d: the palm turned %.0f degrees" % [e, by, bend, turn]
					var off := rad_to_deg((Basis(q) * along).angle_to(along))
					if off > 66.0: return "arm %d, asked for %d and %d: the wrist bent %.0f degrees" % [e, by, bend, off]
		var kept := B.wrist(Quaternion(along, .5) * Quaternion(Vector3.BACK, .4), e)
		if kept.angle_to(Quaternion(along, .5) * Quaternion(Vector3.BACK, .4)) > .01: return "a hand that is fine was changed"
	return ""


## Whichever way he is thrown, his arms do not stay rolled further than a shoulder rolls, nor behind his back
func test_arms_of_a_falling_man_stay_sound() -> String:
	for n in 8:
		var o := _man(_flat, _open); var long := [0, 0, 0, 0]; o.hit(o.points[B.SHO_L], Vector3(0, 0, 3).rotated(Vector3.UP, n * PI / 4.0))
		for k in 240:
			o.tick(1.0 / 60); var p := o.points; var g := B._torso(p, false)
			for e in 2:
				var out := g.x * (1.0 - 2.0 * e); var u := (p[B.ELB_L + e] - p[B.SHO_L + e]).normalized(); var w := (p[B.HAN_L + e] - p[B.ELB_L + e]).normalized(); var c := B.crease(g, u, e); var s := w - u * w.dot(u); var h := p[B.HAN_L + e] - p[B.SHO_L + e]
				long[e] = long[e] + 1 if s.length() > .35 and absf(atan2(s.dot(c[1]), s.dot(c[0]))) > 1.75 else 0
				long[2 + e] = long[2 + e] + 1 if h.dot(g.z) < -.12 and h.dot(out) < -.10 else 0
				if long[e] > 15: return "thrown %d: arm %d rolled too far for a quarter of a second" % [n * 45, e]
				if long[2 + e] > 15: return "thrown %d: hand %d behind his back" % [n * 45, e]
	return ""


## His trunk does not stand on hips that are already down
func test_his_trunk_goes_down_with_him() -> String:
	for way: float in [0.0, PI / 2, PI]:
		var a := _alive(); var o: LivingBody = a[0]; _stand(o, a[1], .3); o.hit(o.points[B.SHO_L].lerp(o.points[B.SHO_R], .5), Vector3(0, 0, 2).rotated(Vector3.UP, way)); o.die(); var late := 0
		for k in 180:
			o.tick(1.0 / 60); var p := o.points; var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5
			if hips.y < .35 and Vector3.UP.angle_to((p[B.SHO_L] + p[B.SHO_R]) * .5 - hips) < deg_to_rad(60): late += 1
		if late > 18: return "thrown %.1f: upright for %.2f s on hips that are down" % [way, late / 60.0]
	return ""
