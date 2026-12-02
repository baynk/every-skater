extends TestCase
## What hands do: every press and every release comes up to a tenth of a second early or late, each on its own, and most of
## what was meant still lands. Written before the code that allows it (the brief: "Shift them by up to a tenth of a second,
## as hands would, and check that most lines still land").
##
## Each place below is one thing a skater goes for. The program first finds the middle of the time in which the pop may come,
## then of the time in which every other button may (that is what somebody who has practised it aims at), then plays it forty
## times with shaken hands.

const F := Vector3(0, 0, -1)
const SHAKE := 0.10
const TRIES := 40
## Who wants an edge that lies beside him leans to it as he jumps (Nov 27, main: nobody is pulled to an edge who does not: 0.12 m is all a lock moves anybody)
const LEAN := [[-0.12, "x", 1.0], [0.35, "x", 0.0]]


## name, start, heading (degrees, right is +), speed, seconds to the nominal pop, hands after it (time from the pop's release, key, value), what has to happen,
## and for turns how far round he has to be when he lands (Nov 26: the 360 was green without a single whole turn: whatever landed counted,
## and TURN pressed so early that it was a powerslide landed best)
func _places() -> Array:
	return [
		["ledge beside him", Vector3(-0.45, 0, 8), 0.0, 6.0, 2.40, [[0.10, "lock", true]] + LEAN, "lock"],
		["ledge at 14 degrees", Vector3(20.0 - 4.2, 0, 8), 14.0, 6.0, 2.35, [[0.10, "lock", true]], "lock"],
		["ledge from its end", Vector3(40.05, 0, 8), 0.0, 6.0, 2.10, [[0.10, "lock", true]], "lock"],
		["ledge from its end, LOCK held", Vector3(40.05, 0, 8), 0.0, 6.0, 2.10, [[-0.15, "lock", true]], "lock"],
		["high ledge from its end", Vector3(60.05, 0, 8), 0.0, 6.4, 2.00, [[0.10, "lock", true]], "lock"],
		["flat rail from its end", Vector3(80.0 - 0.7, 0, 8), 3.0, 6.0, 2.10, [[0.12, "lock", true]], "lock"],
		["flat rail at 15 degrees", Vector3(100.0 - 4.4, 0, 8), 15.0, 6.0, 2.35, [[0.12, "lock", true]], "lock"],
		# (he rides at the rail: 6 cm beside it, as it was, and turning across it, the half of the jumps came down beside it)
		["handrail down six", Vector3(120.0 - 0.84, 1.0, 6), 4.0, 6.4, 1.75, [[0.12, "lock", true]], "lock"],
		["kerb beside him", Vector3(140.0 - 0.45, 0, 8), 0.0, 5.5, 2.60, [[0.12, "lock", true]] + LEAN, "lock"],
		["short ledge beside him", Vector3(160.0 - 0.40, 0, 8), 0.0, 6.0, 2.30, [[0.10, "lock", true]] + LEAN, "lock"],
		["fast past a ledge", Vector3(-0.45, 0, 8), 0.0, 8.5, 1.65, [[0.10, "lock", true]] + LEAN, "lock"],
		["slow past a ledge", Vector3(-0.40, 0, 2), 0.0, 4.0, 2.05, [[0.10, "lock", true]] + LEAN, "lock"],
		["kickflip to ledge", Vector3(-0.45, 0, 8), 0.0, 6.0, 2.40, [[0.05, "flip", true], [0.13, "flip", false], [0.03, "lock", true]] + LEAN, "lock"],
		["180 to ledge", Vector3(-0.45, 0, 8), 0.0, 6.0, 2.40, [[0.0, "right", true], [0.36, "right", false], [0.03, "lock", true]] + LEAN, "lock"],
		["boardslide a rail", Vector3(100.0 - 4.4, 0, 8), 15.0, 6.0, 2.35, [[0.12, "lock", true], [0.02, "x", 1.0], [0.75, "x", 0.0]], "lock"],
		# (he comes to it as to the ledge at 14 degrees: forward is asked for with LOCK)
		["nosegrind a ledge", Vector3(20.0 - 4.2, 0, 8), 14.0, 6.0, 2.35, [[0.10, "lock", true], [0.06, "y", 1.0], [0.75, "y", 0.0]], "lock"],
		["manual pad", Vector3(180, 0, 8), 0.0, 6.0, 2.10, [[0.30, "lock", true]], "manual"],
		["kickflip on flat", Vector3(200, 0, 8), 0.0, 6.0, 1.0, [[0.06, "flip", true], [0.14, "flip", false]], "land"],
		["360 flip on flat", Vector3(200, 0, 8), 0.0, 6.0, 1.0, [[0.02, "y", -1.0], [0.02, "x", -1.0], [0.08, "flip", true], [0.16, "flip", false], [0.2, "x", 0.0], [0.2, "y", 0.0]], "land"],
		["180 on flat", Vector3(200, 0, 8), 0.0, 6.0, 1.0, [[0.0, "left", true], [0.38, "left", false]], "land", 120.0],
		# (wound up in the crouch, or it does not come round: the jump takes 0.60 s, not 0.85; and held to the ground)
		["360 on flat", Vector3(200, 0, 8), 0.0, 6.0, 1.0, [[-0.26, "left", true], [1.5, "left", false]], "land", 300.0],
		["grab on flat", Vector3(200, 0, 8), 0.0, 6.0, 1.0, [[0.10, "grab", true], [0.40, "grab", false]], "grab"],
	]


func _kit() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -90, 240, 60)
	k.box("granite", Vector3(0.0, 0, -14), Vector3(0.6, 0.42, -6), true)
	k.box("granite", Vector3(20.0, 0, -14), Vector3(20.6, 0.42, -6), true)
	k.box("granite", Vector3(40.0, 0, -14), Vector3(41.2, 0.42, -6), true)
	k.box("granite", Vector3(60.0, 0, -14), Vector3(61.2, 0.56, -6), true)
	k.rail("steel", PackedVector3Array([Vector3(80, 0.45, -6), Vector3(80, 0.45, -13)]), 0.025)
	k.rail("steel", PackedVector3Array([Vector3(100, 0.45, -4), Vector3(100, 0.45, -13)]), 0.025)
	# a landing a metre up, six steps down, a rail beside them
	k.box("concrete", Vector3(114, 0, -6), Vector3(126, 1.0, 20), false)
	k.stairs("concrete", Vector3(120, 1.0, -6), F, 6.0, 6, 1.0 / 6.0, 0.32)
	k.rail("steel", PackedVector3Array([Vector3(120, 1.50, -5.6), Vector3(120, 1.50, -6.1), Vector3(120, 0.50, -8.1), Vector3(120, 0.50, -8.6)]), 0.025)
	k.box("granite", Vector3(140.0, 0, -16), Vector3(142.0, 0.15, -6), true)
	k.box("granite", Vector3(160.0, 0, -8.6), Vector3(160.6, 0.40, -6.2), true)
	k.box("smooth", Vector3(178.0, 0, -11.0), Vector3(182.0, 0.20, -6.0), true)
	return k


func _play(sim: SkaterSim, p: Array, pop_at: float, hold: float, shift: Array) -> Dictionary:
	var d := Vector3(sin(deg_to_rad(p[2])), 0, -cos(deg_to_rad(p[2])))
	sim.reset(p[1], d, p[3], 7)
	sim.push_rest = 99.0
	var sc: Array = [[pop_at - hold, "pop", true], [pop_at, "pop", false]]
	for a: Array in p[5]:
		sc.append([pop_at + float(a[0]), a[1], a[2]])
	# a release that comes before its press is a press of no length
	for i in sc.size():
		if i < shift.size():
			sc[i][0] = maxf(float(sc[i][0]) + float(shift[i]), 0.02)
	for i in sc.size():
		if sc[i][2] is bool and sc[i][2] == false or sc[i][2] is float and float(sc[i][2]) == 0.0:
			for j in i:
				if sc[j][1] == sc[i][1]:
					sc[i][0] = maxf(float(sc[i][0]), float(sc[j][0]) + 0.034)
	sc.sort_custom(func(a, b): return a[0] < b[0])
	var out := {"ok": false, "why": "nothing"}
	var inp := SimInput.new()
	var k := 0
	var got := -1.0
	for f in int((pop_at + 2.6) * 60.0):
		var t := f / 60.0
		while k < sc.size() and float(sc[k][0]) <= t + 1e-6:
			inp.set(sc[k][1], sc[k][2])
			k += 1
		if sim.state == SkaterSim.S.GRIND:
			inp.x = clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1.0, 1.0)
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			for e in sim.events:
				if e.e == p[6] and got < 0.0 and t > pop_at - 0.2:
					if p.size() > 7 and absf(float(e.spin)) < float(p[7]):
						# (what he was slid round before he left the ground does not count: spin is of the air alone)
						out.why = "%d degrees" % int(absf(float(e.spin)))
						sim.events.clear()
						return out
					got = t
					out.why = "done"
					out.aim = e.get("aim", 0.0)
					out.dist = e.get("dist", 0.0)
				elif e.e == "bail":
					out.why = String(e.why)
					sim.events.clear()
					return out
				elif e.e == "stumble":
					out.why = "stumble: " + String(e.why)
					sim.events.clear()
					return out
			sim.events.clear()
		if got >= 0.0 and t > got + 0.30:
			out.ok = true
			return out
	if out.why == "nothing":
		out.why = "no " + String(p[6])
	return out


## The middle of the longest stretch of pop times that work, and how long it is.
func _window(sim: SkaterSim, p: Array) -> Array:
	var best := [0.0, -1.0]
	var from := -9.0
	for i in 61:
		var t: float = p[4] + (i - 30) * 0.025
		var ok: bool = t > 0.45 and _play(sim, p, t, 0.28, []).ok
		if ok and from < -1.0:
			from = t
		if (not ok or i == 60) and from > -1.0:
			var to: float = t - 0.025 if not ok else t
			if to - from > best[1]:
				best = [(from + to) * 0.5, to - from]
			from = -9.0
	return best


## Every other button at the middle of the time in which it works (a press and its release stay together).
func _practise(sim: SkaterSim, p: Array, pop_at: float) -> Array:
	var q: Array = p.duplicate(true)
	var keys := []
	for a: Array in q[5]:
		if not keys.has(a[1]):
			keys.append(a[1])
	for key: String in keys:
		var best := [0.0, -1.0]
		var from := -9.0
		for i in 33:
			var d := (i - 16) * 0.025
			var t: Array = q.duplicate(true)
			for a: Array in t[5]:
				if a[1] == key:
					a[0] = float(a[0]) + d
			var ok: bool = _play(sim, t, pop_at, 0.28, []).ok
			if ok and from < -1.0:
				from = d
			if (not ok or i == 32) and from > -1.0:
				var to: float = d - 0.025 if not ok else d
				if to - from > best[1]:
					best = [(from + to) * 0.5, to - from]
				from = -9.0
		# nobody presses sooner than there is something to press for, or moves what works in all of the time there is
		if best[1] > 0.0 and best[1] < 0.79:
			for a: Array in q[5]:
				if a[1] == key:
					a[0] = float(a[0]) + best[0]
	return q


func test_most_of_it_lands_with_shaken_hands() -> void:
	var sim := await make_sim(_kit())
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var all_ok := 0
	var all := 0
	var table := {}
	for p: Array in _places():
		var w := _window(sim, p)
		check(w[1] >= 0.22, "%s: works in no more than %.2f s of pop times (0.22)" % [p[0], w[1]])
		if w[1] < 0.0:
			table[p[0]] = "never"
			all += TRIES
			continue
		var ok := 0
		var why := {}
		var practised := _practise(sim, p, w[0])
		for i in TRIES:
			var sh: Array = []
			for j in 2 + (p[5] as Array).size():
				sh.append(rng.randf_range(-SHAKE, SHAKE))
			var r := _play(sim, practised, w[0], 0.28, sh)
			if r.ok:
				ok += 1
			else:
				why[r.why] = int(why.get(r.why, 0)) + 1
		all += TRIES
		all_ok += ok
		table[p[0]] = "%d of %d, window %.2f s %s" % [ok, TRIES, w[1], why if not why.is_empty() else ""]
		check(ok >= int(TRIES * 0.85), "%s: %d of %d with shaken hands (34) %s" % [p[0], ok, TRIES, why])
	info["places"] = table
	info["all"] = "%.1f %%" % (100.0 * all_ok / maxf(all, 1))
	check(all_ok >= int(all * 0.94), "%.1f %% of what was meant landed (94)" % (100.0 * all_ok / maxf(all, 1)))


## Nobody is carried: without LOCK nothing is caught, and far from an edge LOCK does nothing to the jump.
func test_no_help_without_asking() -> void:
	var sim := await make_sim(_kit())
	for p: Array in _places():
		if p[6] != "lock":
			continue
		var q: Array = p.duplicate(true)
		q[5] = (q[5] as Array).filter(func(a): return a[1] != "lock")
		var w := _play(sim, q, p[4], 0.28, [])
		# (trucks that come down on an edge by themselves grind it: that is no help)
		check(w.why != "done" or float(w.aim) == 0.0 and float(w.dist) <= 0.10, "%s: locked without LOCK from %.3f m, moved %.3f m to it" % [p[0], float(w.get("dist", 0.0)), float(w.get("aim", 0.0))])
	# a jump where there is nothing is the same jump
	var y := {}
	for lock: bool in [false, true]:
		sim.reset(Vector3(200, 0, 8), F, 6.0, 7)
		sim.push_rest = 99.0
		var top := [0.0]
		var ends := [Vector3.ZERO]
		run(sim, 2.0, [[0.2, "pop", true], [0.4, "pop", false], [0.35, "lock", lock]], 60, func(s):
			top[0] = maxf(top[0], s.pos.y)
			for e in s.events:
				if e.e == "land":
					ends[0] = e.pos
			s.events.clear())
		y[lock] = [top[0], ends[0]]
	near(y[true][0], y[false][0], 0.001, "height with LOCK held over flat ground")
	near((y[true][1] as Vector3).distance_to(y[false][1]), 0.0, 0.01, "landing place with LOCK held over flat ground")


## With LOCK the jump is the size the edge needs: not over the top of a short one, not under a high one.
func test_the_pop_fits_the_edge() -> void:
	var sim := await make_sim(_kit())
	var seen := {}
	for q: Array in [["tap at a high ledge", Vector3(60.05, 0, 8), 6.4, 2.02, 0.06], ["full pop at a kerb", Vector3(140 - 0.45, 0, 8), 5.5, 2.6, 0.45], ["full pop at a short ledge", Vector3(160 - 0.4, 0, 8), 6.0, 2.32, 0.45], ["tap at a ledge", Vector3(40.05, 0, 8), 6.0, 2.1, 0.06]]:
		sim.reset(q[1], F, q[2], 7)
		sim.push_rest = 99.0
		var top := [0.0]
		var locked := [false]
		run(sim, q[3] + 1.4, [[q[3] - q[4], "pop", true], [q[3], "pop", false], [q[3] - 0.02, "lock", true], [q[3] - 0.10, "x", 1.0 if q[1].x > 100.0 else 0.0], [q[3] + 0.35, "x", 0.0]], 60, func(s):
			if s.state == SkaterSim.S.AIR:
				top[0] = maxf(top[0], s.pos.y)
			for e in s.events:
				if e.e == "lock":
					locked[0] = true
			s.events.clear())
		seen[q[0]] = [locked[0], snappedf(top[0], 0.01)]
		check(locked[0], "%s: no lock" % q[0])
		check(top[0] <= 0.93, "%s: %.2f m high, more than legs give" % [q[0], top[0]])
	info["height"] = seen
