extends RefCounted
## Plays a line again with hands that are not quite on time: every press and release moved by up to 0.1 s, or all
## of them shifted together. Three kinds of hands:
##   PLAIN    what is on the tape, at the time it is on the tape;
##   STEERED  by the clock, the steering and the balance corrected as a person who sees the ground would;
##   SIGHT    and what is pressed is pressed (early or late by what it was moved) when he gets to the place, not when the
##            clock gets to the time: a person who comes a little slower jumps at the kerb, not before it.
## With nothing moved all three do exactly what is on the tape.
## It also measures the window of every press (how far it alone can be moved) and practises: moves every press to the
## middle of its window, as somebody does who skates a line twice.

const Rig := preload("res://tests/prove/lib/rig.gd")
const Skills := preload("res://tests/prove/lib/skills.gd")

enum {PLAIN, STEERED, SIGHT}
const MODES := ["plain", "steered", "sight"]
const MOST := 12                                # ticks: 0.1 s
const SHIFTS := [-12, -6, 6, 12]
const TRIED := [-12, -9, -6, -3, 3, 6, 9, 12]
const GRINDS := ["grind", "slide", "flip or spin into a grind", "lip stall"]
const BITS := ["POP", "FLIP", "GRAB", "LOCK", "LEFT", "RIGHT", "PUSH"]
const TAIL := 90                                # a late landing still counts
const SAVE_EVERY := 48

var rig: Rig
var path := PackedVector3Array()                # where the board was before every tick, when it was landed
var vels := PackedVector3Array()                # which way and how fast it went there
var speeds := PackedFloat32Array()
var yaws := PackedFloat32Array()                # which way the board pointed, from above
var states := PackedByteArray()                 # state, and what was being balanced (x 16: 1 an edge, 2 and 3 a manual)
var bals := PackedFloat32Array()                # ... and how far off balance he was, and going
var bal_vs := PackedFloat32Array()
var quiets := PackedByteArray()                 # rolling and nothing else
var tell := Callable()                          # called with (tick, event) for everything that happens in a play
var quick := false                              # only whether the line lands: ends as soon as it cannot any more
var locks: Array = []                           # [tick, x, y, edge] of every lock: the choice the stick made
var leans := true                               # who sees leans to the edge he comes down beside
var leant := 0                                  # ... for so many ticks, over all plays
var bars := [0, 0, 0.0]                         # locks on bars, how many from between 0.10 and 0.12 m over them (main, Nov 27: told), and from how high the most
var truth: Array = []                           # names of what was landed
var truth_kinds: Array = []
var truth_ticks: Array = []
var truth_spots: Array = []
var truth_left: Array = []                      # seconds the line had left when there was least left of it, rolling, before each (9: it was not open)
var want: Array = []                            # the obstacles that make the line
var fragile := {}                               # kind -> [times it was come to with all before it right, times it was landed]
var broke_on := {}                              # name of the first trick that was not landed -> n
var skip_before := 0                            # what was landed before this many ticks is not asked for
var begin_at := 0                               # the line is skated from here: what is before it on the tape is as it was, to the tick
var examples: Array = []                        # one play of each kind of going wrong, with the hands of it: {key, why, start, tape, ...}
var _told := {}
var _count_from := -1
var _begin := {}                                # everything as it is at begin_at
var _saves: Array = []                          # [tick, state of everything] on the way, for trying one press
var _keep_saves := false


var help_script: Script = null                  # the plays (not the line as it is on record) with this between the hands and the simulation (rig.gd)
var gave := 0                                   # ticks of all plays in which it gave something else than the hands


func setup(w, sim: SkaterSim = null) -> void:
	rig = Rig.new()
	rig.setup(w, sim)


func line_of(seq: Array) -> void:
	want = []
	for x in seq:
		want.append(int(x))


## {random_<hands>: [the same tricks, n], line_<hands>: [nobody fell and all its obstacles in one line, n],
##  tricks_<hands>: [landed in order before the first that was not, of],
##  first_<hands>: for every play in which the line did not land what went wrong first: [on the way to which trick (index),
##  state, what, tick, which play it was, how many tricks had come as on the tape, what came instead of the next (whys)],
##  whys (by sight): {what happened instead of the first trick that was not the same: n}, breaks: {what ended the line: n},
##  shift: {"-0.10": {<hands>: [the same tricks, the line, tricks landed in order]}}}
func shake(_line: Dictionary, at: Dictionary, tape: PackedByteArray, n := 20, seed_ := 1, most := MOST, modes := [PLAIN, STEERED, SIGHT], shifts := SHIFTS) -> Dictionary:
	_record(at, tape)
	bars = [0, 0, 0.0]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var r := {"shift": {}, "tricks": truth.size(), "whys": {}, "breaks": {}}
	for mode: int in modes:
		r["random_" + MODES[mode]] = [0, 0]
		r["line_" + MODES[mode]] = [0, 0]
		r["tricks_" + MODES[mode]] = [0, 0]
		r["first_" + MODES[mode]] = []
	for k in n:
		var t := move_presses(tape, rng, most, begin_at)
		for mode: int in modes:
			var q := _play(at, t, mode)
			var m: String = MODES[mode]
			r["random_" + m][1] += 1
			r["random_" + m][0] += int(q.got == truth.size())
			r["line_" + m][1] += 1
			r["line_" + m][0] += int(q.line)
			r["tricks_" + m][0] += q.got
			r["tricks_" + m][1] += truth.size()
			if not q.line:
				r["first_" + m].append(q.first + [k, q.got, q.why])
			if mode == SIGHT:
				_fragile(q.got)
				if q.got < truth.size():
					r.whys[q.why] = int(r.whys.get(q.why, 0)) + 1
				if not q.line:
					r.breaks[q.broke] = int(r.breaks.get(q.broke, 0)) + 1
					_example("line|" + q.broke, {"why": "%s; went on with %s instead of %s" % [q.broke, q.why, truth[q.got] if q.got < truth.size() else "nothing"], "tricks": q.got, "of": truth})
	for s: int in shifts:
		var t := shift_all(tape, s, begin_at)
		var q := {}
		for mode: int in modes:
			var g := _play(at, t, mode)
			q[MODES[mode]] = [int(g.got == truth.size()), int(g.line), g.got]
		r.shift["%+.2f" % (s / 120.0)] = q
	r.bars = bars.duplicate()
	return r


## Keeps what has just been played, when nothing like it has been kept.
func _example(key: String, d: Dictionary) -> void:
	if int(_told.get(key, 0)) >= 2:
		return
	_told[key] = int(_told.get(key, 0)) + 1
	d.key = "%s|%d" % [key, _told[key]]
	d.start = rig.start
	d.total = rig.score.total + rig.value()
	d.at = [snappedf(rig.sim.pos.x, 0.01), snappedf(rig.sim.pos.y, 0.01), snappedf(rig.sim.pos.z, 0.01)]
	d.tick = rig.tape.size() / 3
	d.tape = Marshalls.raw_to_base64(rig.tape.compress(FileAccess.COMPRESSION_GZIP))
	examples.append(d)


func _fragile(got: int) -> void:
	for i in truth.size():
		if i > got:
			return
		var k: String = truth_kinds[i]
		if not fragile.has(k):
			fragile[k] = [0, 0]
		fragile[k][0] += 1
		if i < got:
			fragile[k][1] += 1
		else:
			broke_on[truth[i]] = int(broke_on.get(truth[i], 0)) + 1


# ---- how it was -----------------------------------------------------------------------------------

func _record(at: Dictionary, t: PackedByteArray) -> void:
	rig.begin(at, 120.0)
	record_here(t)


## From where the rig is now: plays the tape and puts on record how it went.
func record_here(t: PackedByteArray) -> void:
	_forget_way()
	_saves = []
	_begin = {}
	var sim := rig.sim
	var base: int = sim.ticks
	var n0 := rig.landed.size()
	for k in t.size() / 3:
		quiets.append(int(quiet(sim, int(t[k * 3 + 2]))))
		if k == begin_at and k > 0:
			_begin = rig.save()
		if _keep_saves and (k % SAVE_EVERY == 0 and k > begin_at or k == begin_at or k == 0):
			_saves.append([k, rig.save()])
		path.append(sim.pos)
		vels.append(sim.vel)
		speeds.append(sim.vel.length())
		yaws.append(atan2(sim.fwd.x, sim.fwd.z))
		states.append(sim.state + 16 * _balances(sim))
		bals.append(sim.bal)
		bal_vs.append(sim.bal_v)
		rig.inp.x = (t[k * 3] - 128) / 100.0
		rig.inp.y = (t[k * 3 + 1] - 128) / 100.0
		rig.inp.set_bits(t[k * 3 + 2])
		rig.step()
		for e: Dictionary in rig.events:
			if e.e == "lock":
				locks.append([k, rig.inp.x, rig.inp.y, int(e.poly)])
	truth = []
	truth_kinds = []
	truth_ticks = []
	truth_spots = []
	truth_left = []
	_count_from = -1
	for q: Dictionary in rig.landed.slice(n0):
		# (the tape may hold an earlier line)
		if int(q.tick) - base > skip_before and int(q.line) == int(rig.landed[-1].line):
			truth.append(q.name)
			truth_kinds.append(kind_of(q))
			truth_ticks.append(int(q.tick) - base)
			truth_spots.append(int(q.spot))
			truth_left.append(float(q.left))
		elif truth.is_empty():
			_count_from = int(q.tick) - base
	if not truth.is_empty() and _count_from >= 0:
		_count_from = maxi(_count_from + 6, int(truth_ticks[0]) - 60)


func _forget_way() -> void:
	path = PackedVector3Array()
	vels = PackedVector3Array()
	speeds = PackedFloat32Array()
	yaws = PackedFloat32Array()
	states = PackedByteArray()
	bals = PackedFloat32Array()
	bal_vs = PackedFloat32Array()
	quiets = PackedByteArray()
	locks = []


## The way as it is now, to be put back with put_way.
func get_way() -> Array:
	return [path, vels, speeds, yaws, states, bals, bal_vs, locks]


func put_way(a: Array) -> void:
	path = a[0]
	vels = a[1]
	speeds = a[2]
	yaws = a[3]
	states = a[4]
	bals = a[5]
	bal_vs = a[6]
	locks = a[7]


static func _balances(sim: SkaterSim) -> int:
	if sim.state == SkaterSim.S.GRIND:
		return 1
	return 0 if sim.manual == 0 else (2 if sim.manual == 1 else 3)


## Rolling, nothing else going on, and nothing pressed but PUSH.
static func quiet(sim: SkaterSim, bits: int) -> bool:
	return sim.state == SkaterSim.S.RIDE and sim.grounded and sim.manual == 0 and sim.slide_dir == 0 and sim.stumble_t <= 0.0 and not sim.loading and sim.pop_wait < 0.0 and sim.flip_id == "" and sim.since_land > 0.15 and bits & 0x3f == 0 and sim.snap_off.length() < 0.02 and sim.up.y > 0.6


## Where the skating of a line that was opened at `open` begins: the last quiet moment half a second or more before that (a
## jump into its first trick is after it), and a little earlier while it was quiet already, so that a press can be early.
func begin_of(open: int) -> int:
	var k := mini(open - 60, quiets.size() - 1)
	while k > 0 and quiets[k] == 0:
		k -= 1
	if k <= 0:
		return 0
	var z := k
	while k > 0 and z - k < 48 and quiets[k - 1] == 1:
		k -= 1
	return k


## The way somebody came, in little, for a file: every fourth tick of `from`..`to`, and the locks.
const THIN := 4
const SAMPLE := 19                              # bytes

func pack_way(from: int, to: int) -> Dictionary:
	var b := StreamPeerBuffer.new()
	var k := from
	while k < to + THIN - 1:
		var i := mini(k, mini(to, path.size()) - 1)
		for x in 3:
			b.put_16(clampi(int(round(path[i][x] * 200.0)), -32768, 32767))          # half a centimetre
		for x in 3:
			b.put_16(clampi(int(round(vels[i][x] * 500.0)), -32768, 32767))
		b.put_16(int(round(yaws[i] * 10000.0)))
		b.put_16(clampi(int(round(bals[i] * 10000.0)), -32768, 32767))
		b.put_16(clampi(int(round(bal_vs[i] * 2000.0)), -32768, 32767))
		b.put_8(states[i])
		k += THIN
	var lo: Array = []
	for l: Array in locks:
		if int(l[0]) >= from and int(l[0]) < to:
			lo.append([int(l[0]) - from, l[1], l[2], l[3] if l.size() > 3 else -1])
	return {"n": mini(to, path.size()) - from, "way": Marshalls.raw_to_base64(b.data_array.compress(FileAccess.COMPRESSION_GZIP)), "locks": lo}


func use_way(d: Dictionary) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = Marshalls.base64_to_raw(d.way).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var m := b.data_array.size() / SAMPLE
	var P: Array = []
	for i in m:
		b.seek(i * SAMPLE)
		var q: Array = []
		q.append(Vector3(b.get_16(), b.get_16(), b.get_16()) / 200.0)
		q.append(Vector3(b.get_16(), b.get_16(), b.get_16()) / 500.0)
		q.append(b.get_16() / 10000.0)
		q.append(b.get_16() / 10000.0)
		q.append(b.get_16() / 2000.0)
		q.append(b.get_8())
		P.append(q)
	_forget_way()
	for k in int(d.n):
		var i := mini(k / THIN, m - 1)
		var j := mini(i + 1, m - 1)
		var f := float(k % THIN) / THIN
		var a: Array = P[i]
		var z: Array = P[j]
		path.append((a[0] as Vector3).lerp(z[0], f))
		vels.append((a[1] as Vector3).lerp(z[1], f))
		speeds.append(vels[k].length())
		yaws.append(lerp_angle(a[2], z[2], f))
		bals.append(lerpf(a[3], z[3], f))
		bal_vs.append(lerpf(a[4], z[4], f))
		states.append(int(a[5] if f < 0.5 else z[5]))
	for l: Array in d.locks:
		locks.append([int(l[0]), float(l[1]), float(l[2]), int(l[3]) if l.size() > 3 else -1])


func forget_tricks() -> void:
	truth = []
	truth_kinds = []
	truth_ticks = []
	truth_spots = []
	truth_left = []
	_count_from = -1


static func kind_of(q: Dictionary) -> String:
	var k: String = q.kind
	var n: String = q.name
	if k == "grind":
		if n.contains("Stall") or n.contains("Rock to Fakie"):
			return "lip stall"
		if n.contains(" to "):
			return "flip or spin into a grind"
		return "slide" if n.contains("slide") else "grind"
	if k == "air":
		if n.contains("180") or n.contains("360") or n.contains("540") or n.contains("720"):
			return "spin"
		for f in SkaterSim.FLIPS.values():
			if n.contains(f.name):
				return "flip"
		for g in SkaterSim.GRABS.values():
			if n.contains(g.name):
				return "grab"
		return "air"
	return k


# ---- moving the presses ---------------------------------------------------------------------------

## Every press and every release of every button moved on its own by -0.1 .. +0.1 s, never past its neighbour.
## What the stick says at the moment of a flick, a grab or a pop off an edge belongs to the button and goes with it.
static func move_presses(t: PackedByteArray, rng: RandomNumberGenerator, most := MOST, from := 0) -> PackedByteArray:
	var n := t.size() / 3
	var out := t.duplicate()
	for k in n:
		out[k * 3 + 2] = 0
	var gestures: Array = []                        # [from, to]
	for b in 7:
		var mask := 1 << b
		var edge: Array = []
		var was := false
		for k in n:
			var on := t[k * 3 + 2] & mask != 0
			if on != was:
				edge.append(k)
				was = on
		if was:
			edge.append(n)
		var last := -1
		var i := 0
		while i + 1 < edge.size():
			# (what is before `from` stays where it is, and nothing is moved to before it)
			var a := int(edge[i])
			var z := int(edge[i + 1])
			if a >= from:
				a = clampi(a + rng.randi_range(-most, most), maxi(last + 1, from), n - 1)
			if z >= from:
				z = clampi(z + rng.randi_range(-most, most), maxi(a + mini(2, int(edge[i + 1]) - int(edge[i])), from), n)
			for k in range(a, mini(z, n)):
				out[k * 3 + 2] |= mask
			if a < from and z < from:
				last = z
				i += 2
				continue
			if mask == 2 or mask == 4:
				gestures.append([int(edge[i]), a])
			elif mask == 1 and int(edge[i + 1]) < n:
				gestures.append([int(edge[i + 1]), z])
			last = z
			i += 2
	_move_stick(t, out, gestures)
	return out


## The stick's part of a gesture lasts from one tick before the button to five after it.
static func _move_stick(t: PackedByteArray, out: PackedByteArray, gestures: Array) -> void:
	var n := t.size() / 3
	for g: Array in gestures:
		var before := maxi(int(g[0]) - 2, 0)
		for q in range(-1, 6):
			var k := int(g[0]) + q
			if k >= 0 and k < n:
				out[k * 3] = t[before * 3]
				out[k * 3 + 1] = t[before * 3 + 1]
	for g: Array in gestures:
		for q in range(-1, 6):
			var k := int(g[0]) + q
			var j := int(g[1]) + q
			if k >= 0 and k < n and j >= 0 and j < n:
				out[j * 3] = t[k * 3]
				out[j * 3 + 1] = t[k * 3 + 1]


static func shift_all(t: PackedByteArray, by: int, from := 0) -> PackedByteArray:
	var n := t.size() / 3
	var out := t.duplicate()
	var gestures: Array = []
	for k in range(from, n):
		var j := k - by
		out[k * 3 + 2] = t[maxi(j, from) * 3 + 2] if j < n else 0
		var was: int = t[(k - 1) * 3 + 2] if k > 0 else 0
		var now: int = t[k * 3 + 2]
		if now & ~was & 6 and k + by >= from:
			gestures.append([k, k + by])
		if was & ~now & 1 and k + by >= from:
			gestures.append([k, k + by])
	_move_stick(t, out, gestures)
	return out


## Every press and release on a tape, in order: {k, bit, down}
static func presses(t: PackedByteArray) -> Array:
	var out: Array = []
	var was := 0
	for k in t.size() / 3:
		var now: int = t[k * 3 + 2]
		for b in 7:
			if (now ^ was) & (1 << b):
				out.append({"k": k, "bit": b, "down": now & (1 << b) != 0})
		was = now
	return out


## One press or release moved (never past its neighbours), the stick's part of it with it.
static func move_one(t: PackedByteArray, q: Dictionary, by: int) -> PackedByteArray:
	var n := t.size() / 3
	var mask := 1 << int(q.bit)
	var k := int(q.k)
	var lo := k
	while lo > 0 and (t[(lo - 1) * 3 + 2] & mask != 0) != bool(q.down):
		lo -= 1
	var hi := k
	while hi < n and (t[hi * 3 + 2] & mask != 0) == bool(q.down):
		hi += 1
	var to := clampi(k + by, mini(k, lo + (1 if q.down else 2)), maxi(k, hi - (2 if q.down else 1)))
	var out := t.duplicate()
	for i in range(mini(k, to), maxi(k, to)):
		var on: bool = (to < k) == bool(q.down)
		out[i * 3 + 2] = (t[i * 3 + 2] | mask) if on else (t[i * 3 + 2] & ~mask)
	if q.down and (mask == 2 or mask == 4) or not q.down and mask == 1:
		_move_stick(t, out, [[k, to]])
	return out


# ---- playing --------------------------------------------------------------------------------------

func _play(at: Dictionary, t: PackedByteArray, mode: int) -> Dictionary:
	rig.help_script = help_script
	var from := 0
	if begin_at > 0 and not _begin.is_empty():
		rig.restore(_begin)
		from = begin_at
	else:
		rig.begin(at, 120.0)
	var r := _go(t, mode, from, 0, truth.size(), t.size() / 3 + TAIL)
	gave += rig.helped
	rig.help_script = null
	rig.help = null
	return r


## From where the rig is, with the tape at tick `from` and `ok` of the tricks landed: {got, line, why (the first trick that
## was not the same), broke (the line), fell, n (ticks played when the tape was over), first (what went wrong first that the
## line did not stand, see shake)}.
## Ends when `all` tricks are landed and the tape is over (or a fifth of a second after, if it stops short of the tape's
## end), when somebody falls, or when the tape has come to `last`.
func _go(t: PackedByteArray, mode: int, from: int, ok: int, all: int, last: int, short := false) -> Dictionary:
	var n := t.size() / 3
	var sim := rig.sim
	var seen := rig.landed.size()
	var c := float(from)
	var near := from
	var why := ""
	var broke := ""
	var after := 0
	var n_at := -1                                  # how many ticks had been played when the tape was over
	var wrong := false
	var first: Array = []                           # what went wrong first that the line did not stand: [trick, state, what, tick]
	var due := 0                                    # the trick that is to come
	while due < truth.size() and from > int(truth_ticks[due]):
		due += 1
	var then := ""                                  # the state he was in when it should have been landed
	var came := ""                                  # what came first after the last jump
	var came_then := ""                             # ... by then
	var miss := ""                                  # what the game says of a lock that did not come, after the last jump
	var miss_then := ""
	while true:
		var k := int(c)
		if k >= last:
			break
		while due < truth.size() and k >= int(truth_ticks[due]):
			if then == "":
				then = SkaterSim.S.keys()[sim.state]
				came_then = came
				miss_then = miss
			# (a third of a second late is late, not never)
			if k < int(truth_ticks[due]) + 40:
				break
			if first.is_empty() and int(truth_spots[due]) in want and not (rig.seq() if rig.score.open else rig.ended.get("seq", [])).has(int(truth_spots[due])):
				first = [due, then, "no %s: %s" % [truth_kinds[due], _came(truth_kinds[due], came_then, came, miss_then if came_then != "" else miss)], rig.tape.size() / 3]
			due += 1
			then = ""
			came_then = ""
		if k < n:
			rig.inp.x = (t[k * 3] - 128) / 100.0
			rig.inp.y = (t[k * 3 + 1] - 128) / 100.0
			rig.inp.set_bits(t[k * 3 + 2])
		else:
			if n_at < 0:
				n_at = rig.tape.size() / 3
			rig.inp.clear()
		if mode != PLAIN and k < n:
			near = _nearest(sim.pos, sim.vel, near if mode == STEERED else k, k)
			_correct(near, k)
		var fast := sim.vel.length() > 1.5
		var st0: int = sim.state
		var was_open: bool = rig.score.open
		rig.step()
		for e: Dictionary in rig.events:
			if tell.is_valid():
				tell.call(rig.tape.size() / 3 - 1, e)
			if e.e == "missed":
				miss = e.why
			elif e.e == "lock" and (rig.w.edges.polys[int(e.poly)] as EdgeSet.Poly).bar():
				bars[0] += 1
				if float(e.dy) > 0.10:
					bars[1] += 1
					bars[2] = maxf(bars[2], float(e.dy))
			if e.e == "pop":
				came = ""
				miss = ""
			elif came == "" and e.e in ["land", "lock", "wall", "clip", "hop", "bump"]:
				came = e.e
			var x := ("fell: " + String(e.why)) if e.e == "bail" else (("stumbled: " + String(e.why)) if e.e == "stumble" else "")
			if x != "" and first.is_empty():
				first = [mini(due, maxi(truth.size() - 1, 0)), SkaterSim.S.keys()[st0], x, rig.tape.size() / 3]
			if x != "" and broke == "":
				broke = x
			if x != "" and why == "" and ok < all:
				why = x
		if rig.landed.size() > seen:
			for q: Dictionary in rig.landed.slice(seen):
				if k <= _count_from:
					continue
				if wrong or ok >= all:
					continue
				if q.name == truth[ok]:
					ok += 1
				else:
					wrong = true
					if why == "":
						var got_k := kind_of(q)
						why = ("another %s instead of that one" % got_k) if got_k == truth_kinds[ok] else ("%s instead of %s" % [got_k, truth_kinds[ok]])
			seen = rig.landed.size()
		if rig.bails > 0:
			break
		if was_open and not rig.score.open and first.is_empty() and not want.is_empty() and rig.ended.get("seq", []).has(want[0]) and not _all_in():
			first = [mini(due, maxi(truth.size() - 1, 0)), SkaterSim.S.keys()[st0], "the line closed", rig.tape.size() / 3]
		if quick and not short and (rig.stumbles > 0 or _over()):
			break
		if short and (ok >= all or wrong):
			after += 1
			if wrong or after > 24 or rig.stumbles > 0:
				break
		if k >= n and ok >= all and not short and _all_in():
			break
		# (where he is says how far the tape has to be, unless he stands, or where he is says nothing)
		var step := 1.0
		if mode == SIGHT and k < n and fast and speeds[k] > 1.5 and path[mini(near, path.size() - 1)].distance_squared_to(sim.pos) < 9.0:
			step += clampf((near - c) * 0.07, -0.5, 0.5)
		c += step
	if n_at < 0:
		n_at = rig.tape.size() / 3
	var s: Array = rig.seq() if rig.score.open else rig.ended.get("seq", [])
	var whole := rig.bails == 0 and rig.stumbles == 0
	for x: int in want:
		if not s.has(x):
			whole = false
			if first.is_empty():
				for j in truth.size():
					if int(truth_spots[j]) == x:
						first = [j, then if then != "" else SkaterSim.S.keys()[sim.state], "no %s: %s" % [truth_kinds[j], _came(truth_kinds[j], came_then, came, miss_then if came_then != "" else miss)], rig.tape.size() / 3]
						break
	if not whole and first.is_empty():
		first = [maxi(truth.size() - 1, 0), SkaterSim.S.keys()[sim.state], "the line closed", rig.tape.size() / 3]
	if broke == "" and not whole:
		broke = "the line closed" if not rig.ended.is_empty() else "an obstacle was missed"
	if ok >= all:
		why = ""
	elif why == "":
		why = "the line closed" if not rig.ended.is_empty() and not rig.score.open else "nothing more landed"
	return {"got": ok, "line": whole, "why": why, "broke": "" if whole else broke, "fell": rig.bails > 0 or rig.stumbles > 0, "n": n_at, "first": first}


static func _came(kind: String, a: String, b: String, miss := "") -> String:
	var x := a if a != "" else b
	if x == "land":
		if kind in ["air", "flip", "spin", "grab"]:
			return "he jumped and landed, and it did not count as that one"
		return "he landed beside it or on it and did not %s" % (("lock" + (" (%s)" % miss if miss != "" else "")) if kind in GRINDS else "get to it")
	return {"lock": "he locked on something else, or too short", "wall": "a wall", "clip": "he caught the edge", "hop": "a hop", "bump": "he bumped into something", "": "he had not jumped, or not come down"}[x]


func _all_in() -> bool:
	var s: Array = rig.seq() if rig.score.open else rig.ended.get("seq", [])
	for x: int in want:
		if not s.has(x):
			return false
	return true


## The line has been closed, and not everything was in it.
func _over() -> bool:
	return not want.is_empty() and not rig.score.open and not rig.ended.is_empty() and rig.ended.seq.has(want[0]) and not _all_in()


## Index of the recorded place nearest to where the board is now and to the way it goes, not far from where it was looked
## for last. (Up a bank and down it again he comes through the same places: where he is alone does not say which.)
func _nearest(p: Vector3, v: Vector3, from: int, k: int) -> int:
	var best := from
	var bd := 9e9
	var back := 6 if from != k else 36
	for i in range(maxi(0, from - back), mini(path.size(), from + (24 if from != k else 36))):
		# (of places as near as each other the one the tape is at)
		var d := path[i].distance_squared_to(p) + 0.04 * vels[i].distance_squared_to(v) + 1e-5 * absi(i - k)
		if d < bd:
			bd = d
			best = i
	return best


## A person sees where they are going and leans back towards it, and keeps a balance they can see going. What is on the tape
## was right for how it was then; this adds what the difference asks for. (No difference, nothing added.)
func _correct(i: int, k: int) -> void:
	var sim := rig.sim
	if i >= path.size():
		return
	if sim.state == SkaterSim.S.AIR and rig.inp.lock:
		# not where he was then: the direction that chooses the grind is held until it locks
		if path[i].distance_squared_to(sim.pos) > 0.00015 or i != k and path[i].distance_squared_to(sim.pos) > 0.00002:
			for l: Array in locks:
				if int(l[0]) >= k - 18:
					if int(l[0]) <= k + 40:
						rig.inp.x = l[1]
						rig.inp.y = l[2]
						# (beside him, where he comes down: the stick to it while there is time)
						if leans and int(l[3]) >= 0:
							var down := Skills.down_in(sim, path[mini(int(l[0]), path.size() - 1)].y)
							var secs := down if down >= 0.0 else maxf((int(l[0]) - k) / 120.0, 0.0)
							var to := Skills.lean_to(sim, int(l[3]), secs) if secs > Skills.NAMED_T else 0.0
							if to != 0.0:
								leant += 1
								rig.inp.x = to
					break
		return
	var b := _balances(sim)
	if b > 0:
		var as_then := int(states[i]) >> 4 == b
		var u := 2.8 * sim.bal + 1.1 * sim.bal_v
		if as_then:
			u -= 2.8 * bals[i] + 1.1 * bal_vs[i]
		if b == 1:
			if rig.inp.bits() & 3 == 0 and (as_then or sim.grind_t > 0.06):
				rig.inp.x = clampf((rig.inp.x if as_then else 0.0) - u, -1.0, 1.0)
		else:
			rig.inp.y = clampf((rig.inp.y if as_then else 0.0) + (u if b == 2 else -u), -1.0, 1.0)
		return
	if sim.state != SkaterSim.S.RIDE or i + 12 >= path.size():
		return
	if rig.inp.bits() & 2:
		return                                  # the stick is choosing a flip
	var h := Vector3(vels[i].x, 0, vels[i].z)
	if h.length() < 0.5 or sim.up.y < 0.85 or int(states[i]) & 15 != SkaterSim.S.RIDE:
		return
	var r := h.normalized().cross(Vector3.UP)
	var off := (sim.pos - path[i]).dot(r)
	var turn := -wrapf(atan2(sim.fwd.x, sim.fwd.z) - yaws[i], -PI, PI)
	var add := clampf(-off * 0.9 - turn * 1.6, -0.7, 0.7)
	if absf(add) > 0.004:
		rig.inp.x = clampf(rig.inp.x + add, -1.0, 1.0)
	# and does not let the speed run away from what it was
	if sim.vel.length() - speeds[i] < -0.5:
		rig.inp.push = true


## A piece of skating that begins where `back` takes the rig to: does it land every time, `n` times, each with its own
## presses moved by up to `most` ticks, by hands that see? It lands when nobody falls or stumbles, every obstacle of
## `spots` is in the line, and the line stays open if it was open at the end of the piece.
## `each` > 0: and with every press and release (but PUSH) so many ticks too early and too late, one at a time, which dice
## do not throw.
func sure(back: Callable, seg: PackedByteArray, spots: Array, rng: RandomNumberGenerator, n := 6, most := MOST, each := 0) -> bool:
	back.call()
	begin_at = 0
	skip_before = 0
	record_here(seg)
	var open: bool = rig.score.open
	line_of(spots)
	quick = true
	var ok := true
	var last := seg.size() / 3 + TAIL
	for k in n:
		back.call()
		var g := _go(move_presses(seg, rng, most), SIGHT, 0, 0, truth.size(), last)
		if not g.line or open and not rig.score.open:
			ok = false
			break
	if ok and each > 0:
		for q: Dictionary in presses(seg):
			if BITS[q.bit] == "PUSH":
				continue
			for by: int in [-each, each]:
				back.call()
				var g := _go(move_one(seg, q, by), SIGHT, 0, 0, truth.size(), last)
				if not g.line or open and not rig.score.open:
					ok = false
					break
			if not ok:
				break
	quick = false
	return ok


# ---- windows ----------------------------------------------------------------------------------------

## How far every press and release can be moved alone, everything else on time: {k, press, trick (index), kind, why,
## ok: {ticks moved: 2 the trick it leads to is landed, the same one; 1 another one, but nobody fell within the next fifth
## of a second and the obstacle counts; 0 neither}}. PUSH is left out. Where even the press on time does not land it (the
## hands that see are not the hands of the tape), `base` is false.
func windows(at: Dictionary, t: PackedByteArray, shifts := TRIED) -> Array:
	_keep_saves = true
	_record(at, t)
	_keep_saves = false
	var out: Array = []
	for q: Dictionary in presses(t):
		var w := _window(t, q, shifts)
		if not w.is_empty():
			out.append(w)
	return out


## All windows of a line by button and trick: {"POP up|grind": {n, same {ticks moved: n}, up {...}, why {"early: ...": n}}}
static func table(list: Array) -> Dictionary:
	var out := {}
	for q: Dictionary in list:
		if not q.base:
			continue
		var wk := "%s|%s" % [q.press, q.kind]
		if not out.has(wk):
			out[wk] = {"n": 0, "same": {}, "up": {}, "why": {}}
		var x: Dictionary = out[wk]
		x.n += 1
		for d: int in q.ok:
			x.same[d] = int(x.same.get(d, 0)) + int(q.ok[d] == 2)
			x.up[d] = int(x.up.get(d, 0)) + int(q.ok[d] >= 1)
			if int(q.ok[d]) == 0:
				var y := "%s: %s" % ["early" if d < 0 else "late", q.why.get(d, "")]
				x.why[y] = int(x.why.get(y, 0)) + 1
	return out


func _window(t: PackedByteArray, q: Dictionary, shifts: Array) -> Dictionary:
	var j := 0
	while j < truth.size() and int(truth_ticks[j]) <= int(q.k):
		j += 1
	if j >= truth.size() or int(q.bit) == 6 or int(q.k) < begin_at:
		return {}
	var r := {"k": q.k, "press": BITS[q.bit] + (" down" if q.down else " up"), "trick": j, "kind": truth_kinds[j], "ok": {}, "why": {}, "base": true}
	for s: int in [0] + shifts:
		var t2 := move_one(t, q, s) if s != 0 else t
		var from := mini(int(q.k), int(q.k) + s) - 4
		var sv: Array = _saves[0]
		for x: Array in _saves:
			if int(x[0]) <= maxi(from, begin_at):
				sv = x
		rig.restore(sv[1])
		var ok := 0
		for x: int in truth_ticks:
			ok += int(x <= int(sv[0]))
		var g := _go(t2, SIGHT, int(sv[0]), ok, j + 1, int(truth_ticks[j]) + TAIL, true)
		var v := 0
		if not g.fell:
			if g.got > j:
				v = 2
			elif g.why.contains("instead of") and (int(truth_spots[j]) == 0 or rig.seq().has(int(truth_spots[j]))):
				v = 1
		if s == 0:
			r.base = v == 2
			if not r.base:
				return r
			continue
		r.ok[s] = v
		if v < 2:
			r.why[s] = g.why if g.why != "" else g.broke
			if v == 0 and absi(s) >= 6:
				_example("%s|%s|%s|%s" % [r.press, "early" if s < 0 else "late", r.kind, r.why[s]], {"why": "%s %.3f s %s before %s: %s" % [r.press, absi(s) / 120.0, "early" if s < 0 else "late", truth[j], r.why[s]], "moved": [q.k, s], "trick": truth[j], "spot": truth_spots[j]})
	return r


## By how much it has to be moved so that as much as can be is landed, whichever way the hands are off.
static func middle(ok: Dictionary) -> int:
	var best := 0
	var most := -1.0
	for d: int in [0, -3, 3, -6, 6, -9, 9, -12, 12]:
		if d != 0 and int(ok.get(d, 0)) < 2:
			continue
		var v := 0.0
		for o: int in [-12, -9, -6, -3, 0, 3, 6, 9, 12]:
			var x := clampi(d + o, -MOST, MOST)          # (further than was tried: as at the end of it)
			var q: int = 2 if x == 0 else int(ok.get(x, 0))
			v += 1.0 if q == 2 else (0.75 if q == 1 else 0.0)
		if v > most + 0.01:
			most = v
			best = d
	return best


## The same line, every press moved to the middle of its window (as far as the line stays what it was), `rounds` times over.
## The presses of one trick are moved together; where that is not the line any more, one after the other.
## The new tape is what the hands really did, so it can be played like any other.
func practise(at: Dictionary, t0: PackedByteArray, rounds := 2, shifts := TRIED) -> PackedByteArray:
	_keep_saves = true
	_record(at, t0)
	var names := truth.duplicate()
	var t := t0
	for round_ in rounds:
		var moved := 0
		for j in names.size():
			var moves: Array = []
			for q: Dictionary in presses(t):
				if int(q.k) >= int(truth_ticks[j]) or j > 0 and int(q.k) < int(truth_ticks[j - 1]):
					continue
				var w := _window(t, q, shifts)
				if w.is_empty() or not w.base:
					continue
				var by := middle(w.ok)
				if by != 0:
					moves.append([q, by])
			if moves.is_empty():
				continue
			var t2 := t
			for m: Array in moves:
				t2 = move_one(t2, m[0], m[1])
			var t3 := _skated(at, t2, names)
			if t3.is_empty() and moves.size() > 1:
				# (what was put on record is of the tape as it is: back to that first)
				_record(at, t)
				for m: Array in moves:
					# the same press on the tape as it is by now
					var q := _same_press(t, m[0])
					if q.is_empty():
						continue
					var t4 := _skated(at, move_one(t, q, m[1]), names)
					if t4.is_empty():
						_record(at, t)
					else:
						t = t4
						moved += 1
			elif t3.is_empty():
				_record(at, t)
			else:
				t = t3
				moved += moves.size()
		if moved == 0:
			break
	_keep_saves = false
	_saves = []
	return t


## The tape of somebody who skates `t` by what he sees, put on record; nothing if it is not the same line.
func _skated(at: Dictionary, t: PackedByteArray, names: Array) -> PackedByteArray:
	var r := _play(at, t, SIGHT)
	if r.got < names.size() or not r.line:
		return PackedByteArray()
	var t3: PackedByteArray = rig.tape.slice(0, int(r.n) * 3)
	_record(at, t3)
	var whole: bool = truth == names and rig.bails == 0 and rig.stumbles == 0
	for x: int in want:
		if not (rig.seq() if rig.score.open else rig.ended.get("seq", [])).has(x):
			whole = false
	return t3 if whole else PackedByteArray()


## The press on this tape that is nearest to where that one was.
func _same_press(t: PackedByteArray, q: Dictionary) -> Dictionary:
	var best := {}
	for x: Dictionary in presses(t):
		if int(x.bit) == int(q.bit) and bool(x.down) == bool(q.down) and (best.is_empty() or absi(int(x.k) - int(q.k)) < absi(int(best.k) - int(q.k))):
			best = x
	return best
