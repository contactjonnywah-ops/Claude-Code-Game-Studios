class_name TrainingDummy
extends Node3D
## A plain doll for a LivingMover: his left side is lighter, what is wounded is red.

const B := preload("res://addons/living_bodies/living_body.gd")
const LIMBS := [[B.HEAD, -1, .05, 2], [B.SHO_L, B.ELB_L, .045, 0], [B.ELB_L, B.HAN_L, .038, 0], [B.SHO_R, B.ELB_R, .045, 1], [B.ELB_R, B.HAN_R, .038, 1], [B.HIP_L, B.KNE_L, .07, 4], [B.KNE_L, B.ANK_L, .05, 4], [B.HIP_R, B.KNE_R, .07, 5], [B.KNE_R, B.ANK_R, .05, 5]]
const BOXES := [[B.Part.CHEST, Vector3(.34, .30, .20), Vector3(0, .32, 0), 3], [B.Part.PELVIS, Vector3(.28, .18, .19), Vector3(0, .04, 0), 3], [B.Part.HEAD, Vector3(.16, .22, .19), Vector3(0, .05, .02), 2], [B.Part.HAND_L, Vector3(.16, .035, .08), Vector3(.05, -.04, 0), 0], [B.Part.HAND_R, Vector3(.16, .035, .08), Vector3(-.05, -.04, 0), 1], [B.Part.FOOT_L, Vector3(.09, .07, .24), Vector3(0, -.06, .06), 4], [B.Part.FOOT_R, Vector3(.09, .07, .24), Vector3(0, -.06, .06), 5]]

var _rods: Array[MeshInstance3D] = []
var _bits: Array[MeshInstance3D] = []


func _init() -> void:
	for l: Array in LIMBS:
		var m := MeshInstance3D.new(); var c := CapsuleMesh.new(); c.radius = l[2]; c.height = 1.0; m.mesh = c; _paint(m, l[3]); _rods.append(m); add_child(m)
	for b: Array in BOXES:
		var m := MeshInstance3D.new(); var c := BoxMesh.new(); c.size = b[1]; m.mesh = c; _paint(m, b[3]); _bits.append(m); add_child(m)


func _paint(m: MeshInstance3D, w: int) -> void:
	var s := StandardMaterial3D.new(); s.albedo_color = Color(.85, .85, .85) if w in [0, 4] else Color(.30, .32, .36) if w in [1, 5] else Color(.58, .58, .6); m.material_override = s; m.set_meta("plain", s.albedo_color); m.set_meta("wound", w)


## A new length means a new mesh, which is dear: not for a hair's breadth
static func _long(m: CapsuleMesh, long: float) -> void: if absf(m.height - long) > .008: m.height = long


## Where he is now
func show_man(man: LivingMover) -> void:
	var p := man.body.points
	for k in LIMBS.size():
		var a := p[LIMBS[k][0]]; var b := p[LIMBS[k][1]] if LIMBS[k][1] >= 0 else (p[2] + p[3]) * .5; var y := b - a; var long := y.length(); _long(_rods[k].mesh, long + float(LIMBS[k][2]) * 2.0); y /= long; var x := y.cross(Vector3.RIGHT if absf(y.x) < .9 else Vector3.UP).normalized(); _rods[k].transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * .5)
	for k in BOXES.size(): var m := man.parts[BOXES[k][0]]; _bits[k].transform = Transform3D(m.basis, m * (BOXES[k][2] * man._size))
	for m: MeshInstance3D in _rods + _bits: (m.material_override as StandardMaterial3D).albedo_color = (m.get_meta("plain") as Color).lerp(Color(.85, .1, .08), man.wounds[m.get_meta("wound")])
