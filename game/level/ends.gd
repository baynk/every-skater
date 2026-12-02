extends SceneTree
## Grinds every edge to its end with the real simulation, both ways and at three speeds, and looks at what comes then:
## nothing may stop or throw the skater while he grinds or within 1.5 m of the end.
##   godot --headless --path game -s res://level/ends.gd -- [--out=ABS_DIR] [--only=Name] [--speeds=3.5,6,9] [--level=DIR] [--trace]
##
## Every run comes down on the edge from 10 cm above it, at most 3 m before the end, with LOCK held, and after that only
## keeps its balance. An edge that carries on in another is followed to the last one. Losing one's balance or speed
## on the way is nobody's fault; falling, stumbling or being left with less than a third of the speed is (what is spent
## on rolling uphill is added back; who arrives with less than 2 m/s has run out of speed).

const DT := 1.0 / 120.0
const ROOM := 1.5
const SPEEDS := "3.5,6,9"
const KEEP := 0.33

var lv: Level
var sim := SkaterSim.new()
var inp := SimInput.new()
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
	sim.setup(WorldQuery.new(lv.get_world_3d()), lv.edges)
	sim.stay_down = true
	fresh = sim.save()
	var text := PackedStringArray()
	var out: Array = []
	var speeds := (opt.get("speeds", SPEEDS) as String).split_floats(",")
	var n := {"runs": 0, "locked": 0, "well": 0, "slow": 0, "balance": 0, "bad": 0}
	var not_locked := {}
	var bad := {}
	for P in lv.edges.polys:
		if P.closed or (opt.has("only") and not P.name.begins_with(opt.only)):
			continue
		for dirn: int in [1, -1]:
			for v: float in speeds:
				var r := _run(P, dirn, v)
				n.runs += 1
				if opt.has("trace"):
					print(r)
				if r.how == "not locked":
					not_locked[P.name] = not_locked.get(P.name, 0) + 1
					continue
				n.locked += 1
				n[r.how] += 1
				if r.how == "bad":
					if not bad.has(P.name):
						bad[P.name] = []
					bad[P.name].append(r)
					out.append(r)
	var keys := bad.keys()
	keys.sort_custom(func(a, b): return bad[a].size() > bad[b].size())
	text.append("ENDS: %d grinds started, %d locked: %d ended well, %d ran out of speed first, %d lost their balance, %d met something while grinding or within %.1f m of the end" % [n.runs, n.locked, n.well, n.slow, n.balance, n.bad, ROOM])
	for k in keys:
		text.append("  %3d  %s" % [bad[k].size(), k])
		for r in bad[k].slice(0, 4):
			text.append("         %s" % r.say)
	if not not_locked.is_empty():
		text.append("not locked: %s" % not_locked)
	for s in text:
		print(s)
	var dir: String = opt.get("out", ProjectSettings.globalize_path("res://").path_join("../work/level"))
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(dir.path_join("ends.txt"), FileAccess.WRITE).store_string("\n".join(text) + "\n")
	FileAccess.open(dir.path_join("ends.json"), FileAccess.WRITE).store_string(JSON.stringify(out, "\t"))
	quit(0 if out.is_empty() else 1)


func _plan(p: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [p.x, -p.z, p.y]


func _run(P: EdgeSet.Poly, dirn: int, v: float) -> Dictionary:
	var L := P.length
	var s := maxf(L - 3.0, L * 0.25) if dirn > 0 else minf(3.0, L * 0.75)
	var at: Array = lv.edges.at(P.id, s)
	var tan: Vector3 = at[1] * dirn
	var side := tan.cross(Vector3.UP).normalized()
	var vup := side.cross(tan).normalized()
	sim.restore(fresh)
	sim.reset(at[0], Vector3(tan.x, 0, tan.z).normalized(), 0.0, 1 + P.id)
	var vel := tan * v - vup * 1.6
	sim.pos = at[0] - vel * 0.06                     # on the line 0.06 s from now
	sim.up = vup
	sim.fwd = tan
	sim.vel = vel
	sim.surf = "concrete"
	sim.surf_group = 0
	sim._in = inp
	inp.clear()
	sim._to_air("pop")
	sim.events.clear()
	inp.lock = true
	var r := {"edge": P.id, "name": P.name, "dir": dirn, "v": v, "how": "not locked", "say": ""}
	var ended := Vector3.INF
	var way := Vector3.ZERO
	var before := 0.0
	var t := 0.0
	var since := 0.0
	var last := P.name
	while t < 20.0:
		if sim.state == SkaterSim.S.GRIND:
			inp.lock = false
			inp.x = clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1.0, 1.0)
		else:
			inp.x = 0.0
		sim.tick(inp, DT)
		t += DT
		for e in sim.events:
			var d := Vector2(sim.pos.x - ended.x, sim.pos.z - ended.z).length() if ended != Vector3.INF else 0.0
			var where := "on " + last if ended == Vector3.INF else "%.2f m after the end of %s" % [d, last]
			match e.e:
				"lock":
					if ended == Vector3.INF:
						r.how = "well"
				"grind_on":
					last = lv.edges.polys[e.poly].name
				"grind_end":
					if e.why == "blocked":
						return _bad(r, "at %.1f m/s: blocked %s at %s" % [v, where, _plan(sim.pos)])
					if e.why == "slow":
						r.how = "slow"
						return _done(r)
					ended = sim.pos
					way = Vector3(sim.vel.x, 0, sim.vel.z)
					before = way.length()
					way = way.normalized()
				"bail":
					if r.how == "not locked":
						return _done(r)
					if e.get("why", "").begins_with("Fell off"):
						r.how = "balance"
						return _done(r)
					return _bad(r, "at %.1f m/s: %s %s at %s" % [v, e.get("why", "fell"), where, _plan(sim.pos)])
				"stumble":
					if ended != Vector3.INF and e.get("why", "") != "Sketchy":
						return _bad(r, "at %.1f m/s: stumble (%s) %s at %s" % [v, e.get("why", ""), where, _plan(sim.pos)])
		sim.events.clear()
		if r.how == "not locked" and t > 0.4:
			return _done(r)
		if ended != Vector3.INF:
			since += DT
			var go := Vector3(sim.vel.x, 0, sim.vel.z).dot(way)
			var d := Vector2(sim.pos.x - ended.x, sim.pos.z - ended.z).length()
			var kept := sqrt(go * go + 2.0 * SkaterSim.G * maxf(0.0, sim.pos.y - ended.y))
			if before > 2.0 and kept < KEEP * before:
				return _bad(r, "at %.1f m/s: from %.1f to %.1f m/s %.2f m after the end of %s at %s" % [v, before, go, d, last, _plan(sim.pos)])
			if d > ROOM or since > 1.0 or go <= 0.0:            # (he rolls back down what he rolled up)
				return _done(r)
	return _done(r)


func _bad(r: Dictionary, say: String) -> Dictionary:
	r.how = "bad"
	r.say = say
	return _done(r)


func _done(r: Dictionary) -> Dictionary:
	sim.events.clear()
	return r
