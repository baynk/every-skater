extends SceneTree
## What was pressed in these runs, pressed once more through the help of this game (lib/repress.gd): what the game would keep of it, written as new files.
##   godot --headless --path SNAP -s res://tests/director/repress.gd -- --tapes A.json,B.json --out ABS_DIR [--level DIR] [--cache ABS_DIR]
## OUT/<name>.json: the file with the new tape, its points and what happens in it. Of each is told: the ticks of the tape that are others, the points before and after, whether the ride is the same
## (where it ends: place, speed, state) as the old tape's on this game, and falls. Ends with 1 when one of them is another ride.

const World := preload("res://tests/prove/lib/world.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Dress := preload("res://tests/director/lib/dress.gd")
const Repress := preload("res://tests/director/lib/repress.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")

var opt := {"tapes": "", "out": "", "level": "res://level/", "cache": ""}
var watch := Watch.new()


func _initialize() -> void:
	OS.add_logger(watch)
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
	var bad := 0
	for p in String(opt.tapes).split(",", false):
		var d := TapeFile.read(p)
		if d.is_empty():
			print("%s: no tape" % p)
			bad += 1
			continue
		if not d.has("pressed"):
			print("%s: nothing pressed is kept in it" % p)
			bad += 1
			continue
		var r := Repress.play(w, d.at, float(d.seconds), Marshalls.base64_to_raw(d.pressed), d.get("hands", "") == "keys", pl)
		var old := Dress.play(w, d.at, float(d.seconds), d.bytes, pl)
		var now := Dress.play(w, d.at, float(d.seconds), r.tape, pl)
		if now.state != r.state_text():
			print("%s: NOT THE SAME RUN AGAIN" % p)
			bad += 1
			continue
		var same: bool = String(old.state).split(" | score ")[0] == String(now.state).split(" | score ")[0]
		bad += int(not same)
		print("%s: %d ticks of the tape are others; %d points (the file said %d, its tape pays %d here), %d falls; %s" % [String(p).get_file(), Repress.other_ticks(d.bytes, r.tape), now.total, int(d.total), old.total, now.falls, "the same ride" if same else "ANOTHER RIDE"])
		for q: String in ["bytes", "tape", "pressed", "hands", "at", "seconds", "total", "lines"]:
			d.erase(q)
		now.erase("state")
		d.merge(now, true)
		d.repressed_from = String(p).get_file()
		DirAccess.make_dir_recursive_absolute(opt.out)
		TapeFile.write(String(opt.out).path_join(String(p).get_file()), r, d)
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(0 if bad == 0 and watch.errors == 0 else 1)
