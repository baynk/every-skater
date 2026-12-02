extends SceneTree
## When somebody pushes in tapes, and how fast he is: godot --headless --path SNAP -s res://tests/director/push_times.gd -- --tapes A.json,B.json

const World := preload("res://tests/prove/lib/world.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var w = World.new()
	w.load_dir(root, "res://level/")
	await physics_frame
	await physics_frame
	w.ready()
	for p in String(a[1]).split(",", false):
		var d := TapeFile.read(p)
		var r := DRig.new()
		r.setup(w)
		r.hands = Callable()
		r.begin(d.at, float(d.seconds))
		var out: Array = []
		for k in d.bytes.size() / 3:
			r.inp.x = (d.bytes[k * 3] - 128) / 100.0
			r.inp.y = (d.bytes[k * 3 + 1] - 128) / 100.0
			r.inp.set_bits(d.bytes[k * 3 + 2])
			r.step()
			for e: Dictionary in r.events:
				if e.e in ["push", "pump", "drop_in"]:
					out.append("%.1f %s %.1f m/s" % [k / 120.0, e.e, r.sim.vel.length()])
		print("%s: %s" % [String(p).get_file(), ", ".join(out)])
	quit(0)
