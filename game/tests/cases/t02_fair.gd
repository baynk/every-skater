extends TestCase
## Fair falls, honest lips, kerbs and one button. Written from research/complaints.md before the code.

const F := Vector3(0, 0, -1)


func _again(k: TestKit) -> SkaterSim:
	var es := EdgeSet.new()
	for e in k.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var s := SkaterSim.new()
	s.setup(WorldQuery.new(holder.get_world_3d()), es)
	return s


func _watch(sim: SkaterSim, secs: float, script: Array = [], fps := 60) -> Dictionary:
	var r := {"events": [], "bail": "", "stumble": false, "minspeed": 99.0}
	run(sim, secs, script, fps, func(s):
		for e in s.events:
			r.events.append(e)
			if e.e == "bail": r.bail = e.why
			if e.e == "stumble": r.stumble = true
		s.events.clear())
	return r


## Into a wall below 2.5 m/s (measured into the wall): never a fall, at any angle.
func test_slow_contact_never_falls() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("brick", Vector3(-20, 0, -11), Vector3(20, 3, -10), false)
	k.box("granite", Vector3(-20, 0, 29), Vector3(20, 0.45, 31), true)
	var sim := await make_sim(k)
	for deg in [0.0, 20.0, 40.0, 60.0, 80.0]:
		for into in [0.8, 1.6, 2.3]:
			var sp: float = minf(into / maxf(cos(deg_to_rad(deg)), 0.05), 9.0)
			var d := Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg)))
			sim.reset(Vector3(-4, 0, -8.6), d, sp)
			sim.push_rest = 9.0
			var r := _watch(sim, 1.2, [[0.0, "y", -0.3]])
			check(r.bail == "", "fell against a wall at %.1f m/s, %d deg: %s" % [into, deg, r.bail])
			sim.reset(Vector3(-4, 0, 27.6), Vector3(d.x, 0, -d.z), sp)
			sim.push_rest = 9.0
			r = _watch(sim, 1.2, [[0.0, "y", -0.3]])
			check(r.bail == "", "fell against a ledge at %.1f m/s, %d deg: %s" % [into, deg, r.bail])


## Between 2.5 and 5 m/s: a stumble that keeps some speed. Above: a fall with a cause.
func test_medium_contact_stumbles() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("brick", Vector3(-20, 0, -11), Vector3(20, 3, -10), false)
	k.box("granite", Vector3(-20, 0, 29), Vector3(20, 0.45, 31), true)
	var sim := await make_sim(k)
	for into in [3.2, 4.4]:
		sim.reset(Vector3(-4, 0, -8.0), F, into)
		sim.push_rest = 9.0
		var r := _watch(sim, 1.0)
		check(r.stumble and r.bail == "", "wall at %.1f m/s should be a stumble (bail %s)" % [into, r.bail])
		sim.reset(Vector3(-4, 0, 27.0), -F, into)
		sim.push_rest = 9.0
		r = _watch(sim, 1.0)
		check(r.stumble and r.bail == "", "ledge at %.1f m/s should be a stumble (bail %s)" % [into, r.bail])
	sim.reset(Vector3(-4, 0, -6.0), F, 7.5)
	var r2 := _watch(sim, 1.0)
	check(r2.bail != "", "a wall at 7.5 m/s should be a fall")
	sim.reset(Vector3(-4, 0, 25.0), -F, 7.0)
	r2 = _watch(sim, 1.0)
	check(r2.bail != "", "a ledge at 7 m/s should be a fall")


## Glancing walls only cost the speed that went into them.
func test_glancing_wall_keeps_speed() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("brick", Vector3(-40, 0, -11), Vector3(40, 3, -10), false)
	var sim := await make_sim(k)
	# (at 35 degrees he used to slide along it as if it were nothing, "silent turns at posts, blocks and corners" to the first
	# critic: it is a foot down now, and not a fall)
	for deg in [10.0, 20.0, 28.0, 35.0]:
		var a := deg_to_rad(90.0 - deg)
		sim.reset(Vector3(-20, 0, -9.0), Vector3(sin(a), 0, -cos(a)), 6.0)
		sim.push_rest = 9.0
		var r := _watch(sim, 1.0)
		check(r.bail == "", "fell along a wall at %d deg: %s" % [deg, r.bail])
		if deg > 30.0:
			check(r.stumble, "%d deg into a wall at 6 m/s, and he did not feel it" % deg)
			continue
		check(sim.vel.length() > 6.0 * cos(deg_to_rad(deg)) * 0.86, "lost too much along a wall at %d deg: %.2f" % [deg, sim.vel.length()])
		info["keep_%d" % deg] = snappedf(sim.vel.length() / 6.0, 0.01)


## Neutral at the lip comes back to the same wall; forward from 0.15 s before to 0.10 s after goes over.
func test_lip_decides_once() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var h := k.quarter("concrete", Vector3(0, 0, -10), F, 24, 2.4, 86.0, 5.0)
	var sim := await make_sim(k)
	for sp in [7.6, 8.4, 9.2]:
		# find when it leaves the lip
		sim.reset(Vector3(0, 0, -2), F, sp)
		sim.push_rest = 9.0
		var t_lip := [-1.0]
		run(sim, 3.0, [], 60, func(s):
			if s.state == SkaterSim.S.AIR and t_lip[0] < 0.0: t_lip[0] = s.time)
		check(t_lip[0] > 0.0, "never left the lip at %.1f" % sp)
		for c in [["none", 99.0, false], ["held all the way", 50.0, false], ["early", -0.40, false], ["just before", -0.10, true], ["at", 0.0, true], ["just after", 0.07, true]]:
			var s2 := _again(k)
			s2.reset(Vector3(0, 0, -2), F, sp)
			s2.push_rest = 9.0
			var script: Array = []
			if c[1] == 50.0:
				script = [[0.0, "y", 1.0]]
			elif c[1] < 90.0:
				script = [[t_lip[0] + c[1] - 0.02, "y", 1.0], [t_lip[0] + c[1] + 0.06, "y", 0.0]]
			var land := {"y": -9.0, "n": 0.0}
			var bail := [""]
			run(s2, t_lip[0] + 2.4, script, 60, func(s):
				for e in s.events:
					if e.e == "land" and land.y < -8.0:
						land.y = s.pos.y
						land.n = s.up.y
					if e.e == "bail": bail[0] = e.why
				s.events.clear())
			check(bail[0] == "", "%s at %.1f: fell: %s" % [c[0], sp, bail[0]])
			if c[2]:
				check(land.y > h - 0.1, "%s at %.1f should be over on the deck, landed at y %.2f" % [c[0], sp, land.y])
			else:
				check(land.y < h - 0.02 and land.y > -5.0, "%s at %.1f should be back on the wall, landed at y %.2f" % [c[0], sp, land.y])


## Forward with nothing to land on behind the lip does nothing.
func test_forward_over_nothing_does_nothing() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	# a wall of transition with a drop of nine metres right behind it
	k.plane("concrete", -60, -260, 60, -60, -60.0)
	var h := k.quarter("concrete", Vector3(0, 0, -57.2), F, 24, 2.4, 86.0, 0.12)
	var sim := await make_sim(k)
	sim.reset(Vector3(0, 0, -49), F, 8.4)
	sim.push_rest = 9.0
	var y := [99.0]
	run(sim, 3.6, [[0.6, "y", 1.0], [1.6, "y", 0.0]], 60, func(s): y[0] = minf(y[0], s.pos.y))
	check(y[0] > -0.5, "was sent over an edge with nothing behind it (y %.1f)" % y[0])


## Rolling off the deck into the transition is a drop-in, at walking pace or fast.
func test_drop_in() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var h := k.quarter("concrete", Vector3(0, 0, -10), F, 24, 2.4, 86.0, 6.0)
	var sim := await make_sim(k)
	for sp in [1.2, 2.0, 3.5]:
		sim.reset(Vector3(0, h + 0.02, -16.0), -F, sp)
		sim.push_rest = 9.0
		var r := _watch(sim, 5.0)
		check(r.bail == "", "drop-in at %.1f m/s fell: %s" % [sp, r.bail])
		check(sim.pos.y < 0.2, "drop-in at %.1f never came down (y %.2f)" % [sp, sim.pos.y])


## Hanging up: wheels that come down within 8 cm of the lip roll over it.
func test_small_hang_up_rolls_over() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var h := k.quarter("concrete", Vector3(0, 0, -10), F, 24, 2.4, 80.0, 5.0)
	var sim := await make_sim(k)
	var falls := 0
	for i in 24:
		sim.reset(Vector3(-6 + i * 0.5, 0, -2), F, 7.0 + i * 0.10)
		sim.push_rest = 9.0
		var r := _watch(sim, 4.0)
		if r.bail != "":
			falls += 1
	check(falls == 0, "%d of 24 straight airs at different speeds fell" % falls)


## LOCK beside a kerb: an edge wins only if the board really meets it, otherwise it is a manual,
## and it is never anything else. 1,000 landings.
func test_lock_beside_kerbs() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -200, 200, 200)
	k.box("granite", Vector3(-100, 0, -0.6), Vector3(100, 0.15, 0.0), true)
	var sim := await make_sim(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var bad := 0
	var falls := 0
	var grinds := 0
	var manuals := 0
	var why := {}
	for i in 1000:
		var off := rng.randf_range(-1.0, 1.6)
		var deg := rng.randf_range(-12.0, 12.0)
		var a := deg_to_rad(90.0 + deg)
		sim.reset(Vector3(-40, 0.15 if off < 0.0 and off > -0.6 else 0.0, off), Vector3(sin(a), 0, -cos(a)), rng.randf_range(4.0, 8.0))
		var hold := rng.randf_range(0.06, 0.4)
		var got := {"lock": "", "dl": 0.0, "manual": false, "bail": "", "pull": 0.0, "turn": 0.0}
		# (1.65 s: a manual nobody balances lasts 1.2 s, and he is down 0.17 to 0.25 s sooner since the jump takes what a jump takes)
		run(sim, 1.65, [[0.1, "pop", true], [0.1 + hold, "pop", false], [0.18 + hold, "lock", true]], 60, func(s):
			for e in s.events:
				if e.e == "lock" and got.lock == "":
					got.lock = e.type
					# (further than the old 0.13 m only with the wood over it: 0.1025 m across and 0.36 along the board as it was turned; 56 of the 222 are, 0.131 to 0.159 m, turned by 5 to 12 degrees)
					got.dl = maxf(e.moved, 9.0 if e.dist > maxf(0.13, 0.1025 * sqrt(1.0 - got.turn * got.turn) + 0.36 * got.turn) else 0.0)
				elif e.e == "manual" and got.lock == "": got.manual = true
				elif e.e == "bail": got.bail = e.why
			got.turn = absf(s.fwd.z)
			s.events.clear())
		if got.lock != "":
			grinds += 1
			if got.dl > 0.12: bad += 1
		elif got.manual: manuals += 1
		if got.bail != "":
			falls += 1
			why[got.bail] = int(why.get(got.bail, 0)) + 1
	info["why"] = why
	check(bad == 0, "%d locks that moved him further than 12 cm, or from further than 13 without the wood over it" % bad)
	check(grinds > 150 and manuals > 150, "grinds %d manuals %d: one of them never happens" % [grinds, manuals])
	check(falls <= 10, "%d of 1000 fell" % falls)
	info["grinds"] = grinds
	info["manuals"] = manuals
	info["falls"] = falls


## Rolling at a kerb with LOCK is a slappy: the trucks climb on and grind.
func test_slappy() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -200, 200, 200)
	k.box("granite", Vector3(-100, 0, -0.6), Vector3(100, 0.15, 0.0), true)
	var sim := await make_sim(k)
	for deg in [12.0, 20.0, 30.0]:
		var a := deg_to_rad(90.0 - deg)
		sim.reset(Vector3(-40, 0, 0.5 + 5.0 * sin(deg_to_rad(deg)) * 0.7), Vector3(sin(a), 0, -cos(a)), 5.0)
		# (three seconds of it without a hand on the balance is a fall now: the first second is what is looked at)
		var r := _watch(sim, 2.2, [[0.2, "lock", true]])
		var locked := false
		for e in r.events:
			if e.e == "lock": locked = true
		check(locked and r.bail == "", "no slappy at %d degrees (%s)" % [deg, r.bail])


## Standing against a wall is never the end of it: hold forward and the skater gets away. (Found by the proving programs.)
func test_nobody_is_stuck_beside_a_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("brick", Vector3(-4, 0, -5.5), Vector3(4, 3, -4.5), false)
	var sim := await make_sim(k)
	for c in [[Vector3(-2.729767, 0, -4.217481), Vector3(0.966455, 0, -0.256835)], [Vector3(0, 0, -4.2), Vector3(0, 0, -1)], [Vector3(1, 0, -4.2), Vector3(0.5, 0, -0.866)], [Vector3(-3.4, 0, -4.2), Vector3(-0.9, 0, -0.436)]]:
		sim.reset(c[0], c[1], 2.0)
		sim.pos = c[0]
		sim.push_rest = 0.0
		var start := sim.pos
		_watch(sim, 6.0, [[0.0, "y", 1.0], [0.0, "push", true]])
		check(sim.pos.distance_to(start) > 4.0 and sim.vel.length() > 2.0, "stuck at %s, speed %.2f" % [str(sim.pos), sim.vel.length()])


## A run after another run is the same run: reset leaves nothing behind.
func test_reset_forgets_everything() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(1.0, 0, -18), Vector3(1.6, 0.42, -8), true)
	k.box("brick", Vector3(-8, 0, -30), Vector3(8, 3, -29), false)
	k.quarter("smooth", Vector3(20, 0, -8), F, 12.0, 1.8, 84.0, 3.0)
	var a := await make_sim(k)
	var b := _again(k)
	var script := [[0.2, "pop", true], [0.5, "pop", false], [0.55, "flip", true], [0.65, "flip", false], [1.6, "lock", true], [2.4, "lock", false], [2.6, "x", 1.0], [3.0, "x", 0.0]]
	# a has a busy life first: walls, falls, stalls, slides
	for d in [[Vector3(0, 0, 0), F, 8.0], [Vector3(20, 0, 0), F, 7.2], [Vector3(0, 0, -26), F, 3.0], [Vector3(0.6, 0, 6), F, 6.0]]:
		a.reset(d[0], d[1], d[2])
		_watch(a, 2.7, [[0.1, "lock", true], [1.6, "lock", false], [1.7, "right", true], [2.0, "right", false], [2.2, "pop", true], [2.5, "flip", true]])
	a.reset(Vector3(0.6, 0, 6), F, 6.0)
	b.reset(Vector3(0.6, 0, 6), F, 6.0)
	for f in SkaterSim.SNAP:
		check(str(a.get(f)) == str(b.get(f)), "%s is %s after a reset, %s when new" % [f, str(a.get(f)), str(b.get(f))])
	_watch(a, 3.6, script.duplicate(true))
	_watch(b, 3.6, script.duplicate(true))
	check(a.pos == b.pos and a.vel == b.vel, "the same buttons went elsewhere: %s %s" % [str(a.pos), str(b.pos)])
