class_name Horse
extends Node3D
## A horse: one body and four jointed legs, moved by sums and not by recordings. Nobody ever hurts it.

const HIDE := Color(.36, .33, .30)
const DARK := Color(.17, .15, .14)
const CLOTH := Color(.46, .41, .37)
const WEAVE := 7.0          ## which of the relief textures lies on the cloth
const COAT := 10.0          ## and on all else
## hip of each leg, and where in the stride it is
const LEGS := [[Vector3(.15, 1.02, .50), 0.0], [Vector3(-.15, 1.02, .56), .55], [Vector3(.16, 1.02, -.56), 3.3], [Vector3(-.16, 1.02, -.62), 3.9]]
const UPPER := .46

static var _shapes: Array[Mesh] = []

var stride := 0.0          ## where in the gallop it is; a full round is TAU
var bob := 0.0             ## metres the back is lifted just now
var speed := 0.0
var tired := false         ## it has carried the hero far enough, and lets nobody up again

var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _tail: Node3D
var _t := 0.0


func _init() -> void:
	if _shapes.is_empty(): _shapes = [_body(), _leg(true), _leg(false), _hair()]
	var paint := ShaderMaterial.new(); paint.shader = load("res://src/shaders/thing.gdshader"); paint.set_shader_parameter("stuff", load("res://assets/common/tex/stuff.png"))
	_part(self, _shapes[0], paint, Vector3.ZERO)
	for q: Array in LEGS:
		var leg := _part(self, _shapes[1], paint, q[0]); _legs.append(leg); _knees.append(_part(leg, _shapes[2], paint, Vector3(0, -UPPER, 0)))
	_tail = _part(self, _shapes[3], paint, Vector3(0, 1.36, -.80))


## One picture's worth of gallop at `v` metres a second. Gives back how many hoofs struck the ground.
func gallop(dt: float, v: float, lean := 0.0) -> int:
	var was := stride; speed = v; stride += dt * v * .98; var k := minf(1.0, v / 5.0); var hits := 0
	bob = .055 * sin(stride * 2.0 - .6) * k
	position.y = bob; rotation = Vector3(-.07 * sin(stride) * k, 0, lean)
	for i in 4:
		var a: float = stride + LEGS[i][1]; var swing := .78 * sin(a) * k; var lift := maxf(0.0, cos(a)) * k * (1.5 if i < 2 else 1.27)
		_legs[i].rotation.x = -swing; _knees[i].rotation.x = lift
	_tail.rotation.x = .35 + .75 * k + .08 * sin(stride); _tail.rotation.y = .1 * sin(stride * .7)
	for b: float in [.4, 1.3, 2.0]: hits += int(floorf((was - b) / TAU) != floorf((stride - b) / TAU))
	return hits


## Whether somebody can get on: it has run a little, and stands
func waits() -> bool:
	return not tired and _t > .7


## Without its rider it runs from him a little, round what is in its way, and then stands for `lingers` seconds.
## A tired one runs off for good. True once it is gone.
func bolt(dt: float, world: Valley, from: Vector3, eye: Camera3D, lingers: float) -> bool:
	_t += dt
	if not tired and _t > 2.0:
		speed = lerpf(speed, 0.0, 1.0 - exp(-dt * 2.6)); var y := rotation.y; var to := world.slide(position, Vector3(sin(y), 0, cos(y)) * speed * dt, .4); gallop(dt, speed); rotation.y = y; position = to + Vector3(0, bob, 0)
		return _t > lingers and (eye.is_position_behind(position + Vector3.UP) or _t > lingers + 9.0)
	var off := position - from; off.y = 0
	rotation.y = turned(rotation.y, atan2(off.x, off.z), 2.6 * dt, world, position); var way := rotation.y
	speed = lerpf(speed, 9.0, 1.0 - exp(-dt)); var at := world.slide(position, Vector3(sin(way), 0, cos(way)) * speed * dt, .4)
	gallop(dt, speed); rotation.y = way; position = at + Vector3(0, bob, 0)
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


func _part(to: Node3D, shape: Mesh, paint: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = shape; m.material_override = paint; m.position = at; to.add_child(m); return m


# ---------------------------------------------------------------- shapes

static func _begin() -> SurfaceTool:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM); return s


static func _end(s: SurfaceTool) -> Mesh:
	s.generate_normals(); return s.commit()


## A skin over rings. Each: where, half as wide, half as high; the rings stand across the way from one to the next.
static func _skin(s: SurfaceTool, few: Array, c: Color, sides := 18) -> void:
	var rows: Array[PackedVector3Array] = []; var rings := []
	for k in few.size() - 1:
		var a: Array = few[maxi(k - 1, 0)]; var b: Array = few[k]; var d: Array = few[k + 1]; var e: Array = few[mini(k + 2, few.size() - 1)]
		for u: float in [0.0, .33, .67]: rings.append([b[0].cubic_interpolate(d[0], a[0], e[0], u), maxf(.003, cubic_interpolate(b[1], d[1], a[1], e[1], u)), maxf(.003, cubic_interpolate(b[2], d[2], a[2], e[2], u))])
	rings.append(few[-1])
	for k in rings.size():
		var way: Vector3 = (rings[mini(k + 1, rings.size() - 1)][0] - rings[maxi(k - 1, 0)][0]).normalized()
		var x := Vector3.RIGHT; if absf(way.x) > .9: x = Vector3.FORWARD
		var y := way.cross(x).normalized(); x = y.cross(way).normalized(); var row := PackedVector3Array()
		for i in sides: row.append(rings[k][0] + x * cos(i * TAU / sides) * rings[k][1] + y * sin(i * TAU / sides) * rings[k][2])
		rows.append(row)
	for k in rows.size() - 1:
		for i in sides:
			var j := (i + 1) % sides
			_square(s, rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i], c)


static func _square(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	for p: Vector3 in [a, b, c, a, c, d]: s.set_color(paint); s.set_custom(0, Color((WEAVE if paint == CLOTH else COAT) / 255.0, 0, 0)); s.set_uv(Vector2(p.z + p.x * .6, p.y) * 5.0); s.add_vertex(p)


static func _body() -> Mesh:
	var s := _begin()
	_skin(s, [[Vector3(0, 1.26, -.88), .02, .02], [Vector3(0, 1.24, -.82), .18, .20], [Vector3(0, 1.20, -.62), .29, .33], [Vector3(0, 1.17, -.32), .28, .30], [Vector3(0, 1.14, 0), .29, .31], [Vector3(0, 1.15, .28), .28, .33], [Vector3(0, 1.18, .52), .23, .32], [Vector3(0, 1.22, .70), .14, .20], [Vector3(0, 1.24, .76), .02, .02]], HIDE, 24)
	_skin(s, [[Vector3(0, 1.22, .44), .15, .26], [Vector3(0, 1.48, .68), .12, .21], [Vector3(0, 1.72, .88), .09, .155], [Vector3(0, 1.88, .99), .075, .11], [Vector3(0, 1.94, 1.03), .01, .01]], HIDE)
	_skin(s, [[Vector3(0, 1.92, .93), .01, .01], [Vector3(0, 1.88, .98), .075, .09], [Vector3(0, 1.80, 1.08), .092, .125], [Vector3(0, 1.69, 1.22), .075, .095], [Vector3(0, 1.58, 1.35), .058, .068], [Vector3(0, 1.51, 1.43), .056, .060], [Vector3(0, 1.48, 1.465), .01, .01]], HIDE)
	for e: float in [-1.0, 1.0]:
		_skin(s, [[Vector3(e * .06, 1.90, .97), .035, .02], [Vector3(e * .075, 1.99, .97), .03, .015], [Vector3(e * .08, 2.06, .985), .004, .004]], DARK, 6)
		_skin(s, [[Vector3(e * .07, 1.58, 1.36), .008, .008], [Vector3(e * .15, 1.50, .85), .008, .008], [Vector3(e * .10, 1.58, .22), .008, .008]], DARK, 4)
	# the cloth under the saddle lies round the back
	for i in 16:
		for k in 4:
			var p := func(i_: int, k_: int) -> Vector3: var a := lerpf(-1.75, 1.75, i_ / 16.0); return Vector3(sin(a) * .315, 1.15 + cos(a) * .345, lerpf(-.36, .26, k_ / 4.0))
			_square(s, p.call(i, k), p.call(i, k + 1), p.call(i + 1, k + 1), p.call(i + 1, k), CLOTH)
	for k in 15:
		var u := k / 14.0; var a := Vector3(0, lerpf(1.98, 1.50, u), lerpf(.96, .50, u)); _skin(s, [[a, .02, .035], [a + Vector3(.06, -.03, -.05), .018, .035], [a + Vector3(.115, -.16 - .04 * (k % 3), -.06), .004, .012]], DARK, 6)
	_skin(s, [[Vector3(0, 1.50, .24), .15, .02], [Vector3(0, 1.56, .20), .17, .06], [Vector3(0, 1.52, 0), .18, .045], [Vector3(0, 1.55, -.24), .18, .06], [Vector3(0, 1.53, -.30), .15, .02]], DARK)
	return _end(s)


static func _leg(upper: bool) -> Mesh:
	var s := _begin()
	if upper: _skin(s, [[Vector3(0, .16, 0), .02, .02], [Vector3(0, .10, 0), .10, .15], [Vector3(0, -.10, 0), .085, .115], [Vector3(0, -.32, 0), .055, .065], [Vector3(0, -.48, 0), .050, .055]], HIDE, 8)
	else: _skin(s, [[Vector3(0, .04, 0), .046, .050], [Vector3(0, -.06, 0), .042, .046], [Vector3(0, -.26, 0), .032, .036], [Vector3(0, -.40, 0), .044, .048], [Vector3(0, -.47, .02), .042, .046], [Vector3(0, -.48, .02), .055, .065], [Vector3(0, -.55, .04), .065, .080], [Vector3(0, -.555, .04), .002, .002]], DARK, 8)
	return _end(s)


static func _hair() -> Mesh:
	var s := _begin()
	_skin(s, [[Vector3(0, .02, .04), .03, .03], [Vector3(0, -.10, -.05), .06, .06], [Vector3(0, -.38, -.10), .075, .07], [Vector3(0, -.66, -.09), .045, .04], [Vector3(0, -.80, -.06), .004, .004]], DARK, 7)
	return _end(s)
