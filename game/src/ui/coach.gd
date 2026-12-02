class_name Coach
extends RefCounted
## Asks whoever has not done a thing yet for one thing at a time: in practice, and on the first run only. A lesson stands where the line
## will stand as long as there is no line, goes when it is done or skipped, and when all are done there are none. One more is told to
## who keeps POP down until it goes off by itself, and one to who comes at a place that wants more than LOCK.

## id, the event that says it is done ("" is asked of the line itself), what it says, with {the keys}
const LESSONS := [
	# (the third fresh person of Nov 29 rolled for fifty seconds before it found by guessing that he can be made to push)
	["push", "", "Hold {pushkey}: push"],
	["pop", "pop", "Hold {pop}, let go: a jump.\nThe longer you hold, the higher"],
	# (Ryan, Nov 29: "if I roll up to a ledge, like, how do I grind?": right after the jump, in three words; where there is no edge it says where)
	["lock", "lock", "Beside an edge: {pop}, hold {lock}"],
	# (the rule of the game: the fresh player of round 3 found it "on a page I opened after nineteen thousand frames")
	["link", "", "Every new obstacle in a line multiplies it.\nLedge, rail, wall, ramp: on to the next in time"],
	["flip", "catch", "In the air, hold {flip}: the board flips.\nLet go to catch it"],
	["manual", "manual", "Let go of {fwd}, hold {lock} as you land: a manual.\nBalance it with {fb}. It carries the line on"],
	["kerb", "hop", "The lit kerb: ride at it, {pop} held,\nand you roll up on it"],
	["grab", "grab", "Jump high (hold {pop} long), then hold {grab}:\na hand on the board. Let go before you land"],
	["pump", "pump", "At a wall, hold {pop} through the curve,\nlet go at the top: the air is bigger"],
	["stall", "", "Push to a wall; as you go up, hold {lock}:\nyou stand on its lip. {pop} drops back in"],
	["spin", "", "Hold {pop} and {turn_l} or {turn_r} together, let go of {pop},\nkeep {turn_l} or {turn_r} down until you land: a 360"],
	["turn", "revert", "Tap {turn_l} or {turn_r} as you roll: you turn round\nand ride on in switch, where every trick pays more"],
	["wall", "wall", "Ride at a wall on a slant, hold {lock}:\nyou ride along it. {pop} jumps off"],
]
## What is none of the first run's: three fresh persons tried it there and none of them got it; it comes in practice.
const NOT_FIRST := ["wall"]
## Faces of walls on which nine of ten rides come, with hands that are not exact (tests/lesson_try.gd wallspots, 20 to 40 degrees, 4 to 6 m/s: the Sluice Gates 80 of 80, the Hall's East Gable 20 of 20
## inside and 6 of 6 out, the Hall's North Wall above 10 of 10, its West Gable 10 of 10). Not at the Rack Wall (14 of 18 on its far side, 0 of 10 on the near one, where three fresh persons tried). The other faces have something before them, or no room.
const WALL_SPOTS := [["Sluice Gates", Vector3(54.0, 5.0, -52.2), Vector3(0, 0, 1)], ["Sluice Gates", Vector3(56.5, 5.0, -52.2), Vector3(0, 0, 1)], ["Hall East Gable", Vector3(43.4, 2.6, -7.35), Vector3(-1, 0, 0)],
	["Hall East Gable", Vector3(44.0, 2.6, -5.9), Vector3(1, 0, 0)], ["Hall North Wall", Vector3(22.47, 5.0, -20.0), Vector3(0, 0, -1)], ["Hall West Gable", Vector3(-3.4, 2.6, -6.65), Vector3(1, 0, 0)]]
## ... and one at the rim of a bowl, for who comes to it from outside
const DROP := "The edge of a bowl: {back} to slow down,\nroll over it, and you drop in"
const RIM_FAR := 8.0             # metres before it, and seconds, at the most
const RIM_S := 3.0
const RIM_NEAR := 0.5
const RIM_V := 1.2
const RIM_COS := 0.70            # at it, and not along it
const RIM_TIMES := 2
const RIM_LOOK := 0.1
## ... and one for who needs it: said once, after the second pop of his that came by itself
const LATE := "Let go of {pop} at the edge:\na pop that comes by itself pays half"
const LATE_AFTER := 2
const LATE_READ := 5.0           # it stands so long, all in all
const LATE_LEAST := 2.0          # and is not done before it can have been read
## ... and of a place: what is said to who comes at it and has never been on it, in time to read it. LOCK alone does nothing there
const PLACES := {"Guide Wall": "Beside the Guide Wall: {pop}, hold {lock}"}
const PLACE_FAR := 19.0          # metres before its end, and seconds, at the most
const PLACE_S := 3.0
const PLACE_NEAR := 2.0          # there it goes
const PLACE_ASIDE := 3.0         # he rides at it and not by it, ...
const PLACE_COS := 0.94          # ... in its direction (within 20 degrees), ...
const PLACE_V := 3.0             # ... and rolls
const PLACE_UP := 1.2            # on the floor it stands on
const PLACE_TIMES := 3           # so often, and then no more until the game is started again
const SPUN := 300.0              # degrees: a whole turn, as the score counts it (until Nov 29 half of one was enough, and the lesson about a 360 was ticked on a 180)
const TURNED := 100.0            # ... and from here on he wanted one
const WOUND := 0.5               # wound up: this much of it
const TURN_LET := 0.12           # s: TURN was down so shortly before the ground
const FLAT := 0.8                # off a slope he does not wind himself up
## What was wrong with a jump at a wall (the simulation's own words for what missed know only edges): metres, m/s along it and into it
const WALL_LOOK := 3.0
const WALL_FAR := 1.1            # (hands that were not exact: 0.35 to 0.6 m beside him 58 of 58, 0.6 to 0.9 m 49 of 61, 0.9 to 1.2 m 19 of 63; play)
const WALL_SLOW := 1.5
const WALL_TALL := 0.55          # m over the middle of him (0.7): what is lower is no wall
const WALL_LEAST := 3.0          # m/s: slower he does not hop onto it
const WALL_NEAR := 2.5
const WALL_ASIDE := 1.6          # who was not asked to: so near, m ...
const WALL_INTO := 0.8           # ... and going at it, m/s
const WALL_EVERY := 0.1          # s between two looks round, while LOCK is held
const WALL_STEEP := 1.1
const WALL_WAYS := 12
const ANSWER := 1.2              # s after such a jump in which what is said of an edge is said of the wall
const LAST := "That is all of it. What there is to aim for\nis under Goals and places"
const STAND_HINT := 1.5          # s for which he stands still before it is said what makes him roll again
const STAND_BACK := 0.4          # ... and who has been put back there after a fall (he stands since m60; he did not mean to)
const STAND_TIMES := 3           # ... to the same player, so often and then never again
const REST := 3.2                # seconds between one and the next
const FIRST := 0.25              # ... and before the first: whoever has pressed start is to see at once what to do
const NEXT := 1.0                # ... and after one that was done: what he has landed is to be seen first
const GONE := 0.8                # s
const PUSH_WAIT := 3.0            # ... and who rolls by himself and does not push is told how to jump then: "within ten seconds of pressing start I should have landed something"
const PUSH_EARLY := 2.5           # s it stands at least
const NEXT_PUSH := 0.4           # (to have pushed is nothing to look at)
const PUSHED := 1.0              # s that a push is held
## What can be done only where there is something to do it on is asked only where that is near, and a mark in the world shows which it is (the fresh
## critic of round 2 looked for "a kerb" for an hour: "it does not show which"): lesson -> what it is done on
## ... and where the first grind is easiest: a low wall or a rail of some length. Where none is near it is said to ride there
const FIRST_LONG := 3.0          # metres of it
const FIRST_UP := [0.15, 0.72]   # ... so high over his wheels
const FIRST_LEVEL := 0.12        # ... and level: no slope of a flight of stairs
const RIDE_TO := {"ledge": "Ride to the lit edge", "rail": "Ride to the lit rail", "pipe": "Ride to the lit rail"}
const THERE := 4.0               # metres: nearer than that he is at it
const SHOW_LOCK := 30.0          # s that this one stands: he has to get there
const SITES := {"lock": "edge", "kerb": "kerb", "pump": "lip", "stall": "lip", "wall": "wall"}
const KINDS := {"ledge": "edge", "rail": "edge", "hubba": "edge", "pipe": "edge", "kerb": "kerb", "coping": "lip"}
const REACH := 28.0              # metres
## In a run (the fresh critic of round 3: a lesson "for nearly the whole timed run", and "it asks for a wall when I am in the middle of a plaza"): nearer, before him, once, and for less long.
const RUN_REACH := 14.0
const RUN_EDGE := 26.0           # ... the edge the first grind is easiest on
const RUN_AHEAD := 0.60          # of the way he goes: in the picture
const RUN_TIMES := 1             # (but the first three, which are asked twice)
const RUN_LESSONS := ["push", "pop", "lock", "link", "flip", "manual"]
const RUN_FIRST := ["push", "pop", "lock"]
const RUN_SHOW := 7.0
const RUN_NEXT := 3.0            # s after one that was done
const BEHIND := 1.8              # what is behind him is so many times as far
const UPS := {"edge": [0.03, 0.8], "kerb": [0.055, 0.185], "lip": [0.4, 4.2], "wall": [-0.8, 0.8]}      # how much higher than his wheels it may be
const EVERY := 2.5               # metres between two places on the same edge
const LOOK := 0.25               # s between two looks
const KEEPS := 1.7               # what the arrow points to it stays on while the nearest is no more than so many times, and so many metres, nearer (a fourth fresh person saw it hop between two walls six times in a second and a half)
const KEEPS_M := 1.5
const ROOF := 5.2                # m over him
const ROOF_LOOK := 0.2
const KERB_BY := 3.5             # m: he has tried the kerb
const LONG := 180.0              # s after it was first asked it is not asked any more: what nobody has done by then he does not want to (but to jump)
const SHOW := 10.0               # it stands so long, and then goes for a while
const AWAY := 9.0
const LAST_T := 5.5
const TWICE := 2                 # so often it is asked, and then no more until the next run, or the next time in practice
const WALLS := 2                 # so often up a wall without pushing off it, and that is asked next
const CURVE := 3.0               # m/s2 into the ground: a curve that legs can push against, and one that is over
const CURVE_OVER := 1.5
const STEEP := 0.80              # up of him that deep in it: the foot of a bank is none

var on := true                   # there are lessons
var closed := false              # ... and in a timed run the first minute is over: no lesson any more
var early := false               # ... and it is the first thirty seconds of somebody new
var run := false                 # it is a timed run: less is asked, and only where it is seen
var may := true                  # anything may be said that he does not know (the setting)
var grind_too := false           # nobody has ever ground: where the first edge is is said also when it is not the first run
var late := 0                    # pops that came by themselves; kept between runs
var known := {}                  # kept between runs
var away := {}                   # ... and what has been asked for long enough
var target: Variant = null       # where what stands there can be done, in the world
var falls := 0                   # how many falls had the word about getting up
var _back := false               # he has been put back on his board and has not gone on yet
var stood := 0                   # how often it has been said to this player how to roll on from standing still
var _stand_on := false
var text := ""
var note := ""                   # a small word beside the marks
var done_n := 0                  # marks: so many of `of` are done
var of := 0
var a := 0.0                     # how much of it is there
var asking := ""                 # the lesson that stands there
var _t := 0.0
var _on := false
var _last := false               # the last word is being said
var _said_last := false
var _up := false                 # it is the word about getting up
var _seen_t := 0.0               # s for which the lesson that is asked has been there
var _off_t := 0.0                # ... and since when it is not
var _read := 0.0                 # how long the one about late pops has been there to be read
var _line_over := false          # a line has been paid or lost in this run ...
var _run_s := 0.0                # ... and how long it is
const RULE_READ := 3.0           # s it has to have been there
const RULE_FROM := 12.0          # s: the first ten are for landing something (t176)
const RULE_AT := 28.0            # s: at the latest then the rule of the game is said
var _asked := {}                 # lesson -> how often since all had their turn
var _wound := 0.0                # how far he was wound up for the air he is in
var _ends: Array = []            # {name, group, at, way}: where such a place begins, and which way it goes from there
var _told := {}                  # ... and how often it was told
var leaves := []                 # lessons that are not asked now
var _kerb_on := {}               # where a kerb, or the first edge, is pointed to -> [its edge, how far along it]
var _sites := {}                 # what -> where in the place
var _since := {}                 # lesson -> seconds since it was first asked
var _look := 0.0
var _first: Array = []           # {at, kind}: where the first grind is easiest
var _first_kind := ""            # ... what the one is that is pointed to
var _rims: Array = []            # edges one can drop in over: [from, to, into the bowl]
var _rim_told := 0
var _rim_t := 0.0                # seconds until it is looked at again ...
var _rim := false                # ... and how it was
var _pushed := 0.0               # s that he has been pushing
var roofed := false              # he is in a pipe (there is a roof close over him): no arrow there
var _roof_t := 0.0
var edge_near := false           # there is an edge beside him that can be ground: what he holds LOCK for is that
var answer := ""                 # what was missing, for who has just done what was asked for and not got it
var wall_try := {}               # he has jumped with the lesson of the wall there: {far, along, into}, {} when none is near
var wall_rode := false           # ... he has ridden into it with LOCK down
var wall_held := false           # ... and LOCK was down in the air
var _wall_on := false
var _wall_seen := {}             # the wall as it was while he rode at it with LOCK held
var _wall_look_t := 9.0          # ... and how long ago that was
var _wall_t := 9.0               # s since then
var _sim: SkaterSim = null
var _curve_held := false         # POP was down as the curve went by under him ...
var _kerb_pop := false
var _air_off := false            # ... and he has gone off the wall with it
var _walls := 0                  # curves he has gone through since he was told about them
var _in_curve := false


func begin() -> void:
	_t = REST - FIRST
	_on = false
	_line_over = false
	_run_s = 0.0
	_last = false
	_said_last = false
	_read = 0.0
	asking = ""
	text = ""
	a = 0.0
	_asked = {}
	_walls = 0
	_in_curve = false
	_curve_held = false
	_air_off = false
	wall_try = {}
	_wall_seen = {}
	_wall_on = false
	answer = ""
	_wound = 0.0
	target = null
	_count()
	if done_n >= of:
		_said_last = true


## The place: the obstacles' names by number, and their edges.
func know(names: Dictionary, edges: EdgeSet) -> void:
	_ends.clear()
	for p: EdgeSet.Poly in edges.polys:
		var nm := String(names.get(p.group, ""))
		if PLACES.has(nm) and p.pts.size() > 1:
			for k: Array in [[0, 1], [-1, -2]]:
				var way: Vector3 = p.pts[k[1]] - p.pts[k[0]]
				_ends.append({"name": nm, "group": p.group, "at": p.pts[k[0]], "way": Vector2(way.x, way.z).normalized()})
	_sites.clear()
	_kerb_on.clear()
	for p: EdgeSet.Poly in edges.polys:
		var what: String = KINDS.get(p.kind, "")
		if what == "kerb":
			# (not at its ends, which slope or turn: there is nothing to roll up on)
			if not _sites.has(what):
				_sites[what] = PackedVector3Array()
			var s := minf(1.0, p.length * 0.5)
			while s <= maxf(p.length - 1.0, p.length * 0.5):
				var q: Vector3 = edges.at(p.id, s)[0]
				_sites[what].append(q)
				_kerb_on[q] = [p.id, s]
				s += EVERY
		elif what != "":
			if not _sites.has(what):
				_sites[what] = PackedVector3Array()
			var last := Vector3.INF
			for i in p.pts.size() - 1:
				var n := maxi(1, int(ceil(p.pts[i].distance_to(p.pts[i + 1]) / EVERY)))
				for k in n + 1:
					var q := p.pts[i].lerp(p.pts[i + 1], float(k) / n)
					if last == Vector3.INF or last.distance_to(q) >= EVERY * 0.8:
						_sites[what].append(q)
						last = q
	_first.clear()
	for p: EdgeSet.Poly in edges.polys:
		if RIDE_TO.has(p.kind) and p.length >= FIRST_LONG and _level(p):
			var s := minf(1.0, p.length * 0.5)
			while s < p.length:
				var q: Vector3 = edges.at(p.id, s)[0]
				_first.append({"at": q, "kind": p.kind})
				_kerb_on[q] = [p.id, s]
				s += EVERY
	_rims.clear()
	for p: EdgeSet.Poly in edges.polys:
		if p.kind == "coping":
			for i in p.pts.size() - 1:
				var out := p.out if p.outs.is_empty() else p.outs[i]
				if out != Vector3.ZERO:
					_rims.append([p.pts[i], p.pts[i + 1], out])


## The arrow stays on what it points to: the other is not so much nearer.
static func _stays(old: Vector3, other: Vector3, sim: SkaterSim) -> bool:
	var d := Vector2(old.x - sim.pos.x, old.z - sim.pos.z).length()
	return d < REACH and d < Vector2(other.x - sim.pos.x, other.z - sim.pos.z).length() * KEEPS + KEEPS_M


## The walls that can be ridden, where a lesson points to them.
func know_walls(spots: Array) -> void:
	var w := PackedVector3Array()
	for k: Array in WALL_SPOTS:
		if spots.any(func(s: Dictionary) -> bool: return s.get("kind", "") == "wall" and s.get("name", "") == k[0]):
			w.append(k[1])
	if not w.is_empty():
		_sites["wall"] = w


static func _level(p: EdgeSet.Poly) -> bool:
	var lo := p.pts[0].y
	var hi := lo
	for q: Vector3 in p.pts:
		lo = minf(lo, q.y)
		hi = maxf(hi, q.y)
	return hi - lo <= FIRST_LEVEL


## The low wall (or rail) a first grind is easiest on that is nearest, however far, or null.
func first_edge(sim: SkaterSim) -> Variant:
	var v := Vector2(sim.vel.x, sim.vel.z)
	var best: Variant = null
	var least := 1.0e9
	for f: Dictionary in _first:
		var q: Vector3 = f.at
		if q.y - sim.pos.y < float(FIRST_UP[0]) or q.y - sim.pos.y > float(FIRST_UP[1]):
			continue
		var d := Vector2(q.x - sim.pos.x, q.z - sim.pos.z)
		if run and not _ahead(d, v, RUN_EDGE):
			continue
		var far := d.length() * (BEHIND if d.dot(v) < 0.0 else 1.0)
		if far < least:
			least = far
			best = q
			_first_kind = f.kind
	return best


## In a run: it is before him, and near.
static func _ahead(d: Vector2, v: Vector2, most: float) -> bool:
	return d.length() <= most and (d.length() < 2.0 or v.length() < 0.5 or d.normalized().dot(v.normalized()) >= RUN_AHEAD)


## Where the nearest is that it can be done on, or null: there is none near. What nothing is known of can be done anywhere: Vector3.INF.
func site(id: String, sim: SkaterSim) -> Variant:
	if id == "lock" and not _first.is_empty():
		return first_edge(sim)
	var what: String = SITES.get(id, "")
	if what == "" or not _sites.has(what):
		return Vector3.INF
	var up: Array = UPS[what]
	var v := Vector2(sim.vel.x, sim.vel.z)
	var best: Variant = null
	var least := REACH
	for q: Vector3 in _sites[what]:
		var d := Vector2(q.x - sim.pos.x, q.z - sim.pos.z)
		if absf(d.x) > REACH or absf(d.y) > REACH or q.y - sim.pos.y < float(up[0]) or q.y - sim.pos.y > float(up[1]):
			continue
		# (the kerb is lit where it is, and has to be before him: "a lit kerb" with none in view)
		if (run or what == "kerb") and not _ahead(d, v, RUN_REACH if run else REACH * 1.5):
			continue
		# (a wall is there for who is before it)
		if what == "wall" and not _before_wall(q, sim.pos):
			continue
		var far := d.length()
		if d.dot(v) < 0.0:
			far *= BEHIND
		if far < least:
			least = far
			best = q
	if best != null and what == "wall":
		best = Vector3(best.x, sim.pos.y + 1.2, best.z)
	return best


static func _before_wall(q: Vector3, at: Vector3) -> bool:
	for k: Array in WALL_SPOTS:
		if (k[1] as Vector3).distance_to(q) < 0.01:
			return (at - q).dot(k[2]) > 0.2
	return true


func _count() -> void:
	var now := LESSONS.filter(func(l): return not l[0] in leaves)
	of = now.size()
	done_n = now.filter(func(l): return known.has(l[0])).size()


## The edge of the thing that is meant, to be lit: {poly, s}, or {}.
func lit_edge() -> Dictionary:
	if not asking in ["kerb", "lock"] or not _on or a <= 0.0 or not target is Vector3 or not _kerb_on.has(target):
		return {}
	return {"poly": _kerb_on[target][0], "s": _kerb_on[target][1]}


## From the beginning.
func forget() -> void:
	known.clear()
	away.clear()
	_since.clear()
	late = 0
	_said_last = false
	_count()


func on_event(e: Dictionary) -> void:
	for l: Array in LESSONS:
		if e.e == l[1] and not e.get("wall", false):
			_learned(l[0])
	if e.e == "lock":
		for p: Dictionary in _ends:
			if p.group == int(e.get("group", -1)):
				_learned(p.name)
	if e.e == "air" and e.get("kind", "") == "pop":
		if e.get("late", false):
			late += 1
		elif asking == "late" and _read > LATE_LEAST:
			_learned("late")
	if e.e == "air":
		_air_off = e.get("kind", "") == "pop" and e.get("vert", false) and _curve_held
		_curve_held = false
		_wall_on = e.get("kind", "") == "pop" and _wall_wanted() and _sim != null
		wall_try = _wall_by(_sim) if _wall_on else {}
		# (who was not asked to has to be at the wall, and go at it)
		if not _tries("wall") and (wall_try.is_empty() or float(wall_try.get("far", 9.0)) > WALL_ASIDE or float(wall_try.get("into", 0.0)) < WALL_INTO):
			_wall_on = false
			wall_try = {}
		wall_held = false
		wall_rode = false
		_wall_t = 0.0 if _wall_on else 9.0
	elif e.e == "wall":
		_wall_on = false
		_wall_t = 9.0
	elif e.e in ["brush", "stumble", "bail"] and _wall_wanted() and _wall_look_t < 0.4 and not _wall_seen.is_empty():
		# (he held LOCK and rode into it)
		wall_try = _wall_seen
		wall_held = true
		wall_rode = true
		_wall_t = 0.0
		if not _tries("wall") and (float(wall_try.far) > WALL_ASIDE or float(wall_try.into) < WALL_INTO):
			wall_try = {}
			_wall_t = 9.0
		elif e.e != "bail":
			answer = wall_words(wall_try, true, Controls.last_device_pad, true)
	elif e.e == "land":
		# (POP held through the curve and let go of at the top, and he is down again: that is it, whether or not his legs gave so much that the simulation says so)
		if _air_off:
			_learned("pump")
		if _wall_on and wall_held and not wall_try.is_empty():
			answer = wall_words(wall_try, wall_held, Controls.last_device_pad)
		_wall_on = false
	elif e.e == "lock" and _air_off:
		_learned("pump")
	if e.e in ["land", "lock", "bail", "wall"]:
		_air_off = false
	# (a kerb is rolled up on, with POP held; who jumps at it or rolls into it has seen nothing happen, four times)
	if _tries("kerb") and target is Vector3 and _sim != null and Vector2(target.x - _sim.pos.x, target.z - _sim.pos.z).length() < KERB_BY:
		var pop := Bindings.name_of("pop", Controls.last_device_pad)
		if e.e == "air" and e.get("kind", "") == "pop":
			_kerb_pop = true
		elif e.e == "land" and _kerb_pop:
			answer = "The kerb: keep %s held, no jump" % pop
		elif e.e in ["brush", "stumble"]:
			answer = "The kerb: hold %s before you reach it" % pop
	if e.e in ["land", "lock", "bail", "wall"]:
		_kerb_pop = false
	if e.e == "bail":
		_t = minf(_t, REST - 1.0) if not _on else _t
	elif e.e == "respawn":
		falls += 1
	elif e.e == "grind_end":
		if e.get("stall", false):
			_learned("stall")
	elif e.e == "drop_in":
		_learned("drop")
	elif e.e == "land":
		var spun := absf(float(e.get("spin", 0.0)))
		# (a whole turn is one, wound up or off a ramp)
		if spun >= SPUN and (_wound >= WOUND or e.get("kind", "") == "pop"):
			_learned("spin")
		elif spun >= TURNED and _tries("spin") and _sim != null and _sim.takeoff_kind == "pop":
			answer = spin_words(_sim, Controls.last_device_pad)


## That is what he has been asked for, and it may still be there (over a line that is open it is not).
func _tries(id: String) -> bool:
	return on and asking == id and not known.has(id) and not away.has(id)


## He has never ridden a wall, and tries to: with LOCK down, at a wall, where there is no edge (asked for or not: the fresh player of round 3 tried it on three walls, and "no sentence told me what was missing").
func _wall_wanted() -> bool:
	return _tries("wall") or may and not known.has("wall") and not edge_near


## It has been asked for, and is not done.
func asked_for(id: String) -> bool:
	return _tries(id) and _on


## What was missing to a whole turn.
static func spin_words(sim: SkaterSim, pad: bool) -> String:
	var turn := Bindings.name_of("turn_r" if sim.spin_total > 0.0 else "turn_l", pad)
	var s := "Hold %s longer" % Bindings.name_of("pop", pad)
	if sim.takeoff_up.y <= FLAT:
		s = "On flat ground it comes round"
	elif sim.spin_wound < WOUND:
		s = "Hold %s and %s together first" % [Bindings.name_of("pop", pad), turn]
	elif sim.turn_rel > TURN_LET:
		s = "Keep %s down until you land" % turn
	return "A 180. " + s


## The wall that is nearest to him: how far beside him, and how fast he goes along it and into it. {}: there is none.
static func _wall_by(sim: SkaterSim) -> Dictionary:
	if sim.wq == null:
		return {}
	var best := {}
	var a := sim.pos + Vector3.UP * 0.7
	for k in WALL_WAYS:
		var d := Vector3(cos(TAU * k / WALL_WAYS), 0.0, sin(TAU * k / WALL_WAYS))
		if not sim.wq.ray(a, a + d * WALL_LOOK) or absf(sim.wq.hit_n.y) > 0.3:
			continue
		# (what is knee-high is no wall)
		var at := sim.wq.hit_pos
		var n0 := sim.wq.hit_n
		var far0 := (a - at).dot(Vector3(n0.x, 0.0, n0.z).normalized())
		if not sim.wq.ray(a + Vector3.UP * WALL_TALL, a + Vector3.UP * WALL_TALL + d * (far0 + 0.5)) or absf(sim.wq.hit_n.y) > 0.3:
			continue
		sim.wq.hit_pos = at
		sim.wq.hit_n = n0
		var n := Vector3(sim.wq.hit_n.x, 0.0, sim.wq.hit_n.z).normalized()
		var far := (a - sim.wq.hit_pos).dot(n)
		if best.is_empty() or far < float(best.far):
			var v := Vector3(sim.vel.x, 0.0, sim.vel.z)
			best = {"far": far, "along": v.slide(n).length(), "into": -v.dot(n)}
	return best


## Why it was not ridden, as a thing to do.
## `riding`: LOCK was down all the way, as he rode at it: what is not known is not said ("Missed the wall: hold L before you reach it", to who had it down, in a manual, at a planter).
static func wall_words(w: Dictionary, held: bool, pad: bool, riding := false) -> String:
	var lock := Bindings.name_of("lock", pad)
	if w.is_empty() or float(w.far) > WALL_FAR and float(w.into) <= float(w.along) * WALL_STEEP:
		return "Too far from the wall: ride up to it"
	if float(w.into) < -0.2:
		return "Away from the wall: ride at it on a slant"
	if float(w.into) > float(w.along) * WALL_STEEP and float(w.into) > WALL_SLOW:
		return "Too straight at the wall: more along it"
	if float(w.along) < WALL_SLOW or Vector2(w.along, w.into).length() < WALL_LEAST:
		return "Too slow for the wall: push first"
	if riding:
		return ""
	return "Hold %s before you reach the wall" % lock if not held else "Missed the wall: hold %s before you reach it" % lock


## What is said instead of what the simulation says of an edge, to who has jumped at a wall because he was asked to ("": nothing).
func instead(pad: bool) -> String:
	return wall_words(wall_try, wall_held, pad, wall_rode) if _wall_t < ANSWER and not wall_try.is_empty() and wall_held and _wall_wanted() or _wall_t < ANSWER and not wall_try.is_empty() and _tries("wall") else ""


## The line that is open has so many places.
func on_places(n: int) -> void:
	if n >= 2:
		_learned("link")


## A line was paid, or lost.
func line_over() -> void:
	_line_over = true


## The rule of the game is to be said now, to who has not read it (`rule` in `known`; to have made a x 2 is not to have read it): in a run, once, when the first line is over or half a minute has gone. (It waited for the first grind, and for an edge: the last critic of round 6 found it on a page at frame 18,588.)
func _rule_due() -> bool:
	return run and on and not known.has("rule") and not "link" in leaves and not away.has("link") and int(_asked.get("link", 0)) < RUN_TIMES and (_line_over and _run_s > RULE_FROM or _run_s > RULE_AT)


func _learned(id: String) -> void:
	if known.has(id):
		return
	known[id] = true
	_count()
	# (the rule stands until it has been read)
	if asking == id and not (id == "link" and run and not known.has("rule")):
		_on = false
		_t = REST - (NEXT_PUSH if id == "push" else (RUN_NEXT if run and not early and not id in RUN_FIRST else NEXT))


## It is the word about getting up, which is no lesson.
func lying() -> bool:
	return _up


## It is one of the list, which has its marks.
func listed() -> bool:
	return not _up and not _apart()


## What stands there is said once or twice in a game, whether there are lessons or not.
func _apart() -> bool:
	return asking == "late" or asking == "drop" or PLACES.has(asking) or asking == "lock" and not on and grind_too


## On which side of him what he comes at is: -1 left, 1 right.
var _side := 0
var _spot := Vector3.ZERO        # ... and where it begins


## The place he comes at and has not been told about often enough, or "".
func _at_place(sim: SkaterSim) -> String:
	var v := Vector2(sim.vel.x, sim.vel.z)
	if v.length() < PLACE_V or not known.has("pop"):
		return ""
	for p: Dictionary in _ends:
		var d := Vector2(p.at.x - sim.pos.x, p.at.z - sim.pos.z)
		var along := d.dot(p.way)
		if not known.has(p.name) and along > PLACE_NEAR and along < minf(PLACE_FAR, v.length() * PLACE_S) and absf(d.cross(p.way)) < PLACE_ASIDE \
				and v.normalized().dot(p.way) > PLACE_COS and absf(p.at.y - sim.pos.y) < PLACE_UP:
			_side = int(signf(p.way.cross(d)))
			_spot = p.at
			return p.name
	return ""


## (ten times a second: there are hundreds of edges)
func _at_rim_now(sim: SkaterSim, dt: float) -> bool:
	_rim_t -= dt
	if _rim_t <= 0.0:
		_rim_t = RIM_LOOK
		_rim = at_rim(sim)
	return _rim


## He rolls at the edge of a bowl, from outside.
func at_rim(sim: SkaterSim) -> bool:
	var v := Vector3(sim.vel.x, 0.0, sim.vel.z)
	if sim.state != SkaterSim.S.RIDE or v.length() < RIM_V or sim.up.y < 0.97 or not known.has("pop"):
		return false
	var far := minf(RIM_FAR, v.length() * RIM_S)
	for r: Array in _rims:
		var a: Vector3 = r[0]
		var out: Vector3 = r[2]
		if absf(a.y - sim.pos.y) > 0.25 and absf(r[1].y - sim.pos.y) > 0.25:
			continue
		var d := (a - sim.pos).dot(out)
		if d < RIM_NEAR or d > far or v.normalized().dot(out) < RIM_COS:
			continue
		# where he comes to it, and whether the edge is there
		var t: Vector3 = r[1] - a
		t.y = 0.0
		var at := sim.pos + v * (d / v.dot(out)) - a
		var along := at.dot(t.normalized())
		if along > -0.2 and along < t.length() + 0.2:
			_spot = a + t.normalized() * along
			return true
	return false


## There is something to be told that is no part of the list.
func _owes() -> bool:
	return may and late >= LATE_AFTER and not known.has("late")


## The grind is told of to who has never ground, in any run (Ryan had played for a day).
func _grind_owed() -> bool:
	return may and grind_too and not on and not known.has("lock") and not away.has("lock") and int(_asked.get("lock", 0)) < TWICE


## There is a lesson to be read (and so to be skipped).
func stands() -> bool:
	return a >= 0.2 and asking != "" and (on or may and _apart()) and not _up


## ... and somebody reads it: not the arrow of the first grind outside the first run, which stands there for half a minute.
func reads() -> bool:
	return stands() and not (asking == "lock" and not on)


## Not now and not again.
func skip() -> bool:
	if not stands():
		return false
	if asking == "link":
		known["rule"] = true
	_learned(asking)
	_t = minf(_t, REST - NEXT)
	return true


static func words(s: String, pad: bool, side := 0) -> String:
	s = s.replace("{aside}", "the left stick" if pad else "%s or %s" % [Bindings.name_of("left"), Bindings.name_of("right")])
	if s.contains("{lean}"):
		s = s.replace("{lean}", "Lean to it" if side == 0 else (("Stick left" if side < 0 else "Stick right") if pad else "Press " + Bindings.name_of("left" if side < 0 else "right")))
	for k: Array in [["{lr}", "left", "right"], ["{fb}", "fwd", "back"]]:
		if s.contains(k[0]):
			s = s.replace(k[0], "the left stick" if pad else "%s and %s" % [Bindings.name_of(k[1]), Bindings.name_of(k[2])])
	if s.contains("{push}"):
		s = s.replace("{push}", "the stick up, or %s" % Bindings.name_of("push", true) if pad else "%s or %s" % [Bindings.name_of("fwd"), Bindings.name_of("push")])
	# (the push that has no trap: W is the nose manual as well)
	if s.contains("{pushkey}"):
		s = s.replace("{pushkey}", Bindings.name_of("push", pad))
	# (the stick is let go of, not "the stick up", which is push everywhere else)
	if pad and s.contains("Let go of {fwd}"):
		s = s.replace("Let go of {fwd}", "Let go of the stick")
	if s.contains("{fwd}"):
		s = s.replace("{fwd}", "the stick up" if pad else Bindings.name_of("fwd"))
	for k: String in ["pop", "flip", "grab", "lock", "turn_l", "turn_r", "back"]:
		if s.contains("{" + k + "}"):
			s = s.replace("{" + k + "}", Bindings.name_of(k, pad))
	return s


## What POP does for who lies there, or walks to his board: first it makes haste, the second time he is on it.
static func again(sim: SkaterSim) -> String:
	return "twice: straight back on" if sim.hurried < 0.0 else "straight back on"


## ... and what is said of it (the third fresh person took "Space: up" for all there is, and lay there for two and a half seconds).
static func lying_words(pop: String, hurried: bool) -> String:
	return "%s again: straight back on" % pop if hurried else "He gets up by himself. %s twice: straight back on" % pop


## What is said to who stands still and does not know how to go on (true: it is wanted): to the same player so often and no more, and gone when he rolls. It takes the place of a lesson.
func stand_wants(stands: bool, stand_t: float, free: bool) -> bool:
	if not stands:
		_stand_on = false
		return false
	if not free or stand_t < STAND_HINT or stood >= STAND_TIMES and not _stand_on:
		return false
	if not _stand_on:
		_stand_on = true
		stood += 1
	return true


static func stand_words(pad: bool) -> String:
	return "Stick up, or %s: push" % Bindings.name_of("push", true) if pad else "%s: push" % Bindings.name_of("fwd")


## `free`: there is nothing else to look at: no line with anything at stake is open.
func tick(dt: float, sim: SkaterSim, free := true) -> void:
	_t += dt
	_run_s += dt
	_feel(sim)
	if not known.has("push"):
		_pushed = _pushed + dt if _pushes(sim) else 0.0
		if _pushed >= PUSHED:
			_learned("push")
	for id: String in _since:
		_since[id] += dt
		if _since[id] > LONG and not known.has(id) and id != "pop":
			away[id] = true
	_sim = sim
	_roof_t -= dt
	if _roof_t <= 0.0 and sim.wq != null:
		_roof_t = ROOF_LOOK
		roofed = target is Vector3 and sim.wq.ray(sim.pos + Vector3.UP * 1.0, sim.pos + Vector3.UP * ROOF)
	_wall_t += dt
	_wall_look_t += dt
	if sim.state == SkaterSim.S.RIDE and sim.manual == 0 and (sim._bits & SkaterSim.B_LOCK) != 0 and _wall_look_t >= WALL_EVERY and _wall_wanted():
		_wall_look_t = 0.0
		_wall_seen = _wall_by(sim)
		if not _wall_seen.is_empty() and float(_wall_seen.far) > WALL_NEAR:
			_wall_seen = {}
	if sim.state == SkaterSim.S.AIR:
		_wound = sim.spin_wound
		wall_held = wall_held or _wall_on and (sim._bits & SkaterSim.B_LOCK) != 0
	var pad := Controls.last_device_pad
	var want := false
	_back = sim.state == SkaterSim.S.BAIL or _back and sim.state == SkaterSim.S.RIDE and "stands" in sim and bool(sim.get("stands"))
	if sim.state == SkaterSim.S.BAIL:
		# (it can be read when the first press counts, after 0.55 s)
		want = falls < 3 and sim.bail_t > 0.32 and sim.bail_t < (3.6 if sim.waits else SkaterSim.DOWN_T - 0.3) and not sim.stay_down and (_up or a <= 0.0)
		if want:
			_up = true
			text = lying_words(Bindings.name_of("pop", pad), sim.hurried >= 0.0)
			note = ""
	elif stand_wants("stands" in sim and bool(sim.get("stands")), (float(sim.get("stand_t")) if "stand_t" in sim else 0.0) + (STAND_HINT - STAND_BACK if _back else 0.0), free):
		want = true
		text = stand_words(pad)
		note = ""
	else:
		if _up:
			# it goes with the fall
			want = false
			if a <= 0.0:
				_up = false
		elif _last:
			want = free and not closed
			if _t > LAST_T:
				_last = false
		elif _on and closed:
			# (the first minute is over: what was asked goes, and nothing is asked any more)
			_on = false
			_t = 0.0
		elif _on:
			if asking == "late" and a > 0.5:
				_read += dt
			# (in a run only the time counts in which it is there to be read)
			if run and not free:
				_t -= dt
			if a > 0.5:
				_seen_t += dt
				_off_t = 0.0
			else:
				_off_t += dt
			if run and asking == "link" and _seen_t >= RULE_READ:
				known["rule"] = true
			if known.has(asking) and not (asking == "link" and run and not known.has("rule")):
				_on = false
				_t = 0.0
			# (where the first edge is has time: the rule is said once)
			elif asking == "lock" and _rule_due():
				_on = false
				_t = REST - NEXT
			elif asking == "late" and _read > LATE_READ:
				_learned("late")
			elif PLACES.has(asking) and _at_place(sim) != asking or asking == "drop" and not _at_rim_now(sim, dt):
				_on = false
				_t = REST - NEXT
			elif away.has(asking):
				_on = false
				_t = REST - NEXT
			# (in a run what could be read, and has gone for something else, does not come again: "shown again and again", the eighth fresh person. Where the first edge is stands until he is there)
			elif run and asking != "lock" and not PLACES.has(asking) and asking != "drop" and _off_t > GONE and _seen_t >= 0.4 + 0.22 * text.replace("\n", " ").split(" ", false).size():
				_on = false
				_t = REST - AWAY
			# (who is new and jumps already has seen how he is pushed, and rolls without it: how to grind is what he is waiting for)
			elif early and asking == "push" and (known.has("pop") and _t > PUSH_EARLY or _t > PUSH_WAIT and Vector2(sim.vel.x, sim.vel.z).length() > 2.0):
				_asked["push"] = TWICE
				_on = false
				_t = REST - NEXT
			elif _t > (SHOW_LOCK if asking == "lock" and (not run or early) else (RUN_SHOW if run else SHOW)):
				_on = false
				_t = REST - AWAY
			else:
				# it goes when there is nothing near any more that it can be done on
				_look -= dt
				if _look <= 0.0:
					_look = LOOK
					var at: Variant = site(asking, sim)
					if at == null:
						_on = false
						_t = REST - NEXT
						_asked[asking] = int(_asked.get(asking, 1)) - 1
					if at is Vector3 and at != Vector3.INF and target is Vector3 and _stays(target, at, sim):
						at = Vector3(target.x, at.y if asking == "wall" else target.y, target.z)
					target = at if at != null and at != Vector3.INF else (_spot if PLACES.has(asking) or asking == "drop" else null)
			want = _on and free
		elif (may or on) and not closed and free and sim.state == SkaterSim.S.RIDE and sim.stumble_t <= 0.0 and a <= 0.0:
			var p := _at_place(sim) if may and not run and not _ends.is_empty() else ""
			if p != "" and int(_told.get(p, 0)) < PLACE_TIMES:
				_told[p] = int(_told.get(p, 0)) + 1
				_t = 0.0
				_look = 0.0
				_on = true
				asking = p
			elif on and not run and not known.has("drop") and _rim_told < RIM_TIMES and _at_rim_now(sim, dt):
				_rim_told += 1
				_t = 0.0
				_look = 0.0
				_on = true
				asking = "drop"
			elif (on or _owes() and not run or _grind_owed()) and _t > REST:
				_next(sim)
			want = _on or _last
		if asking != "" and not _up and not _stand_on:
			for l: Array in LESSONS:
				if l[0] == asking:
					text = words(l[2], pad)
			if asking == "lock" and target is Vector3 and Vector2(target.x - sim.pos.x, target.z - sim.pos.z).length() > THERE:
				text = RIDE_TO.get(_first_kind, text)
			if asking == "late":
				text = words(LATE, pad)
			elif PLACES.has(asking):
				text = words(PLACES[asking], pad, _side)
			elif asking == "drop":
				text = words(DROP, pad)
			note = "%s skips it" % Bindings.name_of("hints", pad)
	if not (on or may and _apart() or _stand_on) and sim.state != SkaterSim.S.BAIL:
		want = false
	if not want or not _on:
		target = null
	# (a fall has its own word, which comes at once)
	a = move_toward(a, 1.0 if want else 0.0, dt / (0.25 if want else (0.07 if sim.state == SkaterSim.S.BAIL and not _up else 0.18)))


## He pushes: the key, or the stick up.
static func _pushes(sim: SkaterSim) -> bool:
	return sim.state == SkaterSim.S.RIDE and ((sim._bits & SkaterSim.B_PUSH) != 0 or sim._in != null and sim._in.y > 0.35)


## The foot of a wall goes by under him, and he does nothing about it.
func _feel(sim: SkaterSim) -> void:
	if sim.state != SkaterSim.S.RIDE or sim.curve_acc < CURVE_OVER:
		_in_curve = false
	elif sim.curve_acc > CURVE and sim.up.y < STEEP and not _in_curve:
		_in_curve = true
		_walls += 1
	if sim.state == SkaterSim.S.RIDE:
		if _in_curve and sim.up.y < STEEP and sim.loading:
			_curve_held = true
		elif sim.up.y > 0.95 and not sim.loading:
			_curve_held = false


## Who rides up walls is told about walls there and then, if he can jump (how the air is bigger, then how to stand on the lip): in their order
## it would be his turn in half an hour. Otherwise the first that is not done and has not been asked twice.
func _pick(sim: SkaterSim = null) -> String:
	if _rule_due():
		return "link"
	if _walls >= WALLS and known.has("pop"):
		for id: String in ["pump", "stall"]:
			if not known.has(id) and not away.has(id) and asking != id:
				_walls = 0
				return id
	for l: Array in LESSONS:
		# (in a run the six that make a line, and no more: "long lessons inside a timed run")
		if run and not l[0] in RUN_LESSONS:
			continue
		# (the rule of another obstacle is for who has ground one)
		if l[0] == "link" and run and not known.has("lock") and not "lock" in leaves and not away.has("lock"):
			continue
		if not known.has(l[0]) and not l[0] in leaves and not away.has(l[0]) and int(_asked.get(l[0], 0)) < _times(l[0]) and (sim == null or site(l[0], sim) != null):
			return l[0]
	return ""


func _times(id: String) -> int:
	return RUN_TIMES if run and not id in RUN_FIRST else TWICE


func _next(sim: SkaterSim = null) -> void:
	_t = 0.0
	_seen_t = 0.0
	_off_t = 0.0
	if _owes() and not run:
		asking = "late"
		_on = true
		return
	asking = _pick(sim) if on else ("lock" if _grind_owed() and site("lock", sim) != null else "")
	if asking != "":
		_asked[asking] = int(_asked.get(asking, 0)) + 1
		if not _since.has(asking):
			_since[asking] = 0.0
		_look = 0.0
		_on = true
		return
	if not _said_last and done_n >= of:
		_said_last = true
		_last = true
		text = LAST
		note = ""
