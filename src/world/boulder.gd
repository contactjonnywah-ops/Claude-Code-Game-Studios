class_name Boulder
extends MeshInstance3D
## A rock that the men at the top send down on him while he climbs. It rolls the way he came up.
## A leap to the side, or letting go, saves him. Numbers: `boulder` in assets/data/fight.json.

var gone := false

var _way: PackedVector2Array
var _u := 0.0              # how far along that way
var _v := 2.5
var _at := Vector2.ZERO
var _d := Vector2.DOWN
var _y := 0.0              # above the ground, when it jumps
var _up := 0.0
var _r := .45
var _t := 0.0
var _did := false

static var _shape: Mesh
static var _paint: ShaderMaterial


## The way down to `from`, begun at the top. `side`: metres beside him where it passes. Too short: no rock comes
static func way(world: Valley, from: Vector3, side: float) -> PackedVector2Array:
	var o := PackedVector2Array(); var p := Vector2(from.x, from.z); var g := world.slope(p.x, p.y).normalized(); p += Vector2(g.y, -g.x) * side; o.append(p); var over := 0
	for k in 60:
		var s := world.slope(p.x, p.y); p += s.normalized() * .55 / sqrt(1.0 + s.length_squared())
		if world.kind(p.x, p.y) >= Valley.Kind.WATER: break
		o.insert(0, p)
		if world.kind(p.x, p.y) != Valley.Kind.ROCK: over += 1
		if over > 2: break
	return o


func _init(along: PackedVector2Array) -> void:
	_way = along; _at = along[0]; _r = randf_range(.40, .56)
	if _shape == null: _shape = _stone(); _paint = ShaderMaterial.new(); _paint.shader = load("res://src/shaders/thing.gdshader"); _paint.set_shader_parameter("stuff", load("res://assets/common/tex/stuff.png"))
	mesh = _shape; material_override = _paint; scale = Vector3.ONE * _r


func tick(dt: float, hero: Hero, world: Valley, fx: Effects, R: Dictionary) -> void:
	_t += dt; var was := _at; var s := world.slope(_at.x, _at.y); var steep := sqrt(1.0 + s.length_squared()); _v = minf(R.fastest, _v + dt * (9.0 if s.length() > .3 else -14.0)); var go := _v * dt / steep
	if _u < _way.size() - 1.01:
		var k := int(_u); _u = minf(_way.size() - 1.0, _u + go / maxf(.05, _way[k].distance_to(_way[k + 1]))); var j := mini(_way.size() - 2, int(_u)); _at = _way[j].lerp(_way[j + 1], _u - j)
	else: _at -= s.normalized() * go
	if _at.distance_to(was) > .0001: _d = (_at - was).normalized()
	_up -= 14.0 * dt; _y += _up * dt
	var ground := world.height(_at.x, _at.y)
	if _y <= 0.0:
		_y = 0.0
		if _v > 4.0: _up = randf_range(1.2, 3.0); fx.sound("thud", -14.0, .7); fx.chips(Vector3(_at.x, ground + .1, _at.y), Vector3(_d.x, .8, _d.y) * 1.6, 5, .05)
	position = Vector3(_at.x, ground + _y + _r * .8, _at.y); basis = (Basis(Vector3(_d.y, 0, -_d.x), _v * dt / _r) * basis.orthonormalized()).scaled(Vector3.ONE * _r)
	if not _did and hero.state != "dead" and position.distance_to(hero.position + Vector3(0, .5 if hero.state == "climb" else .9, 0)) < .62 + _r * .6:
		_did = true; fx.sound("heavy", -2.0, .7); hero.hurt(R.damage, Vector3(_d.x, 0, _d.y))
	if _t > 7.0 or _v < 1.5 or world.kind(_at.x, _at.y) >= Valley.Kind.WATER:
		gone = true; fx.sound("thud", -4.0, .6); fx.chips(position, Vector3(_d.x, 1.0, _d.y) * 3.0, 18, .09)


static func _stone() -> Mesh:
	var a := SphereMesh.new(); a.radius = 1.0; a.height = 2.0; a.radial_segments = 12; a.rings = 7; var arrays := a.get_mesh_arrays(); var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]; var rough := FastNoiseLite.new(); rough.seed = 3; rough.frequency = .9
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var v := p[i] * (1.0 + .45 * rough.get_noise_3dv(p[i])); s.set_color(Color(.42, .41, .39)); s.set_custom(0, Color(0, 0, 0)); s.set_uv(Vector2(v.x + v.z, v.y)); s.add_vertex(v)
	s.generate_normals(); return s.commit()
