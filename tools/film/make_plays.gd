extends SceneTree
## Short plays at real places of the level, skated by scripted hands and written down as tapes the game plays (--tape=ABS.json), so that they can be filmed with the game's own
## camera and light: grinds and slides of every kind on ledges and rails, stalls on a lip, drop-ins, grabs out of a wall, pops inside the penstocks, wallrides, the end of an edge
## that runs out level with the ground.
##   godot --headless --fixed-fps 60 --path SNAP -s res://tests/make_plays.gd -- --out ABSDIR [--only name,name]
## Each play is searched for (edges and lips in the order given, from both sides, with both hands) until the simulation does what was wanted; plays.json says at what second of the tape.

const DT := 1.0 / 120.0
var wq: WorldQuery
var lv: Level
var sim: SkaterSim
var out_dir := ""
var index := {}


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _run() -> void:
	await process_frame
	lv = Level.new()
	lv.auto_load = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	wq = WorldQuery.new(root.get_world_3d())
	sim = SkaterSim.new()
	sim.setup(wq, lv.edges)
	sim.water = lv.meta.get("water", [])
	out_dir = _arg("--out", "/tmp")
	var only := _arg("--only", "").split(",", false)
	var f0 := FileAccess.get_file_as_string(out_dir + "/plays.json")
	if f0 != "":
		index = JSON.parse_string(f0)
	for g: Array in [["five0", "50", [123, 162, 164, 31, 210]], ["nosegrind", "nose", [162, 123, 164, 31, 210]], ["crook", "crook", [123, 125, 164, 162, 31]], ["smith", "smith", [162, 164, 123, 31]],
			["boardslide", "board", [4, 11, 33, 162]], ["tailslide", "tailslide", [123, 162, 164]], ["noseslide", "noseslide", [162, 123, 164]], ["fifty", "5050", [232, 230, 234]]]:
		if only.is_empty() or g[0] in only:
			_grind(g[0], g[1], g[2])
	for s: Array in [["stall_axle", "5050", 0.0, 0.0], ["stall_rock", "board", 1.0, 0.0], ["stall_nose", "noseslide", 0.0, 1.0], ["stall_tail", "tailslide", 0.0, -1.0]]:
		if only.is_empty() or s[0] in only:
			_stall(s[0], s[1], s[2], s[3])
	if only.is_empty() or "dropin" in only:
		_drop_in("dropin")
	for g: Array in [["lien", 1.0, 0.0], ["melon", -1.0, 0.0], ["method", 1.0, -1.0], ["indy", 0.0, 0.0], ["stale", -1.0, -1.0], ["air", 9.0, 9.0]]:
		if only.is_empty() or g[0] in only:
			_air(g[0], g[1], g[2])
	if only.is_empty() or "pipe" in only:
		_pipe("pipe")
	if only.is_empty() or "wallride" in only:
		_wallride("wallride")
	if only.is_empty() or "flush" in only:
		_flush("flush")
	var fa := FileAccess.open(out_dir + "/plays.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(index, " "))
	fa.close()
	quit(0)


## What came of these hands from there: [[event, time, event's own]...]; the hands as the tape has them in `tape`.
func _try(p: Vector3, d: Vector3, sp: float, secs: float, script: Array, tape: PackedByteArray) -> Array:
	tape.clear()
	sim.goofy = false
	sim.reset(p, d, sp)
	sim.events.clear()
	var inp := SimInput.new()
	var ev: Array = []
	var k := 0
	var sc := script.duplicate()
	sc.sort_custom(func(a, b): return a[0] < b[0])
	for i in int(secs / DT):
		while k < sc.size() and float(sc[k][0]) <= i * DT + 1e-6:
			inp.set(sc[k][1], sc[k][2])
			k += 1
		tape.append(clampi(int(round(inp.x * 100.0)) + 128, 0, 255))
		tape.append(clampi(int(round(inp.y * 100.0)) + 128, 0, 255))
		tape.append(inp.bits())
		var was := sim.state
		sim.tick(inp, DT)
		for e in sim.events:
			ev.append([e.e, i * DT, e])
		sim.events.clear()
		if sim.state == SkaterSim.S.WALL and was != sim.state:
			ev.append(["wall", i * DT, {}])
		if sim.state == SkaterSim.S.BAIL:
			break
	return ev


func _when(ev: Array, name: String, after := -1.0) -> float:
	for e: Array in ev:
		if e[0] == name and e[1] > after:
			return e[1]
	return -1.0


func _keep(name: String, p: Vector3, d: Vector3, sp: float, tape: PackedByteArray, t: float, what: String) -> void:
	var rest := PackedByteArray()
	# (hands off afterwards)
	for i in 480:
		rest.append(128)
		rest.append(128)
		rest.append(0)
	var all := tape.duplicate()
	all.append_array(rest)
	var fa := FileAccess.open("%s/%s.json" % [out_dir, name], FileAccess.WRITE)
	fa.store_string(JSON.stringify({"at": {"id": "start", "zone": "plaza", "pos": [p.x, p.y, p.z], "dir": [d.x, d.y, d.z], "speed": sp}, "seconds": 60.0, "total": 0, "lines": [], "tape": Marshalls.raw_to_base64(all)}))
	fa.close()
	index[name] = {"t": t, "what": what, "pos": [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)]}
	print("kept %s: %s at %.2f s (%s)" % [name, what, t, p.snapped(Vector3.ONE * 0.1)])


func _ground(p: Vector3, up := 1.2, down := 3.0) -> Vector3:
	if wq.ray(p + Vector3.UP * up, p - Vector3.UP * down) and wq.hit_n.y > 0.985:
		return wq.hit_pos
	return Vector3.INF


func _grind(name: String, type: String, ids: Array) -> void:
	var stick: Array = {"5050": [[0, 0]], "50": [[0, -1]], "nose": [[0, 1]], "crook": [[-1, 1], [1, 1]], "smith": [[1, -1], [-1, -1]], "board": [[1, 0], [-1, 0]], "noseslide": [[1, 1], [-1, 1]], "tailslide": [[-1, -1], [1, -1]]}[type]
	var tape := PackedByteArray()
	for id: int in ids:
		var P: EdgeSet.Poly = lv.edges.polys[id]
		for dir: float in [1.0, -1.0]:
			for s0: float in [0.30, 0.2, 0.4]:
				var q := lv.edges.at(id, P.length * (s0 if dir > 0.0 else 1.0 - s0))
				var c: Vector3 = q[0]
				var t: Vector3 = (q[1] as Vector3) * dir
				t.y = 0.0
				t = t.normalized()
				for out: Vector3 in [t.cross(Vector3.UP), -t.cross(Vector3.UP)]:
					for off: float in [0.40, 0.30, 0.55]:
						var from := _ground(c + out * off - t * 5.2)
						if not from.is_finite() or c.y - from.y < 0.08 or c.y - from.y > 0.8 or wq.ray(from + Vector3.UP * 0.9, from + Vector3.UP * 0.9 + t * 4.6):
							continue
						for st: Array in stick:
							var sc: Array = [[0.30, "pop", true], [0.62, "pop", false], [0.66, "lock", true], [0.68, "x", float(st[0])], [0.68, "y", float(st[1])], [1.15, "x", 0.0], [1.15, "y", 0.0], [3.2, "lock", false]]
							var ev := _try(from, t, 5.6, 2.6, sc, tape)
							for e: Array in ev:
								if e[0] == "lock" and (e[2] as Dictionary).get("type", "") == type and _when(ev, "bail") < 0.0 and sim.grind_t > 0.7:
									_keep(name, from, t, 5.6, tape, e[1], "%s on %s (%d)" % [type, P.name, id])
									return
	print("no ", name)


## Level ground to roll at a wall from.
func _foot(c: Vector3, out: Vector3) -> Vector3:
	for far: float in [5.5, 4.5, 3.6, 3.0]:
		var p := c + out * far
		if wq.ray(p + Vector3.UP * 0.2, p - Vector3.UP * 4.0) and wq.hit_n.y > 0.98:
			var q := wq.hit_pos
			if not wq.ray(q + Vector3.UP * 0.8, Vector3(c.x, q.y + 0.8, c.z) + out * 1.2) and c.y - q.y > 0.8:
				return q
	return Vector3.INF


func _lips() -> Array:
	var r: Array = []
	for id: int in [17, 19, 43, 49, 52, 27]:
		var P: EdgeSet.Poly = lv.edges.polys[id]
		for s: float in [0.5, 0.3, 0.7]:
			r.append([P, lv.edges.at(id, P.length * s)[0], P.out_at(P.length * s)])
	return r


func _at_lip(p: Vector3, d: Vector3, sp: float, y: float) -> Array:
	sim.reset(p, d, sp)
	var inp := SimInput.new()
	for i in 360:
		sim.tick(inp, DT)
		sim.events.clear()
		if sim.pos.y > y - 0.08:
			return [sim.time, sim.vel.length()]
		if sim.state == SkaterSim.S.BAIL:
			break
	return [-1.0, 0.0]


func _stall(name: String, type: String, x: float, y: float) -> void:
	var tape := PackedByteArray()
	for l: Array in _lips():
		var p := _foot(l[1], l[2])
		if not p.is_finite():
			continue
		for more: float in [0.8, 1.4, 2.0]:
			var sp := sqrt(2.0 * 9.81 * ((l[1] as Vector3).y - p.y) + more * more) + 0.35
			var at := _at_lip(p, -(l[2] as Vector3), sp, (l[1] as Vector3).y)
			if at[0] < 0.0 or at[1] > 4.4:
				continue
			var t0: float = at[0]
			var sc: Array = [[t0 - 0.5, "lock", true], [t0 - 0.12, "x", x], [t0 - 0.12, "y", y], [t0 + 0.5, "x", 0.0], [t0 + 0.5, "y", 0.0], [t0 + 1.3, "lock", false]]
			var ev := _try(p, -(l[2] as Vector3), sp, t0 + 2.4, sc, tape)
			for e: Array in ev:
				if e[0] == "lock" and (e[2] as Dictionary).get("stall", false) and (e[2] as Dictionary).get("type", "") == type and _when(ev, "bail") < 0.0:
					_keep(name, p, -(l[2] as Vector3), sp, tape, e[1], "%s stall on %s" % [type, (l[0] as EdgeSet.Poly).name])
					return
	print("no ", name)


func _drop_in(name: String) -> void:
	var tape := PackedByteArray()
	for l: Array in _lips():
		var c: Vector3 = l[1]
		var out: Vector3 = l[2]
		for back: float in [2.0, 1.4, 1.0]:
			var p := _ground(c - out * back, 0.6, 0.6)
			if not p.is_finite() or absf(p.y - c.y) > 0.15:
				continue
			var ev := _try(p, out, 1.8, 3.0, [], tape)
			if _when(ev, "drop_in") > 0.0 and _when(ev, "bail") < 0.0:
				_keep(name, p, out, 1.8, tape, _when(ev, "drop_in"), "drop-in at %s" % (l[0] as EdgeSet.Poly).name)
				return
	print("no ", name)


func _air(name: String, x: float, y: float) -> void:
	var tape := PackedByteArray()
	for l: Array in _lips():
		var p := _foot(l[1], l[2])
		if not p.is_finite():
			continue
		for sp: float in [10.0, 9.2, 8.4]:
			var at := _at_lip(p, -(l[2] as Vector3), sp, (l[1] as Vector3).y)
			if at[0] < 0.0:
				continue
			var t0: float = at[0]
			var sc: Array = [[t0 - 0.5, "pop", true], [t0 - 0.02, "pop", false]]
			if x < 5.0:
				sc.append_array([[t0 + 0.12, "x", x], [t0 + 0.12, "y", y], [t0 + 0.16, "grab", true], [t0 + 0.26, "x", 0.0], [t0 + 0.26, "y", 0.0], [t0 + 0.85, "grab", false]])
			var ev := _try(p, -(l[2] as Vector3), sp, t0 + 2.6, sc, tape)
			var ta := _when(ev, "air", t0 - 0.15)
			var tl := _when(ev, "land", ta)
			if ta > 0.0 and tl - ta > 0.8 and _when(ev, "bail") < 0.0 and (x > 5.0 or _when(ev, "grab") > 0.0):
				_keep(name, p, -(l[2] as Vector3), sp, tape, ta, "%s out of %s, %.2f s in the air" % [name, (l[0] as EdgeSet.Poly).name, tl - ta])
				return
	print("no ", name)


func _pipe(name: String) -> void:
	var tape := PackedByteArray()
	for v: Dictionary in lv.meta.volumes:
		if v.get("reverb", "") != "pipe":
			continue
		var a := Vector3(v.box[0][0], v.box[0][1], v.box[0][2])
		var b := Vector3(v.box[1][0], v.box[1][1], v.box[1][2])
		for end: float in [1.0, -1.0]:
			for turn: float in [0.0, 25.0, 40.0]:
				var d := Vector3(0, 0, end).rotated(Vector3.UP, deg_to_rad(turn))
				var p := _ground(Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, (b.z if end < 0.0 else a.z) + end * 0.3), 0.2, 4.0)
				if not p.is_finite():
					continue
				for t: float in [0.45, 0.35, 0.55]:
					var ev := _try(p, d, 6.2, 2.2, [[t - 0.2, "pop", true], [t, "pop", false], [t + 0.12, "grab", true], [t + 0.5, "grab", false]], tape)
					var ta := _when(ev, "pop")
					if ta > 0.0 and _when(ev, "land", ta) - ta > 0.35 and _when(ev, "bail") < 0.0:
						_keep(name, p, d, 6.2, tape, ta, "popped inside the %s" % v.name)
						return
	print("no ", name)


func _wallride(name: String) -> void:
	var tape := PackedByteArray()
	for sp: Dictionary in lv.meta.spots:
		if sp.kind != "wall":
			continue
		var c := Vector3(sp.pos[0], sp.pos[1], sp.pos[2])
		for k in 16:
			var d := Vector3(1, 0, 0).rotated(Vector3.UP, TAU * k / 16.0)
			if not wq.ray(c + Vector3.UP * 0.3, c + Vector3.UP * 0.3 + d * 4.0) or absf(wq.hit_n.y) > 0.05:
				continue
			var w := wq.hit_pos
			var n := wq.hit_n
			var along := n.cross(Vector3.UP).normalized()
			for s: float in [1.0, -1.0]:
				var go := (along * s).rotated(Vector3.UP, 0.0)
				var v := (go - n * tan(deg_to_rad(16.0))).normalized()
				for far: float in [1.5, 1.2, 1.8]:
					var p := _ground(w + n * far - go * 4.0, 0.8, 3.0)
					if not p.is_finite() or wq.ray(p + Vector3.UP * 0.8, p + Vector3.UP * 0.8 + v * 2.6):
						continue
					for tp: float in [0.45, 0.6]:
						var ev := _try(p, v, 7.6, 2.4, [[tp - 0.3, "pop", true], [tp, "pop", false], [tp + 0.05, "lock", true], [tp + 1.1, "lock", false]], tape)
						if _when(ev, "wall") > 0.0 and _when(ev, "bail") < 0.0:
							_keep(name, p, v, 7.6, tape, _when(ev, "wall"), "wallride at %s" % sp.name)
							return
	print("no ", name)


func _flush(name: String) -> void:
	var tape := PackedByteArray()
	for id: int in [210, 211, 212, 213, 221, 222, 219, 46, 255, 256, 209, 208, 250, 178, 180]:
		var P: EdgeSet.Poly = lv.edges.polys[id]
		for dir: float in [1.0, -1.0]:
			var far := minf(P.length * 0.6, 6.5)
			var q := lv.edges.at(id, P.length - far if dir > 0.0 else far)
			var c: Vector3 = q[0]
			var t: Vector3 = (q[1] as Vector3) * dir
			t.y = 0.0
			t = t.normalized()
			for out: Vector3 in [t.cross(Vector3.UP), -t.cross(Vector3.UP)]:
				var from := _ground(c + out * 0.40 - t * 4.4, 1.4, 2.0)
				if not from.is_finite():
					continue
				var ev := _try(from, t, 6.0, 3.4, [[0.15, "pop", true], [0.45, "pop", false], [0.48, "lock", true]], tape)
				for e: Array in ev:
					if e[0] == "grind_end" and (e[2] as Dictionary).get("why", "") == "end" and sim_lead(ev, e[1]) and _when(ev, "bail") < 0.0 and float((e[2] as Dictionary).get("dur", 0.0)) > 0.4:
						_keep(name, from, t, 6.0, tape, e[1], "off the end of %s (%d)" % [P.name, id])
						return
	print("no ", name)


## Was it one that runs out: he is in the air for a moment and down on the ground again at once?
func sim_lead(ev: Array, t: float) -> bool:
	var l := _when(ev, "land", t)
	return l > 0.0 and l - t < 0.45
