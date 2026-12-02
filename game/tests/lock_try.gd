extends SceneTree
## Every jump of saved runs in which LOCK was down: how near the board itself (its wood, 0.80 x 0.205 m, as it lies) came to an edge at the
## edge's height, under what angle, and what came of it.
##   godot --headless --fixed-fps 60 --path game -s res://tests/lock_try.gd -- --tapes ABS,ABS... [--json ABS] [--all] [--show F0-F1,F0-F1...]
## --show: of the (one) tape, every second frame between these two: where he is, what is down, and the nearest edge.
## --dump ABS: the misses of these tapes, with what everything in the simulation was 0.5 s before each jump; --from ABS: those jumps again from there,
## with the hands of the tape, on this simulation (so a miss of one simulation can be looked at on another); --only F: every second frame of one.
## A row: tape and time of the pop, when LOCK went down (seconds after the pop), what came of it; then the nearest edge: how far the wood
## was from it across (0 = over it or touching it), how high over it the wheels were then, the angle of the way to the edge, its kind.
## `should`: the wood came to within 0.03 m of the edge at its height (wheels 0.10 under it to 0.06 over it, going down or level), LOCK held, the way at
## 50 degrees to it or less: a skater would have been on it.

const HALF_L := 0.40
const HALF_W := 0.1025
var rows: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


## Distance in the plane of the board from its rectangle to the line a-b, and where on the line that is.
static func wood_to(sim: SkaterSim, a: Vector3, b: Vector3) -> Dictionary:
	var f := sim.fwd
	var u := sim.up
	var r := f.cross(u)
	var la := a - sim.pos
	var lb := b - sim.pos
	var ax := Vector3(la.dot(f), la.dot(u), la.dot(r))
	var bx := Vector3(lb.dot(f), lb.dot(u), lb.dot(r))
	var n := clampi(int(ax.distance_to(bx) / 0.02), 2, 600)
	var best := {"d": 99.0, "y": 0.0}
	for i in n + 1:
		var p := ax.lerp(bx, float(i) / n)
		var dx := maxf(absf(p.x) - HALF_L, 0.0)
		var dz := maxf(absf(p.z) - HALF_W, 0.0)
		var d := sqrt(dx * dx + dz * dz)
		if d < best.d or d == best.d and absf(p.y) < absf(best.y):
			best = {"d": d, "y": p.y, "x": p.x, "z": p.z}
	return best


func _run() -> void:
	await process_frame
	var lv := Level.new()
	lv.auto_load = false
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	var wq := WorldQuery.new(root.get_world_3d())
	var all := "--all" in OS.get_cmdline_user_args()
	if _arg("--from", "") != "":
		_again(lv, wq)
		quit(0)
		return
	for tape in _arg("--tapes", "").split(","):
		_tape(tape, lv, wq)
	var n := {"jumps": 0, "locked": 0, "should": 0, "near": 0}
	for r: Dictionary in rows:
		n.jumps += 1
		n.locked += int(r.got == "lock")
		if r.got != "lock" and r.should:
			n.should += 1
		if all or r.got != "lock":
			print("%s %7.2f f%d L %+.2f..%+.2f %-22s wood %.2f m off, wheels %+.2f, %3.0f deg, v %.1f %s #%d %s%s" % [r.tape, r.t, r.frame, r.l0, r.l1, r.got + (" " + r.why if r.why != "" else ""), r.d, -r.y, r.ang, r.v, r.kind, r.poly, r.name, "   <- SHOULD" if r.should and r.got != "lock" else ""])
	print(n)
	var dump := _arg("--dump", "")
	if dump != "":
		var fd := FileAccess.open(dump, FileAccess.WRITE)
		fd.store_string(var_to_str(rows.filter(func(r): return r.got != "lock" and r.has("state"))))
		fd.close()
		for r: Dictionary in rows:
			r.erase("state")
	var out := _arg("--json", "")
	if out != "":
		var fa := FileAccess.open(out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"n": n, "rows": rows}, " "))
		fa.close()
	quit(0)


func _tape(path: String, lv: Level, wq: WorldQuery) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var buf := Marshalls.base64_to_raw(d.tape)
	var sim := SkaterSim.new()
	sim.setup(wq, lv.edges)
	sim.water = lv.meta.get("water", [])
	var at: Dictionary = d.at
	sim.reset(Vector3(at.pos[0], at.pos[1], at.pos[2]), Vector3(at.dir[0], at.dir[1], at.dir[2]), float(at.get("speed", 0.0)), int(at.get("seed", 1)))
	var inp := SimInput.new()
	var downs: Array = d.downs if d.get("downs") is Array else []
	var down_i := 0
	sim.waits = d.get("downs") is Array
	var cur := {}
	var ring: Array = []
	var ring_at: Array = []
	var shows: Array = []
	for q in _arg("--show", "").split(",", false):
		shows.append([int(q.get_slice("-", 0)), int(q.get_slice("-", 1))])
	for i in buf.size() / 3:
		Session.unpack(buf, 3 * i, inp)
		if i % 6 == 0:
			var st := {}
			for f: String in SkaterSim.SNAP:
				st[f] = sim.get(f)
			ring.append([i, st])
			if ring.size() > 14:
				ring.pop_front()
		if sim.waits and sim.state == SkaterSim.S.BAIL:
			var up: Array = downs[down_i] if down_i < downs.size() else []
			sim.is_up = not up.is_empty() and i + 1 >= int(up[0])
			sim.lies_at = Vector3(int(up[1]) / 1000.0, int(up[2]) / 1000.0, int(up[3]) / 1000.0) if up.size() >= 4 else Vector3.INF
		sim.tick(inp, 1.0 / 120.0)
		for e in sim.events:
			match e.e:
				"respawn":
					down_i += 1
				"air":
					ring_at = ring.duplicate()
					cur = {"tape": path.get_file().get_basename(), "t": i / 120.0, "i": i, "frame": i / 2, "l0": 9.0, "l1": -9.0, "got": "", "why": "", "d": 9.0, "y": 0.0, "ang": 0.0, "v": 0.0, "kind": "", "poly": -1, "name": "", "should": false, "from": e.kind}
				"missed":
					if not cur.is_empty():
						cur.why = "%s %.2f" % [e.why, e.off]
				"lock", "land", "bail", "wall":
					if not cur.is_empty():
						cur.got = e.e if e.e != "bail" else "bail: " + String(e.why)
		if not cur.is_empty() and sim.state == SkaterSim.S.AIR:
			if inp.lock:
				cur.l0 = minf(cur.l0, (i - int(cur.i)) / 120.0)
				cur.l1 = (i - int(cur.i)) / 120.0
			_nearest(sim, cur, inp.lock)
		for q: Array in shows:
			if i / 2 >= q[0] and i / 2 <= q[1]:
				_show(sim, inp, i)
		sim.events.clear()
		if not cur.is_empty() and cur.got != "":
			if cur.l1 > -9.0 and (cur.got == "lock" or cur.d < 1.3):
				for q: Array in ring_at:
					if int(cur.i) - int(q[0]) <= 60:
						cur["i0"] = q[0]
						cur["state"] = q[1]
						cur["path"] = path
						break
				rows.append(cur)
			cur = {}
	print(path.get_file(), " ", buf.size() / 360.0, " s")


func _nearest(sim: SkaterSim, cur: Dictionary, held: bool) -> void:
	if sim.vel.y > 1.2 or sim.vert_air:
		return
	for id in sim.edges.near(sim.pos):
		var a := sim.edges.seg_a[id]
		var b := sim.edges.seg_b[id]
		if (b - a).length() < 1e-4:
			continue
		var w := wood_to(sim, a, b)
		# the edge's height from the wheels: y < 0 = the wheels are over it
		if w.y < -0.10 or w.y > 0.12 or w.d >= float(cur.d):
			continue
		var P := sim.edges.polys[sim.edges.seg_poly[id]]
		var tan := Vector3(b.x - a.x, 0, b.z - a.z)
		var hv := Vector3(sim.vel.x, 0, sim.vel.z)
		var ang := 90.0
		if tan.length() > 0.05 and hv.length() > 0.3:
			ang = rad_to_deg(hv.angle_to(tan))
			ang = minf(ang, 180.0 - ang)
		cur.d = float(w.d)
		cur.y = float(w.y)
		cur.ang = ang
		cur.v = hv.length()
		cur.kind = P.kind
		cur.poly = P.id
		cur.name = P.name
		if held and w.d <= 0.03 and w.y >= -0.06 and w.y <= 0.10 and ang <= 50.0:
			cur.should = true


func _show(sim: SkaterSim, inp: SimInput, i: int) -> void:
	var ev := ""
	for e in sim.events:
		if not e.e in ["load", "pop_start"]:
			var q: Dictionary = e.duplicate()
			for k in ["e", "t", "pos", "surf", "over", "up"]:
				q.erase(k)
			ev += " [%s %s]" % [e.e, str(q).replace("\"", "")]
	if i % 4 != 0 and ev == "":
		return
	var keys := ""
	for k in ["pop", "flip", "grab", "lock", "left", "right", "push"]:
		if inp.get(k):
			keys += k + " "
	var best := {"d": 9.0}
	var which := ""
	for id in sim.edges.near(sim.pos):
		var w := wood_to(sim, sim.edges.seg_a[id], sim.edges.seg_b[id])
		if absf(w.y) < 1.2 and w.d < best.d:
			best = w
			var P := sim.edges.polys[sim.edges.seg_poly[id]]
			var t := sim.edges.seg_b[id] - sim.edges.seg_a[id]
			var a := rad_to_deg(Vector3(sim.vel.x, 0, sim.vel.z).angle_to(Vector3(t.x, 0, t.z))) if Vector3(t.x, 0, t.z).length() > 0.01 else 0.0
			which = "%s #%d %s: wood %.2f m off, wheels %+.2f, %3.0f deg" % [P.kind, P.id, P.name, w.d, -float(w.y), minf(a, 180.0 - a)]
	print("f%d %s (%.2f %.2f %.2f) v %.1f (%+.1f up) up.y %.2f fwd.y %+.2f bal %+.2f aim %d %s| x%+.1f y%+.1f %s| %s%s" % [i / 2, SkaterSim.S.keys()[sim.state], sim.pos.x, sim.pos.y, sim.pos.z, sim.vel.length(), sim.vel.y, sim.up.y, sim.fwd.y, sim.bal, sim.aim_poly, "vert " if sim.vert_air else "", inp.x, inp.y, keys, which, ev])


## The misses of a dump again, on this simulation.
func _again(lv: Level, wq: WorldQuery) -> void:
	var list: Array = str_to_var(FileAccess.get_file_as_string(_arg("--from", "")))
	var n := 0
	var only := int(_arg("--only", "-1"))
	for r: Dictionary in list:
		if only >= 0 and int(r.frame) != only:
			continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(r.path))
		var buf := Marshalls.base64_to_raw(d.tape)
		var sim := SkaterSim.new()
		sim.setup(wq, lv.edges)
		sim.water = lv.meta.get("water", [])
		sim.reset(Vector3(0, 0, 0), Vector3(0, 0, -1), 0.0, 1)
		for f: String in r.state:
			if f in sim:
				sim.set(f, r.state[f])
		var inp := SimInput.new()
		var got := ""
		for i in range(int(r.i0), mini(int(r.i0) + 200, buf.size() / 3)):
			Session.unpack(buf, 3 * i, inp)
			sim.tick(inp, 1.0 / 120.0)
			if only >= 0:
				_show(sim, inp, i)
			for e in sim.events:
				if i > int(r.i) and got == "":
					match e.e:
						"lock":
							got = "ON IT: %s %s%s, aimed %.2f m, from %.2f m" % [e.type, lv.edges.polys[int(e.poly)].name, " (stall)" if e.get("stall", false) else "", e.aim, e.dist]
						"land", "bail", "wall":
							got = "%s %s" % [e.e, e.get("why", "")]
						"missed":
							got = "missed: " + e.why
				elif e.e == "missed" and got.begins_with("land"):
					got = "landed; told: " + e.why
			sim.events.clear()
		n += int(got.begins_with("ON IT"))
		print("%s f%d LOCK %+.2f..%+.2f, then: %s %s, wood %.2f m off %s at %.0f deg -> now: %s" % [r.tape, r.frame, r.l0, r.l1, r.got, r.why, r.d, r.name, r.ang, got])
	print("%d of %d are on it now" % [n, list.size()])
