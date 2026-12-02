extends RefCounted
## Drives a skater at every grind edge (see prove_edges.gd for the program round it).
##
## Flights: the wheels come down on the edge on a ballistic path made to meet it, LOCK held from 0.15 s before,
## hands still until the lock, then only the balance is kept. The path, not the skater, is what is aimed: the
## simulation has to do the locking.

const Driver := preload("res://tests/prove/lib/driver.gd")

const DT := 1.0 / 120.0
const GV := Vector3(0, -9.81, 0)
const ANGLES := [5.0, 15.0, 30.0, 45.0]
const SPEEDS := [4.0, 6.5, 8.4, 9.7]     # (who pushes with the key held, and who pumps: play's step 2; it was 9.0)
const FALLS := [1.6, 2.3, 3.2]          # m/s at the edge, square to it
const POPS := [4.2, 3.4]                # an ollie's flights: as jumps are told, ...
const SHARES := [0.72, 0.85, 0.97]      # ... and how much of its time is over when it is at the edge
const N := 42                           # ticks of flight before the edge: 0.35 s
const EARLY := 18                       # ticks before the edge at which LOCK goes down: 0.15 s
const STEP := 1.5
const OFFS := [0.25, 0.40, 0.60]
const SCAN := [0.0, 0.05, 0.10, 0.15, 0.20, 0.25, 0.30, 0.35, 0.40, 0.50, 0.60, 0.80]
const MAX_DIST := 0.10
const BAR_HIGH := 0.12
const WHEEL := 0.06                       # a wheel's height: where the ground beside has come so near to an edge, that is its end
# main, Nov 27: with the stick not towards the edge a lock may move the board so far to the side in all, beyond its own flight, simulated and drawn; with the stick
# towards it a lean is the player's own doing when it begins with his input, is never faster than LEAN_V more than he came with, and no more than LEAN_POP in
# all from the pop, LEAN_AIR later in the air; what the lock itself moves is no more than ASIDE in both cases
const ASIDE := 0.12
const LEAN_POP := 0.75
const LEAN_AIR := 0.35
const LEAN_V := 1.1
const HALF_DECK := 0.1025
const ASIDE_T := 36                       # ... within so many ticks of it
const MAX_DEG := 50.0
const SIDE_SLACK := 0.02
const SIDE_OFFS := [0.15, 0.25, 0.30, 0.45, 0.60, 0.75, 0.90]
const SIDE_WHEN := {"pop": 0, "late": 24}       # ticks after the wheels have left the ground at which LOCK goes down
const HITS := ["land", "bump", "clip", "wall", "bail", "knock", "brush"]      # (a touch in the air changes the way of it)
const IN_THE_WAY := ["bumped into something", "rode a wall"]
const THROWN := 0.3                       # m/s in one tick
const PUT := 0.01                         # m in one tick, beside what his speed takes him
const OWN_LEAST := 8                      # ticks of a way of his own, to tell a lean by it
const MAX_EXAMPLES := 2
const ENOUGH := 0.9                     # share of flights that must lock for an edge to be called good
const RARE := 0.5

var w
var d: Driver
var r: Dictionary
var flights := 0
var _seed := 1
var _no_finger := false                 # this flight is flown with LOCK up all the way


func setup(world, sim: SkaterSim = null) -> void:
	w = world
	d = Driver.new()
	d.setup(world, sim)
	d.keep_events = true


# ---- one edge -------------------------------------------------------------------------------------

func do_edge(poly: int, steep_too := false) -> Dictionary:
	var P: EdgeSet.Poly = w.edges.polys[poly]
	_seed = hash([poly, "edge"]) & 0xffff
	r = {
		"id": poly, "name": P.name, "zone": P.get_meta("zone", ""), "kind": P.kind, "surf": P.surf, "group": P.group, "length": snappedf(P.length, 0.01), "closed": P.closed,
		"mid": w.edges.at(poly, P.length * 0.5)[0], "points": 0, "floating": 0, "float_at": [], "in_play": w.in_play(w.edges.at(poly, P.length * 0.5)[0], 1.0),
		"tries": {"all": [0, 0, 0]}, "skips": {}, "fails": {}, "ends": {}, "faults": {}, "full": {"n": 0, "good": 0, "why": {}},
		"lock_stats": {"n": 0, "dist_max": 0.0, "over_10": 0, "bars": 0, "bar_high": 0, "bar_high_max": 0.0, "aside_max": 0.0, "aside_drawn_max": 0.0, "off_wood": -1.0, "dist_hist": _zeros(30), "dy_hist": _zeros(40), "deg_hist": _zeros(18), "deg_max": 0.0, "pull_hist": _zeros(40), "pull_max": 0.0, "snap_max": 0.0},
		"unasked": {"n": 0, "locked": 0},
		"neg": {"by": {}, "pulled": 0, "missed_help": 0}, "scan": {}, "side": {"n": 0, "by": {}, "pulled": 0, "must": 0, "missed_help": 0, "skips": {}}, "ground": {"n": 0, "locked": 0, "skips": {}, "fails": {}}, "lip": {"n": 0, "locked": 0, "skips": {}, "fails": {}},
	}
	var ss := _points(P)
	r.points = ss.size()
	var n := 0
	for k in ss.size():
		var s: float = ss[k]
		var f := _frame(poly, s)
		if not w.touches(f.c, 0.03):
			r.floating += 1
			if r.float_at.size() < 3:
				r.float_at.append(f.c)
		for dirn: int in [1, -1]:
			for si in SPEEDS.size():
				n += 1
				_one({"poly": poly, "s": s, "dirn": dirn, "side": f.sides[0][1], "side_name": "along", "angle": 0.0, "speed": SPEEDS[si], "n": n})
			for sd: Array in f.sides:
				for ai in ANGLES.size():
					for si in SPEEDS.size():
						n += 1
						_one({"poly": poly, "s": s, "dirn": dirn, "side": sd[1], "side_name": sd[0], "angle": ANGLES[ai], "speed": SPEEDS[si], "n": n})
				if steep_too:
					for a: float in [60.0, 70.0]:
						n += 1
						_one({"poly": poly, "s": s, "dirn": dirn, "side": sd[1], "side_name": sd[0], "angle": a, "speed": 6.5, "n": n, "steep": true})
		_unasked(poly, s, f, k)
	# --- whole length, both ways
	for dirn: int in [1, -1]:
		_whole(poly, dirn)
	# --- beside it
	for k in ss.size():
		if k % 2 == 0 or ss.size() < 3:
			_beside(poly, ss[k], k)
		if k % 4 == 1 or ss.size() < 3:
			_scan(poly, ss[k], k)
	# --- from the ground
	for k in ss.size():
		if k % 2 == 0 or ss.size() < 4:
			_from_ground(poly, ss[k], k)
		if k % 4 == 1 or ss.size() < 3:
			_to_the_side(poly, ss[k], k)
	if P.kind == "coping":
		for k in ss.size():
			_up_the_ramp(poly, ss[k], k)
	r.rate_by_fall = {}
	for fl: float in FALLS:
		var q: Array = r.tries.get("fall %s" % fl, [0, 0, 0])
		r.rate_by_fall[str(fl)] = snappedf(float(q[1] + q[2]) / maxf(q[0], 1.0), 0.001) if q[0] > 0 else -1.0
	var t: Array = r.tries.all
	r.rate = snappedf(float(t[1]) / maxf(t[0], 1.0), 0.001)
	r.verdict = "untried" if t[0] == 0 else ("never" if t[1] == 0 else ("rarely" if r.rate < RARE else ("sometimes" if r.rate < ENOUGH else "good")))
	return r


static func _zeros(n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(0)
	return a


## Every 1.5 m and near both ends.
func _points(P: EdgeSet.Poly) -> Array:
	var L := P.length
	if P.closed:
		var out := []
		var m := maxi(3, int(round(L / STEP)))
		for i in m:
			out.append(L * (i + 0.5) / m)
		return out
	if L < 0.9:
		return [L * 0.5]
	var m := maxi(1, int(round((L - 0.6) / STEP)))
	var out := []
	for i in m + 1:
		out.append(0.3 + (L - 0.6) * i / m)
	return out


func _frame(poly: int, s: float) -> Dictionary:
	var P: EdgeSet.Poly = w.edges.polys[poly]
	var at: Array = w.edges.at(poly, s)
	var tan: Vector3 = at[1]
	var side := tan.cross(Vector3.UP).normalized()
	var vup := side.cross(tan).normalized()
	var out := P.out_at(s)
	var sides: Array = []
	if out != Vector3.ZERO:
		var o := side * (1.0 if side.dot(out) > 0.0 else -1.0)
		sides = [["open", o], ["behind", -o]]
	else:
		sides = [["right", side], ["left", -side]]
	return {"c": at[0], "tan": tan, "side": side, "vup": vup, "sides": sides}


func _add(x: Dictionary, k: String, n := 1) -> void:
	x[k] = int(x.get(k, 0)) + n


func _fault(k: String, extra: Dictionary) -> void:
	if not r.faults.has(k):
		r.faults[k] = {"n": 0, "examples": []}
	r.faults[k].n += 1
	if r.faults[k].examples.size() < MAX_EXAMPLES:
		var fa := extra.duplicate()
		fa.check = k
		if not fa.has("tick"):
			fa.tick = d.ticks
		fa.state = fa.get("state", "")
		r.faults[k].examples.append({"fault": fa, "run": d.repro({"run": "edge", "toward": "%s/%s" % [r.zone, r.name], "poly": r.id})})


# ---- one flight -----------------------------------------------------------------------------------

## Start of a flight whose wheels are at `target` after `n` + `sub` ticks, moving v there. `legs` (t, T, A): of an ollie that left
## t seconds before the start: what is started with is the body's velocity then.
func _start(target: Vector3, v: Vector3, n: int, sub: float, legs := Vector3.ZERO) -> Array:
	var vb := v
	if legs.z > 0.0:
		vb.y -= SkaterSim.legs_vel(legs.x + (n + sub) * DT, legs.y, legs.z)
	var v0 := vb - GV * (n * DT)
	var s := target - v * (sub * DT) - v0 * (n * DT) - GV * (DT * DT * n * (n + 1) * 0.5)
	s.y -= Driver.legs_by(n, legs)
	return [s, v0]


## Where the board is after k ticks.
func _ballistic(s: Vector3, v0: Vector3, k: int, legs := Vector3.ZERO) -> Vector3:
	var q := s + v0 * (k * DT) + GV * (DT * DT * k * (k + 1) * 0.5)
	q.y += Driver.legs_by(k, legs)
	return q


## An ollie of `v` (as jumps are told) on its way down that is at the edge when `share` of its time is over: {pop, legs (t, T, A) at
## the start of the flight, fall: what the board comes down with there}.
func ollie(v: float, share: float, sub: float) -> Dictionary:
	var j := SkaterSim.jump_of(v)
	var t := share * j.y
	return {"pop": v, "legs": Vector3(t - (N + sub) * DT, j.y, j.z), "fall": -(j.x - 9.81 * t + SkaterSim.legs_vel(t, j.y, j.z))}


## "" when nothing is in the way of this flight until the edge, else what is.
func _way(s: Vector3, v0: Vector3, n: int, f: Vector3, legs := Vector3.ZERO) -> String:
	if not w.room(s):
		return "no room to start"
	if w.inside(s + Vector3.UP * 0.5):
		return "starts inside something"
	var p := s
	var k := 0
	while k < n:
		var m := mini(6, n - k)
		var q := _ballistic(s, v0, k + m, legs)
		for pr: Array in [[0.17, 0.12], [0.36, 0.10], [0.55, 0.12], [0.80, 0.22], [1.25, 0.18]]:
			var c: Vector3 = p + Vector3.UP * float(pr[0])
			var fr: float = w.sweep(c, q - p, pr[1])
			if fr < 1.0:
				return "flight hits " + _what(c + (q - p) * fr, (q - p), pr[1])
		# wheels, until just before the edge
		var last := mini(k + m, n - 3)
		if last > k:
			var q2 := _ballistic(s, v0, last, legs)
			for o: Vector3 in [Vector3.ZERO, f * 0.19, -f * 0.19]:
				var h: Dictionary = w.ray(p + o + Vector3.UP * 0.03, q2 + o)
				if not h.is_empty():
					return "flight hits " + w.who(h)
		p = q
		k += m
	return ""


func _what(c: Vector3, m: Vector3, rad: float) -> String:
	var h: Dictionary = w.rest(c + m.normalized() * 0.02, rad + 0.01)
	if h.is_empty():
		h = w.ray(c, c + m.normalized() * (rad + 0.3))
	return w.who(h)


func _one(o: Dictionary) -> void:
	var n: int = o.n
	# drawn, not counted off: nothing is in step with anything else, and the same edge gives the same draw
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(o.poly), n, "flight"])
	o.fps = 30 if rng.randi() & 1 else 120
	o.fall = FALLS[rng.randi() % 3]
	o.phase = rng.randi() & 3
	o.sub = rng.randf()
	o.early = EARLY
	o.off = 0.0
	o.sideways = n % 6 == 5 and float(o.angle) <= 15.0
	o.hold = 180 if n % 4 == 0 else 30
	if n % 3 == 1 and not o.get("steep", false):
		# an ollie on its way down, with legs that put the board down: it falls as fast as that does
		o.merge(ollie(POPS[rng.randi() % POPS.size()], SHARES[rng.randi() % SHARES.size()], o.sub), true)
	var res := _fly(o)
	if res.skip != "":
		_add(r.skips, res.skip)
		return
	if o.get("steep", false):
		return
	var got := 1 if res.locked else 0
	var oth := 1 if res.other else 0
	for tag: String in ["all", "fps %d" % o.fps, "angle %d" % int(o.angle), "speed %s" % o.speed, "ollie" if o.has("legs") else "fall %s" % o.fall, String(o.side_name)] + (["sideways"] if o.sideways else []):
		if not r.tries.has(tag):
			r.tries[tag] = [0, 0, 0]
		r.tries[tag][0] += 1
		r.tries[tag][1] += got
		r.tries[tag][2] += oth
	if not res.locked and not res.other:
		if not r.fails.has(res.why):
			r.fails[res.why] = {"n": 0, "examples": []}
		r.fails[res.why].n += 1
		if r.fails[res.why].examples.size() < MAX_EXAMPLES:
			r.fails[res.why].examples.append({"fault": {"check": "not locked: " + res.why, "tick": res.tick, "state": "", "pos": d.sim.pos}, "run": d.repro({"run": "edge", "toward": "%s/%s" % [r.zone, r.name], "poly": r.id, "angle": o.angle, "speed": o.speed, "fall": o.fall, "side": o.side_name, "fps": o.fps, "s": o.s})})


## The same flights with no finger on LOCK: one from each side.
func _unasked(poly: int, s: float, f: Dictionary, k: int) -> void:
	for i in f.sides.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([poly, k, i, "unasked"])
		var o := {"poly": poly, "s": s, "dirn": 1 if rng.randi() & 1 else -1, "side": f.sides[i][1], "side_name": f.sides[i][0], "angle": ANGLES[rng.randi() % 3], "speed": SPEEDS[rng.randi() % SPEEDS.size()], "n": rng.randi() & 0xffff, "fps": 120, "fall": FALLS[rng.randi() % 3], "phase": 0, "sub": rng.randf(), "early": EARLY, "off": 0.0, "sideways": false, "hold": 2, "nolock": true}
		var res := _fly(o)
		if res.skip != "":
			continue
		r.unasked.n += 1
		if res.unasked:
			r.unasked.locked += 1
			_fault("locked without LOCK", {"angle": o.angle, "speed": o.speed, "fall": o.fall, "side": o.side_name})


## Flies one path and rides what it locks on. Returns {skip, locked, other, why, tick}. (o.nolock: LOCK stays up; {unasked: it
## locked all the same})
func _fly(o: Dictionary) -> Dictionary:
	var nolock: bool = o.get("nolock", false)
	_no_finger = nolock
	var f := _frame(o.poly, o.s)
	var a := deg_to_rad(o.angle)
	var v: Vector3 = f.tan * (o.dirn * o.speed * cos(a)) - o.side * (o.speed * sin(a)) - f.vup * o.fall
	var target: Vector3 = f.c - f.vup * SkaterSim.HANGER + o.side * o.off
	var legs: Vector3 = o.get("legs", Vector3.ZERO)
	var st := _start(target, v, N, o.sub, legs)
	var s: Vector3 = st[0]
	var v0: Vector3 = st[1]
	var face := Vector3(v.x, 0, v.z).normalized()
	if o.sideways:
		face = face.rotated(Vector3.UP, PI * 0.5 * (1.0 if int(o.n) % 12 < 6 else -1.0))
	var way := _way(s, v0, N, face, legs)
	if way != "":
		return {"skip": way, "locked": false, "other": false, "why": "", "tick": 0}
	_seed += 1
	flights += 1
	var per := int(120.0 / o.fps)
	# (with the stick in hand his own flight is what the same hands make of it where there is no edge)
	var own := PackedVector3Array()
	if o.get("stick", false):
		own = _without_edges(func() -> void: d.start_air(s, v0, face, _seed & 0xffff, legs, float(o.get("pop", SkaterSim.POP_V_MIN))), N + 40, func(k: int) -> void:
			if (k + int(o.phase)) % per == 0:
				_hands(k, per, o, -1))
		if own.size() < OWN_LEAST:
			return {"skip": "no way of his own to tell a lean by", "locked": false, "other": false, "why": "", "tick": 0}
	d.start_air(s, v0, face, _seed & 0xffff, legs, float(o.get("pop", SkaterSim.POP_V_MIN)))
	var sim := d.sim
	var res := {"skip": "", "locked": false, "other": false, "why": "flew past", "tick": 0, "touched": false, "lifts": [], "fair": true, "unasked": false, "own": own}
	var locked_at := -1
	var last := 0
	var gs: Vector3 = (f.tan as Vector3).cross(Vector3.UP).normalized()
	var dev := 0.0
	var dev_s := 0.0
	res.lean_v = 0.0
	res.begun = -1
	for k in N + 40 + int(o.hold):
		if (k + int(o.phase)) % per == 0 and not nolock:
			_hands(k, per, o, locked_at)
		# (in a grind sim.pos is the line of the edge; the board's middle is where its grind lies on it)
		var p0 := sim.board_mid()
		var drawn0 := sim.drawn_mid()
		var c0: Vector3 = w.edges.at(sim.grind_poly, sim.grind_s)[0] if locked_at >= 0 else Vector3.ZERO
		if locked_at < 0 and not res.touched:
			# how far he is beside his own flight, and how fast that grows
			# (where his own way has come to something there is no telling how fast)
			var now: float = p0.dot(gs) - (_ballistic(s, v0, k, legs).dot(gs) if own.is_empty() else _own_at(own, k, gs))
			# (faster than he came, and faster than the stick alone makes of it: what it would have steered him by the edge takes away while he leans to it)
			var straight: float = (p0 - _ballistic(s, v0, k, legs)).dot(gs)
			if k > 0 and (own.is_empty() or k < own.size()):
				res.lean_v = maxf(res.lean_v, minf(absf(now - dev), absf(straight - dev_s)) / DT)
			dev_s = straight
			if absf(now) > 0.004 and int(res.begun) < 0:
				res.begun = k
			dev = now
		var v_before := sim.vel
		res.fwd = sim.fwd
		var to_give := sim.aim_vy
		var pop_before := sim.pop_v
		var legs_before := sim.legs_t
		d.tick()
		var fresh := d.events.slice(last)
		last = d.events.size()
		if locked_at < 0 and not d.inp.lock and sim.state == SkaterSim.S.AIR:
			# (thrown about in one tick with LOCK up: he has touched something, whether it is told or not)
			var thrown := sim.vel - v_before
			# (or his place has been put right, with his speed as it was: something is nearer to him than his body has room)
			var put := sim.pos - p0 - sim.vel * DT
			res.touched = res.touched or Vector2(thrown.x, thrown.z).length() > THROWN or Vector2(put.x, put.z).length() > PUT
		if locked_at < 0:
			# the jump is the size the edge needs: how much of that has been given in this tick
			for q: Array in fresh:
				if q[1].e == "aim":
					to_give = float(q[1].get("fit", 0.0))
			if to_give != sim.aim_vy:
				res.lifts.append([k, to_give - sim.aim_vy])
			for q: Array in fresh:
				var e: Dictionary = q[1]
				match e.e:
					"lock":
						if nolock:
							res.unasked = true
							break
						locked_at = k
						_locked(o, f, e, s, v0, p0, v_before, k, res)
						break
					"aim":
						# (only while he leaves the ground, no more than a full jump and no less than the smallest; told by the jump
						# it makes of what it was: sim.pop_v, and the body's share of that is what is added)
						var fit := float(e.get("fit", 0.0))
						if fit != 0.0 and (sim.air_t > SkaterSim.PUSH_OFF_T + 1.01 * DT or not _fits(fit, pop_before, sim.pop_v, legs_before)):
							res.fair = false
					"land", "bump", "clip", "wall", "bail":
						res.touched = true
						if res.tick == 0:
							res.tick = d.ticks
							res.why = _why(e)
			if locked_at >= 0 and sim.state == SkaterSim.S.GRIND:
				_aside(res, p0, drawn0, Vector3.INF)
			# (a jump that is made higher for an edge comes down to it later)
			var on_its_way: bool = sim.aim_poly >= 0 and sim.aim_in > 0.0
			if locked_at < 0 and (k > N + 12 and not on_its_way or res.unasked or sim.state == SkaterSim.S.BAIL or (sim.state == SkaterSim.S.RIDE and k > N)):
				break
		else:
			if sim.state == SkaterSim.S.GRIND and k - locked_at <= ASIDE_T:
				_aside(res, p0, drawn0, c0)
			if sim.state != SkaterSim.S.GRIND:
				_aside_judged(o, res)
				_ended(o, fresh)
				break
			if k - locked_at >= int(o.hold):
				_aside_judged(o, res)
				_add(r.ends, "held")
				break
	_take_faults(locked_at >= 0)
	return res


## How far this tick has moved him to the side (across the edge), beyond what his own way to it was: as he is, and as he is drawn. (c0: where on the edge he
## was before the tick, so that going round a bend is no moving aside; INF: he came through the air)
func _aside(res: Dictionary, p0: Vector3, drawn0: Vector3, c0: Vector3) -> void:
	if not res.has("lat"):
		return
	var sim := d.sim
	var e: Array = w.edges.at(sim.grind_poly, sim.grind_s)
	var side := ((e[1] as Vector3) * float(sim.grind_dir)).cross(Vector3.UP)
	if side.length() < 0.1:
		return
	side = side.normalized()
	var own: float = absf(float(res.own_v))
	var i := 0
	for q: Array in [[p0, sim.board_mid()], [drawn0, sim.drawn_mid()]]:
		# (from where he was beside the edge to where he is beside it now)
		var was: float = (q[0] - (e[0] if not c0.is_finite() else c0)).dot(side)
		var now: float = (q[1] - (e[0] as Vector3)).dot(side)
		# nearer to the edge, as fast as he came, is his own way; all else is not
		var by := absf(now - was)
		if absf(now) < absf(was):
			by = maxf(by - own, 0.0)
		if not c0.is_finite():
			# (in the tick of the lock: beyond where his own flight had him at the end of it)
			by = minf(by, absf(now - was - (res.v_before as Vector3).dot(side) * DT))
		res.lat[i] += by
		i += 1


func _aside_judged(o: Dictionary, res: Dictionary) -> void:
	if not res.has("lat"):
		return
	var lean: float = res.aside
	var l0: float = res.lat[0]
	var l1: float = res.lat[1]
	if not o.get("stick", false):
		r.lock_stats.aside_max = maxf(r.lock_stats.aside_max, lean + l0)
		r.lock_stats.aside_drawn_max = maxf(r.lock_stats.aside_drawn_max, lean + l1)
		if lean + l0 > ASIDE + 0.005:
			_fault("moved aside over 0.12 m", {"by": snappedf(lean + l0, 0.001), "in the flight": snappedf(lean, 0.001), "off": o.off})
		elif lean + l1 > ASIDE + 0.005:
			_fault("drawn aside over 0.12 m", {"by": snappedf(lean + l1, 0.001), "in the flight": snappedf(lean, 0.001), "off": o.off})
		return
	if l0 > ASIDE + 0.005:
		_fault("moved aside at the lock over 0.12 m", {"by": snappedf(l0, 0.001), "in the flight": snappedf(lean, 0.001), "off": o.off})
	elif l1 > ASIDE + 0.005:
		_fault("drawn aside at the lock over 0.12 m", {"by": snappedf(l1, 0.001), "in the flight": snappedf(lean, 0.001), "off": o.off})
	if res.touched:
		return
	if lean > (LEAN_POP if _jumps(o) else LEAN_AIR) + 0.01:
		_fault("leaned further than a lean goes", {"by": snappedf(lean, 0.001), "from": "the pop" if _jumps(o) else "the air", "off": o.off})
	if float(res.lean_v) > LEAN_V + 0.05:
		_fault("leaned faster than 1.1 m/s", {"v": snappedf(res.lean_v, 0.01), "off": o.off})
	if int(res.begun) >= 0 and int(res.begun) < int(o.get("in_at", 0)):
		_fault("leaned before he asked", {"ticks": int(o.in_at) - int(res.begun), "off": o.off})


## Is `fit` what makes a jump of `was` one of `now`, with neither more than a full one nor less than the smallest?
static func _fits(fit: float, was: float, now: float, legs_t := -1.0) -> bool:
	if now > maxf(SkaterSim.POP_V_MAX, was) + 0.01 or now < minf(SkaterSim.FIT_MIN, was) - 0.01:
		return false
	var want := SkaterSim.jump_of(now).x - SkaterSim.jump_of(was).x
	if legs_t >= 0.0:
		# (with legs on their way up, what those do changes too)
		var a := SkaterSim.jump_of(now)
		var b := SkaterSim.jump_of(was)
		for k: float in [legs_t, legs_t + DT]:
			if absf(fit - want - SkaterSim.legs_vel(k, a.y, a.z) + SkaterSim.legs_vel(k, b.y, b.z)) < 0.03:
				return true
		return false
	return absf(fit - want) < 0.03


func _why(e: Dictionary) -> String:
	match e.e:
		"land":
			var h: Dictionary = w.ray(d.sim.pos + d.sim.up * 0.1, d.sim.pos - d.sim.up * 0.2)
			if h.is_empty():
				for q: Vector3 in [d.sim.fwd * 0.19, -d.sim.fwd * 0.19]:
					h = w.ray(d.sim.pos + q + d.sim.up * 0.1, d.sim.pos + q - d.sim.up * 0.2)
					if not h.is_empty():
						break
			return "landed on " + w.who(h)
		"bail":
			return "fell: " + String(e.why)
		"bump":
			return "bumped into something"
		"clip":
			return "clipped something"
		"wall":
			return "rode a wall"
	return String(e.e)


var _none := EdgeSet.new()

## How far along `to` his own way is at tick k; where it has come to something it is reckoned to go on as it went.
static func _own_at(own: PackedVector3Array, k: int, to: Vector3) -> float:
	var n := own.size()
	if k < n:
		return own[k].dot(to)
	var step := (own[n - 1] - own[n - 2]).dot(to) if n > 1 else 0.0
	return own[n - 1].dot(to) + step * (k - n + 1)


## The way somebody goes with these hands where there is no edge to lock on or to lean to: where he is before every tick, until he comes to something (down, or
## against something).
func _without_edges(begin: Callable, n: int, hands: Callable) -> PackedVector3Array:
	var sim := d.sim
	var kept: EdgeSet = sim.edges
	begin.call()
	sim.edges = _none
	var out := PackedVector3Array()
	var air := false
	var last := d.events.size()
	for k in n:
		hands.call(k)
		out.append(sim.pos)
		# (LOCK is for edges and walls: without it, so that no wall beside him takes him along)
		var lock := d.inp.lock
		d.inp.lock = false
		d.tick()
		d.inp.lock = lock
		air = air or sim.state == SkaterSim.S.AIR
		if air and (sim.state != SkaterSim.S.AIR or d.events.slice(last).any(func(q: Array) -> bool: return q[1].e in HITS)):
			break
		last = d.events.size()
	sim.edges = kept
	d.found.clear()
	d.inp.clear()
	# (what throws him about in one tick and tells nobody is something he has come to as well)
	for k in range(2, out.size()):
		var b := (out[k] - 2.0 * out[k - 1] + out[k - 2]) / DT
		if Vector2(b.x, b.z).length() > THROWN + 0.2:
			out.resize(k - 1)
			break
	return out


## What the hands do at a frame boundary: LOCK in time, then nothing but balance.
func _hands(k: int, per: int, o: Dictionary, locked_at: int) -> void:
	var i := d.inp
	if locked_at < 0:
		if k + per > N - int(o.early) and not i.lock:
			i.lock = true
			o.in_at = k
			if o.get("stick", false):
				# (towards the edge: the path passes it on the side o.side)
				var v: Vector3 = d.sim.vel
				i.x = signf((-(o.side as Vector3)).dot(Vector3(v.x, 0, v.z).cross(Vector3.UP)))
		return
	if int(o.get("n", 0)) % 2 == 0:
		i.lock = false                  # a grind does not need LOCK to stay on
	i.x = -clampf(2.8 * d.sim.bal + 1.1 * d.sim.bal_v, -1.0, 1.0)


func _locked(o: Dictionary, f: Dictionary, e: Dictionary, s: Vector3, v0: Vector3, p0: Vector3, v_before: Vector3, k: int, res: Dictionary) -> void:
	var sim := d.sim
	var P: EdgeSet.Poly = w.edges.polys[o.poly]
	var gp: Vector3 = w.edges.at(e.poly, sim.grind_s)[0]
	var gt: Vector3 = w.edges.at(e.poly, sim.grind_s)[1]
	if int(e.poly) == int(o.poly):
		res.locked = true
	else:
		# another edge that lies where this one does is as good
		var near := 9.0
		for i in P.pts.size() - 1:
			near = minf(near, gp.distance_to(Geometry3D.get_closest_point_to_segment(gp, P.pts[i], P.pts[i + 1])))
		if near < 0.12:
			res.other = true
		res.why = "locked on another edge" if near < 0.12 else "locked on %s/%s %.2f m away" % [w.edges.polys[e.poly].get_meta("zone", ""), w.edges.polys[e.poly].name, near]
	res.tick = d.ticks
	var L: Dictionary = r.lock_stats
	L.n += 1
	var dist := float(e.dist)
	var dy := float(e.dy)
	L.dist_max = maxf(L.dist_max, dist)
	L.dist_hist[mini(int(dist * 100.0), 29)] += 1
	L.dy_hist[clampi(int(floor(dy * 100.0)) + 20, 0, 39)] += 1
	var side: Vector3 = f.side
	var gside := gt.cross(Vector3.UP).normalized()
	var gup := gside.cross(gt).normalized()
	# at a corner the piece on either side will do
	var deg := 90.0
	var gP: EdgeSet.Poly = w.edges.polys[e.poly]
	for off: float in [0.0, -0.03, 0.03]:
		var t2: Vector3 = w.edges.at(e.poly, fposmod(sim.grind_s + off, gP.length) if gP.closed else clampf(sim.grind_s + off, 0.0, gP.length))[1]
		var u2 := t2.cross(Vector3.UP).normalized().cross(t2).normalized()
		var vh := v_before - u2 * v_before.dot(u2)
		deg = minf(deg, rad_to_deg(acos(clampf(absf(vh.dot(t2)) / maxf(vh.length(), 0.01), 0.0, 1.0))))
	L.deg_hist[mini(int(deg / 5.0), 17)] += 1
	L.deg_max = maxf(L.deg_max, deg)
	# how far the help moved the flight, sideways and up, against the pure ballistic path
	var legs: Vector3 = o.get("legs", Vector3.ZERO)
	var own_way: PackedVector3Array = res.get("own", PackedVector3Array())
	var pb: Vector3 = own_way[k] if k < own_way.size() else _ballistic(s, v0, k, legs)
	var moved := p0 - pb
	var pull := absf(moved.dot(side)) if own_way.is_empty() else absf(p0.dot(side) - _own_at(own_way, k, side))
	L.pull_hist[mini(int(pull * 50.0), 39)] += 1
	L.pull_max = maxf(L.pull_max, pull)
	var reach := absf((_ballistic(s, v0, k + 1, legs).dot(gside) if own_way.is_empty() else _own_at(own_way, k + 1, gside)) - gp.dot(gside))
	res.reach = reach
	res.lock_k = k
	# what the board touches, as it lies: half a deck (or half a deck and a bar's half more) across, and along it as far as the simulation says, when it lies at
	# an angle to the edge (Nov 27: the nose over an edge is over it; it comes round by up to 2.8 degrees in the tick): the angle the board is turned to, not the
	# one he flies at. Along the edge it is what it was: the 10 cm of the task
	var head: Vector3 = (res.fwd as Vector3) - gup * (res.fwd as Vector3).dot(gup)
	var turned := deg
	if head.length() > 0.1:
		turned = rad_to_deg(acos(clampf(absf(head.normalized().dot(gt)), 0.0, 1.0)))
	var across := SkaterSim.BAR_SIDE if gP.bar() else SkaterSim.DECK_SIDE
	var wood := across * cos(deg_to_rad(turned)) + SkaterSim.WOOD * sin(deg_to_rad(turned))
	var most_d := MAX_DIST if turned < 1.0 else maxf(MAX_DIST, wood + 0.02)
	L.off_wood = maxf(L.off_wood, dist - most_d)
	# (how far the board's middle is from the edge is told, in the histogram: a board at an angle takes it with its nose. What is judged is how far it is
	# moved to the side, from _aside on, and whether its wood was there at all)
	L.over_10 += int(dist > MAX_DIST + 0.001)
	# (a bar is taken from up to 0.12 m with a truck on it first (main, Nov 27): how often is told)
	L.bars += int(gP.bar())
	if gP.bar() and dy > MAX_DIST and dy <= BAR_HIGH + 0.001:
		L.bar_high += 1
		L.bar_high_max = maxf(L.bar_high_max, dy)
	if absf(dy) > (BAR_HIGH if gP.bar() and dy > 0.0 else MAX_DIST) + 0.001:
		_fault("lock height over 0.1%d m" % (2 if gP.bar() and dy > 0.0 else 0), {"dist": snappedf(dist, 0.001), "dy": snappedf(dy, 0.001), "off": o.off, "deg": snappedf(deg, 0.1), "kind": gP.kind})
	if dist > most_d + 0.001:
		_fault("locked from further than its wood reaches", {"dist": snappedf(dist, 0.001), "wood": snappedf(wood, 0.001), "off": o.off, "deg": snappedf(deg, 0.1), "turned": snappedf(turned, 0.1)})
	# beside the 10 cm of the task: what the simulation says of itself
	if dist > (across if turned < 1.0 else maxf(across, wood + 0.02)) + 0.001:
		_fault("lock distance over what the game says", {"dist": snappedf(dist, 0.001), "dy": snappedf(dy, 0.001), "off": o.off, "deg": snappedf(deg, 0.1)})
	if deg > MAX_DEG + 0.6:
		_fault("lock angle over 50", {"deg": snappedf(deg, 0.1)})
	var most := _most_off(_jumps(o))
	res.aside = pull if not res.touched else 0.0
	res.own_v = v_before.dot(gside) * DT
	res.v_before = v_before
	res.gside = gside
	res.lat = [0.0, 0.0]
	if o.get("stick", false) and pull > most + SIDE_SLACK and not res.touched:
		_fault("pulled sideways in flight", {"by": snappedf(pull, 0.001), "allowed": most})
	var rose := 0.0
	for q: Array in res.lifts:
		rose += float(q[1]) * (k - int(q[0])) * DT
	if (absf(moved.y - rose) > 0.03 or not res.fair) and not res.touched and d.pauses == 0:
		_fault("pulled up or down in flight", {"by": snappedf(moved.y, 0.001), "the jump was made to fit by": snappedf(rose, 0.001), "fair": res.fair})
	if not res.touched and reach > (most if o.get("stick", false) else ASIDE) + maxf(HALF_DECK, wood) + SIDE_SLACK:
		_fault("pulled in from a distance", {"by": snappedf(reach, 0.001), "off": o.off})


func _ended(o: Dictionary, fresh: Array) -> void:
	var sim := d.sim
	var why := ""
	for q: Array in fresh:
		if q[1].e == "grind_end":
			why = q[1].why
	var P: EdgeSet.Poly = w.edges.polys[sim.last_poly if sim.last_poly >= 0 else o.poly]
	match why:
		"end":
			var at_end: bool = not P.closed and (sim.grind_s < 0.03 or sim.grind_s > P.length - 0.03)
			if at_end:
				_add(r.ends, "end")
				return
			# (it runs into a slope: the front truck comes to it half a board before the edge's end, and the wheels go up it)
			var left := (P.length - sim.grind_s) if sim.grind_dir > 0 else sim.grind_s
			if not P.closed and sim.state == SkaterSim.S.RIDE and left < SkaterSim.AXLE + 0.05 + sim.vel.length() * DT:
				_add(r.ends, "end: on to what it runs into")
				return
			# (main, Nov 27: by himself he leaves it at its end, and that is where the ground beside has come up to within a wheel's height of it; before
			# that he has been dropped)
			if sim.state != SkaterSim.S.BAIL and _beside_up(sim.last_poly if sim.last_poly >= 0 else int(o.poly), sim.grind_s):
				_add(r.ends, "end: the ground beside has come up")
				r.up_off = maxf(float(r.get("up_off", 0.0)), left)
				return
			var deg := _corner(P, sim.grind_s, sim.grind_dir)
			if deg > 37.0:
				_add(r.ends, "corner of %d degrees" % (int(round(deg / 5.0)) * 5))
			else:
				_add(r.ends, "dropped")
				_fault("dropped in the middle", {"s": snappedf(sim.grind_s, 0.01), "length": snappedf(P.length, 0.01), "t": snappedf(sim.grind_t, 0.01)})
		"slow":
			_add(r.ends, "slow")
			if sim.grind_v > 0.5:
				_fault("dropped in the middle", {"why": "slow", "v": snappedf(sim.grind_v, 0.01)})
		"blocked":
			_blocked(o, "blocked by ")
		"bail":
			if sim.bail_why.begins_with("Ran into "):
				_blocked(o, "blocked by ")
			else:
				_add(r.ends, "fell: " + sim.bail_why)
				_fault("lost the balance with hands that keep it", {"t": snappedf(sim.grind_t, 0.01), "why": sim.bail_why})
		_:
			_add(r.ends, "ended: " + why)
			_fault("dropped in the middle", {"why": why})


## Has the ground beside an edge come up to within a wheel's height of it there? (beside: on the side a ledge is open to; on both sides of a rail)
func _beside_up(poly: int, at: float) -> bool:
	var P: EdgeSet.Poly = w.edges.polys[poly]
	var e: Array = w.edges.at(poly, at)
	var out := P.out_at(at)
	out.y = 0.0
	var sides: Array = [out.normalized()]
	if out.length() < 0.5:
		var r_ := (e[1] as Vector3).cross(Vector3.UP).normalized()
		sides = [r_, -r_]
	for side: Vector3 in sides:
		for x: float in [0.08, 0.15, 0.22]:
			var p: Vector3 = (e[0] as Vector3) + side * x
			var h: Dictionary = w.ray(p + Vector3.UP * 0.15, p - Vector3.UP * 0.5)
			if h.is_empty() or h.normal.y < 0.5 or p.y - h.position.y > WHEEL:
				return false
	return true


func _blocked(o: Dictionary, k: String) -> void:
	var sim := d.sim
	var m: Vector3 = sim.fwd * 0.5 if sim.state != SkaterSim.S.BAIL else -d.sim.bail_vel.normalized() * -0.5
	var who := "?"
	var best := 1.0
	# the same parts of the skater that stop a grind, and a little ahead of them
	var fwd := m.normalized()
	for b: Array in [[0.115, 0.065, 0.24], [0.22, 0.10, 0.0], [0.38, 0.14, 0.0], [0.60, 0.16, 0.0], [0.85, 0.17, 0.0], [1.3, 0.17, 0.0]]:
		var c: Vector3 = sim.pos + sim.up * float(b[0]) + fwd * float(b[2]) - fwd * 0.06
		var fr: float = w.sweep(c, m, b[1])
		if fr < best:
			var name := _what(c + m * fr, m, b[1])
			if name != "?":
				best = fr
				who = name
	var P: EdgeSet.Poly = w.edges.polys[sim.last_poly if sim.last_poly >= 0 else o.poly]
	var s: float = sim.grind_s
	var near := minf(s, P.length - s)
	_add(r.ends, k + who)
	_fault("blocked in the middle" if near > 0.6 else "blocked near the end", {"object": who, "s": snappedf(s, 0.01), "length": snappedf(P.length, 0.01)})


## Angle between the pieces of the polyline just ahead of s.
func _corner(P: EdgeSet.Poly, s: float, dirn: int) -> float:
	var best := 0.0
	for i in range(1, P.pts.size() - 1):
		if absf(P.cum[i] - s) < 0.12:
			best = maxf(best, rad_to_deg((P.pts[i] - P.pts[i - 1]).angle_to(P.pts[i + 1] - P.pts[i])))
	return best


## What the watcher saw during the run: passing through things and jumps.
func _take_faults(locked: bool) -> void:
	var seen := {}
	for q: Dictionary in d.found:
		if String(q.check).begins_with("graze") or q.check == "hard landing" or q.check == "snap":
			continue
		if q.check == "lock unasked" and _no_finger:
			continue                    # (told as a fault of its own)
		var in_grind := String(q.state).begins_with("GRIND>GRIND")
		if not in_grind and String(q.check) in ["stopped", "jump", "stall stop"]:
			continue
		var k := "%s|%s|%s" % [q.check, q.get("object", "%s/%s" % [r.zone, r.name]), q.state]
		if seen.has(k):
			continue
		seen[k] = true
		_fault(k, q.duplicate())


# ---- the whole length -----------------------------------------------------------------------------

func _whole(poly: int, dirn: int) -> void:
	var P: EdgeSet.Poly = w.edges.polys[poly]
	if P.length < 1.0:
		return
	# as near its start as a flight gets to it
	var res := {}
	var o := {}
	for k in 6:
		var s := clampf(0.35 + 0.5 * k, 0.0, P.length * 0.5)
		if dirn < 0:
			s = P.length - s
		var f := _frame(poly, s)
		for sd: Array in f.sides:
			o = {"poly": poly, "s": s, "dirn": dirn, "side": sd[1], "side_name": sd[0], "angle": 10.0, "speed": 6.5, "n": 2 * k, "fps": 120, "fall": 3.2, "phase": 0, "sub": 0.3, "early": EARLY, "off": 0.0, "sideways": false, "hold": int(P.length / 4.0 * 120.0) + 360}
			var before: Dictionary = r.ends.duplicate()
			res = _fly(o)
			if res.skip == "" and res.locked:
				r.full.n += 1
				for e in r.ends:
					if int(r.ends[e]) > int(before.get(e, 0)):
						_add(r.full.why, e)
						if e == "end" or e.begins_with("end: ") or e == "slow" or e == "held":
							r.full.good += 1
				return


# ---- beside it ------------------------------------------------------------------------------------

## Is it the jump itself he leans with, or is it later in the air?
func _jumps(o: Dictionary) -> bool:
	return (N - int(o.early)) * DT < SkaterSim.PUSH_OFF_T


static func _most_off(jump: bool) -> float:
	return LEAN_POP if jump else LEAN_AIR


## May somebody who would pass an edge so far to its side lock on it? (its wood reaches over it, and what he may be moved)
static func _may(off: float, t: float, jump := false, stick := false, deg := 0.0) -> bool:
	var wood := HALF_DECK * cos(deg_to_rad(deg)) + SkaterSim.WOOD * sin(deg_to_rad(deg))
	return off <= wood + (minf(_most_off(jump), LEAN_V * maxf(t, 0.0)) + 0.02 if stick else ASIDE + 0.005)


## ... and who leans to it has to get there when it takes no more than most of that: `t` from the press to the edge.
static func _must(off: float, t: float, jump := false) -> bool:
	return off <= HALF_DECK + 0.8 * minf(_most_off(jump), 1.0 * maxf(t - 0.10, 0.0))


func _beside(poly: int, s: float, k: int) -> void:
	var f := _frame(poly, s)
	for q_: Array in [[EARLY, false], [N, false], [EARLY, true], [N, true]]:
		var early: int = q_[0]
		for oi in OFFS.size():
			for sd: Array in f.sides:
				var off: float = OFFS[oi]
				# short of it: the path stays on the side it comes from; the other sign is past it
				var fps := 30 if (k + oi) % 2 == 0 else 120
				var o := {"poly": poly, "s": s, "dirn": 1 if (k + oi) % 4 < 2 else -1, "side": sd[1], "side_name": sd[0], "angle": ANGLES[(k + oi) % 3], "speed": SPEEDS[(k + oi) % SPEEDS.size()], "n": k * 31 + oi * 7 + early, "fps": fps, "fall": FALLS[(k + oi) % 3], "phase": k % 4, "sub": fmod(k * 0.41 + oi * 0.27, 1.0), "early": early, "off": off, "sideways": false, "hold": 40, "stick": q_[1]}
				var res := _fly(o)
				var key := "%s%s %.2f" % ["late" if early == EARLY else "held", " stick" if q_[1] else "", off]
				if not r.neg.by.has(key):
					r.neg.by[key] = [0, 0, 0]
				if res.skip != "":
					continue
				r.neg.by[key][0] += 1
				if res.other:
					r.neg.by[key][2] += 1
				if res.locked:
					r.neg.by[key][1] += 1
				# the press is on a frame boundary, so up to a frame earlier than asked
				var t_lo := early * DT
				var t_hi := t_lo + (4.0 if fps == 30 else 1.0) * DT + 0.02
				# a rail that falls as the flight does is met further on, and nearer than where the flight was aimed past it
				var t_lock := t_hi + maxf(0.0, (int(res.get("lock_k", N)) - N) * DT)
				var jump := _jumps(o)
				if res.locked and not res.touched and not _may(minf(off, float(res.get("reach", off))) - 0.03, t_lock, jump, q_[1], o.angle):
					r.neg.pulled += 1
					_fault("pulled in from a distance", {"off": off, "reach": snappedf(res.get("reach", off), 0.001), "held": snappedf(early * DT, 0.01), "stick": q_[1]})
				# over the top of a ledge the wheels meet the top first: only the free side counts
				if q_[1] and not res.locked and not res.other and sd[0] != "behind" and _must(off + 0.02, t_lo - 0.02, jump):
					if res.why in IN_THE_WAY:
						_add(r.neg, "in the way")
					else:
						r.neg.missed_help += 1
						_fault("a lean that was asked for did not come", {"off": off, "held": snappedf(early * DT, 0.01), "why": res.why})


## At what offset does locking stop?
func _scan(poly: int, s: float, k: int) -> void:
	var f := _frame(poly, s)
	for early: int in [EARLY, N]:
		for off: float in SCAN:
			var sd: Array = f.sides[k % 2]
			var o := {"poly": poly, "s": s, "dirn": 1 if k % 2 == 0 else -1, "side": sd[1], "side_name": sd[0], "angle": 12.0, "speed": 6.5, "n": k * 2, "fps": 120, "fall": 2.6, "phase": 0, "sub": fmod(k * 0.37, 1.0), "early": early, "off": off, "sideways": false, "hold": 2}
			var res := _fly(o)
			if res.skip != "":
				continue
			var key := "%s %.2f" % ["late" if early == EARLY else "held", off]
			if not r.scan.has(key):
				r.scan[key] = [0, 0]
			r.scan[key][0] += 1
			if res.locked or res.other:
				r.scan[key][1] += 1


# ---- from the ground ------------------------------------------------------------------------------

## Five metres of run-up, a pop with the load that fits the height, LOCK.
func _from_ground(poly: int, s: float, k: int) -> void:
	var f := _frame(poly, s)
	var P: EdgeSet.Poly = w.edges.polys[poly]
	for sd: Array in f.sides:
		for dirn: int in [1, -1]:
			var G: Dictionary = r.ground
			var speed := 6.0
			var ang := deg_to_rad(15.0 if (k + dirn) % 4 < 2 else 28.0)
			var th := Vector3(f.tan.x, 0, f.tan.z).normalized()
			var u: Vector3 = (th * (dirn * cos(ang)) - sd[1] * sin(ang)).normalized()
			# the ground beside the edge
			var q: Vector3 = f.c + sd[1] * 0.5
			var h: Dictionary = w.ray(q + Vector3.UP * 0.35, q + Vector3.DOWN * 1.3)
			if h.is_empty() or h.normal.y < 0.96:
				_add(G.skips, "no level ground beside it")
				continue
			var rise: float = f.c.y - h.position.y
			if rise < 0.04:
				_add(G.skips, "not above the ground on this side")
				continue
			if rise > 0.76:
				_add(G.skips, "too high for an ollie from here")
				continue
			# (told as jumps are: what a stone would need to go as high; the time is the board's, legs and all)
			var vp := clampf(sqrt(2.0 * 9.81 * (rise + 0.15)), SkaterSim.POP_V_MIN, SkaterSim.POP_V_MAX)
			var up_to := rise - SkaterSim.HANGER
			var tc := maxf(SkaterSim.jump_down(vp, up_to), 0.05)
			var reach := speed * tc
			var run := maxf(5.0, reach + 2.6)
			var cross := Vector3(f.c.x, h.position.y, f.c.z)
			var s0: Vector3 = cross - u * run
			var why := _runway(s0, u, run, reach, h.position.y)
			if why != "":
				_add(G.skips, why)
				continue
			_seed += 1
			var fps := 30 if (k + dirn) % 2 == 0 else 120
			var g0: Dictionary = w.ray(s0 + Vector3.UP * 0.4, s0 + Vector3.DOWN * 0.4)
			d.start_ride(g0.position, g0.normal, u, speed, _seed & 0xffff)
			G.n += 1
			var per := int(120.0 / fps)
			var pow_ := clampf((vp - SkaterSim.POP_V_MIN) / (SkaterSim.POP_V_MAX - SkaterSim.POP_V_MIN), 0.0, 1.0)
			var load_t := (1.0 - sqrt(1.0 - pow_)) * SkaterSim.LOAD_FULL
			var pressed_at := -1
			var popped := false
			var last := 0
			var got := ""
			var left_ground := -1
			for t in 420:
				if t % per == 0:
					var rem: float = (cross - d.sim.pos).dot(u)
					var sp := maxf(d.sim.vel.dot(u), 0.5)
					if not popped:
						if pressed_at < 0:
							if rem <= sp * tc + sp * (load_t + SkaterSim.POP_DELAY) + sp * per * DT * 0.5:
								d.inp.pop = true
								pressed_at = t
						elif (t - pressed_at) * DT >= load_t - per * DT * 0.5:
							d.inp.pop = false
							popped = true
					elif d.sim.state == SkaterSim.S.AIR and left_ground >= 0 and t - left_ground > 10:
						d.inp.lock = true
				d.tick()
				if left_ground < 0 and d.sim.state == SkaterSim.S.AIR:
					left_ground = t
				for e: Array in d.events.slice(last):
					if e[1].e == "lock" and got == "":
						got = "lock" if int(e[1].poly) == poly else "other"
					elif e[1].e in ["land", "bail", "stumble", "wall"] and got == "" and popped:
						got = _why(e[1]) if e[1].e != "stumble" else "stumbled: " + String(e[1].why)
					elif e[1].e in ["bail", "stumble", "hop"] and got == "":
						got = "before the pop: " + String(e[1].get("why", e[1].e))
				last = d.events.size()
				if got != "":
					break
			if got == "lock" or got == "other":
				G.locked += 1
			else:
				if not G.fails.has(got):
					G.fails[got] = {"n": 0, "examples": []}
				G.fails[got].n += 1
				if G.fails[got].examples.size() < 1:
					G.fails[got].examples.append({"fault": {"check": "ground: " + got, "tick": d.ticks, "state": "", "pos": d.sim.pos}, "run": d.repro({"run": "ground", "toward": "%s/%s" % [r.zone, r.name], "poly": poly, "fps": fps, "rise": rise, "side": sd[0]})})


## Along the edge beside it, a jump, LOCK held from the jump or a fifth of a second later: how far to the side does he get?
func _to_the_side(poly: int, s: float, k: int) -> void:
	var f := _frame(poly, s)
	var P: EdgeSet.Poly = w.edges.polys[poly]
	var S: Dictionary = r.side
	if absf(f.tan.y) > 0.06:
		_add(S.skips, "the edge slopes")
		return
	var speed := 6.0
	var th := Vector3(f.tan.x, 0, f.tan.z).normalized()
	for sd: Array in f.sides:
		var q: Vector3 = f.c + sd[1] * 0.5
		var h: Dictionary = w.ray(q + Vector3.UP * 0.35, q + Vector3.DOWN * 1.3)
		if h.is_empty() or h.normal.y < 0.985:
			_add(S.skips, "no level ground beside it")
			continue
		var y: float = h.position.y
		var rise: float = f.c.y - y
		if rise < 0.10 or rise > 0.70:
			_add(S.skips, "not between 10 and 70 cm over the ground")
			continue
		var vp := clampf(sqrt(2.0 * 9.81 * (rise + 0.15)), SkaterSim.POP_V_MIN, SkaterSim.POP_V_MAX)
		var tc := maxf(SkaterSim.jump_down(vp, rise - SkaterSim.HANGER), 0.05)
		var leaves := SkaterSim.jump_of(vp)
		var pow_ := clampf((vp - SkaterSim.POP_V_MIN) / (SkaterSim.POP_V_MAX - SkaterSim.POP_V_MIN), 0.0, 1.0)
		var load_t := maxf((1.0 - sqrt(1.0 - pow_)) * SkaterSim.LOAD_FULL, 2.0 * DT)
		var along := s if not P.closed else P.length * 0.5
		if along < 0.45 or along > P.length - 0.45:
			_add(S.skips, "too near the end")
			continue
		for oi in SIDE_OFFS.size():
			var off: float = SIDE_OFFS[oi]
			var dirn := 1 if (k + oi) % 2 == 0 else -1
			var u := th * dirn
			var cross: Vector3 = Vector3(f.c.x, y, f.c.z) + sd[1] * off
			var take: Vector3 = cross - u * (speed * tc)
			var s0: Vector3 = take - u * (speed * (load_t + SkaterSim.POP_DELAY) + 0.1)
			var run: float = (cross - s0).dot(u)
			var why := _runway(s0, u, run, speed * tc, y)
			if why == "":
				# the jump itself, straight to the edge
				why = _way(take + Vector3.UP * 0.02, u * speed + Vector3.UP * leaves.x - sd[1] * (off / tc), int(tc * 120.0) - 2, u, Vector3(0.0, leaves.y, leaves.z))
			if why != "":
				_add(S.skips, why)
				continue
			for when_: Array in [["pop", false], ["late", false], ["pop", true], ["late", true]]:
				var when: String = when_[0]
				var stick: bool = when_[1]
				var to := signf((-(sd[1] as Vector3)).dot(u.cross(Vector3.UP)))
				var air_p := Vector3.ZERO
				var lean_v := 0.0
				var began := -1
				var dev := 0.0
				_seed += 1
				var fps := 30 if (k + oi + int(SIDE_WHEN[when])) % 2 == 0 else 120
				var per := int(120.0 / fps)
				var seed_ := _seed & 0xffff
				flights += 1
				var last := 0
				var got := ""
				var air := -1
				var lock_at := -1
				var t_got := -1
				var reach := off
				# (what the hands do, the same for his own way, where there is no edge)
				var at := {"air": -1, "lock": -1}
				var press := func(t: int) -> void:
					if t % per == 0:
						if t == 0:
							d.inp.pop = true
						elif d.inp.pop and t * DT >= load_t - per * DT * 0.5:
							d.inp.pop = false
							if stick and when == "pop":
								d.inp.x = to
						if int(at.air) >= 0 and int(at.lock) < 0 and t - int(at.air) + per > int(SIDE_WHEN[when]):
							d.inp.lock = true
							at.lock = t
							if stick:
								d.inp.x = to
				var flown := func(t: int) -> void:
					if int(at.air) < 0 and d.sim.state == SkaterSim.S.AIR:
						at.air = t + 1
						if int(SIDE_WHEN[when]) == 0 and not d.inp.lock and (t + 1) % per == 0:
							d.inp.lock = true
							at.lock = t + 1
				var own := PackedVector3Array()
				if stick:
					own = _without_edges(func() -> void: d.start_ride(Vector3(s0.x, y, s0.z), Vector3.UP, u, speed, seed_), 260, func(t: int) -> void:
						if t > 0:
							flown.call(t - 1)
						press.call(t))
					at.air = -1
					at.lock = -1
				d.start_ride(Vector3(s0.x, y, s0.z), Vector3.UP, u, speed, seed_)
				for t in 260:
					press.call(t)
					var before := d.sim.pos
					d.tick()
					if air < 0 and d.sim.state == SkaterSim.S.AIR:
						air_p = d.sim.pos
					flown.call(t)
					air = at.air
					lock_at = at.lock
					if air >= 0 and t >= air and d.sim.state == SkaterSim.S.AIR and got == "":
						# beside his own way (he came along it: without the stick that is straight on), and how fast that grows
						var now: float = d.sim.pos.dot(sd[1]) - (air_p.dot(sd[1]) if own.is_empty() else _own_at(own, t + 1, sd[1]))
						if t > air and (own.is_empty() or t + 1 < own.size()):
							lean_v = maxf(lean_v, absf(now - dev) / DT)
						dev = now
						if began < 0 and absf(now) > 0.01:
							began = t
					for e: Array in d.events.slice(last):
						if e[1].e == "lock" and got == "":
							got = "lock"
							if int(e[1].poly) != poly:
								got = "other"
							else:
								var here: float = d.sim.board_mid().dot(sd[1]) - (air_p.dot(sd[1]) if own.is_empty() else _own_at(own, t + 1, sd[1]))
								var moved := absf(here - dev) - lean_v * DT
								var all_ := absf(here)
								if moved > ASIDE + 0.005:
									_fault("moved aside at the lock over 0.12 m", {"by": snappedf(moved, 0.001), "off": off, "from": "the ground", "stick": stick})
								if not stick and all_ > ASIDE + 0.005:
									_fault("moved aside over 0.12 m", {"by": snappedf(all_, 0.001), "off": off, "from": "the ground", "pressed": when})
								if stick and all_ - maxf(moved, 0.0) > (LEAN_POP if when == "pop" else LEAN_AIR) + 0.01:
									_fault("leaned further than a lean goes", {"by": snappedf(all_, 0.001), "off": off, "from": "the ground", "pressed": when})
								if stick and lean_v > LEAN_V + 0.05:
									_fault("leaned faster than 1.1 m/s", {"v": snappedf(lean_v, 0.01), "off": off, "from": "the ground"})
								if stick and when == "late" and began >= 0 and began < lock_at:
									_fault("leaned before he asked", {"ticks": lock_at - began, "off": off, "from": "the ground"})
						elif e[1].e in ["land", "bail", "stumble", "wall", "bump", "clip"] and got == "" and air >= 0:
							got = _why(e[1]) if e[1].e != "stumble" else "stumbled"
						elif e[1].e in ["bail", "stumble", "hop"] and got == "":
							got = "before the pop"
					last = d.events.size()
					if got != "":
						t_got = t
						break
				if got == "before the pop" or got == "" or air < 0:
					_add(S.skips, "did not get to jump" if air < 0 else "nothing came of it")
					continue
				var key := "%s%s %.2f" % [when, " stick" if stick else "", off]
				if not S.by.has(key):
					S.by[key] = [0, 0, 0]
				S.n += 1
				S.by[key][0] += 1
				if got == "lock":
					S.by[key][1] += 1
				elif got == "other":
					S.by[key][2] += 1
				var since := maxf((lock_at - air) * DT, 0.0)
				# (where the ground falls away he is longer on his way than over level ground)
				var held := maxf(tc - since, (t_got - lock_at) * DT)
				var jump := since < SkaterSim.PUSH_OFF_T
				if got == "lock" and not _may(off - 0.03, held + 0.06, jump, stick):
					S.pulled += 1
					_fault("pulled in from a distance", {"off": off, "from": "the ground", "pressed": snappedf(since, 0.01), "stick": stick})
				if stick and _must(off + 0.02, tc - since - 0.03, jump):
					S.must += 1
					if got != "lock" and got != "other":
						S.missed_help += 1
						_fault("a lean that was asked for did not come", {"off": off, "from": "the ground", "pressed": snappedf(since, 0.01), "why": got})


## A clear, level run-up?
func _runway(s0: Vector3, u: Vector3, run: float, reach: float, y: float) -> String:
	if not w.in_play(s0, 0.0):
		return "run-up leaves the place"
	var lift := Vector3.UP * 0.5
	var stop := run - reach
	var k := 0.0
	while k <= stop + 0.01:
		var p := s0 + u * k
		var h: Dictionary = w.ray(Vector3(p.x, y + 0.35, p.z), Vector3(p.x, y - 0.35, p.z))
		if h.is_empty() or h.normal.y < 0.985 or absf(h.position.y - y) > 0.05:
			return "run-up is not level for 5 m"
		k += 0.5
	for pr: Array in [[0.24, 0.16], [0.80, 0.24], [1.3, 0.2]]:
		if w.touches(s0 + Vector3.UP * float(pr[0]), pr[1]):
			return "run-up is not clear"
		if w.sweep(s0 + Vector3.UP * float(pr[0]), u * stop, pr[1]) < 1.0:
			return "run-up is not clear"
	return ""


# ---- coping from the ramp -------------------------------------------------------------------------

## Up the transition with LOCK held, straight and slanted.
func _up_the_ramp(poly: int, s: float, k: int) -> void:
	var P: EdgeSet.Poly = w.edges.polys[poly]
	var f := _frame(poly, s)
	var out: Vector3 = f.sides[0][1]
	if P.out_at(s) == Vector3.ZERO:
		_add(r.lip.skips, "no open side")
		return
	var G: Dictionary = r.lip
	for ang: float in [0.0, 30.0, -30.0, 60.0, -60.0]:
		for vy: float in [1.2, 2.6]:
			# down the ramp, against the way it will be ridden
			var th := Vector3(f.tan.x, 0, f.tan.z).normalized()
			var back: Vector3 = (out * cos(deg_to_rad(ang)) + th * sin(deg_to_rad(ang))).normalized()
			var found := {}
			var dist := 0.25
			while dist < 4.5:
				var q: Vector3 = f.c + back * dist
				var h: Dictionary = w.ray(q + Vector3.UP * 0.1, q + Vector3.DOWN * 4.0)
				if h.is_empty() or h.normal.dot(out) < -0.05:
					break
				found = h
				if h.normal.y > 0.80:
					break
				dist += 0.08
			if found.is_empty():
				_add(G.skips, "no ramp below it")
				continue
			var dh: float = f.c.y - found.position.y
			if dh < 0.25:
				_add(G.skips, "ramp lower than 0.25 m")
				continue
			var n: Vector3 = found.normal
			var go := (-back).slide(n).normalized()
			if not w.room(found.position + n * 0.01, n, true) or not w.room_board(found.position + n * 0.005, n, go):
				_add(G.skips, "no room to start")
				continue
			var speed := minf(sqrt(2.0 * 9.81 * dh + vy * vy) / maxf(cos(deg_to_rad(ang)), 0.5), 13.0)
			var fps := 30 if (k + int(vy)) % 2 == 0 else 120
			_seed += 1
			d.start_ride(found.position, n, go, speed, _seed & 0xffff)
			var per := int(120.0 / fps)
			var got := ""
			var last := 0
			var met := ""
			for t in 200:
				if t % per == 0:
					d.inp.lock = d.sim.up.y < 0.9 or d.sim.state != SkaterSim.S.RIDE
				var st: int = d.sim.state
				d.tick()
				if d.inp.lock and met != "riding" and _within_reach(poly, d.sim.pos):
					met = "riding" if st == SkaterSim.S.RIDE else "in the air"
				for e: Array in d.events.slice(last):
					if e[1].e == "lock" and got == "":
						got = "lock" if int(e[1].poly) == poly else "other"
					elif e[1].e in ["land", "bail", "stumble", "manual"] and got == "":
						got = _why(e[1]) if e[1].e == "land" else "%s: %s" % [e[1].e, e[1].get("why", "")]
				last = d.events.size()
				if got != "":
					break
			if got == "lock" or got == "other":
				G.n += 1
				G.locked += 1
			elif met == "":
				_add(G.skips, "never came within reach of it: " + ("rolled back down" if got == "" else got))
			else:
				G.n += 1
				got = "within reach %s, then %s" % [met, "rolled back down" if got == "" else got]
				if not G.fails.has(got):
					G.fails[got] = {"n": 0, "examples": []}
				G.fails[got].n += 1
				if G.fails[got].examples.size() < 1:
					G.fails[got].examples.append({"fault": {"check": "up the ramp: " + got, "tick": d.ticks, "state": "", "pos": d.sim.pos}, "run": d.repro({"run": "lip", "toward": "%s/%s" % [r.zone, r.name], "poly": poly, "fps": fps, "angle": ang, "speed": speed})})


## Is the board where a lock from the ramp is allowed to happen?
func _within_reach(poly: int, p: Vector3) -> bool:
	for id in w.edges.near(p):
		if w.edges.seg_poly[id] != poly:
			continue
		var a: Vector3 = w.edges.seg_a[id]
		var ab: Vector3 = w.edges.seg_b[id] - a
		var L := ab.length()
		if L < 1e-4:
			continue
		var tan := ab / L
		var f := (p - a).dot(tan)
		if f < 0.0 or f > L:
			continue
		var side := tan.cross(Vector3.UP).normalized()
		var rel := p - (a + tan * f)
		if absf(rel.dot(side)) <= SkaterSim.LOCK_SIDE and absf(rel.dot(side.cross(tan).normalized()) + SkaterSim.HANGER) <= 0.10:
			return true
	return false
