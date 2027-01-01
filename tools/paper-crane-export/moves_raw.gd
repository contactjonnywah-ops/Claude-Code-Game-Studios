extends SceneTree
## Recorded movements as plain numbers, for mend_hands.py, and back.
## godot --headless --path . -s tools/paper-crane-export/moves_raw.gd -- out|in <folder> <figure> ...

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var out := a[0] == "out"
	for who in a.slice(2):
		var path := "res://assets/common/%s_moves.res" % who; var im := (load(path) as Texture2D).get_image(); var raw := a[1].path_join(who + ".raw")
		if out: im.convert(Image.FORMAT_RGBAF); FileAccess.open(raw, FileAccess.WRITE).store_buffer(im.get_data()); print(who, " ", im.get_width(), " x ", im.get_height()); continue
		var kind := im.get_format(); var o := Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBAF, FileAccess.get_file_as_bytes(raw)); o.convert(kind)
		print(who, " ", error_string(ResourceSaver.save(ImageTexture.create_from_image(o), path, ResourceSaver.FLAG_COMPRESS)))
	quit()
