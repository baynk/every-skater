extends TestCase
## The page about the place: the plan is of this level; every district has its goals, its gaps with where from and where to, its
## obstacles by name and its places to start from; all of it can be read at every shape of window; the cursor gets everywhere.
## Written before the page.

const SIZES := [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(2520, 1080), Vector2(1920, 1440)]

var page: PlacePage
var atlas: Atlas
var goals: Goals
var scores := {"best": 0, "best_line": 0, "gaps": {}, "spots": {}, "zones": {}, "goals": {}}
var out: Array = []


func _open(starts := true, size := SIZES[0]) -> void:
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
	goals = Goals.new()
	goals.setup(LineScore.new(), atlas)
	goals.got = scores.goals
	page = PlacePage.new()
	holder.add_child(page)
	page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	page.size = size
	page.setup(atlas, goals)
	page.scores = scores
	page.starts = starts
	out = []
	page.start_here.connect(func(s, _what): out.append(s.id))
	page.closed.connect(func(): out.append("closed"))
	page.open()
	for i in 3:
		await tree.process_frame


func _settle() -> void:
	for i in 60:
		page.tick(1.0 / 60.0)
	await tree.process_frame
	await tree.process_frame


func _written() -> Array:
	Ink.spy = []
	page.redraw_all()
	await tree.process_frame
	await tree.process_frame
	var w: Array = Ink.spy
	Ink.spy = null
	return w.filter(func(x): return x[2] > 0.05 and String(x[0]).strip_edges() != "")


func _keys(list: Array) -> void:
	for k: String in list:
		page.key(k)


func test_the_plan_is_of_this_level() -> void:
	check(FileAccess.file_exists("res://plan/plan.json") and FileAccess.file_exists("res://plan/plan.bin"), "there is a plan")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://plan/plan.json"))
	check(d.level == FileAccess.get_md5("res://level/col.bin"), "the plan is of another level than this one: run  .venv/bin/python tools/ui/plan_draw.py")
	var v := PlanView.new()
	holder.add_child(v)
	check(v.lines.size() == 6, "six kinds of line: %s" % str(v.lines.keys()))
	var n := 0
	for c: String in v.lines:
		n += v.lines[c].size() / 2
		for p: Vector2 in v.lines[c]:
			if not v.box.grow(0.6).has_point(p):
				check(false, "a line of '%s' is outside the plan: %s" % [c, p])
				break
	between(n, 2000, 60000, "pieces of line")
	check(v.tone != null, "and its relief")
	v.queue_free()


func test_every_district_can_be_read() -> void:
	for size: Vector2 in SIZES:
		await _open(true, size)
		var whole := Rect2(Vector2.ZERO, size)
		for i in atlas.zones.size() + 1:
			page.look(i)
			await _settle()
			var w := await _written()
			var said: Array = w.map(func(x): return x[0])
			var want: Array = []
			if i == 0:
				want = goals.of_zone("").map(func(g): return g.text)
			else:
				var z: Dictionary = atlas.zones[i - 1]
				want = [z.name]
				want.append_array(goals.of_zone(z.id).map(func(g): return g.text))
				want.append_array(z.gaps.map(func(k): return atlas.gaps[k].name))
				want.append_array(z.groups.map(func(g): return atlas.groups[g].name))
				want.append_array(z.spawns.map(func(s): return s.id))
			for t: String in want:
				if not said.has(t):
					check(false, "%s, page %d: '%s' is not there" % [size, i, t])
			for x: Array in w:
				var r: Rect2 = x[1]
				if not whole.grow(-24.0).encloses(r):
					check(false, "%s, page %d: '%s' is outside the picture: %s" % [size, i, x[0], r])
				if int(x[3]) < 24:
					check(false, "%s, page %d: '%s' is too small: %d" % [size, i, x[0], x[3]])
			for a in w.size():
				for b in a:
					var q: Rect2 = (w[a][1] as Rect2).intersection(w[b][1])
					if q.size.x > 3.0 and q.size.y > 3.0:
						check(false, "%s, page %d: '%s' lies on '%s'" % [size, i, w[a][0], w[b][0]])
		page.queue_free()
		await tree.process_frame


func test_the_cursor_gets_everywhere() -> void:
	await _open()
	check(page.zone == 0 and not page.inside, "it begins with all of it")
	_keys(["down", "down"])
	check(page.zone == 2, "down the districts")
	_keys(["up", "up", "up"])
	check(page.zone == atlas.zones.size(), "and round")
	_keys(["down", "down"])
	check(page.zone == 1 and atlas.zones[0].id == "plaza", "the plaza is first")
	_keys(["right"])
	check(page.inside and page.at == 0, "into it")
	var seen := {}
	for i in 60:
		seen[page.at] = true
		page.key("down")
	var n: int = page.rows.size()
	for i in n:
		# (what is beside something is reached with left and right)
		if not seen.has(i):
			page.at = i
			page.key("left")
			check(page.inside and page.at != i and seen.has(page.at), "row %d can be reached: '%s'" % [i, page.rows[i].text])
	page.at = 0
	_keys(["left"])
	check(not page.inside, "left: out again")
	_keys(["right", "cancel"])
	check(not page.inside and out.is_empty(), "so is back")
	_keys(["cancel"])
	check(out == ["closed"], "and back once more leaves")


func test_a_place_to_start_from() -> void:
	await _open(true)
	page.look(1)
	_keys(["right"])
	while page.rows[page.at].k != "start":
		page.key("down")
	check(page.rows[page.at].text == "Headworks", "the plaza's first: %s" % page.rows[page.at].text)
	_keys(["accept"])
	check(out == ["Headworks"], "practice begins there: %s" % str(out))
	await _open(false)
	page.look(1)
	_keys(["right"])
	for r: Dictionary in page.rows:
		check(r.k != "start", "in the middle of a run there are none")
	# (a goal or a gap does nothing when it is chosen)
	_keys(["accept"])
	check(out.is_empty(), "nothing to choose: %s" % str(out))


func test_a_gap_that_has_not_been_found() -> void:
	scores.gaps = {"Upper Eight": true}
	await _open()
	var g := atlas.gap("Parapet Drop")
	var z := 0
	for i in atlas.zones.size():
		if atlas.zones[i].id == g.zone:
			z = i + 1
	page.look(z)
	await _settle()
	var w: Array = (await _written()).map(func(x): return x[0])
	check(w.has("Parapet Drop") and not " ".join(w).contains(g.hint.left(16)), "its name, and no more")
	check(page.plan.marks.filter(func(m): return m[0] == "arrow").is_empty(), "and nothing on the plan")
	_keys(["right"])
	while page.rows[page.at].text != "Parapet Drop":
		page.key("down")
	await _settle()
	w = (await _written()).map(func(x): return x[0])
	var all := " ".join(w)
	check(all.contains(g.from) and all.contains(g.to), "where from and where to: %s" % all)
	check(all.contains(g.hint.left(16)), "and how to find it")
	var arrows: Array = page.plan.marks.filter(func(m): return m[0] == "arrow")
	check(arrows.size() == g.ways.size(), "on the plan: %s" % str(arrows))
	check((arrows[0][1] as Vector2).distance_to(Vector2(g.ways[0][0].x, g.ways[0][0].z)) < 0.01, "from where it goes")
	# one that has been found stays on the plan
	page.look(0)
	for i in atlas.zones.size():
		if atlas.zones[i].id == "doubleset":
			page.look(i + 1)
	await _settle()
	check(page.plan.marks.filter(func(m): return m[0] == "arrow").size() == 1, "one that has been found is drawn")


func test_what_is_done_is_ticked_off() -> void:
	scores.goals = {"plaza_rail": true, "places_5": true}
	scores.spots = {"6": true}
	scores.gaps = {"Upper Eight": true}
	scores.zones = {"plaza": 1234}
	scores.best = 9876
	await _open()
	page.look(1)
	var by := {}
	for r: Dictionary in page.rows:
		by[r.text] = r.done
	check(by["Grind the Gauge Rail end to end"] and not by["Manual across the Weighbridge"], "goals: %s" % str(by))
	check(by["Gauge Rail"] and not by["The Wave"], "obstacles")
	await _settle()
	var w: Array = (await _written()).map(func(x): return x[0])
	check(" ".join(w).contains("1,234"), "the best line of the district: %s" % str(w))
	# (what there is of it, counted from the level itself)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	var here: int = (meta.groups as Dictionary).values().filter(func(g): return g.zone == "plaza").size()
	check(here > 5 and " ".join(w).contains("1 of %d" % here), "how many of its %d obstacles: %s" % [here, str(w)])
	page.look(0)
	await _settle()
	w = (await _written()).map(func(x): return x[0])
	var gaps := {}
	for gp: Dictionary in meta.gaps:
		gaps[gp.name] = true
	for t in ["2 of %d" % goals.count()[1], "1 of %d" % gaps.size(), "1 of %d" % (meta.groups as Dictionary).size(), "9,876"]:
		check(" ".join(w).contains(t), "all of it: %s in %s" % [t, str(w)])


## ... what belongs to it: all of it, as far as it does not reach a long way out of the district; and of that the part that is in it.
func test_the_marks_are_in_the_frame() -> void:
	await _open()
	for i in atlas.zones.size():
		page.look(i + 1)
		await _settle()
		var z: Dictionary = atlas.zones[i]
		var near_it := Rect2(z.min, (z.max as Vector2) - (z.min as Vector2)).grow(PlacePage.BEYOND - 0.1)
		var n := 0
		for m: Array in page.plan.marks:
			if m[0] != "edge":
				continue
			n += 1
			for p: Vector2 in m[1]:
				if near_it.has_point(p) and not _in_frame(p):
					check(false, "%s: an obstacle's edge is outside the frame: %s" % [z.name, page.plan.to_px(p)])
					break
		check(n > 0, "%s has its obstacles on the plan" % z.name)
		check(page.plan.asked.size.x <= near_it.size.x + 7.0 and page.plan.asked.size.y <= near_it.size.y + 7.0, "%s: it is not made small by a wall that goes on for ever: %s of %s" % [z.name, str(page.plan.asked.size), str(near_it.size)])


func _in_frame(p: Vector2, by := 1.0) -> bool:
	return Rect2(Vector2.ZERO, page.plan.size).grow(by).has_point(page.plan.to_px(p))


## Whatever the cursor is on is all in the frame: an obstacle to its end, both ends of a gap, everything a goal is about.
func test_what_the_cursor_is_on_is_seen() -> void:
	await _open()
	for i in atlas.zones.size():
		page.look(i + 1)
		page.key("right")
		for k in page.rows.size():
			page.at = k
			page._changed()
			page.plan.look_at_rect(page.plan.asked, true)
			var r: Dictionary = page.rows[k]
			var pts := PackedVector2Array()
			match r.k:
				"spot":
					for e: PackedVector2Array in atlas.groups[r.ref].edges:
						pts.append_array(e)
				"gap":
					for w: Array in atlas.gaps[r.ref].ways:
						pts.append(Vector2(w[0].x, w[0].z))
						pts.append(Vector2(w[1].x, w[1].z))
				"goal":
					for nm: String in page._need(r.ref).get("on", []):
						for g: int in atlas.spots_named(nm):
							for e: PackedVector2Array in atlas.groups[g].edges:
								pts.append_array(e)
							if atlas.groups[g].edges.is_empty() and atlas.groups[g].at != Vector3.ZERO:
								pts.append(Vector2(atlas.groups[g].at.x, atlas.groups[g].at.z))
					if page._need(r.ref).has("name"):
						for w: Array in atlas.gap(page._need(r.ref).name).ways:
							pts.append(Vector2(w[0].x, w[0].z))
							pts.append(Vector2(w[1].x, w[1].z))
				"start":
					pts.append(Vector2(atlas.zones[i].spawns[r.ref].pos[0], atlas.zones[i].spawns[r.ref].pos[2]))
			for p in pts:
				if page.plan.box.grow(-0.2).has_point(p) and not _in_frame(p):
					check(false, "%s, %s: it is outside the frame: %s" % [atlas.zones[i].name, r.text, str(page.plan.to_px(p))])
					break
		# out of it again: the district as it was
		page.key("cancel")
		var asked := page.plan.asked
		page.look(i + 1)
		check(asked == page.plan.asked, "%s: out of it again, the district" % atlas.zones[i].name)


## White is what has been skated: the place's own walls are not as white as that when one looks at a district.
func test_what_is_white_has_been_skated() -> void:
	await _open()
	page.look(1, true)
	for c: String in PlanView.LINES:
		check(page.plan.strength(c) <= 0.66, "%s: %.2f" % [c, page.plan.strength(c)])
	page.look(0, true)
	check(page.plan.strength("cut") > 0.9, "(the whole place is a drawing: %.2f)" % page.plan.strength("cut"))


## A long district does not fill half of the frame with what is not there.
func test_the_plan_fills_its_frame() -> void:
	for size in SIZES:
		await _open(true, size)
		for i in atlas.zones.size() + 1:
			page.look(i, true)
			await _settle()
			var k := page.plan.scale_now()
			var seen := Rect2(page.plan.view.get_center() - page.plan.size * 0.5 / k, page.plan.size / k)
			var b := page.plan.box
			for ax in 2:
				var what := "%s, %s: from %.0f to %.0f of %.0f to %.0f" % ["all" if i == 0 else atlas.zones[i - 1].name, str(size), seen.position[ax], seen.end[ax], b.position[ax], b.end[ax]]
				if seen.size[ax] <= b.size[ax] + 0.1:
					check(seen.position[ax] > b.position[ax] - 1.0 and seen.end[ax] < b.end[ax] + 1.0, "nothing but the place: " + what)
				else:
					near(seen.get_center()[ax], b.get_center()[ax], 0.6, "the place in the middle: " + what)
			if i > 0:
				# and the district is in it, all of it
				var z: Dictionary = atlas.zones[i - 1]
				check(seen.grow(0.6).encloses(Rect2(z.min, z.max - z.min).intersection(b)), "all of %s" % z.name)
		page.queue_free()
		await tree.process_frame


## How many districts there are is counted, not known by heart.
func test_the_districts_are_counted() -> void:
	await _open()
	check(page.said()[1].begins_with(PlacePage.number(atlas.zones.size()) + " districts"), "of %d: '%s'" % [atlas.zones.size(), page.said()[1]])
	for k: Array in [[2, "Two"], [13, "Thirteen"], [20, "Twenty"], [31, "31"]]:
		check(PlacePage.number(k[0]) == k[1], "%d is %s: %s" % [k[0], k[1], PlacePage.number(k[0])])
	atlas.zones = atlas.zones.slice(0, 9)
	check(page.said()[1].begins_with("Nine districts"), "of nine: '%s'" % page.said()[1])


func test_where_he_is() -> void:
	await _open()
	page.him = {"at": Vector2(-20, -30), "dir": Vector2(1, 0)}
	page.open("plaza")
	await _settle()
	check(page.zone == 1, "it opens with the district he is in")
	check(page.plan.marks.filter(func(m): return m[0] == "here").size() == 1, "and he is on the plan")


func test_nothing_is_drawn_again_that_has_not_changed() -> void:
	await _open()
	page.look(3)
	await _settle()
	var n := Piece.draws
	var p := PlanView.draws
	for i in 20:
		page.tick(1.0 / 60.0)
		await tree.process_frame
	check(Piece.draws == n and PlanView.draws == p, "drawn again %d, %d times" % [Piece.draws - n, PlanView.draws - p])
