class_name Save
extends RefCounted
## How far he has come. A file that is missing, broken or from another version counts as none.

static var path := "user://paper-crane.json"   ## a test takes another one
const PARTS := 28


static func read(file := path) -> Dictionary:
	if not FileAccess.file_exists(file): return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not v is Dictionary or not v.get("part") is float or v.part < 0 or v.part >= PARTS: return {}
	return { part = int(v.part), cranes = _ids(v.get("cranes")), prayed = _ids(v.get("prayed")), fallen = int(v.get("fallen", 0)) if v.get("fallen", 0) is float else 0, time = float(v.get("time", 0)) if v.get("time", 0) is float else 0.0 }


static func _ids(v: Variant) -> Array[int]:
	var o: Array[int] = []
	if v is Array:
		for q: Variant in v:
			if q is float and q >= 0 and q < 16 and not int(q) in o: o.append(int(q))
	return o


## Written beside the old one first, so that a power cut leaves one of the two whole
static func write(v: Dictionary, file := path) -> void:
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if f == null: push_warning("cannot save: %s" % error_string(FileAccess.get_open_error())); return
	f.store_string(JSON.stringify(v)); f.close()
	DirAccess.rename_absolute(file + ".new", file)


static func forget(file := path) -> void:
	if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
