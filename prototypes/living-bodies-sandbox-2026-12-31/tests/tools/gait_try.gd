extends SceneTree
# PROTOTYPE - NOT FOR PRODUCTION
# how he walks, in the numbers gait books use: ranges over three seconds. SP: metres a second
const B := preload("res://addons/living_bodies/living_body.gd")
func _initialize() -> void:
	for sp: float in [.8, 1.3, 1.7, 3.0]:
		var y := Yard.new(); var o := YardMan.new(y, Vector3(-9, 0, 3), [1.0, 1.0, 1.0, 1.0], "A", LivingMover.known(), 1); var men: Array[YardMan] = [o]; o.others = men; o.man.senses = []; o.man._ground = func(_x: float, _z: float) -> float: return 0.0; o.man.body._ground = o.man._ground; o.man._wall = func(_x: float, _z: float) -> float: return 9.0; o.man.body._wall = o.man._wall; o.man.yaw = PI * .5; o.man._settle(); o.steer = Vector3(sp, 0, 0)
		var r := {}; var s0 := 0; var z0 := 0.0
		for q in 360:
			o.man.want = Vector3(sp, 0, 0); o.man.tick(1.0 / 60)
			if q == 180: s0 = o.man.log_.steps; z0 = o.man.at.x
			if q < 180: continue
			var p := o.man.body.points.duplicate(); for i in p.size(): p[i] = Vector3(-p[i].z + 3.0, p[i].y, p[i].x)
			var hip := (p[B.HIP_L] + p[B.HIP_R]) * .5; var sho := (p[B.SHO_L] + p[B.SHO_R]) * .5
			var dh := p[B.HIP_L] - p[B.HIP_R]; var ds := p[B.SHO_L] - p[B.SHO_R]; var th := p[B.KNE_L] - p[B.HIP_L]; var sh := p[B.ANK_L] - p[B.KNE_L]; var up := p[B.ELB_L] - p[B.SHO_L]; var fo := p[B.HAN_L] - p[B.ELB_L]; var ft := p[B.TOE_L] - p[B.ANK_L]
			var v := {"hips up-down cm": hip.y * 100, "hips side cm": hip.x * 100, "head up-down cm": p[B.HEAD].y * 100, "pelvis turn": rad_to_deg(atan2(-dh.z, dh.x)), "pelvis drop": rad_to_deg(atan2(dh.y, dh.x)), "chest turn": rad_to_deg(atan2(-ds.z, ds.x)), "chest side": rad_to_deg(atan2(ds.y, ds.x)), "lean": rad_to_deg(atan2(sho.z - hip.z, sho.y - hip.y)), "thigh": rad_to_deg(atan2(th.z, -th.y)), "knee": rad_to_deg(th.angle_to(sh)), "upper arm": rad_to_deg(atan2(up.z, -up.y)), "elbow": rad_to_deg(up.angle_to(fo)), "foot pitch": rad_to_deg(asin(ft.normalized().y))}
			for k: String in v: var a: Array = r.get(k, [1e9, -1e9]); r[k] = [minf(a[0], v[k]), maxf(a[1], v[k])]
		print("--- %.1f m/s: really %.2f, %.0f steps a minute, step %.2f m, stance time %.2f of k.time %.2f, falls %d" % [sp, (o.man.at.x - z0) / 3.0, (o.man.log_.steps - s0) * 20.0, (o.man.at.x - z0) / maxf(o.man.log_.steps - s0, 1), o.man._long, o.man.k.time, o.man.log_.falls])
		for k: String in r: print("%-18s %6.1f .. %6.1f  range %.1f" % [k, r[k][0], r[k][1], r[k][1] - r[k][0]])
	quit()
