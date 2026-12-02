extends TestCase
## The moment a grind begins and the moment it ends, as drawn, however fast he comes: 3 to 9 m/s. The board and his feet go there; they are not put
## there. From 0.06 s before the lock to 0.12 s after it, and from 0.12 s before the end to 0.05 s after it, 60 pictures a second: nothing of the
## board and neither foot goes more than 30 mm in one picture besides the way it was going (the measure of t43: what a picture does that fits neither
## the one before nor the one after). Between any of them: nothing of it in the edge (5 mm), on it within 0.10 s and from then on (8 mm); 0.12 s after
## the lock the board is as level as it will be (6 degrees).
##
## Every edge, grind and speed, its sides in turn: T54_FULL=1 (both sides of each: 2) T54_OUT=/path/base, writes base.json and base.txt; one: T54_ONLY=edge:grind[:speed]
## [T54_TRACE=1]; every edge of the real place at 3, 6 and 9 m/s: T54_LEVEL=/path/base.

const T43 := preload("res://tests/cases/t43_ledges.gd")
const MOST := 30.0               # mm
const LEVEL := 6.0               # degrees
const BEFORE := 0.06
const AFTER := 0.12
const LAST := 0.12
const THEN := 0.05
const SPEEDS := [3.0, 4.5, 6.0, 7.5, 9.0]
const EDGES := ["kerb15", "ledge45", "flatbar", "round", "handrail", "hubba", "coping", "curve"]


## What a picture does that fits neither its neighbours (mm). a, b, c, d: where the points were in four pictures one after the other.
static func odd(a: PackedVector3Array, b: PackedVector3Array, c: PackedVector3Array, d: PackedVector3Array) -> float:
	var most := 0.0
	for k in a.size():
		var v := c[k] - b[k]
		most = maxf(most, v.distance_to(Geometry3D.get_closest_point_to_segment(v, b[k] - a[k], d[k] - c[k])) * 1000.0)
	return most


## Heel and toe of both feet, in the world.
static func soles(an: RiderAnimator) -> PackedVector3Array:
	var out := PackedVector3Array()
	var rig := an.rig
	for bone: int in [RiderRig.LF, RiderRig.RF]:
		var g: Transform3D = rig.g[bone]
		var q := (g.basis * (rig.rest_g[bone].basis.inverse())).get_rotation_quaternion()
		var sole := g.origin - q * Vector3(0, rig.ankle_h, -rig.sole_shift)
		for z: float in [-0.10, 0.11]:
			out.append(an.global_transform * (sole + q * Vector3(0, 0, z)))
	return out


## The same place, come at with another speed: as far from it in time, as fast across.
static func faster(pl: Dictionary, v: float) -> Dictionary:
	var out := pl.duplicate()
	var by := v / float(pl.v)
	var at: Vector3 = pl.at
	at.z *= by
	out.at = at
	out.v = v
	out.dir = rad_to_deg(atan(tan(deg_to_rad(float(pl.dir))) / by))
	return out


## (spoil: what a test of this test does to a picture: [t, board's place, soles] -> [board's place, soles])
static func measure(sim: SkaterSim, an: RiderAnimator, pl: Dictionary, kind: String, s: float, type: String, way: Array, v: float, spoil := Callable()) -> Dictionary:
	var ends := PackedVector3Array([Vector3(0, 0.1, -0.4), Vector3(0, 0.1, 0.4), Vector3(0.1, 0.1, 0), Vector3(-0.1, 0.1, 0)])
	var pics: Array = []          # [t, board's ends, soles, up, on it]
	var r := T43.play(sim, an, pl, kind, s, type, way, func(xf: Transform3D, i: Dictionary) -> Transform3D:
		var feet := soles(an)
		if spoil.is_valid():
			var q: Array = spoil.call(i.t, xf, feet)
			xf = q[0]
			feet = q[1]
		pics.append([i.t, xf * ends, feet, xf.basis.y, i.grind, xf])
		if OS.has_environment("T54_TRACE") and "lie" in an:
			print("      %.3f guess %s come %.3f near %s as %s aim %d in %.3f land %.3f" % [i.t, an.guess, an.come, an.lie.near, an.lie.type, sim.aim_poly, sim.aim_in, sim.land_t])
		return xf)
	var out := {"edge": kind, "type": type, "side": int(s), "ok": r.ok, "got": r.got, "v": v, "way": way, "end": r.end, "lock_t": r.lock_t, "end_t": r.end_t, "board": 0.0, "board_at": "", "feet": 0.0, "feet_at": "", "tilt": 0.0, "deep": r.deep, "deep_at": r.when, "gap": r.gap, "touch": r.touch, "n": 0}
	if not r.ok:
		return out
	var lock: float = r.lock_t
	var end: float = r.end_t if r.end_t >= 0.0 else 99.0
	var then := Vector3.ZERO
	var later := Vector3.ZERO
	for i in pics.size():
		var t: float = pics[i][0]
		if pics[i][4] and t <= lock + AFTER + 0.001:
			then = pics[i][3]
		if pics[i][4] and t <= lock + AFTER + 0.10 + 0.001:
			later = pics[i][3]
		var near_lock := t > lock - BEFORE - 0.001 and t < lock + AFTER + 0.001
		var near_end := t > end - LAST - 0.001 and t < end + THEN + 0.001
		if i < 3 or i + 1 >= pics.size() or not (near_lock or near_end):
			continue
		out.n += 1
		var b := odd(pics[i - 2][1], pics[i - 1][1], pics[i][1], pics[i + 1][1])
		var f := odd(pics[i - 2][2], pics[i - 1][2], pics[i][2], pics[i + 1][2])
		if OS.has_environment("T54_TRACE"):
			var on_it: PackedVector3Array = (pics[i][5] as Transform3D).affine_inverse() * (pics[i][2] as PackedVector3Array)
			print("      %.3f (%+.3f from the lock, %+.3f from the end)  board %5.1f  feet %5.1f  up %s   on the board: left %s %s right %s %s" % [t, t - lock, t - end, b, f, pics[i][3].snapped(Vector3.ONE * 0.001), on_it[0].snapped(Vector3.ONE * 0.001), on_it[1].snapped(Vector3.ONE * 0.001), on_it[2].snapped(Vector3.ONE * 0.001), on_it[3].snapped(Vector3.ONE * 0.001)])
		if b > out.board:
			out.board = b
			out.board_at = "%+.2f s from the %s" % ([t - lock, "lock"] if near_lock and t - lock < end - t else [t - end, "end"])
		if f > out.feet:
			out.feet = f
			out.feet_at = "%+.2f s from the %s" % ([t - lock, "lock"] if near_lock and t - lock < end - t else [t - end, "end"])
	if then != Vector3.ZERO and later != Vector3.ZERO and kind in ["kerb15", "ledge45", "flatbar", "round", "coping"]:
		out.tilt = rad_to_deg(then.angle_to(later))
	return out


func test_nothing_is_put_there() -> void:
	if OS.has_environment("T54_LEVEL"):
		return
	var only := OS.get_environment("T54_ONLY")
	var full := OS.has_environment("T54_FULL")
	var both := OS.get_environment("T54_FULL") == "2"
	var base := OS.get_environment("T54_OUT")
	var log_to := base + ".jsonl" if base != "" else ""
	var done := T43._done(log_to)
	var tc = T43.new()
	tc.tree = tree
	tc.begin()
	var kinds: Array = EDGES.filter(func(e: String) -> bool: return only == "" or only.get_slice(":", 0) in ["", e])
	var w: Dictionary = await tc._build(kinds)
	var an := T43.make(tc.holder, w.sim, true)
	var rows: Array = []
	for kind: String in kinds:
		var types: Array = T43.BAR if kind in T43.BARS else T43.LEDGE
		for ti in types.size():
			var type: String = types[ti]
			var k := EDGES.find(kind) * 9 + ti + 1
			for vi in SPEEDS.size():
				var v: float = SPEEDS[vi]
				if only != "":
					if only.get_slice_count(":") > 1 and not only.get_slice(":", 1) in ["", type] or only.get_slice_count(":") > 2 and absf(float(only.get_slice(":", 2)) - v) > 0.01:
						continue
				elif not full and vi != k % SPEEDS.size():
					continue
				for side: float in ([1.0, -1.0] if both or only != "" else [1.0 if (k + vi) % 2 == 0 else -1.0]):
					var n := k + vi + (2 if side < 0.0 else 0)
					var key := "%s|%s|%d|%.1f" % [kind, type, int(side), v]
					if done.has(key):
						rows.append(done[key])
						continue
					var r := measure(w.sim, an, faster(w.places["%s%+d" % [kind, int(side)]], v), kind, side, type, [n % 2 == 1, n % 4 > 1, "pop" if v < 5.0 else ["end", "pop", "end", "side"][n % 4]], v)
					rows.append(r)
					T43._note(log_to, key, r)
					if only != "":
						print(line(r))
	tc.finish()
	_judge(rows)
	if base != "":
		_write(base, rows, ["%-9s %-9s", "edge", "type"])


## What it is there for it sees: one picture with the board, or a foot, 35 mm further than its neighbours say; a board that is not level yet 0.12 s after
## the lock; and nothing where nothing was done.
func test_it_sees_what_is_planted() -> void:
	if OS.has_environment("T54_LEVEL") or OS.get_environment("T54_ONLY") != "" or OS.has_environment("T54_OUT"):
		return
	var tc = T43.new()
	tc.tree = tree
	tc.begin()
	var w: Dictionary = await tc._build(["ledge45"])
	var an := T43.make(tc.holder, w.sim, true)
	var pl := faster(w.places["ledge45+1"], 6.0)
	var way := [false, false, "pop"]
	var good := measure(w.sim, an, pl, "ledge45", 1.0, "board", way, 6.0)
	check(good.ok and good.board <= MOST and good.feet <= MOST and good.tilt <= LEVEL, "the play itself: %s" % line(good))
	var at := {"lock": good.lock_t, "lock + 0.10": good.lock_t + 0.10, "end - 0.08": good.end_t - 0.08}
	for name: String in at:
		var when: float = at[name]
		var b := measure(w.sim, an, pl, "ledge45", 1.0, "board", way, 6.0, func(t: float, xf: Transform3D, feet: PackedVector3Array) -> Array:
			return [Transform3D(xf.basis, xf.origin + Vector3(0.035 if t > when - 0.004 else 0.0, 0, 0)), feet])
		check(b.board > MOST, "the board 35 mm further in from %s on: %.1f" % [name, b.board])
		var f := measure(w.sim, an, pl, "ledge45", 1.0, "board", way, 6.0, func(t: float, xf: Transform3D, feet: PackedVector3Array) -> Array:
			if absf(t - when) < 0.004:
				feet[1] += Vector3(0.035, 0, 0)
			return [xf, feet])
		check(f.feet > MOST, "a toe 35 mm aside at %s: %.1f" % [name, f.feet])
	var tilted := measure(w.sim, an, pl, "ledge45", 1.0, "board", way, 6.0, func(t: float, xf: Transform3D, feet: PackedVector3Array) -> Array:
		return [Transform3D(xf.basis * Basis(Vector3.RIGHT, deg_to_rad(9.0 * smoothstep(good.lock_t + 0.22, good.lock_t + 0.12, t))), xf.origin), feet])
	check(tilted.tilt > LEVEL, "9 degrees until 0.12 s after the lock: %.1f" % tilted.tilt)
	tc.finish()


static func line(r: Dictionary) -> String:
	return "   %-9s %-9s %+d %.1f m/s %-22s %s got %-9s lock %.2f end %.2f %-6s board %5.1f (%s) feet %5.1f (%s) tilt %4.1f deep %4.1f gap %4.1f touch %.2f" % [r.edge, r.type, int(r.side), r.v, str(r.way), "ok " if r.ok else "NOT", r.got, r.lock_t, r.end_t, r.end, r.board, r.board_at, r.feet, r.feet_at, r.tilt, r.deep, r.gap, r.touch]


## Put into the air a hand over the middle of an edge, going along it with that speed and down on to it.
static func over(wq: WorldQuery, P: EdgeSet.Poly, d: float, v: float) -> Dictionary:
	var x := P.length * 0.5 - d * 0.19 * v
	if x < 0.10 or x > P.length - 0.10:
		return {}
	var t := (T43._on(P, minf(x + 0.05, P.length)) - T43._on(P, maxf(x - 0.05, 0.0))).normalized() * d
	var r := t.cross(Vector3.UP).normalized()
	var out := P.out_at(x)
	var s := 1.0
	if out != Vector3.ZERO:
		s = 1.0 if out.dot(r) < 0.0 else -1.0
	var off := -r * s
	var e := T43._on(P, x)
	return {"at": e + Vector3(0, 0.34, 0) + off * 0.10, "dir": rad_to_deg(atan2(t.x, -t.z)), "v": 0.0, "drop": t * v + Vector3(0, -0.5, 0) - off * 0.25, "pop": -1.0, "lock": 0.03, "stick": 0.0, "wq": wq, "poly": P, "cx": e.x, "most": 0.60, "s": s}


func test_the_level() -> void:
	if not OS.has_environment("T54_LEVEL"):
		return
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	var wq := WorldQuery.new(holder.get_world_3d())
	var sim: SkaterSim = T43.Asked.new()
	sim.setup(wq, lv.edges)
	var an := T43.make(holder, sim, true)
	var base := OS.get_environment("T54_LEVEL")
	var done := T43._done(base + ".jsonl")
	var rows: Array = []
	var k := 0
	for P: EdgeSet.Poly in lv.edges.polys:
		var types: Array = T43.BAR if P.out == Vector3.ZERO and P.kind == "rail" else T43.LEDGE
		for d: float in [1.0, -1.0]:
			for v: float in [3.0, 6.0, 9.0]:
				k += 1
				if OS.has_environment("T54_EDGE") and int(OS.get_environment("T54_EDGE")) != P.id:
					continue
				var pl := over(wq, P, d, v)
				if pl.is_empty():
					continue
				var type: String = types[k % types.size()]
				var key := "%d|%d|%.1f|%s" % [P.id, int(d), v, type]
				if done.has(key):
					rows.append(done[key])
					continue
				var r := measure(sim, an, pl, "level", pl.s, type, [k % 2 == 1, false, "end"], v)
				r["edge"] = P.kind
				r["id"] = P.id
				r["name"] = P.name
				r["d"] = int(d)
				rows.append(r)
				T43._note(base + ".jsonl", key, r)
				if OS.has_environment("T54_EDGE"):
					print(line(r))
	_judge(rows)
	_write(base, rows, ["%-9s %-9s", "edge", "type"])


func _judge(rows: Array) -> void:
	var lost := 0
	for r: Dictionary in rows:
		var what := "%s on %s at %.1f m/s (side %+d)" % [r.type, "%s %d (%s)" % [r.edge, r.id, r.name] if r.has("id") else r.edge, r.v, r.side]
		if not r.ok:
			lost += 1
			continue
		check(r.board <= MOST, "%s: the board is put %.0f mm further, %s" % [what, r.board, r.board_at])
		check(r.feet <= MOST, "%s: a foot is put %.0f mm further, %s" % [what, r.feet, r.feet_at])
		check(r.tilt <= LEVEL, "%s: %.1f degrees from how it will lie, 0.12 s after the lock" % [what, r.tilt])
		check(r.deep <= T43.DEEP, "%s: %.1f mm inside at %+.2f s" % [what, r.deep, r.deep_at])
		check(r.gap <= T43.GAP, "%s: %.1f mm over it" % [what, r.gap])
		check(r.touch <= 0.101 and (r.touch >= 0.0 or r.end_t >= 0.0 and r.end_t < r.lock_t + 0.10), "%s: touches it after %.2f s" % [what, r.touch])
	info["plays, not locked"] = [rows.size(), lost]
	var most := {}
	for x: String in ["board", "feet", "tilt", "deep", "gap"]:
		most[x] = snappedf(rows.filter(func(r: Dictionary) -> bool: return r.ok).map(func(r: Dictionary) -> float: return r[x]).max(), 0.1)
	info["most"] = most
	if not rows[0].has("id"):
		check(lost <= rows.size() / 6.0, "%d of %d did not get on" % [lost, rows.size()])


func _write(base: String, rows: Array, by_what: Array) -> void:
	var by := {}
	for r: Dictionary in rows:
		for key: String in [String(by_what[0]) % [r[by_what[1]], r[by_what[2]]], "%-9s %.1f m/s" % [r[by_what[1]], r.v], "all       %.1f m/s" % r.v, "all"]:
			var g: Dictionary = by.get(key, {"n": 0, "lost": 0, "board": 0.0, "feet": 0.0, "tilt": 0.0, "deep": 0.0, "gap": 0.0, "touch": 0.0, "b30": 0, "f30": 0})
			g.n += 1
			if not r.ok:
				g.lost += 1
			else:
				for x: String in ["board", "feet", "tilt", "deep", "gap", "touch"]:
					g[x] = maxf(g[x], r[x])
				g.b30 += 1 if r.board > MOST else 0
				g.f30 += 1 if r.feet > MOST else 0
			by[key] = g
	var txt := "the first 0.12 s of a lock and the last 0.12 s of a grind, whole body, drawn pictures, 60 a second (tests/cases/t54_locks.gd)\n"
	txt += "board, feet: mm that the worst picture goes besides the way it was going (limit %.0f), and plays with more; tilt: degrees 0.12 s after the lock from how it lies later; deep: mm inside; gap: mm over; touch: s after the lock\n\n" % MOST
	txt += "%-22s %5s %6s %6s %5s %6s %5s %5s %5s %5s %6s\n" % ["edge, grind or speed", "plays", "lost", "board", ">30", "feet", ">30", "tilt", "deep", "gap", "touch"]
	var keys := by.keys()
	keys.sort()
	for key: String in keys:
		var g: Dictionary = by[key]
		txt += "%-22s %5d %6d %6.1f %5d %6.1f %5d %5.1f %5.1f %5.1f %6.2f\n" % [key, g.n, g.lost, g.board, g.b30, g.feet, g.f30, g.tilt, g.deep, g.gap, g.touch]
	DirAccess.make_dir_recursive_absolute(base.get_base_dir())
	var f := FileAccess.open(base + ".txt", FileAccess.WRITE)
	f.store_string(txt)
	f = FileAccess.open(base + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"limits": {"mm": MOST, "degrees": LEVEL, "deep": T43.DEEP, "gap": T43.GAP}, "plays": rows}, " "))
