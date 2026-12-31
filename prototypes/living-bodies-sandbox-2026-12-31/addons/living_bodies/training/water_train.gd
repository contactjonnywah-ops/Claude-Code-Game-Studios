extends SceneTree
## Learns to move in water: godot --headless --path . -s addons/living_bodies/training/water_train.gd -- <lesson> <seconds> <out.json> [seed]
## Lessons: wade0 to wade4 (one for each of WaterSense.DEPTHS), stroke, tread, paddle.
## And: -- merge <folder> takes the best result of each lesson on cases nobody trained on into ../senses/water.json,
## if it beats what is there.
## An evolution strategy as in train.gd. What is good is measured: he gets on, it costs him little, his face is out of
## the water often enough, he keeps his balance and does not jerk. How that looks is only given by the limits below.

## number: [least, most]
const RANGE := {
	wade = { time = [.42, 1.45], both = [.12, .32], width = [.10, .28], bend = [.02, .14], lift = [.04, .24], out = [.0, .85], sweep = [.0, .30], twist = [.0, .28], bounce = [.0, .10] },
	stroke = { time = [1.7, 2.8], pull = [.18, .36], back = [.14, .32], kick = [.30, .50], snap = [.12, .26], wide = [.38, .75], deep = [.25, .75], frog = [.38, .68], pitch = [1.28, 1.48], rise = [.20, .55], hands = [.36, .56] },
	tread = { time = [.80, 1.25], kick = [.15, .26], open = [.14, .30], low = [.56, .69], scull = [.7, 1.5], sweep = [.12, .30], deep = [.18, .5], pitch = [.0, .28] },
	paddle = { time = [.7, 1.15], deep = [.25, .6], kick = [.10, .30], pitch = [.85, 1.2], low = [.76, .92] },
}
## At each depth, what makes no sense there is not tried: [least, most]
const ONLY := {
	wade0 = { time = [.46, .62], lift = [.09, .14], out = [.0, .12], sweep = [.0, .03], twist = [.0, .03], bounce = [.0, .0], width = [.10, .17] },
	wade1 = { time = [.48, .75], lift = [.10, .20], out = [.10, .30], sweep = [.0, .08], twist = [.0, .08], bounce = [.0, .0], width = [.10, .20] },
	wade2 = { time = [.60, .95], out = [.25, .55], sweep = [.03, .16], twist = [.04, .18], bounce = [.0, .01], width = [.12, .24] },
	wade3 = { time = [.85, 1.30], out = [.45, .75], sweep = [.10, .30], twist = [.10, .28], bounce = [.0, .03], width = [.14, .28] },
	wade4 = { time = [.95, 1.45], out = [.5, .85], sweep = [.12, .30], twist = [.05, .20], bounce = [.035, .10], width = [.16, .28] },
}
const TRIES := 10
const BUILD := [[1.0, 1.0, 1.0, 1.0], [1.1, 1.0, 1.05, 1.0], [.9, 1.1, 1.0, 1.0]]
const UNSEEN := [[1.05, 1.15, .95, 1.05], [.80, .9, .95, 1.0], [1.14, 1.0, 1.04, 1.0]]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "merge": _merge(a[1]); quit(); return
	var lesson := a[0]; var until := Time.get_ticks_msec() + int(float(a[1]) * 1000.0); var r := RandomNumberGenerator.new(); r.seed = int(a[3]) if a.size() > 3 else 1
	var tune: Dictionary = WaterSense.START.duplicate(true); var names: Array = limits(lesson).keys(); var n := names.size(); var start := _read(tune, lesson); var mid := PackedFloat64Array(); var wide := PackedFloat64Array(); var home := PackedFloat64Array()
	for q: String in names: var l: Array = limits(lesson)[q]; var x := clampf((start[q] - l[0]) / maxf(l[1] - l[0], 1e-6), 0.0, 1.0); mid.append(x); home.append(x); wide.append(.18)
	var put := func(x: PackedFloat64Array) -> Dictionary:
		var o := {}
		for q in n: var l: Array = limits(lesson)[names[q]]; o[names[q]] = snappedf(lerpf(l[0], l[1], clampf(x[q], 0.0, 1.0)), .0001)
		return o
	var round_ := 0; var trail := []
	while Time.get_ticks_msec() < until:
		var tries := []
		for t in TRIES:
			var x := PackedFloat64Array(); for q in n: x.append(clampf(mid[q] + (wide[q] * r.randfn() if t else 0.0), 0.0, 1.0))
			var bad := cost(tune, lesson, put.call(x), round_); var odd := 0.0
			for q in n: odd += (x[q] - home[q]) * (x[q] - home[q])
			tries.append([bad + odd * .02, x, bad])
		trail.append(snappedf(tries[0][2], .001)); tries.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var was := mid.duplicate(); var half := TRIES / 2; var all := 0.0; var w := []
		for t in half: w.append(log(half + .5) - log(t + 1.0)); all += w[t]
		for q in n:
			mid[q] = 0.0; var spread := 0.0
			for t in half: mid[q] += w[t] / all * tries[t][1][q]; spread += w[t] / all * pow(tries[t][1][q] - was[q], 2)
			wide[q] = clampf(sqrt(lerpf(wide[q] * wide[q], spread, .25)), .015, .3)
		round_ += 1
	var o: Dictionary = put.call(mid); var out := { lesson = lesson, rounds = round_, seed = r.seed, trail = trail, learned = o, before = cost(tune, lesson, start, -1), after = cost(tune, lesson, o, -1) }
	var f := FileAccess.open(a[2], FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
	print("| %s: %d rounds, on cases he never saw %.3f before, %.3f after | %s" % [lesson, round_, out.before, out.after, o]); quit()


static func limits(lesson: String) -> Dictionary:
	if not lesson.begins_with("wade"): return RANGE[lesson]
	var o: Dictionary = RANGE.wade.duplicate(); o.merge(ONLY[lesson], true); return o


static func _read(tune: Dictionary, lesson: String) -> Dictionary:
	if not lesson.begins_with("wade"): return tune[lesson].duplicate()
	var o := {}; for q: String in tune.wade: o[q] = tune.wade[q][int(lesson)]
	return o


static func _write(tune: Dictionary, lesson: String, numbers: Dictionary) -> Dictionary:
	var o := tune.duplicate(true)
	if not lesson.begins_with("wade"): o[lesson].merge(numbers, true); return o
	for q: String in numbers: o.wade[q][int(lesson)] = numbers[q]
	return o


## How badly he does with these numbers. `round_` below zero: the cases he never trains on
static func cost(tune: Dictionary, lesson: String, numbers: Dictionary, round_: int) -> float:
	var way := _write(tune, lesson, numbers); var all := 0.0; var many := 2 if round_ >= 0 else 6
	for t in many:
		var build: Array = BUILD[(round_ + t) % 3] if round_ >= 0 else UNSEEN[t % 3]; var body := TrainingTrial.built.callv(build)
		if lesson.begins_with("wade"):
			var d := WaterSense.DEPTHS[int(lesson)] * float(build[0]); d = minf(d, 1.24 * build[0]); if round_ < 0: d *= [.94, 1.0, 1.04][t % 3]
			var bank := maxf(d * 2.2, .3); var speed: float = ([1.3, .8, 1.3, 1.6][(round_ + t) % 4] if round_ >= 0 else [1.1, 1.4, .7][t / 2])
			all += _wades({ course = WaterCourse.new(["tank:%f" % d]), speed = speed, seconds = 9.0, from = bank + .3, body = body }, way)
		else: all += _swims({ course = WaterCourse.new(["tank:2.4"]), speed = 0.0 if lesson == "tread" else [1.3, .8][(round_ + t) % 2] if round_ >= 0 else 1.1, seconds = 11.0, from = 5.8, body = body, tired = 1.0 if lesson == "paddle" else 0.0 }, way, lesson)
	return all / many


static func _wades(plan: Dictionary, way: Dictionary) -> float:
	var t := WaterTrial.new(plan, {}, way); var spin := 0.0; var limbs := 0.0; var hang := 0.0; var from := 0.0; var n := 0; var was := PackedVector3Array()
	while not t.over:
		t.tick(); var p := t.man.body.points
		if t.time > 3.0:
			if n == 0: from = t.man.at.z
			var go := PackedVector3Array(); go.resize(B_COUNT); var mean := t.man.body.going(); var c := t.man.at; var l := 0.0
			for q in B_COUNT: go[q] = t.man.body._v[q]; var a := p[q] - c; var v := go[q] - mean; l += (a.z * v.x - a.x * v.z) * LivingBody.HEFT[q]
			spin += absf(l) / 83.0; limbs += t.water.soak(t.man, p, go).watts
			for e in 2: hang += Vector2(p[7 + e].x - p[2 + e].x, p[7 + e].z - p[2 + e].z).length() * float(p[7 + e].y > float(t.course.surface(p[7 + e].x, p[7 + e].z)))
			n += 1
		was = p.duplicate()
	var o := t.report(); n = maxi(n, 1); var pace := maxf((t.man.at.z - from) / (n / 60.0), .02)
	return .004 * limbs / n / pace + .10 * o.jerk + 6.0 * spin / n + .25 * hang / n + 2.0 * o.danger + 4.0 * o.slide + 2.0 * o.falls + 25.0 * o.under + .3 / maxf(pace, .1) + (3.0 if o.stuck else 0.0)


const B_COUNT := 16


static func _swims(plan: Dictionary, way: Dictionary, lesson: String) -> float:
	var t := WaterTrial.new(plan, {}, way); var under := 0.0; var worst := 0.0; var long := 0.0; var n := 0; var watts := 0.0; var from := 0.0; var most := 0.0; var least := 9.0; var head := 0.0; var jerk := 0.0; var steep := 0.0; var was := PackedVector3Array()
	while not t.over:
		t.tick(); var p := t.man.body.points; var top := p[LivingBody.HEAD]; var v := t.man.body._v
		if t.time > 4.5 and t.man.at.z > from:
			if n == 0: from = t.man.at.z - .001
			n += 1; watts += t.water.work; under = 0.0 if t.water._breathes(t.man) else under + 1.0 / 60; worst = maxf(worst, under); head += top.y; most = maxf(most, t.man.go.z); least = minf(least, t.man.go.z)
			for q in 15: jerk += minf(((v[q] - was[q]) * 60.0).length(), 200.0) * LivingBody.HEFT[q] / 83.0
			var flat := (p[2].y - p[11].y) / maxf(p[2].distance_to(p[11]), .1); var straight := p[0].distance_to(p[11]) > .985 * (t.man._leg[0] + t.man._leg[1]) and p[2].distance_to(p[7]) > .94 * (t.man._arm[0] + t.man._arm[1]); long += float(straight); steep += maxf(0.0, flat - .12) * float(straight)
		elif t.time > 4.5: n += 1
		was = v.duplicate()
	n = maxi(n, 1); var level: float = t.course.surface(0, t.man.at.z); var pace := (t.man.at.z - from) / (n / 60.0); watts /= n; jerk /= n; head = head / n - level
	match lesson:
		"tread": return .010 * watts + 6.0 * maxf(0.0, .06 - head) * 10.0 + 4.0 * worst + .05 * jerk + absf(pace) * .5
		"paddle": return 3.0 * maxf(0.0, .42 - pace) + .0016 * watts / maxf(pace, .1) + 4.0 * maxf(0.0, worst - .1) + .05 * jerk
	return 3.0 * maxf(0.0, .72 - pace) + .0035 * watts / maxf(pace, .1) + 3.0 * maxf(0.0, worst - .9) + .05 * jerk + .8 * maxf(0.0, .30 - long / n) / .3 + 8.0 * steep / maxf(long, 1.0) + .3 * (most - maxf(least, 0.0))


func _merge(folder: String) -> void:
	var best := {}
	for n in DirAccess.get_files_at(folder):
		if not n.ends_with(".json"): continue
		var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(n)))
		if not best.has(o.lesson) or o.after < best[o.lesson].after: best[o.lesson] = o
	var tune: Dictionary = WaterSense.START.duplicate(true)
	if FileAccess.file_exists(WaterSense.LEARNED): var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WaterSense.LEARNED)); for q: String in tune: tune[q].merge(o.get(q, {}), true)
	for n: String in best:
		var o: Dictionary = best[n]; var now := cost(tune, n, _read(tune, n), -1)
		print("%s: there %.3f, new %.3f (seed %d, %d rounds)" % [n, now, o.after, o.seed, o.rounds])
		if o.after < now: tune = _write(tune, n, o.learned)
	var f := FileAccess.open(WaterSense.LEARNED, FileAccess.WRITE); f.store_string(JSON.stringify(tune, "\t")); f.close()
