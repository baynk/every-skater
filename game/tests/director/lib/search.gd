extends RefCounted
## Looks for a whole run: from what has been found so far that stands best at about the same time of the run, moves are tried
## on, from saved states, with the game's simulation and score; what stands best then is gone on from, second after second,
## until the horn. What "best" is: worth() of the judge (drig.gd), the score, and where the route wants to be by now.
##   A move is gone on from only when it also lands with hands that are up to 33 ms off, two times out of three (`sure`).
##   What is known of the place (book.gd) is tried first. Plans of earlier runs (`elites`) go along: where one of them can still be
## skated it is always kept, so that what is found is never worse than what was there, as far as it still can be skated.
## Seeded; the work is counted in ticks, not in seconds, so that the same call finds the same run on any machine.

const DRig := preload("res://tests/director/lib/drig.gd")
const Moves := preload("res://tests/director/lib/moves.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Hands := preload("res://tests/director/lib/hands.gd")
const Book := preload("res://tests/director/lib/book.gd")
const Plan := preload("res://tests/director/lib/plan.gd")
const Ways := preload("res://tests/director/lib/ways.gd")

const BUCKET := 1.0              # s of run that stand together
const CELL := 6.0                 # m: those who stand so near to one another are few of those who are gone on from
const W_SCORE := 3.5              # times the root of the thousands of points
const JIT := 4
const REST := 24                  # ticks at the beginning of a run
const HOLD_TO := 0.16             # s: so late a hand comes off the board, that the grab is seen all the way
const GOAL := 9.0                 # for being where the route wants to be
const FAR := 0.05                 # less for every metre to there
const PACE := 4.5                 # m/s: whoever is further from there than that brings him in the time that is left ...
const BEHIND := 0.32              # ... has so much less for every metre of it
const LATE := 0.9                 # ... and for every second after it was wanted
const LAST_ONE := 8.0             # what a trick takes after the one that is meant to be the last
const GIVE_UP := 8.0              # s after that it is let be (a goal may say: give_up)
const STURDY := 2.0               # times the part of the times it did not land with hands that are off, for every step of the plan
const LAST_LINE := 10.0           # for a best line that is the last one
const IN_HAND := 4.0              # ... and for something in hand at the horn

var w
var places: Places
var rig: DRig
var mv: Moves
var rng := RandomNumberGenerator.new()
var route := {}
var width := 5                    # states gone on from in each bucket
var per_parent := 2
var sure := 3                     # times a move is made again with hands that are off; 0: never
var sure_min := 2
var ticks_all := 3000000
var secs := 120.0
var goal_pos: Array = []          # [Vector3, radius, by, kind, id or name, how many tricks]
var beam := {}                    # bucket -> nodes
var nodes: Array = []             # [parent, step, t, v]
var known := {}                   # entry id -> [tries, landed]
var stop_buckets := 0             # run() is left after so many of them (tests)
var stop_at := 0                  # ... or at that time (ms, as Time.get_ticks_msec)
var longest := 0                  # ms: the longest a second of the run took lately (so long before stop_at none is begun)
var _b := -1                      # what run() has come to; -1: it has not been begun
var slow_at := {}                 # entry id -> speed and height together (m2/s2) that were not enough for it
var fast_at := {}                 # ... and the least that was
var finals: Array = []
var used := 0                     # ticks
var tries := 0
var say := false
var avoid := {}                   # obstacles that are not wanted (other runs have them)
var log = null                    # a list: every try is told in it (for finding out why two searches differ)
var ways: Ways = null             # how far it is to where the route wants to be
var book: Book = null             # what is known of the place
var _booked: Array = []           # the ways onto things it knows
var _booked_of = null
var found := Book.new()           # what has been learned
var outcome := {}                 # how and obstacle -> {tries, landed, why: {reason: n}}
var elites: Array = []            # plans of earlier runs, resolved
var elite_kept := 0
var sure_ticks := 0.0             # what making sure has cost a bucket lately
var kept := {}                    # the nodes that were gone on from, by number
var least := 3000                 # ticks for a bucket, at least
var beat := 1                     # hands.gd
var stats := {"tries": 0, "ok": 0, "fell": 0, "sure_tries": 0, "sure_ok": 0, "sure_by": {}, "sure_why": {}, "booked": 0, "booked_ok": 0, "why": {}}


func setup(world, pl: Places) -> void:
	w = world
	places = pl
	rig = DRig.new()
	rig.setup(w)
	rig.zone_of = places.district
	mv = Moves.new()
	mv.setup_director(rig, places)


## route: {name, start (index, name or {pos, dir, speed}), goals: [...], ban: [names], likes: {kind: times its worth (drig.gd)}, points: what part of what points are worth (1),
## walk: times what rolling slowly takes (1), v: never faster than that by his own foot (m/s), slow: [from, to] seconds in which he goes slowly because he means to}
## A goal: {zone: name, r: tricks in it} or {spot: obstacle, kind: air | grind | wall | manual, secs: at least so long (a grind, an air, a
## wallride), most: and (with secs) at most so long, not_before: its end is not before that second (not_after: not after it), last: nothing comes after it, full: points at least, spin: degrees at least} or {pos: [x, y, z], r: metres}; by: seconds of the run; worth: of GOAL.
func begin(r: Dictionary, seed_: int) -> Dictionary:
	route = r
	rng.seed = seed_
	places._rng.seed = seed_ * 7919 + 1      # (it throws dice too: how strictly the way there is looked at)
	mv.total_ticks = 0
	used = 0
	tries = 0
	beam = {}
	nodes = []
	finals = []
	_b = -1
	goal_pos = []
	for g: Dictionary in r.get("goals", []):
		if g.has("zone"):
			goal_pos.append([places.middle(g.zone), float(g.get("r", 0.0)), float(g.get("by", 999.0)), "zone", g.zone, float(g.get("worth", 1.0))])
		elif g.has("spot"):
			var ids: Array = places.ways_of(g.spot)
			if ids.is_empty():
				push_error("no such obstacle, or no way onto it: %s" % g.spot)
				continue
			goal_pos.append([places.middle_of_ways(ids), g, float(g.get("by", 999.0)), "spot", places.booked_as(places.group_named(g.spot)), float(g.get("worth", 1.0))])
		else:
			goal_pos.append([Vector3(g.pos[0], g.pos[1], g.pos[2]), float(g.get("r", 3.0)), float(g.get("by", 999.0)), "pos", 0, float(g.get("worth", 1.0))])
	rig.likes = r.get("likes", {})
	rig.walk = float(r.get("walk", 1.0))
	rig.slow_span = r.get("slow", [])
	rig.hand.beat = beat
	places.strict = 1.0
	for b: String in r.get("ban", []):
		avoid[places.booked_as(places.group_named(b))] = true
	if ways != null:
		for g: Array in goal_pos:
			g.append(_field(g))
	var at := start_of(r.get("start", 0))
	rig.begin(at, secs)
	# (who has pressed Enter sees the run begin before he does anything; and a stick that is moved in the picture of that press chooses another start)
	var rest := {"k": "wait", "n": REST}
	make(rest)
	var n := {"parent": -1, "step": rest, "goal": 0, "bonus": 0.0, "missed": 0, "sturdy": 1.0, "on": 0, "elite": [], "gain": 0.0, "from": 0.0}
	for i in elites.size():
		n.elite.append([i, 1 if not (elites[i] as Array).is_empty() and elites[i][0].k == "wait" else 0])
	_offer(n)
	return at


## Is what was landed what the goal asks for?
static func good_for(g: Dictionary, it: Dictionary, r: DRig) -> bool:
	if g.has("kind") and String(it.kind) != String(g.kind):
		return false
	if g.has("not_before") and float(it.t1) < float(g.not_before) or g.has("not_after") and float(it.t1) > float(g.not_after):
		return false
	if g.has("full") and float(it.full) < float(g.full):
		return false
	if g.has("spin"):
		var m := RegEx.create_from_string("\\b(180|360|540|720|900|1080)\\b(?! Flip)").search(String(it.name))
		if m == null or int(m.get_string()) < int(g.spin):
			return false
	if g.has("secs"):
		var secs := float(it.t1) - float(it.t0)
		if it.kind == "air":
			secs = 0.0
			for a: Array in r.airs:
				if absf(float(a[0]) - float(it.t1)) < 0.06:
					secs = a[1]
		elif it.kind == "grind":
			secs = 0.0
			for a: Array in r.grinds:
				if absf(float(a[0]) - float(it.t1)) < 0.3:
					secs = maxf(secs, a[1])
		if secs < float(g.secs) or g.has("most") and secs > float(g.most):
			return false
	return true


func _field(g: Array) -> PackedFloat32Array:
	var to: Array = []
	var reach := 1.0
	match g[3]:
		"pos":
			to = [g[0]]
			reach = maxf(float(g[1]), 1.0)
		"spot":
			for id: int in places.ways_of(g[1].spot):
				to.append(places.entries[id].from)
		"zone":
			for p: Vector3 in ways.pos:
				if places.district(p + Vector3.UP * 0.5) == g[4]:
					to.append(p)
			# (every cell of it would be a long list: the one nearest to each two metres)
			var seen := {}
			var few: Array = []
			for p: Vector3 in to:
				var c := Vector2i(floori(p.x / 1.5), floori(p.z / 1.5))
				if not seen.has(c):
					seen[c] = true
					few.append(p)
			to = few
	return ways.field("%s %s" % [g[3], g[4] if g[3] == "zone" else (g[1].spot if g[3] == "spot" else g[0])], to, reach)


## How far it is from here to where the route wants to be.
func _far(g: Array, p: Vector3) -> float:
	if ways != null:
		var d := ways.dist(g[6], p)
		if d < 1e5:
			return d
	return Vector2(p.x - g[0].x, p.z - g[0].z).length() + (8.0 if ways != null else 0.0)


func start_of(s) -> Dictionary:
	if s is Dictionary:
		return s
	if s is String:
		for q: Dictionary in w.meta.spawns:
			if q.get("name", "") == s or q.get("id", "") == s:
				return q
		push_error("no such start: %s" % s)
		return w.meta.spawns[0]
	return w.meta.spawns[int(s)]


func heading() -> Vector3:
	var f := Vector3(rig.sim.vel.x, 0, rig.sim.vel.z)
	if f.length() < 0.5:
		f = Vector3(rig.sim.fwd.x, 0, rig.sim.fwd.z)
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


# ---- what a state is worth --------------------------------------------------------------------------

## Adds to the node what has been reached of the route since its parent.
func _goals(n: Dictionary, from_shown: int) -> void:
	while int(n.goal) < goal_pos.size():
		var g: Array = goal_pos[int(n.goal)]
		var there := false
		match g[3]:
			"pos":
				there = Vector2(rig.sim.pos.x - g[0].x, rig.sim.pos.z - g[0].z).length() < g[1] and absf(rig.sim.pos.y - g[0].y) < 2.2
			"zone":
				there = rig.seen_zones.has(g[4]) and (float(g[1]) <= 0.0 or int(rig.seen_zones[g[4]][0]) >= int(g[1]))
			"spot":
				for q: Dictionary in rig.landed.slice(from_shown):
					if (int(q.on) == int(g[4]) or int(q.spot) == int(g[4])) and good_for(g[1], q, rig):
						there = true
		if not there:
			var more: Dictionary = g[1] if g[1] is Dictionary else {}
			var until: float = float(more.get("give_up", GIVE_UP))
			if rig.sim.time < float(g[2]) + until:
				return
			n.bonus = float(n.bonus) - LATE * until
			n.goal = int(n.goal) + 1
			n.missed = int(n.get("missed", 0)) + 1
			continue
		n.bonus = float(n.bonus) + GOAL * float(g[5]) - LATE * maxf(rig.sim.time - float(g[2]), 0.0)
		n.goal = int(n.goal) + 1


## What a point in hand is worth in banked ones, at that time of the run.
static func open_worth(t: float, whole: float) -> float:
	return clampf(pow(whole / maxf(t, 1.0), 0.7), 1.0, 3.0)


## How fast he may push, at that second of it.
static func pace_of(r: Dictionary, t: float) -> float:
	var s: Array = r.get("slow", [])
	return 4.5 if s.size() == 2 and t >= float(s[0]) and t < float(s[1]) else float(r.get("v", 99.0))


static func of_score(points: float, part := 1.0) -> float:
	return part * W_SCORE * sqrt(maxf(points, 0.0) / 1000.0)


func _value(n: Dictionary) -> float:
	var sc := rig.score
	var v := rig.worth() + of_score(sc.total + open_worth(rig.sim.time, secs) * rig.value(), float(route.get("points", 1.0))) + float(n.bonus)
	if int(n.goal) < goal_pos.size():
		var g: Array = goal_pos[int(n.goal)]
		var d := minf(_far(g, rig.sim.pos), 160.0)
		v -= FAR * d + BEHIND * maxf(d - PACE * maxf(float(g[2]) - rig.sim.time, 0.0), 0.0) + LATE * maxf(rig.sim.time - float(g[2]), 0.0)
	var after := 0.0
	if not goal_pos.is_empty() and int(n.goal) >= goal_pos.size() and goal_pos[-1][3] == "spot":
		after = after_last(goal_pos[-1][1], int(goal_pos[-1][4]), rig.landed, rig.sim.time, rig)
	if sc.over:
		var e := ending(rig)
		return v + e + (after if after < 0.0 or e < IN_HAND else 0.0)      # (what was waited for is given back once)
	return v + after


## A goal may say that it is the last thing of the run (last): he rolls away from it, which costs nothing, and every trick after it takes LAST_ONE.
static func after_last(g: Dictionary, on: int, landed: Array, now: float, r: DRig) -> float:
	if not g.get("last", false):
		return 0.0
	for i in range(landed.size() - 1, -1, -1):
		var q: Dictionary = landed[i]
		if (int(q.on) == on or int(q.spot) == on) and good_for(g, q, r):
			return -LAST_ONE * (landed.size() - 1 - i) if i < landed.size() - 1 else DRig.idle(maxf(now - float(q.t1), 0.0))
		if g.has("not_before") and float(q.t1) < float(g.not_before):
			break
	return 0.0


## The best line last, and something in hand when the horn goes.
static func ending(r: DRig) -> float:
	var sc := r.score
	var v := 0.0
	if not sc.lines.is_empty():
		var l: Dictionary = sc.lines[-1]
		if int(l.value) >= int(sc.best.get("value", 0)) and String(l.why) == "horn":
			v += LAST_LINE
	if sc.horn_t > 0.2:
		v += IN_HAND
		# and what it is
		if not r.landed.is_empty() and float(r.landed[-1].t1) > r.seconds - 0.05:
			v += 1.5 * clampf(DRig.fresh_worth(r.landed[-1], r.airs[-1] if not r.airs.is_empty() else [], r.grinds[-1] if not r.grinds.is_empty() else [], 0), 0.0, 9.0)
	elif not r.landed.is_empty():
		# ... or the last thing is rolled away from: two, three seconds, the line still open, and the horn
		var ago: float = r.seconds - float(r.landed[-1].t1)
		if ago >= 1.0 and ago <= 3.1:
			v += IN_HAND + DRig.idle(ago) + 1.5 * clampf(DRig.fresh_worth(r.landed[-1], r.airs[-1] if not r.airs.is_empty() else [], r.grinds[-1] if not r.grinds.is_empty() else [], 0), 0.0, 9.0)
	return v


func _offer(n: Dictionary) -> void:
	n.t = rig.sim.time
	n.v = _value(n)
	n.pos = rig.sim.pos
	if rig.score.over:
		n.save = rig.save()
		n.total = rig.score.total
		n.show = rig.worth()
		n.id = nodes.size()
		nodes.append([n.parent, n.step])
		finals.append(n)
		return
	var b := int(n.t / BUCKET)
	if not beam.has(b):
		beam[b] = []
	var list: Array = beam[b]
	var most := width * 5
	var elite: bool = not (n.elite as Array).is_empty()
	if list.size() >= most and not elite:
		if float(list[-1].v) >= float(n.v):
			return
	# (as good as the same thing in the same place)
	for q: Dictionary in list:
		if absf(float(q.v) - float(n.v)) < 0.15 and int(q.on) == int(n.on) and Vector3(q.pos).distance_to(n.pos) < 0.5 and not elite:
			return
	n.save = rig.save()
	n.id = nodes.size()
	nodes.append([n.parent, n.step])
	list.append(n)
	list.sort_custom(func(a, c): return a.v > c.v or a.v == c.v and a.id < c.id)
	if list.size() > most:
		for i in range(list.size() - 1, -1, -1):
			if (list[i].elite as Array).is_empty():
				list[i].erase("save")
				list.remove_at(i)
				break


# ---- trying -------------------------------------------------------------------------------------------

## To the end of the run, or until that time of it. false: it was left before (stop_at); called again it goes on.
func run(until := 0.0) -> bool:
	var last := int(secs / BUCKET) + 12 if until <= 0.0 else int(until / BUCKET) - 1
	var shared := int(secs / BUCKET) + 1 if until <= 0.0 else last + 1
	if _b < 0:
		kept = {}
		_b = 0
	var did := 0
	while _b <= last:
		# (what is after the horn is soon done: it is not put aside for that)
		if did > 0 and (stop_buckets > 0 and did >= stop_buckets or stop_at > 0 and _b < shared - 1 and Time.get_ticks_msec() + longest > stop_at):
			return false
		var began := Time.get_ticks_msec()
		var b := _b
		_b += 1
		if not beam.has(b):
			continue
		did += 1
		var list: Array = beam[b]
		var chosen: Array = []
		var by_parent := {}
		var by_on := {}
		var by_cell := {}
		var t_sure: int = mv.total_ticks
		# the plans that go along
		var lane := {}
		for n: Dictionary in list:
			for q: Array in n.elite:
				# (the plan as it is, step after step, before one that has left something of it out: what is done on plain ground comes off from anywhere)
				var all: bool = q.size() < 3 or q[2]
				if not lane.has(q[0]) or all and not lane[q[0]][1]:
					lane[q[0]] = [n, all]
		for k: int in lane:
			if not chosen.has(lane[k][0]):
				var n: Dictionary = lane[k][0]
				n.bonus = float(n.bonus) - STURDY * (1.0 - float(n.step.get("st", 1.0)))
				chosen.append(n)
				elite_kept += 1
		# two places for those who are furthest on the way the route wants, the others for whoever is best
		var furthest := -1
		for n: Dictionary in list:
			furthest = maxi(furthest, int(n.goal))
		var no := {}
		for q in 2:
			var most := lane.size() + (mini(2, width) if q == 0 else width)
			for n: Dictionary in list:
				if chosen.size() >= most:
					break
				if q == 0 and int(n.goal) < furthest or no.has(n.id) or chosen.has(n):
					continue
				var cell := Vector3i(Vector3(n.pos) / CELL)
				if int(by_parent.get(n.parent, 0)) >= per_parent or int(by_on.get(n.on, 0)) >= maxi(2, width / 2) or int(by_cell.get(cell, 0)) >= maxi(2, width / 3 + 1):
					continue
				if sure > 0 and int(n.parent) >= 0 and not n.step.is_empty() and n.step.k != "roll":
					if not _is_sure(n):
						no[n.id] = true
						continue
				by_parent[n.parent] = int(by_parent.get(n.parent, 0)) + 1
				by_on[n.on] = int(by_on.get(n.on, 0)) + 1
				by_cell[cell] = int(by_cell.get(cell, 0)) + 1
				chosen.append(n)
		sure_ticks = lerpf(sure_ticks, mv.total_ticks - t_sure, 0.3)
		for n: Dictionary in list:
			if not chosen.has(n):
				n.erase("save")
		beam.erase(b)
		if chosen.is_empty():
			continue
		for n: Dictionary in chosen:
			kept[n.id] = n
		var left := maxi(1, shared - b)
		var budget := maxi(least, int((ticks_all - mv.total_ticks) / float(left) - sure_ticks))
		_expand_all(chosen, budget)
		if say and b % 8 == 0:
			var t: Dictionary = list[0]
			print("%5.1f s  %d states, best %.1f (show %.1f, %d points and %d in hand, goal %d of %d), %d tries, %.1f M ticks" % [t.t, chosen.size(), t.v, t.get("show", 0.0), int(t.get("points", 0)), int(t.get("hand", 0)), t.goal, goal_pos.size(), stats.tries, mv.total_ticks / 1e6])
		longest = maxi(Time.get_ticks_msec() - began, int(longest * 0.97))
		# (what is behind is not gone back to)
		for id in kept.keys():
			if float(kept[id].t) < b * BUCKET - 14.0:
				kept.erase(id)
	finals.sort_custom(func(a, c): return a.v > c.v or a.v == c.v and a.id < c.id)
	_b = -1
	return true


const ASIDE: Array[String] = ["beam", "nodes", "known", "finals", "kept", "slow_at", "fast_at", "stats", "outcome", "elite_kept", "sure_ticks", "least", "used", "tries", "_b"]

## All of a search that was left, in a file; go_on() of another one (set up and begun the same way) takes it from there.
func put_aside(path: String) -> void:
	var d := {"rng": rng.state, "places": places._rng.state, "ticks": mv.total_ticks, "found": found.recs}
	for k: String in ASIDE:
		d[k] = get(k)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	var raw := var_to_bytes(d)
	f.store_64(raw.size())
	f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)


func go_on(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	var size := f.get_64()
	var d: Dictionary = bytes_to_var(f.get_buffer(f.get_length() - 8).decompress(size, FileAccess.COMPRESSION_ZSTD))
	for k: String in ASIDE:
		set(k, d[k])
	rng.state = d.rng
	places._rng.state = d.places
	mv.total_ticks = d.ticks
	found.recs = d.found
	# (a node's step is the one in the list of all steps: what is learned of it later is written into both)
	for n: Dictionary in _all_nodes():
		n.step = nodes[int(n.id)][1]
	return true


func _all_nodes() -> Array:
	var out: Array = finals.duplicate()
	for b: int in beam:
		out.append_array(beam[b])
	for id in kept:
		out.append(kept[id])
	return out


## From somewhere in a run (`mark`: goal, bonus, elite), for so many ticks, until that time of it: what stands beyond it, best first.
func window(save: Dictionary, mark: Dictionary, until: float, ticks: int) -> Array:
	beam = {}
	nodes = []
	finals = []
	_b = -1
	rig.restore(save)
	ticks_all = mv.total_ticks + ticks
	least = clampi(int(ticks / (((until if until > 0.0 else secs) - rig.sim.time) / BUCKET + 2.0) / 2.0), 400, 3000)
	_offer({"parent": -1, "step": {}, "goal": mark.goal, "bonus": mark.bonus, "missed": 0, "sturdy": 1.0, "on": 0, "elite": mark.elite, "gain": 0.0, "from": rig.sim.time})
	run(until)
	least = 3000
	var out: Array = finals.duplicate()
	for b: int in beam:
		out.append_array(beam[b])
	out.sort_custom(func(a, c): return a.v > c.v or a.v == c.v and a.id < c.id)
	return out


## Does the move that led here land with hands that are off?
func _is_sure(n: Dictionary) -> bool:
	var p: Dictionary = kept.get(n.parent, {})
	if p.is_empty() or not p.has("save"):
		return true
	var good := 0
	var kind: String = n.step.k if n.step.k != "go" else places.entries[int(n.step.e)].how
	for k in sure:
		rig.restore(p.save)
		rig.hand.jit = JIT
		rig.hand.seed_(int(n.id) * 31 + k * 7 + 5)
		var r := make(n.step)
		var same := Plan.came_off(n.step, r)
		good += int(same)
		stats.sure_tries += 1
		if not same:
			var key: String = "%s%s: %s" % [kind, " " + String(n.step.p.get("do", "")) if kind in ["lip", "up"] else "", r.why]
			stats.sure_why[key] = int(stats.sure_why.get(key, 0)) + 1
		if good + (sure - 1 - k) < sure_min:
			break
	rig.hand.jit = 0
	n.sturdy = float(good) / sure
	n.bonus = float(n.bonus) - STURDY * (1.0 - float(n.sturdy))      # (those who go on from here have it)
	n.step.st = n.sturdy
	stats.sure_ok += int(good >= sure_min)
	var q: Array = stats.sure_by.get(kind, [0, 0])
	stats.sure_by[kind] = [int(q[0]) + 1, int(q[1]) + int(good >= sure_min)]
	if good >= sure_min and n.step.k == "go" and n.step.get("as", true):
		var e: Dictionary = places.entries[int(n.step.e)]
		found.add(Book.key_of(e, places.name_of(int(e.group))), n.gain, n.sturdy, float(n.t) - float(n.from), n.step.p)
	return good >= sure_min


## One step of a plan, from where he is now.
func make(step: Dictionary) -> Dictionary:
	match String(step.k):
		"go":
			return mv.go(places.entries[int(step.e)], step.p)
		"flat":
			return mv.flat(step.p)
		"roll":
			return mv.roll(step.to, step.v, step.secs)
		"via":
			return mv.via(step.at, step.d, step.p)
		"wait":
			return mv.wait(int(step.n))
	return {"ok": false, "fell": false}


func _expand_all(chosen: Array, budget: int) -> void:
	var t0: int = mv.total_ticks
	for n: Dictionary in chosen:
		rig.restore(n.save)
		n.cand = _candidates(n)
		n.k = 0
		n.todo = []
		for q: Array in n.elite:
			for more in 4:
				n.todo.append([q[0], int(q[1]) + more, more == 0 and (q.size() < 3 or q[2])])
	var live: Array = chosen.duplicate()
	while mv.total_ticks - t0 < budget and not live.is_empty():
		for n: Dictionary in live.duplicate():
			if mv.total_ticks - t0 >= budget:
				break
			_try(n)
			if int(n.k) > 60:
				live.erase(n)
	for n: Dictionary in chosen:
		n.erase("cand")
		n.erase("todo")


const BASE := {"grind": 1.2, "lip": 1.3, "gap": 1.7, "wall": 1.3, "pad": 0.8, "up": 1.0, "over": 0.45, "slappy": 0.3}


func _candidates(n: Dictionary) -> Array:
	var sim := rig.sim
	var out: Array = []
	if sim.state != SkaterSim.S.RIDE:
		return out
	var list := places.reachable(sim.pos, heading(), sim.vel.length(), rng, 26, 420, sim.up.y)
	# and what the book knows, if it can be gone for
	if book != null:
		if _booked_of != book:
			_booked_of = book
			_booked = []
			for e: Dictionary in places.entries:
				if book.recs.has(Book.key_of(e, places.name_of(int(e.group)))):
					_booked.append(e)
		var f := heading()
		for e: Dictionary in _booked:
			var to: Vector3 = e.at - sim.pos
			if to.length() < 24.0 and to.x * f.x + to.z * f.z > -2.0 and places.fits(e, sim.pos, f, sim.vel.length(), sim.up.y):
				list.append(e)
	# and what the route wants, if it can be gone for
	if int(n.goal) < goal_pos.size() and goal_pos[int(n.goal)][3] == "spot":
		for id: int in places.ways_of(goal_pos[int(n.goal)][1].spot):
			if places.fits(places.entries[id], sim.pos, heading(), sim.vel.length(), sim.up.y):
				list.append(places.entries[id])
	var seen := {}
	for e: Dictionary in list:
		if seen.has(e.id) or avoid.has(int(e.group)) or slow_at.has(e.id) and too_slow(e, energy(e)):
			continue
		seen[e.id] = true
		out.append([e, _weight(e, n)])
	return out


func _weight(e: Dictionary, n: Dictionary) -> float:
	var wt: float = BASE.get(e.how, 0.5)
	if book != null and not e.has("key"):
		e.key = book.nearest(e, places.name_of(int(e.group)))
	var v: Array = rig.visits.get(int(e.group), [0, 0.0])
	wt *= [1.0, 0.12, 0.03][mini(int(v[0]), 2)]
	wt *= float(rig.less.get(int(e.group), 1.0))
	var kn: Array = known.get(e.id, [0, 0])
	wt *= 0.12 + (float(kn[1]) + 1.0) / (float(kn[0]) + 1.5)
	if book != null:
		wt *= 1.0 + 0.6 * clampf(book.best(e.key), 0.0, 5.0)
	if e.how == "grind":
		wt *= 0.5 + 0.08 * minf(float(e.get("left", 2.0)), 14.0)
	elif e.how == "lip":
		wt *= 0.6 + 0.3 * minf(float(e.h), 2.6)
	# (nobody likes to see him roll)
	var gate: Vector3 = e.get("gate", e.at)
	wt *= clampf(1.6 - 0.35 * Vector2(gate.x - rig.sim.pos.x, gate.z - rig.sim.pos.z).length() / clampf(rig.sim.vel.length(), 5.0, 8.0), 0.2, 1.3)
	if int(n.goal) < goal_pos.size():
		var g: Array = goal_pos[int(n.goal)]
		if g[3] == "spot" and int(e.group) == int(g[4]):
			wt *= 6.0
		else:
			# rather on the way there
			var now := _far(g, rig.sim.pos)
			var then := _far(g, e.at + e.d * 3.0)
			wt *= clampf(1.0 + (now - then) * 0.06, 0.3, 2.2)
	return wt


## Speed squared as it can be when he gets there, and what he is above where its run-up begins.
func energy(e: Dictionary) -> float:
	var vv := rig.sim.vel.length_squared()
	if rig.sim.up.y > 0.965:
		# (and what he can push up to on the way there: dplaces.fits)
		var to := Vector2(e.from.x - rig.sim.pos.x, e.from.z - rig.sim.pos.z).length()
		vv = maxf(vv, minf(8.2 * 8.2, vv + 2.4 * to))
	return vv + 2.0 * Places.G * (rig.sim.pos.y - float(e.from.y))


func learn_speed(e: Dictionary, en: float, ok: bool) -> void:
	if ok:
		fast_at[e.id] = minf(float(fast_at.get(e.id, INF)), en)
	else:
		slow_at[e.id] = maxf(float(slow_at.get(e.id, -INF)), en)


func too_slow(e: Dictionary, en: float) -> bool:
	return en <= minf(float(slow_at.get(e.id, -INF)), float(fast_at.get(e.id, INF)) - 0.5)


func _pick(list: Array) -> Dictionary:
	var sum := 0.0
	for q: Array in list:
		sum += q[1]
	var x := rng.randf() * sum
	for q: Array in list:
		x -= q[1]
		if x <= 0.0:
			return q[0]
	return list[-1][0]


func _try(n: Dictionary) -> void:
	var k: int = n.k
	n.k = k + 1
	rig.restore(n.save)
	var sim := rig.sim
	var cand: Array = n.cand
	var elite := []
	var step := {}
	var booked := false
	# what the plans that go along do next; and what they do after that, when it can be got to from here
	while k < 40 and not (n.todo as Array).is_empty():
		var q: Array = (n.todo as Array).pop_front()
		var pl: Array = elites[q[0]]
		if int(q[1]) < pl.size():
			step = (pl[int(q[1])] as Dictionary).duplicate()
			elite = [[q[0], int(q[1]) + 1, q[2]]]
			break
	if step.is_empty():
		step = propose(n, k)
		var most := pace_of(route, sim.time)
		if step.k == "roll":
			step.v = minf(step.v, most)
		elif step.p.has("v"):
			step.p.v = minf(step.p.v, most)
		booked = step.get("booked", false)
		step.erase("booked")
	stats.tries += 1
	stats.booked += int(booked)
	var before := _before_step()
	var en := energy(places.entries[int(step.e)]) if step.k == "go" else 0.0
	var r := make(step)
	if log != null:
		log.append("%d %s -> %s at %s v %s t %.4f rng %d" % [n.id, step, [r.ok, r.fell, r.why, r.ticks], sim.pos, sim.vel, sim.time, rng.state])
	if step.k == "go":
		var kn: Array = known.get(step.e, [0, 0])
		known[step.e] = [kn[0] + 1, kn[1] + int(r.ok)]
		var en_: Dictionary = places.entries[int(step.e)]
		var nm: String = "%s %s" % [en_.how, places.name_of(int(en_.group))]
		if not outcome.has(nm):
			outcome[nm] = {"tries": 0, "landed": 0, "why": {}}
		outcome[nm].tries += 1
		outcome[nm].landed += int(r.ok)
		if not r.ok:
			outcome[nm].why[r.why] = int(outcome[nm].why.get(r.why, 0)) + 1
		if r.ok or r.why == "not enough speed for it":
			learn_speed(en_, en, r.ok)
	var m := _child(n, step, r, before)
	if not m.is_empty():
		stats.booked_ok += int(booked)
		if not elite.is_empty() and Plan.came_off(step, r):
			m.elite = elite
		_offer(m)


func _before_step() -> Array:
	return [rig.landed.size(), rig.show, rig.airs.size(), rig.grinds.size(), rig.sim.time, rig.flats]


## The state a step has led to, as something to go on from; {} when it is not.
func _child(n: Dictionary, step: Dictionary, r: Dictionary, before: Array) -> Dictionary:
	var sim := rig.sim
	if r.fell or sim.state == SkaterSim.S.BAIL or rig.bails > 0:
		stats.fell += 1
		return {}
	if sim.state != SkaterSim.S.RIDE and not rig.score.over:
		return {}
	if not r.ok and int(r.new) == 0 and step.k != "roll":
		stats.why[r.why] = int(stats.why.get(r.why, 0)) + 1
		return {}
	if sim.time - float(n.t) < 0.1:
		return {}
	stats.ok += 1
	if step.k != "roll" and not step.has("as"):
		step.as = r.ok
	var on := 0
	var gain := 0.0
	for i in range(int(before[0]), rig.landed.size()):
		var it: Dictionary = rig.landed[i]
		on = int(it.on)
		gain += DRig.fresh_worth(it, rig.airs[-1] if rig.airs.size() > int(before[2]) else [], rig.grinds[-1] if rig.grinds.size() > int(before[3]) else [], int(before[5]))
	for i in range(int(before[2]), rig.airs.size()):
		gain -= DRig.POOR[int(rig.airs[i][4])]
	var m := {"parent": n.id, "step": step, "goal": n.goal, "bonus": n.bonus, "missed": n.get("missed", 0), "sturdy": 1.0, "on": on, "elite": [], "gain": gain, "from": before[4], "show": rig.worth(), "points": rig.score.total, "hand": rig.value()}
	_goals(m, int(before[0]))
	return m


## Something to try from here.
func propose(n: Dictionary, k: int) -> Dictionary:
	var sim := rig.sim
	var cand: Array = n.cand
	if (k % 9 == 8 or cand.is_empty() and k % 2 == 1) and k < 30:
		return _roll_step(n)
	if k % 5 == 3 and sim.up.y > 0.9:
		var step := _via_step(n)
		if not step.is_empty():
			return step
	if cand.is_empty() or k % 7 == 5:
		var step := {"k": "flat", "p": _draw_flat()}
		if sim.up.y < 0.97 and step.p.do != "revert":
			return _roll_step(n)
		return step
	var e := _pick(cand)
	if book != null and rng.randf() < 0.65:
		var rec := book.pick(e.key, rng)
		if not rec.is_empty():
			var p: Dictionary = rec[3].duplicate()
			if rng.randf() < 0.4:
				vary(e, p)
			if int(p.get("grab", -1)) >= 0 and rng.randf() < 0.75:
				p.hold_to = HOLD_TO
			if float(p.get("v", 0.0)) > 7.0 and rng.randf() < 0.6:
				# (with PUSH he comes to 8.4 m/s since Nov 28; what the book knows was practised at 7.4)
				p.v = 8.4
			if e.how == "grind" and float(e.get("left", 2.0)) > 11.0 and not p.has("again") and rng.randf() < 0.4:
				_twice(p)
			return {"k": "go", "e": e.id, "p": p, "booked": true}
	return {"k": "go", "e": e.id, "p": draw(e)}


## Something about it done in another way.
func vary(e: Dictionary, p: Dictionary) -> void:
	var q := draw(e)
	match rng.randi() % 5:
		0:
			for k: String in ["way", "way_flip"]:
				if q.has(k):
					p[k] = q[k]
		1:
			p.land = q.land
		2:
			for k: String in ["exit", "out_flip", "out_spin", "side"]:
				if q.has(k):
					p[k] = q[k]
		3:
			for k: String in ["flip", "grab", "spin", "wind", "load"]:
				if q.has(k):
					p[k] = q[k]
			p.fakie = q.get("fakie", false)
		4:
			for k: String in ["ride", "again", "again_flip", "again_stick", "hold_to"]:
				if q.has(k):
					p[k] = q[k]


func _roll_step(n: Dictionary) -> Dictionary:
	var sim := rig.sim
	var f := heading()
	var d: Vector3
	if sim.up.y < 0.9:
		d = Places.flat(sim.up).rotated(Vector3.UP, rng.randf_range(-0.9, 0.9))
	elif int(n.goal) < goal_pos.size() and rng.randf() < 0.6:
		var g: Array = goal_pos[int(n.goal)]
		var to: Vector3 = g[0]
		if ways != null:
			var q := ways.on_the_way(g[6], sim.pos, rng.randf_range(4.0, 8.0))
			if q != Vector3.INF:
				to = q
		d = Places.flat(to - sim.pos).rotated(Vector3.UP, rng.randf_range(-0.2, 0.2))
	else:
		d = f.rotated(Vector3.UP, rng.randf_range(-1.9, 1.9))
	return {"k": "roll", "to": sim.pos + d * 9.0, "v": [6.0, 7.4, 8.3][rng.randi() % 3], "secs": rng.randf_range(0.35, 0.9)}


## Straight on, or on the way to where the route wants to be, with something done on the way.
func _via_step(n: Dictionary) -> Dictionary:
	var sim := rig.sim
	var d := heading()
	var metres := rng.randf_range(5.0, 17.0)
	var to: Vector3 = sim.pos + d.rotated(Vector3.UP, rng.randf_range(-0.35, 0.35)) * metres
	if ways != null and int(n.goal) < goal_pos.size() and rng.randf() < 0.75:
		var q := ways.on_the_way(goal_pos[int(n.goal)][6], sim.pos, metres)
		if q != Vector3.INF:
			to = q
	var t := Places.flat(to - sim.pos)
	if Vector2(to.x - sim.pos.x, to.z - sim.pos.z).length() < 3.0 or d.angle_to(t) > 0.9:
		return {}
	var p := {"v": [6.8, 7.6, 8.3][rng.randi() % 3], "way": ["flip", "flip", "flip", "manual", "nose", ""][rng.randi() % 6], "way_flip": rng.randi() % Moves.FLICKS.size(), "room": 1.0}
	return {"k": "via", "at": to, "d": t, "p": p}


# ---- dice -----------------------------------------------------------------------------------------

func _draw_flat() -> Dictionary:
	var q := rng.randf()
	if q < 0.5:
		return {"do": "flip", "load": rng.randf_range(0.24, 0.42), "flip": rng.randi() % Moves.FLICKS.size(), "spin": 0.0, "land": ["", "", "manual", "nose"][rng.randi() % 4]}
	if q < 0.58:
		return {"do": "spin", "load": 0.34, "flip": -1 if rng.randf() < 0.5 else rng.randi() % 4, "spin": [180.0, -180.0, 360.0, -360.0][rng.randi() % 4], "wind": true, "land": ""}
	if q < 0.9:
		return {"do": ["manual", "nose"][rng.randi() % 2], "dur": rng.randf_range(0.5, 1.6), "exit": ["end", "pop", "flip"][rng.randi() % 3], "out_flip": rng.randi() % Moves.FLICKS.size(), "nose": false, "land": ""}
	return {"do": "revert", "side": [1.0, -1.0][rng.randi() % 2]}


## The side of an edge on which there is ground, for somebody who goes along it that way: 1 right, -1 left, 0 both (or none).
func safe_side(e: Dictionary) -> float:
	if e.has("safe"):
		return e.safe
	var ok: Array = [0, 0]
	for i in 2:
		for far: float in [0.5, 2.0, 4.0]:
			var q: Vector3 = e.at + e.d * far + e.r * ((1.0 if i == 0 else -1.0) * 0.8)
			var hit: Dictionary = w.ray(q + Vector3.UP * 0.3, q + Vector3.DOWN * 2.6)
			ok[i] += int(not hit.is_empty() and hit.normal.y > 0.8 and not w.in_water(hit.position + Vector3.UP * 0.02))
	e.safe = 0.0
	if ok[0] >= 2 and ok[1] <= 1:
		e.safe = 1.0
	elif ok[1] >= 2 and ok[0] <= 1:
		e.safe = -1.0
	return e.safe


## A way to do an entry, as somebody would who wants it to look good.
func draw(e: Dictionary) -> Dictionary:
	var p := Moves.draw(e, rng)
	p.ride = 9.0
	p.way = ""
	p.land = ""
	p.pump = false
	p.wind = false
	var q := rng.randf()
	if q < 0.30:
		p.way = "flip"
		p.way_flip = rng.randi() % Moves.FLICKS.size()
	elif q < 0.5:
		p.way = ["manual", "nose"][rng.randi() % 2]
	if rng.randf() < 0.3:
		p.land = ["manual", "manual", "nose"][rng.randi() % 3]
	if e.how in ["grind", "pad", "over"] and rng.randf() < 0.7:
		# (a higher pop: a longer crouch before it)
		p.load = rng.randf_range(0.28, 0.44)
	match e.how:
		"grind", "slappy":
			p.exit = ["end", "pop", "flip", "flip"][rng.randi() % 4]
			var long: bool = float(e.get("left", 2.0)) > 13.0
			if rng.randf() < (0.6 if long else 0.2):
				p.ride = rng.randf_range(0.8, 2.4) if long else rng.randf_range(0.4, 2.0)
			if float(e.get("left", 2.0)) > 11.0 and rng.randf() < 0.4:
				# (up out of it, and on to it again in another way)
				_twice(p)
			p.side = [0.0, 0.0, 0.8, -0.8][rng.randi() % 4]
			var safe := safe_side(e)
			if safe != 0.0:
				# (there is nothing to land on but on that side)
				p.side = 0.8 * safe
				if p.exit == "flip":
					p.exit = "pop"
			p.v = [6.2, 7.0, 7.6, 8.3][rng.randi() % 4]
			if p.exit == "pop" and rng.randf() < 0.4:
				p.out_spin = [180.0, -180.0][rng.randi() % 2]
			elif p.exit != "pop":
				p.out_spin = 0.0
		"lip":
			p.v = [7.4, 8.4, 8.4][rng.randi() % 3]
			p.pump = rng.randf() < 0.75
			p.do = ["air", "pop", "pop", "pop", "pop", "stall", "grind", "over", "over"][rng.randi() % 9]
			if absf(e.yaw) > 40.0 and p.do == "stall":
				p.do = "grind"
			if p.do in ["air", "pop", "over"]:
				_air_trick(p, float(e.h) > 1.6)
			p.way = "" if rng.randf() < 0.7 else p.way
		"up":
			p.v = [7.0, 7.8, 8.4][rng.randi() % 3]
			p.pump = rng.randf() < 0.5
			p.do = ["pop", "pop", "air", "over"][rng.randi() % 4]
			_air_trick(p, float(e.h) > 0.9)
		"gap":
			p.v = [6.8, 7.6, 8.3][rng.randi() % 3]
			p.load = rng.randf_range(0.28, 0.42)
			p.ahead = [0.05, 0.15, 0.35, 0.6][rng.randi() % 4]
			_air_trick(p, true)
		"pad":
			p.dur = rng.randf_range(0.4, 1.4) if rng.randf() < 0.75 else 0.0
			p.exit = ["end", "pop", "flip", "flip"][rng.randi() % 4]
			if rng.randf() < 0.4:
				p.flip = rng.randi() % Moves.FLICKS.size()
				p.load = maxf(p.load, 0.3)
		"wall":
			p.exit = ["end", "pop", "pop", "flip"][rng.randi() % 4]
			p.then = "lock" if rng.randf() < 0.3 else ""
			p.ride = rng.randf_range(0.25, 0.8)
			p.way = "" if rng.randf() < 0.6 else p.way
		"over":
			_air_trick(p, false)
	if int(p.get("grab", -1)) >= 0 and rng.randf() < 0.8:
		p.hold_to = HOLD_TO
	if e.how in ["lip", "up"] and String(p.get("do", "")) in ["pop", "air"] and int(p.get("flip", -1)) < 0 and float(p.get("spin", 0.0)) == 0.0 and (int(p.get("grab", -1)) < 0 or float(Moves.GRABS[int(p.grab)][1]) < -0.5):
		# (to fakie, the back held: now and then, for a hand that is on the tail's side of the board or none)
		p.fakie = rng.randf() < 0.3
	return p


func _twice(p: Dictionary) -> void:
	p.again = rng.randf_range(0.5, 1.5)
	p.again_flip = rng.randi() % Moves.FLICKS.size() if rng.randf() < 0.7 else -1
	p.again_stick = rng.randi() % Moves.STICKS.size()
	p.ride = rng.randf_range(0.6, 2.2)


func _air_trick(p: Dictionary, big: bool) -> void:
	p.flip = -1
	p.grab = -1
	p.spin = 0.0
	var q := rng.randf()
	if big:
		if q < 0.40:
			p.grab = rng.randi() % Moves.GRABS.size()
			if rng.randf() < 0.6:
				p.spin = [180.0, -180.0, 360.0, -360.0, 540.0, -540.0][rng.randi() % 6]
		elif q < 0.62:
			p.flip = rng.randi() % Moves.FLICKS.size()
			if rng.randf() < 0.45:
				p.grab = rng.randi() % Moves.GRABS.size()
			elif rng.randf() < 0.4:
				p.spin = [180.0, -180.0, 360.0, -360.0][rng.randi() % 4]
		elif q < 0.86:
			p.spin = [180.0, -180.0, 360.0, -360.0, 540.0, -540.0, 720.0, -720.0][rng.randi() % 8]
		p.wind = absf(p.spin) >= 360.0 and rng.randf() < 0.7
	else:
		if q < 0.5:
			p.flip = rng.randi() % Moves.FLICKS.size()
		elif q < 0.7:
			p.grab = rng.randi() % Moves.GRABS.size()
		elif q < 0.9:
			p.spin = [180.0, -180.0, 360.0, -360.0][rng.randi() % 4]
			p.wind = absf(p.spin) >= 360.0


# ---- what was found -------------------------------------------------------------------------------

func plan_of(n: Dictionary) -> Array:
	var out: Array = []
	var id: int = n.id
	while id >= 0:
		var q: Array = nodes[id]
		if not (q[1] as Dictionary).is_empty():
			out.append(q[1])
		id = int(q[0])
	out.reverse()
	return out
