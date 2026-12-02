extends RefCounted
## Skates a line again where the simulation is no longer the one it was found on.
##   by place  the same presses, each when he gets to where it was pressed;
##   by plan   the same things gone for, one after the other, by somebody who steers and times them anew; where one of them
##             does not come off as it was done, other ways of doing the same thing from the same place.

const Rig := preload("res://tests/prove/lib/rig.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Skills := preload("res://tests/prove/lib/skills.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")

const MORE_SURE := 10                           # who wants to be sure tries so many ways more
const SAME_TRICK := 12                          # ... of them so many of the same trick
const TRICK := ["flip", "spin", "grab", "do", "stick", "exit", "out_flip", "out_spin", "nose"]

var w
var rig: Rig
var sk: Skills
var jit: Jitter
var rng := RandomNumberGenerator.new()
var sure := 0                                   # by plan: every move has to land so many times with its own presses up to 0.1 s off
var each := 0                                   # ... and with each of them alone so many ticks off
var left := 0.0                                 # ... with so many seconds of the line's time to spare whenever something is counted
var _jrng := RandomNumberGenerator.new()


func setup(world, sim: SkaterSim = null, pl: Places = null) -> void:
	w = world
	rig = Rig.new()
	rig.setup(w, sim)
	var places := pl
	if places == null:
		places = Places.new()
		places.setup(w)
	sk = Skills.new()
	sk.setup(rig, places)
	jit = Jitter.new()
	jit.rig = rig


## {ok, why, tape (what the hands really did)}
func by_place(at: Dictionary, t: PackedByteArray, way: Dictionary, want: Array) -> Dictionary:
	jit.use_way(way)
	jit.line_of(want)
	jit.forget_tricks()
	rig.begin(at, 120.0)
	var r: Dictionary = jit._go(t, Jitter.SIGHT, 0, 0, 0, t.size() / 3 + Jitter.TAIL)
	return {"ok": r.line, "why": r.broke, "tape": rig.tape.slice(0, int(r.n) * 3)}


## {ok, why, tape, redrawn (moves that had to be done in another way)}
func by_plan(at: Dictionary, plan: Array, want: Array, seed_ := 1, tries := 14) -> Dictionary:
	rng.seed = seed_
	_jrng.seed = seed_ + 5
	sk.keep_at = maxf(1.1, left + 0.5) if left > 0.0 else 1.1
	rig.begin(at, 120.0)
	var redrawn := 0
	var from := rig.save()                      # (a move's own presses begin where the one before it ended: the way to it is its own)
	for i in plan.size():
		var q: Dictionary = plan[i]
		var sv := rig.save()
		var done := false
		var seen: Array = []                    # how the ways of doing it ended that were not sure: the same way is not asked about again
		for k in (tries if sure <= 0 else tries + MORE_SURE):
			if k > 0:
				rig.restore(sv)
			if _step(q, k) and (sure <= 0 or not _seen(seen)):
				if _is_sure(q, from):
					done = true
					redrawn += int(k > 0)
					break
				seen.append([rig.sim.pos, rig.sim.vel])
			if q.do == "go":
				break
		if not done:
			return {"ok": false, "why": "%s %d of %d (%s)" % [q.do, i + 1, plan.size(), q.e.how if q.do == "move" else ""], "tape": rig.tape.duplicate(), "redrawn": redrawn}
		if q.do != "go":
			from = rig.save()
	var s: Array = rig.seq() if rig.score.open else rig.ended.get("seq", [])
	for x in want:
		if not s.has(int(x)):
			return {"ok": false, "why": "an obstacle is not in the line", "tape": rig.tape.duplicate(), "redrawn": redrawn}
	return {"ok": true, "why": "", "tape": rig.tape.duplicate(), "redrawn": redrawn}


## For somebody who wants to be sure: first the same trick, pressed for and jumped in another way (how early, how hard, how
## fast), then any trick there.
func _other(e: Dictionary, prm: Dictionary, k: int) -> Dictionary:
	var other := Skills.draw(e, rng)
	if k <= SAME_TRICK:
		for x: String in TRICK:
			other.erase(x)
			if prm.has(x):
				other[x] = prm[x]
		if int(other.get("flip", -1)) >= 0 or float(other.get("spin", 0.0)) != 0.0:
			other.load = maxf(float(other.load), minf(float(prm.load), SkaterSim.LOAD_FULL))
	elif prm.has("do"):
		other.do = prm.do
	return other


func _seen(list: Array) -> bool:
	for x: Array in list:
		if rig.sim.pos.distance_squared_to(x[0]) < 2.5e-7 and rig.sim.vel.distance_squared_to(x[1]) < 2.5e-7:
			return true
	return false


## (of lines as a person plans them) Does it land with hands that are a little off as well?
func _is_sure(q: Dictionary, sv: Dictionary) -> bool:
	if q.do == "go":
		return true
	if left > 0.0 and rig.landed.slice(sv.landed.size()).any(func(x): return float(x.left) < left):
		return false
	if sure <= 0:
		return true
	var now := rig.save()
	var seg: PackedByteArray = rig.tape.slice(sv.tape.size())
	var ok := jit.sure(func() -> void: rig.restore(sv), seg, rig.seq(), _jrng, sure, Jitter.MOST, each)
	rig.restore(now)
	return ok


## The k-th way of doing it: first as it was done. What it brought then it has to bring again.
func _step(q: Dictionary, k: int) -> bool:
	var b0: int = rig.bails
	var s0: int = rig.stumbles
	var n0: int = rig.landed.size()
	var open: bool = rig.score.open and rig.line_no > 0
	var line: int = rig.line_no
	match q.do:
		"go":
			sk.go_to(q.p, q.v, q.secs)
			return rig.bails == b0 and rig.stumbles == s0
		"flat":
			var prm: Dictionary = q.prm
			if k > 0:
				prm = prm.duplicate()
				prm.load = clampf(float(prm.get("load", 0.3)) * rng.randf_range(0.8, 1.25), 0.1, 0.46)
				prm.dur = float(prm.get("dur", 0.6)) * rng.randf_range(0.7, 1.2)
			sk.flat(prm)
		"move":
			var prm: Dictionary = q.prm
			if k > 0 and sure > 0:
				prm = _other(q.e, prm, k)
			elif k > 0:
				prm = prm.duplicate()
				# near to how it was done first, then further off, then any way of doing it at all
				var f := 0.06 * k
				prm.load = clampf(float(prm.load) * rng.randf_range(1.0 - f, 1.0 + f), 0.08, 0.46)
				prm.v = clampf(float(prm.v) + rng.randf_range(-0.25, 0.25) * k * 0.5, 5.2, 8.5)
				if prm.has("rise"):
					prm.rise = clampf(float(prm.rise) + rng.randf_range(-0.1, 0.1) * k, 0.5, 1.2)
				if k > 6:
					var other := Skills.draw(q.e, rng)
					if prm.has("do"):
						other.do = prm.do
					prm = other
			sk.run(q.e, prm)
	if rig.bails > b0 or rig.stumbles > s0 or rig.landed.size() == n0 or not rig.score.open:
		return false
	if open and rig.line_no != line and not q.get("lost", false):
		return false                        # the line that was open has been lost on the way, and was not then
	var got: Array = rig.landed.slice(n0).map(func(x): return int(x.spot))
	for x in q.get("got", []):
		if not got.has(int(x)):
			return false
	return true


## The line as it can be skated now: {how: "by tape" | "by place" | "by plan" | "", tape, why}
func again(at: Dictionary, t: PackedByteArray, way: Dictionary, plan: Array, want: Array, seed_ := 1) -> Dictionary:
	var why: Array = []
	var got: Dictionary = rig.replay(at, 120.0, t)
	var ok: bool = got.bails == 0 and got.stumbles == 0
	for x in want:
		ok = ok and got.best_seq.has(int(x))
	if ok:
		return {"how": "by tape", "tape": t, "why": ""}
	var r := by_place(at, t, way, want)
	if r.ok and _makes(at, r.tape, want):
		return {"how": "by place", "tape": r.tape, "why": ""}
	why.append("by place: " + String(r.why))
	for k in 3:
		r = by_plan(at, plan, want, seed_ + k)
		if r.ok and _makes(at, r.tape, want):
			return {"how": "by plan", "tape": r.tape, "why": ""}
		if k == 0:
			why.append("by plan: " + String(r.why))
	return {"how": "", "tape": PackedByteArray(), "why": "; ".join(why)}


func _makes(at: Dictionary, t: PackedByteArray, want: Array) -> bool:
	var got: Dictionary = rig.replay(at, 120.0, t)
	if got.bails > 0 or got.stumbles > 0:
		return false
	for x in want:
		if not got.best_seq.has(int(x)):
			return false
	return true
