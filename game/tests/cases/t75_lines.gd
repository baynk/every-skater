extends TestCase
## Lines to find: what a program has linked, obstacle by obstacle, is there to be found after everything else: "Goals and places" lists it, draws
## the way on the plan, and a banked line that goes the same way ticks it. (The brief: "after an hour I should still be finding lines". The lines
## are the prover's, tools/ui/lines.py.) Written before it.

const SIZES := [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(2520, 1080), Vector2(1920, 1440)]
const LINES := [{"id": "l_a", "zone": "plaza", "places": [1, 2, 3, 4], "secs": 7.0}, {"id": "l_b", "zone": "basin", "places": [4, 3], "secs": 5.0}]

var atlas: Atlas
var goals: Goals
var sc: LineScore
var page: PlacePage
var told: Array = []


func _place(lines: Array) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	var es := EdgeSet.new()
	for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://level/edges.json")):
		var p := PackedVector3Array()
		for q: Array in e.pts:
			p.append(Vector3(q[0], q[1], q[2]))
		es.add_polyline(p, e.kind, e.surf, Vector3.ZERO, Vector3.UP, 0.0, e.closed, e.get("name", ""), int(e.get("group", 0)))
	es.build()
	for s: Dictionary in meta.spawns:
		s.id = s.name
	atlas = Atlas.new()
	atlas.setup(meta, es)
	sc = LineScore.new()
	goals = Goals.new()
	goals.lines = lines
	goals.setup(sc, atlas)
	told = []
	goals.done.connect(func(g):
		if String(g.id).begins_with("l_"):
			told.append(g.id))


func _banked(spots: Array) -> void:
	sc.lines.append({"spots": spots, "items": [], "value": 100, "mult": spots.size()})
	goals.on_score({"k": "bank"})


func test_a_line_that_goes_the_same_way_ticks_it() -> void:
	_place(LINES)
	check(goals.lines_count() == [0, 2], "two to find: %s" % str(goals.lines_count()))
	var n := goals.count()
	_banked([1, 3, 2, 4])
	check(told.is_empty(), "not in another order: %s" % str(told))
	_banked([1, 2, 3])
	check(told.is_empty(), "nor without the last: %s" % str(told))
	_banked([9, 1, 7, 2, 3, 10003, 8, 4, 5])
	check(told == ["l_a"], "with others between them: %s" % str(told))
	_banked([1, 2, 3, 4])
	check(told == ["l_a"], "once")
	_banked([4, 3])
	check(told == ["l_a", "l_b"] and goals.lines_count() == [2, 2], "the other: %s" % str(told))
	check(goals.count()[1] == n[1], "they are no goals: %s" % str(goals.count()))
	check(goals.of_zone("plaza").all(func(g): return not String(g.id).begins_with("l_")) and goals.open_of("").all(func(g): return not String(g.id).begins_with("l_")), "nor in their lists")
	check(goals.text_of("l_a").contains("4") and goals.text_of("l_a").contains(atlas.groups[1].name) and goals.text_of("l_a").contains(atlas.groups[4].name), "from where to where, and how many: '%s'" % goals.text_of("l_a"))
	# one that asks for what is not there is not asked for
	_place(LINES + [{"id": "l_c", "zone": "plaza", "places": [1, 99999], "secs": 1.0}])
	check(goals.lines_count()[1] == 2, "what is not there: %s" % str(goals.lines_count()))


func test_the_games_own() -> void:
	var l := Goals.read_lines("res://plan/lines.json")
	check(l.size() >= 16, "lines of the place: %d" % l.size())
	_place(l)
	check(goals.lines_count()[1] == l.size(), "all of them are there: %s of %d" % [str(goals.lines_count()), l.size()])


func _open() -> void:
	_place(Goals.read_lines("res://plan/lines.json"))
	page = PlacePage.new()
	holder.add_child(page)
	page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	page.size = SIZES[0]
	page.setup(atlas, goals)
	page.open()
	await tree.process_frame


func _written() -> Array:
	Ink.spy = []
	for i in 40:
		page.tick(1.0 / 60.0)
	page.redraw_all()
	await tree.process_frame
	await tree.process_frame
	var w: Array = Ink.spy
	Ink.spy = null
	return w.filter(func(x): return x[2] > 0.05 and String(x[0]).strip_edges() != "")


func test_the_page() -> void:
	await _open()
	var n := atlas.zones.size()
	goals.got[String(goals.lines[0].id)] = true
	for size: Vector2 in SIZES:
		page.size = size
		await tree.process_frame
		page.look(n + 1, true)
		var w := await _written()
		var all: Array = w.map(func(x): return x[0])
		check(all.has("Lines") and all.any(func(x): return String(x).contains("1 of %d" % goals.lines.size())), "%s: the list says it: %s" % [str(size), str(all.slice(0, 30))])
		check(page.rows.size() == goals.lines.size() and page.rows.all(func(r): return r.k == "line"), "%s: a row for each: %d" % [str(size), page.rows.size()])
		check(page.rows[0].done and not page.rows[1].done, "%s: ticked" % str(size))
		var sizes := {}
		for x: Array in w:
			if String(x[0]).contains(" to ") and goals.lines.any(func(l): return x[0] == page.atlas.groups[int(l.places[0])].name + " to " + page.atlas.groups[int(l.places[-1])].name):
				sizes[int(x[3])] = int(sizes.get(int(x[3]), 0)) + 1
		check(sizes.size() == 1 and sizes.values()[0] == goals.lines.size(), "%s: all in one size of type: %s" % [str(size), str(sizes)])
		for x: Array in w:
			check(Rect2(Vector2.ZERO, size).grow(-20.0).encloses(x[1]), "%s: '%s' is inside: %s" % [str(size), x[0], str(x[1])])
		for i in w.size():
			for j in i:
				check(not (w[i][1] as Rect2).grow(-3.0).intersects((w[j][1] as Rect2).grow(-3.0)), "%s: '%s' does not lie on '%s'" % [str(size), w[i][0], w[j][0]])
		# what the cursor is on is told and drawn
		page.key("right")
		for k in 3:
			page.key("down")
		var say := page.said()
		var names: Array = (goals.lines[3].places as Array).map(func(p): return String(atlas.groups[int(p)].name))
		check(names.all(func(x): return String(say[1]).contains(x)), "%s: every obstacle by name: %s" % [str(size), str(say)])
		check(page.plan.marks.filter(func(m): return m[0] == "arrow").size() >= names.size() - 1, "%s: the way from one to the next: %s" % [str(size), str(page.plan.marks.filter(func(m): return m[0] == "arrow").size())])
		w = await _written()
		for x: Array in w:
			check(Rect2(Vector2.ZERO, size).grow(-20.0).encloses(x[1]), "%s: '%s' is inside: %s" % [str(size), x[0], str(x[1])])
		page.key("left")
	# round and round through the list, and by mouse
	page.look(0)
	page.key("up")
	check(page.zone == n + 1, "up from the first is the last: %d" % page.zone)
	page.key("down")
	check(page.zone == 0, "and down again the first: %d" % page.zone)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = page.zone_rect(n + 1).get_center()
	page.mouse(e)
	check(page.zone == n + 1, "a click on it: %d" % page.zone)
