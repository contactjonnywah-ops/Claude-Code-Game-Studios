class_name Horse
extends Node3D
## A horse of straw with a saddle on it. It stands, walks, trots and gallops as the model's own movements do, at the pace
## it really goes, so that no hoof slides: assets/common/horse.scn, made by tools/paper-crane-export/steed.gd. Nobody ever hurts it.

const STEED := preload("res://assets/common/horse.scn")
const PAINT := preload("res://src/shaders/steed.gdshader")
const TROTS := [2.4, 4.4]       ## metres a second: below the first it walks, above the second it trots
const GALLOPS := [7.6, 9.2]     ## and the same from trot to gallop
const BEATS := [[0.0, .5], [.43, .59, .75]]  ## where in the stride hoofs come down: trotting, galloping
const SADDLE := .21         ## metres the model stands further ahead, so that the saddle is under the rider
const LEANS := .6               ## of what the rider leans into a turn

static var _paint: ShaderMaterial

var stride := 0.0          ## where in the stride it is; a full round is 1
var bob := 0.0             ## metres the back is lifted just now
var speed := 0.0
var tired := false         ## it has carried the hero far enough, and lets nobody up again

var _gaits: Dictionary
var _bones: Skeleton3D
var _hip := 0
var _t := 0.0
var _idle := randf()


func _init() -> void:
	if _paint == null:
		_paint = ShaderMaterial.new(); _paint.shader = PAINT
		for k: String in ["color", "normal", "rough"]: _paint.set_shader_parameter("skin_" + k, load("res://assets/common/tex/horse_%s.png" % k))
	var steed := STEED.instantiate(); steed.position.z = SADDLE; add_child(steed); _gaits = steed.get_meta("gaits"); _bones = steed.get_node("Skeleton3D"); _hip = _bones.find_bone("hips"); (_bones.get_node("Skin") as MeshInstance3D).material_override = _paint
	gallop(0.0, 0.0)


## One picture's worth of its way at `v` metres a second. Gives back how many hoofs struck the ground.
func gallop(dt: float, v: float, lean := 0.0) -> int:
	speed = v; var trot := smoothstep(TROTS[0], TROTS[1], v); var run := smoothstep(GALLOPS[0], GALLOPS[1], v); var goes := smoothstep(.1, 1.2, v)
	var was := stride; _idle = fposmod(_idle + dt / _gaits.stand.long, 1.0)
	stride += v * dt / lerpf(lerpf(_gaits.walk.stride, _gaits.canter.stride, trot), _gaits.gallop.stride, run)
	var mix := { "stand": 1.0 - goes, "walk": goes * (1.0 - trot), "canter": goes * trot * (1.0 - run), "gallop": goes * run }; var turns := PackedVector4Array(); turns.resize(_bones.get_bone_count()); var hips := Vector3.ZERO; bob = 0.0
	for g: String in mix:
		var much: float = mix[g]; if much < .001: continue
		var G: Dictionary = _gaits[g]; var n: int = G.turns.size(); var at := (_idle if g == "stand" else fposmod(stride, 1.0)) * n; var a := int(at) % n; var b := (a + 1) % n; var u := at - floorf(at)
		var ta: PackedVector4Array = G.turns[a]; var tb: PackedVector4Array = G.turns[b]
		for q in turns.size(): turns[q] += ta[q].lerp(tb[q], u) * much
		hips += (G.hips[a] as Vector3).lerp(G.hips[b], u) * much
		if g != "stand": bob += lerpf(G.back[a], G.back[b], u) * much
	for q in turns.size(): var r := turns[q].normalized(); _bones.set_bone_pose_rotation(q, Quaternion(r.x, r.y, r.z, r.w))
	_bones.set_bone_pose_position(_hip, hips); position.y = 0.0; rotation = Vector3(0, 0, lean * LEANS)
	var hits := 0
	for b: float in BEATS[int(run > .5)]: hits += int(floorf(was - b) != floorf(stride - b))
	return hits


## Whether somebody can get on: it has run a little, and stands
func waits() -> bool:
	return not tired and _t > .7


## Without its rider it runs from him a little, round what is in its way, and then stands for `lingers` seconds.
## A tired one runs off for good. True once it is gone.
func bolt(dt: float, world: Valley, from: Vector3, eye: Camera3D, lingers: float) -> bool:
	_t += dt
	if not tired and _t > 2.0:
		speed = lerpf(speed, 0.0, 1.0 - exp(-dt * 2.6)); var y := rotation.y; var to := world.slide(position, Vector3(sin(y), 0, cos(y)) * speed * dt, .4); gallop(dt, speed); rotation.y = y; position = to
		return _t > lingers and (eye.is_position_behind(position + Vector3.UP) or _t > lingers + 9.0)
	var off := position - from; off.y = 0
	rotation.y = turned(rotation.y, atan2(off.x, off.z), 2.6 * dt, world, position); var way := rotation.y
	speed = lerpf(speed, 9.0, 1.0 - exp(-dt)); var at := world.slide(position, Vector3(sin(way), 0, cos(way)) * speed * dt, .4)
	gallop(dt, speed); rotation.y = way; position = at
	return off.length() > 45.0 or _t > 6.0 and eye.is_position_behind(position + Vector3.UP) or _t > 14.0


## The way to turn to from `yaw` when it wants to `want`: where there is room, and no faster than `most`
static func turned(yaw: float, want: float, most: float, world: Valley, at: Vector3) -> float:
	var best := -INF; var way := want
	for a: float in [0.0, .35, -.35, .8, -.8, 1.4, -1.4, 2.2, -2.2]:
		var y := yaw + clampf(wrapf(want - yaw, -PI, PI), -.5, .5) + a; var room := 1.6
		for k: float in [1.7, 3.3, 5.0]: room = minf(room, world.wall(at.x + sin(y) * k, at.z + cos(y) * k))
		if room - absf(a) * .42 > best: best = room - absf(a) * .42; way = y
	# with room ahead it goes where it wants, else where it can
	if absf(wrapf(way - want, -PI, PI)) < .6: way = want
	return yaw + clampf(wrapf(way - yaw, -PI, PI), -most, most)

