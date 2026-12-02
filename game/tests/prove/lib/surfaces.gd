extends RefCounted
## Drives a skater at every patch of the level (see prove_surfaces.gd for the program round it).

const Driver := preload("res://tests/prove/lib/driver.gd")

const SPEEDS := [3.0, 8.0, 14.0]
const ANGLES := [0.0, 45.0, -45.0, 70.0, -70.0]
const REFS := [0.08, 0.43, 0.90, 1.35]      # which part of the skater is sent at the patch
const GV := Vector3(0, -9.81, 0)
const POPS := [4.2, 3.4, 2.6]               # ollies in the middle of which somebody flies at a patch (as jumps are told), ...
const LEGS_AT := [0.3, 0.6, 0.8, 0.95]      # ... and how much of their time is over when he is there
const MAX_EXAMPLES := 2
const MAX_WAYS_OUT := 30                    # (every way out is wanted)
const MAX_APART := 12                       # (... and the furthest of what is drawn apart)
const SAME_FPS_EVERY := 400                 # one neutral run in so many is run twice, to show fps cannot matter
const OUT_NEAR := 4.0                       # this near the rim of the place somebody tries to get straight out
const OUT_SLACK := 0.6                      # and is out when he is this far past it
const PUMP_TOP := 11.5                      # pumping adds nothing over this (skater_sim.gd, "pumping")
const PIPE_TOP := 14.3                      # in a pipe he pumps overhead too and falls from there: as fast as the game lets him (14 and a tick)
const PUMP_NEAR := 20.0                     # friction is left out of account for so far
const DRAG := 0.0024                        # and after that it is what skater_sim.gd has: the smoothest ground + this times speed squared
const PUSH_ROOM := 20.0                     # m2 of ground at some height or over it: there can be pushed there
const WET_TICKS := 24                       # in the water for this long and no fall: it is not water

var w
var d: Driver
var runs := {}                              # "air neutral 120" -> count
var by := {}                                # what was driven at -> "air 45" (how, at which angle) -> [runs judged, {check: runs with it}]
var run_ticks := 0
var checks_failed := {}                     # check -> number of runs with it, by "kind mode fps"
var faults := {}                            # key -> {check, object, state, kind, n, examples}
var skips := {}                             # reason -> count of approaches not flown
var patches_done := 0
var patches_reached := 0
var patches_missed: Array = []              # {i, object, p, n, reasons}
var same_fps := [0, 0]                      # runs repeated, runs that differed
var outside_runs := 0
var outside_faults := {}
var borders_done := 0
var borders_buried := 0
var borders_untried := 0
var seams_done := 0
var seams_ridden := 0
var sides_done := 0
var sides_ridden := 0
var falls := {}                             # why -> count (not faults, for the record)
var _top_e := NAN
var _fr := 0.1
var _feet: Array = []                       # [where, speed that can be had there by pumping]
var _n := 0


func setup(world, sim: SkaterSim = null) -> void:
	w = world
	d = Driver.new()
	d.setup(world, sim)


# ---- one patch ----------------------------------------------------------------------------------

## Only the runs that try to get out of the place from there.
func do_out(p: Dictionary) -> void:
	patches_done += 1
	if not (w.inside(p.p + p.n * 0.03) or w.void_below(p.p + p.n * 0.03)):
		_out(p, p.n)


## Only the runs over the top of it.
func do_crest(p: Dictionary) -> void:
	patches_done += 1
	if not (w.inside(p.p + p.n * 0.03) or w.void_below(p.p + p.n * 0.03)):
		_crest(p, p.n)


func do_patch(p: Dictionary) -> void:
	patches_done += 1
	var reasons := {}
	var reached := 0
	var tried := 0
	for side: float in [1.0, -1.0]:
		var n: Vector3 = p.n * side
		if w.inside(p.p + n * 0.03):
			if side > 0.0:
				_add(reasons, "buried: the open side is inside something")
			continue
		if w.void_below(p.p + n * 0.03):
			if side > 0.0:
				_add(reasons, "buried: nothing below, it faces the ground from under it")
			continue
		var h: Dictionary = w.ray(p.p + n * 0.012, p.p + n * 1.3)
		if not h.is_empty():
			var free: float = (h.position - p.p).length()
			if free < 0.30:
				if side > 0.0:
					_add(reasons, "faces %s %.2f m away" % [w.who(h), free])
				continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([int(p.i), side])
		var r := _air(p, n, rng, reasons)
		tried += r.x
		reached += r.y
		if absf(n.y) < 0.35:
			r = _roll_at(p, n, rng, reasons)
			tried += r.x
			reached += r.y
		if n.y >= 0.10:
			r = _roll_on(p, n, rng, reasons)
			tried += r.x
			reached += r.y
		if side > 0.0:
			_crest(p, n)
			_out(p, n)
	for k in reasons:
		skips[k if not k.begins_with("faces") else "faces another surface under 0.3 m away"] = int(skips.get(k if not k.begins_with("faces") else "faces another surface under 0.3 m away", 0)) + int(reasons[k])
	if reached > 0:
		patches_reached += 1
	else:
		patches_missed.append({"i": p.i, "object": w.label(p.o), "p": p.p, "n": p.n, "area": p.a, "tried": tried, "reasons": reasons})


func _add(x: Dictionary, k: String) -> void:
	x[k] = int(x.get(k, 0)) + 1


## Two sheets a few centimetres apart inside a thing leave room for a board, not for a skater.
func start_ok(p: Vector3, up: Vector3) -> bool:
	return not w.inside(p + up * 0.5)


## The speed somebody can have at this place (a bound, not a promise): he has pushed as fast as he can at the highest
## start or on the highest ground with room to push, or pumped in something curved as far as pumping goes and come here
## by the straight way.
func top_speed_at(p: Vector3) -> float:
	if is_nan(_top_e):
		_energy()
	var e := _top_e
	for f: Array in _feet:
		var v2: float = f[1] * f[1]
		if f[0].y + v2 / (2.0 * SkaterSim.G) <= e:
			continue
		var far := Vector2(f[0].x - p.x, f[0].z - p.z).length() - PUMP_NEAR
		if far > 0.0:
			v2 = maxf(0.0, (v2 + _fr / DRAG) * exp(-2.0 * DRAG * far) - _fr / DRAG)
		e = maxf(e, f[0].y + v2 / (2.0 * SkaterSim.G))
	return minf(SkaterSim.SPEED_CAP, sqrt(maxf(0.0, 2.0 * SkaterSim.G * (e - p.y))))


## How high the pushed speed of the highest ground carries, and where the feet of everything curved are.
func _energy() -> void:
	var push := SkaterSim.CRUISE_HARD * SkaterSim.CRUISE_HARD / (2.0 * SkaterSim.G)
	var y0 := -INF
	for s in w.meta.get("spawns", []):
		y0 = maxf(y0, float(s.pos[1]))
	if y0 == -INF:
		y0 = 0.0
	# the highest ground with so much of it
	var heights := PackedFloat32Array(w.level_heights())
	heights.sort()
	var need := int(PUSH_ROOM / (w.CELL * w.CELL))
	if heights.size() > need:
		y0 = maxf(y0, heights[heights.size() - 1 - need])
	_top_e = y0 + push
	_fr = SkaterSim.FRICTION.values().min()
	_feet = []
	for p in w.patches():
		var n: Vector3 = p.n
		var pipe := n.y < -0.3 and n.y > -0.95
		if not pipe and (n.y < 0.15 or n.y > 0.97):
			continue
		if not w.in_play(p.p, 0.0) or not _curved(p.p, n):
			continue
		var f := _foot(p.p, n)
		if pipe:
			f = _pipe_floor(p.p, n)
			if not f.is_finite():
				continue
		# (what is curved up on a roof is of no use to anybody)
		if w.above_the_ground(f) > 0.5:
			continue
		var v := PIPE_TOP if pipe else PUMP_TOP
		# one of a kind is enough
		var new := true
		for g: Array in _feet:
			if g[0].distance_to(f) < 1.5 and g[1] >= v:
				new = false
				break
		if new:
			_feet.append([f, v])


## The surface under p + d, near where the plane through p (normal n) has it: [point, normal] or [].
func _under(p: Vector3, n: Vector3, d: Vector3) -> Array:
	var h: Dictionary = w.ray(p + d + n * 0.45, p + d - n * 0.45)
	return [] if h.is_empty() else [h.position, h.normal]


## Does it bend upwards here: flatter a little further down, or steeper a little further up?
func _curved(p: Vector3, n: Vector3) -> bool:
	var up := (Vector3.UP - n * n.y).normalized()
	for s: float in [-0.35, 0.35]:
		var q := _under(p, n, up * s)
		if q.is_empty():
			continue
		var m: Vector3 = q[1]
		var a := rad_to_deg(n.angle_to(m))
		if a > 2.0 and a < 22.0 and (m.y > n.y if s < 0.0 else m.y < n.y):
			return true
	return false


## Down from p to where it is level.
func _foot(p: Vector3, n: Vector3) -> Vector3:
	var c := p
	var m := n
	for k in 40:
		if m.y > 0.97:
			break
		var q := _under(c, m, (m * m.y - Vector3.UP).normalized() * 0.25)
		if q.is_empty() or q[1].y < 0.05:
			break
		c = q[0]
		m = q[1]
	return c


## Down from p, overhead, to the level floor of the pipe it belongs to: round, not over a corner. INF if it does not.
func _pipe_floor(p: Vector3, n: Vector3) -> Vector3:
	var c := p
	var m := n
	for k in 60:
		if m.y > 0.97:
			return c
		var q := _under(c, m, (m * m.y - Vector3.UP).normalized() * 0.2)
		if q.is_empty() or rad_to_deg(m.angle_to(q[1])) > 25.0:
			return Vector3.INF
		c = q[0]
		m = q[1]
	return Vector3.INF


## Over the top of a bank, up and down, at every speed somebody may have there: a top is where the slope bends away (14
## degrees or more) within 1.2 m up it and the ground goes on.
func _crest(p: Dictionary, n: Vector3) -> void:
	if n.y > 0.97 or n.y < 0.5:
		return
	var up := (Vector3.UP - n * n.y).normalized()
	var far := 0.0
	var top := Vector3.INF
	var n2 := Vector3.ZERO
	for k in range(1, 13):
		var q: Vector3 = p.p + up * (0.1 * k)
		var h: Dictionary = w.ray(q + n * 0.12, q - n * 0.45)
		if h.is_empty():
			return
		var below: float = n.dot(q - h.position)
		if rad_to_deg(n.angle_to(h.normal)) > 14.0:
			if below < 0.004 or h.normal.y < 0.5:
				return
			far = 0.1 * k
			top = h.position
			n2 = h.normal
			break
	if top == Vector3.INF:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(p.i), "crest"])
	# up it: from half a metre before the top at least
	var s: Vector3 = p.p - up * maxf(0.0, 0.55 - far)
	var hs: Dictionary = w.ray(s + n * 0.12, s - n * 0.2)
	if hs.is_empty() or hs.normal.dot(n) < 0.97:
		_add(skips, "crest: no way to it")
		return
	s = hs.position
	for q: Array in [[0.0, 1.0], [0.0, 2.2], [0.0, 3.0], [0.0, 3.8], [0.0, 4.6], [0.0, 6.0], [25.0, 2.6], [-25.0, 3.4], [45.0, 4.2], [-45.0, 2.8]]:
		var dir := up.rotated(n, deg_to_rad(q[0]))
		if not w.room(s + n * 0.01, n, n.y < 0.8) or not w.room_board(s + n * 0.005, n, dir) or not start_ok(s + n * 0.01, n):
			_add(skips, "crest: no room")
			continue
		var v: float = sqrt(q[1] * q[1] + 2.0 * SkaterSim.G * maxf(0.0, top.y - s.y) + 0.4)
		d.near_p = top
		d.start_ride(s, n, dir, v, rng.randi() & 0xffff)
		_go(96, "neutral", 120, 7, "crest up", p, "%d" % q[0])
	# and down over it
	var away := (Vector3(up.x, 0, up.z)).normalized().slide(n2).normalized()
	for q: Array in [[0.0, 0.8], [0.0, 2.0], [0.0, 3.5], [0.0, 6.0], [35.0, 2.5], [-35.0, 4.5]]:
		var dir := (-away).rotated(n2, deg_to_rad(q[0]))
		var t: Vector3 = top - dir * 0.6
		var ht: Dictionary = w.ray(t + n2 * 0.12, t - n2 * 0.15)
		if ht.is_empty() or ht.normal.dot(n2) < 0.97:
			continue
		t = ht.position
		if not w.room(t + n2 * 0.01, n2, n2.y < 0.8) or not w.room_board(t + n2 * 0.005, n2, dir) or not start_ok(t + n2 * 0.01, n2):
			_add(skips, "crest: no room")
			continue
		d.near_p = top
		d.start_ride(t, n2, dir, q[1], rng.randi() & 0xffff)
		_go(96, "neutral", 120, 7, "crest down", p, "%d" % q[0])


## Can anybody get out of the place? Up a bank at the speed that can be had there and over whatever comes, with the
## flight followed to its end; and near the rim of the place straight out of it.
func _out(p: Dictionary, n: Vector3) -> void:
	if n.y < 0.05 or not w.in_play(p.p, 0.0):
		return
	var top := top_speed_at(p.p)
	var todo: Array = []
	if n.y < 0.97 and top > 2.0:
		var up := (Vector3.UP - n * n.y).normalized()
		for q: Array in [[0.0, 1.0, "neutral"], [0.0, 1.0, "over"], [40.0, 1.0, "over"], [-40.0, 1.0, "over"], [0.0, 0.75, "over"], [20.0, 0.9, "mash"], [-20.0, 0.9, "mash"]]:
			todo.append([up.rotated(n, deg_to_rad(q[0])), top * float(q[1]), q[2]])
	if n.y > 0.5:
		for k in 8:
			var dir := Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0))
			if not w.in_play(p.p + dir * OUT_NEAR, 0.0):
				todo.append([dir.slide(n).normalized(), clampf(top, 3.0, SkaterSim.CRUISE_HARD), "neutral"])
				todo.append([dir.slide(n).normalized(), clampf(top, 3.0, SkaterSim.CRUISE_HARD), "over"])
				if top > SkaterSim.CRUISE_HARD + 0.5:
					todo.append([dir.slide(n).normalized(), top, "over"])
	if todo.is_empty() or not w.room(p.p + n * 0.01, n, n.y < 0.8) or not start_ok(p.p + n * 0.01, n):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(p.i), "out"])
	for q: Array in todo:
		if not q[0].is_finite() or not w.room_board(p.p + n * 0.005, n, q[0]):
			_add(skips, "out: no room for the board that way")
			continue
		if not even(p.p, n, q[0]):
			_add(skips, "out: only one truck stands on it")
			continue
		var seed_ := rng.randi() & 0xffff
		if _fly_out(p.p, n, q[0], q[1], q[2], seed_):
			# how slow may he be and still get out there?
			var least: float = q[1]
			while least > 1.0 and _fly_out(p.p, n, q[0], least * 0.95, q[2], seed_):
				least *= 0.95
			_fly_out(p.p, n, q[0], q[1], q[2], seed_)
			for f: Dictionary in d.found:
				if f.check == "got out":
					f.began = snappedf(q[1], 0.01)
					f.least = snappedf(least, 0.01)
					f.needs = snappedf(p.p.y + least * least / (2.0 * SkaterSim.G), 0.01)
					f.over = snappedf(minf(99.0, w.above_the_ground(p.p)), 0.01)
		d.finish()
		_n += 1
		_count("out", q[2], 30 if q[2] == "mash" else 120, d.ticks, p, "")


## Do both trucks stand on it, pointing along f? (over a rim or in a fold nobody rides as fast as that: he has flown off it,
## or run into it)
func even(p: Vector3, n: Vector3, f: Vector3) -> bool:
	for s: float in [0.18, -0.18]:
		if not w.clear(p + n * 0.06, p + f * (s * 1.2) + n * 0.06):
			return false
		var h: Dictionary = w.ray(p + f * s + n * 0.12, p + f * s - n * 0.10)
		if h.is_empty() or rad_to_deg(n.angle_to(h.normal)) > 30.0:
			return false
	return true


## One such run. True if he got out.
func _fly_out(at: Vector3, n: Vector3, dir: Vector3, speed: float, mode: String, seed_: int) -> bool:
	var hands := RandomNumberGenerator.new()
	hands.seed = seed_
	d.start_ride(at, n, dir, speed, seed_)
	d.near_p = at
	var let_go := hands.randi_range(5, 70)
	var flown := false
	var wet := 0
	for k in 480:
		match mode:
			"over":
				d.inp.pop = k < let_go
				d.inp.y = 1.0 if k > let_go - 12 else 0.0
			"mash":
				if k % 4 == 0:
					Driver.mash(d.inp, hands, k == 0)
		d.tick()
		if w.over_water(d.sim.pos):
			# into the water is a fall; riding on what is under it is not
			wet = wet + 1 if w.in_water(d.sim.pos) and d.sim.state != SkaterSim.S.BAIL else 0
			if wet > WET_TICKS:
				d._note("under water", {"at": d.sim.pos, "speed": snappedf(d.sim.vel.length(), 0.01)}, d.sim.state, d.sim.state, "")
				return false
		elif k % 3 == 0 and not w.in_play(d.sim.pos, OUT_SLACK):
			d._note("got out", {"at": d.sim.pos, "speed": snappedf(d.sim.vel.length(), 0.01), "top": snappedf(d.sim.apex_y, 0.01)}, d.sim.state, d.sim.state, "")
			return true
		if d.bail != "" or (d.sim.state == SkaterSim.S.RIDE and d.sim.vel.length() < 0.4):
			return false
		flown = flown or d.sim.state == SkaterSim.S.AIR
		if flown and d.sim.state == SkaterSim.S.RIDE and d.sim.since_land > 0.4 and k > 120:
			return false
	return false



static func _tangent(n: Vector3, i: int) -> Vector3:
	if absf(n.y) < 0.9:
		return n.cross(Vector3.UP).normalized()
	var a := i * 2.39996
	var t := Vector3(cos(a), 0, sin(a))
	return t.slide(n).normalized()


func _air(p: Dictionary, n: Vector3, rng: RandomNumberGenerator, reasons: Dictionary) -> Vector2i:
	var tried := 0
	var reached := 0
	var t := _tangent(n, p.i)
	var combos: Array = []
	# the corner and the side of the triangle may be under the ground where the middle is not
	var targets := [p.p, p.p, p.p]
	if not w.inside(p.e + n * 0.03) and not w.void_below(p.e + n * 0.03):
		targets[1] = p.e
	if not w.inside(p.v + n * 0.03) and not w.void_below(p.v + n * 0.03):
		targets[2] = p.v
	for ai in ANGLES.size():
		for si in SPEEDS.size():
			combos.append([ai, si, "neutral", 120, (ai + si) % 4, (ai * 3 + si) % 3])
	for fps in [30, 120]:
		for k in 2:
			combos.append([rng.randi() % 5, rng.randi() % 3, "mash", fps, rng.randi() % 4, rng.randi() % 3])
	for ci in combos.size():
		var c: Array = combos[ci]
		var a := deg_to_rad(ANGLES[c[0]])
		var sp: float = SPEEDS[c[1]]
		var tg: Vector3 = targets[c[5]]
		var ref: float = REFS[c[4]]
		if n.y >= 0.7:
			ref = 0.0
		elif n.y < -0.5:
			ref = 1.35
		var vi := (-n * cos(a) + t * sin(a)) * sp
		var full := clampf(1.0 / (sp * cos(a)), 0.07, 0.42)
		var why := ""
		var ok := false
		var pos := Vector3.ZERO
		var v0 := Vector3.ZERO
		var tt := 0.0
		# every third of them is in the middle of an ollie: `at` is when in it he gets there
		var pop: float = POPS[rng.randi() % POPS.size()] if (ci + int(p.i)) % 3 == 0 else 0.0
		var legs := Vector3.ZERO
		var jump := SkaterSim.jump_of(pop)
		var at: float = LEGS_AT[rng.randi() % LEGS_AT.size()] * jump.y if pop > 0.0 else 0.0
		for k: float in [1.0, 0.6, 0.35]:
			tt = full * k
			var lift := 0.0
			if pop > 0.0:
				# (no longer ago than the pop)
				tt = minf(tt, at)
				legs = Vector3(at - tt, jump.y, jump.z)
				lift = SkaterSim.legs_up(at, jump.y, jump.z) - SkaterSim.legs_up(at - tt, jump.y, jump.z)
			var s := tg - vi * tt + GV * (0.5 * tt * tt) - Vector3.UP * lift
			pos = s - Vector3.UP * ref
			v0 = vi - GV * tt
			var h: Dictionary = w.ray(tg + n * 0.012, s)
			if not h.is_empty():
				why = "way blocked by " + w.who(h)
				continue
			if not w.room(pos) or not w.clear(s, pos + Vector3.DOWN * 0.02) or not w.clear(s, pos + Vector3.UP * 1.43):
				why = "no room to start"
				continue
			if not start_ok(pos, Vector3.UP):
				why = "start inside something"
				continue
			ok = true
			break
		if not ok:
			_add(reasons, "air: " + why)
			continue
		tried += 1
		var f := Vector3(v0.x, 0, v0.z)
		if f.length() < 0.3:
			f = Vector3(-n.x, 0, -n.z) if absf(n.y) < 0.9 else t
		var seed_ := rng.randi() & 0xffff
		d.near_p = tg - Vector3.UP * ref
		d.start_air(pos, v0, f, seed_, legs, maxf(pop, SkaterSim.POP_V_MIN))
		d.near_p = tg - Vector3.UP * ref
		var ticks := maxi(72, int((tt + 0.30) * 120.0))
		_go(ticks, c[2], c[3], seed_, "air" if pop == 0.0 else "ollie", p, "%d" % ANGLES[c[0]])
		if d.near_d < 0.45 * 0.45:
			reached += 1
	return Vector2i(tried, reached)


## Along the ground at something standing in the way.
func _roll_at(p: Dictionary, n: Vector3, rng: RandomNumberGenerator, reasons: Dictionary, only: Array = []) -> Vector2i:
	var nh := Vector3(n.x, 0, n.z).normalized()
	var base := Vector3.INF
	var dist := 0.0
	for k: float in [0.5, 0.9]:
		var q: Vector3 = p.p + nh * k
		var h: Dictionary = w.ray(q + Vector3.UP * 0.25, q + Vector3.DOWN * 1.75)
		if not h.is_empty() and h.normal.y > 0.8:
			base = h.position
			dist = k
			break
	if base == Vector3.INF:
		_add(reasons, "roll at: no floor in front, or too high to touch")
		return Vector2i.ZERO
	if not w.clear(p.p + n * 0.012, base + Vector3.UP * 0.12):
		_add(reasons, "roll at: no line from the floor")
		return Vector2i.ZERO
	var tried := 0
	var reached := 0
	var combos: Array = []
	for ai in ANGLES.size():
		for si in SPEEDS.size():
			if only.is_empty():
				combos.append([ai, si, "neutral", 120])
	for q: Array in only:
		combos.append([q[0], q[1], "neutral", 120])
	for fps in [30, 120]:
		combos.append([rng.randi() % 5, rng.randi() % 3, "mash", fps])
	var foot: Vector3 = p.p
	foot.y = base.y
	for c: Array in combos:
		var dir := (-nh).rotated(Vector3.UP, deg_to_rad(ANGLES[c[0]]))
		var sp: float = SPEEDS[c[1]]
		var ok := false
		var h := {}
		var why := ""
		for run: float in [1.7, 1.1]:
			var s := foot - dir * (run if absf(ANGLES[c[0]]) < 60.0 else run * 1.3)
			h = w.ray(s + Vector3.UP * 0.6, s + Vector3.DOWN * 0.5)
			if h.is_empty() or h.normal.y < 0.8:
				why = "roll at: no floor to start on"
				continue
			if not w.clear(h.position + Vector3.UP * 0.30, base + Vector3.UP * 0.30):
				why = "roll at: way blocked"
				continue
			if not w.room(h.position, h.normal) or not w.room_board(h.position, h.normal, dir.slide(h.normal).normalized()):
				why = "roll at: no room to start"
				continue
			if not start_ok(h.position, h.normal):
				why = "roll at: start inside something"
				continue
			ok = true
			break
		if not ok:
			_add(reasons, why)
			continue
		tried += 1
		var seed_ := rng.randi() & 0xffff
		d.start_ride(h.position, h.normal, dir, sp, seed_)
		d.near_p = foot
		_go(clampi(int((1.8 / sp + 0.35) * 120.0), 60, 120), c[2], c[3], seed_, "roll at", p, "%d" % ANGLES[c[0]])
		if d.near_d < 0.55 * 0.55:
			reached += 1
	# forward held for a while: it must never be stuck without a wall in front
	if only.is_empty() and tried > 0 and int(p.i) % 2 == 0:
		var dir := (-nh).rotated(Vector3.UP, deg_to_rad(rng.randf_range(-80.0, 80.0)))
		var s := foot - dir * 1.1
		var h: Dictionary = w.ray(s + Vector3.UP * 0.6, s + Vector3.DOWN * 0.5)
		if not h.is_empty() and h.normal.y > 0.8 and w.room(h.position, h.normal) and w.room_board(h.position, h.normal, dir.slide(h.normal).normalized()) and start_ok(h.position, h.normal):
			_stuck(h.position, h.normal, dir, 2.0, p)
	return Vector2i(tried, reached)


## Rolling on the patch itself.
func _roll_on(p: Dictionary, n: Vector3, rng: RandomNumberGenerator, reasons: Dictionary) -> Vector2i:
	if not w.room(p.p + n * 0.01, n, n.y < 0.8):
		_add(reasons, "roll on: no room")
		return Vector2i.ZERO
	if not start_ok(p.p + n * 0.01, n):
		_add(reasons, "roll on: start inside something")
		return Vector2i.ZERO
	var tried := 0
	var base := _tangent(n, p.i)
	if n.y < 0.97:
		base = (Vector3.UP - n * n.y).normalized()       # up the slope first
	var combos: Array = []
	for k in 4:
		for sp: float in SPEEDS:
			combos.append([base.rotated(n, k * PI * 0.5), sp, "neutral", 120, p.p, str(k * 90)])
	# along a seam, starting on it, both ways
	var along: Vector3 = (p.d - n * p.d.dot(n)).normalized()
	if not w.inside(p.e + n * 0.03) and w.room(p.e + n * 0.01, n, n.y < 0.8) and start_ok(p.e + n * 0.01, n):
		for s: float in [1.0, -1.0]:
			combos.append([along * s, 6.0, "neutral", 120, p.e, "along an edge of it"])
	for fps in [30, 120]:
		combos.append([base.rotated(n, rng.randf_range(0, TAU)), SPEEDS[rng.randi() % 3], "mash", fps, p.p, "any"])
	for c: Array in combos:
		if not c[0].is_finite() or c[0].length_squared() < 0.5:
			continue
		if not w.room_board(c[4] + n * 0.005, n, c[0]):
			_add(reasons, "roll on: no room for the board that way")
			continue
		tried += 1
		var seed_ := rng.randi() & 0xffff
		d.start_ride(c[4], n, c[0], c[1], seed_)
		d.near_p = c[4]
		_go(72, c[2], c[3], seed_, "roll on", p, c[5])
	if n.y > 0.5:
		for k in 3:
			var dir := base.rotated(n, rng.randf_range(0, TAU))
			if w.room_board(p.p + n * 0.005, n, dir):
				_stuck(p.p, n, dir, 0.0, p)
				break
	return Vector2i(tried, tried)


# ---- open borders ---------------------------------------------------------------------------------

## Where the mesh has an open side: fly at the border itself and at the place just past it, and ride over it
## and along it. A crack lets the skater through; a hole lets him in.
func do_border(b: Dictionary) -> void:
	borders_done += 1
	var n: Vector3 = b.n
	var tried := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(b.i), "border"])
	if w.inside(b.p + n * 0.03 - b.out * 0.02) or w.void_below(b.p + n * 0.03 - b.out * 0.02):
		_add(skips, "border: buried")
		borders_buried += 1
		return
	var p := {"i": b.i, "o": b.o, "p": b.p, "e": b.p, "v": b.p, "n": n, "d": b.d}
	var k := 0
	for past: float in [0.0, 0.15, 0.4]:
		for ai: float in [0.0, 50.0, -50.0]:
			k += 1
			var sp: float = SPEEDS[k % 3]
			var a := deg_to_rad(ai)
			var tg: Vector3 = b.p + b.out * past
			var vi: Vector3 = (-n * cos(a) + b.out * sin(a)) * sp
			var tt := clampf(0.9 / (sp * cos(a)), 0.07, 0.36)
			var s := tg - vi * tt + GV * (0.5 * tt * tt)
			var v0 := vi - GV * tt
			var pos := Vector3.INF
			# seen from the face itself, so that the start is on its open side
			if w.clear(b.p - b.out * 0.02 + n * 0.012, s):
				for j in 4:
					var ref: float = REFS[(k + j) % 4] if absf(n.y) < 0.7 else (0.0 if n.y > 0.0 else 1.35)
					var q := s - Vector3.UP * ref
					if w.room(q) and w.clear(s, q + Vector3.DOWN * 0.02) and w.clear(s, q + Vector3.UP * 1.43) and start_ok(q, Vector3.UP):
						pos = q
						break
			if pos == Vector3.INF:
				_add(skips, "border: no room to start")
				continue
			var f := Vector3(v0.x, 0, v0.z)
			if f.length() < 0.3:
				f = Vector3(b.out.x, 0.0, b.out.z)
				if f.length() < 0.1:
					f = Vector3.RIGHT
			tried += 1
			var seed_ := rng.randi() & 0xffff
			d.near_p = tg
			d.start_air(pos, v0, f, seed_)
			_go(maxi(72, int((tt + 0.3) * 120.0)), "mash" if k % 5 == 4 else "neutral", 30 if k % 2 == 0 else 120, seed_, "border air", p, "%d" % ai)
	if n.y > 0.2:
		for q: Array in [[b.out, 3.0, 0.6], [b.out, 8.0, 0.8], [b.out, 14.0, 1.0], [b.d, 5.0, 0.0], [-b.d, 9.0, 0.0], [(b.out + b.d).normalized(), 6.0, 0.6], [(b.out - b.d).normalized(), 11.0, 0.8]]:
			var dir: Vector3 = q[0]
			var s: Vector3 = b.p - dir * float(q[2])
			var at: Vector3 = b.p
			if float(q[2]) > 0.0:
				var h: Dictionary = w.ray(s + n * 0.25, s - n * 0.25)
				if h.is_empty() or h.normal.dot(n) < 0.8:
					continue
				at = h.position
			if not w.room(at + n * 0.01, n, true) or not w.room_board(at + n * 0.005, n, dir) or not start_ok(at + n * 0.01, n):
				_add(skips, "border: no room to ride")
				continue
			tried += 1
			var seed_ := rng.randi() & 0xffff
			d.near_p = b.p
			d.start_ride(at, n, dir, q[1], seed_)
			_go(66, "neutral", 120, seed_, "border ride", p, "%d" % rad_to_deg(Vector3(b.out).angle_to(dir)))
	if absf(n.y) < 0.35 and absf(b.out.y) < 0.9:
		var q := p.duplicate()
		q.p = b.p + b.out * 0.25
		var got := _roll_at(q, n, rng, {}, [[0, 0], [1, 1], [2, 1], [0, 2]])
		tried += got.x
	if tried == 0:
		borders_untried += 1


## Exactly along a seam of the floor, hands still.
func do_seam(q: Dictionary) -> void:
	seams_done += 1
	var n: Vector3 = q.n
	var dir: Vector3 = q.d
	if not w.room(q.p + n * 0.01, n, n.y < 0.8) or not w.room_board(q.p + n * 0.005, n, dir) or not start_ok(q.p + n * 0.01, n):
		_add(skips, "seam: no room to ride")
		return
	seams_ridden += 1
	d.near_p = q.p
	d.start_ride(q.p, n, dir, [4.6, 8.0, 3.0][int(q.i) % 3], 7)
	_go(72, "neutral", 120, 7, "seam", {"i": q.i, "o": q.o, "p": q.p, "n": n}, "0")


## Up over the low end of the side of a slope, from the ground beside it, and down over it.
func do_side(q: Dictionary) -> void:
	sides_done += 1
	var p := {"i": q.i, "o": q.o, "p": q.p, "n": q.n}
	var k := 0
	var ridden := 0
	for ai: float in [0.0, 35.0, -35.0, 60.0, -60.0]:
		for sp: float in [3.0, 6.0, 9.0]:
			k += 1
			var dir: Vector3 = (-Vector3(q.out)).rotated(Vector3.UP, deg_to_rad(ai))
			ridden += int(_side_run(q.p - dir * (0.7 + 0.06 * sp) + Vector3.UP * 0.5, dir, sp, 0.9, "mash" if k % 5 == 3 else "neutral", q, p, "%d" % ai))
	for ai: float in [0.0, 50.0, -50.0]:
		for sp: float in [2.5, 6.0]:
			var dir: Vector3 = Vector3(q.out).rotated(Vector3.UP, deg_to_rad(ai))
			ridden += int(_side_run(q.p - dir * (0.5 + 0.05 * sp) + Vector3.UP * 0.7, dir, sp, 0.3, "neutral", q, p, "%d down" % ai))
	sides_ridden += int(ridden > 0)


func _side_run(from: Vector3, dir: Vector3, speed: float, least: float, mode: String, q: Dictionary, p: Dictionary, angle: String) -> bool:
	var h: Dictionary = w.ray(from, from - Vector3.UP * 1.4)
	if h.is_empty() or h.normal.y < least:
		_add(skips, "side: no ground to start from")
		return false
	var n: Vector3 = h.normal
	if not w.room(h.position + n * 0.01, n, n.y < 0.8) or not w.room_board(h.position + n * 0.005, n, dir.slide(n).normalized()) or not start_ok(h.position + n * 0.01, n):
		_add(skips, "side: no room to ride")
		return false
	d.near_p = q.p
	d.start_ride(h.position, n, dir, speed, 7)
	_go(108, mode, 30 if mode == "mash" else 120, 7, "side", p, angle)
	return true


func _go(ticks: int, mode: String, fps: int, seed_: int, kind: String, p: Dictionary, angle: String) -> void:
	var rng: RandomNumberGenerator = null
	if mode == "mash":
		rng = RandomNumberGenerator.new()
		rng.seed = seed_
	d.run(ticks, mode, fps, rng)
	d.finish()
	_n += 1
	_count(kind, mode, fps, ticks, p, angle)
	if mode == "neutral" and _n % SAME_FPS_EVERY == 0:
		# the same run with hands that can only move 30 times a second
		var end := [d.sim.pos, d.sim.vel, d.sim.state]
		var s := d.t0.duplicate()
		d.start_again(s)
		d.run(ticks, mode, 30, null)
		same_fps[0] += 1
		if end != [d.sim.pos, d.sim.vel, d.sim.state]:
			same_fps[1] += 1


func _count(kind: String, mode: String, fps: int, ticks: int, p: Dictionary, angle: String) -> void:
	# hands that never move are the same at every frame rate
	var tag := "%s %s %s" % [kind, mode, "any" if mode == "neutral" else str(fps)]
	runs[tag] = int(runs.get(tag, 0)) + 1
	run_ticks += d.ticks
	if d.bail != "":
		falls[d.bail] = int(falls.get(d.bail, 0)) + 1
	if d.outside:
		# off the map, where nobody gets: counted, not judged
		outside_runs += 1
		for f: Dictionary in d.found:
			outside_faults[f.check] = int(outside_faults.get(f.check, 0)) + 1
		return
	var seen := {}
	var at: Dictionary = by.get_or_add(w.thing(p.o), {})
	var here: Array = at.get_or_add(("%s %s" % [kind, angle]).strip_edges(), [0, {}])
	here[0] += 1
	for f: Dictionary in d.found:
		# (who hangs or is held up in a tree's top, where nobody is: told, main, Nov 27)
		if f.check in ["hang", "held up"] and not w._rolled.is_empty():
			f.check = Driver.told(f.get("object", w.label(p.o)), f.check, w.above_the_ground(f.pos)) + String(f.check)
		if not seen.has(f.check):
			seen[f.check] = true
			here[1][f.check] = int(here[1].get(f.check, 0)) + 1
			if not checks_failed.has(f.check):
				checks_failed[f.check] = {}
			checks_failed[f.check][tag] = int(checks_failed[f.check].get(tag, 0)) + 1
		var obj: String = f.get("object", w.label(p.o))
		var k := "%s|%s|%s" % [f.check, obj, f.state]
		if not faults.has(k):
			faults[k] = {"check": f.check, "object": obj, "state": f.state, "n": 0, "kinds": {}, "examples": []}
		var q: Dictionary = faults[k]
		q.n += 1
		q.kinds[tag] = int(q.kinds.get(tag, 0)) + 1
		if f.check == "drawn apart":
			if q.examples.size() < MAX_APART or float(q.examples[-1].fault.by) < float(f.by):
				q.examples.append({"fault": f, "run": d.repro({"mode": mode, "fps": fps, "run": kind, "patch": p.i, "toward": w.label(p.o)})})
				q.examples.sort_custom(func(a, b): return float(a.fault.by) > float(b.fault.by))
				q.examples.resize(mini(q.examples.size(), MAX_APART))
		elif q.examples.size() < most_kept(f.check):
			q.examples.append({"fault": f, "run": d.repro({"mode": mode, "fps": fps, "run": kind, "patch": p.i, "toward": w.label(p.o)})})


## How many reproductions of a kind a chunk keeps for each thing: of what was passed through all.
static func most_kept(check: String) -> int:
	if check in ["through body", "through board", "through legs", "inside", "sunk", "below"]:
		return 60
	return MAX_WAYS_OUT if check == "got out" else MAX_EXAMPLES


## Forward held: stuck is under 0.1 m/s, or under 15 cm of ground, in 1.5 s with nothing in front.
func _stuck(at: Vector3, n: Vector3, dir: Vector3, speed: float, p: Dictionary) -> void:
	if not dir.is_finite() or dir.length_squared() < 0.5:
		return
	d.start_ride(at, n, dir, speed, 7)
	d.near_p = at
	d.watch_axis = false
	var mark := d.sim.pos
	var mark_t := 0
	var slow := 0
	var said := false
	for k in 312:
		d.inp.y = 1.0
		d.inp.push = true
		d.tick()
		if d.bail != "":
			break
		if d.sim.vel.length() < 0.1:
			slow += 1
		else:
			slow = 0
		if d.sim.pos.distance_squared_to(mark) > 0.15 * 0.15:
			mark = d.sim.pos
			mark_t = k
		if not said and (slow > 180 or k - mark_t > 180):
			said = true
			if not wall_in_front():
				d._note("stuck", {"speed": snappedf(d.sim.vel.length(), 0.01), "up": d.sim.up}, d.sim.state, d.sim.state, "")
	d.watch_axis = true
	d.finish()
	_count("stuck", "fwd", 120, 312, p, "")


func wall_in_front() -> bool:
	var s := d.sim
	for q: Array in [[0.165, 0.11], [0.45, 0.12], [0.72, 0.2], [1.2, 0.17]]:
		var c: Vector3 = s.pos + s.up * float(q[0])
		if w.sweep(c, s.fwd * 0.6, q[1]) < 1.0 or w.touches(c + s.fwd * 0.3, q[1]):
			return true
	return false


# ---- results --------------------------------------------------------------------------------------

## (a cell where nothing was found is written as the number of its runs alone: there are thousands of them)
func _short() -> Dictionary:
	var s := {}
	for thing: String in by:
		s[thing] = {}
		for k: String in by[thing]:
			var q: Array = by[thing][k]
			s[thing][k] = q if not q[1].is_empty() else q[0]
	return s


static func cell(q) -> Array:
	return q if q is Array else [q, {}]


func result() -> Dictionary:
	return {"runs": runs, "by": _short(), "ticks": run_ticks, "failed": checks_failed, "faults": faults, "skips": skips, "patches": patches_done, "reached": patches_reached, "missed": patches_missed, "same_fps": same_fps, "falls": falls, "outside_runs": outside_runs, "outside_faults": outside_faults, "borders": borders_done, "borders_buried": borders_buried, "borders_untried": borders_untried, "seams": seams_done, "seams_ridden": seams_ridden, "sides": sides_done, "sides_ridden": sides_ridden, "drop_ins": Array(d.drops)}


func clear() -> void:
	d.drops.fill(0)
	runs = {}
	by = {}
	run_ticks = 0
	checks_failed = {}
	faults = {}
	skips = {}
	patches_done = 0
	patches_reached = 0
	patches_missed = []
	same_fps = [0, 0]
	falls = {}
	outside_runs = 0
	outside_faults = {}
	borders_done = 0
	borders_buried = 0
	borders_untried = 0
	seams_done = 0
	seams_ridden = 0
	sides_done = 0
	sides_ridden = 0
