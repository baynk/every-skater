extends TestCase
## What main's last list of Nov 29 (08:55) asks of the words: a sentence of what to do under every goal, in the pause and on the page of goals; words of the result page that are explained or gone;
## one key, one meaning; why it is not yet "now"; an arrow that does not hop; and a lesson only where it can be done. Written before it.

const How := preload("res://src/ui/goal_how.gd")
const Prompts := preload("res://src/ui/prompts.gd")

var main: Node
var drive: Node


func finish() -> void:
	Controls.last_device_pad = false
	Bindings.reset()
	Ink.spy = null
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _game() -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	await _f(10)


func _written() -> Array:
	Ink.spy = []
	main.screens.redraw_all()
	main.screens.place.redraw_all() if main.screens.place.has_method("redraw_all") else null
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.3)
	Ink.spy = null
	return w


# ---- 3: what a goal wants --------------------------------------------------------------------------------

## Every goal has a sentence, short enough for a line, with the keys he has, and no word of the trade in it that is not said what it is.
func test_every_goal_says_what_to_do() -> void:
	Ink.load_fonts()
	for pad: bool in [false, true]:
		var widest := 0.0
		for g: Dictionary in Goals.LIST:
			var s := How.of(g, pad)
			check(s.length() > 12 and s.ends_with("."), "%s: '%s'" % [g.id, s])
			check(not s.contains("{") and not s.contains("  "), "%s: '%s'" % [g.id, s])
			widest = maxf(widest, Ink.width(s, 28, Ink.cond))
			for w: String in ["hip", "hubba", "headwall", "penstock"]:
				if String(g.text).to_lower().contains(w):
					check(s.contains(w + " is"), "%s: what that is: '%s'" % [g.id, s])
			if (g.need as Dictionary).get("flip", false):
				check(s.contains(Bindings.name_of("flip", pad)), "%s: with the key: '%s'" % [g.id, s])
			if (g.need as Dictionary).get("grab", false):
				check(s.contains(Bindings.name_of("grab", pad)), "%s: with the key: '%s'" % [g.id, s])
			if g.need.k in ["whole", "grind"]:
				check(s.contains(Bindings.name_of("pop", pad)) and s.contains(Bindings.name_of("lock", pad)), "%s: '%s'" % [g.id, s])
			if g.need.k == "wall":
				check(s.contains("on a slant"), "as the page has it: '%s'" % s)
		info["widest, 28, %s" % ("pad" if pad else "keys")] = widest
		check(widest <= 727.0, "in a line of the pause: %.0f" % widest)


## In the pause under each that is not done; on the page of goals and places under the plan. Not in the run.
func test_where_a_goal_says_it() -> void:
	await _game()
	main.go("run")
	await _f(30)
	main.go("pause")
	var gs: Array = [Goals.LIST[0], Goals.LIST[15], Goals.LIST[21]]
	main.screens.about = {"name": "Headworks Plaza", "best": "", "goals": gs.map(func(g): return {"id": g.id, "text": g.text, "done": g.id == gs[1].id}), "more": [{"id": "places_5", "text": "A line of five obstacles", "done": false}], "count": "1 of 60 goals"}
	await _f(5)
	var t: Array = (await _written()).map(func(x): return String(x[0]))
	check(t.has(How.of(gs[0])), "under it: %s" % str(t))
	check(not t.has(How.of(gs[1])), "what is done needs none: %s" % str(t))
	check(t.has(How.of(gs[2])), "and the other")
	# where there are many the page keeps its foot
	main.screens.about.goals = Goals.LIST.slice(0, 5).map(func(g): return {"id": g.id, "text": g.text, "done": false})
	main.screens.about.more = [{"id": "places_5", "text": "A line of five obstacles", "done": false}, {"id": "line_5k", "text": "5,000 in one line", "done": false}, {"id": "mix", "text": "A flip, a grab, a grind, a manual: one line", "done": false}]
	await _f(5)
	for x: Array in await _written():
		check((x[1] as Rect2).end.y < main.screens.size.y - 4.0, "'%s' is on the page: %s" % [x[0], str(x[1])])
	check((await _written()).any(func(x): return x[0] == "1 of 60 goals"), "the count is")
	# on the page
	var pg := PlacePage.new()
	pg.goals = main.session.goals
	pg.atlas = main.session.atlas
	main.session.goals.list = [{"id": "g1", "zone": "", "text": "A hubba, top to bottom", "need": {"k": "whole", "on": ["Bar"]}}, {"id": "g2", "zone": "", "text": "Flip down the Upper Eight", "need": {"k": "gap", "name": "nowhere", "flip": true}}]
	pg.inside = true
	pg.rows = [{"k": "goal", "text": "A hubba, top to bottom", "done": false, "ref": "g1"}]
	pg.at = 0
	check(str(pg.said()).contains(How.of(main.session.goals.list[0])), "under the plan: %s" % str(pg.said()))
	pg.rows[0].done = true
	check(str(pg.said()).contains("Done."), "done is done: %s" % str(pg.said()))
	pg.free()
	# not in a run
	main.go("run")
	await _f(20)
	check(not main.hud.notices.any(func(n): return String(n.sub).contains("let go of")), "not in the run: %s" % str(main.hud.notices))


# ---- 3: the result page, and a key that means one thing -------------------------------------------------

func test_the_result_is_in_plain_words() -> void:
	await _game()
	var r := {"new_gaps": [], "total": 4435, "best_before": 0, "lines": 6, "longest": 9, "mult": 2, "falls": 2, "lost": 65, "best_line": {"value": 854, "base": 427, "mult": 2, "items": [], "spots": [1, 2]}, "gaps_total": 25, "gaps_found": 0,
		"spots_total": 182, "spots_found": 9, "best_spots": [], "goals": [], "goals_got": 2, "goals_total": 60, "air": 0.0, "air_on": ""}
	main.screens.result = r
	main.go("result")
	main.screens.result = r
	await _f(60)
	# (which of the two it is it looks up in every picture)
	main.set_process(false)
	main.screens.sheet = false
	main.screens.redraw_all()
	var t := " | ".join((await _written()).map(func(x): return String(x[0])))
	check(t.contains("Longest line | 9 tricks") and t.contains("2   65 lost in falls and bumps") and not t.contains("Gaps"), "as a table: %s" % t)
	main.screens.sheet = true
	main.screens.redraw_all()
	await _f(3)
	t = " | ".join((await _written()).map(func(x): return String(x[0])))
	check(not t.contains("gaps"), "0 of 25 of something nobody has told of is not said: %s" % t)
	check(t.contains("9 of 182 obstacles") and t.contains("2 of 60 goals"), "what he has seen is: %s" % t)
	check(t.contains("2 falls") and t.contains("65 lost in falls and bumps"), "what was lost, and by what: %s" % t)
	check(t.contains("Longest line 9 tricks"), "the longest of what: %s" % t)
	r.gaps_found = 3
	main.screens.result = r
	main.screens.redraw_all()
	await _f(10)
	t = " | ".join((await _written()).map(func(x): return String(x[0])))
	check(t.contains("3 of 25 named jumps"), "with some it says what they are: %s" % t)


## H is for what is said: it skips a lesson, it hides the list. What shows the controls is Tab, everywhere.
func test_h_and_tab() -> void:
	await _game()
	var t: Array = (await _written()).map(func(x): return String(x[0]))
	check(t.has("Tab") and t.has("controls") and not t.has("H"), "the title: %s" % str(t))
	await _f(5)
	drive.send_key("enter", true)
	await _f(3)
	drive.send_key("enter", false)
	await _f(30)
	t = (await _written()).map(func(x): return String(x[0]))
	check(main.mode == "howto" and t.has("Tab") and t.has("all the controls") and not t.has("H"), "the card: %s" % str(t))
	main.go("practice")
	await _f(40)
	var k: Array = main.practice.keys()
	check(k[-1][1] in ["skip the lesson", "hide this list"], "in practice it says which of the two: %s" % str(k[-1]))
	main.practice.lesson = false
	check(main.practice.keys()[-1][1] == "hide this list", "'%s'" % main.practice.keys()[-1][1])


# ---- 4: the arrow -----------------------------------------------------------------------------------------

## The arrow comes up somewhere else no more than once a second, and not at all in a pipe.
func test_the_arrow_comes_up_once_a_second() -> void:
	await _game()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	main.coach.on = false
	await _f(30)
	main.test_place(0.6, 0.0, 12.0, 0.0, 0.0)
	await _f(60)
	var h: Hud = main.hud
	var c: Coach = main.coach
	c._sites = {}
	var cam: Camera3D = main.session.cam
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var right := ahead.cross(Vector3.UP)
	# (two in the picture, far apart, and two that are not: it stands on the thing itself or nowhere, since round 4)
	# (9 and 13 m ahead until the camera went up: from there they lie too low in this square picture, n353)
	var places := [ahead * 20.0 - right * 8.0, -ahead * 9.0 + right * 3.0, ahead * 26.0 + right * 4.0, -ahead * 6.0]
	var last := Vector2.INF
	var when: Array = []
	for i in 360:
		c.a = 1.0
		# (what it points to is another every third of a second)
		c.target = main.session.sim.pos + places[(i / 20) % 4]
		h._tick_mark(1.0 / 60.0)
		var p := h._piece("mark")
		if p.visible:
			if last != Vector2.INF and p.position.distance_to(last) > 200.0:
				when.append(i / 60.0)
			last = p.position
	check(when.size() >= 2, "(it has come up elsewhere: %s, %s)" % [str(when), str(places.map(func(q): return cam.unproject_position(main.session.sim.pos + q)))])
	for k in range(1, when.size()):
		check(float(when[k]) - float(when[k - 1]) >= 0.98, "once a second: %s" % str(when))
	# nor on the list of the keys, which is there in practice
	check(not h.keys.is_empty(), "(the list is there)")
	var kr := h._keys_rect()
	for k in 5:
		for i in 5:
			h._mark_new = 9.0
			c.a = 1.0
			var scr := kr.position + kr.size * Vector2(0.1 + 0.2 * k, 0.1 + 0.2 * i)
			c.target = cam.project_position(scr, 9.0) - Vector3.UP * 0.30
			h._tick_mark(1.0 / 60.0)
			check(not Rect2(h._piece("mark").position - Vector2(40, 40), Vector2(80, 80)).intersects(kr), "%d %d: it lies on the list: %s, %s" % [k, i, str(h._piece("mark").position), str(kr)])
	h._mark_new = 9.0
	# in a pipe
	c.target = main.session.sim.pos + places[2]
	c.roofed = true
	h._tick_mark(1.0 / 60.0)
	check(not h._piece("mark").visible, "none in a pipe")
	c.roofed = false
	for i in 90:
		h._tick_mark(1.0 / 60.0)
	check(h._piece("mark").visible, "outside there is one")


# ---- 1: a lesson only where it can be done ----------------------------------------------------------------

## The wallride is none of the first run's (three fresh persons never got it there): twelve squares and not thirteen, and "that is all of it" when those are done; in practice there are thirteen. Its
## arrow points only to faces where nine of ten rides came (tests/lesson_try.gd wallspots).
func test_the_wall_is_for_practice() -> void:
	var c := Coach.new()
	c.leaves = Coach.NOT_FIRST
	c.begin()
	check(Coach.NOT_FIRST == ["wall"] and c.of == Coach.LESSONS.size() - 1, "one fewer: %d" % c.of)
	var sim := SkaterSim.new()
	for l: Array in Coach.LESSONS:
		if l[0] != "wall":
			c.known[l[0]] = true
	c.begin()
	check(c._pick(sim) == "", "nothing more is asked: '%s'" % c._pick(sim))
	check(c.done_n == c.of, "all done: %d of %d" % [c.done_n, c.of])
	c.leaves = []
	c.begin()
	check(c.of == Coach.LESSONS.size() and c._pick(sim) == "wall", "in practice it is: '%s'" % c._pick(sim))
	# where
	c.know_walls([{"kind": "wall", "name": "Sluice Gates", "pos": [55.5, 9.8, -53.0]}, {"kind": "wall", "name": "Rack Wall", "pos": [-23.7, 7.4, -40.0]}])
	check((c._sites.wall as PackedVector3Array).size() >= 2 and not Coach.WALL_SPOTS.any(func(w): return w[0] == "Rack Wall"), "(there are some, none of the Rack Wall: %s)" % str(c._sites.wall))
	for q: Vector3 in c._sites.wall:
		check(Coach.WALL_SPOTS.any(func(w): return (w[1] as Vector3).distance_to(q) < 0.01), "only those: %s" % str(q))
	check(not Array(c._sites.wall).any(func(q): return (q as Vector3).z > -40.0 and (q as Vector3).x < 0.0), "not the side of the Rack Wall with things before it: %s" % str(c._sites.wall))
	var d := Coach.new()
	d.know_walls([{"kind": "wall", "name": "Somewhere else", "pos": [0, 0, 0]}])
	check(not d._sites.has("wall"), "another place has none")


func test_the_game_leaves_it_out_in_a_run() -> void:
	await _game()
	main.go("run")
	await _f(3)
	check(main.coach.leaves == Coach.NOT_FIRST, "a run: %s" % str(main.coach.leaves))
	main.go("practice")
	await _f(3)
	check(main.coach.leaves.is_empty(), "practice: %s" % str(main.coach.leaves))


## The kerb that is meant is lit, along the edge he is to ride at, and its words say so.
func test_the_kerb_is_lit() -> void:
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.18, 0), Vector3(0, 0.18, -8)]), "kerb", "granite", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "", 59)
	es.add_polyline(PackedVector3Array([Vector3(5, 0.28, 0), Vector3(5, 0.28, -8)]), "kerb", "granite", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "", 60)
	es.build()
	var c := Coach.new()
	c.begin()
	c.know({59: "The Weighbridge", 60: "Pool Wall East"}, es)
	for l: Array in Coach.LESSONS:
		if l[0] != "kerb":
			c.known[l[0]] = true
	var sim := SkaterSim.new()
	sim.pos = Vector3(3.5, 0, -4)
	for i in 240:
		c.tick(1.0 / 60.0, sim)
	check(c.asking == "kerb" and c.a > 0.9, "it is asked: '%s'" % c.asking)
	check(c.text == "The lit kerb: ride at it, Space held,\nand you roll up on it", "'%s'" % c.text)
	var e := c.lit_edge()
	check(not e.is_empty() and int(e.poly) == 0 and absf(float(e.s) - 4.0) < 1.6, "that one (the other is too high), where he is: %s" % str(e))
	c.asking = "wall"
	check(c.lit_edge().is_empty(), "nothing else is lit")
	var d := Coach.new()
	check(d.lit_edge().is_empty(), "nor anything when nothing is asked")


# ---- 2: why not yet ---------------------------------------------------------------------------------------

## The word is what helps: he is put somewhere near an edge of the lot; where a jump would not take it the word is said, and doing what it says makes it one that would. It touches nothing of him.
func test_the_word_is_what_helps() -> void:
	if not ResourceLoader.exists("res://src/game/aim_help.gd"):
		return
	await _game()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(20)
	var s: SkaterSim = main.session.sim
	var aim: RefCounted = main.session.aim
	main.session.hold(true)
	var why: RefCounted = load("res://src/ui/why_not.gd").new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 122
	var count := {}
	var held := 0
	var alone := 0
	var us: Array = []
	for i in 240:
		# (beside the long ledge and the low one, in either direction)
		var r := rng.randf_range(0.05, 2.4)
		var x: float = 1.0 - r if i % 2 == 0 else -11.4 + r
		var to := (1.0 if i % 2 == 0 else -1.0) * rng.randf_range(-0.25, 1.0)
		var way := -1.0 if i % 4 < 2 else 1.0
		s.reset(Vector3(x, 0.0, rng.randf_range(-15.0, -9.0)), Vector3(sin(to), 0, way * cos(to)), rng.randf_range(1.4, 7.0), i)
		s.push_rest = 99.0
		var inp := SimInput.new()
		s.tick(inp, 1.0 / 120.0)
		s.events.clear()
		var now := Prompts.near(s)
		if s.state != SkaterSim.S.RIDE or now.is_empty():
			continue
		aim.reset()
		var was := [s.pos, s.vel, s.state, s.ticks]
		var taken: bool = not aim.would_take().is_empty()
		var t0 := Time.get_ticks_usec()
		var w: String = why.word(s, {"poly": now.poly, "s": now.s, "at": now.at, "dir": now.dir}, now.right)
		us.append(Time.get_ticks_usec() - t0)
		check(was == [s.pos, s.vel, s.state, s.ticks], "nothing of him is touched")
		if taken:
			continue
		held += 1
		count[w] = int(count.get(w, 0)) + 1
		if w in ["closer", "too close", "turn left", "turn right", "faster", "slower"] and not why._is.is_empty():
			# what it says alone
			var key: String = {"closer": "closer", "too close": "off", "turn left": "along", "turn right": "along", "faster": "faster", "slower": "slower"}[w]
			alone += int(why._takes([key]))
	us.sort()
	info["words"] = count
	info["not yet, in all"] = held
	info["doing it alone is enough"] = alone
	info["all of it at once, ms: middle, most"] = [us[us.size() / 2] / 1000.0, us[-1] / 1000.0] if not us.is_empty() else []
	check(held >= 30, "(there was something to say: %d)" % held)
	var said := held - int(count.get("not yet", 0)) - int(count.get("", 0))
	check(said >= held * 0.5, "mostly there is a word: %d of %d, %s" % [said, held, str(count)])
	check(alone >= said * 0.6, "and mostly it alone is enough: %d of %d" % [alone, said])
	main.session.hold(false)


## One thing is tried in a picture, so that no picture waits for it; and the sign has it.
func test_the_sign_has_the_word() -> void:
	if not ResourceLoader.exists("res://src/game/aim_help.gd"):
		return
	await _game()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	main.coach.on = false
	await _f(20)
	var h: Hud = main.hud
	var before: int = h.why_not.asked
	var most := 0
	var seen := {}
	for k in 6:
		main.test_place(1.0 - [1.9, 1.2, 0.7, 0.4, 2.2, 1.0][k], 0.0, -6.0, [0.0, 35.0, -4.0, 10.0, 15.0, 50.0][k], [4.0, 2.0, 5.5, 1.6, 6.5, 3.0][k])
		for i in 60:
			await _f(1)
			most = maxi(most, h.why_not.asked - before)
			before = h.why_not.asked
			if h._piece("now").visible:
				seen[h._piece("now").key[2] if not h._piece("now").key[0] else "now"] = true
	info["words on the sign"] = seen.keys()
	check(seen.size() >= 2, "(there were some: %s)" % str(seen.keys()))
	check(most <= 1, "one question in a picture: %d" % most)


# ---- what the fifth fresh person found (Nov 29, m51; rounds/02/screens/person/person_5_report.txt) -----------

## It said "now", he pressed Space, and it said "closer": it stays as it was while he holds it for the jump it said, for as long as that takes and no longer.
func test_now_stays_while_he_crouches_for_it() -> void:
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, -12)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "It", 7)
	es.build()
	var sim := SkaterSim.new()
	sim.edges = es
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	sim.pos = Vector3(0.6, 0, -3)
	sim.vel = Vector3(0, 0, -5)
	sim.fwd = Vector3(0, 0, -1)
	var p := Prompts.new()
	var says := [true]
	p.ask = func() -> Dictionary: return {"poly": 0, "side": -1, "t": 0.3} if says[0] else {}
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.takes, "now")
	says[0] = false
	sim.loading = true
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.takes, "he crouches for it: still now (0.5 s)")
	for i in 40:
		p.tick(1.0 / 60.0, sim)
	check(not p.takes, "not for ever")
	sim.loading = false
	says[0] = true
	for i in 20:
		p.tick(1.0 / 60.0, sim)
	says[0] = false
	for i in 27:
		p.tick(1.0 / 60.0, sim)
	check(not p.takes, "who does not crouch is told the truth (0.45 s)")


## The lipslide's direction is for when he comes down (tests/now_try.gd --named: at the jump 0 of 41, 0.05 s after 24, 0.10 s 31, from 0.15 s on 38; a fifth fresh person pressed it at once ten times, and
## got it twice: with 0.20 and 0.27 s). The line and both pages say so.
func test_the_lipslide_comes_down() -> void:
	var Recipes: GDScript = load("res://src/ui/recipes.gd")
	var p: Array = Prompts.parts("lip", {"side": 1, "right": true, "faces": true})
	check(p == [{"edge": 1}, "Hold", ["pop", "+", "lock"], ", let go of", ["pop"], ", coming down", ["left"], "try: frontside lipslide"], "'%s'" % str(p))
	check(str(Recipes.get_script_constant_map()["EDGE"]).contains("Lipslide (coming down)"), "the page: %s" % str(Recipes.get_script_constant_map()["EDGE"]))
	check(str(Screens.TRICKS[0]).contains("Lipslide: coming down"), "the first page: %s" % str(Screens.TRICKS[0]))


## A 360 is a 360, wherever he jumped and whether or not he was wound up ("A 180. On flat ground it comes round" stood over "Backside 360 307").
func test_a_360_is_no_180() -> void:
	var c := Coach.new()
	var sim := SkaterSim.new()
	c.begin()
	for l: Array in Coach.LESSONS:
		if l[0] != "spin":
			c.known[l[0]] = true
	for i in 300:
		c.tick(1.0 / 60.0, sim)
	sim.state = SkaterSim.S.AIR
	sim.takeoff_kind = "pop"
	sim.takeoff_up = Vector3(0, 0.6, 0.8)
	sim.spin_wound = 0.0
	c.on_event({"e": "air", "kind": "pop"})
	for i in 10:
		c.tick(1.0 / 60.0, sim)
	c.on_event({"e": "land", "spin": 371.0, "kind": "pop", "quality": 2})
	check(c.known.has("spin") and c.answer == "", "done, and nothing was missing: '%s'" % c.answer)


## A wall is pointed to from the side it can be ridden on (he tried the near side of the Rack Wall, through which the arrow of its far side was seen).
func test_a_wall_from_its_side() -> void:
	var c := Coach.new()
	c.know_walls([{"kind": "wall", "name": "Rack Wall", "pos": [-23.7, 7.4, -40.0]}, {"kind": "wall", "name": "Sluice Gates", "pos": [55.5, 9.8, -53.0]}])
	var sim := SkaterSim.new()
	sim.pos = Vector3(-25.0, 5.0, -37.0)
	check(c.site("wall", sim) == null, "its near side: %s" % str(c.site("wall", sim)))
	# (nor from its far side, where 14 of 18 come and the arrow was seen through it from the near one)
	sim.pos = Vector3(-25.0, 5.0, -43.0)
	check(c.site("wall", sim) == null, "its far side: %s" % str(c.site("wall", sim)))
	sim.pos = Vector3(55.0, 5.0, -56.0)
	check(c.site("wall", sim) == null, "behind the gates: %s" % str(c.site("wall", sim)))
	sim.pos = Vector3(55.0, 5.0, -48.0)
	check(c.site("wall", sim) is Vector3, "the gates: %s" % str(c.site("wall", sim)))
	sim.pos = Vector3(55.0, 2.0, -48.0)
	check(c.site("wall", sim) == null, "from a floor below: none")


## Leaving a run does not keep it: the pause says so, where there is something to lose; in practice there is nothing.
func test_the_pause_says_what_is_lost() -> void:
	await _game()
	main.go("run")
	await _f(20)
	main.go("pause")
	check(main.screens.items.all(func(x): return String(x.get("note", "")) == ""), "nothing has been made yet: %s" % str(main.screens.items))
	main.go("run")
	await _f(20)
	main.session.score.total = 1200
	main.go("pause")
	for x: Dictionary in main.screens.items:
		check((String(x.get("note", "")) == "this run is not kept") == (x.id in ["restart", "title"]), "%s: '%s'" % [x.id, x.get("note", "")])
	main.go("practice")
	await _f(20)
	main.session.score.total = 1200
	main.go("pause")
	check(main.screens.items.all(func(x): return String(x.get("note", "")) == ""), "practice: %s" % str(main.screens.items))


## When he has made them all the line at the edge goes for good: that is said, once.
func test_the_end_of_the_grinds_is_said() -> void:
	await _game()
	main.settings.lessons = "On"
	main._apply_settings()
	main.scores.runs = 3
	main.go("run")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(20)
	var p: Variant = main.hud.prompts
	for t: String in ["5050", "nose", "50", "board", "tailslide", "noseslide", "smith", "crook"]:
		p.kept[t] = 1
	p.kept["n"] = 9
	await _f(10)
	# (a large word since round 4: the seventh fresh person had not seen it, and "thought those edges could not be ground")
	var said := func() -> bool: return ([main.hud.big] + main.hud._calls).any(func(n): return n.get("text", "") == "Every grind done" and n.sub == "nothing more is said at edges")
	check(not said.call(), "one is left")
	p.kept["lip"] = 1
	await _f(10)
	check(said.call(), "said: %s %s" % [str(main.hud.big), str(main.hud._calls)])
	main.hud.big = {}
	main.hud._calls.clear()
	await _f(60)
	check(not said.call() and main.scores.once.has("edges"), "once")


## Close to a goal the direction is none ("3 m to the right", "11 m behind you", "11 m ahead" within two seconds).
func test_close_by() -> void:
	await _game()
	main.go("practice")
	await _f(10)
	main.session.goals.list = [{"id": "g1", "zone": "", "text": "x", "need": {"k": "grind", "on": ["Bar"], "m": 2.0}}]
	var at: Vector3 = main._places_of("Bar")[0]
	main.session.sim.pos = at + Vector3(6, 0, 0)
	check(main._way_to("g1") == "close by", "'%s'" % main._way_to("g1"))
	main.session.sim.pos = at + Vector3(0, 0, 30)
	check(main._way_to("g1").contains("30 m"), "'%s'" % main._way_to("g1"))


# ---- what the sixth fresh person found (Nov 29, m56; rounds/02/screens/person/person_6_report.txt) ----------

const EDGE_A := {"id": "board", "parts": [{"edge": -1}, "Hold", ["pop", "+", "lock", "+", "left"], ", let go of", ["pop"], "try: boardslide"], "poly": 0, "hand": -1}
const EDGE_W := {"id": "nose", "parts": [{"edge": -1}, "Hold", ["pop", "+", "lock", "+", "fwd"], ", let go of", ["pop"], "try: nosegrind"], "poly": 0, "hand": -1}


func _sign() -> String:
	var k: Variant = main.hud._piece("now").key
	if not main.hud._piece("now").visible or not k is Array:
		return ""
	return "now" if k[0] else String(k[2])


## With W still down from pushing another grind comes than the one that is named (a boardslide becomes a noseslide: three times): where it would be now, and W is no part of it, the sign says to let go of it.
func test_let_go_of_w() -> void:
	await _game()
	main.go("run")
	main.coach.on = false
	var y := [1.0]
	main.session.ext = func(inp: SimInput, _dt: float) -> void:
		inp.clear()
		inp.y = y[0]
	await _f(30)
	main.hud.him_for_test = Rect2(900, 300, 120, 300)
	# (a reason is said when it has been so for 0.3 s: t124)
	main.test_prompt(EDGE_A, true)
	await _f(30)
	check(_sign() == "let go of W", "W down, and it is no part of it: '%s'" % _sign())
	y[0] = 0.0
	await _f(10)
	check(_sign() == "now", "let go of: '%s'" % _sign())
	y[0] = 1.0
	main.test_prompt(EDGE_W, true)
	await _f(10)
	check(_sign() == "now", "where it is part of it: '%s'" % _sign())
	main.test_prompt(EDGE_A, false)
	await _f(60)
	check(_sign() in ["closer", "too close", ""], "before that what is wrong first: '%s'" % _sign())
	# with a pad it is the stick
	main.test_prompt(EDGE_A, true)
	Controls.last_device_pad = true
	await _f(40)
	check(_sign() == "let go of the stick", "a pad: '%s'" % _sign())
	check(main.hud.now_rect().size.x >= Ink.width("let go of the stick", Hud.NOT_YET, Ink.cond) + 20.0, "it has room")
	Controls.last_device_pad = false
	main.hud.him_for_test = null


## Under the plan of goals and places there is room for two small lines: what it is and what to do.
func test_the_foot_of_the_plan() -> void:
	var M: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	var a := Atlas.new()
	a.setup(M, EdgeSet.new())
	Ink.load_fonts()
	var pg := PlacePage.new()
	pg.atlas = a
	var gs := Goals.new()
	gs.list = Goals.LIST
	pg.goals = gs
	pg.size = Vector2(1920, 1080)
	pg.inside = true
	pg.zone = 1
	pg.at = 0
	for g: Dictionary in Goals.LIST:
		pg.rows = [{"k": "goal", "text": g.text, "done": false, "ref": g.id}]
		var t := pg.said()
		var n := 0
		for k in [1, 2]:
			n += PlacePage.lines_of(t[k], 27, Ink.reg, pg.size.x - pg._plan_x() - PlacePage.M, 2).size()
		check(n <= 2, "%s: %d small lines: %s" % [g.id, n, str(t)])
		check(str(t).contains(How.of(g)), "%s: what to do is in it: %s" % [g.id, str(t)])
	pg.free()


## A name on the page of the tricks keeps off its keys.
func test_the_names_keep_off_their_keys() -> void:
	await _game()
	main.from = "title"
	main.screens.before_run = false
	main.screens.open("howto")
	main.screens.leaf = 1
	main.mode = "howto"
	await _f(20)
	var w := await _written()
	var nm: Array = w.filter(func(x): return String(x[0]).begins_with("Lipslide"))
	check(nm.size() == 1, "(it is there: %d)" % nm.size())
	if nm.size() == 1:
		var r: Rect2 = nm[0][1]
		for x: Array in w:
			if x != nm[0] and (x[1] as Rect2).position.x > r.position.x and absf((x[1] as Rect2).get_center().y - r.get_center().y) < 20.0:
				check((x[1] as Rect2).position.x - r.end.x >= 18.0, "'%s' is %.0f px from '%s'" % [x[0], (x[1] as Rect2).position.x - r.end.x, nm[0][0]])


## The line on an edge is there with its words, and not without them.
func test_no_line_without_its_words() -> void:
	await _game()
	main.go("run")
	main.coach.on = false
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(20)
	var h: Hud = main.hud
	h.him_for_test = Rect2(900, 300, 120, 200)
	main.test_place(0.4, 0.0, -6.0, 0.0, 2.0)
	await _f(20)
	main.test_prompt(EDGE_A, true)
	h.prompts.edge = {"poly": 0, "s": 3.0, "dir": 1, "at": Vector3(1, 0.42, -11)}
	h.prompts.edge_a = 1.0
	await _f(15)
	check(h._piece("prompt").modulate.a > 0.9, "(the words are there: %.2f)" % h._piece("prompt").modulate.a)
	var line: float = h._edge_there
	check(line > 0.9, "and so is the line: %.2f" % line)
	# no room for the words
	h.him_for_test = Rect2(20, 500, h.size.x - 40.0, h.size.y - 520.0)
	for i in 40:
		h.prompts.edge_a = 1.0
		await _f(1)
	check(h._piece("prompt").modulate.a < 0.1, "(no room: %.2f)" % h._piece("prompt").modulate.a)
	check(h._edge_there < 0.1, "then no line: %.2f" % h._edge_there)
	h.him_for_test = null
