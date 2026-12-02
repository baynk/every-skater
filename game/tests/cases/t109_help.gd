extends TestCase
## Ryan (Nov 28): "maybe a little tooltip, very small on the screen somewhere, that tells you how to get to the controls so I can see how to do tricks and how to grind". A very small
## line while somebody plays, which key opens the controls; that key opens them at once, the game waits, and the page says in ten seconds how to do each thing, the grind plainest.
## Written before it.

const Warm := preload("res://src/ui/warm.gd")
const Recipes := preload("res://src/ui/recipes.gd")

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
	main.scores.card = 3
	await _f(10)


func _bot(inp: SimInput, _dt: float) -> void:
	inp.clear()


func _words() -> Array:
	main.test_texts(true)
	await _f(2)
	return main.test_texts()


## What is written on the key line, where: [words, x, y, w, h, how much of it, size], or [].
func _line() -> Array:
	# (the line is exactly this word and very small; the title's own hint is the same word and is not; a menu's entry is "Controls")
	var l: Array = (await _words()).filter(func(w): return String(w[0]) == Hud.KEYLINE_SAYS and float(w[6]) <= 24.0)
	return l[0] if not l.is_empty() else []


func test_the_line_is_there_while_he_plays() -> void:
	await _game()
	check((await _line()).is_empty(), "not on the title: %s" % str(await _line()))
	for mode: String in ["run", "practice"]:
		main.go(mode)
		await _f(60)
		var l: Array = await _line()
		check(not l.is_empty(), "%s: it says which key" % mode)
		if l.is_empty():
			continue
		check(float(l[6]) <= 24.0, "%s: very small (all else is 30 or more): %s" % [mode, str(l)])
		check(float(l[5]) > 0.4 and float(l[5]) < 0.75, "%s: quiet, 50 to 60 %%: %.2f" % [mode, l[5]])
		var size: Vector2 = main.hud.size
		check(float(l[1]) > size.x * 0.7 and float(l[2]) > size.y * 0.9, "%s: lower right: %s" % [mode, str(l)])
		check(float(l[1]) + float(l[3]) < size.x - 20.0 and float(l[2]) + float(l[4]) < size.y - 4.0, "%s: on the screen: %s" % [mode, str(l)])
		check((await _words()).any(func(w): return String(w[0]) == "Tab"), "%s: the key is named: Tab" % mode)
		# over nothing else
		var r := Rect2(float(l[1]) - 20.0, float(l[2]), float(l[3]) + 20.0, float(l[4]))
		for w in await _words():
			if String(w[0]) == String(l[0]) or String(w[0]) == "Tab":
				continue
			var q := Rect2(float(w[1]), float(w[2]), float(w[3]), float(w[4]))
			check(not r.intersects(q), "%s: not over '%s'" % [mode, w[0]])
		main.go("title")
		await _f(10)


func test_with_a_pad_it_names_the_pads_own() -> void:
	await _game()
	main.go("run")
	Controls.last_device_pad = true
	await _f(40)
	var w: Array = (await _words()).map(func(x): return String(x[0]))
	check(w.has("Menu") or w.has("Options"), "a pad has its own button: %s" % str(w.filter(func(x): return x.length() < 12)))
	check(not w.has("Tab"), "and no key of a keyboard")


func test_it_goes_when_it_would_be_in_the_way() -> void:
	await _game()
	main.go("run")
	await _f(40)
	check(not (await _line()).is_empty(), "(there)")
	main.go("pause")
	await _f(10)
	check((await _line()).is_empty(), "not over the pause")
	main._on_chosen("cancel")
	await _f(10)
	check(not (await _line()).is_empty(), "back when he plays")
	# the setting
	main.settings.keyline = "Off"
	await _f(10)
	check((await _line()).is_empty(), "Off: none")
	main.settings.keyline = "On"
	await _f(10)
	check(not (await _line()).is_empty(), "On: there")
	# the display is off
	main.hud.on = false
	main.hud.visible = false
	await _f(6)
	check((await _line()).is_empty(), "without the display there is none")


func test_the_setting_is_on_and_is_a_row() -> void:
	var s: Dictionary = Options.DEFAULTS.duplicate(true)
	check(s.keyline == "On", "On as it comes")
	var rows: Array = Options.items(s, null, false).filter(func(i): return i.id == "keyline")
	check(rows.size() == 1 and String(rows[0].text) == "Key line", "a row of the settings: %s" % str(rows))
	check(Options.step(s, "keyline", 1) and s.keyline == "Off", "Off: %s" % s.keyline)
	check(Options.step(s, "keyline", 1) and s.keyline == "On", "and On again: %s" % s.keyline)
	s.keyline = "nonsense"
	Options.mend(s)
	check(s.keyline == "On", "spoilt, it is as it comes")


## Tab opens it at once and closes it; the run goes on where it was.
func test_tab_opens_and_closes() -> void:
	await _game()
	main.go("run")
	await _f(90)
	var t: float = main.session.score.time_left
	var ticks: int = main.session.ticks
	await _tap("tab")
	check(main.mode == "howto" and main.screens.page == "howto" and not main.screens.before_run, "the controls: %s, %s" % [main.mode, main.screens.page])
	check(not main.session.running, "the game waits")
	await _f(60)
	check(main.session.ticks == ticks or absi(main.session.ticks - ticks) <= 6, "nothing goes on meanwhile: %d" % (main.session.ticks - ticks))
	await _tap("tab")
	check(main.mode == "howto" and main.screens.leaf == 1 and not main.session.running, "Tab again: the tricks (the second leaf)")
	await _tap("tab")
	check(main.mode == "run" and main.session.running, "and once more: the run: %s" % main.mode)
	check(absf(main.session.score.time_left - t) < 0.3, "where it was: %.2f of %.2f" % [main.session.score.time_left, t])
	# Esc closes it too, and what was held is forgotten
	await _tap("tab")
	check(main.mode == "howto", "(open)")
	await _tap("esc")
	check(main.mode == "run", "Esc closes it: %s" % main.mode)
	# in practice
	main.go("practice")
	await _f(30)
	await _tap("tab")
	check(main.mode == "howto", "in practice too: %s" % main.mode)
	await _tap("tab")
	await _tap("tab")
	check(main.mode == "practice", "and back: %s" % main.mode)


## What is held when it opens is forgotten: no jump comes out of a Space that was let go under the page.
func test_what_is_held_is_forgotten() -> void:
	await _game()
	main.go("run")
	await _f(60)
	drive.send_key("space", true)
	await _f(20)
	await _tap("tab")
	drive.send_key("space", false)
	await _f(6)
	await _tap("tab")
	await _tap("tab")
	await _f(30)
	check(main.session.sim.state == SkaterSim.S.RIDE, "no jump comes out of it: %d" % main.session.sim.state)


func test_the_key_can_be_moved() -> void:
	check(Bindings.name_of("help") == "Tab", "Tab: %s" % Bindings.name_of("help"))
	check(Bindings.LIST.any(func(l): return l[0] == "help"), "it is in the list of keys")
	check(Bindings.set_key("help", KEY_G), "it can be moved")
	check(Bindings.name_of("help") == "G", "to G: %s" % Bindings.name_of("help"))
	# what was on Tab may be something else (a pad has none for it: the pause stays)
	check(not Bindings.pads.has("help"), "no button of a pad is taken")


## The page: one line each, the biggest first, the grind the plainest, nothing lies on anything, all of it on the screen from 1280x720 up.
func test_what_the_page_says() -> void:
	await _game()
	main.screens.before_run = false
	main.screens.open("howto")
	# (a window of 1280x720 and one of 3840x2160 are 1920x1080 to the page; a notebook's whole screen, 3024x1964, is 1920x1247)
	for at: Vector2 in [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(1920, 1247), Vector2(2520, 1080)]:
		main.screens.set_anchors_preset(Control.PRESET_TOP_LEFT)
		main.screens.size = at
		await _f(2)
		main.screens.tick(0.4)
		Ink.spy = []
		main.screens.redraw_all()
		await _f(2)
		var w: Array = Ink.spy
		Ink.spy = null
		w = w.filter(func(x): return x[2] > 0.05 and String(x[0]).strip_edges() != "")
		var all: Array = w.map(func(x): return String(x[0]))
		for k: String in ["Grind", "Jump", "Flip", "Grab", "Manual", "Wallride", "Lip trick", "Spin", "Turn round", "Stop", "Push"]:
			check(all.has(k), "%s: '%s' is a line of it: %s" % [at, k, str(all).left(300)])
		for k: String in ["Space", "L", "A", "D", "W", "S"]:
			check(all.has(k), "%s: the key '%s' is drawn" % [at, k])
		# (Ryan, Nov 29: "how do I grind? How do I do like you know, a backside tailslide": three words, and a picture for an edge on either side)
		check(all.any(func(t): return t.contains("Beside an edge")) and all.any(func(t): return t.contains("Which grind: hold a direction too, before you jump")), "%s: the grind in three words: %s" % [at, str(all).left(500)])
		check(all.any(func(t): return t.begins_with("Edge on your LEFT")) and all.any(func(t): return t.begins_with("Edge on your RIGHT")), "%s: for an edge on either side" % at)
		check(all.count("Tailslide") == 2 and all.count("Boardslide") == 2 and all.count("Nosegrind") == 2, "%s: each of them in both" % at)
		check(not all.any(func(t): return t.to_lower().contains("lean") or t.to_lower().contains("near ")), "%s: plain words" % at)
		for i in w.size():
			var r: Rect2 = w[i][1]
			check(Rect2(Vector2.ZERO, at).grow(-4.0).encloses(r), "%s: '%s' is on the screen: %s" % [at, w[i][0], r])
			for j in range(i + 1, w.size()):
				var q: Rect2 = w[j][1]
				check(not r.grow(-2.0).intersects(q.grow(-2.0)), "%s: '%s' does not lie on '%s'" % [at, w[i][0], w[j][0]])
			if failures.size() > 12:
				return
		# the grind is the biggest of them and the first
		var g: Array = w.filter(func(x): return x[0] == "Grind")[0]
		for k: String in ["Jump", "Flip", "Grab", "Manual", "Wallride", "Lip trick", "Spin", "Stop", "Push"]:
			var o: Array = w.filter(func(x): return x[0] == k)[0]
			check(g[3] >= o[3] and (g[1] as Rect2).position.y <= (o[1] as Rect2).position.y + 1.0, "%s: the grind is first and not smaller than '%s'" % [at, k])


## Who stands still for a while is told once what makes him roll: so often to the same player and no more, and not when he rolls again.
func test_what_is_said_to_who_stands_still() -> void:
	var c := Coach.new()
	check(Coach.stand_words(false) == "W: push", "keys: '%s'" % Coach.stand_words(false))
	check(Coach.stand_words(true).contains("RT"), "a pad: '%s'" % Coach.stand_words(true))
	check(not c.stand_wants(true, 1.0, true), "not at once")
	check(not c.stand_wants(false, 9.0, true), "nor to one who rolls")
	var said := 0
	for k in 5:
		for t in 8:
			var w := c.stand_wants(true, 1.6 + 0.4 * t, true)
			check(w == (k < Coach.STAND_TIMES), "time %d: %s" % [k, w])
		said += int(c.stood > 0)
		c.stand_wants(false, 0.0, true)
	check(c.stood == Coach.STAND_TIMES, "three times in a life: %d" % c.stood)
	check(not c.stand_wants(true, 5.0, true), "and then never again")
	# kept: a new game's coach has it from what was kept
	var d := Coach.new()
	d.stood = 2
	check(d.stand_wants(true, 2.0, true) and d.stood == 3, "what was kept counts: %d" % d.stood)
	check(not Coach.new().stand_wants(true, 2.0, false), "nothing is said while something is at stake")


func test_who_stands_still_is_counted_and_kept() -> void:
	await _game()
	main.scores.stood = 1
	main.coach.stood = 1
	main.save_scores = false
	check(main.scores.has("stood"), "the count is part of what is kept")
	main.coach.stood = 2
	main._save_files()
	check(int(main.scores.stood) == 2, "and goes into it: %d" % int(main.scores.stood))


func test_he_pushes_by_himself_or_when_he_is_told() -> void:
	var s: Dictionary = Options.DEFAULTS.duplicate(true)
	var row: Array = Options.items(s, null, false).filter(func(i): return i.id == "pushes")
	check(row.size() == 1 and String(row[0].text) == "He pushes" and String(row[0].value) == "By himself", "a row of the settings: %s" % str(row))
	check(Options.step(s, "pushes", 1) and s.pushes == "When I push", "%s" % s.pushes)
	await _game()
	if not "own_push" in main.session:
		info.skipped = "the session has no own_push yet (play)"
		return
	main.settings.pushes = "When I push"
	main._apply_settings()
	check(main.session.own_push == false, "told only: %s" % main.session.own_push)
	main.settings.pushes = "By himself"
	main._apply_settings()
	check(main.session.own_push == true, "by himself")


## In the game, with the real simulation: he brakes until he stands, and after a second and a half it is said what makes him roll; he is told so also when lessons are off and over the
## first run; the first push takes it away. Three times in a life, and the fourth time nothing.
func test_in_a_run_who_stands_is_told() -> void:
	await _game()
	if not "stands" in SkaterSim.new():
		info.skipped = "the simulation does not stand yet (play)"
		return
	main.settings.lessons = "Off"
	main._apply_settings()
	main.coach.stood = 0
	main.go("run")
	await _f(30)
	var said: Array = []
	for times in 4:
		drive.send_key("s", true)
		var n := 0
		while not bool(main.session.sim.stands) and n < 600:
			await tree.process_frame
			n += 1
		drive.send_key("s", false)
		check(bool(main.session.sim.stands), "he stands after %d pictures" % n)
		var told := false
		for i in 200:
			await tree.process_frame
			told = told or main.coach.text == Coach.stand_words(false) and main.coach.a > 0.5
		said.append(told)
		if times == 0:
			check(main.coach.text == "W: push" and told, "he is told: '%s', %.2f" % [main.coach.text, main.coach.a])
		# and it goes with the push
		drive.send_key("w", true)
		for i in 90:
			await tree.process_frame
		drive.send_key("w", false)
		check(not bool(main.session.sim.stands), "W: he rolls")
		check(main.coach.a < 0.6, "and what was said has gone: %.2f" % main.coach.a)
		await _f(20)
	check(said == [true, true, true, false], "three times in a life: %s" % str(said))


## The second leaf: every trick that can be done now, a line each with its keys; Tab or the right arrow turns to it, Tab again goes back to the run.
func test_the_second_leaf() -> void:
	await _game()
	main.go("run")
	await _f(40)
	await _tap("tab")
	check(main.mode == "howto" and main.screens.leaf == 0, "Tab: how to do it")
	await _tap("tab")
	check(main.mode == "howto" and main.screens.leaf == 1, "Tab again: the tricks")
	for at: Vector2 in [Vector2(1920, 1080), Vector2(1920, 1247), Vector2(2520, 1080)]:
		main.screens.set_anchors_preset(Control.PRESET_TOP_LEFT)
		main.screens.size = at
		await _f(2)
		main.screens.tick(0.4)
		Ink.spy = []
		main.screens.redraw_all()
		await _f(2)
		var w: Array = Ink.spy
		Ink.spy = null
		w = w.filter(func(x): return x[2] > 0.05 and String(x[0]).strip_edges() != "")
		var all: Array = w.map(func(x): return String(x[0]))
		for k: String in ["Kickflip", "Heelflip", "360 flip", "Hardflip", "Indy", "Melon", "Method", "Tail grab", "50-50", "Nosegrind", "5-0", "Boardslide", "Lipslide (coming down)", "Noseslide", "Tailslide", "Crooked grind",
				"Manual", "Nose manual", "Wallride", "Lip trick", "Spin 180", "Spin 360", "Turn round", "LEFT", "RIGHT"]:
			check(all.has(k), "%s: '%s' is on it: %s" % [at, k, str(all).left(400)])
		check(all.any(func(t): return t.contains("Smith") and t.contains("Feeble")), "%s: Smith and Feeble" % at)
		# (what stands in one column does not run into the next: the line under Grinds did, and lay on nothing, so nothing saw it)
		var more: Array = w.filter(func(x): return String(x[0]) == "More")
		for x: Array in w:
			var b: Rect2 = x[1]
			if not more.is_empty() and b.position.x < (more[0][1] as Rect2).position.x - 60.0 and b.position.y > (more[0][1] as Rect2).position.y - 10.0 and b.position.y < at.y - 120.0:
				check(b.end.x < (more[0][1] as Rect2).position.x - 16.0, "%s: '%s' stays in its column: %.0f of %.0f" % [at, x[0], b.end.x, (more[0][1] as Rect2).position.x])
		for i in w.size():
			var r: Rect2 = w[i][1]
			check(Rect2(Vector2.ZERO, at).grow(-4.0).encloses(r), "%s: '%s' is on the screen: %s" % [at, w[i][0], r])
			for j in range(i + 1, w.size()):
				var q: Rect2 = w[j][1]
				check(not r.grow(-2.0).intersects(q.grow(-2.0)), "%s: '%s' does not lie on '%s'" % [at, w[i][0], w[j][0]])
			if failures.size() > 12:
				return
	await _tap("a")
	check(main.screens.leaf == 0 and main.mode == "howto", "A: the first leaf")
	await _tap("d")
	check(main.screens.leaf == 1, "D: the second")
	await _tap("tab")
	check(main.mode == "run", "Tab: back to the run: %s" % main.mode)
	# and Esc from either
	await _tap("tab")
	await _tap("tab")
	await _tap("esc")
	check(main.mode == "run", "Esc: back to the run: %s" % main.mode)


## The keys drawn for a grind are the simulation's, for either side (the same check is in t120 for every recipe).
func test_the_page_draws_the_recipes() -> void:
	for side: int in [-1, 1]:
		var seen: Array = []
		for type: String in Recipes.GRINDS:
			if type == "feeble":
				continue
			var st: Array = Recipes.stick(type, side)
			var key := "%d %d" % [int(st.has("right")) - int(st.has("left")), int(st.has("back")) - int(st.has("fwd"))]
			check(not seen.has(key), "one grind for each direction: %s %s" % [type, key])
			seen.append(key)
		check(seen.size() == 9, "nine: %d" % seen.size())
