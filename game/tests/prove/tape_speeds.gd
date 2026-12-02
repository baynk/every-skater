extends SceneTree
## How fast kept runs are, and how high: the same hands again, nothing counted but speed and height.
##   godot --headless --path game -s res://tests/prove/tape_speeds.gd -- --tapes "A.jsonl,B.jsonl" --out FILE.jsonl [--only "varied|linker"] [--secs 130]
## A row a run: {key, bot, skill, mean (m/s, as long as he is up), over8, over10 (shares of that time), top, pumped (m/s that pumps gave), airs: [m over the coping
## of every air out of a wall], drops: [m], best: {v, at} of the fastest moment, high: {m, at} of the highest air}.

const World := preload("res://tests/prove/lib/world.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")

var opt := {"tapes": "", "out": "", "only": "", "secs": "130", "level": "res://level/"}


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
	var w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var done := {}
	if FileAccess.file_exists(opt.out):
		for l in FileAccess.get_file_as_string(opt.out).split("\n", false):
			var d = JSON.parse_string(l)
			if d is Dictionary:
				done[d.key] = true
	var rig := Rig.new()
	rig.setup(w)
	rig.keep = false
	for path: String in String(opt.tapes).split(",", false):
		for l in FileAccess.get_file_as_string(path).split("\n", false):
			var d = JSON.parse_string(l)
			if not d is Dictionary or done.has(d.key) or opt.only != "" and not (d.bot in String(opt.only).split("|")):
				continue
			if Time.get_ticks_msec() - t0 > int(opt.secs) * 1000:
				print("time is over")
				quit()
				return
			_one(rig, d)
	print("all")
	quit()


func _one(rig: Rig, d: Dictionary) -> void:
	var tape := Marshalls.base64_to_raw(d.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	rig.begin(d.start, 120.0)
	var sim := rig.sim
	var n := 0
	var sum := 0.0
	var o8 := 0
	var o10 := 0
	var top := 0.0
	var top_at := Vector3.ZERO
	var airs: Array = []
	var drops: Array = []
	var pumped := 0.0
	var high := 0.0
	var high_at := Vector3.ZERO
	for i in tape.size() / 3:
		rig.inp.x = (tape[i * 3] - 128) / 100.0
		rig.inp.y = (tape[i * 3 + 1] - 128) / 100.0
		rig.inp.set_bits(tape[i * 3 + 2])
		rig.step()
		if sim.state != SkaterSim.S.BAIL:
			var v := sim.vel.length()
			n += 1
			sum += v
			o8 += int(v > 8.0)
			o10 += int(v > 10.0)
			if v > top:
				top = v
				top_at = sim.pos
		for e: Dictionary in rig.events:
			if e.e == "land":
				if e.vert:
					airs.append(snappedf(e.height, 0.01))
					if e.height > high:
						high = e.height
						high_at = e.pos
				elif float(e.drop) > 0.6:
					drops.append(snappedf(e.drop, 0.01))
			elif e.e == "pump":
				pumped += float(e.get("gain", 0.0))
	var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify({"key": d.key, "bot": d.bot, "at": d.at, "skill": d.skill, "mean": snappedf(sum / maxi(n, 1), 0.01), "over8": snappedf(float(o8) / maxi(n, 1), 0.001), "over10": snappedf(float(o10) / maxi(n, 1), 0.001), "top": snappedf(top, 0.01),
		"best": {"v": snappedf(top, 0.01), "at": [snappedf(top_at.x, 0.1), snappedf(top_at.y, 0.1), snappedf(top_at.z, 0.1)]}, "pumped": snappedf(pumped, 0.1), "airs": airs, "drops": drops, "high": {"m": snappedf(high, 0.01), "at": [snappedf(high_at.x, 0.1), snappedf(high_at.y, 0.1), snappedf(high_at.z, 0.1)]}}))
	f.close()
