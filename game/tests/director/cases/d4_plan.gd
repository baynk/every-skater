extends TestCase
## The plan of a run made again: the same tape on the same level, skated by sight on one that is a little different; and a knife
## edge is told from a sure thing.

const Synth := preload("res://tests/prove/lib/synth.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const Moves := preload("res://tests/director/lib/moves.gd")
const Places := preload("res://tests/director/lib/dplaces.gd")
const Plan := preload("res://tests/director/lib/plan.gd")
const Shaking := preload("res://tests/director/lib/shaking.gd")
const TapeFile := preload("res://tests/director/lib/tapefile.gd")
const FindRuns := preload("res://tests/director/find_runs.gd")


func _lot(heights := [0.36, 0.36], shift := 0.0, long := 7.0):
	for c in holder.get_children():
		c.free()
	var s := Synth.new()
	s.part("floor")
	s.floor_(-40, -40, 40, 40)
	for i in heights.size():
		s.group = i + 1
		s.part("ledge %d" % i, "granite", i + 1)
		var z := -10.0 + 16.0 * i
		var h: float = heights[i]
		s.box(Vector3(-1.2 + shift, -0.05, z), Vector3(shift, h, z + long))
		s.edge([Vector3(shift, h, z), Vector3(shift, h, z + long)], Vector3(1, 0, 0), "ledge %d" % i)
	s.meta.zones = [{"name": "lot", "area": [[-40, -40], [40, -40], [40, 40], [-40, 40]]}]
	s.meta.spawns = [{"name": "start", "zone": "lot", "pos": [0.6, 0, -24], "dir": [0, 0, 1], "speed": 5.5}]
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


func _entry(pl: Places, group: int) -> Dictionary:
	for e: Dictionary in pl.entries:
		if int(e.group) == group and e.how == "grind" and e.d.z > 0.8 and e.d.x < -0.05 and float(e.s) < 2.5:
			return e
	return {}


func _prm(more := {}) -> Dictionary:
	var p := {"v": 6.4, "load": 0.26, "flip": -1, "spin": 0.0, "grab": -1, "stick": 0, "exit": "end", "ride": 9.0, "side": 0.0, "out_flip": 0, "out_spin": 0.0, "dur": 0.6, "nose": false, "early": 9.0}
	p.merge(more, true)
	return p


## A little run as it is kept in a file: a grind into a manual, a flip on the flat, another grind.
func _run(w, pl: Places, load_ := 0.26, second := true) -> Dictionary:
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.begin(w.meta.spawns[0])
	var steps: Array = [{"k": "go", "e": int(_entry(pl, 1).id), "p": _prm({"exit": "pop", "land": "manual", "load": load_})}]
	if second:
		steps.append({"k": "go", "e": int(_entry(pl, 2).id), "p": _prm({"exit": "end"})})
		steps.append({"k": "roll", "to": Vector3(0.3, 0, 30), "v": 6.0, "secs": 0.5})
		steps.append({"k": "via", "at": Vector3(0.4, 0, 22), "d": Vector3(0, 0, 1), "p": {"v": 6.6, "way": "manual", "way_flip": 0}})
		steps.append({"k": "flat", "p": {"do": "flip", "load": 0.25, "flip": 1, "spin": 0.0, "land": ""}})
	var came := 0
	for s: Dictionary in steps:
		came += int(Plan.make(mv, pl, s).ok)
	var path := "user://director_plan_test.json"
	TapeFile.write(path, r, {"plan": steps.map(func(s): return FindRuns._plain(s, pl))})
	var d := TapeFile.read(path)
	DirAccess.remove_absolute(path)
	d.came = came
	d.of = steps.size()
	return d


func test_a_plan_is_the_tape_again() -> void:
	var w = await _lot()
	var pl := Places.new()
	pl.setup(w)
	var d := _run(w, pl)
	check(d.came == d.of, "every step comes off (%d of %d)" % [d.came, d.of])
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.begin(d.at, float(d.seconds))
	for s: Dictionary in d.plan:
		var q := Plan.resolve(s, pl)
		check(not q.is_empty(), "the step is known")
		Plan.make(mv, pl, q)
	check(r.tape == d.bytes, "made from the file it is the same tape (%d and %d bytes)" % [r.tape.size(), d.bytes.size()])


func test_a_plan_on_a_level_that_is_a_little_different() -> void:
	var w = await _lot()
	var pl := Places.new()
	pl.setup(w)
	var d := _run(w, pl)
	w = await _lot([0.40, 0.34], 0.4)
	pl = Places.new()
	pl.setup(w)
	var r := DRig.new()
	r.setup(w)
	var mv := Moves.new()
	mv.setup_director(r, pl)
	r.begin(d.at, float(d.seconds))
	for s: Dictionary in d.plan:
		var q := Plan.resolve(s, pl)
		check(not q.is_empty(), "the step is known there too")
		if q.is_empty():
			return
		var m := Plan.make(mv, pl, q)
		check(m.ok or q.k == "roll", "it comes off there too: %s" % m.why)


func test_what_is_gone_is_told() -> void:
	var w = await _lot()
	var pl := Places.new()
	pl.setup(w)
	var d := _run(w, pl)
	w = await _lot([0.36])
	pl = Places.new()
	pl.setup(w)
	check(not Plan.resolve(d.plan[0], pl).is_empty(), "the first is there")
	check(Plan.resolve(d.plan[1], pl).is_empty(), "the second is not")


func test_a_knife_edge_is_told_from_a_sure_thing() -> void:
	var w = await _lot()
	var pl := Places.new()
	pl.setup(w)
	var d := _run(w, pl, 0.26, false)
	var s := Shaking.new()
	s.setup(w, pl)
	s.clock = false
	var q := s.shake(d)
	check(q.same, "the plan is the tape again")
	check(q.lines.size() == 1, "one line: %d" % q.lines.size())
	if q.lines.is_empty():
		return
	var sure: int = q.lines[0].sight
	check(sure >= 18, "a low ledge lands %d of 20" % sure)
	# a ledge that is hardly longer than what counts as a grind: there the press has to be right
	var edge := -1
	var short := 0.0
	for long: float in [1.6, 1.3, 1.1, 1.0, 0.9, 0.8]:
		w = await _lot([0.36], 0.0, long)
		pl = Places.new()
		pl.setup(w)
		if _entry(pl, 1).is_empty():
			break
		var k := _run(w, pl, 0.26, false)
		if k.came < 1:
			continue
		s = Shaking.new()
		s.setup(w, pl)
		s.clock = false
		var z := s.shake(k)
		if not z.lines.is_empty():
			edge = z.lines[0].sight
			short = long
	info["sure"] = sure
	info["edge"] = [short, edge]
	check(edge >= 0 and edge < sure, "a ledge of %.2f m lands %d of 20, less often" % [short, edge])
