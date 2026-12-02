extends SceneTree
## Plays what cam_rec.gd wrote through the filmer and looks at every picture (cam_judge.gd). No body is worked out: a minute of skating in about a
## second, and the same every time.
##   godot --headless --fixed-fps 60 --path game -s res://tests/cam_see.gd -- --in ABSDIR[,ABSDIR] [--only PART,PART] [--shard 0/2] [--show 6] [--json ABS.json] [--trace PLAY:FROM-TO] [--as-was] [--set NAME=VALUE,...]
##       [--cams "NAME[=ABS.gd][+VARIABLE=VALUE]...,..."] [--dump ABSDIR] [--air-rows]
## --cams looks through several filmers one after the other in one run (another file, other values) and ends with one table of them all; --json then
## writes ABS_NAME.json for each. --dump writes a line for every picture of every play (NAME__PLAY.csv) for tools/check/cam_motion.py.
## --as-was looks at the pictures as they were recorded instead. --trace tells what the filmer thinks. --check says how far the filmer as it is now is
## from what was recorded (nothing, when it is the same filmer: the bench tells the truth).

const Judge := preload("res://tests/cam_judge.gd")
const Rules := preload("res://tests/cam_rules.gd")


class Told:
	extends SkaterSim
	var legs_told := 0.0
	var body_v := Vector3.ZERO

	func legs_at(_f: float) -> float:
		return legs_told

	func body_vel() -> Vector3:
		return body_v


var room_of := Callable()


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


static func read(path: String) -> Array:
	var fa := FileAccess.open(path, FileAccess.READ)
	var n := fa.get_64()
	return bytes_to_var(fa.get_buffer(fa.get_length() - 8).decompress(n, FileAccess.COMPRESSION_DEFLATE))


func _v(p: Vector3) -> String:
	return "(%.2f %.2f %.2f)" % [p.x, p.y, p.z]


## A filmer from another file: it must not be called FilmerCam too.
func _another(path: String) -> GDScript:
	var src := FileAccess.get_file_as_string(path)
	if src == "":
		printerr("no such file: ", path)
		quit(2)
	var g := GDScript.new()
	g.source_code = src.replace("class_name FilmerCam", "")
	if g.reload() != OK:
		printerr("does not compile: ", path)
		quit(2)
	return g


func _run() -> void:
	await process_frame
	var level := Level.new()
	level.auto_load = false
	level.visuals = false
	root.add_child(level)
	level.load_level()
	await physics_frame
	await physics_frame
	var sim := Told.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), level.edges)
	sim.water = level.meta.get("water", [])
	room_of = func(p: Vector3) -> String: return level.place_at(p).get("reverb", "open")
	var tube_of := func(p: Vector3) -> Vector3:
		for v in level.meta.get("volumes", []):
			if v.get("reverb", "") == "pipe":
				var a := Level.v3(v.box[0])
				var b := Level.v3(v.box[1])
				if AABB(a, b - a).has_point(p):
					return Vector3(0, 0, 1) if absf(b.z - a.z) > absf(b.x - a.x) else Vector3(1, 0, 0)
		return Vector3.ZERO
	var only := _arg("--only", "").split(",", false)
	var sh := _arg("--shard", "0/1").split("/")
	var tr := _arg("--trace", "")
	var plays: Array = []        # [name, rows]
	for dir in _arg("--in", "").split(",", false):
		var files := Array(DirAccess.get_files_at(dir)).filter(func(x: String) -> bool: return x.ends_with(".cam"))
		files.sort()
		for i in files.size():
			if i % int(sh[1]) != int(sh[0]):
				continue
			var nm: String = files[i].get_basename()
			if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return nm.contains(o)):
				continue
			if tr != "" and not Array(tr.split(",")).any(func(x: String) -> bool: return nm.contains(x.get_slice(":", 0))):
				continue
			plays.append([nm, read(dir.path_join(files[i]))])
	var table: Array = []
	var cams := _arg("--cams", "now").split(",", false)
	for c in cams:
		var parts := c.split("+", false)
		var called := parts[0].get_slice("=", 0)
		var script: GDScript = _another(parts[0].get_slice("=", 1)) if parts[0].contains("=") else FilmerCam
		var sets: PackedStringArray = _arg("--set", "").split(",", false)
		sets.append_array(parts.slice(1))
		if cams.size() > 1:
			print("==== %s" % c)
		if _arg("--cost", "") != "":
			_cost(sim, plays, script, sets, tube_of, float(_arg("--cost", "1.5")))
			continue
		table.append([called, _look(level, sim, plays, script, sets, tube_of, called, cams.size() > 1)])
		await process_frame
	if not table.is_empty() and cams.size() > 1:
		_tell(table)
	quit(0)


## What a picture costs (--cost MS, in the release template as a player has it: tools/check/cam_cost.sh): every play three times through the filmer and nothing else, the least
## of the three counts for a picture (other programs run on this Mac). How many are over MS, and which are the dearest.
func _cost(sim: Told, plays: Array, script: GDScript, sets: PackedStringArray, tube_of: Callable, most: float) -> void:
	var all: PackedFloat32Array = []
	var dear: Array = []
	var asked: PackedInt32Array = []
	for play: Array in plays:
		var rows: Array = play[1]
		var ms := PackedFloat32Array()
		ms.resize(rows.size())
		ms.fill(INF)
		var qs := PackedInt32Array()
		qs.resize(rows.size())
		var where: Array = []
		for rep in 3:
			var cam: Camera3D = script.new()
			cam.sim = sim
			if "tube_of" in cam:
				cam.set("tube_of", tube_of)
			if "room_of" in cam:
				cam.set("room_of", room_of)
			for kv in sets:
				cam.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
			root.add_child(cam)
			for f in rows.size():
				var r: Dictionary = rows[f]
				for k: String in r:
					if not k in ["pts", "legs", "in", "tube", "fall", "snap", "cam", "fov"]:
						sim.set(k, r[k])
				sim.legs_told = r.legs
				_held(sim, r)
				var pts: PackedVector3Array = r.pts
				sim.body_v = pts[13]
				if r.has("snap"):
					cam.snap()
				var q0 := sim.wq.queries
				var t0 := Time.get_ticks_usec()
				if r.has("fall"):
					if "fall_axis" in cam:
						cam.fall_axis = pts[Judge.HEAD] - (pts[Judge.LF] + pts[Judge.RF]) * 0.5
					cam.update_fall(1.0 / 60.0, r.fall)
				else:
					cam.tube = r.tube
					cam.update(1.0 / 60.0, pts[Judge.FEET], sim.up, pts[Judge.HEAD], pts[Judge.CHEST])
				ms[f] = minf(ms[f], (Time.get_ticks_usec() - t0) / 1000.0)
				qs[f] = sim.wq.queries - q0
				if rep == 0:
					where.append("%s%s at %s" % [SkaterSim.S.keys()[sim.state], " (cut)" if r.has("snap") else (" (fall)" if r.has("fall") else ""), _v(sim.pos)])
			cam.free()
		for f in ms.size():
			all.append(ms[f])
			asked.append(qs[f])
			if ms[f] > most:
				dear.append([ms[f], play[0], f, where[f], qs[f]])
	dear.sort_custom(func(a, b): return a[0] > b[0])
	var sorted := all.duplicate()
	sorted.sort()
	var q := asked.duplicate()
	q.sort()
	print("%d pictures of %d plays: middle %.3f ms, 99 of 100 under %.3f, 999 of 1000 under %.3f, dearest %.2f; questions: middle %d, 99 of 100 under %d, most %d; over %.1f ms: %d pictures" % [all.size(), plays.size(), sorted[all.size() / 2],
		sorted[int(all.size() * 0.99)], sorted[int(all.size() * 0.999)], sorted[-1], q[q.size() / 2], q[int(q.size() * 0.99)], q[-1], most, dear.size()])
	for d: Array in dear.slice(0, int(_arg("--show", "24"))):
		print("   %.2f ms  %s %d %s, %d questions" % d)


## In which pictures he rides to an edge that he gets on to later: picture -> [which, where he gets on]. (From what was written down: he is within 8 m of it,
## and nothing else comes before it.)
func _rides_to(rows: Array) -> Dictionary:
	var out := {}
	var st := PackedInt32Array()
	var now := {"state": 0, "grind_poly": -1, "stall": false}
	var clean := -1
	for f in rows.size():
		for k: String in now:
			if rows[f].has(k):
				now[k] = rows[f][k]
		if rows[f].has("snap") or rows[f].has("fall"):
			clean = f
		var on: bool = now.state == SkaterSim.S.GRIND and not now.stall
		st.append(int(now.state))
		if on and (f == 0 or st[f - 1] != SkaterSim.S.GRIND) and int(now.grind_poly) >= 0:
			var at: Vector3 = (rows[f].pts as PackedVector3Array)[Judge.FEET]
			for g in range(f - 1, maxi(f - 200, clean), -1):
				if st[g] == SkaterSim.S.GRIND:
					break
				var p: Vector3 = (rows[g].pts as PackedVector3Array)[Judge.FEET]
				if st[g] == SkaterSim.S.RIDE and Vector2(p.x - at.x, p.z - at.z).length() <= 8.0:
					out[g] = [int(now.grind_poly), at]
	return out


func _tell(table: Array) -> void:
	print("\n%-18s" % "" + "".join(table.map(func(x: Array) -> String: return "%10s" % String(x[0]).left(9))))
	for k: String in (table[0][1] as Dictionary):
		print("%-18s" % k + "".join(table.map(func(x: Array) -> String: return "%10s" % x[1][k])))


## All the plays through one filmer. Gives what goes into the table.
func _look(level: Level, sim: Told, plays: Array, script: GDScript, sets: PackedStringArray, tube_of: Callable, called: String, many: bool) -> Dictionary:
	var judge := Judge.new()
	judge.setup(sim.wq, level.meta)
	var rules := Rules.new()
	rules.setup(sim.wq, level.edges, judge)
	rules.room_of = room_of
	var as_was := "--as-was" in OS.get_cmdline_user_args()
	var tr := _arg("--trace", "")
	var dump := _arg("--dump", "")
	var t_cam := 0
	var t_all := PackedFloat32Array()
	var n_cam := 0
	var q_cam := 0
	var differs := 0.0
	var cuts := 0
	var many_q := {}
	for play: Array in plays:
		var nm: String = play[0]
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
		judge.play(nm)
		rules.play(nm)
		var goes := _rides_to(rows)
		var lines := PackedStringArray()
		var told: Array = Array(tr.split(",", false)).filter(func(x: String) -> bool: return nm.contains(x.get_slice(":", 0))).map(func(x: String) -> Array: return [int(x.get_slice(":", 1).get_slice("-", 0)), int(x.get_slice(":", 1).get_slice("-", 1))])
		var air_from := -1
		var air_top := 0.0
		for f in rows.size():
			var r: Dictionary = rows[f]
			for k: String in r:
				match k:
					"pts", "legs", "in", "tube", "fall", "snap", "cam", "fov":
						pass
					_:
						sim.set(k, r[k])
			sim.legs_told = r.legs
			_held(sim, r)
			var pts: PackedVector3Array = r.pts
			sim.body_v = pts[13]
			# (... and the airs off a transition, how long and how high)
			if _arg("--list-airs", "") != "":
				var flies: bool = sim.state == SkaterSim.S.AIR and sim.vert_air
				if flies and air_from < 0:
					air_from = f
					air_top = -9.0
				if flies:
					air_top = maxf(air_top, r.pts[11].y - sim.takeoff_pos.y)
				elif air_from >= 0:
					if f - air_from > float(_arg("--list-airs", "")) * 60.0:
						print("   air  %s %d-%d: %.2f s, %.2f m over where he left, ends in %s" % [nm, air_from, f, (f - air_from) / 60.0, air_top, SkaterSim.S.keys()[sim.state]])
					air_from = -1
			# (for whoever wants to look at it: where he is up again, and whether he has hopped on or is put there with a cut)
			if f > 0 and rows[f - 1].has("fall") and not r.has("fall") and _arg("--ups", "") != "":
				print("   up again  %s at %d: %s" % [nm, f, "a cut" if r.has("snap") else "he hops on"])
			if r.has("snap"):
				cam.snap()
				judge.cut()
				rules.cut()
			var cuts0: int = cam.cuts
			var u0 := Time.get_ticks_usec()
			var q0 := sim.wq.queries
			if r.has("fall"):
				if "fall_axis" in cam:
					cam.fall_axis = pts[Judge.HEAD] - (pts[Judge.LF] + pts[Judge.RF]) * 0.5
				cam.update_fall(1.0 / 60.0, r.fall)
			else:
				cam.tube = r.tube
				cam.update(1.0 / 60.0, pts[Judge.FEET], sim.up, pts[Judge.HEAD], pts[Judge.CHEST])
			t_cam += Time.get_ticks_usec() - u0
			var took := (Time.get_ticks_usec() - u0) / 1000.0
			t_all.append(took)
			q_cam += sim.wq.queries - q0
			if sim.wq.queries - q0 > 400:
				# (many questions: where?)
				var key := "%s%s%s%s%s" % [SkaterSim.S.keys()[sim.state], " fall" if r.has("fall") else "", " over an edge" if cam.over_t > 0.0 else "", " first" if r.has("snap") else "", " right round" if cam.way != 0 else ""]
				var w: Array = many_q.get(key, [0, 0, 0.0])
				many_q[key] = [w[0] + 1, maxi(w[1], sim.wq.queries - q0), maxf(w[2], took)]
			n_cam += 1
			if cam.cuts != cuts0:
				cuts += 1
				judge.cut()
				rules.cut()
				judge.faults.append({"kind": "cut", "play": nm, "from": f, "to": f, "n": 1, "worst": 1.0, "words": "a cut of its own", "pos": sim.pos.snappedf(0.1), "state": SkaterSim.S.keys()[sim.state]})
			var x: Transform3D = r.cam if as_was else cam.global_transform
			if "--check" in OS.get_cmdline_user_args():
				var off: float = (r.cam as Transform3D).origin.distance_to(cam.global_transform.origin)
				if off > differs:
					print("   %s %d: %.4f m from what was recorded" % [nm, f, off])
					differs = off
			judge.in_tube = r.tube != Vector3.ZERO
			judge.frame(sim, x, r.fov if as_was else cam.fov, pts, r.has("fall"))
			rules.frame(f, sim, x, r.fov if as_was else cam.fov, pts, r.has("fall"), r.tube != Vector3.ZERO, " (side %.1f for %.0f, edge %.1f ahead %.2f to the right, way round %d, swing %.2f)" % [cam.chest, cam.side_for, cam.edge_in, cam.edge_at, cam.way, cam.FAN[cam._best % cam.FAN.size()]] if "side_for" in cam else "", goes.get(f, []))
			if f % 4 == 0 and not r.has("fall") and (sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.GRIND) and sim.vel.length() > 2.5 and r.tube == Vector3.ZERO:
				for k: Array in [["0.6", 36], ["1.0", 60]]:
					if f + int(k[1]) < rows.size():
						var there := true
						for j in range(f + 1, f + int(k[1]) + 1):
							there = there and not rows[j].has("snap") and not rows[j].has("fall")
						if there:
							judge.shows(x, r.fov if as_was else cam.fov, pts, (rows[f + int(k[1])].pts as PackedVector3Array)[Judge.FEET], k[0])
			if told.any(func(x: Array) -> bool: return f >= x[0] and f <= x[1]):
				var fw := -x.basis.z
				var bst: int = cam._best
				print("%d %-5s best %.2f/%.2f short %.2f ah %.2f pos %s v %.1f way %.0f up.y %.2f | looks %.0f pitch %.0f fov %.0f eye %s off %.2f | yaw %.0f bias %.0f lift %.2f stood %.2f reach %.2f d %.2f h %.2f rise %.2f drop %.2f orbit %d | hid %.2f share %.2f%s" % [f, SkaterSim.S.keys()[sim.state], cam.FAN[bst % cam.FAN.size()], cam.UPS[bst / cam.FAN.size()], cam._short[bst], cam._short[cam.AHEAD_I], _v(sim.pos), sim.vel.length(), rad_to_deg(atan2(sim.vel.x, sim.vel.z)), sim.up.y,
					rad_to_deg(atan2(fw.x, fw.z)), rad_to_deg(asin(fw.y)), cam.fov, _v(x.origin), x.origin.distance_to(pts[Judge.CHEST]), rad_to_deg(cam.yaw), rad_to_deg(cam.bias), cam.lift, cam.get("stood") if "stood" in cam else 0.0, cam.reach, cam.d_now, cam.h_now, cam.rise, cam.drop, cam.orbit, judge.hidden(x.origin, pts)[0], judge._share, " TUBE" if cam.tube != Vector3.ZERO else ""] + ("" if not "rides" in cam else " | %s soon %.2f reach_v %.1f lens %.2f m/s jolt %.1f goal %.0f view %.0f rides %.2f stick %.0f hid %d over_t %.2f stood %.2f way %d most %.2f blind %.2f ride_round %s" % [nm, cam.get("_soon_was"), cam.reach_v, cam.go_was.length(), cam.heaved, rad_to_deg(cam.goal_yaw), rad_to_deg(cam.get("view")), cam.get("rides"), cam.get("stick"), cam.hid, cam.over_t, cam.stood, cam.way, cam.most_v, cam.blind, cam.get("ride_round")]))
			if dump != "":
				lines.append(_line(f, sim, x, r.fov if as_was else cam.fov, pts, r.has("fall"), r.has("snap") or cam.cuts != cuts0))
		if dump != "":
			DirAccess.make_dir_recursive_absolute(dump)
			var fd := FileAccess.open(dump.path_join("%s__%s.csv" % [called, nm]), FileAccess.WRITE)
			fd.store_string("f,state,cut,down,x,y,z,yaw,pitch,roll,fov,vx,vy,vz,upy,air_t,vert,since_land,far,high,cx,cy,hx,hy,fx,fy\n" + "\n".join(lines) + "\n")
			fd.close()
		cam.free()
	judge.report(int(_arg("--show", "6")))
	rules.report(int(_arg("--show", "6")))
	print("cuts of its own: %d" % cuts)
	t_all.sort()
	print("the filmer took %.3f ms and %.0f questions to the place a picture (in the middle %.3f ms, 99 of 100 under %.3f)" % [t_cam / 1000.0 / maxf(n_cam, 1), q_cam / maxf(n_cam, 1), t_all[t_all.size() / 2], t_all[int(t_all.size() * 0.99)]])
	for key: String in many_q:
		print("   more than 400 questions: %s: %d pictures, at most %d, %.2f ms" % [key, many_q[key][0], many_q[key][1], many_q[key][2]])
	if "--check" in OS.get_cmdline_user_args():
		print("furthest from what was recorded: %.4f m" % differs)
	var js := _arg("--json", "")
	if js != "":
		var qs := {}
		for k: String in judge.lists:
			qs[k] = [judge.q(k, 0.1), judge.q(k, 0.5), judge.q(k, 0.9), judge.q(k, 0.99), judge.q(k, 0.999), judge.q(k, 1.0)]
		var fa := FileAccess.open(js.get_basename() + "_" + called + ".json" if many else js, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"n": judge.n, "quantiles": qs, "faults": judge.faults}, " "))
		fa.close()
	# (--air-rows: every air of 0.9 s and more off a wall, by itself)
	if "--air-rows" in OS.get_cmdline_user_args():
		for a: Dictionary in rules.airs:
			print("   %s %-8s %4d  %.2f s %.2f m: low %.2f (first %.2f) at %.2f rise %.2f lip %.2f pan %.0f size %.2f after %.2f (least %.2f) down %.2f | lens %.0f at the lip, %.0f at the peak, %.1f and %.1f m off | top: head %.0f, board %.0f, lip %.0f (later %.0f), whole %.2f, lens up %.2f, tips %.1f, landing %.2f, roll %.1f, cap %.0f, crop %.2f | under the lip %.0f %%, line %.2f, face %.2f, hand %.2f, turned %.0f in the fall (%.0f deg/s), after it %.0f (%.0f deg/s, %d over 150), least in the fall %.2f, then %.2f, after it tips %.0f and comes up %.2f (%.2f over his hips), third: %s%s%s" % [called, a.name, a.f, a.T, a.high, a.low, a.up_low, a.at, a.rise, a.lip, a.pan, a.size, a.size0, a.least, a.down, a.fov0, a.fov, a.d0, a.d,
				a.head, a.board, 100.0 - a.base, 100.0 - a.base2, a.whole, a.most_up, a.tip, a.land, a.roll, a.cap, a.coping2, a.base, a.line, a.face, a.hand, a.fall, a.fastest, a.after, a.swing, a.quick, a.small, a.size2, a.tip2, a.up2, a.high2, ", ".join(a.third.keys().filter(func(k): return not a.third[k])) if a.high >= 1.2 else "-",  " (lit %.2f)" % a.lit if a.roof else "", " (under a roof)" if a.roof else ""])
	# the table
	var out := {}
	for k: String in ["covered", "fall hidden", "fall out", "in front", "from the front", "from beside", "ahead", "near", "in his back", "lurch", "step", "jolt", "whip", "steep", "launch", "head out", "feet out", "drop", "lens in", "in leaves", "leaves between", "off the map", "crop, head", "crop, board"]:
		out[k] = str(judge.faults.filter(func(x: Dictionary) -> bool: return x.kind == k).size())
	var m := judge.n
	out["crop out %"] = "%.2f" % (100.0 * m.get("crop", 0) / maxf(m.get("crop_of", 0), 1))
	out["head in airs %"] = "%.2f" % (100.0 * m.get("crop_head_air", 0) / maxf(m.get("crop_air_of", 0), 1))
	out["board in man. %"] = "%.2f" % (100.0 * m.get("crop_board_man", 0) / maxf(m.get("crop_man_of", 0), 1))
	out["drops seen"] = "%d/%d" % [m.get("drops_seen", 0), m.get("drops", 0)]
	out["landing seen %"] = "%.1f" % (100.0 * m.get("land_in", 0) / maxf(m.get("land_of", 0), 1))
	out["head+lip %"] = "%.1f" % (100.0 * m.get("vert_lip", 0) / maxf(m.get("vert_of", 0), 1))
	out["ahead hidden %"] = "%.2f" % (100.0 * m.get("ahead", 0) / maxf(m.get("ahead_of", 0), 1))
	for k: String in ["0.6", "1.0"]:
		var of := maxf(m.get("next_of_" + k, 0), 1)
		out["next %s seen %%" % k] = "%.1f" % (100.0 - 100.0 * (m.get("next_out_" + k, 0) + m.get("next_behind_him_" + k, 0) + m.get("next_hidden_" + k, 0)) / of)
		out["  out of it " + k] = "%.1f" % (100.0 * m.get("next_out_" + k, 0) / of)
		out["  behind him " + k] = "%.1f" % (100.0 * m.get("next_behind_him_" + k, 0) / of)
		out["  hidden " + k] = "%.1f" % (100.0 * m.get("next_hidden_" + k, 0) / of)
	for k: String in ["covered", "in front", "from the front", "from beside", "steep"]:
		out["% " + k] = "%.2f" % (100.0 * m.get(k, 0) / maxf(m.get("pictures", 0), 1))
	out["size p50 %"] = "%.0f" % (100 * judge.q("size", 0.5))
	out["head row"] = "%.0f" % (100 * judge.q("head_row", 0.5))
	out["feet row"] = "%.0f" % (100 * judge.q("feet_row", 0.5))
	for b: String in ["4", "6", "8"]:
		if judge.lists.has("flow_" + b):
			out["flow from " + b] = "%.2f" % judge.q("flow_" + b, 0.5)
			out["up from " + b] = "%.2f" % judge.q("high_" + b, 0.5)
		else:
			out["flow from " + b] = "-"
			out["up from " + b] = "-"
	out["pan p99"] = "%.0f" % judge.q("pan", 0.99)
	out["pan p99.9"] = "%.0f" % judge.q("pan", 0.999)
	out["jolt p99"] = "%.2f" % judge.q("jolt", 0.99)
	out["over 260 %"] = "%.2f" % (100.0 * m.get("fast", 0) / maxf(m.get("pictures", 0), 1))
	out.merge(rules.table())
	out["ms a picture"] = "%.3f" % (t_cam / 1000.0 / maxf(n_cam, 1))
	return out


func _line(f: int, sim: SkaterSim, x: Transform3D, fov: float, pts: PackedVector3Array, down: bool, cut: bool) -> String:
	var fw := -x.basis.z
	var r := x.basis.x
	var flat_r := fw.cross(Vector3.UP).normalized()
	var c := _at(x, fov, pts[Judge.CHEST])
	var h := _at(x, fov, pts[Judge.HEAD] + (pts[Judge.HEAD] - pts[Judge.FEET]).normalized() * 0.16)
	var b := _at(x, fov, pts[Judge.FEET])
	return "%d,%s,%d,%d,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f" % [f, SkaterSim.S.keys()[sim.state], int(cut), int(down), x.origin.x, x.origin.y, x.origin.z,
		rad_to_deg(atan2(fw.x, fw.z)), rad_to_deg(asin(clampf(fw.y, -1, 1))), rad_to_deg(r.signed_angle_to(flat_r, fw)), fov, sim.vel.x, sim.vel.y, sim.vel.z, sim.up.y, sim.air_t, int(sim.vert_air), sim.since_land,
		x.origin.distance_to(pts[Judge.CHEST]), x.origin.y - pts[Judge.FEET].y, c.x, c.y, h.x, h.y, b.x, b.y]


## Where in the picture: across (in its heights, from the middle) and down (in its heights, from the middle).
func _at(x: Transform3D, fov: float, p: Vector3) -> Vector2:
	var l := x.affine_inverse() * p
	var z := maxf(-l.z, 0.05)
	var t := tan(deg_to_rad(fov) * 0.5) * 2.0
	return Vector2(l.x / (z * t), -l.y / (z * t))


## What is held (the filmer does not turn against it).
func _held(sim: SkaterSim, r: Dictionary) -> void:
	if not r.has("in"):
		return
	if sim._in == null:
		sim._in = SimInput.new()
	sim._in.x = (r.in as Vector2).x
	sim._in.y = (r.in as Vector2).y
