extends RefCounted
## Single presses that break what works: a stretch of a real line from a quiet moment before it (rolling, nothing else going
## on) to a little after the trick, the hands on it, and one press or release of them that is moved by up to 0.1 s. As it
## was it works, moved it breaks. For steering changes of the simulation: which of them survive now?
##
## The hands are by the clock; steering and balance are corrected as by a person who sees the ground (STEERED).
## It survives when nobody falls or stumbles and the obstacle counts (or, for a trick on nothing, when it is landed).

const Rig := preload("res://tests/prove/lib/rig.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")

const CAUSES := ["no lock", "Landed sideways", "Knocked the edge", "Clipped the edge", "Caught in a tree", "Caught a ledge", "Hung up", "Hit the wall", "Board still turning"]
# (the game says which thing it was)
const SAID := {"Knocked the wall": "", "Knocked ": "Knocked the edge", "Clipped ": "Clipped the edge", "Caught in the tree": "Caught in a tree", "Caught ": "Caught a ledge", "Hung up": "Hung up", "Hit ": "Hit the wall"}
const SHIFTS := [-12, -9, -6, -3, 3, 6, 9, 12]
const LEAD := 48                                # ticks from the beginning to the press, at least
const FURTHEST := 600                           # ... and at most
const AFTER := 12                               # the hands go on this long after the trick has been landed, then they are off
const REST := 36

var w
var rig: Rig
var jit: Jitter
var found: Array = []
var by_cause := {}
var tried := 0
var unsound := {}                               # why candidates were not taken
var _had := {}                                  # stretches of tape that other lines have brought already


func setup(world, sim: SkaterSim = null) -> void:
	w = world
	rig = Rig.new()
	rig.setup(w, sim)
	jit = Jitter.new()
	jit.rig = rig


func _not(why: String) -> void:
	unsound[why] = int(unsound.get(why, 0)) + 1


# ---- playing ----------------------------------------------------------------------------------------

## {ok, why, tick}
func play(c: Dictionary, moved: bool) -> Dictionary:
	var t := Marshalls.base64_to_raw(c.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if moved:
		t = Jitter.move_one(t, {"k": int(c.moved.k), "bit": int(c.moved.bit), "down": bool(c.moved.down)}, int(c.moved.by))
	rig.begin(c.start, 120.0)
	jit.use_way(c.way)
	jit.line_of([])
	jit.forget_tricks()
	var r: Dictionary = jit._go(t, Jitter.STEERED, 0, 0, 0, t.size() / 3)
	var spot := int(c.spot)
	var s: Array = rig.seq() if rig.score.open else rig.ended.get("seq", [])
	var why: String = r.broke
	if why == "" or why == "the line closed" or why == "an obstacle was missed":
		why = ""
		if spot != 0 and not s.has(spot):
			why = "no lock" if String(c.kind) in ["grind", "slide", "flip or spin into a grind", "lip stall"] else "missed it"
		elif spot == 0 and rig.landed.is_empty():
			why = "nothing landed"
	return {"ok": why == "", "why": why, "tick": rig.tape.size() / 3}


# ---- finding ----------------------------------------------------------------------------------------

## Every press and release of a line, moved alone. What breaks is a candidate; at most `most` of a cause from one line.
func gather(l: Dictionary, at: Dictionary, tape: PackedByteArray, seq: Array, skip_before := 0, most := 3, enough := 80) -> void:
	jit.line_of(seq)
	jit.skip_before = skip_before
	jit.begin_at = 0
	# how it was, with where it was quiet
	jit._keep_saves = true
	jit._record(at, tape)
	jit._keep_saves = false
	# (what was skated before the line began is not the line)
	var begin := jit.begin_of(rig.line_tick)
	var truth: Array = jit.truth.duplicate()
	var kinds: Array = jit.truth_kinds.duplicate()
	var ticks: Array = jit.truth_ticks.duplicate()
	var spots: Array = jit.truth_spots.duplicate()
	var saves: Array = jit._saves.duplicate()
	var way: Array = jit.get_way()
	var quiet: PackedByteArray = jit.quiets
	var mine := {}
	for q: Dictionary in Jitter.presses(tape):
		if int(q.bit) == 6 or int(q.k) < begin:
			continue
		var j := 0
		while j < truth.size() and int(ticks[j]) <= int(q.k):
			j += 1
		if j >= truth.size():
			break
		# (lines that began the same way)
		var stretch := hash([at.get("pos"), at.get("dir"), at.get("speed"), tape.slice(0, int(ticks[j]) * 3), int(q.k), int(q.bit)])
		if _had.has(stretch):
			continue
		_had[stretch] = true
		# a quiet moment before it
		var t0 := int(q.k) - LEAD - 12
		# (one at which a run goes on exactly as it was: Rig.sure)
		while t0 > 0 and (quiet[t0] == 0 or t0 % 3 != 0) and int(q.k) - t0 < FURTHEST:
			t0 -= 1
		if t0 < 0 or quiet[t0] == 0 or t0 % 3 != 0:
			_not("no quiet moment before it")
			continue
		var base := {}
		for s: int in SHIFTS:
			tried += 1
			if base.is_empty():
				base = _case(l, tape, saves, t0, j, [truth, kinds, ticks, spots], way)
				if not play(base, false).ok:
					_not("from the quiet moment it does not work as it was")
					break
			var c := base.duplicate(true)
			c.moved = {"k": int(q.k) - t0, "bit": int(q.bit), "down": bool(q.down), "by": s}
			var r := play(c, true)
			if r.ok:
				continue
			var cause := _cause(r.why)
			if cause == "" or int(mine.get(cause, 0)) >= most or int(by_cause.get(cause, 0)) >= enough:
				continue
			mine[cause] = int(mine.get(cause, 0)) + 1
			by_cause[cause] = int(by_cause.get(cause, 0)) + 1
			c.cause = cause
			c.press = Jitter.BITS[q.bit] + (" down" if q.down else " up")
			c.what = "%s %.3f s %s before %s%s: %s" % [c.press, absi(s) / 120.0, "early" if s < 0 else "late", c.trick, (" on " + String(c.spot_name)) if c.spot_name != "" else "", r.why]
			c.why = r.why
			found.append(c)


static func _cause(why: String) -> String:
	for c: String in CAUSES:
		if why == c or why.ends_with(": " + c):
			return c
	for s: String in SAID:
		if why.get_slice(": ", maxi(why.get_slice_count(": ") - 1, 0)).begins_with(s):
			return SAID[s]
	return ""


func _case(l: Dictionary, tape: PackedByteArray, saves: Array, t0: int, j: int, tr: Array, way: Array) -> Dictionary:
	var sv: Array = saves[0]
	for x: Array in saves:
		if int(x[0]) <= t0:
			sv = x
	rig.restore(sv[1])
	for k in range(int(sv[0]), t0):
		rig.inp.x = (tape[k * 3] - 128) / 100.0
		rig.inp.y = (tape[k * 3 + 1] - 128) / 100.0
		rig.inp.set_bits(tape[k * 3 + 2])
		rig.step()
	var st: Dictionary = rig.here("case")
	# the way it went from there, as it was recorded (jit holds that of another case by now)
	jit.put_way(way)
	var end := mini(int(tr[2][j]) + AFTER, tape.size() / 3)
	var t := tape.slice(t0 * 3, end * 3)
	for k in REST:
		t.append_array(PackedByteArray([128, 128, 0]))
	var spot := int(tr[3][j])
	return {"line": l.get("key", ""), "trick": tr[0][j], "kind": tr[1][j], "spot": spot, "spot_name": _name(spot), "start": st, "way": jit.pack_way(t0, end), "tape": Marshalls.raw_to_base64(t.compress(FileAccess.COMPRESSION_GZIP)), "at": t0}


func _name(spot: int) -> String:
	if spot == 0:
		return ""
	if spot >= 10000:
		return String(w.meta.gaps[spot - 10000].name)
	return String(w.meta.get("groups", {}).get(str(spot), {"name": ""}).get("name", ""))


## Up to `n` of every cause, from as many lines, obstacles and buttons as there are.
func take(n: int) -> Array:
	var out: Array = []
	for cause: String in CAUSES:
		var pool: Array = found.filter(func(c): return c.cause == cause)
		var lines := {}
		var kinds := {}
		var got := 0
		var places := {}
		while got < n and not pool.is_empty():
			var best := 0
			var bw := 9e9
			for i in pool.size():
				var c: Dictionary = pool[i]
				var k := "%s|%d|%d" % [c.press, c.spot, signi(int(c.moved.by))]
				var v := 3.0 * float(lines.get(c.line, 0)) + 2.0 * float(kinds.get(k, 0)) + 0.5 * float(kinds.get(c.press, 0)) + 4.0 * float(places.get(_place(c), 0)) + 0.001 * i
				if v < bw:
					bw = v
					best = i
			var c: Dictionary = pool.pop_at(best)
			# the same stretch of the same way (lines begin alike) with the same press: once
			if int(places.get(_place(c), 0)) >= 2 or places.has(_place(c) + "|%d|%s" % [int(c.moved.k), c.press]):
				_not("the same stretch again")
				continue
			# as it comes back from disk it still works, and still breaks
			var d: Dictionary = JSON.parse_string(JSON.stringify(c, "", true, true))
			if not play(d, false).ok or play(d, true).ok:
				_not("not the same from disk")
				continue
			var k := "%s|%d|%d" % [c.press, c.spot, signi(int(c.moved.by))]
			places[_place(c)] = int(places.get(_place(c), 0)) + 1
			places[_place(c) + "|%d|%s" % [int(c.moved.k), c.press]] = 1
			lines[c.line] = int(lines.get(c.line, 0)) + 1
			kinds[k] = int(kinds.get(k, 0)) + 1
			kinds[c.press] = int(kinds.get(c.press, 0)) + 1
			c.id = "%s %d" % [cause, got + 1]
			out.append(c)
			got += 1
	return out


static func _place(c: Dictionary) -> String:
	var p: Array = c.start.pos
	return "%.2f %.2f %.2f" % [p[0], p[1], p[2]]
