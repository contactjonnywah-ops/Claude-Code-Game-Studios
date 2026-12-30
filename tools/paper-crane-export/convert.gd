extends SceneTree
## Turns what the browser version gave (raw numbers) into Godot files in assets/common.
## Use: godot --path . -s tools/paper-crane-export/convert.gd -- <folder with the raw files>

const OUT := "res://assets/common/"
const S := 3.0      ## the browser version counts three units to the metre
const LIFT := 24.0  ## and holds the land this much higher
const WIDE: Array[Vector2] = [Vector2(5, 5), Vector2(6, 6), Vector2(4, 4), Vector2(2.2, 2.8), Vector2(2.4, 6.5), Vector2(7, 7), Vector2(3.2, 3.2), Vector2(1.1, 1.1), Vector2(1, 1), Vector2(6, 6), Vector2(2.6, 2.6), Vector2(1.5, 1.5)]
const KINDS: Array[String] = ["cube", "stone", "ball", "limb", "cone", "pipe", "katana", "stone2", "ball2", "cone2", "pipe2"]
const LOOPS: Array[String] = ["stance", "walk_f", "slow", "run", "e_stance", "e_walk_f", "e_walk_b", "e_walk_l", "e_walk_r"]
const COMPRESS := ResourceSaver.FLAG_COMPRESS
var raw := ""
var square := Vector2i.ZERO
var corner := 0
var _land_to := ""


func _initialize() -> void:
	raw = OS.get_cmdline_user_args()[0] + "/"
	land(); things(); ground(); plants(); surfaces()
	figure("hero", 1, 74997, "stance walk_f slow guard run l1 l2 l3 l4 cleave rise lunge pass riposte dodge_f dodge_b dodge_l dodge_r hurt dead", 107994, 13800)
	figure("ronin", 2, 77997, "e_stance e_walk_f e_walk_b e_walk_l e_walk_r e_over e_side e_thrust e_twin e_back e_smash e_clash e_open e_reel e_die1 e_die2 e_die3 e_die4", 77997, 14997)
	quit()


func bytes(n: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(raw + n)


func floats(n: String) -> PackedFloat32Array:
	return bytes(n).to_float32_array()


## The last line of a listing is a text inside a text
func listing(n: String) -> Variant:
	var t := FileAccess.get_file_as_string(raw + n).strip_edges().split("\n")
	var v: Variant = JSON.parse_string(t[t.size() - 1])
	return JSON.parse_string(v) if v is String else v


func save(r: Resource, n: String) -> void:
	var e := ResourceSaver.save(r, OUT + n, COMPRESS)
	print(n, " ", "ok" if e == OK else error_string(e), " ", FileAccess.get_file_as_bytes(OUT + n).size() / 1024, " KB")


## Godot counts the corners of a face the other way round
func turned(i: PackedInt32Array) -> PackedInt32Array:
	for k in range(0, i.size(), 3):
		var a := i[k + 1]
		i[k + 1] = i[k + 2]
		i[k + 2] = a
	return i


func surface(m: ArrayMesh, v: PackedVector3Array, n: PackedVector3Array, extra: Dictionary, i: PackedInt32Array, flags := 0, lods := {}) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	for k: int in extra:
		a[k] = extra[k]
	if i.size() > 0:
		a[Mesh.ARRAY_INDEX] = i
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, flags)


func land() -> void:
	var info: Dictionary = listing("world.txt")
	var v := floats("land.v")
	var c := bytes("land.c")
	var idx := bytes("land.i").to_int32_array()
	var m := ArrayMesh.new()
	for cut: Array in info.land:
		var p := PackedVector3Array(); var n := PackedVector3Array(); var col := PackedColorArray(); var b := PackedByteArray(); var uv := PackedVector2Array()
		for k in range(cut[0], cut[0] + cut[1]):
			p.append(Vector3(v[k * 6], v[k * 6 + 1], v[k * 6 + 2]))
			n.append(Vector3(v[k * 6 + 3], v[k * 6 + 4], v[k * 6 + 5]).normalized())
			col.append(Color8(c[k * 12], c[k * 12 + 1], c[k * 12 + 2], c[k * 12 + 3]))
			b.append_array(c.slice(k * 12 + 4, k * 12 + 8))
			uv.append(Vector2(c[k * 12 + 8] / 255.0, 0))
		surface(m, p, n, { Mesh.ARRAY_COLOR: col, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_CUSTOM0: b }, turned(idx.slice(cut[2], cut[2] + cut[3])), Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	save(m, _land_to + "land.res")


## Every board, stone and rope of the houses, gathered by squares of 24 m
func things() -> void:
	var info: Dictionary = listing("world.txt")
	var f := floats("things.f")
	var shapes: Dictionary = listing("shapes.json")
	var cube := PackedFloat32Array(shapes.cube)
	var at := 0
	var cells := {}
	for t: Array in info.things:
		var n := int(t[0]); var count := int(t[1])
		var p := PackedFloat32Array(); var q := PackedFloat32Array()
		if t[2]:
			for k in 36:
				p.append_array(cube.slice(k * 6, k * 6 + 3))
				q.append_array(cube.slice(k * 6 + 3, k * 6 + 6))
		else:
			p = f.slice(at, at + n * 3); q = f.slice(at + n * 3, at + n * 6); at += n * 6
		for j in count:
			var g := func(o: int) -> Vector3: return Vector3(f[at + (o * count + j) * 4], f[at + (o * count + j) * 4 + 1], f[at + (o * count + j) * 4 + 2])
			var B := Basis(g.call(0), g.call(1), g.call(2))
			var o: Vector3 = g.call(3)
			# what the hero himself carried stood in the picture too
			if Vector2(o.x / S - info.hero[0], o.z / S - info.hero[2]).length() < 1.0 and o.y / S - LIFT / S - info.hero[1] < 2.6: continue
			if o.y < 1.0 or absf(B.determinant()) < 1e-9:
				continue
			var K := (4 * count + j) * 4 + at
			var tint := Color(f[K], f[K + 1], f[K + 2], 1.0)
			var kind := f[K + 3]
			piece(cells, p, q, n, B, o, tint, kind)
		at += count * 20
	# the trees at the edge and what else came already in place: three numbers each of place, way it faces and colour
	var h := floats("huts.f")
	var a := 0
	for u: Dictionary in info.huts:
		var n := int(u.n)
		for k in n:
			var P := Vector3(h[a + k * 3], h[a + k * 3 + 1], h[a + k * 3 + 2])
			var N := Vector3(h[a + (n + k) * 3], h[a + (n + k) * 3 + 1], h[a + (n + k) * 3 + 2])
			put(cells, P / S, N, Color(h[a + (2 * n + k) * 3], h[a + (2 * n + k) * 3 + 1], h[a + (2 * n + k) * 3 + 2]), 255, 0.0, Vector2.ZERO, Vector3.UP)
		a += n * 12
	var m := ArrayMesh.new()
	for c: Vector2i in cells:
		var C: Array = cells[c]
		var i := PackedInt32Array(range(C[0].size()))
		surface(m, C[0], C[1], { Mesh.ARRAY_COLOR: C[2], Mesh.ARRAY_CUSTOM0: C[3], Mesh.ARRAY_TEX_UV: C[4], Mesh.ARRAY_TANGENT: C[5] }, turned(i), Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	save(m, "things.res")


func piece(cells: Dictionary, p: PackedFloat32Array, q: PackedFloat32Array, n: int, B: Basis, o: Vector3, tint: Color, kind: float) -> void:
	var s := Vector3(B.x.length(), B.y.length(), B.z.length())
	var X := B.x / s.x; var Y := B.y / s.y; var Z := B.z / s.z
	var mat := int(-kind - 1.5) if kind < -1.5 else 255
	var off := Vector3(fposmod(o.x * .37, 1) * 5, fposmod(o.y * .61, 1) * 9, fposmod(o.z * .43, 1) * 7)
	for k in n:
		var P := Vector3(p[k * 3], p[k * 3 + 1], p[k * 3 + 2])
		var N0 := Vector3(q[k * 3], q[k * 3 + 1], q[k * 3 + 2])
		var N := (B * (N0 / (s * s))).normalized()
		var w := B * P + o
		var u := Vector2.ZERO; var t := Vector3.UP
		if mat < 12:
			# one picture lies along the length of the piece, as the browser version lays it
			var face := k - k % 3
			var a := (Vector3(q[face * 3], q[face * 3 + 1], q[face * 3 + 2]) / s).abs()
			var L := P * s + off
			var su: float; var sv: float; var b: Vector3
			if a.y >= a.x and a.y >= a.z: u = Vector2(L.x, L.z); t = X; b = Z; su = s.x; sv = s.z
			elif a.x >= a.z: u = Vector2(L.z, L.y); t = Z; b = Y; su = s.z; sv = s.y
			else: u = Vector2(L.x, L.y); t = X; b = Y; su = s.x; sv = s.y
			if mat != 6 and su > sv: u = Vector2(u.y, u.x); t = b
			u /= WIDE[mat]
		put(cells, Vector3(w.x, w.y - LIFT, w.z) / S, N, tint, mat, maxf(kind, 0.0), u, t)


func put(cells: Dictionary, w: Vector3, n: Vector3, c: Color, mat: int, glow: float, uv: Vector2, t: Vector3) -> void:
	var key := Vector2i(floori(w.x / 24.0), floori(w.z / 24.0))
	# a face never belongs to two squares: its first corner decides
	if corner % 3 > 0: key = square
	square = key; corner += 1
	var C: Array = cells.get(key, [])
	if C.is_empty():
		C = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedByteArray(), PackedVector2Array(), PackedFloat32Array()]
		cells[key] = C
	C[0].append(w); C[1].append(n); C[2].append(c.clamp()); C[3].append_array(PackedByteArray([mat, int(clampf(glow, 0, 1) * 255), 0, 0])); C[4].append(uv)
	var g := (t - n * n.dot(t)).normalized()
	C[5].append_array(PackedFloat32Array([g.x, g.y, g.z, 1.0]))


## How high the ground is and how far the next wall, every half metre
func ground() -> void:
	var info: Dictionary = listing("world.txt")
	for n: String in ["height", "wall"]:
		save(ImageTexture.create_from_image(Image.create_from_data(int(info.grid[0]), int(info.grid[0]), false, Image.FORMAT_RF, bytes(n + ".f"))), n + ".res")
	var f := FileAccess.open(OUT + "farm.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({ hero = info.hero, light = info.light, grid = info.grid }, "\t"))


func plants() -> void:
	var info: Dictionary = listing("plants.txt")
	var out := {}
	for it: Dictionary in info.items:
		var k := 0
		var parts := []
		for q: Dictionary in it.parts:
			# far away only the first part of the leaves is there at all: they stand in the order in which they go
			var share := 1.0 if q.stone else .62 if it.group == "tree" else .5
			plant("%s%d_near" % [it.type, k], "", 0)
			var from: String = "far" if q.far else "near"
			plant("%s%d_%s" % [it.type, k, from], "%s%d_far" % [it.type, k], int(q[from].cut[int(share * 256)]))
			if q.tex:
				var t: Array = q.tex
				Image.create_from_data(int(t[1]), int(t[2]), false, Image.FORMAT_RGBA8, bytes(t[0] + ".rgba")).save_png(OUT + "tex/" + t[0] + ".png")
			parts.append({ stone = q.stone, tex = q.tex[0] if q.tex else "" })
			k += 1
		# x, y, z, size, cos, sin, id, rank, lean x, lean z
		var a := floats("at_" + it.type + ".f")
		var sorted := []
		for j in range(0, a.size(), 10):
			sorted.append(a.slice(j, j + 10))
		sorted.sort_custom(func(x: PackedFloat32Array, y: PackedFloat32Array) -> bool: return x[7] < y[7])
		var o := PackedFloat32Array()
		for r: PackedFloat32Array in sorted:
			o.append_array(PackedFloat32Array([r[0] / S, (r[1] - LIFT) / S, r[2] / S, r[3] / S, r[4], r[5], r[6], r[7], r[8], r[9]]))
		var F := FileAccess.open_compressed(OUT + "at_" + it.type + ".bin", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		F.store_buffer(o.to_byte_array())
		out[it.type] = { group = it.group, parts = parts, height = it.height / S }
	FileAccess.open(OUT + "plants.json", FileAccess.WRITE).store_string(JSON.stringify(out, "\t"))


func plant(n: String, name_: String, corners: int) -> void:
	var f := floats(n + ".v")
	var p := PackedVector3Array(); var N := PackedVector3Array(); var u := PackedVector2Array(); var e := PackedColorArray(); var c := PackedFloat32Array()
	var ids := bytes(n + ".i").to_int32_array()
	if corners > 0: ids = ids.slice(0, corners)
	for k in range(0, f.size(), 20):
		p.append(Vector3(f[k], f[k + 1], f[k + 2])); N.append(Vector3(f[k + 3], f[k + 4], f[k + 5]).normalized()); u.append(Vector2(f[k + 6], f[k + 7]))
		e.append(Color(f[k + 8], f[k + 9], f[k + 10], f[k + 11]).clamp()); c.append_array(f.slice(k + 12, k + 16))
	var m := ArrayMesh.new()
	surface(m, p, N, { Mesh.ARRAY_TEX_UV: u, Mesh.ARRAY_COLOR: e, Mesh.ARRAY_CUSTOM0: c }, turned(ids), Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	save(m, (name_ if name_ else n) + ".res")


## Twelve surfaces on one sheet, four by three: light, gloss and the lean two ways
func surfaces() -> void:
	var b := bytes("stuff.rgba")
	var sheet := Image.create(2048, 1536, false, Image.FORMAT_RGBA8)
	for k in 12:
		var i := Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, b.slice(k * 1048576, (k + 1) * 1048576))
		sheet.blit_rect(i, Rect2i(0, 0, 512, 512), Vector2i(k % 4, k / 4) * 512)
	sheet.save_png(OUT + "tex/stuff.png")
	Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, bytes("noise.rgba")).save_png(OUT + "tex/noise.png")


## One mesh for a man and all he carries, and one picture that holds every position of every part.
## A row is a moment; three points are one part: its three rows of turn, size and place.
func figure(who: String, file: int, corners: int, clips: String, shade_from: int, shade_n: int) -> void:
	var gear: Dictionary = {}
	for g: Array in JSON.parse_string(FileAccess.get_file_as_string(raw + "gear.json")): gear[g[0]] = g[1]
	var names := clips.split(" ")
	# what he carries: whatever stays within reach of him in every moment
	var first: Array = gear[names[0]][0]
	var root0 := floats(names[0] + ".clip")
	var worn: Array[int] = []
	for k in first.size():
		var q: Array = first[k]
		if Vector3(q[13] - root0[0], q[14] - 1.0, q[15] - root0[2]).length() < 1.9: worn.append(k)
	var slots := 18 + worn.size()
	var rows := PackedFloat32Array(); var index := {}; var row := 0; var blade := {}
	for n in names:
		var f := floats(n + ".clip")
		var frames := f.size() / 364
		index[n] = [row, frames]
		var from := Vector3(f[0], 0, f[2]); var yaw := f[3]
		var turn := Basis(Vector3.UP, -yaw)
		var tips := []
		var move := []
		for t in frames:
			var here := Vector3(f[t * 364], f[t * 364 + 1], f[t * 364 + 2]); var way := f[t * 364 + 3]
			# most moves are kept where he stands; what carries him is played by the rules, so take it out
			var back := Basis(Vector3.UP, -way)
			move.append([snappedf((turn * (here - from)).x, .001), snappedf((turn * (here - from)).z, .001), snappedf(wrapf(way - yaw, -PI, PI), .001)])
			for k in slots:
				var q := PackedFloat32Array()
				if k < 18: q = f.slice(t * 364 + 4 + k * 20, t * 364 + 24 + k * 20)
				else:
					var G: Array = gear[n][t]
					var w := worn[k - 18]
					q = PackedFloat32Array(G[w if w < G.size() and G[w][0] == first[w][0] else 0].slice(1))
				var B := back * Basis(Vector3(q[0], q[1], q[2]), Vector3(q[4], q[5], q[6]), Vector3(q[8], q[9], q[10]))
				var o := back * (Vector3(q[12], q[13], q[14]) - here)
				if k == 17: # the lag of loose cloth: the third column carries it
					B = Basis(Vector3.ZERO, Vector3.ZERO, back * Vector3(q[8], q[9], q[10])); o = Vector3.ZERO
				rows.append_array(PackedFloat32Array([B.x.x, B.y.x, B.z.x, o.x, B.x.y, B.y.y, B.z.y, o.y, B.x.z, B.y.z, B.z.z, o.z]))
				if k >= 18 and KINDS[int(first[worn[k - 18]][0])] == "katana" and not tips.size() > t:
					var a := o + B * Vector3(0, 0, .1); var b := o + B * Vector3(0, .07, 1.0)
					tips.append([snappedf(a.x, .001), snappedf(a.y, .001), snappedf(a.z, .001), snappedf(b.x, .001), snappedf(b.y, .001), snappedf(b.z, .001)])
			row += 1
		blade[n] = tips; index[n].append(move)
		if n in LOOPS:
			var r := seam(rows, slots * 12, row - frames, frames)
			index[n] = [index[n][0] + r[0], frames - r[0], move.slice(r[0]), r[1]]; blade[n] = tips.slice(r[0])
	var im := Image.create_from_data(slots * 3, row, false, Image.FORMAT_RGBAF, rows.to_byte_array())
	im.convert(Image.FORMAT_RGBAH)
	save(ImageTexture.create_from_image(im), who + "_moves.res")
	FileAccess.open(OUT + who + ".json", FileAccess.WRITE).store_string(JSON.stringify({ clips = index, blade = blade, slots = slots }))
	body(who, file, corners, worn, first, slots, row, shade_from, shade_n)


## A walk comes round to where it began: from which moment, and after how many
func seam(rows: PackedFloat32Array, wide: int, start: int, frames: int) -> Array:
	var best := [0, frames - 1]; var least := INF
	for from in range(0, frames - 16, 4):
		for n in range(14, frames - from):
			var e := 0.0
			for k in 17 * 12: e += absf(rows[(start + from) * wide + k] - rows[(start + from + n) * wide + k])
			# the first good one: a longer one is only two rounds
			if e < least * .8: least = e; best = [from, n]
	print("  round from ", best, " off by ", snappedf(least, .01))
	return best


func body(who: String, file: int, corners: int, worn: Array[int], first: Array, slots: int, row: int, shade_from: int, shade_n: int) -> void:
	var d := bytes("fig%d.v" % file)
	var P := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var bones := PackedByteArray(); var weights := PackedByteArray(); var uv := PackedVector2Array()
	for k in range(0, d.size(), 24):
		P.append(Vector3(d.decode_s16(k), d.decode_s16(k + 2), d.decode_s16(k + 4)) / 32767.0 * 4.09575)
		N.append(Vector3(d.decode_s8(k + 6), d.decode_s8(k + 7), d.decode_s8(k + 8)).normalized())
		C.append(Color8(d[k + 12], d[k + 13], 0, 255)); uv.append(Vector2(d[k + 14], d[k + 15]))
		bones.append_array(d.slice(k + 16, k + 20)); weights.append_array(d.slice(k + 20, k + 24))
	var i16 := bytes("fig%d.i" % file); var I := PackedInt32Array()
	for k in corners: I.append(i16.decode_u16(k * 2))
	# the lightest shape of him that still is one: for his shadow only
	var plain := PackedInt32Array()
	for k in range(shade_from, shade_from + shade_n): plain.append(i16.decode_u16(k * 2))
	var used := P.size()
	var shapes: Dictionary = listing("shapes.json")
	for k in worn.size():
		var q: Array = first[worn[k]]
		var tri: Array = shapes[KINDS[int(q[0])]]
		for j in range(0, tri.size(), 6):
			if KINDS[int(q[0])] == "katana": plain.append(P.size())
			I.append(P.size())
			P.append(Vector3(tri[j], tri[j + 1], tri[j + 2])); N.append(Vector3(tri[j + 3], tri[j + 4], tri[j + 5]).normalized())
			C.append(Color(q[17], q[18], q[19], clampf(q[20], 0, 1)).clamp()); uv.append(Vector2(100, 0))
			bones.append_array(PackedByteArray([18 + k, 0, 0, 0])); weights.append_array(PackedByteArray([255, 0, 0, 0]))
	print(who, " corners ", used, " + ", P.size() - used, ", parts ", slots, ", moments ", row)
	var m := ArrayMesh.new()
	surface(m, P, N, { Mesh.ARRAY_COLOR: C, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_CUSTOM0: bones, Mesh.ARRAY_CUSTOM1: weights }, turned(I), Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	save(m, who + ".res")
	var low := ArrayMesh.new()
	surface(low, P, N, { Mesh.ARRAY_COLOR: C, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_CUSTOM0: bones, Mesh.ARRAY_CUSTOM1: weights }, turned(plain), Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	save(low, who + "_shade.res")
