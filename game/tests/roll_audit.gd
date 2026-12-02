extends SceneTree
## What happens to somebody who only pushes: nothing should be scored, no grind locked, no gap ticked.
##   godot --headless --path game -s res://tests/roll_audit.gd -- [--heads 8] [--secs 30] [--steer] [--json ABS.json]
## From every start of the level, in several directions, with PUSH held and nothing else. --steer adds gentle steering, which is
## still riding and not skating. Written before the score was mended: the first critic was paid 5,611 for rolling down stairs.

var out: Array = []
var tricks := {}
var hops: Array = []
var locks: Array = []
var why_end := {}
var total := 0


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


func _run() -> void:
	await process_frame
	var lv := Level.new()
	lv.auto_load = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var wq := WorldQuery.new(root.get_world_3d())
	var heads := int(_arg("--heads", "8"))
	var secs := float(_arg("--secs", "30"))
	var steer := "--steer" in OS.get_cmdline_user_args()
	var rng := RandomNumberGenerator.new()
	var names := {}
	for g in lv.meta.get("obstacles", []):
		names[int(g.get("id", 0))] = g.get("name", "")
	var runs := 0
	var only := _arg("--only", "")       # "start head": that run alone, its last events told when something is paid
	for s: Dictionary in lv.meta.spawns:
		for h in heads:
			if only != "" and only != "%s %d" % [s.id, h]:
				continue
			runs += 1
			var last: Array = []
			rng.seed = hash(s.id) + h * 131
			var sim := SkaterSim.new()
			sim.setup(wq, lv.edges)
			var yaw := TAU * h / heads
			sim.reset(Vector3(s.pos[0], s.pos[1], s.pos[2]), Vector3(sin(yaw), 0, cos(yaw)), 5.0, 7)
			var sc := LineScore.new()
			sc.setup(sim, lv.meta)
			sc.start(120.0)
			var inp := SimInput.new()
			var x := 0.0
			var rest := 0.0
			var marks: Array = []
			for i in int(secs * 120.0):
				inp.push = true
				if steer:
					rest -= 1.0 / 120.0
					if rest <= 0.0:
						rest = rng.randf_range(0.5, 2.0)
						x = rng.randf_range(-0.8, 0.8) if rng.randf() < 0.6 else 0.0
					inp.x = x
				sim.tick(inp, 1.0 / 120.0)
				for e in sim.events:
					sc.on_event(e)
					if only != "":
						last.append("%.2f %s %s  in: x %.2f  v %s up.y %.2f auto %s spin %.0f hold %s" % [i / 120.0, e.e, JSON.stringify(e).left(260), inp.x, _v(sim.vel), sim.up.y, sim.auto_turn, sim.spin_total, sim.spin_hold])
					match e.e:
						"lock":
							locks.append([_v(sim.pos), e.type, s.id, h, snappedf(sim.vel.length(), 0.1), e.get("ground", false)])
						"hop":
							hops.append([_v(sim.pos), snappedf(float(e.h), 0.01), s.id, h, snappedf(sim.vel.length(), 0.1)])
						"wall":
							marks.append(["wall", _v(sim.pos)])
						"stumble", "bail":
							why_end[e.e + ": " + String(e.get("why", ""))] = int(why_end.get(e.e + ": " + String(e.get("why", "")), 0)) + 1
				sim.events.clear()
				sc.tick(1.0 / 120.0)
				for f in sc.feed:
					if f.k == "trick" or f.k == "gap":
						var k := "%s %s" % [f.k, f.name]
						if not tricks.has(k):
							tricks[k] = [0, 0, [], s.id, h]
						tricks[k][0] += 1
						tricks[k][1] += int(f.get("pts", 0))
						if only != "":
							print("\n".join(last.slice(-5)))
							print("  >>> ", f)
						if tricks[k][2].is_empty():
							tricks[k][2] = _v(sim.pos)
				sc.feed.clear()
				if sim.state == SkaterSim.S.BAIL:
					sim.respawn()
					sim.events.clear()
			sc.bank()
			total += sc.total
			out.append({"start": s.id, "head": h, "total": sc.total, "best": int(sc.best.get("value", 0))})
	out.sort_custom(func(a, b): return a.total > b.total)
	print("%d runs of %.0f s, PUSH only%s: %d points in all; worst run %d" % [runs, secs, " and gentle steering" if steer else "", total, out[0].total])
	for o in out.slice(0, 6):
		print("   %s head %d: %d (best line %d)" % [o.start, o.head, o.total, o.best])
	var ks := tricks.keys()
	ks.sort_custom(func(a, b): return tricks[a][1] > tricks[b][1])
	for k in ks.slice(0, 40):
		print("   %4d x %-44s %6d points, first at %s (%s head %d)" % [tricks[k][0], k, tricks[k][1], tricks[k][2], tricks[k][3], tricks[k][4]])
	print("%d locks, %d hops; %s" % [locks.size(), hops.size(), why_end])
	var by := {}
	for l in locks:
		var k := "%s %s" % [l[1], "from the ground" if l[5] else "from the air"]
		by[k] = int(by.get(k, 0)) + 1
	print("   locks: ", by)
	for l in locks.slice(0, 12):
		print("      ", l)
	var hh := {}
	for q in hops:
		var k := "%.2f" % (snappedf(q[1], 0.02))
		hh[k] = int(hh.get(k, 0)) + 1
	print("   hops by height: ", hh)
	var js := _arg("--json", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"runs": out, "tricks": tricks, "locks": locks, "hops": hops, "ends": why_end, "total": total}, " "))
		fa.close()
	quit(0)
