extends RefCounted
## Searches the level for lines: goes back to places where something was just landed, tries something else from
## there, and keeps what stays up. Every place kept knows the exact hands that led to it.

const Rig := preload("res://tests/prove/lib/rig.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Skills := preload("res://tests/prove/lib/skills.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")

const MAX_LIVE := 3500                          # places that can be gone back to
const PER_CELL := 2
const MAX_SPOTS := 24

var w
var rig: Rig
var sk: Skills
var places: Places
var rng := RandomNumberGenerator.new()

var starts: Array = []                          # {pos, dir, speed, spawn (index or -1)}
var nodes: Array = []                           # {id, parent, tape0, seg, save, start, seq, value, mult, line_no, line_tick, n_landed, last, visits, depth, how}
var live: Array = []                            # ids of nodes that can be gone back to
var cells := {}                                 # key -> [node ids]
var lines := {}                                 # "a>b>c" -> best line of that sequence
var by_how := {}                                # how -> [tries, landed]
var tries_of := {}                              # spot -> [tries, landed, tries alone, landed alone]
var why_of := {}                                # spot -> {why: n}
var links := {}                                 # "a>b" -> [n, sum of seconds between, fastest, slowest]
var kinds_landed := {}                          # trick kind -> n
var names_landed := {}                          # trick name -> n
var gaps_seen := {}                             # gap name -> times landed
var _gap_names: Array = []
var tries := 0
var singles_: Array = []                        # single tricks from a standing start, for the jitter test
var spots_landed := {}                          # spot -> times landed in any way
var in_line := {}                               # spot -> in how many different lines of three
var fresh := 0.22                               # share of tries from a new start
var skipped_start := 0
var plan: Array = []                            # what has been gone for since the last node: [{do: "go"|"move"|"flat", ...}]
var early := 0.0                                # tests: LOCK goes down this long before the edge
var sure := 0                                   # > 0: a move is kept when it also lands this many times with its own presses up to 0.1 s off
var each := 0                                   # ... and with every press and release alone so many ticks off
var left := 0.0                                 # > 0: and nothing is counted with less than this many seconds left of the line's time
var hasty := 0                                  # moves that had less
var unsure := 0                                 # moves that landed and did not then
var by_sure := {}                               # how -> [moves that landed, sure ones]
var _jit: Jitter
var _jrng := RandomNumberGenerator.new()


func setup(world, seed_: int, sim: SkaterSim = null, pl: Places = null) -> void:
	w = world
	rng.seed = seed_
	rig = Rig.new()
	rig.setup(w, sim)
	places = pl
	if places == null:
		places = Places.new()
		places.setup(w)
	sk = Skills.new()
	sk.setup(rig, places)
	_jit = Jitter.new()
	_jit.rig = rig
	_jrng.seed = seed_ + 77
	for g: Dictionary in w.meta.get("gaps", []):
		if not _gap_names.has(String(g.name)):
			_gap_names.append(String(g.name))
	for i in w.meta.get("spawns", []).size():
		var s: Dictionary = w.meta.spawns[i]
		starts.append({"pos": s.pos, "dir": s.dir, "speed": float(s.get("speed", 4.6)), "spawn": i, "name": s.get("name", "")})


func _bump(d: Dictionary, k, i: int, n := 4) -> void:
	if not d.has(k):
		var a: Array = []
		a.resize(n)
		a.fill(0)
		d[k] = a
	d[k][i] += 1


# ---- searching ----------------------------------------------------------------------------------

func explore(n: int) -> void:
	for i in n:
		_one_try()


func explore_for(msec: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < msec:
		for i in 20:
			_one_try()


func _one_try() -> void:
	tries += 1
	sk.keep_at = maxf(1.1, left + 0.5) if left > 0.0 else 1.1
	plan = []
	if live.is_empty() or rng.randf() < fresh:
		_fresh_start()
		return
	var nd := _pick()
	rig.restore(nd.save)
	nd.visits += 1
	_go_on(nd, false)


## A new beginning: at a spawn, or on the run-up of something that has not been landed much.
func _fresh_start() -> void:
	if rng.randf() < 0.35 and starts.size() > 0:
		var si := rng.randi() % starts.size()
		rig.begin(starts[si], 120.0)
		var nd := _root(starts[si])
		# roll a little first, so that not everything begins at the same metre
		if rng.randf() < 0.6:
			_go_to(rig.sim.pos + rig.sim.fwd.rotated(Vector3.UP, rng.randf_range(-0.9, 0.9)) * rng.randf_range(3.0, 12.0), 6.4, 2.5)
			if rig.bails > 0 or rig.stumbles > 0:
				return
		_go_on(nd, false)
		return
	var e := _wanted()
	if e.is_empty():
		return
	var back := minf(float(e.run), rng.randf_range(2.0, 8.0))
	var q: Vector3 = e.from - e.d * back
	var h := places.ground(q, 0.7, 0.9)
	if h.is_empty() or h.normal.y < 0.8 or not places.rolls_there(h.position):
		skipped_start += 1
		return
	var v: float = [4.6, 5.5, 6.5][rng.randi() % 3]
	if e.how in ["lip", "up"]:
		# what a hill or a wall before it would have given
		v = clampf(sqrt(2.0 * 9.81 * maxf(float(e.h), 0.2)) + rng.randf_range(0.5, 2.5), 4.6, 10.0)
	var at := {"pos": _a(h.position), "dir": _a(e.d), "speed": v, "spawn": -1, "name": "run-up of " + places.name_of(e.group)}
	if not w.room(h.position + Vector3.UP * 0.02, h.normal):
		skipped_start += 1
		return
	rig.begin(at, 120.0)
	var nd := _root(at)
	_bump(tries_of, int(e.group), 2)
	var ok := _do(nd, e)
	if ok:
		_bump(tries_of, int(e.group), 3)


static func _a(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _root(at: Dictionary) -> Dictionary:
	return {"id": -1, "parent": -1, "tape0": 0, "seg": PackedByteArray(), "save": {}, "start": at, "seq": [], "value": 0, "mult": 0, "line_no": 0, "line_tick": 0, "n_landed": 0, "last": 0, "visits": 0, "depth": 0}


## An entry of something that needs trying.
func _wanted() -> Dictionary:
	var best := {}
	var bw := -1.0
	for k in 8:
		if places.entries.is_empty():
			return {}
		# draw by obstacle, not by entry: big things have many entries
		var g: int = places.by_group.keys()[rng.randi() % places.by_group.size()]
		var t: Array = tries_of.get(g, [0, 0, 0, 0])
		var weight: float = rng.randf() / (1.0 + t[0] * 0.2 + t[2] + 6.0 * minf(t[1] + t[3], 10.0))
		if weight > bw:
			bw = weight
			var list: Array = places.by_group[g]
			best = places.entries[list[rng.randi() % list.size()]]
	return best


func _pick() -> Dictionary:
	var best := {}
	var bw := -1.0
	for k in 6:
		var nd: Dictionary = nodes[live[rng.randi() % live.size()]]
		var wt: float = rng.randf() * (1.0 + 0.7 * nd.seq.size()) / (1.0 + 0.6 * nd.visits)
		if wt > bw:
			bw = wt
			best = nd
	return best


## From where the rig stands, one move.
func _go_on(nd: Dictionary, _unused: bool) -> void:
	var sim := rig.sim
	if rng.randf() < 0.10:
		_flat(nd)
		return
	var cand: Array = places.reachable(sim.pos, _heading(), sim.vel.length(), rng, 7, 220, sim.up.y)
	if cand.is_empty():
		_wander(nd)
		return
	var best := {}
	var bw := -1.0
	for e: Dictionary in cand:
		var t: Array = tries_of.get(int(e.group), [0, 0, 0, 0])
		var wt: float = rng.randf() / (1.0 + 0.15 * minf(t[0], 60.0) / (1.0 + t[1]))
		if nd.seq.has(int(e.group)):
			wt *= 0.25
		# things further on take longer than a line stays open
		var D := Vector2(e.at.x - sim.pos.x, e.at.z - sim.pos.z).length()
		wt *= clampf(1.4 - D / 26.0, 0.25, 1.0)
		if wt > bw:
			bw = wt
			best = e
	_do(nd, best)


func _heading() -> Vector3:
	var f := Vector3(rig.sim.vel.x, 0, rig.sim.vel.z)
	if f.length() < 0.5:
		f = Vector3(rig.sim.fwd.x, 0, rig.sim.fwd.z)
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


func _do(nd: Dictionary, e: Dictionary) -> bool:
	var prm := Skills.draw(e, rng)
	if early > 0.0:
		prm.early = early
	var n0 := rig.landed.size()
	var b0 := rig.bails
	var s0 := rig.stumbles
	plan.append({"do": "move", "e": e, "prm": prm})
	var line: int = rig.line_no if rig.score.open else -1
	var res: Dictionary = sk.run(e, prm)
	plan[-1].got = res.got
	if line > 0 and rig.line_no != line:
		plan[-1].lost = true                # (the line he was in ended on the way: what comes is another one)
	_bump(by_how, e.how, 0, 2)
	_bump(tries_of, int(e.group), 0)
	if res.ok:
		_bump(by_how, e.how, 1, 2)
		_bump(tries_of, int(e.group), 1)
	else:
		if not why_of.has(int(e.group)):
			why_of[int(e.group)] = {}
		var y: String = "%s: %s" % [e.how, res.why]
		why_of[int(e.group)][y] = int(why_of[int(e.group)].get(y, 0)) + 1
	for q: Dictionary in rig.landed.slice(n0):
		_note(q)
	if rig.bails == b0 and rig.stumbles == s0 and rig.landed.size() > n0:
		_keep(nd, n0, e.how, res.ok)
	return res.ok


func _note(q: Dictionary) -> void:
	kinds_landed[q.kind] = int(kinds_landed.get(q.kind, 0)) + 1
	names_landed[q.name] = int(names_landed.get(q.name, 0)) + 1
	if int(q.spot) != 0:
		spots_landed[int(q.spot)] = int(spots_landed.get(int(q.spot), 0)) + 1
	for g: String in _gap_names:
		if Rig.jumps(q.name, g):
			gaps_seen[g] = int(gaps_seen.get(g, 0)) + 1


func _flat(nd: Dictionary) -> void:
	var n0 := rig.landed.size()
	var b0 := rig.bails
	var s0 := rig.stumbles
	var act: String = ["flip", "flip", "spin", "manual", "nose", "revert", "ollie"][rng.randi() % 7]
	var prm := {"do": act, "flip": rng.randi() % Skills.FLICKS.size(), "spin": [180.0, -180.0][rng.randi() % 2] if act == "spin" else 0.0, "load": rng.randf_range(0.15, 0.42), "dur": rng.randf_range(0.4, 1.0), "side": [1.0, -1.0][rng.randi() % 2], "exit": "end"}
	if act == "flip":
		prm.flip = rng.randi() % Skills.FLICKS.size()
	elif act != "spin":
		prm.flip = -1
	if act == "spin" or act == "ollie":
		prm.flip = -1
	plan.append({"do": "flat", "prm": prm})
	var line: int = rig.line_no if rig.score.open else -1
	sk.flat(prm)
	if line > 0 and rig.line_no != line:
		plan[-1].lost = true
	_bump(by_how, "flat", 0, 2)
	for q: Dictionary in rig.landed.slice(n0):
		_note(q)
	if rig.bails == b0 and rig.stumbles == s0 and rig.landed.size() > n0:
		_bump(by_how, "flat", 1, 2)
		_keep(nd, n0, "flat")


func _go_to(p: Vector3, v: float, secs: float) -> void:
	plan.append({"do": "go", "p": p, "v": v, "secs": secs})
	sk.go_to(p, v, secs)


## Nothing to go for from here: turn a little, or roll on, and try again from there.
func _wander(nd: Dictionary) -> void:
	var sim := rig.sim
	var b0 := rig.bails
	var s0 := rig.stumbles
	var dir := _heading().rotated(Vector3.UP, rng.randf_range(-2.2, 2.2))
	_go_to(sim.pos + dir * rng.randf_range(4.0, 12.0), 6.4, 2.0)
	if rig.bails > b0 or rig.stumbles > s0:
		return
	var cand: Array = places.reachable(sim.pos, _heading(), sim.vel.length(), rng, 4, 220, sim.up.y)
	if not cand.is_empty():
		_do(nd, cand[rng.randi() % cand.size()])


# ---- keeping --------------------------------------------------------------------------------------

func _keep(nd: Dictionary, n0: int, how: String, ok := true) -> void:
	var seq: Array = rig.seq()
	if not rig.score.open or rig.score.time_left < 6.0:
		return
	if left > 0.0 and rig.landed.slice(n0).any(func(q): return float(q.left) < left):
		hasty += 1
		plan = []
		return
	if sure > 0 and not _is_sure(nd, seq, how):
		plan = []
		return
	var last := 0
	for q: Dictionary in rig.landed.slice(n0):
		if int(q.spot) != 0:
			last = int(q.spot)
	var id := nodes.size()
	var me := {"id": id, "parent": nd.id, "tape0": nd.tape0 + nd.seg.size(), "seg": rig.tape.slice(nd.tape0 + nd.seg.size()), "save": {}, "start": rig.start, "seq": seq.duplicate(), "value": rig.value(), "mult": rig.score.mult, "line_no": rig.line_no, "line_tick": rig.line_tick, "n_landed": rig.landed.size(), "last": last if last != 0 else nd.last, "visits": 0, "depth": int(nd.depth) + 1, "how": how, "ok": ok, "plan": var_to_bytes(plan)}
	plan = []
	nodes.append(me)
	# (who went for a grind and came down on top of it has jumped onto the thing, which counts too, and no grind)
	if nd.id < 0 and how != "flat" and ok and (how != "grind" or rig.landed.slice(n0).any(func(q): return q.kind == "grind")):
		singles_.append(id)
	_links(nd, n0)
	if seq.size() >= 3 and rig.score.mult >= 3:
		_line(me)
	if seq.size() >= MAX_SPOTS:
		return
	var p := rig.sim.pos
	var h := _heading()
	var key := "%d|%d|%d|%d|%d" % [me.last, mini(seq.size(), 6), floori(p.x / 4.0), floori(p.z / 4.0), int(round(atan2(h.x, h.z) / (PI / 4.0)))]
	if not cells.has(key):
		cells[key] = []
	var c: Array = cells[key]
	if c.size() >= PER_CELL:
		# the one with the more visits makes room, if this one is worth as much
		var old: Dictionary = nodes[c[0]]
		for x: int in c:
			if nodes[x].visits > old.visits:
				old = nodes[x]
		if me.value < old.value and rng.randf() < 0.7:
			return
		c.erase(old.id)
		live.erase(old.id)
		old.save = {}
	c.append(id)
	me.save = rig.save()
	me.save.erase("tape")
	me.save.tape = rig.tape.duplicate()
	live.append(id)
	if live.size() > MAX_LIVE:
		# the most tried of a few goes
		var worst := -1
		for k in 12:
			var x: int = live[rng.randi() % live.size()]
			if worst < 0 or nodes[x].visits > nodes[worst].visits:
				worst = x
		live.erase(worst)
		nodes[worst].save = {}


## Does what has just been skated from `nd` also land with hands that are a little off?
func _is_sure(nd: Dictionary, seq: Array, how: String) -> bool:
	var now := rig.save()
	var seg: PackedByteArray = rig.tape.slice(nd.tape0 + nd.seg.size())
	var back := (func() -> void: rig.begin(nd.start, 120.0)) if nd.id < 0 else (func() -> void: rig.restore(nd.save))
	var ok := _jit.sure(back, seg, seq, _jrng, sure, Jitter.MOST, each)
	rig.restore(now)
	_bump(by_sure, how, 0, 2)
	if ok:
		_bump(by_sure, how, 1, 2)
	else:
		unsure += 1
	return ok


func _links(nd: Dictionary, n0: int) -> void:
	var prev := {}
	for k in range(mini(n0, rig.landed.size()) - 1, -1, -1):
		if int(rig.landed[k].spot) != 0:
			prev = rig.landed[k]
			break
	for k in range(n0, rig.landed.size()):
		var q: Dictionary = rig.landed[k]
		if int(q.spot) == 0:
			continue
		if not prev.is_empty() and int(prev.spot) != int(q.spot) and int(prev.line) == int(q.line):
			var key := "%d>%d" % [prev.spot, q.spot]
			var dt := float(q.t0) - float(prev.t1)
			if not links.has(key):
				links[key] = [0, 0.0, 99.0, 0.0]
			var l: Array = links[key]
			l[0] += 1
			l[1] += dt
			l[2] = minf(l[2], dt)
			l[3] = maxf(l[3], dt)
		prev = q


func _line(nd: Dictionary) -> void:
	var key := ">".join(nd.seq.map(func(x): return str(x)))
	var ticks: int = (nd.tape0 + nd.seg.size()) / 3
	if lines.has(key):
		var old: Dictionary = lines[key]
		# the shorter way from the start is the better example; a bigger value on the same way too
		if ticks >= int(old.ticks) and not (nd.value > old.value * 1.25 and ticks < int(old.ticks) * 1.2):
			old.times += 1
			return
		old.node = nd.id
		old.ticks = ticks
		old.value = nd.value
		old.mult = nd.mult
		old.times += 1
		_fill(old, nd)
		return
	var l := {"seq": nd.seq.duplicate(), "value": nd.value, "mult": nd.mult, "node": nd.id, "ticks": ticks, "times": 1}
	_fill(l, nd)
	lines[key] = l
	for s: int in nd.seq:
		in_line[s] = int(in_line.get(s, 0)) + 1


func _fill(l: Dictionary, nd: Dictionary) -> void:
	l.start = nd.start
	l.spawn = int(nd.start.get("spawn", -1))
	l.line_tick = nd.line_tick
	l.tricks = []
	for q: Dictionary in rig.landed:
		if int(q.line) == int(nd.line_no):
			l.tricks.append({"name": q.name, "spot": q.spot, "kind": q.kind, "pts": q.pts, "t0": snappedf(q.t0, 0.001), "t1": snappedf(q.t1, 0.001), "tick": q.tick})
	l.secs = snappedf((int(l.ticks) - int(nd.line_tick)) / 120.0, 0.01)


func tape_of(l: Dictionary) -> PackedByteArray:
	return tape_to(int(l.node))


func tape_to(id: int) -> PackedByteArray:
	var chain: Array = []
	while id >= 0:
		chain.push_front(nodes[id])
		id = nodes[id].parent
	var t := PackedByteArray()
	for nd: Dictionary in chain:
		t.append_array(nd.seg)
	return t


## What was gone for on the way to it, one after the other.
func plan_to(id: int) -> Array:
	var out: Array = []
	while id >= 0:
		var a: Array = bytes_to_var(nodes[id].plan)
		out = a + out
		id = nodes[id].parent
	return out


func start_of(l: Dictionary) -> Dictionary:
	return l.start


## Single moves done straight from a start: {spawn, start, node, name, kind}
func singles(how: String, n: int) -> Array:
	var out: Array = []
	for id: int in singles_:
		var nd: Dictionary = nodes[id]
		if nd.how == how:
			out.append({"node": id, "start": nd.start, "spawn": int(nd.start.get("spawn", -1)), "how": how})
			if out.size() >= n:
				break
	return out


## Seconds of skating this has cost.
func rig_seconds() -> float:
	return snappedf(sk.total_ticks / 120.0, 0.1)


func result() -> Dictionary:
	var dead: Array = []
	for g: int in places.spots:
		if not in_line.has(g):
			dead.append(g)
	return {"lines": lines.values(), "tries": tries, "dead": dead, "by_how": by_how, "nodes": nodes.size(), "live": live.size()}
