extends RefCounted
## What a person does with the controls, one move at a time: roll to a place and do something there. Each call
## drives the rig until the move is over. Reads only what a player can see; presses only buttons.

const G := 9.81
const DT := 1.0 / 120.0
const S := SkaterSim.S

const FAST := SkaterSim.CRUISE_HARD - 0.05      # m/s: as fast as who pushes with the key held rolls on the flat (8.4 since play's step 2, 7.4 before)
const KERB_LO := 0.045                   # wheels go over less by themselves, ...
const KERB_HI := 0.20                    # ... and over more not at all
const WALKED := 2.3                      # m/s: slower than that he steps up it
const HOP_T := 0.65                      # a jump over one takes so long, down again and all

const FLICKS := [[0.0, 0.0], [1.0, 0.0], [0.0, -1.0], [0.0, 1.0], [-1.0, -1.0], [1.0, -1.0], [-1.0, 1.0], [1.0, 1.0]]
const STICKS := [[0.0, 0.0], [0.0, 0.0], [0.0, 1.0], [0.0, -1.0], [1.0, 0.0], [-1.0, 0.0], [0.8, 0.8], [-0.8, 0.8], [0.8, -0.8], [-0.8, -0.8]]
const GRABS := [[0.0, 0.0], [-1.0, 0.0], [0.0, 1.0], [0.0, -1.0], [0.8, 0.8], [-0.8, 0.8], [-0.8, -0.8], [0.8, -0.8]]

var rig
var sim: SkaterSim
var inp: SimInput
var places

# what has happened since the move began
var bailed := ""
var stumbled := false
var landed := {}
var locked := {}
var last_lock := 0                       # the obstacle he has locked on to last in this move
var leaned := false                      # ... for which he held the stick to it
var grind_over := {}
var popped := false
var aired := {}
var walled := {}
var wall_over := {}
var manned := false
var man_over := {}
var ticks := 0
var total_ticks := 0
var most := 1200
var trace := false
const KEEP_AT := 1.1
var keep_at := KEEP_AT                   # with so many seconds left of the line something is done on the way
var _flat_done := false
var _lock_now := false                   # LOCK goes down when the pop is let go
var _pushing := false
var _push_up := -99                      # when PUSH was let go last
var _push_was := false
var _let_go := false                     # the turn of this air has been let go
var _spin := 0.0                         # ... and what he turns in it: what there is time for
var _flick := -1                         # the flip that is to come in it
var _on_the_rise := 0.0                 # meet it this far (0..1) towards the top of the ollie, not coming down


func setup(r, pl) -> void:
	rig = r
	sim = r.sim
	inp = r.inp
	places = pl


func _clear() -> void:
	bailed = ""
	stumbled = false
	_pushing = false
	_let_go = false
	_forget()
	last_lock = 0
	leaned = false
	ticks = 0


func _forget() -> void:
	landed = {}
	locked = {}
	grind_over = {}
	popped = false
	aired = {}
	walled = {}
	wall_over = {}
	manned = false
	man_over = {}


## One tick. False when the move has to end here.
func _step() -> bool:
	if _push_was and not inp.push:
		_push_up = total_ticks
	_push_was = inp.push
	rig.step()
	ticks += 1
	total_ticks += 1
	if trace:
		print("%4d %s pos %s vel %s |%.2f| up %s in %.2f,%.2f,%d land_t %.2f %s" % [ticks, S.keys()[sim.state], sim.pos, sim.vel, sim.vel.length(), sim.up, inp.x, inp.y, inp.bits(), sim.land_t, rig.events.map(func(q): return q.e)])
	for e: Dictionary in rig.events:
		match e.e:
			"bail":
				bailed = e.why
			"stumble":
				stumbled = true
			"land":
				landed = e
			"lock":
				locked = e
				last_lock = int(e.get("group", 0))
			"grind_end":
				grind_over = e
			"pop":
				popped = true
			"air":
				aired = e
			"wall":
				walled = e
			"wall_end":
				wall_over = e
			"manual":
				manned = true
				man_over = {}
			"manual_end":
				man_over = e
	return bailed == "" and not stumbled and ticks < most and not rig.score.over


func _hands_off() -> void:
	inp.clear()
	_pushing = false


# ---- rolling ----------------------------------------------------------------------------------

## Steering that brings the board onto the line through p0 along h and keeps it there.
func line_x(p0: Vector3, h: Vector3) -> float:
	var rel := sim.pos - p0
	var r := h.cross(Vector3.UP)
	var lat := rel.x * r.x + rel.z * r.z
	var sp := sim.vel.length()
	var f := Vector3(sim.fwd.x, 0, sim.fwd.z)
	if f.length() < 0.15:
		return 0.0
	f = f.normalized()
	var hd := atan2(f.dot(r), f.dot(h))
	# where the board will head once the trucks have answered
	hd += deg_to_rad(120.0) * sim.steer * 0.05
	var look := clampf(0.34 * sp + 0.4, 1.0, 4.0)
	var des := clampf(atan2(-lat, look), -1.15, 1.15)
	return clampf(wrapf(des - hd, -PI, PI) * 2.6, -1.0, 1.0)


## Steering towards a point.
func point_x(p: Vector3) -> float:
	var rel := p - sim.pos
	rel.y = 0.0
	var f := Vector3(sim.fwd.x, 0, sim.fwd.z)
	if rel.length() < 0.2 or f.length() < 0.15:
		return 0.0
	var a := f.normalized().signed_angle_to(rel.normalized(), Vector3.UP)
	a += deg_to_rad(120.0) * sim.steer * 0.05
	return clampf(-a * 2.4, -1.0, 1.0)


func _pace(v: float) -> void:
	var sp := sim.vel.length()
	inp.y = 0.0
	# (PUSH is held until the speed is there, and not taken up again for a tenth of it)
	# (nor again within a tenth of a second and a bit of letting go, whatever it was let go for)
	inp.push = v > 6.05 and sp < (v if _pushing else v - 0.35) and (_pushing or total_ticks - _push_up > 14)
	_pushing = inp.push
	if sp > v + 1.0 and v < 7.0:
		inp.y = -1.0


## A trick on the flat on the way, so that the line stays open.
func _keep_open(D: float) -> void:
	if _flat_done or not rig.score.open or rig.score.patience > keep_at or sim.state != S.RIDE:
		return
	if D < sim.vel.length() * 1.7 or sim.up.y < 0.97 or sim.stumble_t > 0.0 or absf(sim.steer) > 0.35:
		return
	if _kerb(1.1) >= 0.0:
		return
	_flat_done = true
	_forget()
	inp.x = 0.0
	inp.push = false
	inp.y = 0.0
	var fl: Array = FLICKS[(sim.ticks / 7) % FLICKS.size()]
	inp.x = fl[0]
	inp.y = fl[1]
	inp.flip = true
	for k in 4:
		if not _step():
			return
	inp.flip = false
	inp.x = 0.0
	inp.y = 0.0
	for k in 150:
		if not _step() or not landed.is_empty():
			return


## Seconds until a kerb on his way that takes a jump or a crouch; -1: none within `secs`.
func _kerb(secs := 0.5) -> float:
	var sp := sim.vel.length()
	if sim.state != S.RIDE or sim.manual != 0 or sp < WALKED or sim.up.y < 0.85:
		return -1.0
	var h := sim.vel / sp
	var a := sim.pos + sim.up * 0.055
	var q: Dictionary = rig.w.ray(a, a + h * (sp * secs + 0.25))
	if q.is_empty() or absf(q.normal.dot(sim.up)) > 0.4 or q.normal.dot(h) > -0.12:
		return -1.0
	var p: Vector3 = q.position + h * 0.05
	var t: Dictionary = rig.w.ray(p + sim.up * 0.25, p - sim.up * 0.05)
	if t.is_empty() or t.normal.dot(sim.up) < 0.9:
		return -1.0
	var rise: float = (t.position - sim.pos).dot(sim.up)
	if rise < KERB_LO or rise > KERB_HI:
		return -1.0
	return maxf((q.position - sim.pos).dot(h) - 0.25, 0.0) / sp


## Is it time to press for the jump over it? (off the ground a fifth of a second before it; slowly, from deeper knees)
func _kerb_now() -> bool:
	var t := _kerb()
	return t >= 0.0 and t <= _hop_load() + 0.045 + 0.22


func _hop_load() -> float:
	return 0.03 if sim.vel.length() > 5.0 else 0.12


## A small jump, until the wheels are down again.
func _hop() -> bool:
	inp.push = false
	_pushing = false
	inp.y = 0.0
	inp.lock = false
	inp.pop = true
	for k in maxi(2, int(_hop_load() * 120.0)):
		if not _step():
			return false
	inp.pop = false
	for k in 30:
		if sim.state == S.AIR:
			break
		if not _step():
			return false
	inp.clear()
	for k in 240:
		if sim.state != S.AIR:
			break
		if not _step():
			return false
	return true


## Rolls along the line to E until `go` says so: go(D) with D the metres still to go. "" or why it did not work.
## Kerbs on the way are jumped over (not with `kerbs` false: one of them is what he is after); who is going to crouch for
## a jump when he is there (`crouch`) crouches before a kerb that comes just before that, and stays down.
func _approach(e: Dictionary, v: float, go: Callable, keep := true, kerbs := true, crouch := false) -> String:
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	_flat_done = not keep
	var lost := 0
	var t0 := ticks
	while true:
		var rel := E - sim.pos
		var D := rel.x * d.x + rel.z * d.z
		if sim.state == S.RIDE and sim.manual == 0:
			if go.call(D):
				return ""
			if D < 0.0:
				return "went past it"
			inp.x = line_x(E, d)
			inp.lock = false
			_pace(v)
			if kerbs and _kerb_now():
				if crouch and go.call(D - _speed_to(d) * HOP_T):
					return ""
				if not _hop():
					return "fell on the way"
				continue
			_keep_open(D - float(e.take))
			if bailed != "" or stumbled:
				return "fell on the way"
		elif sim.state == S.AIR:
			inp.clear()
		elif sim.state == S.BAIL:
			return "fell on the way"
		else:
			inp.clear()
		if sim.vel.length() < 0.6:
			lost += 1
			if lost > 90:
				return "came to a stop"
		if not _step():
			return "fell on the way" if bailed != "" or stumbled else "no time left"
		if ticks - t0 > 720:
			return "took too long"
	return ""


func _speed_to(d: Vector3) -> float:
	return maxf(sim.vel.x * d.x + sim.vel.z * d.z, 0.3)


## What is left of an ollie loaded for L seconds if it left now: seconds until the board is at height h above here.
## (the body leaves with its share of it; legs bring the board up and down under it, and on a ramp the jump is the ramp's)
func _pop_flight(L: float, h: float) -> float:
	var k := clampf(L / SkaterSim.LOAD_FULL, 0.0, 1.0)
	var v := lerpf(SkaterSim.POP_V_MIN, SkaterSim.POP_V_MAX, 1.0 - (1.0 - k) * (1.0 - k))
	var j := SkaterSim.jump_of(v, smoothstep(SkaterSim.RAMP_V0, SkaterSim.RAMP_V1, sim.vel.y))
	var vy := sim.vel.y + j.x * lerpf(1.0, sim.up.y, 0.45)
	if _on_the_rise > 0.0:
		# (he is highest when his body is, and legs have the board up most half way through theirs)
		return vy / G * _on_the_rise
	return SkaterSim.arc_down(vy, j.y, j.z, h)


## Seconds until the board comes down to height y (world), as he flies now, with what legs still have to give; -1: never.
func _down_in(y: float) -> float:
	return down_in(sim, y)


static func down_in(sim: SkaterSim, y: float) -> float:
	var on := sim.legs_t >= 0.0 and sim.legs_A > 0.0
	var lt := sim.legs_t if on else 0.0
	var T := sim.legs_T if on else 0.0
	var A := sim.legs_A if on else 0.0
	var vb := sim.vel.y - SkaterSim.legs_vel(lt, T, A) + G * lt
	var y0 := sim.pos.y - (vb * lt - 0.5 * G * lt * lt + SkaterSim.legs_up(lt, T, A))
	var at := SkaterSim.arc_down(vb, T, A, y - y0)
	return at - lt if at >= 0.0 else -1.0


## Load for L seconds so that the wheels leave the ground `lead` seconds (or metres: D) before E is reached.
func _ollie_at(e: Dictionary, v: float, L: float, to_h: float, keep := true) -> String:
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	var why := _approach(e, v, func(D: float) -> bool:
		var T := _pop_flight(L, to_h - sim.pos.y)
		if T < 0.0:
			return D < 2.0
		return D <= _speed_to(d) * (T + L + 0.045), keep, true, true)
	if why != "":
		return why
	_forget()
	inp.push = false
	inp.y = 0.0
	inp.pop = true
	var t0 := sim.time
	# (crouched before a kerb he stays down for longer)
	var most_t := 0.75 if _kerb() < 0.0 else 0.75 + HOP_T
	while true:
		inp.x = line_x(E, d)
		if not _step():
			return "fell while loading"
		if _hopping():
			continue
		if popped and sim.state == S.AIR:
			break                       # (held to the last moment, the jump comes by itself)
		if sim.state != S.RIDE:
			return "left the ground while loading"
		var rel := E - sim.pos
		var D := rel.x * d.x + rel.z * d.z
		var T := _pop_flight(maxf(sim.load_t, 0.02), to_h - sim.pos.y)
		if T < 0.0:
			if D < 0.3:
				return "too high for an ollie"
			continue
		if D <= _speed_to(d) * (T + 0.035) or sim.time - t0 > most_t:
			break
	inp.pop = false
	inp.x = 0.0
	inp.lock = _lock_now
	for k in 40:
		if _lock_now and _lean_to:
			inp.x = _lean(e, maxf(_pop_flight(maxf(sim.load_t, 0.02), to_h - sim.pos.y), 0.05))
		if not _step():
			return "fell while popping"
		if sim.state == S.AIR:
			return ""
	return "did not pop"


# ---- in the air -------------------------------------------------------------------------------

const BESIDE := 0.05                     # m: so far beside the edge he comes down, and he holds the stick to it ...
const BESIDE_MOST := 1.0                 # ... but not for one that is this far

## The stick that leans him to the edge he goes for, when he would come down beside it in `secs` (Nov 27: LOCK alone takes what he comes down on): +1 it is on his
## right, -1 on his left, 0 he comes down on it.
func _lean(e: Dictionary, secs: float) -> float:
	var poly := int(e.get("poly", -1))
	if poly < 0:
		return 0.0
	var to := lean_to(sim, poly, secs)
	leaned = leaned or to != 0.0
	return to


## ... the same for whoever asks, of edge `poly`.
static func lean_to(sim: SkaterSim, poly: int, secs: float) -> float:
	var v := Vector3(sim.vel.x, 0, sim.vel.z)
	if v.length() < 0.5:
		return 0.0
	var P: EdgeSet.Poly = sim.edges.polys[poly]
	var q := Vector3(sim.pos.x, 0, sim.pos.z) + v * secs
	var near := Vector3.INF
	for i in P.pts.size() - 1:
		var a := Vector3(P.pts[i].x, 0, P.pts[i].z)
		var b := Vector3(P.pts[i + 1].x, 0, P.pts[i + 1].z)
		var c := Geometry3D.get_closest_point_to_segment(q, a, b) if a.distance_to(b) > 0.001 else a
		if not near.is_finite() or c.distance_to(q) < near.distance_to(q):
			near = c
	var off := (near - q).dot(v.normalized().cross(Vector3.UP))
	return 0.0 if absf(off) < BESIDE or absf(off) > BESIDE_MOST else signf(off)


## Starts a trick: prm.flip (index into FLICKS, -1 none), prm.spin (degrees, sign = way), prm.grab (index, -1 none)
func _air_start(prm: Dictionary) -> void:
	_flick = int(prm.get("flip", -1))


## Seconds a flip takes at its fastest, caught before the wheels are down.
static func flip_secs(f: int) -> float:
	var fl: Array = FLICKS[f]
	return float(SkaterSim.FLIPS[SkaterSim.flick_for(fl[0], fl[1])].dur) / SkaterSim.FLICK_MAX + 0.10


## What of a spin can be turned in `left` seconds: TURN takes a seventh of a second to come to 470 degrees a second, and a
## fifth to stop; the last thirty degrees come by themselves.
static func spin_in(spin: float, left: float) -> float:
	var most := floorf(maxf((left - 0.115) * 470.0 + 30.0, 0.0) / 180.0) * 180.0
	return signf(spin) * minf(absf(spin), most)


## Going up a kerb, crouched: off the ground, and not from a jump of his own.
func _hopping() -> bool:
	return sim.state == S.AIR and sim.takeoff_kind == "hop"


## Hands in the air, every tick. `until`: seconds before touchdown at which everything is let go; `soon`: seconds until he
## is where he wants to be, if that is before the ground.
func _air_hands(prm: Dictionary, t: int, until := 0.26, soon := 99.0) -> void:
	var left: float = minf(sim.land_t, soon)
	# (one look at where it goes before anything is begun that takes time)
	if t == 2 and _flick >= 0:
		if left >= flip_secs(_flick):
			inp.x = FLICKS[_flick][0]
			inp.y = FLICKS[_flick][1]
			inp.flip = true
		_flick = -1
	if t == 5:
		inp.flip = false
		inp.x = 0.0
		inp.y = 0.0
	var spin := float(prm.get("spin", 0.0))
	if t == 0:
		_spin = 0.0
		_let_go = false
	if spin != 0.0 and t >= 2:
		if t == 2:
			_spin = spin_in(spin, left)
		var to_go := absf(_spin) - absf(sim.spin_total)
		# the turn stops over about a twelfth of a second; once let go it is let go
		var on := to_go > absf(sim.spin_v) * 0.09 and left > 0.10 and not _let_go
		_let_go = not on
		inp.right = on and _spin > 0.0
		inp.left = on and _spin < 0.0
	var g := int(prm.get("grab", -1))
	if g >= 0:
		if t >= 8 and sim.grab_id == "" and sim.flip_id == "" and left > until + 0.16 and not inp.grab:
			inp.x = GRABS[g][0]
			inp.y = GRABS[g][1]
			inp.grab = true
		elif inp.grab and left < until:
			inp.grab = false
		if t > 12 and t % 2 == 0 and int(prm.get("flip", -1)) < 0:
			inp.x = 0.0
			inp.y = 0.0


## Until wheels are down (or on something).
func _to_ground(prm: Dictionary, budget := 400) -> String:
	var t := 0
	while sim.state == S.AIR:
		_air_hands(prm, t)
		if not _step():
			return "fell: " + bailed if bailed != "" else ("stumbled" if stumbled else "no time left")
		t += 1
		if t > budget:
			return "never landed"
	inp.left = false
	inp.right = false
	inp.grab = false
	inp.flip = false
	_flick = -1
	return "" if bailed == "" and not stumbled else "fell: " + bailed


# ---- moves ------------------------------------------------------------------------------------

## Goes for an entry. {ok, why, got (spots credited)}. prm: v, load, flip, spin, grab, stick, ride, exit, side ...
func run(e: Dictionary, prm: Dictionary) -> Dictionary:
	_clear()
	_hands_off()
	var n0: int = rig.landed.size()
	var why := ""
	match e.how:
		"grind":
			why = _grind(e, prm)
		"pad":
			why = _pad(e, prm)
		"slappy":
			why = _slappy(e, prm)
		"lip":
			why = _lip(e, prm)
		"up":
			why = _up(e, prm)
		"wall":
			why = _wall(e, prm)
		"gap":
			why = _gap(e, prm)
		"over":
			why = _over(e, prm)
	_hands_off()
	if bailed == "" and not stumbled:
		for k in 4:
			if not _step():
				break
	var got: Array = []
	for q: Dictionary in rig.landed.slice(n0):
		if int(q.spot) != 0 and not got.has(int(q.spot)):
			got.append(int(q.spot))
	var there: bool = got.has(int(e.group))
	if e.has("gap"):
		# (a named gap is paid as the obstacle it goes over, and one that is listed for both ways as the first: it is one by its name)
		var gap := String(rig.w.meta.gaps[int(e.gap)].name)
		there = rig.landed.slice(n0).any(func(q): return rig.jumps(q.name, gap))
	var ok: bool = bailed == "" and not stumbled and there
	return {"ok": ok, "why": "" if ok else (why if why != "" else ("fell: " + bailed if bailed != "" else "landed, but not credited")), "got": got, "fell": bailed != "" or stumbled, "ticks": ticks, "new": rig.landed.size() - n0}


const WITH_THE_POP := 5.0                       # prm.early from here on: LOCK goes down with the jump
const STICK_T := 0.22                           # the stick says which grind it is to be, this long before
const NAMED_T := 0.06                           # ... and at the latest so long, when it has been held to the edge till then
var _lean_to := false                           # the stick is held to an edge beside him

func _grind(e: Dictionary, prm: Dictionary) -> String:
	var H: float = e.at.y
	_lock_now = float(prm.get("early", STICK_T)) >= WITH_THE_POP
	_lean_to = bool(prm.get("lean", true))
	var why := _ollie_at(e, prm.v, prm.load, H - 0.005)
	_lock_now = false
	_lean_to = false
	if why != "":
		return why
	return _fly_to_lock(e, prm)


## In the air, off to an edge: LOCK in time, then the grind.
func _fly_to_lock(e: Dictionary, prm: Dictionary) -> String:
	_air_start(prm)
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	var t := 0
	var st: Array = STICKS[int(prm.get("stick", 0))]
	while sim.state == S.AIR:
		var rel := E - sim.pos
		var D := rel.x * d.x + rel.z * d.z
		var eta := D / maxf(_speed_to(d), 0.5)
		# when does it come down to the edge?
		var fall: float = _down_in(E.y) if sim.vel.y > 0.0 or sim.pos.y > E.y else eta
		var soon := minf(maxf(eta, 0.0), fall if fall >= 0.0 else eta)
		_air_hands(prm, t, 0.26, soon)
		var early := float(prm.get("early", STICK_T))
		var free := sim.flip_id == "" or sim.flip_phase > 0.5
		if early >= WITH_THE_POP or soon < early and free:
			inp.lock = true
		if soon < minf(early, STICK_T) and free:
			inp.x = st[0]
			inp.y = st[1]
		if inp.lock and bool(prm.get("lean", true)) and (_flick < 0 and t > 5 or int(prm.get("flip", -1)) < 0) and inp.left == inp.right and not inp.grab:
			# (the stick to the edge while it is still beside where he comes down; what it names the grind by can wait till then)
			var lean := _lean(e, maxf(soon, 0.0)) if soon > NAMED_T else 0.0
			if lean != 0.0:
				inp.x = lean
			elif soon >= minf(early, STICK_T):
				inp.x = 0.0
		if not _step():
			return "fell: " + bailed if bailed != "" else "stumbled"
		t += 1
		if t > 300:
			return "never came down"
	inp.left = false
	inp.right = false
	inp.flip = false
	inp.grab = false
	if sim.state != S.GRIND:
		if sim.state == S.RIDE:
			inp.lock = false
			return "landed instead of locking"
		return "met something else"
	return _ride_edge(e, prm)


## Holds the balance as a person does from what is seen, until it is time to leave.
func balance() -> float:
	return -clampf(2.8 * sim.bal + 1.1 * sim.bal_v, -1.0, 1.0)


func _ride_edge(e: Dictionary, prm: Dictionary) -> String:
	inp.lock = true
	inp.y = 0.0
	var t := 0
	var exit: String = prm.get("exit", "end")
	var ride := float(prm.get("ride", 0.5))
	var out_load := 0.16
	_forget()
	while sim.state == S.GRIND:
		# (a grind carries on across joined edges, so which edge it is has to be looked at every tick)
		var P: EdgeSet.Poly = sim.edges.polys[sim.grind_poly]
		inp.x = balance() if t > 2 else 0.0
		if t == 2:
			inp.y = 0.0
		var left: float = 99.0 if P.closed else (P.length - sim.grind_s if sim.grind_dir > 0 else sim.grind_s)
		var near_end := left < sim.grind_v * (out_load + 0.05) + 0.1
		if exit == "relock" and sim.grind_len >= 0.62 and left > 1.6:
			# off it and straight back on
			inp.pop = true
			var q := 0
			while sim.state == S.GRIND and q < 12:
				inp.x = balance()
				if not _step():
					return "fell: " + bailed
				q += 1
			inp.pop = false
			inp.x = 0.0
			if sim.state == S.GRIND and not _step():
				return "fell: " + bailed
			while sim.state == S.AIR:
				inp.lock = true
				if not _step():
					return "fell: " + bailed if bailed != "" else "stumbled"
			if sim.state == S.GRIND:
				t = 0
				continue
			break
		if exit != "end" and exit != "relock" and (sim.grind_t > ride or near_end) and sim.grind_len >= 0.62:
			if exit == "flip" or exit == "flip_late":
				inp.x = FLICKS[int(prm.get("out_flip", 0))][0]
				inp.y = FLICKS[int(prm.get("out_flip", 0))][1]
				inp.flip = true
				if not _step():
					return "fell: " + bailed
				inp.lock = false
				break
			# pop out
			inp.pop = true
			var k := 0
			while sim.state == S.GRIND and k < int(out_load * 120.0):
				inp.x = balance()
				if not _step():
					return "fell: " + bailed
				k += 1
			inp.pop = false
			inp.x = float(prm.get("side", 0.0))
			if sim.state == S.GRIND and not _step():
				return "fell: " + bailed
			inp.lock = false
			inp.x = 0.0
			break
		if not _step():
			return "fell: " + bailed
		t += 1
		if t > 900:
			return "ground for ever"
	inp.lock = false
	if sim.state == S.GRIND:
		return "still on it"
	var prm2 := {"spin": prm.get("out_spin", 0.0)}
	if exit == "flip":
		prm2.flip = 0
	var w2 := _to_ground(prm2)
	if w2 != "":
		return w2
	return "" if bailed == "" else "fell: " + bailed


## Rolled into a low kerb with LOCK held.
func _slappy(e: Dictionary, prm: Dictionary) -> String:
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	var why := _approach(e, minf(float(prm.v), 6.4), func(D: float) -> bool: return D < 1.2, true, false)
	if why != "":
		return why
	_forget()
	inp.push = false
	inp.y = 0.0
	var st: Array = STICKS[int(prm.get("stick", 0))]
	var t := 0
	while sim.state == S.RIDE and t < 120:
		inp.lock = true
		var rel := E - sim.pos
		var D := rel.x * d.x + rel.z * d.z
		inp.x = line_x(E, d) if D > 0.4 else float(st[0])
		inp.y = float(st[1]) if D < 0.4 else 0.0
		if D < -2.5:
			break
		if not _step():
			return "fell: " + bailed if bailed != "" else "stumbled"
		t += 1
	if sim.state != S.GRIND:
		inp.lock = false
		return "rolled along it without locking"
	return _ride_edge(e, prm)


func _pad(e: Dictionary, prm: Dictionary) -> String:
	var why := _ollie_at(e, prm.v, prm.load, e.at.y)
	if why != "":
		return why
	_air_start(prm)
	var t := 0
	while sim.state == S.AIR:
		_air_hands(prm, t)
		if sim.vel.y < 0.0 and (sim.flip_id == "" or sim.flip_phase > 0.6) and sim.land_t < 0.16:
			inp.lock = true
			inp.x = 0.0
			inp.y = 1.0 if prm.get("nose", false) else 0.0
		if not _step():
			return "fell: " + bailed if bailed != "" else "stumbled"
		t += 1
		if t > 300:
			return "never came down"
	inp.left = false
	inp.right = false
	inp.grab = false
	inp.flip = false
	if sim.state == S.GRIND:
		return _ride_edge(e, prm)
	return _manual(prm, e)


## Already on one wheel pair (or about to be): keep it up for a while.
func _manual(prm: Dictionary, e := {}) -> String:
	var t := 0
	var dur := float(prm.get("dur", 0.6))
	while sim.state == S.RIDE:
		inp.x = line_x(e.at, e.d) * 0.5 if not e.is_empty() else 0.0
		if sim.manual != 0:
			var c := clampf(2.8 * sim.bal + 1.1 * sim.bal_v, -1.0, 1.0)
			inp.y = c if sim.manual == 1 else -c
		elif t > 6:
			inp.lock = false
			return "" if manned else "no manual"
		if sim.manual != 0 and sim.manual_t > dur:
			if prm.get("exit", "end") == "end":
				inp.lock = false
				inp.y = 0.0
				if not _step():
					return "fell"
				return ""
			inp.pop = true
			if sim.load_t > 0.14:
				inp.pop = false
		if not _step():
			return "fell: " + bailed if bailed != "" else "stumbled"
		t += 1
		if t > 500:
			inp.lock = false
			return ""
	inp.lock = false
	inp.pop = false
	inp.y = 0.0
	inp.x = 0.0
	if sim.state == S.AIR:
		return _to_ground({"flip": -1})
	return ""


## Up a transition to its coping. prm.do: air, pop, stall, grind, over
func _lip(e: Dictionary, prm: Dictionary) -> String:
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	var act: String = prm.get("do", "air")
	var why := _approach(e, prm.v, func(D: float) -> bool: return D < float(e.take) + 0.2 or sim.up.y < 0.95)
	if why != "":
		return why
	_forget()
	return _climb(e, prm, act)


func _climb(e: Dictionary, prm: Dictionary, act: String) -> String:
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	inp.push = false
	inp.y = 0.0
	inp.pop = false
	var L := float(prm.get("load", 0.25))
	var t := 0
	var loading := false
	var lost := 0
	while sim.state == S.RIDE:
		# heading on the slope: up it, slanted as the line was
		var u := (Vector3.UP - sim.up * sim.up.y)
		if u.length() > 0.15:
			var uh := u.normalized()
			var th := Vector3.UP.cross(sim.up)
			th = th.normalized() if th.length() > 0.05 else Vector3.ZERO
			var slide := d.dot(th)
			var want := (uh * sqrt(maxf(0.0, 1.0 - slide * slide)) + th * slide).normalized()
			var a := sim.fwd.signed_angle_to(want, sim.up)
			inp.x = clampf(-a * 2.0, -1.0, 1.0) if absf(a) < 1.4 else 0.0
		else:
			inp.x = line_x(E, d)
		var rem := E.y - sim.pos.y
		var eta := rem / maxf(sim.vel.y, 0.05) if sim.vel.y > 0.2 else 9.0
		if act == "pop" or act == "air_pop":
			if eta < L + 0.05 and sim.up.y < 0.97 and not loading:
				inp.pop = true
				loading = true
			if loading and eta < 0.045:
				inp.pop = false
		elif act == "stall" or act == "grind":
			inp.lock = eta < 0.22 and sim.up.y < 0.9
			if act == "stall" and inp.lock:
				var st: Array = STICKS[int(prm.get("stick", 0)) % 5]
				inp.x = st[0]
				inp.y = st[1]
		elif act == "over":
			inp.y = 1.0 if eta < 0.17 and sim.up.y < 0.95 else 0.0
		if not _step():
			return "fell: " + bailed if bailed != "" else "stumbled"
		t += 1
		if t > 20 and sim.up.y > 0.985 and sim.pos.y > E.y - 0.15 and sim.state == S.RIDE:
			inp.lock = false
			inp.pop = false
			inp.y = 0.0
			return "rolled over it"
		if sim.vel.y < -0.2 and t > 12:
			lost += 1
			if lost > 4:
				inp.lock = false
				inp.pop = false
				return "not enough speed for it"
		if t > 300:
			return "never got to the lip"
	inp.pop = false
	inp.y = 0.0
	if sim.state == S.GRIND:
		if sim.stall:
			return _stall(e, prm)
		return _ride_edge(e, prm)
	if sim.state == S.BAIL:
		return "fell: " + bailed
	if act == "grind" or act == "stall":
		# a little more time to come down on it
		var k := 0
		while sim.state == S.AIR and k < 30:
			inp.lock = true
			if not _step():
				return "fell: " + bailed
			k += 1
		if sim.state == S.GRIND:
			return _stall(e, prm) if sim.stall else _ride_edge(e, prm)
	inp.lock = false
	_air_start(prm)
	return _to_ground(prm)


func _stall(e: Dictionary, prm: Dictionary) -> String:
	inp.lock = true
	inp.pop = false
	inp.y = 0.0
	_forget()
	var hold := float(prm.get("dur", 0.6))
	var t := 0
	while sim.state == S.GRIND:
		inp.x = balance() if sim.grind_t > 0.1 else 0.0
		if sim.grind_t > hold:
			if prm.get("exit", "end") == "end":
				inp.lock = false
			elif prm.get("exit", "end") == "flip":
				inp.flip = true
				inp.x = FLICKS[int(prm.get("out_flip", 0))][0]
				inp.y = FLICKS[int(prm.get("out_flip", 0))][1]
			else:
				inp.pop = true
				if sim.load_t > 0.15:
					inp.pop = false
		if not _step():
			return "fell: " + bailed
		t += 1
		if t > 600:
			return "stalled for ever"
	inp.lock = false
	inp.pop = false
	inp.x = 0.0
	inp.y = 0.0
	return _to_ground({})


## Up any slope: out of its top, or a pop on it.
func _up(e: Dictionary, prm: Dictionary) -> String:
	var act: String = prm.get("do", "air")
	if act == "stall" or act == "grind":
		act = "air"
	var why := _approach(e, prm.v, func(D: float) -> bool: return D < float(e.take) + 0.1 or sim.up.y < 0.95)
	if why != "":
		return why
	_forget()
	return _climb(e, prm, act)


func _wall(e: Dictionary, prm: Dictionary) -> String:
	_on_the_rise = float(prm.get("rise", 0.9))
	var why := _ollie_at(e, prm.v, prm.load, e.from.y + 0.45)
	_on_the_rise = 0.0
	if why != "":
		return why
	var t := 0
	_forget()
	while sim.state == S.AIR and t < 130:
		inp.lock = t > 4
		if not _step():
			return "fell: " + bailed if bailed != "" else "stumbled"
		t += 1
	if sim.state != S.WALL:
		inp.lock = false
		if sim.state == S.AIR:
			return _to_ground({})
		return "did not take to the wall"
	t = 0
	var exit: String = prm.get("exit", "end")
	var ride := float(prm.get("ride", 0.4))
	inp.x = 0.0
	inp.y = 0.0
	while sim.state == S.WALL:
		inp.lock = true
		if exit != "end" and sim.wall_t > ride:
			inp.pop = true
			if sim.load_t > 0.08:
				inp.pop = false
		if not _step():
			return "fell: " + bailed
		t += 1
		if t > 240:
			break
	inp.lock = false
	inp.pop = false
	return _to_ground({"flip": -1})


func _gap(e: Dictionary, prm: Dictionary) -> String:
	var d: Vector3 = e.d
	var E: Vector3 = e.at
	var L := float(prm.load)
	# (how far before the edge he leaves the ground)
	var ahead := float(prm.get("ahead", 0.10))
	var why := _approach(e, prm.v, func(D: float) -> bool: return D <= _speed_to(d) * (L + 0.06) + 0.02 + ahead, true, true, true)
	if why != "":
		return why
	_forget()
	inp.push = false
	inp.y = 0.0
	inp.pop = true
	while sim.state == S.RIDE or _hopping():
		inp.x = line_x(E, d)
		var rel := E - sim.pos
		var D := rel.x * d.x + rel.z * d.z
		if D <= _speed_to(d) * 0.045 + ahead and sim.load_t > 0.03 and sim.state == S.RIDE:
			break
		if not _step():
			return "fell while loading"
	inp.pop = false
	inp.x = 0.0
	for k in 40:
		if sim.state == S.AIR:
			break
		if not _step():
			return "fell while popping"
	if sim.state != S.AIR:
		return "did not pop"
	_air_start(prm)
	return _to_ground(prm)


## Over something, highest over the middle of it.
func _over(e: Dictionary, prm: Dictionary) -> String:
	_on_the_rise = float(prm.get("rise", 1.0))
	var why := _ollie_at(e, prm.v, prm.load, e.at.y)
	_on_the_rise = 0.0
	if why != "":
		return why
	_air_start(prm)
	return _to_ground(prm)


# ---- moves without an obstacle ------------------------------------------------------------------

## Something on the flat: prm.do: ollie, flip, spin, manual, nose, revert, slide
## What has been done when it is over, whatever the game pays for it (since Nov 27 it tells of nothing under ten points).
const DONE := ["land", "manual_end", "revert_end", "slide_end"]

func _done() -> int:
	var n := 0
	for e: String in DONE:
		n += int(rig.did.get(e, 0))
	return n


func flat(prm: Dictionary) -> Dictionary:
	_clear()
	_hands_off()
	var n0: int = rig.landed.size()
	var d0 := _done()
	var act: String = prm.get("do", "flip")
	var why := ""
	if sim.state != S.RIDE:
		why = _to_ground({})
	if why == "":
		match act:
			"ollie", "spin", "grab":
				inp.pop = true
				for k in int(float(prm.get("load", 0.3)) * 120.0):
					if not _step():
						break
				inp.pop = false
				for k in 30:
					if sim.state == S.AIR or not _step():
						break
				if sim.state == S.AIR:
					if prm.get("both", false):
						_air_start(prm)
					why = _to_ground(prm)
			"flip":
				# (on the ground FLIP jumps by itself)
				var fl: Array = FLICKS[maxi(int(prm.get("flip", 0)), 0)]
				inp.x = fl[0]
				inp.y = fl[1]
				inp.flip = true
				for k in 4:
					if not _step():
						break
				inp.flip = false
				inp.x = 0.0
				inp.y = 0.0
				for k in 40:
					if sim.state == S.AIR or not _step():
						break
				why = _to_ground({"spin": prm.get("spin", 0.0)})
			"manual", "nose":
				inp.lock = true
				inp.y = 1.0 if act == "nose" else 0.0
				if _step():
					why = _manual(prm)
			"nollie":
				inp.pop = true
				inp.y = 1.0
				for k in int(float(prm.get("load", 0.3)) * 120.0):
					if not _step():
						break
				inp.pop = false
				for k in 30:
					if sim.state == S.AIR or not _step():
						break
				inp.y = 0.0
				if sim.state == S.AIR:
					_air_start(prm)
					why = _to_ground(prm)
			"flatland":
				# manual, out of it with a flip, into the next manual, and so on
				inp.lock = true
				if _step():
					why = _flatland(prm)
			"revert":
				inp.left = prm.get("side", 1.0) < 0.0
				inp.right = not inp.left
				for k in 6:
					if not _step():
						break
				inp.left = false
				inp.right = false
				for k in 50:
					if not _step():
						break
			"slide":
				inp.left = prm.get("side", 1.0) < 0.0
				inp.right = not inp.left
				for k in 60:
					if not _step():
						break
				inp.left = false
				inp.right = false
				for k in 30:
					if not _step():
						break
	_hands_off()
	if bailed == "" and not stumbled:
		_step()
	return {"ok": bailed == "" and not stumbled and _done() > d0, "why": why, "fell": bailed != "" or stumbled, "ticks": ticks, "got": [], "new": rig.landed.size() - n0}


func _flatland(prm: Dictionary) -> String:
	for k in int(prm.get("times", 4)):
		var t := 0
		while sim.state == S.RIDE:
			inp.x = 0.0
			if sim.manual != 0:
				var c := clampf(2.8 * sim.bal + 1.1 * sim.bal_v, -1.0, 1.0)
				inp.y = c if sim.manual == 1 else -c
			elif t > 8:
				return "no manual"
			inp.lock = true
			if sim.manual != 0 and sim.manual_t > float(prm.get("dur", 0.35)):
				inp.pop = true
				if sim.load_t > 0.16:
					inp.pop = false
			if not _step():
				return "fell: " + bailed
			t += 1
			if t > 300:
				return "never left it"
		inp.pop = false
		inp.y = 0.0
		var fl: Array = FLICKS[int(prm.get("flip", 0)) if int(prm.get("flip", 0)) >= 0 else 0]
		inp.x = fl[0]
		inp.y = fl[1]
		inp.flip = true
		for q in 4:
			if sim.state == S.AIR and not _step():
				return "fell: " + bailed
		inp.flip = false
		inp.x = 0.0
		inp.y = 0.0
		while sim.state == S.AIR:
			inp.lock = sim.vel.y < 0.0 and sim.land_t < 0.16
			if not _step():
				return "fell: " + bailed if bailed != "" else "stumbled"
	inp.lock = false
	return ""


## Rolls towards a point for at most `secs`.
func go_to(p: Vector3, v := 6.4, secs := 3.0, reach := 1.2) -> Dictionary:
	_clear()
	_hands_off()
	var t0 := sim.time
	while sim.time - t0 < secs:
		if sim.state == S.RIDE:
			inp.x = point_x(p)
			_pace(v)
			if Vector2(p.x - sim.pos.x, p.z - sim.pos.z).length() < reach:
				break
			if _kerb_now():
				if not _hop():
					break
				continue
		else:
			inp.clear()
		if not _step():
			break
	_hands_off()
	return {"ok": bailed == "" and not stumbled, "fell": bailed != "" or stumbled, "ticks": ticks, "new": 0, "got": [], "why": ""}


# ---- dice -----------------------------------------------------------------------------------------

## A way to do an entry, drawn at random.
static func draw(e: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var prm := {"v": [5.6, 6.2, 7.2, FAST][rng.randi() % 4], "flip": -1, "spin": 0.0, "grab": -1, "stick": rng.randi() % STICKS.size(), "exit": ["end", "end", "pop", "pop", "flip"][rng.randi() % 5], "ride": rng.randf_range(0.2, 0.9), "side": [0.0, 0.7, -0.7][rng.randi() % 3], "out_flip": rng.randi() % FLICKS.size(), "dur": rng.randf_range(0.4, 1.1), "nose": rng.randf() < 0.35, "out_spin": 0.0}
	var need := 0.0
	var h := float(e.get("h", 0.0))
	# load that clears it: apex a hand above the edge
	var vy := sqrt(maxf(2.0 * G * maxf(h + 0.12, 0.05), 6.8))
	var pw := clampf((vy - SkaterSim.POP_V_MIN) / (SkaterSim.POP_V_MAX - SkaterSim.POP_V_MIN), 0.0, 1.0)
	need = SkaterSim.LOAD_FULL * (1.0 - sqrt(1.0 - pw))
	prm.load = clampf(rng.randf_range(need, 0.46), 0.08, 0.46)
	match e.how:
		"grind":
			# LOCK with the jump, or on the way, or as late as it goes
			prm.early = [9.0, 9.0, 9.0, 0.40, 0.22][rng.randi() % 5]
			if rng.randf() < 0.30:
				prm.flip = rng.randi() % FLICKS.size()
				prm.load = maxf(prm.load, 0.36)
			elif rng.randf() < 0.15:
				prm.spin = [180.0, -180.0][rng.randi() % 2]
				prm.load = maxf(prm.load, 0.34)
			if rng.randf() < 0.15:
				prm.out_spin = [180.0, -180.0][rng.randi() % 2]
		"lip":
			prm.v = [6.4, 7.4, FAST, FAST][rng.randi() % 4]
			prm.do = ["air", "pop", "stall", "grind", "over"][rng.randi() % 5]
			if absf(e.yaw) > 40.0 and prm.do == "stall":
				prm.do = "grind"
		"up":
			prm.v = [6.4, 7.4, FAST, FAST][rng.randi() % 4]
			prm.do = ["air", "air", "pop", "over"][rng.randi() % 4]
		"wall":
			prm.rise = rng.randf_range(0.6, 1.1)
			prm.load = rng.randf_range(0.2, 0.44)
		"gap":
			prm.v = [6.2, 7.4, FAST][rng.randi() % 3]
			prm.load = rng.randf_range(0.25, 0.46)
			# at the last moment, or with room to spare
			prm.ahead = [0.10, 0.4, 0.7, 1.0][rng.randi() % 4]
		"over":
			prm.v = [5.8, 6.4, 7.0][rng.randi() % 3]
			prm.rise = rng.randf_range(0.8, 1.15)
			# (there has to be time to do something in it)
			prm.load = maxf(prm.load, rng.randf_range(0.22, 0.44))
	if e.how in ["lip", "up", "gap", "pad", "over"] and not (prm.get("do", "") in ["stall", "grind"]):
		# (a jump in which nothing is done is worth nothing and is no gap)
		var q := rng.randf() * (1.0 if e.how == "pad" else (0.65 if e.how in ["gap", "over"] else 0.75))
		if q < 0.3:
			prm.flip = rng.randi() % FLICKS.size()
		elif q < 0.5:
			prm.grab = rng.randi() % GRABS.size()
		elif q < 0.65:
			prm.spin = [180.0, -180.0, 360.0, -360.0][rng.randi() % 4]
	return prm
