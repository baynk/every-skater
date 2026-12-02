class_name LineScore
extends RefCounted
## What a run is worth. A line stays open while something new happens every few seconds; it is worth
## what its tricks are worth times the number of different obstacles in it, and a fall empties it.
## Reads the simulation's events only, so bots, replays and tests score exactly like a player.

const TOUCH_TAKES := 0.5                       # a touch that leaves him on the board: so much of the time that the line has left is gone, however much it is, and nothing else
const TOUCH_AGAIN := 2.0                       # ... and a second one within so many seconds ends the line, which is paid
const SHOWN := 10.0                            # what pays less than this is nothing: not paid, not told
const HIGH_LEAST := 0.6                        # what height paid is never worn further down than this by being done again, nor by the wall it was done on
const FLAT_LEAST := 10.0                       # a trick of FLAT_OF and more is never less than this on plain ground, however often and however fast
const FLAT_OF := 60.0
const FLAT_PACE := 0.9                         # (seconds since the one before it: no faster than anybody jumps)
const FRESH_LINE := 3                          # a line of so many places gives a step of the wear of its tricks back when it is banked
const SLIDE_MIN := 0.40                        # seconds across the way; a shorter slide is nothing
const CROUCH := 1.0                            # seconds a line's clock waits for who is crouched for the next jump, between two tricks
const PATIENCE := 3.0                          # seconds of plain rolling before a line banks itself
const STALE_TRICK := [1.0, 0.7, 0.45, 0.3, 0.2, 0.1] # the same trick again in the same run
const STALE_SPOT := [1.0, 0.65, 0.5, 0.42, 0.36] # the same obstacle again in the same run
const STALE_PART := [1.0, 0.85, 0.7, 0.55, 0.4, 0.3, 0.22, 0.16, 0.12, 0.1]  # the same flip, turn, grab or grind in any trick
const ROW := [1.0, 1.0, 0.7, 0.45, 0.3, 0.2]   # tricks in the air of one sort one after the other, nothing of another sort between them (a new line forgets all but the last) ...
const ROW_OF := ["flip", "turn", "grab", "flip and turn"]
const ROW_MIN := 60.0                          # ... (what is worth less makes no other sort of it)
const FRESH_SPOT := 0.37                       # ... but on an obstacle new to the run never less than this
const SHAPE := 0.975                           # ground steeper than this (up.y) is a shape, not plain ground
const UP_ON := 0.12                            # metres up from take-off to landing: popped up onto a thing is done on it
const OFF_OF := 0.30                           # ... and popped off it and down is too
const ON_PAY := 1.15                           # over, off, onto or out of something is worth more than on plain ground
const ON_MORE := 8.0
const UP_PAY := 90.0                           # a metre of height gained
const PLACE_MIN := 60.0                        # what a trick has to be worth, as it was landed, to make its obstacle count in a line
const GAP_DROP := 1.1                          # a drop from which a plain ollie over a named gap is something done
const GAP_PLAIN := 0.3                         # ... and what is left of a gap's points for a plain hop over any other
const GAP_DOWN := 0.3                          # over a flight is down it, by so much at least
const OTHER_WALL := 40.0                       # degrees between two walls that a transfer goes between
const ACROSS := 4.0                            # ... or metres across a space in one
const WALLS := 20000                           # numbers of places from here on are walls of districts (from 10000 on gaps, below obstacles)
const TAP := 15.0                              # what is worth less keeps no line open
const LATE_PAY := 0.5                          # a pop that came by itself, for somebody who kept the key down
const FLAT_BACK := 2                           # steps of the wear of plain ground that something new gives back
const FLAT_REST := 4.0                         # ... and seconds in which it recovers one by itself
const FLAT_RUN := 4                            # so many tricks on it since the last new thing leave one step that time does not take
const FLAT_QUIET := 10.0                       # ... until nothing has been done on it for so many seconds
const FLAT_MOST := 18
const FLAT := [1.0, 0.6, 0.4, 0.27, 0.18, 0.12, 0.085, 0.06, 0.045, 0.035, 0.025, 0.02, 0.015, 0.01, 0.005]  # tricks on plain ground since the last new obstacle
const SETTLE := 0.9                            # seconds a landing or a lock leaves at least
const SLACK := 1.5                             # seconds of settling in a line before something new is done
const GRIND_MIN := 0.6                         # metres; a shorter touch of an edge is nothing
const GRIND_SLOW := 0.35                       # ... but who creeps along it for GRIND_T has stood on it
const GRIND_T := 0.40                          # seconds
const STALL_MIN := 0.35                        # seconds; a shorter touch of the coping is nothing
const STALLS := {"5050": "Axle Stall", "board": "Rock to Fakie", "noseslide": "Nose Stall", "tailslide": "Tail Stall"}
const QUALITY := [0.4, 0.8, 1.0]
const SPIN := {0: 0, 180: 60, 360: 170, 540: 340, 720: 580, 900: 900, 1080: 1300}
const CIRCLE_R := 5.0                          # a line that stays inside this for CIRCLE_T stops growing
const CIRCLE_T := 6.0
const CIRCLE_PAY := 0.15

var sim: SkaterSim
var gaps: Array = []
var total := 0
var open := false
var items: Array = []                          # tricks of the open line
var base := 0.0
var spots := {}                                # obstacles in the open line
var mult := 1
var patience := 0.0
var slack := 0.0                               # seconds of settling left until something new is done
const GAP_ROOM := 0.80           # somebody who pops a little early, or beside the box drawn for it, has jumped it too
const GAP_LAND := 0.40
var used_trick := {}
var used_spot := {}
var used_part := {}
var flat_n := 0                                # tricks on plain ground since an obstacle that still counted
var flat_rest := 0.0
var flat_run := 0                              # all of them since the last new obstacle
var flat_quiet := 0.0                          # seconds since the last one
var _before := {}                              # how worn everything was when the open line began
var _hand := 0.0                               # what was in hand when he fell
var time_left := 120.0
var run_len := 120.0
var started := false
var free := false                              # practice: every line starts with nothing worn
var horn := false                              # the clock has run out
var horn_t := 0.0
const HORN_MAX := 8.0                          # what was begun before it may go on this long
var over := false                              # ... and the last trick is down
var lines: Array = []                          # banked lines: {value, base, mult, items, why}
var best := {}
var lost := 0                                  # points lost to falls
var longest := 0
var tricks_landed := 0
var falls := 0
var feed: Array = []                           # for the screen: {k, ...}
var gaps_landed: Array = []                    # names, this run, in lines that were lost too
var gaps_banked: Array = []                    # ... and in lines that were banked
var _gaps_open: Array = []

var air := {}
var grind := {}
var man := {}
var wall := {}
var _trail: Array = []
var _trail_t := 0.0
var _clock := 0.0
var now := 0.0                                 # seconds since the run began
var _walls: Array = []                         # of every district: its area from above, and what its walls are called
var _pending: Array = []                       # air tricks waiting for the landing or the lock
var _last_spot := 0
var _new_grind := false                        # what _add is about to count: a grind on an obstacle new to the line ...
var slide := {}
var _crouch := 0.0                             # what is left of CROUCH until something is done
var _out_group := 0                            # the edge he has just left, and when: what is done off it is not done on a worn one for that
var _out_t := -9.0
var _out_of := 0                               # ... which what _add is about to count came out of
var _cost := 0.0                               # (nothing: a brush costs no points any more. hud.gd still looks)
var _cost_why := ""
var _high := 0.0                               # ... and how much of it is for height
var _touch_t := -9.0                           # when this line was touched last
var _row := ""                                 # the sort of the last trick, and how many of it in a row
var _row_n := 0
var _turn_told := 0                            # how often it was said in this run what a whole turn needs
var _late := false                             # ... or something that came from a pop that came by itself


func setup(s: SkaterSim, meta: Dictionary) -> void:
	sim = s
	gaps = meta.get("gaps", [])
	_walls.clear()
	for z: Dictionary in meta.get("zones", []):
		var area := PackedVector2Array()
		for q: Array in z.get("area", []):
			area.append(Vector2(q[0], q[1]))
		var box := Rect2(area[0], Vector2.ZERO) if not area.is_empty() else Rect2()
		for q in area:
			box = box.expand(q)
		_walls.append({"area": area, "size": box.get_area(), "name": "%s Wall" % String(z.get("display", z.get("name", ""))).capitalize()})


## A wall that is no obstacle of its own is the wall of its district: one place, whichever of its walls it is. 0: no district's.
func _wall_place(p: Vector3) -> int:
	var best := -1
	for i in _walls.size():
		# (of two over each other the smaller one)
		if not (_walls[i].area as PackedVector2Array).is_empty() and (best < 0 or _walls[i].size < _walls[best].size) and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), _walls[i].area):
			best = i
	return WALLS + best if best >= 0 else 0


func wall_name(spot: int) -> String:
	return String(_walls[spot - WALLS].name) if spot >= WALLS and spot - WALLS < _walls.size() else ""


func start(seconds: float) -> void:
	run_len = seconds
	time_left = seconds
	total = 0
	lines.clear()
	best = {}
	used_trick.clear()
	used_spot.clear()
	used_part.clear()
	flat_n = 0
	flat_rest = 0.0
	flat_run = 0
	flat_quiet = 0.0
	_before = {}
	_hand = 0.0
	lost = 0
	longest = 0
	tricks_landed = 0
	falls = 0
	gaps_landed = []
	gaps_banked = []
	horn = false
	over = false
	started = true
	now = 0.0
	_new_grind = false
	_late = false
	_turn_told = 0
	_row = ""
	_row_n = 0
	_crouch = 0.0
	_out_group = 0
	_out_t = -9.0
	_out_of = 0
	slack = 0.0
	horn_t = 0.0
	_busy_before_horn = false
	_last_spot = 0
	_trail.clear()
	_trail_t = 0.0
	_clock = 0.0
	_cancel_parts()
	_drop()


func value() -> int:
	return int(round(base * mult)) if open else 0


# ---- events -----------------------------------------------------------------------------

func on_event(e: Dictionary) -> void:
	if over or not started:
		return
	match e.e:
		"air":
			_begin_air(e)
		"flip":
			pass
		"catch":
			if not air.is_empty():
				air.flips.append([e.id, int(e.n)])
				if e.get("clean", false):
					air.clean += 1
		"grab":
			if not air.is_empty():
				air.grabs.append(e.id)
		"grab_end":
			if not air.is_empty():
				air.grab_t += minf(float(e.dur), 1.2)
		"land":
			_land(e)
		"lock":
			_lock(e)
		"grind_end":
			_grind_end(e)
		"grind_on":
			# on along the next one: that has been grinded too
			if not grind.is_empty() and int(e.get("group", 0)) != 0 and not grind.on.has(int(e.group)):
				grind.on.append(int(e.group))
		"manual":
			if man.is_empty():
				man = {"nose": e.nose, "d": 0.0, "t": 0.0, "group": e.get("group", 0), "tight": _tight()}
		"manual_end":
			_manual_end(e)
		"wall":
			# what was done on the way is paid; a plain hop on to the wall is part of the ride
			if not air.is_empty() and air.flips.is_empty() and air.grabs.is_empty():
				air = {}
			_flush_air(1.0, {})
			wall = {"d": 0.0, "t": 0.0, "group": int(e.get("group", 0)) if int(e.get("group", 0)) != 0 else _wall_place(e.get("pos", Vector3.INF)), "plant": e.get("plant", false), "tight": _tight()}
		"wall_end":
			if not wall.is_empty():
				var d := _wall_deal(e.get("why", "") == "plant")
				if not d.is_empty():
					_add(d.name, d.key, d.pts, d.spot, 1.0, d.parts, wall.tight, d.pts >= PLACE_MIN)
				wall = {}
		"slide":
			slide = {"d": 0.0}
		"revert":
			slide = {}
		"slide_end":
			if not slide.is_empty() and float(e.dur) >= SLIDE_MIN:
				var d: float = slide.d
				_add("Powerslide", "powerslide", 12.0 + 6.0 * minf(d, 6.0), 0, 1.0)
			slide = {}
		"revert_end":
			slide = {}
			if open:
				_add("Revert", "revert", 12.0, 0, 1.0)
		"bail":
			_lose(e.get("why", ""))
		"stumble":
			# he stays on the board and keeps the line (a hand to the wall, "brush", is nothing at all); only a fall takes it
			_cancel_parts()
			if open:
				_touched(String(e.get("why", "")), e.get("pos", Vector3.ZERO))
		"meant":
			# a jump that came by itself, and he let go in time: it is his
			if not air.is_empty():
				air.late = false
		"no_pop":
			feed.append({"k": "tell", "text": {"stumble": "Off balance: no pop", "edge": "Past the edge: no pop"}.get(String(e.get("why", "")), "No pop")})
		"missed":
			feed.append({"k": "tell", "text": missed_words(String(e.get("why", "")), String(e.get("kind", "")))})
		"respawn":
			pass


## A lock that was asked for and did not come: what was wrong with it.
static func missed_words(why: String, kind: String) -> String:
	var what: String = {"ledge": "ledge", "rail": "rail", "coping": "coping", "hubba": "hubba", "kerb": "kerb", "pipe": "pipe"}.get(kind, "edge")
	match why:
		"low":
			return "Too low for the " + what
		"wide":
			return "Too far from the " + what
		"angle":
			return "Too square to the " + what
		"late":
			return "Too late for the " + what
		"early":
			return "Too early for the " + what
		"fast":
			return "Too fast for the " + what
		"slow":
			return "Too slow for the " + what
		"unlocked":
			return "Hold Lock to grind the " + what
	return "Missed the " + what


func _begin_air(e: Dictionary) -> void:
	if not man.is_empty():
		_manual_end({"why": "pop", "dur": man.t, "nose": man.nose})
	if horn and grind.is_empty() and _pending.is_empty() and not _busy_before_horn:
		air = {}
		return
	air = {
		"kind": e.get("kind", "pop"), "vert": e.get("vert", false), "flips": [], "grabs": [], "grab_t": 0.0, "clean": 0,
		"stance": _stance(), "fs": false, "spin": 0, "pos": e.get("from", e.get("pos", Vector3.ZERO)), "group": int(e.get("group", 0)),
		"late": e.get("late", false), "did": false, "up": sim.takeoff_up if sim != null and sim.state == SkaterSim.S.AIR else Vector3.UP,
		"slope": sim.takeoff_up.y if sim != null and sim.state == SkaterSim.S.AIR else 1.0, "climb": sim.roll_vel.y if sim != null else 0.0, "t": e.get("t", 0.0), "out_of": _out_group if now - _out_t < 0.06 else 0, "regular": sim.left_foot_front() if sim else true,
	}


func _stance() -> String:
	if sim == null:
		return ""
	if sim.switched:
		return "Fakie" if sim.pop_nose else "Switch"
	return "Nollie" if sim.pop_nose else ""


func _land(e: Dictionary) -> void:
	_grind_flush()
	# TURN down all the way, half a turn and a bit, and not wound up for a whole one: what that needs
	var spun := absf(float(e.get("spin", 0.0)))
	if sim != null and not air.is_empty() and _turn_told < 2 and spun >= 190.0 and spun <= 299.0 and sim.takeoff_kind == "pop" and sim.takeoff_up.y > 0.8 and sim.turn_rel <= 0.12 and sim.spin_wound < 0.5:
		_turn_told += 1
		feed.append({"k": "tell", "tip": "turn", "right": float(e.spin) > 0.0, "text": "For a 360 hold Turn with Pop, then Turn to the landing"})
	var q: float = QUALITY[clampi(int(e.get("quality", 2)), 0, 2)]
	_flush_air(q, e)
	_settle()
	_check_horn_done()


## A moment to ride on after a landing or a lock; only so many of them until something new is done.
func _settle() -> void:
	if not open or patience >= SETTLE:
		return
	# nothing to settle after what has been done to death
	if not items.is_empty() and int(items[-1].full) > 0 and float(items[-1].pts) < 0.3 * float(items[-1].full):
		return
	var give := minf(SETTLE - patience, slack)
	patience += give
	slack -= give


## Air finished (landing, lock or wall): name it and pay it.
func _flush_air(q: float, e: Dictionary) -> void:
	if air.is_empty():
		return
	var a := air
	air = {}
	var spin := absf(float(e.get("spin", 0.0)))
	var half := int(round(spin / 180.0)) * 180
	# a turn counts from two thirds of it
	if spin < half - 60.0:
		half -= 180
	a.spin = half
	a.fs = (float(e.get("spin", 0.0)) < 0.0) == bool(a.regular)
	# riding is not skating: something has to be done, with the feet, the hands or the shoulders
	var done: bool = a.kind == "pop" or a.kind == "end" or half >= 180 or not a.flips.is_empty() or not a.grabs.is_empty()
	if not done:
		return
	# and a plain hop is a plain hop wherever it is done: no place counts for it
	a.did = half >= 180 or not a.flips.is_empty() or not a.grabs.is_empty() or a.vert
	var name := air_name(a)
	var pts := air_points(a, e)
	var dest := int(e.get("group", 0))
	var drop := float(e.get("drop", 0.0))
	var landed: bool = e.get("e", "land") == "land"
	var spot := _air_spot(a, e, dest, drop, landed)
	var gap := _gap(a.pos, e.get("pos", a.pos), a.group, dest, e.get("over", []), a.vert or a.slope < SHAPE)
	if not gap.is_empty():
		spot = gap.id
		a.did = a.did or drop >= GAP_DROP
		pts += gap.pts * (1.0 if a.did else GAP_PLAIN)
		feed.append({"k": "gap", "name": gap.name, "first": not gaps_landed.has(gap.name)})
		if not gaps_landed.has(gap.name):
			gaps_landed.append(gap.name)
		_gaps_open.append(gap.name)
		name = "%s, %s" % [name, gap.name] if name != "Ollie" else gap.name
	else:
		if a.vert and dest != 0 and a.group != 0 and dest != a.group and _other_wall(a, e):
			pts += 120.0
			name += " Transfer"
		if spot != 0:
			pts = pts * ON_PAY + ON_MORE
	if pts < 1.0 and landed:
		return
	if not landed:
		_pending.append([name, pts, spot, a])
		return
	# a hop off an edge or a roll-off with nothing done in it is not a trick
	if a.flips.is_empty() and a.grabs.is_empty() and a.spin == 0 and a.kind != "pop" and gap.is_empty():
		return
	_late = a.late
	_out_of = int(a.out_of)
	_high = air_height(a, e) * q
	# (to fakie on purpose, the back held: said, and the same trick for all that)
	_add(name + (" to Fakie" if bool(e.get("to_fakie", false)) and a.spin == 0 else ""), name, pts * q, spot, q, air_parts(a), null, pts * q >= PLACE_MIN and a.did)
	_out_of = 0


## Is the wall he came down another than the one he left, and not the next piece of the same?
static func _other_wall(a: Dictionary, e: Dictionary) -> bool:
	var n: Vector3 = e.get("up", Vector3.UP)
	var p := Vector2(a.up.x, a.up.z)
	var q := Vector2(n.x, n.z)
	if float(e.get("dist", 0.0)) >= ACROSS:
		return true
	return p.length() > 0.3 and q.length() > 0.3 and rad_to_deg(absf(p.angle_to(q))) >= OTHER_WALL


## The obstacle a trick in the air was done on: the wall it came out of, what it went over, what it went up onto or down into,
## the slope it was popped from, the thing it was popped off.
func _air_spot(a: Dictionary, e: Dictionary, dest: int, drop: float, landed: bool) -> int:
	if a.vert and a.group != 0:
		return a.group
	for g: int in e.get("over", []):
		if g != 0 and g != dest:
			return g             # (the one he popped from as well: off a tread, over the treads below it)
	if landed and dest != 0 and dest != a.group:
		# popped up on to it is on it (half a metre up the face of a bank, too); come down on the slope of a bank is not
		if drop <= -UP_ON and (e.get("up", Vector3.UP) as Vector3).y >= SHAPE or drop <= -0.5:
			return dest
	if landed and dest != 0 and dest == a.group and ((e.get("up", Vector3.UP) as Vector3).y < SHAPE or absf(drop) >= OFF_OF):
		return dest              # (from the foot of a thing on to its face)
	if a.group != 0 and (a.slope < SHAPE or a.kind == "roll"):
		return a.group
	if landed and a.group != 0 and dest != a.group and drop >= OFF_OF:
		return a.group
	return 0


## What a trick in the air is made of, and what each part is worth of it.
static func air_parts(a: Dictionary) -> Array:
	var out: Array = []
	if a.spin > 0:
		out.append(["spin %d" % a.spin, float(SPIN.get(mini(a.spin, 1080), 0))])
	for f in a.flips:
		out.append(["flip " + String(f[0]), float(SkaterSim.FLIPS[f[0]].pts) * (1.0 + 0.75 * (int(f[1]) - 1))])
	for g in _grabs(a):
		out.append(["grab " + String(g), float(SkaterSim.GRABS[g].pts)])
	return out


## The different grabs of an air, best first; the same one twice is one, and more than three is fiddling.
static func _grabs(a: Dictionary) -> Array:
	var out: Array = []
	for g in a.grabs:
		if not out.has(g):
			out.append(g)
	out.sort_custom(func(x, y): return float(SkaterSim.GRABS[x].pts) > float(SkaterSim.GRABS[y].pts))
	return out.slice(0, 3)


static func air_name(a: Dictionary) -> String:
	var parts: Array[String] = []
	if a.stance != "":
		parts.append(a.stance)
	var side := "Frontside" if a.fs else "Backside"
	var spin: int = a.spin
	var flips: Array = a.flips
	var done := false
	if flips.size() == 1 and int(flips[0][1]) == 1 and spin == 180:
		match String(flips[0][0]):
			"kickflip":
				parts.append(side + " Flip")
				done = true
			"heelflip":
				parts.append(side + " Heelflip")
				done = true
			"shove":
				if not a.fs:
					parts.append("Backside Bigspin")
					done = true
			"fs_shove":
				if a.fs:
					parts.append("Frontside Bigspin")
					done = true
	if not done:
		if spin > 0:
			parts.append("%s %d" % [side, spin])
		for f in flips:
			var n: int = int(f[1])
			var nm: String = SkaterSim.FLIPS[f[0]].name
			parts.append((["", "", "Double ", "Triple ", "Quad "][clampi(n, 0, 4)] if n > 1 else "") + nm)
	var held := _grabs(a)
	for g in a.grabs:
		# in the order they were done
		if held.has(g):
			held.erase(g)
			parts.append(SkaterSim.GRABS[g].name)
	if parts.size() == 0 or (parts.size() == 1 and a.stance != ""):
		parts.append("Air" if a.vert else ("Ollie" if a.kind == "pop" else "Drop"))
		if parts[0] == "Nollie" and not a.vert:
			return "Nollie"
	return " ".join(parts)


## What an air is paid for being high: a metre over the coping is a kickflip's worth. Off a bank or a kicker it has to be higher than a pop.
static func air_height(a: Dictionary, e: Dictionary) -> float:
	var h := float(e.get("height", 0.0))
	if a.vert:
		return 10.0 + 120.0 * maxf(0.0, h - 0.1)
	return 120.0 * clampf((h - 0.65) / 0.35, 0.0, 1.0) + 120.0 * maxf(0.0, h - 1.0) if a.slope < SHAPE else 0.0


func air_points(a: Dictionary, e: Dictionary) -> float:
	var p := 0.0
	if a.kind == "pop":
		p += 10.0
	p += float(SPIN.get(mini(a.spin, 1080), 0))
	# one pop, one flip: the best of them counts in full, every further one half
	var fl := PackedFloat32Array()
	for f in a.flips:
		fl.append(float(SkaterSim.FLIPS[f[0]].pts) * (1.0 + 0.75 * (int(f[1]) - 1)))
	fl.sort()
	fl.reverse()
	for i in fl.size():
		p += fl[i] * (1.0 if i == 0 else 0.5)
	p += 12.0 * a.clean
	if a.flips.size() >= 1 and a.spin >= 180:
		p *= 1.25                    # flip and turn together
	# the best grab in full, further ones half
	var gr := _grabs(a)
	for i in gr.size():
		p += float(SkaterSim.GRABS[gr[i]].pts) * (0.6 if i == 0 else 0.3)
	p += a.grab_t * 70.0
	var dist := float(e.get("dist", 0.0))
	p += air_height(a, e)
	if not a.vert:
		var drop := float(e.get("drop", 0.0))
		p += 16.0 * maxf(0.0, dist - 4.0) + 40.0 * maxf(0.0, drop - 0.5)
		# (up from level ground to level ground: what a slope lifted him is the slope's)
		if a.kind == "pop" and drop < -UP_ON and a.slope >= SHAPE and (e.get("up", Vector3.UP) as Vector3).y >= SHAPE:
			p += UP_PAY * minf(-drop - 0.05, 1.2)
	if a.stance == "Switch":
		p *= 1.2
	elif a.stance != "":
		p *= 1.12
	return p


func _lock(e: Dictionary) -> void:
	_grind_flush()
	if not man.is_empty():
		_manual_end({"why": "lock", "dur": man.t, "nose": man.nose})
	if air.is_empty() and not e.get("ground", false) and horn:
		return
	var el := e.duplicate()
	el.e = "lock"
	var late: bool = not air.is_empty() and air.late
	# (up from an edge and down on it again is one go at it)
	var again: bool = not air.is_empty() and int(e.get("group", 0)) != 0 and int(air.out_of) == int(e.get("group", 0)) and int(air.group) == int(e.get("group", 0))
	_flush_air(1.0, el)
	grind = {"late": late, "again": again, "on": [], "new": false, "type": e.type, "fs": e.fs, "group": int(e.get("group", 0)), "len": 0.0, "stance": _stance_g(), "live": true, "kind": e.get("kind", ""), "stall": e.get("stall", false), "dur": 0.0, "tight": _tight()}
	_settle()


func _stance_g() -> String:
	return "Switch" if sim != null and sim.switched else ""


func _grind_end(e: Dictionary) -> void:
	if grind.is_empty():
		return
	grind.len = float(e.get("len", 0.0))
	grind.dur = float(e.get("dur", 0.0))
	if e.get("why", "") == "bail":
		_hand = float(live().get("got", 0.0))
		grind = {}
		_pending.clear()
		return
	grind.live = false
	_out_group = int(grind.group)
	_out_t = now if e.get("why", "") != "bail" else -9.0
	_grind_flush()


func _grind_flush() -> void:
	if grind.is_empty() or grind.live:
		return
	var g := grind
	grind = {}
	var inn := _pending
	_pending = []
	if not _grind_counts(g):
		# the edge was only brushed: what got there counts as a trick of its own
		for p in inn:
			if p[1] > 14.0:
				_late = g.late
				_add(p[0], p[0], p[1], p[2], 1.0, air_parts(p[3]), g.tight, p[1] >= PLACE_MIN and p[3].did)
		return
	var d := _grind_deal(g, inn)
	_new_grind = g.new
	_late = g.late
	_out_of = int(g.group) if g.get("again", false) else 0
	_add(d.name, d.key, d.pts, d.spot, 1.0, d.parts, g.tight, true)
	_out_of = 0
	for s: int in g.on:
		if s != g.group and not g.late:
			used_spot[s] = int(used_spot.get(s, 0)) + 1


static func _grind_counts(g: Dictionary) -> bool:
	return g.dur >= STALL_MIN if g.stall else g.len >= GRIND_MIN or g.len >= GRIND_SLOW and g.dur >= GRIND_T


## A grind and the tricks that led into it, as one.
static func _grind_deal(g: Dictionary, inn: Array) -> Dictionary:
	var pts := grind_points(g)
	var name := grind_name(g)
	var parts: Array = [["grind %s %s" % [g.type, g.fs], pts]]
	for p in inn:
		if p[1] > 14.0:
			pts += p[1] * 1.3
			var a: Dictionary = p[3]
			if g.stall and int(a.spin) == 180 and a.flips.is_empty() and a.grabs.is_empty():
				# half a turn and the board across the coping
				name = "%s%s Disaster" % [(String(a.stance) + " ") if String(a.stance) != "" else "", "Frontside" if a.fs else "Backside"]
			else:
				name = "%s to %s" % [p[0], name]
			parts.append_array(air_parts(a))
	return {"name": name, "key": name, "pts": pts, "spot": g.group, "parts": parts}


func _wall_deal(off_it: bool) -> Dictionary:
	if wall.plant and off_it:
		return {"name": "Wallride to Fakie", "key": "wallride fakie", "pts": 60.0 + 40.0 * minf(wall.d, 3.0), "spot": wall.group, "parts": [["wallride", 1.0]]}
	if wall.t > 0.18:
		return {"name": "Wallride", "key": "wallride", "pts": 90.0 + 40.0 * minf(wall.d, 8.0), "spot": wall.group, "parts": [["wallride", 1.0]]}
	return {}


static func _manual_deal(m: Dictionary) -> Dictionary:
	if m.d <= 1.6:
		return {}
	var nm := "Nose Manual" if m.nose else "Manual"
	return {"name": nm, "key": nm, "pts": 20.0 + (10.0 if not m.nose else 13.0) * minf(m.d, 12.0), "spot": m.group, "parts": [["manual %s" % m.nose, 1.0]]}


static func grind_name(g: Dictionary) -> String:
	var fs: bool = g.fs
	if g.get("stall", false):
		var sn: String = STALLS.get(g.type, "Stall")
		return (g.stance + " " + sn) if g.get("stance", "") != "" else sn
	var nm: String = SkaterSim.GRINDS[g.type].name
	var s := "%s %s" % ["Frontside" if fs else "Backside", nm]
	if g.get("stance", "") != "":
		s = g.stance + " " + s
	return s


static func grind_points(g: Dictionary) -> float:
	var b: float = SkaterSim.GRINDS[g.type].pts
	if g.get("stall", false):
		var q := b * 0.7 + 90.0 * minf(g.dur, 2.6)
		return q * 1.2 if g.get("stance", "") != "" else q
	# (metres, and the seconds it was balanced)
	var p := b * 0.8 * clampf(g.len / 2.0, 0.25, 1.0) + 30.0 * minf(g.len, 6.0) + 12.0 * clampf(g.len - 6.0, 0.0, 14.0) + 8.0 * maxf(g.len - 20.0, 0.0) + 40.0 * clampf(g.dur - 1.0, 0.0, 9.0)
	if g.get("stance", "") != "":
		p *= 1.2
	return p


func _manual_end(e: Dictionary) -> void:
	if man.is_empty():
		return
	var m := man
	man = {}
	# (knocked off it, he keeps what it was worth until then)
	if e.get("why", "") == "bail":
		man = m
		_hand = float(live().get("got", 0.0))
		man = {}
		return
	var d := _manual_deal(m)
	if not d.is_empty():
		_add(d.name, d.key, d.pts, d.spot, 1.0, d.parts, m.tight, d.pts >= PLACE_MIN)


# ---- the line ---------------------------------------------------------------------------

func _open() -> void:
	open = true
	items = []
	base = 0.0
	spots = {}
	mult = 1
	patience = PATIENCE
	slack = SLACK
	_crouch = CROUCH
	_row_n = mini(_row_n, 1)
	_trail.clear()
	_hand = 0.0
	_cost = 0.0
	_before = {"trick": used_trick.duplicate(), "spot": used_spot.duplicate(), "part": used_part.duplicate(), "flat": flat_n, "run": flat_run, "rest": flat_rest, "quiet": flat_quiet}
	feed.append({"k": "open"})


func _touch(spot: int) -> void:
	if spot == 0 or spots.has(spot):
		return
	spots[spot] = true
	mult = maxi(1, spots.size())
	feed.append({"k": "mult", "n": mult, "spot": spot})


## What a trick is worth now, and why not all of it. Changes nothing: the screen asks for it as long as a trick goes on.
## `high`: so much of it is for height.
func _price(key: String, pts: float, spot: int, parts: Array, tight: bool, late := false, high := 0.0) -> Dictionary:
	var n: int = used_trick.get(key, 0)
	var st: float = STALE_TRICK[mini(n, STALE_TRICK.size() - 1)]
	var st_why := "%s time" % _nth(n + 1)
	# a new name for old parts is not a new trick
	var whole := 0.0
	var worth := 0.0
	var part := ""
	var part_n := 0
	for p in parts:
		var pn: int = used_part.get(p[0], 0)
		whole += p[1]
		worth += p[1] * float(STALE_PART[mini(pn, STALE_PART.size() - 1)])
		if pn > part_n:
			part_n = pn
			part = p[0]
	if whole > 0.0 and worth / whole < st:
		st = worth / whole
		if n == 0 or part_n > n:
			st_why = "%s %s" % [_nth(part_n + 1), _part_name(part)]
	var sp := 1.0
	var flat := 1.0
	var fresh := spot != 0 and not spots.has(spot)
	if spot != 0:
		var sn: int = used_spot.get(spot, 0)
		# (out of the grind it is one go at the thing)
		if spot == _out_of and sn > 0 and spots.has(spot):
			sn -= 1
		sp = STALE_SPOT[mini(sn, STALE_SPOT.size() - 1)]
		if sn == 0:
			st = maxf(st, FRESH_SPOT)
	elif pts >= TAP:
		flat = FLAT[mini(flat_n, FLAT.size() - 1)]
	var sort := sort_of(parts, key)
	# (a flip, turn or grab that has not been seen in this run is in no row)
	var rn := _row_n if sort == _row and sort in ROW_OF and part_n > 0 else 0
	var row: float = ROW[mini(rn, ROW.size() - 1)]
	# (the same trick again is worn for that already)
	var mine := st * row if n == 0 else minf(st, row)
	var worn := minf(mine, flat) * sp
	if high > 0.0 and pts > 0.0:
		worn = lerpf(worn, maxf(mine, HIGH_LEAST) * maxf(sp, HIGH_LEAST), clampf(high / pts, 0.0, 1.0))
	if spot == 0 and pts >= FLAT_OF and flat_quiet >= FLAT_PACE:
		worn = maxf(worn, FLAT_LEAST / pts)
	var t := CIRCLE_PAY if tight else 1.0
	var lt := LATE_PAY if late else 1.0
	# the one thing that takes most of it is named
	var why := ""
	var least := 0.95
	for c in [[st, st_why], [flat, "flat ground"], [sp, "same spot"], [row, "%s %s in a row" % [_nth(rn + 1), sort]], [t, "same place"], [lt, "late pop"]]:
		if float(c[0]) < least:
			least = c[0]
			why = c[1]
	# whole points: what the tricks were said to pay is what the line is worth
	return {"got": roundf(pts * worn * t * lt), "worn": worn, "tight": t, "late": lt, "fresh": fresh, "why": why}


## What sort of trick it is, in one word or three: for tricks of one sort in a row.
static func sort_of(parts: Array, name: String) -> String:
	var has := {}
	for p in parts:
		has[String(p[0]).get_slice(" ", 0)] = true
	if has.has("grind"):
		var what := "stall" if name.contains("Stall") or name.contains("Rock to Fakie") or name.contains("Disaster") else ("slide" if name.contains("slide") or name.contains("Slide") else "grind")
		return "flip to a " + what if has.has("flip") else what
	if has.has("grab"):
		return "grab"
	if has.has("flip"):
		return "flip and turn" if has.has("spin") else "flip"
	for k: String in ["spin", "manual", "wallride", "revert"]:
		if has.has(k):
			return "turn" if k == "spin" else k
	return ""


static func _nth(n: int) -> String:
	return "%d%s" % [n, "th" if n % 100 in [11, 12, 13] else (["th", "st", "nd", "rd"][n % 10] if n % 10 < 4 else "th")]


static func _part_name(part: String) -> String:
	var w := part.split(" ")
	match w[0]:
		"flip":
			return SkaterSim.FLIPS[w[1]].name
		"grab":
			return SkaterSim.GRABS[w[1]].name
		"grind":
			return SkaterSim.GRINDS[w[1]].name
		"spin":
			return w[1]
	return w[0]


func _add(name: String, key: String, pts: float, spot: int, q: float, parts: Array = [], tight: Variant = null, counts := true) -> void:
	var late := _late
	var new_grind := _new_grind
	_late = false
	_new_grind = false
	if over:
		return
	if not open:
		_open()
	counts = counts and not late
	var pr := _price(key, pts, spot, parts, _tight() if tight == null else bool(tight), late, _high)
	_high = 0.0
	used_trick[key] = int(used_trick.get(key, 0)) + 1
	if pts >= ROW_MIN:
		var sort := sort_of(parts, key)
		_row_n = _row_n + 1 if sort == _row else 1
		_row = sort
	for p in parts:
		used_part[p[0]] = int(used_part.get(p[0], 0)) + 1
	var fresh: bool = (pr.fresh or new_grind) and counts
	if spot != 0:
		# (what makes no place wears none)
		if counts and spot != _out_of:
			var sn: int = used_spot.get(spot, 0)
			used_spot[spot] = sn + 1
			if fresh and sn <= 1 and pts >= 30.0:
				flat_n = maxi(0, mini(flat_n, FLAT.size() - 1) - FLAT_BACK)
				flat_run = 0
	elif pts >= TAP:
		flat_n = mini(flat_n + 1, FLAT_MOST)
		flat_run += 1
		flat_quiet = 0.0
	var pay: float = pr.worn * pr.tight * pr.late
	if fresh or pay >= 0.5:
		slack = SLACK
		_crouch = CROUCH
	var got: float = pr.got
	if counts:
		_touch(spot)
	# only something new keeps a line open
	patience = maxf(patience, PATIENCE * (1.0 if fresh else (clampf(pay * 2.0, 0.0, 1.0) if pay > 0.1 and pts >= TAP else 0.0)))
	tricks_landed += 1
	if got < SHOWN:
		return
	base += got
	items.append({"name": name, "pts": int(round(got)), "full": int(round(pts)), "spot": spot, "at": now})
	longest = maxi(longest, items.size())
	feed.append({"k": "trick", "name": name, "pts": int(round(got)), "again": pr.worn < 0.95, "factor": pr.worn, "q": q, "tight": pr.tight < 1.0, "why": pr.why})


## Knocked off balance, not off the board: some of the time is gone. The second time in a row it is over, and he has what he has earned.
func _touched(why: String, at: Vector3) -> void:
	var again := now - _touch_t <= TOUCH_AGAIN
	_touch_t = now
	var had := patience
	if not again:
		patience *= 1.0 - TOUCH_TAKES
	var i := why.find(" the ")
	feed.append({"k": "touch", "what": why.substr(i + 5) if i >= 0 else "", "why": why, "n": 2 if again else 1, "share": 0.0 if again else TOUCH_TAKES, "had": had, "left": patience, "pos": at})
	if again:
		_bank("stumble", mult, why)


func bank() -> void:
	if open:
		_bank("time", mult)


func _bank(why: String, m: int, cause := "") -> void:
	var v := int(round(base * m))
	total += v
	for g in _gaps_open:
		if not gaps_banked.has(g):
			gaps_banked.append(g)
	var l := {"value": v, "base": int(round(base)), "mult": m, "items": items.duplicate(), "why": why, "cause": cause, "share": 1.0, "spots": spots.keys()}
	lines.append(l)
	if spots.size() >= FRESH_LINE and not free:
		# skated at new places the same tricks are half new again
		var seen := {}
		for it in items:
			if not seen.has(it.name) and int(used_trick.get(it.name, 0)) > 0:
				seen[it.name] = true
				used_trick[it.name] = int(used_trick[it.name]) - 1
		for p in used_part:
			if int(used_part[p]) > int((_before.part as Dictionary).get(p, 0)):
				used_part[p] = int(used_part[p]) - 1
	if v > int(best.get("value", 0)):
		best = l
	feed.append({"k": "bank", "value": v, "mult": m, "n": items.size(), "why": why, "cause": cause, "share": 1.0})
	_drop()


func _lose(why: String) -> void:
	falls += 1
	if open:
		# and what he had in hand
		var lv := live()
		var v := int(round((base + maxf(_hand, float(lv.get("got", 0.0)))) * mult))
		lost += v
		feed.append({"k": "lost", "value": v, "why": why, "n": items.size()})
		# it is the line that is lost: what was in it has not been done (what time gave back meanwhile stays given)
		used_trick = _before.trick
		used_spot = _before.spot
		used_part = _before.part
		flat_n = int(_before.flat)
		flat_run = int(_before.run)
	else:
		feed.append({"k": "fall", "why": why})
	_cancel_parts()
	_drop()
	_check_horn_done()


## He was put somewhere else: whatever he was in the middle of is off.
func forget_parts() -> void:
	_cancel_parts()


func _cancel_parts() -> void:
	air = {}
	grind = {}
	man = {}
	wall = {}
	slide = {}
	_pending = []


func _drop() -> void:
	open = false
	_touch_t = -9.0
	items = []
	base = 0.0
	spots = {}
	mult = 1
	patience = 0.0
	_hand = 0.0
	_before = {}
	_gaps_open = []
	if free:
		used_trick.clear()
		used_spot.clear()
		used_part.clear()
		flat_n = 0
		flat_rest = 0.0
		flat_run = 0
		_row = ""
		_row_n = 0


## Has the line been going round in one small place?
func _tight() -> bool:
	if not open or _trail.size() < 12 or _clock - float(_trail[0][0]) < CIRCLE_T - 0.6:
		return false
	var c := Vector3.ZERO
	for p in _trail:
		c += p[1]
	c /= _trail.size()
	for p in _trail:
		if (p[1] - c).length() > CIRCLE_R:
			return false
	return true


## The named gap that was jumped from a to b. ga, gb: the obstacles he left and met, over: what he had under him between them, steep: he
## left a slope. A gap may ask for one it goes over ("over"), or for a slope to leave from ("steep").
func _gap(a: Vector3, b: Vector3, ga: int, gb: int, over: Array = [], steep := true) -> Dictionary:
	# (from a thing on to the same thing is no way over anything)
	if ga != 0 and ga == gb:
		return {}
	# the one he left from the place of, before one that he flew over the obstacle of from elsewhere
	for n in gaps.size() * 2:
		var i := n % gaps.size()
		var g: Dictionary = gaps[i]
		var of := int(g.group) if g.get("group") != null else 0
		if (of != 0 and gb == of) or (g.has("over") and not over.has(int(g.over))) or (g.get("steep", false) and not steep):
			continue
		var fa: bool
		if n < gaps.size():
			fa = (g.get("from_group", 0) != 0 and ga == int(g.from_group)) or (g.has("from_box") and _in_box(a, g.from_box, GAP_ROOM))
		else:
			fa = of != 0 and ga != of and over.has(of) and a.y - b.y > GAP_DOWN
		if not fa:
			continue
		var tb: bool = (g.get("to_group", 0) != 0 and gb == int(g.to_group)) or (g.has("to_box") and _in_box(b, g.to_box, GAP_LAND))
		if tb:
			# a gap over an obstacle is that obstacle; the same gap by another way is the same gap
			var id := 10000 + i
			for j in i:
				if gaps[j].name == g.name:
					id = 10000 + j
					break
			if g.get("group") != null and int(g.group) != 0:
				id = int(g.group)
			return {"id": id, "name": g.name, "pts": float(g.get("pts", 150))}
	return {}


static func _in_box(p: Vector3, b: Array, room := 0.0) -> bool:
	return p.x >= b[0][0] - room and p.y >= b[0][1] and p.z >= b[0][2] - room and p.x <= b[1][0] + room and p.y <= b[1][1] and p.z <= b[1][2] + room


# ---- clock ------------------------------------------------------------------------------

var _busy_before_horn := false


func _busy() -> bool:
	return not air.is_empty() or not grind.is_empty() or not man.is_empty() or not wall.is_empty()


func tick(dt: float) -> void:
	if not started or over:
		return
	_clock += dt
	now += dt
	flat_rest += dt
	flat_quiet += dt
	if flat_rest >= FLAT_REST:
		flat_rest = 0.0
		if flat_quiet >= FLAT_QUIET:
			flat_run = maxi(0, flat_run - FLAT_RUN)
		flat_n = maxi(mini(flat_n, flat_run / FLAT_RUN), flat_n - 1)
	if not _before.is_empty():
		_before.rest += dt
		_before.quiet += dt
		if _before.rest >= FLAT_REST:
			_before.rest = 0.0
			if _before.quiet >= FLAT_QUIET:
				_before.run = maxi(0, int(_before.run) - FLAT_RUN)
			_before.flat = maxi(mini(int(_before.flat), int(_before.run) / FLAT_RUN), int(_before.flat) - 1)
	if sim != null:
		_trail_t -= dt
		if _trail_t <= 0.0:
			_trail_t = 0.25
			_trail.append([_clock, sim.pos])
			while _trail.size() > 0 and _clock - float(_trail[0][0]) > CIRCLE_T:
				_trail.pop_front()
		var sp := sim.vel.length()
		if not grind.is_empty() and grind.live:
			grind.len = sim.grind_len
			grind.dur = sim.grind_t
			if _grind_counts(grind):
				if not open:
					_open()
				if not grind.late:
					if grind.group != 0 and not spots.has(grind.group):
						grind.new = true
					_touch(grind.group)
					for s: int in grind.on:
						_touch(s)
		if not slide.is_empty():
			slide.d += sp * dt
		if not man.is_empty():
			man.d += sp * dt
			man.t += dt
		if not wall.is_empty():
			wall.d += sp * dt
			wall.t += dt
		# (a manual stops the line's clock when it has become one)
		if open and sim.state == SkaterSim.S.RIDE and (man.is_empty() or _manual_deal(man).is_empty()):
			if sim.loading and _crouch > 0.0 and sp > 1.5:
				_crouch -= dt    # (crouched for the next jump)
			else:
				patience -= dt
			if sp < 0.8:
				patience -= dt * 2.0
			if patience <= 0.0:
				_bank("time", mult)
		elif open and sim.state == SkaterSim.S.AIR:
			# time in the air is time; the line only waits for the landing
			patience = maxf(minf(patience, 0.05), patience - dt)
	if not horn:
		time_left = maxf(0.0, time_left - dt)
		if time_left <= 0.0:
			horn = true
			horn_t = 0.0
			_busy_before_horn = _busy()
			feed.append({"k": "horn"})
			_check_horn_done()
	elif not over:
		horn_t += dt
		if horn_t > HORN_MAX:
			_finish_now()
		else:
			_check_horn_done()


## Long enough: what is in hand is paid as it stands, and the run is over.
func _finish_now() -> void:
	if not man.is_empty():
		_manual_end({"why": "horn", "dur": man.t, "nose": man.nose})
	if not over and not grind.is_empty():
		if grind.live:
			_grind_end({"why": "horn", "len": sim.grind_len, "dur": sim.grind_t})
		_grind_flush()
	air = {}
	wall = {}
	man = {}
	grind = {}
	_pending.clear()
	_check_horn_done()


func _check_horn_done() -> void:
	if not horn or over:
		return
	# whatever was in hand at the horn may finish; nothing new may start
	if not air.is_empty() or not wall.is_empty():
		return
	if not grind.is_empty() and grind.live:
		return
	if not man.is_empty():
		return
	if open:
		_bank("horn", mult)
	over = true
	feed.append({"k": "over"})


## Called when a manual or a wallride that outlived the clock ends without a landing.
func settle() -> void:
	_check_horn_done()


## What goes on now, as it would be paid if it ended here, for the screen: nothing that does not count yet, nothing worn left out.
func live() -> Dictionary:
	var d := {}
	var tight := false
	var late := false
	if not grind.is_empty() and grind.live:
		if _grind_counts(grind):
			d = _grind_deal(grind, _pending)
			tight = grind.tight
			late = grind.late
	elif not man.is_empty():
		d = _manual_deal(man)
		tight = man.tight
	elif not wall.is_empty() and not wall.plant:
		d = _wall_deal(false)
		tight = wall.tight
	if d.is_empty():
		return {}
	var pr := _price(d.key, d.pts, d.spot, d.parts, tight, late)
	return {"name": d.name, "pts": int(round(pr.got)), "got": pr.got, "why": pr.why}
