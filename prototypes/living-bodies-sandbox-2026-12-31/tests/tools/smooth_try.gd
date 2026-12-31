extends SceneTree
# how smoothly he comes over the top, and how he turns. J="ladder;rock;low;down;rockdown;turn;grid", I=0..2: which grid, ALL=1: every picture
const B := preload("res://addons/living_bodies/living_body.gd")
const NAMES := {"hips": [B.HIP_L, B.HIP_R], "head": [B.HEAD], "hand": [B.HAN_L], "hanR": [B.HAN_R], "foot": [B.ANK_L], "fooR": [B.ANK_R], "knee": [B.KNE_L], "kneR": [B.KNE_R], "elb": [B.ELB_L], "elbR": [B.ELB_R]}
func _initialize() -> void:
	for j in OS.get_environment("J").split(";", false): call(j)
	quit()
func one(y: Yard, at: Vector3, s := 1) -> YardMan: var o := YardMan.new(y, at, [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), s); var all: Array[YardMan] = [o]; o.others = all; return o
func mid(p: PackedVector3Array, a: Array) -> Vector3:
	var o := Vector3.ZERO
	for q: int in a: o += p[q]
	return o / a.size()
func climb(what: String, from: Vector3, orders: Array, secs := 40.0) -> void:
	var y := Yard.new(); var m := one(y, from); for o: Dictionary in orders: m.order(o, true)
	var was := {}; var v := {}; var t := 0.0; var worst := {}; var tops := -1.0; var idle := 0.0; var last := ""
	while t < secs and idle < 1.5:
		m.tick(1.0 / 60); y.tick(1.0 / 60, [m.man]); t += 1.0 / 60; idle = idle + 1.0 / 60 if m.orders.is_empty() else 0.0
		var th := m.thought(); if m.climb.doing in [3, 4] or m.man.state == 4: tops = t
		if th != last: print("%s %.2f %s (%.2f %.2f %.2f) yaw %.2f" % [what, t, th, m.man.at.x, m.man.at.y, m.man.at.z, m.man.yaw]); last = th
		var line := ""
		for n: String in NAMES:
			# both what he wants (_p) and what the body does
			for w in 2:
				var k: String = n + ["", "*"][w]; var p := mid(m.man.body.points if w == 0 else m.man._p, NAMES[n]); var vel: Vector3 = (p - was.get(k, p)) * 60.0; var a: float = (vel - (v.get(k, vel) as Vector3)).length() * 60.0; was[k] = p; v[k] = vel
				if t - tops < 1.5 and tops > 0: 
					var key: String = th + " " + k; if a > worst.get(key, [0.0])[0]: worst[key] = [a, t, vel.length()]
				if w == 0: line += " %s %.1f/%.0f" % [n, vel.length(), a]
				elif n == "hips" or n == "foot" or n == "hand": line += " *%.1f/%.0f" % [vel.length(), a]
		if OS.get_environment("ALL") and tops > 0 and t - tops < 1.0: print("%.2f %s low %.2f%s" % [t, th, m.hips().y, line])
	for key: String in worst: if worst[key][0] > 60.0: print("   %-28s acc %4.0f at %.2f, %.1f m/s" % [key, worst[key][0], worst[key][1], worst[key][2]])
	print(what, " falls ", m.man.log_.falls, " end ", m.man.at, " t ", t)
func ladder() -> void: climb("ladder", Vector3(9.5, 0, -13), [{ do = "go", at = Vector3(15, 3, -13.8) }])
func rock() -> void: climb("rock", Vector3(15, 0, -9.5), [{ do = "climb", climb = 1 }])
func low() -> void: climb("low", Vector3(7.6, 0, -13.6), [{ do = "climb", climb = 2 }])
func turn() -> void:
	for sp: float in [0.0, 1.3, 3.0]:
		for by: float in [PI * .5, PI]:
			var y := Yard.new(); var m := one(y, Vector3(0, 0, 3)); m.man.yaw = 0.0; m.man._settle(); var t := 0.0; m.steer = Vector3(0, 0, sp)
			while t < 2.0: m.tick(1.0 / 60); t += 1.0 / 60
			t = 0.0; m.steer = Vector3(sin(by), 0, cos(by)) * sp; var s0: int = m.man.log_.steps; var fast := 0.0; var was := m.man.yaw; var from := m.man.at; var far := 0.0; var danger := 0.0
			var start := m.man.yaw
			while t < 6.0:
				if sp == 0.0: m.man.senses = []; m.man.face = by; m.man.want = Vector3.ZERO; m.man.tick(1.0 / 60)
				else: m.tick(1.0 / 60)
				t += 1.0 / 60; fast = maxf(fast, absf(angle_difference(was, m.man.yaw)) * 60.0); was = m.man.yaw; far = maxf(far, (m.man.at - from).dot(Vector3(0, 0, 1))); danger = maxf(danger, m.man._danger)
				if absf(angle_difference(m.man.yaw, start + by)) < .15: break
			print("speed %.1f, %3.0f degrees: %.2f s, at most %.1f rad/s, %d steps, danger %.2f, runs on %.2f m, falls %d" % [sp, rad_to_deg(by), t, fast, m.man.log_.steps - s0, danger, far, m.man.log_.falls])
func down() -> void: climb("down", Vector3(9.5, 0, -13), [{ do = "go", at = Vector3(15, 3, -13.8) }, { do = "go", at = Vector3(9, 0, -13) }], 60)
func rockdown() -> void: climb("rockdown", Vector3(15, 0, -9.5), [{ do = "climb", climb = 1 }, { do = "climb", climb = 1 }], 60)
## Falls while turning, over speeds, angles, builds and the moment in his step
func grid() -> void:
	var lane := int(OS.get_environment("I"))
	var all := 0; var falls := {}; var slow := {}
	for sp: float in [1.4, 2.0, 2.6, 3.1]:
		for by: float in [[.7, 1.3, 1.9, 2.8], [1.0, 1.57, 2.3, 3.1], [.9, 1.7, 2.5, 3.0]][lane]:
			for way: float in [-1.0, 1.0]:
				for more in 4:
					var y := Yard.new(); var b: Array = [[1.0, 1.0, 1.0, 1.0], [1.12, 1.1, 1.0, 1.0]][more % 2]; var o := YardMan.new(y, Vector3(0, 0, 3), b, "A", LivingMover.known(), 1); var men: Array[YardMan] = [o]; o.others = men; o.man.senses = []; o.man.yaw = 0.0; o.man._settle(); o.steer = Vector3(0, 0, sp)
					for q in 100 + more * 8 + lane * 3: o.tick(1.0 / 60)
					o.steer = Vector3(sin(by * way), 0, cos(by * way)) * sp; var t := 0.0; var from := o.man.yaw
					while t < 2.5 and absf(angle_difference(o.man.yaw, from + by * way)) > .15: o.tick(1.0 / 60); t += 1.0 / 60
					for q in 60: o.tick(1.0 / 60)
					all += 1; slow[sp] = slow.get(sp, 0.0) + t / 32.0
					if o.man.log_.falls: var k := "%.1f m/s" % sp; falls[k] = falls.get(k, []) + ["%.1f %s" % [by * way, o.man.why]]
	print("turns ", all, " falls ", falls, " mean seconds ", slow)
