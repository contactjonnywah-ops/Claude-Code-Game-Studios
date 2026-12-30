class_name MadeMoves
extends RefCounted
## Movements nobody recorded, made out of recorded ones: how one sits on a horse, and a kick.

const HIP := Vector3(0, 1.63, -.05)  ## where one sits, above the ground
## thigh, shin and foot as the shader of the figure counts them, and where they hang on the body
const LEGS := [[7, 9, 15, 1.0], [8, 10, 16, -1.0]]
const KICK := 15                     ## pictures a kick lasts


## The book and the sheet of movements once more, with new ones at the end. `seated`: [new name, name of the one it comes from].
## The arms, the body and the sword stay as recorded; the legs are laid round the horse. `kick`: name of the one a kick begins in
static func with(from: Dictionary, moves: Texture2D, seated: Array, kick := "") -> Dictionary:
	var info := from.duplicate(); info.clips = from.clips.duplicate(); info.blade = from.blade.duplicate(); var old := moves.get_image(); var rows := old.get_height(); var to := rows
	for p: Array in seated: rows += int(from.clips[p[1]][1])
	if kick: rows += KICK
	var im := Image.create_empty(old.get_width(), rows, false, old.get_format()); im.blit_rect(old, Rect2i(Vector2i.ZERO, old.get_size()), Vector2i.ZERO)
	for p: Array in seated:
		var c: Array = from.clips[p[1]]; var n := int(c[1]); info.clips[p[0]] = [to, n, [[0, 0]]] + c.slice(3); var points := []
		for r in n:
			var row := int(c[0]) + r; var by := HIP - _at(old, row, 0)
			for q in int(from.slots):
				if q == 17: continue # how the cloth swings: no place
				for k in 3: var x := old.get_pixel(q * 3 + k, row); x.a += by[k]; im.set_pixel(q * 3 + k, to + r, x)
			for g: Array in LEGS:
				var thigh := Vector3(g[3] * .56, -.42, .72).normalized(); var shin := Vector3(g[3] * -.10, -1.0, -.22).normalized()
				_leg(im, to + r, g, HIP + Vector3(g[3] * .10, -.03, 0), thigh, shin, Vector3(0, -1, .12).normalized())
			var b: Array = from.blade.get(p[1], [])
			if r < b.size(): points.append([b[r][0] + by.x, b[r][1] + by.y, b[r][2] + by.z, b[r][3] + by.x, b[r][4] + by.y, b[r][5] + by.z])
		if points: info.blade[p[0]] = points
		to += n
	if kick:
		var row := int(from.clips[kick][0]); info.clips["kick"] = [to, KICK, [[0, 0]]]
		for r in KICK:
			im.blit_rect(old, Rect2i(0, row, old.get_width(), 1), Vector2i(0, to + r)); var u := r / 30.0
			# the knee comes up, the foot goes out, and back
			var up := smoothstep(0.0, .13, u) * (1.0 - smoothstep(.30, .47, u)); var out := smoothstep(.10, .19, u) * (1.0 - smoothstep(.25, .38, u)); var g: Array = LEGS[1]
			var thigh := Vector3(-.06, -1, .05).lerp(Vector3(-.03, -.12, 1), up).normalized(); var shin := Vector3(-.03, -1, -.10).lerp(Vector3(-.02, -.30, .95), out).normalized()
			_leg(im, to + r, g, _at(old, row, g[0]), thigh, shin, Vector3(0, -1, .05).lerp(Vector3(0, -.75, .65), out).normalized())
	return { info = info, moves = ImageTexture.create_from_image(im) }


static func _at(im: Image, row: int, part: int) -> Vector3:
	return Vector3(im.get_pixel(part * 3, row).a, im.get_pixel(part * 3 + 1, row).a, im.get_pixel(part * 3 + 2, row).a)


static func _leg(im: Image, row: int, g: Array, hip: Vector3, thigh: Vector3, shin: Vector3, foot: Vector3) -> void:
	var knee := hip + thigh * .43
	_put(im, row, g[0], thigh, hip); _put(im, row, g[1], shin, knee); _put(im, row, g[2], foot, knee + shin * .43)


## One bone: it hangs along `down` from `at`
static func _put(im: Image, row: int, part: int, down: Vector3, at: Vector3) -> void:
	var y := -down; var x := y.cross(Vector3.BACK).normalized(); var z := x.cross(y)
	for k in 3: im.set_pixel(part * 3 + k, row, Color(x[k], y[k], z[k], at[k]))
