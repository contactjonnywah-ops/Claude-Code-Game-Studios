class_name Arrow
extends MeshInstance3D
## A shaft on its way. It can be turned aside, or stepped out of.

var by: Ronin
var gone := false

var _v := Vector3.ZERO
var _t := 0.0


func _init(from: Ronin, at: Vector3, to: Vector3, speed: float) -> void:
	by = from; position = at; _v = (to - at).normalized() * speed
	var m := CylinderMesh.new(); m.top_radius = .008; m.bottom_radius = .012; m.height = .85; m.radial_segments = 5; mesh = m
	var p := StandardMaterial3D.new(); p.albedo_color = Color(.75, .72, .65); p.emission_enabled = true; p.emission = Color(.5, .5, .5); material_override = p


func tick(dt: float, hero: Hero, world: Valley, fx: Effects) -> void:
	_t += dt; position += _v * dt
	var y := _v.normalized(); var x := y.cross(Vector3.UP).normalized(); basis = Basis(x, y, x.cross(y))
	var d := hero.position + Vector3(0, 1.15, 0) - position
	if d.length() < .75:
		if hero.struck(by, "arrow") != FightRules.Answer.MISSED: gone = true
		else: fx.sound("swing", -16.0)
	elif position.y < world.height(position.x, position.z) or world.kind(position.x, position.z) == Valley.Kind.THING and position.y < world.height(position.x, position.z) + 2.4 or _t > 2.5: gone = true; fx.sound("stab", -20.0)
