extends RefCounted
## One skater with the real score, driven tick by tick like game/src/game/session.gd drives them, with every
## tick's input kept as the game keeps it (three bytes), and able to be saved and gone back to.

const DT := 1.0 / 120.0
const HELP := "res://src/game/aim_help.gd"

var w
var sim: SkaterSim
var score: LineScore
var inp := SimInput.new()
var tape := PackedByteArray()
var events: Array = []                 # what the last tick brought
var start := {}                        # where this run began
var seconds := 120.0
# what has been landed, with times: {name, pts, full, spot (the obstacle it has put into the line, or has been in it before;
# 0: none), on (what it was done on, whether that counts or not), kind, t0, t1, tick, line, left (seconds the line still had
# when it had least, while he rolled towards it; 9: it was not open)}
var landed: Array = []
var did := {}                           # what he has done, by the simulation's events, whatever the game pays for it
var line_no := 0                       # which line of the run is open (counts up)
var line_tick := 0                     # when it was opened
var bails := 0
var stumbles := 0
var let_go := 0                         # jumps that hands made,
var by_itself := 0                      # ... and that came by themselves, for somebody who kept POP down
var airs_by_themselves := 0             # airs that began with one of these, or off the end of something, up a kerb, off a wall
var hands := Callable()                 # looks at `inp` before every tick
# what stands between a player's hands and the tape (Session.step gives a player's hands to AimHelp, and keeps on the tape what comes out of it). None: the
# hands go straight into the simulation. `inp` stays what the hands do; the tape is what the simulation gets.
var help_script: Script = null
var help = null
var helped := 0                         # ticks in which it gave the simulation something else than the hands did
var ended := {}                        # the last line that closed: {seq, value, why, items, tick}
var line_log: Array = []               # every line that was banked: [tick it was opened, tick it was banked, value, multiplier, tricks, why]
var keep := true                       # keep the tape and what was landed (off: only drive)
var make_score := Callable()           # tests: another score than the game's
var trail := PackedVector3Array()      # where the board was, four times a second
var top_speed := 0.0                   # on the board (a body that lies wedged may have any speed on paper)
var fall_speed := 0.0                  # ... and while he lay there
var top_e := -1e9                      # the height his speed and place together were good for, at best (m)
var at_horn := -1                      # points when the clock ran out (banked and open)
var fell: Array = []                   # [where, tick] of every fall, and where and when he stood again
# wherever somebody has been who should not: {kind, at, v, tick, start, tape}. restore() takes none of it back.
var outs: Array = []
var reach := {}                         # where (cells of 2 m) -> the most speed and height together anybody had there, as metres
var skated := 0                         # ticks, tried ones too
var _out_for := 0
var _wet_for := 0
var _was_v := 0.0                       # how fast he was at the look before
var _fast := false                      # faster than anybody can be, and said so (until he rolls again as one can)
var wet := 0                            # eighths of a second in the water and no fall
var _here := Vector3.INF                # in the air, on a wall or on an edge, and here since ...
var _here_for := 0                      # ... so many eighths of a second

var _began := {"air": 0.0, "grind": 0.0, "manual": 0.0, "wall": 0.0}
var _n_lines := 0
var _was_open := false
var _seq: Array = []
var _low := 9.0
var _score_vars: Array = []
var _last_kind := ""
var _given := SimInput.new()


## The game's own, where the tree has it.
static func game_help() -> Script:
	return load(HELP) if ResourceLoader.exists(HELP) else null


## A fresh one for every run: what it has seen of the run before is nothing to this one.
func _new_help() -> void:
	help = null
	if help_script != null:
		help = help_script.new()
		help.setup(sim)


func _help_state() -> Dictionary:
	var d := {}
	if help != null:
		for p in help.get_property_list():
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name != "sim":
				var v = help.get(p.name)
				d[String(p.name)] = v.duplicate() if v is Array or v is Dictionary else v
	return d


func setup(world, s: SkaterSim = null) -> void:
	w = world
	sim = s if s != null else SkaterSim.new()
	sim.setup(WorldQuery.new(w.node.get_world_3d()), w.edges)
	w.tell(sim)
	score = _new_score()
	for p in score.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not (p.name in ["sim", "gaps"]):
			_score_vars.append(String(p.name))


func _new_score() -> LineScore:
	var sc: LineScore = make_score.call() if make_score.is_valid() else LineScore.new()
	sc.setup(sim, w.meta)
	return sc


## Like Session.begin.
func begin(at: Dictionary, secs := 120.0) -> void:
	start = at
	seconds = secs
	tape = PackedByteArray()
	landed = []
	did = {}
	line_no = 0
	line_tick = 0
	bails = 0
	stumbles = 0
	let_go = 0
	by_itself = 0
	airs_by_themselves = 0
	ended = {}
	line_log = []
	events = []
	_n_lines = 0
	_was_open = false
	_seq = []
	_low = 9.0
	inp.clear()
	_new_help()
	helped = 0
	# a score that has seen nothing yet
	score = _new_score()
	trail = PackedVector3Array()
	top_speed = 0.0
	fall_speed = 0.0
	top_e = -1e9
	at_horn = -1
	wet = 0
	_was_v = 0.0
	_fast = false
	fell = []
	var p: Array = at.pos
	var d: Array = at.dir
	sim.reset(Vector3(p[0], p[1], p[2]), Vector3(d[0], d[1], d[2]).normalized(), float(at.get("speed", 4.6)))
	sim.events.clear()
	for k: String in at.get("vars", {}):
		_set_var(k, at.vars[k])
	if at.has("rng"):
		sim.rng.state = int(String(at.rng))
	if at.has("in"):
		inp.x = at["in"][0]
		inp.y = at["in"][1]
		inp.set_bits(int(at["in"][2]))
	score.start(secs)


## (as it comes back from a file: numbers are floats, places are lists; what a simulation no longer has is left out)
func _set_var(k: String, v) -> void:
	if not (k in sim):
		return
	match typeof(sim.get(k)):
		TYPE_VECTOR3:
			v = Vector3(v[0], v[1], v[2])
		TYPE_INT:
			v = int(v)
		TYPE_BOOL:
			v = bool(v)
		TYPE_ARRAY:
			v = Array(v).map(func(x): return int(x) if x is float and x == floorf(x) else x)
	sim.set(k, v)


## When something was, by the simulation's own clock: a run that begins anew has a clock that begins anew.
const STAMPS := ["late_t", "last_t", "step_t", "fell_t"]          # (not hung_at: under 0 is never)
## The simulation looks for an edge in every third tick: a run goes on exactly as it was only from such a one.
const EVERY := 3

static func sure(tick: int) -> int:
	return tick - tick % EVERY


## Where and how he is now as the start of a run: what differs from a simulation after reset at the same place. (exact at the ticks of sure())
func here(name := "") -> Dictionary:
	var now := {}
	for k: String in SkaterSim.SNAP:
		now[k] = sim.get(k)
	var p := sim.pos
	var f := sim.fwd if absf(sim.fwd.y) < 0.99 else Vector3.RIGHT
	var sp := sim.vel.length()
	var keep_sim := sim.save()
	var d := {}
	sim.reset(p, f, sp)
	for k: String in now:
		if sim.get(k) != now[k] and not (k in ["time", "ticks"]):
			d[k] = now[k]
	sim.restore(keep_sim)
	for k: String in ["pos", "vel", "up", "fwd"]:
		d[k] = now[k]
	for k: String in STAMPS:
		d[k] = float(now[k]) - float(now.time)
	for k: String in d:
		if d[k] is Vector3:
			d[k] = [d[k].x, d[k].y, d[k].z]
	return {"pos": [p.x, p.y, p.z], "dir": [f.x, f.y, f.z], "speed": sp, "spawn": -1, "name": name, "vars": d, "rng": str(sim.rng.state), "in": [inp.x, inp.y, inp.bits()]}


## One tick with what is in `inp`, rounded the way a tape keeps it.
func step() -> void:
	if hands.is_valid():
		hands.call()
	var bx := clampi(int(round(inp.x * 100.0)) + 128, 28, 228)
	var by := clampi(int(round(inp.y * 100.0)) + 128, 28, 228)
	inp.x = (bx - 128) / 100.0
	inp.y = (by - 128) / 100.0
	var got := inp
	if help != null:
		_given.copy_from(inp)
		# (all of it, where it says what all of it is: the flick that is kept, what a key is worth (none here: sticks), the grind help)
		if help.has_method("hands"):
			help.hands(_given)
		else:
			help.step(_given)
		var gx := clampi(int(round(_given.x * 100.0)) + 128, 28, 228)
		var gy := clampi(int(round(_given.y * 100.0)) + 128, 28, 228)
		helped += int(gx != bx or gy != by or _given.bits() != inp.bits())
		bx = gx
		by = gy
		_given.x = (bx - 128) / 100.0
		_given.y = (by - 128) / 100.0
		got = _given
	if keep:
		tape.append(bx)
		tape.append(by)
		tape.append(got.bits())
	sim.tick(got, DT)
	skated += 1
	if keep:
		if sim.ticks % 30 == 0:
			trail.append(sim.pos)
		if sim.state == SkaterSim.S.BAIL:
			fall_speed = maxf(fall_speed, sim.vel.length())
		else:
			top_speed = maxf(top_speed, sim.vel.length())
		if sim.state == SkaterSim.S.RIDE:
			top_e = maxf(top_e, sim.pos.y + sim.vel.length_squared() / 19.62)
	if sim.ticks % 15 == 0:
		_where()
	events = sim.events.duplicate()
	for e: Dictionary in events:
		did[e.e] = int(did.get(e.e, 0)) + 1
		var n := score.items.size()
		match e.e:
			"air":
				_began.air = sim.time
				airs_by_themselves += int(e.get("late", false) or e.get("kind", "") != "pop")
			"pop_start":
				if e.get("last", false):
					by_itself += 1
				else:
					let_go += 1
			"lock":
				_began.grind = sim.time
			"manual":
				_began.manual = sim.time
			"wall":
				_began.wall = sim.time
			"bail":
				bails += 1
				fell.append([sim.pos, sim.ticks])
			"respawn":
				if not fell.is_empty() and fell[-1].size() == 2:
					fell[-1] = [fell[-1][0], fell[-1][1], sim.pos, sim.ticks]
			"stumble":
				stumbles += 1
		score.on_event(e)
		_look(e.e, n)
	sim.events.clear()
	var n2 := score.items.size()
	score.tick(DT)
	if score.horn and at_horn < 0:
		at_horn = score.total + score.value()
	_look("tick", n2)
	if not score.open:
		_low = 9.0
	elif sim.state == SkaterSim.S.RIDE and sim.manual == 0:
		_low = minf(_low, score.patience)
	if score.feed.size() > 0:
		score.feed.clear()


## Off the map, or under water and no fall? Hanging somewhere for three seconds (a stall is held by the player)?
## (looked at eight times a second; off the map and under water are kept the second time running)
func _where() -> void:
	if sim.state == SkaterSim.S.BAIL:
		_out_for = 0
		_wet_for = 0
		_here_for = 0
		_was_v = 0.0
		_fast = false
		return
	var c := Vector2i(int(floor(sim.pos.x * 0.5)), int(floor(sim.pos.z * 0.5)))
	var e := sim.pos.y + sim.vel.length_squared() / (2.0 * SkaterSim.G)
	if e > float(reach.get(c, -1e9)):
		reach[c] = e
	var kind := ""
	if sim.state == SkaterSim.S.RIDE or (sim.state == SkaterSim.S.GRIND and sim.stall) or sim.pos.distance_squared_to(_here) > 0.09:
		_here = sim.pos
		_here_for = 0
	else:
		_here_for += 1
		if _here_for == 24:
			kind = "hangs there"
	var in_it: bool = w.in_water(sim.pos)
	_wet_for = _wet_for + 1 if in_it else 0
	if in_it:
		wet += 1
	_out_for = _out_for + 1 if not in_it and not w.in_play(sim.pos, 0.6) and not w.over_water(sim.pos) else 0
	if _wet_for == 2:
		kind = "under water"
	elif _out_for == 2:
		kind = "off the map"
	elif sim.vel.length() > SkaterSim.SPEED_CAP + 0.5 and not _fast:
		kind = "too fast"
		_fast = true
	if sim.state == SkaterSim.S.RIDE and sim.vel.length() < SkaterSim.SPEED_CAP:
		_fast = false
	if kind != "" and outs.size() < 40:
		outs.append({"kind": kind, "before": snappedf(_was_v, 0.01), "at": [snappedf(sim.pos.x, 0.01), snappedf(sim.pos.y, 0.01), snappedf(sim.pos.z, 0.01)], "v": [snappedf(sim.vel.x, 0.01), snappedf(sim.vel.y, 0.01), snappedf(sim.vel.z, 0.01)], "state": SkaterSim.S.keys()[sim.state], "tick": tape.size() / 3, "start": start, "tape": Marshalls.raw_to_base64(tape.compress(FileAccess.COMPRESSION_GZIP))})
	_was_v = sim.vel.length()


## For the file: [x, z, metres].
func reach_cells() -> Array:
	var out: Array = []
	for c: Vector2i in reach:
		out.append([c.x, c.y, snappedf(reach[c], 0.01)])
	return out


## Has something been added to the line, has it been opened or closed?
func _look(e: String, n: int) -> void:
	if score.lines.size() > _n_lines:
		_n_lines = score.lines.size()
		var l: Dictionary = score.lines[-1]
		ended = {"seq": _seq, "value": int(l.value), "why": l.why, "items": l.items.size(), "mult": l.mult, "tick": sim.ticks}
		# (what opened it took place before it was added)
		var from := line_tick if _was_open else sim.ticks - 1
		if not line_log.is_empty():
			from = maxi(from, int(line_log[-1][1]))
		line_log.append([from, sim.ticks, int(l.value), int(l.mult), l.items.size(), l.why])
		_was_open = false
		n = 0
	if score.open and not _was_open:
		_was_open = true
		line_no += 1
		line_tick = sim.ticks
		n = 0
	elif not score.open and _was_open:
		_was_open = false
		ended = {"seq": _seq, "value": 0, "why": e, "items": 0, "mult": 0, "tick": sim.ticks}
	if not score.open:
		return
	_seq = score.spots.keys()
	while n < score.items.size():
		var it: Dictionary = score.items[n]
		n += 1
		if not keep:
			continue
		var kind := "air"
		match e:
			"grind_end":
				kind = "grind"
			"manual_end":
				kind = "manual"
			"wall_end":
				kind = "wall"
			"revert_end":
				kind = "revert"
			"lock", "pop", "air":
				kind = "manual" if String(it.name).ends_with("Manual") else "air"
			_:
				if String(it.name).ends_with("Manual"):
					kind = "manual"
		var t0: float = _began.get(kind, sim.time)
		# (a plain hop up onto a block is done on the block, and the block has no place in the line for it)
		landed.append({"name": it.name, "pts": it.pts, "full": it.full, "spot": int(it.spot) if score.spots.has(int(it.spot)) else 0, "on": int(it.spot), "kind": kind, "t0": t0, "t1": sim.time, "tick": sim.ticks, "line": line_no, "left": snappedf(_low, 0.01)})
		_low = 9.0


## Is the named gap in the name of the trick (by itself, after what was done over it, before the grind it led to)?
static func jumps(trick: String, gap: String) -> bool:
	return trick == gap or trick.ends_with(", " + gap) or trick.begins_with(gap + " to ") or trick.contains(", %s to " % gap)


func seq() -> Array:
	return score.spots.keys() if score.open else []


## Value of the open line as it would be banked now.
func value() -> int:
	return score.value()


# ---- saving -----------------------------------------------------------------------------------

func save() -> Dictionary:
	var sc: Array = []
	for k: String in _score_vars:
		var v = score.get(k)
		sc.append(v.duplicate(true) if v is Array or v is Dictionary else v)
	return {"sim": sim.save(), "score": sc, "tape": tape.duplicate(), "landed": landed.duplicate(), "did": did.duplicate(), "line_no": line_no, "line_tick": line_tick, "bails": bails, "stumbles": stumbles, "jumps": [let_go, by_itself, airs_by_themselves], "began": _began.duplicate(), "n_lines": _n_lines, "was_open": _was_open, "seq": _seq, "start": start, "seconds": seconds, "in": [inp.x, inp.y, inp.bits()], "ended": ended, "trail": trail.duplicate(), "top": top_speed, "fall_speed": fall_speed, "top_e": top_e, "horn": at_horn, "fell": fell.duplicate(), "line_log": line_log.duplicate(), "wet": wet, "low": _low, "help": _help_state(), "helped": helped}


func restore(s: Dictionary) -> void:
	sim.restore(s.sim)
	for i in _score_vars.size():
		var v = s.score[i]
		score.set(_score_vars[i], v.duplicate(true) if v is Array or v is Dictionary else v)
	tape = s.tape.duplicate()
	landed = s.landed.duplicate()
	did = s.did.duplicate()
	line_no = s.line_no
	line_tick = s.line_tick
	bails = s.bails
	stumbles = s.stumbles
	let_go = s.jumps[0]
	by_itself = s.jumps[1]
	airs_by_themselves = s.jumps[2]
	_began = s.began.duplicate()
	_n_lines = s.n_lines
	_was_open = s.was_open
	_seq = s.seq
	start = s.start
	seconds = s.seconds
	ended = s.ended
	trail = s.trail.duplicate()
	top_speed = s.top
	fall_speed = s.fall_speed
	top_e = s.top_e
	at_horn = s.horn
	fell = s.fell.duplicate()
	line_log = s.line_log.duplicate()
	wet = s.wet
	_low = s.low
	events = []
	_out_for = 0
	_wet_for = 0
	_here_for = 0
	_was_v = sim.vel.length()
	_fast = _was_v > SkaterSim.SPEED_CAP
	inp.x = s.in[0]
	inp.y = s.in[1]
	inp.set_bits(s.in[2])
	_new_help()
	helped = s.get("helped", 0)
	if help != null:
		var h: Dictionary = s.get("help", {})
		for k: String in h:
			help.set(k, h[k].duplicate() if h[k] is Array or h[k] is Dictionary else h[k])
		# (a run that was saved without it: what was held then is no new press)
		if h.is_empty():
			for q: Array in [["_lock_was", inp.lock], ["_flip_was", inp.flip], ["_grab_was", inp.grab]]:
				if q[0] in help:
					help.set(q[0], q[1])


## Everything that counts, as text: equal texts, equal states.
func state_text() -> String:
	var v := PackedStringArray()
	for k in ["state", "ticks", "pos", "vel", "up", "fwd", "switched", "board_rev", "bal", "bal_v", "manual", "flip_id", "grab_id", "grind_poly", "grind_s", "spin_total", "loading", "stumble_t"]:
		var x = sim.get(k)
		if x is Vector3:
			v.append("%s %.7f %.7f %.7f" % [k, x.x, x.y, x.z])
		elif x is float:
			v.append("%s %.7f" % [k, x])
		else:
			v.append("%s %s" % [k, x])
	v.append("score %d value %d tricks %d left %.5f lines %d falls %d" % [score.total, score.value(), score.tricks_landed, score.time_left, score.lines.size(), score.falls])
	return " | ".join(v)


# ---- tapes ------------------------------------------------------------------------------------

## Plays a tape from its start. {items, best_seq, value, landed, bails}
func replay(at: Dictionary, secs: float, t: PackedByteArray) -> Dictionary:
	begin(at, secs)
	var n := t.size() / 3
	for k in n:
		inp.x = (t[k * 3] - 128) / 100.0
		inp.y = (t[k * 3 + 1] - 128) / 100.0
		inp.set_bits(t[k * 3 + 2])
		step()
	return outcome()


func outcome() -> Dictionary:
	var s := seq()
	var v := value()
	if not score.open and not ended.is_empty():
		s = ended.seq
		v = int(ended.value)
	return {"items": score.items.duplicate(), "best_seq": s, "value": v, "landed": landed.duplicate(), "bails": bails, "stumbles": stumbles, "open": score.open}
