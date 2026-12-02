extends RefCounted
## Why a line does not land with hands that are off: of all the presses and releases that were moved in a play that did not land, the fewest that
## are enough to make it fail at the same trick (everything else as it is on the tape), and how far each of them may be off before it does.
##   y.setup(jitter with the line put on record, start, tape)
##   by = Why.draw(tape, rng, most, begin)          what jitter.move_presses() throws with the same dice, as numbers
##   y.cause(by, hands)       {} if it lands; else {trick (index), name, kind, state, what, tick, guilty: [{i, press, k (tick of the tape), by (ticks), room (the
##                            most it can be off that way and the line lands: ticks), was, next: what had happened on the tape before it and what came after it
##                            (not what the press itself did), and how many ticks before and after, then: where he was on the tape when it was pressed}], alone: is each of them enough by itself}

const Jitter := preload("res://tests/prove/lib/jitter.gd")
const MARKS := ["pop", "air", "roll_off", "hop", "land", "lock", "grind_end", "manual", "manual_end", "wall", "wall_end", "stumble"]

var j: Jitter
var tape := PackedByteArray()
var edges: Array = []                   # every press and release, in the order the dice go through them: {bit, k, down}
var plays := 0
var marks: Array = []                   # what happened on the tape: [tick, what]


static func edges_of(t: PackedByteArray) -> Array:
	var out: Array = []
	var n := t.size() / 3
	for b in 7:
		var mask := 1 << b
		var was := false
		for k in n:
			var on := t[k * 3 + 2] & mask != 0
			if on != was:
				out.append({"bit": b, "k": k, "down": on})
				was = on
		if was:
			out.append({"bit": b, "k": n, "down": false})
	return out


## (one throw for every press and release that is not before `from`, in the order of edges_of)
static func draw(t: PackedByteArray, rng: RandomNumberGenerator, most := Jitter.MOST, from := 0) -> PackedInt32Array:
	var by := PackedInt32Array()
	for q: Dictionary in edges_of(t):
		by.append(rng.randi_range(-most, most) if int(q.k) >= from else 0)
	return by


## The tape with every press and release moved by as much as it says (as Jitter.move_presses does it).
static func moved(t: PackedByteArray, by: PackedInt32Array, from := 0) -> PackedByteArray:
	var n := t.size() / 3
	var es := edges_of(t)
	var out := t.duplicate()
	for k in n:
		out[k * 3 + 2] = 0
	var gestures: Array = []
	var i := 0
	var last := -1
	while i + 1 < es.size():
		var p: Dictionary = es[i]
		var r: Dictionary = es[i + 1]
		if i == 0 or int(es[i - 1].bit) != int(p.bit):
			last = -1
		var mask := 1 << int(p.bit)
		var a := int(p.k)
		var z := int(r.k)
		if a >= from:
			a = clampi(a + by[i], maxi(last + 1, from), n - 1)
		if z >= from:
			z = clampi(z + by[i + 1], maxi(a + mini(2, int(r.k) - int(p.k)), from), n)
		for k in range(a, mini(z, n)):
			out[k * 3 + 2] |= mask
		if not (a < from and z < from):
			if mask == 2 or mask == 4:
				gestures.append([int(p.k), a])
			elif mask == 1 and int(r.k) < n:
				gestures.append([int(r.k), z])
		last = z
		i += 2
	Jitter._move_stick(t, out, gestures)
	return out


func setup(jit: Jitter, at: Dictionary, t: PackedByteArray) -> void:
	j = jit
	tape = t
	edges = edges_of(t)
	marks = []
	j._keep_saves = true
	j._record(at, t)
	j._keep_saves = false
	if j.begin_at == 0 and j._saves.is_empty():
		j._saves = [[0, j.rig.save()]]
	# what happened, and when
	j.rig.begin(at, 120.0)
	for k in t.size() / 3:
		j.rig.inp.x = (t[k * 3] - 128) / 100.0
		j.rig.inp.y = (t[k * 3 + 1] - 128) / 100.0
		j.rig.inp.set_bits(t[k * 3 + 2])
		j.rig.step()
		for e: Dictionary in j.rig.events:
			if e.e in MARKS:
				marks.append([k, String(e.e)])


## One play with presses moved by so much: from shortly before the first of them on (what is before it is as it is on the tape).
func play(by: PackedInt32Array, mode: int) -> Dictionary:
	plays += 1
	var n := tape.size() / 3
	var first := n
	for i in edges.size():
		if by[i] != 0:
			first = mini(first, mini(int(edges[i].k), int(edges[i].k) + by[i]))
	var sv: Array = j._saves[0]
	for x: Array in j._saves:
		if int(x[0]) <= maxi(first - 8, j.begin_at):
			sv = x
	j.rig.restore(sv[1])
	var ok := 0
	for x: int in j.truth_ticks:
		ok += int(x <= int(sv[0]))
	var quick := j.quick
	j.quick = true
	var g := j._go(moved(tape, by, j.begin_at), mode, int(sv[0]), ok, j.truth.size(), n + Jitter.TAIL)
	j.quick = quick
	return g


func cause(by: PackedInt32Array, mode: int) -> Dictionary:
	var g := play(by, mode)
	if g.line:
		return {}
	var i0 := int(g.first[0])
	var fails := func(d: PackedInt32Array) -> bool:
		var q := play(d, mode)
		return not q.line and int(q.first[0]) == i0
	var d := by.duplicate()
	# what is long before it and what is after it, in big pieces
	for back in range(1, 6):
		var e := d.duplicate()
		var cut: int = j.truth_ticks[i0 - back] if i0 - back >= 0 else j.begin_at
		for i in edges.size():
			if int(edges[i].k) < cut or int(edges[i].k) > int(j.truth_ticks[i0]) + 60:
				e[i] = 0
		if fails.call(e):
			d = e
			break
		if i0 - back < 0:
			break
	# the rest one after the other, the earliest first
	var order: Array = range(edges.size()).filter(func(i): return d[i] != 0)
	order.sort_custom(func(a, b): return int(edges[a].k) < int(edges[b].k))
	for i: int in order:
		var e := d.duplicate()
		e[i] = 0
		if fails.call(e):
			d = e
	var guilty: Array = []
	var alone: Array = []
	for i: int in order:
		if d[i] == 0:
			continue
		# how far that one may be off, with the others as they are
		var lo := 0
		var hi := absi(d[i])
		var s := signi(d[i])
		while hi - lo > 1:
			var m := (lo + hi) / 2
			var e := d.duplicate()
			e[i] = s * m
			if play(e, mode).line:
				lo = m
			else:
				hi = m
		var k := int(edges[i].k)
		guilty.append({"i": i, "press": Jitter.BITS[edges[i].bit] + (" down" if edges[i].down else " up"), "k": k, "by": d[i], "room": s * lo, "was": around(k)[0], "next": around(k)[1], "then": SkaterSim.S.keys()[int(j.states[mini(k, j.states.size() - 1)]) & 15]})
	if guilty.size() > 1:
		for q: Dictionary in guilty:
			var e := PackedInt32Array()
			e.resize(d.size())
			e[q.i] = d[q.i]
			alone.append(not play(e, mode).line)
	# as it is with these only
	var last := play(d, mode)
	if not last.line:
		g = last
	return {"trick": i0, "name": j.truth[i0], "kind": j.truth_kinds[i0], "state": g.first[1], "what": g.first[2], "tick": g.first[3], "guilty": guilty, "alone": alone,
		"pos": [snappedf(j.rig.sim.pos.x, 0.01), snappedf(j.rig.sim.pos.y, 0.01), snappedf(j.rig.sim.pos.z, 0.01)], "speed": snappedf(j.rig.sim.vel.length(), 0.1)}


## What had happened on the tape before a tick and what came after it: [[what, ticks], [what, ticks]] (what comes at once is the press's own).
func around(k: int) -> Array:
	var was: Array = ["", 0]
	var next: Array = ["", 0]
	for m: Array in marks:
		if int(m[0]) < k:
			was = [m[1], k - int(m[0])]
		elif int(m[0]) > k + 2:
			next = [m[1], int(m[0]) - k]
			break
	return [was, next]
