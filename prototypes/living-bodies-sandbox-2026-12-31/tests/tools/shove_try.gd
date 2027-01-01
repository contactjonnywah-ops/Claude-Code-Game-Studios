extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# shoves from all sides at every moment of a step: how often he falls, by speed, strength and side. PART=0..3, SP=speed, SHOW=1: every fall
func _initialize() -> void:
	var part := int(OS.get_environment("PART")); var fell := {}; var many := {}; var flat := TrainingCourse.new(1, .3, ["flat", "flat", "flat", "flat"]); var only := OS.get_environment("SP")
	for sp: float in [1.3, 3.0]:
		if only and absf(float(only) - sp) > .01: continue
		for hard: float in [2.0, 2.8, 3.6, 5.0]:
			for side in 8:
				for when in 3:
					var o := TrainingTrial.new({ course = flat, speed = sp, seconds = 60.0 }); for q in 200 + (when * 4 + part) * 3: o.tick()
					var a := side * TAU / 8.0; var d := o.man._facing().rotated(Vector3.UP, a); var m := "%.2f/%.2f stand %d" % [o.man._t, o.man._long, o.man._stand]
					o.man.push(o.man.body.points[2].lerp(o.man.body.points[3], .5), d * hard); for q in 110: o.tick()
					var k := "%.1f m/s, %.1f: " % [sp, hard]; var bad := int(o.man.log_.falls > 0); fell[k] = fell.get(k, 0) + bad; many[k] = many.get(k, 0) + 1; var s := "side %d" % (side * 45); fell[s] = fell.get(s, 0) + bad; many[s] = many.get(s, 0) + 1
					if bad and OS.get_environment("SHOW"): print("FELL ", k, s, " at ", m, ": ", o.man.why)
	var line := ""; for k: String in fell: line += "%s %d/%d; " % [k, fell[k], many[k]]
	print("SHOVE ", line); quit()
