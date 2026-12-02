extends SceneTree
## Can the walls meant for it be ridden? Skates at every metre of every obstacle of kind "wall", both ways, at 20 degrees
## and 7 m/s: an ollie a little before it and LOCK. A place counts when there is floor to come from and a metre and a half of
## wall on both sides of it; it is ridden when the wheels stay on the wall for 0.15 s.
##   godot --headless --path game -s res://level/walls.gd -- [--level=DIR] [--out=ABS_DIR]
## Every wall has to be rideable at half of its places or more.

const DT := 1.0 / 120.0
const V := 7.0
const ENOUGH := 0.5

var lv: Level
var sim := SkaterSim.new()
var inp := SimInput.new()
var wq: WorldQuery
var fresh: Array


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var opt := {}
	for a in OS.get_cmdline_user_args():
		var k := a.trim_prefix("--").split("=", true, 1)
		opt[k[0]] = k[1] if k.size() > 1 else "1"
	lv = Level.new()
	lv.auto_load = false
	lv.visuals = false
	if opt.has("level"):
		lv.dir = String(opt.level).trim_suffix("/") + "/"
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	wq = WorldQuery.new(lv.get_world_3d())
	sim.setup(WorldQuery.new(lv.get_world_3d()), lv.edges)
	sim.stay_down = true
	fresh = sim.save()
	var by := {}
	for g in lv.meta.groups:
		if lv.meta.groups[g].kind == "wall":
			by[g] = {"places": 0, "ridden": 0, "durs": [], "not": {}}
	for q in _places(by):
		for sgn: float in [1.0, -1.0]:
			var r := _try(q, sgn)
			if r.why == "no floor to come from":
				continue
			var b: Dictionary = by[q.g]
			b.places += 1
			if r.ok:
				b.ridden += 1
				b.durs.append(r.dur)
			else:
				if not b["not"].has(r.why):
					b["not"][r.why] = []
				b["not"][r.why].append("(%.1f, %.1f, %.1f)" % [q.p.x, -q.p.z, q.p.y])
	var text := PackedStringArray()
	var good := true
	for g in by:
		var b: Dictionary = by[g]
		b.durs.sort()
		var share: float = float(b.ridden) / maxf(1.0, b.places)
		good = good and share >= ENOUGH
		text.append("%s %-18s %3d of %3d ridden (%.0f %%), for %.2f s in the middle; not: %s" % ["ok  " if share >= ENOUGH else "FAIL", lv.meta.groups[g].name, b.ridden, b.places, share * 100.0,
			b.durs[b.durs.size() / 2] if b.durs.size() else 0.0, "; ".join(b["not"].keys().map(func(k): return "%s %d e.g. %s" % [k, b["not"][k].size(), b["not"][k][0]]))])
	text.append("WALLS: %s" % ("all can be ridden" if good else "not all can be ridden"))
	for s in text:
		print(s)
	var dir: String = opt.get("out", ProjectSettings.globalize_path("res://").path_join("../work/level"))
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(dir.path_join("walls.txt"), FileAccess.WRITE).store_string("\n".join(text) + "\n")
	quit(0 if good else 1)


## Points 0.75 m over the floors in front of the walls, one every metre: {g, p, n, floor}.
func _places(groups: Dictionary) -> Array:
	var tris := FileAccess.get_file_as_bytes(lv.dir + "col.bin").to_vector3_array()
	var col: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(lv.dir + "col.json"))
	var faces := {}
	for ob in col.objects:
		var g := str(int(ob.group))
		if not groups.has(g):
			continue
		for r in ob.ranges:
			for k in range(int(r[0]), int(r[0]) + int(r[1])):
				var a := tris[3 * k]
				var b := tris[3 * k + 1]
				var c := tris[3 * k + 2]
				var n := (b - a).cross(c - a)
				if n.length() < 1e-6:
					continue
				n = n.normalized()
				if absf(n.y) > 0.05:
					continue
				var u := n.cross(Vector3.UP).normalized()
				var lo := minf(a.dot(u), minf(b.dot(u), c.dot(u)))
				var hi := maxf(a.dot(u), maxf(b.dot(u), c.dot(u)))
				var s := ceilf(lo)
				while s <= hi:
					faces["%s|%.0f|%.0f|%.0f|%.1f" % [g, n.x * 9, n.z * 9, s, a.dot(n)]] = {"g": g, "n": n, "p": u * s + n * a.dot(n)}
					s += 1.0
	var out: Array = []
	for key in faces:
		var q: Dictionary = faces[key]
		var x: Vector3 = q.p + q.n * 0.5
		var y := 14.0
		var u: Vector3 = q.n.cross(Vector3.UP).normalized()
		for k in 4:
			if not wq.ray(Vector3(x.x, y, x.z), Vector3(x.x, -4.0, x.z)):
				break
			var f := wq.hit_pos.y
			y = f - 2.0
			if wq.hit_n.y < 0.7 or f > 8.0:
				continue
			var at := Vector3(q.p.x, f + 0.75, q.p.z)
			var wide := true
			for s: float in [-1.5, 0.0, 1.5]:
				var m := at + u * s
				wide = wide and wq.ray(m + q.n * 0.45, m - q.n * 0.05) and wq.hit_n.dot(q.n) > 0.95
			if wide:
				out.append({"g": q.g, "n": q.n, "p": at, "floor": f})
	return out


func _try(q: Dictionary, sgn: float) -> Dictionary:
	var n: Vector3 = q.n
	var t := n.cross(Vector3.UP).normalized() * sgn
	var way := (t * cos(deg_to_rad(20.0)) - n * sin(deg_to_rad(20.0))).normalized()
	var r := {"ok": false, "why": "no floor to come from", "dur": 0.0}
	for d: float in [4.0, 3.0, 2.2]:
		var p: Vector3 = q.p - way * d + n * 0.15
		if not wq.ray(Vector3(p.x, q.floor + 1.0, p.z), Vector3(p.x, q.floor - 1.5, p.z)) or wq.hit_n.y < 0.5:
			continue
		p = wq.hit_pos
		if wq.sweep_capsule(p + Vector3.UP * 0.35, p + Vector3.UP * 1.3, way * 0.4, 0.2) < 1.0:
			continue
		for early: float in [1.0, 1.5, 0.6]:
			sim.restore(fresh)
			sim.reset(p, way, V)
			sim.events.clear()
			inp.clear()
			sim._in = inp
			var t_pop := maxf(0.05, (d - early) / V)
			var tt := 0.0
			var on := false
			var off := ""
			var dur := 0.0
			while tt < 2.0 and off == "":
				inp.pop = tt < t_pop and tt > t_pop - 0.3
				inp.lock = tt >= t_pop + 0.02
				sim.tick(inp, DT)
				tt += DT
				for e in sim.events:
					match e.e:
						"wall":
							on = true
						"wall_end":
							dur = e.dur
							off = e.why
						"bail":
							off = e.get("why", "fell")
				sim.events.clear()
			if on and dur > 0.15:
				return {"ok": true, "why": off, "dur": dur}
			r.why = "no wallride" if off == "" else ("short, " if on else "") + off
	return r
