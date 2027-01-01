# PROTOTYPE - NOT FOR PRODUCTION
# Knocked down every way, and up again: seconds from the first move to his feet, the worst jerk of hips and head, the fastest slide of a foot on the ground, falls. Run: godot --headless --path . -s tests/tools/rise_try.gd
extends SceneTree
const B := preload("res://addons/living_bodies/living_body.gd")
func _initialize() -> void:
	for who in 2:
		var line := []; var bad := 0; var all := 0.0; var jerk := 0.0; var slide := 0.0; var worst := 0.0; var still := 0.0
		for a in 16:
			var y := Yard.new(); var m := YardMan.new(y, Vector3(0, 0, 3), [1.0, 1.0, 1.0, 1.0] if who == 0 else [.9, 1.1, 1.1, .8], "A", LivingMover.known(), 1 + a); m.others = [m] as Array[YardMan]; var t := -1.0; var v := Vector3.ZERO; var was := Vector3.ZERO; var up := -1.0; var toe := [Vector3.ZERO, Vector3.ZERO]; var j := 0.0; var s := 0.0; var w := m.man
			for q in 600:
				if q == 20: w._fall("test"); w.push(w.body.points[2], Vector3(0, 0, 4).rotated(Vector3.UP, a * TAU / 16.0))
				m.tick(1.0 / 60); var b := w.body.points; var g := (b[B.HIP_L] + b[B.HIP_R]) * .5; var nv := (g - was) * 60.0
				if w.state == LivingMover.State.RISE and t < 0.0: t = q / 60.0
				if t > 0.0 and up < 0.0 and w.state == LivingMover.State.ON: up = q / 60.0 - t
				if t > 0.0 and (up < 0.0 or q / 60.0 - t < up + .5) and q / 60.0 > t + .05:
					j = maxf(j, (nv - v).length() * 60.0); still += float(nv.length() < .05) / 60.0
					for e in 2: if b[B.ANK_L + e].y < .13 and b[B.TOE_L + e].y < .09: s = maxf(s, Vector2(b[B.ANK_L + e].x - toe[e].x, b[B.ANK_L + e].z - toe[e].z).length() * 60.0)
				for e in 2: toe[e] = b[B.ANK_L + e]
				v = nv; was = g
			bad += int(up < 0.0 or w.log_.falls > 1); all += up; jerk += j / 16.0; slide += s / 16.0; worst = maxf(worst, j)
		print("RISE %s: %.1f s, hips jolt %.0f m/s2 (worst %.0f), foot slides %.1f m/s, stands still %.2f s, not up or down again %d of 16" % [["Ann", "Bo"][who], all / 16.0, jerk, worst, slide, still / 16.0, bad])
	quit()
