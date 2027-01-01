extends SceneTree
## Learns the numbers of BranchSense: godot --headless --path . -s addons/living_bodies/training/branches_train.gd -- <lesson> <seconds> <out.json> <seed>
## `lesson`: hand (reaching, lifting, pressing aside), duck or run. The same evolution strategy as train.gd: ten tries
## around the best guess, all over the same cases; the better half moves the guess. Cases change every round.
## If <out.json> is there already, it goes on from there: long lessons can be cut into short ones. `check <out.json>` then
## scores it on cases never used in training. merge: ... -- merge <folder> takes the best of each lesson into ../senses/branches.json, if it beats what was there
## on cases never used in training.

const LESSONS := {
	hand = { cases = ["head", "chest", "waist", "row", "hurt_arm", "other_arm", "crawl", "curtain", "door"], numbers = { lead = [.35, .95], quick = [7.0, 20.0], front = [.55, .85], press = [0.0, .22], out = [.30, .80], over = [.04, .20], follow = [.15, .60], slack = [.03, .20], slow = [.70, .98], up_from = [.70, .88], turn = [.05, .45], lean = [0.0, .15], calm = [5.0, 12.0] } },
	duck = { cases = ["beam", "wrong", "beam", "no_arms", "beam", "low_beam"], numbers = { early = [.15, 1.1], under = [.03, .13], sink = [5.0, 13.0] } },
	run = { cases = ["run", "full", "run"], numbers = { shield = [.35, .70], tuck = [.05, .30], rush = [1.0, 2.2], toss = [.08, .34], meet = [.30, .75] } },
}
const TRIES := 10
const NEVER := 50000                    ## seeds from here on are never trained on


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "merge": _merge(a[1]); return
	if a[0] == "check": _check(a[1]); return
	var lesson: Dictionary = LESSONS[a[0]]; var until := Time.get_ticks_msec() + int(float(a[1]) * 1000.0); var r := RandomNumberGenerator.new(); r.seed = int(a[3])
	var start := BranchSense.START.duplicate(); start.merge(BranchSense.known(), true)
	var names: Array = lesson.numbers.keys(); var n := names.size(); var mid := PackedFloat64Array(); var wide := PackedFloat64Array(); var home := PackedFloat64Array()
	for q: String in names: var l: Array = lesson.numbers[q]; var x := clampf((start[q] - l[0]) / (l[1] - l[0]), .02, .98); home.append(x); mid.append(x); wide.append(.17)
	var put := func(x: PackedFloat64Array) -> Dictionary:
		var o := start.duplicate(); for q in n: var l: Array = lesson.numbers[names[q]]; o[names[q]] = snappedf(lerpf(l[0], l[1], clampf(x[q], 0.0, 1.0)), .0001)
		return o
	var round_ := 0; var trail := []
	if FileAccess.file_exists(a[2]):
		var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[2])); mid = PackedFloat64Array(was.mid); wide = PackedFloat64Array(was.wide); home = PackedFloat64Array(was.home); round_ = int(was.rounds); trail = was.trail; start = was.start; r.seed += round_ * 1000
	while Time.get_ticks_msec() < until:
		var tries := []
		for t in TRIES:
			var x := PackedFloat64Array(); for q in n: x.append(clampf(mid[q] + (wide[q] * r.randfn() if t else 0.0), 0.0, 1.0))
			var bad := cost(lesson.cases, put.call(x), round_ + int(a[3]) * 300); var odd := 0.0; for q in n: odd += (x[q] - home[q]) * (x[q] - home[q])
			tries.append([bad + odd * .02, x, bad])
		trail.append(snappedf(tries[0][2], .001)); tries.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var was := mid.duplicate(); var half := TRIES / 2; var all := 0.0; var w := []
		for t in half: w.append(log(half + .5) - log(t + 1.0)); all += w[t]
		for q in n:
			mid[q] = 0.0; var spread := 0.0
			for t in half: mid[q] += w[t] / all * tries[t][1][q]; spread += w[t] / all * pow(tries[t][1][q] - was[q], 2)
			wide[q] = clampf(sqrt(lerpf(wide[q] * wide[q], spread, .30)), .012, .3)
		round_ += 1
	var out := { lesson = a[0], rounds = round_, trail = trail, learned = {}, start = start, mid = mid, wide = wide, home = home }; var o: Dictionary = put.call(mid); for q: String in names: out.learned[q] = o[q]
	var f := FileAccess.open(a[2], FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
	print("| %s: %d rounds, %s" % [a[0], round_, out.learned]); quit()


## Before and after, on cases he never saw
func _check(file: String) -> void:
	var out: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file)); var cases: Array = LESSONS[out.lesson].cases; var o: Dictionary = out.start.duplicate(); o.merge(out.learned, true)
	out.before = cost(cases, out.start, NEVER, 8); out.after = cost(cases, o, NEVER, 8)
	var f := FileAccess.open(file, FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close(); print("| %s: %d rounds, on cases he never saw %.3f before, %.3f after %s" % [file.get_file(), out.rounds, out.before, out.after, out.learned]); quit()


## How badly he does with these numbers over all `cases`, `many` of each. Less is better
static func cost(cases: Array, numbers: Dictionary, seed_: int, many := 1) -> float:
	var all := 0.0
	for c in cases.size(): for t in many:
		# every third man is built differently
		var s := seed_ + t * 17 + c * 3; all += BranchTrial.score(BranchTrial.new(cases[c], s, numbers, TrainingRoom.BUILDS[s / 3 % 5] if s % 3 == 0 else []).run())
	return all / cases.size() / many


func _merge(from: String) -> void:
	var best := {}; var known := BranchSense.START.duplicate(); known.merge(BranchSense.known(), true); var notes := []
	for f in DirAccess.get_files_at(from):
		var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(f)))
		if not best.has(o.lesson) or o.after < best[o.lesson].after: best[o.lesson] = o
	for l: String in best:
		var o: Dictionary = best[l]; var better: bool = o.after < o.before
		if better: known.merge(o.learned, true)
		notes.append({ what = l, rounds = o.rounds, before = snappedf(o.before, .001), after = snappedf(o.after, .001), taken = better }); print("| ", notes[-1])
	var old := []
	if FileAccess.file_exists(BranchSense.LEARNED): old = JSON.parse_string(FileAccess.get_file_as_string(BranchSense.LEARNED)).get("lessons", [])
	var f := FileAccess.open(BranchSense.LEARNED, FileAccess.WRITE); f.store_string(JSON.stringify({ numbers = known, lessons = old + notes }, "\t") + "\n"); f.close(); quit()
