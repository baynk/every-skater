extends RefCounted
## Falls on every square metre (E): somebody rides there (along it, up it, down it, slanted), is flung at it, or comes off an edge,
## and falls. Where the body goes then and where he gets up is watched tick by tick (guard.gd). What makes him fall is this
## program (sim._bail), so that every place is fallen at, steep faces as they are in falls on ramps and walls.
##
##   f.setup(world[, sim]); f.do_patch(patch); f.do_edge(poly); f.result()

const Driver := preload("res://tests/prove/lib/driver.gd")
const Guard := preload("res://tests/prove/lib/guard.gd")

const DT := 1.0 / 120.0
const SPEEDS := [2.0, 5.0, 8.0, 12.0]
const STEEP := 0.83                     # on anything steeper a body of 0.25 m that begins 0.3 m over the wheels touches what he is on
const LIES := 330                       # ticks: as long as anybody lies, and a little
const UP_FOR := 36                      # ... and so long after he has got up
const AT := 2                           # he falls at this tick
const EARLY := 70                       # ... and gets up early at this one after it, every other time
const MAX_EXAMPLES := 3

var w
var d: Driver
var g: Guard
var n_falls := 0
var by_kind := {}                        # kind -> falls
var skips := {}
var faults := {}                         # "check|object|kind" -> {check, object, kind, n, examples}
var ticks := 0
var ends := {}                           # what they lay on in the end -> how many
var _spawns: Array = []


func setup(world, sim: SkaterSim = null) -> void:
	w = world
	d = Driver.new()
	d.setup(world, sim)
	g = Guard.new()
	g.setup(world, d.sim)
	for s in w.meta.get("spawns", []):
		var q := Vector3(s.pos[0], s.pos[1], s.pos[2])
		var h: Dictionary = w.ray(q + Vector3(0, 0.6, 0), q - Vector3(0, 1.5, 0))
		_spawns.append({"pos": q if h.is_empty() else h.position, "dir": Vector3(s.dir[0], 0, s.dir[2]).normalized()})


func clear() -> void:
	n_falls = 0
	by_kind = {}
	skips = {}
	faults = {}
	ticks = 0
	ends = {}


func result() -> Dictionary:
	return {"falls": n_falls, "by": by_kind, "skips": skips, "faults": faults, "ticks": ticks, "ends": ends}


func _skip(k: String) -> void:
	skips[k] = int(skips.get(k, 0)) + 1


## A square metre: its open side, if there is room for somebody there.
func do_patch(p: Dictionary) -> void:
	var n: Vector3 = p.n
	var at: Vector3 = p.p
	if not w.in_play(at + n * 0.1, 0.0) or w.inside(at + n * 0.03) or w.void_below(at + n * 0.05):
		_skip("nobody gets there")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(p.i), "falls"])
	var flat := n.y > STEEP
	var u := Vector3.UP.slide(n)
	var t := n.cross(Vector3.UP)
	if u.length() < 0.05 or t.length() < 0.05:
		t = Vector3(1, 0, 0).slide(n).rotated(n, rng.randf() * TAU)
		u = n.cross(t)
	u = u.normalized()
	t = t.normalized()
	# --- riding on it
	if n.y > -0.2:
		var kind := "riding" if flat else ("riding steep" if n.y > 0.25 else "riding vert")
		if n.y < 0.5 and not _leads_up(at, n, u):
			_skip("a wall")
		elif not w.room(at + n * 0.01, n, true) or not w.clear(at + n * 0.02, at + n * 1.0):
			_skip("no room to ride")
		else:
			var first := rng.randi() % 8
			for k in (2 if flat else 4):
				var a := TAU * ((first + k * (3 if flat else 2)) % 8) / 8.0
				var dir := (t * cos(a) + u * sin(a)).normalized()
				_fall(kind, p, at, n, dir * float(SPEEDS[rng.randi() % 4]), dir, rng)
	# --- flung at it, the middle of the body half a metre to a hand's breadth off it
	for k in (1 if flat else 2):
		var off := rng.randf_range(0.28, 0.6)
		var c := at + n * off
		var pos := c - Vector3.UP * 0.3
		var toward := (-n + t * rng.randf_range(-1.2, 1.2) + u * rng.randf_range(-1.2, 1.2)).normalized()
		if w.touches(c, 0.25) or not w.clear(at + n * 0.02, c) or not room_to_fling(pos, toward):
			_skip("no room to be flung from")
			continue
		_fall("flung", p, pos, Vector3.UP, toward * rng.randf_range(3.0, 14.0), Vector3(toward.x, 0, toward.z), rng, -n if k == 1 or rng.randf() < 0.3 else Vector3.ZERO)


## Is there room for him in the air there, as tall as he is (and no place where his head is in what hangs there)?
func room_to_fling(pos: Vector3, _toward: Vector3) -> bool:
	return w.clear(pos + Vector3.UP * 0.02, pos + Vector3.UP * 1.5) and not w.touches(pos + Vector3.UP * 0.8, 0.12) and not w.touches(pos + Vector3.UP * 1.36, 0.12)


## Does what is below lead up to this, so that one can have ridden here? (A wall stands on a floor.)
func _leads_up(at: Vector3, n: Vector3, u: Vector3) -> bool:
	for k in [1, 2, 3, 5, 8]:
		var q: Vector3 = at - u * 0.25 * k + n * 0.5
		var h: Dictionary = w.ray(q, q - n * 1.0)
		if h.is_empty():
			return false
		var m: Vector3 = h.normal
		if m.y > n.y + 0.06:
			# (a transition turns by and by; a wall that stands on a bank does not)
			return m.angle_to(n) < 0.6
	return false


## Off an edge: every metre and a half, along it and to both sides.
func do_edge(poly: int) -> void:
	var P: EdgeSet.Poly = w.edges.polys[poly]
	var m := maxi(1, int(round(P.length / 1.5)))
	for k in m:
		var s := P.length * (k + 0.5) / m
		var q: Array = w.edges.at(poly, s)
		var c: Vector3 = q[0]
		if not w.in_play(c, 0.0):
			_skip("nobody gets there")
			continue
		var tan: Vector3 = q[1]
		var side := tan.cross(Vector3.UP).normalized()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([poly, k, "falls"])
		for sd: float in [1.0, -1.0]:
			var pos := c - Vector3.UP * SkaterSim.HANGER
			if w.inside(c + Vector3.UP * 0.35) or not w.clear(c + Vector3.UP * 0.05, c + Vector3.UP * 0.9):
				_skip("no room over the edge")
				continue
			var v := tan * float(SPEEDS[rng.randi() % 4]) * (1.0 if rng.randf() < 0.5 else -1.0) + side * sd * rng.randf_range(0.0, 2.5) + Vector3.UP * rng.randf_range(-1.0, 1.5)
			_fall("off an edge", {"i": -1 - poly, "label": "%s/%s" % [P.get_meta("zone", ""), P.name]}, pos, Vector3.UP, v, v, rng)


func _fall(kind: String, p: Dictionary, pos: Vector3, up: Vector3, v: Vector3, f: Vector3, rng: RandomNumberGenerator, into := Vector3.ZERO) -> void:
	var sim := d.sim
	var seed_ := rng.randi() & 0xffff
	if kind.begins_with("riding"):
		d.start_ride(pos, up, f, v.length(), seed_)
	else:
		d.start_air(pos, v, f if Vector3(f.x, 0, f.z).length() > 0.05 else Vector3.RIGHT, seed_)
	var inp := d.inp
	inp.clear()
	# (in the game he has come from some spawn: what he goes back to)
	var b := _behind(pos)
	if not b.is_empty():
		sim._safe = [{"t": -9.0, "pos": b.pos, "up": Vector3.UP, "fwd": b.dir, "speed": 4.6, "switched": false}]
	sim.events.clear()
	g.begin()
	var early := rng.randf() < 0.5
	var fell := -1
	var ups := 0
	var start := {"kind": kind, "pos": sim.pos, "vel": sim.vel, "up": sim.up, "fwd": sim.fwd, "seed": seed_, "into": into, "early": early}
	for k in AT + LIES + UP_FOR:
		if fell < 0 and (k == AT or sim.state == SkaterSim.S.BAIL):
			if sim.state != SkaterSim.S.BAIL:
				sim._bail("Proving", into)
				g.fell()
			fell = k
		inp.pop = early and fell >= 0 and (k - fell) > EARLY and (k - fell) % 8 < 4 and sim.state == SkaterSim.S.BAIL
		g.before()
		sim.tick(inp, DT)
		g.after()
		sim.events.clear()
		ticks += 1
		if fell >= 0 and sim.state != SkaterSim.S.BAIL:
			ups += 1
			if ups > UP_FOR or sim.state == SkaterSim.S.BAIL:
				break
	n_falls += 1
	var end := g.lay_on if g.lay_on != "" else ("got up before" if fell >= 0 else "did not fall")
	ends[end] = int(ends.get(end, 0)) + 1
	by_kind[kind] = int(by_kind.get(kind, 0)) + 1
	var who: String = p.get("label", "") if p.has("label") else w.label(p.o)
	var seen := {}
	var over: float = w.above_the_ground(pos)
	for e: Dictionary in g.events:
		# (what is told of a point 1.6 m up is of nobody who lies; and who is thrown over a border he was near the top of has gone through nothing)
		if String(e.check).ends_with("1.6 m") or seen.has(e.check):
			continue
		if e.check == "out of the place" and over > 2.5:
			_skip("over the border from high up")
			continue
		seen[e.check] = true
		var key := "%s|%s|%s" % [e.check, who, kind]
		if not faults.has(key):
			faults[key] = {"check": e.check, "object": who, "kind": kind, "n": 0, "examples": []}
		faults[key].n += 1
		if faults[key].examples.size() < MAX_EXAMPLES:
			var x := e.duplicate()
			x.erase("recent")
			x.start = start
			x.patch = p.get("i", 0)
			x.ny = snappedf(up.y, 0.001) if kind.begins_with("riding") else snappedf(Vector3(p.get("n", Vector3.ZERO)).y, 0.001)
			x.over = snappedf(over, 0.01)
			faults[key].examples.append(x)


## The same fall once more: prints nothing, leaves what it brought in g.events. `each` is called after every tick.
func again(s: Dictionary, each := Callable()) -> void:
	var sim := d.sim
	if String(s.kind).begins_with("riding"):
		d.start_ride(s.pos, s.up, s.fwd, Vector3(s.vel).length(), int(s.seed))
	else:
		d.start_air(s.pos, s.vel, s.fwd, int(s.seed))
	sim.fwd = s.fwd
	sim.vel = s.vel
	var b := _behind(s.pos)
	if not b.is_empty():
		sim._safe = [{"t": -9.0, "pos": b.pos, "up": Vector3.UP, "fwd": b.dir, "speed": 4.6, "switched": false}]
	d.inp.clear()
	sim.events.clear()
	g.begin()
	var fell := -1
	var ups := 0
	for k in AT + LIES + UP_FOR:
		if fell < 0 and (k == AT or sim.state == SkaterSim.S.BAIL):
			if sim.state != SkaterSim.S.BAIL:
				sim._bail("Proving", s.into)
				g.fell()
			fell = k
		d.inp.pop = bool(s.early) and fell >= 0 and (k - fell) > EARLY and (k - fell) % 8 < 4 and sim.state == SkaterSim.S.BAIL
		g.before()
		sim.tick(d.inp, DT)
		g.after()
		if each.is_valid():
			each.call(k + 1)
		sim.events.clear()
		if fell >= 0 and sim.state != SkaterSim.S.BAIL:
			ups += 1
			if ups > UP_FOR:
				break


func _behind(p: Vector3) -> Dictionary:
	var best := {}
	var far := INF
	for s: Dictionary in _spawns:
		var q := p.distance_squared_to(s.pos)
		if q < far:
			far = q
			best = s
	return best
