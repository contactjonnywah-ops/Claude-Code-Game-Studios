class_name Grove
extends Node3D
## Every plant of a valley out of one small store. The valley knows a place for each of its hundred thousand
## plants; only as many are made as the player can see at once. When he walks or turns, the same plants are
## set out again on the places that came into view. What is behind him, too far off or hidden by a hill is not there.
## Which places those are is worked out beside the game, on the other cores, while a picture is drawn, and used for the next one.

const SPOT := 6.0          ## metres: grass is set out in squares of this size
const STRIDE := 16         ## numbers for each plant: where it stands (12), and its own four
const AGAIN := 3.0         ## metres he walks until the far away places are looked at again
const SPARE := .4          ## metres, and share of the distance, that are set out beyond the edge of the picture
const SPARE_FAR := .08
const SUDDEN := .06        ## radians: when he has turned further than this between two pictures, the game waits for it
const SHADE := 18.0        ## metres: shadows are cast square by square of this size, so that each shadow picture draws only its own
const HILLS := 4           ## how many places of each kind are looked at behind hills for each picture
const HILL_FROM := 22.0    ## metres: nothing nearer is looked for behind a hill
const HILL_OVER := 1.5     ## metres the eye and the plant are taken to be higher than they are


## One kind of plant: its places, and the few plants there are of it
class Kind:
	var name := ""
	var at := PackedVector3Array()              ## the middle of each place
	var wide := PackedFloat32Array()            ## and how far its plants reach from there
	var data: Array[PackedFloat32Array] = []
	var n := PackedInt32Array()
	var hid := PackedByteArray()
	var reach := 0.0                            ## metres: seen up to
	var split := 0.0                            ## metres: the simple shape from here on
	var thin := 0.0                             ## metres: every leaf is drawn up to here
	var grass := false
	var sets: Array[MultiMeshInstance3D] = []   ## one for each shape, from near to far
	var shares := PackedFloat32Array()          ## the share of leaves each of these shapes still has
	var dark: Material
	var shadow: Mesh                            ## what casts the shadows
	var shades := {}                            ## and who casts them: a square of plants that are never seen themselves
	var close := PackedInt32Array()             ## places that can be in sight from about here, nearest first
	var out: Array[PackedInt32Array] = []       ## what is set out now: place and number, for each shape
	var changed := true
	var next: Array[PackedFloat32Array] = []    ## the plants as they will stand in the next picture, for each shape that changes
	var many := PackedInt32Array()              ## and how many those are; -1: as they are
	var _hill := 0


	## Adds a place with its plants; `size` is how far one reaches from its foot, `tall` how high
	func place(plants: PackedFloat32Array, size: float, tall: float) -> void:
		var box := AABB(Vector3(plants[3], plants[7], plants[11]), Vector3.ZERO)
		for k in range(STRIDE, plants.size(), STRIDE): box = box.expand(Vector3(plants[k + 3], plants[k + 7], plants[k + 11]))
		box.position -= Vector3(size, 0, size); box.size += Vector3(size * 2.0, tall, size * 2.0)
		at.append(box.get_center()); wide.append(box.size.length() * .5); data.append(plants); n.append(plants.size() / STRIDE); hid.append(0)


	## How many are made of it
	func made() -> int:
		var all := 0
		for s in sets: all += s.multimesh.instance_count
		return all


	## How many of them are in use
	func used() -> int:
		var all := 0
		for s in sets: all += maxi(0, s.multimesh.visible_instance_count)
		return all


var kinds: Array[Kind] = []
var detail := 1.0          ## how many times as far plants show as on a phone
var height := Callable()   ## the ground: metres at x, z

var _from := Vector3.INF
var _was := Transform3D()
var _job := -1
var _eye := Transform3D()
var _planes: Array[Plane] = []
var _moved := false
var _walked := false


## A new kind of plant. `shapes`: from near to far; `shares`: how many of its leaves each has; `shadow`: what casts its shadow, and how that is painted, or nothing
func kind(shapes: Array[Mesh], shares: PackedFloat32Array, paint: Material, shadow: Mesh, dark: Material, reach: float, split: float, thin: float, grass: bool) -> Kind:
	var k := Kind.new(); k.reach = reach; k.split = split; k.thin = thin; k.grass = grass; k.shares = shares; kinds.append(k)
	for i in shapes.size():
		# the near ones are drawn first: what they cover need not be painted
		var p := paint.duplicate() as Material; p.render_priority = -20 + i * 4 + int(not grass)
		k.sets.append(_store(shapes[i], p, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	k.shadow = shadow; k.dark = dark; k.out.resize(k.sets.size()); k.next.resize(k.sets.size()); k.many.resize(k.sets.size()); k.many.fill(-1)
	return k


## Once all places are known: sets up what casts the shadows
func shadows() -> void:
	for k in kinds:
		if not k.shadow: continue
		var squares := {}; var boxes := {}
		for i in k.at.size():
			var q := Vector2i(floori(k.at[i].x / SHADE), floori(k.at[i].z / SHADE)); var box := AABB(k.at[i] - Vector3.ONE * k.wide[i], Vector3.ONE * k.wide[i] * 2.0)
			if not squares.has(q): squares[q] = []; boxes[q] = box
			squares[q].append(i); boxes[q] = boxes[q].merge(box)
		for q: Vector2i in squares:
			var s := _store(k.shadow, k.dark, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY); k.shades[q] = [s, squares[q]]; s.multimesh.custom_aabb = boxes[q]; _shade(k, q)


func _shade(k: Kind, q: Vector2i) -> void:
	var list := PackedInt32Array()
	for i: int in k.shades[q][1]: list.append(i); list.append(k.n[i])
	var all := _plants(k, list); _show(k.shades[q][0], all, all.size() / STRIDE)


## One plant has become another: `to` is the first of its own four numbers
func alter(k: Kind, place: int, plant: int, to: float) -> void:
	_finish()
	k.data[place][plant * STRIDE + 12] = to; k.changed = true
	for q: Vector2i in k.shades:
		if place in k.shades[q][1]: _shade(k, q)


func _store(shape: Mesh, paint: Material, shadow: GeometryInstance3D.ShadowCastingSetting) -> MultiMeshInstance3D:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; m.mesh = shape; m.visible_instance_count = 0
	m.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 300, 1000))
	var i := MultiMeshInstance3D.new(); i.multimesh = m; i.material_override = paint; i.cast_shadow = shadow; i.visible = false; add_child(i)
	return i


## Everything is set out anew at the next look
func again() -> void:
	_finish()
	_from = Vector3.INF
	for k in kinds: k.changed = true


## Sets the plants out for this eye. `planes`: the sides of what it sees, pointing outwards; none: it sees all round
func look(eye: Transform3D, planes: Array[Plane]) -> void:
	_finish()
	var e := eye.origin; var jump := e.distance_to(_from); _walked = jump > AGAIN
	# after a cut to another place nothing is known about the hills there
	if jump > AGAIN * 2.0:
		for k in kinds: k.hid.fill(0)
	if _walked: _from = e
	var sudden := jump > AGAIN * 2.0 or eye.basis.z.angle_to(_was.basis.z) > SUDDEN or eye.basis.y.angle_to(_was.basis.y) > SUDDEN
	_moved = not eye.is_equal_approx(_was); _was = eye; _eye = eye; _planes = planes
	if kinds.is_empty(): return
	_job = WorkerThreadPool.add_group_task(_work, kinds.size(), -1, true, "plants")
	if sudden: _finish()


## On another core: one kind of plant. Nothing here may touch the scene
func _work(i: int) -> void:
	var k := kinds[i]
	if _walked: _near(k, _eye.origin); k.changed = true
	if not k.grass: _hills(k, _eye.origin)
	if _moved or k.changed: _see(k, _eye.origin, _planes)


## Waits for the other cores and puts the plants where they found they belong
func _finish() -> void:
	if _job < 0: return
	WorkerThreadPool.wait_for_group_task_completion(_job); _job = -1
	for k in kinds:
		for s in k.sets.size():
			if k.many[s] >= 0: _show(k.sets[s], k.next[s], k.many[s]); k.many[s] = -1


func _notification(what: int) -> void:
	# never gone while the other cores still work on it
	if what in [NOTIFICATION_EXIT_TREE, NOTIFICATION_PREDELETE] and _job >= 0: WorkerThreadPool.wait_for_group_task_completion(_job); _job = -1


## Which places can be in sight while he is about here, the nearest first: those hide the others
func _near(k: Kind, e: Vector3) -> void:
	var far := k.reach * detail + AGAIN; var order := PackedInt64Array(); var at := k.at; var wide := k.wide
	for i in at.size():
		var d := e.distance_to(at[i]) - wide[i]
		if d < far: order.append((int(maxf(d, 0.0) * 100.0) << 24) | i)
	order.sort(); k.close.resize(order.size())
	for i in order.size(): k.close[i] = order[i] & 0xFFFFFF


func _see(k: Kind, e: Vector3, planes: Array[Plane]) -> void:
	var lists: Array[PackedInt32Array] = []; var reach := k.reach * detail; var split := k.split * detail; var thin := k.thin * detail * 1.1; var shapes := k.sets.size()
	lists.resize(k.out.size())
	# from which distance each shape does
	var from := PackedFloat32Array()
	for s in shapes: from.append(0.0 if s == 0 else split if s == shapes - 1 else minf(split, thin / k.shares[s]))
	for i in k.close:
		var c := k.at[i]; var r := k.wide[i]; var l := e.distance_to(c); var d := maxf(0.0, l - r); var room := r + SPARE + l * SPARE_FAR; var seen := d < reach and not k.hid[i]
		if seen:
			for p in planes:
				if p.distance_to(c) > room: seen = false; break
		if seen:
			var s := shapes - 1
			while s > 0 and d < from[s]: s -= 1
			var n := k.n[i]
			# grass thins out with the distance, a sixteenth at a time
			if k.grass: n = ceili(n * ceilf(clampf((reach - maxf(0.0, l - 6.0)) / (reach * .6), .1, 1.0) * 16.0) / 16.0)
			lists[s].append(i); lists[s].append(n)
	for s in lists.size():
		if not k.changed and lists[s] == k.out[s]: continue
		k.out[s] = lists[s]; k.next[s] = _plants(k, lists[s]); k.many[s] = k.next[s].size() / STRIDE
	k.changed = false


## The plants of these places, one after another
func _plants(k: Kind, list: PackedInt32Array) -> PackedFloat32Array:
	var all := PackedFloat32Array()
	for j in range(0, list.size(), 2):
		var i := list[j]; var n := list[j + 1]
		if n == k.n[i]: all.append_array(k.data[i])
		else: all.append_array(k.data[i].slice(0, n * STRIDE))
	return all


## Puts the plants of one shape there
func _show(node: MultiMeshInstance3D, all: PackedFloat32Array, n: int) -> void:
	node.visible = n > 0; var m := node.multimesh
	if n == 0: m.visible_instance_count = 0; return
	# the store grows until there are enough for the fullest view, and stays that size
	if n > m.instance_count: m.visible_instance_count = 0; m.instance_count = ceili(n * 1.25) + 4
	all.resize(m.instance_count * STRIDE); m.buffer = all; m.visible_instance_count = n


## Looks, a few places each picture, which trees stand behind a hill
func _hills(k: Kind, e: Vector3) -> void:
	if not height.is_valid() or k.close.is_empty(): return
	for q in HILLS:
		k._hill = (k._hill + 1) % k.close.size(); var i := k.close[k._hill]; var was := k.hid[i]; k.hid[i] = int(behind(e, k.at[i], k.wide[i]))
		if k.hid[i] != was: k.changed = true


## Whether a hill hides all of this place from there
func behind(e: Vector3, at: Vector3, wide: float) -> bool:
	var way := Vector2(at.x - e.x, at.z - e.z); var l := way.length()
	if l < HILL_FROM + wide: return false
	var side := Vector2(-way.y, way.x) / l * wide; var top := at.y + wide + HILL_OVER; var eye := e.y + HILL_OVER
	# its middle and both its sides have to be hidden
	for s: float in [0.0, -1.0, 1.0]:
		var hidden := false
		for j in range(1, 9):
			var f := j / 9.0 * (1.0 - wide / l); var x := e.x + (way.x + side.x * s) * f; var z := e.z + (way.y + side.y * s) * f
			if height.call(x, z) > lerpf(eye, top, f): hidden = true; break
		if not hidden: return false
	return true


## The same shape with only the leaves that are still there at this distance
static func fewer(shape: Mesh, share: float) -> Mesh:
	var out := ArrayMesh.new()
	for s in shape.get_surface_count():
		var a := (shape as ArrayMesh).surface_get_arrays(s); var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var old: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(c.size())); var new := PackedInt32Array()
		for i in range(0, old.size(), 3):
			if c[old[i]].a <= share: new.append_array(old.slice(i, i + 3))
		a[Mesh.ARRAY_INDEX] = new
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (shape as ArrayMesh).surface_get_format(s) & (0xF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
	return out


## Sorts plants into squares; those of one square keep their order
static func sorted(all: PackedFloat32Array, from: int, to: int, into: Dictionary) -> void:
	for k in range(from * STRIDE, to * STRIDE, STRIDE):
		var key := Vector2i(floori(all[k + 3] / SPOT), floori(all[k + 11] / SPOT))
		if not into.has(key): into[key] = PackedFloat32Array()
		into[key].append_array(all.slice(k, k + STRIDE))
