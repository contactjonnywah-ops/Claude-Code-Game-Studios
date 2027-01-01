## Walks and runs off ledges of three heights: how hard the landing is and whether he falls. $GD --headless --path . -s tests/tools/drop_try.gd
extends SceneTree
func _init() -> void:
	for high: float in [.5, 1.0, 1.55]:
		for fast: float in [0.5, 1.3, 3.0]:
			var worst := 0.0; var falls := 0; var low := 9.0; var still := 0.0
			for s in 6:
				var yard := Yard.new(); yard._flat(Rect2(-6, -8, 7.0 + s * .1, 8), high); var m := YardMan.new(yard, Vector3(-1.5, high, -4), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), s + 1); m.others = [m]; var w := m.man; w.yaw = PI * .5; w._settle(); var a := m.hips(); var b := a; var air := false
				for k in 420:
					m.steer = Vector3(fast, 0, 0) if w.at.x < 4.0 else Vector3.ZERO; if w.state == LivingMover.State.AIR: air = true
					m.tick(1.0 / 60); yard.tick(1.0 / 60); var c := m.hips(); if k > 2: worst = maxf(worst, (c - 2 * b + a).length() * 3600.0)
					a = b; b = c; if air and w.at.x < 4.0: low = minf(low, c.y)
				falls += w.log_.falls
			print("DROP %.2f m at %.1f: jolt %3.0f, lowest hips %.2f, falls %d of 6" % [high, fast, worst, low, falls])
	quit()
