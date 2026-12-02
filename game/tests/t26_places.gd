extends SceneTree
## Some six hundred falls forced at every obstacle and in every zone of the real level (tests/t26_where.gd says how).
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_places.gd -- --json ABS.json [--from I] [--to I] [--step N] [--at ID,ID] [--only WORD] [--show] [--each] [--most SECS] [--seed N]
##   with a window: [--film ABS_DIR] a strip of each of these falls instead

func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var w: RefCounted = (load("res://tests/t26_where.gd") as GDScript).new()
	for k: String in ["seed", "film", "every"]:
		if _arg("--" + k, "") != "":
			w.opts[k] = _arg("--" + k, "")
	for k: String in ["show", "each"]:
		if "--" + k in OS.get_cmdline_user_args():
			w.opts[k] = "1"
	await w.open(root, self)
	var list: Array = w.cases()
	var lo := int(_arg("--from", "0"))
	var hi := int(_arg("--to", "99999"))
	var step := maxi(1, int(_arg("--step", "1")))       # every so many of them
	var only := _arg("--only", "")
	var ids := PackedStringArray()
	if _arg("--at", "") != "":
		ids = _arg("--at", "").split(",")
	print("%d falls" % list.size())
	for c: Dictionary in list:
		var id := int(c.id)
		if id < lo or id > hi or id % step != 0 or (only != "" and not String(c.name).contains(only)) or (not ids.is_empty() and not str(id) in ids):
			continue
		if FileAccess.file_exists(OS.get_environment("T26_STOP")):
			break                    # (put a file there and it ends by itself, with what it has)
		await w.play(c, float(_arg("--most", "6.5")))
		if w.falls.size() % 12 == 0:
			_save(w.falls)
	w.summary(w.falls)
	_save(w.falls)
	quit(0)


func _save(falls: Array) -> void:
	var js := _arg("--json", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify(falls, " "))
		fa.close()
