extends RefCounted
## LOCK at every wall (E): somebody flies along an upright face, or at it, or rides up beside it, with LOCK held; he rides it or plants on
## it, and leaves it by its end, by letting go, with a jump or with a flip; and several times over wherever something else stands so near
## in front of it that nobody has room between. Every tick is watched (guard.gd).
##
##   f.setup(world[, sim]); f.do_patch(patch); f.result(); f.again(start[, each])

const Driver := preload("res://tests/prove/lib/driver.gd")
const Guard := preload("res://tests/prove/lib/guard.gd")

const DT := 1.0 / 120.0
const STEEP := 0.35                     # (what leans further is no wall to the simulation)
const HIGH := 3.2                       # so far over what is below a board gets at a wall
const SLOT := 1.8                       # something so near in front of a face leaves nobody room to lie across
const NARROW := 0.36                    # ... and between faces so near no board goes
const EACH := 1                         # runs of a kind at every face
const EACH_SLOT := 4                    # ... and in a slot
const RUN := 160                        # ticks
const NEVER := 60                       # who is on no wall after these gets on none
const DONE := 30                        # ticks on the ground again, and it is over
const LIES := 330                       # as long as anybody lies, and a little
const UP_FOR := 36                      # ... and so long after he has got up
const MAX_EXAMPLES := 3
const WAYS := ["hold", "pop", "flip", "let go", "again", "pop"]
const FAST := [2.5, 4.0, 6.5, 10.0]
const INTO := [1.2, 2.2, 3.5, 5.5]

var w
var d: Driver
var g: Guard
var n_runs := 0
var by := {}                             # kind -> runs
var walls := {}                          # ride, plant -> how many got on a wall so
var ends := {}                           # how they left it -> how many
var slots := 0                           # faces with something in front
var runs := {}                           # patch -> a letter for each of its runs: r rode, p planted, . got on no wall; big if something was told
var skips := {}
var faults := {}                         # "check|object|kind" -> {check, object, kind, n, examples}
var ticks := 0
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
	n_runs = 0
	by = {}
	walls = {}
	ends = {}
	slots = 0
	runs = {}
	skips = {}
	faults = {}
	ticks = 0


func result() -> Dictionary:
	return {"runs": n_runs, "by": by, "walls": walls, "ends": ends, "slots": slots, "each": runs, "skips": skips, "faults": faults, "ticks": ticks}


func _skip(k: String) -> void:
	skips[k] = int(skips.get(k, 0)) + 1


func do_patch(p: Dictionary) -> void:
	var n: Vector3 = p.n
	if absf(n.y) > STEEP:
		return
	var at: Vector3 = p.p
	if not w.in_play(at + n * 0.1, 0.0) or w.inside(at + n * 0.03) or w.void_below(at + n * 0.05):
		_skip("nobody gets there")
		return
	var out := Vector3(n.x, 0, n.z).normalized()
	var front: Dictionary = w.ray(at + n * 0.02, at + n * SLOT)
	var slot: bool = not front.is_empty() and (front.normal as Vector3).dot(n) < -0.3
	var wide: float = at.distance_to(front.position) if not front.is_empty() else SLOT
	if wide < NARROW:
		_skip("too narrow for a board")
		return
	var over := at + out * minf(0.35, wide * 0.5)
	var below: Dictionary = w.ray(over, over - Vector3.UP * 6.0)
	if below.is_empty():
		_skip("over nothing")
		return
	var high: float = at.y - below.position.y
	if high > HIGH:
		_skip("higher than anybody gets")
		return
	if slot:
		slots += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(p.i), "walls"])
	var t := out.cross(Vector3.UP).normalized()
	for k in (EACH_SLOT if slot else EACH):
		for kind: String in ["along", "at"]:
			var off := rng.randf_range(0.17, minf(0.55, wide - 0.17))
			var pos := at + out * off
			pos.y = maxf(at.y + rng.randf_range(-0.2, 0.2), below.position.y + 0.16)
			var sg := 1.0 if rng.randf() < 0.5 else -1.0
			var v := Vector3.UP * rng.randf_range(-1.5, 2.6)
			if kind == "along":
				var fast: float = FAST[rng.randi() % 4]
				v += t * sg * fast - out * rng.randf_range(0.6, minf(fast, 5.0))
			else:
				var hard: float = INTO[rng.randi() % 4]
				v += t * rng.randf_range(-0.3, 0.3) * hard - out * hard
			_try(kind, slot, p, pos, Vector3.UP, v, Vector3(v.x, 0, v.z), rng)
	# --- LOCK held while he rides towards it, as it is done: the hop up it is the game's
	if high < 1.4 and (below.normal as Vector3).y > 0.7:
		for k in (EACH_SLOT if slot else EACH):
			var a := deg_to_rad(rng.randf_range(12.0, 44.0))
			var fast: float = FAST[rng.randi() % 4]
			var off := minf(rng.randf_range(0.3, 0.3 + fast * 0.1), wide - 0.2)
			var sg := 1.0 if rng.randf() < 0.5 else -1.0
			var dir := (t * sg * cos(a) - out * sin(a)).normalized()
			var from := at + out * off - t * sg * off / tan(a) * 0.4
			var g0: Dictionary = w.ray(Vector3(from.x, below.position.y + 0.6, from.z), Vector3(from.x, below.position.y - 0.6, from.z))
			if g0.is_empty() or (g0.normal as Vector3).y < 0.7 or not w.in_play(g0.position, 0.0):
				_skip("no floor to come from")
				continue
			var m: Vector3 = g0.normal
			_try("from the ground", slot, p, (g0.position as Vector3), m, dir.slide(m).normalized() * fast, dir.slide(m).normalized(), rng)


## With room where it begins, or not at all.
func _try(kind: String, slot: bool, p: Dictionary, pos: Vector3, up: Vector3, v: Vector3, f: Vector3, rng: RandomNumberGenerator) -> void:
	var way: String = WAYS[rng.randi() % WAYS.size()]
	var still := rng.randf() < 0.5
	var s := {"kind": kind, "slot": slot, "pos": pos, "vel": v, "up": up, "fwd": f.normalized(), "seed": rng.randi() & 0xffff, "way": way, "after": rng.randi_range(2, 34), "sx": 0.0 if still else rng.randf_range(-1.0, 1.0), "sy": 0.0 if still else rng.randf_range(-1.0, 1.0)}
	# (free, not within something: seen from the wall he goes for)
	if w.touches(pos + up * 0.17, 0.11) or w.touches_capsule(pos + up * 0.28, pos + up * 1.26, 0.12) or not w.clear(pos + up * 0.02, pos + up * 1.4) or w.inside(pos + up * 0.5) \
			or not w.clear(p.p + p.n * 0.03, Vector3(pos.x, p.p.y, pos.z)):
		_skip("no room to come from")
		return
	var how := _go(s)
	n_runs += 1
	by[kind] = int(by.get(kind, 0)) + 1
	if slot:
		by["in a slot"] = int(by.get("in a slot", 0)) + 1
	var who: String = w.label(p.o)
	var over: float = w.above_the_ground(pos)
	var seen := {}
	for e: Dictionary in g.events:
		if String(e.check).ends_with("1.6 m") or seen.has(e.check):
			continue
		# (who jumps over a border he was near the top of has gone through nothing)
		if e.check == "out of the place" and over > 2.5:
			_skip("over the border from high up")
			continue
		seen[e.check] = true
		var key := "%s|%s|%s" % [e.check, who, kind + (", in a slot" if slot else "")]
		if not faults.has(key):
			faults[key] = {"check": e.check, "object": who, "kind": kind + (", in a slot" if slot else ""), "n": 0, "examples": []}
		faults[key].n += 1
		if faults[key].examples.size() < MAX_EXAMPLES:
			var x := e.duplicate()
			x.start = s
			x.patch = p.i
			faults[key].examples.append(x)
	# (a slot's runs have a bar before them)
	runs[int(p.i)] = String(runs.get(int(p.i), "|" if slot else "")) + (how if seen.is_empty() else (how.to_upper() if how != "." else ":"))


## Ridden (r), planted on (p) or not got on (.), whatever he got on first.
func _go(s: Dictionary, each := Callable(), told := true) -> String:
	var sim := d.sim
	if s.kind == "from the ground":
		d.start_ride(s.pos, s.up, s.fwd, Vector3(s.vel).length(), int(s.seed))
	else:
		d.start_air(s.pos, s.vel, s.fwd, int(s.seed))
	sim.fwd = s.fwd
	sim.vel = s.vel
	sim.up = s.up
	var b := _behind(s.pos)
	if not b.is_empty():
		sim._safe = [{"t": -9.0, "pos": b.pos, "up": Vector3.UP, "fwd": b.dir, "speed": 4.6, "switched": false}]
	sim.events.clear()
	g.begin()
	var inp := d.inp
	var on := -1
	var off := -1
	var fell := false
	var ups := 0
	var rode := 0
	var first := "."
	for k in RUN + LIES + UP_FOR:
		inp.clear()
		inp.x = s.sx
		inp.y = s.sy
		inp.lock = true
		match String(s.way):
			"let go":
				inp.lock = on < 0 or k - on < 18
			"again":
				inp.lock = off < 0 or k - off > 5
			"pop":
				inp.pop = on >= 0 and off < 0 and k - on >= int(s.after) and k - on < int(s.after) + 14
			"flip":
				inp.flip = on >= 0 and off < 0 and k - on >= int(s.after) and k - on < int(s.after) + 6
		g.before()
		sim.tick(inp, DT)
		g.after()
		for e: Dictionary in sim.events:
			if e.e == "wall":
				if told:
					var how := "plant" if bool(e.get("plant", false)) else "ride"
					walls[how] = int(walls.get(how, 0)) + 1
				if on < 0:
					on = k
					first = "p" if bool(e.get("plant", false)) else "r"
			elif e.e == "wall_end":
				off = k
				if told:
					ends[String(e.why)] = int(ends.get(String(e.why), 0)) + 1
		if each.is_valid():
			each.call(k + 1)
		sim.events.clear()
		ticks += 1
		if sim.state == SkaterSim.S.BAIL:
			fell = true
			ups = 0
		elif fell:
			ups += 1
			if ups > UP_FOR:
				break
		else:
			rode = rode + 1 if sim.state == SkaterSim.S.RIDE and k > 8 else 0
			if k >= RUN or (on < 0 and k >= NEVER) or (on >= 0 and rode > DONE):
				break
	return first


## The same run once more: leaves what it brought in g.events. `each` is called after every tick.
func again(s: Dictionary, each := Callable()) -> void:
	_go(s, each, false)


func _behind(p: Vector3) -> Dictionary:
	var best := {}
	var far := INF
	for s: Dictionary in _spawns:
		var q := p.distance_squared_to(s.pos)
		if q < far:
			far = q
			best = s
	return best
