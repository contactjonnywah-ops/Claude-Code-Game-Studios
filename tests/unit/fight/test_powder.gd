extends RefCounted
## Powder tears men apart by how near it was, and a horse only throws them. What a dead man held lies on the ground, not in it,
## and the big man swings his kanabo with both hands

const DT := 1.0 / 60
const P := LivingBody.Part


## A plain and nobody on it but these two
func _man(kind := "ronin") -> Ronin:
	var w := Valley.new(0); w._n = 2; w._step = 400.0; w._height = PackedFloat32Array([0, 0, 0, 0]); w._wall = PackedFloat32Array([9, 9, 9, 9]); w._kind = PackedByteArray([0, 0, 0, 0])
	var fx := Effects.new(w); var hero := Hero.new(); var rules := FightRules.new(); hero.ready_at(rules, w, fx, Vector3(0, 0, -6), 0.0)
	var f := Ronin.new(kind); f.ready_at(rules, w, fx, hero, Vector3(0, 0, 1.6), 0); f.yaw = PI; f.state = "stalk"; f.advance(DT); return f


func test_the_nearer_the_powder_the_worse() -> String:
	var wrong := ""; var was: String = Settings.values.blood; Settings.values.blood = "full"
	for q: Array in [[0.0, [""]], [.1, [""]], [.5, ["arm_l", "arm_r", "leg_l", "leg_r"]], [.9, ["waist"]]]:
		var f := _man(); f.flung(Vector3(0, 5, 7), 99.0, q[0]); var lost: String = f.severed.what if f.severed else ""
		if not lost in q[1]: wrong += " at %s he lost '%s'" % [q[0], lost]
		f.free()
	Settings.values.blood = "off"; var g := _man(); g.flung(Vector3(0, 5, 7), 99.0, .9); if g.severed: wrong += " and with the blood off as well"
	g.free(); Settings.values.blood = was; return wrong


func test_it_takes_the_limb_on_its_side() -> String:
	var wrong := ""
	for side: float in [-1.0, 1.0]:
		var f := _man(); var out := Vector3(side, 0, 0); f.flung(out * 7.0 + Vector3(0, 5, 0), 99.0, .5); var c: Dictionary = Severed.CUTS[f.severed.what]; var at: Vector3 = Basis(Vector3.UP, f.yaw) * c.at
		if at.dot(out) > 0.0: wrong += " thrown to %s he lost his %s on the far side" % [side, f.severed.what]
		f.free()
	return wrong


func test_his_club_lies_on_the_ground_when_he_is_dead() -> String:
	var wrong := ""
	for n in 6:
		seed(n); var f := _man("brute"); var a := n * 2.0; f.flung(Vector3(sin(a), .3, cos(a)) * (1.5 + n * .8), 99.0)
		for k in 240: f._flesh(DT, true, false, [])
		var h: Transform3D = f.body.parts[P.HAND_R]; var shaft: Vector3 = (h * f._gear[Figure.GRIP.brute - 18]).basis.y.normalized(); if shaft.dot(h.basis.z) < 0.0: shaft = -shaft
		var tip: float = (h.origin + Basis(f._lay) * shaft * Figure.LONG.brute).y
		if tip < -.05 or tip > .35: wrong += " %d: its end is %.2f m up" % [n, tip]
		f.free()
	return wrong


func test_both_hands_stay_on_the_club() -> String:
	var f := Figure.new("brute"); var wrong := ""
	for n: String in ["e_smash", "e_sweep"]:
		f.play(n, 0.0, 1.0, 0.0, true); f._fresh = 1.0; var off := 0.0; var low := 9.0
		for k in int(f._info.clips[n][1]):
			f.time = k / Figure.FPS; var p := f.pose(); var shaft: Transform3D = p[Figure.GRIP.brute]; var y := shaft.basis.y.normalized()
			for e: int in [P.HAND_L, P.HAND_R]: var d := p[e].origin - shaft.origin; off = maxf(off, (d - y * d.dot(y)).length())
			low = minf(low, (shaft.origin + y * .93).y)
		if off > .03: wrong += " %s: a hand is %.2f m off it" % [n, off]
		if low < .05: wrong += " %s: its end goes to %.2f m" % [n, low]
	f.free(); return wrong
