extends TestCase
## Somebody who opens the game knows within a minute what there is to aim for: a goal done is said and kept, what is open stands on the
## pause and on the result, a district names itself and one thing to do there, and the plan knows where he is. Written before it.

var main: Node
var drive: Node


func finish() -> void:
	Controls.last_device_pad = false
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


func _tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await _f(hold)
	drive.send_key(k, false)
	await _f(3)


func _grind(g: int) -> void:
	var sc: LineScore = main.session.score
	sc.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": main.session.sim.pos, "t": 0.0})
	sc.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": g})


func _line(gs: Array) -> void:
	for g: int in gs:
		_grind(g)
	main.session._tell()
	await _f(2)
	main.session.score.bank()
	main.session._tell()
	await _f(3)


## (What is won is one large word beside him since round 4, and how many there are stands on the title and in the pause: t124.)
func _won(text: String, sub: String) -> bool:
	return ([main.hud.big] + main.hud._calls).any(func(c): return c.get("text", "") == text and c.get("sub", "") == sub)


func _hush() -> void:
	main.hud.clear_notices()
	main.hud.big = {}
	main.hud._calls.clear()


func test_done_is_said_and_kept() -> void:
	await _game()
	main.go("run")
	await _f(10)
	var saves: int = main.saves
	await _line([1, 2, 3, 4, 5])
	check(main.scores.goals.has("places_5"), "five obstacles: kept: %s" % str(main.scores.goals))
	check(main.saves > saves, "saved")
	check(_won("Goal done", "A line of five obstacles"), "said: %s %s" % [str(main.hud.big), str(main.hud._calls)])
	# once
	_hush()
	await _line([1, 2, 3, 4, 5])
	check(not _won("Goal done", "A line of five obstacles"), "once")
	# and it is there in the next game
	main.go("title")
	check(str(main.screens.items).contains("1 of"), "on the title: %s" % str(main.screens.items))


func test_the_pause_says_what_there_is() -> void:
	await _game()
	main.go("run")
	await _f(10)
	await _line([1, 2, 3, 4, 5])
	main.go("pause")
	var a: Dictionary = main.screens.about
	var all: Array = a.goals + a.more
	check(all.size() >= 3, "things to do: %s" % str(a))
	check(all.any(func(g): return g.text == "A line of five obstacles" and g.done), "what has just been done, ticked: %s" % str(all))
	check(all.any(func(g): return not g.done), "and what is open")
	check(String(a.count).contains("1 of"), "how many there are: '%s'" % a.count)


func test_the_result_says_what_was_done() -> void:
	await _game()
	main.go("run")
	await _f(10)
	await _line([1, 2, 3, 4, 5])
	main.test_clock(0.2)
	for i in 600:
		if main.mode == "result":
			break
		await tree.process_frame
	var r: Dictionary = main.screens.result
	check(r.goals.size() >= 2 and r.goals[0].done and r.goals[0].text == "A line of five obstacles", "first what was done: %s" % str(r.goals))
	check(r.goals.slice(1).any(func(g): return not g.done), "then what comes next")
	check(int(r.goals_got) == 1 and int(r.goals_total) >= 8, "%d of %d" % [r.goals_got, r.goals_total])


## A flip from an obstacle over whatever lies beside it.
func _over(from: int) -> void:
	var sc: LineScore = main.session.score
	var p: Vector3 = main.session.sim.pos
	sc.on_event({"e": "air", "t": 0.0, "pos": p, "kind": "pop", "vert": false, "group": from})
	sc.on_event({"e": "catch", "t": 0.4, "pos": p, "id": "kickflip", "n": 1, "clean": true, "to_land": 0.1})
	sc.on_event({"e": "land", "t": 0.6, "pos": p, "quality": 2, "spin": 0.0, "air": 0.6, "height": 0.4, "dist": 3.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.6, "group": 0})
	main.session._tell()
	await _f(3)


func _slip() -> void:
	main.session.score.on_event({"e": "bail", "t": 1.0, "pos": main.session.sim.pos, "why": "Slipped"})
	main.session._tell()


## A gap jumped in a line that is lost has not been found yet: it is new once more, until its line is banked.
## Four goals in one run are four on its page: the eighth fresh person did four and saw two.
func test_the_result_says_all_that_was_done() -> void:
	await _game()
	var ids: Array = main.session.goals.LIST.slice(0, 4).map(func(g): return g.id if g is Dictionary else g[0])
	main.session.goals.fresh = ids
	var a: Array = main._aims(3, "")
	check(a.filter(func(g): return g.done).size() == 4, "all four: %s" % str(a.map(func(g): return [g.id, g.done])))


func test_a_gap_is_found_with_its_line() -> void:
	await _game()
	main.go("run")
	await _f(10)
	var sc: LineScore = main.session.score
	sc.gaps = [{"name": "The Drop", "from_group": 46, "to_box": [[-900, -90, -900], [900, 90, 900]], "pts": 150}]
	var news := func() -> int: return int(_won("New gap", "The Drop"))
	await _over(46)
	check(news.call() == 1, "the first time it is new: %s" % str(main.hud.notices))
	_slip()
	main._note_found()
	check(not main.scores.gaps.has("The Drop"), "the line is lost, and it is ticked off: %s" % str(main.scores.gaps))
	_hush()
	await _over(46)
	check(news.call() == 1, "new once more: %s" % str(main.hud._calls))
	_hush()
	await _over(46)
	check(news.call() == 0, "but once in a line: %s" % str(main.hud.notices))
	sc.bank()
	main.session._tell()
	main._note_found()
	check(main.scores.gaps.has("The Drop"), "banked, and not ticked off: %s" % str(main.scores.gaps))
	_hush()
	await _over(46)
	check(news.call() == 0, "it has been found: %s" % str(main.hud._calls))
	_slip()
	main._finish_run()
	check(main.screens.result.new_gaps == ["The Drop"], "on the result page: %s" % str(main.screens.result.new_gaps))
	# one of a lost line is not
	main.go("run")
	await _f(10)
	sc = main.session.score
	sc.gaps = [{"name": "The Other Drop", "from_group": 47, "to_box": [[-900, -90, -900], [900, 90, 900]], "pts": 150}]
	await _over(47)
	check(sc.gaps_landed == ["The Other Drop"], "jumped: %s" % str(sc.gaps_landed))
	_slip()
	main._finish_run()
	check(main.screens.result.new_gaps == [] and not main.scores.gaps.has("The Other Drop"), "jumped, and lost: %s" % str(main.screens.result.new_gaps))


## One that was found before this run is not new in it.
func test_a_gap_that_was_known() -> void:
	await _game()
	main.scores.gaps["The Drop"] = true
	main.go("run")
	await _f(10)
	var sc: LineScore = main.session.score
	sc.gaps = [{"name": "The Drop", "from_group": 46, "to_box": [[-900, -90, -900], [900, 90, 900]], "pts": 150}]
	await _over(46)
	check(not _won("New gap", "The Drop"), "it is not called new: %s" % str(main.hud._calls))
	sc.bank()
	main.session._tell()
	main._finish_run()
	check(main.screens.result.new_gaps == [], "nor on the result page")
	main.scores.gaps.erase("The Drop")


## Cleared is cleared: what the last run found does not come back by itself, and in the middle of a run what is found again is new.
func test_what_is_cleared_stays_cleared() -> void:
	await _game()
	var drop := {"name": "The Drop", "from_group": 46, "to_box": [[-900, -90, -900], [900, 90, 900]], "pts": 150}
	main.go("run")
	await _f(10)
	main.session.score.gaps = [drop]
	await _over(46)
	main.session.score.bank()
	main.session._tell()
	main._finish_run()
	check(main.scores.gaps.has("The Drop") and int(main.scores.best) > 0, "a run with something in it: %s" % str(main.scores))
	main.go("title")
	main._open_settings("title")
	main._settings_key("clear")
	main._settings_key("clear")
	var none := func() -> bool: return int(main.scores.best) == 0 and main.scores.gaps.is_empty() and main.scores.spots.is_empty() and main.scores.zones.is_empty()
	check(none.call(), "cleared: %s" % str(main.scores))
	main._back()
	main._open_place("title")
	main._back()
	main.go("run")
	await _f(10)
	check(none.call(), "and it stays so when the next run begins: %s" % str(main.scores))
	# in the middle of a run
	main.session.score.gaps = [drop]
	main.scores.gaps["The Drop"] = true
	main.scores.best = 5000
	main.go("run")
	await _f(10)
	main.session.score.gaps = [drop]
	await _over(46)
	main.session.score.bank()
	main.session._tell()
	await _f(4)
	main.go("pause")
	main._open_settings("pause")
	main._settings_key("clear")
	main._settings_key("clear")
	main._back()
	check(none.call(), "in the middle of one too, and opening the pause again brings nothing back: %s" % str(main.scores))
	check(main.hud.best == 0, "no best is shown any more: %d" % main.hud.best)
	main._resume()
	_hush()
	await _over(46)
	check(_won("New gap", "The Drop"), "found once more, it is new: %s" % str(main.hud._calls))
	main.session.score.bank()
	main.session._tell()
	main._finish_run()
	check(main.screens.result.new_gaps == ["The Drop"] and main.scores.gaps.has("The Drop"), "on the result page too: %s" % str(main.screens.result.new_gaps))
	for k: String in ["gaps", "spots", "zones"]:
		(main.scores[k] as Dictionary).clear()


## In the real place: its districts, and where he is in them.
func test_in_the_place_itself() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	check(d is Dictionary, "the level")
	await _game()
	# the lot with the level's names over it: he stands wherever the level says
	var s: Session = main.session
	s.atlas.setup(d, EdgeSet.new())
	s.goals.setup(s.score, s.atlas)
	s.goals.got = main.scores.goals
	# (in the first run of all its name and no more, since the third fresh person of Nov 29: t121)
	main.scores.runs = 1
	main.go("run")
	main.coach.on = false        # (it waits while somebody reads a lesson: t76)
	var z: Dictionary = s.atlas.zone("basin")
	var mid: Vector2 = (z.min as Vector2).lerp(z.max, 0.5)
	var said := false
	for i in 240:
		s.sim.pos = Vector3(mid.x, 0.0, mid.y)
		await tree.process_frame
		if main.hud.notices.any(func(n): return n.text == "Forebay Basin"):
			said = true
			break
	check(said, "the district names itself: %s" % str(main.hud.notices))
	var n: Dictionary = {}
	for q: Dictionary in main.hud.notices:
		if q.text == "Forebay Basin":
			n = q
	# (its name and no more: until round 4 with one thing to do in it, how far and which way. What there is to do is in the pause)
	check(n.get("sub", "") == "", "and no more: %s" % str(n))
	main.hud.clear_notices()
	for i in 120:
		s.sim.pos = Vector3(mid.x, 0.0, mid.y)
		await tree.process_frame
	check(not main.hud.notices.any(func(q): return q.text == "Forebay Basin"), "once in a run")
	main.go("pause")
	check(main.screens.about.name == "Forebay Basin" and main.screens.about.goals.size() == s.goals.of_zone("basin").size(), "the pause knows where he is: %s" % str(main.screens.about.name))
	await _f(12)
	main._open_place("pause")
	var p: PlacePage = main.screens.place
	check(p.zone > 0 and p.atlas.zones[p.zone - 1].id == "basin", "the plan opens there: %d" % p.zone)
	check(not p.him.is_empty() and (p.him.at as Vector2).distance_to(Vector2(s.sim.pos.x, s.sim.pos.z)) < 0.1, "with him on it")
	main.go("title")
	await _f(12)
	main._open_place("title")
	check(p.zone == 0 and p.him.is_empty(), "from the title it is all of it")


## The arrow of the first grind is for whoever has never ground, in any run and for half a minute: it keeps no district's name back (m49's staging: whoever has
## never ground never saw one). A lesson of the first run does, as ever. With lessons off there is no arrow.
func test_the_arrow_of_the_grind_keeps_no_district_back() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	await _game()
	var s: Session = main.session
	s.atlas.setup(d, EdgeSet.new())
	s.goals.setup(s.score, s.atlas)
	s.goals.got = main.scores.goals
	var z: Dictionary = s.atlas.zone("basin")
	var mid: Vector2 = (z.min as Vector2).lerp(z.max, 0.5)
	for how: String in ["arrow", "lesson", "off"]:
		main.settings.lessons = "On" if how != "off" else "Off"
		main._apply_settings()
		main.go("run")
		main.coach.on = how == "lesson"
		var c: Coach = main.coach
		var said := -1.0
		var stood := false
		for i in 60 * 8:
			s.sim.pos = Vector3(mid.x, 0.0, mid.y)
			# (it stands there all the time)
			if how != "off" or c.a > 0.2:
				c.asking = "lock"
				c._on = true
				c.a = 1.0
				c._t = 0.0
			await tree.process_frame
			stood = stood or c.stands()
			if said < 0.0 and main.hud.notices.any(func(n): return n.text == "Forebay Basin"):
				said = s.sim.time
		check(stood == (how != "off"), "%s: an arrow stood there: %s" % [how, str(stood)])
		match how:
			"arrow":
				check(said >= 0.0 and said < 2.0, "the name comes all the same: %.1f s" % said)
			"lesson":
				check(said < 0.0, "a lesson of the first run is read first: %.1f s" % said)
			"off":
				check(said >= 0.0 and said < 2.0, "no lessons, no arrow: at once, %.1f s" % said)
	main.settings.lessons = "On"
	main._apply_settings()


func test_best_lines_by_district() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	await _game()
	var s: Session = main.session
	s.atlas.setup(d, EdgeSet.new())
	s.goals.setup(s.score, s.atlas)
	s.goals.got = main.scores.goals
	main.go("run")
	await _f(5)
	var gs: Array = s.atlas.zone("plaza").groups.slice(0, 3)
	await _line(gs)
	var v := int(s.score.lines[-1].value)
	main.go("pause")
	check(int(main.scores.zones.get("plaza", 0)) == v, "the best line of the plaza: %s, %d" % [str(main.scores.zones), v])
	main._resume()
	await _f(5)
	await _line([gs[0]])
	main.go("pause")
	check(int(main.scores.zones.get("plaza", 0)) == v, "a worse one is not")
