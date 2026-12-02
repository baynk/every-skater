extends SceneTree
## Random riders (prove/lib/wild.gd), so many rides of so many seconds, with a rider drawn beside the simulation (eye.gd).
##   godot --headless --path game -s res://tests/near/near_wild.gd -- --near ABS.json --from 0 --to 40 [--secs 20] [--places ABS.bin]

const World := preload("res://tests/prove/lib/world.gd")
const Wild := preload("res://tests/prove/lib/wild.gd")
const Eye := preload("res://tests/near/eye.gd")
var opt := {"near": "", "from": "0", "to": "10", "secs": "20", "places": "", "level": "res://level/", "until": "135"}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var wild := Wild.new()
	wild.setup(w)
	var lists := {}
	if opt.places != "" and FileAccess.file_exists(opt.places):
		lists = FileAccess.open(opt.places, FileAccess.READ).get_var()
		wild.read(lists)
	else:
		lists = wild.read()
		if opt.places != "":
			FileAccess.open(opt.places, FileAccess.WRITE).store_var(lists)
	var eye := Eye.new()
	var s := Eye.Seen.new()
	s.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(s)
	eye.sim = s
	eye.an = RiderAnimator.new()
	root.add_child(eye.an)
	eye.an.setup(s, Hero.build())
	wild.sim = s
	wild._fresh = s.save()
	wild.guard.setup(w, s)
	s.eye = eye
	var rides := 0
	for r in range(int(opt.from), int(opt.to)):
		if (Time.get_ticks_msec() - t0) / 1000.0 > float(opt.until):
			break
		eye.what = "ride %d" % r
		wild.fresh(900001 + r)
		var left := int(float(opt.secs) * 120.0)
		wild._episode(left)
		rides += 1
	FileAccess.open(opt.near, FileAccess.WRITE).store_string(JSON.stringify({"from": opt.from, "rides": rides, "secs": opt.secs, "n": eye.n, "most": eye.most, "by_part": eye.by_part, "hips": eye.hips, "list": eye.list}, "\t"))
	print("NEAR rides %d of %s to %s in %.0f s " % [rides, opt.from, opt.to, (Time.get_ticks_msec() - t0) / 1000.0], JSON.stringify(eye.n), " ", JSON.stringify(eye.most))
	quit(0)
