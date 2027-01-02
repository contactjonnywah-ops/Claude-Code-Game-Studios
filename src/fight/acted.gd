class_name Acted
extends RefCounted
## Movements that are told in a few lines and worked out picture by picture, for whatever body does them: taking a man from behind,
## pulling a sword out of the wood. The lines stand in assets/data/acts.json. Each has a time first and is gone through without
## a halt; a place is seen from the man himself, x to his left, z ahead of him, or is named after something that is there (an anchor).
##   trunk: hips to the left, up and ahead, lean, tip, twist, nod     left, right: where the wrists are     blade: which way it points
##   elbows: which way the left and the right one point, when that matters
##   feet: the left and the right foot (x, z each), how far the heels are up, and how far they are lifted over the ground

const P := LivingBody.Part
const L := preload("res://addons/living_bodies/living_body.gd")
const FILE := "res://assets/data/acts.json"
const ANKLE := .11

static var _book := {}

var t := 0.0                  ## seconds into it
var anchors := {}             ## name: a place in the world
var flex: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]

var _tells: Dictionary
var _rest: Array[Transform3D] # a pose of his, seen from himself: how he is built and how what he carries sits on him
var _on: Dictionary
var _blade: Vector3           # as his sword hand sees it
var _size: float
var _ground: Callable
var _start: Array[Transform3D] # where all of him was when it began
var _ease: float


## `tells`: the lines of it. `rest`, `on`: a pose with the sword in his hand, and which part each carried thing hangs on. `blade`: from
## hilt to point as his hand sees it. `start`: his parts in the world now, out of which he comes within `ease` seconds; empty: he begins as told
func _init(tells: Dictionary, rest: Array[Transform3D], on: Dictionary, blade: Vector3, size: float, ground: Callable, start: Array[Transform3D], ease := .24) -> void:
	_tells = tells; _rest = rest; _on = on; _blade = blade; _size = size; _ground = ground; _start = start; _ease = ease


## All that is told in assets/data/acts.json
static func book() -> Dictionary:
	if _book.is_empty(): _book = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _book


## The values of some lines at `t`. Through each line he goes as fast as the lines round it say, and where it turns back he is still
static func at(rows: Array, t: float) -> PackedFloat32Array:
	var n := rows.size(); var k := 0; var o := PackedFloat32Array()
	while k < n - 2 and rows[k + 1][0] <= t: k += 1
	if n == 1: o.append_array(rows[0].slice(1)); return o
	var a: Array = rows[k]; var b: Array = rows[k + 1]; var h: float = b[0] - a[0]; var u := clampf((t - a[0]) / h, 0.0, 1.0)
	for c in range(1, a.size()):
		var d: float = (b[c] - a[c]) / h; var before: float = (a[c] - rows[k - 1][c]) / (a[0] - rows[k - 1][0]) if k > 0 else 0.0; var after: float = (rows[k + 2][c] - b[c]) / (rows[k + 2][0] - b[0]) if k < n - 2 else 0.0
		o.append(Gait._curve(a[c], b[c], _slope(before, d) * h, _slope(d, after) * h, u))
	return o


static func _slope(a: float, b: float) -> float:
	return 0.0 if a * b <= 0.0 else 2.0 * a * b / (a + b)


# Where a wrist is by these lines, seen from himself. A line is a place, or the name of an anchor and how far from it
func _hand(rows: Array, home: Transform3D) -> Vector3:
	var plain := []
	for r: Array in rows:
		if r[1] is String: var p: Vector3 = home.affine_inverse() * (anchors[r[1]] as Vector3) + Vector3(r[2], r[3], r[4]); plain.append([r[0], p.x, p.y, p.z])
		else: plain.append([r[0], r[1] * _size, r[2] * _size, r[3] * _size])
	var v := at(plain, t); return Vector3(v[0], v[1], v[2])


## All his parts in the world at this moment, when he stands at `where` and faces `yaw`. `shake`: metres his hands and trunk tremble
func parts(where: Vector3, yaw: float, shake := 0.0) -> Array[Transform3D]:
	var home := Transform3D(Basis(Vector3.UP, yaw), where); var o := _pose(home, shake, Vector3.ZERO)
	# a hand on a hilt: the wood itself is to be at that place, and not his wrist
	if anchors.has("hilt") and _tells.get("holds", INF) >= t: o = _pose(home, shake, home.basis.inverse() * ((anchors.hilt as Vector3) - o[int(_tells.wood)].origin))
	var k := smoothstep(0.0, _ease, t) if _start else 1.0
	if k < 1.0: for q in o.size(): o[q] = Figure._between(_start[q], o[q], k) if q < P.CLOTH else Figure._mixed(_start[q], o[q], k)
	return o


func _pose(home: Transform3D, shake: float, moved: Vector3) -> Array[Transform3D]:
	var r := at(_tells.trunk, t); var f := at(_tells.feet, t); var s := shake * Vector3(sin(t * 61.0), sin(t * 47.0 + 1.0), sin(t * 53.0 + 2.0)); var hips := Vector3(r[0], r[1], r[2]) * _size + s * .4; var bone := Gait.BONE * _size
	var seat := Basis(Vector3.UP, r[5] * .4) * Basis(Vector3.RIGHT, r[3] * .45) * Basis(Vector3.BACK, r[4] * .6); var ribs := Basis(Vector3.UP, r[5]) * Basis(Vector3.RIGHT, r[3]) * Basis(Vector3.BACK, r[4])
	var hang := Gait._stiff(_rest[P.PELVIS]).affine_inverse(); var cage := Gait._stiff(_rest[P.CHEST]).affine_inverse(); var ankles: Array[Vector3] = []
	# with his heels up he stands on his toes, and those stay where they are
	var up := L.TOE - Basis(Vector3.RIGHT, f[4] * 1.25) * L.TOE
	for e in 2:
		var w := home * (Vector3(f[e * 2], 0, f[e * 2 + 1]) * _size); ankles.append(Vector3(f[e * 2] * _size, _ground.call(w.x, w.z) - home.origin.y + (ANKLE + up.y) * _size + f[5 + e], (f[e * 2 + 1] + up.z) * _size))
	# nobody's leg grows: where the ground falls away he goes down with it
	for k in 3:
		for e in 2: var d := ankles[e] - (hips + seat * (hang * _rest[P.THIGH_L + e].origin)); var far := d.length() - bone * 1.985; if far > 0.0: hips += d.normalized() * far
	var p := PackedVector3Array(); p.resize(L.COUNT); var head := hips + ribs * (cage * _rest[P.HEAD].origin); p[L.HEAD] = head; var toes: Array[Basis] = []
	for e in 2:
		var out := 1.0 - 2.0 * e; var hip := hips + seat * (hang * _rest[P.THIGH_L + e].origin); var sho := hips + ribs * (cage * _rest[P.ARM_L + e].origin); var hand := _hand(_tells.left if e == 0 else _tells.right, home) + s
		if e == 1: hand += moved
		elif _tells.get("both", false) and t <= float(_tells.get("holds", INF)): hand += moved
		# a shoulder goes along when an arm is stretched as far as it goes
		var arm := hand - sho; var over := arm.length() - Gait.ARM * 1.96 * _size; if over > 0.0: sho += arm.normalized() * minf(over, .09 * _size)
		p[L.HIP_L + e] = hip; p[L.ANK_L + e] = hip + (ankles[e] - hip).limit_length(bone * 1.992); p[L.KNE_L + e] = Gait._bend(hip, p[L.ANK_L + e], bone, Vector3(out * .22, -.9 * f[4], 1.0))
		toes.append(Basis(Vector3.UP, out * .18) * Basis(Vector3.RIGHT, f[4] * 1.25)); p[L.TOE_L + e] = p[L.ANK_L + e] + toes[e] * L.TOE
		p[L.SHO_L + e] = sho; p[L.HAN_L + e] = sho + (hand - sho).limit_length(Gait.ARM * 1.985 * _size); p[L.ELB_L + e] = Gait._bend(sho, p[L.HAN_L + e], Gait.ARM * _size, Vector3(out * .65, -.75, -.25) if not _tells.has("elbows") else Vector3(_tells.elbows[e][0], _tells.elbows[e][1], _tells.elbows[e][2]))
	p[L.TIP] = p[L.HAN_R]; var plain := L.limbs(p, flex); var o: Array[Transform3D] = []; o.resize(P.CLOTH + 1)
	o[P.PELVIS] = Transform3D(seat, hips); o[P.CHEST] = Transform3D(ribs, hips); o[P.HEAD] = Transform3D(ribs * Basis(Vector3.RIGHT, r[6]), head)
	for q: Array in Gait.HANGS: for e in 2: o[q[0] + e] = Transform3D(plain[q[0] + e], p[q[1] + e])
	var b := at(_tells.blade, t) if _tells.has("blade") else PackedFloat32Array()
	if b and _blade.length_squared() > .0001: var to := (Vector3(b[0], b[1], b[2]) if not anchors.has("way") or t > float(_tells.holds) else home.basis.inverse() * (anchors.way as Vector3)).normalized(); o[P.HAND_R].basis = Basis(Quaternion((o[P.HAND_R].basis * _blade).normalized(), to)) * o[P.HAND_R].basis
	o[P.CLOTH] = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO); o = Gait._sized(o, _rest)
	for q in o.size(): if q != P.CLOTH: o[q] = home * o[q]
	for q in range(P.CLOTH + 1, _rest.size()): o.append(o[_on[q]] * _rest[_on[q]].affine_inverse() * _rest[q])
	return o
