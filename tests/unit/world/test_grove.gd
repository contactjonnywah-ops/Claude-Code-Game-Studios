extends RefCounted
## What the store of plants promises. A test gives back what is wrong, or nothing.

const EYE := Vector3(0, 2, 0)


## A field of one plant for each two metres, 60 m wide
func _field(grass := false) -> Grove:
	var g := Grove.new(); var box := BoxMesh.new(); var k := g.kind([box, box] as Array[Mesh], PackedFloat32Array([1.0, .5]), StandardMaterial3D.new(), box, StandardMaterial3D.new(), 40.0, 10.0, 5.0, grass)
	var all := PackedFloat32Array()
	for x in range(-30, 30, 2):
		for z in range(-30, 30, 2): all.append_array([1, 0, 0, x + .5, 0, 1, 0, 0, 0, 0, 1, z + .5, x, z, 0, 0])
	var squares := {}; Grove.sorted(all, 0, all.size() / 16, squares)
	for q: Vector2i in squares: k.place(squares[q], .5, 1.0)
	g.shadows(); return g


## The sides of a picture a right angle wide, looking along `yaw`
func _sides(yaw: float) -> Array[Plane]:
	var out: Array[Plane] = []
	for s: float in [-1.0, 1.0]: out.append(Plane(Vector3(sin(yaw + s * 3.0 * PI / 4.0), 0, cos(yaw + s * 3.0 * PI / 4.0)), EYE))
	return out


func _look(g: Grove, yaw: float) -> void:
	g.look(Transform3D(Basis(Vector3.UP, yaw), EYE), _sides(yaw)); g._finish()


## Where its plants stand now
func _set_out(g: Grove) -> Dictionary:
	var out := {}
	for s in g.kinds[0].sets:
		var m := s.multimesh; var b := m.buffer
		for i in m.visible_instance_count: out[Vector2(b[i * 16 + 3], b[i * 16 + 11])] = true
	return out


func test_all_that_is_in_sight_is_there() -> String:
	var g := _field(); var wrong := ""
	for turn in 8:
		_look(g, turn * .8); var there := _set_out(g)
		for x in range(-30, 30, 2):
			for z in range(-30, 30, 2):
				var at := Vector3(x + .5, 0, z + .5); var seen := Vector2(at.x, at.z).length() < 36.0
				for p in _sides(turn * .8): seen = seen and p.distance_to(at) < 0.0
				if seen and not there.has(Vector2(at.x, at.z)): wrong = "turned %d: nothing at %s" % [turn, at]
	g.free(); return wrong


func test_few_are_made_and_they_are_used_again() -> String:
	var g := _field(); var k := g.kinds[0]; _look(g, 0.0); var first := _set_out(g)
	for turn in 20: _look(g, turn * .37)
	var made := k.made(); _look(g, PI); var behind := _set_out(g)
	for turn in 40: _look(g, turn * .37)
	_look(g, 0.0); var again := _set_out(g); var wrong := ""
	if made >= 900: wrong = "%d are made for 900 places" % made
	elif k.made() != made: wrong = "more are made each time he turns: %d, then %d" % [made, k.made()]
	elif first.keys().filter(func(p: Vector2) -> bool: return behind.has(p)).size() > first.size() / 3: wrong = "what was before him stays there when he turns round"
	elif again != first: wrong = "they stand elsewhere when he looks back"
	g.free(); return wrong


func test_a_hill_hides_what_is_behind_it() -> String:
	var g := Grove.new(); g.height = func(x: float, _z: float) -> float: return 20.0 if absf(x - 20.0) < 6.0 else 0.0
	var a := g.behind(EYE, Vector3(45, 3, 0), 4.0); var b := g.behind(EYE, Vector3(-45, 3, 0), 4.0); var c := g.behind(EYE, Vector3(45, 90, 0), 4.0); g.free()
	return "" if [a, b, c] == [true, false, false] else "behind, before, and taller than the hill: %s" % [[a, b, c]]


func test_a_cut_plant_is_cut_in_the_shadow_too() -> String:
	var g := _field(); _look(g, 0.0); var k := g.kinds[0]; var i := k.out[0][0]; g.alter(k, i, 0, 77.0); _look(g, 0.0)
	var found := 0
	for s: Array in k.shades.values():
		var b: PackedFloat32Array = s[0].multimesh.buffer
		for n in range(12, b.size(), 16): found += int(b[n] == 77.0)
	for s in k.sets:
		var b := s.multimesh.buffer
		for n in s.multimesh.visible_instance_count: found += int(b[n * 16 + 12] == 77.0)
	g.free(); return "" if found == 2 else "%d of 2 know of it" % found
