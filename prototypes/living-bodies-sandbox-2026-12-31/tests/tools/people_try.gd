extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# his joints through the stride beside those of people (people.json), and how far apart they are on average. FULL=1: the curves
const B := preload("res://addons/living_bodies/living_body.gd")
func _initialize() -> void:
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://addons/living_bodies/people.json")); var all := 0.0
	for how: String in ["walk", "run"]:
		var y := Yard.new(); var o := YardMan.new(y, Vector3(-10, 0, 3), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), 1); var men: Array[YardMan] = [o]; o.others = men; o.man.style = o.man.style.duplicate()
		for q: String in o.man.style: if q not in ["who"]: o.man.style[q] = 1.0
		o.man.style.lean = 0.0; o.man.style.odd = 0.0; o.man.style.out = .1; o.man.yaw = PI * .5; o.man._settle(); o.steer = Vector3(minf(people[how].speed, 3.1), 0, 0)
		var sum := {}; var n := []; n.resize(20); n.fill(0); for w: String in ["thigh", "knee", "foot", "hips_up", "hips_side", "pelvis_turn", "pelvis_drop", "chest_turn", "arm", "elbow"]: var a := PackedFloat32Array(); a.resize(20); sum[w] = a
		var steps := 0; var st := 0; var jolt := 0.0; var was := PackedVector3Array(); var v := PackedVector3Array(); v.resize(16); var c := 0; var far := 0.0
		var warm := 180 if how == "walk" else 90; var long := 240 if how == "walk" else 110
		for q in warm + long:
			o.tick(1.0 / 60); var p := o.man.body.points
			if q > warm:
				if o.man._stand != st: steps += 1
				var k := int(o.man._where(0) * 20.0) % 20; n[k] += 1; var t := p[B.KNE_L] - p[B.HIP_L]; var s := p[B.ANK_L] - p[B.KNE_L]; var th := atan2(t.x, -t.y); var f := p[B.TOE_L] - p[B.ANK_L]
				sum.thigh[k] += rad_to_deg(th); sum.knee[k] += rad_to_deg(th - atan2(s.x, -s.y)); sum.foot[k] += rad_to_deg(atan2(f.y + .06, f.x)); sum.hips_up[k] += o.hips().y * 100.0; sum.hips_side[k] += (o.hips().z - o.man.at.z) * 100.0
				var h := p[B.HIP_L] - p[B.HIP_R]; sum.pelvis_turn[k] += rad_to_deg(atan2(h.x, -h.z)); sum.pelvis_drop[k] += rad_to_deg(asin(h.normalized().y)); h = p[B.SHO_L] - p[B.SHO_R]; sum.chest_turn[k] += rad_to_deg(atan2(h.x, -h.z))
				var a := p[B.ELB_L] - p[B.SHO_L]; var b := p[B.HAN_L] - p[B.ELB_L]; sum.arm[k] += rad_to_deg(atan2(a.x, -a.y)); sum.elbow[k] += rad_to_deg(a.angle_to(b))
				for i in 14: var now := p[i] - was[i]; jolt += (now * 60.0 - v[i]).length_squared(); c += 1; v[i] = now * 60.0
			elif was: for i in 14: v[i] = (p[i] - was[i]) * 60.0
			st = o.man._stand; was = p.duplicate()
		var line := "%s %.2f m/s, %d steps a minute, jolt %.2f |" % [how, o.man.go.length(), steps * 3600 / long, sqrt(jolt / c)]
		for w: String in sum:
			for k in 20: sum[w][k] = sum[w][k] / maxi(n[k], 1) if n[k] else (sum[w][k - 1] if k else 0.0)
			if people[how].has(w):
				var e := 0.0; for k in 20: e += pow(sum[w][k] - people[how][w][k], 2.0)
				e = sqrt(e / 20.0); all += e; line += " %s off by %.1f" % [w, e]
			else: var a := Array(sum[w]); line += " %s %.1f" % [w, a.max() - a.min()] + ("(%.1f)" % people.ranges[how][w] if people.ranges[how].has(w) else "")
		print("PEOPLE ", line)
		if OS.get_environment("FULL"): for w: String in sum: print("  %-11s %s" % [w, " ".join(Array(sum[w]).map(func(x: float) -> String: return "%5.1f" % x))]); if people[how].has(w): print("  %-11s %s" % ["  people", " ".join(people[how][w].map(func(x: float) -> String: return "%5.1f" % x))])
	print("PEOPLE together %.1f" % all); quit()
