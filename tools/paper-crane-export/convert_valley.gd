extends "res://tools/paper-crane-export/convert.gd"
## The rest of what the browser version gave, for the whole of chapter 1.
## Use: godot --headless --path . -s tools/paper-crane-export/convert_valley.gd -- <folder> valley 0 | valley 1 | man <who> | hero | folk | story

const PLANT := 16      ## numbers for one plant: the rows of its place, then id and rank
const CELL := 12.0
const YARD := Vector2(50.5, 8.0)
const CLIPS := ["stance", "walk_f", "walk_b", "walk_l", "walk_r", "open", "clash", "reel", "die"]
const MEN := {
	"spear": ["poke", "reap", "lance", "butt"], "bow": ["aim", "loose"], "shield": ["thrust", "over"], "brute": ["smash", "sweep"],
	"chain": ["side", "over"], "duelist": ["dash", "side", "over", "thrust"],
}
var top := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); top = a[0] + "/"; raw = top
	match a[1]:
		"valley": valley(int(a[2]))
		"man": man(a[2])
		"hero": hero()
		"folk": folk()
		"story": story()
		"pine": pine()
		"ford": ford()
	quit()


func valley(n: int) -> void:
	var to := "../valley%d/" % n
	DirAccess.make_dir_recursive_absolute(OUT + to)
	raw = top; var info: Dictionary = listing("valley%d.txt" % n)
	var v := "v%d_" % n
	for g: String in ["height", "wall"]:
		save(ImageTexture.create_from_image(Image.create_from_data(int(info.grid[0]), int(info.grid[0]), false, Image.FORMAT_RF, bytes(v + g + ".f"))), to + g + ".res")
	save(ImageTexture.create_from_image(Image.create_from_data(int(info.grid[0]), int(info.grid[0]), false, Image.FORMAT_R8, bytes(v + "kind.b"))), to + "kind.res")
	places(info, v, to); water(v, to); sown(info, v, to)
	raw = top + ("raw1/" if FileAccess.file_exists(top + "raw1/land.v") and n == 1 else ""); _land_to = to; land()


## Houses, stones, stakes and roads' edges: one mesh for each place, and the parts of the story in which it stands there
func places(info: Dictionary, v: String, to: String) -> void:
	var shapes: Dictionary = listing("shapes.json"); var pts := {}; var nor := {}
	for k: String in shapes:
		var p := PackedFloat32Array(); var q := PackedFloat32Array(); var t: Array = shapes[k]
		for j in range(0, t.size(), 6): p.append_array(t.slice(j, j + 3)); q.append_array(t.slice(j + 3, j + 6))
		pts[k] = p; nor[k] = q
	var f := floats(v + "things.f"); var a := 0; var m := ArrayMesh.new(); var when := []
	var spots: Array = info.places.duplicate(); spots.append(null)
	for q: Variant in spots:
		var cells := {}
		if q == null: grove(cells, v)
		else:
			for l: Array in q.lists:
				for j in int(l[1]):
					var B := Basis(Vector3(f[a], f[a + 1], f[a + 2]), Vector3(f[a + 4], f[a + 5], f[a + 6]), Vector3(f[a + 8], f[a + 9], f[a + 10]))
					if absf(B.determinant()) > 1e-9: piece(cells, pts[l[0]], nor[l[0]], pts[l[0]].size() / 3, B, Vector3(f[a + 12], f[a + 13], f[a + 14]), Color(f[a + 16], f[a + 17], f[a + 18]), f[a + 19])
					a += 20
		for c: Vector2i in cells:
			var C: Array = cells[c]
			surface(m, C[0], C[1], { Mesh.ARRAY_COLOR: C[2], Mesh.ARRAY_CUSTOM0: C[3], Mesh.ARRAY_TEX_UV: C[4], Mesh.ARRAY_TANGENT: C[5] }, turned(PackedInt32Array(range(C[0].size()))), Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			when.append("" if q == null or not "0" in q.when else q.when)
	save(m, to + "things.res")
	FileAccess.open(OUT + to + "valley.json", FileAccess.WRITE).store_string(JSON.stringify({ grid = info.grid, when = when, falls = info.falls }))


func grove(cells: Dictionary, v: String) -> void:
	var g := floats(v + "grove.f")
	for j in range(0, g.size(), 21):
		var p: Array[Vector3] = []
		for i in 3: p.append(Vector3(g[j + i * 7], g[j + i * 7 + 1] - LIFT * 0.0, g[j + i * 7 + 2]))
		var n := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
		for i in 3: put(cells, Vector3(p[i].x, p[i].y - LIFT, p[i].z) / S, n, Color(g[j + i * 7 + 3], g[j + i * 7 + 4], g[j + i * 7 + 5]), 255, 0.0, Vector2.ZERO, Vector3.UP)


## The river, the pool and the sea: colour carries depth, foam and which way it runs
func water(v: String, to: String) -> void:
	const N := 256
	var w := floats(v + "water.f"); var top_ := PackedFloat32Array(); top_.resize(N * N); var wet := PackedByteArray(); wet.resize(N * N)
	for c in N * N: wet[c] = int(w[N * N + c] > .03); top_[c] = w[c] + w[N * N + c] if wet[c] else -1e9
	for c in N * N: # under the bank it goes on at the height of its neighbours
		if wet[c]: continue
		var s := 0.0; var k := 0; var i := c % N; var j := c / N
		for y in range(maxi(0, j - 1), mini(N, j + 2)):
			for x in range(maxi(0, i - 1), mini(N, i + 2)):
				if wet[y * N + x]: s += top_[y * N + x]; k += 1
		if k: top_[c] = minf(s / k, w[c] - .02)
	var P := PackedVector3Array(); var C := PackedColorArray(); var R := PackedFloat32Array(); var I := PackedInt32Array(); var ids := {}
	for j in N - 1:
		for i in N - 1:
			var q := [j * N + i, j * N + i + 1, (j + 1) * N + i, (j + 1) * N + i + 1]
			if not (wet[q[0]] or wet[q[1]] or wet[q[2]] or wet[q[3]]): continue
			if minf(minf(top_[q[0]], top_[q[1]]), minf(top_[q[2]], top_[q[3]])) < -1e8: continue
			for c: int in q:
				if ids.has(c): continue
				ids[c] = P.size(); P.append(Vector3(((c % N) + .5) * 2 - 256, top_[c] * 3, ((c / N) + .5) * 2 - 256) / 3.0)
				C.append(Color(clampf(w[N * N + c] / 1.5, 0, 1), clampf(w[4 * N * N + c], 0, 1), 0)); R.append_array([w[2 * N * N + c] / 3.0, w[3 * N * N + c] / 3.0])
			I.append_array([ids[q[0]], ids[q[1]], ids[q[2]], ids[q[1]], ids[q[3]], ids[q[2]]])
	var n := PackedVector3Array(); n.resize(P.size())
	for k in range(0, I.size(), 3):
		var u := (P[I[k + 2]] - P[I[k]]).cross(P[I[k + 1]] - P[I[k]])
		for o in 3: n[I[k + o]] += u if u.y > 0 else -u
	for k in n.size(): n[k] = n[k].normalized()
	var m := ArrayMesh.new()
	surface(m, P, n, { Mesh.ARRAY_COLOR: C, Mesh.ARRAY_CUSTOM0: R }, I, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	save(m, to + "water.res")


## All plants in squares of 12 m, in each the order in which they go, ready for the graphics chip
func sown(info: Dictionary, v: String, to: String) -> void:
	var blob := PackedFloat32Array(); var book := {}
	for kind: String in info.plants:
		var a := floats(v + "at_" + kind + ".f"); var cells := {}; var group: String = info.plants[kind][1]
		for j in range(0, a.size(), 10):
			var x := a[j] / S; var z := a[j + 2] / S
			if v == "v0_" and group == "grass" and a[j + 7] > .22 and Vector2(x, z).distance_to(YARD) < 5.5 + a[j + 6] * 1.5: continue
			var key := Vector2i(floori(x / CELL), floori(z / CELL))
			if not cells.has(key): cells[key] = []
			cells[key].append(j)
		var list := []
		for key: Vector2i in cells:
			var ids: Array = cells[key]; ids.sort_custom(func(p: int, q: int) -> bool: return a[p + 7] < a[q + 7])
			list.append([key.x, key.y, blob.size() / PLANT, ids.size()])
			for j: int in ids:
				var s := a[j + 3] / S; var c := a[j + 4]; var n := a[j + 5]
				blob.append_array(PackedFloat32Array([c * s, 0, -n * s, a[j] / S, (a[j + 8] * c + a[j + 9] * n) * s, s, (-a[j + 8] * n + a[j + 9] * c) * s, (a[j + 1] - LIFT) / S, n * s, 0, c * s, a[j + 2] / S, a[j + 6], a[j + 7], 0, 0]))
		book[kind] = list
	var F := FileAccess.open_compressed(OUT + to + "plants.bin", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD); F.store_buffer(blob.to_byte_array())
	FileAccess.open(OUT + to + "plants.json", FileAccess.WRITE).store_string(JSON.stringify(book))
	print(to, " plants ", blob.size() / PLANT)


func man(who: String) -> void:
	raw = top
	if who == "raizo": figure2("raizo", 3, 89997, ["stance", "walk", "sweep", "back", "slam", "jab", "around", "charge"], "raizo_", 89997, 21000)
	elif who == "ronin": figure2("ronin", 2, 77997, "stance walk_f walk_b walk_l walk_r over side thrust twin back smash clash open reel die1 die2 die3 die4 idle sit".split(" "), "e_", 77997, 14997)
	else: figure2(who, 2, 77997, CLIPS + MEN[who], who + "_", 77997, 14997)


func hero() -> void:
	figure2("hero", 1, 74997, "stance walk_f slow guard run l1 l2 l3 l4 cleave rise lunge pass riposte dodge_f dodge_b dodge_l dodge_r hurt dead sheathed draw kneel air glide sneak sneak_f climb cling".split(" "), "", 107994, 13800)
	# what carries him through the air
	var k: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(top + "raw2/kite.json")); var shapes: Dictionary = listing("shapes.json")
	var turn := Basis(Vector3.UP, -float(k.root[3])); var here := Vector3(k.root[0], k.root[1], k.root[2]); var P := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var kind := PackedByteArray()
	for q: Array in k.gear:
		var B := Basis(Vector3(q[1], q[2], q[3]), Vector3(q[5], q[6], q[7]), Vector3(q[9], q[10], q[11])); var o := Vector3(q[13], q[14], q[15]) - here; var t: Array = shapes[KINDS[int(q[0])]]
		for j in range(0, t.size(), 6):
			P.append(turn * (B * Vector3(t[j], t[j + 1], t[j + 2]) + o)); N.append((turn * (B.inverse().transposed() * Vector3(t[j + 3], t[j + 4], t[j + 5]))).normalized()); C.append(Color(q[17], q[18], q[19]).clamp()); kind.append_array([255, 0, 0, 0])
	var m := ArrayMesh.new(); surface(m, P, N, { Mesh.ARRAY_COLOR: C, Mesh.ARRAY_CUSTOM0: kind }, turned(PackedInt32Array(range(P.size()))), Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	save(m, "kite.res")


## Everything a clip holds, whoever recorded it: names in the game carry e_ for every enemy
func figure2(who: String, file: int, corners: int, clips: Array, before: String, shade_from: int, shade_n: int) -> void:
	var gear := {}; var from := {}; var names: Array[String] = []; var old: Dictionary = {}
	for g: Array in JSON.parse_string(FileAccess.get_file_as_string(top + "gear.json")): old[g[0]] = g[1]
	for c: String in clips:
		var n := c if who == "hero" else "e_" + c; names.append(n)
		var new := "%sraw2/%s%s" % [top, before, c]
		from[n] = new if FileAccess.file_exists(new + ".clip") else top + n
		gear[n] = JSON.parse_string(FileAccess.get_file_as_string(new + ".gear")) if FileAccess.file_exists(new + ".gear") else old[n]
	# the kite is a thing of its own: what it adds to the glide does not count as his
	if who == "hero":
		var kite: Array = JSON.parse_string(FileAccess.get_file_as_string(top + "raw2/kite.json")).gear; var last: Array = gear.glide[-1]; var out := []
		for k in last.size():
			for q: Array in kite:
				if q[0] == last[k][0] and Vector3(q[13] - last[k][13], q[14] - last[k][14], q[15] - last[k][15]).length() < .03 and absf(q[17] - last[k][17]) < .01: out.append(k); break
		for t: Array in gear.glide:
			for k in range(out.size() - 1, -1, -1): t.remove_at(out[k])
	var f0 := FileAccess.get_file_as_bytes(from[names[0]] + ".clip").to_float32_array(); var first: Array = gear[names[0]][0]; var worn: Array[int] = []
	for k in first.size():
		if Vector3(first[k][13] - f0[0], first[k][14] - 1.0, first[k][15] - f0[2]).length() < 2.9: worn.append(k)
	var slots := 18 + worn.size(); var rows := PackedFloat32Array(); var index := {}; var blade := {}; var row := 0
	for n in names:
		var f := FileAccess.get_file_as_bytes(from[n] + ".clip").to_float32_array(); var frames := f.size() / 364; index[n] = [row, frames]
		var o0 := Vector3(f[0], 0, f[2]); var yaw := f[3]; var turn := Basis(Vector3.UP, -yaw); var tips := []; var move := []
		for t in frames:
			var here := Vector3(f[t * 364], f[t * 364 + 1], f[t * 364 + 2]); var way := f[t * 364 + 3]; var back := Basis(Vector3.UP, -way); var gone := turn * (here - o0)
			move.append([snappedf(gone.x, .001), snappedf(gone.z, .001), snappedf(wrapf(way - yaw, -PI, PI), .001)])
			var G: Array = gear[n][mini(t, gear[n].size() - 1)]; var seen := {}; var find := {}
			for q: Array in G:
				var s := _sign(q); if not find.has(s): find[s] = []
				find[s].append(q)
			for k in slots:
				var q := PackedFloat32Array(); q.resize(20)
				if k < 18: q = f.slice(t * 364 + 4 + k * 20, t * 364 + 24 + k * 20)
				else:
					var s := _sign(first[worn[k - 18]]); var c: int = seen.get(s, 0); seen[s] = c + 1
					# what he does not carry just now has no size
					if find.has(s) and c < find[s].size(): q = PackedFloat32Array(find[s][c].slice(1))
				var B := back * Basis(Vector3(q[0], q[1], q[2]), Vector3(q[4], q[5], q[6]), Vector3(q[8], q[9], q[10])); var o := back * (Vector3(q[12], q[13], q[14]) - here)
				if k == 17: B = Basis(Vector3.ZERO, Vector3.ZERO, back * Vector3(q[8], q[9], q[10])); o = Vector3.ZERO
				if k >= 18 and B.x == Vector3.ZERO: o = Vector3(0, .9, 0)
				rows.append_array(PackedFloat32Array([B.x.x, B.y.x, B.z.x, o.x, B.x.y, B.y.y, B.z.y, o.y, B.x.z, B.y.z, B.z.z, o.z]))
				if k >= 18 and KINDS[int(first[worn[k - 18]][0])] == "katana" and tips.size() == t and B.x != Vector3.ZERO:
					var a := o + B * Vector3(0, 0, .1); var b := o + B * Vector3(0, .07, 1.0)
					tips.append([snappedf(a.x, .001), snappedf(a.y, .001), snappedf(a.z, .001), snappedf(b.x, .001), snappedf(b.y, .001), snappedf(b.z, .001)])
			row += 1
		blade[n] = tips; index[n].append(move)
		if n.trim_prefix("e_") in ["stance", "walk_f", "walk_b", "walk_l", "walk_r", "walk", "slow", "run", "idle", "sit", "sheathed", "sneak", "sneak_f", "climb", "cling", "glide", "kneel", "air"]:
			var r := seam(rows, slots * 12, row - frames, frames); index[n] = [index[n][0] + r[0], frames - r[0], move.slice(r[0]), r[1]]; blade[n] = tips.slice(r[0])
	var im := Image.create_from_data(slots * 3, row, false, Image.FORMAT_RGBAF, rows.to_byte_array()); im.convert(Image.FORMAT_RGBAH)
	save(ImageTexture.create_from_image(im), who + "_moves.res")
	FileAccess.open(OUT + who + ".json", FileAccess.WRITE).store_string(JSON.stringify({ clips = index, blade = blade, slots = slots }))
	raw = top + ("raw3/" if file == 3 else ""); DirAccess.copy_absolute(top + "shapes.json", raw + "shapes.json") if file == 3 else 0
	body(who, file, corners, worn, first, slots, row, shade_from, shade_n)


func _sign(q: Array) -> String:
	return "%d %.2f %.2f %.2f" % [q[0], q[17], q[18], q[19]]


## Those who only stand, kneel or lie there: one moment each
func folk() -> void:
	var list := []
	for who in ["ronin", "farmer"]:
		var rows := PackedFloat32Array(); var clips := {}; var row := 0
		for n in 2:
			for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(top + "raw2/folk%d.json" % n)):
				for b: Array in p.bones:
					if b[0] != who or absf(b[1]) + absf(b[2]) > .3: continue
					var f: Array = b[3]; var here := Vector3(p.at[0], 0, p.at[2])
					# the recordings stood on the fight's floor, which was turned: 18 parts stay as they are, only he is moved
					for k in 18:
						var q := f.slice(k * 20, k * 20 + 20); var o := Vector3(q[12], q[13], q[14]) - here
						if k == 17: q[8] = 0; q[9] = 0; q[10] = 0; o = Vector3.ZERO
						rows.append_array(PackedFloat32Array([q[0], q[4], q[8], o.x, q[1], q[5], q[9], o.y, q[2], q[6], q[10], o.z]))
					clips[p.who + "_" + p.pose] = [row, 1, [[0, 0, 0]]]; row += 1
					var wear := []; for k in 5: wear.append([f[k * 20 + 16], f[k * 20 + 17], f[k * 20 + 18]])
					if not list.any(func(e: Dictionary) -> bool: return e.clip == p.who + "_" + p.pose): list.append({ clip = p.who + "_" + p.pose, body = "folk" if who == "ronin" else "lying", wear = wear, bare = int(f[19]) & 64 > 0, seed = f[59], gore = f[79], yaw = p.at[3] })
		var name_ := "folk" if who == "ronin" else "lying"
		var im := Image.create_from_data(54, row, false, Image.FORMAT_RGBAF, rows.to_byte_array()); im.convert(Image.FORMAT_RGBAH)
		save(ImageTexture.create_from_image(im), name_ + "_moves.res")
		FileAccess.open(OUT + name_ + ".json", FileAccess.WRITE).store_string(JSON.stringify({ clips = clips, blade = {}, slots = 18 }))
		var none: Array[int] = []; raw = top
		body(name_, 2 if who == "ronin" else 1, 77997 if who == "ronin" else 74997, none, [], 18, row, 77997 if who == "ronin" else 107994, 14997 if who == "ronin" else 13800)
	FileAccess.open(OUT + "folk_wear.json", FileAccess.WRITE).store_string(JSON.stringify(list))


## The table of all parts, in metres
func story() -> void:
	var out := { parts = [], cranes = [], shrines = [], song = [], fires = [], people = [] }
	var two := func(q: Variant) -> Variant: return null if q == null else [snappedf(q[0] / S, .01), snappedf(q[1] / S, .01)] + q.slice(2)
	for n in 2:
		var d: Dictionary = listing("valley%d.txt" % n)
		if n == 0:
			for w: Dictionary in d.way:
				if w.id == "hundred": break
				var men := []
				for m: Dictionary in w.get("men", []) if w.get("men") else []:
					m.at = two.call(m.at); if m.has("face"): m.face = two.call(m.face)
					m.erase("tells"); m.erase("arm"); men.append(m)
				var more := []
				for m: Dictionary in w.get("more", []) if w.get("more") else []: m.erase("tells"); m.erase("arm"); more.append(m)
				var p := { id = w.id, land = w.land, from = two.call(w.from), r = w.get("r", 2.5), sky = w.sky }
				if w.get("goal"): p.goal = two.call(w.goal)
				if men: p.men = men
				if more: p.more = more
				if w.get("doors"): p.doors = w.doors.map(two)
				if w.get("finds"): p.finds = w.finds.map(two)
				if w.get("at"): p.at = two.call(w.at)
				for k: String in ["alive", "apart", "slip", "trap", "slow", "boss"]:
					if w.get(k) != null: p[k] = w[k]
				out.parts.append(p)
			for c: Array in d.cranes: out.cranes.append({ at = two.call(c.slice(0, 2)), high = c[2], land = int(c[3]) if c.size() > 3 else 0, given = c.size() > 4 })
			for c: Array in d.shrines: out.shrines.append({ at = two.call(c.slice(0, 2)), land = int(c[4]) if c.size() > 4 and c[4] != null else 0 })
			out.song = d.song
		for q: Dictionary in d.people: out.people.append({ who = q.who, pose = q.pose, at = two.call(q.at), yaw = q.yaw, land = n, when = q.when.left(28) })
		for q: Dictionary in d.fires:
			if "1" in q.when.left(28) and not out.fires.any(func(e: Dictionary) -> bool: return e.at == two.call([q.x, q.z])): out.fires.append({ at = two.call([q.x, q.z]), size = q.size if q.size != null else 1.0, when = q.when.left(28), kind = q.kind })
	FileAccess.open("res://assets/data/chapter1.json", FileAccess.WRITE).store_string(JSON.stringify(out, "\t", false))


## A plant that only the second valley has
func pine() -> void:
	raw = top + "raw1/"; var all: Dictionary = listing("plants.txt"); var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT + "plants.json"))
	for it: Dictionary in all.items:
		if book.has(it.type): continue
		var parts := []; var k := 0
		for q: Dictionary in it.parts:
			plant("%s%d_near" % [it.type, k], "", 0); plant("%s%d_far" % [it.type, k], "%s%d_far" % [it.type, k], int(q.far.cut[158]) if q.far else 0)
			var t: Array = q.tex
			Image.create_from_data(int(t[1]), int(t[2]), false, Image.FORMAT_RGBA8, bytes(t[0] + ".rgba")).save_png(OUT + "tex/" + t[0] + ".png")
			parts.append({ stone = q.stone, tex = t[0] }); k += 1
		book[it.type] = { group = it.group, parts = parts, height = it.height / S }
	FileAccess.open(OUT + "plants.json", FileAccess.WRITE).store_string(JSON.stringify(book, "\t"))


## Where the bridge of the second valley ends two steps short of the bank: one can walk on there. Run after `valley 1`.
func ford() -> void:
	var to := "res://assets/valley1/"; var w := (load(to + "wall.res") as Texture2D).get_image(); var k := (load(to + "kind.res") as Texture2D).get_image(); var n := w.get_width()
	for x in range(-41, -33):
		for z in range(43, 48):
			var c := Vector2i(x + n / 2, z + n / 2); k.set_pixelv(c, Color(0, 0, 0)); w.set_pixelv(c, Color(maxf(w.get_pixelv(c).r, [.35, .75, 1.0, .75, .35][z - 43]), 0, 0))
	ResourceSaver.save(ImageTexture.create_from_image(w), to + "wall.res", ResourceSaver.FLAG_COMPRESS); ResourceSaver.save(ImageTexture.create_from_image(k), to + "kind.res", ResourceSaver.FLAG_COMPRESS)
