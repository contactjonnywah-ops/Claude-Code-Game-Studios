class_name TrainingRoom
extends Node3D
## The training room: a plain hall with ramps, stairs, rubble, hurdles, a ditch, pillars, a ledge, ice, waves and
## bars nobody sees coming (red). Open room.tscn and press F6.
## 1 to 6: a wound comes and goes. U, S, C: upright, sitting, crawling. W: faster, Q: slower. Space: jump. P: push.
## T: trips him. K: he falls. N: another course. R: from the start. B: another build. M: the doll or one of `figures`. F: slow motion.

const GRID := "shader_type spatial; varying vec3 at; void vertex() { at = VERTEX; } void fragment() { vec2 g = abs(fract(at.xz - .5) - .5) / fwidth(at.xz); vec2 h = abs(fract(at.xz * 4. - .5) - .5) / fwidth(at.xz * 4.); vec3 c = mix(vec3(.42), vec3(.36), 1. - min(min(h.x, h.y), 1.)); c = mix(c, vec3(.18), 1. - min(min(g.x, g.y), 1.)); ALBEDO = mix(c, vec3(.45, .62, .78), COLOR.g); ALBEDO = mix(ALBEDO, vec3(.7, .12, .1), COLOR.r); ROUGHNESS = mix(.9, .15, COLOR.g); }"
const BUILDS := [[1.0, 1.0, 1.0, 1.0], [.62, .72, .78, .9], [1.14, 1.0, 1.04, 1.0], [.92, 1.30, 1.08, 1.0], [1.0, 1.0, .92, 1.18]]

@export var figures: Array[String] = []        ## .glb files of real figures to try instead of the doll

var trial: TrainingTrial
var plan := { posture = "upright", speed = 1.3, seconds = 1e9, wounds = {}, pushes = 0.0, jumps = true, seed = 1 }
var course_seed := 0
var hard := .5
var only: Array = []
var build := 0
var by_hand := true                     ## false: somebody else calls tick()
var eye := Vector3(4.6, 1.5, .4)        ## the camera, seen from him
var dummy := TrainingDummy.new()
var camera := Camera3D.new()

var _hall: Node3D
var _which := -1                         # of figures; -1: the doll
var _figure: Node3D
var _rig: LivingRig
var _slow := 1.0
var _say := Label.new()


func _ready() -> void:
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, 35, 0); sun.shadow_enabled = true; sun.light_energy = 1.1; add_child(sun)
	var w := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(.62, .64, .67); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = .55; w.environment = e; add_child(w)
	add_child(dummy); camera.fov = 42; add_child(camera); camera.make_current(); add_child(_say); _say.position = Vector2(16, 12); start()


## A new man at the start of the course
func start() -> void:
	plan.course = TrainingCourse.new(course_seed, hard, only); plan.body = TrainingTrial.built.callv(BUILDS[build]); _dress(); trial = TrainingTrial.new(plan, LivingMover.known()); _build(); look(1.0)


func _dress() -> void:
	if _figure: _figure.queue_free()
	_figure = null; _rig = null; plan.erase("man")
	if _which < 0: return
	var file := GLTFDocument.new(); var made := GLTFState.new()
	if file.append_from_file(ProjectSettings.globalize_path(figures[_which]), made) != OK: _which = -1; return
	_figure = file.generate_scene(made); add_child(_figure)
	for a: Node in _figure.find_children("*", "AnimationPlayer", true, false): a.queue_free()
	for m: MeshInstance3D in _figure.find_children("*", "MeshInstance3D", true, false): m.extra_cull_margin = 9.0
	_rig = LivingRig.new(_figure.find_children("*", "Skeleton3D", true, false)[0], plan.course.ground, plan.course.wall); plan.man = _rig.mover


func _build() -> void:
	if _hall: _hall.queue_free()
	_hall = Node3D.new(); add_child(_hall); var c: TrainingCourse = plan.course; var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in c._nz:
		var z := j * c.CELL - 2.0
		for i in c._nx: s.set_color(Color(0.0 if c.seen(z) else 1.0, 1.0 if c.hold(0, z) < 1.0 else 0.0, 0)); s.add_vertex(Vector3(i * c.CELL - c.WIDE, c._h[j * c._nx + i], z))
	for j in c._nz - 1: for i in c._nx - 1: var n := j * c._nx + i; for q: int in [0, 1, c._nx, 1, c._nx + 1, c._nx]: s.add_index(n + q)
	s.generate_normals(); var m := MeshInstance3D.new(); m.mesh = s.commit(); var mat := ShaderMaterial.new(); mat.shader = Shader.new(); mat.shader.code = GRID; m.material_override = mat; _hall.add_child(m)
	for p in c.posts: var o := MeshInstance3D.new(); var y := CylinderMesh.new(); y.top_radius = p.y; y.bottom_radius = p.y; y.height = 2.6; o.mesh = y; o.position = Vector3(p.x, 1.3, p.z); _hall.add_child(o)
	for x: float in [-c.WIDE - .5]: var o := MeshInstance3D.new(); var y := BoxMesh.new(); y.size = Vector3(.2, 2.6, c.long + 4.0); o.mesh = y; o.position = Vector3(x, 1.3, c.long * .5); _hall.add_child(o)
	for q in c.stations: var t := Label3D.new(); t.text = q.name; t.font_size = 96; t.pixel_size = .004; t.position = Vector3(-c.WIDE - .38, 2.1, (q.from + q.to) * .5); t.rotation_degrees.y = 90; t.modulate = Color(.15, .15, .17); _hall.add_child(t)


## Goes on by a sixtieth of a second
func tick() -> void:
	trial.tick(); dummy.visible = _rig == null
	if _rig: _rig.pose()
	else: dummy.show_man(trial.man)


## The camera goes with him. `much`: 1 at once
func look(much := .06) -> void:
	var p := trial.man.at + Vector3.UP * .75; camera.position = camera.position.lerp(p + eye, much); camera.look_at(p.lerp(camera.position - eye, 1.0 - much) if much < 1.0 else p)


func _process(dt: float) -> void:
	if not by_hand: return
	_slow += dt * Engine.physics_ticks_per_second * (.25 if Input.is_key_pressed(KEY_F) else 1.0); _slow = minf(_slow, 4.0)
	while _slow >= 1.0: _slow -= 1.0; tick()
	look(); var m := trial.man; var hurt := ""
	for q in 6: if m.wounds[q] > 0.0: hurt += "  " + LivingMover.WOUNDS[q]
	_say.text = "%s   %.1f m/s   steps %d  trips %d  falls %d%s" % [m.doing(), Vector2(m.go.x, m.go.z).length(), m.log_.steps, m.log_.trips, m.log_.falls, hurt]
	if m.at.z > plan.course.long: start()


func _unhandled_key_input(e: InputEvent) -> void:
	if not by_hand or not e.is_pressed() or e.is_echo(): return
	var m := trial.man; var c := (e as InputEventKey).keycode
	if c >= KEY_1 and c <= KEY_6: var q := c - KEY_1; m.wounds[q] = 0.0 if m.wounds[q] > 0.0 else 1.0; plan.wounds[LivingMover.WOUNDS[q]] = m.wounds[q]
	match c:
		KEY_U: _pose(0)
		KEY_S: _pose(1)
		KEY_C: _pose(2)
		KEY_W: plan.speed += .4
		KEY_Q: plan.speed = maxf(0.0, plan.speed - .4)
		KEY_SPACE: m.jump()
		KEY_P: var a := randf() * TAU; m.push(m.body.points[2].lerp(m.body.points[3], .5), Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 5.0))
		KEY_T: if m.state == LivingMover.State.ON and m.posture == LivingMover.Posture.UPRIGHT and m._stepping: m._trip(1 - m._stand, .7)
		KEY_K: m._fall("asked to")
		KEY_N: course_seed += 1; start()
		KEY_R: start()
		KEY_M: _which = _which + 1 if _which + 1 < figures.size() else -1; start()
		KEY_B: build = (build + 1) % BUILDS.size(); start()


func _pose(n: int) -> void:
	trial.man.take(n as LivingMover.Posture); plan.posture = LivingMover.POSTURES[n]
