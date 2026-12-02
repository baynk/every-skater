extends TestCase
## Moves made by human hands on a made-up lot: they land, they land again with hands that are not quite on time, and what
## cannot be done is not done.

const Synth := preload("res://tests/prove/lib/synth.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const Moves := preload("res://tests/director/lib/moves.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Hands := preload("res://tests/director/lib/hands.gd")


func _lot():
	for c in holder.get_children():
		c.free()
	var s := Synth.new()
	s.part("floor")
	s.floor_(-40, -40, 40, 40)
	for i in 2:
		s.group = i + 1
		s.part("ledge %d" % i, "granite", i + 1)
		var z := -10.0 + 16.0 * i
		s.box(Vector3(-1.2, -0.05, z), Vector3(0, 0.36, z + 7.0))
		s.edge([Vector3(0, 0.36, z), Vector3(0, 0.36, z + 7.0)], Vector3(1, 0, 0), "ledge %d" % i)
	s.meta.zones = [{"name": "lot", "area": [[-40, -40], [40, -40], [40, 40], [-40, 40]]}]
	s.meta.spawns = [{"name": "start", "zone": "lot", "pos": [0.6, 0, -24], "dir": [0, 0, 1], "speed": 5.5}]
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _entry(pl: Places, group: int, how := "grind") -> Dictionary:
	for e: Dictionary in pl.entries:
		if int(e.group) == group and e.how == how and e.d.z > 0.8 and e.d.x < -0.05 and float(e.s) < 2.5:
			return e
	return {}


func _prm(more := {}) -> Dictionary:
	var p := {"v": 6.4, "load": 0.26, "flip": -1, "spin": 0.0, "grab": -1, "stick": 0, "exit": "end", "ride": 9.0, "side": 0.0, "out_flip": 0, "out_spin": 0.0, "dur": 0.6, "nose": false, "early": 9.0}
	p.merge(more, true)
	return p


func test_a_grind_lands_and_is_no_knife_edge() -> void:
	var w = await _lot()
	var pl := Places.new()
	pl.setup(w)
	var e := _entry(pl, 1)
	check(not e.is_empty(), "there is a way on")
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	for more: Dictionary in [{}, {"exit": "flip", "out_flip": 1}, {"exit": "pop"}, {"flip": 0, "load": 0.32}]:
		r.begin(w.meta.spawns[0])
		var q := mv.go(e, _prm(more))
		check(q.ok, "lands %s: %s" % [more, q.why])
		check(Hands.limits(r.tape).short == 0, "with hands that are human")
		var n := 0
		for s in 20:
			r.begin(w.meta.spawns[0])
			r.hand.jit = 4
			r.hand.seed_(50 + s)
			n += int(mv.go(e, _prm(more)).ok)
		r.hand.jit = 0
		check(n >= 17, "%s lands with presses up to 33 ms off: %d of 20" % [more, n])
		info[str(more)] = n


func test_manual_from_one_ledge_to_the_next() -> void:
	var w = await _lot()
	var pl := Places.new()
	pl.setup(w)
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.begin(w.meta.spawns[0])
	var one := mv.go(_entry(pl, 1), _prm({"exit": "pop", "land": "manual"}))
	check(one.ok, "the first: %s" % one.why)
	check(r.sim.manual != 0, "he comes off it into a manual")
	var two := mv.go(_entry(pl, 2), _prm({"exit": "end"}))
	check(two.ok, "the second: %s" % two.why)
	var kinds: Array = r.landed.map(func(q): return q.kind)
	check(kinds.count("grind") == 2 and kinds.count("manual") >= 1, "grind, manual, grind: %s" % [kinds])
	check(r.score.mult >= 2 or r.score.lines.size() > 0, "in one line")


func test_the_same_again() -> void:
	var w = await _lot()
	var pl := Places.new()
	pl.setup(w)
	var e := _entry(pl, 1)
	var t: Array = []
	for k in 2:
		var r := DRig.new()
		r.setup(w)
		var mv := Moves.new()
		mv.setup_director(r, pl)
		r.begin(w.meta.spawns[0])
		mv.go(e, _prm({"flip": 1, "load": 0.3, "exit": "flip", "out_flip": 2}))
		t.append(r.tape.duplicate())
	check(t[0] == t[1], "the same move from the same place makes the same tape")


func test_no_ledge_no_grind() -> void:
	var w = await _lot()
	var pl := Places.new()
	pl.setup(w)
	var e := _entry(pl, 1).duplicate()
	e.at = e.at + Vector3(6, 0, 0)
	e.gate = e.gate + Vector3(6, 0, 0)
	e.from = e.from + Vector3(6, 0, 0)
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.begin(w.meta.spawns[0])
	var q := mv.go(e, _prm())
	check(not q.ok, "nothing to lock on, nothing landed")


func test_to_a_place_with_something_on_the_way() -> void:
	var w = await _lot()
	var pl := Places.new()
	pl.setup(w)
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	for way: String in ["flip", "manual", "nose", ""]:
		r.begin({"pos": [5.0, 0.0, -24.0], "dir": [0.0, 0.0, 1.0], "speed": 5.5})
		var q := mv.via(Vector3(5.6, 0, -10), Vector3(0.05, 0, 1).normalized(), {"v": 7.0, "way": way, "way_flip": 2})
		check(q.ok and not q.fell, "%s: he gets there: %s" % [way, q.why])
		check(Vector2(r.sim.pos.x - 5.6, r.sim.pos.z + 10.0).length() < 1.5, "%s: he is there (%s)" % [way, r.sim.pos])
		if way == "flip":
			check(r.landed.size() == 1, "a flip on the way: %d" % r.landed.size())
		elif way != "":
			check(r.sim.manual != 0, "%s: in a manual there" % way)
	# a place that is too far for his patience
	mv.patience = 150
	r.begin({"pos": [5.0, 0.0, -34.0], "dir": [0.0, 0.0, 1.0], "speed": 5.5})
	var far := mv.via(Vector3(5.6, 0, 30), Vector3(0, 0, 1), {"v": 7.0, "way": "", "way_flip": 0})
	check(not far.ok and far.why == "took too long" and int(far.ticks) < 170, "too far: %s" % [far])
	mv.patience = 320
	# a place that cannot be got to
	r.begin({"pos": [-0.6, 0.0, -24.0], "dir": [0.0, 0.0, 1.0], "speed": 5.5})
	var no := mv.via(Vector3(-30, 0, -22), Vector3(0, 0, 1), {"v": 7.0, "way": "", "way_flip": 0})
	check(not no.ok, "thirty metres to the side: not got to")


## A long ledge by itself.
func _long():
	for c in holder.get_children():
		c.free()
	var s := Synth.new()
	s.part("floor")
	s.floor_(-40, -60, 40, 60)
	s.group = 1
	s.part("ledge", "granite", 1)
	s.box(Vector3(-1.2, -0.05, -10.0), Vector3(0, 0.36, 18.0))
	s.edge([Vector3(0, 0.36, -10.0), Vector3(0, 0.36, 18.0)], Vector3(1, 0, 0), "ledge")
	s.meta.zones = [{"name": "lot", "area": [[-40, -60], [40, -60], [40, 60], [-40, 60]]}]
	s.meta.spawns = [{"name": "start", "zone": "lot", "pos": [0.6, 0, -24], "dir": [0, 0, 1], "speed": 5.5}]
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## Out of a grind with a flip and on to the same edge again, another way: that is how a long ledge is not one pose (Nov 27).
func test_up_out_of_a_grind_and_on_to_it_again() -> void:
	var w = await _long()
	var pl := Places.new()
	pl.setup(w)
	var e := _entry(pl, 1)
	check(not e.is_empty(), "there is a way on")
	if e.is_empty():
		return
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	for more: Dictionary in [{"again": 0.8, "again_flip": -1, "again_stick": 1}, {"again": 0.8, "again_flip": 0, "again_stick": 2, "v": 7.0}]:
		r.begin(w.meta.spawns[0])
		var q := mv.go(e, _prm(more))
		check(q.ok and r.grinds.size() >= 2, "%s: %s, %s" % [more, q.why, r.grinds])
		check(Hands.limits(r.tape).short == 0, "with hands that are human")
		var n := 0
		for s in 20:
			r.begin(w.meta.spawns[0])
			r.hand.jit = 4
			r.hand.seed_(50 + s)
			var ok: bool = mv.go(e, _prm(more)).ok
			n += int(ok and r.grinds.size() >= 2)
		r.hand.jit = 0
		check(n >= 12, "%s with presses up to 33 ms off: %d of 20" % [more, n])
		info[str(more)] = n


## What the judge notes of a grind: how much of the edge was behind him when he got on, how long it is, how long one pose is.
func test_what_is_noted_of_a_grind() -> void:
	var w = await _long()
	var pl := Places.new()
	pl.setup(w)
	var e := _entry(pl, 1)
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.begin(w.meta.spawns[0])
	mv.go(e, _prm({"ride": 1.0, "exit": "pop"}))
	check(r.grinds.size() == 1, "one grind: %s" % [r.grinds])
	if r.grinds.size() == 1:
		var g: Array = r.grinds[0]
		check(g[4] < 3.5 and absf(float(g[5]) - 28.0) < 0.1 and absf(float(g[6]) - float(g[1])) < 0.05, "%s" % [g])
		# (and so after it has been put aside)
		r.restore(r.save())
		check(r.grinds[0] == g, "saved and restored")


## A hand that stays on the board until just before the wheels are down.
func test_a_grab_is_held() -> void:
	var w = await _long()
	var pl := Places.new()
	pl.setup(w)
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	var got: Array = []
	for to: float in [0.26, 0.15]:
		r.begin(w.meta.spawns[0])
		r.want.clear()
		var q := mv.flat({"do": "ollie", "load": 0.36, "flip": -1, "spin": 0.0, "grab": 0, "hold_to": to, "land": ""})
		check(not q.fell and r.airs.size() == 1, "lands: %s" % q)
		got.append(r.airs[-1][8] if not r.airs.is_empty() else 0.0)
		var clean := 0
		for s in 20:
			r.begin(w.meta.spawns[0])
			r.hand.jit = 4
			r.hand.seed_(90 + s)
			var p := mv.flat({"do": "ollie", "load": 0.36, "flip": -1, "spin": 0.0, "grab": 0, "hold_to": to, "land": ""})
			clean += int(not p.fell and r.poor == 0)
		r.hand.jit = 0
		check(clean >= 18, "let go %.2f s before: clean %d of 20 with hands that are off" % [to, clean])
	check(float(got[1]) > float(got[0]) + 0.07, "held %s" % [got])
	info["held"] = got


## Who wants an edge that lies beside his way leans to it (play, Nov 27 20:53: LOCK alone takes what he comes down on, nothing else).
func test_he_leans_to_an_edge_beside_him() -> void:
	var w = await _long()
	var pl := Places.new()
	pl.setup(w)
	var e0 := _entry(pl, 1)
	check(not e0.is_empty(), "there is a way on")
	if e0.is_empty():
		return
	var e: Dictionary = e0.duplicate()
	e.at = Vector3(0.42, 0.36, -5.0)
	e.d = Vector3(0, 0, 1)
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	var got := {}
	for lean: bool in [true, false]:
		for flip: int in [-1, 0]:
			var n := 0
			for s in 12:
				r.begin(w.meta.spawns[0])
				r.hand.jit = 4
				r.hand.seed_(150 + s)
				mv.go(e, _prm({"lean": lean, "flip": flip, "load": 0.34 if flip >= 0 else 0.26}))
				n += int(not r.grinds.is_empty())
			r.hand.jit = 0
			got["%s %d" % [lean, flip]] = n
	check(got["true -1"] >= 10, "0.42 m beside it, the stick to it: %s of 12" % [got])
	check(got["false -1"] <= 2, "and with the stick let be: %s of 12" % [got])
	check(got["true 0"] >= got["false 0"], "with a flip: %s" % [got])
	info["of 12"] = got


## What the game does not pay for any more (less than ten points is not told, Nov 27) has been done all the same, and a search goes on from it.
func test_done_is_done_whatever_it_pays() -> void:
	var w = await _long()
	var pl := Places.new()
	pl.setup(w)
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	var oks := 0
	var paid := 0
	for p: Dictionary in [{"do": "ollie", "load": 0.2, "flip": -1, "spin": 0.0, "land": ""}, {"do": "manual", "dur": 0.3, "exit": "end", "nose": false, "land": ""}]:
		r.begin(w.meta.spawns[0])
		oks = 0
		paid = r.landed.size()
		for k in 6:
			var q := mv.flat(p.duplicate())
			oks += int(q.ok)
		check(oks == 6, "%s: ok %d of 6, paid %d" % [p.do, oks, r.landed.size() - paid])


## A move goes by the state it begins from and by nothing that was before it (a search begins it from states of another time, and the plan has to be the same run again).
func test_a_move_goes_by_the_state_alone() -> void:
	var w = await _long()
	var pl := Places.new()
	pl.setup(w)
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.begin(w.meta.spawns[0])
	var first := r.save()
	var got: Array = []
	for before: int in [0, 12, 40]:
		# (something with PUSH in it, let go of a moment ago)
		r.restore(first)
		mv.roll(Vector3(0.6, 0, 20.0), 8.3, 0.05 + before / 120.0, 0.5)
		r.restore(first)
		mv.roll(Vector3(0.6, 0, 20.0), 8.3, 1.4, 0.5)
		got.append(r.tape.duplicate())
	check(got[0] == got[1] and got[1] == got[2], "the same presses whatever was before")


## A wall of 2.4 m with a coping, and a deck behind it.
func _wall_lot():
	for c in holder.get_children():
		c.free()
	var s := Synth.new()
	s.part("floor")
	s.floor_(-40, -20, 0.0, 20)
	s.group = 1
	s.part("quarter", "smooth", 1)
	var lip: Vector2 = s.quarter_x(0.0, -10.0, 10.0, 2.4, 84.0)
	s.quad(Vector3(lip.x, lip.y, -10), Vector3(lip.x, lip.y, 10), Vector3(lip.x + 9, lip.y, 10), Vector3(lip.x + 9, lip.y, -10))
	s.edge([Vector3(lip.x, lip.y, -10), Vector3(lip.x, lip.y, 10)], Vector3(-1, 0, 0), "quarter", "coping")
	s.meta.groups["1"] = {"name": "quarter", "kind": "quarter", "zone": "lot"}
	s.meta.zones = [{"name": "lot", "area": [[-40, -20], [20, -20], [20, 20], [-40, 20]]}]
	s.meta.spawns = [{"name": "start", "zone": "lot", "pos": [-12, 0, 0], "dir": [1, 0, 0], "speed": 7.5}]
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## Off a wall he comes round nose first by himself (play, Nov 28); with the back held to fakie, and the game says so.
func test_to_fakie_and_nose_first() -> void:
	var w = await _wall_lot()
	var pl := Places.new()
	pl.setup(w)
	var e := {}
	for q: Dictionary in pl.entries:
		if q.how == "lip" and absf(float(q.yaw)) < 1.0 and (e.is_empty() or absf(q.at.z) < absf(e.at.z)):
			e = q
	check(not e.is_empty(), "there is a way up the wall")
	if e.is_empty():
		return
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	var got := {}
	for fakie: bool in [false, true]:
		for grab: int in [-1, 3]:
			var names := {}
			var landed := 0
			for s in 10:
				r.begin(w.meta.spawns[0])
				r.hand.jit = 4
				r.hand.seed_(300 + s)
				var q := mv.go(e, _prm({"do": "pop", "v": 8.4, "load": 0.36, "pump": true, "grab": grab, "fakie": fakie, "hold_to": 0.16}))
				if q.ok and not r.airs.is_empty() and float(r.airs[-1][1]) > 0.9:
					landed += 1
					if " to Fakie" in String(r.landed[-1].name):
						names["fakie"] = int(names.get("fakie", 0)) + 1
			r.hand.jit = 0
			got["%s %d" % [fakie, grab]] = [landed, int(names.get("fakie", 0))]
	info["landed, to fakie of 10"] = got
	for grab: int in [-1, 3]:
		check(int(got["false %d" % grab][0]) >= 7 and int(got["false %d" % grab][1]) == 0, "by himself nose first: %s" % [got])
		check(int(got["true %d" % grab][0]) >= 7 and int(got["true %d" % grab][1]) >= 7, "with the back held to fakie: %s" % [got])
