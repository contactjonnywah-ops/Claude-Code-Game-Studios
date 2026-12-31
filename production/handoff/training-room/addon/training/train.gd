extends SceneTree
## Learns how to move: godot --headless --path . -s addons/living_bodies/training/train.gd -- <posture> <wound|whole|fall> <seconds> <out.json> [seed]
## `wound`: arm, leg (both sides at once, so that left and right learn the same), head or torso.
## `fall` (upright only): how he meets the ground and how fast he gets up, over random knocks.
## An evolution strategy: ten tries around the best guess so far, each over the same six courses; the better half
## moves the guess and widens or narrows the search for each number. The courses change all the time, so he
## learns to walk and not to walk one course. merge.gd puts the results into reactions.json.

## number: [least, most]. What is not here is not learned
## Crawling, `lean` is kept small: nose to the ground scores well for a hurt arm, and nobody crawls like that
const RANGE := {
	upright = { pace = [.45, 1.35], time = [.38, .80], both = [.08, .42], width = [.08, .26], bend = [.012, .10], lift = [.03, .14], lean = [-.02, .42], swing = [.02, .55], bow = [0.0, .5], limp = [0.0, .5], lurch = [0.0, .24], tilt = [-.06, .22], hold = [0.0, 1.0], drag = [0.0, .8], flail = [.3, 1.3], crouch = [.05, .5], reach = [.75, .98], quick = [.17, .32], care = [.1, .75], hurry = [.1, .6], land = [.10, .40], brace = [.3, 1.0] },
	sitting = { pace = [.12, .36], time = [.8, 1.9], width = [.12, .34], lift = [.035, .13], lean = [-.60, .25], bow = [0.0, .5], tilt = [-.05, .30], hold = [0.0, 1.0], drag = [0.0, 1.0], push = [0.0, 1.0], tuck = [.22, .46] },
	crawling = { pace = [.18, .65], time = [.7, 1.8], both = [.52, .80], width = [.10, .24], lift = [.025, .11], lean = [-.15, .15], bow = [-.1, .7], tilt = [-.08, .25], hold = [0.0, 1.0], drag = [0.0, 1.0], reach = [0.0, .25], dip = [0.0, .12] },
}
const WHOLE := { upright = ["time", "both", "width", "bend", "lift", "lean", "swing", "flail", "crouch", "reach", "quick", "care", "hurry", "land", "brace"], sitting = ["time", "width", "lift", "lean", "push", "tuck", "bow"], crawling = ["time", "both", "width", "lift", "lean", "reach", "dip", "bow"] }
const HURT := { upright = ["pace", "time", "both", "width", "bend", "lift", "lean", "swing", "bow", "limp", "lurch", "tilt", "hold", "drag", "crouch"], sitting = ["pace", "time", "width", "lift", "lean", "bow", "tilt", "hold", "drag", "push", "tuck"], crawling = ["pace", "time", "both", "width", "lift", "lean", "bow", "tilt", "hold", "drag", "dip"] }
## A knock on the head makes him sway. Nobody chooses that, so it is given, not learned
const GIVEN := { upright = { head = { sway = .22 } }, sitting = { head = { sway = .07 } }, crawling = { head = { sway = .06 } } }
const TRIES := 10
const SHOVES := .6                      ## how much being knocked over by a shove counts
const FALL := { brace = [0.0, 1.0], rise = [.6, 1.8] }

var _courses := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var posture := a[0]; var wound := a[1]; var until := Time.get_ticks_msec() + int(float(a[2]) * 1000.0); var r := RandomNumberGenerator.new(); r.seed = int(a[4]) if a.size() > 4 else 1
	var known := LivingMover.known(); var whole: Dictionary = LivingMover.START[posture].duplicate(); whole.merge(known[posture].get("whole", {}), true)
	var names: Array = FALL.keys() if wound == "fall" else WHOLE[posture] if wound == "whole" else HURT[posture]; var n := names.size(); var start := whole.duplicate(); start.merge(GIVEN[posture].get(wound, {}), true)
	var mid := PackedFloat64Array(); var wide := PackedFloat64Array(); var home := PackedFloat64Array()
	var free := wound in ["whole", "fall"]
	for q: String in names: var l: Array = _range(posture, wound, q); var x := clampf((start[q] - l[0]) / (l[1] - l[0]), .02, .98); home.append(x); mid.append(x if free else lerpf(x, .5, .15 if q != "hold" else 1.0)); wide.append(.13 if free else .20)
	var put := func(x: PackedFloat64Array) -> Dictionary:
		var o := start.duplicate()
		for q in n: var l: Array = _range(posture, wound, names[q]); o[names[q]] = snappedf(lerpf(l[0], l[1], clampf(x[q], 0.0, 1.0)), .0001)
		return o
	var round_ := 0; var trail := []; var first := 0.0
	while Time.get_ticks_msec() < until:
		var tries := []
		for t in TRIES:
			var x := PackedFloat64Array(); for q in n: x.append(clampf(mid[q] + (wide[q] * r.randfn() if t else 0.0), 0.0, 1.0))
			var bad := cost(known, posture, wound, put.call(x), round_); var odd := 0.0
			for q in n: odd += (x[q] - home[q]) * (x[q] - home[q])
			# as he was, unless there is a reason
			tries.append([bad + odd * (.05 if free else .012), x, bad])
		if round_ == 0: first = tries[0][2]
		trail.append(snappedf(tries[0][2], .001)); tries.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var was := mid.duplicate(); var half := TRIES / 2; var all := 0.0; var w := []
		for t in half: w.append(log(half + .5) - log(t + 1.0)); all += w[t]
		for q in n:
			mid[q] = 0.0; var spread := 0.0
			for t in half: mid[q] += w[t] / all * tries[t][1][q]; spread += w[t] / all * pow(tries[t][1][q] - was[q], 2)
			wide[q] = clampf(sqrt(lerpf(wide[q] * wide[q], spread, .30)), .012, .3)
		round_ += 1
	var out := { posture = posture, wound = wound, rounds = round_, first = first, trail = trail, learned = {} }; var o: Dictionary = put.call(mid)
	for q: String in names + GIVEN[posture].get(wound, {}).keys(): out.learned[q] = o[q]
	out.before = cost(known, posture, wound, start, 991, 36); out.after = cost(known, posture, wound, o, 991, 36)
	var f := FileAccess.open(a[3], FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
	print("| %s %s: %d rounds, on courses he never saw %.3f before, %.3f after" % [posture, wound, round_, out.before, out.after]); quit()


func _range(posture: String, wound: String, n: String) -> Array: return FALL[n] if wound == "fall" else RANGE[posture][n]


## How badly he does with these numbers, over `many` tries. Less is better
func cost(known: Dictionary, posture: String, wound: String, numbers: Dictionary, round_: int, many := 6) -> float:
	var all := 0.0; var way := known.duplicate(); way[posture] = known[posture].duplicate()
	if wound in ["whole", "fall"]: way[posture] = { "whole": numbers }
	else: for w: String in ([wound + "_l", wound + "_r"] if wound in ["arm", "leg"] else [wound]): way[posture][w] = numbers
	if wound == "fall": return falls(way, round_, many)
	for t in many:
		var p := plan(posture, wound, t, round_ * 2 + t if round_ < 900 else 5000 + t); var o := TrainingTrial.new(p, way).run(); all += score(o, p)
	return all / many + (SHOVES * shoved(way, round_, many * 2) if wound == "whole" and posture == "upright" else 0.0)


## Share of hard shoves that knock him over: standing, walking and running, from every side
func shoved(way: Dictionary, round_: int, many: int) -> float:
	var r := RandomNumberGenerator.new(); r.seed = 3000 + round_; var fell := 0; var where := TrainingCourse.new(1, .3, ["flat", "flat", "flat", "flat"])
	for t in many:
		var man := TrainingTrial.new({ course = where, speed = [0.0, 1.2, 1.2, 3.0][t % 4], seconds = 60.0 }, way); for q in int(60 * r.randf_range(3.0, 4.0)): man.tick()
		var a := (t + r.randf()) / many * TAU * 5.0; man.man.push(man.man.body.points[2].lerp(man.man.body.points[3], .5), Vector3(cos(a), 0, sin(a)) * r.randf_range(2.5, 4.0)); for q in 100: man.tick()
		fell += int(man.man.log_.falls > 0)
	return float(fell) / many


## Knocked over from every side, whole and hurt: how hard head and trunk hit, how rough and how long it is until he stands
func falls(way: Dictionary, round_: int, many: int) -> float:
	var r := RandomNumberGenerator.new(); r.seed = 7000 + round_; var all := 0.0; var where := TrainingCourse.new(1, .3, ["flat", "flat"])
	for t in many * 2:
		var hurt := {}
		if t % 3 == 2: hurt[LivingMover.WOUNDS[r.randi_range(0, 5)]] = 1.0
		var o := TrainingTrial.new({ course = where, speed = 1.2 * (t % 2), seconds = 60.0, wounds = hurt }, way); var man := o.man
		for q in 130: o.tick()
		var a := r.randf() * TAU; man.push(man.body.points[2].lerp(man.body.points[3], .5), Vector3(cos(a), 0, sin(a)) * r.randf_range(3.0, 7.0)); man._fall("knocked")
		var hit := 0.0; var rough := 0.0; var long := 0.0; var was := man.body.points.duplicate(); var v := PackedVector3Array(); v.resize(was.size())
		while long < 12.0 and man.state != LivingMover.State.ON:
			man.tick(1.0 / 60); long += 1.0 / 60
			for q in LivingMover.B.TIP:
				var now := (man.body.points[q] - was[q]) * 60.0; var jolt := (now - v[q]).length()
				if q == LivingMover.B.HEAD: hit = maxf(hit, jolt)
				elif q < 4: hit = maxf(hit, jolt * .5)
				if man.state == LivingMover.State.RISE: rough += minf(jolt * 60.0, 200.0) * LivingMover.B.HEFT[q] / 83.0 / 60.0
				v[q] = now
			was = man.body.points.duplicate()
		all += hit * .25 + rough * .05 + long * .10
	return all / (many * 2)


## Every try is a little different: another course, pace, side, and pushes in some of them
func plan(posture: String, wound: String, t: int, seed_: int) -> Dictionary:
	var hurt := {}; var up := posture == "upright"
	if wound != "whole": hurt[wound + ("_l" if t % 2 == 0 else "_r") if wound in ["arm", "leg"] else wound] = [1.0, 1.0, .8, .8, .6, 1.0][t % 6]
	var speed: float = ([1.3, 1.3, .8, 3.0, 1.3, 2.4][t % 6] if wound == "whole" else 1.2) if up else .32 if posture == "sitting" else .55
	return { course = lane(seed_ % 24 if seed_ < 5000 else seed_, up, t), posture = posture, wounds = hurt, speed = speed, seconds = 20.0 if up and wound == "whole" else 12.0, pushes = [0.0, 1.6, 0.0, 0.0, 3.0, 1.5][t % 6] if up else 0.0, jumps = up and wound == "whole" and t % 2 == 1, seed = seed_ }


func lane(seed_: int, up: bool, t: int) -> TrainingCourse:
	var key := [seed_, up, t % 3 == 0]
	if not _courses.has(key):
		var r := RandomNumberGenerator.new(); r.seed = seed_; var names: Array = TrainingCourse.STATIONS.duplicate() if up else ["ramp", "rubble", "side", "waves", "flat", "stairs", "trip"]; var some: Array = ["flat"]
		while some.size() < (7 if up else 4): some.append(names[r.randi_range(0, names.size() - 1)])
		_courses[key] = TrainingCourse.new(seed_ + 1, (.35 if t % 3 == 0 else .6) if up else .3, some)
	return _courses[key]


## What is bad about a try. Pain and effort are in it, so nobody has to say what a limp looks like
static func score(o: Dictionary, p: Dictionary) -> float:
	var slow := clampf(1.0 - o.speed / minf(float(p.speed), 2.6), 0.0, 1.0); var up: bool = p.posture == "upright"
	return (1.6 if p.wounds.is_empty() else .9) * slow * slow + .8 * slow * float(p.wounds.is_empty()) + 1.4 * o.falls / (1.0 + o.pushes * .5) * .5 + .9 * o.pain + (.022 if up else .05) * o.effort / maxf(o.speed, .15) * (1.0 if up else .15) + .018 * o.jerk + 1.5 * o.slide + 25.0 * o.under + .05 * o.pop + 4.0 * o.knee + .15 * o.danger + (2.0 if o.stuck else 0.0)
