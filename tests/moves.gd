extends SceneTree
## Measures how the hero and the camera move when the stick is used as people use it: godot --headless --path . -s tests/moves.gd -- [name,name…|all] [film folder]
## slip: metres a foot that is down slid over the ground; aside: degrees between where he looks and where he goes, weighed by metres; jolt: how much
## the camera's speed changes from one picture to the next (m/s, the worst and the mean of the worst twentieth); idle: seconds his legs run while he stays where he is

const L := preload("res://addons/living_bodies/living_body.gd")
var g: Node3D
var out := ""
var DT := 1.0 / 60

# name: [where, calm, [[seconds, stick x, stick y, run, camera turn a second]…]]
const RUNS := {
	"start_stop": ["flat", true, [[.5, 0, 0], [1.6, 0, 1], [1.0, 0, 0]]],
	"run_stop": ["flat", true, [[.3, 0, 0], [2.0, 0, 1, 1], [1.2, 0, 0]]],
	"armed_stop": ["flat", false, [[.3, 0, 0], [1.6, 0, 1], [1.0, 0, 0]]],
	"about": ["flat", true, [[1.5, 0, 1], [1.5, 0, -1]]],
	"run_about": ["flat", true, [[1.6, 0, 1, 1], [1.6, 0, -1, 1]]],
	"corner": ["flat", true, [[1.4, 0, 1], [1.2, 1, 0], [1.2, 0, 1]]],
	"run_corner": ["flat", true, [[1.4, 0, 1, 1], [1.0, 1, 0, 1], [1.0, 0, 1, 1]]],
	"taps": ["flat", true, [[.12, 0, 1], [.5, 0, 0], [.12, 1, 0], [.5, 0, 0], [.12, 0, -1], [.6, 0, 0]]],
	"pad_slow": ["flat", true, [[1.5, 0, .3], [1.5, 0, .55], [1.5, 0, .8], [1.5, 0, 1]]],
	"shift": ["flat", true, [[1.2, 0, 1], [1.2, 0, 1, 1], [1.2, 0, 1]]],
	"calm_change": ["flat", "change", [[1.5, 0, 1], [1.5, 0, 1]]],
	"uphill": ["hill", true, [[3.0, 0, 1]]], "uphill_run": ["hill", true, [[2.5, 0, 1, 1]]],
	"downhill": ["down", true, [[3.0, 0, 1]]], "downhill_run": ["down", true, [[2.0, 0, 1, 1]]],
	"wall": ["wall", true, [[2.5, 0, 1]]], "along_wall": ["along", true, [[3.0, 0, 1, 1]]],
	"look_round": ["flat", true, [[3.0, 0, 1, 0, 1.6]]], "house_round": ["along", true, [[3.0, 0, 0, 0, 2.1]]],
	"rocks": ["rock", true, [[3.0, 0, 1]]],
}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var names: Array = RUNS.keys() if a.is_empty() or a[0] == "all" else Array(a[0].split(",")); out = a[1] if a.size() > 1 else ""; var every := int(a[2]) if a.size() > 2 else 6
	seed(4); g = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://moves.json"; root.add_child(g); await process_frame
	if out: RenderingServer.render_loop_enabled = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	g.fx.set_process(false); g.controls.set_process(false); g.controls.set_process_input(false); g.start("new"); g.enter(4, false); g.here = { id = "x", goal = [900, 0, 900], from = [900, 0, 900] }; g.story = g.story.duplicate(true); for q in g.story.parts: q.land = 99
	for m in g._men: m.queue_free()
	g._men.clear(); g.shots = []; g._black = 0.0; g.pack.men = g._men
	if out: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var at := _places()
	for n: String in names: if at.has(RUNS[n][0]): await once(n, at[RUNS[n][0]], every)
	quit()


# Where on this land it is flat and open, steep, along a wall, before one, and at the foot of a rock: place and the way he looks
func _places() -> Dictionary:
	var w: Valley = g.world; var o := {}; var best := { flat = .02, hill = 0.0, rock = 0.0 }; var half := w._n * w.step() * .5 - 12.0
	var x := -half
	while x < half:
		var z := -half
		while z < half:
			for k in 8:
				var f := Vector3(sin(k * TAU / 8), 0, cos(k * TAU / 8)); var p := Vector3(x, 0, z); var ok := true; var open := 9.0; var rough := 0.0
				for j in range(0, 11):
					var q := p + f * j; var r := w.wall(q.x, q.z); open = minf(open, r); ok = ok and w.kind(q.x, q.z) == Valley.Kind.FREE; rough = maxf(rough, w.slope(q.x, q.z).length())
				if not ok: 
					# a house: straight at it, and along it
					if not o.has("wall") and w.wall(x, z) > 2.5 and w.kind(x, z) == Valley.Kind.FREE:
						var q := p + f * 3.2
						if w.kind(q.x, q.z) == Valley.Kind.THING and w.wall(q.x, q.z) < -.3: o.wall = [p, atan2(f.x, f.z)]
					var far := p + f * 3.5
					if w.wall(x, z) > 1.0 and w.kind(x, z) == Valley.Kind.FREE and w.kind(far.x, far.z) == Valley.Kind.ROCK:
						var up := w.height(far.x, far.z) - w.height(x, z)
						if up > best.rock and up < 2.2: best.rock = up; o.rock = [p, atan2(f.x, f.z)]
					continue
				if open > 2.0 and rough < best.flat + .12 and not o.has("flat"): o.flat = [p, atan2(f.x, f.z)]
				var rise := w.height(x + f.x * 10, z + f.z * 10) - w.height(x, z)
				if open > 1.2 and rise > best.hill: best.hill = rise; o.hill = [p, atan2(f.x, f.z)]; o.down = [p + f * 10, atan2(-f.x, -f.z)]
				if open > .36 and open < .6 and not o.has("along"): o.along = [p, atan2(f.x, f.z)]
			z += 2.0
		x += 2.0
	print("places ", o); return o


func once(n: String, where: Array, every: int) -> void:
	var H: Hero = g.hero; var c: Controls = g.controls; H.stand_up() if H.has_method("stand_up") else null; H.state = "ground"; H.low = false; H.kneeling = false; H._vel = Vector3.ZERO; H._push = Vector3.ZERO; H.stamina = 100.0; H.position = where[0]; H.position.y = g.world.height(H.position.x, H.position.z); H.yaw = where[1]
	g.look = Vector2(H.yaw, .15); g._at = H.position + Vector3(0, 1.45, 0); g._calm = 9.0 if RUNS[n][1] else 0.0; c.stick = Vector2.ZERO; c.hurry = false; g._far = 3.0
	H.bare = OS.has_environment("BARE")
	for k in 40: g.tick(DT); if RUNS[n][1] is bool and not RUNS[n][1]: g._calm = 0.0
	var t := 0.0; var feet: Array = [null, null]; var slip := 0.0; var aside := 0.0; var gone := 0.0; var idle := 0.0; var jolts := []; var cam: Vector3 = g.camera.position; var cv := Vector3.INF; var rel := Vector3.ZERO; var log_ := []; var was := H.position; var frame := 0; var clips := []; var near := 99.0; var hops := 0.0; var v0 := Vector3.ZERO; var push := 0.0
	for q: Array in RUNS[n][2]:
		var s := 0.0
		while s < q[0] - .001:
			s += DT; t += DT; c.stick = Vector2(q[1], q[2]); c.hurry = q.size() > 3 and q[3] > 0
			if q.size() > 4: c.turn.x = q[4] * DT
			if RUNS[n][1] is String: g._calm = 9.0 if t < 1.5 else 0.0
			elif not RUNS[n][1]: g._calm = 0.0
			g.tick(DT); g.fx._process(DT); Engine.time_scale = 1.0
			var went := H.position - was; was = H.position; var flat := Vector2(went.x, went.z).length(); var v := Vector3(went.x, 0, went.z) / DT; push = maxf(push, (v - v0).length() / DT); v0 = v
			if flat > .002: aside += absf(rad_to_deg(wrapf(atan2(went.x, went.z) - H.yaw, -PI, PI))) * flat; gone += flat
			if H._gait == "" and not "walk" in H.clip and not "jog" in H.clip and not "run" in H.clip: pass
			elif flat / DT < .25 * H._vel.length() and H._vel.length() > .5: idle += DT
			if H.state == "ground":
				var p := L.outline(H.pose().slice(0, 18), H.position)
				for e in 2:
					var low: Vector3 = p[L.TOE_L + e] if p[L.TOE_L + e].y - g.world.height(p[L.TOE_L + e].x, p[L.TOE_L + e].z) < p[L.ANK_L + e].y - .11 - g.world.height(p[L.ANK_L + e].x, p[L.ANK_L + e].z) + .0 else p[L.ANK_L + e] - Vector3(0, .11, 0)
					var up: float = low.y - g.world.height(low.x, low.z); var toe: Vector3 = p[L.TOE_L + e]; var ank: Vector3 = p[L.ANK_L + e]
					if up < .035 and feet[e] != null: slip += minf(Vector2(toe.x - feet[e][0].x, toe.z - feet[e][0].z).length(), Vector2(ank.x - feet[e][1].x, ank.z - feet[e][1].z).length())
					feet[e] = [toe, ank] if up < .035 else null
			var now: Vector3 = g.camera.position; var w := (now - cam) / DT; jolts.append((w - cv).length() if cv != Vector3.INF else 0.0); cam = now; cv = w; near = minf(near, now.distance_to(H.position + Vector3(0, 1.45, 0)))
			if clips.is_empty() or clips[-1] != H.clip: clips.append(H.clip)
			if int(t * 60) % 6 == 0: log_.append("%.1f" % (flat / DT))
			if out and frame % every == 0: await shot(n, frame / every)
			frame += 1
	jolts.sort(); jolts.reverse(); var top: Array = jolts.slice(0, maxi(1, jolts.size() / 20))
	print("M %-13s gone %5.2f slip %5.2f aside %5.1f idle %.2f push %5.0f | camera jolt worst %5.2f mean %5.2f near %.2f | %s | %s %s" % [n, gone, slip, aside / maxf(gone, .01), idle, push, jolts[0], top.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / top.size(), near, " ".join(log_), ",".join(clips), H.state])


func shot(n: String, k: int) -> void:
	if OS.has_environment("SIDE"): var H: Hero = g.hero; var m := H.position + Vector3(0, .75, 0); g.camera.position = m + Basis(Vector3.UP, H.yaw) * Vector3(-2.4, .1, .2); g.camera.look_at(m)
	DirAccess.make_dir_recursive_absolute(out + "/" + n); g.world.look(g.camera.position, true); g.controls.dark = 0.0; g.film.material.set_shader_parameter("raw", 1.0); RenderingServer.render_loop_enabled = true
	for j in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s/%04d.jpg" % [out, n, k], .9); RenderingServer.render_loop_enabled = false
