extends SceneTree
## Gives the people other things to carry than the browser version did: the big man a kanabo for his hammer, Isaku a kotsuzumi
## for his drum. The new thing takes the place of one old part and moves as that part was recorded; what else belonged to the
## old thing is left out.
## godot --headless --path . -s tools/paper-crane-export/gear.gd -- brute hero
## It starts from git show e177e96:assets/common/<who>.res and <who>_shade.res; a figure that has the new thing already is left alone.

const TAKES := { "brute": [24, [[18, 26]], "kanabo"], "hero": [68, [[18, 19], [68, 82]], "kotsuzumi"] } ## the part it goes with, and the parts that go, from and to: the sticks too, as a kotsuzumi is struck with the hand
const WOOD := Color("4a3a2e"); const CORD := Color("2b2422"); const IRON := Color("a9acb0"); const STUD := Color("d2d6da")
const LACQUER := Color("94462e"); const SKIN := Color("dbcca8"); const RIM := Color("241a18"); const SILK := Color("cc6028")

var P := PackedVector3Array()
var N := PackedVector3Array()
var C := PackedColorArray()


func _initialize() -> void:
	for who: String in OS.get_cmdline_user_args():
		var t: Array = TAKES[who]; var q: int = t[0]; var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/common/%s.json" % who)); var row := int((info.clips.values()[0] as Array)[0])
		var im := (load("res://assets/common/%s_moves.res" % who) as Texture2D).get_image(); var m := Basis()
		for k in 3: var c := im.get_pixel(q * 3 + k, row); m.x[k] = c.r; m.y[k] = c.g; m.z[k] = c.b
		P.clear(); N.clear(); C.clear(); call(t[2]); _put(who, t, m.get_scale())
	quit()


## A club of oak with eight sides, thicker towards the end, shod with iron and studded. Its handle is bound with cord
func kanabo() -> void:
	var pale := CORD.lightened(.22)
	_lathe([[-.50, .0], [-.50, .020], [-.492, .031], [-.478, .031], [-.47, .022]], 12, IRON)
	for k in 13: var y := -.47 + k * .032; _lathe([[y, .0215], [y + .004, .0255], [y + .026, .0255], [y + .032, .0215]], 12, CORD if k % 2 == 0 else pale)
	_lathe([[-.056, .022], [-.05, .036], [-.03, .038], [-.024, .033]], 12, IRON)
	_lathe([[-.03, .033], [.885, .055]], 8, WOOD, true)
	for y: float in [.045, .46]: var r := .033 + (y + .03) * .024; _lathe([[y - .016, r], [y - .016, r + .004], [y + .016, r + .0045], [y + .016, r]], 8, IRON, true)
	_lathe([[.875, .054], [.875, .060], [.935, .061], [.95, .050], [.95, .0]], 8, IRON, true)
	for side in 8: for k in 10:
		var y := .10 + k * .078 + (.039 if side % 2 else 0.0)
		if absf(y - .46) < .03 or y > .86: continue
		_stud((side + .5) * TAU / 8.0, y, (.033 + (y + .03) * .024) * cos(PI / 8.0))


## Two skins on iron rings, a body like an hourglass between them, and the silk that pulls them together
func kotsuzumi() -> void:
	var at := Vector3(0, 0, .030); var from := P.size()
	_lathe([[-.118, .062], [-.10, .060], [-.072, .050], [-.052, .033], [-.036, .0215], [-.018, .0205], [-.012, .024], [.012, .024], [.018, .0205], [.036, .0215], [.052, .033], [.072, .050], [.10, .060], [.118, .062]], 20, LACQUER)
	for s: float in [-1.0, 1.0]:
		_lathe([[.114 * s, .0], [.114 * s, .096], [.118 * s, .101], [.123 * s, .1015]], 28, RIM)
		_lathe([[.123 * s, .1015], [.129 * s, .099], [.131 * s, .091]], 28, SKIN)
		_lathe([[.131 * s, .091], [.1315 * s, .060], [.1315 * s, .0]], 28, SKIN)
		_lathe([[.1322 * s, .054], [.1322 * s, .048]], 28, RIM)
	for k in 8:
		# from one ring to the other and back, drawn in where the cord goes round all of them
		var a := k * TAU / 8.0; var b := (k + .5) * TAU / 8.0; var c := (k + 1.0) * TAU / 8.0
		for w: Array in [[a, b], [c, b]]: var mid: float = (w[0] + w[1]) / 2.0; _rod(_round(w[0], -.120, .097), _round(mid, 0, .046), .0036, SILK); _rod(_round(mid, 0, .046), _round(w[1], .120, .097), .0036, SILK)
	for y: float in [-.006, .003]: for k in 20: _rod(_round(k * TAU / 20.0, y, .049), _round((k + 1) * TAU / 20.0, y, .049), .005, SILK)
	for k in range(from, P.size()): P[k] += at


static func _round(a: float, y: float, r: float) -> Vector3:
	return Vector3(sin(a) * r, y, cos(a) * r)


func _three(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, paint: Color) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0: var p := b; b = c; c = p; p = nb; nb = nc; nc = p
	P.append_array([a, b, c]); N.append_array([na, nb, nc]); for k in 3: C.append(Color(paint, 0.0))


## A line of [height, distance] turned round the middle; `flat`: with edges, not round. Going up, it looks outwards
func _lathe(line: Array, sides: int, paint: Color, flat := false) -> void:
	for k in line.size() - 1:
		var y0: float = line[k][0]; var r0: float = line[k][1]; var y1: float = line[k + 1][0]; var r1: float = line[k + 1][1]; var up := Vector2(y1 - y0, r0 - r1); up = (up if up.x > 0.0 or is_zero_approx(up.x) and signf(up.y) == signf(y0) else -up).normalized()
		for s in sides:
			var a := s * TAU / sides; var b := (s + 1) * TAU / sides; var na := _round((a + b) / 2.0 if flat else a, 0, up.x) + Vector3(0, up.y, 0); var nb := _round((a + b) / 2.0 if flat else b, 0, up.x) + Vector3(0, up.y, 0)
			var q := [_round(a, y0, r0), _round(b, y0, r0), _round(b, y1, r1), _round(a, y1, r1)]
			if r0 > 0.0: _three(q[0], q[1], q[2], na, nb, nb, paint)
			if r1 > 0.0: _three(q[0], q[2], q[3], na, nb, na, paint)


func _stud(a: float, y: float, r: float) -> void:
	var out := _round(a, 0, 1); var side := out.cross(Vector3.UP); var o := out * r + Vector3(0, y, 0); var tip := o + out * .021; var w := .0125
	for k in 4:
		var p := o + (side * cos(k * TAU / 4.0) + Vector3.UP * sin(k * TAU / 4.0)) * w; var q := o + (side * cos((k + 1) * TAU / 4.0) + Vector3.UP * sin((k + 1) * TAU / 4.0)) * w; var n := ((p + q - o * 2.0).normalized() * .8 + out * .5).normalized(); _three(p, q, tip, n, n, n, STUD)


func _rod(a: Vector3, b: Vector3, r: float, paint: Color) -> void:
	var y := (b - a).normalized(); var x := y.cross(Vector3.UP if absf(y.y) < .9 else Vector3.RIGHT).normalized(); var z := x.cross(y)
	for k in 5:
		var n0 := x * cos(k * TAU / 5.0) + z * sin(k * TAU / 5.0); var n1 := x * cos((k + 1) * TAU / 5.0) + z * sin((k + 1) * TAU / 5.0); _three(a + n0 * r, a + n1 * r, b + n1 * r, n0, n1, n1, paint); _three(a + n0 * r, b + n1 * r, b + n0 * r, n0, n1, n0, paint)


## The old mesh without the parts that go, and the new thing in the measure of the part it takes the place of
func _put(who: String, t: Array, size: Vector3) -> void:
	for f: String in ["", "_shade"]:
		var path := "res://assets/common/%s%s.res" % [who, f]; var old: ArrayMesh = load(path); var a := old.surface_get_arrays(0); var bones: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var many := uv.size()
		var like := -1; var now := PackedInt32Array(); now.resize(many); now.fill(-1); var keep := PackedInt32Array(); var took := 0
		for v in many:
			var q := bones[v * 4]; if uv[v].x > 99.0 and q == int(t[0]): like = v; took += 1
			if uv[v].x < 99.0 or not (t[1] as Array).any(func(g: Array) -> bool: return q >= int(g[0]) and q <= int(g[1])): now[v] = keep.size(); keep.append(v)
		if took == P.size(): print(path, " has it already"); continue
		var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
		for k in Mesh.ARRAY_MAX:
			if a[k] == null or k == Mesh.ARRAY_INDEX: continue
			var wide: int = a[k].size() / many; var o: Variant = a[k].duplicate(); o.resize((keep.size() + P.size()) * wide)
			for v in keep.size() + P.size(): var of := keep[v] if v < keep.size() else like; for w in wide: o[v * wide + w] = a[k][of * wide + w]
			arrays[k] = o
		for v in P.size(): var to := keep.size() + v; arrays[Mesh.ARRAY_VERTEX][to] = P[v] / size; arrays[Mesh.ARRAY_NORMAL][to] = (N[v] / size).normalized(); arrays[Mesh.ARRAY_COLOR][to] = C[v]
		var i := PackedInt32Array(); var was: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for k in range(0, was.size(), 3): if now[was[k]] >= 0 and now[was[k + 1]] >= 0 and now[was[k + 2]] >= 0: i.append_array([now[was[k]], now[was[k + 1]], now[was[k + 2]]])
		for v in P.size(): i.append(keep.size() + v)
		arrays[Mesh.ARRAY_INDEX] = i; var m := ArrayMesh.new(); var kind := old.surface_get_format(0); var custom := 0
		for k in 4: custom |= kind & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + k * Mesh.ARRAY_FORMAT_CUSTOM_BITS))
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, custom); print(path, " ", error_string(ResourceSaver.save(m, path, ResourceSaver.FLAG_COMPRESS)), " triangles ", was.size() / 3, " > ", i.size() / 3)
