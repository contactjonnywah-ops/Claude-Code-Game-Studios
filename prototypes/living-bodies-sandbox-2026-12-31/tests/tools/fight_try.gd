# PROTOTYPE - NOT FOR PRODUCTION
## How fights go over many pairs: how close they stand, how often they strike, and what it does. PART=0.. SWORD=1
extends SceneTree

const DT := 1.0 / 60.0

func _init() -> void:
	var part := int(OS.get_environment("PART")); var sword := OS.get_environment("SWORD") != ""; var n := 8
	var ticks := 0; var close := 0; var least := 9.0; var struck := 0; var landed := 0; var blocked := 0; var falls := 0; var row := 0; var drift := 0.0; var gap := 0.0; var whys := {}
	for s in n:
		var yard := Yard.new(); var men: Array[YardMan] = []; var q := part * n + s
		for e in 2: men.append(YardMan.new(yard, Vector3(e * 2.6, 0, -4), [1.0, 1.0, 1.0, 1.0], "AB"[e], LivingMover.known(), q * 2 + e + 1))
		for m in men: m.others = men; m.attack(men[1 - men.find(m)]); m.fight.sword = sword
		var was := [false, false]; var last := [-9.0, -9.0]
		for k in 1200:
			for m in men: m.tick(DT)
			yard.tick(DT)
			for e in 2:
				var w := men[e].man; var down := w.state == LivingMover.State.FALL
				if down and not was[e]: falls += 1; whys[w.why] = whys.get(w.why, 0) + 1
				was[e] = down
			if men.all(func(m: YardMan) -> bool: return m.man.state == LivingMover.State.ON):
				var d := Vector2(men[0].man.at.x - men[1].man.at.x, men[0].man.at.z - men[1].man.at.z).length()
				ticks += 1; gap += d; least = minf(least, d); close += int(d < .5)
				drift += absf(men[0].man.go.dot(men[0].man._left()))
		for m in men:
			struck += m.fight.log_.struck; landed += m.fight.log_.landed; blocked += m.fight.log_.blocked
	print("FIGHT%s closer than half a metre %d of %d, least %.2f, apart %.2f, struck %d landed %d blocked %d, falls %d, sideways %.2f m/s %s" % [" sword" if sword else "", close, ticks, least, gap / ticks, struck, landed, blocked, falls, drift / ticks, whys]); quit()
