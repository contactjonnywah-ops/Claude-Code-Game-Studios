class_name LooseLimb
extends LoosePoints
## A part that has come off: it drops, rolls and comes to rest like any other thing.

var bones: Array[int] = []              ## which points of LivingBody these were
var limb := 0                           ## see LimbSense.NAMES
var level := 0


## `from`: the points of `body` it is made of, from the cut outwards. `push`: metres a second
func _init(body: LivingBody, from: Array[int], push: Vector3, ground: Callable, wall: Callable) -> void:
	bones = from
	for k in from: points.append(body.points[k]); _heft.append(LivingBody.HEFT[k]); _thick.append(LivingBody.THICK[k])
	_set_out(ground, wall)
	for k in from.size(): _v[k] = body._v[from[k]] + push * (1.0 - .35 * k)
	for k in from.size() - 1: _link(k, k + 1)
	for k in from.size() - 2: _link(k, k + 2, LEAST, points[k].distance_to(points[k + 2]) * .8)


## Goes on by `dt` seconds
func tick(dt: float) -> void:
	if resting: return
	_left = minf(_left + dt, .1); _feel()
	while _left >= STEP:
		_left -= STEP; _last = points.duplicate(); var fast := 0.0
		for k in points.size(): _v[k] = (_v[k] + Vector3.DOWN * 9.81 * STEP) * exp(-1.2 * STEP); points[k] += _v[k] * STEP
		_hold(points); var down := _touch(points, _last) < points.size()
		for k in points.size(): _v[k] = (points[k] - _last[k]) / STEP; fast = maxf(fast, _v[k].length())
		_still = _still + STEP if fast < .12 and down else 0.0
		if _still > .3: resting = true; return
