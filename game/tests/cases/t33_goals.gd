extends TestCase
## Something to do: every goal is about something that is there, is met by the line that does it once that line is banked, is
## not met by a line that is lost or by what was done before the line, and is kept. And what there is in the place, by district.
## Written before the goals.

var sim: SkaterSim
var sc: LineScore
var goals: Goals
var told: Array = []

const META := {
	"groups": {
		"1": {"name": "Rail", "zone": "plaza", "kind": "rail"}, "2": {"name": "Ledge", "zone": "plaza", "kind": "ledge"},
		"3": {"name": "Pad", "zone": "plaza", "kind": "pad"}, "4": {"name": "Wall", "zone": "basin", "kind": "quarter"},
		"5": {"name": "Hip", "zone": "basin", "kind": "hip"}, "6": {"name": "Four", "zone": "hall", "kind": "stairs"},
		"7": {"name": "Pipe", "zone": "hall", "kind": "pipe"}},
	"gaps": [
		{"name": "Four", "from_box": [[-1, 0, -1], [1, 2, 1]], "to_box": [[-1, -2, 4], [1, 2, 6]], "group": 6},
		{"name": "Long One", "from_box": [[20, 0, -1], [22, 2, 1]], "to_box": [[30, -2, -1], [32, 2, 1]]}],
	"zones": [
		{"name": "plaza", "min": [-10, 0, -10], "max": [10, 5, 10], "area": [[-10, -10], [10, -10], [10, 10], [-10, 10]]},
		{"name": "basin", "min": [10, 0, -10], "max": [40, 5, 10], "area": [[10, -10], [40, -10], [40, 10], [10, 10]]},
		{"name": "hall", "min": [-10, -5, 10], "max": [10, 5, 30], "area": [[-10, 10], [10, 10], [10, 30], [-10, 30]]},
		{"name": "bounds", "min": [-99, -9, -99], "max": [99, 9, 99], "area": []}],
	"spawns": [{"id": "Middle", "zone": "plaza", "pos": [0, 0, 0], "dir": [0, 0, 1]}],
}


func _edges() -> EdgeSet:
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, 8)]), "rail", "steel", Vector3.ZERO, Vector3.UP, 0.06, false, "Rail", 1)
	es.add_polyline(PackedVector3Array([Vector3(3, 0.4, 0), Vector3(3, 0.4, 5)]), "ledge", "granite", Vector3.RIGHT, Vector3.UP, 0.0, false, "Ledge", 2)
	es.add_polyline(PackedVector3Array([Vector3(4, 0.4, 0), Vector3(4, 0.4, 1)]), "ledge", "granite", Vector3.RIGHT, Vector3.UP, 0.0, false, "Ledge", 2)
	es.build()
	return es


func _begin(list: Array, secs := 120.0) -> void:
	sim = SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.vel = Vector3(0, 0, 6)
	sc = LineScore.new()
	sc.setup(sim, META)
	sc.free = secs > 1.0e6
	sc.start(secs)
	var atlas := Atlas.new()
	atlas.setup(META, _edges())
	goals = Goals.new()
	goals.setup(sc, atlas, list)
	told = []
	goals.done.connect(func(g): told.append(g.id))
	goals.begin()
	_told = 0


var _told := 0


## An event as the session passes it on: to the goals, to the score, and what the score says to the goals.
func _ev(e: Dictionary) -> void:
	goals.on_event(e)
	sc.on_event(e)
	_tell()


func _tell() -> void:
	while _told < sc.feed.size():
		_told += 1
		goals.on_score(sc.feed[_told - 1])


func _secs(t: float) -> void:
	for i in int(t * 120.0):
		goals.tick(sim, 1.0 / 120.0)
		sc.tick(1.0 / 120.0)
		_tell()


func _grind(g: int, len := 3.0, type := "5050", why := "pop") -> void:
	_ev({"e": "lock", "type": type, "fs": false, "group": g, "pos": sim.pos, "t": 0.0})
	_ev({"e": "grind_end", "why": why, "type": type, "len": len, "dur": maxf(0.1, len / 6.0), "group": g, "fs": false})


func _air(flips := [], d := {}) -> void:
	_ev({"e": "air", "kind": d.get("kind", "pop"), "vert": d.get("vert", false), "group": d.get("group", 0), "from": d.get("from", Vector3(90, 0, 90)), "pos": d.get("from", Vector3(90, 0, 90)), "t": 0.0})
	for f: String in flips:
		_ev({"e": "catch", "id": f, "n": 1, "clean": true, "to_land": 0.2})
	for g: String in d.get("grabs", []):
		_ev({"e": "grab", "id": g})
		_ev({"e": "grab_end", "id": g, "dur": 0.4, "late": false})


func _land(d := {}) -> void:
	_ev({"e": "land", "quality": 2, "pos": d.get("pos", Vector3(90, 0, 99)), "spin": d.get("spin", 0.0), "height": d.get("height", 0.5), "dist": d.get("dist", 3.0), "drop": d.get("drop", 0.0), "group": d.get("group", 0), "vert": d.get("vert", false), "kind": "pop"})


func _bank() -> void:
	sc.bank()
	_tell()


func _goal(need: Dictionary, zone := "plaza") -> Dictionary:
	return {"id": "g", "zone": zone, "text": "Do it", "need": need}


# ---- what it says about the real place --------------------------------------------------------------

func _place() -> Atlas:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	var es := EdgeSet.new()
	for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://level/edges.json")):
		var p := PackedVector3Array()
		for q: Array in e.pts:
			p.append(Vector3(q[0], q[1], q[2]))
		es.add_polyline(p, e.kind, e.surf, Vector3.ZERO, Vector3.UP, 0.0, e.closed, e.get("name", ""), int(e.get("group", 0)))
	es.build()
	var a := Atlas.new()
	a.setup(meta, es)
	return a


func test_every_goal_is_about_something_that_is_there() -> void:
	var a := _place()
	var bad := Goals.problems(a)
	check(bad.is_empty(), "nothing is asked for that is not in the place: %s" % str(bad))
	var ids := {}
	var per := {}
	for g: Dictionary in Goals.LIST:
		check(not ids.has(g.id), "every goal has its own name: %s" % g.id)
		ids[g.id] = true
		per[g.zone] = int(per.get(g.zone, 0)) + 1
		check(String(g.text).length() <= 46, "short: '%s'" % g.text)
		for w in ["!", "mission", "collect", "Frontside", "Backside", "combo"]:
			check(not String(g.text).contains(w), "'%s' does not say %s" % [g.text, w])
	for z: Dictionary in a.zones:
		between(int(per.get(z.id, 0)), 2, 5, "goals in %s" % z.id)
	between(int(per.get("", 0)), 8, 14, "goals for the whole place")
	info["goals"] = Goals.LIST.size()


func test_the_place_by_district() -> void:
	var a := _place()
	check(a.zones.size() == 13, "thirteen districts: %d" % a.zones.size())
	var all := 0
	for z: Dictionary in a.zones:
		check(z.groups.size() > 0 and String(z.name) != "", "%s has obstacles" % z.id)
		for g: int in z.groups:
			check(String(a.groups[g].name) != "", "obstacle %d has a name" % g)
			check(a.groups[g].at != Vector3.ZERO, "%s has a place" % a.groups[g].name)
		all += z.groups.size()
	check(all == a.groups.size(), "every obstacle is in a district: %d of %d" % [all, a.groups.size()])
	var n := 0
	for g: Dictionary in a.gaps:
		check(g.zone != "" and g.zone != "bounds", "the gap %s is in a district" % g.name)
		check(Atlas.GAPS.has(g.name), "somebody has found words for the gap %s" % g.name)
		check(String(g.from).length() > 3 and String(g.to).length() > 3 and String(g.hint).length() > 8, "the gap %s: from where, to where and a hint: '%s' '%s' '%s'" % [g.name, g.from, g.to, g.hint])
		for w: Array in g.ways:
			check((w[0] as Vector3).distance_to(w[1]) > 1.0, "the gap %s goes from somewhere to somewhere" % g.name)
		n += 1
	info["gaps"] = n
	var names := {}
	for g: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json")).gaps:
		names[g.name] = true
	check(n == names.size(), "every gap once: %d of %d" % [n, names.size()])
	check(a.zone_of(a.spots_named("Eel Rail")[0]) == "fishladder" and a.zone_of(a.spots_named("Flip Gap")[0]) == "spillway" and a.gap("Flip Gap").spot >= 10000, "obstacles and gaps know their district: %s %s" % [a.zone_of(a.spots_named("Eel Rail")[0]), a.zone_of(a.spots_named("Flip Gap")[0])])


# ---- being met --------------------------------------------------------------------------------------

## A gap that is new in the level has words of a kind until somebody writes them.
func test_a_gap_nobody_has_words_for() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	var z: Dictionary = meta.zones[0]
	var p: Array = z.area[0]
	meta.gaps.append({"name": "Nobody's Gap", "from_group": int(meta.groups.keys()[3]), "to_box": [[p[0], 0.0, p[1]], [p[0] + 1.0, 2.0, p[1] + 1.0]], "pts": 100})
	var a := Atlas.new()
	a.setup(meta, EdgeSet.new())
	var g := a.gap("Nobody's Gap")
	check(not g.is_empty() and g.from == a.groups[int(meta.groups.keys()[3])].name, "from what it goes: %s" % str(g))
	check(String(g.to).length() > 3 and String(g.hint).length() > 8, "to where, and a hint: %s" % str(g))


func test_a_whole_rail() -> void:
	_begin([_goal({"k": "whole", "on": ["Rail"]})])
	_grind(1, 5.0)
	_bank()
	check(told.is_empty(), "five metres of eight are not all of it")
	_grind(1, 7.6)
	check(told.is_empty(), "not before the line is banked")
	_bank()
	check(told == ["g"] and goals.got.has("g"), "and then it is done: %s" % str(told))
	check(goals.fresh == ["g"], "in this run")
	_grind(1, 7.6)
	_bank()
	check(told == ["g"], "once")


func test_a_fall_takes_it() -> void:
	_begin([_goal({"k": "whole", "on": ["Rail"]})])
	_grind(1, 7.8)
	_ev({"e": "bail", "why": "Slipped"})
	check(told.is_empty() and not sc.open, "a line that is lost has not been done")
	_grind(2, 3.0)
	_bank()
	check(told.is_empty(), "and what was in it is not in the next: %s" % str(told))


func test_a_grind_that_ends_in_a_fall_is_not_one() -> void:
	_begin([_goal({"k": "whole", "on": ["Rail"]})])
	_grind(2, 3.0)
	_grind(1, 7.8, "5050", "bail")
	_bank()
	check(told.is_empty(), "he fell off it: %s" % str(told))


func test_a_flip_into_a_grind() -> void:
	_begin([_goal({"k": "into", "on": ["Ledge"]})])
	_grind(2)
	_bank()
	check(told.is_empty(), "a grind with nothing before it")
	_air(["kickflip"])
	_land()
	_grind(2)
	_bank()
	check(told.is_empty(), "a flip on the ground first is not into it: %s" % str(told))
	_air(["kickflip"])
	_grind(2)
	_bank()
	check(told == ["g"], "a flip into it: %s" % str(told))
	# (and so far along it: touched for a moment it came to one of three who pressed everything, in the first seven seconds)
	_begin([_goal({"k": "into", "on": ["Ledge"], "m": 2.0})])
	_air(["kickflip"])
	_grind(2, 1.5)
	_bank()
	check(told.is_empty(), "a metre and a half: %s" % str(told))
	_grind(2, 4.0)
	_air(["kickflip"])
	_grind(2, 2.5)
	_bank()
	check(told == ["g"], "two metres: %s" % str(told))


func test_a_gap_and_how() -> void:
	_begin([_goal({"k": "gap", "name": "Four", "flip": true})])
	_air([], {"from": Vector3(0, 0.5, 0)})
	_land({"pos": Vector3(0, -1, 5), "drop": 1.0, "dist": 5.0})
	_bank()
	check(sc.gaps_landed == ["Four"] and told.is_empty(), "over it without a flip: %s" % str(told))
	_air([], {"from": Vector3(0, 0.5, 0)})
	_land({"pos": Vector3(0, -1, 5), "drop": 1.0, "dist": 5.0})
	_secs(0.5)
	_air(["kickflip"])
	_land()
	_bank()
	check(sc.lines[-1].items.size() == 2 and told.is_empty(), "nor with one elsewhere in the line: %s" % str(told))
	_air(["heelflip"], {"from": Vector3(0, 0.5, 0)})
	_land({"pos": Vector3(0, -1, 5), "drop": 1.0, "dist": 5.0})
	_bank()
	check(told == ["g"], "with one: %s" % str(told))


func test_a_gap_turning() -> void:
	_begin([_goal({"k": "gap", "name": "Four", "spin": 180})])
	for spin: float in [0.0, 110.0]:
		_air(["kickflip"], {"from": Vector3(0, 0.5, 0)})
		_land({"pos": Vector3(0, -1, 5), "drop": 1.0, "dist": 5.0, "spin": spin})
		_bank()
		check(sc.gaps_landed == ["Four"] and told.is_empty(), "over it, turned by %.0f degrees: %s" % [spin, str(told)])
	_air([], {"from": Vector3(0, 0.5, 0)})
	_land({"pos": Vector3(0, -1, 5), "drop": 1.0, "dist": 5.0, "spin": -175.0})
	_bank()
	check(told == ["g"], "half way round: %s" % str(told))


func test_a_gap_in_switch_or_with_a_grab() -> void:
	_begin([_goal({"k": "gap", "name": "Four", "switch": true}), {"id": "h", "zone": "plaza", "text": "x", "need": {"k": "gap", "name": "Four", "grab": true}}])
	var over := func(flips: Array, grabs: Array) -> void:
		_air(flips, {"from": Vector3(0, 0.5, 0), "grabs": grabs})
		_land({"pos": Vector3(0, -1, 5), "drop": 1.0, "dist": 5.0})
		_bank()
	over.call(["kickflip"], [])
	check(sc.gaps_landed == ["Four"] and told.is_empty(), "as he stands, and no hand on the board: %s" % str(told))
	over.call([], ["melon"])
	check(told == ["h"], "with a grab: %s" % str(told))
	sim.switched = true
	over.call(["heelflip"], [])
	check(told == ["h", "g"], "in switch: %s %s" % [str(told), str(sc.lines[-1].items[0].name)])


## (four tricks on plain ground in switch came to anybody who pressed everything and had landed backwards: nine of forty-eight such runs in the first minute)
func test_obstacles_in_switch() -> void:
	var over := func() -> void:
		_air([], {"from": Vector3(0, 0.5, 0)})
		_land({"pos": Vector3(0, -1, 5), "drop": 1.0, "dist": 5.0})
	var said := func() -> String:
		_bank()
		return "%s %s %s" % [str((sc.lines[-1].items as Array).map(func(i): return i.name)), str((sc.lines[-1].items as Array).map(func(i): return i.spot)), str(told)]
	_begin([_goal({"k": "switch", "n": 3}, "")])
	sim.switched = true
	for f: String in ["kickflip", "heelflip", "shove", "hardflip"]:
		_air([f])
		_land()
	var words: String = said.call()
	check(told.is_empty() and words.count("Switch") >= 3, "on plain ground: " + words)
	_begin([_goal({"k": "switch", "n": 3}, "")])
	sim.switched = true
	for on: int in [1, 2, 1, 2]:
		_grind(on)
	words = said.call()
	check(told.is_empty() and words.count("Switch") >= 3, "two things, two times each: " + words)
	_begin([_goal({"k": "switch", "n": 3}, "")])
	sim.switched = true
	_grind(1)
	sim.switched = false
	_grind(2)
	sim.switched = true
	over.call()
	words = said.call()
	check(told.is_empty() and words.count("Switch") == 2, "three things, one of them as he stands: " + words)
	_begin([_goal({"k": "switch", "n": 3}, "")])
	sim.switched = true
	_grind(1)
	_grind(2)
	over.call()
	words = said.call()
	check(told == ["g"], "three things in switch: " + words)


func test_along_a_wall() -> void:
	_begin([_goal({"k": "wall", "on": ["Wall"], "m": 2.0}, "basin")])
	for secs: float in [0.2, 0.5]:
		for group: int in [3, 4]:
			_grind(1)
			_ev({"e": "wall", "group": group, "side": 1, "pos": sim.pos})
			sim.state = SkaterSim.S.WALL
			_secs(secs)
			sim.state = SkaterSim.S.RIDE
			_ev({"e": "wall_end", "why": "end", "dur": secs, "len": secs * 6.0, "group": group})
			_land({"group": group})
			_bank()
			check(told == (["g"] if secs > 0.4 and group == 4 else []), "%.1f m along %s: %s" % [secs * 6.0, "it" if group == 4 else "another", str(told)])


func test_so_many_metres_of_it() -> void:
	_begin([_goal({"k": "grind", "on": ["Rail", "Ledge"], "m": 5.0})])
	_grind(1, 4.0)
	_grind(4, 9.0)
	_bank()
	check(told.is_empty(), "four metres of it, and nine of something else: %s" % str(told))
	_grind(1, 3.0)
	_grind(1, 3.0)
	_bank()
	check(told.is_empty(), "twice three is not six: %s" % str(told))
	_grind(2, 5.2)
	_bank()
	check(told == ["g"], "five metres in one: %s" % str(told))


func test_out_of_something_so_high_or_with_a_grab() -> void:
	_begin([_goal({"k": "air", "on": ["Wall"], "m": 1.5}, "basin"), {"id": "h", "zone": "basin", "text": "x", "need": {"k": "air", "on": ["Wall"], "grab": true}}])
	_air([], {"group": 4, "vert": true})
	_land({"group": 4, "vert": true, "height": 1.2})
	_grind(1)
	_bank()
	check(told.is_empty(), "not so high, and no hand on the board: %s" % str(told))
	_air([], {"group": 3, "grabs": ["indy"]})
	_land({"height": 2.0})
	_grind(1)
	_bank()
	check(told.is_empty(), "out of something else: %s" % str(told))
	_air([], {"group": 4, "vert": true, "grabs": ["melon"]})
	_land({"group": 4, "vert": true, "height": 0.9})
	_grind(1)
	_bank()
	check(told == ["h"], "a grab: %s" % str(told))
	_air([], {"group": 4, "vert": true})
	_land({"group": 4, "vert": true, "height": 1.7})
	_grind(1)
	_bank()
	check(told == ["h", "g"], "so high: %s" % str(told))


## Out of something with a flip.
func test_a_flip_out_of_something() -> void:
	_begin([_goal({"k": "air", "on": ["Wall"], "flip": true}, "basin")])
	_air([], {"group": 4, "vert": true, "grabs": ["melon"]})
	_land({"group": 4, "vert": true, "height": 2.0})
	_grind(1)
	_bank()
	check(told.is_empty(), "a hand on the board is no flip: %s" % str(told))
	_air(["kickflip"], {"group": 3})
	_land({"height": 1.0})
	_grind(1)
	_bank()
	check(told.is_empty(), "out of something else: %s" % str(told))
	_air(["kickflip"], {"group": 4, "vert": true})
	_land({"group": 4, "vert": true, "height": 0.6})
	_grind(1)
	_bank()
	check(told == ["g"], "a flip: %s" % str(told))


## Out of any wall of a district, so high.
func test_out_of_any_wall_of_a_district() -> void:
	_begin([_goal({"k": "air", "zone": "basin", "kinds": ["quarter", "hip"], "m": 2.0}, "basin")])
	for k: Array in [[3, 2.6, "out of something of another district"], [4, 1.9, "not so high"], [0, 2.6, "off the ground"]]:
		_air([], {"group": k[0], "vert": true})
		_land({"group": k[0], "vert": true, "height": k[1]})
		_grind(1)
		_bank()
		check(told.is_empty(), "%s: %s" % [k[2], str(told)])
	_air([], {"group": 5, "vert": true})
	_land({"group": 4, "vert": true, "height": 2.1})
	_grind(1)
	check(told.is_empty(), "not before it is banked")
	_bank()
	check(told == ["g"], "out of one of its walls: %s" % str(told))
	# where there is no such wall there is no such goal
	_begin([_goal({"k": "air", "zone": "plaza", "kinds": ["quarter", "hip"], "m": 2.0}, "plaza")])
	check(goals.list.is_empty(), "nothing to fly out of: %s" % str(goals.list))


## What he did before the line began, and was worth none, is not in it.
func test_before_the_line() -> void:
	_begin([_goal({"k": "air", "on": ["Wall"], "m": 1.5}, "basin")])
	goals.on_event({"e": "air", "kind": "roll", "vert": false, "group": 4, "pos": sim.pos, "t": 0.0})
	goals.on_event({"e": "land", "height": 2.0, "group": 0, "spin": 0.0})
	_secs(1.0)
	_grind(1)
	_bank()
	check(told.is_empty(), "two metres high, a second before: %s" % str(told))
	_grind(1)
	goals.on_event({"e": "air", "kind": "roll", "vert": false, "group": 4, "pos": sim.pos, "t": 0.0})
	goals.on_event({"e": "land", "height": 2.0, "group": 0, "spin": 0.0})
	_grind(1)
	_bank()
	check(told == ["g"], "in it: %s" % str(told))


func test_a_gap_into_a_grind_counts_too() -> void:
	_begin([_goal({"k": "gap", "name": "Long One"}, "basin")])
	_ev({"e": "air", "kind": "pop", "vert": false, "group": 0, "from": Vector3(21, 1, 0), "pos": Vector3(21, 1, 0), "t": 0.0})
	_ev({"e": "lock", "type": "5050", "fs": false, "group": 2, "pos": Vector3(31, 0, 0), "t": 0.0})
	sc.grind.len = 2.0
	_secs(0.2)
	_ev({"e": "grind_end", "why": "pop", "type": "5050", "len": 2.0, "dur": 0.4, "group": 2, "fs": false})
	_bank()
	check(told == ["g"], "over it on to an edge: %s %s" % [str(told), str(sc.lines[-1].items)])


func test_obstacles_in_one_line() -> void:
	_begin([_goal({"k": "all", "on": ["Rail", "Four"]}), {"id": "h", "zone": "", "text": "x", "need": {"k": "zones", "all": ["plaza", "hall"]}}, {"id": "n", "zone": "", "text": "x", "need": {"k": "zones", "n": 3}},
		{"id": "s", "zone": "plaza", "text": "x", "need": {"k": "some", "zone": "plaza", "n": 3}}, {"id": "m", "zone": "", "text": "x", "need": {"k": "places", "n": 4}}])
	_grind(1)
	_bank()
	_air([], {"from": Vector3(0, 0.5, 0)})
	_land({"pos": Vector3(0, -1, 5), "drop": 1.0, "dist": 5.0})
	_bank()
	check(told.is_empty(), "one after the other is not one line: %s" % str(told))
	_grind(1)
	_air(["kickflip"], {"from": Vector3(0, 0.5, 0)})
	_land({"pos": Vector3(0, -1, 5), "drop": 1.0, "dist": 5.0})
	_bank()
	check(told == ["g", "h"], "both in one, and two districts: %s" % str(told))
	_grind(1)
	_grind(4)
	_grind(5)
	_bank()
	check(sc.lines[-1].spots.size() == 3 and not told.has("s"), "three, but one of the plaza's: %s" % str(told))
	_grind(1)
	_grind(2)
	_grind(3)
	_grind(4)
	_bank()
	check(told.has("s") and told.has("m") and not told.has("n"), "three of the plaza's, four places: %s" % str(told))
	_grind(1)
	_grind(4)
	_grind(6)
	_bank()
	check(told.has("n"), "three districts: %s" % str(told))


func test_different_grinds() -> void:
	_begin([_goal({"k": "grinds", "zone": "plaza", "n": 3})])
	_grind(1, 3.0, "5050")
	_grind(2, 3.0, "5050")
	_grind(1, 3.0, "nose")
	_grind(4, 3.0, "smith")
	_bank()
	check(told.is_empty(), "two kinds here and one elsewhere: %s" % str(told))
	_grind(1, 3.0, "5050")
	_grind(2, 3.0, "smith")
	_grind(1, 3.0, "nose")
	_bank()
	check(told == ["g"], "three kinds: %s" % str(told))
	_begin([_goal({"k": "grinds", "zone": "plaza", "n": 2})])
	_grind(1, 3.0, "5050")
	_grind(2, 0.2, "smith")
	_bank()
	check(told.is_empty(), "a touch is not a grind: %s" % str(told))


func test_a_manual_across_something() -> void:
	_begin([_goal({"k": "manual", "on": ["Pad"], "m": 2.5})])
	_grind(2)
	sim.surf_group = 0
	_ev({"e": "manual", "nose": false, "group": 0})
	sim.manual = 1
	_secs(0.3)
	sim.surf_group = 3
	_secs(0.3)
	sim.manual = 0
	_ev({"e": "manual_end", "why": "down", "dur": 0.6, "nose": false})
	_bank()
	check(told.is_empty(), "not two metres of it: %s" % str(told))
	_grind(2)
	_ev({"e": "manual", "nose": false, "group": 3})
	sim.manual = 1
	_secs(0.5)
	sim.manual = 0
	_ev({"e": "manual_end", "why": "down", "dur": 0.5, "nose": false})
	_bank()
	check(told == ["g"], "three metres of it: %s" % str(told))


## Off the end of a pad, or into a grind, the manual is over without anybody saying so.
func test_a_manual_that_rolls_off_the_end() -> void:
	for how in ["air", "lock"]:
		_begin([_goal({"k": "manual", "on": ["Pad"], "m": 2.5})])
		_ev({"e": "manual", "nose": false, "group": 3})
		sim.manual = 1
		sim.surf_group = 3
		_secs(0.5)
		sc.man.d = 3.0
		sim.manual = 0
		if how == "air":
			_ev({"e": "roll_off"})
			_air([], {"kind": "roll"})
			_land()
		else:
			_grind(2)
		sim.surf_group = 0
		_bank()
		check(told == ["g"], "%s: three metres of it: %s" % [how, str(told)])


func test_through_a_pipe() -> void:
	_begin([_goal({"k": "through", "on": ["Pipe"], "m": 4.0}, "hall")])
	sim.surf_group = 7
	_secs(1.0)
	_grind(2)
	_bank()
	check(told.is_empty(), "before the line: %s" % str(told))
	sim.surf_group = 0
	_grind(2)
	sim.surf_group = 7
	_secs(0.3)
	sim.surf_group = 0
	_grind(1)
	_bank()
	check(told.is_empty(), "not two metres of it: %s" % str(told))
	_grind(2)
	sim.surf_group = 7
	_secs(0.8)
	_bank()
	check(told.is_empty(), "and nothing after it: that is the end of a line, not the middle: %s" % str(told))
	_grind(2)
	sim.surf_group = 7
	_secs(0.8)
	sim.surf_group = 0
	_grind(1)
	_bank()
	check(told == ["g"], "in the line: %s" % str(told))


func test_points_tricks_and_kinds() -> void:
	_begin([_goal({"k": "value", "n": 500}, ""), {"id": "x", "zone": "", "text": "x", "need": {"k": "mix"}}, {"id": "d", "zone": "", "text": "x", "need": {"k": "differ", "n": 4}}])
	_air(["kickflip"])
	_land()
	_air([], {"grabs": ["indy"]})
	_land()
	_grind(1)
	_grind(1)
	_bank()
	check(not told.has("x") and not told.has("d"), "no manual in it, and the same twice: %s" % str(told))
	check(int(sc.lines[-1].value) < 500 and not told.has("g"), "nor so many points: %d, %s" % [sc.lines[-1].value, str(told)])
	# (a manual of less than a metre is none)
	_air(["kickflip"])
	_land()
	_air([], {"grabs": ["indy"]})
	_land()
	_grind(1)
	_ev({"e": "manual", "nose": false, "group": 0})
	sim.manual = 1
	_secs(0.15)
	sim.manual = 0
	_ev({"e": "manual_end", "why": "down", "dur": 0.15, "nose": false})
	_bank()
	check(not told.has("x"), "a touch of a manual: %s" % str(told))
	# (each of the four has to be there)
	for leave_out: String in ["flip", "grab", "grind"]:
		if leave_out != "flip":
			_air(["kickflip"])
			_land()
		if leave_out != "grab":
			_air([], {"grabs": ["indy"]})
			_land()
		if leave_out != "grind":
			_grind(1)
		_ev({"e": "manual", "nose": false, "group": 0})
		sim.manual = 1
		_secs(0.5)
		sc.man.d = 3.0
		sim.manual = 0
		_ev({"e": "manual_end", "why": "down", "dur": 0.5, "nose": false})
		_bank()
		check(not told.has("x"), "without a %s: %s" % [leave_out, str(told)])
	# (in another run: what has been done to death by now is nothing any more)
	sc.used_trick.clear()
	sc.used_part.clear()
	sc.used_spot.clear()
	sc.flat_n = 0
	_air(["kickflip"])
	_land()
	_air([], {"grabs": ["indy"]})
	_land()
	_grind(1)
	_ev({"e": "manual", "nose": false, "group": 0})
	sim.manual = 1
	_secs(0.5)
	sc.man.d = 3.0
	sim.manual = 0
	_ev({"e": "manual_end", "why": "down", "dur": 0.5, "nose": false})
	_bank()
	check(told.has("x") and told.has("d"), "a flip, a grab, a grind and a manual, four different things: %s" % str(told))
	_grind(1, 12.0, "smith")
	_grind(2, 12.0, "nose")
	_grind(4, 12.0, "crook")
	_bank()
	check(told.has("g") and int(sc.lines[-1].value) >= 500, "so many points: %s" % str(told))


## "No two the same": so many different ones are not enough when one of them comes twice.
func test_no_two_the_same() -> void:
	_begin([_goal({"k": "differ", "n": 3}, "")])
	for what: Array in [["kickflip"], ["heelflip"], ["shove"], ["kickflip"]]:
		_air(what)
		_land()
	_bank()
	var names: Array = (sc.lines[-1].items as Array).map(func(i): return i.name)
	check(names.size() == 4 and names[0] == names[3] and names[0] != names[1] and told.is_empty(), "one of them twice: %s %s" % [str(names), str(told)])
	for what: Array in [["kickflip"], ["heelflip"], ["shove"]]:
		_air(what)
		_land()
	_bank()
	check(told == ["g"], "three, all different: %s" % str(told))


## In practice there is no run that could be worth so much or have no fall in it.
func test_practice_is_no_run() -> void:
	_begin([_goal({"k": "total", "n": 200}, ""), {"id": "c", "zone": "", "text": "x", "need": {"k": "clean", "n": 100}}, {"id": "p", "zone": "", "text": "x", "need": {"k": "places", "n": 2}}], 1.0e9)
	_grind(1, 6.0)
	_grind(2, 6.0)
	_bank()
	check(told == ["p"], "a line is a line: %s" % str(told))
	sc.time_left = 0.01
	_secs(0.2)
	check(sc.over and sc.total >= 200 and told == ["p"], "but it is no run: %d, %s" % [sc.total, str(told)])


func test_a_whole_run() -> void:
	_begin([_goal({"k": "total", "n": 200}, ""), {"id": "c", "zone": "", "text": "x", "need": {"k": "clean", "n": 100}}])
	_grind(1, 6.0)
	_grind(2, 6.0)
	_bank()
	check(told.is_empty(), "not before it is over")
	sc.time_left = 0.01
	_secs(0.2)
	check(sc.over and told.has("g") and told.has("c"), "so many points in two minutes, and no fall: %s" % str(told))
	_begin([_goal({"k": "total", "n": 200}, ""), {"id": "c", "zone": "", "text": "x", "need": {"k": "clean", "n": 100}}])
	_grind(1, 6.0)
	_grind(2, 6.0)
	_bank()
	_ev({"e": "bail", "why": "x"})
	sc.time_left = 0.01
	_secs(0.2)
	check(told == ["g"], "with a fall it is not a clean one: %s" % str(told))


## A run that is begun again in the middle of a grind, a manual, a wall or a jump begins with nothing of it.
func test_begun_again_in_the_middle_of_something() -> void:
	var into := {"k": "into", "on": ["Ledge"]}
	# a flip into a grind ...
	_begin([_goal(into)])
	_air(["kickflip"])
	_ev({"e": "lock", "type": "5050", "fs": false, "group": 2, "pos": sim.pos, "t": 0.0})
	_again()
	check(not goals._grinding and goals._into.is_empty(), "nobody grinds")
	# ... a jump with a flip, and then a line that begins on the ground
	_begin([_goal(into)])
	_air(["kickflip"])
	_again()
	check(goals._air.is_empty(), "nobody is in the air")
	_ev({"e": "lock", "type": "5050", "fs": false, "group": 2, "pos": sim.pos, "t": 0.0, "ground": true})
	_ev({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": 2})
	_bank()
	check(told.is_empty(), "a flip of the run before does not count: %s" % str(told))
	# ... a manual across the pad
	_begin([_goal({"k": "manual", "on": ["Pad"], "m": 3.0})])
	_ev({"e": "manual", "nose": false, "group": 3})
	sim.manual = 1
	sim.surf_group = 3
	_secs(1.0)
	_again()
	sim.manual = 0
	check(goals._man.is_empty() and goals._man_m == 0.0, "no metre of it: %.2f" % goals._man_m)
	_grind(1)
	_bank()
	check(told.is_empty(), "nor a manual: %s" % str(told))
	# ... a wall
	_begin([_goal({"k": "wall", "on": ["Wall"], "m": 1.5})])
	_ev({"e": "wall", "group": 4})
	sim.state = SkaterSim.S.WALL
	_secs(0.5)
	_again()
	sim.state = SkaterSim.S.RIDE
	_ev({"e": "wall_end", "why": "end"})
	_grind(1)
	_bank()
	check(told.is_empty(), "nor a wall: %s" % str(told))


## A new run, as the session begins one.
func _again() -> void:
	goals.begin()
	sc.start(120.0)
	_told = sc.feed.size()


func test_what_is_kept() -> void:
	_begin([_goal({"k": "whole", "on": ["Rail"]}), {"id": "o", "zone": "", "text": "x", "need": {"k": "places", "n": 2}}])
	_grind(1, 8.0)
	_bank()
	var kept: Dictionary = JSON.parse_string(JSON.stringify(goals.got))
	_begin([_goal({"k": "whole", "on": ["Rail"]}), {"id": "o", "zone": "", "text": "x", "need": {"k": "places", "n": 2}}])
	goals.got = kept
	_grind(1, 8.0)
	_bank()
	check(told.is_empty(), "what was done before is not done again")
	check(goals.of_zone("plaza").map(func(g): return g.done) == [true] and goals.count() == [1, 2], "and counts: %s %s" % [str(goals.of_zone("plaza")), str(goals.count())])
	goals.begin()
	check(goals.fresh.is_empty(), "a new run has done nothing yet")
