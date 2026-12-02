extends SceneTree
## A. Reads every collision triangle of the level and drives a skater at all of it.
##   godot --headless --path game -s res://tests/prove/prove_surfaces.gd -- --out ABS_DIR [--level DIR] [--shard i/n]
##        [--chunks FIRST,COUNT] [--every N] [--only TEXT|TEXT] [--what all|out|crest|seam|side] [--prepare]
## Patches (about 1 m2) are done in chunks; every chunk is an even sample of the whole level and its result is
## one line in OUT/surf_<level>_<sim>_v<checks>_<i>of<n>.jsonl, so a run can be stopped and carried on, and read before it ends.
## --every 10: every tenth chunk, which is every tenth patch of the level. Merge with tools/prove/merge.py. --what: only the runs that try to get out of the place, over the tops of banks, or
## along the seams, or over the low ends of the sides of slopes (give it an --out of its own). --prepare only makes the list of patches and prints what there is.

const World := preload("res://tests/prove/lib/world.gd")
const Surfaces := preload("res://tests/prove/lib/surfaces.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")
const Shares := preload("res://tests/prove/lib/shares.gd")
const PER_CHUNK := 200
const CHECKS := ["world", "driver", "surfaces"]   # a change in these makes new files: results of different checks never mix

var opt := {"out": "", "level": "res://level/", "shard": "0/1", "chunks": "", "every": "1", "only": "", "what": "all", "turn": "0"}
var more := false                       # (the turn was over, and there is more to do)
var watch := Watch.new()


func _initialize() -> void:
	OS.add_logger(watch)
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var a := args[i].trim_prefix("--")
		if a == "prepare":
			opt[a] = true
		else:
			i += 1
			opt[a] = args[i]
		i += 1
	_run.call_deferred()


## Is that one of what --only names ("text|text")?
static func wanted(label: String, only: String) -> bool:
	if only == "":
		return true
	for q in only.split("|", false):
		if label.contains(q):
			return true
	return false


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var src := FileAccess.get_md5("res://src/sim/skater_sim.gd") + FileAccess.get_md5("res://src/sim/world_query.gd") + FileAccess.get_md5("res://src/sim/edge_set.gd")
	var sim_key := src.md5_text().substr(0, 8)
	var chk := ""
	for c: String in CHECKS:
		chk += FileAccess.get_md5("res://tests/prove/lib/%s.gd" % c)
	chk = chk.md5_text().substr(0, 4)
	var out: String = opt.out
	DirAccess.make_dir_recursive_absolute(out)
	var cache := out.path_join("places2_%s.bin" % w.key)
	var patches: Array
	var borders: Array
	var seams: Array
	var sides: Array
	if FileAccess.file_exists(cache):
		var f := FileAccess.open(cache, FileAccess.READ)
		patches = f.get_var()
		borders = f.get_var()
		seams = f.get_var()
		sides = f.get_var()
	else:
		patches = w.patches()
		borders = w.borders()
		seams = w.seams()
		sides = w.low_sides()
		var f := FileAccess.open(cache + ".tmp%d" % OS.get_process_id(), FileAccess.WRITE)
		f.store_var(patches)
		f.store_var(borders)
		f.store_var(seams)
		f.store_var(sides)
		f.close()
		DirAccess.rename_absolute(cache + ".tmp%d" % OS.get_process_id(), cache)
	var n_chunks := int(ceil(patches.size() / float(PER_CHUNK)))
	print("level %s sim %s: %d triangles, %d objects, %d patches, %d border places, %d seam places, %d low ends of sides, %d chunks, ready in %.1f s" % [w.key, sim_key, w.tris.size() / 3, w.objects.size(), patches.size(), borders.size(), seams.size(), sides.size(), n_chunks, (Time.get_ticks_msec() - t0) / 1000.0])
	if opt.has("prepare"):
		quit(0)
		return
	var sh: PackedStringArray = String(opt.shard).split("/")
	var me := int(sh[0])
	var of := int(sh[1])
	var path := out.path_join("surf_%s_%s_v%s_%dof%d.jsonl" % [w.key, sim_key, chk, me, of])
	var done := Shares.done(out, "surf_%s_%s_v%s" % [w.key, sim_key, chk], "chunk")
	var first := 0
	var count := n_chunks
	if opt.chunks != "":
		var c: PackedStringArray = String(opt.chunks).split(",")
		first = int(c[0])
		count = int(c[1])
	var f := Shares.open(path)
	var s := Surfaces.new()
	s.setup(w)
	var n := 0
	for c in range(first, mini(first + count, n_chunks)):
		if not Shares.mine(c, me, of, int(opt.every)) or done.has(c):
			continue
		if n > 0 and Shares.over(opt.turn):
			more = true
			break
		n += 1
		var t := Time.get_ticks_msec()
		s.clear()
		for i in range(c, patches.size(), n_chunks):
			if wanted(w.label(patches[i].o), opt.only):
				match opt.what:
					"out":
						s.do_out(patches[i])
					"crest":
						s.do_crest(patches[i])
					"all":
						s.do_patch(patches[i])
		for i in range(c, borders.size(), n_chunks):
			if opt.what == "all" and wanted(w.label(borders[i].o), opt.only):
				s.do_border(borders[i])
		for i in range(c, seams.size(), n_chunks):
			if opt.what in ["all", "seam"] and wanted(w.label(seams[i].o), opt.only):
				s.do_seam(seams[i])
		for i in range(c, sides.size(), n_chunks):
			if opt.what in ["all", "side"] and wanted(w.label(sides[i].o), opt.only):
				s.do_side(sides[i])
		var r := s.result()
		if c == 0:
			r.columns = w.columns(0.25)
			r.extra = w.extra
			r.open_extra = w.open_extra
		r.chunk = c
		r.chunks = n_chunks
		r.all_patches = patches.size()
		r.all_triangles = w.tris.size() / 3
		r.all_objects = w.objects.size()
		r.angles = Surfaces.ANGLES
		r.speeds = Surfaces.SPEEDS
		r.all_borders = borders.size()
		r.all_seams = seams.size()
		r.all_sides = sides.size()
		r.level = w.key
		r.sim = sim_key
		r.secs = (Time.get_ticks_msec() - t) / 1000.0
		r.errors = watch.errors
		r.error_texts = watch.texts
		f.store_line(JSON.stringify(r))
		f.flush()
		print("chunk %d of %d: %d patches, %d of them reached, %d ticks, %.1f s, %d kinds of fault" % [c, n_chunks, r.patches, r.reached, r.ticks, r.secs, r.faults.size()])
	if watch.errors > 0:
		print("SCRIPT ERRORS: %d: %s" % [watch.errors, watch.texts])
	quit(1 if watch.errors > 0 else (Shares.MORE if more else 0))
