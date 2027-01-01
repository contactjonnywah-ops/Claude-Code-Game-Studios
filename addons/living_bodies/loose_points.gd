class_name LoosePoints
extends RefCounted
## Points of different weight, held together by the lengths between them, that meet the ground and walls.
## LivingBody and WornHat are made of them.

enum { SAME, LEAST, MOST }

const STEP := 1.0 / 180.0

var points := PackedVector3Array()      ## where they are, in the world
var resting := false
var grip := 1.1                         ## 1: slides on slopes of more than 45 degrees
var slides := 1.0                       ## below 1: limp, and sliding further than his grip has it
var bounce := 0.0                       ## how much of its speed a point keeps that hits something hard

var step := .15                        ## metres: what rises more than that within twelve centimetres is a step, and no slope; on a cliff nothing is
var asks_from := Callable()             ## asks_from(y): told before it asks for the ground and walls of a point at that height, where one place lies over another

var _heft := PackedFloat32Array()
var _thick := PackedFloat32Array()
var _ground: Callable
var _wall: Callable
var _v := PackedVector3Array()
var _last := PackedVector3Array()
var _a := PackedInt32Array()
var _b := PackedInt32Array()
var _how := PackedInt32Array()
var _long := PackedFloat32Array()
var _soft := PackedFloat32Array()       # 0: stiff; else how firmly muscles hold it
var _floor_at := PackedVector3Array()
var _floor_up := PackedVector3Array()
var _side_at := PackedVector3Array()
var _side_up := PackedVector3Array()
var _left := 0.0
var _still := 0.0


func _set_out(ground: Callable, wall: Callable) -> void:
	_ground = ground; _wall = wall; _last = points.duplicate()
	for q in [_v, _floor_at, _floor_up, _side_at, _side_up]: q.resize(points.size())


func _link(a: int, b: int, how := SAME, long := -1.0, soft := 0.0) -> void:
	var l := points[a].distance_to(points[b])
	# nobody is torn out of the pose he was in
	if how == LEAST: l = minf(l, long)
	elif how == MOST: l = maxf(l, long)
	_a.append(a); _b.append(b); _how.append(how); _long.append(l); _soft.append(soft)


## Where the ground and the walls are around each point, once a picture
func _feel() -> void:
	for k in points.size():
		var p := points[k]
		if asks_from.is_valid(): asks_from.call(p.y)
		var y: float = _ground.call(p.x, p.z)
		_floor_at[k] = Vector3(p.x, y, p.z)
		# which way the ground leans matters only to what is near it
		_floor_up[k] = Vector3(_falls(y, p, .12, 0), .12, _falls(y, p, 0, .12)).normalized() if p.y - y < .45 else Vector3.UP
		var w: float = _wall.call(p.x, p.z); _side_up[k] = Vector3.ZERO
		if w > .8: continue
		var n := Vector3(_wall.call(p.x + .1, p.z) - _wall.call(p.x - .1, p.z), 0, _wall.call(p.x, p.z + .1) - _wall.call(p.x, p.z - .1))
		if n.length_squared() > 1e-6: _side_up[k] = n.normalized(); _side_at[k] = p - _side_up[k] * w


## How much lower the ground is over there. The edge of a step is not a slope: it holds him up, it does not push him off
func _falls(y: float, p: Vector3, x: float, z: float) -> float:
	var by: float = y - _ground.call(p.x + x, p.z + z)
	if absf(by) > step: by = _ground.call(p.x - x, p.z - z) - y
	return by if absf(by) <= step else 0.0


## How deep a point is in the ground (or the wall), below zero when it is not
func _sunk(p: PackedVector3Array, k: int, side := false) -> float:
	if side: return _thick[k] - (p[k] - _side_at[k]).dot(_side_up[k]) if _side_up[k] != Vector3.ZERO else -1.0
	return _thick[k] - (p[k] - _floor_at[k]).dot(_floor_up[k])


## Puts the lengths right. `tone`: what is left in the muscles
func _hold(p: PackedVector3Array, tone := 0.0) -> void:
	for pass_ in 3:
		for c in _a.size():
			var k := 1.0
			if _soft[c] > 0.0:
				if pass_ or tone < .02: continue
				k = 1.0 - exp(-_soft[c] * tone * STEP)
			var a := _a[c]; var b := _b[c]; var d := p[b] - p[a]; var l := d.length(); var off := l - _long[c]
			if l < 1e-5 or _how[c] == LEAST and off >= 0.0 or _how[c] == MOST and off <= 0.0: continue
			var s := _heft[b] / (_heft[a] + _heft[b]); d *= off / l * k
			p[a] += d * s; p[b] -= d * (1.0 - s)


## Out of what he sank into, without a bounce; the harder it presses, the less he slides
func _press(p: PackedVector3Array, was: PackedVector3Array, k: int, n: Vector3, deep: float) -> void:
	var hard := -(p[k] - was[k]).dot(n); p[k] += n * deep
	var go := p[k] - was[k]; go -= n * go.dot(n)
	was[k] = p[k] - go * (1.0 - minf(1.0, grip * slides * deep / maxf(go.length(), 1e-7)))
	if bounce > 0.0 and hard > STEP: was[k] -= n * hard * bounce


## Ground and walls. Gives back the first of the points that touched, or their number
func _touch(p: PackedVector3Array, was: PackedVector3Array) -> int:
	var first := p.size()
	for k in p.size():
		var in_ := _sunk(p, k)
		if in_ > 0.0: _press(p, was, k, _floor_up[k], in_); first = mini(first, k)
		in_ = _sunk(p, k, true)
		if in_ > 0.0: _press(p, was, k, _side_up[k], in_)
	return first
