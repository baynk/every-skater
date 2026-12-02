extends SceneTree
## Does what a lesson says come, for hands that are not exact, in the level as it is? The simulation alone (no session, no grind help: what is asked for here has no edge).
##   godot --headless --fixed-fps 60 --path game -s res://tests/lesson_try.gd -- MODE [--n 200] [--seed 1] [--every 1] [--help]
## spin   POP down, TURN so long after it, POP let go of, TURN kept down until the landing: how often it comes round (300 degrees and more), by the orders that were told
## lip    from the floor at a wall of every bowl and quarter, at so many m/s: LOCK held from so early, with W (push) or without, with POP or without: how often he stands on it
## wall   at every wall that can be ridden, on a slant of so many degrees, at so many m/s: LOCK held as he comes to it (no jump), or a jump with LOCK: how often he rides it
## air    up a wall, POP held through the curve, let go of near the top: how often the simulation tells a push of the legs ("pump"), and how often there is an air

const DT := 1.0 / 120.0
const BowlTry := preload("res://tests/bowl_try.gd")

var rng := RandomNumberGenerator.new()
var sim: SkaterSim
var wq: WorldQuery
var lv: Level
var inp := SimInput.new()
var aim: RefCounted = null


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
	rng.seed = int(_arg("--seed", "1"))
	if OS.get_cmdline_user_args().has("--help") and ResourceLoader.exists("res://src/game/aim_help.gd"):
		aim = load("res://src/game/aim_help.gd").new()
		aim.call("setup", sim)
	for m: String in OS.get_cmdline_user_args():
		match m:
			"spin":
				_spin(int(_arg("--n", "200")))
			"lip":
				_lip(int(_arg("--n", "6")))
			"wall":
				_wall(int(_arg("--n", "3")))
			"air":
				_air(int(_arg("--n", "6")))
			"kerb":
				_kerb(int(_arg("--n", "10")))
			"wallspots":
				_wallspots(int(_arg("--n", "10")))
			"faces":
				for w: Array in _walls():
					print("  face %s at %s normal %s floor %.2f" % [w[0], str(w[1]), str(w[2]), w[3]])
	quit(0)


## (with --help the player's hands go through the grind help first, as a keyboard's do in the game)
func _fresh() -> void:
	sim.push_rest = 99.0
	if aim != null:
		aim.call("reset")


func _tick() -> void:
	if aim != null:
		aim.call("hands", inp, true)
	sim.tick(inp, DT)


# ---- a turn in the air ------------------------------------------------------------------------------

## Where it is flat and open (a start of the level that is).
func _open() -> Array:
	var out: Array = []
	for s: Dictionary in lv.meta.spawns:
		var p := Vector3(s.pos[0], s.pos[1], s.pos[2])
		var d := Vector3(s.dir[0], 0.0, s.dir[2]).normalized()
		var flat := true
		for k in 14:
			var q := p + d * k
			if not (wq.ray(q + Vector3.UP, q - Vector3.UP * 0.6) and wq.hit_n.y > 0.995 and absf(wq.hit_pos.y - p.y) < 0.06) or wq.ray(q + Vector3.UP * 0.6, q + Vector3.UP * 0.6 + d):
				flat = false
		if flat:
			out.append([p, d, s.id])
	return out


func _spin(n: int) -> void:
	var at := _open()
	print("spin: on %d flat starts: %s" % [at.size(), at.map(func(x): return x[2])])
	# [what is told, seconds TURN goes down after POP (from, to), seconds POP is held (from, to), TURN is let go of so long after the pop (99: at the landing)]
	for k: Array in [["Space and E together, let go of Space, E until you land", [0.00, 0.20], [0.35, 0.70], [99.0, 99.0]], ["E first, then Space", [-0.30, -0.02], [0.35, 0.70], [99.0, 99.0]],
			["E a moment before the jump", [0.20, 0.50], [0.35, 0.60], [99.0, 99.0]], ["E only in the air", [0.50, 0.90], [0.30, 0.50], [99.0, 99.0]], ["together, E let go of in the air", [0.00, 0.20], [0.35, 0.70], [0.15, 0.40]],
			["together, a short Space", [0.00, 0.15], [0.12, 0.30], [99.0, 99.0]]]:
		var got := {"360": 0, "180": 0, "other": 0, "fell": 0}
		var sum := 0.0
		for i in n:
			var a: Array = at[i % at.size()]
			sim.reset(a[0], a[1], rng.randf_range(3.0, 6.0), i)
			_fresh()
			var down := rng.randf_range(0.2, 0.4)
			var turn_at: float = down + rng.randf_range(k[1][0], k[1][1])
			var up_at: float = down + rng.randf_range(k[2][0], k[2][1])
			var off: float = up_at + rng.randf_range(k[3][0], k[3][1])
			var deg := 0.0
			var how := ""
			for t in int(4.0 / DT):
				var s := t * DT
				inp.clear()
				inp.pop = s >= down and s < up_at
				inp.right = s >= turn_at and s < off
				_tick()
				for e in sim.events:
					if e.e == "land":
						deg = absf(float(e.get("spin", 0.0)))
						how = "land"
					elif e.e == "bail":
						how = "fell"
				sim.events.clear()
				if how != "":
					break
			got["fell" if how == "fell" else ("360" if deg >= 300.0 else ("180" if deg >= 120.0 else "other"))] += 1
			sum += deg
		print("  %-58s %s of %d, mean %.0f degrees" % [k[0], got, n, sum / n])


# ---- a lip ------------------------------------------------------------------------------------------

func _lips() -> Array:
	var out: Array = []
	for P in lv.edges.polys:
		if P.kind != "coping" or P.length < 2.5:
			continue
		var s: float = P.length * 0.5
		var c: Vector3 = lv.edges.at(P.id, s)[0]
		var o := P.out_at(s)
		if o.length() < 0.5:
			continue
		var foot: Vector3 = BowlTry._floor(wq, c, o)
		if foot.is_finite():
			out.append([P.name, c, o, foot])
	return out


## Up the wall from the floor before it at `v`; what is done with the hands there.
func _up(l: Array, v: float, how: String, i: int) -> Dictionary:
	var c: Vector3 = l[1]
	var o: Vector3 = l[2]
	var foot: Vector3 = l[3]
	var from := foot + o * 1.0
	sim.reset(from, -o, v, i)
	_fresh()
	var out := {"lock": false, "why": "", "stall": false, "top": 0.0, "pump": false, "air": false, "land": false, "v": 0.0}
	var lock_from := rng.randf_range(0.10, 0.45)      # s before the lip
	var let_go := rng.randf_range(-0.03, 0.12)
	var curved := false
	for t in int(5.0 / DT):
		inp.clear()
		var eta: float = BowlTry._to_lip(sim)
		curved = curved or sim.up.y < 0.93
		if how.contains("W") and not curved:
			inp.y = 1.0
			inp.push = true
		if how.contains("L") and (eta < lock_from or curved and sim.up.y < 0.7 and c.y - sim.pos.y < 0.6):
			inp.lock = true
		if how.contains("P"):
			inp.pop = curved and eta > let_go and sim.state == SkaterSim.S.RIDE
		_tick()
		out.top = maxf(out.top, sim.pos.y - foot.y)
		if sim.state == SkaterSim.S.RIDE and c.y - sim.pos.y < 0.4 and c.y - sim.pos.y > 0.1 and sim.vel.y > 0.0:
			out.v = sim.vel.length()
		for e in sim.events:
			match e.e:
				"lock":
					out.lock = true
				"grind_end":
					out.stall = out.stall or bool(e.get("stall", false))
				"missed":
					out.why = String(e.why)
				"pump":
					out.pump = true
				"air":
					out.air = out.air or bool(e.get("vert", false))
				"bail":
					out.why = "fell"
				"land":
					out.land = true
		sim.events.clear()
		if out.why == "fell" or out.lock and sim.state == SkaterSim.S.GRIND and sim.grind_t > 0.5 or t > int(3.0 / DT) or (out.land and not how.contains("L")):
			break
	if out.lock and sim.state == SkaterSim.S.GRIND:
		out.stall = out.stall or sim.stall
	return out


func _lip(n: int) -> void:
	var ls := _lips()
	print("lip: %d walls" % ls.size())
	for how: String in ["L", "LW", "LP", "LPW"]:
		print("  %s (L: LOCK near the lip, W: push held until the curve, P: POP held in the curve and let go of by the lip)" % how)
		for v: float in [2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]:
			var got := {}
			var stall := 0
			var all := 0
			for l: Array in ls:
				for i in n:
					var r := _up(l, v, how, i)
					all += 1
					stall += int(r.lock and r.stall)
					var w: String = "stands" if r.lock and r.stall else ("grinds" if r.lock else (r.why if r.why != "" else ("air" if r.air else "nothing")))
					got[w] = int(got.get(w, 0)) + 1
			print("    %.0f m/s at the foot: stands %3d of %3d   %s" % [v, stall, all, got])


func _air(n: int) -> void:
	var ls := _lips()
	print("air: %d walls: POP held through the curve and let go of by the lip" % ls.size())
	for v: float in [3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0]:
		var air := 0
		var pump := 0
		var both := 0
		var all := 0
		for l: Array in ls:
			for i in n:
				var r := _up(l, v, "P", i)
				all += 1
				air += int(r.air)
				pump += int(r.pump)
				both += int(r.air and r.pump)
		print("  %.0f m/s: an air %3d, a push of the legs told %3d, both %3d of %d" % [v, air, pump, both, all])


# ---- a wall -----------------------------------------------------------------------------------------

func _walls() -> Array:
	var out: Array = []
	for s: Dictionary in lv.meta.spots:
		if s.kind != "wall":
			continue
		var at := Vector3(s.pos[0], s.pos[1], s.pos[2])
		for k in 16:
			var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 16.0)
			for far: float in [3.0, 5.0]:
				var q := at + d * far
				for down: float in [0.0, 2.0, 4.0, 6.0]:
					var top := Vector3(q.x, at.y - down, q.z)
					if wq.ray(top, top - Vector3.UP * 3.0) and wq.hit_n.y > 0.99:
						var floor_ := wq.hit_pos
						if wq.ray(floor_ + Vector3.UP * 0.8, floor_ + Vector3.UP * 0.8 - d * 9.0) and wq.hit_group == int(s.group) and absf(wq.hit_n.y) < 0.15:
							out.append([s.name, wq.hit_pos - Vector3.UP * 0.8, Vector3(wq.hit_n.x, 0, wq.hit_n.z).normalized(), floor_.y])
							break
	return out


func _wall(n: int) -> void:
	var ws := _walls()
	var names := {}
	for w: Array in ws:
		names[w[0]] = int(names.get(w[0], 0)) + 1
	print("wall: %d faces: %s" % [ws.size(), names])
	# (every so many of them: all take two minutes)
	var every := int(_arg("--every", "1"))
	if every > 1:
		ws = range(0, ws.size(), every).map(func(k): return ws[k])
		print("  every %d of them: %d" % [every, ws.size()])
	for how: String in ["L as he comes to it, no jump", "a jump (0.25 s of POP), L with it", "a jump (0.45 s of POP), L with it", "L all the way"]:
		print("  " + how)
		for v: float in [4.0, 5.5, 7.0]:
			var line := "    %.1f m/s:" % v
			for deg: float in [10.0, 20.0, 30.0, 40.0, 50.0, 65.0]:
				var rode := 0
				var all := 0
				for w: Array in ws:
					for i in n:
						for side: float in [-1.0, 1.0]:
							var r := _at(w, v, deg, side, how, i)
							if r == "none":
								continue
							all += 1
							rode += int(r == "wall")
				line += "  %2.0f: %3d/%-3d" % [deg, rode, all]
			print(line)


func _at(w: Array, v: float, deg: float, side: float, how: String, i: int) -> String:
	var nrm: Vector3 = w[2]
	var tan := nrm.cross(Vector3.UP) * side
	var a := deg_to_rad(deg)
	var dir := (tan * cos(a) - nrm * sin(a)).normalized()
	var p: Vector3 = w[1] + tan * rng.randf_range(-1.5, 1.5)
	var start := p - dir * (v * 1.1) + nrm * 0.3
	if not wq.ray(start + Vector3.UP * 0.8, start - Vector3.UP * 0.8) or wq.hit_n.y < 0.99:
		return "none"
	start = wq.hit_pos
	if wq.sweep(start + Vector3.UP * 0.5, dir * (v * 0.8), 0.3) < 1.0:
		return "none"
	sim.reset(start, dir, v, i)
	_fresh()
	var eta0 := 1.1
	var early := rng.randf_range(0.05, 0.25)
	var got := ""
	var hold := 0.45 if how.contains("0.45") else 0.25
	for t in int(3.0 / DT):
		var s := t * DT
		inp.clear()
		if how.begins_with("L as"):
			inp.lock = s > eta0 - 0.4 - early
		elif how == "L all the way":
			inp.lock = true
		else:
			var up_at := eta0 - 0.25 - early
			inp.pop = s > up_at - hold and s < up_at
			inp.lock = s > up_at - hold
		_tick()
		for e in sim.events:
			if e.e == "wall":
				got = "wall" if not bool(e.get("plant", false)) else "plant"
			elif e.e == "bail":
				got = "fell"
		sim.events.clear()
		if got != "":
			break
	return got


# ---- a kerb -----------------------------------------------------------------------------------------

## Every three metres of everything that is a kerb, from each side it can be rolled up on: [name, poly, s, the edge there, out of it, how high].
func _kerbs() -> Array:
	var out: Array = []
	for P in lv.edges.polys:
		if P.kind != "kerb" or P.length < 1.5:
			continue
		var s := minf(1.0, P.length * 0.5)
		while s < P.length:
			var c: Vector3 = lv.edges.at(P.id, s)[0]
			var d: Vector3 = lv.edges.at(P.id, minf(s + 0.3, P.length))[0] - lv.edges.at(P.id, maxf(s - 0.3, 0.0))[0]
			var t := Vector3(d.x, 0, d.z).normalized()
			for side: float in [-1.0, 1.0]:
				var o := t.cross(Vector3.UP) * side
				var q := c + o * 0.6
				if not wq.ray(q + Vector3.UP * 0.4, q - Vector3.UP * 0.6) or wq.hit_n.y < 0.98:
					continue
				var h: float = c.y - wq.hit_pos.y
				if h > 0.03 and h < 0.32:
					out.append([lv.group_name(P.group) if lv.has_method("group_name") else str(P.group), P.id, s, Vector3(c.x, wq.hit_pos.y, c.z), o, h, P.group])
			s += 3.0
	return out


func _kerb(n: int) -> void:
	var ks := _kerbs()
	var names: Dictionary = lv.meta.get("groups", {})
	print("kerb: %d places" % ks.size())
	var by := {}
	var rate := {}
	for k: Array in ks:
		var got := 0
		var all := 0
		for i in n:
			var a := deg_to_rad(rng.randf_range(-50.0, 50.0))
			var v := rng.randf_range(3.0, 5.5)
			var o: Vector3 = k[4]
			var dir := (-o).rotated(Vector3.UP, a)
			var from: Vector3 = k[3] - dir * (v * 0.9)
			if not wq.ray(from + Vector3.UP * 0.5, from - Vector3.UP * 0.5) or wq.hit_n.y < 0.98 or absf(wq.hit_pos.y - (k[3] as Vector3).y) > 0.08:
				continue
			from = wq.hit_pos
			if wq.sweep(from + Vector3.UP * 0.6, dir * (v * 0.85), 0.25) < 1.0:
				continue
			sim.reset(from, dir, v, i)
			_fresh()
			var press := rng.randf_range(0.1, 0.55)
			all += 1
			var hop := false
			for t in int(1.8 / DT):
				inp.clear()
				inp.pop = t * DT > press and not hop
				_tick()
				for e in sim.events:
					hop = hop or e.e == "hop" and not e.get("wall", false)
				var over: bool = sim.state == SkaterSim.S.BAIL
				sim.events.clear()
				if hop or over:
					break
			got += int(hop)
		if all == 0:
			continue
		var nm := String((names.get(str(k[6]), {}) as Dictionary).get("name", "?"))
		var r: Array = by.get(nm, [0, 0, k[5], 0])
		by[nm] = [r[0] + got, r[1] + all, maxf(r[2], k[5]), r[3] + 1]
		rate["%s|%d|%.1f|%.1f,%.2f,%.1f|%.2f,%.2f|%.2f" % [nm, k[1], k[2], k[3].x, k[3].y, k[3].z, k[4].x, k[4].z, k[5]]] = [got, all]
	for nm: String in by:
		print("  %-28s %3d of %3d, %d places, up to %.2f m high" % [nm, by[nm][0], by[nm][1], by[nm][3], by[nm][2]])
	var good := 0
	for r: String in rate:
		if rate[r][1] >= n - 2 and rate[r][0] >= 0.9 * rate[r][1]:
			good += 1
	print("  places where nine of ten come: %d of %d" % [good, rate.size()])
	for r: String in rate:
		print("  place %s %d/%d" % [r, rate[r][0], rate[r][1]])


## Where nine of ten come: every face of a wall, on a slant of 20 to 40 degrees at 4 to 6 m/s, LOCK held as he rides at it.
func _wallspots(n: int) -> void:
	var done: Array = []
	for w: Array in _walls():
		var p: Vector3 = w[1]
		if done.any(func(q: Array) -> bool: return (q[0] as Vector3).distance_to(p) < 1.2 and (q[1] as Vector3).dot(w[2]) > 0.9):
			continue
		done.append([p, w[2]])
		var line := ""
		for side: float in [-1.0, 1.0]:
			var rode := 0
			var all := 0
			for i in n:
				var r := _at(w, rng.randf_range(4.0, 6.0), rng.randf_range(20.0, 40.0), side, "L as he comes to it, no jump", i)
				if r == "none":
					continue
				all += 1
				rode += int(r == "wall")
			line += "  %d of %d" % [rode, all]
		print("  spot %s %.2f,%.2f,%.2f normal %.1f,%.1f %s" % [w[0], p.x, w[3], p.z, w[2].x, w[2].z, line])
