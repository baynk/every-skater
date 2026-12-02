extends SceneTree
## What the judge says of tapes, part by part, with the taste of now, of Nov 27 before the pairs and of Nov 26.
##   godot --headless --path SNAP -s res://tests/director/judge_of.gd -- --tapes A.json,B.json [--cache ABS_DIR]

const World := preload("res://tests/prove/lib/world.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")

var opt := {"tapes": "", "cache": "", "level": "res://level/"}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var pl := Places.new()
	pl.setup_kept(w, opt.cache)
	for taste: String in ["new", "pairs", "old"]:
		if taste == "pairs":
			DRig.taste_before_pairs()
		elif taste == "old":
			DRig.old_taste()
		for p in String(opt.tapes).split(",", false):
			var d := TapeFile.read(p)
			var r := DRig.new()
			r.setup(w)
			r.hands = Callable()
			r.zone_of = pl.district
			r.begin(d.at, float(d.seconds))
			for k in d.bytes.size() / 3:
				r.inp.x = (d.bytes[k * 3] - 128) / 100.0
				r.inp.y = (d.bytes[k * 3 + 1] - 128) / 100.0
				r.inp.set_bits(d.bytes[k * 3 + 2])
				r.step()
			print("%s %-24s worth %6.1f = show %6.1f - waits %5.1f - slow %5.1f - turning %5.1f; %d points; kinds %s, flat %d, poor %d, switch %d" % [taste, String(p).get_file(), r.worth(), r.show, r.idle_pen, r.slow_pen, r.turn_pen, r.score.total, r.kinds, r.flat_all, r.poor, r.sw])
	quit(0)
