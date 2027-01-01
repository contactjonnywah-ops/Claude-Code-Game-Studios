# PROTOTYPE - NOT FOR PRODUCTION
# A turn of TURN degrees at a walk (RUN=1: run), beside the recorded ones (people read: head 10-45 ahead of the hips, feet land 20-35 past them, 30-95 degrees in a stride of 1.23 s at .6-1 m/s). Run: TURN=90 godot --headless --path . -s tests/tools/turn_try.gd
extends SceneTree
const B := preload("res://addons/living_bodies/living_body.gd")
func _yaw(d: Vector3) -> float: return atan2(d.x, d.z)
func _initialize() -> void:
	var turn := deg_to_rad(float(OS.get_environment("TURN")) if OS.get_environment("TURN") else 90.0); var run := OS.get_environment("RUN") == "1"
	var y := Yard.new(); var m := YardMan.new(y, Vector3(0, 0, -4), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), 1); m.others = [m] as Array[YardMan]; m.order({ do = "go", at = Vector3(0, 0, 9), run = run }); var w := m.man; var was := Vector3.ZERO; var air := [false, false]
	for q in 360:
		if q == 150: m.orders.clear(); m.order({ do = "go", at = w.at + Vector3(sin(turn), 0, cos(turn)) * 8.0, run = run })
		m.tick(1.0 / 60); var p := w.body.points; var f := B._torso(p, false); var h := (p[B.HIP_L] - p[B.HIP_R]); var pel := _yaw(Vector3(-h.z, 0, h.x)); var g := (p[B.HIP_L] + p[B.HIP_R]) * .5; var v := (g - was) * 60.0; was = g
		var land := ""
		for e in 2:
			if air[e] and w._air[e] <= 0.0: land += " %s lands %.0f" % ["LR"[e], rad_to_deg(wrapf(_yaw(p[B.TOE_L + e] - p[B.ANK_L + e]) - pel, -PI, PI))]
			air[e] = w._air[e] > 0.0
		if q >= 144 and (q % 6 == 0 or land) and q < 270: print("TURN %.1f s pelvis %4.0f going %4.0f chest %4.0f head %4.0f speed %.2f lean %.0f%s" % [(q - 150) / 60.0, rad_to_deg(pel), rad_to_deg(_yaw(v)), rad_to_deg(wrapf(_yaw(f.z) - pel, -PI, PI)), rad_to_deg(wrapf(w.yaw + w._ahead * .8 - pel, -PI, PI)), Vector2(v.x, v.z).length(), rad_to_deg(asin(clampf(f.y.dot(Vector3(cos(pel), 0, -sin(pel))), -1, 1))), land])
	quit()
