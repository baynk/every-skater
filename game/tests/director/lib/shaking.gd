extends RefCounted
## Is a run a knife edge? Every line of it is skated again, from the state it began in, with presses and releases each moved by up
## to 33 ms at random (4 ticks), two ways:
##   sight   the same plan, made by hands that are off and eyes that see where he is (what a person does)
##   clock   the tape with its presses moved and nothing else changed (prove/lib/jitter.gd, PLAIN), and the same with the
##           steering and the balance of somebody who sees (STEERED)
## A line lands when nobody fell or stumbled and (sight) every step of the plan came off, (clock) its obstacles are all in one line.

const Jitter := preload("res://tests/prove/lib/jitter.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const Moves := preload("res://tests/director/lib/moves.gd")
const Plan := preload("res://tests/director/lib/plan.gd")

var w
var pl
var n := 20
var most := 4
var clock := true


func setup(world, places) -> void:
	w = world
	pl = places


## d: {at, seconds, bytes, plan (as it is kept in the file)}.
## {same (the plan is the tape again), total, lines: [{t0, t1, value, mult, tricks, n, sight, sight_part, wrong, clock, steered}]}
func shake(d: Dictionary) -> Dictionary:
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.hand.beat = int(d.get("beat", 1))
	r.begin(d.at, float(d.seconds))
	# the plan once more, with the state before every step
	var states: Array = []
	var times: Array = []
	var steps: Array = []
	for s: Dictionary in d.plan:
		var q := Plan.resolve(s, pl)
		if q.is_empty():
			return {"same": false, "lines": [], "why": "no such place: %s" % [s.get("what")]}
		states.append(r.save())
		times.append(r.sim.time)
		steps.append(q)
		Plan.make(mv, pl, q)
	var out := {"same": r.tape == d.bytes, "lines": [], "n": n, "most": most, "total": r.score.total}
	var end_time: float = r.sim.time
	if r.score.open:
		r.score.bank()
		r.step()
	var log: Array = r.line_log.duplicate()
	# every step by itself, from where it began
	out.each = []
	for i in steps.size():
		if steps[i].k in ["roll", "wait"]:
			continue
		var landed := 0
		var why := {}
		for k in n:
			r.restore(states[i])
			r.hand.jit = most
			r.hand.seed_(31000 + i * 101 + k)
			var falls: int = r.bails + r.stumbles
			var q := Plan.make(mv, pl, steps[i])
			if r.bails + r.stumbles == falls and Plan.came_off(steps[i], q):
				landed += 1
			else:
				var key: String = q.get("why", "fell")
				why[key] = int(why.get(key, 0)) + 1
		r.hand.jit = 0
		out.each.append([snappedf(times[i], 0.1), _name(steps[i]), landed, why])
	for li in log.size():
		var l: Array = log[li]
		var t0: float = l[0] / 120.0
		var t1: float = l[1] / 120.0
		# the steps that make it: from the one in which it was opened to the one in which its last trick was landed
		var first := -1
		var last := -1
		for i in steps.size():
			var a: float = times[i]
			var b: float = times[i + 1] if i + 1 < times.size() else end_time
			if b > t0 + 0.02 and first < 0:
				first = i
			if a < t1 - 0.02:
				last = i
		var res := {"t0": snappedf(t0, 0.01), "t1": snappedf(t1, 0.01), "value": int(l[2]), "mult": int(l[3]), "tricks": int(l[4]), "n": n, "sight": 0, "sight_part": 0.0, "wrong": {}, "steps": last + 1 - first}
		if first >= 0:
			var part := 0.0
			for k in n:
				r.restore(states[first])
				r.hand.jit = most
				r.hand.seed_(9000 + li * 101 + k)
				var falls: int = r.bails + r.stumbles
				var ok := true
				var got := 0
				for i in range(first, last + 1):
					var q := Plan.make(mv, pl, steps[i])
					if r.bails + r.stumbles > falls:
						ok = false
						_wrong(res.wrong, steps[i], q.get("why", "fell"))
						break
					if steps[i].k in ["go", "via"] and not Plan.came_off(steps[i], q):
						ok = false
						_wrong(res.wrong, steps[i], q.get("why", ""))
						break
					got += 1
					if r.score.over:
						break
				part += got / float(last + 1 - first)
				res.sight += int(ok)
			r.hand.jit = 0
			res.sight_part = snappedf(part / n, 0.001)
		if clock:
			res.merge(_clock(d, l, li))
		out.lines.append(res)
	return out


static func _name(step: Dictionary) -> String:
	match String(step.k):
		"go":
			return "%s %s" % [step.what.how, step.what.on] if step.has("what") else "entry %d" % int(step.e)
		"flat":
			return "flat " + String(step.p.do)
	return String(step.k)


static func _wrong(into: Dictionary, step: Dictionary, why: String) -> void:
	var key := "%s: %s" % [_name(step), why]
	into[key] = int(into.get(key, 0)) + 1


func _clock(d: Dictionary, l: Array, li: int) -> Dictionary:
	var end := mini(int(l[1]) + 30, d.bytes.size() / 3)
	var t: PackedByteArray = d.bytes.slice(0, end * 3)
	var j := Jitter.new()
	j.setup(w)
	j.skip_before = int(l[0]) - 1
	j._record(d.at, t)
	j.begin_at = j.begin_of(int(l[0]))
	j._record(d.at, t)
	if j.truth.is_empty():
		return {"clock": -1, "steered": -1}
	var seq: Array = []
	for s in j.truth_spots:
		if int(s) != 0 and not seq.has(int(s)):
			seq.append(int(s))
	j.line_of(seq)
	var q: Dictionary = j.shake({}, d.at, t, n, 777 + li, most, [Jitter.PLAIN, Jitter.STEERED], [])
	return {"clock": int(q.line_plain[0]), "steered": int(q.line_steered[0]), "clock_tricks": q.tricks_plain, "steered_tricks": q.tricks_steered}
