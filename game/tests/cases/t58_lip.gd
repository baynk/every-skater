extends TestCase
## The lip (the rehearsal's worst thing 3: "the help says L, hold it too: onto the lip. About ten tries at three walls, never once. No message
## either. He floats over the edge and comes back, or does a manual up the wall"; and "over a bowl's edge there is no drop-in").
## A stall comes as reliably as an edge does, from how a skater does it: straight up with LOCK held, popped at the lip, LOCK pressed in the air
## on the way down; at an angle it is a lip grind; what missed is told. Written before the code that allows it.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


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


const WALLS := [[1.5, 72.0, 0.0], [1.8, 84.0, 0.0], [2.2, 86.0, 0.15], [2.4, 78.0, 0.0]]


## Quarters side by side, 40 m apart, feet at z = -8; returns their lip heights.
func _kit(k: TestKit) -> Array:
	k.plane("concrete", -60, -60, 200, 60)
	var out := []
	for i in WALLS.size():
		var w: Array = WALLS[i]
		out.append(k.quarter("smooth", Vector3(40.0 * i, 0, -8), F, 14.0, w[0], w[1], 4.0, w[2]))
	return out


## When he is at the lip, nothing pressed (or -1: he does not get there), and how fast.
func _at_lip(sim: SkaterSim, x: float, h: float, sp: float, d: Vector3) -> Array:
	sim.reset(Vector3(x, 0, -8) - d * 3.0, d, sp)
	sim.push_rest = 9.0
	var r := [-1.0, 0.0]
	_watch(sim, 2.5, [], func(s):
		if s.pos.y >= h - 0.06 and r[0] < 0.0:
			r[0] = s.time
			r[1] = s.vel.length())
	return r


func _stalled(r: Dictionary) -> bool:
	return r.by.has("lock") and r.by.lock[0].get("stall", false)


## Straight up it with LOCK down from the foot on, as fast as anybody pushes: he stands on the coping.
func test_straight_up_with_lock_is_a_stall() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	var n := 0
	var got := 0
	var bad := {}
	for i in hs.size():
		for sp: float in [5.4, 5.8, 6.2, 6.6, 7.0, 7.4, 7.8]:
			for deg: float in [0.0, 8.0, -8.0]:
				var d := F.rotated(Vector3.UP, deg_to_rad(deg))
				var at := _at_lip(sim, 40.0 * i, hs[i], sp, d)
				# (who would not get there, or so fast that no legs take it up)
				if at[0] < 0.0 or at[1] > 4.6:
					continue
				for when: float in [0.75, 0.5, 0.30]:
					for pop: bool in [false, true]:
						sim.reset(Vector3(40.0 * i, 0, -8) - d * 3.0, d, sp)
						sim.push_rest = 9.0
						var sc: Array = [[at[0] - when, "lock", true]]
						if pop:
							# (crouched to pump, as the help says)
							sc.append([at[0] - 0.9, "pop", true])
						var r := _watch(sim, at[0] + 0.9, sc)
						n += 1
						got += int(_stalled(r))
						if not _stalled(r) or r.bail != "":
							var key := "wall %d %.1f m/s %+.0f degrees (%.1f at the lip) LOCK %.2f s before %s" % [i, sp, deg, at[1], when, "crouched" if pop else ""]
							bad[key] = str(r.bail, r.by.keys())
	info["stalls"] = "%d of %d" % [got, n]
	check(n > 150, "only %d tries" % n)
	check(got >= int(n * 0.95), "%d of %d: %s" % [got, n, bad])


## Popped at the lip with LOCK (the rehearsal's way: Space let go and L together), or LOCK pressed in the air: down on to the coping.
func test_popped_at_the_lip_he_comes_down_on_it() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	var n := {"with the pop": 0, "in the air": 0}
	var got := {"with the pop": 0, "in the air": 0}
	var bad := {}
	for i in hs.size():
		for sp: float in [5.4, 5.8, 6.2, 6.6, 7.0]:
			var at := _at_lip(sim, 40.0 * i, hs[i], sp, F)
			if at[0] < 0.0 or at[1] > 3.0:
				continue
			for early: float in [0.14, 0.08, 0.02, -0.03]:
				for how: Array in [["with the pop", -0.05], ["with the pop", 0.0], ["with the pop", 0.05], ["in the air", 0.15], ["in the air", 0.28]]:
					sim.reset(Vector3(40.0 * i, 0, -8) - F * 3.0, F, sp)
					sim.push_rest = 9.0
					var tp: float = at[0] - early
					var top := [0.0]
					var r := _watch(sim, at[0] + 1.6, [[tp - 0.5, "pop", true], [tp, "pop", false], [tp + float(how[1]), "lock", true]], func(s): top[0] = maxf(top[0], s.pos.y - hs[i]))
					# (a stall before the pop was let go is one too; and higher than a metre he is too fast for it)
					if top[0] > 0.95 and not _stalled(r):
						check(r.by.has("missed") and String(r.by.missed[0].why) == "fast", "%.2f m over it: told %s" % [top[0], r.by.get("missed", [])])
						continue
					n[how[0]] += 1
					got[how[0]] += int(_stalled(r))
					if not _stalled(r) or r.bail != "":
						bad["wall %d %.1f m/s (%.1f) pop %.2f before, LOCK %+.2f, %.2f m over it" % [i, sp, at[1], early, how[1], top[0]]] = str(r.bail, r.by.keys(), r.by.get("missed", []))
	info["stalls"] = got
	info["of"] = n
	check(n["with the pop"] > 40 and n["in the air"] > 20, "too few tries %s" % [n])
	check(got["with the pop"] >= int(n["with the pop"] * 0.92), "with the pop %d of %d: %s" % [got["with the pop"], n["with the pop"], bad])
	check(got["in the air"] >= int(n["in the air"] * 0.80), "in the air %d of %d: %s" % [got["in the air"], n["in the air"], bad])


## At an angle: along the coping, a grind (or a stall, if there is no more than a walk along it).
func test_at_an_angle_it_is_a_lip_grind() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	var n := 0
	var got := 0
	var grinds := 0
	var bad := {}
	for i in hs.size():
		for sp: float in [6.2, 6.8, 7.4]:
			for deg: float in [25.0, -25.0, 40.0, -40.0, 52.0]:
				var d := F.rotated(Vector3.UP, deg_to_rad(deg))
				var at := _at_lip(sim, 40.0 * i, hs[i], sp, d)
				if at[0] < 0.0 or at[1] > 5.4:
					continue
				for how: Array in [["held", -0.45, 0.0], ["popped", 0.0, 0.06]]:
					sim.reset(Vector3(40.0 * i, 0, -8) - d * 3.0, d, sp)
					sim.push_rest = 9.0
					var sc: Array = [[at[0] + float(how[1]), "lock", true]]
					if how[0] == "popped":
						sc = [[at[0] - 0.5, "pop", true], [at[0] - 0.06, "pop", false], [at[0] - 0.06, "lock", true]]
					var r := _watch(sim, at[0] + 1.3, sc)
					if not r.by.has("lock") and r.by.has("missed") and String(r.by.missed[0].why) == "fast":
						continue
					n += 1
					got += int(r.by.has("lock"))
					grinds += int(r.by.has("lock") and not _stalled(r))
					if not r.by.has("lock") or r.bail != "":
						bad["wall %d %.1f m/s %.0f deg %s" % [i, sp, deg, how[0]]] = str(r.bail, r.by.keys())
	info["locks"] = "%d of %d, %d of them grinds" % [got, n, grinds]
	check(n > 40 and grinds > 15, "%d tries, %d grinds" % [n, grinds])
	check(got >= int(n * 0.90), "%d of %d: %s" % [got, n, bad])


## The stick says which: level an axle stall, back a tail stall, forward a nose stall, to the side a rock. And back into the ramp he goes.
func test_the_stick_says_which_stall() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	for c: Array in [[0.0, 0.0, "5050"], [0.0, 1.0, "noseslide"], [0.0, -1.0, "tailslide"], [1.0, 0.0, "board"], [-1.0, 0.0, "board"]]:
		for way: String in ["held", "popped"]:
			var sp := 6.2 if way == "held" else 5.9
			var at := _at_lip(sim, 40.0, hs[1], sp, F)
			sim.reset(Vector3(40.0, 0, -5), F, sp)
			sim.push_rest = 9.0
			var t0: float = at[0] - (0.5 if way == "held" else 0.05)
			var sc: Array = [[t0, "lock", true], [at[0] - 0.12 if way == "held" else t0 + 0.05, "x", c[0]], [at[0] - 0.12 if way == "held" else t0 + 0.05, "y", c[1]], [at[0] + 1.0, "x", 0.0], [at[0] + 1.0, "y", 0.0], [at[0] + 1.35, "lock", false]]
			if way == "popped":
				sc.append_array([[t0 - 0.4, "pop", true], [t0, "pop", false]])
			var r := _watch(sim, at[0] + 4.2, sc, func(s):
				if s.state == SkaterSim.S.GRIND:
					s.bal = clampf(s.bal, -0.2, 0.2))
			check(_stalled(r) and r.by.lock[0].type == c[2], "stick %s, %s: %s %s" % [[c[0], c[1]], way, r.by.get("lock", []), r.events.map(func(e): return [e.e, snappedf(e.t - at[0], 0.01)])])
			check(r.bail == "" and sim.pos.y < 0.4 and sim.state == SkaterSim.S.RIDE, "stick %s, %s: back in the ramp: %s y %.2f" % [[c[0], c[1]], way, r.bail, sim.pos.y])


## Nobody stands on a coping who did not ask, and what missed is told: too fast, too slow.
func test_what_missed_at_the_lip_is_told() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	for sp: float in [5.8, 6.6, 7.4]:
		sim.reset(Vector3(40.0, 0, -5), F, sp)
		sim.push_rest = 9.0
		var r := _watch(sim, 2.6)
		check(not r.by.has("lock"), "%.1f m/s, nothing pressed: on the coping" % sp)
		check(not r.by.has("missed"), "%.1f m/s, nothing pressed: told %s" % [sp, r.by.get("missed", [])])
	# far too fast
	var at := _at_lip(sim, 40.0, hs[1], 9.4, F)
	sim.reset(Vector3(40.0, 0, -5), F, 9.4)
	sim.push_rest = 9.0
	var r2 := _watch(sim, at[0] + 2.4, [[at[0] - 0.3, "lock", true], [at[0] + 1.2, "lock", false]])
	check(r2.by.has("missed") and String(r2.by.missed[0].why) == "fast", "9.4 m/s: told %s" % [r2.by.get("missed", [])])
	check(r2.bail == "", "9.4 m/s: %s" % r2.bail)
	# not up to it
	sim.reset(Vector3(40.0, 0, -5), F, 5.0)
	sim.push_rest = 9.0
	r2 = _watch(sim, 1.6, [[0.3, "lock", true]])
	check(r2.by.has("missed") and String(r2.by.missed[0].why) == "slow", "5.0 m/s: told %s" % [r2.by.get("missed", [])])
	check(LineScore.missed_words("fast", "coping") == "Too fast for the coping" and LineScore.missed_words("slow", "coping") == "Too slow for the coping", "the words")


## LOCK held from the flat: the manual that came of it ends where the wall begins, and LOCK is for the lip.
func test_a_manual_up_a_wall_is_none() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	for i in [1, 2]:
		sim.reset(Vector3(40.0 * i, 0, -2), F, 7.3)
		sim.push_rest = 9.0
		var up := [0.0]
		var r := _watch(sim, 1.9, [[0.1, "lock", true]], func(s):
			if s.manual != 0: up[0] = maxf(up[0], s.pos.y))
		check(r.by.has("manual"), "LOCK on the flat is a manual")
		check(up[0] < 0.25, "carried up the wall to %.2f m" % up[0])
		check(_stalled(r) and r.bail == "", "and then the lip: %s %s" % [r.bail, r.by.keys()])


## Rolling over the coping at a walk he drops in: he tips about it and is on the wall; he does not fall to its foot.
func test_drop_in() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	var worst := 0.0
	for i in hs.size():
		for sp: float in [0.8, 1.4, 2.2, 3.0, 4.0]:
			for deg: float in [0.0, 20.0, -35.0]:
				var d := (-F).rotated(Vector3.UP, deg_to_rad(deg))
				sim.reset(Vector3(40.0 * i, hs[i] + 0.01, -8.0 - float(WALLS[i][0]) * sin(deg_to_rad(WALLS[i][1])) - 1.2), d, sp)
				sim.push_rest = 99.0
				var air := [0.0, 0.0, 0.0, Vector3.ZERO, 0.0]
				var R: float = WALLS[i][0]
				var r := _watch(sim, 4.0, [], func(s):
					if s.pos.y < hs[i] - 0.1 and s.pos.y > 0.3 and s.state == SkaterSim.S.AIR:
						air[0] += DT
					# how far off the wall he is
					if s.pos.y < hs[i] - 0.3 and s.pos.y > 0.05 and s.pos.z < -8.0:
						var y: float = minf(s.pos.y, R)
						if y < R:
							air[1] = maxf(air[1], R - Vector2(s.pos.z + 8.0, R - y).length())
					if air[3] != Vector3.ZERO:
						air[2] = maxf(air[2], (s.pos + s.snap_off - air[3]).length() / DT)
						air[4] = maxf(air[4], rad_to_deg(s.up.angle_to(air[5])) if air.size() > 5 else 0.0)
					air[3] = s.pos + s.snap_off
					if air.size() < 6: air.append(s.up)
					air[5] = s.up)
				check(r.by.has("drop_in") and r.bail == "" and r.stumble == "", "wall %d %.1f m/s %.0f deg: %s %s" % [i, sp, deg, r.bail, r.by.keys()])
				check(air[0] < 0.05, "wall %d %.1f m/s %.0f deg: %.2f s in the air" % [i, sp, deg, air[0]])
				check(air[2] < 9.0, "wall %d %.1f m/s: the board moved at %.1f m/s" % [i, sp, air[2]])
				check(air[4] < 9.5, "wall %d %.1f m/s: turned %.1f degrees in a tick" % [i, sp, air[4]])
				check(sim.pos.y < 0.2 and sim.vel.length() > 2.0, "wall %d %.1f m/s: at %.2f m, %.1f m/s" % [i, sp, sim.pos.y, sim.vel.length()])
				worst = maxf(worst, air[1])
	info["furthest off the wall"] = snappedf(worst, 0.01)
	check(worst < 0.20, "%.2f m off the wall on the way down" % worst)
	# fast he flies, with LOCK or POP he does what that says
	sim.reset(Vector3(40.0, hs[1] + 0.01, -13.0), -F, 7.2)
	sim.push_rest = 99.0
	var r5 := _watch(sim, 1.5)
	check(not r5.by.has("drop_in"), "at 7.2 m/s he flies")
	for q: Array in [[5.4, 0.0, false], [5.4, 1.0, true], [6.6, 1.0, false]]:
		sim.reset(Vector3(40.0, hs[1] + 0.01, -8.0 - float(WALLS[1][0]) * sin(deg_to_rad(WALLS[1][1])) - 1.4), -F, q[0])
		sim.push_rest = 99.0
		var r6 := _watch(sim, 1.5, [[0.0, "y", q[1]]])
		check(r6.by.has("drop_in") == q[2], "at %.1f m/s, forward %s: %s" % [q[0], "held" if q[1] > 0.0 else "not held", "drops in" if r6.by.has("drop_in") else "flies"])


## Dropping in does not stop him (the prover, Nov 28: "5.97 m/s, two ticks later 1.82, then 1.5 cm a tick instead of 5"): from tick to tick he is never more than a metre a second slower,
## and over the lip never under half of what he came with (48 % of it at the least); what he has on the wall is what he came with and the height, less what the tail costs.
func test_a_drop_in_does_not_stop_him() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	for i in hs.size():
		for sp: float in [1.4, 2.5, 4.0, 4.4, 5.2, 5.9]:
			sim.reset(Vector3(40.0 * i, hs[i] + 0.01, -8.0 - float(WALLS[i][0]) * sin(deg_to_rad(WALLS[i][1])) - 1.4), -F, sp)
			sim.push_rest = 99.0
			var at := [Vector3.INF, 99.0, 0.0, -1.0, 0.0]
			# (faster than 4.8 m/s it takes forward held: else he flies off it, as its shape says)
			var r := _watch(sim, 1.6, [[0.0, "y", 1.0]] if sp > 4.8 else [], func(s):
				if at[0] != Vector3.INF:
					var v: float = (s.pos - at[0]).length() / DT
					if s.drop_t >= 0.0:
						at[1] = minf(at[1], v)
					if at[3] >= 0.0 and (s.drop_t >= 0.0 or at[4] > 0.0):
						at[2] = maxf(at[2], at[3] - v)
					at[4] = 0.1 if s.drop_t >= 0.0 else maxf(at[4] - DT, 0.0)
					at[3] = v
				at[0] = s.pos)
			check(r.by.has("drop_in") and r.bail == "" and r.stumble == "", "wall %d %.1f m/s: %s %s" % [i, sp, r.bail, r.by.keys()])
			info["wall %d %.1f m/s" % [i, sp]] = "slowest %.1f, at most %.2f slower in a tick" % [at[1], at[2]]
			# (at a walk he tips over the tail he has set)
			check(at[1] > sp * (0.48 if sp >= 4.0 else 0.38), "wall %d %.1f m/s: %.1f m/s over the lip" % [i, sp, at[1]])
			check(at[2] < 1.0, "wall %d %.1f m/s: %.2f m/s slower from one tick to the next" % [i, sp, at[2]])


## A coping that runs all round something (a pier, a pool: seven in the level, and the rehearsal's ten tries were at them) has no way out of its
## own, only one at every point. It is a coping all the same.
func test_a_coping_all_round_is_a_coping() -> void:
	var k := TestKit.new(holder)
	var h := k.quarter("smooth", Vector3(0, 0, -8), F, 14.0, 1.8, 84.0, 4.0)
	k.plane("concrete", -60, -60, 60, 60)
	k.commit()
	await tree.physics_frame
	await tree.physics_frame
	var es := EdgeSet.new()
	var e: Dictionary = k.edges[0]
	# the lip, and round behind it and back
	var a: Vector3 = e.pts[0]
	var b: Vector3 = e.pts[1]
	var back := F * 4.0
	var P := es.add_polyline(PackedVector3Array([a, b, b + back, a + back, a]), "coping", "granite", Vector3.ZERO, Vector3.UP, 0.0, true, "Pier", 3)
	P.outs = PackedVector3Array([-F, -F, F, F, -F])
	es.build()
	check(not P.bar(), "a coping all round is no bar")
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(holder.get_world_3d()), es)
	for sp: float in [6.0, 6.6, 7.2]:
		sim.reset(Vector3(0, 0, -5), F, sp)
		sim.push_rest = 9.0
		var r := _watch(sim, 2.0, [[0.4, "lock", true]])
		check(_stalled(r) and r.bail == "", "%.1f m/s: %s %s" % [sp, r.bail, r.by.keys()])
	sim.reset(Vector3(0, h + 0.01, -11.0), -F, 1.8)
	sim.push_rest = 99.0
	var r2 := _watch(sim, 2.0)
	check(r2.by.has("drop_in") and r2.bail == "", "dropped in from it: %s %s" % [r2.bail, r2.by.keys()])


## From standing at a bowl's edge: nobody pushes by himself just before he drops in, so that rolling slowly at it he arrives slowly.
func test_nobody_pushes_at_a_lip() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	for sp: float in [0.6, 1.5, 2.5]:
		sim.reset(Vector3(40.0, hs[1] + 0.01, -8.0 - 1.8 - 1.9), -F, sp)
		var fast := [0.0]
		var r := _watch(sim, 5.0, [], func(s):
			if s.pos.y > hs[1] - 0.05 and s.drop_t < 0.0: fast[0] = maxf(fast[0], s.vel.length()))
		check(r.by.has("drop_in") and r.bail == "", "at %.1f m/s: %s %s" % [sp, r.bail, r.by.keys()])
		check(fast[0] < 3.5, "at %.1f m/s he pushed to %.1f before the lip" % [sp, fast[0]])


## With LOCK the pop at a lip is the size the coping needs, however long he loaded it and however fast he comes.
func test_with_lock_the_pop_at_the_lip_fits() -> void:
	var k := TestKit.new(holder)
	var hs := _kit(k)
	var sim := await make_sim(k)
	var n := 0
	var got := 0
	for i in hs.size():
		for sp: float in [5.6, 6.0, 6.4, 6.8, 7.2]:
			var at := _at_lip(sim, 40.0 * i, hs[i], sp, F)
			if at[0] < 0.0 or at[1] > 4.2:
				continue
			for early: float in [0.16, 0.08, 0.0]:
				sim.reset(Vector3(40.0 * i, 0, -5), F, sp)
				sim.push_rest = 9.0
				var tp: float = at[0] - early
				var r := _watch(sim, at[0] + 1.6, [[tp - 0.6, "pop", true], [tp, "pop", false], [tp - 0.02, "lock", true]])
				n += 1
				got += int(_stalled(r) and r.bail == "")
	info["stalls"] = "%d of %d" % [got, n]
	check(n > 25 and got >= int(n * 0.88), "%d of %d" % [got, n])


## Half a turn on to the coping has a name of its own, and an air on to it is named by both.
func test_the_names_on_a_coping() -> void:
	for c: Array in [[180.0, "Backside Disaster"], [-180.0, "Frontside Disaster"], [0.0, "Air to Axle Stall"]]:
		var sc := LineScore.new()
		sc.start(60.0)
		sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": true, "group": 5, "late": false})
		sc.on_event({"e": "lock", "t": 0.7, "pos": Vector3.ZERO, "type": "5050", "fs": true, "group": 5, "kind": "coping", "speed": 0.0, "spin": c[0], "poly": 5, "ground": true, "stall": true, "over": [], "height": 0.5, "dist": 0.3, "drop": 0.0, "up": Vector3.UP, "vert": true})
		sc.on_event({"e": "grind_end", "t": 2.0, "pos": Vector3.ZERO, "why": "drop", "type": "5050", "dur": 1.2, "len": 0.0, "poly": 5, "fs": true, "kind": "coping", "group": 5, "stall": true})
		check(sc.items.size() == 1 and String(sc.items[0].name) == c[1], "turned %.0f: %s" % [c[0], sc.items])
