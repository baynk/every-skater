extends SceneTree
## Puts books of what has been learned together.
##   godot --headless --path SNAP -s res://tests/director/books.gd -- --out ABS.bin --from ABS.bin,ABS_DIR,...     (of a folder: its book_*.bin)
## What is in --out already stays in it.

const Book := preload("res://tests/director/lib/book.gd")


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _initialize() -> void:
	var all := Book.new()
	var out := _arg("--out", "")
	all.read(out)
	for p in _arg("--from", "").split(",", false):
		var files: Array = [p]
		if DirAccess.dir_exists_absolute(p):
			files = Array(DirAccess.get_files_at(p)).filter(func(f): return String(f).begins_with("book_") and String(f).ends_with(".bin")).map(func(f): return p.path_join(f))
			files.sort()
		for f: String in files:
			var b := Book.new()
			if b.read(f):
				all.merge(b)
	all.save(out)
	var n := 0
	for k: String in all.recs:
		n += all.recs[k].size()
	print("%s: %d ways known, %d records" % [out, all.recs.size(), n])
	quit(0)
