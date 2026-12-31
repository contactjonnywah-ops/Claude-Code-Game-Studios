extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# how often he falls over on courses and with shoves nobody tuned him on. PART=0..3
func _initialize() -> void:
	var part := int(OS.get_environment("PART")); var fell := {}; var many := {}; var slow := 0.0; var n := 0; var why := {}
	for c in 7:
		var course := TrainingCourse.new(9000 + part * 50 + c, .5, [["flat", "stairs", "rubble", "ramp"], ["flat", "waves", "trip", "side"], ["flat", "side", "stairs", "trip"]][c % 3])
		for sp: float in [.8, 1.3, 3.0]:
			var o := TrainingTrial.new({ course = course, speed = sp, seconds = 14.0, seed = c }).run(); var k := "course %.1f" % sp; fell[k] = fell.get(k, 0) + o.falls; many[k] = many.get(k, 0) + 1; slow += o.speed / minf(sp, 2.6); n += 1
			if o.falls: why[str(o.why)] = why.get(str(o.why), 0) + 1
	var flat := TrainingCourse.new(1, .3, ["flat", "flat", "flat", "flat"])
	for t in 36:
		var sp: float = [0.0, 1.3, 3.0][t % 3]; var o := TrainingTrial.new({ course = flat, speed = sp, seconds = 60.0 }); for q in 200 + t * 3: o.tick()
		var a := (t + part * .25) / 36.0 * TAU * 5.0; var k := "shove %.1f" % sp; o.man.push(o.man.body.points[2].lerp(o.man.body.points[3], .5), Vector3(cos(a), 0, sin(a)) * [2.0, 2.8, 3.6][t / 3 % 3]); for q in 100: o.tick()
		fell[k] = fell.get(k, 0) + int(o.man.log_.falls > 0); many[k] = many.get(k, 0) + 1
	var s := ""
	for k: String in fell: s += "%s %d/%d; " % [k, fell[k], many[k]]
	print("STEADY ", s, "speed kept %.2f " % (slow / n), why); quit()
