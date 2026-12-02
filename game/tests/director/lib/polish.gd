extends RefCounted
## Makes a run that has been found better: some seconds of it are looked for again (windows()), or one step of its plan is done in
## another way, on something else, left out, or something is put in before it (run()), and the rest of the plan is skated again by
## sight from there; what does not come off there any more is done in another way, left out, or something else is done. What is
## better (by the search's own value) and lands with hands that are off as well is kept. Seeded; the work is counted in ticks.

const DRig := preload("res://tests/director/lib/drig.gd")
const Moves := preload("res://tests/director/lib/moves.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Search := preload("res://tests/director/lib/search.gd")
const Plan := preload("res://tests/director/lib/plan.gd")

var s: Search                     # its rig, its moves, its dice
var at := {}                      # where the run begins
var steps: Array = []             # the plan, resolved
var states: Array = []            # what everything was before each step
var oks: Array = []               # did it come off
var marks: Array = []             # goals reached and bonus before each step: [goal, bonus]
var vals: Array = []              # the value before each step
const REPAIRS := 9                # steps of the rest that may be done otherwise
const BEHIND := 12.0              # so much less than the run as it was at the same time: no use going on
var value := -1e9
var end := {}                     # the state at the end
var tried := 0
var kept := 0
var say := false
var first := 0.0                  # s: nothing is changed before that time of the run
var by := {}                      # kind of change -> [tried, kept]
var whynot := {}                  # what came in between -> times
var log: Array = []               # what was kept: [from second, value]


func setup(search: Search, at_: Dictionary, plan: Array) -> void:
	s = search
	at = at_
	s.rig.begin(at, s.secs)
	var n := {"goal": 0, "bonus": 0.0}
	steps = []
	states = []
	oks = []
	marks = []
	vals = []
	for q: Dictionary in plan:
		if s.rig.score.over:
			break
		states.append(s.rig.save())
		marks.append([n.goal, n.bonus])
		vals.append(s._value(_n(n)))
		var was: int = s.rig.landed.size()
		var r := s.make(q)
		s._goals(n, was)
		n.bonus = float(n.bonus) - Search.STURDY * (1.0 - float(q.get("st", 1.0)))
		steps.append(q)
		oks.append(r.ok)
	if not s.rig.score.over and s.rig.sim.state == SkaterSim.S.RIDE:
		# (a plan that ends before the run does: there is a place to go on from)
		states.append(s.rig.save())
		marks.append([n.goal, n.bonus])
		vals.append(s._value(_n(n)))
		var on := {"k": "roll", "to": s.rig.sim.pos + s.heading() * 9.0, "v": 6.0, "secs": 0.35}
		s.make(on)
		steps.append(on)
		oks.append(true)
	_to_the_end()
	value = _value(n)
	end = s.rig.save()


func _to_the_end() -> void:
	s.rig.want.clear()
	var k := 0
	while not s.rig.score.over and k < 2400:
		s.rig.step()
		k += 1


func _value(n: Dictionary) -> float:
	if not s.rig.score.over or s.rig.bails > 0 or s.rig.stumbles > 0:
		return -1e9
	return s._value(_n(n))


static func _n(n: Dictionary) -> Dictionary:
	return {"goal": n.goal, "bonus": n.bonus, "sturdy": 1.0}


## The value the run as it is had at that time of it.
func _had(t: float) -> float:
	var v := -1e9
	for i in times.size():
		if times[i] > t:
			break
		v = vals[i]
	return v


## Tries things for so many ticks.
func run(ticks: int, seed_: int) -> void:
	s.rng.seed = seed_
	s.places._rng.seed = seed_ * 31 + 7
	var t0: int = s.mv.total_ticks
	var told := t0
	while s.mv.total_ticks - t0 < ticks and not steps.is_empty() and (stop_at <= 0 or Time.get_ticks_msec() < stop_at):
		_once()
		if say and s.mv.total_ticks - told > 300000:
			told = s.mv.total_ticks
			print("   polished %.1f M ticks: value %.1f, %d tried, %d kept %s; not: %s" % [(told - t0) / 1e6, value, tried, kept, by, whynot])


## Where something would be gained: rather where he waits, where the landing was poor, where it is flat.
func _where() -> int:
	var r := s.rng.randf()
	var i := _any()
	if r < 0.6:
		# the longest wait of four places looked at
		var best := -1.0
		for k in 4:
			var j := _any()
			if waits[j] > best:
				best = waits[j]
				i = j
	return i


## Any step that may be changed.
func _any() -> int:
	var lo := 0
	while lo < steps.size() - 1 and _time(lo) < first:
		lo += 1
	return s.rng.randi_range(lo, steps.size() - 1)


func _time(i: int) -> float:
	return float(times[i]) if i < times.size() else s.secs


var times: Array = []             # when each step began
var waits: Array = []             # ... and for how long nothing is done in it
var wheres: Array = []            # ... and where


func _look() -> void:
	times = []
	waits = []
	for q: Dictionary in states:
		times.append(float(q.tape.size()) / 360.0 if q.has("tape") else 0.0)
	wheres = []
	for q: Dictionary in states:
		s.rig.restore(q)
		wheres.append(s.rig.sim.pos)
	for i in steps.size():
		var a := _time(i)
		var b := _time(i + 1)
		var busy := 0.0
		for q: Dictionary in end.landed:
			busy += maxf(0.0, minf(b, float(q.t1)) - maxf(a, float(q.t0)))
		waits.append(maxf(0.0, b - a - busy))


func _once() -> void:
	if times.size() != steps.size():
		_look()
	var i := _where()
	s.rig.restore(states[i])
	var n := {"id": -1, "goal": marks[i][0], "bonus": marks[i][1], "t": s.rig.sim.time, "elite": []}
	var old: Dictionary = steps[i]
	var put: Array = []               # steps that take the place of step i
	var kind := ""
	var r := s.rng.randf()
	if s.rig.sim.state != SkaterSim.S.RIDE:
		return
	n.cand = s._candidates(n)
	if r < 0.22 and old.k == "go" and waits[i] > 0.9 and String(old.p.get("way", "")) == "":
		kind = "on the way"
		var p: Dictionary = (old.p as Dictionary).duplicate()
		p.way = ["flip", "flip", "manual", "nose"][s.rng.randi() % 4]
		p.way_flip = s.rng.randi() % Moves.FLICKS.size()
		p.room = s.rng.randf_range(0.95, 1.4)
		put = [{"k": "go", "e": old.e, "p": p}]
	elif r < 0.40 and old.k == "go":
		kind = "another way"
		var e: Dictionary = s.places.entries[int(old.e)]
		var p: Dictionary = (old.p as Dictionary).duplicate()
		if s.rng.randf() < 0.6:
			s.vary(e, p)
		else:
			p = s.draw(e)
		put = [{"k": "go", "e": old.e, "p": p}]
	elif r < 0.66:
		kind = "something else"
		var q := s.propose(n, 1 + s.rng.randi() % 7)
		q.erase("booked")
		put = [q]
	elif r < 0.92:
		kind = "something before it"
		var q := s.propose(n, 1 + s.rng.randi() % 7)
		q.erase("booked")
		put = [q, old]
	else:
		kind = "left out"
		put = []
	tried += 1
	var c: Array = by.get(kind, [0, 0])
	by[kind] = [int(c[0]) + 1, c[1]]
	if _see(i, put, steps.slice(i + 1), n, old):
		by[kind] = [by[kind][0], int(by[kind][1]) + 1]


## The run with these steps from step i on (the rig is there) and the rest by sight: kept when it is better. `old`: a step among them that
## is not new; `sure`: they have all been tried with hands that are off.
func _see(i: int, put: Array, after: Array, n: Dictionary, old := {}, sure := false) -> bool:
	var rest: Array = put + after
	var new := {"steps": [], "states": [], "oks": [], "marks": [], "vals": [], "fresh": []}
	var repairs := 0
	var j := 0
	while j < rest.size():
		if s.rig.score.over:
			break
		var from := s.rig.save()
		var mark: Array = [n.goal, n.bonus]
		var val := s._value(_n(n))
		if j > put.size() and val < _had(s.rig.sim.time) - BEHIND:
			return _no("behind")
		var was: int = s.rig.landed.size()
		var q: Dictionary = rest[j]
		var fresh: bool = j < put.size() and q != old and not sure
		var m := s.make(q)
		var bad: bool = m.fell or s.rig.bails > 0 or s.rig.stumbles > 0
		if j < put.size():
			if bad or fresh and not m.ok and int(m.new) == 0 and q.k != "roll":
				return _no("did not land")
		elif bad or q.k != "flat" and not Plan.came_off(q, m):
			# it does not come off any more
			repairs += 1
			if repairs > REPAIRS:
				return _no("repairs")
			var instead := _instead(q, rest[j + 1] if j + 1 < rest.size() else {}, from, n)
			if instead.is_empty():
				return _no("nothing instead")
			was = int(instead.was)
			m = instead.m
			fresh = not instead.skip
			if instead.skip:
				j += 1
			q = instead.step
		s._goals(n, was)
		n.bonus = float(n.bonus) - Search.STURDY * (1.0 - float(q.get("st", 1.0)))
		if fresh and q.k != "roll":
			new.fresh.append(new.steps.size())
		new.steps.append(q)
		new.states.append(from)
		if fresh and q.k != "roll":
			q.as = m.ok
		new.oks.append(m.ok)
		new.marks.append(mark)
		new.vals.append(val)
		j += 1
	_to_the_end()
	var v := _value(n)
	if v <= value + 0.05:
		return _no("less" if v > -1e8 else "fell")
	var new_end := s.rig.save()
	# with hands that are off as well
	for x: int in new.fresh:
		var good := 0
		for k in 3:
			s.rig.restore(new.states[x])
			s.rig.hand.jit = Search.JIT
			s.rig.hand.seed_(tried * 31 + k * 7 + 5)
			var m := s.make(new.steps[x])
			good += int(Plan.came_off(new.steps[x], m))
			if good + 2 - k < 2:
				break
		s.rig.hand.jit = 0
		if good < 2:
			return _no("not sure")
		var less := Search.STURDY * (1.0 - good / 3.0)
		new.steps[x].st = good / 3.0
		v -= less
		for y in range(x + 1, new.marks.size()):
			new.marks[y][1] = float(new.marks[y][1]) - less
	if v <= value + 0.05:
		return _no("not sure enough")
	value = v
	end = new_end
	steps = steps.slice(0, i) + new.steps
	states = states.slice(0, i) + new.states
	oks = oks.slice(0, i) + new.oks
	marks = marks.slice(0, i) + new.marks
	vals = vals.slice(0, i) + new.vals
	times = []
	kept += 1
	return true


func _no(why: String) -> bool:
	whynot[why] = int(whynot.get(why, 0)) + 1
	return false


# ---- windows ------------------------------------------------------------------------------------------

var stop_at := 0                  # ms (Time.get_ticks_msec): nothing is begun after that
var look := 160000                # ticks for ten seconds of it
const LONG := 14.0                # ... and what is longer than so many seconds has no more than they have
const TO_THE_END := 0.8           # so many of them go on to the end of the run, when that is NEAR seconds away or less
const NEAR := 40.0
const TAKE := 5                   # of what stands beyond it, so many are gone on with to the end
const WORSE := 7.0                # ... unless they stand so much worse than the run as it is at that time

## Looks again for some seconds of the run at a time, for so many ticks.
func windows(ticks: int, seed_: int) -> void:
	s.rng.seed = seed_
	s.places._rng.seed = seed_ * 37 + 5
	var said := s.say
	s.say = false
	var t0: int = s.mv.total_ticks
	var told := t0
	while s.mv.total_ticks - t0 < ticks and not steps.is_empty() and (stop_at <= 0 or Time.get_ticks_msec() < stop_at):
		_window()
		if said and s.mv.total_ticks - told > 600000:
			told = s.mv.total_ticks
			print("   windows %.1f M ticks: value %.1f, %d tried, %d kept %s; not: %s %s" % [(told - t0) / 1e6, value, tried, kept, by, whynot, log])
			log = []
	s.say = said


static func to_the_end(left: float) -> float:
	return clampf(TO_THE_END * NEAR / maxf(left, NEAR), 0.15, TO_THE_END)


## Where the least is gained in the next ten seconds (of five places), or anywhere.
func _weak() -> int:
	var best := _any()
	if s.rng.randf() < 0.25:
		return best
	var least := 1e9
	for k in 5:
		var i := _any()
		var t := _time(i)
		var gain := (_had(minf(t + 10.0, s.secs)) if t + 10.0 < s.secs else value) - float(vals[i])
		gain /= maxf(minf(10.0, s.secs - t), 1.0)
		if gain < least:
			least = gain
			best = i
	return best


## Are these the steps from step i on?
func _is_there(i: int, put: Array) -> bool:
	if i + put.size() > steps.size():
		return false
	for k in put.size():
		for q: String in ["k", "e", "p", "to", "at"]:
			if put[k].get(q) != steps[i + k].get(q):
				return false
	return true


func _window() -> void:
	if times.size() != steps.size():
		_look()
	var i := _weak()
	var t0 := _time(i)
	s.rig.restore(states[i])
	if s.rig.sim.state != SkaterSim.S.RIDE:
		return
	var until := t0 + s.rng.randf_range(5.0, 13.0)
	var kind := "window"
	if until > s.secs - 5.0 or s.rng.randf() < to_the_end(s.secs - t0):
		until = 0.0
		kind = "window to the end"
	s.elites = [steps]
	var list := s.window(states[i], {"goal": marks[i][0], "bonus": marks[i][1], "elite": [[0, i]]}, until, int(look * 0.1 * clampf((until if until > 0.0 else s.secs) - t0, 4.0, LONG)))
	var c: Array = by.get(kind, [0, 0])
	by[kind] = [int(c[0]) + 1, c[1]]
	tried += 1
	var gone := 0
	for n: Dictionary in list:
		if gone >= TAKE:
			break
		if not n.has("save"):
			continue
		var put := s.plan_of(n)
		if put.is_empty() or _is_there(i, put):
			continue
		var over: bool = s.finals.has(n)
		if over and float(n.v) <= value + 0.05 or not over and float(n.v) < _had(float(n.t)) - WORSE:
			continue
		if not n.step.is_empty() and n.step.k != "roll" and not s._is_sure(n):
			continue
		gone += 1
		# where the plan is gone on with: what begins near here at about this time
		var from: Array = []
		if not over:
			for k in range(i, steps.size()):
				var dt := _time(k) - float(n.t)
				if dt > -5.0 and dt < 9.0:
					from.append([Vector3(wheres[k]).distance_to(n.pos) + 1.5 * absf(dt), k])
			from.sort_custom(func(a, b): return a[0] < b[0])
			from = from.slice(0, 2)
		if from.is_empty():
			from = [[0.0, steps.size()]]
		for f: Array in from:
			s.rig.restore(states[i])
			var m := {"id": -1, "goal": marks[i][0], "bonus": marks[i][1], "t": s.rig.sim.time, "elite": []}
			if _see(i, put, steps.slice(int(f[1])), m, {}, true):
				by[kind] = [by[kind][0], int(by[kind][1]) + 1]
				log.append([snappedf(t0, 0.1), snappedf(value, 0.1)])
				return


## What can be done in the place of a step that does not come off from here: the same in another way, the next one at once, something else.
## {step, m, was, skip} with the rig after it; {} when nothing of it comes off.
func _instead(q: Dictionary, next: Dictionary, from: Dictionary, n: Dictionary) -> Dictionary:
	for k in 5:
		s.rig.restore(from)
		if s.rig.sim.state != SkaterSim.S.RIDE:
			return {}
		var a := {}
		var skip := false
		match k:
			0, 1:
				if q.k != "go":
					continue
				var e: Dictionary = s.places.entries[int(q.e)]
				var p: Dictionary = (q.p as Dictionary).duplicate()
				if k == 0:
					s.vary(e, p)
				else:
					p.v = [6.4, 7.4, 8.3][s.rng.randi() % 3]
					p.way = ""
				a = {"k": "go", "e": q.e, "p": p}
			2:
				if next.is_empty() or next.k != "go":
					continue
				a = next
				skip = true
			_:
				n.cand = s._candidates({"goal": n.goal, "t": s.rig.sim.time})
				a = s.propose(n, 1 + s.rng.randi() % 7)
				a.erase("booked")
		var was: int = s.rig.landed.size()
		var m := s.make(a)
		if m.fell or s.rig.bails > 0 or s.rig.stumbles > 0 or s.rig.sim.state != SkaterSim.S.RIDE and not s.rig.score.over:
			continue
		if m.ok or int(m.new) > 0 and k >= 3:
			return {"step": a, "m": m, "was": was, "skip": skip}
	return {}
