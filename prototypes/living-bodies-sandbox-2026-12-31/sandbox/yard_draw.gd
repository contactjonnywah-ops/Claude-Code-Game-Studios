# PROTOTYPE - NOT FOR PRODUCTION
class_name YardDraw
extends Node3D
## Shows a Yard and the people in it. It only looks; nothing here changes what happens.

const FLOOR := "shader_type spatial; varying vec3 at; void vertex() { at = VERTEX; } void fragment() { vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX))); NORMAL = dot(n, VIEW) < 0. ? -n : n; vec2 g = abs(fract(at.xz - .5) - .5) / max(fwidth(at.xz), vec2(1e-4)); float l = 1. - min(min(g.x, g.y), 1.); ALBEDO = (OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2))) * (1. - .22 * l) * (.96 + .04 * step(.5, fract((floor(at.x) + floor(at.z)) * .5))); ROUGHNESS = COLOR.a; SPECULAR = .5 * (1.2 - COLOR.a); }"
const SHEET := "shader_type spatial; render_mode cull_disabled; varying vec3 at; void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; VERTEX.y += .006 * sin(at.x * 5. + TIME * 2.) + .006 * sin(at.z * 6.3 - TIME * 1.7); } void fragment() { float w = sin(at.x * 7. + TIME * 1.3 + sin(at.z * 5. - TIME)) * sin(at.z * 8. - TIME * 1.1); ALBEDO = mix(vec3(.08, .30, .50), vec3(.45, .70, .85), smoothstep(.75, 1., w) * .5); ALPHA = .50; ROUGHNESS = .08; }"
const FLAME := "shader_type spatial; render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled; varying float seed; void vertex() { seed = INSTANCE_CUSTOM.x * 40.; vec3 up = vec3(0., 1., 0.); vec3 o = MODEL_MATRIX[3].xyz; vec3 side = normalize(cross(up, INV_VIEW_MATRIX[3].xyz - o)); float s = length(MODEL_MATRIX[0].xyz); VERTEX = (inverse(MODEL_MATRIX) * vec4(o + side * VERTEX.x * s + up * (VERTEX.y + .5) * s * 1.7, 1.)).xyz; } void fragment() { vec2 u = UV; float y = 1. - u.y; float x = (u.x - .5) * 2. + sin(y * 6. - TIME * 9. + seed) * .22 * y + sin(y * 11. - TIME * 14. + seed * 2.) * .10 * y; float w = (1. - y) * .75 * smoothstep(0., .18, y + .06); float f = smoothstep(w, w * .25, abs(x)) * (1. - y); ALBEDO = mix(vec3(1., .22, .03), vec3(1., .80, .35), f) * f * 1.6; }"
const TINTS: Array[Color] = [Color(.80, .55, .30), Color(.35, .55, .80), Color(.45, .70, .42), Color(.75, .40, .42), Color(.62, .50, .78), Color(.80, .75, .40), Color(.35, .68, .68), Color(.72, .72, .72)]

var yard: Yard
var names := true

var _moving: Array[Array] = []           # [node, Solid]
var _balls: Array[Array] = []            # [ball, rope, Pendulum]
var _bendy := BendyDraw.new()
var _men := {}                           # YardMan -> { doll, label, ring, sword, flames, shots, all }
var _drops: MultiMeshInstance3D
var _bits: Array[Array] = []             # [where, how fast, seconds left, colour]
var _hearths: MultiMeshInstance3D
var _lights: Array[OmniLight3D] = []
var _luck := RandomNumberGenerator.new()
var _is := {}                            # node -> its transform at the last tick, YardMan -> his hips
var _was := {}
var _is_at := 0.0
var _was_at := 0.0
var _on := 1.0


func _init(yard_: Yard) -> void:
	yard = yard_; add_child(_bendy); _floor(); _things(); _climbs()
	for s in yard.signs: add_child(_words(s[0], s[1], 72, .0045, Color(.12, .12, .14)))
	for q in yard.pools:
		var r: Rect2 = q.rect; var p := PlaneMesh.new(); p.size = r.size; p.subdivide_width = 24; p.subdivide_depth = 24; add_child(_mesh(p, _shaded(SHEET), Vector3(r.get_center().x, q.level, r.get_center().y)))
	var ball := SphereMesh.new(); ball.radius = .018; ball.height = .036; ball.radial_segments = 6; ball.rings = 3; var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; ball.material = m; _drops = _many(ball, 400, true)
	_hearths = flames(90)


static func _shaded(code: String) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = code; return m


static func _plain(c: Color, rough := .9) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; return m


static func _mesh(m: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D: var o := MeshInstance3D.new(); o.mesh = m; o.material_override = mat; o.position = at; return o


static func _box(size: Vector3) -> BoxMesh: var b := BoxMesh.new(); b.size = size; return b


static func _rod(r: float, long: float) -> CylinderMesh: var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = long; c.radial_segments = 12; c.rings = 0; return c


static func _words(what: String, at: Vector3, size: int, pixel: float, c: Color) -> Label3D:
	var t := Label3D.new(); t.text = what; t.position = at; t.font_size = size; t.pixel_size = pixel; t.modulate = c; t.billboard = BaseMaterial3D.BILLBOARD_ENABLED; t.outline_size = 14; t.outline_modulate = Color(1, 1, 1, .8); return t


func _many(m: Mesh, count: int, colours := false) -> MultiMeshInstance3D:
	var a := MultiMesh.new(); a.transform_format = MultiMesh.TRANSFORM_3D; a.use_colors = colours; a.use_custom_data = not colours; a.mesh = m; a.instance_count = count; a.visible_instance_count = 0; var o := MultiMeshInstance3D.new(); o.multimesh = a; o.custom_aabb = AABB(Vector3(-30, -4, -30), Vector3(60, 12, 60)); add_child(o); return o


## Little flames, `count` at most
func flames(count: int) -> MultiMeshInstance3D:
	var q := QuadMesh.new(); q.material = _shaded(FLAME); var o := _many(q, count)
	for k in count: o.multimesh.set_instance_custom_data(k, Color(_luck.randf(), 0, 0))
	return o


## The ground: one square metre at a time, as fine as it has to be
func _floor() -> void:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var n := roundi(1.0 / Yard.CELL); var count := 0
	for bi in int(Yard.HALF_X * 2.0): for bj in int(Yard.HALF_Z * 2.0):
		var i0 := bi * n; var j0 := bj * n; var least := 9.0; var most := -9.0; var kinds := {}
		for j in range(j0, j0 + n + 1): for i in range(i0, i0 + n + 1): var y := yard._h[j * yard._nx + i]; least = minf(least, y); most = maxf(most, y)
		for j: float in [.02, .5, .98]: for i: float in [.02, .5, .98]: kinds[yard.kind(bi + i - Yard.HALF_X, bj + j - Yard.HALF_Z).tint] = true
		var step := n if most - least < .001 and kinds.size() == 1 else 2 if most - least < .001 else 1; var wide := n / step
		for j in range(0, n + 1, step): for i in range(0, n + 1, step):
			var x := (i0 + i) * Yard.CELL - Yard.HALF_X; var z := (j0 + j) * Yard.CELL - Yard.HALF_Z; var k := yard.kind(clampf(x, bi - Yard.HALF_X + .001, bi + .999 - Yard.HALF_X), clampf(z, bj - Yard.HALF_Z + .001, bj + .999 - Yard.HALF_Z)); var c: Color = k.tint
			s.set_color(Color(c.r, c.g, c.b, .12 if k.grip < .3 else .35 if k.grip < .5 else .95)); s.add_vertex(Vector3(x, yard._h[(j0 + j) * yard._nx + i0 + i], z))
		for j in wide: for i in wide:
			var a := count + j * (wide + 1) + i
			for q: int in [0, 1, wide + 1, 1, wide + 2, wide + 1]: s.add_index(a + q)
		count += (wide + 1) * (wide + 1)
	var floor_ := _mesh(s.commit(), _shaded(FLOOR)); floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(floor_)


func _things() -> void:
	var beam := _plain(Color(.45, .34, .22))
	for o in yard.solids:
		var tall := o.top - maxf(o.base, -.15); var c: Color = Yard.KINDS[o.kind].tint; c = Color(.56, .55, .53) if o.name == "tower" else c.lightened(.12)
		var m := _mesh(_rod(o.half.x, tall) if o.round else _box(Vector3(o.half.x * 2, tall, o.half.y * 2)), _plain(c), Vector3(o.at.x, o.top - tall * .5, o.at.y)); add_child(m)
		if o in yard.movers: _moving.append([m, o])
	for p in yard.pendulums:
		var s := SphereMesh.new(); s.radius = p.ball; s.height = p.ball * 2.0; var ball := _mesh(s, _plain(Color(.60, .22, .16))); var rope := _mesh(_rod(.02, p.long), _plain(Color(.70, .62, .45))); add_child(ball); add_child(rope); _balls.append([ball, rope, p]); add_child(_mesh(_box(Vector3(.12, .12, 5.4)), beam, p.pivot))
	var a := yard.pendulums[0].pivot; var b := yard.pendulums[-1].pivot
	for z: float in [-2.7, 2.7]: add_child(_mesh(_box(Vector3(b.x - a.x + .2, .12, .12)), beam, Vector3((a.x + b.x) * .5, a.y, a.z + z)))
	for f in yard.fires: hearth(f.at)


## Logs for a fire
func hearth(at: Vector3) -> void:
	for k in 5: var m := _mesh(_rod(.045, .7), _plain(Color(.22, .15, .10)), at + Vector3.UP * .07); m.rotation = Vector3(PI * .5 - .16, k * TAU / 5.0, 0); add_child(m)


func _climbs() -> void:
	var wood := _plain(Color(.62, .47, .28)); var luck := RandomNumberGenerator.new(); luck.seed = 3
	for c in yard.climbs:
		var foot: Vector3 = c.foot; var a := Vector3.UP.cross(c.out as Vector3); var top: float = c.top
		if c.kind == "ladder":
			for s: float in [-.5, .5]: add_child(_mesh(_rod(.028, top + .5), wood, foot + a * s * float(c.wide) + Vector3.UP * (top + .5) * .5))
			for k in range(1, int(top / ClimbSense.RUNG) + 1): var m := _mesh(_rod(.018, c.wide), wood, foot + Vector3.UP * k * ClimbSense.RUNG); m.basis = Basis(Vector3.UP, a, Vector3.UP.cross(a)); add_child(m)
		for h: Vector3 in c.holds:
			var s := SphereMesh.new(); s.radius = .055; s.height = .10; s.radial_segments = 8; s.rings = 4; add_child(_mesh(s, _plain([Color(.80, .35, .25), Color(.30, .55, .75), Color(.85, .70, .30), Color(.40, .65, .40)][luck.randi() % 4]), h))


## Water, blood or sparks
func spray(at: Vector3, much: float, c: Color, fast := 1.3) -> void:
	for q in int(much * 9.0) + 1: _bits.append([at + Vector3(_luck.randf_range(-.06, .06), .01, _luck.randf_range(-.06, .06)), Vector3(_luck.randf_range(-1, 1), _luck.randf_range(.6, 2.4), _luck.randf_range(-1, 1)) * fast * maxf(much, .5), .8, c])


## Everything as it is now
func show_all(men: Array[YardMan], chosen: Array[YardMan], dt: float) -> void:
	for q in _moving: (q[0] as Node3D).position.x = q[1].at.x
	for q in _balls:
		var p: Yard.Pendulum = q[2]; q[0].position = p.at; var y := (p.pivot - p.at).normalized(); var x := y.cross(Vector3.RIGHT).normalized(); q[1].transform = Transform3D(Basis(x, y, x.cross(y)), (p.pivot + p.at) * .5)
	_bendy.show_things(yard.things + yard.bars); _burning()
	for m: YardMan in _men.keys():
		if m in men: continue
		for n: Node in _men[m].all + _men[m].shots.values(): n.queue_free()
		_men.erase(m)
	for m in men:
		if not _men.has(m): _men[m] = _new_man(m)
		_show_man(m, m in chosen)
	var left: Array[Array] = []
	for q in _bits:
		q[1] += Vector3.DOWN * 9.8 * dt; q[0] += q[1] * dt; q[2] -= dt
		if q[2] > 0.0 and q[0].y > yard.low(q[0].x, q[0].z) - .02: left.append(q)
	_bits = left; var d := _drops.multimesh; d.visible_instance_count = mini(left.size(), 400)
	for k in d.visible_instance_count: d.set_instance_transform(k, Transform3D(Basis(), left[k][0])); d.set_instance_color(k, left[k][3])


## What moves is remembered as it is at `now`, so that between() can show the way there
func keep(now: float, men: Array[YardMan]) -> void:
	_was = _is; _was_at = _is_at; _is = {}; _is_at = now
	for n in _movers(): _is[n] = n.transform
	for m in men: _is[m] = m.hips()


func _movers() -> Array[Node3D]:
	var o: Array[Node3D] = []
	for q in _moving: o.append(q[0])
	for q in _balls: o.append(q[0]); o.append(q[1])
	for m: Dictionary in _men.values():
		o.append_array([m.label, m.ring, m.sword]); o.append_array(m.shots.values()); o.append_array(m.doll._rods); o.append_array(m.doll._bits); o.append_array(m.doll._caps)
	return o


## Everything where it was at that moment, between the last two times it was kept
func between(when: float) -> void:
	_on = clampf((when - _was_at) / maxf(_is_at - _was_at, 1e-4), 0.0, 1.0)
	for n: Variant in _is:
		if n is YardMan or not is_instance_valid(n): continue
		var b: Transform3D = _is[n]; var a: Transform3D = _was.get(n, b)
		# put somewhere else, he did not travel there
		n.transform = b if a.origin.distance_squared_to(b.origin) > 2.0 else Transform3D(Basis(a.basis.x.lerp(b.basis.x, _on), a.basis.y.lerp(b.basis.y, _on), a.basis.z.lerp(b.basis.z, _on)), a.origin.lerp(b.origin, _on))


## His hips as they are shown now
func middle(m: YardMan) -> Vector3:
	var b: Vector3 = _is.get(m, m.hips()); return (_was.get(m, b) as Vector3).lerp(b, _on)


func _burning() -> void:
	var m := _hearths.multimesh; var n := 0
	while _lights.size() < mini(yard.fires.size(), 3): var l := OmniLight3D.new(); l.light_color = Color(1, .6, .28); l.omni_range = 5.0; add_child(l); _lights.append(l)
	for k in yard.fires.size():
		var f := yard.fires[k]; var size: float = f.size
		if k < _lights.size(): _lights[k].position = f.at + Vector3.UP * size; _lights[k].light_energy = 1.6 + .4 * sin(yard.clock * 13.0 + k) + .25 * sin(yard.clock * 29.0)
		for q in 6: m.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * size * (1.5 if q == 0 else 1.0)), f.at + Vector3(cos(q * 2.4), 0, sin(q * 2.4)) * size * (.0 if q == 0 else .32) + Vector3.UP * .05)); n += 1
	m.visible_instance_count = n


func _new_man(m: YardMan) -> Dictionary:
	var o := { doll = LimbsDummy.new(), label = _words("", Vector3.ZERO, 40, .0042, Color(.10, .10, .12)), sword = Node3D.new(), flames = flames(54), shots = {}, all = [] }; o.doll.limbs = m.limbs
	var t := TorusMesh.new(); t.inner_radius = .34; t.outer_radius = .40; o.ring = _mesh(t, _plain(Color(1.0, .75, .2))); (o.ring.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; o.ring.scale.y = .25
	var steel := _plain(Color(.75, .78, .82), .25); steel.metallic = .7; var long := FightSense.LONG; o.sword.add_child(_mesh(_box(Vector3(.030, long, .008)), steel, Vector3(0, long * .5, 0))); o.sword.add_child(_mesh(_rod(.016, .24), _plain(Color(.18, .12, .10)), Vector3(0, -.10, 0))); o.sword.add_child(_mesh(_box(Vector3(.09, .012, .05)), _plain(Color(.3, .26, .18)), Vector3(0, .02, 0)))
	for n: Node in [o.doll, o.label, o.ring, o.sword]: add_child(n)
	# the shirt tells them apart
	var c := TINTS[m.name.unicode_at(0) % TINTS.size()]
	for b: MeshInstance3D in o.doll._bits: if b.get_meta("wound") == 3: b.set_meta("plain", c)
	o.all = [o.doll, o.label, o.ring, o.sword, o.flames]; return o


func _show_man(m: YardMan, chosen: bool) -> void:
	var o: Dictionary = _men[m]; var man := m.man; o.doll.show_man(man); o.ring.visible = chosen and m.climb.doing == ClimbSense.Do.NOTHING; o.ring.position = Vector3(man.at.x, maxf(man.at.y, yard.surface(man.at.x, man.at.z)) + .02, man.at.z) if man.state != LivingMover.State.FALL else m.hips() - Vector3.UP * .1
	o.label.visible = names; o.label.position = man.body.points[LivingBody.HEAD] + Vector3.UP * .36; o.label.text = m.name + "\n" + m.thought() + ("\n" + "|".repeat(ceili(maxf(m.fight.spirit, 0.0) * 12.0)) if m.fight.foe or m.fight.spirit < .99 else "")
	o.sword.visible = m.fight.sword and m.limbs.lost[3] == 0
	if o.sword.visible: var y := (m.fight.blade[1] - m.fight.blade[0]).normalized(); var x := y.cross(man._facing()); x = x.normalized() if x.length() > .05 else man._left(); o.sword.transform = Transform3D(Basis(x.cross(y), y, x).orthonormalized(), m.fight.blade[0])
	var f: MultiMesh = o.flames.multimesh; var n := 0
	for q in 18:
		var much := m.fire.flames.burn[q]
		if much <= 0.0: continue
		for k in 3: var at := m.fire.flames.spot(man, q) + Vector3(sin(q * 3.0 + k * 2.1), 0, cos(q * 2.0 + k * 2.6)) * .05; f.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * (.10 + .28 * much) * (1.0 - .2 * k)), at)); n += 1
	f.visible_instance_count = n
	for s in m.water.splashes: spray(s[0], s[1], Color(.85, .93, 1.0))
	if m.water.wet > .05 and _luck.randf() < m.water.wet * .5: var p := man.body.points[_luck.randi_range(0, 14)]; if p.y > yard.surface(p.x, p.z) + .05: _bits.append([p, Vector3.ZERO, .8, Color(.85, .93, 1.0)])
	_show_shots(m, o.shots)


func _show_shots(m: YardMan, shots: Dictionary) -> void:
	for t: ArrowSense.Thing in shots.keys(): if t not in m.arrows.things: shots[t].queue_free(); shots.erase(t)
	for t in m.arrows.things:
		if not shots.has(t):
			var n := Node3D.new()
			if t.kind == "rock": var s := SphereMesh.new(); s.radius = .055; s.height = .10; s.radial_segments = 7; s.rings = 3; n.add_child(_mesh(s, _plain(Color(.45, .43, .40)), Vector3(0, -.05, 0)))
			else:
				n.add_child(_mesh(_rod(.007, t.long), _plain(Color(.55, .42, .25)), Vector3(0, -t.long * .5, 0))); n.add_child(_mesh(_box(Vector3(.022, .05, .006)), _plain(Color(.5, .5, .52)), Vector3(0, -.02, 0)))
				for k in 3: var v := _mesh(_box(Vector3(.034, .12, .002)), _plain(Color(.85, .82, .75)), Vector3(0, -t.long + .09, 0)); v.rotation.y = k * PI / 3.0; n.add_child(v)
			add_child(n); shots[t] = n
		var y := t.dir.normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < .9 else Vector3.UP).normalized(); (shots[t] as Node3D).transform = Transform3D(Basis(x, y, x.cross(y)), t.tip)
