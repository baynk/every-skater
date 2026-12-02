extends RefCounted
## Somebody brakes to a standstill and stands (play, Nov 28: S held to a stop, A and D turn him on the spot, W or PUSH takes him away): near walls, in corners, at the foot and on the top of kerbs.
## He turns 720 degrees one way and 720 the other, turns to where there is most room, and pushes off. What is asked: nothing of his board or body goes through anything (driver.gd, guard.gd); he stays
## where he stands; he turns at all; and he is a metre and a half away after five seconds of pushing. Every tick is watched, at 30, 60 and 120 frames a second.
##
##   s.setup(world[, sim]); s.place(i) -> Dictionary; s.go(start) -> Dictionary

const Driver := preload("res://tests/prove/lib/driver.gd")
const Guard := preload("res://tests/prove/lib/guard.gd")

const DT := 1.0 / 120.0
const FPS := [30, 60, 120]
const TURNS := 720.0                    # degrees, each way
const TURN_MOST := 9.0                  # s for that: 720 at 80 degrees a second
const BRAKE_MOST := 4.0
const STILL := 0.06                     # m/s
const KEPT := 12                        # ticks he has to stand before he is asked anything
const SPOT := 0.35                      # m he may move while he turns on the spot (or as far as the game says he steps aside, and 5 cm: STAND_FAR)
const ROUND := 90.0                      # degrees: less than that and he cannot turn at all; more and not all the way round, beside something, is told
const FACE := 12.0                      # degrees off the way out, and he pushes
const FACE_MOST := 3.0
const AWAY := 1.5                       # m from where he stood, ...
const AWAY_MOST := 5.0                  # ... within so many seconds of pushing
const TRIES := 400                      # so many places are looked at for one of the kind that is wanted
const KINDS := ["corner", "wall", "corner", "wall", "corner", "wall", "kerb foot", "kerb top", "wall", "open"]
const BAD := ["through", "inside", "below", "sunk", "hang", "held up", "stuck", "off the map", "went through", "across something"]

var w
var d: Driver
var g: Guard
var spot_most := SPOT
var flat_y := 0.9968                     # ... and no steeper ground than he stands on (STAND_UP of the game)
var _flat: Array = []


func setup(world, sim: SkaterSim = null) -> void:
	w = world
	d = Driver.new()
	d.setup(world, sim)
	g = Guard.new()
	g.setup(world, d.sim)
	var code: GDScript = SkaterSim
	var law: Dictionary = code.get_script_constant_map()
	spot_most = maxf(SPOT, float(law.get("STAND_FAR", 0.0)) + 0.05)
	flat_y = float(law.get("STAND_UP", flat_y)) + 0.0001
	for p: Dictionary in w.patches():
		if float(p.n.y) > flat_y and w.in_play(p.p, 0.0) and not w.inside(p.p + Vector3.UP * 0.1) and not w.void_below(p.p + Vector3.UP * 0.1):
			_flat.append(p)


## Does this simulation have standing at all? (play's, or the one of a test)
func has_it() -> bool:
	return d.sim.get("stands") != null or d.sim.get("fake_stands") != null


func stands() -> bool:
	var s: Variant = d.sim.get("stands")
	if s == null:
		s = d.sim.get("fake_stands")
	return s == true


## The distances to what stands round him, at knee height (0.4 m) and at wheel height (0.08 m): {knee: [12], wheel: [12], drop: how far it falls to the side}.
func look(c: Vector3) -> Dictionary:
	var knee: Array = []
	var wheel: Array = []
	var drop := 0.0
	for i in 12:
		var u := Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0))
		var h: Dictionary = w.ray(c + Vector3.UP * 0.4, c + Vector3.UP * 0.4 + u * 1.6)
		knee.append(INF if h.is_empty() else c.distance_to(Vector3(h.position.x, c.y, h.position.z)))
		h = w.ray(c + Vector3.UP * 0.08, c + Vector3.UP * 0.08 + u * 0.9)
		wheel.append(INF if h.is_empty() else c.distance_to(Vector3(h.position.x, c.y, h.position.z)))
		h = w.ray(c + u * 0.45 + Vector3.UP * 0.1, c + u * 0.45 - Vector3.UP * 0.6)
		if h.is_empty():
			drop = maxf(drop, 0.7)
		else:
			drop = maxf(drop, c.y - h.position.y)
	return {"knee": knee, "wheel": wheel, "drop": drop}


## What kind of place it is: corner (walls on two sides that stand at 60 to 120 degrees to each other), wall, kerb foot (something low beside him), kerb top (it falls away by 8 to 40 cm), open.
static func kind_of(at: Dictionary) -> String:
	var knee: Array = at.knee
	var near: Array = []
	for i in 12:
		if knee[i] < 0.75:
			near.append(i)
	for a in near:
		for b in near:
			var q: int = mini(absi(a - b), 12 - absi(a - b))
			if q >= 2 and q <= 4:
				return "corner"
	if not near.is_empty():
		return "wall"
	if at.wheel.any(func(x): return x < 0.6):
		return "kerb foot"
	if at.drop >= 0.08 and at.drop <= 0.4:
		return "kerb top"
	if at.wheel.all(func(x): return x == INF) and at.drop < 0.05:
		return "open"
	return "other"


## Is there room for somebody at `c`, and is he in nothing there?
func fits(c: Vector3) -> bool:
	for y: float in [0.05, 0.3, 0.9]:
		if w.inside(c + Vector3.UP * y):
			return false
	return w.room(c + Vector3.UP * 0.01) and w.stands(c + Vector3.UP * 0.01)


## The place of number `i`: {kind, pos, fwd, speed, fps, seed, first, hands}, or {skip} when none of the kind was found.
func place(i: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([i, "stand"])
	var kind: String = KINDS[i % KINDS.size()]
	for k in TRIES:
		var p: Dictionary = _flat[rng.randi() % _flat.size()]
		var c: Vector3 = p.p + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
		var h: Dictionary = w.ray(c + Vector3.UP * 0.5, c - Vector3.UP * 0.4)
		if h.is_empty() or (h.normal as Vector3).y < flat_y:
			continue
		c = h.position
		var at := look(c)
		if kind_of(at) != kind:
			continue
		var close: float = at.knee.min()
		if kind in ["wall", "corner"] and close < 0.24:
			continue
		if not fits(c):
			continue
		var fwd: Vector3
		if kind in ["wall", "corner"] and rng.randf() < 0.6:
			var n: int = at.knee.find(close)
			var a := TAU * n / 12.0 + rng.randf_range(-0.7, 0.7)
			fwd = Vector3(cos(a), 0, sin(a))
		else:
			var a := rng.randf() * TAU
			fwd = Vector3(cos(a), 0, sin(a))
		return {"i": i, "kind": kind, "pos": c, "fwd": fwd, "speed": rng.randf_range(0.5, 1.2), "fps": FPS[i % 3], "seed": rng.randi() & 0xffff, "first": 1 if rng.randf() < 0.5 else -1, "hands": "W" if rng.randf() < 0.5 else "PUSH"}
	return {"i": i, "kind": kind, "skip": "no place of this kind found"}


## Where there is most room, from there: [a heading, how far], of 16 headings.
func way_out(p: Vector3) -> Array:
	var best := [0.0, -1.0]
	for i in 16:
		var a := TAU * i / 16.0
		var u := Vector3(cos(a), 0, sin(a))
		var far := 3.0
		for y: float in [0.17, 0.5, 0.9]:
			var h: Dictionary = w.ray(p + Vector3.UP * y, p + Vector3.UP * y + u * 3.0)
			if not h.is_empty():
				far = minf(far, Vector2(h.position.x - p.x, h.position.z - p.z).length())
		if far > best[1]:
			best = [a, far]
	return best


## One of them. What it brings: {end, stood, yaw: [deg, deg], moved, away, away_t, faults: [{check, tick, phase, ...}]}.
func go(s: Dictionary, each := Callable()) -> Dictionary:
	var sim := d.sim
	var res := {"end": "", "stood": false, "yaw": [0.0, 0.0], "moved": 0.0, "away": 0.0, "away_t": -1.0, "faults": [], "told": {}, "ticks": 0, "phase": "brake", "spot": null}
	if not has_it():
		res.end = "this simulation has no standing"
		return res
	d.start_ride(s.pos, Vector3.UP, s.fwd, float(s.speed), int(s.seed))
	sim.events.clear()
	g.begin()
	d.events = []
	var inp := d.inp
	inp.clear()
	var per := int(120.0 / int(s.fps))
	var phase := "brake"
	var t0 := 0
	var yaw := 0.0
	var last: Vector3 = sim.fwd
	var spot: Vector3 = sim.pos
	var was := {}
	var target := 0.0
	var kept := 0
	for k in int((BRAKE_MOST + 2.0 * TURN_MOST + FACE_MOST + AWAY_MOST + 2.0) * 120.0):
		# --- what the hands hold, at the beginning of a picture
		if k % per == 0:
			inp.clear()
			match phase:
				"brake":
					inp.y = -1.0
				"turn 1":
					inp.x = float(s.first)
				"turn 2":
					inp.x = -float(s.first)
				"face":
					inp.x = signf(wrapf(target - heading(sim.fwd), -PI, PI))
				"push":
					if String(s.hands) == "W":
						inp.y = 1.0
					else:
						inp.push = true
		g.before()
		d.tick()
		g.after()
		res.ticks = k + 1
		# --- what has gone wrong
		for f: Dictionary in d.found:
			if _bad(String(f.check)):
				_note(res, was, String(f.check), k, phase, f)
		# (what is only seen, and what is put right in one tick: told, not judged)
		for f: Dictionary in d.found:
			if String(f.check) in ["jump", "eye jump", "snap", "drawn apart"]:
				var q: Dictionary = res.told.get_or_add(String(f.check), {"n": 0, "most": 0.0, "phase": phase, "tick": k + 1})
				q.n += 1
				q.most = maxf(q.most, float(f.get("by", 0.0)))
			if String(f.check).begins_with("through drawn"):
				res.drawn = int(res.get("drawn", 0)) + 1
		d.found.clear()
		for e: Dictionary in g.events:
			if _bad(String(e.check)) and not String(e.check).ends_with("1.6 m"):
				_note(res, was, String(e.check), k, phase, e)
		g.events = []
		sim.events.clear()
		if sim.state == SkaterSim.S.BAIL:
			_note(res, was, "fell", k, phase, {"why": sim.bail_why})
			res.end = "fell in " + phase
			break
		# --- where he is in it
		var f2 := Vector3(sim.fwd.x, 0, sim.fwd.z)
		var l2 := Vector3(last.x, 0, last.z)
		if f2.length() > 0.2 and l2.length() > 0.2:
			yaw += rad_to_deg(l2.signed_angle_to(f2, Vector3.UP))
		last = sim.fwd
		var t := float(k - t0) * DT
		match phase:
			"brake":
				if stands():
					kept += 1
					if kept >= KEPT:
						res.stood = true
						spot = sim.pos
						phase = "turn 1"
						t0 = k
						yaw = 0.0
						kept = 0
				elif t > BRAKE_MOST:
					res.end = "did not come to stand (%.2f m/s)" % sim.vel.length()
					break
			"turn 1", "turn 2":
				var which := 0 if phase == "turn 1" else 1
				res.moved = maxf(res.moved, sim.pos.distance_to(spot))
				if not stands():
					_note(res, was, "stopped standing by itself", k, phase, {})
				res.yaw[which] = snappedf(yaw, 0.1)
				if absf(yaw) >= TURNS or t > TURN_MOST:
					if absf(yaw) < ROUND:
						_note(res, was, "cannot turn on the spot", k, phase, {"yaw": snappedf(yaw, 0.1)})
					elif absf(yaw) < TURNS:
						res.told["cannot turn right round"] = int(res.told.get("cannot turn right round", 0)) + 1
					if phase == "turn 1":
						phase = "turn 2"
					else:
						var out := way_out(sim.pos)
						if out[1] < 0.8:
							res.end = "nowhere to go"
							break
						target = float(out[0])
						phase = "face"
					t0 = k
					yaw = 0.0
			"face":
				res.moved = maxf(res.moved, sim.pos.distance_to(spot))
				if absf(rad_to_deg(wrapf(target - heading(sim.fwd), -PI, PI))) < FACE or t > FACE_MOST:
					phase = "push"
					t0 = k
					spot = sim.pos
			"push":
				var far: float = Vector2(sim.pos.x - spot.x, sim.pos.z - spot.z).length()
				res.away = maxf(res.away, far)
				if far > AWAY:
					res.away_t = snappedf(t, 0.01)
					res.end = "got away"
					break
				if t > AWAY_MOST:
					_note(res, was, "does not get away", k, phase, {"moved": snappedf(far, 0.01)})
					res.end = "did not get away"
					break
		if each.is_valid():
			each.call(k + 1, phase)
	if res.end == "":
		res.end = "ran out of time in " + phase
	if res.moved > spot_most:
		res.faults.append({"check": "moved while he turned", "tick": res.ticks, "phase": "turn", "by": snappedf(res.moved, 0.001)})
	res.spot = spot
	return res


static func heading(f: Vector3) -> float:
	return atan2(f.z, f.x)


func _bad(c: String) -> bool:
	# (what is only seen, the picture a little off from where he is: told, not judged, as everywhere)
	if c.begins_with("through drawn"):
		return false
	for q: String in BAD:
		if c.begins_with(q):
			return true
	return false


func _note(res: Dictionary, was: Dictionary, check: String, k: int, phase: String, more: Dictionary) -> void:
	if was.has(check):
		was[check] += 1
		return
	was[check] = 1
	var q := {"check": check, "tick": k + 1, "phase": phase, "pos": sim_pos(), "fwd": d.sim.fwd}
	for m: String in ["object", "hit", "at", "at_hit", "n", "by", "why", "moved", "yaw", "part"]:
		if more.has(m):
			q[m] = more[m]
	res.faults.append(q)


func sim_pos() -> Vector3:
	return d.sim.pos
