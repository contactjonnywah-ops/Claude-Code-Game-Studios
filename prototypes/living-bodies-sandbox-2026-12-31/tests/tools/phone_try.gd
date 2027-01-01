extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# the same walk, stop, turn and run at the frame rates a phone gives. What counts is how rough what you SEE is
const B := preload("res://addons/living_bodies/living_body.gd")
func _initialize() -> void:
	for how: Array in [["60 a second", 1.0 / 60, 0], ["30 a second", 1.0 / 30, 0], ["15 a second (busy mode at 30)", 1.0 / 15, 0], ["uneven 25 to 60", 1.0 / 40, 1]]:
		for what: String in ["walk", "run", "turns"]:
			var y := Yard.new(); var o := YardMan.new(y, Vector3(-8, 0, 3), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), 1); var men: Array[YardMan] = [o]; o.others = men; o.man.yaw = PI * .5; o.man._settle(); var t := 0.0; var r := RandomNumberGenerator.new(); r.seed = 3
			var was := PackedVector3Array(); var v := PackedVector3Array(); v.resize(16); var worst := 0.0; var sum := 0.0; var n := 0; var slip := 0.0; var warm := 0
			while t < 7.0:
				var dt: float = how[1] if how[2] == 0 else r.randf_range(1.0 / 60, 1.0 / 25); t += dt
				o.steer = Vector3(3.0 if what == "run" else 1.3, 0, 0) if what != "turns" else Vector3(1.3, 0, 0).rotated(Vector3.UP, PI * .5 * int(t / 1.4))
				if t > 5.5: o.steer = Vector3.ZERO
				o.tick(dt); var p := o.man.body.points
				if was:
					for i in 14:
						var now := (p[i] - was[i]) / dt; var jump := (now - v[i]).length(); if warm > 3: sum += jump * jump; n += 1; worst = maxf(worst, jump)
						v[i] = now
					for e in 2: if o.man._on[e] and o.man._air[e] <= .0: slip += Vector2(p[B.TOE_L + e].x - was[B.TOE_L + e].x, p[B.TOE_L + e].z - was[B.TOE_L + e].z).length()
				was = p.duplicate(); warm += 1
			print("%-30s %-6s speed changes per picture: usual %.2f, worst %.1f m/s | feet slide %.2f m | falls %d, ended at %.1f" % [how[0], what, sqrt(sum / n), worst, slip, o.man.log_.falls, o.man.at.x])
	quit()
