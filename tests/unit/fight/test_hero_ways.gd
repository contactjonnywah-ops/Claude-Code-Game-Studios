extends RefCounted
## How the hero gets about, what he pulls out, and how he takes a man who knows of nothing. A test gives back what is wrong, or nothing.

const DT := 1.0 / 60
const L := preload("res://addons/living_bodies/living_body.gd")
const WIDE := 121         ## places of the grid to each side
const STEP := .5          ## metres between them

# Nothing is heard or seen here
class Still extends Effects:
	func sound(n: String, db := -6.0, pitch := 1.0) -> void: pass
	func blood(at: Vector3, along: Vector3, much: float) -> void: pass
	func leaf(at: Vector3, along: Vector3) -> void: pass
	func gush(from: Callable, seconds: float, force: float) -> void: pass
	func pool(x: float, z: float, size: float, seconds: float) -> void: pass
	func hold(still: float, slow := 0.0, by := .35) -> void: pass


var world: Valley
var fx: Effects
var hero: Hero


# A land of its own: how high it is and what is there at x, z
func _land(high := func(_x: float, _z: float) -> float: return 0.0, kind := func(_x: float, _z: float) -> int: return Valley.Kind.FREE, wall := func(_x: float, _z: float) -> float: return 9.0) -> void:
	world = Valley.new(0); world._n = WIDE; world._step = STEP; var h := PackedFloat32Array(); var w := PackedFloat32Array(); var k := PackedByteArray()
	for j in WIDE: for i in WIDE: var x := (i - (WIDE - 1) * .5) * STEP; var z := (j - (WIDE - 1) * .5) * STEP; h.append(high.call(x, z)); w.append(wall.call(x, z)); k.append(kind.call(x, z))
	world._height = h; world._wall = w; world._kind = k
	fx = Still.new(world); hero = Hero.new(); (Engine.get_main_loop() as SceneTree).root.add_child(hero); hero.ready_at(FightRules.new(), world, fx, Vector3(0, high.call(0.0, 0.0), 0), 0.0); hero.state = "ground"; hero.calm = true


func _done() -> void:
	hero.free(); fx.free(); world.grove.free(); world.free()


func _go(stick: Vector3, seconds: float, each := Callable()) -> void:
	for k in int(seconds / DT):
		hero.stick = stick; hero.tick(DT)
		if each.is_valid(): each.call()


# The lowest of each foot over the ground, metres
func _soles() -> Array[float]:
	var p := L.outline(hero.pose().slice(0, 18), hero.position); var o: Array[float] = []
	for e in 2: var toe := p[L.TOE_L + e]; var heel := p[L.ANK_L + e] + Vector3(0, -.11, 0); o.append(minf(toe.y - world.height(toe.x, toe.z), heel.y - world.height(heel.x, heel.z)))
	return o


func test_he_gains_speed_and_loses_it_by_and_by() -> String:
	var w: Array = FightRules.new().data.weight.calm; var v := Vector3.ZERO; var most := 0.0; var last := v; var bad := ""
	for k in 300:
		var wish := Vector3(0, 0, 5) if k < 100 else Vector3(5, 0, 0) if k < 160 else Vector3(-5, 0, 0) if k < 240 else Vector3.ZERO; var was := v
		v = Hero.gains(v, wish, atan2(v.x, v.z) if v.length() > .6 else atan2(wish.x, wish.z), w, DT); most = maxf(most, (v.length() - was.length()) / DT); last = was
		if v.length() > 1.0 and was.length() > 1.0 and was.angle_to(v) > w[3] * DT * 1.02: bad = "he changes his way by %.2f at once" % was.angle_to(v)
		if k == 99 and v.length() < 4.9: bad = "not at full speed: %.1f" % v.length()
		if k == 159 and v.x < 4.5: bad = "not round the corner: %s" % v
		if k == 239 and v.x > -4.5: bad = "not turned about: %s" % v
	if most > w[0] * 1.4: bad = "gains %.0f m/s in a second" % most
	return bad if bad or v == Vector3.ZERO else "he does not stop"


func test_his_feet_find_the_ground_on_a_slope() -> String:
	var bad := ""
	for rise: float in [.45, -.45]:
		_land(func(_x: float, z: float) -> float: return z * rise); var deep := [0.0]
		_go(Vector3(0, 0, 1), .8); _go(Vector3(0, 0, 1), 1.2, func() -> void: for s in _soles(): deep[0] = minf(deep[0], s))
		if deep[0] < -.09: bad = "%.2f m in the ground on a slope of %.2f" % [deep[0], rise]
		_done()
	return bad


func test_uphill_he_is_slower() -> String:
	_land(func(_x: float, z: float) -> float: return z * .6); _go(Vector3(0, 0, 1), 2.0); var up := hero._vel.length(); _done()
	_land(); _go(Vector3(0, 0, 1), 2.0); var flat := hero._vel.length(); _done()
	return "" if up < flat * .85 and up > flat * .5 else "%.2f uphill, %.2f m/s on the flat" % [up, flat]


func test_against_a_wall_he_does_not_run_on() -> String:
	_land(func(_x: float, _z: float) -> float: return 0.0, func(_x: float, z: float) -> int: return Valley.Kind.THING if z > 3.0 else Valley.Kind.FREE, func(_x: float, z: float) -> float: return 3.0 - z)
	_go(Vector3(0, 0, 1), 3.0); var c := hero.clip; _done()
	return "" if c in Hero.STANDS else "his legs go on: " + c


func test_turning_on_the_spot_he_steps_and_does_not_slide() -> String:
	_land(); hero.calm = false; _go(Vector3.ZERO, .5); var was: Array = [null, null]; var slid := [0.0]
	var look := func() -> void:
		var p := L.outline(hero.pose().slice(0, 18), hero.position)
		for e in 2:
			var at := p[L.ANK_L + e].lerp(p[L.TOE_L + e], .5)
			if was[e] != null and at.y < .12: slid[0] += Vector2(at.x - was[e].x, at.z - was[e].z).length()
			was[e] = at if at.y < .12 else null
	for k in 60: hero.yaw += 2.0 * DT; hero.stick = Vector3.ZERO; hero.tick(DT); look.call() # he turns towards somebody
	_done()
	return "" if slid[0] < .25 else "his feet slid %.2f m" % slid[0]


func test_who_brushes_past_a_rock_does_not_hang_on_it() -> String:
	var high := func(x: float, _z: float) -> float: return maxf(0.0, x - 1.0) * 4.0
	var kind := func(x: float, _z: float) -> int: return Valley.Kind.ROCK if x > .9 else Valley.Kind.FREE
	var wall := func(x: float, _z: float) -> float: return 1.2 - x
	_land(high, kind, wall); _go(Vector3(.5, 0, .86).normalized(), 2.0); var past := hero.state; _done()
	_land(high, kind, wall); _go(Vector3(1, 0, 0), 2.0); var at_it := hero.state; _done()
	return "" if past == "ground" and at_it == "climb" else "past it: %s, right at it: %s" % [past, at_it]


func test_without_a_sword_he_neither_cuts_nor_blocks() -> String:
	_land(); hero.bare = true; hero.cut(); hero.heavy(); var a := hero.state; hero.block(true); _go(Vector3.ZERO, .3); var g := hero.guard; hero.block(false); hero.bare = false; hero.cut(); var b := hero.state; _done()
	return "" if a == "ground" and g < 0.0 and b == "attack" else "without: %s, guard %.2f; with: %s" % [a, g, b]


func test_he_pulls_the_sword_out() -> String:
	var bad := ""
	for way: Vector3 in [Vector3.DOWN, Vector3(.6, -.15, .8)]:
		_land(); hero.bare = true; var got := []; var at := Vector3(.5, 1.05 if way == Vector3.DOWN else 1.45, 1.8); var off := [0.0]
		hero.took.connect(func(w: String) -> void: got.append([w, hero.t]))
		if not hero.take("sword", at, way): bad = "does not begin"
		if hero.take("sword", at, way): bad = "begins twice"
		_go(Vector3(1, 0, 0), 6.0, func() -> void:
			if hero.state == "take" and hero._act and got.is_empty() and hero.t > hero._wants.tells.grip: off[0] = maxf(off[0], hero.pose()[57].origin.distance_to(at)))
		if got.size() != 1 or got[0][0] != "sword": bad = "took: %s" % [got]
		elif off[0] > .05: bad = "the hilt is %.2f m from where it sticks" % off[0]
		elif hero.bare or hero.state != "ground": bad = "afterwards: %s, bare %s" % [hero.state, hero.bare]
		_done()
	return bad


func test_struck_while_he_pulls_he_has_not_got_it() -> String:
	_land(); hero.bare = true; var got := []; hero.took.connect(func(w: String) -> void: got.append(w))
	hero.take("sword", Vector3(0, 1.0, .5)); _go(Vector3.ZERO, .9); hero.hurt(1.0, Vector3.BACK); _go(Vector3.ZERO, 3.0); var bare := hero.bare; var s := hero.state; var again := hero.take("sword", Vector3(0, 1.0, .5)); _done()
	return "" if got.is_empty() and bare and s == "ground" and again else "took %s, bare %s, %s, again %s" % [got, bare, s, again]


# A man `ahead` metres before the hero, who looks towards `yaw`
func _man(ahead: float, yaw: float, away := true) -> Ronin:
	var f := Ronin.new(); (Engine.get_main_loop() as SceneTree).root.add_child(f); f.ready_at(hero.rules, world, fx, hero, Vector3(0, 0, ahead), 0); f.state = "wait"; f.away = away; f.yaw = yaw; f._face = yaw; f.near = 6.0; hero.foes.append(f); return f


func test_he_takes_a_man_who_knows_of_nothing_from_behind() -> String:
	var bad := ""
	for how: String in ["cut", "heavy"]:
		for away: bool in [true, false]:
			_land(); var f := _man(1.9, 0.0, away); var other := _man(6.0, 0.0, true); other.position.x = 1.5; var began := []; hero.stole.connect(func(q: Ronin) -> void: began.append(q))
			hero.sneak()
			for k in 20: hero.tick(DT); f.tick(DT); other.tick(DT)
			if f.state != "wait": bad = "he noticed him bent down behind him (away %s)" % away
			hero.call(how)
			if hero.state != "exec": bad = "%s: %s" % [how, hero.state]
			for k in 300: hero.tick(DT); f.tick(DT); other.tick(DT)
			if f.alive() or began != [f]: bad = "%s: he lives: %s, %s" % [how, f.alive(), began]
			if other.state != "wait": bad = "the other one noticed it"
			if hero.state != "ground" or not hero.low: bad = "afterwards %s, bent down %s" % [hero.state, hero.low]
			f.free(); other.free(); _done()
	return bad


func test_not_from_in_front_and_not_one_who_has_noticed() -> String:
	_land(); var f := _man(1.9, PI); var front := hero.prey(); f.yaw = 0.0; f._face = 0.0; var behind := hero.prey(); f.state = "stalk"; var awake := hero.prey(); f.state = "wait"; hero.bare = true; var bare := hero.prey(); f.free(); _done()
	return "" if front == null and behind == f and awake == null and bare == null else "in front %s, behind %s, awake %s, without a sword %s" % [front, behind, awake, bare]


func test_struck_in_the_middle_of_it_nobody_is_left_held() -> String:
	_land(); var f := _man(1.9, 0.0); hero.sneak(); hero.cut()
	for k in 45: hero.tick(DT); f.tick(DT)
	hero.hurt(1.0, Vector3.BACK)
	for k in 90: hero.tick(DT); f.tick(DT)
	var s := "" if hero.theft == null and not f.held and not f.alive() and hero.state == "ground" else "held %s, alive %s, %s" % [f.held, f.alive(), hero.state]; f.free(); _done(); return s


func test_who_wakes_as_the_button_goes_down_is_taken_all_the_same() -> String:
	var got := []
	for late: int in [6, 40]:
		_land(); var f := _man(1.9, 0.0); hero.sneak(); hero.tick(DT); f.wake(false)
		for k in late: hero.tick(DT)
		hero.cut(); got.append(hero.state); f.free(); _done()
	return "" if got == ["exec", "attack"] else "a tenth of a second after he woke, and two thirds: %s" % [got]


# How he lies or stands now: his own body, once he has one
func _now(f: Figure) -> Array[Transform3D]: return f.pose() if f.body == null else f.body.parts


# The quiet kill as it is made, for a man who stands and one who sits
func _clips() -> Array[Dictionary]:
	var o: Array[Dictionary] = []
	for sits: bool in [false, true]:
		var f := _man(1.9, 0.0); f.sits = sits; f.waits(0.0); o.append(QuietKill.of(f)); f.free()
	return o


func test_the_quiet_kill_is_one_made_movement_and_always_the_same() -> String:
	_land(); var a := _clips(); QuietKill._made.clear(); var b := _clips(); var bad := ""; _done()
	for k in 2:
		if a[k].sits != (k == 1): bad = "sits: %s" % a[k].sits
		if a[k].his.size() != int(a[k].tells.kill * QuietKill.RATE) + 1 or a[k].hers.size() < int(a[k].tells.end * QuietKill.RATE): bad = "%d and %d pictures" % [a[k].his.size(), a[k].hers.size()]
		for q in a[k].hers.size(): if a[k].hers[q] != b[k].hers[q]: bad = "made twice, picture %d is another" % q
	return bad


func test_in_the_quiet_kill_nobody_slides_and_nobody_goes_through_the_other() -> String:
	_land(); var bad := ""; var clips := _clips(); _done(); const P := LivingBody.Part
	for c: Dictionary in clips:
		for who in 2:
			var list: Array = c.his if who == 0 else c.hers
			for k in range(1, list.size()):
				for e in 2:
					var now: Vector3 = list[k][P.FOOT_L + e].origin; var was: Vector3 = list[k - 1][P.FOOT_L + e].origin; var flat := Vector2(now.x - was.x, now.z - was.z).length()
					if flat > .006 and now.y < .113 and was.y < .113: bad = "foot %d of %d slides %.3f at %.2f" % [e, who, flat, k / QuietKill.RATE]
		for k in c.his.size():
			var he: Array[Transform3D] = c.his[k]; var me: Array[Transform3D] = c.hers[k]; var t: float = k / QuietKill.RATE
			var trunk := [he[P.PELVIS].origin, he[P.CHEST] * Vector3(0, .42, 0)]; var mine := [me[P.PELVIS].origin, me[P.CHEST] * Vector3(0, .42, 0)]
			var q := Geometry3D.get_closest_points_between_segments(trunk[0], trunk[1], mine[0], mine[1]); var apart := q[0].distance_to(q[1])
			if apart < .30: bad = "trunks %.2f apart at %.2f" % [apart, t]
			var heads: float = he[P.HEAD].origin.distance_to(me[P.HEAD].origin)
			if heads < .32: bad = "heads %.2f apart at %.2f" % [heads, t]
			var mouth: Vector3 = he[P.HEAD] * Vector3(0, -.07, .12); var hand: float = me[P.HAND_L].origin.distance_to(mouth)
			if t > c.tells.grab + .05 and t < c.tells.pull and hand > .17: bad = "his hand is %.2f from the mouth at %.2f" % [hand, t]
	return bad


func test_the_quiet_kill_begins_and_ends_without_a_jump() -> String:
	var bad := ""
	for sits: bool in [false, true]:
		for rise: float in [0.0, .18, -.18]:
			_land(func(_x: float, z: float) -> float: return z * rise); var hips := 9.0; var f := _man(1.9, 0.0); f.position.y = 1.9 * rise; f.sits = sits; f.waits(0.0); hero.sneak()
			for k in 20: hero.tick(DT); f.tick(DT)
			var me := _now(hero); var he := _now(f); hero.cut(); var fell := -1
			for k in 260:
				hero.tick(DT); f.tick(DT); var mine := _now(hero); var his := _now(f)
				for q in LivingBody.Part.CLOTH:
					if mine[q].origin.distance_to(me[q].origin) > .30: bad = "the hero's part %d jumps %.2f at %d" % [q, mine[q].origin.distance_to(me[q].origin), k]
					if his[q].origin.distance_to(he[q].origin) > (.12 if f.alive() or fell < 0 else .20): bad = "his part %d jumps %.2f at %d (fell %d, sits %s, rise %.2f)" % [q, his[q].origin.distance_to(he[q].origin), k, fell, sits, rise]
				if not f.alive():
					# his weight has him: he goes down and is not thrown up
					var up: float = his[0].origin.y - world.height(his[0].origin.x, his[0].origin.z); hips = minf(hips, up)
					if up > hips + .22: bad = "his hips go up by %.2f (sits %s, rise %.2f)" % [up - hips, sits, rise]
					if fell < 0: fell = k
				me = mine; he = his
			if f.body == null or f.body.points[L.HEAD].y - world.height(f.body.points[L.HEAD].x, f.body.points[L.HEAD].z) > .55: bad = "he does not lie on the ground (sits %s, rise %.2f)" % [sits, rise]
			f.free(); _done()
	return bad
