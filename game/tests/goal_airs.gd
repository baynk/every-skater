extends SceneTree
## Can the goals that ask for metres over a wall be done, by whom, how often? From every deck of the district into the bowl, at so many places of every rim, so fast, so far
## turned; POP held in the bowl and let go at the lip (bowl_try.gd), a grab while he is up; every air is counted as the goal counts it (Atlas.over of what he left).
##   godot --headless --fixed-fps 60 --path game -s res://tests/goal_airs.gd -- [--json ABS] [--zone basin]
## --slop 0.1: POP is let go of up to so many seconds before the moment that is best, another one every time (somebody who sees the lip come and is not exact).
## "floor": from rest on the floor 8, 12 and 16 m before the wall, PUSH held. "pushed": what he has after three pushes on the deck, "rolled": what a beginner rolls in with. (Straight lines into it: how well somebody who steers does is more.)

const DT := 1.0 / 120.0
const BowlTry := preload("res://tests/bowl_try.gd")
var slop := 0.0
var rng := RandomNumberGenerator.new()

const SPEEDS := {"rolled": 4.5, "pushed": 6.5}
const GOALS := [["basin_air", "basin", "", 2.0, false], ["basin_high", "basin", "Basin East Wall", 2.5, true], ["hall_air", "hall", "Pit Two", 3.0, false]]


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var lv := Level.new()
	lv.auto_load = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var wq := WorldQuery.new(root.get_world_3d())
	var atlas := Atlas.new()
	atlas.setup(lv.meta, lv.edges)
	var sim := SkaterSim.new()
	sim.setup(wq, lv.edges)
	sim.water = lv.meta.get("water", [])
	var only := _arg("--zone", "")
	slop = float(_arg("--slop", "0"))
	rng.seed = 7
	var rows: Array = []
	var starts := {}
	for P in lv.edges.polys:
		if P.kind != "coping" or P.length < 2.5 or not atlas.groups.has(P.group):
			continue
		var zone: String = atlas.groups[P.group].zone
		if not zone in ["basin", "hall"] or only != "" and zone != only:
			continue
		for k in maxi(1, mini(6, int(P.length / 2.0))):
			var s: float = P.length * (k + 0.5) / maxi(1, mini(6, int(P.length / 2.0)))
			var c: Vector3 = lv.edges.at(P.id, s)[0]
			var o: Vector3 = P.out_at(s)
			if o.length() < 0.5 or not BowlTry._floor(wq, c, o).is_finite():
				continue
			for far: float in [8.0, 12.0, 16.0]:
				var q := c + o * far
				if wq.ray(q + Vector3.UP * 0.3, q - Vector3.UP * 4.5) and wq.hit_n.y > 0.98 and c.y - wq.hit_pos.y > 1.0:
					var foot := wq.hit_pos
					if wq.ray(foot + Vector3.UP * 0.6, Vector3(c.x, foot.y + 0.6, c.z) + o * 1.4):
						continue
					for turn: float in [-12.0, 0.0, 12.0]:
						starts[zone + " floor"] = int(starts.get(zone + " floor", 0)) + 1
						for a: Dictionary in _go(sim, atlas, c, -o.rotated(Vector3.UP, deg_to_rad(turn)), 0.0, true, foot):
							a.merge({"in": P.name, "how": "floor", "turn": turn, "zone": zone})
							rows.append(a)
			if not (wq.ray(c - o * 1.4 + Vector3.UP * 0.5, c - o * 1.4 - Vector3.UP * 0.5) and wq.hit_n.y > 0.97 and absf(wq.hit_pos.y - c.y) < 0.12):
				continue
			var deck := wq.hit_pos
			for how: String in SPEEDS:
				for turn: float in [-30.0, -15.0, 0.0, 15.0, 30.0]:
					starts[zone + " " + how] = int(starts.get(zone + " " + how, 0)) + 1
					for a: Dictionary in _go(sim, atlas, deck, o.rotated(Vector3.UP, deg_to_rad(turn)), SPEEDS[how], how == "pushed"):
						a.merge({"in": P.name, "how": how, "turn": turn, "zone": zone})
						rows.append(a)
	for g: Array in GOALS:
		if only != "" and g[1] != only:
			continue
		for how: String in SPEEDS.keys() + ["floor"]:
			var fit := rows.filter(func(r): return r.how == how and r.zone == g[1] and (g[2] == "" or r.off == g[2]) and r.kind in ["quarter", "hip", "bowl"])
			var done := fit.filter(func(r): return r.m >= g[3] and (not g[4] or r.grab != ""))
			var h: Array = fit.map(func(r): return r.m)
			h.sort()
			print("%-11s %s %.1f m%s, %s in: %d airs from %d ways in; done by %d of them; heights: middle %.2f, best tenth %.2f, most %.2f; from which rims %s" % [g[0], g[2] if g[2] != "" else g[1], g[3], " with a grab" if g[4] else "", how,
				fit.size(), starts.get(g[1] + " " + how, 0), done.size(), h[h.size() / 2] if not h.is_empty() else 0.0, h[int(h.size() * 0.9)] if not h.is_empty() else 0.0, h[-1] if not h.is_empty() else 0.0, _count(done)])
	var f := _arg("--json", "")
	if f != "":
		var fa := FileAccess.open(f, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"starts": starts, "airs": rows}))
		fa.close()
	quit(0)


func _count(l: Array) -> Dictionary:
	var d := {}
	for r in l:
		d[r["in"]] = int(d.get(r["in"], 0)) + 1
	return d


## `floor_`: from rest on the floor there, PUSH held until the wall begins.
func _go(sim: SkaterSim, atlas: Atlas, deck: Vector3, way: Vector3, v: float, grabs: bool, floor_ := Vector3.INF) -> Array:
	sim.reset(floor_ if floor_.is_finite() else deck, way, v, 5)
	if not floor_.is_finite():
		sim.push_rest = 99.0
	var inp := SimInput.new()
	var out: Array = []
	var off := 0
	var grab := ""
	var early := rng.randf_range(0.0, slop)
	for i in int(14.0 / DT):
		if i % 2 == 0:
			inp.grab = grabs and sim.state == SkaterSim.S.AIR and sim.air_t > 0.12 and sim.pos.y > deck.y - 2.0 and sim.vel.y > -2.5
			inp.push = floor_.is_finite() and out.is_empty() and sim.state == SkaterSim.S.RIDE and sim.up.y > 0.985
			inp.y = 1.0 if inp.push else 0.0
			if inp.push:
				inp.pop = false
			elif sim.state == SkaterSim.S.RIDE:
				inp.pop = sim.pos.y < deck.y - 0.15 and BowlTry._to_lip(sim) > 0.025 + early
			elif sim.state == SkaterSim.S.AIR:
				inp.pop = false
		sim.tick(inp, DT)
		for e in sim.events:
			match e.e:
				"air":
					off = int(e.get("group", 0))
					grab = ""
					early = rng.randf_range(0.0, slop)
				"grab":
					grab = String(e.id)
				"land":
					if i > 60 and atlas.groups.has(off):
						var m := atlas.over(off, e)
						if m > 0.3:
							out.append({"off": atlas.groups[off].name, "kind": atlas.groups[off].kind, "m": snappedf(m, 0.01), "grab": grab, "n": out.size() + 1})
		sim.events.clear()
		if sim.state == SkaterSim.S.BAIL or out.size() >= 5:
			break
	return out
