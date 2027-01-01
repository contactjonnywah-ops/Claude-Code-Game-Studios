extends SceneTree
## Throws a LivingMover over from every side and looks at his legs until he stands again:
##   godot --headless --path . -s tests/falls.gd        64 falls; PART=0..3 runs a quarter of them; TRACE=1 tells each
## Tells how often a joint is where no joint goes, and in how many falls for longer than BRIEF seconds. Fails when somebody does not get up.

const B := preload("res://addons/living_bodies/living_body.gd")
const BRIEF := .12
## degrees: upper arm behind the chest, upper arm rolled in the shoulder, elbow, forearm turned palm up or down, wrist; centimetres: hands behind the back
## degrees: foot turned on the shin, shin and foot as drawn against the knee, thigh rolled in the hip, chest turned on the hips, what the knee turns in one tick; centimetres: hands that bear him off the ground
const MOST := { back = 50.0, behind = 8.0, turn = 90.0, elbow = 145.0, palm = 85.0, wrist = 70.0, hands = 12.0, foot = 60.0, calf = 30.0, sole = 75.0, roll = 62.0, waist = 50.0, spin = 15.0 }

var sums := {}


func _deg(a: Vector3, b: Vector3, about: Vector3) -> float:
	a -= about * a.dot(about); b -= about * b.dot(about)
	return rad_to_deg(a.signed_angle_to(b, about)) if a.length() > .15 and b.length() > .15 else 0.0


func _initialize() -> void:
	var part := int(OS.get_environment("PART")) if OS.has_environment("PART") else -1; var bad := 0
	for n in ["foot", "calf", "sole", "roll", "waist", "spin", "ankle", "up", "hands", "back", "behind", "turn", "elbow", "palm", "wrist"]: sums[n] = { all = 0, off = 0, worst = 0.0, falls = 0 }
	var times := []; var stills := []; var trunks := []; var lates := []
	for n in 64:
		if part >= 0 and n % 4 != part: continue
		var lean: float = [0.0, 0.0, .12, .25][n / 16]; var at: int = [B.SHO_L, B.SHO_R, B.HIP_L, B.HEAD][n % 4]; var way := Vector3(0, 0, 1).rotated(Vector3.UP, (n % 16) * PI / 8)
		var t := TrainingTrial.new({ course = TrainingCourse.new(0, .4, ["flat", "flat", "flat"]), speed = 0.0, seconds = 30.0 })
		for k in 90: t.tick()
		var man: LivingMover = t.man
		if lean > 0.0: var g := man._ground; man._ground = func(x: float, z: float) -> float: return g.call(x, z) + lean * x * smoothstep(.6, 1.2, absf(x)); man.body._ground = man._ground
		man.push(man.body.points[at], way * (4.5 + n % 3)); man._fall("test")
		var long := {}; var worst := {}; var was: Array = [Vector3.ZERO, Vector3.ZERO]; var k := 0; var still := 0; var most_still := 0; var trunk := -1.0; var seat := -1.0; var flat_ := -1.0
		while k < 900 and (k < 30 or man.state != LivingMover.State.ON):
			t.tick(); k += 1; var p := man.body.points; var f := B._torso(p, true); var c := B._torso(p, false); var o := {}
			o.waist = absf(_deg(p[B.HIP_L] - p[B.HIP_R], c.x, c.y))
			for e in 2:
				# arms: u the upper arm, w the forearm, the elbow looks to `crease`; seen from the chest, out is away from it
				var out := 1.0 - 2.0 * e; var u := (p[B.ELB_L + e] - p[B.SHO_L + e]).normalized(); var w := (p[B.HAN_L + e] - p[B.ELB_L + e]).normalized(); var crease: Vector3 = man._flex[2 + e]
				o["back"] = maxf(o.get("back", 0.0), rad_to_deg(asin(clampf(-u.dot(c.z), -1, 1)))); o["behind"] = maxf(o.get("behind", 0.0), 100.0 * maxf(0.0, minf(-(p[B.HAN_L + e] - p[B.SHO_L + e]).dot(c.z), .5 * absf(c.x.dot(p[B.HAN_L + e] - p[B.SHO_L + e])) if (p[B.HAN_L + e] - p[B.SHO_L + e]).dot(c.x) * out < 0.0 else 0.0)))
				var c2 := B.crease(c, u, e); var side := w - u * w.dot(u); if side.length() > .35 and u.dot(c.y) < .6: o["turn"] = maxf(o.get("turn", 0.0), absf(rad_to_deg(atan2(side.dot(c2[1]), side.dot(c2[0])))))
				o["elbow"] = maxf(o.get("elbow", 0.0), rad_to_deg(u.angle_to(w)))
				var fore: Basis = B.limbs(p, man._flex.duplicate())[B.Part.FOREARM_L + e]; var hand: Basis = (man.body if OS.has_environment("GAME") else man).parts[B.Part.HAND_L + e].basis; var rel := (fore.inverse() * hand).get_rotation_quaternion(); var along := (B.ARM * Vector3(out, 1, 1)).normalized()
				o["palm"] = maxf(o.get("palm", 0.0), absf(rad_to_deg(wrapf(2.0 * atan2(Vector3(rel.x, rel.y, rel.z).dot(along), rel.w), -PI, PI)))); o["wrist"] = maxf(o.get("wrist", 0.0), rad_to_deg((hand * along).angle_to(w)))
			if man.state == LivingMover.State.FALL:
				# while the hips come down the trunk tips: how upright it still is when half the way is done
				var hp := (p[B.HIP_L] + p[B.HIP_R]) * .5; if trunk < 0.0 and hp.y - man._ground.call(hp.x, hp.z) < .45: trunk = rad_to_deg(Vector3.UP.angle_to((p[B.SHO_L] + p[B.SHO_R]) * .5 - hp)); seat = k / 60.0
				if flat_ < 0.0 and seat >= 0.0 and Vector3.UP.angle_to((p[B.SHO_L] + p[B.SHO_R]) * .5 - hp) > deg_to_rad(70): flat_ = k / 60.0
			for e in 2:
				var d := (p[B.KNE_L + e] - p[B.HIP_L + e]).normalized(); var s := (p[B.ANK_L + e] - p[B.KNE_L + e]).normalized(); var toe := (p[B.TOE_L + e] - p[B.ANK_L + e]).normalized(); var flex: Vector3 = man._flex[e]
				# the front of a shin: where his knee looks, folded back with it
				var front := flex * s.dot(d) - d * s.dot(flex); var shin: Basis = man.parts[B.Part.SHIN_L + e].basis; var foot: Basis = man.parts[B.Part.FOOT_L + e].basis
				o["foot"] = maxf(o.get("foot", 0.0), absf(_deg(front, toe, s))); o["calf"] = maxf(o.get("calf", 0.0), absf(_deg(front, shin.z, s)))
				o["sole"] = maxf(o.get("sole", 0.0), absf(_deg((-s).cross(front), foot.x, toe)))
				var turn := (d - f.y) / maxf(1.0 - f.y.dot(d), .05); var ahead := f.z - turn * f.z.dot(d)
				if s.dot(d) < .94: o["roll"] = maxf(o.get("roll", 0.0), absf(_deg(ahead, flex, d)))
				o["spin"] = maxf(o.get("spin", 0.0), absf(_deg(was[e], flex, d)) if was[e] != Vector3.ZERO else 0.0); was[e] = flex
				var a := rad_to_deg(s.angle_to(toe)); o["ankle"] = maxf(o.get("ankle", 0.0), maxf(18.0 - a, a - 115.0))
				if man.state == LivingMover.State.LIE: o["up"] = maxf(o.get("up", 0.0), rad_to_deg(asin(clampf(s.y, -1, 1))))
			# on his way up from his belly a hand bears him: the lower one is on the ground
			if man._rec == "belly" and man._since > 1.2 and man._rec_t < 1.3:
				var low := 9.0
				for q: int in [B.HAN_L, B.HAN_R]: low = minf(low, p[q].y - man._ground.call(p[q].x, p[q].z))
				o.hands = low * 100.0
			for q: String in o:
				var limit: float = MOST.get(q, 0.0 if q == "ankle" else 30.0); var over: bool = o[q] > limit; sums[q].all += 1; sums[q].off += int(over); sums[q].worst = maxf(sums[q].worst, o[q]); worst[q] = maxf(worst.get(q, 0.0), o[q]); long[q] = maxf(long.get(q, 0), 0)
				var run: Dictionary = long.get_or_add("run", {}); run[q] = run.get(q, 0) + 1 if over else 0; long[q] = maxi(long[q], run[q])
			var v := 0.0
			for q in B.TIP: v += man.body._v[q].length() / B.TIP
			still = still + 1 if v < .05 else 0; most_still = maxi(most_still, still)
		if trunk >= 0.0: trunks.append(trunk); lates.append(flat_ - seat if flat_ > 0.0 else 2.0)
		times.append(k / 60.0); stills.append(most_still / 60.0)
		for q: String in sums: sums[q].falls += int(long.get(q, 0) > BRIEF * 60 or q == "spin" and worst.get(q, 0.0) > MOST.spin)
		var line := "%2d" % n
		for q: String in ["foot", "calf", "sole", "roll", "waist", "spin", "ankle", "up", "hands", "back", "behind", "turn", "elbow", "palm", "wrist"]: line += "  %s %3.0f (%.1f s)" % [q, worst.get(q, 0.0), long.get(q, 0) / 60.0]
		if OS.has_environment("TRACE"): print(line, "  %.1f s, %.1f still, %s" % [times[-1], stills[-1], man._rec])
		if man.state != LivingMover.State.ON: bad += 1; printerr("FAILED fall %d: still %s after 15 s" % [n, man.doing()])
	for q: String in sums: print("%-6s worst %4.0f, past the limit %4.1f %% of the time, in %d of %d falls" % [q, sums[q].worst, 100.0 * sums[q].off / maxf(1, sums[q].all), sums[q].falls, times.size()])
	trunks.sort(); lates.sort(); print("trunk when his hips are half down: %.0f degrees from upright in the middle, %.0f to %.0f; flat %.2f s later in the middle, at most %.2f" % [trunks[trunks.size() / 2], trunks[0], trunks[-1], lates[lates.size() / 2], lates[-1]])
	print("on his feet again after %.1f to %.1f s, motionless for up to %.1f s" % [times.min(), times.max(), stills.max()]); quit(1 if bad else 0)
