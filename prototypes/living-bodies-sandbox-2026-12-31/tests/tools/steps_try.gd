extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# up and down the yard's steps, over the rough ground and the hill: speed, falls, how much of it in his own stride, how his hips jolt
func _initialize() -> void:
	for job: Array in [["steps", Vector3(-12, 0, -14.7), Vector3(-1.5, 0, -14.7)], ["steps back", Vector3(-1.5, 0, -14.7), Vector3(-12, 0, -14.7)], ["hill", Vector3(-22.5, 0, -13), Vector3(-12.3, 0, -13)], ["flat", Vector3(-6, 0, 3), Vector3(5, 0, 3)]]:
		for run in [false, true]:
			for who in 3:
				var y := Yard.new(); var o := YardMan.new(y, job[1], [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), who + 1); o.others = [o] as Array[YardMan]; o.man.yaw = atan2(job[2].x - job[1].x, 0); o.man._settle(); for q in 40: o.tick(1.0 / 60)
				o.order({ do = "go", at = job[2], run = run }); var n := 0; var own := 0; var jolt := 0.0; var was := o.hips().y; var v := 0.0; var slip := 0.0; var sink := 0.0; var s0: int = o.man.log_.steps
				while n < 1500 and o.orders:
					o.tick(1.0 / 60); n += 1; own += int(o.man._glides); var now := (o.hips().y - was) * 60.0; jolt += pow((now - v) * 60.0, 2.0); v = now; was = o.hips().y
					for e in 2:
						if o.man._on[e]: sink = maxf(sink, absf(o.man._foot[e].y - o.man._y(o.man._foot[e])))
				print("STEPS %-10s %s %d: %4.1f s, %.2f m/s, own stride %3d%%, hips jolt %4.1f m/s2, steps %d, falls %d %s, feet off the ground %.1f cm" % [job[0], "run " if run else "walk", who, n / 60.0, job[1].distance_to(job[2]) / n * 60, 100 * own / n, sqrt(jolt / n), o.man.log_.steps - s0, o.man.log_.falls, o.man.why, sink * 100])
	quit()
