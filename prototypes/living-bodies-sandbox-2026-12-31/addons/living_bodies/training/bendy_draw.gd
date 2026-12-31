class_name BendyDraw
extends Node3D
## Draws BendyThings plainly: wood brown, leaves green, cloth and doors pale. Call show_things() once a picture.

const TINT := { BendyThing.Kind.BRANCH: Color(.36, .24, .14), BendyThing.Kind.ROPE: Color(.75, .68, .50), BendyThing.Kind.REED: Color(.62, .66, .30), BendyThing.Kind.DOOR: Color(.70, .58, .40), BendyThing.Kind.BEAM: Color(.30, .18, .12) }

var _bits := {}


func show_things(things: Array[BendyThing]) -> void:
	for t in things:
		if not _bits.has(t): _bits[t] = _make(t)
		var n := 0
		for r in t.rods:
			for j in BendyThing.JOINTS:
				var a := r.points[j]; var b := r.points[j + 1]; var m: MeshInstance3D = _bits[t][n]; n += 1
				if t.kind == BendyThing.Kind.DOOR: m.transform = Transform3D(Basis((b - a).normalized(), Vector3.UP, (b - a).normalized().cross(Vector3.UP)), (a + b) * .5 + Vector3.UP * (t.high - t.low) * .5); continue
				var y := (b - a).normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < .9 else Vector3.UP).normalized(); m.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * .5)


func _make(t: BendyThing) -> Array:
	var o := []; var n := RandomNumberGenerator.new(); n.seed = 5
	for r in t.rods:
		for j in BendyThing.JOINTS:
			var m := MeshInstance3D.new(); var long := r.points[j].distance_to(r.points[j + 1]); var mat := StandardMaterial3D.new(); mat.albedo_color = TINT[t.kind]
			if t.kind == BendyThing.Kind.DOOR: var c := BoxMesh.new(); c.size = Vector3(long * 1.02, t.high - t.low, .03); m.mesh = c
			else: var c := CylinderMesh.new(); c.bottom_radius = r.thick[j]; c.top_radius = r.thick[mini(j + 1, BendyThing.JOINTS - 1)]; c.height = long * 1.04; m.mesh = c
			m.material_override = mat; add_child(m); o.append(m)
			if t.kind == BendyThing.Kind.BRANCH and j > 1 or t.kind == BendyThing.Kind.REED and j > 3:
				for k in (5 if t.kind == BendyThing.Kind.BRANCH else 2):
					var l := MeshInstance3D.new(); var c := SphereMesh.new(); c.radius = .5; c.height = 1.0; l.mesh = c; var g := StandardMaterial3D.new(); g.albedo_color = Color(.22, .45, .18).lerp(Color(.35, .55, .22), n.randf()); l.material_override = g
					l.transform = Transform3D(Basis.from_euler(Vector3(n.randf(), n.randf() * TAU, n.randf() * 2.0)).scaled(Vector3(.10, .012, .045)), Vector3(n.randf_range(-.05, .05), (n.randf() - .5) * long, n.randf_range(-.05, .05))); m.add_child(l)
	return o
