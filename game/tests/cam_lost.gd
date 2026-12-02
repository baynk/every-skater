extends SceneTree
## How much of him is hidden from the lens, picture by picture, over what cam_rec.gd wrote down of people's runs (the critic, the player, the eighth person: rounds/05/cam_lost), through
## one filmer or several: the share of pictures with more than a quarter of him hidden, the longest stretch of them, and of what kind it is. No body is worked out.
##   godot --headless --fixed-fps 60 --path game -s res://tests/cam_lost.gd -- --in ABSDIR[,ABSDIR] [--only PART,PART] [--shard 0/2] [--cams "NAME[=ABS.gd][+VARIABLE=VALUE]...,..."] --out ABS.jsonl [--starts K] [--trace PLAY:FROM-TO[:K],...]
## One line of --out a play and filmer: {cam, play, pictures, differs, stretches: [{from, n, worst, mean, kind, when, what, pos, near, low}], by: {when: [pictures, over a quarter, over a half]}, share: every
## picture's, in hundredths}. Hidden: of 21 places of him (each as much as it is of him) those with something solid, or leaves, between them and the lens. A place outside the picture is not asked.

const See := preload("res://tests/cam_see.gd")
const Hide := preload("res://tests/cam_hide.gd")
const QUARTER := 0.25
enum { HEAD, CHEST, HIPS, LH, RH, LK, RK, LF, RF, NOSE, TAIL, FEET, UP_V, BODY_V }

var hide: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	var level := Level.new()
	level.auto_load = false
	level.visuals = false
	root.add_child(level)
	level.load_level()
	await physics_frame
	await physics_frame
	var see: GDScript = See
	var sim: SkaterSim = see.Told.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), level.edges)
	sim.water = level.meta.get("water", [])
	hide = Hide.new()
	hide.setup(sim.wq, level.meta)
	var room_of := func(p: Vector3) -> String: return level.place_at(p).get("reverb", "open")
	var tube_of := func(p: Vector3) -> Vector3:
		for v in level.meta.get("volumes", []):
			if v.get("reverb", "") == "pipe":
				var a := Level.v3(v.box[0])
				var b := Level.v3(v.box[1])
				if AABB(a, b - a).has_point(p):
					return Vector3(0, 0, 1) if absf(b.z - a.z) > absf(b.x - a.x) else Vector3(1, 0, 0)
		return Vector3.ZERO
	var only := Array(_arg("--only", "").split(",", false))
	var sh := _arg("--shard", "0/1").split("/")
	var plays: Array = []
	for dir in _arg("--in", "").split(",", false):
		var files := Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".cam"))
		files.sort()
		for i in files.size():
			var nm: String = files[i].get_basename()
			if i % int(sh[1]) == int(sh[0]) and (only.is_empty() or only.any(func(o: String) -> bool: return nm.contains(o))):
				plays.append([nm, see.read(dir.path_join(files[i]))])
	var out := FileAccess.open(_arg("--out", ""), FileAccess.WRITE)
	for c in _arg("--cams", "now").split(",", false):
		var parts := c.split("+", false)
		var called := parts[0].get_slice("=", 0)
		var script: GDScript = FilmerCam
		if parts[0].contains("="):
			script = GDScript.new()
			script.source_code = FileAccess.get_file_as_string(parts[0].get_slice("=", 1)).replace("class_name FilmerCam", "")
			if script.reload() != OK:
				printerr("does not compile: ", parts[0])
				quit(2)
				return
		for kv in parts.slice(1):
			called += "+" + kv
		var sum := [0, 0, 0]
		var longest := 0
		var n_st := 0
		for play: Array in plays:
			for k in int(_arg("--starts", "1")):
				var r := _play(sim, play, script, parts.slice(1), tube_of, room_of, called, k)
				out.store_line(JSON.stringify(r))
				for w: String in r.by:
					for i in 3:
						sum[i] += int(r.by[w][i])
				for s: Dictionary in r.stretches:
					longest = maxi(longest, s.n)
				n_st += r.stretches.size()
			out.flush()
		print("%-28s %d pictures, over a quarter hidden %d (%.2f %%), over a half %d (%.2f %%), %d stretches of 3 and more, the longest %.2f s" % [called, sum[0], sum[1], 100.0 * sum[1] / maxf(sum[0], 1), sum[2], 100.0 * sum[2] / maxf(sum[0], 1), n_st, longest / 60.0])
	quit(0)


func _play(sim: SkaterSim, play: Array, script: GDScript, sets: PackedStringArray, tube_of: Callable, room_of: Callable, called: String, begun: int) -> Dictionary:
	var rows: Array = play[1]
	var cam: Camera3D = script.new()
	cam.sim = sim
	if "tube_of" in cam:
		cam.set("tube_of", tube_of)
	if "room_of" in cam:
		cam.set("room_of", room_of)
	for kv in sets:
		if not kv.get_slice("=", 0) in cam:
			printerr("it has no ", kv)
		cam.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	root.add_child(cam)
	# (another beginning: what it looks at in turns and how its hand sways are somewhere else. A play is never filmed twice the same: before it there was another run, a fall lies a
	# centimetre elsewhere; and where it is nearly the same to go round him one way or the other, that decides)
	cam._turn = begun * 5
	cam._odd = begun % 2 == 1
	cam.t = begun * 1.37
	var by := {}
	var shares := PackedByteArray()
	var stretches: Array = []
	var st := {}
	var since_up := 9999
	var since_land := 9999
	var was_air := false
	var was_down := false
	var differs := 0.0
	var told: Array = Array(_arg("--trace", "").split(",", false)).filter(func(x: String) -> bool: return String(play[0]).contains(x.get_slice(":", 0)) and (x.get_slice_count(":") < 3 or int(x.get_slice(":", 2)) == begun))
	for f in rows.size():
		var r: Dictionary = rows[f]
		for k: String in r:
			match k:
				"pts", "legs", "in", "tube", "fall", "snap", "cam", "fov", "frame":
					pass
				_:
					sim.set(k, r[k])
		sim.legs_told = r.legs
		# (what was held down, as cam_see.gd tells it)
		_held(sim, r)
		var pts: PackedVector3Array = r.pts
		sim.body_v = pts[BODY_V]
		if r.has("snap"):
			# (a cut after a fall: from another side, as the session asks it)
			if was_down and "edit_from" in cam:
				var bz := cam.global_basis.z
				cam.edit_from = atan2(-bz.x, -bz.z) + 0.12 * sin(begun * 2.4)
			cam.snap()
			cam.t += begun * 0.31
			since_up = 0
		if r.has("fall"):
			if "fall_axis" in cam:
				cam.fall_axis = pts[HEAD] - (pts[LF] + pts[RF]) * 0.5
			cam.update_fall(1.0 / 60.0, r.fall)
		else:
			cam.tube = r.tube
			cam.update(1.0 / 60.0, pts[FEET], sim.up, pts[HEAD], pts[CHEST])
		differs = maxf(differs, (r.cam as Transform3D).origin.distance_to(cam.global_transform.origin))
		was_down = r.has("fall")
		var air: bool = sim.state == SkaterSim.S.AIR
		since_land = 0 if was_air and not air else since_land + 1
		was_air = air
		since_up = since_up + 1
		var sp := sim.vel.length()
		var when := "falls" if r.has("fall") else ("up again" if since_up < 90 else ("air" if air else ("grind" if sim.state == SkaterSim.S.GRIND else ("wall" if sim.state == SkaterSim.S.WALL else ("slow" if sp < 2.5 else ("landed" if since_land < 60 else "rides"))))))
		var s: float = hide.share(cam.global_transform, cam.fov, pts)
		shares.append(int(round(s * 100.0)))
		if not by.has(when):
			by[when] = [0, 0, 0, 0]
		by[when][0] += 1
		if s > QUARTER:
			by[when][1] += 1
		if s > 0.5:
			by[when][2] += 1
		if hide.feet:
			by[when][3] += 1
		if told.any(func(x: String) -> bool: return f >= int(x.get_slice(":", 1).get_slice("-", 0)) and f <= int(x.get_slice(":", 1).get_slice("-", 1))):
			print("%s/%d %d %s %s share %.2f %s near %.2f | pos %s v %s up.y %.2f in %s | eye %s yaw %.0f goal %.0f best %.2f/%.2f reach %.2f d %.2f lift %.2f rise %.2f stood %.2f tight %.2f blind %.2f over_t %.2f edge_w %.2f way %d fov %.0f cuts %d" % [play[0], begun, f, SkaterSim.S.keys()[sim.state], when, s, hide.what, hide.near, sim.pos.snappedf(0.01), sim.vel.snappedf(0.1), sim.up.y, r["in"], cam.eye.snappedf(0.01), rad_to_deg(cam.yaw), rad_to_deg(cam.goal_yaw), cam.FAN[cam._best % cam.FAN.size()], cam.UPS[cam._best / cam.FAN.size()], cam.reach, cam.d_now, cam.lift, cam.rise, cam.stood, cam._tight, cam.blind, cam.over_t, cam.edge_w, cam.way, cam.fov, cam.cuts])
		if s > QUARTER:
			if st.is_empty():
				st = {"from": f, "n": 0, "worst": 0.0, "sum": 0.0, "when": when, "whats": {}, "pos": [snappedf(sim.pos.x, 0.1), snappedf(sim.pos.y, 0.1), snappedf(sim.pos.z, 0.1)], "near": 99.0, "lows": 0, "gap": 0, "v": snappedf(sp, 0.1), "up": since_up}
			st.n = f - int(st.from) + 1
			st.gap = 0
			st.worst = maxf(st.worst, s)
			st.sum += s
			st.near = minf(st.near, hide.near)
			st.lows += int(hide.low)
			st.whats[hide.what] = int(st.whats.get(hide.what, 0)) + 1
		elif not st.is_empty():
			st.gap += 1
			if st.gap > 5:
				_end(st, stretches)
				st = {}
	if not st.is_empty():
		_end(st, stretches)
	cam.free()
	return {"cam": called, "play": play[0], "start": begun, "pictures": rows.size(), "differs": snappedf(differs, 0.0001), "stretches": stretches, "by": by, "share": Array(shares)}


func _end(st: Dictionary, to: Array) -> void:
	if int(st.n) < 3:
		return
	var w := ""
	for k: String in st.whats:
		if w == "" or st.whats[k] > st.whats[w]:
			w = k
	to.append({"from": st.from, "n": st.n, "worst": snappedf(st.worst, 0.01), "mean": snappedf(st.sum / st.n, 0.01), "when": st.when, "what": w, "pos": st.pos, "near": snappedf(st.near, 0.01), "low": int(st.lows) * 2 > int(st.n), "v": st.v, "up": st.up})


func _held(sim: SkaterSim, r: Dictionary) -> void:
	if not r.has("in"):
		return
	if sim._in == null:
		sim._in = SimInput.new()
	sim._in.x = (r.in as Vector2).x
	sim._in.y = (r.in as Vector2).y
