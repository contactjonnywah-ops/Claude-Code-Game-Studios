extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# how somebody hurt walks: each side by itself, in the numbers of gait_try.gd. The first row is healthy
const B := preload("res://addons/living_bodies/living_body.gd")
func _initialize() -> void:
	for w: String in ["", "leg_l", "torso", "head", "arm_l"]:
		for bad: float in ([1.0] if w == "" else [.4, 1.0]):
			var y := Yard.new(); var o := YardMan.new(y, Vector3(-9, 0, 3), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), 1); var men: Array[YardMan] = [o]; o.others = men; o.man.yaw = PI * .5; o.man._settle(); o.steer = Vector3(1.3, 0, 0)
			if w: o.man.wounds[LivingMover.WOUNDS.find(w)] = bad
			var r := {}; var x0 := 0.0; var s0 := 0; var on := [0, 0]; var jolt := 0.0; var was := PackedVector3Array(); var v := PackedVector3Array(); v.resize(16)
			for q in 480:
				o.tick(1.0 / 60); var p := o.man.body.points
				if q > 180:
					for i in 16: var now := (p[i] - was[i]) * 60.0; jolt = maxf(jolt, (now - v[i]).length() * 60.0) if q > 182 else 0.0; v[i] = now
				was = p.duplicate()
				if q == 180: x0 = o.man.at.x; s0 = o.man.log_.steps
				if q < 180: continue
				for e in 2:
					on[e] += int(o.man._on[e] and not o.man._on[1 - e])
					var th := p[B.KNE_L + e] - p[B.HIP_L + e]; var sh := p[B.ANK_L + e] - p[B.KNE_L + e]; var val := {"thigh" + "LR"[e]: rad_to_deg(atan2(th.x, -th.y)), "knee" + "LR"[e]: rad_to_deg(th.angle_to(sh))}
					for k: String in val: var a: Array = r.get(k, [1e9, -1e9]); r[k] = [minf(a[0], val[k]), maxf(a[1], val[k])]
				var h := o.hips().y * 100; var a2: Array = r.get("hips", [1e9, -1e9]); r.hips = [minf(a2[0], h), maxf(a2[1], h)]
			var s := ""
			for k: String in r: s += "%s %.0f..%.0f  " % [k, r[k][0], r[k][1]]
			print("%-6s %.1f: %.2f m/s, %3.0f steps, alone on L %.2f R %.2f, jolt %.0f, falls %d, calm %.2f | %s" % [w, bad, (o.man.at.x - x0) / 5.0, (o.man.log_.steps - s0) * 12.0, on[0] / 300.0, on[1] / 300.0, jolt, o.man.log_.falls, o.man._calm, s])
	quit()
