extends SceneTree
## Runs every test_* function of every tests/unit/**/test_*.gd: godot --headless --path . -s tests/run.gd
## shortcut: a small runner of our own; move to gdUnit4 when tests need scenes, fixtures or CI reports

var bad := 0
var good := 0


func _initialize() -> void:
	_folder("res://tests/unit/")
	print("%d passed, %d failed" % [good, bad])
	quit(1 if bad or not good else 0)


func _folder(at: String) -> void:
	for d in DirAccess.get_directories_at(at): _folder(at + d + "/")
	for f in DirAccess.get_files_at(at):
		if not (f.begins_with("test_") and f.ends_with(".gd")): continue
		var script: GDScript = load(at + f)
		for m in script.get_script_method_list():
			if not m.name.begins_with("test_"): continue
			var t: RefCounted = script.new()
			var wrong: String = t.call(m.name)
			if wrong: bad += 1; printerr("FAILED ", f, " ", m.name, ": ", wrong)
			else: good += 1
