extends TestCase
## What a newcomer meets first: a card with what he needs for ten seconds and no more (the rest behind one key), lessons about the lip, the rim
## and the wall when he is there, words that say what to do about a miss, a touch that costs a little told as a little; and the best line of
## a run can be kept with one key where the run ends. Written before it.

const Plain := preload("res://src/ui/plain.gd")
const Keepsakes := preload("res://src/game/keepsakes.gd")
const DIR := "user://kept_test76"

var n := 0
var main: Node
var drive: Node


func finish() -> void:
	var d := DirAccess.open(DIR)
	if d != null:
		for f in d.get_files():
			d.remove(f)
	Controls.last_device_pad = false
	Bindings.reset()
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await _f(hold)
	drive.send_key(k, false)
	await _f(6)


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
	main.keepsakes.dir = DIR
	await _f(10)


func _written() -> Array:
	Ink.spy = []
	main.screens.redraw_all()
	main.watch.redraw_all()
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.3)
	Ink.spy = null
	return w


func _words(w: Array) -> Array:
	return w.map(func(x): return String(x[0]))


func _bot(inp: SimInput, _dt: float) -> void:
	n += 1
	var k := fmod(n / 120.0, 3.1)
	inp.clear()
	inp.pop = k > 0.4 and k < 0.8
	inp.flip = k > 0.86 and k < 1.0
	inp.lock = k > 1.0 and k < 1.9


# ---- the card before the first run -------------------------------------------------------------------

## A few large words, with the keys and the buttons of everything he does; whole behind one key, and back; Enter starts from both.
func test_the_card_is_short() -> void:
	await _game()
	await _tap("enter")
	await _f(20)
	check(main.mode == "howto" and main.screens.before_run, "the card: %s" % main.mode)
	var w := await _written()
	var words := 0
	for x: Array in w:
		words += String(x[0]).split(" ", false).size()
		check(int(x[3]) >= (24 if x[5] is Color and x[5] == Ink.PLATE else 30), "'%s' is %d high" % [x[0], x[3]])
	info["words"] = words
	# (a third fresh person found by guessing, after fifty seconds, that he can be made to push: it is the first row)
	var tops: Array = w.filter(func(x): return String(x[0]) in ["Push", "Steer"]).map(func(x): return [(x[1] as Rect2).position.y, x[0]])
	tops.sort()
	check(tops.size() == 2 and tops[0][1] == "Push", "to push is the first row: %s" % str(tops))
	check(words <= 75, "%d words on it" % words)
	check(main.screens.clear and not main.screens.frost.visible, "it stands on the picture of the title, which goes on")
	for x: Array in w:
		check((x[1] as Rect2).end.x < main.screens.size.x * 0.53 or (x[1] as Rect2).position.y > main.screens.size.y - 130.0, "'%s' is left of him who skates: %s" % [x[0], x[1]])
	var t := _words(w)
	for k: String in ["Push", "W", "Shift", "Steer", "Pop", "Flip", "Grab", "Lock", "Turn", "Space", "J", "K", "L", "Q", "E", "A", "D", "B", "X", "Y", "LB", "RB"]:
		check(t.has(k), "'%s' is on it: %s" % [k, str(t)])
	check(" ".join(t).contains("all the controls") and t.has("Tab"), "which key shows the rest (H was the title's key for it, the lessons' and the list's; Tab shows the controls everywhere since Nov 29): %s" % str(t))
	check(" ".join(t).contains("to skate"), "and which begins")
	for other: String in ["How to do it", "Kickflip", "Manual", "Wallride", "Which flip"]:
		check(not t.has(other), "'%s' is not" % other)
	await _tap("h")
	t = _words(await _written())
	# (the page of Nov 28, with the pictures for an edge on either side; of Nov 29 the second leaf, where the tricks are: H goes round)
	check(main.mode == "howto" and t.has("How to do it") and t.has("Grind") and t.has("Manual") and t.has("Wallride") and t.any(func(x): return x.begins_with("Edge on your LEFT")), "H: all of it: %s" % str(t))
	check(not main.screens.clear and main.screens.frost.visible, "on a page of its own")
	await _tap("h")
	t = _words(await _written())
	check(main.mode == "howto" and t.has("Tricks you can do now") and t.has("Kickflip"), "H: the tricks: %s" % str(t.slice(0, 12)))
	await _tap("h")
	t = _words(await _written())
	check(not t.has("Kickflip") and not t.has("How to do it") and t.has("Pop"), "H: the short one: %s" % str(t))
	# (the line in the corner says Tab from then on: it is the same page here)
	await _tap("tab")
	t = _words(await _written())
	check(main.mode == "howto" and main.screens.before_run and t.has("How to do it"), "Tab: all of it: %s" % str(t.slice(0, 6)))
	await _tap("tab")
	t = _words(await _written())
	check(main.mode == "howto" and main.screens.before_run and t.has("Tricks you can do now") and not t.has("How to do it"), "Tab: the tricks: %s" % str(t.slice(0, 6)))
	await _tap("tab")
	t = _words(await _written())
	check(main.mode == "howto" and not t.has("How to do it") and not t.has("Tricks you can do now") and t.has("Pop"), "Tab: the short one: %s" % str(t.slice(0, 6)))
	await _tap("h")
	await _f(20)
	await _tap("enter")
	check(main.mode == "run", "Enter begins from there too: %s" % main.mode)
	# from the title it is looked for: all of it at once
	main.go("title")
	await _f(20)
	await _tap("h")
	await _f(20)
	t = _words(await _written())
	check(main.mode == "howto" and t.has("How to do it") and not main.screens.before_run, "from the title: all of it")
	await _tap("esc")
	await _f(10)
	# with a gamepad the button of it is the one of the title
	main.scores.card = 0
	main.from = "run"
	main.go("howto")
	await _f(20)
	Controls.last_device_pad = true
	await _f(4)
	t = _words(await _written())
	check(t.has("Y") and " ".join(t).contains("all the controls"), "gamepad: %s" % str(t))


# ---- lessons that wait for their place ---------------------------------------------------------------

func _lesson(id: String) -> String:
	for l: Array in Coach.LESSONS:
		if l[0] == id:
			return Coach.words(l[2], false)
	return ""


func test_lessons_of_the_lip_and_the_wall() -> void:
	var ids: Array = Coach.LESSONS.map(func(l): return l[0])
	check(ids.find("stall") == ids.find("pump") + 1, "the lip comes after the air: %s" % str(ids))
	check(ids.find("wall") > ids.find("turn"), "the wall is the last: %s" % str(ids))
	check(_lesson("stall").contains("L") and _lesson("stall").contains("lip"), "'%s'" % _lesson("stall"))
	check(_lesson("wall").contains("L") and _lesson("wall").contains("wall"), "'%s'" % _lesson("wall"))
	var c := Coach.new()
	c.begin()
	c.on_event({"e": "lock", "kind": "coping"})
	check(not c.known.has("stall"), "a grind is no stall")
	c.on_event({"e": "grind_end", "why": "pop", "stall": true, "kind": "coping", "group": 4})
	check(c.known.has("stall"), "who has stood on it knows it")
	c.on_event({"e": "wall", "group": 2})
	check(c.known.has("wall"), "who has ridden a wall knows that")


## Who rides up walls and knows about the air is told about the lip there and then.
func test_the_lip_is_told_of_at_a_wall() -> void:
	var c := Coach.new()
	c.begin()
	for k: String in ["push", "pop", "flip", "pump"]:
		c.known[k] = true
	c._walls = Coach.WALLS
	check(c._pick() == "stall", "at a wall: '%s'" % c._pick())
	c._walls = 0
	check(c._pick() == "lock", "elsewhere what comes next: '%s'" % c._pick())


## The first edge of all is at one side of him: the key that leans to it is named.
func test_the_guide_wall_names_the_key() -> void:
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.3, 0), Vector3(0, 0.3, -12)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "", 7)
	es.build()
	var c := Coach.new()
	c.begin()
	c.know({7: "Guide Wall"}, es)
	c.known["pop"] = true
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.up = Vector3.UP
	sim.vel = Vector3(0, 0, -5.0)
	# (until Nov 29 it said which key leans to it; since then the game comes onto the edge for who holds LOCK, and the keys of it are drawn at it: prompts.gd, t120)
	for k: Array in [[1.1], [-1.1]]:
		sim.pos = Vector3(k[0], 0, 8.0)
		c.a = 0.0
		c.asking = ""
		c._on = false
		c._told = {}
		for pad: bool in [false, true]:
			Controls.last_device_pad = pad
			for i in 30:
				c.tick(1.0 / 60.0, sim)
			check(c.asking == "Guide Wall" and c.text == "Beside the Guide Wall: %s" % ("A, hold Y" if pad else "Space, hold L"), "%.1f m beside it, pad %s: '%s' '%s'" % [k[0], pad, c.asking, c.text])
	Controls.last_device_pad = false


func _rim() -> EdgeSet:
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(-6, 3.0, 0), Vector3(6, 3.0, 0)]), "coping", "steel", Vector3(0, 0, 1), Vector3.UP, 0.0, false, "", 4)
	es.build()
	return es


## Who rolls at the edge of a bowl from its deck is told how to go in, in time to read it; not from inside it, not away from it, not twice known.
func test_the_drop_in_is_told_of_at_the_rim() -> void:
	var c := Coach.new()
	c.begin()
	c.know({4: "Basin North Wall"}, _rim())
	for k: String in ["pop", "flip"]:
		c.known[k] = true
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.up = Vector3.UP
	var cases := [["towards it, from its deck", Vector3(0, 3.0, -6.0), Vector3(0, 0, 4.0), true], ["away from it", Vector3(0, 3.0, -6.0), Vector3(0, 0, -4.0), false],
		["along it", Vector3(0, 3.0, -2.0), Vector3(4.0, 0, 0.3), false], ["from inside", Vector3(0, 0.4, 5.0), Vector3(0, 0, -5.0), false],
		["beside its end", Vector3(9, 3.0, -4.0), Vector3(0, 0, 4.0), false], ["far away", Vector3(0, 3.0, -20.0), Vector3(0, 0, 4.0), false]]
	for k: Array in cases:
		sim.pos = k[1]
		sim.vel = k[2]
		check(c.at_rim(sim) == k[3], "%s: %s" % [k[0], c.at_rim(sim)])
	# it stands there
	sim.pos = Vector3(0, 3.0, -6.0)
	sim.vel = Vector3(0, 0, 4.0)
	c.on = true
	for i in 30:
		c.tick(1.0 / 60.0, sim)
	check(c.asking == "drop" and c.a > 0.9 and c.text.contains("drop in") and c.text.contains("S"), "'%s': '%s'" % [c.asking, c.text])
	check(not c.listed(), "it is none of the list")
	c.on_event({"e": "drop_in", "poly": 0, "group": 4, "speed": 2.0})
	check(c.known.has("drop"), "who has dropped in knows it")
	for i in 60:
		c.tick(1.0 / 60.0, sim)
	check(c.asking != "drop" or c.a < 0.05, "and it goes")
	Ink.load_fonts()
	for line: String in Coach.words(Coach.DROP, false).split("\n"):
		check(Ink.width(line, Hud.LESSON, Ink.cond) <= 1920.0 * 0.385, "'%s' has room beside him: %.0f" % [line, Ink.width(line, Hud.LESSON, Ink.cond)])


# ---- what missed, and what to do about it ------------------------------------------------------------

func test_a_miss_says_what_to_do() -> void:
	Ink.load_fonts()
	for kind: String in ["ledge", "rail", "coping", "hubba", "kerb", "pipe", "other"]:
		for why: String in ["low", "wide", "angle", "late", "early", "fast", "slow", "unlocked", "?"]:
			for pad: bool in [false, true]:
				var t: String = Plain.tell(LineScore.missed_words(why, kind), pad)
				check(not t.contains("coping") and not t.contains("hubba") and not t.contains("square") and not t.contains("Lock"), "in plain words: '%s'" % t)
				check(Ink.width(t, Hud.SAID, Ink.cond) <= 1920.0 * 0.40, "'%s' is short: %.0f" % [t, Ink.width(t, Hud.SAID, Ink.cond)])
	for k: Array in [["low", "rail", "hold longer"], ["angle", "ledge", "along it"], ["late", "rail", "L sooner"], ["early", "rail", "jump later"],
			["fast", "coping", "push less"], ["slow", "coping", "push more"], ["unlocked", "rail", "Hold L to grind the rail"]]:
		var t: String = Plain.tell(LineScore.missed_words(k[0], k[1]), false)
		check(t.contains(k[2]), "%s %s: '%s'" % [k[0], k[1], t])
	# (one word for it, however far beside it: round 7, "a dozen names for no": t124 test_one_vocabulary_for_no. Until then who was near was told to steer to it)
	for k: Array in [[0.5, false, "Too far"], [0.5, true, "Too far"], [1.1, false, "Too far"], [-1.0, false, "Too far"]]:
		check(Plain.tell("Too far from the ledge", false, k[0], k[1]) == k[2], "%s: '%s'" % [str(k), Plain.tell("Too far from the ledge", false, k[0], k[1])])
		check(Ink.width(k[2], Hud.SAID, Ink.cond) <= 1920.0 * 0.40, "'%s' is short" % k[2])
	check(Plain.tell(LineScore.missed_words("late", "rail"), true).contains("Y sooner"), "with a gamepad: '%s'" % Plain.tell(LineScore.missed_words("late", "rail"), true))
	# (who has held LOCK since the ground is not told to hold it sooner: the simulation says late of whoever comes within a quarter of a metre and is not on it. A fresh person, Nov 29, was told so twice)
	check(Plain.tell("Too late for the ledge", false, -1.0, false, true) == "Too late: jump sooner", "held all the time: '%s'" % Plain.tell("Too late for the ledge", false, -1.0, false, true))
	check(Plain.tell("Too late for the ledge", false, -1.0, false, false).contains("L sooner"), "pressed late: '%s'" % Plain.tell("Too late for the ledge", false, -1.0, false, false))
	for k: Array in [["Off balance: no pop", "Off balance: no jump"], ["Past the edge: no pop", "Too late to jump"], ["Something else", "Something else"]]:
		check(Plain.tell(k[0], false) == k[1], "'%s'" % Plain.tell(k[0], false))


# ---- a touch -----------------------------------------------------------------------------------------

func _trick(sc: LineScore, t: float, x: float, id: String) -> void:
	sc.on_event({"e": "air", "t": t, "pos": Vector3(x, 0, 0), "kind": "pop", "vert": false, "group": 0, "late": false})
	sc.on_event({"e": "catch", "t": t + 0.3, "pos": Vector3(x, 0, 0), "id": id, "n": 1, "clean": false, "to_land": 0.1})
	sc.on_event({"e": "land", "t": t + 0.6, "pos": Vector3(x + 3, 0, 0), "quality": 2, "spin": 0.0, "air": 0.6, "height": 0.4, "dist": 3.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0, "group": 0,
		"up": Vector3.UP, "over": []})


## A brush (a hand to the wall) costs nothing since round 4, and nothing is said of it, with a line open or without. (Until then it was told at once, and what it took off the next trick beside that.)
func test_a_brush_says_nothing() -> void:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	s.listening = false
	var box := Control.new()
	holder.add_child(box)
	var hud := Hud.new()
	hud.session = s
	box.add_child(hud)
	hud.size = Vector2(1920, 1080)
	hud.clear()
	hud.him_for_test = Rect2(820, 360, 280, 520)
	var sc := s.score
	var go := func(k: int) -> void:
		for i in k:
			await tree.process_frame
			hud.feed(sc, s.stage)
			hud.tick(1.0 / 60.0)
	for k in 2:
		if k == 1:
			_trick(sc, 0.0, 0.0, "kickflip")
			await go.call(2)
		sc.on_event({"e": "brush", "t": 0.9 * k, "pos": Vector3.ZERO, "dv": 1.2, "what": "the ledge", "right": true, "low": true})
		await go.call(6)
		check(hud.tell.is_empty(), "a line open %s: %s" % [k == 1, str(hud.tell)])
	var full := LineScore.new()
	full.start(60.0)
	_trick(full, 0.0, 0.0, "kickflip")
	_trick(full, 2.0, 6.0, "heelflip")
	_trick(sc, 2.0, 6.0, "heelflip")
	await go.call(2)
	check(int(full.items[1].pts) == int(sc.items[1].pts) and not String(hud.rows[-1].why).contains("brushed"), "%d of %d, '%s'" % [sc.items[1].pts, full.items[1].pts, hud.rows[-1].why])


# ---- the best line of a run --------------------------------------------------------------------------

## Where the run ends the line that goes round behind it is kept with one key; it says so; once; and not where there is none, or no room.
func test_the_best_line_is_kept_with_one_key() -> void:
	await _game()
	main.go("run")
	main.session.ext = _bot
	await _f(60 * 8)
	main.test_bank()
	main.test_clock(0.2)
	for i in 900:
		await tree.process_frame
		if main.mode == "result":
			break
	await _f(60)
	check(main.mode == "result" and main.session.replay.on, "the run is over and its line goes round: %s" % main.mode)
	var t := _words(await _written())
	check(t.has("F") and t.has("keep it"), "F keeps it: %s" % str(t))
	Controls.last_device_pad = true
	await _f(4)
	t = _words(await _written())
	check(t.has("X") and t.has("keep it"), "X on a gamepad: %s" % str(t))
	Controls.last_device_pad = false
	await _f(4)
	await _tap("f")
	check(main.keepsakes.list().size() == 1, "kept: %s" % str(main.keepsakes.list()))
	t = _words(await _written())
	check(t.has("kept") and not t.has("keep it"), "it says so: %s" % str(t))
	await _tap("f")
	check(main.keepsakes.list().size() == 1, "once")
	var e: Dictionary = main.keepsakes.list()[0]
	check(int(e.value) == int(main.session.score.best.value), "it is the best of the run: %s, %s" % [str(e), str(main.session.score.best.value)])
	# watched and come back: still kept
	for k in main.screens.items.size():
		if main.screens.items[main.screens.sel].id == "watch":
			break
		await _tap("s")
	await _tap("enter")
	await _f(20)
	check(main.mode == "watch" and main.watch.kept, "watched, it is known to be kept: %s" % main.mode)
	await _tap("f")
	check(main.keepsakes.list().size() == 1, "and is not kept twice")
	await _tap("esc")
	await _f(20)
	t = _words(await _written())
	check(main.mode == "result" and t.has("kept"), "back: %s" % str(t))
	# the next run begins with nothing kept of it
	main.go("run")
	main.session.ext = _bot
	await _f(60 * 6)
	main.test_bank()
	main.keepsakes.most = 1
	main.keepsakes.rolls = false
	main.test_clock(0.2)
	for i in 900:
		await tree.process_frame
		if main.mode == "result":
			break
	await _f(60)
	t = _words(await _written())
	check(not t.has("keep it") and not t.has("kept"), "there is no room: nothing is offered: %s" % str(t))


## The first edge of the first start is within a lean for who has never ground one, and only for him.
func test_the_first_start_is_nearer_the_first_edge() -> void:
	await _game()
	# (as the place itself says it: the start of the level, by its name)
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level/meta.json"))
	var own: Dictionary = (m.spawns as Array).filter(func(x): return x.id == "start")[0]
	check(own.name == "Headworks" and Vector3(own.pos[0], own.pos[1], own.pos[2]).distance_to(Vector3(-33.9863, 5.0, -36.9593)) < 0.01, "(the level's first start is where it was: if it has moved, NEARER has to go or to be measured anew: %s)" % str(own))
	for id: String in ["Headworks", "start"]:
		var same := {"id": id, "name": "Headworks", "pos": own.pos, "dir": own.dir, "speed": 4.6}
		if id == "Headworks":
			same.erase("name")
		main.coach.on = true
		check(absf(float(main._for_newcomer(same).pos[2]) + 37.5393) < 0.001, "by either name: %s" % str(same))
	var at := {"id": "start", "name": "Headworks", "pos": [-33.9863, 5.0, -36.9593], "dir": [1.0, 0.0, 0.0], "speed": 4.6}
	main.coach.on = true
	var o: Dictionary = main._for_newcomer(at)
	check(absf(float(o.pos[2]) + 37.5393) < 0.001 and float(o.pos[0]) == float(at.pos[0]) and o.id == "start" and float(at.pos[2]) == -36.9593, "nearer, and the start itself is as it was: %s %s" % [str(o), str(at)])
	var beside := absf(float(o.pos[2]) + 38.1)
	# (what he comes by from there: t56)
	check(beside < 0.60 and float(o.pos[2]) + 0.14 < -37.4, "within a lean of the wall (%.2f m) and with the whole board beside the weighbridge" % beside)
	for k: String in ["Guide Wall", "lock"]:
		main.scores.known[k] = true
		check(main._for_newcomer(at).pos == at.pos, "not for who knows it: %s" % k)
		main.scores.known.erase(k)
	main.coach.on = false
	check(main._for_newcomer(at).pos == at.pos, "nor without lessons")
	main.coach.on = true
	check(main._for_newcomer({"id": "the_wave", "name": "The Wave", "pos": [0, 0, 0]}).pos == [0, 0, 0], "nor from elsewhere")


## One thing at a time: where he is and what there is to do there waits until the lesson has gone.
func test_a_district_waits_for_the_lesson() -> void:
	await _game()
	var a: Atlas = main.session.atlas
	a._area = {"yard": PackedVector2Array([Vector2(-500, -500), Vector2(500, -500), Vector2(500, 500), Vector2(-500, 500)])}
	a.zones.append({"id": "yard", "name": "The Yard", "min": Vector2(-500, -500), "max": Vector2(500, 500), "groups": [], "gaps": []})
	main.session.goals.list.append({"id": "yard1", "zone": "yard", "text": "Do something", "need": {"k": "air", "on": ["Nothing"], "m": 99.0}, "done": false})
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	var there := func() -> bool: return main.hud.notices.any(func(n): return n.text == "The Yard")
	var stood := 0
	for i in 60 * 14:
		if i % 120 == 0:
			main.test_place(0.6, 0.0, 12.0, 0.0, 5.0)
		var reads: bool = main.coach.stands()
		stood += int(reads)
		await tree.process_frame
		if there.call():
			# (it may have gone in this very picture)
			check(not reads or not main.coach.stands(), "not begun while a lesson stands (%.1f s)" % (i / 60.0))
			break
	check(stood > 60 * 5, "a lesson stood there: %.1f s" % (stood / 60.0))
	check(there.call(), "then it is told: %s" % str(main.hud.notices))


## A game that is driven from outside keeps the last ones, and never says it is full.
func test_what_nobody_keeps_rolls_on() -> void:
	await _game()
	check(main.keepsakes.rolls, "a driven game")
	main.go("run")
	main.session.ext = _bot
	await _f(60 * 5)
	var clip: Dictionary = main.session.replay.last_clip(4.0)
	main.keepsakes.most = 2
	var ids: Array = []
	for i in 3:
		ids.append(main.keepsakes.keep(main.session.film, clip, {}))
	var l: Array = main.keepsakes.list().map(func(e): return e.id)
	check(l == [ids[2], ids[1]] and not main.keepsakes.full(), "the last two: %s of %s" % [str(l), str(ids)])


# ---- what can be done only somewhere -----------------------------------------------------------------

func _place_for(kinds: Array) -> EdgeSet:
	var es := EdgeSet.new()
	for i in kinds.size():
		es.add_polyline(PackedVector3Array([Vector3(-6, kinds[i][1], kinds[i][2]), Vector3(6, kinds[i][1], kinds[i][2])]), kinds[i][0], "steel", Vector3(0, 0, 1), Vector3.UP, 0.0, false, "", 10 + i)
	es.build()
	return es


## A lesson for which something is needed is asked only where that is within thirty metres, says where it is, and goes when he has left it.
func test_a_lesson_shows_where_it_can_be_done() -> void:
	var c := Coach.new()
	c.begin()
	c.on = true
	c.know({}, _place_for([["kerb", 0.12, -18.0], ["ledge", 0.45, -120.0]]))
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.up = Vector3.UP
	sim.pos = Vector3(0, 0, 0)
	sim.vel = Vector3(0, 0, -4.0)
	for l: Array in Coach.LESSONS:
		if not l[0] in ["lock", "kerb"]:
			c.known[l[0]] = true
	var ask := func(secs: float) -> void:
		for i in int(secs * 60.0):
			c.tick(1.0 / 60.0, sim)
	# (the first grind is asked wherever he is, since Nov 29: where no edge is near it says where to ride, and an arrow shows which way)
	ask.call(1.0)
	check(c.asking == "lock" and c.text == "Ride to the lit edge", "no edge is near: where to: '%s' '%s'" % [c.asking, c.text])
	check(c.target is Vector3 and absf((c.target as Vector3).z + 120.0) < 2.0, "the arrow points to it: %s" % str(c.target))
	# there it is told how
	sim.pos = Vector3(0, 0, -116.0)
	ask.call(1.0)
	check(c.asking == "lock" and c.text == "Beside an edge: Space, hold L", "at it: '%s' '%s'" % [c.asking, c.text])
	check(c.target is Vector3 and absf((c.target as Vector3).z + 120.0) < 2.0, "the mark is on it: %s" % str(c.target))
	# a kerb is asked of where one is near, and where it is gone it goes
	c.known["lock"] = true
	sim.pos = Vector3(0, 0, 0)
	ask.call(4.0)
	check(c.asking == "kerb" and c.target is Vector3 and absf((c.target as Vector3).z + 18.0) < 0.1, "a kerb: '%s' %s" % [c.asking, str(c.target)])
	sim.pos = Vector3(0, 0, 60.0)
	ask.call(2.0)
	check(c.a <= 0.01 and c.target == null, "he has left it: %.2f %s" % [c.a, str(c.target)])
	ask.call(8.0)
	check(c.a <= 0.01, "and nothing near can be asked: '%s'" % c.asking)
	c.known.erase("lock")
	# too high for it: he is told nothing of it
	check(c.site("lock", sim) is Vector3, "(from the ground there is one)")
	sim.pos = Vector3(0, -2.0, -100.0)
	check(c.site("lock", sim) == null, "not from below: %s" % str(c.site("lock", sim)))
	# where nothing is known of the place it can be done anywhere
	var d := Coach.new()
	check(d.site("lock", sim) == Vector3.INF and d.site("flip", sim) == Vector3.INF, "anywhere")


func test_a_lesson_is_not_asked_for_ever() -> void:
	var c := Coach.new()
	c.begin()
	c.on = true
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.up = Vector3.UP
	for l: Array in Coach.LESSONS:
		if l[0] != "grab":
			c.known[l[0]] = true
	var last := 0.0
	var first := -1.0
	for i in 60 * 400:
		# (a new run, or a new time in practice, every forty seconds)
		if i % 2400 == 0:
			c.begin()
		c.tick(1.0 / 60.0, sim)
		if c.a > 0.5 and c.asking == "grab":
			last = i / 60.0
			if first < 0.0:
				first = last
	check(first >= 0.0 and last - first > 60.0, "it is asked now and then: %.0f to %.0f s" % [first, last])
	check(last - first <= 181.0, "for three minutes: %.0f s" % (last - first))
	check(c.away.has("grab") and not c.known.has("grab"), "and is not taken for done")
	c.forget()
	check(c.away.is_empty(), "begun from the beginning it is asked again")


## In practice the mark stands over it in the picture, and nowhere when it is not in it or he is before it (until round 4 at the border, or beside him: "its white arrow hops about the picture").
func test_the_mark_in_the_picture() -> void:
	await _game()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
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
	for k: Array in [["ahead", 9.0, 2.5, true], ["behind", -9.0, 0.0, false], ["far to the left", 2.0, -30.0, false]]:
		# (it comes up elsewhere once a second: t122)
		h._mark_new = 9.0
		var at: Vector3 = main.session.sim.pos + ahead * float(k[1]) + ahead.cross(Vector3.UP) * float(k[2])
		for i in 12:
			c.a = 1.0
			c.target = at
			h._tick_mark(1.0 / 60.0)
		var p := h._piece("mark")
		check(p.visible == k[3], "%s: it is there: %s" % [k[0], str(p.visible)])
		if k[3]:
			var q := cam.unproject_position(at + Vector3.UP * 0.3)
			check(p.position.distance_to(q) < 40.0 and p.rotation == 0.0, "%s: over it: %s %s" % [k[0], str(p.position), str(q)])
			var still := p.position
			for i in 30:
				h._tick_mark(1.0 / 60.0)
			check(p.position == still, "and it stands still: %s, %s" % [str(still), str(p.position)])
	# he is before it: nowhere
	var before: Vector3 = main.session.sim.pos + ahead * 6.0
	var q2 := cam.unproject_position(before + Vector3.UP * 0.3)
	h.him_for_test = Rect2(q2 - Vector2(90, 260), Vector2(180, 400))
	h.him = h.him_for_test
	h._mark_new = 9.0
	for i in 12:
		c.a = 1.0
		c.target = before
		h._tick_mark(1.0 / 60.0)
	check(not h._piece("mark").visible, "not over him: %s of %s" % [str(h._piece("mark").position), str(h.him)])
	h.him_for_test = null
	c.target = null
	h._tick_mark(1.0 / 60.0)
	check(not h._piece("mark").visible, "and goes")


## Space while he lies takes two presses: the first makes him get up at once, the second puts him on his board. It says which it is, on the display and in the list of practice.
func test_what_space_does_while_he_lies() -> void:
	await _game()
	main.scores.falls = 0
	main.coach.falls = 0
	main.go("practice")
	await _f(20)
	main.test_bail()
	for i in 200:
		await tree.process_frame
		if main.session.sim.respawn_ready and main.coach.a > 0.3:
			break
	var sim: SkaterSim = main.session.sim
	check(sim.respawn_ready and sim.hurried < 0.0, "(he lies, and nobody has asked him to get up)")
	# (until Nov 29 it said "Space: up", and somebody who had pressed it lay there for two and a half seconds before he pressed again: t121)
	check(main.coach.text == "He gets up by himself. Space twice: straight back on", "the first press: '%s'" % main.coach.text)
	check(main.practice.keys().any(func(k): return k[1] == "twice: straight back on"), "in the list too: %s" % str(main.practice.keys()))
	sim.hurried = sim.bail_t
	await _f(2)
	check(main.coach.text == "Space again: straight back on", "the second: '%s'" % main.coach.text)
	check(main.practice.keys().any(func(k): return k[1] == "straight back on"), "in the list too: %s" % str(main.practice.keys()))
