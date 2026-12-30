class_name WornHat
extends LoosePoints
## A wide hat on a cord. It goes where the head goes, until its brim is pushed by the ground, a wall or
## somebody who lies there. A push onto the crown only presses it on; any other shoves it off his head.

const RIM := 6

var at: Transform3D                     ## where it is, in the world; while it is worn, where the head is
var worn := true
var heap: Array[PackedVector3Array] = [] ## bodies it can come to lie on, his own among them

var _own := PackedVector3Array()        # the same points as the head sees them
var _wide: float
var _age := 0.0


## `wide`: from the middle to the brim. `brim`, `top`: how high these are, seen from the head's own middle
func _init(head: Transform3D, wide: float, brim: float, top: float, ground: Callable, wall: Callable) -> void:
	at = head; _wide = wide; grip = .8
	for k in RIM: _own.append(Vector3(cos(TAU * k / RIM) * wide, brim, sin(TAU * k / RIM) * wide))
	_own.append(Vector3(0, top, 0))
	points = head * _own
	for k in RIM + 1: _heft.append(1.0); _thick.append(.012)
	for a in RIM + 1: for b in range(a + 1, RIM + 1): _link(a, b)
	_set_out(ground, wall)


func tick(dt: float, head: Transform3D) -> void:
	if resting or dt <= 0.0: return
	if worn: _wear(dt, head); return
	_left = minf(_left + dt, .1); _feel()
	while _left >= STEP: _left -= STEP; _step()
	_draw(_left / STEP)


func _wear(dt: float, head: Transform3D) -> void:
	var was := points; points = head * _own; at = head; _feel()
	for k in RIM:
		for side in [false, true]:
			if _sunk(points, k, side) > .05: _shove(was, dt, _side_up[k] if side else _floor_up[k]); return
		for o in heap.slice(1):
			for limb: Array in LivingBody.LIMBS:
				var off := points[k] - Geometry3D.get_closest_point_to_segment(points[k], o[limb[0]], o[limb[1]])
				if off.length() < limb[2] - .04: _shove(was, dt, off.normalized()); return


## Pushed along n: does the cord hold?
func _shove(was: PackedVector3Array, dt: float, n: Vector3) -> void:
	var up := at.basis.y.normalized()
	if n.dot(up) < -.5: return
	worn = false; _last = points.duplicate()
	for k in points.size(): _v[k] = ((points[k] - was[k]) / dt).limit_length(3.0) * .5 + up * .35 + n * .35


func _step() -> void:
	var p := points; _last = p.duplicate(); var was := p.duplicate(); _age += STEP
	for k in p.size(): var u := _v[k] * (1.0 - 2.4 * STEP); u.y -= 9.81 * STEP; p[k] += u * STEP
	_off_him(p); _hold(p); _touch(p, was)
	var fast := 0.0
	for k in p.size(): _v[k] = (p[k] - was[k]) / STEP; fast = maxf(fast, _v[k].length_squared())
	_still = _still + STEP if fast < .012 else 0.0
	if _still > .25 or _age > 8.0: resting = true


## Straw does not go through a man
func _off_him(p: PackedVector3Array) -> void:
	var mid := Vector3.ZERO
	for k in RIM: mid += p[k] / RIM
	var up := (p[RIM] - mid).normalized(); mid = mid.lerp(p[RIM], .4); var most := Vector3.ZERO
	for o in heap:
		for k in LivingBody.TIP:
			var d := o[k] - mid
			if d.length_squared() > .25: continue
			var h := d.dot(up); var room := LivingBody.THICK[k] * .9
			if absf(h) >= room or (d - up * h).length() > _wide: continue
			var by := up * (h - room if h > 0.0 else h + room)
			if by.length_squared() > most.length_squared(): most = by
	for i in p.size(): p[i] += most.limit_length(.003)


func _draw(on: float) -> void:
	var p := points.duplicate(); var mid := Vector3.ZERO
	for k in p.size(): p[k] = _last[k].lerp(points[k], on)
	for k in RIM: mid += p[k] / RIM
	var y := (p[RIM] - mid).normalized(); var x := p[0] - p[RIM / 2]; x = (x - y * x.dot(y)).normalized()
	var b := Basis(x, y, x.cross(y)); at = Transform3D(b, p[RIM] - b * _own[RIM])
