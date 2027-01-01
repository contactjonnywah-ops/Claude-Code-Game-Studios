extends RefCounted
## People stand on the ground that is drawn, and not above or below it

const TOOL := preload("res://tools/paper-crane-export/ground.gd")
const OFF := .05          ## metres nobody sees
const FEW := .02          ## share of the places where it may be more: bridges, floors, overhangs


func test_he_stands_on_what_is_drawn() -> String:
	for l in 2:
		var dir := "res://assets/valley%d/" % l; var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "valley.json")); var n := int(info.grid[0])
		var high := (load(dir + "height.res") as Texture2D).get_image().get_data().to_float32_array(); var kind := (load(dir + "kind.res") as Texture2D).get_image().get_data(); var wall := (load(dir + "wall.res") as Texture2D).get_image().get_data().to_float32_array()
		var land: PackedFloat32Array = TOOL.drawn(load(dir + "land.res"), n, info.grid[1]); var all := 0; var off := 0
		for q in high.size():
			if kind[q] != Valley.Kind.FREE or wall[q] < .3 or land[q] == -INF: continue
			all += 1; off += int(absf(land[q] - high[q]) > OFF)
		if off > all * FEW: return "valley %d: %d of %d places are more than %d cm off the drawn ground" % [l, off, all, OFF * 100]
	return ""
