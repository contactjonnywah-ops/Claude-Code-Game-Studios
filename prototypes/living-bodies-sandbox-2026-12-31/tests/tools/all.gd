extends SceneTree
# one test file in parts: T file, I of N
func _initialize() -> void:
	var i := int(OS.get_environment("I")); var n := int(OS.get_environment("N")); var script: GDScript = load("res://tests/unit/%s.gd" % OS.get_environment("T")); var c := 0
	for m in script.get_script_method_list():
		if not m.name.begins_with("test_"): continue
		c += 1
		if c % n != i: continue
		var t := Time.get_ticks_msec(); var wrong: String = script.new().call(m.name); print("| %s %.1fs %s" % ["FAILED" if wrong else "ok", (Time.get_ticks_msec() - t) / 1000.0, m.name + ": " + wrong])
	quit()
