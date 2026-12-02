extends "res://tests/prove/lib/skills.gd"
## The provers' moves (prove/lib/skills.gd) made by hands that are only human (hands.gd): whatever is pressed is decided
## hands.LEAD ticks before, balance is kept by what could be seen of it 0.15 s ago, and moves run into one another: a landing
## into a manual, the manual to the next pop, a flip on the way, legs that pump all the way up a wall, a wall left for a ledge.
##
## prm (all of it is kept in the plan of a run, so that a move can be made again): v, load, flip, spin, grab, stick, early,
##   ride, exit (end, pop, flip), out_flip, out_spin, side, dur, nose, do (of a lip), rise, ahead  as in skills.gd, and
##   way        what is done on the way there: "", flip, manual, nose
##   room       seconds of way that are left when that flip is popped, at least
##   way_flip   which
##   land       what it is landed into: "", manual, nose
##   pump       crouched from where the wall begins (lip, up)
##   wind       shoulders wound up before a spin off the flat
##   then       off a wall: lock (on to what is beside it)
##   lean       (a grind) the stick is held to the edge when he would come down beside it (yes, when nothing is said)
##   hold_to    s before wheels are down at which a grab is let go (0.26 when nothing is said)
##   fakie      (off a wall, no turn) the back is held from just before the lip to the top: down to fakie, not nose first
##   again      s of a grind after which it is popped, LOCK still down, and the same edge taken again in another way: again_flip, again_stick

const Hands := preload("res://tests/director/lib/hands.gd")
const LEAD := Hands.LEAD / 120.0

const LEAN_FROM := 0.04           # m: so far beside the edge he comes down, and the stick is held to it ...
const LEAN_TO := 0.95             # ... but not for one that is this far
const NAME_AT := 0.08             # s before he is there: then the stick says which grind it is to be, at the latest

var cur := {}
var hand: Hands
var leans := false                # ... as he pops
var patience := 320               # ticks: a way onto something that takes longer is let be (and 210 more when something is done on it)
var _way_done := false
var _carry := {}                  # [poly, way] -> does the grind go on into another edge


func setup_director(r, pl) -> void:
	setup(r, pl)
	inp = r.want
	hand = r.hand


# ---- balance ----------------------------------------------------------------------------------

func balance() -> float:
	var s: Vector2 = rig.seen_bal()
	return -clampf(2.8 * s.x + 1.15 * s.y, -1.0, 1.0)


func _hold_manual(steer: float) -> void:
	inp.lock = true
	inp.push = false
	inp.x = clampf(steer, -1.0, 1.0)
	var s: Vector2 = rig.seen_bal()
	var c := clampf(2.8 * s.x + 1.15 * s.y, -1.0, 1.0)
	inp.y = c if sim.manual == 1 else -c


# ---- rolling ----------------------------------------------------------------------------------

## Rolls along the line to E until go(D) says so; a manual that is on is held, and what is to be done on the way is done.
func _approach(e: Dictionary, v: float, go_: Callable, keep := true, kerbs := true, crouch := false) -> String:
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	_flat_done = not keep
	_way_done = false
	var way: String = cur.get("way", "")
	var lost := 0
	var t0 := ticks
	var asked_man := false
	while true:
		var rel := E - sim.pos
		var D := rel.x * d.x + rel.z * d.z
		var left := D - float(e.take)
		if sim.state == S.RIDE:
			if go_.call(D):
				return ""
			if D < 0.0:
				return "went past it"
			if sim.manual != 0:
				asked_man = false
				_hold_manual(line_x(E, d) * 1.4)
				if kerbs and _kerb() >= 0.0 and _kerb() < 0.35:
					inp.lock = false
			else:
				if asked_man:
					inp.lock = left > 0.5
					inp.x = line_x(E, d)
					inp.y = 0.7 if way == "nose" else 0.0
					if not inp.lock:
						asked_man = false
				else:
					inp.lock = false
					inp.x = line_x(E, d)
					_pace(v)
				if kerbs and _kerb_now():
					if crouch and go_.call(D - _speed_to(d) * HOP_T):
						return ""
					if not _hop():
						return "fell on the way"
					continue
				if not _way_done and way != "" and sim.up.y > 0.975 and sim.stumble_t <= 0.0 and absf(sim.steer) < 0.45 and _kerb(1.2) < 0.0 and sim.vel.length() > 3.0:
					if way == "flip" and left > sim.vel.length() * 1.75 and absf(_off_line(E, d)) < 0.9:
						_way_done = true
						if not _flip_on_the_way(int(cur.get("way_flip", 0))):
							return "fell on the way"
						continue
					if way in ["manual", "nose"] and left < sim.vel.length() * 2.6 and left > sim.vel.length() * 0.7 and absf(_off_line(E, d)) < 0.5 and absf(_heading_off(d)) < 0.22:
						_way_done = true
						asked_man = true
				if not asked_man:
					_keep_open(left)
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
			if lost > 60:
				return "came to a stop"
		if not _step():
			return "fell on the way" if bailed != "" or stumbled else "no time left"
		if ticks - t0 > patience + (210 if _way_done else 0):
			return "took too long"
	return ""


## As fast as that by his own foot. (The provers' hands remember when they let go of PUSH last; here a move begins from a saved state, and what it does may only go by that: a person's
## pause between two presses is in hands.gd, REST.)
func _pace(v: float) -> void:
	var sp := sim.vel.length()
	inp.y = 0.0
	inp.push = v > 6.05 and sp < (v if _pushing else v - 0.35)
	_pushing = inp.push
	if sp > v + 1.0 and v < 7.0:
		inp.y = -1.0


## How far to the side of the line he is (m), and how far off its heading (rad).
func _off_line(E: Vector3, d: Vector3) -> float:
	var rel := sim.pos - E
	var r := d.cross(Vector3.UP)
	return rel.x * r.x + rel.z * r.z


func _heading_off(d: Vector3) -> float:
	var f := Vector3(sim.fwd.x, 0, sim.fwd.z)
	return 9.0 if f.length() < 0.1 else f.normalized().signed_angle_to(d, Vector3.UP)


## A flip on the flat, popped from the knees.
func _flip_on_the_way(f: int) -> bool:
	inp.push = false
	_pushing = false
	inp.y = 0.0
	inp.x = 0.0
	inp.pop = true
	for k in 26:
		if not _step():
			return false
		if sim.state != S.RIDE:
			break
	inp.pop = false
	for k in 40:
		if sim.state == S.AIR:
			break
		if not _step():
			return false
	if sim.state != S.AIR:
		return sim.state == S.RIDE
	return _to_ground({"flip": f, "spin": 0.0}) == ""


## A loaded ollie that leaves the ground in time to come down on E; out of a manual too.
func _ollie_at(e: Dictionary, v: float, L: float, to_h: float, keep := true) -> String:
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	var why := _approach(e, v, func(D: float) -> bool:
		var T := _pop_flight(L, to_h - sim.pos.y)
		if T < 0.0:
			return D < 2.0
		return D <= _speed_to(d) * (T + L + 0.045 + LEAD), keep, true, true)
	if why != "":
		return why
	_forget()
	inp.push = false
	if sim.manual == 0:
		inp.y = 0.0
	inp.pop = true
	var t0 := sim.time
	var wind := float(cur.get("spin", 0.0)) if cur.get("wind", false) else 0.0
	var most_t := 0.80 if _kerb() < 0.0 else 0.80 + HOP_T
	while true:
		if sim.manual != 0:
			_hold_manual(line_x(E, d) * 1.2)
		else:
			inp.lock = false
			inp.x = line_x(E, d)
			if wind != 0.0 and sim.load_t > 0.02:
				inp.right = wind > 0.0
				inp.left = wind < 0.0
		if not _step():
			return "fell while loading"
		if _hopping():
			continue
		if popped and sim.state == S.AIR:
			break
		if sim.state != S.RIDE:
			return "left the ground while loading"
		var rel := E - sim.pos
		var D := rel.x * d.x + rel.z * d.z
		var T := _pop_flight(maxf(sim.load_t + LEAD, 0.02), to_h - sim.pos.y)
		if T < 0.0:
			if D < 0.3:
				return "too high for an ollie"
			continue
		if D <= _speed_to(d) * (T + 0.030 + LEAD) or sim.time - t0 > most_t:
			break
	inp.pop = false
	inp.x = 0.0
	inp.y = 0.0
	inp.lock = _lock_now
	for k in 46:
		if leans:
			inp.x = _beside(e, maxf(_pop_flight(maxf(sim.load_t, 0.02), to_h - sim.pos.y), 0.05))
		if not _step():
			return "fell while popping"
		if sim.state == S.AIR:
			return ""
	return "did not pop"


## The stick that leans him to the edge he goes for when he would come down beside it in `secs`: 1 it is on his right, -1 on his left, 0 he comes down on it.
## (As the provers' hands do it, skills.gd of wt/prover 47c596b.)
func _beside(e: Dictionary, secs: float) -> float:
	var poly := int(e.get("poly", -1))
	var v := Vector3(sim.vel.x, 0, sim.vel.z)
	if poly < 0 or v.length() < 0.5:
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
	return 0.0 if absf(off) < LEAN_FROM or absf(off) > LEAN_TO else signf(off)


# ---- in the air -------------------------------------------------------------------------------

func _air_hands(prm: Dictionary, t: int, until := 0.26, soon := 99.0) -> void:
	var left: float = minf(sim.land_t, soon)
	if soon > 90.0:
		until = float(prm.get("hold_to", until))
	if t == 1 and _flick >= 0:
		if left >= flip_secs(_flick) + LEAD:
			inp.x = FLICKS[_flick][0]
			inp.y = FLICKS[_flick][1]
			inp.flip = true
		_flick = -1
	if t == 9:
		inp.flip = false
		inp.x = 0.0
		inp.y = 0.0
	var spin := float(prm.get("spin", 0.0))
	if t == 0:
		_spin = 0.0
		_let_go = false
	if spin != 0.0 and t >= 1:
		if t == 1:
			_spin = spin_in(spin, left - 0.02 + (0.09 if cur.get("wind", false) else 0.0))
		var to_go := absf(_spin) - absf(sim.spin_total)
		var on := to_go > absf(sim.spin_v) * (0.09 + LEAD) and left > 0.10 + LEAD and not _let_go
		_let_go = not on
		inp.right = on and _spin > 0.0
		inp.left = on and _spin < 0.0
	var g := int(prm.get("grab", -1))
	if g >= 0:
		if t >= (3 if int(prm.get("flip", -1)) < 0 else 8) and sim.grab_id == "" and (sim.flip_id == "" or sim.flip_phase > 0.9) and left > maxf(until, 0.26) + 0.20 + LEAD and not inp.grab:
			inp.x = GRABS[g][0]
			inp.y = GRABS[g][1]
			inp.grab = true
		elif inp.grab and left < until + LEAD:
			inp.grab = false
		if t > 24 and t % 2 == 0 and int(prm.get("flip", -1)) < 0:
			inp.x = 0.0
			inp.y = 0.0
	if prm.get("fakie", false):
		inp.y = -1.0 if sim.vel.y > 0.0 else (0.0 if sim.grab_id != "" or g < 0 else inp.y)


## Until wheels are down (or on something); into a manual, if that is what it is landed into.
func _to_ground(prm: Dictionary, budget := 420) -> String:
	var t := 0
	var land: String = prm.get("land", "")
	var asked := false
	while sim.state == S.AIR:
		_air_hands(prm, t)
		if land != "" and sim.land_known and sim.land_n.y > 0.93 and sim.land_t < 0.15 + LEAD and sim.vel.y < 0.0 and (sim.flip_id == "" or sim.flip_phase > 0.75) and not inp.grab:
			asked = true
		if asked:
			inp.lock = true
			inp.x = 0.0
			inp.y = 0.8 if land == "nose" else 0.0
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
	if asked and sim.state == S.RIDE:
		for k in 14:
			if sim.manual != 0:
				break
			inp.lock = true
			inp.x = 0.0
			inp.y = 0.8 if land == "nose" else 0.0
			if not _step():
				return "fell: " + bailed if bailed != "" else "stumbled"
		if sim.manual == 0:
			inp.lock = false
			inp.y = 0.0
	return "" if bailed == "" and not stumbled else "fell: " + bailed


# ---- moves ------------------------------------------------------------------------------------

## Goes for an entry. {ok, why, got, fell, ticks, new}
func go(e: Dictionary, prm: Dictionary) -> Dictionary:
	_clear()
	cur = prm
	inp.clear()
	if sim.manual != 0:
		inp.lock = true
	_pushing = false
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
	return _finish(n0, why, int(e.group))


func _finish(n0: int, why: String, group := 0, did_ := false) -> Dictionary:
	if bailed == "" and not stumbled:
		_settle()
	var got: Array = []
	for q: Dictionary in rig.landed.slice(n0):
		if int(q.on) != 0 and not got.has(int(q.on)):
			got.append(int(q.on))
		if int(q.spot) != 0 and not got.has(int(q.spot)):
			got.append(int(q.spot))
	var fell_: bool = bailed != "" or stumbled
	# (on plain ground it has been done when it has been done, whatever the game pays for it: under ten points it tells nothing)
	var ok: bool = not fell_ and (group == 0 and (rig.landed.size() > n0 or did_) or got.has(group))
	if stumbled:
		why = "stumbled: " + String(rig.stumble_why)
	return {"ok": ok, "why": "" if ok else (why if why != "" else ("fell: " + bailed if bailed != "" else "landed, but not credited")), "got": got, "fell": fell_, "ticks": ticks, "new": rig.landed.size() - n0}


## The hands come to rest (a manual that is on is held), so that the next move can begin from here.
func _settle() -> void:
	if sim.manual != 0:
		for k in 4:
			_hold_manual(0.0)
			if not _step():
				return
		return
	inp.clear()
	_pushing = false
	for k in 5:
		if not _step():
			return


func _grind(e: Dictionary, prm: Dictionary) -> String:
	var H: float = e.at.y
	_lock_now = float(prm.get("early", STICK_T)) >= WITH_THE_POP
	leans = bool(prm.get("lean", true)) and int(prm.get("flip", -1)) < 0
	var why := _ollie_at(e, prm.v, prm.load, H - 0.005)
	_lock_now = false
	leans = false
	if why != "":
		return why
	return _fly_to_lock(e, prm)


func _fly_to_lock(e: Dictionary, prm: Dictionary) -> String:
	_air_start(prm)
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	var t := 0
	var st: Array = STICKS[int(prm.get("stick", 0))]
	var early := float(prm.get("early", STICK_T))
	while sim.state == S.AIR:
		var rel := E - sim.pos
		var D := rel.x * d.x + rel.z * d.z
		var eta := D / maxf(_speed_to(d), 0.5)
		var fall: float = _down_in(E.y) if sim.vel.y > 0.0 or sim.pos.y > E.y else eta
		var soon := minf(maxf(eta, 0.0), fall if fall >= 0.0 else eta)
		_air_hands(prm, t, 0.26, soon)
		var free := sim.flip_id == "" or sim.flip_phase > 0.45
		if early >= WITH_THE_POP or soon < early + LEAD and free:
			inp.lock = true
		if soon < minf(early, STICK_T) + LEAD and free and t > 9:
			inp.x = st[0]
			inp.y = st[1]
		if bool(prm.get("lean", true)) and (t > 9 or int(prm.get("flip", -1)) < 0) and not inp.grab:
			# (the stick to the edge while it is beside where he comes down; what it names the grind by can wait till then)
			var lean := _beside(e, maxf(soon, 0.0)) if soon > NAME_AT + LEAD else 0.0
			if lean != 0.0:
				inp.lock = true
				inp.x = lean
			elif soon >= minf(early, STICK_T) + LEAD and t > 9:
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


## Does this grind go on into another edge where this one ends?
func _goes_on(P: EdgeSet.Poly, dirn: int) -> bool:
	var key := Vector2i(P.id, dirn)
	if _carry.has(key):
		return _carry[key]
	var at: Array = sim.edges.at(P.id, P.length if dirn > 0 else 0.0)
	var end: Vector3 = at[0]
	var t: Vector3 = Vector3(at[1]) * dirn
	var yes := false
	for Q: EdgeSet.Poly in sim.edges.polys:
		if Q.id == P.id:
			continue
		for sg: int in [1, -1]:
			var b: Array = sim.edges.at(Q.id, 0.0 if sg > 0 else Q.length)
			if end.distance_to(b[0]) < 0.07 and t.angle_to(Vector3(b[1]) * sg) < deg_to_rad(38.0):
				yes = true
	_carry[key] = yes
	return yes


func _ride_edge(_e: Dictionary, prm: Dictionary) -> String:
	inp.lock = true
	inp.y = 0.0
	var t := 0
	var exit: String = prm.get("exit", "end")
	var ride := float(prm.get("ride", 9.0))
	var out_load := 0.16
	var again := float(prm.get("again", 0.0))
	_forget()
	while sim.state == S.GRIND:
		var P: EdgeSet.Poly = sim.edges.polys[sim.grind_poly]
		inp.x = balance() if sim.grind_t > 0.2 else 0.0
		if t == 8:
			inp.y = 0.0
		var left: float = 99.0 if P.closed or _goes_on(P, sim.grind_dir) else (P.length - sim.grind_s if sim.grind_dir > 0 else sim.grind_s)
		var near_end := left < sim.grind_v * ((out_load + 0.06 if exit == "pop" else 0.10) + LEAD) + 0.1
		if again > 0.0 and sim.grind_t > again and sim.grind_len >= 0.62 and left > sim.grind_v * 1.1 + 1.0:
			again = 0.0
			var w3 := _retake(prm)
			if w3 != "":
				return w3
			if sim.state != S.GRIND:
				break
			t = 0
			inp.y = 0.0
			continue
		if exit in ["pop", "flip"] and (sim.grind_t > ride or near_end) and sim.grind_len >= 0.62:
			if exit == "flip":
				inp.x = FLICKS[int(prm.get("out_flip", 0))][0]
				inp.y = FLICKS[int(prm.get("out_flip", 0))][1]
				inp.flip = true
				for k in 30:
					if not _step():
						return "fell: " + bailed
					if sim.state != S.GRIND:
						break
				inp.lock = false
				inp.flip = false
				inp.x = 0.0
				inp.y = 0.0
				break
			inp.pop = true
			var k := 0
			while sim.state == S.GRIND and k < int(out_load * 120.0):
				inp.x = balance()
				if not _step():
					return "fell: " + bailed
				k += 1
			inp.pop = false
			var side := float(prm.get("side", 0.0))
			if side != 0.0:
				hand.keep(side, 0.0, Hands.LEAD + 3)
			for q in 20:
				if sim.state != S.GRIND:
					break
				inp.x = balance() if side == 0.0 else side
				if not _step():
					return "fell: " + bailed
			inp.lock = false
			inp.x = 0.0
			break
		if not _step():
			return "fell: " + bailed
		t += 1
		if t > 1400:
			return "ground for ever"
	inp.lock = false
	inp.x = 0.0
	if sim.state == S.GRIND:
		return "still on it"
	var w2 := _to_ground({"spin": prm.get("out_spin", 0.0) if exit != "end" else 0.0, "land": prm.get("land", "")})
	if w2 != "":
		return w2
	return "" if bailed == "" else "fell: " + bailed


## Up out of a grind with LOCK held, a flip (or none), and down on the same edge in another way.
func _retake(prm: Dictionary) -> String:
	var f := int(prm.get("again_flip", -1))
	inp.pop = true
	var k := 0
	while sim.state == S.GRIND and k < 22:
		inp.x = balance()
		if not _step():
			return "fell: " + bailed
		k += 1
	inp.pop = false
	inp.x = 0.0
	for q in 20:
		if sim.state != S.GRIND:
			break
		if not _step():
			return "fell: " + bailed
	if sim.state != S.AIR:
		return "fell: " + bailed if bailed != "" else "still on it"
	var st: Array = STICKS[int(prm.get("again_stick", 0))]
	var t := 0
	_flick = f
	while sim.state == S.AIR and t < 140:
		inp.lock = true
		if t == 1 and _flick >= 0:
			inp.x = FLICKS[_flick][0]
			inp.y = FLICKS[_flick][1]
			inp.flip = true
			_flick = -1
		elif t == 9:
			inp.flip = false
			inp.x = 0.0
			inp.y = 0.0
		elif t > 16 and sim.vel.y < 0.0 and (sim.flip_id == "" or sim.flip_phase > 0.5):
			inp.x = st[0]
			inp.y = st[1]
		if not _step():
			return "fell: " + bailed if bailed != "" else "stumbled"
		t += 1
	inp.flip = false
	inp.x = 0.0
	_flick = -1
	if sim.state == S.AIR:
		return "never came down"
	return "" if bailed == "" else "fell: " + bailed


func _slappy(e: Dictionary, prm: Dictionary) -> String:
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	var why := _approach(e, minf(float(prm.v), 6.4), func(D: float) -> bool: return D < 1.4, true, false)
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
	var dur := float(prm.get("dur", 0.6))
	while sim.state == S.AIR:
		_air_hands(prm, t)
		if dur > 0.0 and sim.vel.y < 0.0 and (sim.flip_id == "" or sim.flip_phase > 0.6) and sim.land_t < 0.15 + LEAD:
			inp.lock = true
			inp.x = 0.0
			inp.y = 0.8 if prm.get("nose", false) else 0.0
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
	if dur <= 0.0:
		return ""
	return _manual(prm, e)


func _manual(prm: Dictionary, e := {}) -> String:
	var t := 0
	var dur := float(prm.get("dur", 0.6))
	var exit: String = prm.get("exit", "end")
	var flicked := false
	while sim.state == S.RIDE:
		var steer := line_x(e.at, e.d) * 0.6 if not e.is_empty() else 0.0
		if sim.manual != 0:
			_hold_manual(steer)
		elif t > 10:
			inp.lock = false
			return "" if manned else "no manual"
		else:
			inp.x = steer
			inp.lock = true
		if sim.manual != 0 and sim.manual_t > dur:
			if exit == "end":
				inp.lock = false
				inp.y = 0.0
				for k in 8:
					if not _step():
						return "fell"
				return ""
			inp.pop = true
			if sim.load_t > 0.17:
				inp.pop = false
		if not _step():
			return "fell: " + bailed if bailed != "" else "stumbled"
		t += 1
		if t > 700:
			inp.lock = false
			return ""
	inp.lock = false
	inp.pop = false
	inp.y = 0.0
	inp.x = 0.0
	if sim.state == S.AIR:
		_flick = int(prm.get("out_flip", -1)) if exit == "flip" else -1
		return _to_ground({"flip": _flick, "spin": prm.get("out_spin", 0.0), "land": prm.get("land", "")})
	return ""


func _lip(e: Dictionary, prm: Dictionary) -> String:
	var act: String = prm.get("do", "air")
	var why := _approach(e, prm.v, func(D: float) -> bool: return D < float(e.take) + 0.25 or sim.up.y < 0.95)
	if why != "":
		return why
	inp.lock = false
	_forget()
	return _climb(e, prm, act)


func _up(e: Dictionary, prm: Dictionary) -> String:
	var act: String = prm.get("do", "air")
	if act == "stall" or act == "grind":
		act = "air"
	var why := _approach(e, prm.v, func(D: float) -> bool: return D < float(e.take) + 0.15 or sim.up.y < 0.95)
	if why != "":
		return why
	inp.lock = false
	_forget()
	return _climb(e, prm, act)


func _climb(e: Dictionary, prm: Dictionary, act: String) -> String:
	var E: Vector3 = e.at
	var d: Vector3 = e.d
	inp.push = false
	inp.y = 0.0
	inp.pop = false
	var L := float(prm.get("load", 0.25))
	var pump: bool = prm.get("pump", false)
	var t := 0
	var loading := false
	var lost := 0
	var off := false
	while sim.state == S.RIDE:
		var u := (Vector3.UP - sim.up * sim.up.y)
		if u.length() > 0.15:
			var uh := u.normalized()
			var th := Vector3.UP.cross(sim.up)
			th = th.normalized() if th.length() > 0.05 else Vector3.ZERO
			var slide := d.dot(th)
			var wantd := (uh * sqrt(maxf(0.0, 1.0 - slide * slide)) + th * slide).normalized()
			var a := sim.fwd.signed_angle_to(wantd, sim.up)
			inp.x = clampf(-a * 2.0, -1.0, 1.0) if absf(a) < 1.4 else 0.0
		else:
			inp.x = line_x(E, d)
		var rem := E.y - sim.pos.y
		var eta := rem / maxf(sim.vel.y, 0.05) if sim.vel.y > 0.2 else 9.0
		if act == "pop" or act == "air_pop":
			if not loading and (eta < L + 0.05 + LEAD and sim.up.y < 0.97 or pump and sim.curve_acc > 2.0 and sim.up.y < 0.995):
				inp.pop = true
				loading = true
			if loading and eta < 0.045 + LEAD and not off:
				inp.pop = false
				off = true
		elif act == "air" and pump:
			# legs all the way up, and no pop
			inp.pop = sim.curve_acc > 2.0 and sim.up.y < 0.995 and eta > 0.30
		elif act == "stall" or act == "grind":
			inp.lock = eta < 0.22 + LEAD and sim.up.y < 0.9
			if act == "stall" and inp.lock:
				var st: Array = STICKS[int(prm.get("stick", 0)) % 5]
				inp.x = st[0]
				inp.y = st[1]
		elif act == "over":
			inp.y = 1.0 if eta < 0.17 + LEAD and sim.up.y < 0.95 else 0.0
		if cur.get("fakie", false) and eta < 0.10 + LEAD and sim.up.y < 0.7:
			inp.y = -1.0
			inp.x = 0.0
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
			if lost > 6:
				inp.lock = false
				inp.pop = false
				return "not enough speed for it"
		if t > 360:
			return "never got to the lip"
	inp.pop = false
	inp.y = -1.0 if prm.get("fakie", false) and sim.state == S.AIR else 0.0
	if sim.state == S.GRIND:
		if sim.stall:
			return _stall(e, prm)
		return _ride_edge(e, prm)
	if sim.state == S.BAIL:
		return "fell: " + bailed
	if act == "grind" or act == "stall":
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


func _stall(_e: Dictionary, prm: Dictionary) -> String:
	inp.lock = true
	inp.pop = false
	inp.y = 0.0
	_forget()
	var hold := float(prm.get("dur", 0.6))
	var t := 0
	var exit: String = prm.get("exit", "end")
	while sim.state == S.GRIND:
		inp.x = balance() if sim.grind_t > 0.2 else 0.0
		if sim.grind_t > hold:
			if exit == "end":
				inp.lock = false
			elif exit == "flip":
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
	inp.flip = false
	inp.x = 0.0
	inp.y = 0.0
	return _to_ground({})


func _wall(e: Dictionary, prm: Dictionary) -> String:
	_on_the_rise = float(prm.get("rise", 0.9))
	var why := _ollie_at(e, prm.v, prm.load, e.from.y + 0.45)
	_on_the_rise = 0.0
	if why != "":
		return why
	var t := 0
	_forget()
	while sim.state == S.AIR and t < 150:
		inp.lock = t > 2
		inp.x = 0.0
		if not _step():
			return "fell: " + bailed if bailed != "" else "stumbled"
		t += 1
	if sim.state == S.GRIND:
		return _ride_edge(e, prm)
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
		if exit == "flip" and sim.wall_t > ride:
			inp.x = FLICKS[int(prm.get("out_flip", 0))][0]
			inp.y = FLICKS[int(prm.get("out_flip", 0))][1]
			inp.flip = true
		elif exit == "pop" and sim.wall_t > ride:
			inp.pop = true
			if sim.load_t > 0.08:
				inp.pop = false
		if not _step():
			return "fell: " + bailed
		t += 1
		if t > 240:
			break
	inp.flip = false
	inp.pop = false
	inp.x = 0.0
	inp.y = 0.0
	if prm.get("then", "") == "lock":
		# on to what is beside it
		var k := 0
		inp.lock = true
		while sim.state == S.AIR and k < 150:
			if not _step():
				return "fell: " + bailed if bailed != "" else "stumbled"
			k += 1
		if sim.state == S.GRIND:
			return _ride_edge(e, prm)
		inp.lock = false
		return "" if sim.state == S.RIDE else "met something else"
	inp.lock = false
	return _to_ground({"flip": -1, "land": prm.get("land", "")})


func _gap(e: Dictionary, prm: Dictionary) -> String:
	var d: Vector3 = e.d
	var E: Vector3 = e.at
	var L := float(prm.load)
	var ahead := float(prm.get("ahead", 0.10))
	var why := _approach(e, prm.v, func(D: float) -> bool: return D <= _speed_to(d) * (L + 0.06 + LEAD) + 0.02 + ahead, true, true, true)
	if why != "":
		return why
	_forget()
	inp.push = false
	if sim.manual == 0:
		inp.y = 0.0
	inp.pop = true
	var wind := float(prm.get("spin", 0.0)) if prm.get("wind", false) else 0.0
	while sim.state == S.RIDE or _hopping():
		if sim.manual != 0:
			_hold_manual(line_x(E, d) * 1.2)
		else:
			inp.lock = false
			inp.x = line_x(E, d)
			if wind != 0.0 and sim.load_t > 0.02:
				inp.right = wind > 0.0
				inp.left = wind < 0.0
		var rel := E - sim.pos
		var D := rel.x * d.x + rel.z * d.z
		if D <= _speed_to(d) * (0.045 + LEAD) + ahead and sim.load_t > 0.03 and sim.state == S.RIDE:
			break
		if not _step():
			return "fell while loading"
	inp.pop = false
	inp.x = 0.0
	inp.y = 0.0
	inp.lock = false
	for k in 46:
		if sim.state == S.AIR:
			break
		if not _step():
			return "fell while popping"
	if sim.state != S.AIR:
		return "did not pop"
	_air_start(prm)
	return _to_ground(prm)


func _over(e: Dictionary, prm: Dictionary) -> String:
	_on_the_rise = float(prm.get("rise", 1.0))
	var why := _ollie_at(e, prm.v, prm.load, e.at.y)
	_on_the_rise = 0.0
	if why != "":
		return why
	_air_start(prm)
	return _to_ground(prm)


# ---- moves without an obstacle ------------------------------------------------------------------

## prm.do: flip, spin, ollie, manual, nose, revert, go (roll to a place: to, secs)
func flat(prm: Dictionary) -> Dictionary:
	_clear()
	cur = prm
	inp.clear()
	if sim.manual != 0:
		inp.lock = true
	_pushing = false
	var n0: int = rig.landed.size()
	var a0: int = rig.airs.size()
	var why := ""
	match String(prm.get("do", "flip")):
		"flip", "spin", "ollie":
			inp.pop = true
			var wind := float(prm.get("spin", 0.0)) if prm.get("wind", false) else 0.0
			for k in int(float(prm.get("load", 0.25)) * 120.0):
				if sim.manual != 0:
					_hold_manual(0.0)
				elif wind != 0.0 and k > 4:
					inp.right = wind > 0.0
					inp.left = wind < 0.0
				if not _step() or sim.state != S.RIDE:
					break
			inp.pop = false
			inp.lock = false
			inp.y = 0.0
			for k in 40:
				if sim.state == S.AIR or not _step():
					break
			if sim.state == S.AIR:
				_air_start(prm)
				why = _to_ground(prm)
			else:
				why = "did not pop"
		"manual", "nose":
			inp.lock = true
			inp.y = 0.8 if prm.do == "nose" else 0.0
			for k in 10:
				if not _step() or sim.manual != 0:
					break
			if why == "" and bailed == "" and not stumbled:
				why = _manual(prm)
		"revert":
			inp.left = prm.get("side", 1.0) < 0.0
			inp.right = not inp.left
			for k in 9:
				if not _step():
					break
			inp.left = false
			inp.right = false
			for k in 46:
				if not _step() or sim.slide_dir == 0:
					break
	return _finish(n0, why, 0, rig.airs.size() > a0 or String(prm.get("do", "flip")) in ["manual", "nose"] and manned)


## Rolls through a place, heading `d` there, with something done on the way (prm.way). ok: he got there, not a metre and a half beside it.
func via(to: Vector3, d: Vector3, prm: Dictionary) -> Dictionary:
	_clear()
	cur = prm
	inp.clear()
	if sim.manual != 0:
		inp.lock = true
	_pushing = false
	var n0: int = rig.landed.size()
	var why := _approach({"at": to, "d": d, "take": 0.0}, float(prm.get("v", 7.0)), func(D: float) -> bool: return D < 0.5, true, true)
	var off := absf(_off_line(to, d))
	var r := _finish(n0, why)
	r.ok = why == "" and not r.fell and off < 1.5
	if not r.ok and why == "":
		r.why = "%.1f m beside it" % off
	return r


## Hands at rest, for so many ticks.
func wait(n: int) -> Dictionary:
	_clear()
	cur = {}
	inp.clear()
	_pushing = false
	for k in n:
		if not _step():
			break
	return {"ok": bailed == "" and not stumbled, "fell": bailed != "" or stumbled, "ticks": ticks, "new": 0, "got": [], "why": ""}


## Rolls towards a point.
func roll(p: Vector3, v := 6.4, secs := 1.0, reach := 1.2) -> Dictionary:
	_clear()
	cur = {}
	var n0: int = rig.landed.size()
	inp.clear()
	_pushing = false
	var t0 := sim.time
	while sim.time - t0 < secs:
		if sim.state == S.RIDE:
			inp.lock = false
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
	inp.clear()
	_pushing = false
	var q := {"ok": bailed == "" and not stumbled, "fell": bailed != "" or stumbled, "ticks": ticks, "new": rig.landed.size() - n0, "got": [], "why": ""}
	return q
