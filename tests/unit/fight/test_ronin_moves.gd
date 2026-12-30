extends RefCounted
## What the ronin's movements promise. A test gives back what is wrong, or nothing.

const CUTS := ["over", "side", "twin", "back", "thrust", "smash"]


func _man() -> Ronin:
	var f := Ronin.new(); f.rules = FightRules.new(); return f


func _at(f: Ronin, n: String, k: int) -> Array[Transform3D]:
	f.play(n, 0.0, 1.0, k / 30.0, true); return f._seen()


func test_the_free_hand_reaches_and_never_jumps() -> String:
	var f := _man(); var bad := ""
	for c: String in CUTS:
		var last := Vector3.INF
		for k in mini(int(f.rules.foe_length(c) * 30), int(f._info.clips["e_" + c][1])):
			var p := _at(f, "e_" + c, k); var hand := p[1].affine_inverse() * p[13].origin
			if last != Vector3.INF and hand.distance_to(last) > .25: bad = "%s: %.2f m in one picture, at %d" % [c, hand.distance_to(last), k]
			last = hand
	f.free(); return bad


func test_on_guard_his_feet_stand_still() -> String:
	var f := _man(); var first := _at(f, "e_stance", 0); var most := 0.0
	for k in int(f._info.clips.e_stance[1]): var p := _at(f, "e_stance", k); for e in [15, 16]: most = maxf(most, p[e].origin.distance_to(first[e].origin))
	f.free(); return "" if most < .01 else "a foot moves %.2f m" % most


func test_his_steps_are_as_long_as_the_way_he_goes() -> String:
	var f := _man(); var bad := ""
	for n: String in f.rules.data.foe_walk:
		# the foot on the ground goes back as fast as he goes on
		var many := int(f._info.clips[n][3]); var v: Array[float] = []; var last := _at(f, n, 0)
		for k in range(1, many): var p := _at(f, n, k); var e := 15 if p[15].origin.y < p[16].origin.y else 16; var d := p[e].origin - last[e].origin; v.append(Vector2(d.x, d.z).length() * 30.0); last = p
		v.sort(); var pace: float = f.rules.data.foe_walk[n]
		if absf(v[v.size() / 2] - pace) > .15 * pace: bad = "%s: foot %.2f, he %.2f m/s" % [n, v[v.size() / 2], pace]
	f.free(); return bad


func test_a_movement_cut_short_goes_on_from_where_he_is() -> String:
	var f := _man(); f.play("e_walk_f"); f.advance(.4); f.play("e_stance", .25); f.advance(.1); var was := f._seen(); f.play("e_walk_l", .25); f.advance(0.0); var now := f._seen(); var most := 0.0
	for q in 17: most = maxf(most, was[q].origin.distance_to(now[q].origin))
	f.free(); return "" if most < .01 else "he jumps %.2f m" % most


func test_uphill_and_down_his_feet_find_the_ground() -> String:
	var f := _man(); f.slope = Vector2(0, .4); var bad := ""
	for p: Transform3D in _at(f, "e_stance", 0).slice(15, 17):
		var off := f._rise(p.origin) - p.origin.z * .4
		if absf(off) > .04: bad = "a foot is %.2f m off the slope" % off
	f.free(); return bad


func test_every_ronin_has_weight_on_foot_and_out_of_the_saddle() -> String:
	var a := Ronin.new(); var b := Rider.new(); var ok := a._loose() and b._loose(); a.free(); b.free()
	return "" if ok else "somebody only plays a recording"
