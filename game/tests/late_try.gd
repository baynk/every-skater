extends SceneTree
## Kept flicks in the place itself (main, Nov 29: a kept flick may never cause a fall that was not there without it; count it over 300 presses).
## Each: from a place and a heading of the place, a roll and an ollie (or more), FLIP pressed within the last 0.12 s before the wheels are down where the hands' layer keeps it; the same hands with
## the layer and without it, and nothing more pressed for 1.5 s after it. What counts: he falls with it, and not without it.
##   godot --headless --fixed-fps 60 --path game -s res://tests/late_try.gd -- [--n 300] [--seed 1] [--out FILE.json] [--shard 0/2]
const DT := 1.0 / 120.0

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
	lv.visuals = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	var sh := _arg("--shard", "0/1").split("/")
	var want := int(_arg("--n", "300"))
	var t0 := Time.get_ticks_msec()
	var most := float(_arg("--secs", "130")) * 1000.0
	var a := AimHelp.new()
	a.setup(sim)
	var rows := []
	var n := {"tries": 0, "kept": 0, "given": 0, "fell with it alone": 0, "fell without it alone": 0, "fell both": 0, "flip and catch with it": 0, "flip and catch without it": 0, "left alone": 0}
	var why := {}
	var k := int(sh[0]) - int(sh[1])
	while int(n.kept) < want and Time.get_ticks_msec() - t0 < most:
		k += int(sh[1])
		n.tries += 1
		var rng := RandomNumberGenerator.new()
		rng.seed = int(_arg("--seed", "1")) * 100003 + k
		var sp: Dictionary = lv.meta.spawns[rng.randi() % lv.meta.spawns.size()]
		var d := Vector3(sp.dir[0], sp.dir[1], sp.dir[2]).rotated(Vector3.UP, rng.randf() * TAU)
		var v := rng.randf_range(3.0, 8.0)
		var pop_at := rng.randi_range(20, 200)
		var pop_for := rng.randi_range(6, 60)
		var before := rng.randi_range(1, 13) * DT
		var sx: float = [0.0, 0.0, 1.0, -1.0][rng.randi() % 4]
		var sy: float = [0.0, 0.0, 1.0, -1.0][rng.randi() % 4]
		var turn: float = [0.0, 0.0, 0.0, 0.6, -0.6][rng.randi() % 5]
		# where is it pressed? (the run without it, to find that)
		var got := []
		for helped: bool in [false, true]:
			sim.reset(Vector3(sp.pos[0], sp.pos[1], sp.pos[2]), d, v, k + 1)
			sim.events.clear()
			a.reset()
			var press := -1
			var r := {"bail": "", "bail_t": -1, "flip": 0, "catch": 0, "press": -1, "kept": false, "gave": -1, "pos": Vector3.ZERO, "ev": []}
			for i in 620:
				var inp := SimInput.new()
				inp.pop = i >= pop_at and i < pop_at + pop_for
				inp.x = turn if i < pop_at else 0.0
				if press < 0 and i > pop_at and sim.state == SkaterSim.S.AIR and sim.vel.y < 0.0 and sim.land_known and sim.land_t <= before and sim.flip_id == "":
					press = i
					r.press = i
					r.pos = sim.pos
				if press >= 0 and i - press < 6:
					inp.flip = true
					inp.x = sx
					inp.y = sy
				if helped:
					var gave: int = a.f_gave
					a.flick(inp)
					r.kept = r.kept or a.f_kept
					if a.f_gave > gave: r.gave = i
				sim.tick(inp, DT)
				for e in sim.events:
					if e.e in ["flip", "catch", "land", "bail", "pop", "roll_off", "hop", "lock"] and r.press >= 0 and r.ev.size() < 14: r.ev.append("%d %s %s" % [i - r.press, e.e, e.get("why", e.get("id", ""))])
					if r.press >= 0:
						r.flip += int(e.e == "flip")
						r["catch"] += int(e.e == "catch")
					if e.e == "bail" and r.bail == "":
						r.bail = e.why
						r.bail_t = i
				sim.events.clear()
				if sim.state == SkaterSim.S.BAIL or press >= 0 and i > press + 190: break
			got.append(r)
			if not helped and (r.press < 0): break
		if got.size() < 2 or not got[1].kept:
			n["left alone"] += int(got.size() == 2)
			continue
		n.kept += 1
		n.given += int(got[1].gave >= 0)
		n["flip and catch with it"] += int(got[1].flip > 0 and got[1]["catch"] > 0 and got[1].bail == "")
		n["flip and catch without it"] += int(got[0].flip > 0 and got[0]["catch"] > 0 and got[0].bail == "")
		var w: bool = got[1].bail != ""
		var o: bool = got[0].bail != ""
		if w and o: n["fell both"] += 1
		elif o: n["fell without it alone"] += 1
		elif w:
			n["fell with it alone"] += 1
			why[got[1].bail] = int(why.get(got[1].bail, 0)) + 1
			rows.append({"k": k, "spawn": sp.name, "press": got[1].press, "pos": [got[1].pos.x, got[1].pos.y, got[1].pos.z], "gave": got[1].gave - got[1].press, "bail": got[1].bail, "after": got[1].bail_t - got[1].press, "with": got[1].ev, "without": got[0].ev})
	print(JSON.stringify(n))
	print(JSON.stringify(why))
	for r: Dictionary in rows.slice(0, 12): print(JSON.stringify(r))
	if _arg("--out", "") != "":
		var f := FileAccess.open(_arg("--out", ""), FileAccess.WRITE)
		f.store_string(JSON.stringify({"n": n, "why": why, "rows": rows}))
	quit(0)
