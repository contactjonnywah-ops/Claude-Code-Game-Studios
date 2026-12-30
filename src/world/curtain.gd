class_name Curtain
extends MeshInstance3D
## A cloth wall between two poles. A blade opens it where it goes through, and what hangs on nothing any more comes down.

const CELL := .16
const HANG := 2.2   ## metres of cloth
const TOP := 2.4    ## metres from the ground to the rope

var _long := 0.0
var _rise := 0.0
var _nx := 0
var _ny := int(HANG / CELL)
var _whole := PackedByteArray() # a square of cloth no blade has touched
var _gone := PackedByteArray()  # it has come down
var _slits := PackedVector4Array()


## `a` and `b`: where the poles stand on the ground
func _init(a: Vector3, b: Vector3, paint: ShaderMaterial) -> void:
	var way := Vector3(b.x - a.x, 0, b.z - a.z); _long = way.length(); _rise = b.y - a.y; way /= _long
	transform = Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)), a)
	_nx = roundi(_long / CELL); _whole.resize(_nx * _ny); _whole.fill(1); _gone.resize(_nx * _ny); material_override = paint.duplicate(); mesh = _sew(_whole)
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(.035, .035, .035); wood.roughness = .9
	for k in 2:
		var pole := MeshInstance3D.new(); var rod := CylinderMesh.new(); rod.top_radius = .037; rod.bottom_radius = .043; rod.height = TOP + .5; rod.radial_segments = 7; rod.rings = 1
		pole.mesh = rod; pole.material_override = wood; pole.position = Vector3(_long * k, _rise * k + TOP * .5, 0); add_child(pole)


func _at(i: int, j: int) -> Vector3:
	var u := float(i) / _nx
	return Vector3(u * _long, _rise * u + TOP - .37 * u * (1.0 - u) - j * HANG / _ny, 0)


func _sew(which: PackedByteArray) -> Mesh:
	var t := SurfaceTool.new(); t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in which.size():
		if not which[k]: continue
		for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var i := k % _nx + q.x; var j := k / _nx + q.y; var u := float(i) / _nx
			t.set_uv(Vector2(u * _long / HANG, float(j) / _ny)); t.set_uv2(Vector2(sin(u * PI) * sqrt(float(j) / _ny), 0)); t.set_normal(Vector3.BACK); t.add_vertex(_at(i, j))
	return t.commit()


## The blade was at `was` and is at `now` (hilt and point). True when it went through cloth
func tear(was: PackedVector3Array, now: PackedVector3Array) -> bool:
	var back := global_transform.affine_inverse(); var a0 := back * was[0]; var b0 := back * was[1]; var path := PackedVector2Array()
	for k in 9:
		var a := back * was[0].lerp(now[0], k / 8.0); var b := back * was[1].lerp(now[1], k / 8.0)
		if (a.z < 0.0) != (b.z < 0.0): path.append(_down(a.lerp(b, a.z / (a.z - b.z))))
		elif (a0.z < 0.0) != (a.z < 0.0) and (b0.z < 0.0) != (b.z < 0.0): # it goes through with its whole length at once
			for q in 9: path.append(_down(a.lerp(b, q / 8.0)))
		a0 = a; b0 = b
	var hit := false
	for p in path:
		if p.x < 0.0 or p.x >= _long or p.y < 0.0 or p.y >= HANG: continue
		var q := int(p.y / HANG * _ny) * _nx + int(p.x / _long * _nx)
		_whole[q] = 0; hit = true
	if not hit: return false
	_slits.append(Vector4(path[0].x, path[0].y, path[-1].x, path[-1].y)); if _slits.size() > 32: _slits.remove_at(0)
	material_override.set_shader_parameter("slits", _slits); material_override.set_shader_parameter("many", _slits.size()); _drop()
	return true


## Metres along the cloth and down from the rope
func _down(p: Vector3) -> Vector2:
	var u := clampf(p.x / _long, 0.0, 1.0)
	return Vector2(p.x, _rise * u + TOP - .37 * u * (1.0 - u) - p.y)


## How many squares hang untouched
func left() -> int:
	return _whole.count(1)


func _drop() -> void:
	var held := PackedByteArray(); held.resize(_whole.size()); var next: Array[int] = []
	for i in _nx:
		if _whole[i]: held[i] = 1; next.append(i)
	while next:
		var k: int = next.pop_back(); var i := k % _nx
		for q: int in [k - _nx, k + _nx, k - 1 if i > 0 else -1, k + 1 if i < _nx - 1 else -1]:
			if q >= 0 and q < _whole.size() and _whole[q] and not held[q]: held[q] = 1; next.append(q)
	# squares the blade touched stay with what still hangs: the slit itself is drawn
	var off := PackedByteArray(); off.resize(_whole.size()); var hangs := held.duplicate()
	for k in off.size():
		off[k] = int(_whole[k] and not held[k])
		if not _whole[k] and not _gone[k]: hangs[k] = int(k < _nx or hangs[k - _nx] or held[k - 1] or held[mini(k + 1, off.size() - 1)])
		_gone[k] = int(not hangs[k])
	_whole = held; mesh = _sew(hangs) if hangs.has(1) else null
	if not off.has(1) or not is_inside_tree(): return
	var rag := MeshInstance3D.new(); rag.mesh = _sew(off); rag.material_override = material_override.duplicate(); rag.material_override.set_shader_parameter("hung", 0.0); add_child(rag)
	var t := rag.create_tween().set_parallel(); t.tween_property(rag, "scale:y", .03, .6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); t.tween_property(rag, "rotation:x", .15, .6); t.tween_property(rag, "position:y", .03, .6)
