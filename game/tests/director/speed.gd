extends SceneTree
## How many ticks this machine does in a second just now, and where the time goes: the simulation alone, with the rig and the score, with
## hands and judge; a ray; saving and putting back late in a run; the tries of a search.
##   godot --headless --path game -s res://tests/director/speed.gd [-- --cache ABS_DIR --book ABS.bin --ticks 60000]

const World := preload("res://tests/prove/lib/world.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Search := preload("res://tests/director/lib/search.gd")
const Book := preload("res://tests/director/lib/book.gd")

var opt := {"cache": "", "book": "", "ticks": "60000"}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _drive(i: SimInput, k: int) -> void:
	i.clear()
	i.push = k % 200 < 150
	i.x = sin(k * 0.01)
	i.pop = k % 100 < 30


func _rate(what: String, n: int, us: int) -> void:
	print("%-34s %7.0f ticks a second, %.1f us a tick" % [what, n / (us / 1e6), us / float(n)])


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var w = World.new()
	w.load_dir(root, "res://level/")
	await physics_frame
	await physics_frame
	w.ready()
	print("world %d ms, debug build %s" % [Time.get_ticks_msec() - t0, OS.is_debug_build()])
	t0 = Time.get_ticks_msec()
	var pl := Places.new()
	pl.setup_kept(w, opt.cache)
	print("places %d ms, %d entries" % [Time.get_ticks_msec() - t0, pl.entries.size()])
	var n := 12000
	var at: Dictionary = w.meta.spawns[0]
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(sim)
	sim.reset(Vector3(at.pos[0], at.pos[1], at.pos[2]), Vector3(at.dir[0], at.dir[1], at.dir[2]), 4.6)
	var inp := SimInput.new()
	var t := Time.get_ticks_usec()
	for k in n:
		_drive(inp, k)
		sim.tick(inp, 1.0 / 120.0)
		sim.events.clear()
	_rate("simulation", n, Time.get_ticks_usec() - t)
	var r := Rig.new()
	r.setup(w)
	r.begin(at, 120.0)
	t = Time.get_ticks_usec()
	for k in n:
		_drive(r.inp, k)
		r.step()
	_rate("... rig and score", n, Time.get_ticks_usec() - t)
	var d := DRig.new()
	d.setup(w)
	d.zone_of = pl.district
	d.begin(at, 120.0)
	t = Time.get_ticks_usec()
	for k in n:
		_drive(d.want, k)
		d.step()
	_rate("... hands and judge", n, Time.get_ticks_usec() - t)
	t = Time.get_ticks_usec()
	var hits := 0
	for k in 20000:
		hits += int(not w.clear(Vector3(k % 40 - 20, 6, k % 37 - 30), Vector3(k % 40 - 20, 4, k % 37 - 30)))
	print("a ray %.2f us (%d hit)" % [(Time.get_ticks_usec() - t) / 20000.0, hits])
	t = Time.get_ticks_usec()
	var s := {}
	for k in 200:
		s = d.save()
	print("save (after %d s) %.0f us" % [n / 120, (Time.get_ticks_usec() - t) / 200.0])
	t = Time.get_ticks_usec()
	for k in 200:
		d.restore(s)
	print("restore %.0f us" % ((Time.get_ticks_usec() - t) / 200.0))
	var q := Search.new()
	q.setup(w, pl)
	if opt.book != "":
		q.book = Book.new()
		q.book.read(opt.book)
	q.ticks_all = int(opt.ticks)
	q.secs = 120.0
	q.begin({"name": "speed", "start": 0, "goals": []}, 1)
	t = Time.get_ticks_usec()
	q.run(6.0)
	var us := Time.get_ticks_usec() - t
	_rate("a search", q.mv.total_ticks, us)
	print("%d tries: %.0f ticks and %.1f ms a try; %d landed, %d fell; made sure %d times" % [q.stats.tries, q.mv.total_ticks / float(q.stats.tries), us / 1000.0 / q.stats.tries, q.stats.ok, q.stats.fell, q.stats.sure_tries])
	quit()
