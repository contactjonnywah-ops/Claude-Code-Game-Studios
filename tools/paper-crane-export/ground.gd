extends SceneTree
## Lays the heights people walk on (height.res) onto the ground as it is drawn (land.res). The drawn one was made of
## fewer, bigger triangles, and between their corners the two were up to 25 cm apart: whoever lay there hung in the air.
## Run after `valley 0`, `valley 1` and `ford` of convert_valley.gd:
##   godot --headless --path . -s tools/paper-crane-export/ground.gd [-- look]      look: only measures

const NEAR := .35          ## metres: up to here the two are the same ground
const APART := .6          ## and from here on it is a bridge, a cave or an overhang: left alone
const ON := .12            ## a floor or a stone this near to the old height is what he stands on: left alone


## Height of the topmost triangle at every crossing of the grid, -INF where there is none. `under`: only what is not above that
static func drawn(m: ArrayMesh, n: int, step: float, under := PackedFloat32Array()) -> PackedFloat32Array:
	var o := PackedFloat32Array(); o.resize(n * n); o.fill(-INF); var f := m.get_faces(); var h := n * .5
	for k in range(0, f.size(), 3):
		var a := f[k]; var b := f[k + 1]; var c := f[k + 2]; var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(d) < 1e-9: continue
		for j in range(maxi(0, ceili(minf(a.z, minf(b.z, c.z)) / step + h)), mini(n - 1, floori(maxf(a.z, maxf(b.z, c.z)) / step + h)) + 1):
			for i in range(maxi(0, ceili(minf(a.x, minf(b.x, c.x)) / step + h)), mini(n - 1, floori(maxf(a.x, maxf(b.x, c.x)) / step + h)) + 1):
				var x := (i - h) * step; var z := (j - h) * step
				var u := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / d; var v := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / d
				if u < -1e-4 or v < -1e-4 or u + v > 1.0001: continue
				var y := u * a.y + v * b.y + (1.0 - u - v) * c.y; var q := j * n + i
				if under.is_empty() or y <= under[q] + ON: o[q] = maxf(o[q], y)
	return o


func _initialize() -> void:
	for l in 2:
		var dir := "res://assets/valley%d/" % l; var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "valley.json")); var n := int(info.grid[0]); var step: float = info.grid[1]
		var high := (load(dir + "height.res") as Texture2D).get_image().get_data().to_float32_array(); var kind := (load(dir + "kind.res") as Texture2D).get_image().get_data()
		var land := drawn(load(dir + "land.res"), n, step); var things := drawn(load(dir + "things.res"), n, step, high); var off: Array[float] = []; var moved := 0; var kept := 0
		for q in high.size():
			if kind[q] == Valley.Kind.WATER or land[q] == -INF: continue
			var d := land[q] - high[q]
			if absf(things[q] - high[q]) < ON and things[q] > land[q] + .03: kept += 1; continue
			d *= 1.0 - smoothstep(NEAR, APART, absf(d))
			if kind[q] == Valley.Kind.FREE: off.append(absf(d))
			if absf(d) > .001: high[q] += d; moved += 1
		off.sort(); print("valley %d: %d of %d points moved, %d stand on something; on free ground half by less than %.1f cm, 1 in 10 by more than %.1f, 1 in 100 by more than %.1f" % [l, moved, high.size(), kept, off[off.size() / 2] * 100, off[off.size() * 9 / 10] * 100, off[off.size() * 99 / 100] * 100])
		if "look" in OS.get_cmdline_user_args(): continue
		ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, high.to_byte_array())), dir + "height.res", ResourceSaver.FLAG_COMPRESS)
	quit()
