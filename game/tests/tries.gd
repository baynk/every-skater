extends SceneTree
## What somebody tried at an edge (keys_again.gd has kept his whole play), again from a second or so before it: the same keys, the hands' layer and the simulation as they are now.
##   godot --headless --path game -s res://tests/tries.gd -- --in FILE.bin --at 3470,4251 [--before 60] [--after 110] [--trace 1] [--out FILE.json] [--aim FILE.gd (another hands' layer, without its class name)]
## A row a try: what came of it (the first lock, the first miss, the fall), what lay beside his way as he left the ground.
const DT := 1.0 / 120.0

func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


var sim: SkaterSim
var lv: Level


## The edges beside his way: [[kind, name, m to his right (of his way), m up from his wheels, degrees off his way, m along to it (+: ahead)]], the nearest first.
func beside(p: Vector3, v: Vector3) -> Array:
	var out := {}
	var h := Vector3(v.x, 0, v.z)
	var d := h.normalized() if h.length() > 0.3 else Vector3(sim.fwd.x, 0, sim.fwd.z).normalized()
	var r := d.cross(Vector3.UP)
	for id in sim.edges.in_box(p - Vector3(3, 2, 3), p + Vector3(3, 2, 3)):
		var a := sim.edges.seg_a[id]
		var b := sim.edges.seg_b[id]
		var c := Geometry3D.get_closest_point_to_segment(p, a, b)
		var P := sim.edges.polys[sim.edges.seg_poly[id]]
		var t := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var row := [P.kind, "%s" % lv.group_name(P.group), snappedf((c - p).dot(r), 0.01), snappedf(c.y - p.y, 0.01), snappedf(rad_to_deg(acos(clampf(absf(t.dot(d)), 0, 1))), 1.0), snappedf((c - p).dot(d), 0.01), P.id]
		var k := P.id
		if not out.has(k) or Vector2(row[2], row[5]).length() < Vector2(out[k][2], out[k][5]).length(): out[k] = row
	var rows := out.values()
	rows.sort_custom(func(x, y): return Vector2(x[2], x[5]).length() < Vector2(y[2], y[5]).length())
	return rows.slice(0, 3)


func _run() -> void:
	await process_frame
	lv = Level.new()
	lv.auto_load = false
	lv.visuals = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	sim = SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	var f := FileAccess.open(_arg("in", ""), FileAccess.READ)
	var d: Dictionary = f.get_var(true)
	var hands := {}
	for x in d.hands: hands[int(x[0])] = x
	var layer: GDScript = null
	if _arg("aim", "") != "":
		layer = GDScript.new()
		layer.source_code = FileAccess.get_file_as_string(_arg("aim", ""))
		layer.reload()
	var rows := []
	for at: String in _arg("at", "").split(",", false):
		var press := int(at)
		var from := (press - int(_arg("before", "60"))) / 10 * 10
		while not d.snaps.has(from) and from < press: from += 10
		if not d.snaps.has(from):
			print("no snapshot before %d" % press)
			continue
		sim.restore(d.snaps[from])
		var aim = layer.new() if layer != null else AimHelp.new()
		aim.setup(sim)
		var row := {"at": press, "got": "", "frame": 0, "missed": "", "bail": "", "pop": -1, "beside": [], "ev": []}
		if _arg("trace", "") != "": print("=== %d" % press)
		var was := ""
		for fr in range(from + 1, press + int(_arg("after", "110"))):
			if not hands.has(fr): break
			var h: Array = hands[fr]
			var raw := "%+.1f %+.1f %s" % [h[1], h[2], _bits(int(h[3]))]
			var given := ""
			for k in 2:
				var inp := SimInput.new()
				inp.x = h[1]
				inp.y = h[2]
				inp.set_bits(int(h[3]))
				aim.hands(inp, true)
				var one := PackedByteArray()
				Session.pack(inp, one)
				Session.unpack(one, 0, inp)
				given = "%+.1f %+.1f %s" % [inp.x, inp.y, _bits(inp.bits())]
				sim.tick(inp, DT)
				for e in sim.events:
					if e.e in ["pop", "lock", "missed", "land", "bail", "manual", "stumble", "aim", "grind_end", "wall", "hop", "clip", "knock", "brush"]:
						row.ev.append("%d %s %s" % [fr - press, e.e, e.get("why", e.get("type", ""))])
						if e.e == "lock" and row.got == "":
							row.got = e.type
							row.frame = fr - press
						if e.e == "missed" and row.missed == "": row.missed = e.why
						if e.e == "bail" and row.bail == "": row.bail = e.why
						if e.e == "pop" and row.pop < 0:
							row.pop = fr - press
							row.beside = beside(sim.pos, sim.vel)
						if _arg("trace", "") != "": print("      %d %s %s" % [fr - press, e.e, {"why": e.get("why", ""), "type": e.get("type", ""), "off": e.get("off", ""), "v": e.get("v", ""), "poly": e.get("poly", "")}])
				sim.events.clear()
			if _arg("trace", "") != "" and ((fr - press) % 5 == 0 or raw != was):
				print("  %4d %-5s %s v %.1f (%s) raw [%s] given [%s] lean %d waits %d | %s" % [fr - press, SkaterSim.S.keys()[sim.state], sim.pos.snapped(Vector3.ONE * 0.01), sim.vel.length(), sim.vel.snapped(Vector3.ONE * 0.1), raw, given, aim.lean, aim.waits, [aim.would_take().get("poly", -1), beside(sim.pos, sim.vel)]])
			was = raw
		rows.append(row)
		print(JSON.stringify(row))
	if _arg("out", "") != "":
		var o := FileAccess.open(_arg("out", ""), FileAccess.WRITE)
		o.store_string(JSON.stringify(rows))
	quit(0)


static func _bits(b: int) -> String:
	var s := ""
	for k in [[1, "P"], [2, "F"], [4, "G"], [8, "L"], [16, "Q"], [32, "E"], [64, "W"]]:
		if b & k[0]: s += k[1]
	return s
