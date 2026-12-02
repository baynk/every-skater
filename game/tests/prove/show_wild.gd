extends SceneTree
## Plays an event again that prove_wild.gd has kept, from its start with the hands it kept, and tells what happens round it.
##   godot --headless --path game -s res://tests/prove/show_wild.gd -- --file F.jsonl --run 148 [--event 0] [--level DIR]
##        [--from TICK --to TICK] [--on 400 (so many ticks more, hands still)]

const World := preload("res://tests/prove/lib/world.gd")
const Wild := preload("res://tests/prove/lib/wild.gd")

var opt := {"file": "", "run": "0", "event": "0", "level": "res://level/", "from": "", "to": "", "on": "0"}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


static func vec(a) -> Vector3:
	return a if a is Vector3 else Vector3(a[0], a[1], a[2])


func _run() -> void:
	await process_frame
	var w := World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var e := {}
	for l in FileAccess.get_file_as_string(opt.file).split("\n", false):
		var r = JSON.parse_string(l)
		if r is Dictionary and int(r.run) == int(opt.run) and (r.events as Array).size() > int(opt.event):
			e = r.events[int(opt.event)]
	if e.is_empty():
		print("no such event in ", opt.file)
		quit(1)
		return
	var ep: Dictionary = bytes_to_var(Marshalls.base64_to_raw(e.start)) if e.has("start") else e.episode
	for k: String in ["pos", "vel", "up", "fwd"]:
		ep[k] = vec(ep[k])
	print(e.check, "  tick ", e.tick, "  at ", e.at, "  ", e.was, ">", e["is"], "  ", e.get("hit", ""), "\nstart ", ep, "\nbefore it: ", e.get("recent", []))
	var wild := Wild.new()
	wild.setup(w)
	var tape := Marshalls.base64_to_raw(e.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	wild._use({"kind": ep.kind, "pos": ep.pos, "vel": ep.vel, "up": ep.up, "fwd": ep.fwd, "seed": int(ep.seed), "speed": float(ep.get("speed", 0.0))})
	wild.guard.begin()
	wild.inp.clear()
	wild.sim.events.clear()
	var from := int(opt.from) if opt.from != "" else int(e.tick) - 14
	var to := int(opt.to) if opt.to != "" else int(e.tick) + 4 + int(opt.on)
	var n := tape.size() / 3
	for k in n + int(opt.on):
		if k < n:
			wild.inp.x = (tape[k * 3] - 128) / 100.0
			wild.inp.y = (tape[k * 3 + 1] - 128) / 100.0
			wild.inp.set_bits(tape[k * 3 + 2])
		else:
			wild.inp.clear()
		wild.guard.before()
		wild.sim.tick(wild.inp, 1.0 / 120.0)
		wild.guard.after()
		var s := wild.sim
		if k + 1 >= from and k + 1 <= to:
			var g := []
			for o: Vector3 in [Vector3.ZERO, s.fwd * 0.18, s.fwd * -0.18]:
				var h: Dictionary = w.ray(s.pos + o + s.up * 0.3, s.pos + o - s.up * 3.0)
				g.append(snappedf((s.pos + o).distance_to(h.position), 0.001) if not h.is_empty() else -1.0)
			print("%d %-5s pos (%.3f, %.3f, %.3f) v (%.2f, %.2f, %.2f) up (%.2f, %.2f, %.2f) hands %.2f %.2f %d  below %s %s  inside at 0.3 %s at 0.8 %s | %s | %s" % [k + 1, SkaterSim.S.keys()[s.state], s.pos.x, s.pos.y, s.pos.z, s.vel.x, s.vel.y, s.vel.z, s.up.x, s.up.y, s.up.z, wild.inp.x, wild.inp.y, wild.inp.bits(), g, w.who(w.ray(s.pos + s.up * 0.3, s.pos - s.up * 2.0)), w.inside(s.pos + Vector3.UP * 0.3), w.inside(s.pos + Vector3.UP * 0.8), s.events.map(func(q): return String(q.e) + (":" + String(q.why) if q.has("why") else "")), wild.guard.events.map(func(q): return q.check)])
			wild.guard.events = []
		wild.sim.events.clear()
	quit(0)
