extends SceneTree
## Which of these tapes hold LOCK while he rides on a slope beside a wall within half a metre (lib/lock_wall.gd).
##   godot --headless --path SNAP -s res://tests/director/lock_wall.gd -- --tapes A.json,B.json [--level DIR]

const World := preload("res://tests/prove/lib/world.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const LockWall := preload("res://tests/director/lib/lock_wall.gd")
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
	var bad := 0
	for p in String(opt.tapes).split(",", false):
		var d := TapeFile.read(p)
		if d.is_empty():
			print("%s: no tape" % p)
			bad += 1
			continue
		var r := LockWall.of(w, d.at, float(d.seconds), d.bytes)
		print("%s: LOCK in %d ticks of riding, %d on a slope, beside a wall %d times %s, %d ticks of them rising by 2.5 m/s and more; hops onto a wall %s" % [String(p).get_file(), r.lock, r.slope, r.wall.size(), r.wall, r.rising, r.hops])
	if watch.errors > 0:
		print("%d engine errors; the first: %s" % [watch.errors, watch.texts.slice(0, 3)])
	quit(0 if bad == 0 and watch.errors == 0 else 1)
