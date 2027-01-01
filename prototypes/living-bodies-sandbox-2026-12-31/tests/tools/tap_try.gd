extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# taps as a player gives them: how soon he goes, how straight, how he turns and comes to rest
const B := preload("res://addons/living_bodies/living_body.gd")
func _initialize() -> void:
	for fast in [false, true]:
		var y := Yard.new(); var o := YardMan.new(y, Vector3(0, 0, 3), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), 1); var men: Array[YardMan] = [o]; o.others = men; o.man.yaw = 0.0; o.man._settle()
		for q in 60: o.tick(1.0 / 60)
		var taps: Array[Vector3] = [Vector3(0, 0, 6), Vector3(0, 0, 3), Vector3(1.0, 0, 3), Vector3(4, 0, 3), Vector3(0, 0, 3), Vector3(-1, 0, 5), Vector3(.4, 0, 5)]
		for n in taps.size():
			var at := o.man.at; var far := (taps[n] - at).length(); var way := (taps[n] - at).normalized(); var turn := rad_to_deg(absf(wrapf(atan2(way.x, way.z) - o.man.yaw, -PI, PI)))
			o.order({ do = "go", at = taps[n], run = fast }); var t := 0.0; var moves := -1.0; var full := -1.0; var there := -1.0; var still := -1.0; var trail := ""; var walked := 0.0; var was := o.man.at; var steps := 0; var st := o.man._stand; var loose := {}
			while t < 7.0:
				o.tick(1.0 / 60); t += 1.0 / 60; var v := LivingMover._flat_(o.man.body.going())
				walked += (o.man.at - was).length(); was = o.man.at
				if o.man._stand != st: st = o.man._stand; steps += 1
				if not o.man._glides: var why := "calm %.1f sure %.1f shaken %.1f danger %.1f off %.1f" % [o.man._calm, minf(o.man._sure, 3), o.man._shaken, o.man._danger, (o.man.go - o.man._v).length()]; loose[why] = loose.get(why, 0) + 1
				if moves < 0 and v.dot(way) > .25: moves = t
				if full < 0 and v.dot(way) > (2.2 if fast else 1.0): full = t
				if there < 0 and (taps[n] - o.man.at).length() < .35: there = t
				if there >= 0 and still < 0 and v.length() < .05 and not o.man._stepping: still = t
				if int(t * 60) % 15 == 0 and t < 4.6: trail += "%.1f/%d " % [v.length(), rad_to_deg(wrapf(o.man.yaw - atan2(way.x, way.z), -PI, PI))]
			print("%s %.1f m, turn %3d: moves %.2f, full %.2f, there %.2f, still %.2f, steps %d, walked %.1f, off %.2f | %s\n     balancing: %s" % ["RUN " if fast else "WALK", far, turn, moves, full, there, still, steps, walked, (taps[n] - o.man.at).length(), trail, loose])
	quit()
