class_name WaterRoom
extends TrainingRoom
## The training room with water: a puddle, a brook, a pool with every depth, a stream, a ford and a ledge. Open
## water_room.tscn and press F6. Keys as in the training room, and D: he dives, or comes up again.

const SHEET := "shader_type spatial; render_mode cull_disabled, specular_schlick_ggx; varying vec3 at; void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; VERTEX.y += .006 * sin(at.x * 5. + TIME * 2.) + .006 * sin(at.z * 6.3 - TIME * 1.7); } void fragment() { vec2 g = abs(fract(at.xz * 2. - .5) - .5) / fwidth(at.xz * 2.); float l = 1. - min(min(g.x, g.y), 1.); ALBEDO = mix(vec3(.10, .34, .62), vec3(.55, .78, .95), l * .35); ALPHA = .42 + l * .12; ROUGHNESS = .15; }"

var _drops: MultiMeshInstance3D
var _bits_: Array[Array] = []            # of water in the air: [where, how fast, seconds left]
var _luck := RandomNumberGenerator.new()


func start() -> void:
	plan.course = WaterCourse.new(only, course_seed); plan.body = TrainingTrial.built.callv(BUILDS[build]); trial = WaterTrial.new(plan, LivingMover.known()); _bits_.clear(); _build(); look(1.0)


func _build() -> void:
	if _hall: _hall.queue_free()
	_hall = Node3D.new(); add_child(_hall); var c: WaterCourse = plan.course; var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in c._nz: for i in c._nx: s.set_color(Color(0, 0, 0)); s.add_vertex(Vector3(i * c.CELL - c.HALF, c._h[j * c._nx + i], j * c.CELL - 2.0))
	for j in c._nz - 1: for i in c._nx - 1: var n := j * c._nx + i; for q: int in [0, 1, c._nx, 1, c._nx + 1, c._nx]: s.add_index(n + q)
	s.generate_normals(); var m := MeshInstance3D.new(); m.mesh = s.commit(); var mat := ShaderMaterial.new(); mat.shader = Shader.new(); mat.shader.code = GRID; m.material_override = mat; _hall.add_child(m)
	for q in c.levels:
		if q.level <= c.NONE: continue
		var o := MeshInstance3D.new(); var y := PlaneMesh.new(); y.size = Vector2(c.HALF * 2, q.to - q.from); y.subdivide_width = 20; y.subdivide_depth = 20; var blue := ShaderMaterial.new(); blue.shader = Shader.new(); blue.shader.code = SHEET; o.mesh = y; o.material_override = blue; o.position = Vector3(0, q.level, (q.from + q.to) * .5); _hall.add_child(o)
	for q in c.stations: var t := Label3D.new(); t.text = q.name; t.font_size = 96; t.pixel_size = .004; t.position = Vector3(-c.HALF - .2, 1.6, (q.from + q.to) * .5); t.rotation_degrees.y = 90; t.modulate = Color(.15, .15, .17); _hall.add_child(t)
	_drops = MultiMeshInstance3D.new(); var ball := SphereMesh.new(); ball.radius = .018; ball.height = .036; ball.radial_segments = 6; ball.rings = 3; var white := StandardMaterial3D.new(); white.albedo_color = Color(.85, .93, 1.0); ball.material = white
	var many := MultiMesh.new(); many.transform_format = MultiMesh.TRANSFORM_3D; many.mesh = ball; many.instance_count = 300; many.visible_instance_count = 0; _drops.multimesh = many; _hall.add_child(_drops)


func tick() -> void:
	super(); var dt := 1.0 / 60; var w: WaterSense = (trial as WaterTrial).water; var p := trial.man.body.points
	for s in w.splashes: for q in int(s[1] * 7.0) + 1: _bits_.append([s[0] + Vector3(_luck.randf_range(-.08, .08), .01, _luck.randf_range(-.08, .08)), Vector3(_luck.randf_range(-1, 1), _luck.randf_range(1.0, 2.6), _luck.randf_range(-1, 1)) * s[1] * 1.3, .8])
	# it runs off him
	if w.wet > .05 and _luck.randf() < w.wet * .7: var k := _luck.randi_range(0, 14); if p[k].y > float(w.surface.call(p[k].x, p[k].z)) + .05: _bits_.append([p[k], Vector3.ZERO, .8])
	var left: Array[Array] = []
	for q in _bits_: q[1] += Vector3.DOWN * 9.8 * dt; q[0] += q[1] * dt; q[2] -= dt; if q[2] > 0.0 and q[0].y > maxf(trial.course.ground(q[0].x, q[0].z), w.surface.call(q[0].x, q[0].z)): left.append(q)
	_bits_ = left; var m := _drops.multimesh; m.visible_instance_count = mini(left.size(), 300)
	for q in m.visible_instance_count: m.set_instance_transform(q, Transform3D(Basis(), left[q][0]))


func _process(dt: float) -> void:
	super(dt)
	if by_hand: _say.text += "   " + (trial as WaterTrial).water.doing(trial.man)


func _unhandled_key_input(e: InputEvent) -> void:
	super(e)
	if by_hand and e.is_pressed() and not e.is_echo() and (e as InputEventKey).keycode == KEY_D: var w: WaterSense = (trial as WaterTrial).water; w.under = 0.0 if w.under > 0.0 else 1.0
