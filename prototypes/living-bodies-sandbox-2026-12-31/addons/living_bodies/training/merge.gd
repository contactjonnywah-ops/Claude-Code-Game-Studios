extends SceneTree
## Takes the best of what train.gd found into reactions.json: godot --headless --path . -s addons/living_bodies/training/merge.gd -- <folder>
## Only what did better on courses he never saw goes in; the others keep what was known.

const LOG := "res://addons/living_bodies/training/log.json"


func _initialize() -> void:
	var from := OS.get_cmdline_user_args()[0]; var best := {}; var all := LivingMover.known().duplicate(true); var log_ := []
	if FileAccess.file_exists(LOG): log_ = JSON.parse_string(FileAccess.get_file_as_string(LOG))
	for f in DirAccess.get_files_at(from):
		var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(f))); var key: String = o.posture + " " + o.wound
		if not best.has(key) or o.after < best[key].after: best[key] = o
	for key: String in best:
		var o: Dictionary = best[key]; var better: bool = o.after < o.before; var into: Dictionary = all[o.posture]
		log_.append({ what = key, rounds = o.rounds, before = snappedf(o.before, .001), after = snappedf(o.after, .001), taken = better }); print("| %-18s %3d rounds  %.3f -> %.3f %s" % [key, o.rounds, o.before, o.after, "" if better else " not taken"])
		if not better: continue
		if o.wound in ["whole", "fall"]:
			into.whole.merge(o.learned, true)
			if o.wound == "fall": for p: String in ["sitting", "crawling"]: all[p].whole["rise"] = o.learned.rise
		else: for w: String in ([o.wound + "_l", o.wound + "_r"] if o.wound in ["arm", "leg"] else [o.wound]): into[w] = o.learned
	_put(LivingMover.LEARNED, { ability = all }); _put(LOG, log_); quit()


func _put(path: String, what: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(JSON.stringify(what, "\t") + "\n"); f.close()
