extends TestCase
## Every page shows what it is for, on every shape of screen: something is written on it, nothing is cut off at the edge, nothing lies
## on anything else and nothing is too small to read. Sources was an empty page in one build. Written before the pages were changed.

const SIZES := [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(2520, 1080), Vector2(1920, 1440)]

var main: Node
var drive: Node


func finish() -> void:
	Controls.last_device_pad = false
	Bindings.reset()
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


## All that is written on the page at one size of the screen.
func _written(at: Vector2) -> Array:
	var s: Screens = main.screens
	s.set_anchors_preset(Control.PRESET_TOP_LEFT)
	s.size = at
	await _f(2)
	s.tick(0.4)
	Ink.spy = []
	s.redraw_all()
	await _f(2)
	var out: Array = Ink.spy
	Ink.spy = null
	return out.filter(func(w): return w[2] > 0.05 and String(w[0]).strip_edges() != "")


## The page as it is now, at every size: these words are on it, and all of it can be read.
func _page(what: String, words: Array, least := 5) -> void:
	for at: Vector2 in SIZES:
		for pad in [false, true]:
			Controls.last_device_pad = pad
			var w: Array = await _written(at)
			var tag := "%s at %dx%d%s" % [what, at.x, at.y, ", gamepad" if pad else ""]
			check(w.size() >= least, "%s: something is on it (%d)" % [tag, w.size()])
			var all: Array = w.map(func(x): return x[0])
			for k: String in words:
				check(all.any(func(t): return String(t).contains(k)), "%s: '%s' is on it: %s" % [tag, k, str(all).left(400)])
			for i in w.size():
				var r: Rect2 = w[i][1]
				check(Rect2(Vector2.ZERO, at).grow(-6.0).encloses(r), "%s: '%s' is on the screen: %s" % [tag, w[i][0], r])
				check(int(w[i][3]) >= 24, "%s: '%s' can be read (%d)" % [tag, w[i][0], w[i][3]])
				for j in range(i + 1, w.size()):
					var q: Rect2 = w[j][1]
					check(not r.grow(-2.0).intersects(q.grow(-2.0)), "%s: '%s' does not lie on '%s': %s %s" % [tag, w[i][0], w[j][0], r, q])
			if failures.size() > 12:
				return
	Controls.last_device_pad = false


## While it loads there is the name and the bar, and nothing else: two seconds at a first start too, for the title comes before the place. What takes longer then is said where
## somebody waits for it: on the card before a run, with a line that fills, and nothing lies on anything there. (The loading page said so until Nov 28, when it stood there for a minute.)
func test_while_it_loads() -> void:
	await _game()
	for first in [false, true]:
		main.screens.first = first
		main.screens.open("boot")
		await _page("boot", ["EVERY", "SKATER"], 1)
		main.screens.tick(0.4)
		Ink.spy = []
		main.screens.redraw_all()
		await _f(2)
		var w: Array = (Ink.spy as Array).map(func(x): return String(x[0]))
		Ink.spy = null
		check(w == ["EVERY", "SKATER"], "%s start: %s" % ["the first" if first else "another", str(w)])
	for first in [false, true]:
		main.screens.first = first
		for whole in [false, true]:
			main.go("title")
			main.placed = false
			main._wants("run")
			main.screens.whole = whole
			# (all of it is the page of Nov 28: one line for each trick, the grind first: t109)
			await _page("the card that waits%s" % (", all of it" if whole else ""), ["How to do it" if whole else "Hold it, then let go", "Getting ready, only the first time" if first else "Getting ready"], 20)
			check(not (await _written(SIZES[0])).any(func(x): return String(x[0]).contains("to skate") and String(x[0]).begins_with("Press")), "and no key is asked for that does nothing")
			main.placed = true
			main.want = {}
			main.screens.how_far = -1.0


func test_title() -> void:
	await _game()
	main.go("title")
	await _page("title, new", ["EVERY", "SKATER", "Two-minute run", "Practice", "Goals and places", "Controls", "Settings", "Sources", "Quit"])
	main.scores.best = 128450
	main.scores.goals["places_5"] = true
	main.go("title")
	await _page("title, with a best", ["EVERY", "SKATER", "best 128,450", "1 of "])


func test_controls() -> void:
	await _game()
	main.from = "run"
	main.go("howto")
	# (short since t76: what is needed for the first ten seconds; all of it is behind H)
	await _page("controls before the run", ["Hold it, then let go", "Steer", "Pop", "Space", "Lock", "to skate", "a grind", "all the controls"], 20)
	main.screens.whole = true
	# (every trick is a line of it, with its keys drawn, the grind first: Ryan on Nov 28; what stands under it are the keys of the game itself)
	await _page("all the controls before the run", ["How to do it", "Grind", "Jump", "Flip", "Grab", "Manual", "Wallride", "Lip trick", "Spin", "Turn round", "Stop", "Push", "to skate", "kerb", "Boardslide", "Edge on your LEFT", "Edge on your RIGHT", "bigger air", "Skip a lesson", "jumps off", "For a 360"], 60)
	# (the second leaf: Ryan on Nov 29)
	main.screens.leaf = 1
	await _page("the tricks, before the run", ["Tricks you can do now", "Kickflip", "Indy", "Crooked grind", "Tailslide", "Nose manual", "Drop in", "to skate"], 60)
	main.screens.leaf = 0
	main.from = "title"
	main.screens.before_run = false
	main.screens.open("howto")
	await _page("controls", ["How to do it", "back"], 60)
	# with other keys, longer names
	Bindings.set_key("pop", KEY_BACKSPACE)
	Bindings.set_key("turn_l", KEY_CAPSLOCK)
	Bindings.set_key("camera", KEY_PAGEDOWN)
	Bindings.set_pad("pop", "b%d" % JOY_BUTTON_DPAD_RIGHT)
	Bindings.set_pad("turn_l", "b%d" % JOY_BUTTON_LEFT_STICK)
	await _page("controls with other keys", ["How to do it"], 60)
	main.screens.before_run = true
	await _page("controls before the run with other keys", ["Hold it, then let go"], 20)
	main.screens.before_run = false


func test_pause() -> void:
	await _game()
	main.go("run")
	await _f(30)
	main.go("pause")
	await _page("pause on the lot", ["Paused", "Carry on", "Start again", "The last 20 seconds", "Goals and places", "Settings", "Title"])
	# a district with as many goals as there are in any, and a long name
	main.screens.about = {"name": "Terrace and Undercroft", "best": "Best line here 12,345",
		"goals": [{"id": "a", "text": "Down the Balcony Sixteen and into Pit One", "done": true}, {"id": "b", "text": "Three spans of the River Parapet in one line", "done": false},
			{"id": "c", "text": "Training Wall, Lane Ledge, Landing Ledge", "done": false}, {"id": "d", "text": "A metre and a half above Pit Two", "done": true}],
		"more": [{"id": "e", "text": "A flip, a grab, a grind, a manual: one line", "done": false}, {"id": "f", "text": "Ten tricks in a line, no two the same", "done": false}, {"id": "g", "text": "Two minutes without a fall, 3,000 or more", "done": false}],
		"count": "12 of 52 goals"}
	await _page("pause in a district", ["Paused", "Terrace and Undercroft", "Best line here 12,345", "A metre and a half above Pit Two", "12 of 52 goals"])


func _fake(n: int) -> Dictionary:
	var its: Array = []
	for i in n:
		its.append({"name": ["Frontside 360 Flip Indy to Backside Crooked Grind", "Switch Heelflip", "Manual", "Backside 180, Upper Eight"][i % 4], "pts": 123 + i * 97, "full": 400, "spot": 1, "at": i})
	return {"new_gaps": ["Basin Hip Transfer", "Elbow to the Steps", "Balcony Sixteen", "Haul Road Drop"], "total": 128450, "best_before": 98760, "lines": 6, "longest": n, "mult": 9, "falls": 7, "lost": 45210,
		"best_line": {"value": 35267, "base": 3206, "mult": 11, "items": its, "spots": [1, 2, 3]}, "gaps_total": 21, "gaps_found": 9, "spots_total": 162, "spots_found": 88,
		"best_spots": ["Gauge Rail", "Planter One", "Upper Eight", "Lower Eight", "The Mosaic", "Bus Rail", "Forebay Quarter North", "Basin Seventeen", "West Penstock", "Marble One", "Crane Rail"],
		"goals": [{"id": "a", "text": "Down the Balcony Sixteen and into Pit One", "done": true}, {"id": "b", "text": "Three spans of the River Parapet in one line", "done": false}, {"id": "c", "text": "Two minutes without a fall, 3,000 or more", "done": false}],
		"goals_got": 12, "goals_total": 52, "air": 0.1 * n, "air_on": "Forebay Quarter North"}


func test_result() -> void:
	await _game()
	main.mode = "result"
	for n in [0, 1, 4, 30]:
		var r := _fake(n)
		if n == 0:
			r.best_line = {}
			r.new_gaps = []
			r.best_before = 0
			r.falls = 0
			r.lost = 0
		main.screens.result = r
		main.screens.replay = null
		main.screens.open("result", [{"id": "run", "text": "Again"}, {"id": "lost", "text": "Watch the one you lost"}, {"id": "practice", "text": "Practice"}, {"id": "title", "text": "Title"}])
		main.screens.t = 3.0
		await _page("result, %d tricks" % n, ["Two minutes", "128,450", "Again", "Goals", "12 of 52", "Down the Balcony Sixteen"] + (["3,206 × 11", "Basin Hip Transfer"] if n > 0 else ["Falls"]))
		var all: Array = (await _written(SIZES[0])).map(func(x): return x[0])
		check(all.has({0: "none", 1: "1 trick", 4: "4 tricks", 30: "30 tricks"}[n]), "how long the longest was, in words: %s" % str(all))
		# (how high he flew is said where it is something)
		check(all.has("Highest air") == (n == 30), "%.1f m: %s" % [r.air, str(all)])
		if n == 30:
			check(all.any(func(x): return String(x).begins_with("3.0 m")), "how high: %s" % str(all))
	# with the line going round behind it there is one entry more
	main.screens.result = _fake(30)
	main.screens.open("result", [{"id": "run", "text": "Again"}, {"id": "watch", "text": "Watch the line"}, {"id": "lost", "text": "Watch the one you lost"}, {"id": "practice", "text": "Practice"}, {"id": "title", "text": "Title"}])
	main.screens.t = 3.0
	await _page("result, five entries", ["Watch the line", "Title", "Obstacles", "Named jumps"])


func test_settings_and_keys() -> void:
	await _game()
	main._open_settings("title")
	for k in main.screens.items.size():
		main.screens.sel = k
		await _page("settings, %s" % main.screens.items[k].id, ["Settings", "Music", "Skating", "Picture", "Keys and buttons", "Clear best scores", "Done"], 15)
		if failures.size() > 6:
			return
	main._settings_key("clear")
	main.screens.sel = main.screens.items.map(func(x): return x.id).find("clear")
	await _page("settings, asked", ["again"], 15)
	main._settings_key("keys")
	for k: int in [0, 3, 14, main.screens._key_rows() - 1]:
		main.screens.sel = mini(k, main.screens._key_rows() - 1)
		await _page("keys, row %d" % k, ["Keys and buttons", "Pop", "Flip", "As they were", "Done"], 30)
	main.screens.sel = 0
	await _page("keys, on Pop", ["jumps by himself", "half the points"], 30)
	main.screens.waiting = true
	await _page("keys, waiting", ["press one"], 30)
	main.screens.waiting = false
	main.screens.said = "The stick steers."
	await _page("keys, refused", ["The stick steers."], 30)


## Where a page says what to press, it says it of what is being played with.
func test_pages_name_what_is_held() -> void:
	await _game()
	main._open_settings("title")
	main._settings_key("keys")
	main.screens.sel = 0
	for pad: bool in [false, true]:
		for wait: bool in [false, true]:
			Controls.last_device_pad = pad
			main.screens.waiting = wait
			var all := " / ".join((await _written(SIZES[0])).map(func(x): return String(x[0])).filter(func(x): return x.length() > 12))
			check(wait or main.screens.col == int(pad), "the cursor is in the %s's column" % ("gamepad" if pad else "keyboard"))
			for k: Array in [["Enter", not pad and not wait], ["Esc", not pad], ["the arrows", not pad and not wait], ["the stick", pad and not wait], ["Press A, then", pad and not wait], ["Menu leaves", pad and wait]]:
				check(all.contains(k[0]) == k[1], "%s, %s: '%s' %s: %s" % ["gamepad" if pad else "keyboard", "waiting" if wait else "the page", k[0], "is said" if k[1] else "is not", all])
	main.screens.waiting = false
	Controls.last_device_pad = false


## The page that was empty: its words come from a file that was not there.
func test_sources() -> void:
	await _game()
	main._on_chosen("credits")
	check(main.mode == "credits", "the page of sources")
	var file := FileAccess.get_file_as_string("res://CREDITS.txt")
	check(file.length() > 500, "the list is in the game: %d letters" % file.length())
	check(main.screens.credits.size() > 50, "and on the page: %d lines" % main.screens.credits.size())
	await _page("sources", ["Sources", "Music", "back"], 15)
	# to the end of it, with the keys, at every size
	var last := ""
	for l: String in file.split("\n"):
		if l.strip_edges() != "":
			last = l.strip_edges()
	last = last.get_slice(" ", last.get_slice_count(" ") - 1)
	for at: Vector2 in SIZES:
		main.screens.credits_scroll = 1.0e9
		main.screens.size = at
		main.screens.tick(0.4)
		var w: Array = await _written(at)
		var all: Array = w.map(func(x): return x[0])
		check(all.any(func(t): return String(t).contains(last)), "the end of it can be reached at %s: '%s' in %s" % [at, last, str(all.slice(-6))])
	main.screens.credits_scroll = 0.0
	drive.send_key("s", true)
	await _f(60)
	drive.send_key("s", false)
	check(main.screens.credits_scroll > 200.0, "held down it goes down: %.0f" % main.screens.credits_scroll)
	# a copy of the game without the file says so
	main.screens.credits = []
	main.screens.credits_scroll = 0.0
	await _page("sources, missing", ["Sources", "missing", "LICENSES.txt"], 4)


## From the menu, with the keys alone, every entry leads to a page with something on it, and Esc leads back.
func test_every_entry_of_the_menus() -> void:
	await _game()
	main.go("title")
	await _f(12)
	var ids: Array = main.screens.items.map(func(x): return x.id)
	for id: String in ids:
		if id in ["quit", "run", "practice"]:
			continue
		main.go("title")
		await _f(12)
		for k in ids.find(id):
			await _tap("s")
		await _tap("enter")
		await _f(12)
		check(main.mode != "title", "%s: the title leads somewhere" % id)
		Ink.spy = []
		main.screens.redraw_all()
		await _f(2)
		var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.3)
		Ink.spy = null
		check(w.size() >= 6, "%s: and there is something there: %d words" % [id, w.size()])
		await _tap("esc")
		await _f(12)
		check(main.mode == "title" and main.screens.sel == ids.find(id), "%s: Esc goes back, cursor where it was: %s %d" % [id, main.mode, main.screens.sel])


## A page that does not change is not drawn again.
func test_a_page_that_stands_still_is_not_drawn() -> void:
	await _game()
	for p in ["title", "settings", "credits", "pause"]:
		match p:
			"title":
				main.go("title")
			"settings":
				main._open_settings("title")
			"credits":
				main.mode = "title"
				main._on_chosen("credits")
			"pause":
				main.go("run")
				await _f(20)
				main.go("pause")
		await _f(30)
		var n := Piece.draws
		await _f(40)
		check(Piece.draws - n <= 1, "%s: drawn %d times in 40 pictures" % [p, Piece.draws - n])


## In a tall window the card spreads over the page; it does not leave a hole in the middle.
func test_the_card_fills_a_tall_window() -> void:
	await _game()
	for run in [true, false]:
		main.from = "run" if run else "title"
		main.go("howto")
		main.screens.before_run = run
		main.screens.whole = true
		for at: Vector2 in SIZES:
			var w: Array = await _written(at)
			var low := 0.0
			var head := 0.0
			var last := 0.0
			for x: Array in w:
				if String(x[0]) == "Skip a lesson":
					low = (x[1] as Rect2).position.y
				elif String(x[0]) == "Which flip":
					head = (x[1] as Rect2).position.y
				elif String(x[0]) == "Turn round":
					last = (x[1] as Rect2).end.y
			# (the lines end where the keys of the game begin, and the page is full to its foot; the wheels begin near its top)
			check(low > at.y * 0.82 and last > at.y * 0.60 and low > last, "%dx%d: the last line at %.0f, the small keys at %.0f of %.0f" % [at.x, at.y, last, low, at.y])
			check(head < at.y * 0.16, "%dx%d: the wheels begin at %.0f" % [at.x, at.y, head])


## A thin line is never thinner than one pixel of the window: in a small window sides of the boxes were missing.
func test_thin_lines_are_whole() -> void:
	await _game()
	main._open_place("title")
	await _f(20)
	var was: Vector2i = tree.root.size
	for at: Vector2i in [Vector2i(1200, 900), Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
		var n := Piece.draws
		tree.root.size = at
		await _f(3)
		check(Piece.draws > n, "%s: the page is drawn again for it" % at)
		var k: float = tree.root.get_final_transform().get_scale().x
		check(absf(k - minf(at.x / 1920.0, at.y / 1080.0)) < 0.02, "%s: the page is drawn at %.3f" % [at, k])
		for w: float in [1.0, 1.5, 2.0]:
			var got: float = Ink.hair(main.screens, w)
			check(got * k >= 1.0 and got >= w, "%s: a line of %.1f is drawn %.2f wide, %.2f of a pixel" % [at, w, got, got * k])
			check(got <= maxf(w, 1.2 / k), "%s: and not thicker than it has to be: %.2f" % [at, got])
	tree.root.size = was
	await _f(3)
