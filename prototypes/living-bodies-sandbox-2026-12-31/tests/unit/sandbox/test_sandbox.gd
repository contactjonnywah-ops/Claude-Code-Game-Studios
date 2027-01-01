extends RefCounted
## What the people in the sandbox promise: the new skills, and that they leave each other alone or do not. A test gives back what is wrong, or nothing.

const DT := 1.0 / 60
const PLAIN := [1.0, 1.0, 1.0, 1.0]


func _one(yard: Yard, at: Vector3, seed_ := 1, build := PLAIN) -> YardMan: var m := YardMan.new(yard, at, build, "A", LivingMover.known(), seed_); m.others = [m]; return m


## Until `stop` or `secs` are over; gives back whether it came to that
func _run(yard: Yard, men: Array[YardMan], secs: float, stop: Callable) -> bool:
	for q in int(secs / DT):
		var bodies := []
		for m in men: m.others = men; m.tick(DT); bodies.append(m.man)
		yard.tick(DT, bodies)
		if stop.call(): return true
	return false


## He gets the order from there and has to end up near `end` on his feet
func _does(what: String, from: Vector3, orders: Array, end: Vector3, secs: float, falls := 0) -> String:
	var bad := ""
	for s: int in [1, 2]:
		var yard := Yard.new(); var m := _one(yard, from, s); var idle := [0.0]
		for o: Dictionary in orders: m.order(o.duplicate(), true)
		_run(yard, [m], secs, func() -> bool: idle[0] = idle[0] + DT if m.orders.is_empty() else 0.0; return idle[0] > 1.0)
		if m.orders: bad += "%s, seed %d: not done after %d s, is at %.1v; " % [what, s, secs, m.man.at]
		elif m.man.at.distance_to(end) > 1.3: bad += "%s, seed %d: is at %.1v, not %.1v; " % [what, s, m.man.at, end]
		if m.man.log_.falls > falls: bad += "%s, seed %d: falls %d times; " % [what, s, m.man.log_.falls]
	return bad


func test_goes_up_the_ladder_and_down_again() -> String:
	return _does("up", Vector3(9.5, 0, -13), [{ do = "go", at = Vector3(15, 3, -13.8) }], Vector3(15, 3, -13.8), 25) + _does("up and down", Vector3(9.5, 0, -13), [{ do = "go", at = Vector3(15, 3, -13.8) }, { do = "go", at = Vector3(9, 0, -13) }], Vector3(9, 0, -13), 45)


func test_climbs_the_rock_wall() -> String: return _does("rock", Vector3(15, 0, -9.5), [{ do = "climb", climb = 1 }], Vector3(13.3, 3, -11.9), 30)


func test_climbs_over_a_low_wall() -> String: return _does("low wall", Vector3(7.6, 0, -13), [{ do = "climb", climb = 2 }, { do = "go", at = Vector3(7.6, 0, -17) }], Vector3(7.6, 0, -17), 25)


func test_crosses_the_beam() -> String:
	var yard := Yard.new(); var a: Vector3 = yard.beams[0][0]; var b: Vector3 = yard.beams[0][1]; return _does("beam", a - Vector3(1, 0, 0), [{ do = "cross", beam = 0 }], b, 25) + _does("beam back", b + Vector3(1, 0, .8), [{ do = "cross", beam = 0 }], a, 25)


func test_does_not_circle_a_point_close_by() -> String:
	var bad := ""
	for way: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-.8, 0, .2)]: bad += _does("a step to %.1v" % way, Vector3(0, 0, 3), [{ do = "go", at = Vector3(0, 0, 3) + way }], Vector3(0, 0, 3) + way, 5)
	return bad


func test_swims_in_the_pool() -> String:
	var yard := Yard.new(); var m := _one(yard, Vector3(11, 0, -2.5)); m.order({ do = "swim" }); var swam := [0.0]; _run(yard, [m], 25, func() -> bool: swam[0] += DT if m.thought() == "swims" else 0.0; return swam[0] > 3.0); return "" if swam[0] > 3.0 else "swims %.1f s" % swam[0]


func test_rides_the_platforms() -> String:
	for late in [0, 130, 320, 560]:
		var yard := Yard.new(); var m := _one(yard, Vector3(-9, 0, 13.5)); for q in late: yard.tick(DT, [])
		m.order({ do = "course" }); m._step = m._named("waits for the platform"); var wet := [false]
		var there := _run(yard, [m], 45, func() -> bool: wet[0] = wet[0] or m.hips().y < .1; return m.man.at.x > .0)
		if not there or wet[0]: return "%d ticks later: is at %.1v, fell in: %s" % [late, m.man.at, wet[0]]
	return ""


func test_comes_through_the_whole_course() -> String:
	var yard := Yard.new(); var m := _one(yard, Vector3(-21.5, 0, 13.5)); m.order({ do = "course" }); return "" if _run(yard, [m], 170, func() -> bool: return m.orders.is_empty()) and m.man.at.x > 19.0 else "is at %.1v: %s" % [m.man.at, m.thought()]


func _pair(sword: bool, seed_: int) -> Array[YardMan]:
	var yard := Yard.new(); var men: Array[YardMan] = [_one(yard, Vector3(0, 0, 3), seed_), _one(yard, Vector3(2.6, 0, 3), seed_ + 10)]
	for m in men: m.others = men; m.fight.sword = sword
	men[0].attack(men[1]); men[1].attack(men[0]); return men


func test_fighters_hit_each_other_and_one_is_beaten() -> String:
	var bad := ""
	for sword: bool in [false, true]:
		var over := 0; var landed := 0
		for s: int in [1, 2, 3]:
			var men := _pair(sword, s); over += int(_run(men[0].yard, men, 60 if not sword else 40, func() -> bool: return men[0].fight.out > 0.0 or men[1].fight.out > 0.0)); landed += men[0].fight.log_.landed + men[1].fight.log_.landed
		if landed < 9 or over < 2: bad += "%s: %d blows, %d of 3 fights over; " % ["swords" if sword else "fists", landed, over]
	return bad


func test_nobody_walks_through_anybody() -> String:
	var least := 9.0
	for s: int in [1, 2]:
		var men := _pair(false, s); var near := [9.0]; men[0].foe = null; men[1].foe = null; men[0].order({ do = "go", at = Vector3(5, 0, 3), run = true }); men[1].order({ do = "go", at = Vector3(-3, 0, 3), run = true })
		_run(men[0].yard, men, 6, func() -> bool:
			if men[0].man.state == LivingMover.State.ON and men[1].man.state == LivingMover.State.ON: near[0] = minf(near[0], Vector2(men[0].man.at.x - men[1].man.at.x, men[0].man.at.z - men[1].man.at.z).length())
			return false)
		least = minf(least, near[0])
	return "" if least > .33 else "they are only %.2f m apart" % least


func test_put_right_is_whole_again() -> String:
	var yard := Yard.new(); var m := _one(yard, Vector3(0, 0, 3)); m.tick(DT); m.limbs.lose(m.man, "leg_l", LimbSense.MIDDLE, Vector3.RIGHT); _run(yard, [m], 3, func() -> bool: return false); var o := m.restored(); o.others = [o]; _run(yard, [o], 2, func() -> bool: return false)
	return "" if o.limbs.lost == [0, 0, 0, 0] and o.man.state == LivingMover.State.ON and o.man.log_.falls == 0 else "lost %s, falls %d" % [o.limbs.lost, o.man.log_.falls]


## Nothing of him jerks from the last hold until he stands: metres a second, each second. It was 500 to 900
func test_comes_over_the_top_without_a_jerk() -> String:
	var bad := ""
	for job: Array in [[Vector3(7.6, 0, -13.6), 2, 20.0], [Vector3(15, 0, -9.5), 1, 30.0], [Vector3(10, 0, -13.5), 0, 30.0]]:
		var yard := Yard.new(); var m := _one(yard, job[0]); m.order({ do = "climb", climb = job[1] }); var was := PackedVector3Array(); var v := PackedVector3Array(); var worst := [0.0, 0, ""]; var over := [0.0]
		_run(yard, [m], job[2], func() -> bool:
			var p := m.man.body.points; var fast := PackedVector3Array()
			if was: for q in p.size(): fast.append((p[q] - was[q]) / DT)
			if m.climb.doing == ClimbSense.Do.OVER or over[0] > 0.0: over[0] += DT
			if v and over[0] > 0.0: for q in p.size(): if fast[q].distance_to(v[q]) / DT > worst[0]: worst[0] = fast[q].distance_to(v[q]) / DT; worst[1] = q; worst[2] = m.thought()
			was = p.duplicate(); v = fast; return over[0] > 3.0)
		if worst[0] > 160.0 or over[0] < 3.0 or m.man.at.y < 1.0: bad += "climb %d: point %d jerks %.0f as he %s, is at %.1v; " % [job[1], worst[1], worst[0], worst[2], m.man.at]
	return bad


## Half a turn: quick when he is well, slow when he is hurt
func test_turns_like_somebody_young_unless_hurt() -> String:
	var bad := ""
	for job: Array in [[0.0, 0.0, 0.0, 1.1], [1.3, 0.0, 0.0, 1.2], [3.0, 0.0, 0.0, 1.4], [1.3, 1.0, 1.6, 9.0]]:
		var yard := Yard.new(); var m := _one(yard, Vector3(0, 0, 3)); m.man.yaw = 0.0; m.man._settle(); m.man.wounds[4] = job[1]; m.steer = Vector3(0, 0, maxf(job[0], .01)); _run(yard, [m], 2, func() -> bool: return false)
		var from: float = m.man.yaw; var t := [0.0]; m.steer = Vector3(0, 0, -maxf(job[0], .21)); _run(yard, [m], 9, func() -> bool: t[0] += DT; return absf(angle_difference(m.man.yaw, from + PI)) < .15)
		if t[0] < job[2] or t[0] > job[3] or m.man.log_.falls: bad += "at %.1f m/s, hurt %.1f: %.2f s, falls %d; " % [job[0], job[1], t[0], m.man.log_.falls]
	return bad


## Told to go somewhere he is soon at speed, keeps it, and stops there: also when the pictures come unevenly
func test_goes_where_he_is_sent_without_surging() -> String:
	var bad := ""
	for job: Array in [[Vector3(4, 0, 3), false, DT], [Vector3(-4, 0, 3), true, DT], [Vector3(4, 0, 3), true, 1.0 / 25], [Vector3(-4, 0, 3), false, 1.0 / 18]]:
		var m := _one(Yard.new(), Vector3(0, 0, 3)); m.man.yaw = 0.0; m.man._settle(); m.order({ do = "go", at = job[0], run = job[1] }); var top := 3.1 if job[1] else 1.3
		var soon := -1.0; var surge := 0.0; var was := 0.0; var t := 0.0; var over := 0.0; var steps := 0
		while t < 7.0:
			m.tick(job[2]); t += job[2]; var v := m.man.go.length(); over = maxf(over, absf(m.man.at.x) - 4.0)
			if soon < 0.0 and v > top * .8: soon = t
			if soon >= 0.0 and v > was and absf(m.man.at.x) < 3.0 and t > soon + .5: surge += v - was
			was = v; if t < 5.0: steps = m.man.log_.steps
		if soon < 0.0 or soon > 1.1 or surge > .35 or over > .3 or m.man.at.distance_to(job[0]) > .3 or m.man.log_.steps != steps or m.man.log_.falls: bad += "%s: at speed after %.2f s, surges %.2f m/s, %.2f m too far, ends %.2f m off, steps %d then %d; " % [job, soon, surge, over, m.man.at.distance_to(job[0]), steps, m.man.log_.steps]
	return bad


## Past somebody or right up to them: no lunges, no walking round and round them
func test_goes_upright_near_somebody_and_stops_before_them() -> String:
	var bad := ""
	for job: Array in [[Vector3(1.5, 0, 3), false], [Vector3(1.5, 0, 3), true], [Vector3(4, 0, 3.6), false], [Vector3(4, 0, 3.6), true]]:
		var yard := Yard.new(); var m := _one(yard, Vector3(-1.5, 0, 3)); var o := _one(yard, Vector3(1.5, 0, 3), 2); var both: Array[YardMan] = [m, o]; m.others = both; o.others = both; m.man.yaw = PI / 2; m.man._settle()
		for q in 60: m.tick(DT); o.tick(DT)
		var tall := m.hips().y; var low := 9.0; var slow := 9.0; var late := 0; m.order({ do = "go", at = job[0], run = job[1] })
		for q in 520:
			m.tick(DT); o.tick(DT); low = minf(low, m.hips().y); if absf(m.man.at.x - 1.0) < 1.0 and job[0].x > 3.0: slow = minf(slow, m.man.go.length())
			if q == 400: late = m.man.log_.steps
		if tall - low > .09 or m.man.log_.steps > late + 1 or job[1] and slow < 2.3 or m.man.log_.falls or m.man.at.distance_to(o.man.at) < .6: bad += "%s: hips %.2f lower, slowest %.1f, %d steps when he should stand, %.2f m apart; " % [job, tall - low, slow, m.man.log_.steps - late, m.man.at.distance_to(o.man.at)]
	return bad


## More than 1.5 cm for a moment is what one sees
func test_legs_stay_clear_of_each_other_when_he_turns() -> String:
	var bad := ""; var tool: GDScript = load("res://tests/tools/legs_try.gd")
	for job: Array in [[90, false, 1.5], [-135, false, 1.63], [178, false, 1.76], [-90, true, 1.3], [135, true, 1.43]]:
		var g: Array = tool.call("turn_gap", job[0], job[1], job[2])
		if g[0] < (-.015 if job[1] else -.003) or g[4]: bad += "%s: %.1f cm %s, falls %d; " % [job, g[0] * 100, g[1], g[4]]
	return bad


func test_does_not_fall_over_when_he_turns_at_a_run() -> String:
	var bad := ""
	for by: float in [1.0, -1.6, 2.2, -3.1]:
		for more in 3:
			var yard := Yard.new(); var m := _one(yard, Vector3(0, 0, 3)); m.man.yaw = 0.0; m.man._settle(); m.steer = Vector3(0, 0, 3.0); _run(yard, [m], 1.6 + more * .15, func() -> bool: return false)
			m.steer = Vector3(sin(by), 0, cos(by)) * 3.0; _run(yard, [m], 2, func() -> bool: return false)
			if m.man.log_.falls: bad += "%.1f radians after %.2f s: falls; " % [by, 1.6 + more * .15]
	return bad


## How he walks, in the numbers gait books use
func test_walks_like_a_person() -> String:
	var bad := ""
	for who in [1, 2, 3]:
		var m := _one(Yard.new(), Vector3(-9, 0, 3), who); m.man.yaw = PI / 2; m.man._settle(); m.steer = Vector3(1.3, 0, 0); var hip := [9.0, -9.0]; var thigh := [9.0, -9.0]; var knee := [9.0, -9.0]; var steps := 0
		for q in 420:
			m.tick(DT)
			if q < 120: continue
			if q == 120: steps = m.man.log_.steps
			var p := m.man.body.points; var y := m.hips().y; var up: Vector3 = p[LivingBody.KNE_L] - p[LivingBody.HIP_L]; var low: Vector3 = p[LivingBody.ANK_L] - p[LivingBody.KNE_L]
			for o: Array in [[hip, y], [thigh, rad_to_deg(atan2(up.x, -up.y))], [knee, rad_to_deg(up.angle_to(low))]]: o[0][0] = minf(o[0][0], o[1]); o[0][1] = maxf(o[0][1], o[1])
		var a_minute: float = (m.man.log_.steps - steps) * 12.0; var rise: float = (hip[1] - hip[0]) * 100
		if rise < 2.0 or rise > 6.0 or thigh[0] > -7.0 or knee[1] < 50.0 or a_minute < 95 or a_minute > 130 or m.man.log_.falls: bad += "%d: hips %.1f cm, thigh from %.0f, knee to %.0f, %d steps a minute; " % [who, rise, thigh[0], knee[1], a_minute]
	return bad


## Two people have two ways of walking, and the same person always the same
func test_everybody_walks_in_their_own_way() -> String:
	var yard := Yard.new(); var a := _one(yard, Vector3.ZERO, 1).man.style; return "" if a == _one(yard, Vector3.ZERO, 1).man.style and a != _one(yard, Vector3.ZERO, 2).man.style else "all alike"


func test_starts_within_a_second() -> String:
	var m := _one(Yard.new(), Vector3(-9, 0, 3)); m.man.yaw = PI / 2; m.man._settle(); m.steer = Vector3(1.3, 0, 0); var t := 0.0
	while m.man.go.length() < 1.0 and t < 3.0: m.tick(DT); t += DT
	return "" if t < 1.1 else "%.2f s until he walks" % t


## Over the hurdles the foot goes as high as it has to, and not a metre more
func test_lifts_his_feet_over_hurdles_no_higher_than_needed() -> String:
	var yard := Yard.new(); var m := _one(yard, Vector3(-17, 0, 13.5)); m.order({ do = "course" }); m._step = m._named("hurdles"); var high := [0.0]
	_run(yard, [m], 7, func() -> bool:
		if m.man.state == LivingMover.State.ON and m.man.posture == LivingMover.Posture.UPRIGHT: high[0] = maxf(high[0], maxf(m.man._air[0], m.man._air[1]))
		return false)
	return "" if high[0] > .2 and high[0] < .95 else "%.2f m" % high[0]


## Thrown about, he puts his feet beside each other, not into each other
func test_legs_stay_clear_of_each_other_when_he_is_shoved() -> String:
	var bad := ""
	for a in 4:
		var yard := Yard.new(); var m := _one(yard, Vector3(0, 0, 3)); m.man._settle(); m.steer = Vector3(0, 0, 1.3 * (a % 2)); var least := [9.0]; var n := [0]
		_run(yard, [m], 6, func() -> bool:
			n[0] += 1
			if n[0] % 130 == 100: m.man.push(m.man.body.points[2], Vector3(sin(a * 1.6), 0, cos(a * 1.6)) * 2.8)
			if n[0] > 5 and m.man.state == LivingMover.State.ON: least[0] = minf(least[0], LegsTry.gap(LivingBody.outline(m.man.parts, Vector3.ZERO))[0])
			return false)
		if least[0] < -.01 or m.man.log_.falls: bad += "from %d: %.1f cm, falls %d; " % [a, least[0] * 100, m.man.log_.falls]
	return bad


## Up and down the steps in his own stride, without a jerk
func test_takes_steps_in_his_stride() -> String:
	var yard := Yard.new(); var m := _one(yard, Vector3(-12, 0, -14.7)); m.man.yaw = PI / 2; m.man._settle(); m.order({ do = "go", at = Vector3(-1.5, 0, -14.7) }); var own := [0, 0]; var worst := [0.0, m.hips().y, 0.0]; var high := [0.0]
	var there := _run(yard, [m], 20, func() -> bool:
		own[1] += 1; own[0] += int(m.man._glides); var v: float = (m.hips().y - worst[1]) / DT; if own[1] > 30: worst[0] = maxf(worst[0], absf(v - worst[2]) / DT)
		worst[1] = m.hips().y; worst[2] = v; high[0] = maxf(high[0], m.man.at.y); return m.orders.is_empty())
	return "" if there and high[0] > .9 and own[0] > own[1] * .9 and worst[0] < 130.0 and m.man.log_.trips == 0 else "there %s, %.2f m up, own stride %d of %d, %.0f m/s2, trips %d" % [there, high[0], own[0], own[1], worst[0], m.man.log_.trips]


## Knocked onto his back or his face he is up again in one go: soon, without a jerk, without standing still on the way
func test_gets_up_in_one_go() -> String:
	for way in [1.0, -1.0]:
		var yard := Yard.new(); var m := _one(yard, Vector3(0, 0, 3)); _run(yard, [m], .3, func() -> bool: return false); m.man._fall("test"); m.man.push(m.man.body.points[2], Vector3(0, 0, 4 * way))
		var began := [-1.0, 0.0, m.hips(), Vector3.ZERO, 0.0]; var up := _run(yard, [m], 9, func() -> bool:
			var v: Vector3 = (m.hips() - began[2]) / DT; began[2] = m.hips()
			if m.man.state == LivingMover.State.RISE: began[0] = maxf(began[0], 0.0) + DT; began[1] = maxf(began[1], (v - began[3]).length() / DT if began[0] > .05 else 0.0)
			began[3] = v; return began[0] > 0.0 and m.man.state == LivingMover.State.ON)
		if not up or began[0] > 3.6 or began[1] > 70.0 or m.man.log_.falls > 1: return "%s: up %s after %.1f s, jolt %.0f m/s2, falls %d" % ["belly" if way > 0.0 else "back", up, began[0], began[1], m.man.log_.falls]
	return ""


## Jumps from standing, walking and running: bends first, both feet clear of the ground, and stays on his feet
func test_jumps_standing_walking_and_running() -> String:
	for how in 3:
		var yard := Yard.new(); var m := _one(yard, Vector3(-9, 0, 3)); if how: m.order({ do = "go", at = Vector3(9, 0, 3), run = how == 2 })
		_run(yard, [m], 1.8, func() -> bool: return false); m.man.jump(.35); var low := [9.0, 0.0, 0.0]
		_run(yard, [m], 2.0, func() -> bool: low[0] = minf(low[0], m.hips().y); low[1] = maxf(low[1], m.hips().y); low[2] = maxf(low[2], minf(m.man.body.points[LivingBody.TOE_L].y, m.man.body.points[LivingBody.TOE_R].y)); return false)
		if low[0] > .88 or low[1] < 1.02 or low[2] < .12 or m.man.log_.falls: return "way %d: hips %.2f to %.2f m, feet %.2f m up, falls %d" % [how, low[0], low[1], low[2], m.man.log_.falls]
	return ""


## At a walk he comes round a corner head first, without swinging past it
func test_turns_a_corner_head_first() -> String:
	var yard := Yard.new(); var m := _one(yard, Vector3(0, 0, -4)); m.order({ do = "go", at = Vector3(0, 0, 9) }); _run(yard, [m], 2.5, func() -> bool: return false); m.order({ do = "go", at = m.man.at + Vector3(8, 0, 0) }); var far := [0.0, 0.0, 0.0]
	_run(yard, [m], 2.5, func() -> bool:
		far[2] += DT; var p := m.man.body.points; var h := p[LivingBody.HIP_L] - p[LivingBody.HIP_R]; var hips := atan2(-h.z, h.x); far[0] = maxf(far[0], hips); far[1] = maxf(far[1], m.man.yaw + m.man._ahead * .8 - hips); return false)
	return "" if far[0] < deg_to_rad(120) and far[0] > deg_to_rad(85) and far[1] > deg_to_rad(18) else "hips as far as %.0f, head ahead by %.0f degrees" % [rad_to_deg(far[0]), rad_to_deg(far[1])]


## Two who box keep an arm's length, do not walk into each other, and some blows end on a guard
func test_fights_at_arms_length() -> String:
	var least := [9.0]; var struck := 0; var blocked := 0
	for s in 3:
		var yard := Yard.new(); var a := _one(yard, Vector3(0, 0, -4), s * 2 + 1); var b := _one(yard, Vector3(2.6, 0, -4), s * 2 + 2); a.others = [a, b]; b.others = a.others; a.attack(b); b.attack(a)
		_run(yard, [a, b], 12.0, func() -> bool:
			if a.man.state == LivingMover.State.ON and b.man.state == LivingMover.State.ON: least[0] = minf(least[0], Vector2(a.man.at.x - b.man.at.x, a.man.at.z - b.man.at.z).length())
			return false)
		for m: YardMan in [a, b]: struck += m.fight.log_.struck; blocked += m.fight.log_.blocked
	return "" if least[0] > .5 and struck > 15 and blocked > 0 else "as close as %.2f m, %d blows, %d blocked" % [least[0], struck, blocked]


## Out of a ditch as deep as his knee, at a slow walk: up, not down on his face
func test_steps_up_as_high_as_his_knee() -> String:
	var bad := ""
	for high: float in [.38, -.38]:
		var yard := Yard.new(); yard._flat(Rect2(2, -8, 5, 8), high); var m := _one(yard, Vector3(0, 0, -4)); m.man.yaw = PI * .5; m.man._settle(); m.steer = Vector3(.6, 0, 0)
		if not _run(yard, [m], 9.0, func() -> bool: return m.man.at.x > 3.5) or m.man.log_.falls: bad += "%.2f m: got to %.1f, fell %d; " % [high, m.man.at.x, m.man.log_.falls]
	return bad


## Who fell into the pit gets up down there and goes on. He once fell over its edge again and again
func test_gets_up_in_the_pit() -> String:
	var yard := Yard.new(); var m := _one(yard, Vector3(-3, 0, 14.4)); m.order({ do = "course" }); m._step = m._named("rides"); m.man._fall("test")
	return "" if _run(yard, [m], 40.0, func() -> bool: return m.man.at.x > .2) and m.man.log_.falls < 5 else "is at %.1v after %d falls" % [m.man.at, m.man.log_.falls]


## Somebody stands right in his way: one bend round them, no dithering from side to side
func test_runs_round_who_stands_in_his_way() -> String:
	var bad := ""
	for run: bool in [false, true]:
		var yard := Yard.new(); var m := _one(yard, Vector3(-4, 0, 3)); var o := _one(yard, Vector3(0, 0, 3), 2); m.others = [m, o]; o.others = m.others; m.order({ do = "go", at = Vector3(4, 0, 3), run = run }); var slow := [9.0, 9.0]
		var there := _run(yard, [m, o], 9.0, func() -> bool:
			if absf(m.man.at.x) < 2.0: slow[0] = minf(slow[0], m.man.go.length())
			slow[1] = minf(slow[1], m.man.at.distance_to(o.man.at)); return m.man.at.x > 2.0)
		if not there or slow[0] < (1.3 if run else .8) or slow[1] < .5: bad += "run %s: slowest %.2f m/s, nearest %.2f m; " % [run, slow[0], slow[1]]
	return bad


## Off a ledge at a walk and at a run he drops, bends his knees and goes on
func test_drops_off_a_ledge_onto_his_feet() -> String:
	var bad := ""
	for fast: float in [.5, 1.3, 3.0]:
		for high: float in [1.0, 1.55]:
			var yard := Yard.new(); yard._flat(Rect2(-6, -8, 7, 8), high); var m := _one(yard, Vector3(-1.5, high, -4)); m.man.yaw = PI * .5; m.man._settle(); var low := [9.0, false]
			_run(yard, [m], 13.0, func() -> bool:
				m.steer = Vector3(fast, 0, 0); if m.man.state == LivingMover.State.AIR: low[1] = true
				if low[1]: low[0] = minf(low[0], m.hips().y)
				return m.man.at.x > 4.0)
			if m.man.log_.falls or not low[1] or low[0] > .8 or m.man.at.x < 3.5: bad += "%.2f m at %.1f m/s: falls %d, flew %s, lowest %.2f, at %.1f; " % [high, fast, m.man.log_.falls, low[1], low[0], m.man.at.x]
	return bad


## A swinging ball is not run into: he waits for it, from either side and lengthways
func test_minds_the_pendulums() -> String:
	var bad := ""
	for w: Array in [[Vector3(-.3, 0, 13.5), Vector3(7.6, 0, 13.5)], [Vector3(2.7, 0, 9.5), Vector3(5.2, 0, 17)]]:
		for s in 3:
			var yard := Yard.new(); yard.clock = s * 1.1; var m := _one(yard, w[0], s + 1); m.order({ do = "go", at = w[1], run = s % 2 == 0 })
			if not _run(yard, [m], 25.0, func() -> bool: return m.orders.is_empty()) or m.man.log_.falls: bad += "%s at %.1f s: falls %d, at %.1v; " % [w[0], s * 1.1, m.man.log_.falls, m.man.at]
	return bad


## A place nobody can stand on is not where he is sent: inside the tower, in a post, on the rim of the pool
func test_is_sent_where_he_can_stand() -> String:
	var yard := Yard.new(); var bad := ""
	for p: Vector3 in [Vector3(15, 0, -13.5), Vector3(2.6, 0, -11.55), Vector3(16, 0, 1.0), Vector3(6.4, 0, 13.5)]: var q := yard.beside(p); if q.distance_to(p) < .1 or not yard._can_stand(q): bad += "%s -> %s; " % [p, q]
	return bad if yard.beside(Vector3(0, 0, 3)) == Vector3(0, 0, 3) else bad + "moved a good place"


## Called off to the side or back in the middle of a step: no dip of the hips, no fall
func test_changes_his_mind_in_the_middle_of_a_step() -> String:
	var bad := ""
	for run: bool in [false, true]:
		for s in 6:
			var yard := Yard.new(); var m := _one(yard, Vector3(-4, 0, 3), s + 1); m.order({ do = "go", at = Vector3(8, 0, 3), run = run }); _run(yard, [m], 2.0 + s * .1, func() -> bool: return false)
			m.order({ do = "go", at = m.man.at + Vector3(0, 0, -2) if s % 2 else m.man.at - Vector3(1.4, 0, 1.4), run = run }); var low := [9.0]
			_run(yard, [m], 2.5, func() -> bool: low[0] = minf(low[0], m.hips().y); return false)
			if m.man.log_.falls or low[0] < .70: bad += "run %s, moment %d: falls %d, hips down to %.2f; " % [run, s, m.man.log_.falls, low[0]]
	return bad


## Sent somewhere while he sits he gets up and walks; only bad legs keep him on his seat
func test_gets_up_from_his_seat_to_go() -> String:
	var bad := ""
	for hurt: float in [0.0, .9]:
		var yard := Yard.new(); var m := _one(yard, Vector3(-4, 0, 3), 1); m.man.wounds[4] = hurt; m.man.wounds[5] = hurt
		m.order({ do = "posture", posture = LivingMover.Posture.SITTING }); _run(yard, [m], 4.0, func() -> bool: return m.orders.is_empty())
		if m.man.posture != LivingMover.Posture.SITTING: bad += "wounds %.1f: does not sit; " % hurt
		m.order({ do = "go", at = Vector3(0, 0, 3) }); _run(yard, [m], 3.0, func() -> bool: return false)
		if (m.man.posture == LivingMover.Posture.SITTING) != (hurt > .5) or m.man.log_.falls: bad += "wounds %.1f: posture %d, falls %d; " % [hurt, m.man.posture, m.man.log_.falls]
	return bad


## Crawling is slow, not stuck: he keeps to his way
func test_crawls_straight_to_where_he_is_sent() -> String:
	var yard := Yard.new(); var m := _one(yard, Vector3(-3, 0, 3), 1); var off := [0.0]
	m.order({ do = "posture", posture = LivingMover.Posture.CRAWLING }); m.order({ do = "go", at = Vector3(0, 0, 3) }, true)
	_run(yard, [m], 25.0, func() -> bool: off[0] = maxf(off[0], absf(m.man.at.z - 3.0)); return m.orders.is_empty())
	return "" if m.orders.is_empty() and off[0] < .6 else "is at %.1v, %.1f m off his way" % [m.man.at, off[0]]
