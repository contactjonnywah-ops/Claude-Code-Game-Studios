# PROTOTYPE - NOT FOR PRODUCTION
## The whole course, part by part: how long, how jerky the hips (m/s2, 99 of 100 ticks are below), how much he stands about,
## how far a foot that bears him slides (cm a second). PART=0..3, four people each. SHOW=1: every fall. The worst parts are where to work
extends SceneTree

const DT := 1.0 / 60.0
const B := preload("res://addons/living_bodies/living_body.gd")

func _init() -> void:
	var of_ := {}; var part := int(OS.get_environment("PART")); var order: Array[String] = []
	for s in 4:
		var yard := Yard.new(); var m := YardMan.new(yard, Vector3(-19, 0, 16.6), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), part * 4 + s + 1); m.others = [m]; m.order({ do = "course" })
		var w := m.man; var h := PackedVector3Array(); var f := [Vector3.ZERO, Vector3.ZERO]; var falls := 0; var go := Vector3.ZERO; var hit: Variant = 0
		for k in 60 * 170:
			if m.orders.is_empty(): break
			var name_: String = yard.course[m._step].name if m._step < yard.course.size() else "end"
			m.tick(DT); yard.tick(DT); h.append(m.hips())
			if not of_.has(name_): of_[name_] = { t = 0, acc = [], still = 0, slide = 0.0, on = 0, falls = 0, water = 0 }; order.append(name_)
			var o: Dictionary = of_[name_]; o.t += 1; var n := h.size()
			if n > 2: o.acc.append((h[n - 1] - 2.0 * h[n - 2] + h[n - 3]).length() * 3600.0)
			if n > 2 and (h[n - 1] - h[n - 2]).length() * 60.0 < .08: o.still += 1
			if w.state == LivingMover.State.ON and w.posture == 0:
				var e := w._stand; var p := w.body.points[B.ANK_L + e]
				if f[e] != Vector3.ZERO: o.slide += Vector2(p.x - f[e].x, p.z - f[e].z).length(); o.on += 1
				f[e] = p; f[1 - e] = Vector3.ZERO
			else: f = [Vector3.ZERO, Vector3.ZERO]
			if w.state == LivingMover.State.FALL and not falls:
				o.falls += 1; print("FALL ", name_, " ", w.at.snappedf(.01), " ", w.why, " t ", k, " go ", go.snappedf(.01), " want ", w.want.snappedf(.01), " ", hit)
			hit = w.log_.get("hits", 0) if not falls else hit; go = w.go
			if OS.get_environment("SHOW") and k % 20 == 0 and absf(w.at.z - 13.5) > .6: print("OFF ", s, " ", k, " ", name_, " ", w.at.snappedf(.01), " go ", w.go.snappedf(.01), " want ", w.want.snappedf(.01), " face ", snappedf(w.face, .01), " yaw ", snappedf(w.yaw, .01), " ", m.thought())
			falls = int(w.state == LivingMover.State.FALL)
			if m.hips().y < -.2: o.water += 1
	for n in order:
		var o: Dictionary = of_[n]; o.acc.sort(); var a: Array = o.acc
		print("PART %-22s %5.1f s  jolt %5.0f  still %3.0f %%  slide %4.0f  falls %d  low %.0f" % [n, o.t / 240.0, a[int(a.size() * .99)] if a else 0.0, 100.0 * o.still / o.t, 6000.0 * o.slide / maxf(o.on, 1), o.falls, o.water / 60.0])
	quit()
