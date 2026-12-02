extends TestCase
## Getting on to an edge (the rehearsal's worst thing 2: "too far" eleven times; parallel never took; a pop along the edge with LOCK held flew
## off it): what a skater would have got on to is taken, however late the key comes; nothing is pulled in from a distance.
## Written before the code that allows it.
##
## The numbers of "nothing is pulled in": the wood has to be over the edge (0.1025 m to the side, 0.36 m along the board; half a bar more on a
## rail), and for what is further off than the side of a board he has to be on his way there; and the board as it is drawn never goes
## sideways faster than it came plus 1.1 m/s, which is what it took from the edge of a board on to a rail until now.

const FirstGrind := preload("res://tests/first_grind.gd")

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0
const FASTER := 1.1


func _watch(sim: SkaterSim, secs: float, script: Array = [], each: Callable = Callable()) -> Dictionary:
	var r := {"bail": "", "stumble": "", "by": {}, "events": []}
	run(sim, secs, script, 60, func(s):
		for e in s.events:
			r.events.append(e)
			if not r.by.has(e.e):
				r.by[e.e] = []
			r.by[e.e].append(e)
			if e.e == "bail" and r.bail == "": r.bail = e.why
			if e.e == "stumble" and r.stumble == "": r.stumble = e.why
		s.events.clear()
		if each.is_valid():
			each.call(s))
	return r


func _kit() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(0, 0, -40), Vector3(1.2, 0.42, 30), true)
	k.rail("steel", PackedVector3Array([Vector3(10, 0.5, 30), Vector3(10, 0.5, -40)]), 0.025, false)
	return k


## A flight in the middle of the air: at the height of the edge it is `off` beside it (positive: short of it), falling at `fall`, its way at
## `ang` degrees to the edge. LOCK goes down `early` seconds before that moment.
func _fly(sim: SkaterSim, at: Vector3, off: float, fall: float, ang: float, sp: float, early: float, side: float) -> Dictionary:
	sim.reset(Vector3(60, 0, 60), F, sp)
	sim.state = SkaterSim.S.AIR
	sim.grounded = false
	var d := F.rotated(Vector3.UP, deg_to_rad(-ang * side))
	var t0 := 0.20
	var v0: float = -fall + 9.81 * t0
	var h: float = v0 * t0 - 0.5 * 9.81 * t0 * t0
	sim.vel = d * sp + Vector3.UP * v0
	sim.pos = at - Vector3(off * side, 0, 0) - d * sp * t0 - Vector3.UP * h
	sim.fwd = d
	sim.up = Vector3.UP
	sim.takeoff_kind = "roll"
	sim.takeoff_pos = sim.pos
	sim.air_t = 0.3
	sim.apex_y = sim.pos.y
	var r := {"lock": null, "what": "", "v": 0.0, "fast": 0.0, "yaw": 0.0}
	var inp := SimInput.new()
	var n := 0
	for i in 60:
		inp.lock = i * DT >= t0 - early - 1e-6
		var was := sim.vel.x
		var yaw := rad_to_deg(asin(clampf(absf(sim.fwd.x), 0.0, 1.0)))
		var e0: float = (sim.pos + sim.snap_off).x
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "lock" and r.lock == null:
				r.lock = e
				r.yaw = yaw
				r.v = absf(was)
			elif r.what == "" and r.lock == null and e.e in ["land", "bail", "bump"]:
				r.what = e.e
		sim.events.clear()
		if r.lock != null:
			n += 1
			if n <= 24:
				r.fast = maxf(r.fast, absf((sim.pos + sim.snap_off).x - e0) / DT - r.v)
	return r


## The wood over the edge at its height, LOCK down (a thirtieth or a tenth of a second before): he is on it. Before: none of the tries past 0.10 m.
func test_wood_over_the_edge_is_on_it() -> void:
	var sim := await make_sim(_kit())
	var n := 0
	var got := 0
	var lost := {}
	var worst := 0.0
	var fastest := 0.0
	for spot: Array in [["ledge", 0.0, 0.42, 0.1025], ["rail", 10.0, 0.525, 0.1275]]:
		for ang: float in [0.0, 10.0, 20.0, 30.0, 40.0]:
			var wood: float = float(spot[3]) * cos(deg_to_rad(ang)) + 0.36 * sin(deg_to_rad(ang))
			for q: float in [-0.095, -0.05, 0.0, 0.35, 0.6, 0.85, 1.0, 1.5, 2.2]:
				var off := q if q < 0.0 else (wood - 0.015) * q
				for fall: float in [0.8, 1.6, 2.4, 3.2]:
					for sp: float in [4.5, 6.5]:
						for early: float in [0.03, 0.10]:
							for side: float in ([1.0] if spot[0] == "ledge" else [1.0, -1.0]):
								var r := _fly(sim, Vector3(spot[1], spot[2], 0), off, fall, ang, sp, early, side)
								if r.lock != null:
									# (as the board lay then)
									var wood1: float = float(spot[3]) * cos(deg_to_rad(r.yaw)) + 0.36 * sin(deg_to_rad(r.yaw))
									worst = maxf(worst, float(r.lock.dist) - wood1)
									fastest = maxf(fastest, r.fast)
									# (he comes round to his way by 2.8 degrees in that tick)
									check(float(r.lock.dist) <= wood1 + 0.018, "%s at %.0f degrees: taken from %.3f m, the wood reaches %.3f" % [spot[0], r.yaw, r.lock.dist, wood1])
									check(r.fast <= FASTER, "%s at %.0f degrees from %.3f m: to the side %.2f m/s faster than he came" % [spot[0], ang, r.lock.dist, r.fast])
									if ang < 1.0 and early < 0.05:
										check(q <= 1.0, "%s: taken with the wood %.2f m beside it" % [spot[0], off - wood])
								if q <= 1.0:
									n += 1
									got += int(r.lock != null)
									if r.lock == null:
										var key := "%s %.0f deg %.2f m" % [spot[0], ang, off]
										lost[key] = int(lost.get(key, 0)) + 1
	info["taken"] = "%d of %d" % [got, n]
	info["furthest past the wood (m)"] = snappedf(worst, 0.001)
	info["to the side faster than he came (m/s)"] = snappedf(fastest, 0.01)
	check(got >= int(n * 0.985), "the wood was over the edge and he did not get on: %d of %d: %s" % [n - got, n, lost])


## Beside an edge, along it: the stick (or the carve) to it says how far he means to jump. Without it nobody goes further than legs send him.
func test_who_leans_to_it_jumps_to_it() -> void:
	var sim := await make_sim(_kit())
	var n := 0
	var got := 0
	var beyond := 0.0
	for what: String in ["ledge", "rail"]:
		# From 0.60 and 0.72 m a lean had to lock until ebe1cda6 (Nov 27): then it went off to the side at up to 2.45 m/s, and that is what was wrong. PROMPT: nobody is pulled in to an edge from a distance; main's rule of
		# Nov 27 (rounds/02/handoff/prover.md, "main's rules in the checks"): a lean is no faster than 1.1 m/s beyond what the same hands make of it where there is no edge, and goes 0.75 m AT MOST (no promise). Legs give it
		# while they leave the ground (PUSH_OFF_T), the highest jump there is (real gravity, jumps as tracked skaters do them: Ryan, Nov 26) is down on the edge again in 0.5 s, and the wood reaches 0.14 m: that is 0.596 m to the
		# ledge and 0.57 to the rail, if everything is at its most and LOCK down in time. So what is asked up to 0.52 m is asked, 0.45 again with it; from 0.60 and 0.72 m it is the rule's speed, and that nobody falls. This asks
		# for the other again if a jump takes longer one day:
		var T := SkaterSim.jump_down(SkaterSim.POP_V_MAX, 0.42 if what == "ledge" else 0.525)
		var reach := 1.1 * (T - 0.5 * (SkaterSim.PUSH_OFF_T + 0.04)) + SkaterSim.AIM_REST
		info["%s: how far 1.1 m/s brings him (m)" % what] = snappedf(reach, 0.001)
		check(reach > 0.52 and reach < 0.60, "%s: 1.1 m/s to the side bring him %.3f m: from 0.60 m he has to get there" % [what, reach])
		for off: float in [0.25, 0.40, 0.45, 0.52, 0.60, 0.72, 0.80]:
			for sp: float in [4.0, 5.5, 7.4]:
				for when: float in [-0.10, 0.0, 0.08]:
					for lean: float in [1.0, 0.0, -1.0]:
						var t0 := 6.0 / sp
						var keys := [[t0 - 0.40, "pop", true], [t0, "pop", false], [t0, "x", lean], [t0 + when, "lock", true]]
						var far := off > 0.55 and off < 0.75 and lean > 0.0
						var free := []
						if far:
							# (what the same hands make of it where there is no edge)
							sim.reset(Vector3(-40, 0, 20), F, sp)
							sim.push_rest = 9.0
							_watch(sim, t0 + 0.9, keys, func(s): free.append(absf(s.vel.x)))
						sim.reset(Vector3((0.0 if what == "ledge" else 10.0) - off, 0, 20), F, sp)
						sim.push_rest = 9.0
						var fast := [0.0, 0.0, 0.0, 0.0, 0]
						var r := _watch(sim, t0 + 0.9, keys, func(s):
							if s.state == SkaterSim.S.AIR and s.grind_t == 0.0:
								fast[0] = maxf(fast[0], absf(s.vel.x))
								fast[2] = maxf(fast[2], absf(s.vel.x - fast[1]))
								if fast[4] < free.size():
									fast[3] = maxf(fast[3], absf(s.vel.x) - free[fast[4]])
							fast[4] += 1
							fast[1] = s.vel.x)
						if far:
							beyond = maxf(beyond, fast[3])
							check(fast[3] <= 1.1, "%s %.2f m: %.2f m/s faster to the side than the same hands where there is no edge" % [what, off, fast[3]])
						else:
							check(fast[0] <= 1.15 if lean >= 0.0 else fast[0] <= 1.6, "%s %.2f m: jumped off to the side at %.2f m/s (lean %+.0f)" % [what, off, fast[0], lean])
						check(fast[2] <= 0.22, "%s %.2f m: %.2f m/s in a tick (lean %+.0f)" % [what, off, fast[2], lean])
						if lean > 0.0 and off < 0.55:
							n += 1
							got += int(r.by.has("lock"))
							check(r.by.has("lock") and r.bail == "", "%s %.2f m to the side at %.1f m/s, leaning to it, LOCK %+.2f s: no lock %s" % [what, off, sp, when, r.bail])
						elif not far:
							check(not r.by.has("lock") or off < 0.3 and what == "rail", "%s %.2f m to the side at %.1f m/s, lean %+.0f: taken" % [what, off, sp, lean])
						check(not far or r.bail == "", "%s %.2f m: fell (%s)" % [what, off, r.bail])
	info["taken"] = "%d of %d" % [got, n]
	info["from 0.60 and 0.72 m: faster than the same hands alone (m/s)"] = snappedf(beyond, 0.01)


## With the stick not towards it nobody is moved further than a hand's breadth (0.12 m), beyond his own flight and in all, the lock itself with it (main, Nov 27). What lies that near is
## taken, whenever LOCK goes down; what lies further is not.
func test_nobody_is_moved_who_does_not_lean() -> void:
	var sim := await make_sim(_kit())
	var rows := {}
	var worst := [0.0, ""]
	for what: Array in [["ledge", 0.0, -1.0], ["rail", 10.0, -1.0], ["rail, other side", 10.0, 1.0]]:
		for ang: float in [0.0, 8.0, 20.0]:
			var taken := []
			for k in 24:
				# (where he would be beside the edge's line when he is down at its height again: in front of it)
				var off := -0.12 + k * 0.02
				for when: float in [0.0, 0.12, 0.22]:
					for x: float in [0.0, -1.0]:
						var d := F.rotated(Vector3.UP, deg_to_rad(ang) * float(what[2]))
						var T := 0.52
						sim.reset(Vector3(60, 0, 60), F, 5.0)
						sim.state = SkaterSim.S.AIR
						sim.grounded = false
						sim.vel = d * 5.0 + Vector3.UP * (9.81 * T * 0.5)
						var y: float = 0.42 if what[0] == "ledge" else 0.525
						sim.pos = Vector3(float(what[1]) + off * float(what[2]), y, 0.0) - Vector3(d.x, 0, d.z) * 5.0 * T
						sim.fwd = d
						sim.up = Vector3.UP
						sim.takeoff_kind = "pop"
						sim.pop_v = 2.6
						sim.takeoff_pos = sim.pos
						sim.takeoff_up = Vector3.UP
						sim.pop_lean = x * float(what[2]) * -1.0
						sim.air_t = 0.0
						var inp := SimInput.new()
						# (x: away from it)
						inp.x = x * float(what[2]) * -1.0
						var x0 := sim.pos.x
						var v0 := sim.vel.x
						var t := 0.0
						var lock := false
						for i in 76:
							inp.lock = t >= when
							inp.x = inp.x if t < 0.3 else 0.0
							sim.tick(inp, DT)
							t += DT
							for e in sim.events:
								if e.e == "lock":
									lock = true
							sim.events.clear()
							if sim.state != SkaterSim.S.AIR:
								break
						if lock:
							# (a lean away from it is his own: only what brings him nearer counts)
							var moved := (x0 + v0 * t - sim.board_mid().x) * float(what[2])
							if x == 0.0:
								moved = absf(moved)
							if moved > worst[0]:
								worst = [snappedf(moved, 0.001), "%s at %.0f, %.2f in front, LOCK %.2f s after the jump, stick %.0f: %s" % [what[0], ang, off, when, x, sim.grind_type]]
							if x == 0.0 and not taken.has(snappedf(off, 0.01)):
								taken.append(snappedf(off, 0.01))
			rows["%s at %.0f" % [what[0], ang]] = [taken.min() if not taken.is_empty() else 9.0, taken.max() if not taken.is_empty() else -9.0, taken.size()]
			check(not taken.is_empty() and taken.max() >= 0.09, "%s at %.0f degrees: taken only %s" % [what[0], ang, taken])
	info["taken from, to (m in front of it), of 24"] = rows
	info["most"] = worst
	check(worst[0] <= 0.12, "moved %.3f m: %s" % worst)


## Popped out of a grind with LOCK held he goes up along the edge and comes down on it; LOCK let go, he leaves it; pressed again in the air, he
## takes it again.
func test_a_pop_along_an_edge_takes_it_again() -> void:
	var sim := await make_sim(_kit())
	var n := {"held": 0, "again": 0, "let go": 0}
	var got := {"held": 0, "again": 0, "let go": 0}
	var bad := {}
	for spot: Array in [["ledge", 0.0], ["rail", 10.0]]:
		for mode: String in ["held", "again", "let go"]:
			for hold: float in [0.08, 0.20, 0.35]:
				for stick: Array in [[0.0, 0.0], [1.0, 0.0], [-1.0, 0.0], [0.0, 1.0], [0.0, -1.0]]:
					for sp: float in [4.5, 6.5]:
						sim.reset(Vector3(float(spot[1]) - 0.35, 0, 20.0), F, sp, 5)
						sim.push_rest = 9.0
						var sc: Array = [[0.10, "pop", true], [0.40, "pop", false], [0.38, "lock", true], [0.39, "x", 1.0], [0.55, "x", 0.0], [1.25 - hold, "pop", true], [1.25, "pop", false], [1.30, "x", stick[0]], [1.30, "y", stick[1]]]
						if mode != "held":
							sc.append([1.22, "lock", false])
						if mode == "again":
							sc.append([1.42, "lock", true])
						var locks := [0]
						var r := _watch(sim, 2.2, sc, func(s):
							if s.state == SkaterSim.S.GRIND:
								s.bal = 0.0
								s.bal_v = 0.0)
						locks[0] = (r.by.get("lock", []) as Array).size()
						if locks[0] == 0:
							continue
						# (pressed again in the air it takes a lean to it: he has left it to the side; and who holds the stick to a side with LOCK down goes there)
						if mode == "again" and stick[0] <= 0.0 or mode == "held" and stick[0] != 0.0:
							continue
						n[mode] += 1
						got[mode] += int(locks[0] >= 2)
						if (locks[0] >= 2) != (mode != "let go") or r.bail != "":
							var key := "%s %s held %.2f stick %s %s" % [spot[0], mode, hold, stick, r.bail]
							bad[key] = int(bad.get(key, 0)) + 1
	info["taken again"] = got
	info["of"] = n
	check(n.held > 30, "too few tries %s" % [n])
	check(got.held >= int(n.held * 0.96), "LOCK held: %d of %d take it again %s" % [got.held, n.held, bad])
	check(got.again >= int(n.again * 0.80), "LOCK again in the air: %d of %d %s" % [got.again, n.again, bad])
	check(got["let go"] == 0, "LOCK let go: taken %d times" % got["let go"])


## What missed is told to who asked for an edge and was near one; not to who wants a manual, and not about the edge he has just left.
func test_a_word_only_to_who_asked() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-0.6, 0, -40), Vector3(0.6, 0.42, 10), true)
	k.box("granite", Vector3(20, 0, -10), Vector3(21.2, 0.42, 0), true)
	var sim := await make_sim(k)
	var told := func(r: Dictionary) -> String: return String(r.by.missed[0].why) if r.by.has("missed") else ""
	# a metre and more beside it, along it: no
	for far: float in [0.95, 1.2]:
		sim.reset(Vector3(0.6 + far, 0, 6.0), F, 6.0)
		sim.push_rest = 9.0
		var r := _watch(sim, 1.5, [[0.05, "pop", true], [0.45, "pop", false], [0.45, "lock", true]])
		check(told.call(r) == "", "%.2f m beside it, not leaning to it: '%s'" % [far, told.call(r)])
	# ... but to who leans to it (and gets no further than that)
	sim.reset(Vector3(0.6 + 1.5, 0, 6.0), F, 6.0)
	sim.push_rest = 9.0
	var r1 := _watch(sim, 1.5, [[0.05, "pop", true], [0.45, "pop", false], [0.45, "lock", true], [0.42, "x", -1.0]])
	check(told.call(r1) == "wide", "leaning to it from 1.5 m: '%s' %s" % [told.call(r1), r1.by.get("missed", [])])
	# LOCK on the way down, half a metre beside it: that is a manual
	sim.reset(Vector3(0.6 + 0.62, 0, 6.0), F, 6.0)
	sim.push_rest = 9.0
	r1 = _watch(sim, 1.5, [[0.05, "pop", true], [0.45, "pop", false], [0.82, "lock", true]])
	check(r1.by.has("manual") and told.call(r1) == "", "a manual beside a ledge: '%s' %s" % [told.call(r1), r1.by.keys()])
	# popped off a ledge, and a manual: nothing about the ledge
	for x: float in [0.75, 0.85, 0.95]:
		sim.reset(Vector3(x, 0, 9.0), F, 6.0, 3)
		sim.push_rest = 9.0
		r1 = _watch(sim, 2.3, [[0.05, "pop", true], [0.45, "pop", false], [0.43, "lock", true], [0.42, "x", -1.0], [0.58, "x", 0.0], [1.05, "pop", true], [1.30, "lock", false], [1.35, "x", 1.0], [1.40, "pop", false], [1.50, "x", 0.0], [1.80, "lock", true]])
		check(r1.by.has("lock"), "no grind to pop out of")
		check(told.call(r1) == "", "off it on purpose, into a manual: '%s'" % told.call(r1))
	# on his way to it, and down before he is there: too early, not too far
	var d := F.rotated(Vector3.UP, deg_to_rad(-25.0))
	var early := 0
	for back: float in [1.3, 1.6, 1.9]:
		sim.reset(Vector3(20, 0, -5.0) - d * (0.45 * 6.0 + 0.62 * 6.0 + back), d, 6.0)
		sim.push_rest = 9.0
		r1 = _watch(sim, 1.5, [[0.05, "pop", true], [0.45, "pop", false], [0.45, "lock", true]])
		early += int(told.call(r1) == "early")
		check(r1.by.has("lock") or told.call(r1) == "early", "%.1f m short of it at 25 degrees: '%s'" % [back, told.call(r1)])
	check(early >= 2, "nobody was too early")


## Who creeps along an edge for half a second has been on it (the rehearsal's 717_r2: 0.6 s at 1.1 m/s, 0.587 m of it: not counted). A touch is none.
func test_a_slow_grind_counts() -> void:
	for c: Array in [[0.587, 0.60, true], [0.40, 0.45, true], [0.65, 0.12, true], [0.45, 0.10, false], [0.2, 0.5, false]]:
		var g := {"stall": false, "len": c[0], "dur": c[1]}
		check(LineScore._grind_counts(g) == c[2], "%.2f m in %.2f s: %s" % [c[0], c[1], not c[2]])


## "Space, then hold L" (the first lesson): LOCK a fifth of a second after the pop, as hands do it, finds what is within an arm's length of his way.
func test_lock_after_the_pop_will_do() -> void:
	var sim := await make_sim(_kit())
	var n := 0
	var got := 0
	var bad := {}
	for what: String in ["ledge", "rail"]:
		for off: float in [0.12, 0.20, 0.28]:
			for sp: float in [4.0, 5.5, 7.0]:
				for hold: float in [0.20, 0.35]:
					for when: float in [0.10, 0.15, 0.20, 0.24]:
						# (a tap has less time than that: what is far to the side of it is far)
						# (and nobody rides with a rail against his legs)
						if off > 0.25 and when > 0.16 or off > 0.18 and when > 0.22 or what == "rail" and off < 0.2:
							continue
						sim.reset(Vector3((0.0 if what == "ledge" else 10.0) - off, 0, 20), F, sp)
						sim.push_rest = 9.0
						var t0 := 6.0 / sp
						# (leaning to it)
						var r := _watch(sim, t0 + 0.9, [[t0 - hold, "pop", true], [t0, "pop", false], [t0 + when - 0.04, "x", 1.0], [t0 + when, "lock", true]])
						n += 1
						got += int(r.by.has("lock"))
						if not r.by.has("lock"):
							bad["%s %.2f m %.1f m/s held %.2f LOCK +%.2f" % [what, off, sp, hold, when]] = r.by.keys()
	info["taken"] = "%d of %d" % [got, n]
	check(got >= int(n * 0.96), "%d of %d: %s" % [got, n, bad])


## The LOCK of a manual is the manual's: rolled off the end of a pad with it, he does not find himself on a kerb (the rehearsal's 1124: "a grind
## begins; nothing new was pressed"). Pressed again it is an edge he asks for.
func test_the_lock_of_a_manual_is_the_manuals() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -90, 60, 60)
	k.box("concrete", Vector3(-3, 0, 0), Vector3(3, 0.35, 20), false)
	k.box("granite", Vector3(0.0, 0, -30), Vector3(1.0, 0.15, -0.6), true)
	var sim := await make_sim(k)
	var n := 0
	var by := {"held": 0, "again": 0}
	for x: float in [-0.06, 0.0, 0.05]:
		for sp: float in [3.0, 4.0, 5.0]:
			for mode: String in ["held", "again"]:
				sim.reset(Vector3(x, 0.35, 4.0), F, sp, 4)
				sim.push_rest = 99.0
				var t_off := (4.0 + 0.19) / sp
				var sc: Array = [[maxf(t_off - 0.6, 0.05), "lock", true]]
				if mode == "again":
					sc.append_array([[t_off + 0.02, "lock", false], [t_off + 0.06, "lock", true]])
				var r := _watch(sim, t_off + 0.7, sc)
				check(r.by.has("manual") and r.bail == "", "no manual to roll off in: %s %s" % [r.by.keys(), r.bail])
				n += 1
				by[mode] += int(r.by.has("lock"))
	info["locks"] = by
	check(by.held == 0, "in a manual with LOCK held: on the kerb %d times" % by.held)
	check(by.again >= 5, "LOCK pressed again: on the kerb only %d times of %d" % [by.again, n / 2])


## A wall `h` high and 0.4 m wide that runs out into the ground over `run` metres (0: it ends as it is), its edges as the level has them: they end
## where the ground beside them is 9 cm below.
func _wall_that_runs_out(k: TestKit, x: float, h: float, run_: float) -> void:
	var z0 := 0.0
	var z1 := -10.0
	var z2 := z1 - run_
	var top := [Vector3(x, h, z0), Vector3(x + 0.4, h, z0), Vector3(x + 0.4, h, z1), Vector3(x, h, z1), Vector3(x + 0.4, 0, z2), Vector3(x, 0, z2)]
	k.quad("granite", top[3], top[2], top[1], top[0])
	if run_ > 0.0:
		k.quad("granite", top[5], top[4], top[2], top[3])
		k.tri("granite", top[3], Vector3(x, 0, z1), top[5])
		k.tri("granite", top[2], top[4], Vector3(x + 0.4, 0, z1))
	else:
		k.quad("granite", top[3], Vector3(x, 0, z1), Vector3(x + 0.4, 0, z1), top[2])
	k.quad("granite", Vector3(x, 0, z0), Vector3(x, 0, z1), top[3], top[0])
	k.quad("granite", Vector3(x + 0.4, 0, z1), Vector3(x + 0.4, 0, z0), top[1], top[2])
	var pts := PackedVector3Array([top[0], top[3]])
	if run_ > 0.0:
		pts.append(top[3] + (Vector3(x, 0, z2) - top[3]) * (1.0 - 0.09 / h))
	k.edges.append({"pts": pts, "kind": "ledge", "surf": "granite", "out": Vector3(-1, 0, 0), "up": Vector3.UP, "width": 0.0, "group": 5})


## An edge that runs out level with the ground is grinded to its last hand's breadth, where the ground has come up to it, and there he comes up off it and is on his wheels
## a moment later, with the speed he has. One that ends in the air is grinded to its last centimetre, and one that goes on is not left. (Until Nov 27 he came up a sixth of
## a second before: the prover's 3,933 "dropped in the middle".)
func test_an_edge_that_runs_out_is_rolled_off() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	_wall_that_runs_out(k, 0.0, 0.60, 2.0)
	_wall_that_runs_out(k, 10.0, 0.60, 1.2)
	_wall_that_runs_out(k, 20.0, 0.45, 0.0)
	k.commit()
	var sim := await make_sim(k)
	var n := 0
	for w: Array in [[0.0, true], [10.0, true], [20.0, false]]:
		for type: Array in [["", 0.0, 0.0], ["nose", 0.0, 1.0], ["back", 0.0, -1.0], ["side", 1.0, 0.0], ["side", -1.0, 0.0]]:
			for sp: float in [3.2, 4.5, 6.5]:
				var P: EdgeSet.Poly = sim.edges.polys[int(w[0]) / 10]
				var h: float = P.pts[0].y
				sim.reset(Vector3(40, 0, 40), F, sp)
				sim.state = SkaterSim.S.AIR
				sim.grounded = false
				sim.pos = Vector3(float(w[0]) - 0.04, h + 0.25, -7.0 + sp * 0.2)
				sim.vel = F * sp + Vector3(0.1, -0.6, 0)
				sim.fwd = F
				sim.up = Vector3.UP
				sim.takeoff_kind = "pop"
				sim.air_t = 0.3
				var at := {"lock": INF, "end": INF, "why": "", "len": 0.0, "v": 0.0, "down": INF, "v2": 0.0, "bad": "", "over": 9.0, "rest": 0.0, "from": 0.0, "seen": Vector3.ZERO, "jump": 0.0}
				var r := _watch(sim, 3.2, [[0.0, "lock", true], [0.0, "x", type[1]], [0.0, "y", type[2]], [0.28, "x", 0.0], [0.28, "y", 0.0]], func(s):
					if s.state == SkaterSim.S.GRIND:
						s.bal = 0.0
						s.bal_v = 0.0
						if at.lock == INF:
							at.lock = s.time
							at.from = s.grind_s
						at.rest = P.length - s.grind_s
						at.v = s.grind_v
					elif at.lock < INF:
						# (LOCK stays down: he comes down into a manual, and keeps it)
						s.bal = 0.0
						s.bal_v = 0.0
						if at.end == INF:
							at.end = s.time
						if s.state == SkaterSim.S.RIDE and at.down == INF:
							at.down = s.time
							at.v2 = s.vel.length()
					if at.lock < INF and s.time - at.lock > 0.15 and s.time - at.end < 0.2:
						at.jump = maxf(at.jump, (s.pos + s.snap_off - at.seen - s.vel * DT).length())
					at.seen = s.pos + s.snap_off)
				var what := "wall %d %s%+d at %.1f" % [int(w[0]), type[0], int(type[1]), sp]
				if at.lock == INF:
					continue
				n += 1
				for e: Dictionary in r.by.get("grind_end", []):
					at.why = e.why
					at.len = e.len
				check(r.bail == "" and r.stumble == "", "%s: %s%s" % [what, r.bail, r.stumble])
				check(at.why == "end", "%s: ended %s" % [what, at.why])
				check(absf(at.len - (P.length - at.from)) < 0.08, "%s: grinded %.2f of %.2f" % [what, at.len, P.length - at.from])
				if w[1]:
					check(at.rest < 0.035 + at.v * DT * 2.0, "%s: left %.2f m before the end" % [what, at.rest])
					check(at.down - at.end > 0.04 and at.down - at.end < 0.35, "%s: on his wheels after %.2f s" % [what, at.down - at.end])
					check(at.jump < 0.030, "%s: the eye is seen to jump %.3f m" % [what, at.jump])
					check(at.v2 > at.v * 0.93, "%s: %.2f of %.2f m/s" % [what, at.v2, at.v])
				else:
					check(at.rest < at.v * 0.04, "%s: left %.2f m before an end in the air" % [what, at.rest])
	check(n > 30, "grinds: %d" % n)
	info["grinds"] = n


## ... with POP held he jumps at the end of it, as everywhere; a pop that comes a moment after the end is the pop it would have been.
func test_a_pop_at_an_edge_that_runs_out() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	_wall_that_runs_out(k, 0.0, 0.60, 2.0)
	_wall_that_runs_out(k, 20.0, 0.45, 0.0)
	k.commit()
	var sim := await make_sim(k)
	var got := {}
	for w: Array in [[0.0, "runs out"], [20.0, "in the air"]]:
		for how: String in ["held, let go before the end", "held, let go at the end", "tapped after it"]:
			var P: EdgeSet.Poly = sim.edges.polys[int(w[0]) / 20]
			var h: float = P.pts[0].y
			sim.reset(Vector3(40, 0, 40), F, 4.5)
			sim.state = SkaterSim.S.AIR
			sim.grounded = false
			sim.pos = Vector3(float(w[0]) - 0.04, h + 0.25, -7.0)
			sim.vel = F * 4.5 + Vector3(0.1, -0.6, 0)
			sim.fwd = F
			sim.up = Vector3.UP
			sim.takeoff_kind = "pop"
			sim.air_t = 0.3
			var inp := SimInput.new()
			inp.lock = true
			var was := {"on": false, "v": 4.5, "left": 99.0, "pop": {}, "end": "", "before": 0.0, "vy": 0.0}
			var past := 0.0
			for i in 300:
				if sim.state == SkaterSim.S.GRIND:
					was.on = true
					sim.bal = 0.0
					sim.bal_v = 0.0
					was.left = P.length - sim.grind_s
					was.v = sim.grind_v
				elif was.on:
					was.left -= was.v * DT
				var t: float = was.left / maxf(was.v, 0.1)
				match how:
					"held, let go before the end":
						inp.pop = was.on and t < 0.40 and t > 0.06
					"held, let go at the end":
						inp.pop = was.on and t < 0.40 and t > -0.01
					"tapped after it":
						inp.pop = was.on and t < 0.0 and t > -0.03
				inp.lock = not was.on
				was.before = sim.vel.y
				sim.tick(inp, DT)
				for e in sim.events:
					if e.e == "pop" and was.on and was.pop.is_empty():
						was.pop = e
						was.vy = sim.vel.y
						was.before = t
					elif e.e == "grind_end":
						was.end = e.why
				sim.events.clear()
				if was.on and t < -0.4:
					break
			var key := "%s: %s" % [w[1], how]
			got[key] = [was.end, snappedf(float(was.pop.get("v", 0.0)), 0.01), snappedf(was.vy, 0.01), snappedf(was.before, 0.01)]
			check(not was.pop.is_empty() and float(was.pop.get("v", 0.0)) > 2.0, "%s: no pop (%s)" % [key, was])
	info["pops"] = got
	for how: String in ["held, let go before the end", "held, let go at the end", "tapped after it"]:
		var a: Array = got["runs out: " + how]
		var b: Array = got["in the air: " + how]
		check(a[1] >= b[1] - 0.15, "%s: %s at an end that runs out, %s at one in the air" % [how, a, b])


## A flight that comes down at the height of an edge (it runs along -z through at.x; `out` is the side in front of it) with the middle of the board `off` in front of it,
## its way at `ang` to the edge and going to it, the stick held. What was moved: in the simulation and, with an animator, as drawn.
func _come_down(sim: SkaterSim, at: Vector3, out: float, off: float, ang: float, sp: float, stick: Vector2, an: RiderAnimator = null) -> Dictionary:
	sim.reset(Vector3(60, 0, 60), F, sp)
	sim.state = SkaterSim.S.AIR
	sim.grounded = false
	var d := F.rotated(Vector3.UP, deg_to_rad(ang * out))
	var t0 := 0.26
	var v0: float = -1.6 + 9.81 * t0
	sim.vel = d * sp + Vector3.UP * v0
	sim.pos = at + Vector3(off * out, 0, 0) - d * sp * t0 - Vector3.UP * (v0 * t0 - 0.5 * 9.81 * t0 * t0)
	sim.fwd = d
	sim.up = Vector3.UP
	sim.takeoff_kind = "roll"
	sim.takeoff_pos = sim.pos
	sim.air_t = 0.3
	if an != null:
		an.teleport()
	var inp := SimInput.new()
	inp.x = stick.x
	inp.y = stick.y
	var r := {"lock": null, "sim": 0.0, "drawn": 0.0, "d": 0.0, "why": ""}
	var was := 0.0
	var v_was := 0.0
	var drawn_was := 0.0
	var drawn_at := 0.0
	var after := 0
	for i in 84:
		inp.lock = i * DT >= t0 - 0.10
		if r.lock == null:
			was = sim.pos.x
			v_was = sim.vel.x
		sim.tick(inp, DT)
		if an != null:
			an.record_tick()
		for e in sim.events:
			if an != null:
				an.on_event(e)
			if e.e == "lock" and r.lock == null:
				r.lock = e
				var own := was + v_was * DT
				r.d = (own - at.x) * out
				r.sim = absf(sim.board_mid().x - own)
				drawn_was = drawn_at + v_was * DT
			elif e.e in ["bail", "land"] and r.lock == null:
				sim.events.clear()
				return r
		sim.events.clear()
		if an != null:
			an.update(DT, 1.0)
			drawn_at = an.board.global_transform.origin.x
		if r.lock != null:
			after += 1
			sim.bal = 0.0
			sim.bal_v = 0.0
			inp.x = 0.0 if after > 3 else inp.x
			inp.y = 0.0 if after > 3 else inp.y
			if an != null and after <= 36:
				# from where it was to where it lies; and on the way there no further than that either, but for the way he was going himself
				var gone := drawn_at - drawn_was
				var own_way := v_was * 0.07
				var past := maxf(gone - maxf(own_way, 0.0), -gone + minf(own_way, 0.0)) if after < 36 else absf(gone)
				if past > r.drawn:
					r.drawn = past
					r.why = "%.3f after %d ticks, own %.3f, sim %.3f" % [gone * out, after, own_way * out, r.sim]
			if after > 36 or an == null:
				return r
	return r


## Never pulled in from a distance (main, Nov 27): what a lock moves the board to the side, from the last tick of its own flight to where it lies on the edge, is 0.12 m at the
## most, however it is eased. A board whose nose or tail crosses the edge further out locks there, as the grind that fits; what fits none misses.
func test_what_a_lock_moves() -> void:
	var sim := await make_sim(_kit())
	var worst := [0.0, ""]
	var rows := {}
	for spot: Array in [["ledge", 0.0, 0.42, -1.0], ["rail", 10.0, 0.525, 1.0], ["rail, other side", 10.0, 0.525, -1.0]]:
		var types := {}
		for ang: float in [0.0, 5.0, 15.0, 30.0, 45.0]:
			for k in 24:
				var off := -0.10 + k * 0.02
				for stick: Vector2 in [Vector2.ZERO, Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					var r := _come_down(sim, Vector3(spot[1], spot[2], 0.0), spot[3], off, ang, 5.0, stick)
					if r.lock == null:
						continue
					types[r.lock.type] = int(types.get(r.lock.type, 0)) + 1
					if r.sim > worst[0]:
						worst = [r.sim, "%s at %.0f degrees, %.2f in front, stick %s: %s" % [spot[0], ang, r.d, stick, r.lock.type]]
					check(absf(float(r.lock.moved) - float(r.sim)) < 0.012, "%s at %.0f, %.2f: says %.3f, is %.3f" % [spot[0], ang, r.d, r.lock.moved, r.sim])
		rows[spot[0]] = types
		# no stick: over the edge is on it, as ever; further out with the nose over it, too
		for ang: float in [0.0, 15.0, 30.0, 45.0]:
			var on := 0
			var n := 0
			for k in 9:
				n += 1
				on += int(_come_down(sim, Vector3(spot[1], spot[2], 0.0), spot[3], -0.06 + k * 0.02, ang, 5.0, Vector2.ZERO).lock != null)
			check(on == n, "%s at %.0f: %d of %d with the board over it" % [spot[0], ang, on, n])
	info["grinds"] = rows
	info["most, m"] = [snappedf(worst[0], 0.001), worst[1]]
	check(worst[0] <= 0.12, "%.3f m: %s" % worst)
	# the slides are still there for who asks for them
	for t: String in ["5050", "50", "nose", "crook", "board", "lip", "noseslide", "tailslide"]:
		check(rows.values().any(func(q): return int(q.get(t, 0)) > 4), "%s: never" % t)


## ... and as it is drawn.
func test_what_a_lock_moves_as_it_is_drawn() -> void:
	var sim := await make_sim(_kit())
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	var worst := {}
	var n := 0
	for spot: Array in [["ledge", 0.0, 0.42, -1.0], ["rail", 10.0, 0.525, 1.0]]:
		for ang: float in [0.0, 15.0, 30.0, 45.0]:
			for k in 12:
				var off := -0.08 + k * 0.04
				for stick: Vector2 in [Vector2.ZERO, Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					if (k + int(ang) / 15 + int(stick.x + stick.y * 3.0 + 4.0)) % 3 != 0:
						continue
					var r := _come_down(sim, Vector3(spot[1], spot[2], 0.0), spot[3], off, ang, 5.0, stick, an)
					if r.lock == null:
						continue
					n += 1
					var w: Array = worst.get(r.lock.type, [0.0, ""])
					if r.drawn > w[0]:
						worst[r.lock.type] = [snappedf(r.drawn, 0.001), "%s at %.0f degrees, %.2f in front, stick %s, %s" % [spot[0], ang, r.d, stick, r.why]]
	info["locks"] = n
	info["most by grind, m"] = worst
	for t: String in worst:
		check(worst[t][0] <= 0.12, "%s: the drawn board moves %.3f m to the side (%s)" % [t, worst[t][0], worst[t][1]])


## Whoever begins for the first time does what the lesson of the edge teaches, from where the first run begins for him and at whatever moment he has read it: leaning to it a fifth
## of a second before he lets go takes an edge at 28 or more of 36 moments, tapping the lean as he lets go at 18 or more (PROMPT: "within ten seconds of pressing start I should have
## landed something"). On the real level. (It asked for a first try with no hand on the stick until Nov 27: that was the weighbridge's end, which brushed him on to the wall.)
func test_the_first_try_is_the_lesson() -> void:
	var lv := Level.new()
	lv.auto_load = false
	lv.visuals = false
	holder.add_child(lv)
	lv.load_level()
	await tree.physics_frame
	await tree.physics_frame
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(holder.get_world_3d()), lv.edges)
	sim.water = lv.meta.get("water", [])
	var s: Dictionary = (lv.meta.spawns as Array).filter(func(x): return x.name == "Headworks")[0]
	var by: Vector3 = (load("res://src/main.gd") as GDScript).get_script_constant_map()["NEARER"]["Headworks"].by
	var got := {}
	for h: String in FirstGrind.HANDS:
		for j: String in ["half", "whole"]:
			var n := 0
			var t0: float = FirstGrind.FROM
			while t0 <= FirstGrind.TO + 0.001:
				n += int(FirstGrind.attempt(sim, Vector3(s.pos[0], s.pos[1], s.pos[2]) + by, t0, FirstGrind.HANDS[h], FirstGrind.JUMPS[j]).t > 0.0)
				t0 += 0.1
			got["%s, %s jump" % [h, j]] = n
			if h != "does not lean":
				var least := 28 if h == "leans 0.2 s before" else 18
				check(n >= least, "%s, %s jump: %d of 36 moments (%d)" % [h, j, n, least])
	info["moments of 36"] = got
	lv.queue_free()
