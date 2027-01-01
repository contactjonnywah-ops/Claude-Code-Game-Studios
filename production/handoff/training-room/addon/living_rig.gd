class_name LivingRig
extends RefCounted
## Puts a LivingMover into any humanoid Skeleton3D: Godot's own humanoid names, Mixamo, Meshy and most others.
## He is measured from the skeleton's rest, which must stand upright, look along +Z and hold its arms out.
##
##     var rig := LivingRig.new(skeleton, ground, wall)
##     rig.mover.want = Vector3(0, 0, 1.3); rig.mover.wounds[4] = 1.0
##     rig.tick(delta)

const B := preload("res://addons/living_bodies/living_body.gd")
## what: the names it may have, without case, prefix, dots, dashes and underscores; %s is left or right
const NAMES := {
	hips = ["hips", "pelvis", "hip"], head = ["head"], neck = ["neck", "neck1", "neck01"],
	shoulder = ["%sshoulder", "%sclavicle", "clavicle%s", "shoulder%s"],
	arm = ["%supperarm", "%sarm", "upperarm%s", "arm%s"], forearm = ["%slowerarm", "%sforearm", "lowerarm%s", "forearm%s"], hand = ["%shand", "hand%s"],
	thigh = ["%supperleg", "%supleg", "%sthigh", "thigh%s", "upperleg%s"], shin = ["%slowerleg", "%sleg", "%scalf", "%sshin", "calf%s", "shin%s", "lowerleg%s"], foot = ["%sfoot", "foot%s"], toes = ["%stoes", "%stoebase", "%stoe", "ball%s", "toe%s", "toes%s"],
}

var mover: LivingMover
var skeleton: Skeleton3D
var bones := {}                         ## what (with _l or _r) -> number of the bone
var missing: Array[String] = []         ## what was not found; empty: ready

var _spine: Array[int] = []
var _rest: Array[Basis] = []            # each bone, seen from the skeleton
var _turn := {}                         # from this rig's rest to that of LivingMover
var _under := 0.0                       # the hip bone against the middle of the hip joints
var _side := Vector3.ZERO


## `skeleton_` stands where he starts. `learned`: see LivingMover
func _init(skeleton_: Skeleton3D, ground: Callable, wall: Callable, learned := {}) -> void:
	skeleton = skeleton_; bones = find(skeleton)
	for what: String in ["hips", "head"]: if not bones.has(what): missing.append(what)
	for what: String in ["arm", "forearm", "hand", "thigh", "shin", "foot"]: for s: String in ["_l", "_r"]: if not bones.has(what + s): missing.append(what + s)
	if missing: push_error("LivingRig: no bone for %s" % [missing]); return
	var at := func(what: String) -> Vector3: return _where() * skeleton.get_bone_global_rest(bones[what]).origin
	for k in skeleton.get_bone_count(): _rest.append(skeleton.get_bone_global_rest(k).basis.orthonormalized())
	var up := skeleton.get_bone_parent(bones.head)
	while up >= 0 and up != bones.hips:
		if up != bones.get("neck", -1): _spine.push_front(up)
		up = skeleton.get_bone_parent(up)
	var now: Array[Transform3D] = []; now.resize(18); var mid: Vector3 = (at.call("thigh_l") + at.call("thigh_r")) * .5; var parts := { "arm": B.Part.ARM_L, "forearm": B.Part.FOREARM_L, "hand": B.Part.HAND_L, "thigh": B.Part.THIGH_L, "shin": B.Part.SHIN_L, "foot": B.Part.FOOT_L }
	for q in 18: now[q] = Transform3D(Basis(), mid)
	for what: String in parts: for e in 2: now[parts[what] + e].origin = at.call(what + ["_l", "_r"][e])
	for e in 2: now[B.Part.SLEEVE_L + e] = now[B.Part.FOREARM_L + e]
	var size: float = (now[B.Part.THIGH_L].origin.distance_to(now[B.Part.SHIN_L].origin) + now[B.Part.SHIN_L].origin.distance_to(now[B.Part.FOOT_L].origin)) / LivingMover.LEG
	now[B.Part.HEAD].origin = at.call("head") + Vector3.UP * .07 * size; _side = at.call("hips") - mid
	mover = LivingMover.new(now, ground, wall, learned)
	# a flat foot has its ankle that high over the ground
	var low := INF
	for k in skeleton.get_bone_count(): low = minf(low, (_where() * skeleton.get_bone_global_rest(k).origin).y)
	mover._sole = clampf(now[B.Part.FOOT_L].origin.y - low + (.02 if bones.has("toes_l") else .08) * size, .05 * size, .15 * size); mover._low = mover._tall()
	for e in 2:
		var s: String = ["_l", "_r"][e]; var out := Vector3(1.0 - 2.0 * e, 1, 1)
		for q: Array in [["arm", "forearm", LivingMover.ARM_], ["forearm", "hand", LivingMover.ARM_], ["thigh", "shin", LivingMover.DOWN_], ["shin", "foot", LivingMover.DOWN_]]:
			_turn[q[0] + s] = Basis(Quaternion((_seen(q[1] + s) - _seen(q[0] + s)).normalized(), (q[2] * out).normalized()))
		_turn["hand" + s] = _turn["forearm" + s]


## A skeleton outside the scene stands where its own transform says
func _where() -> Transform3D: return skeleton.global_transform if skeleton.is_inside_tree() else skeleton.transform
func _seen(what: String) -> Vector3: return skeleton.get_bone_global_rest(bones[what]).origin


## Which bone is what
static func find(of: Skeleton3D) -> Dictionary:
	var o := {}; var names := {}
	for k in of.get_bone_count(): names[_plain(of.get_bone_name(k))] = k
	for what: String in NAMES:
		for n: String in NAMES[what]:
			if not "%s" in n:
				if names.has(n) and not o.has(what): o[what] = names[n]
				continue
			for e in 2:
				var key: String = what + ["_l", "_r"][e]
				for side: String in [["left", "l"], ["right", "r"]][e]: if names.has(n % side) and not o.has(key): o[key] = names[n % side]
	return o


static func _plain(n: String) -> String:
	n = n.get_slice(":", n.get_slice_count(":") - 1).to_lower()
	for c in ["mixamorig", "bip01", "bip001", "def-", "_", ".", "-", " "]: n = n.replace(c, "")
	return n


## Goes on by `dt` seconds and puts the skeleton there
func tick(dt: float) -> void:
	mover.tick(dt); pose()


## Puts the skeleton where the mover is now
func pose() -> void:
	var home := _where(); var turn := home.basis.orthonormalized().inverse(); var p := mover.parts; var done := {}; var part := B.Part
	var hips := p[part.PELVIS].basis; var chest := p[part.CHEST].basis; var head := p[part.HEAD].basis; var want := { bones.hips: hips }; var put := {}
	for k in _spine.size(): want[_spine[k]] = Basis(hips.get_rotation_quaternion().slerp(chest.get_rotation_quaternion(), minf(1.0, (k + 1.0) / _spine.size() * 1.6)))
	if bones.has("neck"): want[bones.neck] = Basis(chest.get_rotation_quaternion().slerp(head.get_rotation_quaternion(), .5))
	want[bones.head] = head
	for e in 2:
		var s: String = ["_l", "_r"][e]
		if bones.has("shoulder" + s): want[bones["shoulder" + s]] = chest
		put[bones["arm" + s]] = home.affine_inverse() * p[part.ARM_L + e].origin; put[bones["thigh" + s]] = home.affine_inverse() * p[part.THIGH_L + e].origin
		for q: Array in [["arm", part.ARM_L], ["forearm", part.FOREARM_L], ["hand", part.HAND_L], ["thigh", part.THIGH_L], ["shin", part.SHIN_L]]: want[bones[q[0] + s]] = p[q[1] + e].basis * (_turn[q[0] + s] as Basis)
		want[bones["foot" + s]] = p[part.FOOT_L + e].basis
	for k in skeleton.get_bone_count():
		var up := skeleton.get_bone_parent(k); var above: Basis = done.get(up, Basis()); var b: Basis
		if want.has(k): b = turn * (want[k] as Basis) * home.basis.orthonormalized() * _rest[k]; skeleton.set_bone_pose_rotation(k, (above.inverse() * b).get_rotation_quaternion())
		else: b = above * Basis(skeleton.get_bone_pose_rotation(k))
		done[k] = b.orthonormalized()
	_hips(home, hips)
	# the spine bends in another place than his: shoulders and hips are put where they belong
	for k: int in put: skeleton.set_bone_pose_position(k, skeleton.get_bone_global_pose(skeleton.get_bone_parent(k)).affine_inverse() * (put[k] as Vector3))


func _hips(home: Transform3D, hips: Basis) -> void:
	var mid := (mover.body.points[B.HIP_L] + mover.body.points[B.HIP_R]) * .5; var there := home.affine_inverse() * (mid + hips * _side); var up_ := skeleton.get_bone_parent(bones.hips)
	skeleton.set_bone_pose_position(bones.hips, there if up_ < 0 else skeleton.get_bone_global_pose(up_).affine_inverse() * there)
