extends TestCase
## The search on the provers' yard: it finds a run, the same run every time it is asked, a tape that is the run again for anybody
## who plays it; and what is wanted of the run (a goal, hands that are human) is in it.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Search := preload("res://tests/director/lib/search.gd")
const DRigT := preload("res://tests/director/lib/drig.gd")
const Dress := preload("res://tests/director/lib/dress.gd")
const Hands := preload("res://tests/director/lib/hands.gd")
const Book := preload("res://tests/director/lib/book.gd")


## A little park: two ledges, a rail, two pads, all with a lot of room round them.
## (Room for who goes straight on for 14 s, too: until Nov 27 the floor ended at 40 m, a search that went north fell off it after 11 s, and whether a seed came to
## the horn was luck.)
func _park() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-80, -60, 80, 110)
	var boxes := {"Ledge West": [Vector3(-14, 0, -12), Vector3(-12.8, 0.38, -3)], "Ledge East": [Vector3(13, 0, 2), Vector3(14.2, 0.42, 12)], "Pad North": [Vector3(-4, 0, 14), Vector3(4, 0.20, 18)], "Pad South": [Vector3(-3, 0, -20), Vector3(3, 0.24, -15)]}
	var g := 0
	for n: String in boxes:
		g += 1
		s.group = g
		s.part(n, "granite", g)
		s.box(boxes[n][0], boxes[n][1])
		s.box_edges(boxes[n][0], boxes[n][1], n)
		s.meta.groups[str(g)] = {"name": n, "kind": "ledge", "zone": "lot"}
	s.group = 5
	s.part("Rail", "steel", 5)
	s.bar(Vector3(-5, 0.36, 0), Vector3(5, 0.36, 0), 0.03, true, "Rail")
	s.meta.groups["5"] = {"name": "Rail", "kind": "rail", "zone": "lot"}
	s.meta.zones = [{"name": "lot", "area": [[-80, -60], [80, -60], [80, 110], [-80, 110]]}]
	s.meta.spawns = [{"name": "start", "zone": "lot", "pos": [0, 0, -30], "dir": [0, 0, 1], "speed": 5.0}]
	return s


func _world():
	for c in holder.get_children():
		c.free()
	var w = _park().world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _find(w, pl: Places, route: Dictionary, seed_: int, ticks := 36000, secs := 14.0, ways = null) -> Search:
	var s := Search.new()
	s.setup(w, pl)
	s.ways = ways
	s.width = 3
	s.sure = 2
	s.sure_min = 1
	s.ticks_all = ticks
	s.secs = secs
	s.begin(route, seed_)
	s.run()
	return s


func test_it_finds_the_same_run_again() -> void:
	var w = await _world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var route := {"name": "t", "start": at, "goals": []}
	var one := _find(w, pl, route, 5)
	check(one.finals.size() > 0, "it comes to the horn")
	if one.finals.is_empty():
		return
	one.rig.restore(one.finals[0].save)
	var tape: PackedByteArray = one.rig.tape.duplicate()
	var two := _find(w, pl, route, 5)
	two.rig.restore(two.finals[0].save)
	check(two.rig.tape == tape, "the same seed finds the same run")
	# (Nov 27: with 36,000 ticks for 14 s and three states a second seed 6 does not come to the horn since the moves are drawn from more: the next that does)
	var three: Search = null
	var none := 0
	for other: int in [6, 7, 8, 9]:
		three = _find(w, pl, route, other)
		if not three.finals.is_empty():
			break
		none += 1
	info["seeds that did not come to the horn"] = none
	check(none <= 0, "another seed comes to the horn: %d did not" % none)
	if three.finals.is_empty():
		return
	three.rig.restore(three.finals[0].save)
	check(three.rig.tape != tape, "another seed another one")
	# anybody who plays it has the same run
	var d := Dress.play(w, at, 14.0, tape, pl)
	check(d.state == one.rig.state_text(), "played from nothing it is the same run")
	check(d.falls == 0 and d.stumbles == 0, "nobody falls")
	# (Nov 27, in the app: a stick that was not let be in the first picture of the run chose another start on the page before it)
	var at_rest := true
	for k in Search.REST * 3:
		at_rest = at_rest and tape[k] == ([128, 128, 0][k % 3])
	check(at_rest and one.plan_of(one.finals[0])[0].k == "wait", "for a fifth of a second nobody does anything")
	check(d.tricks.size() >= 4, "something is done: %d tricks" % d.tricks.size())
	var l := Hands.limits(tape)
	check(l.short == 0 and l.jumps == 0 and int(l.rate) <= 6, "with human hands: %s" % [l])
	info["tricks"] = d.tricks.size()
	info["points"] = d.total


func test_a_goal_is_gone_for() -> void:
	var w = await _world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	# the one furthest away from him
	var far := pl.group_named("Pad North")
	var fd := pl.middle_of(far).distance_to(Vector3(0, 0, -30))
	check(far == 3, "it is known by its name")
	var s := _find(w, pl, {"name": "t", "start": at, "goals": [{"spot": pl.name_of(far), "by": 9.0, "worth": 3.0}]}, 3, 70000)
	check(s.finals.size() > 0 and int(s.finals[0].goal) == 1, "it has been to %s (%.0f m away)" % [pl.name_of(far), fd])


## Behind a wall with one door in it: where the way there is known he is there in time, and has done things on the way.
func test_he_finds_the_way_round() -> void:
	for c in holder.get_children():
		c.free()
	var s0 := _park()
	s0.group = 0
	s0.part("wall", "brick", 0)
	s0.box(Vector3(-40, 0, 20), Vector3(22, 3.5, 20.5))
	s0.box(Vector3(26, 0, 20), Vector3(40, 3.5, 20.5))
	var w = s0.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	var pl := Places.new()
	pl.setup(w)
	var ways := preload("res://tests/director/lib/ways.gd").new()
	ways.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var s := _find(w, pl, {"name": "t", "start": at, "goals": [{"pos": [-6.0, 0.0, 30.0], "r": 4.0, "by": 14.0, "worth": 2.0}]}, 3, 110000, 22.0, ways)
	check(s.finals.size() > 0 and int(s.finals[0].goal) == 1, "he has been behind the wall")
	if s.finals.is_empty():
		return
	s.rig.restore(s.finals[0].save)
	check(s.rig.landed.size() >= 8, "and did things on the way: %d tricks" % s.rig.landed.size())
	info["tricks"] = s.rig.landed.size()


## What cannot be had is given up after a while, and the next thing is gone for.
func test_what_cannot_be_had_is_given_up() -> void:
	var w = await _world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var s := _find(w, pl, {"name": "t", "start": at, "goals": [{"spot": "Pad South", "kind": "wall", "by": 1.0, "give_up": 2.0}, {"spot": "Rail", "by": 9.0, "worth": 2.0}]}, 3, 60000)
	check(s.finals.size() > 0 and int(s.finals[0].goal) == 2 and int(s.finals[0].missed) == 1, "the first is given up, the second done: %s" % [[s.finals[0].goal, s.finals[0].missed] if s.finals.size() > 0 else []])


func test_what_is_banned_is_let_be() -> void:
	var w = await _world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var one := _find(w, pl, {"name": "t", "start": at, "goals": []}, 5)
	if one.finals.is_empty():
		check(false, "no run")
		return
	one.rig.restore(one.finals[0].save)
	var on := 0
	for q: Dictionary in one.rig.landed:
		if int(q.on) != 0:
			on = int(q.on)
			break
	var two := _find(w, pl, {"name": "t", "start": at, "goals": [], "ban": [pl.name_of(on)]}, 5)
	var did := 0
	for f: Dictionary in two.finals:
		for id in two.plan_of(f):
			if id.k == "go" and int(pl.entries[int(id.e)].group) == on:
				did += 1
	check(did == 0, "%s is not gone for" % pl.name_of(on))


func test_what_a_goal_asks_for() -> void:
	var r: Object = preload("res://tests/director/lib/drig.gd").new()
	r.airs = [[10.0, 1.4, 2.0, 0.0, 2, 4.0, true, 1.0]]
	r.grinds = [[12.0, 3.2, 15.0, "50"]]
	var air := {"kind": "air", "full": 400, "name": "Backside 540 Indy", "t0": 8.6, "t1": 10.0}
	var grind := {"kind": "grind", "full": 300, "name": "Frontside 50-50", "t0": 8.8, "t1": 12.0}
	check(Search.good_for({}, air, r), "nothing asked")
	check(Search.good_for({"kind": "air", "secs": 1.3, "spin": 540, "full": 350}, air, r), "a 540 of 1.4 s")
	check(not Search.good_for({"spin": 720}, air, r), "no 720")
	check(not Search.good_for({"not_before": float(air.t1) + 0.1}, air, r) and Search.good_for({"not_before": float(air.t1) - 0.1}, air, r), "at the end only")
	check(Search.good_for({"not_after": float(air.t1) + 0.1}, air, r) and not Search.good_for({"not_after": float(air.t1) - 0.1}, air, r), "and not too late")
	check(not Search.good_for({"secs": 1.5}, air, r), "not 1.5 s")
	check(not Search.good_for({"kind": "grind"}, air, r), "no grind")
	check(Search.good_for({"kind": "grind", "secs": 3.0}, grind, r), "a grind of 3.2 s")
	check(not Search.good_for({"spin": 180}, grind, r), "50-50 is no spin")
	check(Search.good_for({"kind": "grind", "secs": 3.0, "most": 3.5}, grind, r) and not Search.good_for({"kind": "grind", "secs": 2.0, "most": 3.0}, grind, r), "not longer than that either")


## The last thing of a run that is filmed is the last thing: after it he rolls (that costs nothing), and every trick more takes something.
func test_after_the_last_thing_nothing() -> void:
	var r: Object = preload("res://tests/director/lib/drig.gd").new()
	r.airs = [[115.9, 1.7, 3.2, 0.0, 2, 4.0, true, 1.0], [117.9, 0.8, 0.6, 0.0, 2, 4.0, false, 1.0]]
	var big := {"kind": "air", "full": 500, "name": "Air", "t0": 114.2, "t1": 115.9, "on": 7, "spot": 7}
	var flip := {"kind": "air", "full": 700, "name": "Laser Flip", "t0": 117.1, "t1": 117.9, "on": 9, "spot": 9}
	var before := {"kind": "air", "full": 500, "name": "Air", "t0": 100.0, "t1": 101.6, "on": 7, "spot": 7}
	var g := {"spot": "x", "kind": "air", "secs": 1.6, "not_before": 115.0, "last": true}
	check(Search.after_last(g, 7, [before, flip], 119.0, r) == 0.0, "the last thing has not come yet")
	var rest := Search.after_last(g, 7, [before, big], 119.0, r)
	check(absf(rest - DRigT.idle(119.0 - 115.9)) < 0.001 and rest > 3.0, "rolling away costs nothing: %.2f given back" % rest)
	check(Search.after_last(g, 7, [before, big, flip], 119.0, r) < -6.0, "another trick does")
	var plain := g.duplicate()
	plain.erase("last")
	check(Search.after_last(plain, 7, [before, big, flip], 119.0, r) == 0.0, "only where it is asked for")


## A gap over an obstacle is booked by the score as that obstacle; another way over the same gap as the first.
## What the book knows is always among what is looked at.
func test_what_is_known_is_looked_at() -> void:
	var w = await _world()
	var pl := Places.new()
	pl.setup(w)
	var s := Search.new()
	s.setup(w, pl)
	s.secs = 10.0
	s.begin({"name": "t", "start": 0, "goals": []}, 3)
	var sim := s.rig.sim
	# something that can be gone for from the start
	var fit: Array = []
	for e: Dictionary in s.places.entries:
		if s.places.fits(e, sim.pos, s.heading(), sim.vel.length(), sim.up.y):
			fit.append(e)
	check(fit.size() > 3, "%d can be gone for" % fit.size())
	var e: Dictionary = fit[fit.size() / 2]
	s.book = Book.new()
	s.book.add(Book.key_of(e, s.places.name_of(int(e.group))), 5.0, 1.0, 2.0, s.draw(e))
	var in_list := 0
	for k in 12:
		s.rng.seed = k
		for q: Array in s._candidates({"goal": 0}):
			in_list += int(int(q[0].id) == int(e.id))
	check(in_list == 12, "in %d of 12 lists" % in_list)


## A search that is stopped every few seconds of the run, written to a file and gone on with by another one, finds the same run to the last
## bit (pieces of two minutes, so that others get their turn at the machine).
func test_cut_into_pieces_it_is_the_same_search() -> void:
	var w = await _world()
	var pl := Places.new()
	pl.setup(w)
	var at := {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}
	var route := {"name": "t", "start": at, "goals": [{"spot": "Pad North", "by": 8.0}]}
	var got: Array = []
	var path := "user://d6_piece_%d.ck" % OS.get_process_id()
	for buckets: int in [0, 3]:
		var s: Search = null
		var pieces := 0
		while true:
			s = Search.new()
			s.setup(w, pl)
			s.width = 3
			s.sure = 2
			s.sure_min = 1
			s.ticks_all = 16000
			s.secs = 10.0
			s.stop_buckets = buckets
			s.begin(route, 5)
			if pieces > 0:
				check(s.go_on(path), "it can be gone on with")
			pieces += 1
			if s.run():
				break
			s.put_aside(path)
			if pieces > 20:
				break
		check(buckets == 0 or pieces >= 3, "%d pieces" % pieces)
		check(s.finals.size() > 0, "a run")
		s.rig.restore(s.finals[0].save)
		got.append([s.rig.tape.duplicate(), s.finals.size(), s.mv.total_ticks, s.plan_of(s.finals[0]), s.stats.tries])
	check(got[0][0] == got[1][0], "the same tape")
	check(got[0][1] == got[1][1] and got[0][2] == got[1][2] and got[0][4] == got[1][4], "as many runs, ticks and tries: %s, %s" % [got[0].slice(1, 3), got[1].slice(1, 3)])
	check(var_to_str(got[0][3]) == var_to_str(got[1][3]), "the same plan")
	DirAccess.remove_absolute(path)


## A piece ends before its time is over, not in the middle of a second of the run that takes longer than what is left (Nov 27: four
## pieces of two and of nine minutes were killed with all they had found, under load).
func test_a_piece_ends_in_time() -> void:
	var w = await _world()
	var pl := Places.new()
	pl.setup(w)
	var s := Search.new()
	s.setup(w, pl)
	s.width = 3
	s.sure = 0
	s.ticks_all = 12000
	s.secs = 10.0
	s.begin({"name": "t", "start": {"pos": [0.0, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 5.0}, "goals": []}, 5)
	s.longest = 600000
	s.stop_at = Time.get_ticks_msec() + 300000
	check(not s.run(), "a second of the run that takes ten minutes is not begun with five left")
	check(s._b > 0, "but one is always done")
	s.longest = 0
	s.stop_at = Time.get_ticks_msec() + 600000
	check(s.run() and s.finals.size() > 0, "with time it goes to the end")


## Off a wall with the river behind it he jumps to the land side (46 of 48 tries on the river's parapet ended in the water).
func test_he_gets_off_on_the_side_where_there_is_ground() -> void:
	for c in holder.get_children():
		c.free()
	var s0 := Synth.new()
	s0.part("floor")
	s0.floor_(-20, -40, 0, 40)
	s0.group = 1
	s0.part("Parapet", "granite", 1)
	s0.box(Vector3(-0.3, 0, -20), Vector3(0, 0.45, 20))
	s0.edge([Vector3(-0.3, 0.45, -20), Vector3(-0.3, 0.45, 20)], Vector3(-1, 0, 0), "Parapet")
	s0.group = 2
	s0.part("Block", "granite", 2)
	s0.box(Vector3(-12, 0, -20), Vector3(-11, 0.45, 20))
	s0.edge([Vector3(-12, 0.45, -20), Vector3(-12, 0.45, 20)], Vector3(-1, 0, 0), "Block")
	var w = s0.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	var pl := Places.new()
	pl.setup(w)
	var s := Search.new()
	s.setup(w, pl)
	var seen := {}
	for e: Dictionary in pl.entries:
		if e.how != "grind":
			continue
		var side := s.safe_side(e)
		if int(e.group) == 1:
			# (right of his way is d x up)
			var land := -1.0 if e.r.x > 0.0 else 1.0
			seen[1] = true
			check(side == land, "towards the land: %.0f, going %s" % [side, e.d])
			for k in 30:
				var p := s.draw(e)
				check(float(p.side) * land >= 0.0, "never to the water: %.1f" % p.side)
		else:
			seen[2] = true
			check(side == 0.0, "both sides are ground: %.0f" % side)
	check(seen.size() == 2, "both were looked at")


## What he came to too slowly is not gone for again from there as slowly (a tenth of all tries were that); faster it is.
func test_what_was_too_slow_once() -> void:
	var w = await _world()
	var pl := Places.new()
	pl.setup(w)
	var s := Search.new()
	s.setup(w, pl)
	s.secs = 10.0
	s.begin({"name": "t", "start": 0, "goals": []}, 3)
	var e := {"id": 5, "from": Vector3(0, 0, 0), "how": "lip"}
	check(not s.too_slow(e, 36.0), "nothing is known")
	s.learn_speed(e, 30.0, false)
	check(s.too_slow(e, 29.0) and s.too_slow(e, 30.0) and not s.too_slow(e, 33.0), "30 was not enough")
	s.learn_speed(e, 34.0, false)
	check(s.too_slow(e, 33.0) and not s.too_slow(e, 37.0), "34 neither")
	# (it did come off with less: by another way of doing it)
	s.learn_speed(e, 32.0, true)
	check(not s.too_slow(e, 33.0) and not s.too_slow(e, 32.0) and s.too_slow(e, 25.0), "but 32 was once")
	e.from = s.rig.sim.pos + Vector3(0, -1, 0)
	check(absf(s.energy(e) - s.rig.sim.vel.length_squared() - 2.0 * 9.81) < 0.2, "speed and height together")
	e.from = s.rig.sim.pos + Vector3(0, 0, 6)
	check(absf(s.energy(e) - s.rig.sim.vel.length_squared() - 2.4 * 6.0) < 0.2, "and what he can push on the way")


## A wall whose upper part has a name of its own: the air out of it is booked as what is left last.
class TwoNames:
	var meta := {"gaps": []}
	var key := "two"
	var objects := [{"group": 36}, {"group": 187}]
	var heights := 4.0               # the upper part begins there

	func ray(a: Vector3, b: Vector3) -> Dictionary:
		return {"position": a.lerp(b, 0.5), "collider": self} if a.x < 41.0 else {}

	func who_id(hit: Dictionary) -> int:
		return 1 if hit.position.y > heights - 0.6 else 0


func test_a_lip_is_known_by_what_is_under_it() -> void:
	var pl := Places.new()
	var w := TwoNames.new()
	pl.w = w
	pl.names = {36: "Wall", 187: "Sill"}
	pl.entries = [
		{"id": 0, "group": 36, "how": "lip", "at": Vector3(40, 4.2, 0), "d": Vector3(1, 0, 0)},
		{"id": 1, "group": 36, "how": "lip", "at": Vector3(40, 3.0, 0), "d": Vector3(1, 0, 0)},
		{"id": 2, "group": 36, "how": "grind", "at": Vector3(40, 4.2, 0), "d": Vector3(0, 0, 1)},
		{"id": 3, "group": 36, "how": "lip", "at": Vector3(50, 4.2, 0), "d": Vector3(1, 0, 0)}]
	pl.by_group = {36: [0, 1, 2, 3]}
	pl.left_by = pl.who_is_left()
	pl._as_left()
	check(int(pl.entries[0].group) == 187, "the lip of the upper part: %d" % int(pl.entries[0].group))
	check(int(pl.entries[1].group) == 36 and int(pl.entries[2].group) == 36 and int(pl.entries[3].group) == 36, "everything else as it was")
	check(pl.ways_of("Sill") == [0] and pl.by_group[36] == [0, 1, 2, 3], "by both names")


func test_gaps_are_known_as_the_score_books_them() -> void:
	var pl := Places.new()
	pl.w = {"meta": {"gaps": [{"name": "A", "group": 16}, {"name": "B"}, {"name": "B"}, {"name": "A"}]}}
	check(pl.booked_as(10000) == 16 and pl.booked_as(10003) == 16, "over an obstacle")
	check(pl.booked_as(10001) == 10001 and pl.booked_as(10002) == 10001, "the same by two ways")
	check(pl.booked_as(77) == 77, "an obstacle is itself")
	pl.names = {16: "Steps", 10000: "gap A", 10001: "gap B", 10002: "gap B", 10003: "gap A"}
	pl.entries = [{"id": 0, "group": 10000, "gap": 0}, {"id": 1, "group": 10002, "gap": 2}, {"id": 2, "group": 16}]
	pl.by_group = {10000: [0], 10002: [1], 16: [2]}
	pl._as_booked()
	check(int(pl.entries[0].group) == 16 and int(pl.entries[1].group) == 10001, "the entries")
	check(pl.ways_of("gap A") == [0] and pl.ways_of("gap B") == [1] and pl.ways_of("Steps") == [2, 0], "%s %s %s" % [pl.ways_of("gap A"), pl.ways_of("gap B"), pl.ways_of("Steps")])
