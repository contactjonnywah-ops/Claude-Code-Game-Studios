class_name WaterTrial
extends TrainingTrial
## One try in the water, measured: how fast he is, what it costs him, whether he gets his breath, what slides and jerks.
## `plan` as for TrainingTrial, and `course`: a WaterCourse, `aim`: he goes there instead of along the middle, `clear`, `dive`

var water: WaterSense
var w := { }                            ## what was measured in the water: see report()
var _head_v := Vector3.ZERO


func _init(plan_: Dictionary, learned := {}, wet := {}) -> void:
	super(plan_, learned); water = WaterSense.new(course.surface, course.flow, wet); water.clear = plan.get("clear", .7); water.under = plan.get("dive", 0.0); water.tired = plan.get("tired", 0.0); man.senses.append(water)
	if plan.has("from"): man.at.z = plan.from; man.at.x = plan.get("x", 0.0); _put()
	for n in ["time", "watts", "far", "breath", "top", "wild", "slide", "dry", "hover"]: w[n] = 0.0


## Puts him where the plan says, standing there or, where it is too deep, swimming
func _put() -> void:
	var by := man.at - (man.body.points[B.HIP_L] + man.body.points[B.HIP_R]) * .5; by.y = man._y(man.at); man.at.y = by.y
	if water._deep(man.at, man) > 1.3 * man._size: by.y = float(course.surface(man.at.x, man.at.z)) - 1.65 * man._size
	for q in B.COUNT: man.body.points[q] += by; man.body._last[q] = man.body.points[q]
	man._settle(); _was = PackedVector3Array(); man.body._pose = man.body.points.duplicate(); man._p = man.body.points.duplicate(); man._floor = man.at.y


func tick(dt := 1.0 / 60) -> void:
	if plan.has("aim"): var to: Vector3 = plan.aim - man.at; to.y = 0.0; plan.turn = atan2(to.x, to.z) / maxf(time + dt, .01) # TrainingTrial goes to time * turn
	var was := man.at; var b := man.body.points[B.HEAD]; super(dt); var h := man.body.points[B.HEAD]
	if water.depth <= .02: return
	w.time += dt; w.far += LivingMover._flat_(man.at - was).length(); w.watts += (absf(water._force.dot(man.go)) if water.way == WaterSense.Way.WADE else water.work) * dt
	var v := (h - b) / dt; w.wild += minf((v - _head_v).length() / dt, 100.0) * dt; _head_v = v
	var level: float = course.surface(h.x, h.z); w.breath += dt * float(h.y > level - .02); w.top += (h.y - level) * dt
	# walking on the water: feet above the ground, near the surface, and nothing that carries him
	if man.state == LivingMover.State.ON and water.way == WaterSense.Way.WADE and minf(man.body.points[B.ANK_L].y, man.body.points[B.ANK_R].y) - course.ground(man.at.x, man.at.z) > .24 * man._size: w.hover += dt


func report() -> Dictionary:
	var o := super(); var t := maxf(w.time, .01); o.pace = w.far / t; o.watts = w.watts / t; o.breath = w.breath / t; o.top = w.top / t; o.wild = w.wild / t; o.hover = w.hover / t; o.wet = w.time; o.notes = water.notes; return o
