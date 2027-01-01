extends RefCounted
# what goes on in the pictures of room_shot.gd
func order(r: Sandbox, at: Vector3, o: Array, build := 0) -> void:
	r._born = build; var m := r.spawn(at)
	for q: Dictionary in o: m.order(q, true)
func at_step(r: Sandbox, at: Vector3, step: String) -> void: var m := r.spawn(at); m.order({ do = "course" }); m._step = m._named(step)
func pair(r: Sandbox, sword: bool, at := Vector3(0, 0, 3)) -> void: var a := r.spawn(at); r._born = 0; var b := r.spawn(at + Vector3(2.4, 0, 0)); b.name = "Bo"; a.attack(b); b.attack(a); a.fight.sword = sword; b.fight.sword = sword
func none(r: Sandbox) -> void: r.spawn(Vector3(0, 0, 2))
func tools(r: Sandbox) -> Callable:
	for k in 4: r.spawn(Vector3(k * 2.0 - 3.0, 0, 4))
	var done := [0]; r.camera.position = Vector3(0, 2, 10)
	return func(t: float) -> void:
		var m := r.men
		if done[0] == 0 and t > .2: done[0] = 1; m[0].fire.flames.light(m[0].man, 3, .8); m[1].man.push(m[1].man.body.points[3], Vector3(0, 0, -5)); r.throw("arrow", m[2].man.body.points[10], m[2], 42); m[3].limbs.lose(m[3].man, "leg_r", LimbSense.MIDDLE, Vector3(1, 0, 0))
func crowd(r: Sandbox) -> void:
	for k in 9: r.spawn(Vector3(k % 3 * 1.6 - 1.6, 0, 2.0 + k / 3 * 1.6)).fight.sword = k % 2 == 0
	r.brawl = true
func drag(r: Sandbox) -> Callable: var m := r.spawn(Vector3(0, 0, 3)); return func(t: float) -> void: m.carried = LivingBody.HAN_R if t > .3 else -1; m.carry_to = Vector3(minf(t, 2.0), 1.9, 3)
func bar(r: Sandbox) -> void: at_step(r, Vector3(-17.4, 0, 13.5), "low bar")


## Somebody with that wound (LivingMover.WOUNDS) walks along the yard
func hurt(r: Sandbox, which: int, bad := 1.0) -> void:
	order(r, Vector3(-6, 0, 3), [{ do = "go", at = Vector3(6, 0, 3) }]); r.men[0].man.wounds[which] = bad
## `ways`: [seconds, what] one after the other, as a player taps them
func taps(r: Sandbox, at: Vector3, ways: Array) -> Callable:
	var m := r.spawn(at); var n := [0]
	return func(t: float) -> void: if n[0] < ways.size() and t >= float(ways[n[0]][0]): m.order(ways[n[0]][1]); n[0] += 1
## Ada and Bo as the sandbox begins, and Ada sent about
func both(r: Sandbox, ways: Array) -> Callable: var f := taps(r, Vector3(-1, 0, 2), ways); r.spawn(Vector3(1.4, 0, 1.2)); return f
## Knocked over by a blow `push` on the chest, and up again
func felled(r: Sandbox, push: Vector3) -> Callable: var m := r.spawn(Vector3(0, 0, 3)); var n := [0]; return func(t: float) -> void: if n[0] == 0 and t > .3: n[0] = 1; m.man._fall("test"); m.man.push(m.man.body.points[2], push)
## Jumps while he goes to `to`
func hop(r: Sandbox, from: Vector3, to: Vector3, run: bool) -> Callable: var m := r.spawn(from); m.order({ do = "go", at = to, run = run }); var n := [0]; return func(t: float) -> void: if n[0] == 0 and t > 1.8: n[0] = 1; m.man.jump(.35)


## Led by hand off a ledge that only stands there for the picture
func ledge(r: Sandbox, fast: float, high := 1.0) -> Callable:
	r.yard._flat(Rect2(-5, 1, 5, 2), high); var box := MeshInstance3D.new(); box.mesh = BoxMesh.new(); box.mesh.size = Vector3(5, high, 2); box.position = Vector3(-2.5, high * .5, 2); r.add_child(box)
	var m: YardMan = r.spawn(Vector3(-3.0, high, 2)); m.man.yaw = PI * .5; m.man._settle()
	return func(_t: float) -> void: m.steer = Vector3(fast, 0, 0)


## Shoved on the chest at .5 s and again every two seconds, each time from another side, walking (x) or standing
func shoved(r: Sandbox, hard: float, on := Vector3.INF) -> Callable:
	var m := r.spawn(Vector3(-2, 0, 3)); var n := [0]; if on != Vector3.INF: m.order({ do = "go", at = on })
	return func(t: float) -> void: if t > .5 + n[0] * 2.0: n[0] += 1; m.man.push(m.hips() + Vector3.UP * .4, Vector3(0, 0, hard).rotated(Vector3.UP, n[0] * 1.9))
