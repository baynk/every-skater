extends SceneTree
## The runs somebody skated, from the tapes the game kept of them (the hands as the simulation got them, and where he lay after a fall) and the keys he pressed: what keys_again.gd makes, but exact.
##   godot --headless --path game -s res://tests/tapes_again.gd -- --keys KEYS.json --runs "TAPE.json:FRAME,TAPE.json:FRAME" --out FILE        (FRAME: the picture its first two ticks belong to)
const DT := 1.0 / 120.0
var keys_at := {}
var key_frames := []


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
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
	_keys(JSON.parse_string(FileAccess.get_file_as_string(_arg("keys", ""))).events)
	var hands := []
	var snaps := {}
	for r: String in _arg("runs", "").split(",", false):
		var f0 := int(r.get_slice(":", 1))
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(r.get_slice(":", 0)))
		var buf := Marshalls.base64_to_raw(d.tape)
		var sim := SkaterSim.new()
		sim.setup(WorldQuery.new(root.get_world_3d()), lv.edges)
		sim.water = lv.meta.get("water", [])
		var at: Dictionary = d.at
		sim.reset(Vector3(at.pos[0], at.pos[1], at.pos[2]), Vector3(at.dir[0], at.dir[1], at.dir[2]), float(at.get("speed", 0.0)), int(at.get("seed", 1)))
		var downs: Array = d.get("downs", [])
		var down_i := 0
		sim.waits = true
		var inp := SimInput.new()
		for i in buf.size() / 3:
			Session.unpack(buf, 3 * i, inp)
			sim.own_push = not Session.coasts(buf, 3 * i)
			if sim.state == SkaterSim.S.BAIL:
				var up: Array = downs[down_i] if down_i < downs.size() else []
				sim.is_up = not up.is_empty() and i + 1 >= int(up[0])
				sim.lies_at = Vector3(int(up[1]) / 1000.0, int(up[2]) / 1000.0, int(up[3]) / 1000.0) if up.size() >= 4 else Vector3.INF
				sim.lies_dir = Vector3(sin(int(up[4]) / 1000.0), 0, cos(int(up[4]) / 1000.0)) if up.size() >= 5 else Vector3.ZERO
			sim.tick(inp, DT)
			for e in sim.events:
				if e.e == "respawn": down_i += 1
			sim.events.clear()
			if i % 2 == 1:
				var fr := f0 + i / 2
				hands.append([fr] + _hands(fr) + ["run"])
				if fr % 10 == 0: snaps[fr] = sim.save()
		print("%s: %d ticks from picture %d, ends at %s" % [r.get_slice(":", 0).get_file(), buf.size() / 3, f0, sim.pos])
	var f := FileAccess.open(_arg("out", ""), FileAccess.WRITE)
	f.store_var({"hands": hands, "snaps": snaps, "events": []}, true)
	f.close()
	quit(0)


func _keys(events: Array) -> void:
	var down := {}
	for e: Array in events:
		down[e[1]] = e[2]
		var x := float(int(down.get("d", false))) - float(int(down.get("a", false)))
		var y := float(int(down.get("w", false))) - float(int(down.get("s", false)))
		var b := 0
		for k: Array in [["space", 1], ["j", 2], ["k", 4], ["l", 8], ["q", 16], ["e", 32], ["shift", 64]]:
			if down.get(k[0], false): b |= int(k[1])
		keys_at[int(e[0])] = [x, y, b]
	key_frames = keys_at.keys()
	key_frames.sort()


func _hands(fr: int) -> Array:
	var i := key_frames.bsearch(fr, false) - 1
	return keys_at[key_frames[i]] if i >= 0 else [0.0, 0.0, 0]
