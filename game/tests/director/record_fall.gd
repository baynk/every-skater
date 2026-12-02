extends SceneTree
## A fall as the game keeps it (lib/fall_file.gd): tapes that end in a fall (probe.gd --falls) become tapes with a fall, a body that gets up, and
## a push, which the game plays the same way again (and this program does, to see).
##   godot --headless --fixed-fps 60 --path SNAP -s res://tests/director/record_fall.gd -- --tapes A.json,B.json --out ABS_DIR [--then 11] [--lead 4]
## --then: seconds after the fall; --lead: the moment begins so many seconds before the fall (for the catalogue: "from").

const TapeFile := preload("res://tests/director/lib/tapefile.gd")
const FallFile := preload("res://tests/director/lib/fall_file.gd")

var opt := {"tapes": "", "out": "", "then": "11", "lead": "4"}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var stage := LevelStage.new()
	root.add_child(stage)
	await stage.build()
	DirAccess.make_dir_recursive_absolute(opt.out)
	var ff := FallFile.new()
	ff.setup(self, stage, root)
	var bad := 0
	for p in String(opt.tapes).split(",", false):
		var d := TapeFile.read(p)
		var out: Dictionary = await ff.keep(d, float(opt.then), float(opt.lead))
		var f := FileAccess.open(String(opt.out).path_join(String(p).get_file()), FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "", true, true))
		f.close()
		bad += int(not out.same_again)
		print("%s: %s at %.2f s, up at %.2f, ends %s: %s" % [String(p).get_file(), d.fell, d.fell_at, out.up_at, out.end, "the same again" if out.same_again else "NOT THE SAME AGAIN"])
	ff.leave()
	quit(0 if bad == 0 else 1)
