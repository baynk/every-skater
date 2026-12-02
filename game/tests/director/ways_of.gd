extends SceneTree
## What ways are known onto things: a line for every obstacle (how many of each kind), or every way onto the ones named.
##   godot --headless --path SNAP -s res://tests/director/ways_of.gd -- [--cache DIR] [--routes ABS.json] [NAME ...]
## --routes: every goal of every route with the ways there are onto it, and a word where there is none.

const World := preload("res://tests/prove/lib/world.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var cache := ""
	var routes := ""
	var names: Array = []
	var i := 0
	while i < args.size():
		if args[i] == "--cache":
			cache = args[i + 1]
			i += 1
		elif args[i] == "--routes":
			routes = args[i + 1]
			i += 1
		else:
			names.append(args[i])
		i += 1
	var w = World.new()
	w.load_dir(root, "res://level/")
	await physics_frame
	await physics_frame
	w.ready()
	var pl := Places.new()
	pl.setup_kept(w, cache)
	for a: String in names:
		var ids: Array = pl.ways_of(a)
		print("%s: %d ways" % [a, ids.size()])
		for id: int in ids:
			var e: Dictionary = pl.entries[id]
			print("   %s at (%.1f,%.2f,%.1f) d (%.2f,%.2f) from (%.1f,%.2f,%.1f) gate (%.1f,%.2f,%.1f) take %.2f run %.2f h %.2f" % [e.how, e.at.x, e.at.y, e.at.z, e.d.x, e.d.z, e.from.x, e.from.y, e.from.z, e.gate.x, e.gate.y, e.gate.z, e.take, e.run, e.get("h", 0.0)])
	if names.is_empty() and routes == "":
		var all := {}
		for e: Dictionary in pl.entries:
			var n := pl.name_of(int(e.group))
			if not all.has(n):
				all[n] = {}
			all[n][e.how] = int(all[n].get(e.how, 0)) + 1
		var keys := all.keys()
		keys.sort()
		for k: String in keys:
			print("%-32s %s" % [k, all[k]])
	if routes != "":
		for r: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(routes)):
			for g: Dictionary in r.goals:
				if g.has("spot"):
					var n := {}
					for id: int in pl.ways_of(g.spot):
						var e: Dictionary = pl.entries[id]
						n[e.how] = int(n.get(e.how, 0)) + 1
					var want: String = g.get("kind", "")
					var can := {"grind": ["grind", "pad"], "air": ["lip", "up", "gap", "over"], "wall": ["wall"], "manual": ["pad", "up"], "": n.keys()}
					var ok := false
					for k: String in n:
						ok = ok or k in can.get(want, [])
					print("%-10s %-30s %-7s %s%s" % [r.name, g.spot, want, n, "" if ok else "   NO WAY"])
	quit(0)
