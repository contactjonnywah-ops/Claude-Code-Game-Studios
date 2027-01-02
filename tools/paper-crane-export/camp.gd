extends SceneTree
## Moves the watchmen's small camp off the steep slope into the hollow beside the road and sets every piece of it on the
## ground there. It had been built as if that slope were flat, so half of it hung in the air. Always starts from the files
## as they were made (commit 1c01e6d), so put those back before running it again:
##   git show 1c01e6d:assets/valley0/things.res > assets/valley0/things.res      and the same for wall.res and kind.res
##   godot --headless --path . -s tools/paper-crane-export/camp.gd
## The fire and the men are moved by hand in assets/data/chapter1.json.

const FROM := Vector2(41.133, 23.467)
const TO := Vector2(43.0, 26.5)
const PIECES := [13, 14]                     ## which parts of things.res the camp is
const BLOCK := [Vector2(42.133, 22.467), .55] ## what one cannot walk through there: its middle and how wide
const DIR := "res://assets/valley0/"


func _initialize() -> void: go.call_deferred()


func go() -> void:
	var v := Valley.new(0); root.add_child(v); await process_frame
	var whole: ArrayMesh = load(DIR + "things.res"); var out := ArrayMesh.new(); var base := v.height(FROM.x, FROM.y)
	for k in whole.get_surface_count():
		var a := whole.surface_get_arrays(k)
		if k in PIECES: a[Mesh.ARRAY_VERTEX] = laid(a[Mesh.ARRAY_VERTEX], v, base)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, whole.surface_get_format(k) & (0xF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
	ResourceSaver.save(out, DIR + "things.res", ResourceSaver.FLAG_COMPRESS)
	walls(v); quit()


## Each thing of it at its new place, as high above the ground as it was meant to be
func laid(p: PackedVector3Array, v: Valley, base: float) -> PackedVector3Array:
	var boxes: Array[AABB] = []; var mine: Array[PackedInt32Array] = []
	for t in range(0, p.size(), 3):
		var b := AABB(p[t], Vector3.ZERO).expand(p[t + 1]).expand(p[t + 2]).grow(.002); var who := PackedInt32Array([t]); var k := 0
		while k < boxes.size():
			if boxes[k].intersects(b): b = b.merge(boxes[k]); who.append_array(mine[k]); boxes.remove_at(k); mine.remove_at(k); k = 0
			else: k += 1
		boxes.append(b); mine.append(who)
	for k in boxes.size():
		var c := boxes[k].get_center(); var by := Vector3(TO.x - FROM.x, 0, TO.y - FROM.y); by.y = v.height(c.x + by.x, c.z + by.z) - base
		for t in mine[k]:
			for i in 3: p[t + i] += by
	print("%d things moved" % boxes.size()); return p


## Nobody walks through its log. (Where it was there is nothing to undo: that is rock one climbs)
func walls(v: Valley) -> void:
	var n := v._n; var s := v.step(); var wall := (load(DIR + "wall.res") as Texture2D).get_image().get_data().to_float32_array(); var kind := (load(DIR + "kind.res") as Texture2D).get_image().get_data()
	var new: Vector2 = BLOCK[0] + TO - FROM
	for q in n * n:
		var d := (Vector2(q % n - n * .5, q / n - n * .5) * s).distance_to(new) - float(BLOCK[1])
		wall[q] = minf(wall[q], d)
		if d < 0.0: kind[q] = Valley.Kind.THING
	ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, wall.to_byte_array())), DIR + "wall.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_R8, kind)), DIR + "kind.res", ResourceSaver.FLAG_COMPRESS)
