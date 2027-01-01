class_name SwordHold
extends LivingSense
## While a LivingMover has a swordsman, his arms and back still do what his fight wants: they keep the
## recorded guard, as far as he is steady. Who loses his balance needs them to catch himself.

const B := preload("res://addons/living_bodies/living_body.gd")

var wish := PackedVector3Array()   ## the recorded pose as the points of LivingBody, turned the way he stands
var much := 1.0                    ## how much of it he manages now


func shape(man: LivingMover, dt: float, _firm: PackedFloat32Array) -> void:
	var on := man.state == LivingMover.State.ON and man.posture == LivingMover.Posture.UPRIGHT
	var to := (1.0 - man._danger) * (1.0 - .8 * smoothstep(.3, 1.0, man._shaken)) if on else 0.0
	much = move_toward(much, clampf(to, 0.0, 1.0), dt * (3.0 if to > much else 7.0))
	if wish.is_empty() or much <= 0.0: return
	var p := man._p; var hips := (p[B.HIP_L] + p[B.HIP_R]) * .5; var its := (wish[B.HIP_L] + wish[B.HIP_R]) * .5
	var old := p.duplicate(); var back := much * .6
	for q: int in [B.SHO_L, B.SHO_R, B.HEAD]: p[q] = p[q].lerp(hips + wish[q] - its, back)
	for e in 2:
		var sho := B.SHO_L + e; var elb := B.ELB_L + e; var han := B.HAN_L + e; var w := much * (1.0 - .7 * man.wounds[e])
		p[elb] = p[sho] + (old[elb] - old[sho]).lerp(wish[elb] - wish[sho], w); p[han] = p[sho] + (old[han] - old[sho]).lerp(wish[han] - wish[sho], w)
	p[B.TIP] = p[B.HAN_R] + (old[B.TIP] - old[B.HAN_R]).lerp(wish[B.TIP] - wish[B.HAN_R], much)
	man._p = p
