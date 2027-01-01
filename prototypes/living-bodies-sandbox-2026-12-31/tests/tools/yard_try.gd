extends SceneTree
# what happens, in words: J="name;name" of the tries below
func _initialize() -> void:
	for j in OS.get_environment("J").split(";", false): call(j)
	quit()
func one(y: Yard, at: Vector3, b := [1.0, 1.0, 1.0, 1.0]) -> YardMan: var o := YardMan.new(y, at, b, "A"); var all: Array[YardMan] = [o]; o.others = all; return o
func run(y: Yard, all: Array, secs: float, what: String, every := .5, stop := Callable()) -> float:
	var at := Vector3.ZERO; var idle := 0.0; var last := ""; var t := 0.0; var next := 0.0; var ms := Time.get_ticks_msec()
	while t < secs:
		var bodies := []; for m: YardMan in all: bodies.append(m.man); m.tick(1.0 / 60)
		y.tick(1.0 / 60, bodies); t += 1.0 / 60
		var now := " / ".join(all.map(func(m: YardMan) -> String: return m.thought()))
		if every > 0 and (t >= next or now != last): next = t + every; last = now; print("%s %.1f %s %s" % [what, t, " ".join(all.map(func(m: YardMan) -> String: return "(%.2f %.2f %.2f h%.2f)" % [m.man.at.x, m.man.at.y, m.man.at.z, m.hips().y] + (" " + m.man.why if m.man.state == 2 else ""))), now])
		idle += 1.0 / 60; if all[0].hips().distance_to(at) > .25: at = all[0].hips(); idle = 0.0
		if stop.is_valid() and stop.call(): break
		if idle > 14.0: print(what, " STUCK"); break
	print("%s: %.1f s, falls %s, %.2f ms a picture" % [what, t, str(all.map(func(m: YardMan) -> int: return m.man.log_.falls)), (Time.get_ticks_msec() - ms) / (t * 60.0)]); return t
func ladder() -> void: var y := Yard.new(); var a := one(y, Vector3(9, 0, -13)); a.order({ do = "go", at = Vector3(16, 3, -13.8) }); a.order({ do = "go", at = Vector3(9, 0, -13) }, true); run(y, [a], 50, "ladder", 1.0, func() -> bool: return a.orders.is_empty())
func rock() -> void: var y := Yard.new(); var a := one(y, Vector3(15, 0, -9)); a.order({ do = "climb", climb = 1 }); a.order({ do = "climb", climb = 1 }, true); run(y, [a], 60, "rock", 1.0, func() -> bool: return a.orders.is_empty() and a.climb.doing == 0)
func low() -> void: var y := Yard.new(); var a := one(y, Vector3(7.6, 0, -13)); a.order({ do = "climb", climb = 2 }); a.order({ do = "go", at = Vector3(7.6, 0, -17) }, true); run(y, [a], 30, "low", .5, func() -> bool: return a.orders.is_empty())
func course() -> void: var y := Yard.new(); var a := one(y, Vector3(-21.5, 0, 13.5)); a.order({ do = "course" }); run(y, [a], 150, "course", 2.0, func() -> bool: return a.orders.is_empty())
func beam() -> void: var y := Yard.new(); var a := one(y, Vector3(-10, 0, -11)); a.order({ do = "cross", beam = 0 }); a.order({ do = "go", at = Vector3(-4, 0, -11) }, true); run(y, [a], 30, "beam", 1.0, func() -> bool: return a.orders.is_empty())
func fists() -> void: fight(false)
func swords() -> void: fight(true)
func fight(s: bool) -> void:
	var y := Yard.new(); var a := YardMan.new(y, Vector3(0, 0, 3), [1.0, 1.0, 1.0, 1.0], "A", {}, 1); var b := YardMan.new(y, Vector3(3, 0, 3), [1.0, 1.0, 1.0, 1.0], "B", {}, 2); var all: Array[YardMan] = [a, b]; a.others = all; b.others = all; a.attack(b); b.attack(a); a.fight.sword = s; b.fight.sword = s
	for q in all: q.fight.landed.connect(func(w: String, _o: LivingMover, _p: Vector3, pl: String) -> void: print("   %s %s %s" % [q.name, w, pl]))
	run(y, all, 30, "fight", 3.0, func() -> bool: return a.fight.out > 0 or b.fight.out > 0); print(a.fight.log_, b.fight.log_, a.fight.spirit, " ", b.fight.spirit)
func swim() -> void: var y := Yard.new(); var a := one(y, Vector3(10.5, 0, -2.5)); a.order({ do = "swim" }); run(y, [a], 40, "swim", 2.0)
func edge() -> void: var y := Yard.new(); var a := one(y, Vector3(15, 3, -13)); a.man.push(a.hips() + Vector3.UP * .3, Vector3(0, 0, 6)); run(y, [a], 12, "edge", .5)
func from(what: String, x: float, step: String, secs := 60.0) -> void:
	var y := Yard.new(); var a := one(y, Vector3(x, 0, 13.5)); a.order({ do = "course" }); a._step = a._named(step); run(y, [a], secs, what, .5, func() -> bool: return a.orders.is_empty())
func pit() -> void: from("pit", -9, "waits for the platform")
func pend() -> void: from("pend", .2, "waits for the pendulum")
func over() -> void: from("over", 7.0, "climbs the wall")
func ditch() -> void: from("ditch", 10.0, "to the beam")
