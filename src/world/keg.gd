class_name Keg
extends Node3D
## A keg of powder. The boot sends it rolling, lit; a blade, an arrow or another keg lights it where it stands.
## Numbers: `keg` in assets/data/fight.json.

var fuse := -1.0           ## seconds until it goes off; below zero it is not lit

var _v := Vector3.ZERO
var _tip := 0.0            # 1: it lies on its side
var _roll := 0.0
var _drum := Node3D.new()

static var _paints: Array[StandardMaterial3D] = []


func _init() -> void:
	if _paints.is_empty():
		for c: Color in [Color(.30, .25, .20), Color(.05, .05, .05), Color(.72, .69, .6), Color(.03, .02, .02)]: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = .85; _paints.append(m)
	add_child(_drum)
	for q: Array in [[.24, .30, 0.0, 0], [.20, .16, .23, 0], [.20, .16, -.23, 0], [.25, .05, .18, 1], [.25, .05, -.18, 1]]: _ring(q[0], q[1], q[2], q[3])
	# a paper with a flame on it, on both sides: whoever sees it knows
	for e: float in [-1.0, 1.0]:
		_piece(BoxMesh.new(), Vector3(.17, .19, .02), Vector3(0, 0, .235 * e), 2)
		var ball := SphereMesh.new(); ball.radius = .5; ball.height = 1.0; _piece(ball, Vector3(.10, .10, .025), Vector3(0, -.03, .245 * e), 3)
		var tip := CylinderMesh.new(); tip.top_radius = 0.0; tip.bottom_radius = .5; tip.height = 1.0; _piece(tip, Vector3(.085, .10, .025), Vector3(0, .04, .245 * e), 3)
	_piece(CylinderMesh.new(), Vector3(.03, .06, .03), Vector3(0, .35, 0), 2)


func _ring(r: float, h: float, y: float, paint: int) -> void:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = 14; c.rings = 1; _piece(c, Vector3.ONE, Vector3(0, y, 0), paint)


func _piece(shape: Mesh, size: Vector3, at: Vector3, paint: int) -> void:
	var m := MeshInstance3D.new(); m.mesh = shape; m.scale = size; m.position = at; m.material_override = _paints[paint]; _drum.add_child(m)


## Lit: it goes off in that many seconds, or sooner when it was lit already
func light(seconds: float, fx: Effects) -> void:
	if fuse >= 0.0: fuse = minf(fuse, seconds); return
	fuse = seconds; fx.sound("spray", -10.0, 1.6); fx.sound("ka", -8.0)


## The boot
func kick(way: Vector3, R: Dictionary, fx: Effects) -> void:
	_v = way * R.roll; rotation.y = atan2(way.x, way.z); light(R.rolled, fx); fx.sound("thud", -2.0, 1.2); fx.sound("block", -8.0, .5)


## One picture. True when it goes off
func tick(dt: float, men: Array[Ronin], world: Valley, fx: Effects) -> bool:
	var v := _v.length()
	if v > .2:
		var to := position + _v * dt; _roll += v * dt / .25; _tip = minf(1.0, _tip + dt * 9.0)
		var met := men.any(func(f: Ronin) -> bool: return f.alive() and not f.hidden and Vector2(f.position.x - to.x, f.position.z - to.z).length() < .75)
		if met: fuse = minf(fuse, .02)
		elif world.wall(to.x, to.z) < .3: _v *= -.25; fuse = minf(fuse, .12)
		else: position = Vector3(to.x, world.height(to.x, to.z), to.z)
	_drum.position.y = lerpf(.32, .24, _tip); _drum.basis = Basis(Vector3.RIGHT, _roll) * Basis(Vector3.BACK, _tip * PI / 2)
	if fuse < 0.0: return false
	fx.sparks(global_position + Vector3(0, .5 if _tip > .5 else .72, 0), Vector3.UP, 1)
	fuse -= dt
	return fuse <= 0.0
