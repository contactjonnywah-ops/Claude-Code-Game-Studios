extends RefCounted
## What riders promise. A test gives back what is wrong, or nothing.

const A := FightRules.Answer
var r := FightRules.new()


func _is(got: Variant, want: Variant, what: String) -> String:
	return "" if got == want else "%s: got %s, wanted %s" % [what, got, want]


func test_a_pass_can_be_turned_aside_and_stepped_out_of() -> String:
	var a := _is(r.answer("ride", r.data.ride.beside, r.data.parry_time * .5, -1, true, 100), A.PARRIED, "parry")
	return a if a else _is(r.answer("ride", r.data.ride.beside, -1, r.data.dodge_safe * .5, true, 100), A.MISSED, "step")


func test_he_passes_within_reach_of_every_light_cut() -> String:
	for m: String in ["l1", "l2", "l3"]:
		if not r.reaches(m, r.data.ride.beside + .4, 0.0): return m + " does not reach him"
	return ""


func test_a_rider_takes_no_turn_from_those_on_foot() -> String:
	var hero := Hero.new(); var on_foot := Ronin.new(); var rider := Rider.new(); var pack := Pack.new()
	for f: Ronin in [on_foot, rider]: f.rules = r; f.hero = hero; f.pack = pack
	rider.state = "ride"; pack.men = [on_foot, rider]; pack._still = 0.0; pack.tick(.01)
	var a := _is([pack.next == on_foot, pack.may(rider)], [true, true], "turns")
	rider.state = "attack"
	if not a: a = _is(pack.may(on_foot), false, "two blows at once")
	for f: Node in [hero, on_foot, rider]: f.free()
	return a


func test_the_seat_has_legs_round_the_horse_and_leaves_the_others_alone() -> String:
	var rider := Rider.new(); var man := Ronin.new(); var im: Image = Rider._seat.moves.get_image(); var row := int(rider._info.clips.e_ride[0])
	var knee := im.get_pixel(9 * 3, row).a; var a := _is([rider.has("e_ride"), man.has("e_ride")], [true, false], "movements")
	rider.free(); man.free()
	return a if a else "" if knee > .29 else "the knee is inside the horse: %.2f" % knee


func test_the_horse_stands_still_when_it_does_not_run() -> String:
	var h := Horse.new(); var hits := h.gallop(.1, 0.0); var a := _is([hits, h.bob], [0, 0.0], "standing"); hits = 0
	for k in 60: hits += h.gallop(1.0 / 60, 10.0)
	h.free(); return a if a else "" if hits >= 3 and hits <= 6 else "%d hoofs in a second" % hits
