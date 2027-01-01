extends SceneTree
## Learns how to move with parts missing: godot --headless --path . -s addons/living_bodies/training/limbs_train.gd -- <gait> <seconds> <out.json> [seed]
## If <out.json> is there already, it goes on from there.
## The same evolution strategy as train.gd: ten tries around the best guess, each over eight courses with other
## parts missing; the better half moves the guess. Other uses of this file:
##   merge <out.json ..>          the best of each gait into senses/limbs.json
##   ways <part 0..2> <out.json>  every gait for every loss: which works best (joined by `merge` as well)
##   check <n>                    on losses, courses and builds that were never used in training, before and after
##   cases <part> <of>           every single loss and mixtures over flat, ramp, rubble and stairs, pushed, moving as he likes
##   moment <n>                   he loses it while he moves: does he get going again, how long does it take

const RANGE := {
	stump = { pace = [.5, .95], time = [.38, .70], both = [.10, .38], width = [.10, .24], bend = [.015, .09], lift = [.03, .10], lean = [0.0, .25], swing = [.08, .4], limp = [.15, .5], lurch = [0.0, .16], tilt = [-.05, .2], reach = [.65, .92], quick = [.17, .3], care = [.2, .75], hurry = [.1, .5], crouch = [.1, .5] },
	hop = { pace = [.5, 1.15], stand = [.24, .42], air = [.10, .22], bend = [.025, .10], lean = [0.0, .25], wide = [.35, .85], pump = [.2, .8], reach = [.36, .55], thigh = [.15, .6], crouch = [.1, .5] },
	knees = { pace = [.3, .65], time = [.36, .75], both = [.12, .42], width = [.13, .26], lift = [.03, .08], lean = [0.0, .2], swing = [.12, .4], reach = [.34, .55], quick = [.17, .3], hurry = [.1, .5], care = [.2, .75], wide = [.15, .5], hike = [.02, .14], bend = [.015, .06] },
	crawl = { pace = [.25, .60], time = [.75, 1.7], both = [.66, .88], width = [.10, .22], lift = [.03, .08], lean = [-.15, .15], bow = [.05, .5], lead = [0.0, 1.0], press = [.6, 2.4], ahead = [-.10, .06], middle = [0.0, .8], sag = [0.0, .07], dart = [.4, 1.0], early = [.1, .45] },
	drag = { pace = [.18, .45], time = [1.0, 2.2], pull = [.5, .75], prop = [.25, .95], roll = [.05, .6], stroke = [.24, .42], twist = [.04, .2], sync = [0.0, 1.0], kick = [.25, .85] },
	seat = { pace = [.18, .42], time = [.95, 1.9], lift = [.025, .06], lean = [.05, .40], reach = [.10, .24], twist = [.15, .5], wide = [.06, .16], rock = [.06, .24], back = [-.6, -.15] },
}
## What he may have lost when he moves like this: legs, then arms
const LOSSES := {
	stump = ["1000", "0100", "1010", "1001", "1030", "1033", "1020", "0122"],
	hop = ["2000", "0300", "2010", "2002", "0203", "3000", "2020", "0210"],
	knees = ["1100", "1111", "1122", "1133", "1110", "1130", "1201", "1120"],
	crawl = ["0020", "0003", "0010", "2000", "0300", "1120", "2010", "1100"],
	drag = ["2200", "3300", "2020", "2002", "3030", "0322", "2210", "2203"],
	seat = ["2200", "3300", "2230", "2233", "3322", "2010", "0322", "2211"],
}
const SPEED := { stump = 1.0, hop = 1.0, knees = .6, crawl = .55, drag = .4, seat = .4 }
const TRIES := 10


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	match a[0]:
		"merge": _merge(a.slice(1))
		"ways": _ways(int(a[1]), a[2])
		"check": _check(a[1] if a.size() > 1 else "")
		"cases": _cases(int(a[1]) if a.size() > 1 else 0, int(a[2]) if a.size() > 2 else 1)
		"moment": _moment(int(a[1]), int(a[2]) if a.size() > 2 else 1)
		_: _learn(a[0], float(a[1]), a[2], int(a[3]) if a.size() > 3 else 1)
	quit()


func _learn(gait: String, seconds: float, out: String, seed_: int) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0); var r := RandomNumberGenerator.new(); r.seed = seed_; var start: Dictionary = LimbSense.START[gait]; var names: Array = RANGE[gait].keys(); var n := names.size(); var home := PackedFloat64Array(); var wide := PackedFloat64Array()
	for q: String in names: var l: Array = RANGE[gait][q]; home.append(clampf((start[q] - l[0]) / (l[1] - l[0]), .02, .98)); wide.append(.18)
	var mid := home.duplicate(); var trail := []; var round_ := 0
	# goes on where it was, so that long searches can be done in short runs
	if FileAccess.file_exists(out): var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out)); mid = PackedFloat64Array(was.mid); wide = PackedFloat64Array(was.wide); trail = was.trail; round_ = int(was.rounds); r.seed = seed_ * 100 + round_
	var put := func(x: PackedFloat64Array) -> Dictionary:
		var o := start.duplicate()
		for q in n: var l: Array = RANGE[gait][names[q]]; o[names[q]] = snappedf(lerpf(l[0], l[1], clampf(x[q], 0.0, 1.0)), .0001)
		return o
	while Time.get_ticks_msec() < until:
		var tries := []
		for t in TRIES:
			var x := PackedFloat64Array(); for q in n: x.append(clampf(mid[q] + (wide[q] * r.randfn() if t else 0.0), 0.0, 1.0))
			var bad := cost(gait, put.call(x), seed_ * 1000 + round_, 8); var odd := 0.0
			for q in n: odd += (x[q] - home[q]) * (x[q] - home[q])
			tries.append([bad + odd * .02, x, bad])
		trail.append(snappedf(tries[0][2], .001)); tries.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var was := mid.duplicate(); var half := TRIES / 2; var all := 0.0; var w := []
		for t in half: w.append(log(half + .5) - log(t + 1.0)); all += w[t]
		for q in n:
			mid[q] = 0.0; var spread := 0.0
			for t in half: mid[q] += w[t] / all * tries[t][1][q]; spread += w[t] / all * pow(tries[t][1][q] - was[q], 2)
			wide[q] = clampf(sqrt(lerpf(wide[q] * wide[q], spread, .30)), .012, .3)
		round_ += 1
	var got: Dictionary = put.call(mid); var o := { gait = gait, seed = seed_, rounds = round_, trail = trail, learned = got, mid = Array(mid), wide = Array(wide), before = cost(gait, start, 900001, 16), after = cost(gait, got, 900001, 16) }
	_save(out, o); print("| %s seed %d: %d rounds, unseen %.3f before, %.3f after" % [gait, seed_, round_, o.before, o.after])


func _save(to: String, o: Dictionary) -> void:
	var f := FileAccess.open(to, FileAccess.WRITE); f.store_string(JSON.stringify(o)); f.close()


## "2010" and which side: { "leg_l": 2, "arm_l": 1 }
static func losses(key: String, mirror := false) -> Dictionary:
	var o := {}
	for q in 4: if key[q] != "0": o[LimbSense.NAMES[q ^ 1 if mirror else q]] = int(key[q])
	return o


func plan(gait: String, key: String, t: int, seed_: int) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = seed_ * 31 + t; var up := gait in ["stump", "hop", "knees"]
	var names: Array = ["flat", "ramp", "rubble", "waves", "side"] + (["stairs"] if gait in ["stump", "crawl"] else []); var some: Array = ["flat", names[r.randi_range(0, names.size() - 1)], names[r.randi_range(0, names.size() - 1)]]
	if t % 2 == 0: some = ["flat", "flat", "flat"]
	return { course = TrainingCourse.new(1 + absi(seed_ * 7 + t) % 9973, .25, some), posture = "upright" if gait in ["stump", "hop"] else "crawling", speed = SPEED[gait], seconds = 8.0, lost = losses(key, r.randf() < .5), gait = gait, pushes = ([0.0, 0.0, 1.2, 0.0][t % 4]) if up or gait == "crawl" else 0.0, seed = seed_ + t }


func cost(gait: String, numbers: Dictionary, seed_: int, many: int) -> float:
	var all := 0.0; var learned := { numbers = { gait: numbers.merged({ wind = 99.0 }, true) if gait == "hop" else numbers } }
	for t in many: var p := plan(gait, LOSSES[gait][t % 8], t, seed_); all += LimbsTrial.score(LimbsTrial.new(p, learned).run(), p)
	return all / many


func _merge(files: Array) -> void:
	var o := { numbers = {}, ways = {} }; var best := {}
	if FileAccess.file_exists(LimbSense.LEARNED): o = JSON.parse_string(FileAccess.get_file_as_string(LimbSense.LEARNED))
	for f: String in files:
		var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f))
		if q.has("ways"): o.ways.merge(q.ways, true); continue
		if not best.has(q.gait) or q.after < best[q.gait]: best[q.gait] = q.after; o.numbers[q.gait] = q.learned
	var f := FileAccess.open(LimbSense.LEARNED, FileAccess.WRITE); f.store_string(JSON.stringify(o, "\t")); f.close(); print("| merged ", best)


## All losses, the mirrored ones once, and every low gait for each
func _ways(part: int, out: String) -> void:
	var o := {}; var n := 0
	for k in range(1, 256):
		var key := "%d%d%d%d" % [k / 64, k / 16 % 4, k / 4 % 4, k % 4]; var other := key[1] + key[0] + key[3] + key[2]
		if other < key: continue
		n += 1
		if n % 3 != part: continue
		var list := []
		for g: String in ["crawl", "knees", "drag", "seat"]:
			var bad := 0.0; var can := true
			for t in 3:
				var p := plan(g, key, t + 1, 4000 + k); p.lost = losses(key); p.speed = .5; p.pushes = 0.0; p.seconds = 7.0; var x := LimbsTrial.new(p)
				if not x.limbs.fits(x.man, g): can = false; break
				bad += LimbsTrial.score(x.run(), p) / 3.0
			if can: list.append([bad, g])
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); o[key] = list.map(func(a: Array) -> String: return a[1]); print("| ", key, " ", list.map(func(a: Array) -> String: return "%s %.2f" % [a[1], a[0]]))
	_save(out, { ways = o })


const UNSEEN := { stump = ["1000", "0110", "1002", "1022", "1011"], hop = ["2000", "3001", "0320", "1000", "3010"], knees = ["1100", "2110", "1112", "1231", "2200"], crawl = ["0200", "0030", "0011", "3010", "1102"], drag = ["3310", "2320", "0230", "3003", "2201"], seat = ["2300", "2320", "3333", "2031", "1133"] }


func _check(only: String) -> void:
	for g: String in RANGE:
		if only and g != only: continue
		for turn in 2:
			var learned := { numbers = { g: LimbSense.START[g] } } if turn == 0 else {}; var all := {}; var bad := 0.0; var n := 0
			for key: String in UNSEEN[g]:
				for t in 4:
					var p := plan(g, key, t, 700000 + n); n += 1; if t == 3: p.body = TrainingTrial.built([.62, 1.14, .92][n % 3], [.72, 1.0, 1.3][n % 3], [.78, 1.04, 1.08][n % 3])
					var x := LimbsTrial.new(p, learned); if g == "hop": x.limbs.numbers.hop.wind = 99.0; x.limbs._wind = 99.0
					var o := x.run(); bad += LimbsTrial.score(o, p)
					for v in ["speed", "falls", "stump", "effort", "jerk", "slip", "out", "under", "pop", "danger", "ghost", "knee", "head"]: all[v] = all.get(v, 0.0) + o[v]
			var say := ""; for v: String in all: say += " %s %.3f" % [v, all[v] / n]
			print("| %s %s: cost %.3f;%s" % [g, ["before", "after"][turn], bad / n, say])


## It happens while he walks, stands, sits or crawls
func _moment(many: int, seed_: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 555 + seed_; var again := 0; var slow := 0.0; var most := 0; var ghosts := 0.0; var fell := [0, 0]; var side := 0; var knew := 0
	for t in many:
		var posture: String = ["upright", "upright", "upright", "crawling", "sitting"][t % 5]; var lost := {}
		while lost.is_empty() or lost.size() > 2: lost = {}; for q in 4: if r.randf() < .35: lost[LimbSense.NAMES[q]] = r.randi_range(1, 3)
		var p := { course = TrainingCourse.new(t + 60, .25, ["flat", "flat", ["ramp", "rubble", "waves", "flat"][t % 4], "flat"]), posture = posture, speed = [1.2, 0.8, 1.2, .5, .3][t % 5], seconds = 40.0, lost = lost, when = r.randf_range(2.6, 3.4), blow = r.randf_range(.4, 1.6), seed = t }
		var x := LimbsTrial.new(p); while not x.over and x.moved_again < 0.0: x.tick()
		var o := x.report(); again += int(o.again > 0.0); slow += maxf(o.again, 0.0); ghosts += o.ghost; for q: int in o.tries: most = maxi(most, q)
		knew += int(o.knows); var leg: bool = lost.has("leg_l") or lost.has("leg_r")
		if leg and posture == "upright": fell[1] += 1; fell[0] += int(o.fell)
		if o.again < 0.0 or OS.get_environment("SAY"): print("| %s %s: again %.1f, %s, falls %d (%s), z %.2f, knows %s tries %s" % [posture, lost, o.again, x.man.doing() + " " + o.gait, o.falls, o.why, o.far, o.knows, o.tries])
	print("| moment: %d of %d move again, after %.1f s; understood %d; tries at most %d; ghost %.3f; upright and a leg: %d of %d fell" % [again, many, slow / maxi(again, 1), knew, most, ghosts, fell[0], fell[1]])


const CASES: Array[String] = ["1000", "2000", "3000", "0010", "0020", "0030", "1100", "2200", "3300", "0011", "0022", "0033", "1010", "1001", "2010", "2020", "2002", "3003", "3030", "1022", "2033", "2211", "2230", "3333"]


func _cases(part: int, of: int) -> void:
	for c in CASES.size():
		if c % of != part: continue
		var say := ""; var ghost := 0.0
		for where: String in ["flat", "ramp", "rubble", "stairs", "pushed"]:
			var far := 0.0; var falls := 0; var up := 0
			for t in 4:
				var p := { course = TrainingCourse.new(300 + t, .25, ["flat", where if where != "pushed" else "flat", "flat"]), posture = "upright", speed = 1.0, seconds = 25.0, lost = losses(CASES[c], t % 2 == 1), pushes = 1.8 if where == "pushed" else 0.0, seed = 40 + t }
				var o := LimbsTrial.new(p).run(); far += minf(o.far, p.course.long); falls += o.falls; ghost += o.ghost; up += int(o.far > p.course.stations[1].to or o.whole > .99)
			say += " %s %.1f m %d falls %d/4 past |" % [where, far / 4.0, falls, up]
		print("| %s ->%s ghost %.3f" % [CASES[c], say, ghost])
