class_name LivingRoll
extends RefCounted
## Rolls somebody who lies on the ground over and over, with nothing but his own arms, legs and back.
## Every muscle pulls between two parts of him, so all pulls together never move or turn him as a whole: the pose he
## is after is laid over him as he lies right now, where it asks for no push and no spin. What rolls him is his
## weight and what he presses against the ground. The pose goes with how far round he is, not with a clock.
##
## A number here is [always, more on his back, more on the side he rolls to, and the same two twice a turn]; learned in fire.json. `rock`: stuck, he
## swings this far to and fro, as often a second, and reaches ahead of himself this far. "lead" is the
## side he rolls to, "trail" the other.

const B := preload("res://addons/living_bodies/living_body.gd")
const START := {
	twist = [0.0, -.3, 0.0], bend = [.10, 0.0, 0.0], tuck = [.35, 0.0, 0.0],
	lead_flex = [.10, -.25, .05], trail_flex = [.15, -.10, .25], lead_wide = [.05, -.1, 0.0], trail_wide = [.02, .1, -.15],
	lead_fold = [.30, -.20, 0.0], trail_fold = [.40, .20, .10], lead_elbow = [.5, -1.0, 0.0], trail_elbow = [.0, -1.0, .6],
	lead_push = [0.0, -.7, 0.0], trail_push = [0.0, .7, 0.0], firm = [.7, 0.0, 0.0], rock = [.8, 1.0, .3],
}
const RANGE := {
	twist = [[-.2, .2], [-.8, .8], [-.8, .8]], bend = [[-.1, .4], [-.3, .3], [-.3, .3]], tuck = [[0.0, .7], [-.3, .3], [-.3, .3]],
	lead_flex = [[-.1, .4], [-.35, .35], [-.35, .35]], trail_flex = [[-.1, .4], [-.35, .35], [-.35, .35]], lead_wide = [[-.05, .2], [-.2, .2], [-.2, .2]], trail_wide = [[-.05, .2], [-.2, .2], [-.2, .2]],
	lead_fold = [[.05, .7], [-.5, .5], [-.5, .5]], trail_fold = [[.05, .7], [-.5, .5], [-.5, .5]], lead_elbow = [[-1.0, 1.5], [-1.6, 1.6], [-1.6, 1.6]], trail_elbow = [[-1.0, 1.5], [-1.6, 1.6], [-1.6, 1.6]],
	lead_push = [[-.5, .5], [-1.0, 1.0], [-1.0, 1.0]], trail_push = [[-.5, .5], [-1.0, 1.0], [-1.0, 1.0]], firm = [[.3, .85], [-.25, .25], [-.25, .25]], rock = [[0.0, 1.6], [.5, 1.6], [0.0, .9]],
}

var learned: Dictionary = START
var way := 1.0                          ## 1: to his left, -1: to his right
var phase := 0.0                        ## 0 on his back, PI / 2 on the side he rolls to, PI on his belly
var turned := 0.0                       ## how far round he went since begin(), radians
var speed := 0.0                        ## radians a second
var calm := 0.0                         ## 1: he lies on his back, looks down himself and uses his hands
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## where they go then, in the world
var much: Array[float] = [0.0, 0.0]     ## and how much each of them does
var lies := 0.0                         ## 1: his trunk is level, 0: upright

var _q := PackedVector3Array()          # the pose, seen from himself
var _q_was := PackedVector3Array()
var _turn := Quaternion.IDENTITY
var _fresh := true
var _mid := Vector3.ZERO                # of what pulls, in the world
var _own := Vector3.ZERO                # and in the pose
var _stuck := 0.0                       # seconds he does not get any further
var _on := 0.0                          # the phase his pose is for
var _soft := 0.0                        # seconds since begin(): muscles take over slowly


func begin(to: float) -> void: way = signf(to); turned = 0.0; _fresh = true; _soft = 0.0


## The other way round, without stopping to think about it
func back() -> void: way = -way; phase = fposmod(-phase, TAU); _fresh = true


## One picture: sets what he is after, man._p and `firm`. `hard` 0: only lies there, 1: rolls. `brace`: hands to the ground before him
func move(man: LivingMover, dt: float, firm: PackedFloat32Array, hard := 1.0, brace := 0.0) -> void:
	_read(man, dt); _soft += dt
	var f := clampf(_at("firm"), .15, 1.0) * smoothstep(-.10, .35, _soft); _pose(man, hard, brace)
	for q in B.COUNT: firm[q] = f
	# what hurts pushes less
	for e in 2:
		for q: int in [B.ELB_L + e, B.HAN_L + e]: firm[q] *= 1.0 - .6 * man.wounds[e]
		for q: int in [B.KNE_L + e, B.ANK_L + e, B.TOE_L + e]: firm[q] *= 1.0 - .6 * man.wounds[4 + e]
	firm[B.TIP] = firm[B.HAN_R]; lay(man, _q, _q_was, dt, firm); _q_was = _q.duplicate()


## How far round he is, and how fast he turns
func _read(man: LivingMover, dt: float) -> void:
	var p := man.body.points; var t := B._torso(p, false); var h := B._torso(p, true); var y := t.y; var up := man.body._floor_up[B.HIP_L]
	if up == Vector3.ZERO: up = Vector3.UP
	lies = 1.0 - absf(y.dot(up)); var x := (t.x + h.x).normalized(); var z := x.cross(y).normalized()
	var now := fposmod(atan2(-x.dot(up) * way, z.dot(up)), TAU)
	if _fresh: phase = now
	var by := wrapf(now - phase, -PI, PI); phase = now
	if lies > .3: turned += by; speed = lerpf(speed, by / dt, .2)
	_stuck = _stuck + dt if speed < 1.2 else maxf(0.0, _stuck - dt * 4.0); var r: Array = learned.rock; _on = phase + r[2] + r[0] * sin(_stuck * r[1] * TAU) * minf(1.0, _stuck * 2.0)


func _at(n: String) -> float: var l: Array = learned[n]; return l[0] + l[1] * cos(_on) + l[2] * sin(_on) + (l[3] * cos(2.0 * _on) + l[4] * sin(2.0 * _on) if l.size() > 3 else 0.0)


## Stretched out, hands before his face; a leg, an elbow and the back do the work
func _pose(man: LivingMover, hard: float, brace: float) -> void:
	if _q.size() != B.COUNT: _q.resize(B.COUNT)
	var s := man._size; var x := Vector3.RIGHT; var y := Vector3.UP; var z := Vector3.BACK; var lead := 0 if way > 0.0 else 1; var half := man._back * .5; var twist := _at("twist") * way * .5 * hard; var bend := _at("bend")
	var top := y * half + z * bend * half; var low := -y * half + z * bend * half; var a := Basis(y, twist); var b := Basis(y, -twist)
	var neck := (y + z * _at("tuck")).normalized() * man._neck; _q[B.HEAD] = top + neck
	var under := -z * cos(phase) + x * way * sin(phase) if hard > 0.0 else z
	for e in 2:
		var side := 1.0 - 2.0 * e; var who := "lead_" if e == lead else "trail_"
		_q[B.SHO_L + e] = top + a * x * side * man._sho; _q[B.HIP_L + e] = low + b * x * side * man._hip
		var flex := lerpf(.1, _at(who + "flex"), hard); var wide := lerpf(.05, _at(who + "wide"), hard); var fold := clampf(lerpf(.2, _at(who + "fold"), hard), .03, 1.9)
		var d := b * Vector3(sin(wide) * side, -cos(flex) * cos(wide), sin(flex) * cos(wide)).normalized(); var out := b * x
		_q[B.KNE_L + e] = _q[B.HIP_L + e] + d * man._leg[0]; var shin := d.rotated(out, fold); _q[B.ANK_L + e] = _q[B.KNE_L + e] + shin * man._leg[1]
		_q[B.TOE_L + e] = _q[B.ANK_L + e] + (shin * .8 + (d - shin * d.dot(shin)) * .4 + b * z * .6).normalized() * B.TOE.length()
		# the hand covers his face, or presses against the ground under his shoulder
		var face := _q[B.HEAD] + (z * .19 - y * .05 + x * side * .055) * s; var press := _q[B.SHO_L + e] + (under * .46 + x * side * .12 - y * .10) * s
		var to := face.lerp(press, maxf(clampf(_at(who + "push"), 0.0, 1.0) * hard, brace)); var sho := _q[B.SHO_L + e]; to = sho + (to - sho).limit_length((man._arm[0] + man._arm[1]) * .97)
		_q[B.HAN_L + e] = to; _q[B.ELB_L + e] = LivingMover._bend(sho, to, man._arm[0], man._arm[1], -y + z * _at(who + "elbow") + x * side * .45)
	if calm > 0.0:
		var in_ := Basis(_turn).inverse(); _q[B.HEAD] = _q[B.HEAD].lerp(top + (y * .75 + z * .75).normalized() * man._neck, calm)
		for e in 2: if much[e] > 0.0: var sho := _q[B.SHO_L + e]; var to := _q[B.HAN_L + e].lerp(in_ * (hands[e] - _mid) + _own, much[e]); to = sho + (to - sho).limit_length((man._arm[0] + man._arm[1]) * .97); _q[B.HAN_L + e] = to; _q[B.ELB_L + e] = LivingMover._bend(sho, to, man._arm[0], man._arm[1], x * (1.0 - 2.0 * e) - y * .6)
	_q[B.TIP] = _q[B.HAN_R] + (_q[B.HAN_R] - _q[B.ELB_R]).normalized() * .1


## Lays a pose over him where it neither pushes nor spins him as a whole, and gives it to his muscles.
## `pose` and `was`: seen from himself, now and one picture ago. LivingBody.lead() must get his drift with it (State.LIE)
func lay(man: LivingMover, pose: PackedVector3Array, was: PackedVector3Array, dt: float, firm: PackedFloat32Array) -> void:
	var p := man.body.points; var v := man.body._v; var n := B.COUNT; var pull := PackedFloat32Array(); var calm := PackedFloat32Array(); pull.resize(n); calm.resize(n)
	var pa := Vector3.ZERO; var qa := Vector3.ZERO; var all := 0.0
	for q in n:
		var w := B.FIRM[q] * maxf(firm[q] * pow(1.0 - man.body._numb[q], 2.0), .01); pull[q] = B.HEFT[q] * w * w; calm[q] = B.HEFT[q] * w; pa += p[q] * pull[q]; qa += pose[q] * pull[q]; all += pull[q]
	pa /= all; qa /= all; _mid = pa; _own = qa
	if _fresh or was.size() != n: _turn = _torso_of(p).get_rotation_quaternion(); was = pose; _fresh = false
	var ax := Vector3.ZERO; var ay := Vector3.ZERO; var az := Vector3.ZERO
	for q in n: var a := (p[q] - pa) * pull[q]; var b := pose[q] - qa; ax += a * b.x; ay += a * b.y; az += a * b.z
	for k in 6:
		var r := Basis(_turn); var by := (r.x.cross(ax) + r.y.cross(ay) + r.z.cross(az)) / (absf(r.x.dot(ax) + r.y.dot(ay) + r.z.dot(az)) + 1e-6); var much := by.length()
		if much < 1e-5: break
		_turn = (Quaternion(by / much, much) * _turn).normalized()
	var turn := Basis(_turn); var own := PackedVector3Array(); own.resize(n); var ca := Vector3.ZERO; var va := Vector3.ZERO; all = 0.0
	for q in n: own[q] = (turn * (pose[q] - was[q]) / dt).limit_length(6.0); ca += p[q] * calm[q]; va += (v[q] - own[q]) * calm[q]; all += calm[q]
	ca /= all; va /= all; var l := Vector3.ZERO; var xx := 1e-4; var yy := 1e-4; var zz := 1e-4; var xy := 0.0; var xz := 0.0; var yz := 0.0
	for q in n:
		var r := p[q] - ca; var m := calm[q]; l += r.cross(v[q] - own[q]) * m
		xx += m * (r.y * r.y + r.z * r.z); yy += m * (r.x * r.x + r.z * r.z); zz += m * (r.x * r.x + r.y * r.y); xy -= m * r.x * r.y; xz -= m * r.x * r.z; yz -= m * r.y * r.z
	var spin := Basis(Vector3(xx, xy, xz), Vector3(xy, yy, yz), Vector3(xz, yz, zz)).inverse() * l; var drift := man.body.going(); man._p.resize(n)
	for q in n:
		var fast := va + spin.cross(p[q] - ca) + own[q]; var w := pull[q] / calm[q]
		# LivingBody takes three steps a picture, on average a third of one ahead; and with his whole weight: the body itself would hold up what is firm
		man._p[q] = pa + turn * (pose[q] - qa) + fast * dt / 3.0 + (fast - drift) * 1.8 / w + Vector3.DOWN * 9.81 * w / B.FIRM[q] / (w * w)
	for k in 2: _honest(man, dt, firm, drift)


## His joints and bones pull too, and that could still turn him. So the next picture is tried without any ground, and what
## moves him as a whole there, beyond his weight, is taken out of what he is after: only the ground can roll him
func _honest(man: LivingMover, dt: float, firm: PackedFloat32Array, drift: Vector3) -> void:
	var body := man.body; var n := B.COUNT; var h := B.STEP; var p := body.points.duplicate(); var v := body._v.duplicate(); var steps := 3
	var from := _whole(p, v); var brake := 1.0 - exp(-body._tune.brake * h); var will := PackedFloat32Array(); will.resize(n)
	for q in n: will[q] = firm[q] * pow(1.0 - body._numb[q], 2.0)
	for k in steps:
		var was := p.duplicate(); var mean := Vector3.ZERO; var all := 0.0
		for q in n: mean += v[q] * B.HEFT[q]; all += B.HEFT[q]
		mean /= all
		for q in n:
			var w := B.FIRM[q] * will[q]; var u := mean + (v[q] - mean).limit_length(13.0) * (1.0 - brake) + (((man._p[q] - p[q]) * w + (drift - v[q]) * 1.8) * w).limit_length(260.0) * h
			u.y -= 9.81 * (1.0 - will[q]) * h; p[q] += u * h
		body._hold(p); body._joints(p)
		for q in n: v[q] = (p[q] - was[q]) / h
	var to := _whole(p, v); var push: Vector3 = (from[1] - to[1] + Vector3.DOWN * 9.81 * h * steps) / dt; var spin: Vector3 = (to[3] as Basis).inverse() * (from[2] * pow(1.0 - brake, steps) - to[2]) / dt
	for q in n: var w := B.FIRM[q] * maxf(will[q], .01); man._p[q] += (push + spin.cross(body.points[q] - from[0])) * (1.0 + .6 * w * dt) / (w * w)


## His middle, how it goes, his spin, and how hard he is to turn
static func _whole(p: PackedVector3Array, v: PackedVector3Array) -> Array:
	var mid := Vector3.ZERO; var go := Vector3.ZERO; var spin := Vector3.ZERO; var all := 0.0; var a := Vector3.ONE * 1e-4; var b := Vector3.ZERO
	for q in B.COUNT: mid += p[q] * B.HEFT[q]; go += v[q] * B.HEFT[q]; all += B.HEFT[q]
	mid /= all; go /= all
	for q in B.COUNT:
		var r := p[q] - mid; var m := B.HEFT[q]; spin += r.cross(v[q] - go) * m
		a += Vector3(r.y * r.y + r.z * r.z, r.x * r.x + r.z * r.z, r.x * r.x + r.y * r.y) * m; b -= Vector3(r.x * r.y, r.x * r.z, r.y * r.z) * m
	return [mid, go, spin, Basis(Vector3(a.x, b.x, b.y), Vector3(b.x, a.y, b.z), Vector3(b.y, b.z, a.z))]


static func _torso_of(p: PackedVector3Array) -> Basis: return B._torso(p, false)
