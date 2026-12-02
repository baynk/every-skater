extends SceneTree
## Packs what the engine has translated (tools/build/shaders.py).   -- --start: the game as far as the place is there, with a card; --ask=FILE: what this Mac is, with a card; --check: is the box of these shaders;
## --from=DIR --box=res://art/made/shaders.bin --label=res://art/made/shaders.json --on="what it was made on": into the box


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	var made: GDScript = load("res://src/art/made.gd")
	if o.has("start"):
		_start.call_deferred()
		return
	if o.has("ask"):
		# with a card: what this Mac is
		var f := FileAccess.open(o.ask, FileAccess.WRITE)
		f.store_string(made.stamp())
		f.close()
		quit()
		return
	if o.has("check"):
		var l: Dictionary = made.label()
		print("FITS" if l.get("texts", "") == made.texts() and FileAccess.file_exists(made.BOX) and FileAccess.get_file_as_bytes(made.BOX).size() == int(l.get("bytes", -1)) else "OLD")
		quit()
		return
	var n: int = made.pack(o.from, o.box)
	var f := FileAccess.open(o.label, FileAccess.WRITE)
	f.store_string(JSON.stringify({"made_on": o.on, "texts": made.texts(), "files": n, "bytes": FileAccess.get_file_as_bytes(o.box).size()}, " "))
	f.close()
	print("packed ", n)
	quit()


func _start() -> void:
	root.add_child((load("res://src/art/painter.gd") as GDScript).new())
	change_scene_to_file("res://src/main.tscn")
	var art: GDScript = load("res://src/art/art_director.gd")
	var t := Time.get_ticks_msec()
	while not art.there and Time.get_ticks_msec() - t < 90000:
		await process_frame
	for i in 60:
		await process_frame
	print("there ", art.there)
	quit()
