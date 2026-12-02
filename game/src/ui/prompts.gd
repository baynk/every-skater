extends RefCounted
## At an edge he can grind, what to press there: for who has never ground, then for the next thing he has not done, one at a time. Ryan, Nov 29: "if I roll up to a ledge, like, how do I
## grind? How do I do like you know, a backside tailslide". The side the edge is on is known, so nobody has to turn a wheel round in his head. Nothing of it changes anything.

const Recipes := preload("res://src/ui/recipes.gd")
const FAR := 3.0                 # metres to the edge
const COS := 0.47                # he goes along it, or at it on a slant (62 degrees), and not across it
const LOW := 0.10                # metres the edge is over his wheels: what is lower is a step, what is higher no jump reaches
const HIGH := 0.80
const LEAST_V := 1.2             # m/s
const AHEAD := 0.7               # s: so far he is looked at ahead
const BESIDE := 1.6              # ... and may come by it
const LONG := 1.2                # metres of it, at least, and as much still before him
const IN := 0.12
const OUT := 0.25
const STAYS := 0.35              # s it stays when it would go, so that it does not blink
const ASK := 0.045               # s between two questions to the grind help, which asks the simulation: every third drawn picture of sixty (0.10 until Nov 30; rounds/04/screens/sign.txt)
const HOPE := 0.35               # s after "now" in which a jump was meant for it
const TIME := 0.75               # s of edge before him, at least: to read it and to press
const STICK := 0.25              # s another edge has to be the nearer one until it is spoken of (the side went to and fro within a second, for a fourth fresh person)
const BRIDGE := 0.0              # s for which what would be taken a moment ago still is: none (0.25 until Nov 30, against gaps; "now" was true in 76 % of its time: rounds/04/screens/sign.txt. The sign itself says it for 0.2 s)
const BRIDGE_HELD := 0.6         # ... and while he crouches for the jump it said ("doing the right thing looks like being told off": the sign went grey as Space went down)
const DOWN := 0.22               # s a side is held down on the edge before he is told to let go of it
const DOWN_UNTIL := 1.3          # ... so long after he came onto it; after that it is his balance
const LOOK := 0.05               # s between two looks for an edge (there are hundreds of them)
const FIVE := 5                  # so many grinds and the edge itself is marked no more (but for who wants it)
const OFF_FROM := 0.22           # s on it before it is said how he gets off
const OFFS := 2                  # so often off a grind by himself, and that is known
const ENOUGH := 8                # so often one thing is said at edges, and then the next one for a while

var on := true                   # the setting
var kept := {}                   # kept between games: "n" grinds made, "off" jumps off one, and every kind by its name
var say := {}                    # what stands there: {id, parts, poly, hand, right, side}
var a := 0.0
var edge := {}                   # the edge it is of: {poly, s, dir (along it, his way)}; kept while it fades
var edge_a := 0.0
var marks := true                # the edge itself is marked
var in_grind := false
var wants := false               # there is something to be said here (a lesson makes room)
var for_test := false            # what stands there stands
var waits := false               # something more is to be learned first
var ask := Callable()            # who can tell which edge a jump with LOCK held would take from here (the grind help): {poly, side (1: it is on his right), t}, or {}
var take := {}                   # ... what it has said last
var soon := Callable()           # the edge a jump would take a moment from now, as he rolls (-1: none): called in every picture in which he could, with true when it is to be looked again (ahead.gd)
var touches := Callable()        # would he run into it before he could jump (an edge)? Then it is not now, whatever the help says
const FOUR := 1.1                # s of edge before him that a line of two directions wants to be read
var can := false                 # a jump now would take it (and perhaps not a moment later)
var takes := false               # it is the edge that is said here
var could := Callable()          # can anything be done about it: a jump would take it, or one thing would make it so (an edge, whether it would)? Where not there is no line
var beside := 0.5                # m: how far beside it he is
var sees := Callable()           # is that place in the picture?
var at_edge_t := 9.0             # s since there was an edge beside him or before him that can be ground
const STILL := 25.0               # s after a miss
var still_t := 0.0                # s for which the sign at an edge still speaks to who has made them all and misses one
var just_missed := false         # it said now, he did it, and came down on the ground: not told of yet
var _ask_t := 0.0
var _look_on := true              # the look a moment ahead is to be begun again
var _bridge := 0.0
var _other := 0.0
var _takes_t := 9.0              # s since it said now
var _hoped := false              # he has jumped for it
var _down_t := 0.0               # s for which a side has been held down on the edge
var _hold := 0.0
var _look := 0.0
var _seen := {}                  # what was found at the last look
var _told := {}                  # what was said at edges -> at how many of them
var _at := -1                    # the edge it was counted at


func made() -> int:
	return int(kept.get("n", 0))


func knows(type: String) -> bool:
	return int(kept.get(type, 0)) > 0


## What he does is looked at: a grind that counts, and a jump off one.
## `held`: LOCK is down.
func on_event(e: Dictionary, held := false) -> void:
	match e.e:
		"air":
			_hoped = e.get("kind", "") == "pop" and held and _takes_t < HOPE
		"lock", "missed", "bail", "wall":
			_hoped = false
			if e.e == "lock":
				still_t = 0.0
		"land":
			just_missed = _hoped or just_missed
			_hoped = false
		"grind_end":
			if e.get("why", "") != "bail" and not e.get("stall", false) and LineScore._grind_counts({"stall": false, "dur": float(e.get("dur", 0.0)), "len": float(e.get("len", 0.0))}):
				kept["n"] = made() + 1
				var t := String(e.get("type", ""))
				kept[t] = int(kept.get(t, 0)) + 1
			if e.get("why", "") == "pop":
				kept["off"] = int(kept.get("off", 0)) + 1


## He jumped for an edge and it was none: the sign at edges stays for a while, also for who has made every grind.
func miss() -> void:
	still_t = STILL


## He has made them all.
func all_done() -> bool:
	return made() > 0 and next(false) == "" and next(true) == ""


## The next thing to be done at an edge of this kind, or "": everything has been.
func next(bar := false) -> String:
	if made() == 0:
		return "grind"
	var all := Recipes.LADDER.filter(func(t): return not knows(t) and not (t == "smith" and knows("feeble")))
	# (what wants two directions with the two keys waits until five have been made: "four keys at once about four minutes in. Far too much", a fresh person)
	var of := all.filter(func(t): return (Recipes.GRINDS[t] as Array).size() < 2 and not t in Recipes.LATE or made() >= FIVE)
	if of.is_empty() and not all.is_empty():
		return "grind"
	# (one that has been said at many edges and not done waits until the others have had their turn)
	var fresh := of.filter(func(t): return int(_told.get(t, 0)) < ENOUGH)
	if fresh.is_empty() and not of.is_empty():
		for t: String in of:
			_told.erase(t)
		fresh = of
	if fresh.is_empty():
		return ""
	var t: String = fresh[0]
	return "feeble" if t == "smith" and bar else t


## What it says: words, keys as [action], keys together as [action, "+", action], and the side the edge is on as {"edge": -1 left, 1 right}. (A first reader of the pictures did not know
## which edge was meant, whether he jumps as he presses or lets go, and when the second key comes: so the side is said, what is held, and what is let go of; the direction is held with LOCK before the jump: Recipes.LATE. Space first: LOCK alone, rolling, is a manual.)
static func parts(id: String, at: Dictionary) -> Array:
	if id == "again":
		return [{"edge": 1 if bool(at.get("right", true)) else -1}]
	if id == "off":
		return [["left"], ["right"], "balance", ["pop"], "jump off"]
	if id == "loose":
		return ["Let go of", [String(at.get("key", "left"))]]
	var out: Array = [{"edge": 1 if bool(at.get("right", true)) else -1}, "Hold"]
	var both: Array = ["pop", "+", "lock"]
	if id == "grind":
		return out + [both, ", let go of", ["pop"], "grind"]
	var held: Array = []
	for k: String in Recipes.stick(id, int(at.get("side", 1))):
		held.append_array(["+", k] if not held.is_empty() else [k])
	if id in Recipes.LATE:
		out.append_array([both, ", let go of", ["pop"], ", coming down", held])
	else:
		# ("keep W": the direction stays down until he stands on it; who let go of all of it got a plain 50-50, twice, the fresh player of round 3, and one who let go three frames too early, with "only" beside it, the fresh player of round 5)
		out.append_array([both + (["+"] + held if not held.is_empty() else []), ", let go of", ["pop"]] + ([", keep", held] if not held.is_empty() else []))
	out.append("try: " + Recipes.named(id, bool(at.get("right", true)), bool(at.get("faces", true))))
	return out


## The edge he can grind if he jumps here, beside him or where he goes, or {}: {poly, s, at, right (it is on his right), side (the side the solid of it is on, as the simulation takes
## it: -1 left, 1 right), faces (his chest is to the right), bar, dir (along it: 1 or -1), far}.
static func near(sim: SkaterSim) -> Dictionary:
	if sim.state != SkaterSim.S.RIDE or not sim.grounded or sim.up.y < 0.9 or sim.stumble_t > 0.0 or sim.edges == null:
		return {}
	var hv := Vector3(sim.vel.x, 0.0, sim.vel.z)
	if hv.length() < LEAST_V:
		return {}
	var way := hv.normalized()
	var r := Vector3(FAR, HIGH + 0.2, FAR)
	var best := {}
	var least := 1.0e9
	for id in sim.edges.in_box(sim.pos - r, sim.pos + r):
		var P := sim.edges.polys[sim.edges.seg_poly[id]]
		if P.kind == "coping" or P.kind == "kerb" or P.length < LONG or sim._spent(P.id, 0.6):
			continue
		var p0: Vector3 = sim.edges.seg_a[id]
		var ab: Vector3 = sim.edges.seg_b[id] - p0
		var ht := Vector3(ab.x, 0.0, ab.z)
		if ab.length() < 1.0e-4 or ht.length() < 0.2 * ab.length():
			continue
		var t := ht.normalized() * (1.0 if way.dot(ht) >= 0.0 else -1.0)
		var c := way.dot(t)
		if c < COS:
			continue
		var f := clampf(EdgeSet.closest_t(p0, p0 + ab, sim.pos), 0.0, 1.0)
		var q := p0 + ab * f
		var d := Vector3(sim.pos.x - q.x, 0.0, sim.pos.z - q.z)
		var h := q.y - sim.pos.y
		if d.length() > FAR or h < LOW or h > HIGH:
			continue
		# there is as much of it before him still
		var s: float = P.cum[sim.edges.seg_index[id]] + f * ab.length()
		var dir := 1 if t.dot(ht) > 0.0 else -1
		var rest: float = P.length - s if dir > 0 else s
		if not P.closed and rest < LONG * (0.4 if d.length() > 1.5 else 1.0):
			continue
		# (what is before him, with the way to where it begins)
		if not P.closed and rest + maxf(0.0, -d.dot(t)) < hv.length() * TIME:
			continue
		# he comes by near enough (or over it) if he goes on as he does
		var rgt := t.cross(Vector3.UP)
		var lat := d.dot(rgt)
		var then := lat + hv.dot(rgt) * AHEAD
		var by := 0.0 if lat * then < 0.0 else minf(absf(lat), absf(then))
		if by > BESIDE:
			continue
		var cost := d.length() + by * 0.7 + (1.0 - c)
		if cost < least:
			var pout := P.out_at(s)
			var right := lat < 0.0
			var side := (1 if pout.dot(rgt) < 0.0 else -1) if pout != Vector3.ZERO else (1 if right else -1)
			# (the far rim of a block: its wood is on his side of it, and nobody comes onto it from here)
			if (side > 0) != right:
				continue
			least = cost
			best = {"poly": P.id, "s": s, "at": q, "right": right, "side": side, "faces": sim.left_foot_front(), "bar": P.bar(), "dir": dir, "far": d.length(), "time": (rest + maxf(0.0, -d.dot(t))) / maxf(hv.length(), 0.1)}
	return best


## The same of an edge that somebody else has found: `hand` 1, it is on his right.
static func of(sim: SkaterSim, poly: int, hand: int) -> Dictionary:
	var P := sim.edges.polys[poly]
	var hv := Vector3(sim.vel.x, 0.0, sim.vel.z)
	var s := 0.0
	var at := P.pts[0]
	var least := 1.0e9
	var t := Vector3.ZERO
	for i in P.pts.size() - 1:
		var f := EdgeSet.closest_t(P.pts[i], P.pts[i + 1], sim.pos)
		var q := P.pts[i].lerp(P.pts[i + 1], f)
		if q.distance_to(sim.pos) < least:
			least = q.distance_to(sim.pos)
			at = q
			s = P.cum[i] + f * (P.cum[i + 1] - P.cum[i])
			t = P.pts[i + 1] - P.pts[i]
	var dir := 1 if hv.dot(t) >= 0.0 else -1
	var right := hand > 0
	return {"poly": poly, "s": s, "at": at, "right": right, "side": hand, "faces": sim.left_foot_front(), "bar": P.bar(), "dir": dir, "far": least}


## `free`: nothing else is said in words.
func tick(dt: float, sim: SkaterSim, free := true) -> void:
	if for_test:
		return
	var now := {}
	can = false
	at_edge_t += dt
	still_t = maxf(0.0, still_t - dt)
	if sim.state != SkaterSim.S.RIDE:
		takes = false
	else:
		# (looked for whoever asks: what missed is told to who was at one, with the prompts off too)
		_look -= dt
		if _look <= 0.0:
			_look = LOOK
			_seen = near(sim)
		if not _seen.is_empty():
			at_edge_t = 0.0
	var id := ""
	in_grind = sim.state == SkaterSim.S.GRIND
	if on and not waits:
		var x: float = sim._in.x if sim._in != null and in_grind else 0.0
		_down_t = _down_t + dt if absf(x) > 0.6 and sim.grind_t < DOWN_UNTIL else 0.0
		var lip: bool = in_grind and sim.edges != null and sim.edges.polys[sim.grind_poly].kind == "coping"
		if in_grind and not lip and _down_t > DOWN:
			id = "loose"
			now = {"poly": sim.grind_poly, "key": "right" if x > 0.0 else "left"}
		elif in_grind and not lip and int(kept.get("off", 0)) < OFFS and sim.grind_t > OFF_FROM:
			id = "off"
			now = {"poly": sim.grind_poly}
		elif sim.state == SkaterSim.S.RIDE:
			now = _seen
			_ask_t -= dt
			_bridge += dt
			if _ask_t <= 0.0:
				_ask_t = ASK
				_look_on = true
				var q: Dictionary = ask.call() if ask.is_valid() and not now.is_empty() else {}
				# (in seconds since it last would; counted in questions it was up to 0.47 s)
				if not q.is_empty() or take.is_empty() or now.is_empty() or _bridge > (BRIDGE_HELD if sim.loading else BRIDGE):
					take = q
					_bridge = 0.0
			if not take.is_empty() and not now.is_empty() and int(take.poly) != int(now.poly):
				now = of(sim, int(take.poly), int(take.side))
			# (the one that is spoken of stays until another has been the nearer one for a while)
			if not now.is_empty() and a > 0.3 and say.has("hand") and not String(say.get("id", "")) in ["off", "loose"] and int(say.poly) != int(now.poly):
				_other += dt
				if _other < STICK:
					var old := of(sim, int(say.poly), int(say.get("side", say.hand)))
					if float(old.far) < FAR:
						now = old
			else:
				_other = 0.0
			beside = float(now.get("far", 0.5))
			if not now.is_empty() and sees.is_valid() and not sees.call(now.at):
				now = {}
			takes = not take.is_empty() and not now.is_empty() and int(take.poly) == int(now.poly)
			if takes and touches.is_valid() and touches.call(now):
				takes = false
			can = takes
			# (and a moment later still, when he has read it and pressed; who has pressed is asked nothing more)
			if takes and soon.is_valid() and not sim.loading and sim.pop_wait < 0.0:
				takes = int(soon.call(_look_on)) == int(now.poly)
				_look_on = false
			if sim.stumble_t > 0.0:
				takes = false
			_takes_t = 0.0 if takes else _takes_t + dt
			if not now.is_empty():
				id = next(now.bar)
				# (four keys want to be read: where the edge is too short before him for that, the plain one)
				if id != "" and id != "again" and Recipes.stick(id, int(now.get("side", 1))).size() >= 2 and float(now.get("time", 9.0)) < FOUR:
					id = "grind"
				# (after the last of them, for a while after a miss: a sign, no line)
				if id == "" and still_t > 0.0:
					id = "again"
	if id == "":
		now = {}
	# (in a manual W and S are the balance: a grind that wants them is not asked for then)
	if sim.manual != 0 and not now.is_empty() and not id in ["grind", "off", "loose", "again"] and Recipes.stick(id, int(now.get("side", 1))).any(func(k: String) -> bool: return k in ["fwd", "back"]):
		now = {}
	if not now.is_empty() and could.is_valid() and not id in ["off", "loose"] and not could.call(now, can):
		now = {}
	wants = not now.is_empty()
	if wants and free:
		if int(now.poly) != _at and not id in ["off", "loose"]:
			_at = int(now.poly)
			_told[id] = int(_told.get(id, 0)) + 1
		_hold = STAYS
		say = {"id": id, "parts": parts(id, now), "poly": now.poly, "hand": int(now.get("right", true)) * 2 - 1, "side": int(now.get("side", int(now.get("right", true)) * 2 - 1))}
		if not id in ["off", "loose"]:
			edge = {"poly": now.poly, "s": now.s, "dir": now.dir, "at": now.at}
	else:
		_hold -= dt
		if sim.state in [SkaterSim.S.BAIL, SkaterSim.S.GRIND, SkaterSim.S.WALL] or sim.state == SkaterSim.S.RIDE and say.get("id", "") in ["off", "loose"]:
			_hold = 0.0
		if _hold <= 0.0:
			_at = -1
	var there := _hold > 0.0 and on and free
	a = move_toward(a, 1.0 if there else 0.0, dt / (IN if there else OUT))
	edge_a = move_toward(edge_a, 1.0 if there and marks and made() < FIVE and not say.get("id", "") in ["off", "loose"] else 0.0, dt / (IN if there else OUT))


## Every new run: nothing stands there.
func begin() -> void:
	say = {}
	at_edge_t = 9.0
	_seen = {}
	_look = 0.0
	take = {}
	takes = false
	a = 0.0
	edge_a = 0.0
	_hold = 0.0
	_at = -1
