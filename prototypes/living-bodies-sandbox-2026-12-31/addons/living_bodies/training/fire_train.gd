extends SceneTree
## Learns what a man on fire does: godot --headless --path . -s addons/living_bodies/training/fire_train.gd -- <what> <seconds> <out.json> [seed]
## `roll`: over and over on the ground, on slopes, hurt, either way, of any build (senses/fire_roll.gd).
## `roll0`: only from his back and his belly on flat ground, to begin with.
## `pat`: beats out one part, in every posture. `away`: past fires, and back from them. `see`: what is a fire and what
## only looks like one.
## An evolution strategy like train.gd. It goes on from <out.json> if that is there. Instead of seconds: `check` only
## measures, on cases never used in training; `put` does that, too, and writes it into senses/fire.json if it beats what is there.

const B := preload("res://addons/living_bodies/living_body.gd")
const P := B.Part
const TRIES := { roll = 16, roll0 = 16, pat = 10, away = 10 }
const CASES := { roll = 8, roll0 = 2, pat = 6, away = 4 }
const UNSEEN := { roll = 60, roll0 = 2, pat = 48, away = 36 }

static var what_ := "roll"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); what_ = a[0]; var file := a[2]; var was: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null; var key := what_.trim_suffix("0")
	if what_ == "see": see(file); quit(); return
	if a[1] in ["check", "put"]:
		var o: Dictionary = start(what_) if was == null else was.learned; var got := look(o, 900000, UNSEEN[what_]); print("| %s cost %.3f  %s" % [what_, got.cost, JSON.stringify(got.what)])
		if a[1] == "put":
			var all := LivingFire.known(); var now := look(all[key], 900000, UNSEEN[what_]) if all.has(key) else { cost = 1e9 }
			if got.cost < now.cost: all[key] = o; var f := FileAccess.open(LivingFire.LEARNED, FileAccess.WRITE); f.store_string(JSON.stringify(all, "\t")); f.close()
			print("| was %.3f, now %.3f" % [now.cost, minf(got.cost, now.cost)])
		quit(); return
	learn(float(a[1]), file, was, int(a[3]) if a.size() > 3 else 1); quit()


static func start(what: String) -> Dictionary: return LivingRoll.START if what.begins_with("roll") else LivingFire.START[what]


## Every number there is: [name, which of it, least, most]
static func numbers() -> Array:
	var o := []; var of: Dictionary = LivingRoll.RANGE if what_.begins_with("roll") else LivingFire.RANGE[what_]
	for n: String in of:
		if of[n][0] is Array:
			for q in 3: o.append([n, q, of[n][q][0], of[n][q][1]])
			# twice a turn: up to six tenths of what once a turn may be
			if n != "rock": for q in 2: var most: float = .6 * maxf(absf(of[n][1][0]), absf(of[n][1][1])); o.append([n, 3 + q, -most, most])
		else: o.append([n, -1, of[n][0], of[n][1]])
	return o


static func flat(o: Dictionary) -> PackedFloat64Array:
	var x := PackedFloat64Array()
	for l: Array in numbers(): x.append(clampf((float(o[l[0]] if l[1] < 0 else o[l[0]][l[1]] if l[1] < o[l[0]].size() else 0.0) - l[2]) / maxf(l[3] - l[2], 1e-6), 0.0, 1.0))
	return x


static func full(x: PackedFloat64Array) -> Dictionary:
	var o := {}; var all := numbers()
	for k in all.size():
		var l: Array = all[k]; var v := snappedf(lerpf(l[2], l[3], clampf(x[k], 0.0, 1.0)), .0001)
		if l[1] < 0: o[l[0]] = v
		else: if not o.has(l[0]): o[l[0]] = []
		if l[1] >= 0: o[l[0]].append(v)
	return o


func learn(seconds: float, file: String, was: Variant, seed_: int) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0); var r := RandomNumberGenerator.new(); var mid := flat(was.learned if was else start(what_)); var wide := PackedFloat64Array(was.wide) if was else PackedFloat64Array(); var trail: Array = was.trail if was else []; var n := mid.size(); var many: int = CASES[what_]; var tries_: int = TRIES[what_]
	if wide.is_empty(): wide.resize(n); wide.fill(.16)
	r.seed = seed_ * 1000 + trail.size()
	while Time.get_ticks_msec() < until:
		var tries := []; var round_ := seed_ * 10000 + trail.size() * many if what_ != "roll0" else 0
		for t in tries_:
			var x := PackedFloat64Array(); for q in n: x.append(clampf(mid[q] + (wide[q] * r.randfn() if t else 0.0), 0.0, 1.0))
			tries.append([look(full(x), round_, many).cost, x])
		trail.append(snappedf(tries[0][0], .001)); tries.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var half := tries_ / 2; var all := 0.0; var w := []; var old := mid.duplicate()
		for t in half: w.append(log(half + .5) - log(t + 1.0)); all += w[t]
		for q in n:
			mid[q] = 0.0; var spread := 0.0
			for t in half: mid[q] += w[t] / all * tries[t][1][q]; spread += w[t] / all * pow(tries[t][1][q] - old[q], 2)
			wide[q] = clampf(sqrt(lerpf(wide[q] * wide[q], spread, .15)), .015, .3)
	var f := FileAccess.open(file, FileAccess.WRITE); f.store_string(JSON.stringify({ learned = full(mid), wide = wide, trail = trail })); f.close()
	print("| seed %d, %d rounds: %s" % [seed_, trail.size(), trail.slice(-8)])


## How badly he does it with these numbers, over `many` cases from `first` on
static func look(o: Dictionary, first: int, many: int) -> Dictionary:
	var cost := 0.0; var what := {}
	for k in many:
		var got: Dictionary = pat(o, first + k) if what_ == "pat" else away(o, first + k) if what_ == "away" else roll(o, first + k); cost += got.cost / many
		for n: String in got: what[n] = snappedf(what.get(n, 0.0) + float(got[n]) / many, .001)
	return { cost = cost, what = what }


# ---------------------------------------------------------------- one part burns

## Any part, any posture, sometimes hurt
static func pat_plan(seed_: int) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = seed_ * 104729 + 7; var part: int = [P.SLEEVE_L, P.SLEEVE_R, P.CHEST, P.THIGH_L, P.THIGH_R, P.SHIN_L, P.SHIN_R, P.HEAD, P.ARM_L, P.ARM_R, P.PELVIS, P.HAND_L, P.HAND_R, P.CLOTH, P.FOOT_L, P.FOOT_R][r.randi() % 16]
	var side := Vector3(r.randf_range(-.6, .6), 0, 1); var pose: String = ["upright", "upright", "upright", "sitting", "crawling"][r.randi() % 5]
	if part in [P.SLEEVE_L, P.SLEEVE_R, P.ARM_L, P.ARM_R]: side = Vector3(1.0 if part % 2 else -1.0, 0, r.randf_range(-.3, .8))
	if part == P.HEAD: side = Vector3(r.randf_range(-.6, .6), 1, 0)
	var o := { light = [[part, r.randf_range(.18, .38), side, 1.0]], posture = pose, speed = 1.0 if pose == "upright" and r.randf() < .4 else 0.0, seconds = 9.0, seed = seed_ }
	if r.randf() < .25: o.wounds = { LivingMover.WOUNDS[r.randi() % 6]: r.randf_range(.4, 1.0) }
	if r.randf() < .25: o.body = TrainingTrial.built(r.randf_range(.75, 1.14), r.randf_range(.8, 1.25), r.randf_range(.82, 1.08))
	return o


## Out soon, with blows that land, and no wilder than an arm is
static func pat(o: Dictionary, seed_: int) -> Dictionary:
	var plan := pat_plan(seed_); plan.learned = LivingFire.known(); plan.learned.pat = o; var t := TrainingFire.new(plan); var calm := 0.0
	while t.time < plan.seconds and calm < .8: t.tick(); calm = calm + 1.0 / 60 if t.time > 1.5 and t.fire.flames.count() == 0 else 0.0
	var g := t.report(); var stray := 1.0 - minf(1.0, float(g.landed) / maxf(g.strokes, 1.0))
	var out := { burns = g.stuck, harm = g.harm, strokes = g.strokes, stray = stray, rolled = float(LivingFire.Do.ROLL in t.did), jerk = g.jerk, hand = g.hand, pops = g.pops, falls = g.falls, lit = float(g.lit > 0) }
	out.cost = .22 * out.burns + 2.0 * out.harm + .7 * stray + .8 * out.rolled + .012 * out.jerk + .3 * maxf(0.0, out.hand - 8.0) + .1 * out.pops + 1.0 * out.falls + 1.0 * out.lit
	return out


# ---------------------------------------------------------------- fires in the way

static func away_plan(seed_: int) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = seed_ * 15485863 + 3; var some := []
	if seed_ % 4 == 3: some.append(LivingFlames.fire(Vector3(r.randf_range(-.5, .5), 0, r.randf_range(.7, 1.2)), r.randf_range(.3, .6))); return { sources = some, seconds = 6.0, speed = 0.0, lane = false }
	for k in 1 + seed_ % 2: some.append(LivingFlames.fire(Vector3(r.randf_range(-.7, .7), 0, 3.5 + k * 3.2 + r.randf()), r.randf_range(.3, .7)))
	return { sources = some, seconds = 9.0, speed = r.randf_range(.8, 2.0) }


## Never burnt, not even hot for long, and still on his way
static func away(o: Dictionary, seed_: int) -> Dictionary:
	var plan := away_plan(seed_); plan.learned = LivingFire.known(); plan.learned.away = o; var t := TrainingFire.new(plan); var dose := 0.0; var turned := 0.0; var was := t.man.yaw
	while t.time < plan.seconds: t.tick(); dose += maxf(0.0, t.fire.flames.warmth(t.man.body.points[B.SHO_L].lerp(t.man.body.points[B.SHO_R], .5)) - LivingFlames.PAINS) / 60.0; turned += absf(wrapf(t.man.yaw - was, -PI, PI)); was = t.man.yaw
	var due: float = plan.speed * (plan.seconds - 1.5); var late := clampf(1.0 - t.man.at.z / due, 0.0, 1.0) if due > 0.0 else clampf(t.man.at.length() - 1.6, 0.0, 2.0)
	var out := { dose = dose, near = t.m.near, late = late, turned = turned, lit = float(t.fire.flames.count() > 0), falls = t.man.log_.falls }
	out.cost = 1.2 * dose + 3.0 * maxf(0.0, .45 - out.near) + 2.0 * late + .10 * turned + 5.0 * out.lit + 2.0 * out.falls
	return out


# ---------------------------------------------------------------- what is a fire

## Things that burn and things that only shine: [is it a fire, the thing, kW/m2 on his face]
static func thing(seed_: int) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = seed_ * 32452843 + 5; var u := func(a: float, b: float) -> float: return r.randf_range(a, b)
	var far: float = u.call(1.0, 8.0); var kind := r.randi() % 9; var o := {}; var size: float = u.call(.15, .9)
	match kind:
		0, 1, 2: o = { glow = u.call(.55, 1.0), flicker = u.call(.45, 1.0), smoke = u.call(.2, 1.0), warm = 1.0 } # a fire
		3: o = { glow = u.call(.6, 1.0), flicker = u.call(.5, 1.0), smoke = u.call(.05, .3), warm = 1.0 } # a torch, dry wood
		4: o = { glow = u.call(.4, .9), flicker = u.call(0.0, .15), smoke = 0.0, warm = .02 } # a paper lantern
		5: o = { glow = u.call(0.0, .25), flicker = u.call(.2, .8), smoke = 0.0, warm = 0.0 } # a red banner in the wind
		6: o = { glow = u.call(.5, 1.0), flicker = u.call(.3, .6), smoke = 0.0, warm = 0.0 } # the low sun on water
		7: o = { glow = u.call(.1, .4), flicker = u.call(.1, .5), smoke = 0.0, warm = 0.0 } # fireflies, red maple leaves
		8: o = { glow = u.call(0.0, .1), flicker = u.call(.1, .4), smoke = u.call(.4, 1.0), warm = 0.0 } # mist and steam
	o.size = size; o.at = Vector3(0, 0, far); return [kind < 4, o, LivingFlames.from_(o, Vector3(0, size, 0))]


## Weighs glow, flicker, smoke and warmth against each other, on 600 things
func see(file: String) -> void:
	var w := PackedFloat64Array(LivingFire.START.see)
	for round_ in 400:
		var by := PackedFloat64Array([0, 0, 0, 0, 0])
		for k in 600:
			var t := thing(k); var x := [1.0, t[1].glow, t[1].flicker, t[1].smoke, minf(t[2], 2.0)]; var sum := 0.0; for q in 5: sum += w[q] * x[q]
			var off := float(t[0]) - 1.0 / (1.0 + exp(-sum)); for q in 5: by[q] += off * x[q] / 600.0
		for q in 5: w[q] += by[q] * 6.0
	for q in 5: w[q] = snappedf(w[q], .01)
	print("| see, on 2000 it never saw: before %.1f %% right, after %.1f %%  %s" % [right(LivingFire.START.see), right(Array(w)), w]); var all := LivingFire.known(); all.see = Array(w); var f := FileAccess.open(file, FileAccess.WRITE); f.store_string(JSON.stringify(all, "\t")); f.close()


static func right(w: Array) -> float:
	var o := 0
	for k in range(900000, 902000): var t := thing(k); o += int(LivingFire.is_fire(w, t[1], t[2]) == t[0])
	return o / 20.0


# ---------------------------------------------------------------- over and over

## Four and a half seconds on the ground
static func roll(o: Dictionary, seed_: int) -> Dictionary:
	if what_ == "roll0":
		var one := LivingMover.new(TrainingTrial.built(), func(_x: float, _z: float) -> float: return 0.0, func(_x: float, _z: float) -> float: return 9.0); lay_down(one, 0.0, PI * (seed_ % 2)); var by := LivingRoll.new(); by.learned = o; by.begin(1.0); return watch(one, by, 3.5)
	var r := RandomNumberGenerator.new(); r.seed = seed_ * 7919 + 13
	var steep := r.randf_range(-.18, .18) if seed_ % 3 == 1 else 0.0; var rise := r.randf_range(-.18, .18) if seed_ % 3 == 1 else 0.0
	var ground := func(x: float, z: float) -> float: return x * steep + z * rise
	var man := LivingMover.new(TrainingTrial.built(r.randf_range(.8, 1.12), r.randf_range(.85, 1.2), r.randf_range(.88, 1.08)) if seed_ % 4 == 2 else TrainingTrial.built(), ground, func(_x: float, _z: float) -> float: return 9.0)
	if seed_ % 5 == 4: man.wounds[r.randi_range(0, 5)] = 1.0
	lay_down(man, r.randf() * TAU, [0.0, PI, r.randf() * TAU, PI][seed_ / 2 % 4]); var it := LivingRoll.new(); it.learned = o; it.begin(1.0 if seed_ % 2 else -1.0)
	return watch(man, it, 4.5)


## On the ground, stretched out along `head`, turned by `round_` from lying on his back
static func lay_down(man: LivingMover, head: float, round_: float) -> void:
	var p := man.body.points; var mid := (p[B.HIP_L] + p[B.SHO_R]) * .5; mid = Vector3(man.at.x, mid.y, man.at.z); var turn := Basis(Vector3.UP, head) * Basis(Vector3.RIGHT, -PI * .5) * Basis(Vector3.UP, round_)
	for q in p.size(): p[q] = turn * (p[q] - mid)
	var low := 9.0
	for q in B.TIP: low = minf(low, p[q].y - man._y(p[q]) - B.THICK[q])
	for q in p.size(): p[q].y -= low
	man.body.points = p; man.body._last = p.duplicate(); man.body._v.fill(Vector3.ZERO); man.body._feel(); man.state = LivingMover.State.LIE


## Rolls him and measures. A turn should take about a second and a half, the way it does with somebody in a hurry
static func watch(man: LivingMover, it: LivingRoll, seconds: float) -> Dictionary:
	var dt := 1.0 / 60; var firm := PackedFloat32Array(); firm.resize(B.COUNT); var n := int(seconds * 60); var b := man.body; var bare := 0.0; var air := 0.0; var deep := 0.0; var rough := 0.0; var fast := 0.0; var hit := 0.0; var knee := 0.0; var kick := 0.0; var hump := 0.0; var fire := LivingFlames.new(); var lain := PackedFloat32Array(); lain.resize(18)
	var was := b.points.duplicate(); var v := PackedVector3Array(); v.resize(was.size()); var from := was[0]; var head := (was[2] + was[3] - was[0] - was[1]).normalized()
	for k in n:
		it.move(man, dt, firm); b.lead(man._p, firm, dt, man._drift()); b.tick(dt); var p := b.points; var least := 9.0
		for q in B.TIP:
			var u := (p[q] - was[q]) / dt; var jolt := (u - v[q]).length() / dt; rough += minf(jolt, 250.0) * B.HEFT[q] / 83.0 / n; least = minf(least, p[q].y - man._y(p[q]) - B.THICK[q]); deep = maxf(deep, man._y(p[q]) - p[q].y)
			if q == B.HEAD and k > 5: hit = maxf(hit, jolt * dt)
			v[q] = u
		if least > .02: air += dt
		var face := p[B.HEAD] + B._torso(p, false).z * .10; var near := []
		for e in 2: near.append(maxf(0.0, p[B.HAN_L + e].distance_to(face) - .22)); knee += dt if TrainingTrial._fold(p, e) < -.05 else 0.0
		bare += (near.min() + near.max() * .5) * dt; fast = maxf(fast, it.speed); 
		if k % 3 == 0: fire.tick(man, dt); for q in 18: lain[q] += fire.pressed[q] * 3.0 / n
		# legs stay low and near each other, the hips on the ground
		for e in 2: kick += maxf(0.0, p[B.ANK_L + e].y - man._y(p[B.ANK_L + e]) - .34) * dt + maxf(0.0, p[B.KNE_L + e].y - man._y(p[B.KNE_L + e]) - .34) * dt
		var hips := (p[0] + p[1]) * .5; kick += maxf(0.0, p[B.ANK_L].distance_to(p[B.ANK_R]) - .45) * dt * .5; hump += maxf(0.0, hips.y - man._y(hips) - .24) * dt; was = p.duplicate()
	# every part has to come to the ground, or it goes on burning
	var high := 0.0; for q in 13: high += maxf(0.0, .20 - lain[q]) / .20 / 13.0
	var rounds := it.turned / TAU; var end := (was[2] + was[3] - was[0] - was[1]).normalized(); var gone := was[0] - from; var along := absf(gone.dot(head)); var askew := head.angle_to(end)
	var o := { rounds = rounds, round_once = float(rounds >= 1.0), bare = bare / seconds, air = air, deep = deep, rough = rough, fast = fast, hit = hit, knee = knee, kick = kick / seconds, hump = hump / seconds, high = high, along = along, askew = askew }
	var due := seconds / 1.5
	o.cost = 4.0 * pow(clampf(1.0 - rounds / due, 0.0, 1.5), 1.0) + 1.0 * maxf(0.0, rounds / due - 1.25) + 6.0 * o.bare + 1.0 * air + 20.0 * maxf(0.0, deep - .02) + .012 * rough + .15 * maxf(0.0, fast - 8.0) + .08 * maxf(0.0, hit - 2.5) + .3 * knee + 5.0 * o.kick + 10.0 * o.hump + 2.5 * high + .15 * along + .15 * askew
	return o
