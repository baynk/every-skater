extends SceneTree
## Plays a run again whose hands exploit_bots.gd has kept, and tells what happens in it.
##   godot --headless --path game -s res://tests/prove/show_run.gd -- --tapes ABS_FILE.jsonl --key "varied|3|0" [--level DIR] [--from 0 --to 120]

const World := preload("res://tests/prove/lib/world.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")

var opt := {"tapes": "", "key": "", "level": "res://level/", "from": "0", "to": "0"}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


static func _spot(w, id: int) -> String:
	if id == 0:
		return ""
	if id >= 10000:
		return " [gap %s]" % w.meta.gaps[id - 10000].name
	return " [%s]" % w.meta.groups.get(str(id), {"name": "group %d" % id}).name


func _run() -> void:
	await process_frame
	var w = World.new()
	w.load_dir(root, opt.level)
	await physics_frame
	await physics_frame
	w.ready()
	var d := {}
	for l in FileAccess.get_file_as_string(opt.tapes).split("\n", false):
		var x = JSON.parse_string(l)
		if x is Dictionary and x.key == opt.key:
			d = x
	if d.is_empty():
		print("no such run in ", opt.tapes)
		quit(1)
		return
	print(d.key, "  ", d.why, "  ", d.total, " points")
	var t := Marshalls.base64_to_raw(d.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var r := Rig.new()
	r.setup(w)
	r.begin(d.start, 120.0)
	var lines := 0
	var fast := 0.0
	var off := false
	for i in t.size() / 3:
		r.inp.x = (t[i * 3] - 128) / 100.0
		r.inp.y = (t[i * 3 + 1] - 128) / 100.0
		r.inp.set_bits(t[i * 3 + 2])
		var s0 := r.sim.state
		var p0 := r.sim.pos
		var v0 := r.sim.vel
		r.step()
		var at := "%6.2f s  " % (i / 120.0)
		for e: Dictionary in r.events:
			if e.e == "bail":
				print(at, "falls: ", e.why, ", ", SkaterSim.S.keys()[s0], " at ", p0, " v ", v0, " (%.1f m/s)" % v0.length())
			elif e.e == "respawn":
				print(at, "stands again at ", r.sim.pos, " fwd ", r.sim.fwd, " v ", r.sim.vel)
			elif e.e == "stumble":
				print(at, "stumbles: ", e.get("why", ""), " at ", p0)
		if r.score.lines.size() > lines:
			lines = r.score.lines.size()
			var l: Dictionary = r.score.lines[-1]
			print(at, "line %d: %d points, x%d, %s: %s" % [lines, l.value, l.mult, l.why, ", ".join(l["items"].map(func(q): return "%s%s %d" % [q.name, _spot(w, int(q.spot)), q.pts]))])
		var v := r.sim.vel.length()
		if v > SkaterSim.SPEED_CAP + 0.5 and v > fast + 1.0:
			fast = v
			print(at, "%.1f m/s in %s at %s v %s" % [v, SkaterSim.S.keys()[r.sim.state], r.sim.pos, r.sim.vel])
		if off != not w.in_play(r.sim.pos, 0.6):
			off = not off
			print(at, "off the map at " if off else "back on it at ", r.sim.pos, " v ", r.sim.vel)
		if float(opt.to) > 0.0 and i / 120.0 >= float(opt.from) and i / 120.0 < float(opt.to) and i % 12 == 0:
			print(at, "%s %s v %s (%.2f) up %s in %.2f %.2f %d" % [SkaterSim.S.keys()[r.sim.state], r.sim.pos, r.sim.vel, v, r.sim.up, r.inp.x, r.inp.y, r.inp.bits()])
	print("%d points, %d falls" % [r.score.total, r.bails])
	quit()
