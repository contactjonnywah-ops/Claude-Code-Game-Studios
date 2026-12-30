extends RefCounted
## The rules of the sword fight. A test gives back what is wrong, or nothing.

const A := FightRules.Answer
var r := FightRules.new()


func _is(got: Variant, want: Variant, what: String) -> String:
	return "" if got == want else "%s: got %s, wanted %s" % [what, got, want]


func test_block_raised_just_before_the_blow_is_perfect() -> String:
	return _is(r.answer("over", 1.7, r.data.perfect_time * .5, -1, true, 100), A.PERFECT, "perfect")


func test_block_raised_in_time_turns_the_blow_aside() -> String:
	return _is(r.answer("over", 1.7, (r.data.perfect_time + r.data.parry_time) * .5, -1, true, 100), A.PARRIED, "parry")


func test_block_held_long_only_stops_it() -> String:
	return _is(r.answer("over", 1.7, r.data.parry_time + .01, -1, true, 100), A.BLOCKED, "block")


func test_block_without_breath_does_not_hold() -> String:
	return _is(r.answer("over", 1.7, 2.0, -1, true, 0), A.HIT, "no breath")


func test_block_from_behind_does_not_help() -> String:
	return _is(r.answer("over", 1.7, .05, -1, false, 100), A.HIT, "behind")


func test_thrust_cannot_be_blocked_but_dodged() -> String:
	var a := _is(r.answer("thrust", 1.7, .05, -1, true, 100), A.HIT, "thrust on a block")
	return a if a else _is(r.answer("thrust", 1.7, -1, r.data.dodge_safe * .5, true, 100), A.MISSED, "thrust on a step")


func test_step_is_safe_only_at_first() -> String:
	return _is(r.answer("side", 1.7, -1, r.data.dodge_safe + .01, true, 100), A.HIT, "late step")


func test_cut_out_of_reach_misses() -> String:
	return _is(r.answer("over", r.data.foe.over.far + .01, -1, -1, true, 100), A.MISSED, "far away")


func test_easy_gives_more_time_and_hard_less() -> String:
	var t: float = r.data.parry_time * 1.2
	r.mode = "easy"; var easy := r.answer("over", 1.7, t, -1, true, 100)
	r.mode = "hard"; var hard := r.answer("over", 1.7, r.data.parry_time * .9, -1, true, 100)
	return _is([easy, hard], [A.PARRIED, A.BLOCKED], "easy and hard")


func test_ring_closes_as_the_blade_arrives_and_is_gone_on_hard() -> String:
	var c := r.foe_contact("over")
	if absf(r.ring("over", c)) > .001: return "ring not closed at the blow: %f" % r.ring("over", c)
	if r.ring("over", c - .3) <= r.ring("over", c - .1): return "ring does not close"
	r.mode = "hard"
	return _is(r.ring("over", c - .1), -1.0, "ring on hard")


func test_every_move_lands_before_the_next_may_follow() -> String:
	for m: String in r.data.hero:
		if not (r.contact(m) < r.follow(m) and r.follow(m) < r.length(m)): return m
	return ""


func test_every_cut_a_manner_uses_exists() -> String:
	for l: Array in r.data.cuts:
		for c: String in l:
			if not r.data.foe.has(c): return c
	return ""


func test_chain_goes_round() -> String:
	var m := "l1"; var seen := []
	for k in 5: seen.append(m); m = r.after(m)
	return _is(seen, ["l1", "l2", "l3", "l4", "l1"], "chain")


func test_the_fourth_stroke_forgives_a_little_and_no_more() -> String:
	return _is([r.on_the_fourth(0.0), r.on_the_fourth(-.5), r.on_the_fourth(.5)], [true, false, false], "fourth")
