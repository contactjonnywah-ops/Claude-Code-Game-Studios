class_name BalanceSense
extends LivingSense
## On something narrow (a beam, the top of a wall) he goes slowly, sets one foot before the other, keeps over the
## middle and holds his arms out; the more he sways, the more they work.

const LOOKS := .30                      ## metres to each side where the ground has to be gone
const DROP := .13                       ## and how much lower it has to be
const PACE := .62                       ## metres a second

var narrow := 0.0                       ## 0 to 1: how much of this he does now
var _width := 0.0
var _off := 0.0


func think(man: LivingMover, dt: float) -> void:
	var is_ := false
	if man.state == LivingMover.State.ON and man.posture == LivingMover.Posture.UPRIGHT and not man.dead:
		var y := man.at.y; var l := man._left(); var gone := 0
		for s: float in [-1.0, 1.0]: if y - man._ground.call(man.at.x + l.x * LOOKS * s, man.at.z + l.z * LOOKS * s) > DROP: gone += 1
		is_ = gone == 2
		if is_:
			var from := 0.0; var to := 0.0
			for q in range(1, 7):
				if from == 0.0 and y - man._ground.call(man.at.x - l.x * .05 * q, man.at.z - l.z * .05 * q) > .06: from = -.05 * q
				if to == 0.0 and y - man._ground.call(man.at.x + l.x * .05 * q, man.at.z + l.z * .05 * q) > .06: to = .05 * q
			_off = (from + to) * .5
	narrow = move_toward(narrow, float(is_), dt * 3.0); man.spry = minf(man.spry, 1.0 - narrow)
	if narrow > .01 and man.k.has("width"):
		if _width == 0.0: _width = man.k.width
		man.k.width = lerpf(_width, .02, narrow)
		if man.want.length() > .05 and is_: man.want = man.want.limit_length(PACE) + man._left() * clampf(_off * 4.0, -.25, .25)
	elif _width > 0.0: man._mixed_for = []; _width = 0.0


func shape(man: LivingMover, _dt: float, _firm: PackedFloat32Array) -> void:
	if narrow < .02 or man.state != LivingMover.State.ON: return
	var roll := clampf(man._roll * 3.0 + man.go.dot(man._left()) * .8, -.6, .6); var top := (man._p[LivingBody.SHO_L] + man._p[LivingBody.SHO_R]) * .5
	for e in 2:
		if man.wounds[e] > .5: continue
		var side := 1.0 - 2.0 * e; var l := man._left() * side; var up := .10 - roll * side * .5 + .05 * sin(man._clock * 2.3 + e * 2.0)
		man._arm_to(e, top + l * (man._sho + (man._arm[0] + man._arm[1]) * .88) + Vector3.UP * up * man._size + man._facing() * .10, Vector3.DOWN - man._facing() * .4, narrow)
	man.glance.y = .35 * narrow
