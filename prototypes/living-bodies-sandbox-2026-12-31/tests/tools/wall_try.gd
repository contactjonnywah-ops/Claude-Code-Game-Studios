# PROTOTYPE - NOT FOR PRODUCTION
## He is steered straight or slantwise into the wall of the room for four seconds: how low his hips get (m), how jerky (99 %),
## how many steps in the last two seconds, how far a hand or foot gets into the wall (cm), who falls
extends SceneTree

const DT := 1.0 / 60.0
const B := preload("res://addons/living_bodies/living_body.gd")
func _init() -> void:
	for run: float in [1.3, 3.0]: for slant: float in [0.0, .5, 1.1]:
		var low := 9.0; var acc := []; var steps := 0; var falls := 0; var deep := 0.0
		for s in 6:
			var yard := Yard.new(); var m := YardMan.new(yard, Vector3(19.0, 0, 6.0 + s * .1), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), s + 1); m.others = [m]; var w := m.man; w.yaw = PI * .5; w._settle(); m.steer = Vector3(cos(slant), 0, sin(slant)) * run / m._pace()
			var a := m.hips(); var b := a; var was := 0
			for k in 240:
				m.tick(DT); yard.tick(DT); var c := m.hips(); if k > 2: acc.append((c - 2 * b + a).length() * 3600.0)
				a = b; b = c; low = minf(low, c.y); if k == 120: was = w.log_.steps
				for q in w.body.points: deep = maxf(deep, -w._wall.call(q.x, q.z))
			steps += w.log_.steps - was; falls += w.log_.falls
			if OS.get_environment("SHOW") and s == 0: print("  at ", w.at.snappedf(.01), " yaw ", snappedf(w.yaw, .01))
		acc.sort(); print("WALL %.1f m/s slant %.1f: lowest hips %.2f, jolt %3.0f, steps in 2 s %.1f, into the wall %.0f cm, falls %d" % [run, slant, low, acc[int(acc.size() * .99)], steps / 6.0, deep * 100, falls])
	quit()
