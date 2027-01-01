extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# sent right up to somebody who stands there: speed / hips / gap between his feet / how far from him, every third of a second; * balances
func _initialize() -> void: _go()
func _go() -> void:
	await process_frame
	for run in [false, true]:
		for to: Vector3 in [Vector3(1.4, 0, 1.2), Vector3(1.0, 0, 1.3), Vector3(.7, 0, 1.6), Vector3(1.9, 0, 1.0), Vector3(3, 0, .7)]:
			var r: Sandbox = load("res://sandbox/sandbox.tscn").instantiate(); r.by_hand = false; root.add_child(r); await process_frame
			for q in 60: r.step(1.0 / 60)
			var o := r.men[0]; var tall := o.hips().y; o.order({ do = "go", at = to, run = run }); var s := ""; var low := 9.0; var loose := 0; var steps: int = o.man.log_.steps; var late := 0
			for q in 420:
				r.step(1.0 / 60); low = minf(low, o.hips().y); loose += int(not o.man._glides)
				if q == 240: late = o.man.log_.steps
				if q % 20 == 0 and q < 240: s += "%.1f/%.2f/%.2f/%.2f%s " % [o.man.go.length(), o.hips().y, LivingMover._flat_(o.man._foot[0] - o.man._foot[1]).length(), o.man.at.distance_to(r.men[1].man.at), "" if o.man._glides else "*"]
			print("MEET %s to %v: stands %.2f lowest %.2f balancing %d steps %d late %d off %.2f Bo at %v | %s" % ["run" if run else "walk", to, tall, low, loose, o.man.log_.steps - steps, o.man.log_.steps - late, o.man.at.distance_to(to), r.men[1].man.at, s]); r.free()
	quit()
