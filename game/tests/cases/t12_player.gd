extends TestCase
## What the first outside player ran into (rounds/00/player/verdict.md) and what the proving programs found beside it.
## Written before the code that answers it.

const F := Vector3(0, 0, -1)
const ODD := ["Landed sideways", "Came down crooked", "Landed off the board", "Hung up"]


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


## Holding the stick to one side through a hop is steering, not a reason to fall.
func test_steering_through_a_landing_is_no_fall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-46, 0, -10), Vector3(-34, 0.9, 30), false)
	k.bank("concrete", Vector3(40, 0, 0), F, 14.0, 1.1, 30.0, 12.0)
	var sim := await make_sim(k)
	var n := 0
	for place: Array in [["flat", Vector3(0, 0, 20), 1.0], ["drop", Vector3(-40, 0.9, -4), 1.0], ["bank", Vector3(40, 0, 6), 1.1]]:
		for sp: float in [3.0, 5.0, 7.0]:
			for x: float in [1.0, -1.0, 0.6]:
				for from: float in [-0.25, 0.0, 0.12, 0.25, 0.38]:
					for hold: float in [0.06, 0.45]:
						var t0: float = maxf(0.5, 6.0 / sp - 0.12)
						sim.reset(place[1], F, sp)
						sim.push_rest = 9.0
						var down := [-1.0]
						var odd := [""]
						var r := _watch(sim, t0 + 2.2, [[t0 - hold, "pop", true], [t0, "pop", false], [t0 + from, "x", x]], func(s):
							if s.state == SkaterSim.S.RIDE and s.time > t0 + 0.1 and down[0] < 0.0: down[0] = s.time
							# (held much longer he comes round in a circle and meets the stage he jumped from)
							if (s.state == SkaterSim.S.BAIL or s.stumble_t > 0.0) and odd[0] == "" and (down[0] < 0.0 or s.time < down[0] + 0.4):
								odd[0] = "fell" if s.state == SkaterSim.S.BAIL else "stumbled")
						n += 1
						check(odd[0] == "", "%s at %.0f m/s, stick %.1f from %.2f s after the pop (held %.2f): %s: %s%s" % [place[0], sp, x, from, hold, odd[0], r.bail, r.stumble])
						if r.by.has("land"):
							check(int(r.by.land[0].quality) > 0, "%s at %.0f m/s, stick %.1f from %.2f s: sketchy, %.0f deg off" % [place[0], sp, x, from, r.by.land[0].err])
	info["tries"] = n


## TURN still spins, and what has been let go of in time is brought round.
func test_turn_keys_still_spin() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	var sim := await make_sim(k)
	for key: String in ["left", "right"]:
		sim.reset(Vector3(0, 0, 20), F, 5.0)
		sim.push_rest = 9.0
		var r := _watch(sim, 2.4, [[0.10, "pop", true], [0.56, "pop", false], [0.60, key, true], [0.97, key, false]])
		check(r.bail == "" and r.by.has("land") and absf(float(r.by.land[0].spin)) > 120.0, "%s held for 0.37 s: %s, turned %.0f" % [key, r.bail, float(r.by.land[0].spin) if r.by.has("land") else 0.0])
		# let go anywhere, it is landed, except square across (from 0.14 s to 0.20 s: until the first critic that was turned for him)
		for held: float in [0.06, 0.10, 0.24, 0.30, 0.36]:
			sim.reset(Vector3(0, 0, 20), F, 5.0)
			sim.push_rest = 9.0
			r = _watch(sim, 2.4, [[0.10, "pop", true], [0.56, "pop", false], [0.60, key, true], [0.60 + held, key, false]])
			check(r.bail == "", "%s held for %.2f s: %s" % [key, held, r.bail])


## Up banks and walls at any slant, popped or not, nothing else pressed: whatever comes of it, he does not fall for being turned.
func test_no_input_off_banks_and_walls_is_landed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var n := 0
	var odd := {}
	for shape: Array in [["bank 30", 0], ["bank 45", 1], ["bank 60", 2], ["quarter 66", 3], ["quarter 84", 4], ["vert", 5]]:
		var k := TestKit.new(holder)
		k.plane("concrete", -90, -90, 90, 90)
		match shape[1]:
			0: k.bank("concrete", Vector3(0, 0, -8), F, 60.0, 1.3, 30.0, 14.0)
			1: k.bank("concrete", Vector3(0, 0, -8), F, 60.0, 1.6, 45.0, 14.0)
			2: k.bank("concrete", Vector3(0, 0, -8), F, 60.0, 1.8, 60.0, 14.0)
			3: k.quarter("smooth", Vector3(0, 0, -8), F, 60.0, 2.2, 66.0, 14.0)
			4: k.quarter("smooth", Vector3(0, 0, -8), F, 60.0, 2.2, 84.0, 14.0)
			5: k.quarter("smooth", Vector3(0, 0, -8), F, 60.0, 2.4, 90.0, 14.0, 0.4)
		var sim := await make_sim(k)
		for i in 90:
			var a := deg_to_rad(rng.randf_range(-62.0, 62.0))
			var d := Vector3(sin(a), 0, -cos(a))
			var sp := rng.randf_range(3.5, 9.5)
			sim.reset(Vector3(0, 0, -8) - d * 4.0, d, sp)
			sim.push_rest = 9.0
			var script: Array = []
			var what := "nothing"
			if i % 3 > 0:
				var t0 := rng.randf_range(0.2, 4.0 / sp + 0.5)
				script = [[maxf(0.0, t0 - rng.randf_range(0.05, 0.4)), "pop", true], [t0, "pop", false]]
				what = "pop"
				if i % 3 == 2:
					script.append([maxf(0.0, t0 - rng.randf_range(-0.1, 0.2)), "grab", true])
					what = "pop and grab"
			var r := _watch(sim, 4.0, script)
			n += 1
			if ODD.has(r.bail):
				odd[r.bail] = int(odd.get(r.bail, 0)) + 1
				check(false, "%s at %.1f m/s, %.0f deg, %s: %s" % [shape[0], sp, rad_to_deg(a), what, r.bail])
		k.root.queue_free()
		await tree.physics_frame
	info["tries"] = n
	info["odd"] = odd


## A hand or a flick that comes with the pop, or before it, is not lost.
func test_buttons_with_or_before_the_pop_count() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.quarter("smooth", Vector3(0, 0, -20), F, 30.0, 2.2, 84.0, 14.0)
	var sim := await make_sim(k)
	for early: float in [0.30, 0.15, 0.05, 0.0, -0.05]:
		for keep: float in [0.2, 0.9]:
			sim.reset(Vector3(0, 0, 20), F, 5.0)
			sim.push_rest = 9.0
			var r := _watch(sim, 2.4, [[0.10, "pop", true], [0.55, "pop", false], [0.55 - early, "grab", true], [0.55 + keep, "grab", false]])
			check(r.by.has("grab") and r.bail == "", "GRAB %.2f s before the pop, held %.1f s: %s" % [early, keep, r.bail if r.bail != "" else "no grab"])
	for early: float in [0.12, 0.05, 0.0, -0.05]:
		sim.reset(Vector3(0, 0, 20), F, 5.0)
		sim.push_rest = 9.0
		var r := _watch(sim, 2.4, [[0.10, "pop", true], [0.55, "pop", false], [0.55 - early, "flip", true], [0.55 - early + 0.08, "flip", false]])
		check(r.by.has("flip") and r.by.has("pop") and r.bail == "", "FLIP %.2f s before the pop is let go: %s" % [early, r.bail if r.bail != "" else "no flip"])
		check(not r.by.has("pop") or r.by.pop.size() == 1, "FLIP %.2f s before the pop is let go: popped %d times" % [early, r.by.pop.size() if r.by.has("pop") else 0])
	# off the top of a wall, no pop: GRAB already held
	sim.reset(Vector3(0, 0, -12), F, 9.0)
	sim.push_rest = 9.0
	var r := _watch(sim, 2.6, [[0.4, "grab", true], [1.6, "grab", false]])
	check(r.by.has("grab"), "GRAB held on the way up a wall: no grab")
	# and a grab held along the ground does nothing to the riding, and is not one by itself
	sim.reset(Vector3(0, 0, 20), F, 5.0)
	sim.push_rest = 9.0
	r = _watch(sim, 1.5, [[0.2, "grab", true]])
	check(not r.by.has("grab") and r.bail == "", "GRAB on the ground did something")


## LOCK held beside an edge finds it from as far as legs can jump to the side; never by a pull at the end.
func test_lock_held_beside_an_edge_finds_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(0.0, 0, -24), Vector3(1.2, 0.45, 14), true)
	k.rail("steel", PackedVector3Array([Vector3(20, 0.5, 14), Vector3(20, 0.5, -24)]), 0.025)
	var sim := await make_sim(k)
	var worst := 0.0
	var worst_push := 0.0
	var worst_aim := 0.0
	var got := 0
	var tries := 0
	for what: String in ["ledge", "rail"]:
		# (0.55 m until jumps were as quick as tracked ones: in a flight a third of a second shorter legs that push as hard get him less far)
		for off: float in [0.20, 0.32, 0.40, 0.47]:
			for sp: float in [4.0, 5.5, 7.4]:
				for when: float in [-0.10, 0.0, 0.06, 0.12]:
					for hold: float in [0.12, 0.40]:
						# (leaning to it, since Nov 27: nobody else is moved further than a hand's breadth)
						# a tap that only just reaches the height, or LOCK as late as that, cannot take him as far to the side
						# (1.45 m/s is all that legs give: see below)
						if off > 0.45 and (hold < 0.2 or when > 0.1):
							continue
						var x: float = (0.0 if what == "ledge" else 20.0) - off
						sim.reset(Vector3(x, 0, 20), F, sp)
						sim.push_rest = 9.0
						var t0 := 8.5 / sp
						var late := [0.0]
						var early := [0.0]
						var v0 := [0.0]
						var r := _watch(sim, t0 + 0.9, [[t0 - hold, "pop", true], [t0, "pop", false], [t0 - 0.02, "x", 1.0], [t0 + 0.30, "x", 0.0], [t0 + when, "lock", true]], func(s):
							if s.state == SkaterSim.S.AIR and s.grind_t == 0.0:
								var dv: float = absf(s.vel.x - v0[0])
								if s.air_t > 0.16:
									late[0] = maxf(late[0], dv * 120.0)
								else:
									early[0] = maxf(early[0], absf(s.vel.x))
							v0[0] = s.vel.x)
						tries += 1
						if r.by.has("lock"):
							got += 1
							worst = maxf(worst, float(r.by.lock[0].dist))
							worst_aim = maxf(worst_aim, float(r.by.lock[0].aim))
						else:
							check(false, "%s %.2f m to the side at %.1f m/s, LOCK %.2f s after the pop (held %.2f): no lock %s" % [what, off, sp, when, hold, r.bail])
						worst_push = maxf(worst_push, early[0])
						check(late[0] <= 7.5, "%s %.2f m to the side: pushed at %.1f m/s2 in the middle of the air" % [what, off, late[0]])
	info["locks"] = "%d of %d" % [got, tries]
	info["worst_dist"] = snappedf(worst, 0.001)
	info["worst_aim"] = snappedf(worst_aim, 0.01)
	info["worst_sideways_push"] = snappedf(worst_push, 0.01)
	# (the deck is 0.205 m wide, the bar 0.05: from 0.1275 m wood meets steel)
	check(worst <= 0.128, "joined from %.3f m (0.128)" % worst)
	check(worst_aim <= 0.60, "aimed %.2f m to the side (0.60)" % worst_aim)
	check(worst_push <= 1.45, "jumped off sideways at %.2f m/s (1.45)" % worst_push)


## Wheels hold so much and no more: no turn is tighter than rubber on concrete allows, and he does not lie in the road for it.
func test_carves_are_held_by_the_wheels() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	var sim := await make_sim(k)
	for sp: float in [2.0, 3.0, 4.5, 6.0, 7.4, 10.0]:
		sim.reset(Vector3(0, 0, 0), F, sp)
		sim.push_rest = 9.0
		var most := [0.0]
		var v0 := [sim.vel]
		var turned := [0.0]
		run(sim, 1.2, [[0.0, "x", 1.0]], 60, func(s):
			var v: Vector3 = v0[0]
			var a: float = v.signed_angle_to(s.vel, Vector3.UP)
			turned[0] += absf(a)
			if s.time > 0.3:
				most[0] = maxf(most[0], absf(a) * 120.0 * s.vel.length())
			v0[0] = s.vel
			s.events.clear())
		check(most[0] <= 9.3, "%.1f m/s: %.1f m/s2 to the side (9.3)" % [sp, most[0]])
		info["turn_%.1f" % sp] = "%.0f deg/s, %.1f m/s2" % [rad_to_deg(turned[0]) / 1.2, most[0]]
	# and still quick enough to ride a place this size
	sim.reset(Vector3(0, 0, 0), F, 6.0)
	sim.push_rest = 9.0
	run(sim, 1.2, [[0.0, "x", 1.0]], 60)
	check(rad_to_deg(sim.vel.angle_to(F)) > 85.0, "at 6 m/s 1.2 s of full stick turn only %.0f deg" % rad_to_deg(sim.vel.angle_to(F)))
	sim.reset(Vector3(0, 0, 0), F, 2.5)
	sim.push_rest = 9.0
	run(sim, 1.2, [[0.0, "x", 1.0]], 60)
	check(rad_to_deg(sim.vel.angle_to(F)) > 140.0, "at 2.5 m/s 1.2 s of full stick turn only %.0f deg" % rad_to_deg(sim.vel.angle_to(F)))


## LOCK held at a wall rides it: from the ground along it, from a hop, and steeply as a plant that sends him back.
func test_lock_at_a_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("brick", Vector3(-60, 0, -13), Vector3(60, 4, -12), false)
	var sim := await make_sim(k)
	var rode := 0
	var n := 0
	for deg: float in [18.0, 25.0, 32.0, 40.0]:
		for sp: float in [4.5, 6.0, 7.4]:
			for how: String in ["ground", "hop"]:
				var a := deg_to_rad(90.0 - deg)
				var d := Vector3(sin(a), 0, -cos(a))
				# 5 m of way to the wall
				sim.reset(Vector3(0, 0, -11.75) - d * 5.0, d, sp)
				sim.push_rest = 9.0
				var t := 5.0 / sp
				var script: Array = [[t - 0.5, "lock", true], [t + 1.0, "lock", false]]
				if how == "hop":
					script = [[t - 0.62, "pop", true], [t - 0.22, "pop", false], [t - 0.15, "lock", true], [t + 0.8, "lock", false]]
				var up := [1.0]
				var r := _watch(sim, t + 2.0, script, func(s):
					if s.state == SkaterSim.S.WALL:
						up[0] = minf(up[0], s.up.y))
				n += 1
				if r.by.has("wall"):
					rode += 1
				check(r.by.has("wall"), "%s at %.1f m/s, %.0f deg to the wall: not ridden (%s)" % [how, sp, deg, r.bail + r.stumble])
				check(r.bail == "", "%s at %.1f m/s, %.0f deg: %s" % [how, sp, deg, r.bail])
				check(not r.by.has("wall") or up[0] < 0.65, "%s at %.1f m/s, %.0f deg: the wheels never reached it (up.y %.2f)" % [how, sp, deg, up[0]])
	info["ridden"] = "%d of %d" % [rode, n]
	for deg: float in [60.0, 75.0, 90.0]:
		for sp: float in [3.5, 5.0, 6.5]:
			var a := deg_to_rad(90.0 - deg)
			var d := Vector3(sin(a), 0, -cos(a))
			sim.reset(Vector3(0, 0, -11.75) - d * 5.0, d, sp)
			sim.push_rest = 9.0
			var t := 5.0 / sp
			var r := _watch(sim, t + 1.6, [[t - 0.62, "pop", true], [t - 0.20, "pop", false], [t - 0.13, "lock", true], [t + 0.5, "lock", false]])
			check(r.bail == "" and r.stumble == "", "hop at %.1f m/s, %.0f deg: %s%s" % [sp, deg, r.bail, r.stumble])
			check(r.by.has("wall"), "hop at %.1f m/s, %.0f deg to the wall: nothing" % [sp, deg])
			check(sim.vel.dot(F) < 0.2, "hop at %.1f m/s, %.0f deg: still going into the wall" % [sp, deg])


## Without LOCK a wall is a wall.
func test_without_lock_a_wall_is_a_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("brick", Vector3(-60, 0, -13), Vector3(60, 4, -12), false)
	var sim := await make_sim(k)
	for deg: float in [25.0, 60.0, 90.0]:
		var a := deg_to_rad(90.0 - deg)
		var d := Vector3(sin(a), 0, -cos(a))
		sim.reset(Vector3(0, 0, -11.75) - d * 5.0, d, 6.0)
		sim.push_rest = 9.0
		var r := _watch(sim, 2.0, [[0.2, "pop", true], [0.6, "pop", false]])
		check(not r.by.has("wall"), "%.0f deg without LOCK: rode the wall" % deg)


## Stairs are stairs: every step is felt, heard and paid for, and a long flight is not rolled down.
func test_stairs_are_felt() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -20, 0, 20, 40, 2.4)
	k.stairs("granite", Vector3(0, 2.4, 0), F, 8, 15, 0.16, 0.34)
	k.plane("concrete", -20, -80, 20, -15 * 0.34, 0.0)
	var sim := await make_sim(k)
	# (at 4 m/s he flies over five of them and comes down on one, and that is the end of it: to the first critic seventeen of them
	# were ridden "standing up")
	for sp: float in [1.5, 2.5, 4.0]:
		sim.reset(Vector3(0, 2.4, 3), F, sp)
		sim.push_rest = 9.0
		var r := _watch(sim, 6.0, [[0.0, "y", 0.0]])
		var knocks: int = (r.by.step.size() if r.by.has("step") else 0)
		info["%.1f m/s" % sp] = "%d steps felt, %s%s" % [knocks, r.stumble, r.bail]
		check(knocks >= (3 if sp < 3.0 else 1), "%.1f m/s: only %d steps felt" % [sp, knocks])
		check(r.stumble != "" or r.bail != "", "%.1f m/s: rolled down fifteen stairs as if they were not there" % sp)
		check(sp < 3.0 or r.bail != "", "%.1f m/s: came down on the stairs and rode on" % sp)
	# two or three steps are ridden off, with a knock, and cost a little
	var k2 := TestKit.new(holder)
	k.root.queue_free()
	await tree.physics_frame
	k2.plane("concrete", -20, 0, 20, 40, 0.48)
	k2.stairs("granite", Vector3(0, 0.48, 0), F, 8, 3, 0.16, 0.34)
	k2.plane("concrete", -20, -80, 20, -3 * 0.34, 0.0)
	sim = await make_sim(k2)
	for sp: float in [2.5, 4.0, 6.0]:
		sim.reset(Vector3(0, 0.48, 3), F, sp)
		sim.push_rest = 9.0
		var r := _watch(sim, 3.0)
		check(r.bail == "" and r.stumble == "", "three steps at %.1f m/s: %s%s" % [sp, r.bail, r.stumble])
	# and a flight that is jumped whole costs nothing
	var r2: Dictionary = {}
	sim.reset(Vector3(0, 0.48, 6), F, 6.0)
	sim.push_rest = 9.0
	r2 = _watch(sim, 3.0, [[0.5, "pop", true], [0.93, "pop", false]])
	check(not r2.by.has("step") and r2.bail == "" and r2.stumble == "", "three steps jumped: %s" % str(r2.by.keys()))


## POP let go while a foot is still on the ground jumps all the same, also against a ledge.
func test_a_pop_in_a_push_is_a_pop() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-10, 0, -14), Vector3(10, 0.45, -12), true)
	var sim := await make_sim(k)
	for at: float in [0.02, 0.10, 0.20, 0.30, 0.40, 0.50, 0.60, 0.70]:
		for hold: float in [0.03, 0.12, 0.3]:
			sim.reset(Vector3(0, 0, 20), F, 0.8)
			var r := _watch(sim, 2.5, [[0.0, "y", 1.0], [0.4, "y", 1.0], [0.4 + at, "pop", true], [0.4 + at + hold, "pop", false]])
			check(r.by.has("pop"), "POP %.2f s later, held %.2f s: no jump (%s)" % [at, hold, r.bail + r.stumble])
	# right in front of a ledge
	for d: float in [0.5, 0.7, 0.9, 1.2, 1.6]:
		sim.reset(Vector3(0, 0, -12 + d), F, 1.4)
		var r := _watch(sim, 1.6, [[0.0, "y", 1.0], [0.12, "pop", true], [0.30, "pop", false]])
		check(r.by.has("pop"), "POP in a push, ledge %.1f m ahead: no jump (%s)" % [d, r.bail + r.stumble])


## Legs give so much in one push of them: nobody gains speed for ever by holding a key in a pipe.
func test_pumping_has_an_end() -> void:
	var k := TestKit.new(holder)
	var r0 := 1.7
	# a full pipe along x
	var seg := 64
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(0, r0 - cos(a0) * r0, sin(a0) * r0)
		var p1 := Vector3(0, r0 - cos(a1) * r0, sin(a1) * r0)
		k.quad("concrete", p0 + Vector3(-60, 0, 0), p1 + Vector3(-60, 0, 0), p1 + Vector3(60, 0, 0), p0 + Vector3(60, 0, 0))
		k.quad("concrete", p0 + Vector3(60, 0, 0), p1 + Vector3(60, 0, 0), p1 + Vector3(-60, 0, 0), p0 + Vector3(-60, 0, 0))
	var sim := await make_sim(k)
	for v: float in [4.0, 5.0, 6.5, 8.5]:
		for how: String in ["held", "mashed"]:
			sim.reset(Vector3(0, 0.01, 0), Vector3(0.05, 0, 1).normalized(), v)
			sim.push_rest = 9.0
			var script: Array = [[0.0, "pop", true]]
			if how == "mashed":
				script = []
				for i in 60:
					script.append([i * 0.2, "pop", true])
					script.append([i * 0.2 + 0.12, "lock", false])
			var most := [0.0]
			_watch(sim, 10.0, script, func(s):
				if s.state == SkaterSim.S.RIDE:
					most[0] = maxf(most[0], sqrt(s.vel.length_squared() + 2.0 * 9.81 * maxf(s.pos.y, 0.0))))
			check(most[0] <= maxf(v + 1.0, 9.3), "in a pipe at %.1f m/s, POP %s: %.1f m/s at the bottom" % [v, how, most[0]])
	k.root.queue_free()
	await tree.physics_frame
	# but a halfpipe is pumped from a roll to the coping in a few walls
	var k2 := TestKit.new(holder)
	k2.plane("smooth", -30, -3, 30, 3)
	k2.quarter("smooth", Vector3(0, 0, -3), F, 60.0, 2.4, 86.0, 6.0)
	k2.quarter("smooth", Vector3(0, 0, 3), -F, 60.0, 2.4, 86.0, 6.0)
	sim = await make_sim(k2)
	sim.reset(Vector3(0, 0, 2.5), F, 5.0)
	sim.push_rest = 99.0
	var top := [0.0]
	var inp := SimInput.new()
	var pass_n := [0]
	var was := [0.0]
	for i in 120 * 12:
		# crouch in the flat and low on the wall, stand up into the curve
		inp.pop = sim.state == SkaterSim.S.RIDE and sim.up.y > 0.80
		if sim.state == SkaterSim.S.RIDE and sim.up.y < 0.82:
			inp.pop = true if sim.vel.y > 0.0 and sim.up.y > 0.35 else inp.pop
		sim.push_rest = 99.0
		sim.tick(inp, 1.0 / 120.0)
		sim.events.clear()
		top[0] = maxf(top[0], sim.pos.y)
	info["halfpipe_top"] = snappedf(top[0], 0.01)
	check(top[0] > 2.0, "twelve seconds of pumping from 5 m/s reach only %.2f m" % top[0])


## Over the corner of something low the board goes over it, as drawn.
func test_a_lift_is_drawn_over_the_edge() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-10, 0, -14), Vector3(10, 0.40, -8), true)
	var sim := await make_sim(k)
	var worst := 0.0
	var n := 0
	for sp: float in [4.0, 5.5, 7.0]:
		for deg: float in [0.0, 25.0, 50.0]:
			for hold: float in [0.02, 0.06, 0.10, 0.16]:
				for dist: float in [0.9, 1.1, 1.3, 1.5, 1.7, 1.9]:
					var a := deg_to_rad(deg)
					var d := Vector3(sin(a), 0, -cos(a))
					sim.reset(Vector3(0, 0, -8) - d * 6.0, d, sp)
					sim.push_rest = 9.0
					var t0: float = (6.0 - dist) / sp
					var deep := [0.0]
					_watch(sim, t0 + 1.0, [[maxf(t0 - hold, 0.0), "pop", true], [t0, "pop", false]], func(s):
						if s.state != SkaterSim.S.AIR:
							return
						# a rising board is drawn tipped up by its nose (RiderAnimator._board_air)
						var at: Vector3 = s.pos + s.snap_off
						var tip: float = 0.14 * clampf(s.vel.y / 3.0, 0.0, 1.0) if s.takeoff_kind == "pop" else 0.0
						for q: Vector3 in [at + s.fwd * 0.36 + s.up * (0.07 + tip), at - s.fwd * 0.36 + s.up * 0.07, at + s.up * 0.07]:
							if q.z < -8.0 and q.z > -14.0 and q.y < 0.40:
								deep[0] = maxf(deep[0], minf(0.40 - q.y, -8.0 - q.z)))
					n += 1
					worst = maxf(worst, deep[0])
					check(deep[0] <= 0.035, "%.1f m/s, %.0f deg, popped %.1f m before it (held %.2f): the board is drawn %.3f m inside the ledge" % [sp, deg, dist, hold, deep[0]])
	info["tries"] = n
	info["worst"] = snappedf(worst, 0.001)


## On the very seam of two triangles there is ground all the same.
func test_a_seam_under_both_wheels_is_ground() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 0.0)
	k.plane("concrete", -60, 0.0, 60, 60)
	var sim := await make_sim(k)
	for dz: float in [0.0, 0.0001, -0.0001]:
		for yaw: float in [90.0, -90.0]:
			sim.reset(Vector3(-20, 0, dz), Vector3(sin(deg_to_rad(yaw)), 0, 0).normalized(), 4.6)
			sim.push_rest = 9.0
			var r := _watch(sim, 3.0)
			check(r.bail == "" and not r.by.has("roll_off"), "along the seam, %.4f m beside it: %s" % [dz, r.bail if r.bail != "" else "no ground"])


## A ledge that ends at a bank goes over into it.
func test_a_ledge_that_ends_at_a_bank() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0, 0, -10), Vector3(1.0, 0.45, 10), true)
	k.bank("concrete", Vector3(0, 0, -9.2), F, 12.0, 1.2, 30.0, 6.0)
	var sim := await make_sim(k)
	for sp: float in [3.0, 4.5, 6.0]:
		# (from near enough to the bank that the balance does not need a hand: longer grinds do now)
		sim.reset(Vector3(-0.15, 0, 0), F, sp)
		sim.push_rest = 9.0
		var t0 := 5.0 / sp
		var r := _watch(sim, t0 + 4.0, [[t0 - 0.4, "pop", true], [t0, "pop", false], [t0 - 0.02, "x", 1.0], [t0 + 0.15, "x", 0.0], [t0 + 0.02, "lock", true]], Callable())
		check(r.by.has("lock"), "%.1f m/s: no lock" % sp)
		check(r.by.has("grind_end"), "%.1f m/s: the grind had not ended" % sp)
		# (LOCK is held on: more than a second after the end it is a manual nobody balances, which is not what this is about)
		if r.bail == "Looped out of the manual" and r.by.has("grind_end") and float(r.by.bail[0].t) - float(r.by.grind_end[0].t) > 1.0:
			r.bail = ""
		check(r.bail == "" and r.stumble == "", "%.1f m/s: the grind ended in %s%s" % [sp, r.bail, r.stumble])


## A pop that was asked for and did not come (he locked onto an edge in that very moment) is not kept for a later landing.
## The first outside player was given "Ollie" twice without having jumped; their own keys show this is what happened.
func test_a_pop_that_did_not_come_is_forgotten() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(0.0, 0, -30), Vector3(3.0, 0.15, 30), true)
	k.box("granite", Vector3(30.0, 0, -14), Vector3(31.2, 0.42, -6), true)
	k.quarter("smooth", Vector3(-30, 0, -8), F, 12.0, 1.4, 78.0, 3.0)
	var sim := await make_sim(k)
	var locked := 0
	for what: String in ["kerb", "coping"]:
		for d: float in [0.10, 0.18, 0.26, 0.34, 0.42, 0.50, 0.58, 0.66]:
			for after: int in [0, 1, 2]:
				var t0 := 0.6
				if what == "kerb":
					var a := deg_to_rad(20.0)
					var dir := Vector3(sin(a), 0, -cos(a))
					sim.reset(Vector3(-d - 5.0 * t0 * sin(a), 0, 10), dir, 5.0)
				else:
					# up the wall, with no more speed than brings him to the coping
					t0 = 0.42 + d * 0.55
					sim.reset(Vector3(-30, 0, -6.4), F, 5.4)
				sim.push_rest = 99.0
				var n := {"grind": -1, "off": -1, "land": -1, "after": 0, "before": 0}
				var inp := SimInput.new()
				var f0 := int(t0 * 60.0)
				for f in 330:
					inp.clear()
					if f == f0 + 3:
						sim.foot_t = 0.16           # the pushing foot is still on its way back: the pop has to wait for it
					inp.pop = f >= f0 and f < f0 + 4
					inp.lock = f >= f0 + 4 + after and f < f0 + 34
					# popped out of the grind half a second after it began
					if n.grind >= 0:
						inp.pop = f >= n.grind + 30 and f < n.grind + 40
					if sim.state == SkaterSim.S.GRIND:
						inp.x = clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1.0, 1.0)
					for i in 2:
						sim.tick(inp, 1.0 / 120.0)
						for e in sim.events:
							match e.e:
								"pop":
									if n.grind < 0:
										n.before += 1
									elif n.land >= 0:
										n.after += 1
								"lock":
									if n.grind < 0:
										n.grind = f
								"grind_end":
									n.off = f
								"land":
									if n.off >= 0 and n.land < 0:
										n.land = f
						sim.events.clear()
				if n.grind >= 0 and n.before == 0:
					locked += 1
				check(n.after == 0, "%s, POP let go %.2f m from it, LOCK %d pictures later: jumped by himself after the grind" % [what, d, after])
	check(locked >= 3, "a pop was overtaken by a lock %d times" % locked)


## Rolling off the side of a kerb without LOCK is rolling off the side of a kerb.
func test_no_lock_by_itself_off_a_kerb() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	k.box("granite", Vector3(-6.0, 0, -60), Vector3(0.0, 0.15, 60), true)
	k.box("granite", Vector3(20.0, 0, -60), Vector3(26.0, 0.30, 60), true)
	var sim := await make_sim(k)
	for deg: float in [4.0, 8.0, 12.0, 16.0, 22.0, 30.0]:
		for sp: float in [3.0, 5.0, 7.0]:
			for high: bool in [false, true]:
				var a := deg_to_rad(deg)
				var d := Vector3(-sin(a) if high else sin(a), 0, -cos(a))
				var from := Vector3(20.0, 0.30, 0) - d * 3.0 if high else Vector3(0.0, 0.15, 0) - d * 3.0
				sim.reset(from, d, sp)
				sim.push_rest = 9.0
				var r := _watch(sim, 3.0 / sp + 1.4)
				check(not r.by.has("lock"), "%.0f degrees off a %.2f m edge at %.1f m/s, no key down: locked" % [deg, 0.30 if high else 0.15, sp])
				check(r.bail == "" and r.stumble == "", "%.0f degrees off a %.2f m edge at %.1f m/s: %s%s" % [deg, 0.30 if high else 0.15, sp, r.bail, r.stumble])


## From standing he is under way in a moment: the first pushes are the strongest.
func test_under_way_from_standing() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -90, -90, 90, 90)
	var sim := await make_sim(k)
	for hard: bool in [false, true]:
		sim.reset(Vector3(0, 0, 60), F, 0.0)
		var at := {}
		run(sim, 5.0, [[0.0, "push", hard]], 60, func(s):
			for v: float in [2.0, 4.0, 5.0]:
				if s.vel.length() >= v and not at.has(v):
					at[v] = s.time
			s.events.clear())
		info["hard" if hard else "by himself"] = at
		check(float(at.get(2.0, 9.0)) < 0.75, "2 m/s after %.2f s" % float(at.get(2.0, 9.0)))
		check(float(at.get(4.0, 9.0)) < 1.9, "4 m/s after %.2f s" % float(at.get(4.0, 9.0)))
		check(float(at.get(5.0, 9.0)) < (2.6 if hard else 3.4), "5 m/s after %.2f s" % float(at.get(5.0, 9.0)))


## A wall that stands on paving which goes on under it is a wall, whatever a millimetre of paving says. (Random play rode
## head on into one at 5 m/s and stood there without a word: the paving inside was taken for a step of 1 mm.)
func test_a_wall_on_paving_is_a_wall() -> void:
	for lift: float in [0.0, 0.001, 0.004, 0.02, 0.045]:
		var k := TestKit.new(holder)
		k.plane("concrete", -40, -40, 40, 40)
		k.box("granite", Vector3(-20, 0, -8), Vector3(20, 1.9, -6), false)
		if lift > 0.0:
			k.quad("brick", Vector3(-20, lift, -5.99), Vector3(20, lift, -5.99), Vector3(20, lift, -8.5), Vector3(-20, lift, -8.5))
		var sim := await make_sim(k)
		for deg: float in [0.0, 15.0]:
			for sp: float in [3.5, 6.5]:
				var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
				sim.reset(Vector3(0, 0, 0), d, sp)
				sim.push_rest = 99.0
				var r := _watch(sim, 6.0 / sp + 1.0)
				if sp > 5.0:
					check(r.bail != "", "head on into a wall at %.1f m/s (paving %.3f m up inside it, %.0f degrees): nothing" % [sp, lift, deg])
				else:
					check(r.stumble != "", "head on into a wall at %.1f m/s (paving %.3f m up inside it, %.0f degrees): nothing" % [sp, lift, deg])


## Nobody pushes down a bank: it takes him faster than a foot could, and the foot would be down at the kink at the bottom.
func test_no_push_down_a_bank() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -40, 40, 12)
	k.quad("concrete", Vector3(-20, 0, 12), Vector3(20, 0, 12), Vector3(20, 4.0, 21), Vector3(-20, 4.0, 21))
	k.quad("concrete", Vector3(-20, 4.0, 21), Vector3(20, 4.0, 21), Vector3(20, 4.0, 40), Vector3(-20, 4.0, 40))
	var sim := await make_sim(k)
	for hard: bool in [false, true]:
		for z: float in [20.0, 17.0, 14.0]:
			sim.reset(Vector3(0, 4.0 * (z - 12.0) / 9.0, z), F, 2.0)
			var on_bank := [0, 0]
			run(sim, 2.4, [[0.0, "push", hard]], 60, func(s):
				for e: Dictionary in s.events:
					if e.e == "push":
						on_bank[0 if s.up.y < 0.97 else 1] += 1
				s.events.clear())
			check(on_bank[0] == 0, "%d pushes on the way down a bank from z %.0f%s" % [on_bank[0], z, " with PUSH held" if hard else ""])
