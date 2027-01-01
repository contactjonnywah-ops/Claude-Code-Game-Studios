# PROTOTYPE - NOT FOR PRODUCTION
## One high step up or down in the middle of his way, from the side of his left or right foot: who falls. SHOW=1: the last second before
extends SceneTree

const DT := 1.0 / 60.0
func _init() -> void:
	var show := OS.get_environment("SHOW") != ""
	for high: float in [.2, .3, .38, -.2, -.3, -.38]:
		var row := ""
		for fast: float in [.6, 1.3, 2.6]:
			var falls := 0; var secs := 0.0
			for s in 12:
				var yard := Yard.new(); var x0 := 3.0 + s * .07; yard._flat(Rect2(x0, -8, 4, 8), high); var m := YardMan.new(yard, Vector3(0, 0, -4), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), s + 1); m.others = [m]; var w := m.man
				w.yaw = PI * .5; w._settle(); m.steer = Vector3(fast / m._pace(), 0, 0); var hist: Array[String] = []; var t := 0.0
				while w.at.x < 5.0 and t < 12.0 and w.state != LivingMover.State.FALL:
					m.tick(DT); yard.tick(DT); t += DT
					hist.append("   x %.2f y %.2f go %.2v st %d feet %.2v %.2v to %.2v t %.2f/%.2f gl %s dang %.2f low %.2f air %.2v" % [w.at.x - x0, w.at.y, w.go, w._stand, w._foot[0], w._foot[1], w._to[1 - w._stand], w._t, w._long, w._glides, w._danger, w._low, Vector2(w._air[0], w._air[1])])
				if w.state == LivingMover.State.FALL:
					falls += 1
					if show and falls == 1:
						print("FALL step %.2f at %.1f m/s, %s" % [high, fast, w.why]); for h in hist.slice(-100): if hist.find(h) % 6 == 0: print(h)
				secs += t
			row += "  %.1f m/s: %2d of 12 fall, %.1f s" % [fast, falls, secs / 12]
		print("STEP %5.2f m %s" % [high, row])
	quit()
