class_name PaperCrane
extends MeshInstance3D
## What she leaves behind: a folded crane whose wings stir in the wind.

const LONG := .16

var _t := randf() * 9.0


func _init() -> void:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	# body, wings, neck with its beak, tail: every fold a flat face
	var top := Vector3(0, .55, 0); var low := Vector3(0, 0, 0); var fore := Vector3(0, .28, .5); var aft := Vector3(0, .28, -.5)
	for e: float in [-1.0, 1.0]:
		var hip := Vector3(.22 * e, .22, 0); var tip := Vector3(1.25 * e, .62, -.12)
		for f: Array in [[low, fore, hip], [low, hip, aft], [fore, top, hip], [aft, hip, top], [hip, tip, fore * .6 + top * .4], [hip, aft * .6 + top * .4, tip]]:
			_face(s, f)
		_face(s, [Vector3(.05 * e, .3, .38), Vector3(0, 1.0, .92), Vector3(0, .24, .55)]); _face(s, [Vector3(.05 * e, .3, -.38), Vector3(0, .22, -.55), Vector3(0, 1.05, -1.0)])
		_face(s, [Vector3(.03 * e, .97, .88), Vector3(0, .80, 1.22), Vector3(0, 1.02, .93)])
	mesh = s.commit()
	var m := StandardMaterial3D.new(); m.albedo_color = Color(.88, .87, .82); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = .9
	m.emission_enabled = true; m.emission = Color(.9, .9, .86); m.emission_energy_multiplier = .35; material_override = m
	scale = Vector3.ONE * LONG


func _face(s: SurfaceTool, p: Array) -> void:
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	for q: Vector3 in p: s.set_normal(n); s.add_vertex(q)


func _process(dt: float) -> void:
	_t += dt; rotation = Vector3(.05 * sin(_t * 2.3), .6 + .18 * sin(_t * 1.3), .10 * sin(_t * 1.9))
