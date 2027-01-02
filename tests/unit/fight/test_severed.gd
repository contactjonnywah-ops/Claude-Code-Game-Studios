extends RefCounted
## What a blade takes off a man is gone from him, falls by its own weight and comes to rest on the ground, and so does he

const DT := 1.0 / 60
const LONG := 12.0        ## seconds within which all of it lies still
const P := LivingBody.Part


## A plain and nobody on it but these two, and the man loses `what`
func _after(what: String, kind := "ronin") -> Ronin:
	var w := Valley.new(0); w._n = 2; w._step = 400.0; w._height = PackedFloat32Array([0, 0, 0, 0]); w._wall = PackedFloat32Array([9, 9, 9, 9]); w._kind = PackedByteArray([0, 0, 0, 0])
	var fx := Effects.new(w); var hero := Hero.new(); var rules := FightRules.new(); hero.ready_at(rules, w, fx, Vector3.ZERO, 0.0)
	var f := Ronin.new(kind); f.ready_at(rules, w, fx, hero, Vector3(0, 0, 1.6), 0); f.yaw = PI; f.state = "stalk"; f.advance(DT); f.health = 0.0; f.state = "dead"
	f._drop(Vector3(0, 1.2, 1.6), Vector3(1, .3, 1)); f._loses(what, Vector3(1, .2, .2), Vector3(0, 0, 1)); return f


func test_everything_comes_off_and_comes_to_rest() -> String:
	seed(2); var wrong: Array[String] = []
	for kind: String in ["ronin", "shield", "brute"]:
		for what: String in Severed.CUTS:
			var f := _after(what, kind); var t := 0.0; var s := f.severed
			while t < LONG and not (s.lies() and f.body.resting): t += DT; f._flesh(DT, true, false, []); s.tick(DT)
			var low: float = s.legs.parts[P.PELVIS].origin.y if s.legs else s.lump.at.origin.y; var n := "%s %s: " % [kind, what]
			if t >= LONG: wrong.append(n + "not still after %d s" % LONG)
			if low < -.06 or low > .45: wrong.append(n + "what came off is %.2f m up" % low)
			if f.body.parts[P.CHEST].origin.y > .5 or f.body.parts[P.CHEST].origin.y < -.06: wrong.append(n + "he is %.2f m up" % f.body.parts[P.CHEST].origin.y)
			for q in f.body.parts: if not q.origin.is_finite() or q.origin.length() > 12.0: wrong.append(n + "a part of him is at %s" % q.origin); break
			f.free()
	return ", ".join(wrong)


## Cut in two he is still as thick as he was: he comes no nearer to a wall than a man does who is whole
func test_half_a_man_stays_out_of_the_wall() -> String:
	seed(3); var least := 9.0
	for n in 6:
		var f := _after("waist"); var w: Valley = f.world; var edge := f.position.z - .4
		# the wall is where z is `edge`, and as far away as z goes on from there
		w._n = 4; w._height.resize(16); w._kind.resize(16); w._wall.resize(16)
		for k in 16: w._height[k] = 0.0; w._kind[k] = 0; w._wall[k] = (k / 4 - 2) * w._step - edge
		f.body.fling(Vector3(0, 0, -2.0 - .4 * n))
		for k in 180: f.t += DT; f._flesh(DT, true, false, []); f.severed.tick(DT); least = minf(least, w.wall(f.position.x, f.position.z))
		f.free()
	return "" if least > .05 and least < .3 else "his hips come to %.3f m from the wall" % least


func test_each_side_shows_what_the_other_does_not() -> String:
	seed(2); var wrong: Array[String] = []
	for what: String in Severed.CUTS:
		var f := _after(what); var a := f.mat; var b := f.severed._mat
		if a.get_shader_parameter("keeps") == b.get_shader_parameter("keeps"): wrong.append(what + ": both show the same side")
		var mine: Vector4i = a.get_shader_parameter("flown"); var its: Vector4i = b.get_shader_parameter("flown")
		for k in f._gear.size(): var q := 18 + k; if (mine[q / 32] >> (q % 32) & 1) == (its[q / 32] >> (q % 32) & 1): wrong.append("%s: carried part %d is shown twice or not at all" % [what, q]); break
		# his sword goes with the arm that holds it, and with nothing else
		var sword := Figure.GRIP.ronin as int; if (mine[sword / 32] >> (sword % 32) & 1 > 0) != (what == "arm_r"): wrong.append(what + ": the sword is on the wrong side")
		f.free()
	return ", ".join(wrong)


func test_only_cuts_take_something_off() -> String:
	var how: Dictionary = FightRules.new().data.sever; var was: String = Settings.values.blood; Settings.values.blood = "full"; var got := {}; var twice := 0; var last := ""
	for k in 40:
		var q := Severed.choose(how, "l4", true, false, true); got[q] = true; twice += int(q == last); last = q
	var wrong := ""
	if got.has("") or got.size() < 4 or twice: wrong = "the last blow of a fight took off %s, %d times the same again" % [got.keys(), twice]
	for move: String in ["lunge", "quiet", "kick"]: if Severed.choose(how, move, true, true, true): wrong += " %s took something off" % move
	for list: Array in how.by.values(): for q: String in list: if not Severed.CUTS.has(q): wrong += " nobody knows what %s is" % q
	Settings.values.blood = "off"; if Severed.choose(how, "l4", true, true, true): wrong += " with the blood off as well"
	Settings.values.blood = was; return wrong
