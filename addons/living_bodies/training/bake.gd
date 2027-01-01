extends SceneTree
## Writes the learned movements down as plain animations, for figures that shall not be moved by LivingMover:
## godot --headless --path . -s addons/living_bodies/training/bake.gd -- <out.res>
## Bones are named as in Godot's SkeletonProfileHumanoid (import: Skeleton3D > Retarget > Bone Map). Only turns are
## written, and the way of the hips for a skeleton whose motion_scale is right, so that any build can use them.
## Loops stay on the spot; how fast they go is in the metadata `speed`. Reactions carry their way in the hips.

const SHOW := { upright = .9, sitting = .3, crawling = .45 }
const FPS := 30.0

var _s: Skeleton3D
var _r: LivingRig
var _frames: Array[Dictionary] = []
var _tall := 1.0
var _worst := 0.0


func _initialize() -> void: _all()


func _all() -> void:
	await process_frame             # outside a scene a skeleton does not tell where its bones are
	var lib := AnimationLibrary.new()
	for posture: String in SHOW:
		for wound: String in [""] + LivingMover.WOUNDS:
			var hurt := "_hurt_" + wound if wound else ""; lib.add_animation(posture + "_move" + hurt, _loop(posture, wound, SHOW[posture] if wound else { upright = 1.3, sitting = .3, crawling = .5 }[posture])); lib.add_animation(posture + "_still" + hurt, _loop(posture, wound, 0.0))
	lib.add_animation("upright_run", _loop("upright", "", 3.2))
	for side: String in ["front", "back", "left", "right"]:
		var a: Vector3 = { front = Vector3(0, 0, -1), back = Vector3(0, 0, 1), left = Vector3(-1, 0, 0), right = Vector3(1, 0, 0) }[side]
		lib.add_animation("pushed_from_" + side, _once(0.0, func() -> void: _push(a * 2.4), 1.8))
		lib.add_animation("walk_pushed_from_" + side, _once(1.2, func() -> void: _push(a * 2.0), 1.8))
		lib.add_animation("knocked_over_from_" + side + "_and_up", _once(0.0, func() -> void: _push(a * 5.0); _r.mover._fall("baked"), 9.0, true))
	for posture: String in ["sitting", "crawling"]: lib.add_animation(posture + "_knocked_over_and_up", _once(0.0, func() -> void: _push(Vector3(0, 0, -3.5)); _r.mover._fall("baked"), 9.0, true, posture))
	lib.add_animation("trip_caught", _once(1.4, func() -> void: _step_until(.35); _r.mover._trip(1 - _r.mover._stand, .35), 1.8))
	lib.add_animation("trip_stumble", _once(1.4, func() -> void: _step_until(.7); _r.mover._trip(1 - _r.mover._stand, .7), 1.8))
	lib.add_animation("jump", _once(0.0, func() -> void: _r.mover.jump(.35), 1.9)); lib.add_animation("jump_walking", _once(1.4, func() -> void: _r.mover.jump(.35), 1.7))
	for c: Array in [["upright", 1], ["upright", 2], ["sitting", 0], ["sitting", 2], ["crawling", 0], ["crawling", 1]]: lib.add_animation("%s_to_%s" % [c[0], LivingMover.POSTURES[c[1]]], _once(0.0, func() -> void: _r.mover.take(c[1]), 5.0, true, c[0]))
	var out := OS.get_cmdline_user_args()[0]; var err := ResourceSaver.save(lib, out, ResourceSaver.FLAG_COMPRESS)
	print("| %d animations, saved: %s, hands and feet at most %.3f m off" % [lib.get_animation_list().size(), error_string(err), _worst]); quit()


func _new(posture: String, wound: String, speed: float) -> void:
	if _s: _s.free()
	_s = Skeleton3D.new(); root.add_child(_s); var h := SkeletonProfileHumanoid.new()
	for k in h.bone_size: _s.add_bone(h.get_bone_name(k))
	for k in h.bone_size: _s.set_bone_parent(k, h.find_bone(h.get_bone_parent(k))); _s.set_bone_rest(k, h.get_reference_pose(k)); _s.reset_bone_pose(k)
	_r = LivingRig.new(_s, func(_x: float, _z: float) -> float: return 0.0, func(_x: float, _z: float) -> float: return 99.0)
	_tall = _s.get_bone_global_rest(_r.bones.hips).origin.y; var m := _r.mover
	if wound: m.wounds[LivingMover.WOUNDS.find(wound)] = 1.0
	if posture != "upright": m.posture = LivingMover.POSTURES.find(posture) as LivingMover.Posture; m._mixed_for = []; m._learn(); m._settle(); m._way = [[posture, 1.0]]; m._begin()
	for k in 60 * 2: m.tick(1.0 / 60)
	m.want = Vector3(0, 0, speed)
	if speed: for k in 60 * 6: m.tick(1.0 / 60)
	_frames = []


func _push(v: Vector3) -> void: _r.mover.push(_r.mover.body.points[2].lerp(_r.mover.body.points[3], .5), v)


func _step_until(s: float) -> void:
	for k in 60:
		if _r.mover._stepping and absf(_r.mover._t / _r.mover._long - s) < .04: return
		_r.mover.tick(1.0 / 60)


## One picture: turns of every bone he uses. Shoulders and hips stay where the skeleton has them, arms and legs are bent to reach
func _shot() -> void:
	_r.pose(); var ends := {}
	for l: Array in [["arm", "forearm", "hand"], ["thigh", "shin", "foot"]]:
		for s: String in ["_l", "_r"]: ends[l[2] + s] = [_s.get_bone_global_pose(_r.bones[l[2] + s]), _s.get_bone_global_pose(_r.bones[l[1] + s]).origin]
	for l: Array in [["arm", "forearm", "hand"], ["thigh", "shin", "foot"]]:
		for s: String in ["_l", "_r"]:
			var a: int = _r.bones[l[0] + s]; var b: int = _r.bones[l[1] + s]; var c: int = _r.bones[l[2] + s]; _s.set_bone_pose_position(a, _s.get_bone_rest(a).origin)
			var end: Transform3D = ends[l[2] + s][0]; var from := _s.get_bone_global_pose(a).origin; var l1 := _s.get_bone_rest(b).origin.length(); var l2 := _s.get_bone_rest(c).origin.length()
			var mid := LivingMover._bend(from, end.origin, l1, l2, (ends[l[2] + s][1] as Vector3) - (from + end.origin) * .5)
			_aim(a, b, mid); _aim(b, c, end.origin); _s.set_bone_pose_rotation(c, (_s.get_bone_global_pose(b).basis.orthonormalized().inverse() * end.basis.orthonormalized()).get_rotation_quaternion()); _worst = maxf(_worst, _s.get_bone_global_pose(c).origin.distance_to(end.origin))
	var o := { at = _s.get_bone_pose_position(_r.bones.hips), where = _r.mover.at }
	for k in _used(): o[k] = _s.get_bone_pose_rotation(k)
	_frames.append(o)


func _aim(bone: int, next: int, to: Vector3) -> void:
	var g := _s.get_bone_global_pose(bone); var d := (_s.get_bone_global_pose(next).origin - g.origin).normalized(); var turn := Basis(Quaternion(d, (to - g.origin).normalized()))
	_s.set_bone_pose_rotation(bone, (_s.get_bone_global_pose(_s.get_bone_parent(bone)).basis.orthonormalized().inverse() * turn * g.basis.orthonormalized()).get_rotation_quaternion())


func _used() -> Array:
	var o: Array = _r._spine.duplicate()
	for what: String in _r.bones: if not what.begins_with("toes"): o.append(_r.bones[what])
	return o


## From one landing of the left limb to the next, closed
func _loop(posture: String, wound: String, speed: float) -> Animation:
	_new(posture, wound, speed); var m := _r.mover; var n := 0; var seen := 0; var was := m._phase; var foot := m._stand
	if speed == 0.0: n = 180                    # a still one breathes for three seconds
	while speed > 0.0 and seen < 2 and n < 900:
		m.tick(1.0 / 60); var begins := m._stand == 0 and foot != 0 if posture == "upright" else m._phase < was; was = m._phase; foot = m._stand
		if begins: seen += 1
		if seen == 1: _shot(); n += 1
	if speed == 0.0: for k in n: m.tick(1.0 / 60); _shot()
	var way: Vector3 = _frames[-1].where - _frames[0].where; var last := _frames.size() - 1; var home: Vector3 = _frames[0].where
	for k in _frames.size():
		var f := _frames[k]; var s := float(k) / last; f.at -= home + way * s
	# what is left between the end and the beginning is spread over the round
	var first := _frames[0].duplicate(); var end := _frames[-1].duplicate()
	for k in _frames.size():
		var f := _frames[k]; var s := float(k) / last; f.at += (first.at - end.at) * s
		for b: int in _used(): f[b] = (Quaternion.IDENTITY.slerp((first[b] as Quaternion) * (end[b] as Quaternion).inverse(), s) * (f[b] as Quaternion)).normalized()
	var a := _write(); a.loop_mode = Animation.LOOP_LINEAR; a.set_meta("speed", snappedf(way.length() / (last / 60.0), .01)); return a


## Something that happens once. `until`: ends when he is on his feet (or where he belongs) again
func _once(speed: float, what: Callable, seconds: float, until := false, posture := "upright") -> Animation:
	_new(posture, "", speed); var m := _r.mover; var home := m.at
	if speed == 0.0: for k in 12: m.tick(1.0 / 60); _shot()
	what.call(); home = _frames[0].where if _frames else m.at
	for k in int(seconds * 60):
		m.tick(1.0 / 60); _shot()
		if until and k > 60 and m.state == LivingMover.State.ON and m._since > .5: break
	for f in _frames: f.at -= Vector3(home.x, 0, home.z)
	return _write()


func _write() -> Animation:
	var a := Animation.new(); a.length = (_frames.size() - 1) / 60.0; var used := _used(); var step := int(60.0 / FPS)
	var keys: Array[int] = []; for k in range(0, _frames.size(), step): keys.append(k)
	if keys[-1] != _frames.size() - 1: keys.append(_frames.size() - 1)
	var t := a.add_track(Animation.TYPE_POSITION_3D); a.track_set_path(t, "%GeneralSkeleton:Hips")
	for k in keys: a.position_track_insert_key(t, k / 60.0, (_frames[k].at as Vector3) / _tall)
	for b: int in used:
		t = a.add_track(Animation.TYPE_ROTATION_3D); a.track_set_path(t, "%GeneralSkeleton:" + _s.get_bone_name(b)); var last := Quaternion.IDENTITY
		for k in keys: var q: Quaternion = _frames[k][b]; q = -q if q.dot(last) < 0.0 else q; last = q; a.rotation_track_insert_key(t, k / 60.0, q)
	return a
