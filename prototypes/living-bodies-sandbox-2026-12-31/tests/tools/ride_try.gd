# PROTOTYPE - NOT FOR PRODUCTION
# The moving platforms from 16 moments: seconds, how often in the water, falls; SHOW=1 prints the last second before he goes in. Run: godot --headless --path . -s tests/tools/ride_try.gd
extends SceneTree
func _initialize() -> void:
	var show := OS.get_environment("SHOW") == "1"; var part := int(OS.get_environment("PART")); var wet := 0; var falls := 0; var secs := 0.0; var late := 0
	for s in 8:
		var yard := Yard.new(); var m := YardMan.new(yard, Vector3(-9, 0, 13.5), [1.0, 1.0, 1.0, 1.0] if s % 2 else [.9, 1.1, 1.1, .8], "A", LivingMover.known(), 1 + s + part * 8); var men: Array[YardMan] = [m]; m.others = men; m.order({ do = "course" }); m._step = m._named("waits for the platform"); var q := 0; var hist := []
		for k in (s + part * 8) * 20: yard.tick(1.0 / 60, [m.man])
		while q < 3600 and m.man.at.x < 0.0:
			m.tick(1.0 / 60); yard.tick(1.0 / 60, [m.man]); q += 1; var w := m.man
			if show: hist.append("   %d %s at %.2v go %.2v st %d feet %.2v %.2v air %.2f %.2f to %.2v dang %.2f gl %s want %.2v v %.2v yaw %.1f xi %.2f t %.2f/%.2f why %s" % [q, m.thought(), w.at, w.go, w.state, w._foot[0], w._foot[1], w._air[0], w._air[1], w._to[1 - w._stand], w._danger, w._glides, w.want, w._v, w.yaw, (w.at + w.go / 3.3).z, w._t, w._long, w.why])
			if m.hips().y < .1 or show and w.log_.falls:
				wet += 1; if show: print("RIDE start %d in the water" % s); for h in hist.slice(-110): if hist.find(h) % 6 == 0: print(h)
				break
		falls += m.man.log_.falls; secs += q / 60.0; late += int(q >= 3600)
	print("RIDE in the water %d of 8, falls %d, %.0f s, not over %d" % [wet, falls, secs / 8, late]); quit()
