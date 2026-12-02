extends SceneTree
## Every tape of a list played on this simulation: what comes of it as one md5 a tape (every tick's place, speed and state), for seeing which runs another simulation makes otherwise.
##   python3 rounds/02/play/drop/collect.py FILE.jsonl
##   godot --headless --path game -s res://tests/run_md5.gd -- --in FILE.jsonl --out FILE.json --shard 0/2 [--secs 130]
## A row: {group, key, md5, ticks, drops: [[tick, askew (degrees of the way across against straight at the edge), speed]]}.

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
	var most := float(_arg("--secs", "130")) * 1000.0
	var t0 := Time.get_ticks_msec()
	var lines := FileAccess.get_file_as_string(_arg("--in", "")).split("\n", false)
	var out := []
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
				if old is Vector3 and v is Array: sim.set(k, Vector3(v[0], v[1], v[2]))
				elif old != null: sim.set(k, v)
		var downs: Array = d.downs if d.get("downs") is Array else []
		var down_i := 0
		sim.waits = d.get("downs") is Array
		var inp := SimInput.new()
		var h := HashingContext.new()
		h.start(HashingContext.HASH_MD5)
		var drops := []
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
				if e.e == "respawn": down_i += 1
				elif e.e == "drop_in":
					var out_h := Vector3(sim.drop_u.x, 0, sim.drop_u.z).normalized()
					var d_h := Vector3(sim.drop_d.x, 0, sim.drop_d.z).normalized()
					drops.append([i, snappedf(rad_to_deg(acos(clampf(d_h.dot(out_h), -1.0, 1.0))), 0.1), snappedf(sim.drop_v, 0.01), snappedf(rad_to_deg(sim.drop_d.angle_to(sim.drop_f)), 0.1)])
			sim.events.clear()
			h.update(var_to_bytes([sim.pos, sim.vel, sim.state]))
		out.append({"group": d.group, "key": d.key, "md5": h.finish().hex_encode(), "ticks": buf.size() / 3, "drops": drops})
	var f := FileAccess.open(_arg("--out", ""), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("played %d, left out for the time %d" % [out.size(), left])
	quit(0)
