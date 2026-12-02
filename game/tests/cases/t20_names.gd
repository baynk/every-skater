extends TestCase
## Words that are true (the first critic, rounds/01/critic/verdict.md, section 8): "the same jump from the same side onto the East
## Hubba is Frontside 5-0 once and Backside 5-0 once"; and by skateboarding's own rule a slide is named by the side the skater came
## from, with no exception for boardslides ("a frontside boardslide ... approaches with their chest to the rail", Wikipedia, Frontside
## and backside; he then slides backwards). Written before the code that answers it.

const F := Vector3(0, 0, -1)


## One try: from `at`, heading `deg` off -z, POP let go at 0.5 s, LOCK from `lock_at`, with the stick held. What locked, or {}.
func _try(sim: SkaterSim, at: Vector3, deg: float, stick: Vector2, lock_at := 0.62, switch := false, speed := 5.5) -> Dictionary:
	var a := deg_to_rad(deg)
	sim.reset(at, Vector3(sin(a), 0, -cos(a)), speed)
	sim.switched = switch
	sim.push_rest = 9.0
	var got := [{}]
	run(sim, 1.5, [[0.2, "pop", true], [0.5, "pop", false], [lock_at, "lock", true], [lock_at, "x", stick.x], [lock_at, "y", stick.y]], 60, func(s):
		for e in s.events:
			if e.e == "lock" and got[0].is_empty():
				got[0] = e.duplicate()
				got[0].x = s.pos.x
		s.events.clear())
	return got[0]


## Onto a hubba half a metre wide with an edge on both sides: the side he comes from names it, whichever of its edges he lands on.
func test_a_grind_is_named_by_the_side_he_came_from() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-0.25, 0, -50), Vector3(0.25, 0.42, 30), true)
	k.rail("steel", PackedVector3Array([Vector3(20, 0.45, 30), Vector3(20, 0.45, -50)]), 0.025, false)
	var sim := await make_sim(k)
	var near_edge := 0
	var far_edge := 0
	var on_rail := 0
	for switch: bool in [false, true]:
		for side: float in [-1.0, 1.0]:
			for deg: float in [6.0, 12.0, 18.0, 24.0]:
				for off: float in [0.35, 0.5, 0.65, 0.8, 1.0, 1.2]:
					for stick: Vector2 in [Vector2.ZERO, Vector2(0, -1)]:
						var d := deg_to_rad(deg)
						# where he lets go of POP he is `off` from the hubba's middle
						var from := Vector3(side * off, 0, 4.0) - Vector3(-side * sin(d), 0, -cos(d)) * 2.75
						if absf(from.x) < 0.36:
							continue
						# regular: the chest is on the right of the way he rolls; from the left the hubba is before it
						var front: bool = (side < 0.0) != switch
						var e := _try(sim, from, -side * deg, stick, 0.62, switch)
						if not e.is_empty():
							if signf(e.x) == side: near_edge += 1
							else: far_edge += 1
							check(e.fs == front, "%s, from the %s at %.0f deg, %.2f m: %s lands on the edge at x %.2f and is called %s" % ["switch" if switch else "regular", "left" if side < 0.0 else "right", deg, off, e.type, e.x, "frontside" if e.fs else "backside"])
						e = _try(sim, from + Vector3(20, 0, 0), -side * deg, stick, 0.62, switch)
						if not e.is_empty() and e.kind == "rail":
							on_rail += 1
							check(e.fs == front, "rail, %s, from the %s: %s" % ["switch" if switch else "regular", "left" if side < 0.0 else "right", "frontside" if e.fs else "backside"])
	info["locks"] = [near_edge, far_edge, on_rail]
	check(near_edge > 20 and far_edge > 6 and on_rail > 20, "too few locks to say: near %d, far %d, rail %d" % [near_edge, far_edge, on_rail])


## Down from the top of a pad onto its edge: the edge on the chest's side is frontside.
func test_from_the_top_of_a_pad_too() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-3, 0, -50), Vector3(3, 0.42, 30), true)
	var sim := await make_sim(k)
	var n := 0
	for side: float in [-1.0, 1.0]:
		for deg: float in [6.0, 12.0, 18.0]:
			for off: float in [0.3, 0.5, 0.8]:
				var d := deg_to_rad(deg)
				var from := Vector3(side * (3.0 - off), 0.42, 4.0) - Vector3(side * sin(d), 0, -cos(d)) * 2.75
				var e := _try(sim, from, side * deg, Vector2.ZERO)
				if e.is_empty():
					continue
				n += 1
				check(e.fs == (side > 0.0), "from the top to the edge on the %s: %s" % ["right" if side > 0.0 else "left", "frontside" if e.fs else "backside"])
	info["locks"] = n
	check(n >= 6, "only %d locks" % n)


## Sat onto a kerb from the ground: by where he is, not by where he last left the ground.
func test_from_the_ground_by_where_he_is() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0, 0, -50), Vector3(3, 0.14, 30), true)
	var sim := await make_sim(k)
	var n := 0
	for deg: float in [4.0, 8.0, 12.0]:
		for lock_at: float in [0.3, 0.5, 0.7]:
			var d := deg_to_rad(deg)
			sim.reset(Vector3(-0.15, 0, 6) - Vector3(sin(d), 0, -cos(d)) * 4.0, Vector3(sin(d), 0, -cos(d)), 5.0)
			sim.push_rest = 9.0
			sim.takeoff_pos = Vector3(2.0, 0.0, 12.0)
			var got := [{}]
			run(sim, 2.0, [[lock_at, "lock", true]], 60, func(s):
				for e in s.events:
					if e.e == "lock" and got[0].is_empty():
						got[0] = e.duplicate()
				s.events.clear())
			if not got[0].is_empty() and got[0].ground:
				n += 1
				check(got[0].fs == true, "slappy with the kerb on his chest's side is called backside")
	info["locks"] = n
	check(n >= 3, "only %d slappies" % n)


## No exception for boardslides: chest to the rail as he comes is frontside, for all of them.
func test_slides_are_named_like_grinds() -> void:
	for type: String in ["board", "lip", "noseslide", "tailslide", "5050", "smith"]:
		for fs: bool in [true, false]:
			var nm := LineScore.grind_name({"type": type, "fs": fs})
			check(nm.begins_with("Frontside " if fs else "Backside "), "%s from %s side is called %s" % [type, "the chest's" if fs else "the back's", nm])
	# and drawn so: the nose goes over on the side the ledge is, the tail for a lipslide
	check(RiderAnimator._yaw_of("board", 1.0) < 0.0 and RiderAnimator._yaw_of("lip", 1.0) > 0.0, "the nose of a boardslide is not over the ledge")
