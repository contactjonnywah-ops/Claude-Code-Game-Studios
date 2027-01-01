extends SceneTree
## Puts a person made with Meshy (a GLB with a Mixamo skeleton) into the body of one of the game's figures, so that every recorded
## movement works on him. What the old figure carries, and his hat, stay.
## godot --headless --path . -s tools/paper-crane-export/meshy.gd -- assets/models/isaku.glb hero lying
## "hatless" after the GLB: what he has on his head is his own, and the straw hat of the old figure goes

## where the joints of the game's figures are in their rest pose, by part: the same list as J in figure.gdshader
const J: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3(0, .71, .02), Vector3(.19, .46, 0), Vector3(-.19, .46, 0), Vector3(.422, .286, 0), Vector3(-.422, .286, 0), Vector3(.10, -.03, 0), Vector3(-.10, -.03, 0), Vector3(.128, -.459, .012), Vector3(-.128, -.459, .012), Vector3.ZERO, Vector3.ZERO, Vector3(.638, .124, 0), Vector3(-.638, .124, 0), Vector3(.150, -.888, 0), Vector3(-.150, -.888, 0)]
const GIRTH := .90           ## how thick he is compared with the model
const TOP := .865            ## the top of his head, above the hips
const HEAD := .84
const SOLE := -.957
const TEXTURED := 50.0       ## the number of this surface in figure.gdshader
const CURL := 1.15           ## each joint of a finger, radians: a fist round the hilt
const LOOSE: Array[float] = [.30, .42, .28] ## and of a hand that holds nothing


func _initialize() -> void:
	var args := OS.get_cmdline_user_args(); var st := GLTFState.new(); var doc := GLTFDocument.new()
	if doc.append_from_file(args[0], st) != OK: printerr("cannot read ", args[0]); quit(1); return
	var scene := doc.generate_scene(st); var him: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]; var bones: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var body := _fit(him, bones)
	for who in args.slice(1): if who != "hatless": _dress(body, who, "hatless" in args)
	scene.free(); quit()


## Which part of the game's figure a bone belongs to; -1 is half chest, half head, -2 half hips, half chest
static func _part(n: String, up: String) -> int:
	var q := n.trim_prefix("mixamorig_").trim_prefix("mixamorig:")
	if q.begins_with("Bone"): return _part(up, "")   # helpers that spread a twist go with the bone they hang on
	var e := 0 if q.begins_with("Left") else 1; q = q.trim_prefix("Left").trim_prefix("Right")
	if q.begins_with("Hand"): return 13 + e
	return { "Hips": 0, "Spine": -2, "Spine1": 1, "Spine2": 1, "Shoulder": 1, "Neck": -1, "Head": 2, "Arm": 3 + e, "ForeArm": 5 + e, "UpLeg": 7 + e, "Leg": 9 + e, "Foot": 15 + e, "ToeBase": 15 + e }[q]


## From a bone of the model to a bone of the game: turned, stretched to its length
static func _bone(a: Vector3, b: Vector3, to: Vector3, to_b: Vector3) -> Transform3D:
	var u := (b - a).normalized(); var w := (to_b - to).normalized(); var long := to.distance_to(to_b) / a.distance_to(b)
	var turn := Basis(Quaternion(u, w))
	# x + (long / girth - 1) u (u . x), times the girth
	var s := Basis(Vector3.RIGHT + u * u.x * (long / GIRTH - 1.0), Vector3.UP + u * u.y * (long / GIRTH - 1.0), Vector3.BACK + u * u.z * (long / GIRTH - 1.0))
	var m := turn * s.scaled(Vector3.ONE * GIRTH); return Transform3D(m, to - m * a)


func _fit(him: MeshInstance3D, bones: Skeleton3D) -> Dictionary:
	var a := him.mesh.surface_get_arrays(0); var at := {}; var rest: Array[Transform3D] = []
	for k in bones.get_bone_count(): rest.append(bones.get_bone_global_rest(k)); at[bones.get_bone_name(k).trim_prefix("mixamorig_").trim_prefix("mixamorig:")] = rest[k].origin
	var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var B: PackedInt32Array = a[Mesh.ARRAY_BONES]; var each := B.size() / P.size()
	var box := him.mesh.get_aabb(); var high := box.end.y; var hips: Vector3 = at.Hips
	# two shapes of the hands: closed round a sword, and as they hang when they hold nothing
	var bent := _hands(bones, rest, at, [CURL, CURL, CURL], 0.0, true); var idle := _hands(bones, rest, at, LOOSE, .09, false)
	# the movements hold a sword through the middle of the hand, blade side forward: his closed fingers go round that point, not his wrist
	var held: Array[Transform3D] = []; var wrist: Array[Vector3] = []
	for e in 2:
		var s: String = ["Left", "Right"][e]; var arc := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		for n in 3: for finger: String in ["Index", "Middle", "Ring", "Pinky"]: arc[n] += bent[_find(bones, "%sHand%s%d" % [s, finger, n + 1])].origin / 4.0
		var z: Vector3 = (at[s + "HandIndex1"] - at[s + "HandPinky1"]).normalized(); var x: Vector3 = at[s + "HandMiddle1"] - at[s + "Hand"]; x = (x - z * x.dot(z)).normalized(); var way := (J[13 + e] - J[5 + e]).normalized()
		var h := (Basis(way, Vector3.BACK.cross(way), Vector3.BACK) * Basis(x, z.cross(x), z).transposed()).scaled(Vector3.ONE * GIRTH)
		held.append(Transform3D(h, J[13 + e] - h * _middle(arc[0], arc[1], arc[2]))); wrist.append(held[e] * at[s + "Hand"])
	# where each part goes
	var to: Array[Transform3D] = []; to.resize(18); var chest: float = J[3].y / (at.LeftArm.y - hips.y); var trunk := Basis.from_scale(Vector3(GIRTH, chest, GIRTH)); to[0] = Transform3D(trunk, -(trunk * hips)); to[1] = to[0]
	to[2] = Transform3D(Basis.from_scale(Vector3.ONE * HEAD), Vector3(0, TOP - high * HEAD, .015 - at.Head.z * HEAD))
	for e in 2:
		var s: String = ["Left", "Right"][e]
		to[3 + e] = _bone(at[s + "Arm"], at[s + "ForeArm"], J[3 + e], J[5 + e]); to[5 + e] = _bone(at[s + "ForeArm"], at[s + "Hand"], J[5 + e], wrist[e]); to[13 + e] = held[e]
		to[7 + e] = _bone(at[s + "UpLeg"], at[s + "Leg"], J[7 + e], J[9 + e]); to[9 + e] = _bone(at[s + "Leg"], at[s + "Foot"], J[9 + e], J[15 + e])
		var f := Basis.from_scale(Vector3(GIRTH, (J[15].y - SOLE) / (at[s + "Foot"].y - box.position.y), GIRTH)); to[15 + e] = Transform3D(f, J[15 + e] - f * at[s + "Foot"])
	var part: Array[int] = []; var skin := him.skin; var of: Array[int] = []; var bend: Array[Transform3D] = []; var other: Array[Transform3D] = []
	for k in skin.get_bind_count():
		var b := skin.get_bind_bone(k); if b < 0: b = bones.find_bone(skin.get_bind_name(k))
		var up := bones.get_bone_parent(b); part.append(_part(bones.get_bone_name(b), bones.get_bone_name(up) if up >= 0 else "")); of.append(b); bend.append(bent[b] * rest[b].affine_inverse()); other.append(idle[b] * rest[b].affine_inverse())
	var o := { p = PackedVector3Array(), n = PackedVector3Array(), uv2 = a[Mesh.ARRAY_TEX_UV], uv = PackedVector2Array(), c = PackedColorArray(), b = PackedByteArray(), w = PackedByteArray(), i = a[Mesh.ARRAY_INDEX], d = PackedFloat32Array(), dn = PackedFloat32Array() }
	for v in P.size():
		var share := {}; var p := Vector3.ZERO; var n := Vector3.ZERO; var all := 0.0; var p2 := Vector3.ZERO; var n2 := Vector3.ZERO
		for k in each:
			var w := W[v * each + k]; if w <= 0.0: continue
			var s := B[v * each + k]; all += w
			var q := part[s]; var two: Array = [[1, .5], [2, .5]] if q == -1 else [[0, .5], [1, .5]] if q == -2 else [[q, 1.0]]
			for t: Array in two:
				var T: Transform3D = to[t[0]] * bend[s]; share[t[0]] = share.get(t[0], 0.0) + w * t[1]; p += T * P[v] * w * t[1]; n += T.basis.inverse().transposed() * N[v] * w * t[1]
				T = to[t[0]] * other[s]; p2 += T * P[v] * w * t[1]; n2 += T.basis.inverse().transposed() * N[v] * w * t[1]
		o.p.append(p / all); o.n.append(n.normalized()); o.uv.append(Vector2(TEXTURED, float(share.get(2, 0.0) > .5 * all))); 
		for k in 3: o.d.append((p2 - p)[k] / all); o.dn.append((n2.normalized() - n.normalized())[k])
		# how much of the turn of his hand this point takes along: nothing at the shoulder, all of it at the wrist
		var e := 0 if p.x > 0.0 else 1; var arm := J[13 + e] - J[3 + e]; var on: float = (share.get(3 + e, 0.0) + share.get(5 + e, 0.0) + share.get(13 + e, 0.0)) / all
		var far := clampf(((p / all - J[3 + e]).dot(arm) / arm.length_squared() - .12) / ((wrist[e] - J[3 + e]).dot(arm) / arm.length_squared() - .12), 0.0, 1.0)
		o.c.append(Color(1, 0, 1.0 if share.get(13 + e, 0.0) > .5 * all else far * on))
		var most: Array = share.keys(); most.sort_custom(func(x: int, y: int) -> bool: return share[x] > share[y]); most.resize(4)
		for k in 4: o.b.append(most[k] if most[k] != null else 0); o.w.append(roundi(255.0 * share[most[k]] / all) if most[k] != null else 0)
	var whole := AABB(o.p[0], Vector3.ZERO)
	for p: Vector3 in o.p: whole = whole.expand(p)
	print("he stands ", whole.position, " to ", whole.end); return o


## The skeleton with its fingers bent: `curl` for the three joints of each, `more` for every finger further from the thumb.
## `round`: the thumb reaches round to meet them, else it lies beside them
static func _hands(bones: Skeleton3D, rest: Array[Transform3D], at: Dictionary, curl: Array, more: float, round: bool) -> Array[Transform3D]:
	var o: Array[Transform3D] = rest.duplicate()
	for side: String in ["Left", "Right"]:
		var z: Vector3 = (at[side + "HandIndex1"] - at[side + "HandPinky1"]).normalized(); var along: Vector3 = (at[side + "HandMiddle1"] - at[side + "Hand"]).normalized(); var axis := z
		if axis.cross(along).dot(Vector3(-signf(along.x), -.6, 0)) < 0.0: axis = -axis
		var fingers := ["Index", "Middle", "Ring", "Pinky"]
		for f in 4: for n in 3: _turn(bones, o, side + "Hand" + fingers[f], n + 1, axis, curl[n] + more * f)
		if not round: _turn(bones, o, side + "HandThumb", 2, axis, .25); _turn(bones, o, side + "HandThumb", 3, axis, .2); continue
		var ring := func(n: int) -> Vector3: return o[_find(bones, side + "HandIndex%d" % n)].origin
		var mid := _middle(ring.call(1), ring.call(2), ring.call(3)); var out := axis.cross(along).normalized(); var goal: Vector3 = mid + out * mid.distance_to(ring.call(1)) * 1.15 + along * .008 + z * .016
		for again in 12:
			for n: int in [3, 2, 1]:
				var j := o[_find(bones, side + "HandThumb%d" % n)].origin; var a := o[_find(bones, side + "HandThumb2")].origin; var b := o[_find(bones, side + "HandThumb3")].origin
				var tip := b + (b - a) * .85; var q := Quaternion((tip - j).normalized(), (goal - j).normalized()); var by := minf(q.get_angle(), [.0, .10, .12, .12][n])
				if by > .001: _turn(bones, o, side + "HandThumb", n, q.get_axis().normalized(), by)
	return o


## One joint turns, and takes what hangs on it along
static func _turn(bones: Skeleton3D, o: Array[Transform3D], finger: String, n: int, axis: Vector3, by: float) -> void:
	var pivot := o[_find(bones, "%s%d" % [finger, n])].origin; var turn := Transform3D(Basis(axis, by), Vector3.ZERO); turn.origin = pivot - turn.basis * pivot
	for q in range(n, 4): var k := _find(bones, "%s%d" % [finger, q]); o[k] = turn * o[k]


## The middle of the circle through three points
static func _middle(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var u := b - a; var v := c - a; var n := u.cross(v); return a + (n.cross(u) * v.length_squared() + v.cross(n) * u.length_squared()) / (2.0 * n.length_squared())


static func _find(s: Skeleton3D, n: String) -> int:
	for k in s.get_bone_count(): if s.get_bone_name(k).ends_with(n): return k
	return -1


## The new body and the things the old one carries, as one mesh; and a simple one for shadows and for far away
func _dress(body: Dictionary, who: String, hatless := false) -> void:
	var old: ArrayMesh = load("res://assets/common/%s.res" % who); var low: ArrayMesh = load("res://assets/common/%s_shade.res" % who); var a := old.surface_get_arrays(0); var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var bones: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
	if uv.has(Vector2(TEXTURED, 0)): printerr(who, " has a new body already: take the old file from git first"); return
	var P := PackedVector3Array(body.p); var N := PackedVector3Array(body.n); var U := PackedVector2Array(body.uv); var U2 := PackedVector2Array(body.uv2); var C := PackedColorArray(body.c); var B := PackedByteArray(body.b); var W := PackedByteArray(body.w); var D := PackedFloat32Array(body.d); var DN := PackedFloat32Array(body.dn); var now := {}
	for v in uv.size():
		var k := int(uv[v].x + .5)
		if k < 99 and (hatless or not (bones[v * 4] == 2 and k == 4)): continue # the cord of the hat would look out of his scarf
		now[v] = P.size(); P.append(a[Mesh.ARRAY_VERTEX][v]); N.append(a[Mesh.ARRAY_NORMAL][v]); U.append(uv[v]); U2.append(Vector2.ZERO); C.append(a[Mesh.ARRAY_COLOR][v]); B.append_array(bones.slice(v * 4, v * 4 + 4)); W.append_array(a[Mesh.ARRAY_CUSTOM1].slice(v * 4, v * 4 + 4)); D.append_array([0.0, 0.0, 0.0]); DN.append_array([0.0, 0.0, 0.0])
	var things := func(i: PackedInt32Array) -> PackedInt32Array:
		var o := PackedInt32Array()
		for t in range(0, i.size(), 3): if now.has(i[t]) and now.has(i[t + 1]) and now.has(i[t + 2]): o.append_array([now[i[t]], now[i[t + 1]], now[i[t + 2]]])
		return o
	# a simpler body out of the same points
	var im := ImporterMesh.new(); var plain := []; plain.resize(Mesh.ARRAY_MAX); plain[Mesh.ARRAY_VERTEX] = body.p; plain[Mesh.ARRAY_NORMAL] = body.n; plain[Mesh.ARRAY_TEX_UV] = body.uv2; plain[Mesh.ARRAY_INDEX] = body.i; im.add_surface(Mesh.PRIMITIVE_TRIANGLES, plain); im.generate_lods(60, 25, [])
	var few: PackedInt32Array = body.i
	for k in im.get_surface_lod_count(0): var l := im.get_surface_lod_indices(0, k); if l.size() >= 4500 * 3: few = l
	for q: Array in [[body.i, a[Mesh.ARRAY_INDEX], ""], [few, low.surface_get_arrays(0)[Mesh.ARRAY_INDEX], "_shade"]]:
		var i := PackedInt32Array(q[0]); i.append_array(things.call(q[1])); var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = P; arrays[Mesh.ARRAY_NORMAL] = N; arrays[Mesh.ARRAY_TEX_UV] = U; arrays[Mesh.ARRAY_TEX_UV2] = U2; arrays[Mesh.ARRAY_COLOR] = C; arrays[Mesh.ARRAY_CUSTOM0] = B; arrays[Mesh.ARRAY_CUSTOM1] = W; arrays[Mesh.ARRAY_CUSTOM2] = D; arrays[Mesh.ARRAY_CUSTOM3] = DN; arrays[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
		var path := "res://assets/common/%s%s.res" % [who, q[2]]; print(path, " ", error_string(ResourceSaver.save(m, path, ResourceSaver.FLAG_COMPRESS)), " triangles ", i.size() / 3, " of them the body ", q[0].size() / 3)
