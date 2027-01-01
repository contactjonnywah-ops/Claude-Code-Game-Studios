extends SceneTree
## PROTOTYPE - NOT FOR PRODUCTION
## Random orders all over the room for eight people, one minute at a time: who falls without being hit, who gets
## stuck, where a body jerks. SEED=1 MINUTES=3 [HURT=1] [MIX=1] [TRACE=0.3] $GD --headless --path . -s tests/tools/soak_try.gd
const S := LivingMover.State
func _init() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = int(OS.get_environment("SEED")); var mins := maxi(1, int(OS.get_environment("MINUTES"))); var falls := 0; var stuck := 0; var jerks := 0; var done := 0; var whys := {}; var trace := OS.get_environment("TRACE")
	for q in mins:
		var yard := Yard.new(); var men: Array[YardMan] = []; var tries: Array = []
		for n in 8: men.append(YardMan.new(yard, Vector3(-7 + n * 2.0, 0, 4.0 + n % 2), [1.0, 1.0, 1.0, 1.0], "ABCDEFGH"[n], LivingMover.known(), q * 8 + n)); tries.append({ since = 0.0, fell = 0, a = Vector3.ZERO, b = Vector3.ZERO, order = {}, was = [] })
		for m in men: m.others = men
		if OS.get_environment("HURT"): for n in 8: men[n].man.wounds[n % 6] = .3 + .1 * (n + q) # each one somewhere else
		for k in 3600:
			for n in 8:
				var m := men[n]; var t: Dictionary = tries[n]; t.since += 1.0 / 60
				if m.orders.is_empty() and (m.foe == null or t.since > 8.0) or t.since > (10.0 if t.order.get("do", "") in ["stay", "swim", "posture"] else 45.0):
					if t.since > 45.0 and t.order.do == "go": stuck += 1; if "%d.%d" % [q, n] == trace: for x in range(0, t.was.size(), 12): print(t.was[x])
					if t.since > 45.0 and t.order.do == "go": print("STUCK %d.%d %s at %.1v %s order %s path %s" % [q, n, m.name, m.man.at, m.thought(), t.order, m._path])
					elif not t.order.is_empty(): done += 1
					var whom: YardMan = null; var then := {}; var at := Vector3(rng.randf_range(-21, 21), 0, rng.randf_range(-16, 16)); var r := rng.randf(); var o := { do = "go", at = at, run = rng.randf() < .5 }
					if r > .88: o = { do = "climb", climb = rng.randi() % yard.climbs.size() }
					elif r > .82: o = { do = "jump" }
					elif r > .78: o = { do = "course" }
					elif OS.get_environment("MIX") and r > .30:
						# anything else the buttons can do; whoever he attacks lets go of him after a while
						var pick := rng.randi() % 7; o = [{ do = "posture", posture = 1 }, { do = "posture", posture = 2 }, { do = "posture", posture = 0 }, { do = "cross", beam = 0 }, { do = "swim" }, { do = "stay" }, { do = "stay" }][pick]
						if pick < 2: then = { do = "go", at = at, run = o.posture == 1 }
						if pick == 5: whom = men[(n + 1 + rng.randi() % 7) % 8]
					t.order = o; t.since = 0.0; m.order(o)
					if then: m.order(then, true); t.order = then
					if whom: m.attack(whom); t.order = { do = "attack" }
				if rng.randf() < .0008 and OS.get_environment("MIX") and not OS.get_environment("CALM"): m.man.push(m.hips() + Vector3.UP * .35, Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)))
			for m in men: m.tick(1.0 / 60)
			yard.tick(1.0 / 60)
			for n in 8:
				var m := men[n]; var t: Dictionary = tries[n]; var c := m.hips(); var g: float = (c - 2 * t.b + t.a).length() * 3600.0; t.a = t.b; t.b = c
				if not c.is_finite(): print("LOST ", q, ".", n); quit(); return
				if k > 3 and g > 220.0 and m.man.state in [S.ON, S.AIR]: jerks += 1; print("JERK %d.%d %.0f at %.1v %s %s order %s t %.1f" % [q, n, g, m.man.at, m.thought(), S.keys()[m.man.state], t.order.get("do", ""), k / 60.0])
				if trace:
					var w := m.man; t.was.append("   %d.%d %.1f %s at %.2v want %.1v go %.1v v %.1v yaw %.1f low %.2f dang %.2f t %.2f/%.2f feet %.2v %.2v to %.2v gl %s calm %.2f sure %.1f shaken %.1f depth %.2f ktime %.2f own %.2f spry %.1f narrow %.1f jolt %.0f" % [q, n, k / 60.0, m.thought(), w.at, w.want, w.go, w._v, w.yaw, w._low, w._danger, w._t, w._long, w._foot[0], w._foot[1], w._to[1 - w._stand], w._glides, w._calm, minf(w._sure, 9.0), w._shaken, m.water.depth, w.k.time, w._mixed_time, w.spry, m.balance.narrow, g]); if t.was.size() > 120: t.was.pop_front()
					if "%d.%d" % [q, n] == trace and g > 220.0 and OS.get_environment("JERKS"): for x in range(maxi(0, t.was.size() - 5), t.was.size()): print(t.was[x])
					if "%d.%d" % [q, n] == trace and m.man.log_.falls > t.fell: for x in range(0, t.was.size(), 8): print(t.was[x])
				if m.man.log_.falls > t.fell: t.fell = m.man.log_.falls; falls += 1; whys[m.man.why] = whys.get(m.man.why, 0) + 1; print("FELL %d.%d at %.1v go %.1v, %s, order %s t %.1f" % [q, n, m.man.at, m.man.go, m.man.why, t.order, k / 60.0])
	print("SOAK %d people-minutes: %d orders done, %d stuck, %d falls %s, %d jerks" % [mins * 8, done, stuck, falls, whys, jerks])
	quit()
