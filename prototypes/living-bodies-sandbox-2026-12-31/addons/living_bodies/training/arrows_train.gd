extends SceneTree
## Teaches ArrowSense: godot --headless --path . -s addons/living_bodies/training/arrows_train.gd -- <arm|leg|trunk|back|head|before> <seconds> <out.json> [seed]
## and puts the best of several lessons into senses/arrows.json: ... arrows_train.gd -- merge <folder> [out.json]
## The same evolution strategy as train.gd. Every round he is shot at in other places, from other sides, standing,
## walking, running, sitting and crawling. How soon a nerve lets him flinch is not learned: that is given (onset).

const RANGE := {
	arm = { rise = [.09, .22], fade = [.30, .90], size = [.2, 1.3], curl = [0.0, .28], dip = [0.0, .06], step = [0.0, .35], look = [.25, .50], turn = [.06, .20], reach = [.28, .70], quick = [.32, .80], grip = [.045, .14], slow = [.2, 1.0], pause = [1.2, 2.4] },
	leg = { rise = [.09, .22], fade = [.30, .90], size = [.2, 1.2], curl = [0.0, .30], dip = [0.0, .09], step = [0.0, .35], look = [.25, .50], turn = [.06, .20], reach = [.28, .70], quick = [.32, .80], grip = [.045, .14], slow = [.4, 1.0], pause = [1.4, 2.8] },
	trunk = { rise = [.09, .22], fade = [.40, 1.1], size = [.2, 1.2], curl = [.05, .45], dip = [0.0, .09], step = [0.0, .45], look = [.25, .50], turn = [.06, .20], reach = [.25, .60], quick = [.30, .75], grip = [.045, .14], slow = [.4, 1.0], pause = [1.4, 2.8] },
	back = { rise = [.09, .22], fade = [.40, 1.1], size = [.2, 1.2], curl = [.05, .40], dip = [0.0, .09], step = [0.0, .45], look = [.25, .55], turn = [.06, .22], reach = [.28, .70], quick = [.40, .90], grip = [.045, .14], slow = [.4, 1.0], pause = [1.4, 2.8] },
	head = { rise = [.08, .20], fade = [.40, 1.1], size = [.2, 1.2], curl = [.03, .30], dip = [0.0, .10], step = [0.0, .50], look = [.30, .60], turn = [.07, .22], reach = [.25, .60], quick = [.30, .75], grip = [.045, .14], slow = [.4, 1.0], pause = [1.4, 2.8] },
	before = { quick = [.24, .42], duck = [.05, .34], bow = [.10, .80], lean = [0.0, .45], twist = [0.0, .70], arm = [0.0, 1.0], step = [0.0, 1.2] },
}
const PLACES := { arm = ["shoulder", "arm", "forearm", "hand"], leg = ["thigh", "shin", "foot", "thigh"], trunk = ["chest", "belly"], back = ["back"], head = ["neck", "head"], before = ["head", "chest", "belly", "chest"] }
## How far a part has to get away at least within .6 s, when it is hit at full force
const AWAY := { arm = .14, leg = .09, trunk = .07, back = .05, head = .07 }
## How rough his walk is anyway, for each m/s: that is not the arrow's doing
const WALKS := 15.0
const TRIES := 9
const MANY := 6


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "merge": _merge(a[1], a[2] if a.size() > 2 else ArrowSense.LEARNED); quit(); return
	var group := a[0]; var until := Time.get_ticks_msec() + int(float(a[1]) * 1000.0); var r := RandomNumberGenerator.new(); r.seed = int(a[3]) if a.size() > 3 else 1
	var names: Array = RANGE[group].keys(); var n := names.size(); var start: Dictionary = ArrowSense.START[group].duplicate(); var mid := PackedFloat64Array(); var wide := PackedFloat64Array(); var round_ := int(r.seed) * 100; var trail := []
	for q: String in names: var l: Array = RANGE[group][q]; mid.append(clampf((start[q] - l[0]) / (l[1] - l[0]), .05, .95)); wide.append(.20)
	# goes on where it stopped
	if FileAccess.file_exists(a[2]): var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[2])); mid = PackedFloat64Array(old.mid); wide = PackedFloat64Array(old.wide); round_ = old.round; trail = old.trail; r.seed += round_
	var put := func(x: PackedFloat64Array) -> Dictionary:
		var o := start.duplicate(); for q in n: var l: Array = RANGE[group][names[q]]; o[names[q]] = snappedf(lerpf(l[0], l[1], clampf(x[q], 0.0, 1.0)), .0001)
		return o
	while Time.get_ticks_msec() < until:
		var tries := []
		for t in TRIES:
			var x := PackedFloat64Array(); for q in n: x.append(clampf(mid[q] + (wide[q] * r.randfn() if t else 0.0), 0.0, 1.0))
			tries.append([cost(group, put.call(x), round_ * MANY, MANY), x])
		trail.append(snappedf(tries[0][0], .001)); tries.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var was := mid.duplicate(); var half := TRIES / 2; var all := 0.0; var w := []
		for t in half: w.append(log(half + .5) - log(t + 1.0)); all += w[t]
		for q in n:
			mid[q] = 0.0; var spread := 0.0
			for t in half: mid[q] += w[t] / all * tries[t][1][q]; spread += w[t] / all * pow(tries[t][1][q] - was[q], 2)
			wide[q] = clampf(sqrt(lerpf(wide[q] * wide[q], spread, .25)), .02, .3)
		round_ += 1
	var f := FileAccess.open(a[2], FileAccess.WRITE); f.store_string(JSON.stringify({ group = group, round = round_, mid = Array(mid), wide = Array(wide), trail = trail, learned = put.call(mid) })); f.close(); print("| %s seed %s: %d rounds" % [group, a[3] if a.size() > 3 else "1", trail.size()]); quit()


## The lessons in a folder: chosen on cases 60000 and up, then told how they do on 90000 and up, which nobody saw before
func _merge(folder: String, out: String) -> void:
	var best := {}; var o := {}; var log_ := {}
	for n in DirAccess.get_files_at(folder):
		if not n.ends_with(".json"): continue
		var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(n))); var bad := cost(q.group, q.learned, 60000, 20)
		if not best.has(q.group) or bad < best[q.group][0]: best[q.group] = [bad, q.learned, n]
	for g: String in best: o[g] = best[g][1]; log_[g] = [cost(g, ArrowSense.START[g], 90000, 40), cost(g, o[g], 90000, 40)]; print("| %s (%s): on 40 cases never seen %.3f before, %.3f after" % [g, best[g][2], log_[g][0], log_[g][1]])
	var had: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out)) if FileAccess.file_exists(out) else {}; had.merge(o, true); var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify(had, "\t")); f.close()


## How badly he does with these numbers, over `many` cases from `first` on. Less is better
static func cost(group: String, numbers: Dictionary, first: int, many: int) -> float:
	var all := 0.0
	for n in many: var p := plan(group, first + n); all += score(group, p, ArrowTrial.new(p, { group: numbers }).run())
	return all / many


## One case. The number of it is all it depends on
static func plan(group: String, n: int) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = n * 7919 + 13; var places: Array = PLACES[group]; var place: String = places[n % places.size()]; var side := "_l" if r.randf() < .5 else "_r"; var e := 1.0 if side == "_l" else -1.0
	if group in ["arm", "leg"]: place += side
	var way := r.randf_range(-.6, .6); var before := group == "before"
	match group:
		"back": way = PI + r.randf_range(-.6, .6)
		"arm", "leg": way = e * r.randf_range(-.2, 2.6)
		"trunk": way = r.randf_range(-.7, .7)
		"head": way = r.randf_range(-PI, PI)
	var how: int = [0, 0, 1, 0, 2, 3, 0, 1][(n / places.size() + n) % 8]; var up := how < 2 or before and how == 3
	var shot := { at = 1.6 + r.randf() * .5, place = place, way = way, speed = r.randf_range(24.0, 56.0), far = r.randf_range(7.0, 14.0), sure = true }
	if before: shot.speed = r.randf_range(38.0, 56.0); shot.far = r.randf_range(14.0, 34.0); shot.sure = false; shot.off = Vector2(r.randf_range(-.12, .12), r.randf_range(-.06, .06))
	return { shots = [shot], posture = "upright" if up else "sitting" if how == 2 else "crawling", speed = [0.0, 1.2, 0.0, 0.0][how] if up else 0.0, seconds = shot.at + (3.0 if before else 4.0), seed = n, helmet = place == "head", body = TrainingTrial.built.callv(TrainingRoom.BUILDS[n % 5 if n % 3 == 0 else 0]) }


static func score(group: String, p: Dictionary, o: Dictionary) -> float:
	var bad: float = .06 * maxf(0.0, o.jerk - WALKS * float(p.speed)) + .5 * o.danger + 8.0 * o.through + .3 * maxf(0.0, o.fast - 3.0) + .12 * maxf(0.0, o.turn - 7.0) + (1.5 * o.falls if not str(o.why).begins_with("an arrow") and not str(o.why).begins_with("arrows") else 0.0)
	if group == "before": return bad + 2.2 * o.get("bad", 0.0) + .4 * o.bent * .3 + .5 * maxf(0.0, o.trunk - .8)
	if not o.has("place"): return bad + .5
	bad += .5 * maxf(0.0, (o.known_at if o.known else 3.0) - .5) + .25 * maxf(0.0, o.whip - .3) + .4 * o.load + .10 * o.bent
	if o.short > .10: bad += .3
	elif not "head" in o.place: bad += 1.2 * o.open + .35 * maxf(0.0, (o.held_at if o.held_at > 0.0 else 3.0) - .6)
	if float(p.speed) == 0.0: bad += 1.2 * maxf(0.0, 1.0 - o.moved / (AWAY[group] * lerpf(.4, 1.0, o.bad)))
	else: bad += .3 * clampf(1.0 - o.far / (float(p.speed) * (float(p.seconds) - 1.2)), 0.0, 1.0)
	return bad
