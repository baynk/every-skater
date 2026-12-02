extends SceneTree
## How high the airs of tapes are as the goals count them (Atlas.over of what he left, goals.gd): godot --headless --path SNAP -s res://tests/director/goal_over.gd -- --tapes A.json,B.json [--least 1.5]

const World := preload("res://tests/prove/lib/world.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var opt := {"tapes": "", "least": "1.5"}
	for i in range(0, a.size() - 1, 2):
		opt[a[i].trim_prefix("--")] = a[i + 1]
	var w = World.new()
	w.load_dir(root, "res://level/")
	await physics_frame
	await physics_frame
	w.ready()
	var atlas := Atlas.new()
	atlas.setup(w.meta, w.edges)
	for p in String(opt.tapes).split(",", false):
		var d := TapeFile.read(p)
		var r := DRig.new()
		r.setup(w)
		r.hands = Callable()
		r.begin(d.at, float(d.seconds))
		var from := 0
		var grabs: Array = []
		for k in d.bytes.size() / 3:
			r.inp.x = (d.bytes[k * 3] - 128) / 100.0
			r.inp.y = (d.bytes[k * 3 + 1] - 128) / 100.0
			r.inp.set_bits(d.bytes[k * 3 + 2])
			r.step()
			for e: Dictionary in r.events:
				match e.e:
					"air":
						from = int(e.get("group", 0))
						grabs = []
					"grab":
						grabs.append(String(e.id))
					"land":
						var m := atlas.over(from, e)
						if m >= float(opt.least):
							var name_: String = atlas.groups[from].name if atlas.groups.has(from) and "name" in atlas.groups[from] else str(from)
							print("%s %6.2f s: %.2f m over %s%s" % [String(p).get_file(), k / 120.0, m, name_, " with " + ", ".join(grabs) if not grabs.is_empty() else ""])
		print("%s: falls %d, total %d" % [String(p).get_file(), r.bails, r.score.total])
	quit(0)
