class_name Pack
extends RefCounted
## Many against one: one of them strikes at a time. When it is over there is a breath in which nobody
## comes: that one is the hero's. The others keep further off, go round, and give ground when a friend dies.

var men: Array[Ronin] = []
var next: Ronin
var look := 0.0            ## where the picture looks: nobody strikes from behind it
var late := 0              ## how far into the story: the breath gets a little shorter
var beat: Callable         ## (least) -> seconds until the first beat not sooner than that: Score.until_beat. Blows land on it; unset: they land when they land

var _still := .6
var _had := 0.0            # seconds he has the turn and has not struck
var _went := {}
var _rank := {}
var _sort := 0.0
var _clock := 0.0


func tick(dt: float) -> void:
	_clock += dt; _still -= dt; _sort -= dt
	var on: Array[Ronin] = men.filter(func(f: Ronin) -> bool: return f.alive() and f.state != "wait" and f.state != "face" and f.kind != "archer" and not f.mounted)
	if on.is_empty(): next = null; return
	if _sort <= 0.0:
		_sort = .7; _rank.clear(); var rest := on.filter(func(f: Ronin) -> bool: return f != next)
		rest.sort_custom(func(a: Ronin, b: Ronin) -> bool: return _far(a) < _far(b))
		for k in rest.size(): _rank[rest[k]] = k
	if on.any(func(f: Ronin) -> bool: return f.state == "attack") or men.any(func(f: Ronin) -> bool: return f.alive() and f.draw > 0.0): return
	if on.size() == 1: next = on[0]; return
	if next and (not next in on or not _able(next)): next = null
	# somebody is in his way, or the hero walks away from him: another one may
	_had += dt
	if next and _had > next.rules.data.ring.patience: _went[next] = _clock; next = null
	if next == null and _still <= 0.0:
		# near, but above all not the same one again
		var best := INF
		for f in on:
			if not _able(f): continue
			var c := _far(f) * .6 + (0.0 if open(f) else 2.0) + 4.0 * maxf(0.0, 1.0 - (_clock - _went.get(f, -99.0)) / 12.0)
			if c < best: best = c; next = f
		_had = 0.0
		if next: next._think = randf_range(.5, .85); next.guard = false; next.fx.sound("grunt", -13.0)


func _far(f: Ronin) -> float:
	return f.position.distance_to(f.hero.position)


func _able(f: Ronin) -> bool:
	var d := f.position - f.hero.position
	return f.state == "stalk" and absf(wrapf(atan2(d.x, d.z) - look, -PI, PI)) < 1.1 and d.length() < 8.0


## One threat at a time: an arrow counts as a blow. An archer has to wait longer for his next turn.
func may(f: Ronin) -> bool:
	if men.any(func(q: Ronin) -> bool: return q != f and q.alive() and (q.draw > 0.0 or q.state == "attack")): return false
	if f.mounted: return _still <= 1.2 # his blow is still that far off
	return f == next if f.kind != "archer" else _still <= 0.0 and _clock - _went.get(f, -99.0) > 5.0


## How much further out than his weapon wants him he waits for his turn
func out(f: Ronin) -> float:
	return 0.0 if f == next else .8 + .9 * minf(2.0, _rank.get(f, 1))


func done(f: Ronin) -> void:
	_went[f] = _clock
	_still = (maxf(1.0, 1.9 - .03 * late) + randf() * .8) * f.rules.data.modes[f.rules.mode].think
	if f == next: next = null


## He has just been cut: time to get his feet under him
func mercy() -> void:
	_still = maxf(_still, 1.7)


## A friend is dead: they give ground for a moment
func mourn(dead: Ronin) -> void:
	_still = maxf(_still, .9)
	for f in men:
		if f != dead and f.alive() and f.state == "stalk" and _far(f) < 9.0: f.shy = randf_range(.5, 1.1)


## Which way round the hero he has to go to have room beside him: 1 the way angles grow, -1 the other, 0 he stands well.
## `ring` in assets/data/fight.json: the angle they keep between them, the arc they all share, and how far to the side of the picture one may stand
func room(f: Ronin) -> float:
	var R: Dictionary = f.rules.data.ring; var on := men.filter(func(q: Ronin) -> bool: return q.alive() and q.state != "wait" and not q.mounted and q.kind != "archer" and _far(q) < 9.0)
	var gap := minf(R.gap, R.arc / maxf(1.0, on.size() - 1)); var mine := _round(f); var o := 0.0
	for q: Ronin in on:
		if q == f: continue
		var a := wrapf(mine - _round(q), -PI, PI)
		if absf(a) < .02: a = .02 if men.find(f) > men.find(q) else -.02
		if absf(a) < gap: o += signf(a) * (1.0 - absf(a) / gap)
	# he does not go out of the picture for it, and comes back into it when he is far out
	var off := wrapf(mine - look, -PI, PI)
	if absf(off) > R.sight and o * off >= 0.0: o = -signf(off) * clampf((absf(off) - R.sight - .3) * 2.0, 0.0, .6)
	return clampf(o, -1.0, 1.0)


## Whether none of his friends stands between him and the hero
func open(f: Ronin) -> bool:
	var to := f.hero.position - f.position; to.y = 0.0; var l := to.length(); var way := to / maxf(l, .01)
	return not men.any(func(q: Ronin) -> bool:
		if q == f or not q.alive() or q.state == "wait": return false
		var d := q.position - f.position; var on := d.dot(way); return on > 0.0 and on < l and Vector2(d.x - way.x * on, d.z - way.z * on).length() < f.rules.data.ring.lane)


func _round(f: Ronin) -> float:
	var d := f.position - f.hero.position; return atan2(d.x, d.z)


## They do not walk through each other
func apart(f: Ronin) -> Vector3:
	var o := Vector3.ZERO
	for q in men:
		if q == f or not q.alive() or q.state == "wait": continue
		var d := f.position - q.position; d.y = 0; var l := d.length()
		if l < 1.3 and l > .001: o += d / l * (1.3 - l) * 4.0
	return o
