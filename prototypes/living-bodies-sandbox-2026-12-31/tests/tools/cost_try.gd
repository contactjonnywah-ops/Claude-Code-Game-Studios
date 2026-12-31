extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# microseconds a person costs in one tick, part by part
func us(f: Callable, n := 300) -> float:
	var t := Time.get_ticks_usec()
	for q in n: f.call()
	return float(Time.get_ticks_usec() - t) / n
func _initialize() -> void:
	for sp: float in [0.0, 1.3, 3.0]:
		var y := Yard.new(); var o := YardMan.new(y, Vector3(-6, 0, 3), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), 1); var men: Array[YardMan] = [o]; o.others = men; o.man.yaw = PI * .5; o.steer = Vector3(sp, 0, 0) if sp else Vector3.INF
		for q in 100: o.tick(1.0 / 60)
		var s := "%.1f m/s: all %.0f |" % [sp, us(func() -> void: o.tick(1.0 / 60), 120)]
		var m := o.man; var dt := 1.0 / 60
		for q: LivingSense in m.senses:
			var f := PackedFloat32Array(); f.resize(16); f.fill(1.0); s += " %s %.0f+%.0f" % [q.get_script().get_global_name(), us(func() -> void: q.think(m, 0.0001)), us(func() -> void: q.shape(m, .0001, f))]
		s += " | walk %.0f upright %.0f" % [us(func() -> void: m._walk(.00001)), us(func() -> void: m._upright(.00001))]
		s += " body %.0f (one step %.0f, feel %.0f, draw %.0f) dress %.0f" % [us(func() -> void: m.body.tick(dt)), us(func() -> void: m.body._step()), us(func() -> void: m.body._feel()), us(func() -> void: m.body._draw(.5)), us(func() -> void: m._dress())]
		s += " | ground %.1f wall %.1f knocks %.0f apart %.0f shots %.0f" % [us(func() -> void: m._ground.call(1.0, 3.0), 2000), us(func() -> void: m._wall.call(1.0, 3.0), 2000), us(func() -> void: o._knocks(dt)), us(func() -> void: o._apart(dt)), us(func() -> void: o._shots())]
		print(s)
	quit()
