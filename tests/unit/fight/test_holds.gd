extends RefCounted
## His hands and feet on a rock, and his feet while he blocks. A test gives back what is wrong, or nothing.

const P := LivingBody.Part
const DT := 1.0 / 60


# A pose to begin in, seen from himself: standing, his arms hanging
func _stands() -> Array[Transform3D]:
	var o: Array[Transform3D] = []
	for p: Vector3 in [Vector3(0, .93, 0), Vector3(0, .93, 0), Vector3(0, 1.64, .02), Vector3(.19, 1.39, 0), Vector3(-.19, 1.39, 0), Vector3(.25, 1.11, 0), Vector3(-.25, 1.11, 0), Vector3(.10, .90, 0), Vector3(-.10, .90, 0), Vector3(.12, .50, .10), Vector3(-.12, .50, .10),
		Vector3(.25, 1.11, 0), Vector3(-.25, 1.11, 0), Vector3(.28, .84, .08), Vector3(-.28, .84, .08), Vector3(.13, .11, 0), Vector3(-.13, .11, 0), Vector3.ZERO]: o.append(Transform3D(Basis(), p))
	return o


# Up a rock that rises `steep` metres for each metre, for three seconds. `check` is asked after every picture
func _up(steep: float, check: Callable) -> String:
	var rock := func(_x: float, z: float) -> float: return maxf(0.0, z) * steep + .05 * sin(z * 3.0)
	var at := Vector3(0, rock.call(0, 1.0), 1.0); var start := _stands()
	for k in start.size(): start[k].origin += at - Vector3(0, 0, .7)
	var c := Climb.new(start, _stands(), {}, rock, at)
	for n in 180:
		var was := at; at.z += 1.25 / sqrt(1.0 + steep * steep) * DT; at.y = rock.call(0, at.z)
		var wrong: String = check.call(c, c.tick(DT, at, (at - was) / DT), rock, n)
		if wrong: return "steepness %.1f, picture %d: %s" % [steep, n, wrong]
	return ""


func test_who_holds_does_not_slip_and_three_hold_nearly_always() -> String:
	for steep: float in [1.0, 2.0, 4.0]:
		var old := {}; var loose := [0]
		var bad := _up(steep, func(c: Climb, o: Array[Transform3D], _rock: Callable, n: int) -> String:
			if n < 40: return ""
			var on := 0
			for k in 4:
				var p: Vector3 = o[P.FOOT_L + k] * Climb.SOLE if k < 2 else o[P.HAND_L + k - 2].origin
				if c.swing[k] >= 1.0:
					on += 1
					if old.has(k) and p.distance_to(old[k]) > .03: return "limb %d slips %.3f m" % [k, p.distance_to(old[k])]
					old[k] = p
				else: old.erase(k)
			if on < 2: return "only %d hold" % on
			loose[0] += int(on < 3); return "")
		if bad: return bad
		if loose[0] > 90: return "two let go in %d of 140 pictures" % loose[0]
	return ""


func test_nothing_of_him_is_in_the_rock() -> String:
	for steep: float in [1.0, 2.0, 4.0]:
		var bad := _up(steep, func(_c: Climb, o: Array[Transform3D], rock: Callable, n: int) -> String:
			if n < 40: return ""
			for q in P.CLOTH: if o[q].origin.y < rock.call(o[q].origin.x, o[q].origin.z): return "%s is in the rock" % P.keys()[q]
			return "")
		if bad: return bad
	return ""


func test_his_bones_keep_their_length_on_the_rock() -> String:
	return _up(2.5, func(_c: Climb, o: Array[Transform3D], _rock: Callable, n: int) -> String:
		if n < 40: return ""
		for e in 2:
			for q: Array in [[P.THIGH_L, P.SHIN_L, Gait.BONE], [P.SHIN_L, P.FOOT_L, Gait.BONE], [P.ARM_L, P.FOREARM_L, Gait.ARM], [P.FOREARM_L, P.HAND_L, Gait.ARM]]:
				var l: float = o[q[0] + e].origin.distance_to(o[q[1] + e].origin); if absf(l - q[2]) > .01: return "%s is %.3f m long" % [P.keys()[q[0] + e], l]
		return "")


func test_blocking_his_feet_stand_still_and_do_not_cross() -> String:
	for way: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(.7, 0, .7)]:
		var flat := func(_x: float, _z: float) -> float: return 0.0
		var f := Footwork.new(_stands(), flat); var at := Vector3.ZERO; var old := {}; var steps := 0
		for n in 180:
			at += way * DT; var now := _stands()
			for k in now.size(): now[k].origin += at
			var o := f.tick(DT, now, way); steps += f.touched
			if n > 30 and o[P.FOOT_L].origin.x - o[P.FOOT_R].origin.x < .10: return "going %s his feet cross" % way
			for e in 2:
				var p := o[P.FOOT_L + e].origin
				if f.swing[e] >= 1.0 and old.has(e) and p.distance_to(old[e]) > .002: return "going %s a foot slides %.3f m" % [way, p.distance_to(old[e])]
				if f.swing[e] >= 1.0: old[e] = p
				else: old.erase(e)
				if p.distance_to(at) > .75: return "going %s a foot stays %.2f m behind" % [way, p.distance_to(at)]
		if steps < 8: return "going %s he takes only %d steps" % [way, steps]
	return ""


func test_out_of_a_stride_the_foot_in_the_air_comes_down_and_does_not_jump() -> String:
	var flat := func(_x: float, _z: float) -> float: return 0.0
	var now := _stands(); now[P.FOOT_L].origin += Vector3(0, .18, -.15); now[P.FOOT_L].basis = Basis(Vector3.RIGHT, .9)
	for e in 2: now[P.SHIN_L + e].origin = Gait._bend(now[P.THIGH_L + e].origin, now[P.FOOT_L + e].origin, Gait.BONE, Vector3.BACK)
	var f := Footwork.new(now, flat); var was := now
	for n in 30:
		var o := f.tick(DT, now, Vector3.ZERO)
		for q: int in [P.FOOT_L, P.FOOT_R, P.SHIN_L, P.SHIN_R]:
			var much := o[q].origin.distance_to(was[q].origin)
			if much > .06: return "picture %d: part %d jumps %.3f m" % [n, q, much]
		was = o
	return "" if absf(was[P.FOOT_L].origin.y - Footwork.ANKLE) < .01 else "it stays %.2f m up" % was[P.FOOT_L].origin.y
