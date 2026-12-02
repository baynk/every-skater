extends TestCase
## What hands do, second part: what the prover's shaken lines ran into (research/prove/windows/2026-11-25_1448_3ad6d2e.txt).
## Written before the code that answers it.

const F := Vector3(0, 0, -1)


func _watch(sim: SkaterSim, secs: float, script: Array = [], each: Callable = Callable()) -> Dictionary:
	var r := {"bail": "", "stumble": "", "by": {}, "events": []}
	run(sim, secs, script, 120, func(s):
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


## Popping out of any grind or slide is a pop, LOCK held or not.
func test_a_pop_out_of_a_grind_goes_up() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0.0, 0, -30), Vector3(0.8, 0.42, 4), true)
	k.rail("steel", PackedVector3Array([Vector3(20, 0.45, 4), Vector3(20, 0.45, -30)]), 0.025)
	k.box("concrete", Vector3(40.0, 0, -30), Vector3(40.5, 0.42, 4), true)
	# the level's edge lines lie a little inside the corner they belong to
	k.box("granite", Vector3(-20.0, 0, -30), Vector3(-19.2, 0.42, 4), false)
	k.edges.append({"pts": PackedVector3Array([Vector3(-19.99, 0.42, 4), Vector3(-19.99, 0.42, -30)]), "kind": "ledge", "surf": "granite", "out": Vector3(-1, 0, 0), "up": Vector3.UP, "width": 0.0, "group": 0})
	k.edges.append({"pts": PackedVector3Array([Vector3(-19.21, 0.415, 4), Vector3(-19.21, 0.415, -30)]), "kind": "ledge", "surf": "granite", "out": Vector3(1, 0, 0), "up": Vector3.UP, "width": 0.0, "group": 0})
	var sim := await make_sim(k)
	var n := 0
	var kinds := {}
	for what: Array in [["edge line inside the corner", -20.0, -1.0], ["edge line inside and below the corner", -19.2, 1.0], ["ledge", 0.0, -1.0], ["ledge, other side", 0.8, 1.0], ["rail", 20.0, -1.0], ["rail, other side", 20.0, 1.0], ["narrow wall", 40.0, -1.0], ["narrow wall, far edge", 40.5, 1.0]]:
		for stick: Array in [[0.0, 0.0], [1.0, 0.0], [-1.0, 0.0], [0.0, 1.0], [0.0, -1.0], [1.0, -1.0], [-1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
			for lock: bool in [true, false]:
				for j in 7:
					var out: float = what[2]
					sim.reset(Vector3(float(what[1]) + out * 0.35, 0, 9.0), F, 6.0, 7 + j)
					sim.push_rest = 9.0
					var t_out := 1.60 + j * 0.013
					# and to the side he asks for: on to the top of it, off it, or neither
					var to := float(j % 3 - 1)
					var script := [[0.30, "pop", true], [0.62, "pop", false], [0.60, "lock", true], [0.64, "x", stick[0]], [0.64, "y", stick[1]], [1.46, "x", 0.0], [1.46, "y", 0.0],
						[t_out - 0.25, "pop", true], [t_out - 0.06, "x", to * 0.72], [t_out, "pop", false], [t_out - 0.004 if not lock else 9.0, "lock", false]]
					var seen := {"grind": "", "up": -9.0, "at": -1.0}
					var r := _watch(sim, t_out + 0.20, script, func(s):
						if s.state == SkaterSim.S.GRIND:
							seen.grind = s.grind_type
						if seen.at < 0.0 and seen.grind != "" and s.state == SkaterSim.S.AIR and s.takeoff_kind == "pop":
							seen.at = s.time
						if seen.at >= 0.0 and s.time - seen.at > 0.035 and seen.up < -8.0:
							seen.up = s.vel.y)
					if seen.at < 0.0:
						continue
					n += 1
					kinds[seen.grind] = int(kinds.get(seen.grind, 0)) + 1
					check(r.bail == "" and r.stumble == "", "%s, %s, LOCK %s: %s%s" % [what[0], seen.grind, lock, r.bail, r.stumble])
					check(seen.up > 1.3, "%s, %s, LOCK %s, popped after %.3f s: goes up at %.2f m/s after 0.04 s" % [what[0], seen.grind, lock, t_out, seen.up])
	# and off a coping that was come up to from the wall
	var k2 := TestKit.new(holder)
	k2.plane("concrete", -60, 40, 60, 160)
	k2.quarter("smooth", Vector3(0, 0, 90), F, 40.0, 1.8, 84.0, 3.0)
	sim = await make_sim(k2)
	var m := 0
	# (56 and 45 degrees came to it on Nov 27: whom the stick has turned straight up with LOCK held by the time he is there stands on the coping now,
	# and is no grind)
	for deg: float in [50.0, -50.0, 62.0, -62.0, 56.0, -56.0, 45.0, -45.0]:
		for stick: Array in [[0.0, 0.0], [1.0, 0.0], [-1.0, 0.0], [0.0, 1.0], [0.0, -1.0]]:
			for lock: bool in [true, false]:
				for j in 8:
					sim.reset(Vector3(0, 0, 96), Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))), 7.2, 11 + j)
					sim.push_rest = 9.0
					var t_out := 2.30 + j * 0.031
					var seen := {"grind": "", "up": -9.0, "at": -1.0, "end": -1.0}
					var r := _watch(sim, t_out + 0.16, [[0.5, "lock", true], [0.6, "x", stick[0]], [0.6, "y", stick[1]], [1.6, "x", 0.0], [1.6, "y", 0.0], [t_out - 0.25, "pop", true], [t_out, "pop", false], [t_out - 0.004 if not lock else 9.0, "lock", false]], func(s):
						if s.state == SkaterSim.S.GRIND and not s.stall:
							seen.grind = s.grind_type
						if seen.at < 0.0 and seen.grind != "" and s.state == SkaterSim.S.AIR:
							seen.at = s.time if s.takeoff_kind == "pop" else 99.0
						if seen.at >= 0.0 and s.time - seen.at > 0.035 and seen.up < -8.0:
							seen.up = s.vel.y)
					if seen.at < 0.0 or seen.at > 90.0 or seen.up < -8.0:
						continue
					m += 1
					check(seen.up > 1.3 and r.stumble == "", "coping at %.0f degrees, %s, LOCK %s, popped after %.3f s: goes up at %.2f m/s after 0.04 s %s%s" % [deg, seen.grind, lock, t_out, seen.up, r.bail, r.stumble])
	info["pops"] = n
	info["kinds"] = kinds
	info["off the coping"] = m
	check(n > 300, "only %d pops out of grinds" % n)
	check(m > 60, "only %d pops off the coping" % m)


## A flick on the way up a steep wall is never a fall at once: what does not get off the wall is not flipped.
func test_a_flick_on_a_steep_wall_is_no_fall_at_once() -> void:
	var n := 0
	var odd := {}
	for shape: Array in [["quarter 66", 2.0, 66.0, 0.0], ["quarter 84", 2.2, 84.0, 0.0], ["vert", 2.4, 90.0, 0.5], ["bank", 0.0, 50.0, 0.0]]:
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		if shape[1] > 0.0:
			k.quarter("smooth", Vector3(0, 0, -4), F, 30.0, shape[1], shape[2], 8.0, shape[3])
		else:
			k.bank("concrete", Vector3(0, 0, -4), F, 30.0, 1.8, shape[2], 8.0)
		var sim := await make_sim(k)
		for sp: float in [5.0, 6.5, 8.0, 9.5]:
			for deg: float in [0.0, 25.0, -40.0]:
				for i in 26:
					var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
					sim.reset(Vector3(0, 0, 2), d, sp)
					sim.push_rest = 9.0
					var t := 0.45 + i * 0.035
					var pop_t := [-1.0]
					var r := _watch(sim, t + 0.5, [[t, "flip", true], [t + 0.06, "flip", false]], func(s):
						if s.state == SkaterSim.S.AIR and pop_t[0] < 0.0 and s.takeoff_kind == "pop": pop_t[0] = s.time)
					n += 1
					for e in r.events:
						if e.e == "bail" and String(e.why) in ["Board still turning", "Landed before the catch"] and pop_t[0] > 0.0 and float(e.t) - pop_t[0] < 0.14:
							odd[shape[0]] = int(odd.get(shape[0], 0)) + 1
							check(odd[shape[0]] > 3, "%s at %.1f m/s, %.0f deg, FLIP at %.2f s: %s %.3f s after the pop" % [shape[0], sp, deg, t, e.why, float(e.t) - pop_t[0]])
		holder.queue_free()
		holder = Node3D.new()
		tree.root.add_child(holder)
	info["tries"] = n
	info["fell at once"] = odd
	check(odd.is_empty(), "fell at once: %s" % [odd])


## FLIP a little before POP is let go is the same jump with the flick in it, not a jump before its time.
func test_a_flick_before_the_pop_waits_for_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	var go := func(flip_at: float, pop_up: float) -> Dictionary:
		sim.reset(Vector3(0, 0, 20), F, 6.0)
		sim.push_rest = 9.0
		var left := [-1.0]
		var top := [0.0]
		var answered := [-1.0]
		var r := _watch(sim, 2.2, [[0.2, "pop", true], [pop_up, "pop", false], [flip_at - 0.02, "x", 1.0], [flip_at, "flip", true], [flip_at + 0.07, "flip", false], [flip_at + 0.08, "x", 0.0]], func(s):
			top[0] = maxf(top[0], s.pos.y)
			if s.state == SkaterSim.S.AIR and left[0] < 0.0: left[0] = s.time)
		for e in r.events:
			if e.e in ["flick_ready", "pop_start", "flip"] and answered[0] < 0.0 and float(e.t) >= flip_at - 0.001:
				answered[0] = float(e.t) - flip_at
		r["left"] = left[0]
		r["top"] = top[0]
		r["answered"] = answered[0]
		return r
	var plain: Dictionary = go.call(1.0, 0.60)
	for early: float in [0.02, 0.05, 0.08, 0.10, 0.13]:
		var r: Dictionary = go.call(0.60 - early, 0.60)
		near(r.left, plain.left, 0.012, "FLIP %.2f s before POP is let go: left the ground" % early)
		near(r.top, plain.top, 0.03, "FLIP %.2f s before POP is let go: height" % early)
		check(r.by.has("flip") and String(r.by.flip[0].id) == "heelflip" and r.by.pop.size() == 1 and r.bail == "", "FLIP %.2f s before POP is let go: %s %s" % [early, r.by.get("flip", []), r.bail])
		check(r.answered >= 0.0 and r.answered <= 2.0 / 60.0 + 0.001, "FLIP %.2f s before: answered after %.3f s" % [early, r.answered])
	# POP held on: the flick pops by itself, soon enough
	var r2: Dictionary = go.call(0.60, 1.15)          # (kept down past the touchdown it would be loading the next one)
	check(r2.left > 0.0 and r2.left - 0.60 <= 0.15 + 2.0 / 60.0, "FLIP with POP held on: left the ground after %.3f s" % (r2.left - 0.60))
	check(r2.by.has("flip") and r2.by.pop.size() == 1, "FLIP with POP held on: no flip")
	# and without POP it is a pop at once
	sim.reset(Vector3(0, 0, 20), F, 6.0)
	sim.push_rest = 9.0
	var left := [-1.0]
	_watch(sim, 1.6, [[0.5, "flip", true], [0.58, "flip", false]], func(s):
		if s.state == SkaterSim.S.AIR and left[0] < 0.0: left[0] = s.time)
	check(left[0] > 0.0 and left[0] - 0.5 <= 2.0 / 60.0 + 0.01, "FLIP alone: left the ground after %.3f s" % (left[0] - 0.5))


## LOCK let go a moment before the trucks are there still counts; long before, it does not.
func test_lock_let_go_a_little_too_soon() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0.0, 0, -20), Vector3(0.8, 0.42, 4), true)
	var sim := await make_sim(k)
	var play := func(off_at: float) -> Dictionary:
		# (a quarter of a metre to his right: he leans to it)
		sim.reset(Vector3(-0.25, 0, 9.0), F, 6.0)
		sim.push_rest = 9.0
		return _watch(sim, 2.2, [[0.30, "pop", true], [0.62, "pop", false], [0.66, "lock", true], [0.60, "x", 1.0], [0.95, "x", 0.0], [off_at, "lock", false]])
	var held: Dictionary = play.call(9.0)
	check(held.by.has("lock"), "LOCK held: no lock")
	if not held.by.has("lock"):
		return
	var t_lock := float(held.by.lock[0].t)
	for early: float in [0.0, 0.03, 0.06, 0.09]:
		var r: Dictionary = play.call(t_lock - early)
		check(r.by.has("lock") and r.bail == "" and r.stumble == "", "let go %.2f s before contact: %s" % [early, "no lock" if not r.by.has("lock") else r.bail + r.stumble])
	var r3: Dictionary = play.call(t_lock - 0.20)
	check(not r3.by.has("lock") or float(r3.by.lock[0].dist) <= 0.10, "let go 0.20 s before contact: locked from %.3f m" % (float(r3.by.lock[0].dist) if r3.by.has("lock") else 0.0))


## Brought round on the wheels with LOCK held, then balanced on two of them.
func test_lock_held_through_a_slide_is_a_manual() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	var slid := 0
	for key: String in ["left", "right"]:
		for hold: float in [0.20, 0.24, 0.28, 0.32]:
			for nose: bool in [false, true]:
				sim.reset(Vector3(0, 0, 20), F, 6.0)
				sim.push_rest = 9.0
				# (everything after the pop a quarter of a second sooner than it was: the jump takes 0.60 s, not 0.85)
				var r := _watch(sim, 2.35, [[0.2, "pop", true], [0.62, "pop", false], [1.18 - hold, key, true], [1.18, key, false], [1.05, "lock", true], [0.75, "y", 1.0 if nose else 0.0], [1.31, "y", 0.0]])
				if not (r.by.has("land") and r.by.has("slide_end")):
					continue
				slid += 1
				check(r.by.has("manual") and bool(r.by.manual[0].nose) == nose and float(r.by.manual[0].t) < float(r.by.slide_end[0].t) + 0.02, "%s for %.2f s, nose %s: slid round with LOCK held, no manual %s" % [key, hold, nose, r.bail])
	info["slid round"] = slid
	check(slid >= 4, "only %d landings were slid round" % slid)


## A deck whose edge comes down on a bar with LOCK held is on the bar.
func test_the_edge_of_the_deck_locks() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 0.45, 3), Vector3(0, 0.45, -30)]), 0.025)
	k.box("granite", Vector3(20.0, 0, -30), Vector3(20.8, 0.42, 3), true)
	var sim := await make_sim(k)
	var worst := 0.0
	for what: Array in [["rail", 0.0], ["ledge", 20.0]]:
		for i in 25:
			# (a lock moves nobody who does not lean further than 0.12 m since Nov 27, main: the last centimetre of a deck on steel no longer counts, nor a deck that is
			# beside a ledge, not over it)
			var most: float = 0.115 if what[0] == "rail" else 0.10
			var off := -most + i * most / 12.0
			for sp: float in [4.0, 6.5]:
				# over it along it, LOCK so late that there is no time to lean
				sim.reset(Vector3(float(what[1]) + off, 0, 10.0), F, sp)
				sim.push_rest = 9.0
				var t0 := (7.0 - 0.55 * sp) / sp + 0.35
				# (he is down at the bar 0.48 s after the pop, not 0.73 s)
				var r := _watch(sim, t0 + 1.2, [[t0 - 0.45, "pop", true], [t0, "pop", false], [t0 + 0.35, "lock", true]])
				check(r.by.has("lock") and r.bail == "" and r.stumble == "", "%s, %.3f m beside its middle at %.1f m/s: %s" % [what[0], off, sp, "no lock" if r.bail + r.stumble == "" else r.bail + r.stumble])
				if r.by.has("lock"):
					worst = maxf(worst, float(r.by.lock[0].dist))
	info["worst_dist"] = worst
	check(worst <= 0.126, "joined from %.3f m (wood on steel: 0.1025 + 0.025)" % worst)


## LOCK and the stick to it, a fifth of a second before an edge that is a hand's breadth to the side: the feet put the board there. The body is not
## pulled: it goes along no harder than a lean, the rest is told to the animation as the feet's own (feet_kick).
func test_a_late_lock_is_put_there_by_the_feet() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 0.45, 3), Vector3(0, 0.45, -30)]), 0.025)
	var sim := await make_sim(k)
	var got := 0
	var tries := 0
	var worst := [0.0, 0.0]
	for off: float in [0.12, 0.16, 0.20, 0.24]:
		for late: float in [0.17, 0.20, 0.24, 0.29, 0.36]:
			for sg: float in [1.0, -1.0]:
				if off > 0.02 + 0.72 * late:
					continue
				# without LOCK: when would he be there?
				var t0 := 1.0
				sim.reset(Vector3(off * sg, 0, 10.0), F, 6.0)
				sim.push_rest = 9.0
				var t_there := [-1.0]
				_watch(sim, 2.4, [[t0 - 0.4, "pop", true], [t0, "pop", false]], func(s):
					if s.state == SkaterSim.S.AIR and s.vel.y < 0.0 and s.pos.y <= 0.45 and t_there[0] < 0.0: t_there[0] = s.time)
				sim.reset(Vector3(off * sg, 0, 10.0), F, 6.0)
				sim.push_rest = 9.0
				var v0 := [0.0]
				var r := _watch(sim, float(t_there[0]) + 0.3, [[t0 - 0.4, "pop", true], [t0, "pop", false], [float(t_there[0]) - late, "lock", true], [float(t_there[0]) - late, "x", -sg]], func(s):
					if s.state == SkaterSim.S.AIR and s.air_t > 0.16:
						worst[0] = maxf(worst[0], absf(s.vel.x - v0[0]) * 120.0)
						worst[1] = maxf(worst[1], absf(s.vel.x - v0[0] - s.feet_kick.x) * 120.0)
					v0[0] = s.vel.x)
				tries += 1
				got += int(r.by.has("lock"))
				check(r.by.has("lock"), "%.2f m to the side, LOCK %.2f s before: no lock" % [off * sg, late])
	info["locks"] = "%d of %d" % [got, tries]
	info["board m/s2"] = snappedf(worst[0], 0.1)
	info["body m/s2"] = snappedf(worst[1], 0.1)
	check(tries >= 20 and worst[0] <= 14.5, "board put there at %.1f m/s2 (14.5)" % worst[0])
	check(worst[1] <= 7.5, "body went sideways at %.1f m/s2 (7.5, as before)" % worst[1])


## The last moment of a platform, and the tenth of a second after it, are part of the platform.
func test_a_pop_at_the_last_moment_is_the_gap() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("concrete", Vector3(-6, 0, 0), Vector3(6, 1.2, 30), false)
	var sim := await make_sim(k)
	for sp: float in [4.0, 6.0, 8.0]:
		for dt: float in [-0.20, -0.10, -0.04, -0.015, 0.0, 0.03, 0.06, 0.085]:
			var sc := LineScore.new()
			# as the level's boxes are: they end a hand's breadth before the edge does
			sc.setup(sim, {"gaps": [{"name": "The Drop", "pts": 150, "from_box": [[-6, 0.9, 0.06], [6, 2.2, 4.0]], "to_box": [[-6, -0.5, -12], [6, 0.8, -0.5]]}]})
			sc.start(120.0)
			sim.reset(Vector3(0, 1.2, 8.0), F, sp)
			sim.push_rest = 99.0
			var at := 0.0
			# when does he roll off?
			var off := [-1.0]
			run(sim, 4.0, [], 120, func(s):
				if not s.grounded and off[0] < 0.0 and s.pos.z < 0.1: off[0] = s.time
				s.events.clear())
			at = float(off[0]) + dt
			sim.reset(Vector3(0, 1.2, 8.0), F, sp)
			sim.push_rest = 99.0
			var got := [false]
			run(sim, at + 1.6, [[at - 0.3, "pop", true], [at, "pop", false]], 120, func(s):
				for e in s.events:
					sc.on_event(e)
					if e.e == "pop": got[0] = true
				s.events.clear()
				sc.tick(1.0 / 120.0))
			check(got[0] and sc.gaps_landed.has("The Drop"), "%.0f m/s, POP let go %.3f s from the edge: %s" % [sp, dt, "no pop" if not got[0] else "not the gap"])


## POP (or FLIP) let go a moment after the end of a ledge or rail is the pop off its end.
func test_a_pop_just_after_the_end_of_a_grind() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-0.4, 0, -6), Vector3(0.4, 0.42, 4), true)
	k.rail("steel", PackedVector3Array([Vector3(8, 0.55, 4), Vector3(8, 0.55, -6)]), 0.025)
	var sim := await make_sim(k)
	var n := 0
	for what: Array in [["ledge", -0.4, 0.42], ["rail", 8.0, 0.55]]:
		for stick: Array in [[0.0, 0.0], [1.0, 0.0], [0.0, 1.0]]:
			# when does it end by itself?
			var base := [[0.30, "pop", true], [0.66, "pop", false], [0.60, "lock", true], [0.64, "x", stick[0]], [0.64, "y", stick[1]], [1.3, "x", 0.0], [1.3, "y", 0.0]]
			sim.reset(Vector3(what[1], 0, 10.0), F, 6.5)
			sim.push_rest = 9.0
			var free := _watch(sim, 4.0, base, func(_s): pass)
			if not free.by.has("grind_end") or free.by.grind_end[0].why != "end":
				continue
			var t_end: float = free.by.grind_end[0].t
			for late: float in [0.0, 0.02, 0.05, 0.08]:
				for flip: bool in [false, true]:
					sim.reset(Vector3(what[1], 0, 10.0), F, 6.5)
					sim.push_rest = 9.0
					var script := base.duplicate()
					if flip:
						script.append_array([[t_end + late, "flip", true], [t_end + late + 0.07, "flip", false]])
					else:
						script.append_array([[t_end - 0.4, "pop", true], [t_end + late, "pop", false]])
					var top := [0.0]
					var r := _watch(sim, t_end + 1.2, script, func(s):
						if s.time > t_end + 0.02: top[0] = maxf(top[0], s.pos.y - float(what[2])))
					n += 1
					# (it was a whole new jump however late it came: Ryan, "he also seems to float in the air a little bit too long at times".
					# A tail that has left has the less to hit the longer it has: 0.18 m to begin with, at 0.08 s at least a pop, and caught.)
					check(top[0] > (0.18 if late < 0.03 else (0.10 if late < 0.06 else -0.06)) and r.by.has("pop") and r.bail == "" and r.stumble == "", "%s, stick %s, %s %.2f s after its end: %.2f m above it %s%s" % [what[0], stick, "FLIP" if flip else "POP let go", late, top[0], r.bail, r.stumble])
					check(not flip or r.by.has("catch"), "%s, FLIP %.2f s after its end: caught" % [what[0], late])
	info["pops"] = n
	check(n >= 32, "only %d" % n)


## Hands are a tenth of a second out: a jump held for 0.2 s is nearly the jump held for 0.3 s. A tap is still a small one.
func test_a_shorter_hold_is_nearly_the_same_jump() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	var tops := {}
	for hold: float in [0.05, 0.10, 0.20, 0.30, 0.45]:
		sim.reset(Vector3(0, 0, 20), F, 6.0)
		sim.push_rest = 9.0
		var top := [0.0]
		_watch(sim, 2.0, [[0.3, "pop", true], [0.3 + hold, "pop", false]], func(s): top[0] = maxf(top[0], s.pos.y))
		tops[hold] = snappedf(top[0], 0.001)
	info["height by hold"] = tops
	check(float(tops[0.30]) - float(tops[0.20]) <= 0.10, "0.2 s held is %.2f m, 0.3 s %.2f m" % [tops[0.20], tops[0.30]])
	check(float(tops[0.05]) < 0.62 * float(tops[0.45]), "a tap is %.2f m, the whole jump %.2f m" % [tops[0.05], tops[0.45]])


## POP held into a ledge he can jump is a jump at the last moment it can be one, not a slam: late hands are no fall. What is too
## high is not jumped, and whoever turns along it in time is not made to jump.
func test_pop_held_too_long_is_still_a_jump() -> void:
	var n := 0
	var early := 0.0
	var X := 0.0
	for h: float in [0.18, 0.30, 0.42, 0.55]:
		X += 40.0
		var k := TestKit.new(holder)
		k.plane("concrete", X - 19, -60, X + 19, 60)
		k.box("granite", Vector3(X - 8, 0, -6), Vector3(X + 8, h, 0), true)
		var sim := await make_sim(k)
		for v: float in [3.6, 5.0, 6.5, 8.0]:
			for deg: float in [0.0, 20.0, -35.0]:
				for late: float in [0.02, 0.06, 0.10, 0.30]:
					# held from well before it; let go `late` after the moment it would still have been a jump
					var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
					sim.reset(Vector3(X, 0, 0) - d * 5.0, d, v)
					sim.push_rest = 9.0
					var at := [-1.0, 0.0]
					var t_up := (5.0 - 0.30) / v - 0.16 + late
					var r := _watch(sim, 5.0 / v + 0.5, [[0.1, "pop", true], [t_up, "pop", false]], func(s):
						if s.state == SkaterSim.S.AIR and at[0] < 0.0 and s.takeoff_kind == "pop":
							at[0] = s.time
							at[1] = s.pos.z)
					n += 1
					# (a low one is hopped over as it is without POP)
					check((at[0] > 0.0 or h < 0.19 and r.by.has("hop")) and r.bail == "" and r.stumble == "", "%.2f m, %.1f m/s at %.0f degrees, let go %.2f s late: popped %.2f m before it, %s%s" % [h, v, deg, late, at[1], r.bail, r.stumble])
					if late >= 0.30:
						early = maxf(early, float(at[1]) / (v * cos(deg_to_rad(deg))))
		holder.queue_free()
		holder = Node3D.new()
		tree.root.add_child(holder)
	info["runs"] = n
	info["earliest before it, s"] = snappedf(early, 0.001)
	check(early < 0.30, "popped %.2f s before it" % early)
	# too high; and along it
	var k2 := TestKit.new(holder)
	k2.plane("concrete", -60, -60, 60, 60)
	k2.box("granite", Vector3(-8, 0, -6), Vector3(8, 1.6, 0), false)
	k2.box("granite", Vector3(20, 0, -30), Vector3(21, 0.42, 30), true)
	var sim2 := await make_sim(k2)
	sim2.reset(Vector3(0, 0, 4), F, 6.0)
	sim2.push_rest = 9.0
	var rr := _watch(sim2, 0.60, [[0.1, "pop", true]], func(_s): pass)
	check(not rr.by.has("pop"), "a wall of 1.6 m is not jumped at")
	sim2.reset(Vector3(19.5, 0, 10), Vector3(0.12, 0, -1).normalized(), 6.0)
	sim2.push_rest = 9.0
	rr = _watch(sim2, 1.2, [[0.1, "pop", true]], func(_s): pass)
	check(not rr.by.has("pop"), "along a ledge he is not made to jump")
