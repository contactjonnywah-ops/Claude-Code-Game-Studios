extends SceneTree
## The horse made with Meshy, as the game rides it: godot --headless --path . -s tools/paper-crane-export/steed.gd
## Out of assets/models/horse.glb comes assets/common/horse.scn: skeleton, skin and, as meta "gaits", how it stands, walks,
## canters and gallops. Each gait on the spot, in STEPS pictures a stride, with the metres a stride covers.

const TALL := 2.75          ## the model is 75 cm high
const STEPS := 32
const GAITS := { "stand": "horse_Idle1", "walk": "horse_Walk", "canter": "horse_Canter", "gallop": "horse_Sprint" }
const HIPS := "hips"
const SADDLE := "spine2"    ## what carries the rider
const DOWN := .012          ## of the model's metres: a hoof no higher than that stands

var bones: Skeleton3D
var hoofs: Array[int] = []
var legs: Array[int] = []


func _initialize() -> void:
	var doc := GLTFDocument.new(); var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path("res://assets/models/horse.glb"), state) != OK: quit(1); return
	await process_frame
	var all := doc.generate_scene(state); root.add_child(all); var player: AnimationPlayer = all.find_children("*", "AnimationPlayer")[0]; bones = all.find_children("*", "Skeleton3D")[0]
	var skin: MeshInstance3D = all.find_children("*", "MeshInstance3D")[0]
	for q in bones.get_bone_count():
		var n := bones.get_bone_name(q)
		if "Toe" in n: hoofs.append(q)
		for k: String in ["Upr", "Lwr", "link", "Foot"]: if k in n: legs.append(q)
	var gaits := {}; var last := ""
	for g: String in GAITS:
		gaits[g] = _gait(player, GAITS[g], g == "stand")
		if last and last != "stand": _in_step(gaits[g], gaits[last])
		if g != "stand": last = g
		print("%s: %.2f s, %.2f m a stride, %.1f m/s, back goes %.3f up and down, hoofs land at %s" % [g, gaits[g].long, gaits[g].stride, gaits[g].stride / gaits[g].long, Array(gaits[g].back).max() - Array(gaits[g].back).min(), _lands(gaits[g])])
	# fewer triangles the further off it is
	var fine := ImporterMesh.from_mesh(skin.mesh); var rest: Array = []
	for q in skin.skin.get_bind_count(): rest.append(bones.get_bone_global_rest(maxi(0, bones.find_bone(skin.skin.get_bind_name(q)) if skin.skin.get_bind_name(q) else skin.skin.get_bind_bone(q))) * skin.skin.get_bind_pose(q))
	fine.generate_lods(25, 60, rest); print("%d triangles, %d coarser ones" % [fine.get_surface_arrays(0)[Mesh.ARRAY_INDEX].size() / 3, fine.get_surface_lod_count(0)])
	var out := Node3D.new(); out.name = "Steed"; out.scale = Vector3.ONE * TALL; var at := bones.global_transform; bones.get_parent().remove_child(bones); bones.owner = null; out.add_child(bones); bones.owner = out; bones.transform = at
	var mesh := fine.get_mesh(); mesh.surface_set_material(0, null); var on := MeshInstance3D.new(); on.name = "Skin"; on.mesh = mesh; on.skin = skin.skin; skin.free(); bones.add_child(on); on.owner = out; on.skeleton = on.get_path_to(bones)
	bones.reset_bone_poses(); out.set_meta("gaits", gaits)
	var pack := PackedScene.new(); pack.pack(out); print("saved ", error_string(ResourceSaver.save(pack, "res://assets/common/horse.scn", ResourceSaver.FLAG_COMPRESS))); out.free(); all.free(); quit()


## One movement, a loop: turns of all bones, where the hips are, how the back goes up and down
func _gait(player: AnimationPlayer, n: String, still: bool) -> Dictionary:
	var long := player.get_animation(n).length; var steps := STEPS * (2 if still else 1); var turns: Array[PackedVector4Array] = []; var hips := PackedVector3Array(); var feet: Array[PackedVector3Array] = []; var hip := bones.find_bone(HIPS); var back := PackedFloat32Array(); var mean := 0.0
	player.play(n)
	for k in steps + 1:
		player.seek(minf(long * k / steps, long - .0001), true); bones.force_update_all_bone_transforms(); var t := PackedVector4Array(); var f := PackedVector3Array()
		for q in bones.get_bone_count(): var r := bones.get_bone_pose_rotation(q); r = -r if r.dot(bones.get_bone_rest(q).basis.get_rotation_quaternion()) < 0.0 else r; t.append(Vector4(r.x, r.y, r.z, r.w))
		for q in hoofs: f.append(bones.get_bone_global_pose(q).origin)
		turns.append(t); back.append(bones.get_bone_global_pose(bones.find_bone(SADDLE)).origin.y * TALL); hips.append(bones.get_bone_pose_position(hip)); feet.append(f)
	# some run ahead, others step on the spot: on the spot they all go, and the ground goes under the hoofs that stand on it
	var gone := hips[steps] - hips[0]; gone.y = 0; var under: Array[float] = []; var low := INF
	for k in steps + 1:
		hips[k] -= gone * k / steps
		for q in hoofs.size(): feet[k][q] -= gone * k / steps; low = minf(low, feet[k][q].y)
	for k in steps: for q in hoofs.size(): if feet[k][q].y < low + DOWN and feet[k + 1][q].y < low + DOWN: under.append((feet[k][q].z - feet[k + 1][q].z) * steps)
	under.sort(); back.resize(steps)
	for k in steps: mean += back[k] / steps
	for k in steps: back[k] -= mean
	turns.resize(steps); hips.resize(steps); feet.resize(steps)
	# and every gait has its hips, and so the saddle, in the same place
	var off := 0.0; for p in hips: off += (p.z - bones.get_bone_rest(hip).origin.z) / steps
	for k in steps: hips[k].z -= off
	return { long = long, stride = 0.0 if still else TALL * (gone.z if gone.z > .5 else under[under.size() / 2] if under else 0.0), turns = turns, hips = hips, back = back, feet = feet }


## Begins a gait where its legs are most like those of the one before
func _in_step(g: Dictionary, to: Dictionary) -> void:
	var best := INF; var by := 0
	for s in STEPS:
		var off := 0.0
		for k in STEPS: for q in legs: var a: Vector4 = g.turns[(k + s) % STEPS][q]; var b: Vector4 = to.turns[k][q]; off += 1.0 - absf(a.dot(b))
		if off < best: best = off; by = s
	for n: String in ["turns", "hips", "back", "feet"]: var a: Variant = g[n]; var b: Variant = a.duplicate(); (func() -> void: for k in STEPS: b[k] = a[(k + by) % STEPS]).call(); g[n] = b
	print("  turned on by %d of %d" % [by, STEPS])


func _lands(g: Dictionary) -> Array:
	var at := []; var low := INF; var n: int = g.feet.size()
	for f: PackedVector3Array in g.feet: for p in f: low = minf(low, p.y)
	for q in hoofs.size(): for k in n: if g.feet[k][q].y < low + DOWN * 2.0 and g.feet[(k + n - 1) % n][q].y >= low + DOWN * 2.0: at.append("%s %.2f" % [bones.get_bone_name(hoofs[q]), float(k) / n])
	g.erase("feet"); return at
