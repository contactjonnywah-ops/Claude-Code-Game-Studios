extends SceneTree
## PROTOTYPE - NOT FOR PRODUCTION
## 72 ways past the pendulums: hits, falls, who never gets there. $GD --headless --path . -s tests/tools/ball_try.gd
# past the three pendulums from all sides at 36 moments
func _init() -> void:
	var falls := 0; var hits := 0; var long := 0.0; var late := 0; var n := 0
	for w: Array in [[Vector3(-.3, 0, 13.5), Vector3(7.6, 0, 13.5)], [Vector3(7.6, 0, 14.5), Vector3(-.3, 0, 12.5)], [Vector3(2.7, 0, 9.5), Vector3(5.2, 0, 17)], [Vector3(6.4, 0, 17), Vector3(1.5, 0, 9.5)]]:
		for run: bool in [false, true]:
			for s in 9:
				var yard := Yard.new(); yard.clock = s * .47; var m := YardMan.new(yard, w[0], [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), s + 1); m.others = [m]; m.order({ do = "go", at = w[1], run = run }); var k := 0; var hit := 0
				var said := 0
				while k < 1800 and not m.orders.is_empty():
					k += 1; m.tick(1.0 / 60); yard.tick(1.0 / 60)
					if m.man.log_.falls > said: said += 1; print("  F %.1v go %.1v want %.1v %s t %.1f" % [m.man.at, m.man.go, m.man.want, m.man.why, k / 60.0])
					for o in yard.pendulums: if m._hurt_by.get(o, 0.0) > .59: hit += 1
				if m.man.log_.falls: print("  B ", w, run, s, " ", m.man.log_.falls, " ", m.man.why, " at %.1v" % m.man.at)
				falls += m.man.log_.falls; hits += int(hit > 0); if k >= 1800: print("  LATE ", w, run, s, " at %.2v path " % m.man.at, m._path, m.thought())
				long += k / 60.0; late += int(k >= 1800); n += 1
	print("BALLS %d ways: hit %d, falls %d, never there %d, %.1f s each" % [n, hits, falls, late, long / n]); quit()
