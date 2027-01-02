class_name Ink
extends RefCounted
## The drawn pictures of the menus and of what is laid over the film. They are cut by design/ui/cut_sheets.py.

const IVORY := Color(.93, .92, .88)


## The pictures with these names, by name
static func pictures(names: Array) -> Dictionary:
	var all := {}
	for n: String in names: all[n] = load("res://assets/ui/%s.png" % n)
	return all


## A brush stroke laid round a circle. `sweep` a little over a whole turn lets the ends run into each other
static func ring(on: CanvasItem, stroke: Texture2D, middle: Vector2, radius: float, width: float, color: Color, from := -2.0, sweep := TAU + .2) -> void:
	var n := maxi(4, ceili(absf(sweep) * 10.0)); var at := PackedVector2Array(); var uv := PackedVector2Array(); var three := PackedInt32Array()
	for k in n + 1:
		var way := Vector2.from_angle(from + sweep * k / n)
		at.append(middle + way * (radius + width * .5)); at.append(middle + way * (radius - width * .5))
		uv.append(Vector2(float(k) / n, 0)); uv.append(Vector2(float(k) / n, 1))
		if k < n: three.append_array([k * 2, k * 2 + 1, k * 2 + 2, k * 2 + 1, k * 2 + 3, k * 2 + 2])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), three, at, PackedColorArray([color]), uv, PackedInt32Array(), PackedFloat32Array(), stroke.get_rid())
