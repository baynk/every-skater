extends RefCounted
## Wild players: they steer at walls, corners, the edges of decks, stairs, seams between floors, narrow and low places,
## thin ledges they come down on at speed, and press whatever they like meanwhile. Each has a guard (guard.gd) with them.
## Deterministic: (seed, level) plays the same again. What a start was and every input of it is kept, three bytes a tick.

const World := preload("res://tests/prove/lib/world.gd")
const Guard := preload("res://tests/prove/lib/guard.gd")
const Driver := preload("res://tests/prove/lib/driver.gd")
const DT := 1.0 / 120.0
const FPS := [30, 60, 120]
const LISTS := 5                     # changes when what read() gives changes (the cache of it goes by this)
const KINDS := ["wall", "corner", "border", "edge", "seam", "low", "under", "stairs"]
const BITS := {"POP": 1, "FLIP": 2, "GRAB": 4, "LOCK": 8, "LEFT": 16, "RIGHT": 32, "PUSH": 64}

var w
var sim: SkaterSim
var inp := SimInput.new()
var guard: Guard
var rng := RandomNumberGenerator.new()
var spots := {}                      # kind -> Array of {p, n, d, name} (p a point, n what it faces, d a direction along it)
var floors: Array = []               # {p, n}: to start on
var edge_points: Array = []          # {p, out, kind, h}: along everything that can be ridden, h how high above the ground beside it
var tape := PackedByteArray()
var starts: Array = []               # every start of this run: {tick, kind, ...}
var fps := 60
var run_ticks := 0
var seen := {}                       # names of events and states of this run -> how often / how many ticks
var cells := {}                      # square metres he was over
var reach := {}                      # cells of 2 m -> the most speed and height together he had there, as metres (as rig.gd keeps it for the searches)
var again_at: Array = []             # falls within a second of having got up: [x, y, z, why]
var _up_tick := -999

var _fresh: Array = []
var _goal := {}
var _goal_t := 0
var _win := {"name": "none", "left": 0}
var _marks: Array = []               # where he has rolled: practice brings him back to such a place (R)
var _mark_at := 0


func setup(world, g: Guard = null) -> void:
	w = world
	sim = SkaterSim.new()
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(sim)
	_fresh = sim.save()
	guard = g if g != null else Guard.new()
	guard.setup(w, sim)


# ---- what there is to aim at ------------------------------------------------------------------------

## Reads the level: called once, or given what another process has read (cache()).
func read(keep_lists := {}) -> Dictionary:
	if not keep_lists.is_empty():
		spots = keep_lists.spots
		floors = keep_lists.floors
		edge_points = keep_lists.edges
		return keep_lists
	var walls: Array = []
	var stairs: Array = []
	var low: Array = []
	var slopes: Array = []
	for q: Dictionary in w.patches():
		var p: Vector3 = q.p
		var n: Vector3 = q.n
		if not w.in_play(p, 0.0):
			continue
		if n.y > 0.97:
			# (where somebody can stand, and inside nothing: there are hollow machines on floors of their own; and that can be got to)
			if w.above_the_ground(p) < 0.5 and not w.inside(p + n * 0.3) and not w.inside(p + n * 0.8):
				floors.append({"p": p, "n": n})
			var over: Dictionary = w.ray(p + Vector3(0, 0.3, 0), p + Vector3(0, 2.6, 0))
			if not over.is_empty() and float(over.position.y) - p.y > 0.9:
				_put("under", {"p": p, "n": Vector3.UP, "d": Vector3.RIGHT, "name": w.who(over)})
		elif absf(n.y) < 0.35:
			var above: float = w.above_the_ground(p)
			if above > 0.15 and above < 3.0:
				walls.append({"p": p, "n": n, "name": w.label(q.o)})
		elif n.y > 0.45 and n.y < 0.955 and w.above_the_ground(p) < 3.0:
			slopes.append({"p": p, "n": n, "name": w.label(q.o)})
		if w.objects[q.o].get("kind", "") == "stairs" or String(w.meta.get("groups", {}).get(str(w.objects[q.o].group), {}).get("kind", "")) == "stairs":
			if n.y > 0.5:
				stairs.append({"p": p, "n": n, "d": Vector3.RIGHT, "name": w.label(q.o)})
	for s: Dictionary in slopes:
		var d := beside(w, s.p, s.n)
		if not d.is_empty():
			_put("beside", {"p": s.p, "n": d.n, "d": d.d, "name": s.name})
	for s: Dictionary in walls:
		_put("wall", {"p": s.p, "n": s.n, "d": s.n, "name": s.name})
	for s: Dictionary in stairs:
		_put("stairs", s)
	# corners: walls that meet
	var cells := {}
	for i in walls.size():
		var q: Vector3 = walls[i].p
		var c := Vector3i(int(floor(q.x / 1.5)), int(floor(q.y / 1.5)), int(floor(q.z / 1.5)))
		if not cells.has(c):
			cells[c] = PackedInt32Array()
		cells[c].append(i)
	for c: Vector3i in cells:
		var list: PackedInt32Array = cells[c]
		for a in list:
			var got := false
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var o: PackedInt32Array = cells.get(Vector3i(c.x + dx, c.y, c.z + dz), PackedInt32Array())
					for b in o:
						if b <= a:
							continue
						var wa: Dictionary = walls[a]
						var wb: Dictionary = walls[b]
						if wa.p.distance_to(wb.p) < 1.5 and wa.n.dot(wb.n) < 0.2:
							_put("corner", {"p": (wa.p + wb.p) * 0.5, "n": (wa.n + wb.n).normalized() if (wa.n + wb.n).length() > 0.1 else wa.n, "d": wa.n, "name": wa.name})
							got = true
							break
					if got:
						break
				if got:
					break
	for q: Dictionary in w.borders():
		if w.in_play(q.p, 0.0):
			_put("border", {"p": q.p, "n": q.n, "d": q.d, "out": q.out, "name": ""})
	for q: Dictionary in w.seams():
		if w.in_play(q.p, 0.0):
			_put("seam", {"p": q.p, "n": q.n, "d": q.d, "name": ""})
	for q: Dictionary in w.low_sides():
		_put("low", {"p": q.p, "n": q.n, "d": q.out, "name": ""})
	for poly in w.edges.polys:
		var s := 0.0
		while s < poly.length:
			var at := _at(poly, s)
			var out: Vector3 = poly.out_at(s)
			var ground: Dictionary = w.ray(at + out * 0.35 + Vector3(0, 0.05, 0), at + out * 0.35 - Vector3(0, 3.0, 0))
			var h := 3.0 if ground.is_empty() else at.y - float(ground.position.y)
			# (the top of the hall's roof is no place anybody can get to)
			if w.in_play(at, 0.0) and w.above_the_ground(at) < 3.2:
				_put("edge", {"p": at, "n": Vector3.UP, "d": poly.pts[0].direction_to(poly.pts[poly.pts.size() - 1]), "out": out, "h": h, "name": poly.name})
				var i := clampi(poly.cum.bsearch(s) - 1, 0, poly.cum.size() - 2)
				edge_points.append({"p": at, "out": out, "h": h, "kind": poly.kind, "name": poly.name, "d": poly.pts[i].direction_to(poly.pts[i + 1])})
			s += 1.5
	return {"spots": spots, "floors": floors, "edges": edge_points}


## Is there a wall beside p, on a slope with the normal n, along which one comes up the slope: {n of the wall (flat), d along it, up the slope (flat), gap}.
static func beside(world, p: Vector3, n: Vector3) -> Dictionary:
	var u := Vector3(-n.x, 0, -n.z)
	if u.length() < 0.1:
		return {}
	u = u.normalized()
	var best := {}
	for k in 12:
		var o := p + n * 0.6
		var g: Dictionary = world.ray(o, o + Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * 1.3)
		if g.is_empty() or absf(g.normal.y) > 0.3:
			continue
		var nw := Vector3(g.normal.x, 0, g.normal.z).normalized()
		var gap := absf((o - Vector3(g.position)).dot(nw))
		var d := nw.cross(Vector3.UP)
		if d.dot(u) < 0.0:
			d = -d
		if d.dot(u) >= 0.25 and gap < float(best.get("gap", 9.0)):
			best = {"n": nw, "d": d, "gap": gap}
	return best


func _at(poly, s: float) -> Vector3:
	var n: int = poly.cum.size()
	var i := clampi(poly.cum.bsearch(s) - 1, 0, n - 2)
	while i < n - 2 and s > poly.cum[i + 1]:
		i += 1
	var l: float = poly.cum[i + 1] - poly.cum[i]
	return poly.pts[i].lerp(poly.pts[i + 1], clampf((s - poly.cum[i]) / maxf(l, 1e-6), 0.0, 1.0))


func _put(kind: String, d: Dictionary) -> void:
	if not spots.has(kind):
		spots[kind] = []
	spots[kind].append(d)


# ---- a run ----------------------------------------------------------------------------------------

## One whole run of `secs`, made of starts and what follows. The events it brought, with what it takes to see it again.
func play(seed_: int, secs: float) -> Array:
	fresh(seed_)
	var out: Array = []
	var total := int(secs * 120.0)
	while run_ticks < total:
		var n := mini(rng.randi_range(720, 3000), total - run_ticks)
		if n < 240:
			break
		out.append_array(_episode(n))
	return out


## A run is what its seed makes it, whatever was before it.
func fresh(seed_: int) -> void:
	rng.seed = seed_
	run_ticks = 0
	starts = []
	_marks = []
	seen = {}
	cells = {}
	reach = {}
	again_at = []


func _episode(n: int) -> Array:
	var st := opened()
	var per := 120 / fps
	var out: Array = []
	for k in n:
		if k % per == 0:
			_hands(per)
		_record()
		guard.before()
		sim.tick(inp, DT)
		guard.after()
		ticked(k)
		sim.events.clear()
		# (what was found is kept with everything that led up to it)
		for e: Dictionary in guard.events:
			e.episode = st.duplicate(true)
			e.episode.fps = fps
			e.episode.ticks = k + 1
			e.tape = Marshalls.raw_to_base64(tape.compress(FileAccess.COMPRESSION_GZIP))
			out.append(e)
		guard.events = []
	return out


## A start, and everything as it is before the first tick of what follows.
func opened() -> Dictionary:
	fps = FPS[rng.randi() % 3]
	var st := _start()
	guard.begin()
	if st.kind == "marker":
		guard.placed()
	inp.clear()
	_goal = {}
	_goal_t = 0
	_win = {"name": "none", "left": 0}
	if st.kind == "air":
		# (what he does while he comes down)
		_win = {"name": ["none", "spin", "grab", "mash", "lock", "lock", "flip"][rng.randi() % 7], "left": rng.randi_range(40, 160), "t": 40, "dir": -1.0 if rng.randf() < 0.5 else 1.0}
	sim.events.clear()
	tape = PackedByteArray()
	_up_tick = -999
	_mark_at = rng.randi_range(60, 700)
	return st


## The most of height and speed together in every 2 m (pos.y + v2 / 2g), as tools/prove/could.py reads it.
func note_reach(pos: Vector3, vel: Vector3) -> void:
	var c := Vector2i(int(floor(pos.x * 0.5)), int(floor(pos.z * 0.5)))
	var e := pos.y + vel.length_squared() / (2.0 * SkaterSim.G)
	if e > float(reach.get(c, -1e9)):
		reach[c] = e


func reach_cells() -> Array:
	var out: Array = []
	for c: Vector2i in reach:
		out.append([c.x, c.y, snappedf(reach[c], 0.01)])
	return out


## After every tick of it: what there was is counted, and now and then a marker is set.
func ticked(k: int) -> void:
	_count(k)
	seen["fps%d" % fps] = int(seen.get("fps%d" % fps, 0)) + 1
	run_ticks += 1
	if run_ticks % 15 == 0 and sim.state != SkaterSim.S.BAIL:
		note_reach(sim.pos, sim.vel)
	if k >= _mark_at and sim.state == SkaterSim.S.RIDE and sim.grounded:
		_mark_at = k + rng.randi_range(120, 900)
		var f := Vector3(sim.fwd.x, 0, sim.fwd.z)
		_marks.append({"kind": "marker", "pos": sim.pos, "fwd": f.normalized() if f.length() > 0.1 else Vector3(0, 0, -1), "up": Vector3.UP, "vel": Vector3.ZERO, "speed": clampf(sim.vel.length(), 3.0, 6.5)})
		if _marks.size() > 40:
			_marks.pop_front()


func _count(k: int) -> void:
	for e: Dictionary in sim.events:
		seen[e.e] = int(seen.get(e.e, 0)) + 1
		if e.e == "respawn":
			_up_tick = k
			if bool(e.get("far", false)):
				seen["respawn far"] = int(seen.get("respawn far", 0)) + 1
		elif e.e == "bail" and k - _up_tick < 120:
			seen["fell again"] = int(seen.get("fell again", 0)) + 1
			if again_at.size() < 6:
				again_at.append([snappedf(sim.pos.x, 0.01), snappedf(sim.pos.y, 0.01), snappedf(sim.pos.z, 0.01), k - _up_tick, String(sim.bail_why)])
	var st: String = SkaterSim.S.keys()[sim.state]
	seen[st] = int(seen.get(st, 0)) + 1
	if k % 6 == 0:
		cells[Vector2i(int(floor(sim.pos.x)), int(floor(sim.pos.z)))] = true


## The square metres of this run, as they are kept: x, z, two bytes each.
func cells_text() -> String:
	var b := PackedByteArray()
	b.resize(cells.size() * 4)
	var i := 0
	for c: Vector2i in cells:
		b.encode_s16(i, c.x)
		b.encode_s16(i + 2, c.y)
		i += 4
	return Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_GZIP))


## (rounded the way a tape keeps it, and played so)
func _record() -> void:
	var bx := clampi(int(round(inp.x * 100.0)) + 128, 28, 228)
	var by := clampi(int(round(inp.y * 100.0)) + 128, 28, 228)
	inp.x = (bx - 128) / 100.0
	inp.y = (by - 128) / 100.0
	tape.append(bx)
	tape.append(by)
	tape.append(inp.bits())


# ---- starts -----------------------------------------------------------------------------------------

## {kind, pos, vel, up, fwd, seed, ...}: on a floor, in the air over something, down a bank.
func _start() -> Dictionary:
	var choice := rng.randf()
	var d := {}
	if not _marks.is_empty() and rng.randf() < 0.12:
		# practice, R: back to where he once set the marker
		d = (_marks[rng.randi() % _marks.size()] as Dictionary).duplicate()
		d.seed = rng.randi() & 0xffff
		_use(d)
		return d
	for q in 60:
		d = _drop() if choice < 0.35 else _rolling()
		if not d.is_empty():
			break
	if d.is_empty():
		d = {"kind": "ride", "pos": Vector3.ZERO, "up": Vector3.UP, "fwd": Vector3.RIGHT, "vel": Vector3.ZERO}
	d.seed = rng.randi() & 0xffff
	_use(d)
	return d


## Puts him there.
func _use(d: Dictionary) -> void:
	sim.restore(_fresh)
	if d.kind == "marker":
		# (session.here() and place_at())
		sim.reset(d.pos, d.fwd, float(d.speed))
	elif d.kind == "air":
		sim.reset(d.pos, d.fwd if absf(d.fwd.y) < 0.99 else Vector3.RIGHT, 0.0, int(d.seed))
		sim.pos = d.pos
		sim.up = Vector3.UP
		sim.fwd = d.fwd.slide(Vector3.UP).normalized()
		sim.vel = d.vel
		sim.surf = "concrete"
		sim.surf_group = 0
		sim._in = inp
		inp.clear()
		sim._to_air("pop")
		sim.pop_v = SkaterSim.POP_V_MIN
	else:
		sim.reset(d.pos, d.fwd if absf(d.fwd.y) < 0.99 else Vector3.RIGHT, 0.0, int(d.seed))
		sim.pos = d.pos
		sim.up = d.up
		sim.fwd = d.fwd.slide(d.up).normalized()
		sim.vel = d.vel
		sim.grounded = true
		sim._contact_prev = true
	# (in the game he has come from some spawn: what he goes back to if he falls at once; not after R, which keeps none)
	var b := _behind(d.pos) if d.kind != "marker" else {}
	if not b.is_empty():
		sim._safe = [{"t": -9.0, "pos": b.pos, "up": Vector3.UP, "fwd": b.dir, "speed": 4.6, "switched": false}]
	sim.events.clear()


## The spawn nearest to p.
func _behind(p: Vector3) -> Dictionary:
	var best := {}
	var far := INF
	for s in w.meta.get("spawns", []):
		var q := Vector3(s.pos[0], s.pos[1], s.pos[2])
		if q.distance_to(p) < far:
			far = q.distance_to(p)
			var h: Dictionary = w.ray(q + Vector3(0, 0.6, 0), q - Vector3(0, 1.5, 0))
			best = {"pos": q if h.is_empty() else h.position, "dir": Vector3(s.dir[0], 0, s.dir[2]).normalized()}
	return best


func _flat_dir() -> Vector3:
	var a := rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a))


## Riding on some floor or slope, going some way, as fast as 3 to 14 m/s.
func _rolling() -> Dictionary:
	if floors.is_empty():
		return {}
	var q: Dictionary = floors[rng.randi() % floors.size()]
	var n: Vector3 = q.n
	if not w.room(q.p + n * 0.01, n) or not w.in_play(q.p, 0.0):
		return {}
	var speed: float = [3.0, 5.0, 7.0, 9.0, 11.0, 14.0][rng.randi() % 6]
	# straight at something near, half the time
	var dir := _flat_dir()
	if rng.randf() < 0.6:
		var t := _target_near(q.p, 4.0, 16.0)
		if not t.is_empty():
			var to: Vector3 = Vector3(t.p.x - q.p.x, 0, t.p.z - q.p.z)
			if to.length() > 1.0:
				dir = to.normalized()
	return {"kind": "ride", "pos": q.p + n * 0.001, "up": n, "fwd": dir.slide(n).normalized(), "vel": dir.slide(n).normalized() * speed}


## High up, over something thin, fast: down on it in a second.
func _drop() -> Dictionary:
	if edge_points.is_empty():
		return {}
	var e: Dictionary = edge_points[rng.randi() % edge_points.size()]
	# so that he comes down near it: from h above it, at v along the edge's direction or across it
	var h: float = rng.randf_range(2.0, 5.0)
	var t := sqrt(2.0 * h / SkaterSim.G)
	var v: float = rng.randf_range(8.0, 14.0)
	var dir := _flat_dir()
	var way := rng.randf()
	if way < 0.4:
		# along it, or nearly
		dir = Vector3(e.d.x, 0, e.d.z).rotated(Vector3.UP, rng.randf_range(-0.4, 0.4)) * (-1.0 if rng.randf() < 0.5 else 1.0)
	elif way < 0.7 and e.out.length() > 0.1:
		# across it
		dir = Vector3(e.out.x, 0, e.out.z) * (-1.0 if rng.randf() < 0.5 else 1.0)
	dir = dir.normalized() if dir.length() > 0.1 else _flat_dir()
	var at: Vector3 = e.p + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	var pos: Vector3 = at + Vector3(0, h, 0) - dir * v * t
	# (in the place, with ground somewhere below it, in nothing, and nothing between it and where it goes)
	if not w.in_play(pos, 0.0) or w.void_below(pos) or w.inside(pos + Vector3(0, 0.5, 0)) or w.inside(pos):
		return {}
	if not w.clear(pos, pos + Vector3(0, -0.5, 0)) or not w.clear(pos + Vector3(0, 0.6, 0), e.p + Vector3(0, 0.6, 0)):
		return {}
	return {"kind": "air", "pos": pos, "up": Vector3.UP, "fwd": dir, "vel": dir * v}


## Something to aim at between `least` and `most` metres away.
func _target_near(p: Vector3, least: float, most: float) -> Dictionary:
	for t in 24:
		var kind: String = KINDS[rng.randi() % KINDS.size()]
		var list: Array = spots.get(kind, [])
		if list.is_empty():
			continue
		var q: Dictionary = list[rng.randi() % list.size()]
		var d := Vector2(q.p.x - p.x, q.p.z - p.z).length()
		if d >= least and d <= most and absf(q.p.y - p.y) < 4.0:
			return {"p": q.p, "kind": kind}
	return {}


# ---- what the hands do --------------------------------------------------------------------------------

## At the start of a frame: steers at the goal, runs the window of presses, makes a new one or a new goal when it is done.
func _hands(per: int) -> void:
	var s := sim.state
	if s == SkaterSim.S.BAIL:
		inp.clear()
		inp.pop = sim.respawn_ready and rng.randf() < 0.25
		inp.x = rng.randf_range(-1, 1)
		return
	_goal_t -= per
	if _goal.is_empty() or _goal_t <= 0 or sim.pos.distance_to(_goal.p) < 0.8 and _win.name != "beside":
		_goal = _target_near(sim.pos, 2.0, 18.0)
		if _goal.is_empty():
			_goal = {"p": sim.pos + _flat_dir() * 8.0, "kind": "free"}
		_goal_t = rng.randi_range(60, 400)
	_win.left -= per
	if int(_win.left) <= 0:
		_new_window()
	_steer()
	_press(per)


func _new_window() -> void:
	_win = {"name": ["none", "jump", "jump", "lock", "grab", "spin", "mash", "flip", "stop", "grind", "grind", "grind", "wall", "wall", "beside", "beside"][rng.randi() % 16], "left": rng.randi_range(12, 120), "t": 0, "dir": -1.0 if rng.randf() < 0.5 else 1.0, "y": [0.0, 0.0, 0.0, 1.0, -1.0][rng.randi() % 5]}
	match String(_win.name):
		"jump":
			# a load of his own, off when it is over; half of them with LOCK held from there on (edges, walls)
			_win.load = rng.randi_range(4, 60)
			_win.lock = rng.randf() < 0.6
			_win.wait = rng.randi_range(0, 20)
			_win.left = int(_win.load) + rng.randi_range(30, 110)
		"grind", "wall":
			# going for an edge, or a wall, at an angle, with a jump that is timed (more or less) and LOCK held from there on
			var e := _edge_ahead() if _win.name == "grind" else _wall_ahead()
			if e.is_empty():
				_win.name = "jump"
				_win.load = rng.randi_range(4, 40)
				_win.lock = true
				_win.wait = 2
				_win.left = int(_win.load) + 60
			else:
				_goal = {"p": e.p, "kind": "edge" if _win.name == "grind" else "wall"}
				_goal_t = 400
				_win.left = 300
				_win.err = rng.randf_range(-0.08, 0.08)
				_win.sub = 0
				_win.sub_t = 0
		"beside":
			# up a slope along a wall with LOCK held (or tapped) from somewhere on the way
			var e := _beside_ahead()
			if e.is_empty():
				_win.name = "lock"
			else:
				# (from in front of it: there first, if he is not)
				_win.at = e.p + Vector3(e.d) * 0.6
				_win.via = e.via != Vector3.INF
				_goal = {"p": _win.at if not _win.via else e.via, "kind": "beside"}
				_goal_t = 1300
				_win.left = 1200
				_win.from = rng.randf_range(0.6, 3.0)
				_win.tap = 0 if rng.randf() < 0.6 else rng.randi_range(3, 12)
				_win.on = false
				_win.been = false


## An edge (a piece of it) to be gone for, ahead, 3 to 14 m away, at 8 to 48 degrees to its direction.
func _edge_ahead() -> Dictionary:
	if edge_points.is_empty():
		return {}
	var fl := Vector3(sim.vel.x, 0, sim.vel.z)
	if fl.length() < 1.0:
		fl = Vector3(sim.fwd.x, 0, sim.fwd.z)
	fl = fl.normalized()
	for t in 80:
		var e: Dictionary = edge_points[rng.randi() % edge_points.size()]
		var to := Vector3(e.p.x - sim.pos.x, 0, e.p.z - sim.pos.z)
		var l := to.length()
		if l < 3.0 or l > 14.0 or e.h < 0.08 or e.h > 1.5 or absf(e.p.y - sim.pos.y) > 1.6:
			continue
		var d: Vector3 = to / l
		var ed := Vector3(e.d.x, 0, e.d.z)
		if ed.length() < 0.3:
			continue
		var c := absf(d.dot(ed.normalized()))
		if c > cos(deg_to_rad(8.0)) or c < cos(deg_to_rad(48.0)) or d.dot(fl) < 0.2:
			continue
		return e
	return {}


## A wall to be ridden, 3 to 12 m away, met at 10 to 42 degrees to its face.
func _wall_ahead() -> Dictionary:
	var list: Array = spots.get("wall", [])
	if list.is_empty():
		return {}
	var fl := Vector3(sim.vel.x, 0, sim.vel.z)
	fl = fl.normalized() if fl.length() > 1.0 else Vector3(sim.fwd.x, 0, sim.fwd.z).normalized()
	for t in 80:
		var q: Dictionary = list[rng.randi() % list.size()]
		var to := Vector3(q.p.x - sim.pos.x, 0, q.p.z - sim.pos.z)
		var l := to.length()
		if l < 3.0 or l > 12.0 or absf(q.p.y - sim.pos.y) > 2.0:
			continue
		var d: Vector3 = to / l
		var n := Vector3(q.n.x, 0, q.n.z).normalized()
		var into := -d.dot(n)
		if into < sin(deg_to_rad(10.0)) or into > sin(deg_to_rad(42.0)) or d.dot(fl) < 0.2:
			continue
		return q
	return {}


## A slope beside a wall that he comes at more or less along the wall with nothing in between; or one that he can come round to: {p, n, d, via (a place in front of it to go to first; INF)}.
func _beside_ahead() -> Dictionary:
	var list: Array = spots.get("beside", [])
	if list.is_empty():
		return {}
	var knee := Vector3(0, 0.6, 0)
	for t in 60:
		var q: Dictionary = list[rng.randi() % list.size()]
		var to := Vector3(q.p.x - sim.pos.x, 0, q.p.z - sim.pos.z)
		var l := to.length()
		if l > 16.0 or absf(q.p.y - sim.pos.y) > 2.5:
			continue
		if l > 2.0 and (to / l).dot(Vector3(q.d)) > 0.8:
			if w.clear(sim.pos + knee, q.p + Vector3(q.n) * 0.25 + knee):
				return {"p": q.p, "n": q.n, "d": q.d, "via": Vector3.INF}
			continue
		# (as far in front of it as there is room)
		var o: Vector3 = q.p + Vector3(q.n) * 0.25 + knee
		var h: Dictionary = w.ray(o, o - Vector3(q.d) * 7.0)
		var far := 6.4 if h.is_empty() else o.distance_to(h.position) - 0.6
		var via: Vector3 = q.p + Vector3(q.n) * 0.25 - Vector3(q.d) * far
		if far > 2.5 and w.clear(sim.pos + knee, via + knee):
			return {"p": q.p, "n": q.n, "d": q.d, "via": via}
	return {}


func _steer() -> void:
	var up := sim.up
	var to: Vector3 = Vector3(_goal.p.x - sim.pos.x, 0, _goal.p.z - sim.pos.z)
	var dir := to.normalized() if to.length() > 0.3 else Vector3(sim.fwd.x, 0, sim.fwd.z)
	var f := Vector3(sim.fwd.x, 0, sim.fwd.z)
	f = f.normalized() if f.length() > 0.1 else dir
	var right := f.cross(Vector3.UP)
	var side := dir.dot(right)
	var ahead := dir.dot(f)
	var x := clampf(side * 2.0, -1.0, 1.0)
	if ahead < -0.2:
		x = signf(side) if absf(side) > 0.05 else (1.0 if rng.randf() < 0.5 else -1.0)
	inp.x = x
	inp.push = sim.state == SkaterSim.S.RIDE and sim.vel.length() < 6.5 and rng.randf() < 0.7
	inp.y = 0.0


## The presses of the window.
func _press(per: int) -> void:
	var n := int(_win.t)
	_win.t = n + per
	var k: String = _win.name
	inp.y = float(_win.get("y", 0.0))
	match k:
		"grind", "wall":
			_go(per)
		"beside":
			inp.y = 0.0
			var far := Vector2(_goal.p.x - sim.pos.x, _goal.p.z - sim.pos.z).length()
			if bool(_win.via):
				if far < 1.8:
					_win.via = false
					_goal.p = _win.at
				far = 99.0
			_win.on = bool(_win.on) or far < float(_win.from)
			inp.lock = bool(_win.on) and (int(_win.tap) == 0 or n % (int(_win.tap) * 2) < int(_win.tap))
			inp.push = not bool(_win.on) and sim.state == SkaterSim.S.RIDE and sim.up.y > 0.96 and sim.vel.length() < 8.0
			if sim.state == SkaterSim.S.RIDE and sim.up.y < 0.95 and inp.lock and sim.vel.y > 0.0:
				seen["ticks of LOCK up beside a wall"] = int(seen.get("ticks of LOCK up beside a wall", 0)) + per
				if not bool(_win.been):
					_win.been = true
					seen["ups beside a wall"] = int(seen.get("ups beside a wall", 0)) + 1
			if sim.state == SkaterSim.S.BAIL or bool(_win.been) and sim.state == SkaterSim.S.RIDE and sim.up.y > 0.97 and n > 90:
				_win.left = 0
		"jump":
			# load for a while, let go
			inp.pop = n < int(_win.get("load", 30))
			inp.lock = n >= int(_win.get("load", 30)) + int(_win.get("wait", 6)) and bool(_win.get("lock", false))
			if n >= 160:
				_win.left = 0
		"lock":
			inp.lock = true
			inp.pop = n % 60 < 4
		"grab":
			inp.grab = true
			inp.x = _win.dir
			inp.pop = n % 40 < 8
		"spin":
			inp.left = _win.dir < 0.0
			inp.right = _win.dir > 0.0
			inp.pop = n % 50 < 18
		"flip":
			inp.flip = n % 14 < 3
			inp.pop = n % 40 < 16
		"stop":
			inp.x = _win.dir
			inp.y = -1.0
			inp.push = false
		"mash":
			Driver.mash(inp, rng)
		_:
			pass


## On the way to an edge or a wall: the jump timed by how long it is to there, LOCK held from the jump on, and on it
## (or on the wall) whatever comes.
func _go(per: int) -> void:
	var s := sim.state
	inp.y = 0.0
	if s == SkaterSim.S.RIDE:
		var to := Vector3(_goal.p.x - sim.pos.x, 0, _goal.p.z - sim.pos.z)
		var t := to.length() / maxf(Vector3(sim.vel.x, 0, sim.vel.z).length(), 1.0)
		var off := 0.30 if _win.name == "grind" else 0.26
		var err: float = _win.err
		inp.pop = t < off + 0.30 + err and t > off + err
		inp.lock = t <= off + err
		inp.push = inp.push or sim.vel.length() < 5.5
		# past it, or nothing came of it
		if to.length() > 1.0 and to.normalized().dot(Vector3(sim.vel.x, 0, sim.vel.z).normalized()) < -0.2:
			_win.left = 0
	elif s == SkaterSim.S.AIR:
		inp.pop = false
		inp.lock = true
	elif s == SkaterSim.S.GRIND or s == SkaterSim.S.WALL:
		# on it: something new every so often
		_win.sub_t = int(_win.sub_t) - per
		if int(_win.sub_t) <= 0:
			_win.sub_t = rng.randi_range(8, 50)
			_win.sub = rng.randi() % 7
		inp.lock = _win.sub != 3
		inp.pop = _win.sub == 1 and int(_win.sub_t) % 30 < 12
		inp.flip = _win.sub == 2
		inp.grab = _win.sub == 4
		inp.left = _win.sub == 5
		inp.right = _win.sub == 6
		inp.x = 0.6 * _win.dir if _win.sub == 0 else inp.x
	elif s == SkaterSim.S.BAIL:
		_win.left = 0


# ---- again ------------------------------------------------------------------------------------------

## A stretch kept in an event, once more: what `episode` says and the tape. Returns the events it brings (the guard's).
func again(ep: Dictionary, tape_: PackedByteArray) -> Array:
	var d: Dictionary = ep
	_use({"kind": d.kind, "pos": d.pos, "vel": d.vel, "up": d.up, "fwd": d.fwd, "seed": int(d.seed), "speed": float(d.get("speed", 0.0))})
	guard.begin()
	if d.kind == "marker":
		guard.placed()
	inp.clear()
	sim.events.clear()
	var out: Array = []
	for k in tape_.size() / 3:
		inp.x = (tape_[k * 3] - 128) / 100.0
		inp.y = (tape_[k * 3 + 1] - 128) / 100.0
		inp.set_bits(tape_[k * 3 + 2])
		guard.before()
		sim.tick(inp, DT)
		guard.after()
		sim.events.clear()
		out.append_array(guard.events)
		guard.events = []
	return out
