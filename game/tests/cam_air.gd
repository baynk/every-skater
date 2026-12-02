extends SceneTree
## Every big air off a wall (higher than --high over the lip, 0.8 m) of what cam_rec.gd wrote down, through one filmer or several, as a row: how large he is, where his cap, the lip and where he
## comes down are in the picture, how near the lens is, how it moves. For the camera over the lip (round 6).
##   godot --headless --fixed-fps 60 --path game -s res://tests/cam_air.gd -- --in ABSDIR[,ABSDIR] [--only PART,PART] [--cams "NAME[=ABS.gd][+VARIABLE=VALUE]...,..."] [--high 0.8] [--rows] [--out ABS.jsonl] [--trace PLAY:FROM-TO,...]

const See := preload("res://tests/cam_see.gd")
const Hide := preload("res://tests/cam_hide.gd")
enum { HEAD, CHEST, HIPS, LH, RH, LK, RK, LF, RF, NOSE, TAIL, FEET, UP_V, BODY_V }
const SUMS := ["near_2.2", "turn_5", "after_turn_5", "hidden_10", "after_hidden_10"]
const P90 := ["pitch_v", "yaw_v", "yaw_v_fall", "lens_v", "step", "zoom", "hidden", "after_pitch_v", "after_yaw_v"]
const P10 := ["near", "after_near", "size_least"]

var hide: RefCounted
var dump: FileAccess = null
var draws: Array = []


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
	var plays: Array = []
	for dir in _arg("--in", "").split(",", false):
		var files := Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".cam"))
		files.sort()
		for f: String in files:
			if only.is_empty() or only.any(func(o: String) -> bool: return f.contains(o)):
				plays.append([f.get_basename(), see.read(dir.path_join(f))])
	var out: FileAccess = FileAccess.open(_arg("--out", ""), FileAccess.WRITE) if _arg("--out", "") != "" else null
	# (--draw PLAY:FROM-TO,... --dump ABS.jsonl)
	draws = Array(_arg("--draw", "").split(",", false))
	if _arg("--dump", "") != "":
		dump = FileAccess.open(_arg("--dump", ""), FileAccess.WRITE)
		for P in level.edges.polys:
			dump.store_line(JSON.stringify({"edge": Array(P.pts).map(func(v: Vector3) -> Array: return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]), "kind": P.kind}))
	var table := {}
	var order: Array = []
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
		order.append(called)
		var rows: Array = []
		for play: Array in plays:
			rows.append_array(_play(sim, play, script, parts.slice(1), tube_of, room_of, called))
		table[called] = rows
		if out != null:
			for x: Dictionary in rows:
				out.store_line(JSON.stringify(x))
	print("%-34s" % "" + "".join(order.map(func(x: String) -> String: return "%10s" % x.left(9))))
	if "--close" in OS.get_cmdline_user_args():
		for what: String in ["grind", "manual"]:
			print(what)
			for k: String in ["airs", "size", "size_first", "near", "near_mean", "over_ground", "over_board", "fov", "board", "off", "cap", "hidden", "hidden_10", "pitch_v", "yaw_v", "turn_5", "step", "zoom"]:
				print("  %-32s" % ("so many" if k == "airs" else k) + "".join(order.map(func(x: String) -> String: return "%10s" % _of(table[x].filter(func(r: Dictionary) -> bool: return r.what == what), k))))
		quit(0)
		return
	for k: String in ["airs", "size_lip", "size_mid", "size_peak", "size_touch", "size_least", "cap_peak", "lip_peak", "land_peak", "lip_in", "land_in", "land_early", "cap_out", "over_lip", "over_him", "pitch_peak", "near", "near_2.2", "pitch_v", "yaw_v", "yaw_v_fall", "turn_5", "step", "lens_v", "hidden", "hidden_10", "zoom",
			"after_size", "after_pitch_v", "after_yaw_v", "after_turn_5", "after_near", "after_hidden_10"]:
		print("%-34s" % (k + (" (p90)" if k in P90 else (" (p10)" if k in P10 else (" (all)" if k in SUMS else "")))) + "".join(order.map(func(x: String) -> String: return "%10s" % _of(table[x], k))))
	quit(0)


func _of(rows: Array, k: String) -> String:
	if k == "airs":
		return str(rows.size())
	var v: Array = rows.map(func(r: Dictionary) -> float: return float(r[k]))
	v.sort()
	if v.is_empty():
		return "-"
	if k in SUMS:
		return str(int(v.reduce(func(a: float, b: float) -> float: return a + b, 0.0)))
	var q: float = v[int((v.size() - 1) * (0.9 if k in P90 else (0.1 if k in P10 else 0.5)))]
	return ("%.2f" if absf(q) < 10.0 else "%.0f") % q


func _y(cam: Camera3D, p: Vector3) -> float:
	var l := cam.global_transform.affine_inverse() * p
	return 9.0 * signf(l.y) if l.z > -0.05 else l.y / (-l.z * tan(deg_to_rad(cam.fov) * 0.5))


## In the picture, across too?
func _in(cam: Camera3D, p: Vector3) -> bool:
	var l := cam.global_transform.affine_inverse() * p
	var t := tan(deg_to_rad(cam.fov) * 0.5)
	return l.z < -0.05 and absf(l.y) <= -l.z * t * 0.98 and absf(l.x) <= -l.z * t * 16.0 / 9.0 * 0.98


## How much of the picture's height he is, cap to board.
func _size(cam: Camera3D, pts: PackedVector3Array) -> float:
	var hi := -INF
	var lo := INF
	for p: Vector3 in [pts[HEAD] + (pts[HEAD] - pts[CHEST]).normalized() * 0.16, pts[HEAD], pts[LF], pts[RF], pts[NOSE], pts[TAIL], pts[FEET], pts[HIPS]]:
		var y := _y(cam, p)
		hi = maxf(hi, y)
		lo = minf(lo, y)
	return (hi - lo) * 0.5


func _play(sim: SkaterSim, play: Array, script: GDScript, sets: PackedStringArray, tube_of: Callable, room_of: Callable, called: String) -> Array:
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
	var told: Array = Array(_arg("--trace", "").split(",", false)).filter(func(x: String) -> bool: return String(play[0]).contains(x.get_slice(":", 0)))
	var found: Array = []
	var was_lip := Vector3.ZERO
	var pic: Array = []
	var bal: Array = []
	var after := 0
	var was_down := false
	var fw0 := Vector3.ZERO
	var eye0 := Vector3.ZERO
	var have := false
	for f in rows.size():
		var r: Dictionary = rows[f]
		for k: String in r:
			match k:
				"pts", "legs", "in", "tube", "fall", "snap", "cam", "fov", "frame":
					pass
				_:
					sim.set(k, r[k])
		sim.legs_told = r.legs
		_held(sim, r)
		var pts: PackedVector3Array = r.pts
		sim.body_v = pts[BODY_V]
		if r.has("snap"):
			if was_down and "edit_from" in cam:
				var bz := cam.global_basis.z
				cam.edit_from = atan2(-bz.x, -bz.z)
			cam.snap()
			have = false
		if r.has("fall"):
			if "fall_axis" in cam:
				cam.fall_axis = pts[HEAD] - (pts[LF] + pts[RF]) * 0.5
			cam.update_fall(1.0 / 60.0, r.fall)
		else:
			cam.tube = r.tube
			cam.update(1.0 / 60.0, pts[FEET], sim.up, pts[HEAD], pts[CHEST])
		was_down = r.has("fall")
		var x := cam.global_transform
		var fw := -x.basis.z
		var flies: bool = sim.state == SkaterSim.S.AIR and sim.vert_air and not r.has("fall") and r.tube == Vector3.ZERO
		var row := {"f": f, "size": _size(cam, pts), "cap": _y(cam, pts[HEAD] + (pts[HEAD] - pts[CHEST]).normalized() * 0.16), "near": x.origin.distance_to(pts[CHEST]), "pitch": rad_to_deg(asin(fw.y)), "pv": 0.0, "yv": 0.0, "turn": 0.0, "step": 0.0, "fov": cam.fov,
			"hid": hide.share(x, cam.fov, pts) if flies or not pic.is_empty() else 0.0, "over_him": x.origin.y - pts[CHEST].y, "h": pts[FEET].y - sim.takeoff_pos.y, "over_lip": x.origin.y - sim.takeoff_pos.y}
		if have:
			row.pv = absf(rad_to_deg(asin(fw.y) - asin(fw0.y))) * 60.0
			row.yv = absf(rad_to_deg(wrapf(atan2(fw.x, fw.z) - atan2(fw0.x, fw0.z), -PI, PI))) * 60.0
			row.turn = rad_to_deg(fw.angle_to(fw0))
			row.step = x.origin.distance_to(eye0)
		if told.any(func(q: String) -> bool: return f >= int(q.get_slice(":", 1).get_slice("-", 0)) and f <= int(q.get_slice(":", 1).get_slice("-", 1))):
			print("%s %d %s vy %.1f h %.2f | size %.2f cap %.2f lip %.2f land %.2f near %.2f pitch %.0f (%.0f/s) yaw %.0f (%.0f/s) fov %.0f over lip %.2f over him %.2f hid %.2f eye %s pos %s crest %.2f air_on %.2f reach %.2f d %.2f v %.1f" % [called, f, SkaterSim.S.keys()[sim.state], sim.vel.y, row.h, row.size, row.cap, _y(cam, cam._lip(pts[FEET])), _y(cam, sim.land_pos), row.near, row.pitch, row.pv,
				rad_to_deg(atan2(fw.x, fw.z)), row.yv, cam.fov, row.over_lip, row.over_him, row.hid, x.origin.snappedf(0.01), sim.pos.snappedf(0.01), float(cam.get("crest_w")) if "crest_w" in cam else 0.0, cam.air_on, cam.reach, cam.d_now, row.step * 60.0] + " | %.1f m/s, clear %.2f, ground %.2f%s" % [sim.vel.length(), _clear(sim, x.origin), x.origin.y - (sim.wq.hit_pos.y if sim.wq.ray(x.origin + Vector3.UP * 0.1, x.origin + Vector3.DOWN * 4.0) else x.origin.y - 4.0),
				"".join(Array(_arg("--vars", "").split(",", false)).map(func(n: String) -> String: return ", %s %.2f" % [n, float(cam.get(n)) if n in cam else 0.0]))])
		if dump != null and draws.any(func(q: String) -> bool: return String(play[0]).contains(q.get_slice(":", 0)) and f >= int(q.get_slice(":", 1).get_slice("-", 0)) and f <= int(q.get_slice(":", 1).get_slice("-", 1))):
			# (what is needed to draw the picture in lines: tools/check/air_lines.py)
			var t9 := func(v: Vector3) -> Array: return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
			dump.store_line(JSON.stringify({"cam": called, "play": play[0], "f": f, "eye": t9.call(x.origin), "r": t9.call(x.basis.x), "u": t9.call(x.basis.y), "w": t9.call(-x.basis.z), "fov": snappedf(cam.fov, 0.01), "pts": Array(pts).slice(0, 12).map(func(v: Vector3) -> Array: return t9.call(v)),
				"lip": t9.call(cam._lip(pts[FEET])), "land": t9.call(sim.land_pos), "state": sim.state, "vert": sim.vert_air, "up": t9.call(sim.up),
				"back": t9.call(_edge(sim)), "off": t9.call(sim.takeoff_pos), "off_up": t9.call(sim.takeoff_up), "land_n": t9.call(sim.land_n), "v": t9.call(sim.vel), "yaw": snappedf(float(cam.yaw), 0.001)}))
		fw0 = fw
		eye0 = x.origin
		have = true
		# (--close: edges and two wheels that last more than 0.8 s)
		if "--close" in OS.get_cmdline_user_args():
			var on_it: bool = (sim.state == SkaterSim.S.GRIND and not sim.stall or sim.state == SkaterSim.S.RIDE and sim.manual != 0) and not r.has("fall")
			if on_it:
				row["hid"] = hide.share(x, cam.fov, pts)
				row["what"] = "grind" if sim.state == SkaterSim.S.GRIND else "manual"
				row["ground"] = x.origin.y - (sim.wq.hit_pos.y if sim.wq.ray(x.origin + Vector3.UP * 0.1, x.origin + Vector3.DOWN * 4.0) else x.origin.y - 4.0)
				row["over_board"] = x.origin.y - pts[FEET].y
				row["board"] = absf(_x(cam, pts[NOSE]) - _x(cam, pts[TAIL])) * 0.5
				row["off"] = absf(rad_to_deg(wrapf(atan2(fw.x, fw.z) - atan2(sim.vel.x, sim.vel.z), -PI, PI)))
				bal.append(row)
			else:
				if bal.size() > 48:
					_bal(bal, found, play[0], called)
				bal = []
			continue
		if flies:
			was_lip = _lip_real(sim)
		row["edge_y"] = _y(cam, was_lip)
		row["eye_y"] = x.origin.y
		if flies:
			row["room"] = room_of.call(pts[CHEST])
			row["roofs"] = _roofs(sim)
			row["lip"] = _y(cam, cam._lip(pts[FEET]))
			row["lip_in"] = _in(cam, cam._lip(pts[FEET]))
			row["land"] = _y(cam, sim.land_pos) if sim.land_known else 9.0
			row["edge_in"] = _in(cam, _lip_real(sim)) or _in(cam, _edge(sim))
			row["over"] = cam.air_over
			row["land_in"] = sim.land_known and _in(cam, sim.land_pos)
			pic.append(row)
			after = 0
		elif not pic.is_empty():
			# six tenths of a second after it
			if sim.state == SkaterSim.S.BAIL or r.has("fall") or r.has("snap"):
				pic = []
				continue
			pic.append(row)
			after += 1
			if after >= 36:
				_row(pic, found, play[0], called)
				pic = []
	cam.free()
	return found


## The edge he goes back over: up the wall over the place he comes down on, to where it ends (where no place is known: the lip he left).
func _edge(sim: SkaterSim) -> Vector3:
	var n := Vector3(sim.land_n.x, 0, sim.land_n.z)
	if not sim.land_known or n.length() < 0.1:
		return _lip_real(sim)
	n = n.normalized()
	var at := sim.land_pos
	for i in 80:
		var from := Vector3(at.x, sim.land_pos.y + 0.05 * (i + 1), at.z) + n * 0.5
		if not sim.wq.ray(from, from - n * 1.4):
			break
		at = sim.wq.hit_pos
	return at


## How high over his peak there is something, at it and round it (m; 99: nothing within 30), least and most of five.
func _roofs(sim: SkaterSim) -> Array:
	var t := maxf(sim.vel.y, 0.0) / 9.81
	var at := Vector3(sim.pos.x + sim.vel.x * t, sim.pos.y + maxf(sim.vel.y, 0.0) * t * 0.5 + 1.0, sim.pos.z + sim.vel.z * t)
	var out: Array = []
	for o: Vector3 in [Vector3.ZERO, Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2)]:
		out.append(snappedf(sim.wq.hit_pos.y - at.y, 0.1) if sim.wq.ray(at + o, at + o + Vector3.UP * 30.0) else 99.0)
	return out


## The lip under him as far as there is one.
func _lip_real(sim: SkaterSim) -> Vector3:
	var n := Vector3(sim.takeoff_up.x, 0, sim.takeoff_up.z)
	if n.length() < 0.2:
		return sim.takeoff_pos
	n = n.normalized()
	var along := n.cross(Vector3.UP)
	var d := along * (sim.pos - sim.takeoff_pos).dot(along)
	var at := sim.takeoff_pos
	for i in range(1, 41):
		var q := sim.takeoff_pos + d * (i / 40.0) - Vector3.UP * 0.15
		if not sim.wq.ray(q + n * 0.6, q - n * 0.6):
			break
		at = sim.wq.hit_pos + Vector3.UP * 0.15
	return at


## How near to something the lens is (m, 1.5: nothing nearer).
func _clear(sim: SkaterSim, at: Vector3) -> float:
	var least := 1.5
	for i in 5:
		for k in 12:
			var d := Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(-60.0 + 30.0 * i)).rotated(Vector3.UP, TAU * k / 12.0)
			if sim.wq.ray(at, at + d * 1.5):
				least = minf(least, sim.wq.hit_pos.distance_to(at))
	return least


func _x(cam: Camera3D, p: Vector3) -> float:
	var l := cam.global_transform.affine_inverse() * p
	return 0.0 if l.z > -0.05 else l.x / (-l.z * tan(deg_to_rad(cam.fov) * 0.5))


func _bal(pic: Array, to: Array, play: String, called: String) -> void:
	var late: Array = pic.slice(42)
	var mean := func(l: Array, k: String) -> float: return l.map(func(r: Dictionary) -> float: return r[k]).reduce(func(u: float, v: float) -> float: return u + v, 0.0) / l.size()
	var mx := func(l: Array, k: String) -> float: return l.map(func(r: Dictionary) -> float: return r[k]).max()
	var mn := func(l: Array, k: String) -> float: return l.map(func(r: Dictionary) -> float: return r[k]).min()
	to.append({"cam": called, "play": play, "f": pic[0].f, "t": pic.size() / 60.0, "what": pic[0].what, "size": mean.call(late, "size"), "size_first": mean.call(pic.slice(10, 24), "size"), "near": mn.call(pic, "near"), "near_mean": mean.call(late, "near"), "over_ground": mean.call(late, "ground"), "over_board": mean.call(late, "over_board"), "fov": mean.call(late, "fov"), "board": mean.call(late, "board"),
		"hidden_10": pic.filter(func(r: Dictionary) -> bool: return r.hid > 0.10).size(), "hidden": mx.call(pic, "hid"), "pitch_v": mx.call(pic, "pv"), "yaw_v": mx.call(pic, "yv"), "turn_5": pic.filter(func(r: Dictionary) -> bool: return r.turn > 5.0).size(), "step": mx.call(pic, "step"), "off": mean.call(late, "off"), "zoom": mx.call(pic, "fov") / mn.call(pic, "fov"), "cap": mean.call(late, "cap")})


func _row(pic: Array, to: Array, play: String, called: String) -> void:
	var a: Array = pic.filter(func(r: Dictionary) -> bool: return r.has("lip"))
	var b: Array = pic.filter(func(r: Dictionary) -> bool: return not r.has("lip"))
	var high: float = a.map(func(r: Dictionary) -> float: return r.h).max()
	if high < float(_arg("--high", "0.8")) or a.size() < 20:
		return
	var p := 0
	for i in a.size():
		if a[i].h > a[p].h:
			p = i
	var mx := func(l: Array, k: String) -> float: return l.map(func(r: Dictionary) -> float: return r[k]).max()
	var mn := func(l: Array, k: String) -> float: return l.map(func(r: Dictionary) -> float: return r[k]).min()
	var sh := func(l: Array, k: String) -> float: return 100.0 * l.filter(func(r: Dictionary) -> bool: return r[k]).size() / maxf(l.size(), 1.0)
	var fall: Array = a.slice(p)
	var mid := a.size() / 2
	var m5: Array = a.slice(maxi(mid - 5, 0), mid + 6)
	var d := {"cam": called, "play": play, "f": a[0].f, "t": snappedf(a.size() / 60.0, 0.01), "high": high, "size_lip": a[0].size, "size_mid": m5.map(func(r: Dictionary) -> float: return r.size).reduce(func(u: float, v: float) -> float: return u + v, 0.0) / m5.size(), "size_peak": a[p].size, "size_touch": a[-1].size, "size_least": mn.call(a, "size"),
		"cap_peak": a[p].cap, "lip_peak": a[p].lip, "land_peak": a[p].land, "lip_in": sh.call(a.slice(6), "lip_in"), "land_in": sh.call(fall, "land_in"), "cap_out": 100.0 * a.filter(func(r: Dictionary) -> bool: return r.cap > 0.98).size() / a.size(), "over_lip": a[p].over_lip, "over_him": a[p].over_him, "pitch_peak": a[p].pitch,
		"near": mn.call(a, "near"), "near_2.2": a.filter(func(r: Dictionary) -> bool: return r.near < 2.2).size(), "pitch_v": mx.call(a, "pv"), "yaw_v": mx.call(a, "yv"), "yaw_v_fall": mx.call(fall, "yv"), "turn_5": a.filter(func(r: Dictionary) -> bool: return r.turn > 5.0).size(), "step": mx.call(a, "step"), "lens_v": mx.call(a, "step") * 60.0,
		"hidden": mx.call(a, "hid"), "hidden_10": a.filter(func(r: Dictionary) -> bool: return r.hid > 0.10).size(), "zoom": mx.call(a, "fov") / mn.call(a, "fov"), "after_size": b[b.size() / 2].size, "after_pitch_v": mx.call(b, "pv"), "after_yaw_v": mx.call(b, "yv"), "after_turn_5": b.filter(func(r: Dictionary) -> bool: return r.turn > 5.0).size(), "after_near": mn.call(b, "near"),
		"after_hidden_10": b.filter(func(r: Dictionary) -> bool: return r.hid > 0.10).size()}
	# so long before the touch where he comes down is in the picture and stays in it (s)
	var e := 0
	for i in range(a.size() - 1, -1, -1):
		if not a[i].land_in:
			break
		e += 1
	d["land_early"] = e / 60.0
	# the lip, or the edge he goes back over, in the last two thirds of it
	d["edge_late"] = sh.call(a.slice(a.size() / 3), "edge_in")
	# the tilt over the lip: from a tenth to nine tenths of it, in seconds, from where it looks up the most (so long before the lip as after it) to where it looks down the most before the fall is half over
	var up_at := 0
	for i in mini(20, a.size()):
		if a[i].pitch > a[up_at].pitch:
			up_at = i
	var down_at := up_at
	for i in range(up_at, p + (a.size() - p) / 4):
		if a[i].pitch < a[down_at].pitch:
			down_at = i
	var most: float = a[up_at].pitch - a[down_at].pitch
	var t1 := up_at
	var t9 := down_at
	for i in range(up_at, down_at + 1):
		if a[i].pitch > a[up_at].pitch - 0.1 * most:
			t1 = i
		if a[i].pitch > a[up_at].pitch - 0.9 * most:
			t9 = i + 1
	d["tilt"] = most
	d["tilt_t"] = (t9 - t1) / 60.0
	# the quickest quarter of a second of it (degrees)
	var q15 := 0.0
	for i in range(0, maxi(p, 16) - 15):
		q15 = maxf(q15, a[i].pitch - a[mini(i + 15, a.size() - 1)].pitch)
	d["tilt_15"] = q15
	# how steeply it looks down as he comes down, and until he is down
	d["dive"] = -minf(mn.call(fall, "pitch"), mn.call(b.slice(0, 12), "pitch"))
	d["peak_down"] = -a[p].pitch
	# how quickly the lip goes through the picture, in a quarter of a second (halves of its height): down as he rises, up as he comes down and after it
	var down15 := 0.0
	for i in range(0, maxi(p, 16) - 15):
		down15 = maxf(down15, a[i].edge_y - a[mini(i + 15, a.size() - 1)].edge_y)
	var up15 := 0.0
	for i in range(p, pic.size() - 15):
		if i - a.size() < 24:
			up15 = maxf(up15, minf(pic[i + 15].edge_y, 1.0) - maxf(pic[i].edge_y, -1.0))
	d["lip_down_15"] = down15
	d["lip_up_15"] = up15
	d["rise_v"] = range(0, p).map(func(i: int) -> float: return (a[i + 1].eye_y - a[i].eye_y) * 60.0).max()
	d["sink_v"] = range(p, pic.size() - 1).map(func(i: int) -> float: return (pic[i].eye_y - pic[i + 1].eye_y) * 60.0).max()
	d["room"] = a[0].room
	d["roofs"] = a[0].roofs
	d["over"] = mx.call(a, "over")
	# (where it tilts quickest, in the air and after it)
	var q := 0
	for i in pic.size():
		if pic[i].pv > pic[q].pv:
			q = i
	d["pitch_v_at"] = pic[q].f - a[0].f
	d["pitch_v_all"] = pic[q].pv
	to.append(d)
	if "--rows" in OS.get_cmdline_user_args():
		print("   %-8s %-12s %5d %.2f s %.2f m: size lip %.2f mid %.2f peak %.2f touch %.2f | peak cap %.2f lip %.2f land %.2f, lens %.2f over the lip %.2f over him pitch %.0f | lip in %.0f land in %.0f for %.2f s | near %.2f pitch %.0f/s yaw %.0f/s turn>5 %d lens %.1f m/s hid %.2f | after: size %.2f pitch %.0f yaw %.0f turn %d near %.2f" % [called, play, d.f, d.t, d.high, d.size_lip, d.size_mid, d.size_peak, d.size_touch,
			d.cap_peak, d.lip_peak, d.land_peak, d.over_lip, d.over_him, d.pitch_peak, d.lip_in, d.land_in, d.land_early, d.near, d.pitch_v, d.yaw_v, d.turn_5, d.lens_v, d.hidden, d.after_size, d.after_pitch_v, d.after_yaw_v, d.after_turn_5, d.after_near])


func _held(sim: SkaterSim, r: Dictionary) -> void:
	if not r.has("in"):
		return
	if sim._in == null:
		sim._in = SimInput.new()
	sim._in.x = (r.in as Vector2).x
	sim._in.y = (r.in as Vector2).y
