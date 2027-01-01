extends SceneTree
## Other humanoid skeletons follow a LivingMover: godot --headless --path . -s tests/rig.gd
## Not a unit test, because a Skeleton3D only works out its bones once it is in the scene.

const B := preload("res://addons/living_bodies/living_body.gd")


func _initialize() -> void: _go()


func _go() -> void:
	await process_frame
	var s := Skeleton3D.new(); var h := SkeletonProfileHumanoid.new()
	for k in h.bone_size: s.add_bone(h.get_bone_name(k))
	for k in h.bone_size: s.set_bone_parent(k, h.find_bone(h.get_bone_parent(k))); s.set_bone_rest(k, h.get_reference_pose(k)); s.reset_bone_pose(k)
	root.add_child(s); var c := TrainingCourse.new(0, .4, ["flat"]); var r := LivingRig.new(s, c.ground, c.wall); var worst := 0.0; r.mover.want = Vector3(0, 0, 1)
	for k in 10: r.tick(1.0 / 60)                # he finds his feet first
	for k in 240: r.tick(1.0 / 60); worst = maxf(worst, s.get_bone_global_pose(r.bones.foot_l).origin.distance_to(r.mover.parts[B.Part.FOOT_L].origin))
	var good := r.missing.is_empty() and worst < .03 and r.mover.at.z > 1.5
	print("%s: foot at most %.3f m off, went %.1f m" % ["ok" if good else "FAILED", worst, r.mover.at.z]); quit(0 if good else 1)
