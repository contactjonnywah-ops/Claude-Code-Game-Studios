class_name LegsTry extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# do his legs go through each other? Smallest gap between left and right, in cm, less than 0 is inside. SHOW=1: where


## How far the two legs of `m` are from each other: thighs and shins as rods, feet as rods as wide as the sole
static func gap(p: PackedVector3Array, size := 1.0) -> Array:
	var parts := []
	for e in 2:
		var ank := p[LivingBody.ANK_L + e]; var toe := p[LivingBody.TOE_L + e] - ank; var flat := Vector3(toe.x, 0, toe.z).normalized(); var sole := Vector3.UP * -.05 * size
		parts.append([["thigh", p[LivingBody.HIP_L + e].lerp(p[LivingBody.KNE_L + e], .35), p[LivingBody.KNE_L + e], .062], ["shin", p[LivingBody.KNE_L + e], ank, .045], ["foot", ank + sole - flat * .03 * size, ank + sole + flat * .15 * size, .042]])
	var least := 9.0; var which := ""
	for a: Array in parts[0]:
		for b: Array in parts[1]:
			var c: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a[1], a[2], b[1], b[2]); var d: float = c[0].distance_to(c[1]) - (a[3] + b[3]) * size
			if d < least: least = d; which = "%s-%s" % [a[0], b[0]]
	return [least, which]


## The worst of one order: walks or runs a while, then has to go somewhere `turn` degrees round
static func turn_gap(turn: float, run: bool, wait: float, still := false) -> Array:
	var y := Yard.new(); var o := YardMan.new(y, Vector3(-6, 0, 3), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), 1); var men: Array[YardMan] = [o]; o.others = men; o.man.yaw = PI / 2; o.man._settle(); for q in 60: o.tick(1.0 / 60)
	if not still:
		o.order({ do = "go", at = Vector3(6, 0, 3), run = run }); for q in int(wait * 60): o.tick(1.0 / 60)
	var a := o.man.yaw + deg_to_rad(turn); o.order({ do = "go", at = o.man.at + Vector3(sin(a), 0, cos(a)) * 3.0, run = run }); var worst := [9.0, "", 0.0]; var bad := 0
	for q in 200:
		o.tick(1.0 / 60); var g := gap(LivingBody.outline(o.man.parts, Vector3.ZERO), o.man._size) # as drawn
		if g[0] < 0.0: bad += 1
		if g[0] < worst[0]: worst = [g[0], "%s (glides %s, steps %s, runs %s, %.2f/%.2f, v %.1f, calm %.1f)" % [g[1], o.man._glides, o.man._stepping, o.man._running, o.man._t, o.man._long, o.man.go.length(), o.man._calm], q / 60.0]
	return worst + [bad, o.man.log_.falls, o.man.why]


## Everything else he does on his feet: wounded, shoved, over the steps of the course, with the sword, in a brawl
func _others(what: String, show: bool) -> void:
	var all := [9.0, 0, 0, ""]; var jobs := []; var course := Yard.new().course.size()
	match what:
		"hurt": for w in 6: for turn in [0, 90, -90, 178]: jobs.append([w, turn])
		"shoved": for a in 8: for sp in [0.0, 1.3, 3.0]: jobs.append([a, sp])
		"course": for c in course: jobs.append([c])
		"fight": for w in 4: jobs.append([w < 2, w % 2 == 1])
	for j: Array in jobs:
		var y := Yard.new(); var men: Array[YardMan] = []
		for k in (4 if what == "fight" and j[1] else 2 if what == "fight" else 1): var o := YardMan.new(y, Vector3(-4 + k * 1.8, 0, 3), [1.0, 1.0, 1.0, 1.0], "ABCD"[k], LivingMover.known(), k + 1); o.others = men; o.man.yaw = PI / 2; o.man._settle(); men.append(o)
		var m := men[0]; var worst := 9.0; var bad := 0; var of := ""; var long := 420
		match what:
			"hurt": m.man.wounds[j[0]] = 1.0; m.order({ do = "go", at = Vector3(2, 0, 3) })
			"shoved": if j[1]: m.steer = Vector3(j[1], 0, 0)
			"course": m.order({ do = "course" }); m._step = j[0]; long = 480; m.man.at = y.course[j[0]].at if y.course[j[0]].has("at") else m.man.at; m.man._settle()
			"fight": long = 900; for a in men: a.fight.sword = j[0]; a.attack(men[(men.find(a) + 1) % men.size()])
		for q in long:
			if what == "hurt" and q == 150: var a := PI / 2 + deg_to_rad(j[1]); m.order({ do = "go", at = m.man.at + Vector3(sin(a), 0, cos(a)) * 3.0 })
			if what == "shoved" and q % 140 == 100 + j[0] * 3: m.man.push(m.man.body.points[2].lerp(m.man.body.points[3], .5), Vector3(sin(j[0] * TAU / 8), 0, cos(j[0] * TAU / 8)) * (2.4 + q / 200))
			for a in men:
				a.tick(1.0 / 60)
				if q < (90 if what == "course" else 5) or a.man.state != LivingMover.State.ON or a.man.posture != LivingMover.Posture.UPRIGHT or a.man.dead: continue
				var g := gap(LivingBody.outline(a.man.parts, Vector3.ZERO), a.man._size); all[2] += 1
				if g[0] < 0.0: bad += 1
				if g[0] < worst: worst = g[0]; of = "%s %s (glides %s, steps %s, runs %s, %.2f/%.2f, v %.1f, calm %.1f, danger %.1f) at %.2f s" % [a.name, g[1], a.man._glides, a.man._stepping, a.man._running, a.man._t, a.man._long, a.man.go.length(), a.man._calm, a.man._danger, q / 60.0]
		all[0] = minf(all[0], worst); all[1] += bad; if show and bad: all[3] += "\n   %s: %.1f cm %s, %d ticks" % [j, worst * 100, of, bad]
	print("LEGS %-10s: closest %.1f cm, inside each other in %d of %d ticks%s" % [what, all[0] * 100, all[1], all[2], all[3]])


func _initialize() -> void:
	var part := OS.get_environment("PART"); var show := OS.get_environment("SHOW") == "1"
	for what in ["hurt", "shoved", "course", "fight"]: if not part or part == what: _others(what, show)
	for how: Array in [["stand walk", false, 0.0, true], ["walk", false, 1.5, false], ["run", true, 1.3, false], ["stand run", true, 0.0, true]]:
		if part and part != how[0]: continue
		var all := 9.0; var ticks := 0; var n := 0; var hits := 0; var s := ""; var falls := 0
		for turn: float in [0, 45, -45, 90, -90, 135, -135, 178, -178]:
			for w in (1 if how[3] else 4):
				var g := turn_gap(turn, how[1], how[2] + w * .13, how[3]); all = minf(all, g[0]); ticks += g[3]; n += 1; hits += int(g[0] < 0.0); falls += g[4]
				if show and (g[0] < 0.0 or g[4]): s += "\n   %4.0f, foot %d: %.1f cm %s at %.2f s, %d ticks %s" % [turn, w, g[0] * 100, g[1], g[2], g[3], g[5] if g[4] else ""]
		print("LEGS %-10s: closest %.1f cm, inside each other in %d of %d turns, %d of %d ticks, falls %d%s" % [how[0], all * 100, hits, n, ticks, n * 200, falls, s])
	quit()
