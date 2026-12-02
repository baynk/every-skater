extends RefCounted
## Wild players (wild.gd) as they are in the game: in its own Session, at 60 pictures a second, with the body that comes off the board,
## slides, lies and gets up in its own time and tells the simulation when it is up and where (sim.waits).  Every tick is watched by
## guard.gd, as it is everywhere; and of the body, in every picture of a fall, this is looked at: its middle (hips, chest, head) goes
## through nothing and is in nothing; it lies where it says it does; and from there is a way to where he rolls again.
##
##   p.open(world, parent[, sim]); p.read([lists]); var events: Array = await p.play(seed, secs)
##   await p.again(episode, tape, downs)      what it brings once more: when he was up, and where, is kept with it
##
## (a program that uses it is run with --fixed-fps 60: two ticks a picture, as fast as they come)

const Wild := preload("res://tests/prove/lib/wild.gd")
const Guard := preload("res://tests/prove/lib/guard.gd")

const PARTS := ["hips", "chest", "head"]
const IN := 6                        # pictures in something before it is told
const PATIENT := 0.6                 # so many of those who lie there press nothing
const AT := [0.5, 0.95, 1.4]         # a way is looked for at these heights
const THICK := 0.14
const LIMIT := 2                     # events of one kind in one episode

var w
var session: Session
var sim: SkaterSim
var wild: Wild
var guard: Guard
var events: Array = []               # of this run
var ticks := 0
var pictures := 0                    # of falls that were looked at
## n falls, and why; up: by_himself, with pop, waited (as long as the simulation waits for him), cut (the episode was over); far: put back
## somewhere else, and because of what; longest and all of them in tenths of a second; how far from where he lay he rolls again
var falls := {}

var _st := {}
var _k := 0
var _n := 0
var _per := 2
var _hands := Callable()
var _tape := PackedByteArray()
var _own := false                    # hands of my own
var _patient := false
var _rng := RandomNumberGenerator.new()
var _last: Array = []
var _had := false
var _in := 0
var _lay := Vector3.INF
var _fell_at := Vector3.ZERO
var _t := 0.0
var _up := false
var _pending: Array = []
var _counts := {}
var _again := false


## The simulation, watched from outside: before and after every tick, and when he is put on his board again.
class Watched extends SkaterSim:
	var eye = null

	func tick(i: SimInput, dt: float) -> void:
		if eye == null:
			super.tick(i, dt)
			return
		eye.before()
		super.tick(i, dt)
		eye.after()

	func respawn() -> void:
		if eye != null:
			eye.up_from(lies_at, is_up, bail_t)
		super.respawn()


## The place as a stage of the game: what it needs, from my own reading of the level.
class Place extends Stage:
	func take(w_) -> void:
		edges = w_.edges
		meta = w_.meta.duplicate(true)
		var list: Array = []
		for s: Dictionary in meta.get("spawns", []):
			list.append({"id": s.name, "pos": s.pos, "dir": s.dir, "speed": 4.6, "zone": s.get("zone", "")})
		meta.spawns = list


func open(world, parent: Node, s: Watched = null) -> void:
	w = world
	var stage := Place.new()
	stage.take(w)
	parent.add_child(stage)
	session = Session.new()
	sim = s if s != null else Watched.new()
	session.sim = sim
	parent.add_child(session)
	session.setup(stage, Hero.build())
	session.running = false
	guard = Guard.new()
	wild = Wild.new()
	wild.setup(w, guard)
	# (the hands are the wild player's, the skater is the session's)
	wild.sim = sim
	wild.inp = session.inp
	w.tell(sim)
	wild._fresh = sim.save()
	guard.setup(w, sim)
	sim.set("eye", self)
	session.ext = _press
	clear()


func read(lists := {}) -> Dictionary:
	return wild.read(lists)


func clear() -> void:
	events = []
	ticks = 0
	pictures = 0
	falls = {"n": 0, "by_himself": 0, "pop": 0, "waited": 0, "cut": 0, "far": 0, "longest": 0.0, "tenths": {}, "off": {}, "why": {}, "far_by": {}, "far_at": []}


# ---- a run ----------------------------------------------------------------------------------------

## One whole run of `secs`, made of starts and what follows (wild.gd). The events it brought.
func play(seed_: int, secs: float) -> Array:
	wild.fresh(seed_)
	_rng.seed = seed_ * 7 + 1
	var first := events.size()
	var total := int(secs * 120.0)
	while wild.run_ticks < total:
		var n := mini(wild.rng.randi_range(720, 3000), total - wild.run_ticks)
		if n < 240:
			break
		await _episode({}, n, Callable())
	return events.slice(first)


## One start of one's own, n ticks, with hands(tick, input).
func one(st: Dictionary, n: int, hands: Callable) -> void:
	await _episode(st, n, hands)


func _episode(st: Dictionary, n: int, hands: Callable) -> void:
	_begin_session()
	if st.is_empty():
		_st = wild.opened()
	else:
		_st = st
		wild._use(st)
		guard.begin()
		session.inp.clear()
		wild.tape = PackedByteArray()
	_put_there()
	_per = 120 / wild.fps
	_hands = hands
	_again = false
	_n = n
	await _go()


func _begin_session() -> void:
	session.running = false
	_n = 0
	_k = 0
	session.begin({"pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.0], "speed": 0.0}, 1.0e9)
	session.running = false


## The simulation stands where it should: so do the body, the camera and everything that remembers.
func _put_there() -> void:
	sim.waits = true
	sim.is_up = false
	sim.lies_at = Vector3.INF
	if session.fall.active:
		session.fall.end()
	session.fall.forget()
	session.anim.teleport()
	session.cam.snap()
	session.film.cut()
	sim.events.clear()
	_had = false
	_in = 0
	_lay = Vector3.INF
	_pending = []
	_counts = {}


func _go() -> void:
	session.running = true
	var tree := session.get_tree()
	while _k < _n:
		await tree.process_frame
		_finish()
		_look()
	session.running = false
	if sim.state == SkaterSim.S.BAIL:
		falls.cut = int(falls.cut) + 1
	_finish()


## What the hands do at the beginning of a tick (the session's `ext`).
func _press(inp: SimInput, _dt: float) -> void:
	if _k >= _n:
		inp.clear()
		return
	if _hands.is_valid():
		_hands.call(_k, inp)
	elif _k % _per == 0:
		wild._hands(_per)
		if sim.state == SkaterSim.S.BAIL and _patient:
			inp.pop = false
	wild._record()


## (the simulation's: before and after every tick)
func before() -> void:
	if _k < _n:
		guard.before()


func after() -> void:
	if _k >= _n:
		return
	guard.after()
	if not _again:
		if _hands.is_valid():
			wild.run_ticks += 1
		else:
			wild.ticked(_k)
	_k += 1
	ticks += 1
	for e: Dictionary in sim.events:
		if e.e == "bail":
			falls.n = int(falls.n) + 1
			falls.why[sim.bail_why] = int(falls.why.get(sim.bail_why, 0)) + 1
			_patient = _rng.randf() < PATIENT
			_fell_at = sim.pos
		elif e.e == "respawn":
			_rolls_again(e)
	for e: Dictionary in guard.events:
		_keep(e)
	guard.events = []


## (he is about to be put on his board: where the body says it lies, whether it is up, how long it has been)
func up_from(lay: Vector3, is_up: bool, t: float) -> void:
	_lay = lay
	_up = is_up
	_t = t


## He rolls again: there must be a way from where the body was drawn to where it says it lay, and from there to where he is.
func _rolls_again(e: Dictionary) -> void:
	var how := "by_himself" if _up else ("waited" if _t > SkaterSim.WAIT_T - 0.02 else "pop")
	falls[how] = int(falls[how]) + 1
	falls.longest = maxf(float(falls.longest), _t)
	var k := str(int(_t * 10.0))
	falls.tenths[k] = int(falls.tenths.get(k, 0)) + 1
	if bool(e.get("far", false)):
		falls.far = int(falls.far) + 1
		var q: Vector3 = _lay if _lay.is_finite() else _fell_at
		var g: Dictionary = w.ray(q + Vector3.UP * 0.5, q - Vector3.UP * 1.5)
		var by := "in the water" if w.in_water(q) else ("nothing under him" if g.is_empty() else ("on a slope" if g.normal.y < 0.985 else "no room"))
		falls.far_by[by] = int(falls.far_by.get(by, 0)) + 1
		if falls.far_at.size() < 8:
			falls.far_at.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01), by])
	elif _had and _lay.is_finite():
		var h: Dictionary = w.ray(_last[0], _lay + Vector3.UP * 0.03)
		if not h.is_empty():
			_tell("got up: does not lie there", {"hit": w.who(h), "lies": _lay, "drawn": _last[0]})
		if not way(_lay, sim.pos):
			h = w.ray(_lay + Vector3.UP * 0.9, sim.pos + Vector3.UP * 0.9)
			_tell("got up: no way there", {"hit": w.who(h) if not h.is_empty() else "", "lies": _lay})
		var off := Vector2(sim.pos.x - _last[0].x, sim.pos.z - _last[0].z).length()
		k = str(int(off * 10.0))
		falls.off[k] = int(falls.off.get(k, 0)) + 1
	_lay = Vector3.INF
	_had = false


## Can a body get from a to b, both on the ground: over what is low, or under what is high? (a ball as thick as a head, at the height of
## the knees, the hips or the shoulders, comes through at one of them)
func way(a: Vector3, b: Vector3) -> bool:
	if a.distance_squared_to(b) < 1e-4:
		return true
	for h: float in AT:
		var from := free_of(a + Vector3.UP * h)
		if not w.touches(from, THICK) and w.sweep(from, b + Vector3.UP * h - from, THICK) > 0.995:
			return true
	return false


## Where the ball has room that looks for a way: at c, or moved out of what it touches there by what is missing (who lies nearer to a wall than
## a head is thick turns away from it), as long as the middle of it goes through nothing.
func free_of(c: Vector3) -> Vector3:
	var at := c
	for k in 4:
		var q: Dictionary = w.rest(at, THICK)
		if q.is_empty():
			return at
		var away := at - (q.point as Vector3)
		if away.length() < 1e-4:
			return c                                # (its middle is in it)
		at += away.normalized() * (THICK - away.length() + 0.002)
		if not w.clear(c, at):
			return c
	return at


# ---- the body -------------------------------------------------------------------------------------

## The middle of the body as it is drawn: hips, chest, head.
func trunk() -> Array:
	var g: Array = session.anim.rig.g
	var x: Transform3D = session.anim.global_transform
	return [x * (g[RiderRig.HIPS] as Transform3D).origin, x * (g[RiderRig.CHEST] as Transform3D).origin, x * (g[RiderRig.HEAD] as Transform3D).origin]


## At every picture.
func _look() -> void:
	if not session.fall.active or sim.state != SkaterSim.S.BAIL:
		_had = false
		_in = 0
		return
	var t := trunk()
	pictures += 1
	if _had:
		for i in 3:
			if (t[i] as Vector3).distance_squared_to(_last[i]) > 1e-10:
				var h: Dictionary = w.ray(_last[i], t[i])
				if not h.is_empty():
					_tell("body: went through", {"part": PARTS[i], "hit": w.who(h), "n": h.normal, "moved": snappedf((t[i] as Vector3).distance_to(_last[i]), 0.001), "after": snappedf(sim.bail_t, 0.01)})
	_in = _in + 1 if w.inside(t[0]) and w.inside(t[1]) else 0
	if _in == IN:
		_tell("body: inside something", {"drawn": t[0], "after": snappedf(sim.bail_t, 0.01)})
	_last = t
	_had = true


func _tell(check: String, d: Dictionary) -> void:
	_counts[check] = int(_counts.get(check, 0)) + 1
	if int(_counts[check]) > LIMIT:
		return
	var e := {"check": check, "tick": guard.ticks, "at": sim.pos, "up": sim.up, "v": sim.vel, "is": SkaterSim.S.keys()[sim.state], "why": sim.bail_why}
	e.merge(d)
	_keep(e)


# ---- what is kept ---------------------------------------------------------------------------------

## (with everything that led up to it; when and where he was up again is only known when the session has gone on: _finish)
func _keep(e: Dictionary) -> void:
	e.episode = _st.duplicate(true)
	e.episode.fps = wild.fps
	e.episode.ticks = _k
	e.tape = Marshalls.raw_to_base64(wild.tape.slice(0, 3 * maxi(_k, 1)).compress(FileAccess.COMPRESSION_GZIP))
	_pending.append(e)


func _finish() -> void:
	for e: Dictionary in _pending:
		e.downs = session.downs.duplicate(true)
		events.append(e)
	_pending = []


## A stretch kept in an event, once more: what `episode` says, the tape, and when and where he was up again. The events it brings.
func again(ep: Dictionary, tape_: PackedByteArray, downs: Array) -> Array:
	var first := events.size()
	_begin_session()
	_st = ep
	wild._use({"kind": ep.kind, "pos": ep.pos, "vel": ep.vel, "up": ep.up, "fwd": ep.fwd, "seed": int(ep.seed), "speed": float(ep.get("speed", 0.0))})
	guard.begin()
	if ep.kind == "marker":
		guard.placed()
	session.inp.clear()
	_put_there()
	wild.tape = tape_
	_hands = Callable()
	_again = true
	_n = tape_.size() / 3
	session.play(tape_, downs)
	await _go()
	var back := events.slice(first)
	events = events.slice(0, first)
	return back
