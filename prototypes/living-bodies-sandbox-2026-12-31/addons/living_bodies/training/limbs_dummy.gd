class_name LimbsDummy
extends TrainingDummy
## The doll with parts missing: what is gone is not drawn, the stump ends in a dark cap, what came off lies there.

var limbs: LimbSense

const RODS := [[5, 6], [7, 8], [1, 2], [3, 4]]          ## of LIMBS: upper and lower, by LimbSense.NAMES
const ENDS := [5, 6, 3, 4]                              ## of BOXES

var _caps: Array[MeshInstance3D] = []
var _off: Array[Node3D] = []


func show_man(man: LivingMover) -> void:
	super(man)
	if not limbs: return
	if _caps.is_empty(): for q in 4: var m := MeshInstance3D.new(); var c := SphereMesh.new(); var r: float = .056 if q < 2 else .046; c.radius = r; c.height = r * 2.0; m.mesh = c; var s := StandardMaterial3D.new(); s.albedo_color = Color(.16, .13, .13); m.material_override = s; _caps.append(m); add_child(m)
	for q in 4:
		var n := limbs.lost[q]; _bits[ENDS[q]].visible = n == 0; _rods[RODS[q][1]].visible = n < 2; _rods[RODS[q][0]].visible = n < 3; _caps[q].visible = n > 0
		if n: _caps[q].position = limbs.stump(man, q); _caps[q].scale = Vector3.ONE * (1.0 if n < 2 else 1.35)
	while _off.size() < limbs.loose.size():
		var o := limbs.loose[_off.size()]; var root := Node3D.new()
		for k in maxi(1, o.points.size() - 1):
			var m := MeshInstance3D.new(); var thick: float = maxf(.03, minf(LivingBody.THICK[o.bones[k]], .055))
			if k == o.points.size() - 2 or o.points.size() < 2 or o.bones[k + 1] == LivingBody.TIP: var b := BoxMesh.new(); b.size = Vector3(.07, 1, .05); m.mesh = b
			else: var c := CapsuleMesh.new(); c.radius = thick; c.height = 1.0; m.mesh = c
			_paint(m, [4, 5, 0, 1][o.limb]); root.add_child(m)
		_off.append(root); add_child(root)
	for n in _off.size():
		var o := limbs.loose[n]
		for k in _off[n].get_child_count():
			var a := o.points[k]; var b := o.points[k + 1] if k + 1 < o.points.size() else a + Vector3(.01, 0, .1); var y := b - a; var long := maxf(y.length(), .02); y = y.normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < .9 else Vector3.UP).normalized(); var m := _off[n].get_child(k) as MeshInstance3D
			if m.mesh is CapsuleMesh: (m.mesh as CapsuleMesh).height = long + (m.mesh as CapsuleMesh).radius * 2.0
			else: (m.mesh as BoxMesh).size.y = long + .04
			m.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * .5)
