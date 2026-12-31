extends SceneTree
# fingers on the sandbox, real events, without a picture: says what is wrong, or "ok"
var r: Sandbox
var bad := 0
func _initialize() -> void: _go()
func touch(k: int, at: Vector2, down: bool) -> void: var e := InputEventScreenTouch.new(); e.index = k; e.position = at; e.pressed = down; root.push_input(e, true)
func move(k: int, a: Vector2, b: Vector2) -> void:
	for q in 10: var e := InputEventScreenDrag.new(); e.index = k; e.position = a.lerp(b, (q + 1) / 10.0); e.relative = (b - a) * .1; root.push_input(e, true)
func check(what: String, fine: bool) -> void: print("ok     " if fine else "WRONG  ", what); bad += int(not fine)
func _go() -> void:
	r = load("res://sandbox/sandbox.tscn").instantiate(); r.by_hand = false; root.add_child(r); await process_frame; await process_frame; root.size = Vector2i(860, 400); await process_frame; r._by_touch(); await process_frame; await process_frame
	var v := root.get_visible_rect().size; var mid := v * .5; print("units ", v); var t := r._touch; r.follows = false; r.look(1.0)
	check("panels are folded", not r._columns[0].is_visible_in_tree() and not r._columns[1].is_visible_in_tree())
	var turn := r.turn; var at := r.target; touch(0, mid, true); move(0, mid, mid + Vector2(120, 0)); touch(0, mid + Vector2(120, 0), false); check("one finger turns by %.2f and gives no order" % (r.turn - turn), absf(r.turn - turn) > .3 and r.men[0].orders.is_empty() and r.target == at)
	r._spin = Vector2.ZERO; var far := r.far; turn = r.turn; touch(0, mid - Vector2(50, 0), true); touch(1, mid + Vector2(50, 0), true); move(1, mid + Vector2(50, 0), mid + Vector2(150, 0)); check("pinch: %.1f to %.1f m, turned %.2f" % [far, r.far, r.turn - turn], is_equal_approx(r.far, far * .5) and absf(r.turn - turn) < .01)
	far = r.far; turn = r.turn; r.look(1.0); move(0, mid - Vector2(50, 0), mid - Vector2(50, 60)); move(1, mid + Vector2(150, 0), mid + Vector2(150, -60)); check("two fingers move the view by %.2f m, not the zoom %.2f" % [r.target.distance_to(at), r.far / far], r.target.distance_to(at) > .5 and absf(r.far / far - 1.0) < .02 and absf(r.turn - turn) < .02)
	touch(0, mid, false); touch(1, mid, false); check("no order from two fingers", r.men[0].orders.is_empty() and r._touches.is_empty())
	at = r.target; var s := t._middle(); var angle := r.camera.basis; r._spin = Vector2.ZERO; r.look(1.0); angle = r.camera.basis; var off := r.camera.position - r.target; touch(0, s, true); move(0, s, s + Vector2(0, -80)); for q in 30: r._keys(1.0 / 30); r.look(1.0)
	check("the stick slides the view, no turn, no tilt, no zoom", r.camera.basis.is_equal_approx(angle) and (r.camera.position - r.target).is_equal_approx(off))
	turn = r.turn; touch(1, mid, true); move(1, mid, mid + Vector2(90, 0)); check("stick moves the view %.1f m, the other thumb turns it" % r.target.distance_to(at), r.target.distance_to(at) > 2.0 and absf(r.turn - turn) > .2); touch(1, mid, false)
	var b := r._buttons["Pause"] as Button; touch(1, b.get_global_rect().get_center(), true); check("a button works beside the stick", r.paused); touch(1, Vector2.ZERO, false); touch(0, s, false); for q in 60: r._keys(1.0 / 60)
	at = r.target; r._spin = Vector2.ZERO; r._keys(.1); check("the stick lets go", r.target == at and r._thumb == Vector2.ZERO)
	r.paused = false; r.target = r.men[0].hips(); r.far = 5.0; r.look(1.0); at = r.camera.unproject_position(r.men[0].hips()) .x * Vector3.RIGHT; var p := r.camera.unproject_position(r.men[0].hips())
	for q in 2: touch(0, p, true); touch(0, p, false)
	check("two taps follow " + r.men[0].name, r.follows and r.chosen == [r.men[0]])
	at = r.men[0].man.at; turn = r.turn; touch(0, s, true); move(0, s, s + Vector2(0, -80)); for q in 180: r._keys(1.0 / 60); r.step(1.0 / 60)
	check("the stick leads them %.1f m" % r.men[0].man.at.distance_to(at), r.men[0].man.at.distance_to(at) > 1.0 and r.follows and r.turn == turn); touch(0, s, false)
	r.follows = false; r.tool = Sandbox.T.CHOOSE; r.look(1.0); r.men[0].orders.clear(); r.target = Vector3(3, .8, 3); r.look(1.0); touch(0, mid, true); touch(0, mid, false); check("a tap sends them there", not r.men[0].orders.is_empty())
	r.follows = true; r.men[0].man.at = Vector3(15, 0, -9.5); r.target = Vector3(15, 1, -9.5); r.turn = PI; r.tilt = .2; r.far = 6.0; r.look(0.0); check("the view stays out of the tower: %.1v" % r.camera.position, r.camera.position.z > -11.6)
	print("wrong: ", bad); quit(bad)
