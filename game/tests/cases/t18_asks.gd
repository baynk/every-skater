extends TestCase
## What is pressed can fail, what is not pressed does not happen (the first critic, rounds/01/critic/verdict.md, section 6):
## locks, hops and turns nobody asked for; flicks, grabs and spins that could not be missed; a wallride that never came.
## Written before the code that answers it.

const F := Vector3(0, 0, -1)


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


## Trucks that come down on an edge with LOCK up do not lock by themselves.
func test_no_lock_without_lock() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-0.6, 0, -40), Vector3(0.6, 0.42, 10), true)
	k.rail("steel", PackedVector3Array([Vector3(20, 0.45, 10), Vector3(20, 0.45, -40)]), 0.025, false)
	k.box("granite", Vector3(40, 0, -40), Vector3(46, 0.16, 10), true)
	var sim := await make_sim(k)
	var n := 0
	for at: Array in [["ledge", 0.6], ["rail", 20.0], ["pad", 40.0]]:
		for off: float in [-0.10, -0.05, 0.0, 0.05, 0.10]:
			for deg: float in [-10.0, 0.0, 10.0]:
				var a := deg_to_rad(deg)
				var d := Vector3(sin(a), 0, -cos(a))
				sim.reset(Vector3(at[1] + off, 0, 4.0) - d * 4.5, d, 6.0)
				if absf(sim.pos.x - at[1]) < 0.75 and sim.pos.z < 10.0 and at[0] != "rail":
					sim.reset(Vector3(at[1] + off, 0, 12.5), d, 6.0)
				sim.push_rest = 9.0
				var r := _watch(sim, 2.0, [[0.05, "pop", true], [0.45, "pop", false]])
				n += 1
				check(not r.by.has("lock"), "%s, %.2f m off, %.0f deg: locked with no key down" % [at[0], off, deg])
	info["tries"] = n


## A kerb is hopped by whoever crouches for it, walked up by whoever is slow, and trips whoever just rides at it.
func test_a_kerb_trips_whoever_rides_at_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 40)
	for i in 4:
		var h: float = [0.04, 0.08, 0.15, 0.185][i]
		k.box("granite", Vector3(-20 + i * 10, -1, -20), Vector3(-11 + i * 10, h, 0), false)
	var sim := await make_sim(k)
	for i in 4:
		var h: float = [0.04, 0.08, 0.15, 0.185][i]
		for v: float in [1.6, 3.4, 4.4, 6.5]:
			for crouched: bool in [false, true]:
				sim.reset(Vector3(-15.5 + i * 10, 0, 4), F, v)
				sim.push_rest = 99.0
				var r := _watch(sim, 4.0, [[0.0, "pop", true]] if crouched else [])
				var up_there: bool = sim.pos.y > h * 0.7 and sim.pos.z < -0.4
				var what := "%.3f m at %.1f m/s%s: bail '%s' stumble '%s' at %s" % [h, v, " crouched" if crouched else "", r.bail, r.stumble, sim.pos]
				if h <= 0.05 or crouched or v < 2.4:
					check(r.bail == "" and r.stumble == "", "should be ridden up: " + what)
					check(up_there or v < 2.4, "should be up there: " + what)
				elif v < 5.0:
					check(r.bail == "" and r.stumble != "", "should be a stumble: " + what)
				else:
					check(r.bail != "", "should be a fall: " + what)


## ... also at a slant, where only a part of the speed is against it: along it, off balance or down, but never up on it unasked.
func test_a_kerb_at_a_slant_is_no_lift() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 40)
	for i in 3:
		var h: float = [0.08, 0.15, 0.185][i]
		k.box("granite", Vector3(-90, -1, -20 + i * 200), Vector3(90, h, 0 + i * 200), false)
		k.plane("concrete", -90, 0 + i * 200, 90, 40 + i * 200)
	var sim := await make_sim(k)
	var n := 0
	var ends := {}
	for i in 3:
		for deg: float in [0.0, 30.0, 45.0, 60.0, 70.0, 75.0, 80.0, 85.0]:
			for v: float in [3.2, 4.4, 5.5, 8.0]:
				for push: bool in [false, true]:
					for off: float in [0.0, 0.13, 0.31]:
						var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
						sim.reset(Vector3(off, 0, i * 200) - d * 3.0 - Vector3(0, 0, 0.3 * d.z), d, v)
						if not push:
							sim.push_rest = 99.0
						# (tripped and slow he may step up it, at a walk)
						var sp := [v, 0.0]
						var r := _watch(sim, 2.2, [[0.0, "push", true]] if push else [], func(s):
							if s.state == SkaterSim.S.AIR and s.takeoff_kind == "hop": sp[1] = maxf(sp[1], sp[0])
							else: sp[0] = s.vel.length())
						n += 1
						var what := "%.3f m, %.0f degrees off straight, %.1f m/s%s" % [[0.08, 0.15, 0.185][i], deg, v, ", pushing" if push else ""]
						check(sp[1] < 2.7, "hopped up on it unasked at %.1f m/s: %s" % [sp[1], what])
						var e: String = "down" if r.bail != "" else ("off balance" if r.stumble != "" else "along it")
						ends[e] = int(ends.get(e, 0)) + 1
						if r.bail == "" and r.stumble == "" and not r.by.has("hop"):
							check(sim.pos.y < 0.03, "up on it unasked: %s at %s" % [what, sim.pos])
	info["tries"] = n
	info["ends"] = ends


## POP down, or let go a moment before the wheels are there, or held since before the last stumble: he meant to go up it.
func test_a_kerb_is_hopped_by_whoever_has_pop_down() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 60)
	k.box("granite", Vector3(-20, -1, -20), Vector3(20, 0.15, 0), false)
	# two kerbs, three metres apart
	k.plane("concrete", 40, -20, 60, 60)
	k.box("granite", Vector3(40, 0, 7.6), Vector3(60, 0.15, 8.0), false)
	k.box("granite", Vector3(40, 0, 2.0), Vector3(60, 0.15, 4.4), false)
	var sim := await make_sim(k)
	for v: float in [4.0, 6.0]:
		# when do the wheels meet it?
		sim.reset(Vector3(0, 0, 4), F, v)
		sim.push_rest = 99.0
		var t0 := [-1.0]
		_watch(sim, 2.0, [], func(s):
			if t0[0] < 0.0 and (s.state == SkaterSim.S.BAIL or s.stumble_t > 0.0): t0[0] = s.time)
		for early: float in [-0.10, 0.0, 0.008, 0.017, 0.025, 0.05]:
			sim.reset(Vector3(0, 0, 4), F, v)
			sim.push_rest = 99.0
			var r := _watch(sim, 2.0, [[0.02, "pop", true], [float(t0[0]) - early, "pop", false]])
			check(r.bail == "" and r.stumble == "", "%.1f m/s, POP let go %.3f s before it: %s%s" % [v, early, r.bail, r.stumble])
			check(r.by.get("pop", []).size() + r.by.get("hop", []).size() == 1, "%.1f m/s, POP let go %.3f s before it: one hop or one jump, not %s" % [v, early, r.by.keys()])
	# knocked off balance on the way, he holds POP from somewhere in the stumble: he goes over the kerb
	for after: float in [0.05, 0.2, 0.4, 0.5]:
		sim.reset(Vector3(0, 0, 6), F, 6.5)
		sim.push_rest = 99.0
		var told := [false]
		var r := _watch(sim, 3.0, [[0.2 + after, "pop", true]], func(s):
			if not told[0] and s.time > 0.2:
				told[0] = true
				s._stumble("test"))
		check(r.by.get("stumble", []).size() == 1 and r.bail == "" and r.by.has("hop"), "POP held %.2f s after the trip: %s" % [after, [r.by.get("stumble", []).size(), r.bail, r.by.keys()]])


## Riding at a post off its middle, he does not come round it without noticing: wherever he meets it, from whatever side.
func test_a_post_is_felt() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	_post(k, Vector3(0, 0, 0), 0.10, 3.0)
	_post(k, Vector3(30, 0, 0), 0.16, 3.0)
	var sim := await make_sim(k)
	var worst := 0.0
	var n := 0
	for px: float in [0.0, 30.0]:
		for j in range(-15, 16):
			for deg: float in [0.0, 7.0, 15.0, 22.5, 35.0]:
				for v: float in [3.5, 5.0, 6.5]:
					var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
					var a := _turned(sim, Vector3(px, 0, 0) + d.cross(Vector3.UP) * (0.02 * j) - d * 3.0, d, v, 3.0 / v + 0.7)
					n += 1
					worst = maxf(worst, a)
					check(a < 28.0, "post at %.0f, %.2f m off its middle, heading %.1f at %.1f m/s: turned %.0f degrees without a flinch" % [px, 0.02 * j, deg, v, a])
	info["tries"] = n
	info["worst"] = snappedf(worst, 0.1)


## The same at a low block, the end of a ledge, the free corner of a wall and a round pier.
func test_blocks_ends_corners_and_piers_are_felt() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-0.6, 0, -0.6), Vector3(0.6, 0.42, 0.6), false)
	k.box("granite", Vector3(29.8, 0, -12), Vector3(30.2, 0.42, 0), false)
	k.box("brick", Vector3(60, 0, -12), Vector3(61, 3, 0), false)
	_post(k, Vector3(-30, 0, 0), 0.5, 3.0)
	var sim := await make_sim(k)
	var worst := {}
	var n := 0
	for what: Array in [["block", Vector3(0, 0, 0), 0.9, 0.42], ["ledge end", Vector3(30, 0, 0), 0.6, 0.30], ["wall corner", Vector3(60, 0, 0), 0.6, 0.30], ["pier", Vector3(-30, 0, 0), 0.9, 0.5]]:
		# (at the corner of a wall every centimetre: it is met by a hand's breadth of the board)
		var steps := int(float(what[2]) / 0.01) if what[0] == "wall corner" else 15
		for deg: float in [0.0, 7.0, 15.0, 22.5, 35.0]:
			for j in range(-steps, steps + 1):
				for v: float in [3.5, 5.0, 6.5]:
					var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
					var a := _turned(sim, (what[1] as Vector3) + d.cross(Vector3.UP) * (float(what[2]) * j / steps) - d * 3.0, d, v, 3.0 / v + 0.7)
					n += 1
					worst[what[0]] = maxf(float(worst.get(what[0], 0.0)), a)
					check(a < 33.0, "%s, %.2f m off its middle, heading %.1f at %.1f m/s: turned %.0f degrees without a flinch" % [what[0], float(what[2]) * j / steps, deg, v, a])
	info["tries"] = n
	info["worst"] = worst


## How far he has been turned when it is over, or 0 if he fell or stumbled.
func _turned(sim: SkaterSim, at: Vector3, d: Vector3, v: float, secs: float) -> float:
	sim.reset(at, d, v)
	sim.push_rest = 9.0
	var r := _watch(sim, secs)
	if r.bail != "" or r.stumble != "" or sim.vel.length() < 0.5:
		return 0.0
	return rad_to_deg(Vector3(sim.vel.x, 0, sim.vel.z).angle_to(d))


func _post(k: TestKit, at: Vector3, r: float, h: float) -> void:
	for i in 16:
		var a := TAU * i / 16.0
		var b := TAU * (i + 1) / 16.0
		var p := at + Vector3(cos(a), 0, sin(a)) * r
		var q := at + Vector3(cos(b), 0, sin(b)) * r
		k.quad("steel", p, p + Vector3(0, h, 0), q + Vector3(0, h, 0), q)


## A flick with time for it is caught, one without is landed on a turning board, and nothing jumps by itself afterwards.
func test_a_flick_too_late_is_a_fall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var sim := await make_sim(k)
	for dir: Array in [[0.0, 0.0], [1.0, 0.0], [0.0, -1.0], [-1.0, -1.0], [-1.0, 1.0]]:
		# how long is this air?
		sim.reset(Vector3(0, 0, 20), F, 5.0)
		sim.push_rest = 9.0
		var up0 := [-1.0, -1.0]
		_watch(sim, 2.4, [[0.4, "pop", true], [0.8, "pop", false]], func(s):
			if s.state == SkaterSim.S.AIR and up0[0] < 0.0: up0[0] = s.time
			if s.state == SkaterSim.S.RIDE and up0[0] > 0.0 and up0[1] < 0.0: up0[1] = s.time)
		var down: float = up0[1]
		var dur: float = SkaterSim.FLIPS[SkaterSim.flick_for(dir[0], dir[1])].dur
		for before: float in [0.45, 0.35, 0.28, 0.16, 0.12, 0.08, 0.03]:
			var t := down - before
			sim.reset(Vector3(0, 0, 20), F, 5.0)
			sim.push_rest = 9.0
			var r := _watch(sim, 3.0, [[0.4, "pop", true], [0.8, "pop", false], [t - 0.02, "x", dir[0]], [t - 0.02, "y", dir[1]], [t, "flip", true], [t + 0.04, "flip", false], [t + 0.06, "x", 0.0], [t + 0.06, "y", 0.0]])
			var pops: int = r.by.pop.size() if r.by.has("pop") else 0
			var what := "%s %.2f s before the ground: bail '%s', %d pops" % [SkaterSim.flick_for(dir[0], dir[1]), before, r.bail, pops]
			check(pops <= 1, "jumped by itself: " + what)
			if before >= dur / SkaterSim.FLICK_MAX + 0.04:
				check(r.bail == "", "there was time: " + what)
			elif before <= dur / SkaterSim.FLICK_MAX * 0.70 and before >= 0.08:
				check(r.bail != "", "there was no time: " + what)
			# (and whatever the simulation thinks a flick takes: a tenth of a second is too late for any, a third is enough for the plain one)
			if before <= 0.12 and before >= 0.08:
				check(r.bail != "", "a tenth of a second before the ground is too late: " + what)
			if dir[0] == 0.0 and dir[1] == 0.0 and before >= 0.28:
				check(r.bail == "" and r.by.has("catch"), "a kickflip with %.2f s: %s" % [before, what])
			elif before < 0.06:
				check(r.bail == "", "the foot had not even moved: " + what)


## A hand still on the board at the landing: sketchy from a hop, a fall from an air.
func test_a_grab_is_let_go_before_the_ground() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("concrete", Vector3(20, 0, -10), Vector3(30, 2.0, 40), false)
	var sim := await make_sim(k)
	for high: bool in [false, true]:
		var x := 25.0 if high else 0.0
		for let_go: float in [0.30, 0.16, 0.06, -0.3]:
			# find the landing first
			sim.reset(Vector3(x, 2.0 if high else 0.0, 0 if high else 20), F, 6.0)
			sim.push_rest = 9.0
			var t0 := 1.45 if high else 0.6
			var up0 := [-1.0, -1.0]
			_watch(sim, 4.0, [[t0 - 0.4, "pop", true], [t0, "pop", false]], func(s):
				if s.state == SkaterSim.S.AIR and up0[0] < 0.0: up0[0] = s.time
				if s.state == SkaterSim.S.RIDE and up0[0] > 0.0 and up0[1] < 0.0: up0[1] = s.time)
			var down: float = up0[1]
			sim.reset(Vector3(x, 2.0 if high else 0.0, 0 if high else 20), F, 6.0)
			sim.push_rest = 9.0
			var r := _watch(sim, 4.0, [[t0 - 0.4, "pop", true], [t0, "pop", false], [t0 + 0.10, "grab", true], [down - let_go, "grab", false]])
			var what := "%s, let go %.2f s before the ground: bail '%s' quality %s" % ["from 2 m" if high else "flat", let_go, r.bail, r.by.land[0].quality if r.by.has("land") else "-"]
			check(r.by.has("grab"), "no grab at all: " + what)
			if let_go >= 0.06:
				check(r.bail == "" and r.by.has("land") and int(r.by.land[0].quality) == 2, "let go in time: " + what)
			elif high:
				check(r.bail != "", "still holding it: " + what)
			else:
				check(r.bail == "" and r.by.has("land") and int(r.by.land[0].quality) == 0, "still holding it: " + what)


## A spin is stopped by whoever spins: near the way on it is brought round, square across it is a fall, also with TURN still down.
func test_spins_can_be_missed() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	var sim := await make_sim(k)
	var rows := {}
	for key: String in ["left", "right"]:
		var falls := 0
		var lands := 0
		for i in 25:
			var held: float = 0.06 + 0.02 * i
			sim.reset(Vector3(0, 0, 20), F, 5.0)
			sim.push_rest = 9.0
			var r := _watch(sim, 2.4, [[0.10, "pop", true], [0.56, "pop", false], [0.60, key, true], [0.60 + held, key, false]])
			rows["%s %.2f" % [key, held]] = "%s%s %.0f q%d" % [r.bail, r.stumble, float(r.by.land[0].spin) if r.by.has("land") else 0.0, int(r.by.land[0].quality) if r.by.has("land") else -1]
			if r.bail != "":
				falls += 1
			else:
				lands += 1
		check(falls >= 2, "%s: every spin of %d is landed whenever it is let go" % [key, falls + lands])
		check(lands >= 14, "%s: only %d of %d spins are landed" % [key, lands, falls + lands])
		# held to the ground, square across it: a fall
		var crosses := 0
		var caught := 0
		for pw: float in [0.10, 0.2, 0.3, 0.46]:
			for start: float in [0.58, 0.64, 0.70, 0.76]:
				sim.reset(Vector3(0, 0, 20), F, 5.0)
				sim.push_rest = 9.0
				var e0 := [0.0]
				var r := _watch(sim, 2.4, [[0.56 - pw, "pop", true], [0.56, "pop", false], [start, key, true]], func(s):
					if s.state == SkaterSim.S.AIR: e0[0] = s.spin_total)
				var off := absf(fposmod(absf(e0[0]), 180.0))
				off = minf(off, 180.0 - off)
				if off > 62.0:
					crosses += 1
					if r.bail == "":
						caught += 1
		check(crosses > 2, "%s: the test came down across only %d times" % [key, crosses])
		check(caught == 0, "%s: %d of %d spins held to the ground and come down square across were landed" % [key, caught, crosses])
	info["spins"] = rows


## TURN and POP pressed together are a spin that is wound up, whichever of the two went down first by the breadth of a hand (seen by who
## wrote the lessons, November 26: TURN a hundredth of a second early began a slide, and nothing was wound up). A slide that is a slide
## stays one.
func test_turn_and_pop_together_wind_up() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	var sim := await make_sim(k)
	var rows := {}
	for key: String in ["left", "right"]:
		for hold: float in [0.25, 0.40]:
			for early: float in [0.20, 0.15, 0.10, 0.06, 0.03, 0.01, 0.0, -0.05, 0.45]:
				sim.reset(Vector3(0, 0, 30), F, 5.5)
				sim.push_rest = 9.0
				var w := [0.0, 0.0, 0.0, 0.0, false]
				var r := _watch(sim, 2.8, [[0.6 - early, key, true], [0.6, "pop", true], [0.6 + hold, "pop", false]], func(s):
					if s.state == SkaterSim.S.AIR:
						w[0] = maxf(w[0], s.spin_wound)
						if not w[4]:
							w[4] = true
							w[3] = w[1]
					elif not w[4]:
						w[2] = maxf(w[2], absf(s.slide_yaw - w[1]))
						w[1] = s.slide_yaw)
				var spin: float = absf(float(r.by.land[0].spin)) if r.by.has("land") else 0.0
				var what := "%s %.2f s before POP, POP held %.2f s" % [key, early, hold]
				rows[what] = "%s %.0f wound %.1f" % [r.bail, spin, w[0]]
				check(w[2] < 12.0, "%s: the board turns %.0f degrees in a tick" % [what, w[2]])
				if early > 0.3:
					check(w[0] == 0.0, "%s: a slide of %.2f s is taken for winding up" % [what, early])
					continue
				check(w[0] > 0.9, "%s: wound up %.1f" % [what, w[0]])
				check(absf(w[3]) < 9.0, "%s: the board is still %.0f degrees across at the pop" % [what, w[3]])
				check(r.bail == "" and spin > 340.0 and spin < 385.0, "%s: %s at %.0f degrees" % [what, r.bail, spin])
	info["rows"] = rows


## Nobody grinds or balances for long with no hands at all; with hands he does.
func test_balance_asks_for_hands() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -200, 90, 90)
	k.box("granite", Vector3(-0.3, 0, -190), Vector3(0.3, 0.42, 0), true)
	var sim := await make_sim(k)
	for hands: bool in [false, true]:
		var durs: Array = []
		var mans: Array = []
		for seed in 12:
			sim.reset(Vector3(0.62, 0, 4.0), F, 8.5, 100 + seed)
			sim.push_rest = 99.0
			var on := [-1.0, -1.0]
			# (leaning to it)
			_steer(sim, 7.0, [[0.05, "pop", true], [0.50, "pop", false], [0.52, "x", -1.0], [0.70, "x", 0.0], [0.56, "lock", true]], hands, func(s):
				if s.state == SkaterSim.S.GRIND:
					if s.grind_v < 5.5: s.grind_v = 5.5
					if on[0] < 0.0: on[0] = s.time
					on[1] = s.time)
			durs.append(on[1] - on[0] if on[0] > 0.0 else 0.0)
			sim.reset(Vector3(30.0, 0, 60.0), F, 6.0, 300 + seed)
			sim.push_rest = 99.0
			var mo := [-1.0, -1.0]
			_steer(sim, 7.0, [[0.2, "lock", true]], hands, func(s):
				if s.manual != 0:
					if s.vel.length() < 4.0: s.vel = s.vel.normalized() * 4.0
					if mo[0] < 0.0: mo[0] = s.time
					if mo[1] < 0.0 or s.time - mo[1] < 0.05: mo[1] = s.time)
			mans.append(mo[1] - mo[0] if mo[0] > 0.0 else 0.0)
		durs.sort()
		mans.sort()
		info["grind, hands %s" % hands] = durs.map(func(x): return snappedf(x, 0.1))
		info["manual, hands %s" % hands] = mans.map(func(x): return snappedf(x, 0.1))
		if hands:
			check(durs[3] > 4.0, "with hands a grind lasts (%.1f s for the third shortest of twelve)" % durs[3])
			check(mans[3] > 3.0, "with hands a manual lasts (%.1f s for the third shortest of twelve)" % mans[3])
		else:
			between(durs[6], 1.3, 2.6, "a grind with no hands, middle of twelve")
			check(durs[0] > 0.9, "no grind is thrown off before anybody could answer (%.1f s)" % durs[0])
			check(durs[11] <= 3.2, "no grind goes on and on with no hands (%.1f s)" % durs[11])
			# (the critic: an L held with no hand on the balance loses a manual within a second and a half)
			check(mans[0] >= 0.75 and mans[11] <= 1.5, "a manual with no hands lasts %.2f to %.2f s" % [mans[0], mans[11]])


## Runs with the balance held as a person sees and answers it (a sixth of a second late), or not at all.
func _steer(sim: SkaterSim, secs: float, script: Array, hands: bool, each: Callable) -> void:
	var inp := SimInput.new()
	var late: Array = []
	var k := 0
	script.sort_custom(func(a, b): return a[0] < b[0])
	for f in int(secs * 60.0):
		while k < script.size() and script[k][0] <= f / 60.0 + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		late.append([sim.bal, sim.bal_v])
		var q: Array = late[maxi(0, late.size() - 10)]
		var c := -clampf(2.4 * float(q[0]) + 1.2 * float(q[1]), -1.0, 1.0)
		c = 0.0 if absf(c) < 0.25 else signf(c)
		inp.x = c if hands and sim.state == SkaterSim.S.GRIND else (inp.x if sim.state == SkaterSim.S.AIR else 0.0)
		inp.y = -c * (1.0 if sim.manual == 1 else -1.0) if hands and sim.manual != 0 else 0.0
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			sim.events.clear()
			each.call(sim)


## A flight of stairs is not ridden down standing up: five of them and he is off balance, nine and he is off the board, unless he is
## fast enough to fly over all of them.
func test_a_long_flight_throws_him() -> void:
	for n: int in [5, 7, 9, 12, 17]:
		var k := TestKit.new(holder)
		k.plane("concrete", -20, 0, 20, 40, n * 0.16)
		k.stairs("granite", Vector3(0, n * 0.16, 0), F, 8, n, 0.16, 0.34)
		k.plane("concrete", -20, -80, 20, -(n - 1) * 0.34, 0.0)
		var sim := await make_sim(k)
		for sp: float in [1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0, 6.0]:
			for back: float in [3.0, 3.11, 3.23]:
				sim.reset(Vector3(0, n * 0.16, back), F, sp)
				sim.push_rest = 9.0
				var r := _watch(sim, 8.0)
				info["%d at %.1f" % [n, sp]] = "%s / %s, %d steps" % [r.stumble, r.bail, r.by.get("step", []).size()]
				# (over all of it in one flight, from the first edge to the ground)
				if not r.by.has("step") and r.bail == "":
					check(sp * sqrt(2.0 * n * 0.16 / 9.81) > (n - 1) * 0.34 - 0.30, "%d stairs at %.1f m/s and not one of them felt" % [n, sp])
					continue
				if n >= 9:
					check(r.bail != "", "%d stairs at %.1f m/s ridden down on his feet (%s, %d steps)" % [n, sp, r.stumble, r.by.get("step", []).size()])
				elif sp <= 2.5:
					# (five of them have four treads: faster than that he drops past some of them into the open)
					check(r.bail != "" or r.stumble != "", "%d stairs at %.1f m/s and not off balance (%d steps)" % [n, sp, r.by.get("step", []).size()])
		k.root.queue_free()
		await tree.physics_frame


## The card says: LOCK as you pop, at a wall you ride it. Most honest tries do.
func test_a_wallride_comes_when_asked() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("brick", Vector3(-60, 0, -10.4), Vector3(60, 4, -10), false)
	var sim := await make_sim(k)
	var rows := {}
	var ok := 0
	var all := 0
	for deg: float in [15.0, 25.0, 35.0, 45.0, 60.0]:
		for sp: float in [4.5, 6.0, 7.0]:
			for dist: float in [0.6, 1.1, 1.7, 2.3]:
				for late: float in [0.0, 0.15, 0.30]:
					# he pops `dist` metres from the wall (along his way) and has LOCK down from then or a little later
					var a := deg_to_rad(90.0 - deg)
					var d := Vector3(sin(a), 0, -cos(a))
					var at := Vector3(-10, 0, -10 + dist * sin(deg_to_rad(deg)) + 0.12)
					sim.reset(at - d * 3.0, d, sp)
					sim.push_rest = 9.0
					var t0 := 3.0 / sp
					var r := _watch(sim, t0 + 1.4, [[maxf(0.0, t0 - 0.35), "pop", true], [t0, "pop", false], [t0 + late, "lock", true]])
					var rode: bool = r.by.has("wall")
					all += 1
					ok += int(rode)
					var key := "%.0f deg" % deg
					if not rows.has(key):
						rows[key] = [0, 0, {}]
					rows[key][0] += 1
					rows[key][1] += int(rode)
					if not rode:
						var w: String = r.bail if r.bail != "" else (r.stumble if r.stumble != "" else "nothing")
						rows[key][2][w] = int(rows[key][2].get(w, 0)) + 1
	info["by angle: tries, rides, what else"] = rows
	for key in rows:
		check(float(rows[key][1]) / rows[key][0] >= 0.6, "%s: %d of %d tries became a wallride (%s)" % [key, rows[key][1], rows[key][0], rows[key][2]])


## A flick on the way up a wall or with the pop at its lip is a flip, not only an ollie.
func test_a_flick_at_a_quarter_is_a_flip() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.quarter("smooth", Vector3(0, 0, -8), F, 60.0, 2.2, 84.0, 14.0)
	var sim := await make_sim(k)
	var lost := 0
	var landed := 0
	var n := 0
	for sp: float in [6.5, 7.5, 8.5]:
		for when: float in [-0.12, -0.06, 0.0, 0.06, 0.12, 0.20]:
			for dir: Array in [[0.0, 0.0], [-1.0, 1.0], [1.0, 0.0]]:
				# when does he leave the ground by himself?
				sim.reset(Vector3(0, 0, -4), F, sp)
				sim.push_rest = 9.0
				var t_up := [-1.0]
				_watch(sim, 2.5, [], func(s):
					if s.state == SkaterSim.S.AIR and t_up[0] < 0.0: t_up[0] = s.time)
				var t0: float = (t_up[0] if t_up[0] > 0.0 else 0.8) - 0.06
				var t: float = t0 + when
				# how long is he up when he pops and does nothing else?
				sim.reset(Vector3(0, 0, -4), F, sp)
				sim.push_rest = 9.0
				var t_air := [0.0]
				_watch(sim, 3.0, [[t0 - 0.35, "pop", true], [t0, "pop", false]], func(s):
					if s.state == SkaterSim.S.AIR: t_air[0] += 1.0 / 120.0)
				sim.reset(Vector3(0, 0, -4), F, sp)
				sim.push_rest = 9.0
				var r := _watch(sim, 3.0, [[t0 - 0.35, "pop", true], [t0, "pop", false], [t - 0.02, "x", dir[0]], [t - 0.02, "y", dir[1]], [t, "flip", true], [t + 0.10, "flip", false], [t + 0.12, "x", 0.0], [t + 0.12, "y", 0.0]])
				n += 1
				if not r.by.has("flip"):
					lost += 1
					check(t_air[0] - maxf(when, 0.0) < 0.40, "%.1f m/s, flick %.2f s from the pop, stick %s: no flip in an air of %.2f s (%s)" % [sp, when, dir, t_air[0], r.by.keys()])
				elif r.bail == "":
					landed += 1
	info["lost"] = "%d of %d, %d landed" % [lost, n, landed]
	check(n == 54 and landed >= 45, "%d of %d flicks at a quarter are landed flips" % [landed, n])


## Steering in a manual steers: it does not turn the board across its way.
func test_steering_in_a_slow_manual() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	var sim := await make_sim(k)
	for sp: float in [2.2, 3.0, 4.5, 6.0]:
		for x: float in [1.0, -1.0]:
			sim.reset(Vector3(0, 0, 20), F, sp)
			sim.push_rest = 9.0
			var worst := [0.0, 0.0]
			var was := [0.0, 0.0]
			_watch(sim, 1.2, [[0.2, "lock", true], [0.5, "x", x]], func(s):
				s.bal = clampf(s.bal, -0.2, 0.2)       # (held: this is about steering)
				if s.manual != 0:
					was[0] += 1.0 / 120.0
					if s.time > 1.15: was[1] = 1.0
					var v := Vector3(s.vel.x, 0, s.vel.z)
					if v.length() > 0.8:
						worst[0] = maxf(worst[0], rad_to_deg(v.angle_to(s.fwd)))
					worst[1] = maxf(worst[1], rad_to_deg(s.fwd.angle_to(F))))
			info["%.1f m/s %+.0f" % [sp, x]] = "board %.0f deg off its way, came round %.0f deg in 0.7 s" % [worst[0], worst[1]]
			check(was[0] > 0.8 and was[1] > 0.0, "%.1f m/s: steering ended the manual after %.2f s" % [sp, was[0]])
			check(worst[1] > 8.0, "%.1f m/s: steering in a manual turns him %.0f degrees" % [sp, worst[1]])
			check(worst[0] < 12.0, "%.1f m/s: the board stands %.0f degrees off the way it rolls" % [sp, worst[0]])
			check(worst[1] < 75.0, "%.1f m/s: came round %.0f degrees in 0.7 s" % [sp, worst[1]])


## A lock that did not come says why.
func test_a_missed_lock_is_told() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-0.6, 0, -40), Vector3(0.6, 0.42, 10), true)
	k.rail("steel", PackedVector3Array([Vector3(-39.2, 1.15, 10), Vector3(-39.2, 1.15, -40)]), 0.025, false)
	var sim := await make_sim(k)
	# (0.95 and 1.25 m with no hand on the stick were told too until Nov 27: LOCK a metre away from everything is for a manual, as often as not.
	# Who leans to the ledge is told from there)
	for far: Array in [[0.70, "wide", 0.0], [0.80, "wide", 0.0], [1.25, "wide", -1.0]]:
		sim.reset(Vector3(0.6 + far[0], 0, 6.0), F, 6.0)
		sim.push_rest = 9.0
		var r := _watch(sim, 2.0, [[0.05, "pop", true], [0.44, "x", far[2]], [0.45, "pop", false], [0.50, "x", 0.0], [0.62, "lock", true]])
		check(r.by.has("missed") and r.by.missed[0].why == far[1], "%.2f m beside it: %s" % [far[0], r.by.get("missed", [])])
	# too low for a tall one, across it, and beside it when it is all but past
	sim.reset(Vector3(-38.75, 0, 6.0), F, 6.0)
	sim.push_rest = 9.0
	var rl := _watch(sim, 2.0, [[0.05, "pop", true], [0.45, "pop", false], [0.62, "lock", true]])
	check(rl.by.has("missed") and rl.by.missed[0].why == "low", "a rail at 1.15 m: %s %s" % [rl.by.keys(), rl.by.get("missed", [])])
	var angles := 0
	for deg: float in [58.0, 64.0, 69.0]:
		var d := Vector3(-sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
		sim.reset(Vector3(0.6, 0, -8.0) - d * 4.3, d, 6.0)
		sim.push_rest = 9.0
		var ra := _watch(sim, 2.0, [[0.05, "pop", true], [0.45, "pop", false], [0.62, "lock", true]])
		check(ra.by.has("lock") or ra.by.has("missed") and ra.by.missed[0].why == "angle", "%.0f degrees across it: %s %s" % [deg, ra.by.keys(), ra.by.get("missed", [])])
		angles += 1 if ra.by.has("missed") else 0
	check(angles >= 1, "nobody came too much across it")
	sim.reset(Vector3(0.75, 0, 6.0), F, 6.0)
	sim.push_rest = 9.0
	# (0.15 s before he is down, which is 0.60 s after the pop now, not 0.85)
	var rt := _watch(sim, 2.0, [[0.05, "pop", true], [0.45, "pop", false], [0.90, "lock", true]])
	check(rt.by.has("missed") and rt.by.missed[0].why == "late", "asked when it is all but past: %s %s" % [rt.by.keys(), rt.by.get("missed", [])])
	# far from everything LOCK is a manual, and nothing is missed
	sim.reset(Vector3(30, 0, 6.0), F, 6.0)
	var r2 := _watch(sim, 2.0, [[0.05, "pop", true], [0.45, "pop", false], [0.62, "lock", true]])
	check(not r2.by.has("missed"), "nothing near: %s" % [r2.by.get("missed", [])])
	# on it, nothing is missed
	sim.reset(Vector3(0.75, 0, 6.0), F, 6.0)
	r2 = _watch(sim, 2.0, [[0.05, "pop", true], [0.45, "pop", false], [0.44, "x", -1.0], [0.60, "x", 0.0], [0.47, "lock", true]])
	check(r2.by.has("lock") and not r2.by.has("missed"), "on it: %s" % [r2.by.keys()])


## Two touches in one tick turn him as far as one harder one would: at speed the sum is felt too (found by the sweep program: a free
## corner of a wall, 39 degrees at 8.9 m/s with nothing but a bump).
func test_the_sum_of_two_touches_is_felt() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -40, 40, 40)
	k.box("granite", Vector3(14, 0, -3), Vector3(16, 3, 3), false)
	var sim := await make_sim(k)
	var inp := SimInput.new()
	var n := 0
	var felt := 0
	var worst := 0.0
	for deg: float in [50.0, 58.0, 62.0, 65.0, 68.0, 72.0, 80.0]:
		for speed: float in [5.2, 7.0, 9.0]:
			for off in 13:
				var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
				sim.reset(Vector3(14.18 + 0.03 * off, 0, 3.0) - d * 2.2, d, speed)
				sim.push_rest = 9.0
				n += 1
				for i in 60:
					var v := sim.vel
					sim.tick(inp, 1.0 / 120.0)
					var told := sim.state == SkaterSim.S.BAIL or sim.stumble_t > 0.0
					for e in sim.events:
						told = told or e.e in ["bail", "stumble"]
					sim.events.clear()
					if told:
						felt += 1
						break
					if v.length() > 4.5 and sim.state == SkaterSim.S.RIDE:
						worst = maxf(worst, rad_to_deg(v.angle_to(sim.vel)))
						check(v.angle_to(sim.vel) < deg_to_rad(33.0), "heading %.0f, %.1f m/s, x %.2f: turned %.0f degrees at once" % [deg, speed, 14.18 + 0.03 * off, rad_to_deg(v.angle_to(sim.vel))])
	info["sum"] = [n, felt, snappedf(worst, 0.1)]
	check(felt > 20, "only %d of %d met the corner" % [felt, n])


# ---- what comes after a fall, and in what order things are told (found by the reviewers of the kerb and stairs rules) ----------

## Tripped on a kerb he is put back where he can ride away: no key down, he does not trip on it again.
func test_after_a_trip_he_gets_away() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 60)
	k.box("granite", Vector3(-20, -1, -20), Vector3(20, 0.15, 0), false)
	var sim := await make_sim(k)
	for v: float in [4.0, 5.5, 6.0, 6.5, 7.0]:
		for pop: bool in [false, true]:
			for deg: float in [0.0, 20.0]:
				var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
				sim.reset(Vector3(0, 0, 0) - d * 5.0, d, v)
				sim.push_rest = 99.0
				var back := [-1.0]
				var again := [""]
				var r := _watch(sim, 7.0, [[1.9, "pop", true], [2.0, "pop", false]] if pop else [], func(s):
					if back[0] < 0.0 and s.state == SkaterSim.S.BAIL: back[0] = 0.0
					if back[0] == 0.0 and s.state != SkaterSim.S.BAIL: back[0] = s.time
					if back[0] > 0.0 and s.time - back[0] < 1.8:
						if s.state == SkaterSim.S.BAIL: again[0] = "fell: " + s.bail_why
						elif s.stumble_t > 0.0: again[0] = "stumbled")
				check(again[0] == "", "%.1f m/s, %.0f degrees%s: up again and %s" % [v, deg, ", POP" if pop else "", again[0]])


## He fell on a flight of stairs: getting up he is not on his way down the same flight, and the steps of before do not count.
func test_after_a_fall_on_stairs_he_gets_away() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 40, 24 * 0.16)
	k.stairs("granite", Vector3(0, 24 * 0.16, 0), F, 8, 24, 0.16, 0.34)
	k.plane("concrete", -20, -80, 20, -23 * 0.34, 0.0)
	var sim := await make_sim(k)
	for v: float in [1.5, 2.5, 3.5, 6.0]:
		for pop: bool in [false, true]:
			sim.reset(Vector3(0, 24 * 0.16, 4), F, v)
			sim.push_rest = 99.0
			var falls: Array = []
			var ups: Array = []
			var was := [SkaterSim.S.RIDE]
			var script: Array = []
			for i in 40:
				if pop:
					script.append([0.4 * i + 0.3, "pop", true])
					script.append([0.4 * i + 0.36, "pop", false])
			_watch(sim, 9.0, [], func(s):
				if s.state == SkaterSim.S.BAIL and was[0] != SkaterSim.S.BAIL: falls.append(s.time)
				if s.state != SkaterSim.S.BAIL and was[0] == SkaterSim.S.BAIL: ups.append(s.time)
				was[0] = s.state)
			check(falls.size() >= 1, "%.1f m/s: never fell" % v)
			for f in falls.slice(1):
				var since: float = f - float(ups.filter(func(x): return x <= f).max())
				check(since > 1.8, "%.1f m/s: falls again %.2f s after he got up (%d falls in 9 s)" % [v, since, falls.size()])


## A flick waiting for the lip of a ramp is off when the coping is met: no flip comes out of the stall seconds later.
func test_a_flick_for_the_lip_does_not_outlive_a_stall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.quarter("smooth", Vector3(0, 0, -8), F, 60.0, 1.8, 84.0, 14.0)
	var sim := await make_sim(k)
	var locks := 0
	for v: float in [5.5, 6.0, 6.5, 7.0]:
		for before: float in [0.5, 0.35, 0.2]:
			# when is he on the wall, and when on the coping? (LOCK on the flat would be a manual)
			var tw := [-1.0]
			sim.reset(Vector3(0, 0, -2), F, v)
			sim.push_rest = 99.0
			_watch(sim, 3.0, [], func(s):
				if tw[0] < 0.0 and s.up.y < 0.88: tw[0] = s.time)
			var t0 := [-1.0]
			sim.reset(Vector3(0, 0, -2), F, v)
			sim.push_rest = 99.0
			_watch(sim, 3.0, [[tw[0], "lock", true]], func(s):
				if t0[0] < 0.0 and s.state == SkaterSim.S.GRIND: t0[0] = s.time)
			if t0[0] < 0.0:
				continue
			sim.reset(Vector3(0, 0, -2), F, v)
			sim.push_rest = 99.0
			var up := [-1.0]
			var at: float = maxf(float(t0[0]) - before, float(tw[0]) + 0.02)
			var r := _watch(sim, 4.5, [[tw[0], "lock", true], [at, "flip", true], [at + 0.06, "flip", false], [float(t0[0]) + 1.0, "lock", false]], func(s):
				if s.state == SkaterSim.S.GRIND: up[0] = s.time)
			if not r.by.has("lock"):
				continue
			locks += 1
			var late: bool = r.by.has("flip") and up[0] > 0.0 and r.events.find(r.by.flip[0]) > r.events.find(r.by.lock[0])
			check(not late, "%.1f m/s, FLIP %.2f s before the coping: a flip out of the stall nobody pressed" % [v, before])
	check(locks >= 4, "only %d stalls" % locks)


## Coming down just before a flight is coming down on flat ground; coming down on it is a fall before anything is paid for the landing.
func test_landing_by_a_flight() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 60, 9 * 0.16)
	k.stairs("granite", Vector3(0, 9 * 0.16, 0), F, 8, 9, 0.16, 0.34)
	k.plane("concrete", -20, -80, 20, -8 * 0.34, 0.0)
	var sim := await make_sim(k)
	var flat := 0
	var on := 0
	var why := {}
	for v: float in [4.5, 5.5, 6.5]:
		for hold: float in [0.2, 0.4]:
			for i in 40:
				# an ollie that comes down somewhere between two metres before the edge and the foot of the stairs
				var z := 5.6 - 0.10 * i
				sim.reset(Vector3(0, 9 * 0.16, z + v * 0.45), F, v)
				sim.push_rest = 99.0
				var down := [99.0]
				var r := _watch(sim, 1.6, [[0.45 - hold, "pop", true], [0.45, "pop", false]], func(s):
					if down[0] > 98.0 and s.takeoff_kind == "pop" and (s.state == SkaterSim.S.RIDE and s.time > 0.6 or s.state == SkaterSim.S.BAIL): down[0] = s.pos.z)
				if down[0] > 98.0:
					continue
				var fell: bool = r.bail == "Came down on the stairs"
				if down[0] > 0.26:
					flat += 1
					check(not fell or r.by.has("land") and r.by.has("step"), "down on the flat %.2f m before the edge (%.1f m/s): %s" % [down[0], v, r.bail])
				elif r.bail != "":
					on += 1
					why[r.bail] = int(why.get(r.bail, 0)) + 1
					# the fall is not told after a landing in the same breath
					var n := 0
					for e in r.events:
						if e.e == "land": n += 1
						if e.e == "bail": break
					if n > 0:
						var t_land: int = r.events.find(r.by.land[0])
						check(r.events[t_land + 1].get("e", "") != "bail" and r.events[mini(t_land + 2, r.events.size() - 1)].get("e", "") != "bail", "landing paid and fallen in one tick at %.2f (%s)" % [down[0], r.bail])
	info["flat, on it"] = [flat, on, why]
	check(flat > 40 and on > 20, "the test came down beside the edge %d times and on the stairs %d times" % [flat, on])


## LOCK in the moments after a crash into a wall does not turn the crash into a wallride.
func test_lock_after_a_crash_is_no_wallride() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("brick", Vector3(-60, 0, -10.4), Vector3(60, 4, -10), false)
	var sim := await make_sim(k)
	var crashes := 0
	for deg: float in [35.0, 45.0, 55.0, 60.0, 68.0]:
		for v: float in [4.0, 5.0, 6.0]:
			var d := Vector3(cos(deg_to_rad(deg)), 0, -sin(deg_to_rad(deg)))
			# what happens without LOCK, and when does he touch it?
			var at := Vector3(-10, 0, -10 + 1.2 * sin(deg_to_rad(deg)) + 0.1) - d * v * 0.5
			sim.reset(at, d, v)
			sim.push_rest = 9.0
			var t0 := [-1.0]
			var r := _watch(sim, 2.2, [[0.1, "pop", true], [0.5, "pop", false]], func(s):
				if t0[0] < 0.0 and s.clipped: t0[0] = s.time)
			if t0[0] < 0.0 or not r.by.has("stumble"):
				continue
			crashes += 1
			# (in the same moment it was meant for the ride: three pictures; but not where LOCK in time would be no ride along it either)
			for late: float in ([0.08, 0.12, 0.20] if deg < 54.0 else [0.03, 0.05, 0.08, 0.12, 0.20]):
				sim.reset(at, d, v)
				sim.push_rest = 9.0
				var q := _watch(sim, 2.4, [[0.1, "pop", true], [0.5, "pop", false], [float(t0[0]) + late, "lock", true]])
				check(not (q.by.has("wall") and not q.by.wall[0].get("plant", false)) and (q.by.has("stumble") or q.bail != "" or q.by.has("wall")), "%.0f degrees at %.1f m/s, LOCK %.2f s after the knock: %s" % [deg, v, late, q.by.keys()])
	info["crashes"] = crashes
	check(crashes >= 4, "only %d crashes" % crashes)
