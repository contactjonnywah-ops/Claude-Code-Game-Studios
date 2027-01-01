# PROTOTYPE - NOT FOR PRODUCTION
## Every other station of the room: each climb, the pool, and straight through each zone at a walk and a run. Six people each.
## Who gets there, how long, who falls, and how jerky the hips are (m/s2, 99 of 100 ticks are below). PART=0..3, SHOW=1: falls
extends SceneTree

const DT := 1.0 / 60.0
func _init() -> void:
	var part := int(OS.get_environment("PART")); var jobs := []; var y0 := Yard.new()
	for c in y0.climbs.size():
		var o: Dictionary = y0.climbs[c]; jobs.append(["climb " + o.name, o.foot + o.out * 1.6, { do = "climb", climb = c }, Vector3.INF])
	for z: Dictionary in y0.zones:
		if z.name in ["course", "bar", "pit"]: continue
		var r: Rect2 = z.rect; var c := r.get_center()
		for run: bool in [false, true]: jobs.append([z.name + (" run" if run else ""), Vector3(r.position.x - 1.2, 0, c.y), { do = "go", at = Vector3(r.end.x + 1.2, 0, c.y), run = run }, Vector3(r.end.x + 1.2, 0, c.y)])
	jobs.append(["swim", Vector3(10.5, 0, -2.5), { do = "swim" }, Vector3.INF])
	for n in jobs.size():
		if n % 4 != part: continue
		var j: Array = jobs[n]; var falls := 0; var there := 0; var secs := 0.0; var acc := []; var whys := {}
		for s in 6:
			var yard := Yard.new(); var m := YardMan.new(yard, j[1], [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), s + 1); m.others = [m]; var w := m.man; var to: Vector3 = (j[3] if j[3] != Vector3.INF else j[1] - Vector3(j[2].get("x", 0), 0, 0)) - j[1]
			if to.length() > .1: w.yaw = atan2(to.x, to.z); w._settle()
			m.order((j[2] as Dictionary).duplicate()); var a := m.hips(); var b := a; var t := 0.0; var down := false
			while t < 40.0 and not m.orders.is_empty():
				m.tick(DT); yard.tick(DT); t += DT; var c := m.hips(); acc.append((c - 2 * b + a).length() * 3600.0); a = b; b = c
				if w.state == LivingMover.State.FALL and not down: falls += 1; var q := "%s at %.1v" % [w.why, w.at]; whys[q] = whys.get(q, 0) + 1
				down = w.state == LivingMover.State.FALL
			secs += t; there += int(m.orders.is_empty())
		acc.sort(); print("AT %-26s %d of 6 there, %5.1f s, falls %d, jolt %4.0f %s" % [j[0], there, secs / 6, falls, acc[int(acc.size() * .99)], whys if falls and OS.get_environment("SHOW") else ""])
	quit()
