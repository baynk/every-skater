extends SceneTree
## Is what is seen what is solid? Takes the picture as the game draws it (art/world/world.res and art/props/props.res; what is
## drawn near by) and the collision of the level, and looks, within reach of somebody who rides, for what is solid and not
## drawn (invisible walls), for what is drawn and not solid (ridden through), and for lines that can be ground and are drawn
## somewhere else. See lib/drawn.gd.
##   godot --headless --path game -s res://tests/prove/prove_drawn.gd [-- --out DIR] [--level DIR] [--step 0.18]
## Writes DIR/drawn_<level>_<picture>_v<checks>.json and .txt (default research/prove). About three minutes. No screen needed.

const World := preload("res://tests/prove/lib/world.gd")
const Drawn := preload("res://tests/prove/lib/drawn.gd")
const Watch := preload("res://tests/prove/lib/watch.gd")

const FILES := ["res://art/world/world.res", "res://art/props/props.res"]
const APART := 2.0                      # faults of one thing closer than this are one place

var opt := {"out": "", "level": "res://level/", "step": "0.18"}
var watch := Watch.new()


func _initialize() -> void:
	OS.add_logger(watch)
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < args.size():
		opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	if opt.out == "":
		opt.out = ProjectSettings.globalize_path("res://").path_join("../research/prove").simplify_path()
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var w = World.new()
	w.load_dir(root, opt.level)
	var d := Drawn.new()
	for k in load("res://src/art/materials.gd").PLANTS:
		d.plants[k] = true
	d.setup(w, Drawn.read(), root)
	await physics_frame
	await physics_frame
	w.ready()
	d.ready()
	var n := 0
	for p: Dictionary in d.parts:
		n += p.tris.size() / 3
	var pic := ""
	for f: String in FILES:
		pic += FileAccess.get_md5(f)
	var a := d.solid_not_drawn(float(opt.step))
	var b := d.drawn_not_solid(float(opt.step))
	var e := d.lines_not_drawn()
	var res := {"level": w.key, "picture": pic.md5_text().substr(0, 8), "step": float(opt.step), "solid_triangles": w.tris.size() / 3, "drawn_triangles": n,
		"solid": {"samples": a.samples, "faults": groups(a.bad)}, "drawn": {"samples": b.samples, "soft": b.soft, "faults": groups(b.bad)},
		"lines": {"points": e.points, "lines": e.lines, "off": e.off, "most": e.most, "faults": groups(e.bad)},
		"errors": watch.errors, "secs": snappedf((Time.get_ticks_msec() - t0) / 1000.0, 0.1), "made": Time.get_datetime_string_from_system()}
	# (every picture and every kind of looking at it has a report of its own)
	var v := (FileAccess.get_md5("res://tests/prove/lib/drawn.gd") + FileAccess.get_md5("res://tests/prove/lib/world.gd")).md5_text().substr(0, 4)
	var to := String(opt.out).path_join("drawn_%s_%s_v%s" % [w.key, res.picture, v])
	var f := FileAccess.open(to + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(res, " "))
	f.close()
	var text := tell(res)
	f = FileAccess.open(to + ".txt", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print(text)
	quit(0)


## Faults of the same thing near each other put together: {who, places: [{n, m2, off, high [from, to], at}]}, the biggest first.
static func groups(bad: Array) -> Array:
	var by := {}
	for q: Dictionary in bad:
		if not by.has(q.who):
			by[q.who] = []
		var g := {}
		for o: Dictionary in by[q.who]:
			if o.at.distance_to(q.p) < APART:
				g = o
				break
		if g.is_empty():
			g = {"n": 0, "m2": 0.0, "off": 0.0, "low": 9.0, "high": -9.0, "at": q.p, "worst": q.p}
			by[q.who].append(g)
		g.n += 1
		g.m2 += float(q.m2)
		g.low = minf(g.low, q.high)
		g.high = maxf(g.high, q.high)
		if float(q.off) > g.off:
			g.off = float(q.off)
			g.worst = q.p
	var out: Array = []
	for who: String in by:
		var places: Array = by[who]
		places.sort_custom(func(x, y): return x.m2 > y.m2)
		var m2 := 0.0
		var most := 0.0
		for g: Dictionary in places:
			m2 += g.m2
			most = maxf(most, g.off)
			for k: String in ["m2", "off", "low", "high"]:
				g[k] = snappedf(g[k], 0.001)
			for k: String in ["at", "worst"]:
				g[k] = [snappedf(g[k].x, 0.01), snappedf(g[k].y, 0.01), snappedf(g[k].z, 0.01)]
		out.append({"who": who, "m2": snappedf(m2, 0.001), "off": snappedf(most, 0.001), "places": places})
	out.sort_custom(func(x, y): return x.m2 > y.m2)
	return out


static func tell(r: Dictionary) -> String:
	var t := PackedStringArray()
	t.append("SEEN AND SOLID  level %s, picture %s: %d solid triangles, %d drawn (of every placed model the nearest of its kinds); %.0f s" % [r.level, r.picture, r.solid_triangles, r.drawn_triangles, r.secs])
	t.append("within reach of somebody who rides (at most 2 m over ground that can be rolled to, not inside anything):")
	for k: String in ["solid", "drawn"]:
		t.append("%s: %d points looked at%s; things: %d" % ["solid and not drawn within 5 cm (an invisible wall)" if k == "solid" else "drawn and nothing solid within 5.6 cm (ridden through)", r[k].samples, (" (and %d of what gives way: plants, stains, water, light)" % r[k].soft) if k == "drawn" else "", r[k].faults.size()])
		for q: Dictionary in r[k].faults.slice(0, 40):
			var g: Dictionary = q.places[0]
			t.append("  %-46s %7.3f m2 in %d places, up to %.2f m off; e.g. at %s, %.2f to %.2f m over the ground" % [q.who, q.m2, q.places.size(), q.off, g.worst, g.low, g.high])
	if r.has("lines"):
		var l: Dictionary = r.lines
		t.append("lines that can be ground: %d, looked at in %d points; half of them within %.1f cm of something drawn, 95 in 100 within %.1f cm, all within %.1f cm; more than 2.5 cm off: %d" % [l.lines, l.points, 100.0 * l.off[0], 100.0 * l.off[1], 100.0 * l.most, l.faults.size()])
		for q: Dictionary in l.faults.slice(0, 40):
			t.append("  %-46s %7.2f m in %d places, up to %.3f m off; e.g. at %s" % [q.who, q.m2, q.places.size(), q.off, q.places[0].worst])
	if int(r.errors) > 0:
		t.append("errors the engine printed: %d" % r.errors)
	return "\n".join(t) + "\n"
