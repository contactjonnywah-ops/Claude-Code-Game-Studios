extends "res://tests/walk.gd"
## Goes up to every man of chapter 1 who expects nobody and strikes from behind: godot --headless --path . -s tests/sneak.gd -- [part,part…] [list]
## Fails when a man who had not noticed him does not die of it, or another wakes who had not noticed anything. `list`: every try, whatever the way he comes

const WAYS := { "tap": [true, 1.0, .08, 0.0], "held": [true, 1.0, .30, 0.0], "left": [true, 1.0, .08, .9], "right": [true, 1.0, .08, -.9], "up": [false, .4, .08, 0.0] }  ## bent down, stick, seconds the sword is held, off the line behind him
var tries := 0
var done_ := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var only := a[0].split(",") if a.size() > 0 else "2,9,13,16,21,23".split(","); var all := a.size() > 1
	seed(5); g = load("res://src/story/chapter.tscn").instantiate(); g.manual = true; Save.path = "user://sneak%s.json" % only[0]; root.add_child(g); await process_frame
	g.fx.set_process(false); g.controls.set_process(false); g.start("new")
	for p in only:
		g.enter(int(p), false); var n: int = g._men.size()
		for k in n:
			if not g._men[k].away: continue
			for w: String in WAYS: once(int(p), k, w, all)
			await process_frame
	print("S %d of %d died of it" % [done_, tries]); Save.forget(); quit(mini(bad, 1))


func once(p: int, k: int, w: String, all: bool) -> void:
	g.enter(p, false); g.shots = []; g._black = 0.0; var H: Hero = g.hero; var c: Controls = g.controls; var f: Ronin = g._men[k]; var q: Array = WAYS[w]; var seen := { }
	var others: Array = g._men.filter(func(o: Ronin) -> bool: return o != f)
	var to := f.position - f.forward().rotated(Vector3.UP, q[3]) * 5.0; to = g.world.inside(to)
	if land != g.world.land: survey()
	H.position = to; H.yaw = atan2(f.position.x - to.x, f.position.z - to.z); H.calm = true; g.look.x = H.yaw
	if q[0]: H.sneak()
	var dt := 1.0 / 60; var t := 0.0; var pressed := -1.0; var said := ""; var knew := 0.0
	while t < 14.0 or pressed >= 0.0:
		t += dt; c.stick = Vector2.ZERO; var d := f.position - H.position; d.y = 0
		if pressed < 0.0:
			steer(f.position, false, dt, int(t * 60) % 30 == 1, [f.position.x, f.position.z]); c.stick *= q[1]
			if H.prey() == f: pressed = t; knew = f.heard; c._sword(true); said = "off %.1f d %.2f heard %.2f" % [f._off(), d.length(), f.heard]
			elif f.state != "wait": said = "woke at %.1f m, off %.1f" % [d.length(), f._off()]; break
		elif c._down >= 0.0:
			c._process(0.0); c._down += dt
			if c._down > g.rules.data.hold_for_heavy and not c._spent and not c.patient: c._spent = true; c.heavy.emit()
			if t - pressed >= q[2]: c._sword(false)
		g.tick(dt); g.fx._process(dt); Engine.time_scale = 1.0; seen[H.state] = true; if g._kill.on: seen.film = true
		if pressed >= 0.0 and t - pressed > 3.0: break
	if w == "up": others = [] # who walks upright is heard by the others; the man himself can still be taken
	var woke := others.filter(func(o: Ronin) -> bool: return o.alive() and o.state != "wait").size(); var good: bool = pressed >= 0.0 and not f.alive() and seen.has("exec") and seen.has("film") and woke == 0
	if pressed >= 0.0: tries += 1; done_ += int(good)
	if pressed >= 0.0 and not good: bad += 1
	if all or pressed >= 0.0 and not good: print("S part %d man %d %-5s %s: %s %s, %d others woke, %s" % [p, k, w, "ok" if good else "FAILED", said, f.state, woke, seen.keys()])
