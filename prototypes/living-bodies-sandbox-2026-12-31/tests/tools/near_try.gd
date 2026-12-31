extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# goes past somebody who just stands there: his hips and his stride should be as they are when he is alone
func _initialize() -> void: _go()
func _go() -> void:
	await process_frame
	for run in [false, true]:
		for gap: float in [9.0, 1.2, .8, .5, .2, 0.0]:
			var r: Sandbox = load("res://sandbox/sandbox.tscn").instantiate(); r.by_hand = false; root.add_child(r); await process_frame
			for m in r.men.duplicate(): r.remove(m)
			var o := r.spawn(Vector3(-3, 0, 3)); var b := r.spawn(Vector3(0, 0, 3 + gap)); if gap > 5: r.remove(b)
			for q in 60: r.step(1.0 / 60)
			o.order({ do = "go", at = Vector3(3, 0, 3), run = run }); var low := 9.0; var loose := 0; var n := 0; var crouch := 0.0; var danger := 0.0; var wide := 0.0; var top := 9.0; var why := {}; var t := 0.0
			var turns := 0.0; var yaw := o.man.yaw; var trail := ""
			while o.man.at.x < 2.0 and t < 12.0:
				r.step(1.0 / 60); t += 1.0 / 60
				if absf(o.man.at.x) > 1.6: continue
				turns += absf(wrapf(o.man.yaw - yaw, -PI, PI)); yaw = o.man.yaw; if n % 10 == 0: trail += "%.1f/%.2f/%.2f " % [o.man.go.length(), o.hips().y, LivingMover._flat_(o.man._foot[0] - o.man._foot[1]).length()]
				n += 1; low = minf(low, o.hips().y); crouch = maxf(crouch, o.man._crouch); danger = maxf(danger, o.man._danger); wide = maxf(wide, o.man._flat_(o.man._foot[0] - o.man._foot[1]).length()); top = minf(top, o.man.go.length())
				if not o.man._glides: loose += 1; var w := "calm %.1f sure %.1f shaken %.1f spry" % [o.man._calm, minf(o.man._sure, 2.6), o.man._shaken]; why[w] = why.get(w, 0) + 1
			print("NEAR %s gap %.1f: hips lowest %.2f, crouch %.2f, danger %.2f, longest step %.2f, slowest %.2f, balancing %d%%, %.1f s, falls %d turned %.1f %s\n    %s" % ["run " if run else "walk", gap, low, crouch, danger, wide, top, loose * 100 / maxi(n, 1), t, o.man.log_.falls, turns, why.keys().slice(0, 4), trail.left(260)])
			r.free()
	quit()
