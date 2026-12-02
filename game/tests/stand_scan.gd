extends SceneTree
## Which kept tapes pass through a braked standstill (and are, since Nov 28, another run from there)?
##   python3 rounds/02/play/stand/collect.py FILE.jsonl
##   godot --headless --path game -s res://tests/stand_scan.gd -- --in FILE.jsonl --shard 0/2 [--secs 120]
## Each is played in the level; a line for each that stands anywhere: how often, when first, for how long in all, how much of it is in the stand
## with a key held that would have pushed. A tape that never stands and whose "stand_keep" never comes on is the run it was before.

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
	var sh := _arg("--shard", "0/1").split("/")
	var most := float(_arg("--secs", "135")) * 1000.0
	var t0 := Time.get_ticks_msec()
	var lines := FileAccess.get_file_as_string(_arg("--in", "")).split("\n", false)
	var by := {}
	var left := 0
	for li in lines.size():
		if li % int(sh[1]) != int(sh[0]):
			continue
		if Time.get_ticks_msec() - t0 > most:
			left += 1
			continue
		var d: Dictionary = JSON.parse_string(lines[li])
		var buf := Marshalls.base64_to_raw(d.tape)
		var sim := SkaterSim.new()
		sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
		sim.water = lv.meta.get("water", [])
		var at: Dictionary = d.start
		sim.reset(Vector3(at.pos[0], at.pos[1], at.pos[2]), Vector3(at.dir[0], at.dir[1], at.dir[2]), float(at.get("speed", 0.0)), int(at.get("seed", 1)))
		if at.get("vars") is Dictionary:
			for k: String in at.vars:
				var v: Variant = at.vars[k]
				var old: Variant = sim.get(k)
				if old is Vector3 and v is Array:
					sim.set(k, Vector3(v[0], v[1], v[2]))
				elif old != null:
					sim.set(k, v)
		var downs: Array = d.downs if d.get("downs") is Array else []
		var down_i := 0
		sim.waits = d.get("downs") is Array
		var inp := SimInput.new()
		var n := 0
		var first := -1.0
		var ticks := 0
		var keeps := 0
		for i in buf.size() / 3:
			Session.unpack(buf, 3 * i, inp)
			if sim.waits and sim.state == SkaterSim.S.BAIL:
				var up: Array = downs[down_i] if down_i < downs.size() else []
				sim.is_up = not up.is_empty() and i + 1 >= int(up[0])
				sim.lies_at = Vector3(int(up[1]) / 1000.0, int(up[2]) / 1000.0, int(up[3]) / 1000.0) if up.size() >= 4 else Vector3.INF
				sim.lies_dir = Vector3(sin(int(up[4]) / 1000.0), 0, cos(int(up[4]) / 1000.0)) if up.size() >= 5 and int(up[4]) != Session.NO_WAY else Vector3.ZERO
				sim.lies_still = up.size() >= 6
				sim.taped = true
			sim.tick(inp, 1.0 / 120.0)
			for e in sim.events:
				if e.e == "respawn":
					down_i += 1
				elif e.e == "stand":
					n += 1
					if first < 0.0:
						first = i / 120.0
			sim.events.clear()
			ticks += int(sim.stands)
			keeps += int(sim.stand_keep)
		if not by.has(d.group):
			by[d.group] = [0, 0]
		by[d.group][0] += 1
		if n > 0 or keeps > 0:
			by[d.group][1] += 1
			print("STANDS %d times, first at %.2f s of %.1f, %.1f s in all (and %.1f s in which he means to): %s | %s" % [n, first, buf.size() / 360.0, ticks / 120.0, keeps / 120.0, d.group, d.key])
	for g: String in by:
		print("SUM %4d played, %3d of them stand: %s" % [by[g][0], by[g][1], g])
	print("left out for the time: %d" % left)
	quit(0)
