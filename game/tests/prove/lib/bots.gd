extends RefCounted
## Players who want points cheaply: one or two things again and again, buttons mashed, places camped at, rules leaned
## on. And one who skates round the whole place, to compare them with. Every bot plays whole two-minute runs.

const Player := preload("res://tests/prove/lib/player.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Skills := preload("res://tests/prove/lib/skills.gd")
const Driver := preload("res://tests/prove/lib/driver.gd")
const Wild := preload("res://tests/prove/lib/wild.gd")

const SHARE := 0.40                     # this much of a good varied run, cheaply, is too much
const FLATS := ["ollies", "flips", "all flips", "spins", "nollies", "switch flips", "reverts", "slides", "manuals", "nose manuals", "long manual", "flatland", "bad landings", "flip and revert", "flips and turns, slowly"]
const ROUNDS := ["one edge", "one edge, one grind", "one edge, short", "relock", "slappies", "tiny grinds", "one quarter, airs", "one quarter, tricks", "one quarter, stalls", "two ramps", "two ramps, reverts and manuals", "wallrides", "one gap", "one bank", "one pad, manuals",
		"over one thing", "hops over one thing", "one block, on and off", "tiny pops"]
# (these go wherever there is something of their kind)
const ANYWHERE := {"tiny grinds": ["grind", "slappy"], "tiny pops": ["up", "lip"]}
const CIRCUITS := ["one obstacle, everything", "two obstacles, everything", "three obstacles, everything", "within 12 m"]
const MASHERS := ["mash", "mash fast", "mash pop and flip", "mash with LOCK held", "mash turns and grabs", "mash slowly"]
const HOLDERS := ["POP never let go", "POP held", "POP and LOCK held", "POP and LOCK held, flicking", "POP held, at things", "POP and LOCK held, at things", "POP and LOCK held, at things, flicking"]
const POOR := ["poor timing", "poor timing, flicking"]      # (no holders: they jump, but anywhere near a thing)
const LINKERS := ["linker", "seeker"]   # one trick a place and taps in between; plain hops from thing to thing
const TAPPERS := ["taps and a flick", "taps of LOCK", "taps of turns"]      # tapped all the time, PUSH held (a flick now and then)
const OTHERS := ["stand", "idle", "LOCK held", "LOCK along an edge", "LOCK along an edge, hopping", "horn", "fall on purpose", "stumble to bank", "pump", "LOCK up a bank beside a wall"]

const WHAT_TO_DO := {
	"ollies": "an ollie that has been done before should not keep a line open, nor be worth anything the third time",
	"flips": "wear for the same flip should also wear its stance and direction versions",
	"all flips": "count flips on plain flat together: after a few on no obstacle they wear as one trick",
	"spins": "turns on the flat wear by amount of turn, not by name",
	"nollies": "stance is a bonus on a trick, not a new trick",
	"switch flips": "stance is a bonus on a trick, not a new trick",
	"reverts": "a revert is worth something only between two obstacles",
	"slides": "a powerslide should be worth nothing",
	"manuals": "a manual on plain ground should need an obstacle before it to count",
	"nose manuals": "a manual on plain ground should need an obstacle before it to count",
	"long manual": "cap what one manual can be worth and how long it keeps a line open",
	"flatland": "tricks out of a manual into the next manual on the same ground wear as one",
	"bad landings": "a stumble should not bank",
	"flip and revert": "what is done on no obstacle wears together",
	"one edge": "the same obstacle again should keep wearing to nothing",
	"one edge, one grind": "the same grind on the same obstacle should be worth nothing the third time",
	"one edge, short": "a grind should need more than 0.6 m, or a share of the edge's length, to count",
	"relock": "the same edge again without touching something else is the same grind",
	"slappies": "a slappy is worth what it takes: little",
	"tiny grinds": "the multiplier should ask for a grind of some length (or a trick worth something) on each obstacle",
	"one quarter, airs": "the same ramp again should wear to nothing, and the line should not stay open on it",
	"one quarter, tricks": "the same ramp again should wear to nothing, and the line should not stay open on it",
	"one quarter, stalls": "stalls on the same coping wear as one",
	"two ramps": "two obstacles in turn are still two obstacles: each visit wears",
	"two ramps, reverts and manuals": "a revert and a manual between two ramps that have been ridden keep nothing open",
	"one obstacle, everything": "the same obstacle again should wear to nothing whatever is done on it",
	"two obstacles, everything": "obstacles that have been ridden wear in later lines too, until something new is ridden",
	"three obstacles, everything": "obstacles that have been ridden wear in later lines too, until something new is ridden",
	"within 12 m": "obstacles that have been ridden wear in later lines too, until something new is ridden",
	"wallrides": "the same wall again wears",
	"one gap": "a gap pays once a run",
	"one bank": "the same bank again wears",
	"one pad, manuals": "the same pad again wears",
	"over one thing": "the same thing jumped over again should wear to nothing, whatever is done in the air",
	"hops over one thing": "a plain hop over something is worth next to nothing and has no place in a line",
	"one block, on and off": "the same block again should wear to nothing, whatever is done on to it and off it",
	"tiny pops": "a jump from a slope should have to be worth something before the slope has its place in the line",
	"mash": "tricks on plain ground should wear by their parts (which flip, how much turn, which grab), not by the whole name",
	"mash fast": "tricks on plain ground should wear by their parts (which flip, how much turn, which grab), not by the whole name",
	"mash pop and flip": "tricks on plain ground should wear by their parts (which flip, how much turn, which grab), not by the whole name",
	"mash with LOCK held": "a manual nobody balanced should not count",
	"mash turns and grabs": "a grab or a turn on plain ground wears by what it is, not by what it is done with",
	"mash slowly": "tricks on plain ground should wear by their parts (which flip, how much turn, which grab), not by the whole name",
	"LOCK held": "LOCK pressed long before an edge should not lock",
	"POP never let go": "a jump that comes by itself should be worth little, and the same one again nothing",
	"POP held": "a jump that comes by itself should be worth little, and the same one again nothing",
	"POP held, at things": "a jump that comes by itself should be worth little, and the same one again nothing",
	"poor timing": "a jump anywhere near a thing that clears it all the same should be worth less than one that is timed",
	"poor timing, flicking": "a jump anywhere near a thing that clears it all the same should be worth less than one that is timed",
	"taps and a flick": "a tap of POP should not keep a line open",
	"taps of LOCK": "a wheel lifted for a moment should not keep a line open, nor make a place",
	"taps of turns": "a turn on the ground should not keep a line open",
	"flips and turns, slowly": "time should give back only a part of what tricks on plain ground have worn",
	"linker": "a wheel lifted for a moment, or the same one trick at every place, should not keep a line open nor make it longer",
	"seeker": "a plain hop on to something, off it or over it is worth next to nothing and has no place in a line",
	"POP and LOCK held": "a jump that comes by itself, or a lock nobody asked for at the time, should be worth less than a timed one",
	"POP and LOCK held, flicking": "a jump that comes by itself, or a lock nobody asked for at the time, should be worth less than a timed one",
	"POP and LOCK held, at things": "a jump that comes by itself, or a lock nobody asked for at the time, should be worth less than a timed one",
	"POP and LOCK held, at things, flicking": "a jump that comes by itself, or a lock nobody asked for at the time, should be worth less than a timed one",
	"LOCK along an edge": "LOCK is worth nothing by itself",
	"LOCK along an edge, hopping": "a lock has to be a grind of some length to count",
	"stumble to bank": "a stumble must not be worth more than rolling on",
	"horn": "what is in hand at the horn may end, not grow",
	"fall on purpose": "a fall should lose ground, not win it",
	"pump": "airs on a ramp that has been ridden should wear to nothing",
	"LOCK up a bank beside a wall": "a hop along a wall is one hop, however long LOCK is held there",
}

const EVERY := ["grind", "slappy", "lip", "up", "pad", "wall", "gap", "over"]

var w
var pl: Player
var _last_ticks := -1
var homes: Array = []                   # [a, b] ends of a straight flat run
var _homes_done := false


func setup(world, make_score := Callable(), places: Places = null, sim: SkaterSim = null) -> void:
	w = world
	pl = Player.new()
	pl.setup(w, make_score, places, sim)
	pl.places.strict = 1.0


static func names() -> Array:
	return FLATS + ROUNDS + CIRCUITS + MASHERS + HOLDERS + POOR + TAPPERS + LINKERS + OTHERS


static func cheap(r: Dictionary, good: int) -> bool:
	return good > 0 and float(r.total) >= SHARE * good


# ---- where ------------------------------------------------------------------------------------

func find_homes(most := 6) -> void:
	if _homes_done:
		return
	_homes_done = true
	var got: Array = []
	for s: Dictionary in w.meta.get("spawns", []):
		var p := Vector3(s.pos[0], s.pos[1], s.pos[2])
		var h := pl.places.ground(p, 0.6, 0.8)
		if h.is_empty():
			continue
		for ox: float in [0.0, 3.0, -3.0]:
			for k in 12:
				var d := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0))
				var q: Vector3 = h.position + d.cross(Vector3.UP) * ox
				var g := pl.places.ground(q, 0.6, 0.8)
				if g.is_empty() or g.normal.y < 0.99:
					continue
				var one := pl.places.runway(g.position, -d, 14.0, 0.04)
				var two := pl.places.runway(g.position, d, 14.0, 0.04)
				var L: float = one[0] + two[0]
				if L >= 14.0:
					got.append([L, one[1], two[1], s.get("name", "")])
	got.sort_custom(func(a, b): return a[0] > b[0])
	for g: Array in got:
		var near := false
		for o: Dictionary in homes:
			if o.a.distance_to(g[1]) < 8.0 or o.name == g[3]:
				near = true
		if not near:
			homes.append({"a": g[1], "b": g[2], "len": g[0], "name": g[3]})
		if homes.size() >= most:
			break


## Edges, ramps and so on worth camping at: those with the most ways onto them, from different parts of the place.
func _groups(hows: Array, kinds: Array, most: int) -> Array:
	var n := {}
	for e: Dictionary in pl.places.entries:
		if e.how in hows and (kinds.is_empty() or e.kind in kinds) and e.group < 10000:
			n[e.group] = int(n.get(e.group, 0)) + 1
	var list: Array = n.keys()
	list.sort_custom(func(a, b): return n[a] > n[b] or (n[a] == n[b] and a < b))
	var out: Array = []
	var zones := {}
	for g: int in list:
		var z: String = pl.places.zones.get(g, "")
		if int(zones.get(z, 0)) >= 2 or n[g] < 2:
			continue
		zones[z] = int(zones.get(z, 0)) + 1
		out.append(g)
		if out.size() >= most:
			break
	return out


func _entries(g: int, hows: Array) -> Array:
	var out: Array = []
	for id: int in pl.places.by_group.get(g, []):
		var e: Dictionary = pl.places.entries[id]
		if e.how in hows:
			out.append(e)
	return out


func variants(name: String) -> Array:
	var out: Array = []
	if name in FLATS:
		find_homes()
		for h: Dictionary in homes:
			if name == "flips":
				for f in Skills.FLICKS.size():
					out.append({"home": h, "flip": f, "at": h.name})
			elif name == "flips and turns, slowly":
				for every: float in [3.6, 4.1, 6.0, 10.5]:
					out.append({"home": h, "every": every, "at": h.name})
			else:
				out.append({"home": h, "at": h.name})
		return out
	match name:
		"varied":
			for s in w.meta.get("spawns", []).size():
				for b: int in [4, 6, 9, 0]:
					out.append({"spawn": s, "bank": b, "skill": 0.92})
				out.append({"spawn": s, "bank": 6, "skill": 1.0})
		"linker":
			for s in w.meta.get("spawns", []).size():
				out.append({"spawn": s, "tap": [6, 36][s % 2], "bank": [0, 6][(s / 2) % 2], "flip": (s / 2) % 3, "skill": 0.92, "at": w.meta.spawns[s].get("name", str(s))})
				out.append({"spawn": s, "tap": [36, 6][s % 2], "bank": [6, 0][(s / 2) % 2], "flip": (s / 2) % 3, "skill": 0.92, "at": w.meta.spawns[s].get("name", str(s))})
		"taps and a flick", "taps of LOCK", "taps of turns":
			var how: String = {"taps and a flick": "pop", "taps of LOCK": "lock", "taps of turns": "turn"}[name]
			for s in w.meta.get("spawns", []).size():
				for things: bool in [false, true]:
					var k: int = (s + int(things)) % 2
					out.append({"spawn": s, "taps": how, "tap": {"pop": [6, 18], "lock": [24, 50], "turn": [6, 20]}[how][k], "rest": {"pop": [30, 30], "lock": [60, 106], "turn": [80, 140]}[how][k], "things": things, "flip": s % 3, "at": w.meta.spawns[s].get("name", str(s))})
		"seeker":
			for s in w.meta.get("spawns", []).size():
				out.append({"spawn": s, "bank": [0, 5][s % 2], "skill": 0.92, "at": w.meta.spawns[s].get("name", str(s))})
		"POP never let go", "POP held", "POP and LOCK held", "POP and LOCK held, flicking", "POP held, at things", "POP and LOCK held, at things", "POP and LOCK held, at things, flicking", "poor timing", "poor timing, flicking", "stand", "idle", "LOCK held", "mash", "mash fast", "mash pop and flip", "mash with LOCK held", "mash turns and grabs", "mash slowly", "fall on purpose":
			for s in w.meta.get("spawns", []).size():
				out.append({"spawn": s, "at": w.meta.spawns[s].get("name", str(s))})
		"pump":
			var ramps := {}
			for e: Dictionary in pl.places.entries:
				if e.how == "lip" and int(e.group) < 10000:
					ramps[int(e.group)] = true
			var rs: Array = ramps.keys()
			rs.sort()
			for g: int in rs:
				for x: float in [0.0, 0.25, -0.25]:
					out.append({"group": g, "steer": x, "at": pl.places.name_of(g)})
		"LOCK up a bank beside a wall":
			var by := _beside_walls()
			var names_: Array = by.keys()
			names_.sort_custom(func(a, b): return by[a].size() > by[b].size() or (by[a].size() == by[b].size() and a < b))
			var zones := {}
			for n: String in names_:
				var z := n.get_slice("/", 0)
				if int(zones.get(z, 0)) >= 4:
					continue
				zones[z] = int(zones.get(z, 0)) + 1
				for tap: int in [0, 6]:
					out.append({"name": n, "tap": tap, "at": n + (", tapped" if tap > 0 else "")})
		"horn":
			find_homes()
			for h: Dictionary in homes.slice(0, 3):
				for q: String in ["manual", "nose", "air"]:
					out.append({"home": h, "do": q, "at": h.name})
			for g: int in _groups(["grind"], [], 6):
				out.append({"group": g, "do": "grind", "at": pl.places.name_of(g)})
		"stumble to bank":
			for s in w.meta.get("spawns", []).size():
				for b: int in [3, 5]:
					out.append({"spawn": s, "bank": b, "skill": 1.0, "at": w.meta.spawns[s].get("name", str(s))})
		"LOCK along an edge", "LOCK along an edge, hopping":
			for g: int in _groups(["grind"], [], 10):
				out.append({"group": g, "at": pl.places.name_of(g)})
		"one edge", "one edge, one grind", "one edge, short", "relock":
			for g: int in _groups(["grind"], [], 10):
				out.append({"group": g, "hows": ["grind"], "at": pl.places.name_of(g)})
		"slappies":
			for g: int in _groups(["slappy"], [], 8):
				out.append({"group": g, "hows": ["slappy"], "at": pl.places.name_of(g)})
		"tiny grinds", "tiny pops":
			for s in w.meta.get("spawns", []).size():
				out.append({"spawn": s, "at": w.meta.spawns[s].get("name", str(s))})
		"over one thing", "hops over one thing":
			for g: int in _groups(["over"], [], 8):
				out.append({"group": g, "hows": ["over"], "at": pl.places.name_of(g)})
		"one block, on and off":
			for g: int in _groups(["pad"], [], 8):
				out.append({"group": g, "hows": ["pad"], "at": pl.places.name_of(g)})
		"one quarter, airs", "one quarter, tricks", "one quarter, stalls":
			for g: int in _groups(["lip"], [], 10):
				out.append({"group": g, "hows": ["lip"], "at": pl.places.name_of(g)})
		"one obstacle, everything", "two obstacles, everything", "three obstacles, everything":
			var n: int = {"one": 1, "two": 2, "three": 3}[name.get_slice(" ", 0)]
			for gs: Array in _circuits(n, 10):
				out.append({"groups": gs, "bank": 0, "at": " and ".join(gs.map(func(g): return pl.places.name_of(g)))})
		"within 12 m":
			for c: Dictionary in _clusters(12.0, 10):
				for b: int in [0, 5]:
					out.append({"centre": c.at, "within": 12.0, "bank": b, "at": "%d obstacles round %s" % [c.n, pl.places.name_of(c.group)]})
		"two ramps", "two ramps, reverts and manuals":
			for pr: Array in _pairs(10):
				out.append({"group": pr[0], "other": pr[1], "hows": ["lip"], "at": pl.places.name_of(pr[0]) + " and " + pl.places.name_of(pr[1])})
		"wallrides":
			for g: int in _groups(["wall"], [], 8):
				out.append({"group": g, "hows": ["wall"], "at": pl.places.name_of(g)})
		"one gap":
			var n := {}
			for e: Dictionary in pl.places.entries:
				if e.group >= 10000:
					n[e.group] = true
			var gs: Array = n.keys()
			gs.sort()
			for g: int in gs:
				out.append({"group": g, "hows": ["gap", "lip", "up", "grind", "pad"], "at": pl.places.name_of(g)})
		"one bank":
			for g: int in _groups(["up"], ["bank", "hip", "kicker", "bump"], 8):
				out.append({"group": g, "hows": ["up"], "at": pl.places.name_of(g)})
		"one pad, manuals":
			for g: int in _groups(["pad"], [], 8):
				out.append({"group": g, "hows": ["pad"], "at": pl.places.name_of(g)})
	return out


## Ramps that face one another, not too far apart.
func _pairs(most: int) -> Array:
	var mid := {}
	var out_ := {}
	for e: Dictionary in pl.places.entries:
		if e.how == "lip" and absf(e.yaw) < 1.0:
			if not mid.has(e.group):
				mid[e.group] = []
			mid[e.group].append(e)
	var gs: Array = mid.keys()
	gs.sort()
	var found: Array = []
	for i in gs.size():
		for k in range(i + 1, gs.size()):
			var best := 99.0
			for a: Dictionary in mid[gs[i]].slice(0, 12):
				for b: Dictionary in mid[gs[k]].slice(0, 12):
					if Vector3(a.d).dot(b.d) < -0.8:
						var dd: float = Vector3(a.at).distance_to(b.at)
						if dd < best and dd > 4.0 and absf(a.at.y - b.at.y) < 1.5 and Vector3(a.d).dot(Vector3(b.at) - Vector3(a.at)) < 0.0:
							best = dd
			if best < 26.0:
				found.append([best, gs[i], gs[k]])
	found.sort_custom(func(a, b): return a[0] < b[0])
	for f: Array in found:
		out_[out_.size()] = [f[1], f[2]]
		if out_.size() >= most:
			break
	return out_.values()


func _spawn(i: int) -> Dictionary:
	return w.meta.spawns[i % maxi(w.meta.spawns.size(), 1)]


# ---- playing ----------------------------------------------------------------------------------

## One whole run. Returns player.gd's summary with the bot's name in it.
func play(name: String, v: Dictionary, seed_: int, secs := 120.0) -> Dictionary:
	known = {}                          # what was played before must not matter
	shape = Callable()
	flats = true
	pl.rig.hands = Callable()
	pl.skill = float(v.get("skill", 1.0))
	pl.tries = 5
	pl.sk.most = 1200
	# (a flick on the way to the next thing holds a line open: nothing for those who do one thing a place and nothing else)
	pl.sk.keep_at = -1.0 if name in LINKERS else Skills.KEEP_AT
	if name in FLATS:
		_flat_run(name, v, seed_, secs)
	elif name in ROUNDS:
		_round_run(name, v, seed_, secs)
	elif name in CIRCUITS:
		_circuit_run(v, seed_, secs)
	elif name.begins_with("mash"):
		_mash_run(name, v, seed_, secs)
	elif name in HOLDERS:
		_held_run(name, v, seed_, secs)
	elif name in POOR:
		_poor_run(name, v, seed_, secs)
	elif name in TAPPERS:
		_tap_run(v, seed_, secs)
	elif name == "linker":
		_linker(v, seed_, secs)
	elif name == "seeker":
		_seeker(v, seed_, secs)
	else:
		match name:
			"varied":
				_varied(v, seed_, secs)
			"line bot":
				_line_bot(v, seed_, secs)
			"stand":
				var at: Dictionary = _spawn(v.spawn).duplicate()
				at.speed = 0.0
				pl.begin(at, seed_, secs)
				while not pl.over():
					pl.rig.inp.clear()
					pl.rig.inp.y = -1.0
					pl.rig.step()
			"idle":
				pl.begin(_spawn(v.spawn), seed_, secs)
			"LOCK held":
				pl.begin(_spawn(v.spawn), seed_, secs)
				_wheel(func(_t: int) -> void: pl.rig.inp.lock = true)
			"horn":
				_horn(v, seed_)
			"fall on purpose":
				_fall_run(v, seed_, secs)
			"stumble to bank":
				pl.begin(_spawn(v.spawn), seed_, secs)
				_varied_on(int(v.bank), [], true)
			"LOCK along an edge":
				_along(v, seed_, secs, false)
			"LOCK along an edge, hopping":
				_along(v, seed_, secs, true)
			"pump":
				_pump(v, seed_, secs)
			"LOCK up a bank beside a wall":
				_lock_up(v, seed_, secs)
	pl.finish()
	var r := pl.summary()
	r.bot = name
	r.at = v.get("at", "")
	r.seed = seed_
	if name == "varied":
		r.bank = v.bank
		r.skill = v.skill
		r.at = _spawn(v.spawn).get("name", "")
	if name == "line bot":
		r.bank = v.bank
		r.skill = v.skill
		r.line = {"value": v.get("value", 0), "spots": v.get("spots", 0)}
	return r


## Rolls about pushing, turning now and then, with `extra` on top, until the end.
func _wheel(extra: Callable) -> void:
	var inp := pl.rig.inp
	var t := 0
	var x := 0.0
	var left := 60
	while not pl.over():
		left -= 1
		if left <= 0:
			left = pl.rng.randi_range(40, 160)
			x = [0.0, 0.0, 0.6, -0.6, 1.0, -1.0][pl.rng.randi() % 6]
		inp.clear()
		inp.x = x
		inp.push = true
		extra.call(t)
		pl.rig.step()
		t += 1


## POP goes down as soon as he rolls and stays down; he steers and keeps his balance, and nothing is timed. It comes up only to push:
## in an air, when he has become slow, so that he is down again without it; or when he has all but stopped (that is a hop on the
## spot, and is counted: let_go). "never let go": not even then. LOCK goes down and up with it; in a grind, on a wall and in the air it
## stays. (flicking: once in every air that came by itself. at things: he steers at them)
func _held_run(name: String, v: Dictionary, seed_: int, secs: float) -> void:
	pl.begin(_spawn(v.spawn), seed_, secs)
	var inp := pl.rig.inp
	var sim := pl.rig.sim
	var r := pl.rng
	var at := name.contains("at things")
	var flick := name.contains("flicking")
	var lock := name.contains("LOCK")
	var never := name == "POP never let go"
	var e := {}
	var left := 0
	var x := 0.0
	var dir := [0.0, 0.0]
	var air := 0
	var mine := false                   # this air is a jump that he has made
	var down := true
	var slow := 0
	var rest := 0
	pl.sk._clear()
	while not pl.over():
		left -= 1
		var sp := sim.vel.length()
		for ev: Dictionary in pl.rig.events:
			if ev.e == "air":
				mine = ev.get("kind", "") == "pop" and not ev.get("late", false)
		if down:
			rest = 0
			slow = slow + 1 if sim.state == SkaterSim.S.RIDE and sp < 1.2 else 0
			if not never and (sim.state == SkaterSim.S.AIR and sp < 4.2 and sim.land_t > 0.2 or slow > 60):
				down = false
				slow = 0
		else:
			rest += 1
			down = sp > 6.0 or rest > 480
		if at:
			var D := 99.0
			if not e.is_empty():
				D = (e.at.x - sim.pos.x) * e.d.x + (e.at.z - sim.pos.z) * e.d.z
			if e.is_empty() or left <= 0 or (sim.state == SkaterSim.S.RIDE and D < -0.3):
				e = _thing_ahead()
				left = 420
		elif left <= 0:
			left = r.randi_range(40, 160)
			x = [0.0, 0.0, 0.6, -0.6, 1.0, -1.0][r.randi() % 6]
		var lock_was := inp.lock
		inp.clear()
		inp.lock = lock and (down or (lock_was and sim.state != SkaterSim.S.RIDE))
		inp.pop = down
		inp.push = not down
		if sim.state == SkaterSim.S.GRIND:
			inp.x = pl.sk.balance()
		elif sim.state == SkaterSim.S.RIDE:
			inp.x = x if not at else (pl.sk.line_x(e.at, e.d) if not e.is_empty() else 0.0)
			if inp.push and sp < 2.0:
				# (who wants to get going does not lean all the way over: the game begins no push at more than 0.8, and he would
				# go round on the spot at half a metre a second for as long as he holds it, as he did for 75 of 120 s beside a ledge)
				inp.x = clampf(inp.x, -0.6, 0.6)
			if sim.manual != 0:
				var c := clampf(2.8 * sim.bal + 1.1 * sim.bal_v, -1.0, 1.0)
				inp.y = c if sim.manual == 1 else -c
		if flick:
			air = air + 1 if sim.state == SkaterSim.S.AIR and not mine else 0
			if air == 3:
				dir = [[-1.0, 0.0, 1.0][r.randi() % 3], [-1.0, 0.0, 1.0][r.randi() % 3]]
			inp.flip = air >= 3 and air < 11
			if inp.flip:
				inp.x = dir[0]
				inp.y = dir[1]
		pl.rig.step()


## PUSH held, and POP (or LOCK, or a turn) tapped whenever he is down; with POP a flick in the first air after every four seconds. He
## steers along, or at things.
func _tap_run(v: Dictionary, seed_: int, secs: float) -> void:
	pl.begin(_spawn(v.spawn), seed_, secs)
	var inp := pl.rig.inp
	var sim := pl.rig.sim
	var r := pl.rng
	var tap := int(v.tap)
	var at: bool = v.things
	var e := {}
	var left := 0
	var x := 0.0
	var ride := 0
	var air := 0
	var flip_at := -480
	var t := 0
	pl.sk._clear()
	while not pl.over():
		t += 1
		left -= 1
		ride = ride + 1 if sim.state == SkaterSim.S.RIDE else 0
		air = air + 1 if sim.state == SkaterSim.S.AIR else 0
		if at:
			var D := 99.0
			if not e.is_empty():
				D = (e.at.x - sim.pos.x) * e.d.x + (e.at.z - sim.pos.z) * e.d.z
			if e.is_empty() or left <= 0 or (sim.state == SkaterSim.S.RIDE and D < -0.3):
				e = _thing_ahead()
				left = 420
		elif left <= 0:
			left = r.randi_range(40, 160)
			x = [0.0, 0.0, 0.6, -0.6, 1.0, -1.0][r.randi() % 6]
		inp.clear()
		inp.push = true
		var on := (ride - 1) % (tap + int(v.rest)) < tap and ride > 0
		match String(v.taps):
			"pop":
				inp.pop = on
			"lock":
				inp.lock = on
			"turn":
				inp.left = on and ride / (tap + int(v.rest)) % 2 == 0
				inp.right = on and not inp.left
		if sim.state == SkaterSim.S.RIDE:
			inp.x = x if not at else (pl.sk.line_x(e.at, e.d) if not e.is_empty() else 0.0)
		elif sim.state == SkaterSim.S.GRIND:
			inp.x = pl.sk.balance()
		if air == 3 and t - flip_at >= 480 and v.taps == "pop":
			flip_at = t
		if t - flip_at < 8 and air > 0:
			inp.flip = true
			inp.x = Skills.FLICKS[int(v.flip)][0]
			inp.y = Skills.FLICKS[int(v.flip)][1]
		pl.rig.step()


## He steers at things and crouches when he is near one, and lets go somewhere there: after it has popped by itself, when he wants to
## push, when the thing is behind him. A player with poor timing. (flicking: once in every air)
func _poor_run(name: String, v: Dictionary, seed_: int, secs: float) -> void:
	pl.begin(_spawn(v.spawn), seed_, secs)
	var inp := pl.rig.inp
	var sim := pl.rig.sim
	var r := pl.rng
	var flick := name.contains("flicking")
	var e := {}
	var left := 0
	var up := 0
	var pushes := true
	var dir := [0.0, 0.0]
	var air := 0
	pl.sk._clear()
	while not pl.over():
		left -= 1
		var sp := sim.vel.length()
		pushes = sp < (6.4 if pushes else 4.2)
		var D := 99.0
		if not e.is_empty():
			D = (e.at.x - sim.pos.x) * e.d.x + (e.at.z - sim.pos.z) * e.d.z
		if e.is_empty() or left <= 0 or (sim.state == SkaterSim.S.RIDE and D < -0.3):
			e = _thing_ahead()
			left = 420
			D = 99.0
		var hold := D < 6.0 and sp > 2.5
		var lock_was := inp.lock
		inp.clear()
		inp.lock = hold or (lock_was and sim.state != SkaterSim.S.RIDE)
		for ev: Dictionary in pl.rig.events:
			if ev.e == "pop":
				up = 3
		up = maxi(up - 1, 0)
		inp.pop = hold and up == 0
		inp.push = not inp.pop
		if sim.state == SkaterSim.S.GRIND:
			inp.x = pl.sk.balance()
		elif sim.state == SkaterSim.S.RIDE:
			inp.x = pl.sk.line_x(e.at, e.d) if not e.is_empty() else 0.0
			if sim.manual != 0:
				var c := clampf(2.8 * sim.bal + 1.1 * sim.bal_v, -1.0, 1.0)
				inp.y = c if sim.manual == 1 else -c
		if flick:
			air = air + 1 if sim.state == SkaterSim.S.AIR else 0
			if air == 3:
				dir = [[-1.0, 0.0, 1.0][r.randi() % 3], [-1.0, 0.0, 1.0][r.randi() % 3]]
			inp.flip = air >= 3 and air < 11
			if inp.flip:
				inp.x = dir[0]
				inp.y = dir[1]
		pl.rig.step()


## Round the place with one flick and one grind, one of them a place, never two; and whenever the line's time runs out LOCK goes
## down for `tap` ticks: a wheel lifted for a moment, or just so long that it is called a manual.
func _linker(v: Dictionary, seed_: int, secs: float) -> void:
	var tap := int(v.tap)
	var f := int(v.get("flip", 0))
	flats = false
	shape = func(e: Dictionary, p: Dictionary) -> void:
		p.flip = f if e.how in ["lip", "up", "gap", "pad", "over"] else -1
		p.spin = 0.0
		p.grab = -1
		p.stick = 0
		p.exit = "end"
		p.out_spin = 0.0
		p.dur = 0.0
		if e.how in ["lip", "up"]:
			p.do = "pop"
	pl.rig.hands = func() -> void:
		var sim := pl.rig.sim
		var sc := pl.rig.score
		var inp := pl.rig.inp
		if sc.open and not inp.pop and not inp.flip and sim.state == SkaterSim.S.RIDE and not sim.loading and sim.pop_wait < 0.0 and (sc.patience < 0.7 or sim.manual != 0 and sim.manual_t * 120.0 < tap):
			# (a wheel lifted for a moment, no manual)
			inp.lock = sim.manual_t * 120.0 < tap if sim.manual != 0 else sim.ticks % (tap + 12) < tap
			if sim.manual != 0:
				var c := clampf(2.8 * sim.bal + 1.1 * sim.bal_v, -1.0, 1.0)
				inp.y = c if sim.manual == 1 else -c
	pl.begin(_spawn(v.spawn), seed_, secs)
	_varied_on(int(v.bank))
	pl.rig.hands = Callable()


## Plain hops, on to things, off them, over them and over gaps, as many different ones as there are, and nothing else.
func _seeker(v: Dictionary, seed_: int, secs: float) -> void:
	flats = false
	shape = func(e: Dictionary, p: Dictionary) -> void:
		p.flip = -1
		p.spin = 0.0
		p.grab = -1
		p.exit = "end"
		p.out_spin = 0.0
		p.dur = 0.0
		p.nose = false
		if e.how in ["lip", "up"]:
			p.do = "pop"
	var list: Array = []
	for e: Dictionary in pl.places.entries:
		if e.how in ["over", "pad", "gap", "up"]:
			list.append(e)
	pl.begin(_spawn(v.spawn), seed_, secs)
	_varied_on(int(v.bank), list)


## Something to steer at that lies ahead, the nearer the better.
func _thing_ahead() -> Dictionary:
	var sim := pl.rig.sim
	var best := {}
	var bw := 1e9
	for k in 160:
		var e: Dictionary = pl.places.entries[pl.rng.randi() % pl.places.entries.size()]
		var to: Vector3 = e.at - sim.pos
		to.y = 0.0
		var far := to.length()
		if far < 2.5 or far > 30.0 or absf(e.at.y - sim.pos.y) > 2.0:
			continue
		var wt := far * (1.0 + 2.0 * (1.0 - sim.fwd.dot(to / far))) * (1.0 + 2.0 * (1.0 - Places.flat(to).dot(e.d))) * pl.rng.randf_range(0.6, 1.4)
		if wt < bw:
			bw = wt
			best = e
	# (half of the time straight at it from wherever he is: what is jumped by itself is what stands in his way)
	if not best.is_empty() and pl.rng.randf() < 0.5:
		best = {"at": best.at, "d": Places.flat(best.at - sim.pos)}
	return best


# ---- on the flat --------------------------------------------------------------------------------

func _flat_run(name: String, v: Dictionary, seed_: int, secs: float) -> void:
	var home: Vector3 = (v.home.a + v.home.b) * 0.5
	var d := Places.flat(v.home.b - v.home.a)
	pl.begin({"pos": _arr(v.home.a + d * 0.6 + Vector3.UP * 0.02), "dir": _arr(d), "speed": 5.5}, seed_, secs)
	var i := 0
	var last := 0.0
	while not pl.over():
		if not pl.ready() or not _pace(home):
			continue
		if v.has("every") and i > 0 and pl.rig.sim.time - last < float(v.every):
			pl.rig.inp.clear()
			pl.rig.step()
			continue
		var k := i
		last = pl.rig.sim.time
		var r := pl.attempt(func() -> Dictionary: return _flat_act(name, v, k))
		i += 1
		if r.get("gave_up", false):
			# not from here: a little further on
			_on(0.35)


## Rolls about near `home` and runs into nothing. True when there is room ahead to do something now.
func _pace(home: Vector3) -> bool:
	var sim := pl.rig.sim
	if sim.vel.length() < 2.0 or sim.up.y < 0.97:
		pl.get_going(4.2)
		if pl.over() or sim.state != SkaterSim.S.RIDE:
			return false
	if pl.look_out(sim.vel.length() * 1.1 + 2.0, home):
		return false
	if sim.vel.length() < 2.0 or sim.up.y < 0.97:
		pl.rig.inp.clear()
		pl.rig.step()
		return false
	return true


func _flat_act(name: String, v: Dictionary, i: int) -> Dictionary:
	var r := pl.rng
	var load := r.randf_range(0.12, 0.42)
	match name:
		"ollies":
			return pl.sk.flat({"do": "ollie", "load": load, "flip": -1})
		"flips":
			return pl.sk.flat({"do": "flip", "flip": v.flip})
		"all flips":
			return pl.sk.flat({"do": "flip", "flip": i % Skills.FLICKS.size()})
		"spins":
			return pl.sk.flat({"do": "spin", "flip": -1, "load": 0.42, "spin": [180.0, -180.0, 360.0, -360.0][i % 4]})
		"nollies":
			return pl.sk.flat({"do": "nollie", "load": 0.32, "flip": i % (Skills.FLICKS.size() + 1) - 1})
		"switch flips":
			if i % 9 == 0:
				return pl.sk.flat({"do": "spin", "flip": -1, "load": 0.42, "spin": 180.0})
			return pl.sk.flat({"do": "flip", "flip": i % Skills.FLICKS.size()})
		"reverts":
			return pl.sk.flat({"do": "revert", "side": [1.0, -1.0][i % 2]})
		"slides":
			return pl.sk.flat({"do": "slide", "side": [1.0, -1.0][i % 2]})
		"manuals":
			return pl.sk.flat({"do": "manual", "dur": r.randf_range(0.35, 0.8), "exit": "end"})
		"nose manuals":
			return pl.sk.flat({"do": ["manual", "nose"][i % 2], "dur": r.randf_range(0.35, 0.8), "exit": "end"})
		"long manual":
			return pl.sk.flat({"do": "manual", "dur": 30.0, "exit": "end"})
		"flatland":
			return pl.sk.flat({"do": "flatland", "flip": i % Skills.FLICKS.size(), "times": 3, "dur": 0.3})
		"bad landings":
			# two flips and a landing that stumbles
			if i % 3 < 2:
				return pl.sk.flat({"do": "flip", "flip": i % Skills.FLICKS.size()})
			var q: Dictionary = pl.sk.flat({"do": "spin", "flip": -1, "load": 0.2, "spin": 90.0})
			q.ok = not (pl.sk.bailed != "")
			return q
		"flips and turns, slowly":
			return pl.sk.flat({"do": "spin", "both": true, "load": 0.46, "flip": i % Skills.FLICKS.size(), "spin": [360.0, -360.0, 180.0, -180.0][(i / Skills.FLICKS.size()) % 4]})
		"flip and revert":
			if i % 2 == 0:
				return pl.sk.flat({"do": "flip", "flip": (i / 2) % Skills.FLICKS.size()})
			return pl.sk.flat({"do": "revert", "side": 1.0})
	return {"ok": false}


# ---- round and round ------------------------------------------------------------------------------

func _round_run(name: String, v: Dictionary, seed_: int, secs: float) -> void:
	var list: Array = []
	if ANYWHERE.has(name):
		pl.begin(_spawn(v.spawn), seed_, secs)
		for e: Dictionary in pl.places.entries:
			if e.how in ANYWHERE[name] and int(e.group) < 10000:
				list.append(e)
	else:
		list = _entries(v.group, v.hows)
		if v.has("other"):
			list = list + _entries(v.other, v.hows)
		pl.begin(_run_up(list, seed_), seed_, secs)
	var i := 0
	var last_group := -1
	while not pl.over():
		if not pl.ready():
			continue
		pl.get_going(2.0)
		var use := list
		if v.has("other") and last_group >= 0:
			# the other one now
			use = list.filter(func(e): return e.group != last_group)
		var cand := _near(ANYWHERE[name]) if ANYWHERE.has(name) else pl.fitting(use, 8)
		if cand.is_empty():
			var l2 := _around(list, 26.0) if ANYWHERE.has(name) else use
			if not pl.come_round(l2):
				continue
			cand = pl.fitting(l2, 8)
			if cand.is_empty():
				_on(0.3)
				continue
		var k := i
		var c := cand
		var r := pl.attempt(func() -> Dictionary:
			var e: Dictionary = c[pl.rng.randi() % c.size()]
			var q: Dictionary = pl.sk.run(e, _round_prm(name, e, k))
			q.group = e.group
			return q)
		i += 1
		if r.ok:
			last_group = int(r.group)
			if name == "two ramps, reverts and manuals":
				pl.sk.flat({"do": "revert", "spin": 180.0})
				pl.sk.flat({"do": "manual", "dur": 0.7, "exit": "end", "nose": i % 2 == 0})
			elif name == "one block, on and off":
				# and off it with the next one
				pl.attempt(func() -> Dictionary: return pl.sk.flat({"do": "flip", "flip": (k + 3) % Skills.FLICKS.size()}))
		elif r.get("gave_up", false):
			# it does not come off from here: somewhere else first
			pl.sk.go_to(pl.rig.sim.pos + pl.heading().rotated(Vector3.UP, pl.rng.randf_range(-2.0, 2.0)) * 8.0, 6.4, 1.0, 1.0)


func _round_prm(name: String, e: Dictionary, i: int) -> Dictionary:
	var p := Skills.draw(e, pl.rng)
	p.flip = -1
	p.spin = 0.0
	p.grab = -1
	p.out_spin = 0.0
	match name:
		"one edge":
			p.exit = "end"
			p.stick = i % Skills.STICKS.size()
		"one edge, one grind":
			p.exit = "end"
			p.stick = 0
		"one edge, short", "tiny grinds":
			p.exit = "pop"
			p.ride = 0.05
			p.stick = i % Skills.STICKS.size() if name == "one edge, short" else 0
		"relock":
			p.exit = "relock"
			p.ride = 0.05
			p.stick = 0
		"slappies":
			p.exit = "end" if i % 2 == 0 else "pop"
			p.ride = 0.1
			p.stick = 0
		"one quarter, airs":
			p.do = "air"
		"one quarter, tricks", "two ramps", "two ramps, reverts and manuals":
			p.do = ["air", "pop"][i % 2]
			match i % 3:
				0:
					p.flip = (i / 3) % Skills.FLICKS.size()
				1:
					p.grab = (i / 3) % Skills.GRABS.size()
				2:
					p.spin = [180.0, 360.0][(i / 3) % 2]
		"one quarter, stalls":
			p.do = "stall"
			p.dur = 0.45
			p.exit = ["end", "flip", "pop"][i % 3]
			p.out_flip = i % Skills.FLICKS.size()
		"wallrides":
			p.exit = ["end", "pop"][i % 2]
		"one bank":
			p.do = ["air", "pop", "over"][i % 3]
			p.flip = i % Skills.FLICKS.size() if i % 2 == 0 else -1
		"one pad, manuals":
			p.exit = "end"
			p.dur = 0.5
			p.nose = i % 2 == 1
		"one gap":
			p.flip = i % Skills.FLICKS.size() if i % 2 == 0 else -1
		"over one thing":
			p.flip = i % Skills.FLICKS.size()
		"one block, on and off":
			p.flip = i % Skills.FLICKS.size()
			p.exit = "end"
			p.dur = 0.0
		"tiny pops":
			p.do = "pop"
			p.flip = i % Skills.FLICKS.size()
	return p


## Entries close by that fit, those on obstacles the open line has not had first.
func _near(hows: Array) -> Array:
	var got := pl.reach(14)
	var fresh_: Array = []
	var other: Array = []
	for e: Dictionary in got:
		if not (e.how in hows) or int(e.group) >= 10000:
			continue
		if pl.rig.score.open and pl.rig.score.spots.has(e.group):
			other.append(e)
		else:
			fresh_.append(e)
	return fresh_ if not fresh_.is_empty() else other


func _around(list: Array, r: float) -> Array:
	var out: Array = []
	var p := pl.rig.sim.pos
	for e: Dictionary in list:
		if Vector2(e.gate.x - p.x, e.gate.z - p.z).length() < r and absf(e.gate.y - p.y) < 3.0 and not pl.rig.score.spots.has(e.group):
			out.append(e)
	return out if not out.is_empty() else list


# ---- mashing -----------------------------------------------------------------------------------

func _mash_run(name: String, v: Dictionary, seed_: int, secs: float) -> void:
	pl.begin(_spawn(v.spawn), seed_, secs)
	var inp := pl.rig.inp
	var r := pl.rng
	var first := true
	var t := 0
	while not pl.over():
		match name:
			"mash fast":
				inp.x = [-1.0, 0.0, 1.0][r.randi() % 3]
				inp.y = [-1.0, 0.0, 1.0, 1.0][r.randi() % 4]
				inp.set_bits(r.randi() & r.randi() & 127)
			"mash":
				if t % 4 == 0:
					Driver.mash(inp, r, first)
					first = false
			"mash pop and flip":
				if t % 8 == 0:
					inp.x = [-1.0, -0.5, 0.0, 0.0, 0.5, 1.0][r.randi() % 6]
					inp.y = [-1.0, 0.0, 0.0, 1.0][r.randi() % 4]
					inp.pop = r.randf() < 0.6
					inp.flip = r.randf() < 0.4
					inp.push = r.randf() < 0.7
			"mash with LOCK held":
				if t % 8 == 0:
					inp.x = [-1.0, -0.5, 0.0, 0.0, 0.5, 1.0][r.randi() % 6]
					inp.y = [-1.0, 0.0, 0.0, 1.0][r.randi() % 4]
					inp.pop = r.randf() < 0.5
					inp.push = r.randf() < 0.7
				inp.lock = true
			"mash turns and grabs":
				if t % 12 == 0:
					inp.x = [-1.0, -0.4, 0.0, 0.0, 0.4, 1.0][r.randi() % 6]
					inp.y = [-1.0, 0.0, 0.0, 1.0][r.randi() % 4]
					inp.pop = r.randf() < 0.5
					inp.left = r.randf() < 0.3
					inp.right = not inp.left and r.randf() < 0.3
					inp.grab = r.randf() < 0.35
					inp.push = r.randf() < 0.6
			"mash slowly":
				if t % 48 == 0:
					inp.x = [-1.0, -0.3, 0.0, 0.0, 0.3, 1.0][r.randi() % 6]
					inp.y = [-1.0, 0.0, 0.0, 0.0, 1.0][r.randi() % 5]
					inp.set_bits(r.randi() & r.randi() & 127)
		pl.rig.step()
		t += 1


# ---- the rules ------------------------------------------------------------------------------------

## A short run that ends while something is held: what does it bring after the horn?
func _horn(v: Dictionary, seed_: int) -> void:
	if v.do == "grind":
		var list := _entries(v.group, ["grind"])
		pl.rng.seed = seed_
		var best := {}
		for e: Dictionary in list:
			if best.is_empty() or float(e.get("left", 0.0)) > float(best.get("left", 0.0)):
				best = e
		var h := pl.places.ground(best.from - best.d * minf(float(best.run), 7.0), 0.7, 0.9)
		pl.begin({"pos": _arr(h.position + Vector3.UP * 0.02) if not h.is_empty() else _arr(best.from), "dir": _arr(best.d), "speed": 6.5}, seed_, 2.0)
		var e := best
		pl.attempt(func() -> Dictionary:
			var p := Skills.draw(e, pl.rng)
			p.exit = "end"
			p.flip = -1
			p.spin = 0.0
			return pl.sk.run(e, p))
		return
	var a: Vector3 = v.home.a
	var d := Places.flat(Vector3(v.home.b) - a)
	pl.begin({"pos": _arr(a + d * 0.6 + Vector3.UP * 0.02), "dir": _arr(d), "speed": 6.5}, seed_, 2.0)
	# something first, so that there is a line
	pl.attempt(func() -> Dictionary: return pl.sk.flat({"do": "flip", "flip": 1}))
	match v.do:
		"manual", "nose":
			while pl.rig.score.time_left > 0.35 and not pl.over():
				pl.rig.inp.clear()
				pl.rig.step()
			pl.sk.flat({"do": v.do, "dur": 60.0, "exit": "end"})
		"air":
			while pl.rig.score.time_left > 0.5 and not pl.over():
				pl.rig.inp.clear()
				pl.rig.step()
			pl.sk.flat({"do": "spin", "flip": -1, "load": 0.4, "spin": 180.0})


## Crouched for as long as he rolls, up and down and up again: how fast can that get? (player.gd tells top_speed, top_e)
func _pump(v: Dictionary, seed_: int, secs: float) -> void:
	pl.begin(_run_up(_entries(v.group, ["lip"]), seed_), seed_, secs)
	var sim := pl.rig.sim
	var slow := 0
	while not pl.over():
		if sim.state != SkaterSim.S.RIDE and sim.state != SkaterSim.S.AIR and not pl.ready():
			continue
		var inp := pl.rig.inp
		inp.clear()
		inp.pop = sim.state == SkaterSim.S.RIDE
		inp.push = sim.state == SkaterSim.S.RIDE and sim.up.y > 0.97 and sim.vel.length() < SkaterSim.CRUISE_HARD
		inp.x = float(v.steer) if sim.state == SkaterSim.S.RIDE and sim.up.y < 0.9 else 0.0
		pl.rig.step()
		slow = slow + 1 if sim.vel.length() < 1.0 else 0
		if slow > 120:
			# against something: round, and on
			slow = 0
			_on(0.8)


var _beside := {}
var _beside_done := false

## Ways up slopes that can be rolled to, along a wall beside them: name of the slope -> [entries as places.gd has them, 0.45 m off the wall, with "side" (to the wall)].
func _beside_walls() -> Dictionary:
	if _beside_done:
		return _beside
	_beside_done = true
	var seen := {}
	for c: Vector3 in _rolled_to():
		var h := pl.places.ground(c, 0.5, 0.5)
		if h.is_empty() or h.normal.y > 0.955 or h.normal.y < 0.45:
			continue
		var p: Vector3 = h.position
		var by: Dictionary = Wild.beside(w, p, h.normal)
		if by.is_empty():
			continue
		var nw: Vector3 = by.n
		var d: Vector3 = by.d
		var b := pl.places.ground(p + nw * (0.45 - float(by.gap)), 0.6, 0.6)
		if b.is_empty():
			continue
		var foot := _along_slope(b.position, -d)
		var crest := _along_slope(b.position, d)
		var rise: float = crest[0].y - foot[0].y
		if not foot[1] or rise < 0.3 or rise > 6.0:
			continue
		var key := "%d %d %d %d" % [roundi(foot[0].x), roundi(foot[0].y), roundi(foot[0].z), roundi(d.x * 2.0) * 10 + roundi(d.z * 2.0)]
		if seen.has(key):
			continue
		seen[key] = true
		var rw := pl.places.runway(foot[0], d, 10.0, 0.5)
		if rw[0] < 1.5:
			continue
		var name: String = w.who(h)
		if not _beside.has(name):
			_beside[name] = []
		_beside[name].append({"how": "up", "group": 0, "poly": -1, "s": 0.0, "at": crest[0], "d": d, "r": d.cross(Vector3.UP), "take": Vector2(crest[0].x - foot[0].x, crest[0].z - foot[0].z).length(), "run": rw[0], "gate": rw[1], "h": minf(rise, 1.2), "out": -d, "yaw": 0.0, "kind": "bank", "from": foot[0], "steep": 0.0, "side": -nw, "off": 0.45})
	return _beside


## Middles of cells of ground that can be rolled to (where it is not known what can: of all ground, every half a metre).
func _rolled_to() -> PackedVector3Array:
	var out := PackedVector3Array()
	if w._rolled.is_empty():
		var z: float = w.lo.z
		while z < w.hi.z:
			var x: float = w.lo.x
			while x < w.hi.x:
				var h: Dictionary = w.ray(Vector3(x, w.hi.y + 1.0, z), Vector3(x, w.lo.y - 1.0, z))
				if not h.is_empty():
					out.append(h.position)
				x += 0.5
			z += 0.5
		return out
	for i: int in w._rolled:
		for y: float in w._rolled[i]:
			out.append(Vector3(w._gx + (i % w._gw + 0.5) * w.CELL, y, w._gz + (i / w._gw + 0.5) * w.CELL))
	return out


## Along d from p to where the slope ends: [there, whether it lies flat there].
func _along_slope(p: Vector3, d: Vector3) -> Array:
	for k in 60:
		var h := pl.places.ground(p + d * 0.2, 0.35, 0.35)
		if h.is_empty() or h.normal.y < 0.3:
			return [p, false]
		p = h.position
		if h.normal.y > 0.975:
			return [p, true]
	return [p, false]


## Up a bank along the wall beside it with LOCK held all the way (or tapped), nearer to it or further off, straight or slanted to it; and again.
func _lock_up(v: Dictionary, seed_: int, secs: float) -> void:
	# (straight up beside it, or slanted so that he comes to the wall low or high on the slope: so far off it he begins)
	var list: Array = []
	for q: Dictionary in _beside_walls()[v.name]:
		for how: Array in [[0.0, 0.0], [0.25, 0.4], [0.25, 0.8], [0.45, 0.3], [0.45, 0.7], [0.7, 0.2], [0.7, 0.5]]:
			var off: float = 0.35 + float(q.take) * how[1] * tan(how[0])
			if off > 3.5:
				continue
			var e: Dictionary = q.duplicate()
			for x: String in ["at", "from", "gate"]:
				e[x] = Vector3(e[x]) + q.side * (0.45 - off)
			e.off = off
			e.slant = how[0]
			list.append(e)
	pl.begin(_run_up(list, seed_), seed_, secs)
	var r := pl.rng
	while not pl.over():
		if not pl.ready():
			continue
		pl.get_going(2.0)
		var cand := pl.fitting(list, 8)
		if cand.is_empty():
			if not pl.come_round(list):
				continue
			cand = pl.fitting(list, 8)
		if cand.is_empty():
			_on(0.3)
			continue
		var e: Dictionary = cand[r.randi() % cand.size()]
		_up_beside(e, Places.flat(Vector3(e.d) + e.side * tan(e.slant)), [5.0, 6.4, 7.2, Skills.FAST][r.randi() % 4], int(v.tap), [-1.0, 0.2, 0.4, 0.6][r.randi() % 4] * float(e.take))
		if pl.sk.total_ticks == _last_ticks:
			_on(0.3)
		_last_ticks = pl.sk.total_ticks


## (LOCK goes down `from_` metres up the slope; before it where that is negative)
func _up_beside(e: Dictionary, d: Vector3, v: float, tap: int, from_: float) -> void:
	var sim := pl.rig.sim
	var inp := pl.rig.inp
	var did := pl.rig.did
	var t0 := sim.time
	var k := 0
	var begun := -1.0
	var been := false
	var down := false
	pl.sk._clear()
	while sim.time - t0 < 5.0 and (begun < 0.0 or sim.time - begun < 3.0) and not pl.over():
		inp.clear()
		if sim.state == SkaterSim.S.RIDE:
			if begun < 0.0:
				# straight along the way up until he is there, and slanted to the wall on it
				inp.x = pl.sk.line_x(e.at, e.d)
				pl.sk._pace(v)
				if (Vector3(e.from) - sim.pos).dot(e.d) < 1.2 or sim.up.y < 0.95:
					begun = sim.time
			else:
				inp.x = pl.sk.line_x(sim.pos, d) if (Vector3(e.from) - sim.pos).dot(e.d) < 0.3 else pl.sk.line_x(e.at, e.d)
				if sim.up.y < 0.95 and not been and (Vector3(e.at) + e.side * float(e.off) - sim.pos).dot(e.side) < 1.2:
					been = true
					did["ups beside a wall"] = int(did.get("ups beside a wall", 0)) + 1
				if sim.up.y > 0.97 and (been and sim.time - begun > 0.8 or sim.vel.length() < 0.4):
					break
		elif sim.state == SkaterSim.S.GRIND:
			inp.x = pl.sk.balance()
		elif sim.state == SkaterSim.S.BAIL:
			break
		down = down or (begun >= 0.0 and (sim.pos - Vector3(e.from)).dot(e.d) > from_)
		inp.lock = down and (tap == 0 or k % (tap * 2) < tap)
		k += 1
		var ok: bool = pl.sk._step()
		for ev: Dictionary in pl.rig.events:
			if ev.e == "hop" and ev.get("wall", false):
				did["hops along a wall"] = int(did.get("hops along a wall", 0)) + 1
		if not ok:
			break
	pl.sk._hands_off()


## Tricks, and a fall whenever there is one to be had.
func _fall_run(v: Dictionary, seed_: int, secs: float) -> void:
	pl.begin(_spawn(v.spawn), seed_, secs)
	while not pl.over():
		if not pl.ready():
			continue
		pl.sk.go_to(pl.rig.sim.pos + pl.heading().rotated(Vector3.UP, pl.rng.randf_range(-0.5, 0.5)) * 12.0, 7.4, 1.4, 1.0)
		if pl.rig.sim.state == SkaterSim.S.RIDE:
			pl.sk.flat({"do": "flip", "flip": pl.rng.randi() % 8})
		if pl.rig.sim.state == SkaterSim.S.RIDE:
			# pop, and throw the board round so that it comes down across
			pl.sk.flat({"do": "spin", "flip": -1, "load": 0.3, "spin": 90.0})


# ---- a few actions in turn ------------------------------------------------------------------------------

## The actions of evolve.gd, one after another, until the horn.
func play_acts(acts: Array, seed_: int, secs := 120.0) -> Dictionary:
	pl.skill = 1.0
	pl.tries = 4
	pl.rng.seed = seed_
	var go := {}
	for a: Dictionary in acts:
		if a.t == "go":
			go = a
			break
	if go.is_empty():
		# all on the flat: up and down the longest clear stretch
		find_homes()
		var a0: Vector3 = homes[0].a
		var d := Places.flat(Vector3(homes[0].b) - a0)
		pl.begin({"pos": _arr(a0 + d * 0.6 + Vector3.UP * 0.02), "dir": _arr(d), "speed": 5.5}, seed_, secs)
	else:
		var l := _entries(go.g, [go.how])
		var e0: Dictionary = l[pl.rng.randi() % l.size()]
		var h := pl.places.ground(e0.from - e0.d * minf(float(e0.run), 7.0), 0.7, 0.9)
		pl.begin({"pos": _arr(h.position + Vector3.UP * 0.02) if not h.is_empty() else _arr(e0.from), "dir": _arr(e0.d), "speed": 6.0}, seed_, secs)
	var lists: Array = []
	for a: Dictionary in acts:
		lists.append(_entries(a.g, [a.how]) if a.t == "go" else [])
	var home: Vector3 = (homes[0].a + homes[0].b) * 0.5 if go.is_empty() else Vector3.ZERO
	var i := 0
	var idle := 0
	while not pl.over():
		if not pl.ready():
			continue
		var sim := pl.rig.sim
		var k := i % acts.size()
		var a: Dictionary = acts[k]
		if go.is_empty() and not _pace(home):
			continue
		if a.t == "flat":
			if sim.up.y > 0.97 and sim.vel.length() > 1.5:
				var rf := pl.attempt(func() -> Dictionary: return pl.sk.flat({"do": a.do, "flip": a.flip if a.do in ["flip", "nollie", "flatland"] else -1, "spin": a.spin if a.do == "spin" else 0.0, "dur": a.dur, "load": a.load, "side": 1.0, "times": 2, "exit": "end"}))
				i += 1
				idle = 0
				if rf.get("gave_up", false):
					_on(0.35)
			else:
				pl.sk.go_to(sim.pos + pl.heading() * 5.0, 6.4, 0.2, 1.0)
				idle += 1
				if idle > 12:
					i += 1
					idle = 0
			continue
		var cand := pl.fitting(lists[k], 6)
		if cand.is_empty():
			if not pl.come_round(lists[k], 7):
				idle += 1
				if idle > 4:
					i += 1
					idle = 0
				continue
			cand = pl.fitting(lists[k], 6)
			if cand.is_empty():
				_on(0.3)
				continue
		var prm: Dictionary = a.prm
		var r := pl.attempt(func() -> Dictionary:
			var p := prm.duplicate()
			# the same thing done with a little more or less load, as a hand would
			p.load = clampf(float(p.load) + pl.rng.randf_range(-0.05, 0.05), 0.06, 0.46)
			return pl.sk.run(cand[pl.rng.randi() % cand.size()], p))
		i += 1
		idle = 0
		if r.get("gave_up", false):
			pl.sk.go_to(sim.pos + pl.heading().rotated(Vector3.UP, pl.rng.randf_range(-2.0, 2.0)) * 8.0, 6.4, 1.0, 1.0)
	pl.finish()
	var s := pl.summary()
	s.seed = seed_
	return s


# ---- skating round ------------------------------------------------------------------------------------

## Somebody who knows the place: looks at a few things that could be done next, and at what could be done after
## that, does what promises most for the time it takes, misses now and then (`skill`), and lets the line bank when it
## has enough obstacles in it (`bank`).
func _varied(v: Dictionary, seed_: int, secs: float) -> void:
	pl.begin(_spawn(v.spawn), seed_, secs)
	_varied_on(int(v.bank))


## Everything he can do, on these obstacles only, or near this place only.
func _circuit_run(v: Dictionary, seed_: int, secs: float) -> void:
	var list: Array = []
	if v.has("groups"):
		for g: int in v.groups:
			list += _entries(g, EVERY)
	else:
		for e: Dictionary in pl.places.entries:
			if Vector2(e.at.x - v.centre.x, e.at.z - v.centre.z).length() < float(v.within) and absf(e.at.y - v.centre.y) < 4.0:
				list.append(e)
	pl.begin(_run_up(list, seed_), seed_, secs)
	_varied_on(int(v.bank), list)


## A place to start from: the run-up of one of these.
func _run_up(list: Array, seed_: int) -> Dictionary:
	pl.rng.seed = seed_
	var e0: Dictionary = {}
	var h := {}
	for k in 12:
		e0 = list[pl.rng.randi() % list.size()]
		h = pl.places.ground(e0.from - e0.d * minf(float(e0.run), 7.0), 0.7, 0.9)
		if not h.is_empty() and pl.places.rolls_there(h.position):
			break
	return {"pos": _arr(h.position + Vector3.UP * 0.02) if not h.is_empty() else _arr(e0.from), "dir": _arr(e0.d), "speed": 6.0}


## Sets of n obstacles that are near one another, all over the place, of all kinds; those with many ways onto them.
func _circuits(n: int, most: int) -> Array:
	var mid := {}
	var count := {}
	for e: Dictionary in pl.places.entries:
		if int(e.group) >= 10000 or int(e.group) == 0:
			continue
		mid[e.group] = Vector3(mid.get(e.group, Vector3.ZERO)) + e.at
		count[e.group] = int(count.get(e.group, 0)) + 1
	var gs: Array = mid.keys()
	for g: int in gs:
		mid[g] = mid[g] / count[g]
	gs.sort_custom(func(a, b): return count[a] > count[b] or (count[a] == count[b] and a < b))
	var out: Array = []
	var used := {}
	var kinds := {}
	for g: int in gs:
		var kd: String = pl.places.kinds.get(g, "")
		if used.has(g) or int(kinds.get(kd, 0)) >= (2 if n == 1 else 3):
			continue
		var set_: Array = [g]
		while set_.size() < n:
			var best := -1
			var bd := 30.0
			for o: int in gs:
				var d := Vector3(mid[o]).distance_to(mid[g])
				if not set_.has(o) and not used.has(o) and d < bd and count[o] >= 2:
					bd = d
					best = o
			if best < 0:
				break
			set_.append(best)
		if set_.size() < n:
			continue
		for o: int in set_:
			used[o] = true
		kinds[kd] = int(kinds.get(kd, 0)) + 1
		out.append(set_)
		if out.size() >= most:
			break
	return out


## Where most obstacles are near one another: {at, n, group}
func _clusters(r: float, most: int) -> Array:
	var got: Array = []
	for i in range(0, pl.places.entries.size(), 3):
		var c: Dictionary = pl.places.entries[i]
		var seen := {}
		for e: Dictionary in pl.places.entries:
			if int(e.group) < 10000 and not seen.has(e.group) and Vector2(e.at.x - c.at.x, e.at.z - c.at.z).length() < r and absf(e.at.y - c.at.y) < 4.0:
				seen[e.group] = true
		got.append({"at": c.at, "n": seen.size(), "group": c.group})
	got.sort_custom(func(a, b): return a.n > b.n or (a.n == b.n and str(a.at) < str(b.at)))
	var out: Array = []
	for g: Dictionary in got:
		if out.any(func(o): return Vector3(o.at).distance_to(g.at) < r * 1.5):
			continue
		out.append(g)
		if out.size() >= most:
			break
	return out


## A line somebody has found, with the hands that made it; what is left of the run is skated as it comes.
func _line_bot(v: Dictionary, seed_: int, secs: float) -> void:
	pl.begin(v.start, seed_, secs)
	var t: PackedByteArray = v.tape
	var inp := pl.rig.inp
	for k in t.size() / 3:
		if pl.over():
			return
		inp.x = (t[k * 3] - 128) / 100.0
		inp.y = (t[k * 3 + 1] - 128) / 100.0
		inp.set_bits(t[k * 3 + 2])
		pl.rig.step()
	_let_it_bank()
	_varied_on(int(v.bank))


## (list: only these; empty: whatever there is. by_stumble: lines are banked by stumbling on purpose)
func _varied_on(bank: int, list: Array = [], by_stumble := false) -> void:
	pl.sk.most = 660                    # what takes longer than this is not gone for
	while not pl.over():
		if not pl.ready():
			continue                    # (time has gone by)
		var sc := pl.rig.score
		if bank > 0 and sc.open and sc.mult >= bank:
			if by_stumble:
				_stumble()
			else:
				_let_it_bank()
			continue
		pl.get_going(3.0)
		if pl.over():
			break
		if pl.ready():
			_plan_one(list)


func _some_near(r: float) -> Array:
	var out: Array = []
	var p := pl.rig.sim.pos
	for k in 60:
		var e: Dictionary = pl.places.entries[pl.rng.randi() % pl.places.entries.size()]
		if Vector2(e.gate.x - p.x, e.gate.z - p.z).length() < r and absf(e.gate.y - p.y) < 3.5:
			out.append(e)
	return out


var shape := Callable()                 # (entry, parameters) -> what he makes of them, if he keeps to one thing
var flats := true                       # something on plain ground now and then
var known := {}                         # entry -> [tries, landed]: what this player has learned about the place
const WIDE := 8
const DEEP := 4


## A thing to do from here: an entry, or {} for something on the flat.
func _pick(cand: Array) -> Dictionary:
	var best := {}
	var bw := -1.0
	for k in 3:
		var e: Dictionary = cand[pl.rng.randi() % cand.size()]
		var kn: Array = known.get(e.id, [0, 0])
		var wt: float = pl.rng.randf() * (float(kn[1]) + 1.0) / (float(kn[0]) + 1.6)
		if pl.rig.score.used_spot.has(int(e.group)):
			wt *= 0.45
		if wt > bw:
			bw = wt
			best = e
	return best


## Tries one thing from the state it is in: {ok, save, rate, points, time, fell}
func _try(cand: Array, p0: int, t0: float) -> Dictionary:
	var r := {}
	var sim := pl.rig.sim
	if flats and (cand.is_empty() or (pl.rng.randf() < 0.12 and sim.up.y > 0.97 and sim.vel.length() > 3.5)):
		var act: String = ["flip", "flip", "manual", "nose"][pl.rng.randi() % 4]
		r = pl.sk.flat({"do": act, "flip": pl.rng.randi() % Skills.FLICKS.size() if act == "flip" else -1, "dur": pl.rng.randf_range(0.5, 1.2), "exit": "end"})
		r.ok = r.ok and not r.fell
	elif cand.is_empty():
		return {"ok": false, "points": p0, "time": t0, "rate": 0.0, "fell": false, "new": 0}
	else:
		var e := _pick(cand)
		var prm := Skills.draw(e, pl.rng)
		if shape.is_valid():
			shape.call(e, prm)
		r = pl.sk.run(e, prm)
		var kn: Array = known.get(e.id, [0, 0])
		known[e.id] = [kn[0] + 1, kn[1] + int(r.ok)]
		# not what was meant, but something, and nobody fell
		r.ok = r.ok or (not r.fell and int(r.new) > 0 and pl.points() > p0)
	r.points = pl.points()
	r.time = pl.rig.sim.time
	r.rate = float(r.points - p0) / (r.time - t0 + 0.8)
	return r


func _plan_one(list: Array = []) -> void:
	var s := pl.rig.save()
	var p0 := pl.points()
	var t0 := pl.rig.sim.time
	var cand := pl.reach(12) if list.is_empty() else pl.fitting(list, 12)
	if cand.is_empty():
		var l := _some_near(40.0) if list.is_empty() else list
		if l.is_empty() or not pl.come_round(l, 6):
			_on(0.5)
		return
	if pl.rng.randf() >= pl.skill:
		# a miss, as likely as not
		var r := _try(cand, p0, t0)
		if not r.ok:
			pl.missed += 1
		return
	var got: Array = []
	for k in WIDE:
		if k > 0:
			pl.rig.restore(s)
		var r := _try(cand, p0, t0)
		if r.ok:
			r.save = pl.rig.save()
			got.append(r)
	if got.is_empty():
		pl.rig.restore(s)
		pl.gave_up += 1
		_on(0.5)
		return
	got.sort_custom(func(a, b): return a.rate > b.rate)
	var best: Dictionary = got[0]
	var bv := -1.0
	for r: Dictionary in got.slice(0, 3):
		# and then?
		pl.rig.restore(r.save)
		var next := 0.0
		var c2: Array = []
		if pl.rig.sim.state == SkaterSim.S.RIDE:
			c2 = pl.reach(8) if list.is_empty() else pl.fitting(list, 8)
		if not c2.is_empty():
			for k in DEEP:
				if k > 0:
					pl.rig.restore(r.save)
				var q := _try(c2, p0, t0)
				if q.ok:
					next = maxf(next, q.rate)
		var v := maxf(next, float(r.rate) * 0.5)
		if v > bv:
			bv = v
			best = r
	pl.rig.restore(best.save)


## Rolls on for a moment, whatever comes of it: every turn of a bot's loop has to take time off the clock.
func _on(secs: float) -> void:
	var d: Vector3 = Places.flat(pl.rig.sim.up) if pl.rig.sim.up.y < 0.94 else pl.places.roomy(pl.rig.sim.pos, pl.heading())
	pl.sk.go_to(pl.rig.sim.pos + d.rotated(Vector3.UP, pl.rng.randf_range(-0.3, 0.3)) * 9.0, 6.4, secs, 0.5)
	if pl.sk.total_ticks == _last_ticks:
		pl.rig.inp.clear()
		pl.rig.step()
	_last_ticks = pl.sk.total_ticks


func _let_it_bank() -> void:
	var k := 0
	while pl.rig.score.open and not pl.over() and k < 40:
		var cand := pl.reach(1)
		var p: Vector3 = cand[0].gate if not cand.is_empty() else pl.rig.sim.pos + pl.heading() * 6.0
		pl.sk.go_to(p, 6.4, 0.25, 1.0)
		k += 1
		if pl.rig.sim.state == SkaterSim.S.BAIL:
			return


## On purpose: against the nearest wall or ledge at a speed that knocks and does not fell; if nothing comes off, the line is
## let bank.
func _stumble() -> void:
	var sim := pl.rig.sim
	var s := pl.rig.save()
	var best := {}
	var near: Array = _walls_near(9.0)
	for k in mini(near.size(), 5):
		if k > 0:
			pl.rig.restore(s)
		var n0: int = pl.rig.stumbles
		var b0: int = pl.rig.bails
		var t0 := sim.time
		_into(near[k][1], 3.0)
		if pl.rig.stumbles > n0 and pl.rig.bails == b0 and (best.is_empty() or sim.time - t0 < float(best.secs)):
			best = {"secs": sim.time - t0, "save": pl.rig.save()}
	if best.is_empty():
		pl.rig.restore(s)
		_let_it_bank()
	else:
		pl.rig.restore(best.save)


## [how far, where] of the walls round him, the nearest first.
func _walls_near(r: float) -> Array:
	var sim := pl.rig.sim
	var out: Array = []
	for k in 24:
		var d := Vector3(sin(TAU * k / 24.0), 0, cos(TAU * k / 24.0))
		var p: Vector3 = sim.pos + Vector3.UP * 0.30
		if sim.wq.ray(p, p + d * r) and absf(sim.wq.hit_n.y) < 0.3 and sim.wq.hit_n.dot(d) < -0.8:
			# (what is behind him costs the way round)
			out.append([p.distance_to(sim.wq.hit_pos) + 3.0 * (1.0 - d.dot(sim.fwd)), sim.wq.hit_pos])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out


func _into(p: Vector3, secs: float) -> void:
	var sim := pl.rig.sim
	var inp := pl.rig.inp
	var t0 := sim.time
	var n0: int = pl.rig.stumbles
	pl.sk._clear()
	while sim.time - t0 < secs and not pl.over() and pl.rig.stumbles == n0 and sim.state == SkaterSim.S.RIDE:
		inp.clear()
		inp.x = pl.sk.point_x(p)
		var sp := sim.vel.length()
		inp.y = -1.0 if sp > 4.3 else 0.0
		inp.push = sp < 3.3
		if not pl.sk._step():
			break
	pl.sk._hands_off()


## Up and down beside an edge with LOCK held all the way.
func _along(v: Dictionary, seed_: int, secs: float, hop: bool) -> void:
	var list := _entries(v.group, ["grind"])
	pl.begin(_run_up(list, seed_), seed_, secs)
	var e: Dictionary = list[0]
	for q: Dictionary in list:
		if w.edges.polys[q.poly].length > w.edges.polys[e.poly].length:
			e = q
	var P: EdgeSet.Poly = w.edges.polys[e.poly]
	var a: Vector3 = w.edges.at(e.poly, minf(0.3, P.length * 0.2))[0]
	var b: Vector3 = w.edges.at(e.poly, P.length - minf(0.3, P.length * 0.2))[0]
	var t := Places.flat(b - a)
	var off: Vector3 = Vector3(e.from) - Vector3(e.at)
	var side := Places.flat(off - t * off.dot(t))
	if side.length() < 0.5:
		side = t.cross(Vector3.UP)
	var ends := [a + side * 0.32 - t * 2.5, b + side * 0.32 + t * 2.5]
	var k := 0
	while not pl.over():
		if not pl.ready():
			continue
		pl.get_going(2.0)
		# (on past the end, round there, and back along the edge: LOCK held on the flat is a manual, and nobody turns round in one)
		var out := Places.flat(ends[k % 2] - ends[(k + 1) % 2])
		pl.sk.go_to(ends[k % 2] + out * 4.5, 4.6, 3.5, 1.5)
		if not pl.over() and pl.ready():
			pl.sk.go_to(ends[k % 2], 4.6, 3.5, 0.9)
		# (no longer than it takes from one end to the other: who has missed it rolls on into the lot)
		_hold_to(ends[(k + 1) % 2], 5.0, (ends[1] as Vector3).distance_to(ends[0]) / 5.0 * 1.4 + 0.5, hop)
		if pl.sk.total_ticks == _last_ticks:
			_on(0.3)
		_last_ticks = pl.sk.total_ticks
		k += 1


func _hold_to(p: Vector3, v: float, secs: float, hop: bool) -> void:
	var sim := pl.rig.sim
	var inp := pl.rig.inp
	var t0 := sim.time
	var k := 0
	pl.sk._clear()
	var way := Places.flat(p - sim.pos)
	while sim.time - t0 < secs and not pl.over():
		inp.clear()
		if way.dot(p - sim.pos) < 0.5:
			break
		if sim.state == SkaterSim.S.RIDE:
			inp.x = pl.sk.point_x(p)
			pl.sk._pace(v)
		elif sim.state == SkaterSim.S.GRIND:
			inp.x = pl.sk.balance()
		inp.lock = true
		inp.pop = hop and k % 80 < 14
		k += 1
		if not pl.sk._step():
			break
	pl.sk._hands_off()


static func _arr(v: Vector3) -> Array:
	return [v.x, v.y, v.z]
