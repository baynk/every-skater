extends TestCase
## Nothing of the interface is made in the middle of a run: there are few sizes of type, and all of them, every page and every piece of
## the display are drawn once behind the loading screen. (What the renderer really makes is counted by firsts_ui.gd, which needs a window.)
## Written before it.

const Tour := preload("res://tests/tour.gd")
const Warm := preload("res://src/ui/warm.gd")

var main: Node
var drive: Node
var hud: Hud


func finish() -> void:
	Engine.time_scale = 1.0
	Ink.asked = null
	Controls.last_device_pad = false
	if drive != null:
		drive.opts.erase("warm")
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


## The game as it starts in a window, with what it makes ready; `each` is called in every picture until the title is there.
func _game(stage := "lot", each := Callable()) -> void:
	drive = tree.root.get_node_or_null("Drive")
	drive.opts["warm"] = "1"
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", stage)
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 6000:
		if main.mode == "title":
			break
		if each.is_valid():
			each.call()
		await tree.process_frame
	await _f(10)


func _session() -> Session:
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
	hud = Hud.new()
	hud.session = s
	box.add_child(hud)
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.size = Vector2(1920, 1080)
	hud.clear()
	return s


func _go(s: Session, frames: int) -> void:
	for i in frames:
		await tree.process_frame
		hud.feed(s.score, s.stage)
		hud.tick(1.0 / 60.0)


func _sizes(font: Font) -> Array:
	var out: Array = []
	for k: Array in Ink.asked:
		if k[0] is Font and k[0] == font and not out.has(k[1]):
			out.append(k[1])
	out.sort()
	return out


## Each size of type has pictures of its own of every sign. The number that jumps when it is multiplied and the clock that beats through
## the last ten seconds are drawn larger: they are not set in thirty sizes.
func test_a_number_that_grows_is_no_new_size() -> void:
	var s := await _session()
	Ink.asked = {}
	var seen_large := 0.0
	var heights := {}
	for g in [3, 1, 2, 6]:
		s.score.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": s.sim.pos, "t": 0.0})
		s.score.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": g})
		for k in 8:
			await _go(s, 1)
			Ink.spy = []
			hud.redraw_all()
			await _go(s, 1)
			for x: Array in Ink.spy:
				# (beside the number: the large word beside him says it too, since round 4)
				if String(x[0]).begins_with("×") and (x[1] as Rect2).position.y > 780.0:
					seen_large = maxf(seen_large, (x[1] as Rect2).size.y)
					heights[int((x[1] as Rect2).size.y)] = true
			Ink.spy = null
		await _go(s, 40)
	Ink.spy = []
	hud.redraw_all()
	await _go(s, 2)
	var rest := 0.0
	for x: Array in Ink.spy:
		if String(x[0]).begins_with("×") and (x[1] as Rect2).position.y > 780.0:
			rest = (x[1] as Rect2).size.y
	Ink.spy = null
	check(rest > 0.0 and seen_large > rest * 1.15, "it grows as it is multiplied: %.0f, and stands at %.0f" % [seen_large, rest])
	check(heights.size() >= 4 and heights.keys().min() < rest * 1.15, "and comes down again by and by: %s" % str(heights.keys()))
	s.score.time_left = 10.2
	s.score.started = true
	var large := 0.0
	var small := 999.0
	for k in 330:
		await _go(s, 1)
		Ink.spy = []
		hud.redraw_all()
		await _go(s, 1)
		for x: Array in Ink.spy:
			if String(x[0]).length() == 3 and String(x[0]).contains(".") and (x[1] as Rect2).position.x > 1500.0:
				large = maxf(large, (x[1] as Rect2).size.y)
				small = minf(small, (x[1] as Rect2).size.y)
		Ink.spy = null
	check(large > small * 1.10 and small > 20.0, "and the clock beats: %.0f to %.0f" % [small, large])
	var sz := _sizes(Ink.tab)
	info["figures"] = str(sz)
	check(sz.size() <= 4, "in so many sizes: %s" % str(sz))


## A name that is too long for its room is set smaller: in one of a few sizes.
func test_type_that_has_to_fit_comes_in_few_sizes() -> void:
	Ink.load_fonts()
	var got := {}
	var words := "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind, and on to the next"
	for font: Font in [Ink.cond, Ink.reg]:
		for size: int in [29, 30, 31, 34, 36, 38, 40]:
			for n in range(8, words.length(), 5):
				for room: float in [180.0, 333.0, 520.0, 777.0]:
					var s := words.left(n)
					var f := Ink.fit(s, size, font, room)
					got[f] = true
					check(f <= size and f >= 24, "%d: between" % f)
					check(Ink.width(s, f, font) <= room or f == 24, "'%s' in %.0f: it fits (%d: %.0f)" % [s, room, f, Ink.width(s, f, font)])
					check(f == size or Ink.width(s, size, font) > room, "and is not smaller than it has to be: %d of %d" % [f, size])
					check(f == size or Ink.width(s, f + 4, font) > room or f + 4 > size, "nor much smaller: %d of %d, %.0f in %.0f" % [f, size, Ink.width(s, f + 4, font), room])
	check(got.size() <= 11, "in so many sizes: %s" % str(got.keys()))


## Whatever is written anywhere, from the title through a run and every page to the title again, in that type, has been written once
## before: each sign in each size.
func test_everything_that_is_written_was_made_ready() -> void:
	await _game("")
	check(main.mode == "title" and main.warm != null and main.warm.over, "it was made ready")
	if main.warm == null:
		return
	var made: Dictionary = main.warm.made
	Ink.asked = {}
	main.title_cam.make_current()
	var t := Tour.new()
	t.main = main
	t.drive = drive
	t.tree = tree
	t.scroll = true
	await t.go()
	check(t.label == "end", "the tour came to its end: %s" % t.label)
	var asked: Dictionary = Ink.asked
	Ink.asked = null
	check(asked.size() > 40, "much was written: %d kinds of type" % asked.size())
	var signs := 0
	for k: Array in asked:
		if not k[0] is Font:
			continue
		var name_: String = (k[0] as Font).get_font_name() + " " + (k[0] as Font).get_font_style_name()
		if not made.has(k):
			check(false, "%s %d%s: '%s' was never made ready" % [name_, k[1], " with a shade" if k[2] else "", "".join(asked[k].keys()).left(60)])
			continue
		var lack: Array = asked[k].keys().filter(func(x): return not made[k].has(x))
		signs += asked[k].size()
		check(lack.is_empty(), "%s %d%s: not made ready: '%s'" % [name_, k[1], " with a shade" if k[2] else "", "".join(lack)])
	info["kinds"] = asked.size()
	info["made"] = made.size()
	info["signs"] = signs


## It is done under the loading screen, and nothing of it is left when the title comes.
func test_it_leaves_nothing_behind() -> void:
	var under := {"pages": {}, "uncovered": 0, "hud": 0, "watch": 0, "size": Vector2.ZERO, "alpha": 0.0, "layer": 0}
	var look := func() -> void:
		if main.get("warm") == null or main.warm.over:
			return
		(under.pages as Dictionary)[main.screens.page] = true
		if not main.warm.covers() or not main.warm._cover.is_visible_in_tree():
			under.uncovered += 1
		under.size = main.warm._cover.size
		under.alpha = main.warm._cover.modulate.a
		under.layer = main.warm.layer
		under.hud += int(main.hud.visible)
		under.watch += int(main.watch.visible)
	await _game("lot", look)
	check(main.mode == "title" and main.screens.page == "title", "the title: %s, %s" % [main.mode, main.screens.page])
	for p: String in ["title", "howto", "pause", "result", "settings", "keys", "credits", "place"]:
		check((under.pages as Dictionary).has(p), "%s was opened: %s" % [p, str(under.pages.keys())])
	check(under.uncovered == 0, "always covered: %d pictures" % under.uncovered)
	check(under.hud > 4 and under.watch > 4, "what stands on the screen in a run and in a replay was there: %d, %d" % [under.hud, under.watch])
	check(not main.warm.covers(), "the cover is gone")
	check(under.size.x >= 1152.0 and under.size.y >= 648.0 and under.alpha == 1.0 and under.layer >= 100, "it was as large as the window, and before everything: %s" % str([under.size, under.alpha, under.layer]))
	check(Ink.asked == null, "nobody writes down what is asked for")
	var s: Screens = main.screens
	check(s.about.is_empty() and s.result.is_empty() and s.credits.is_empty() and s.last.get("pause", 0) == 0 and not s.place.visible and s.sel == 0 and not s.before_run, "no page has anything of it")
	check(s.items.size() == 7 and s.items[0].get("note", "") == "", "the title is a new player's: %s" % str(s.items[0]))
	var h: Hud = main.hud
	check(not h.visible and h.rows.is_empty() and h.out.is_empty() and h.fell.is_empty() and h.tell.is_empty() and h.notices.is_empty() and h.keys.is_empty() and h.extra.is_empty() and h.best == 0 and h.shown_total == 0.0 and h._live.is_empty() and h._places.is_empty() and not h.practice, "nor has the display")
	for k: String in h._pieces:
		check(not (h._pieces[k] as Piece).visible, "%s is not there" % k)
	check(not main.watch.visible and main.session.replay.clip.is_empty() and main.session.replay.items.is_empty() and not main.watch.alone, "nor the replay's")
	check(main.cut.darkness() == 0.0, "nothing is dark")
	check(not main.practice.ring.visible, "no chalk on the ground")
	check(main.coach.text == "" and main.coach.a == 0.0 and main.coach.known.is_empty(), "nobody has been taught anything: '%s'" % main.coach.text)
	check(int(main.scores.best) == 0 and main.scores.goals.is_empty() and main.session.score.total == 0 and not main.session.score.open, "nobody has skated")
	# and the first run begins as it should
	main.go("run")
	await _f(5)
	check(h.visible and (h._pieces["score"] as Piece).visible and not (h._pieces["out"] as Piece).visible and not (h._pieces["rows"] as Piece).visible, "a run begins with its score and nothing else")


## Whoever hammers on the keys while it loads has done nothing to the pages that are opened behind the loading screen.
func test_keys_while_it_loads() -> void:
	Bindings.install()
	Bindings.reset()
	var had := JSON.stringify(Bindings.save())
	var keys := ["s", "enter", "d", "esc", "x"]
	var modes := {}
	var sel := {}
	var n := [0]
	# (long pictures, as they are while it loads: a page takes no keys in its first eighth of a second)
	Engine.time_scale = 10.0
	await _game("lot", func() -> void:
		if main.get("warm") == null or main.warm.over:
			return
		n[0] += 1
		# (in every third picture: a page stands for two, and takes none in its first)
		var k: String = keys[(n[0] / 3) % keys.size()]
		if n[0] % 3 < 2:
			drive.send_key(k, n[0] % 3 == 0)
		modes[main.mode] = true
		if main.screens.sel != 0 or main.screens.waiting or main.screens.place.zone != 0 and main.screens.page != "place":
			sel[main.screens.page] = main.screens.sel)
	for k: String in keys:
		drive.send_key(k, false)
	Engine.time_scale = 1.0
	check(n[0] > 10 and modes.keys() == ["boot"], "while it loads: %d pictures, %s" % [n[0], str(modes.keys())])
	check(sel.is_empty(), "no page took a key: %s" % str(sel))
	check(JSON.stringify(Bindings.save()) == had, "nothing is bound otherwise")
	await _f(20)
	check(main.mode == "title" and main.screens.sel == 0, "the title as always: %s, %d" % [main.mode, main.screens.sel])


## A start is the first as long as nothing has been made ready on this Mac, with this engine, this game and this system; from then on it is not.
func test_which_start_is_the_first() -> void:
	check(Warm.is_first({}), "nothing is known of any")
	check(Warm.is_first({"ready": ""}) and Warm.is_first({"ready": Warm.stamp() + "x"}), "what was made ready was something else")
	check(not Warm.is_first({"ready": Warm.stamp()}), "what is here was made ready")
	check(Warm.stamp().contains(OS.get_version()) and Warm.stamp().length() > 12, "by system, engine and card: '%s'" % Warm.stamp())
	var said: Array = []
	await _game("lot", func() -> void:
		if main.get("screens") != null and main.screens != null:
			said.append(main.screens.first))
	check(not said.is_empty() and said.all(func(x): return not x), "where nothing is drawn nothing is said of it")
	check(not Warm.is_first(main.settings), "and when all is made ready that is kept: '%s'" % str(main.settings.get("ready", "")))


## The bar goes on all the while, never back, to its end.
func test_the_bar_goes_on() -> void:
	var at: Array = []
	var warm: Array = []
	await _game("lot", func() -> void:
		if main.get("screens") == null or main.screens == null:
			return
		at.append(main.screens.progress)
		if main.get("warm") != null and not main.warm.over:
			warm.append(main.screens.progress))
	check(at.size() > 20, "there was a bar: %d pictures" % at.size())
	for i in range(1, at.size()):
		check(at[i] >= at[i - 1] - 0.0001, "never back: %.3f after %.3f" % [at[i], at[i - 1]])
	var steps := {}
	for x: float in warm:
		steps[int(x * 260.0)] = true
	check(steps.size() >= 8, "it moves while things are made ready: %d places of %d pictures" % [steps.size(), warm.size()])
	var early := {}
	for x: float in warm.slice(0, warm.size() / 2):
		early[int(x * 260.0)] = true
	check(early.size() >= 4, "from the first on: %d places in the first half" % early.size())
	check(not at.is_empty() and at[-1] > 0.95, "to its end: %.2f" % (at[-1] if not at.is_empty() else 0.0))


## In a window of another size every sign is another picture: they are made again, a little in every picture, and nothing is opened for it.
func test_another_window() -> void:
	await _game()
	var w: Node = main.warm
	var kinds: int = w.made.size()
	check(kinds > 40 and w.left() == 0, "all is made: %d kinds, %d left" % [kinds, w.left()])
	var before: int = w.written
	check(before >= kinds, "each was written: %d of %d" % [before, kinds])
	w.window_changed()
	w.window_changed()
	await _f(3)
	check(w.left() == 0 and w.written == before, "not while somebody still drags at it")
	var most := 0
	var page: String = main.screens.page
	for i in 900:
		var had: int = w.written
		await _f(1)
		most = maxi(most, w.written - had)
		check(main.screens.page == page and w.over and not w.covers() and not main.hud.visible, "nothing is to be seen of it")
		if w.written > before and w.left() == 0:
			break
	check(w.written == before + kinds and w.left() == 0, "all of it again: %d and %d of %d, %d left" % [before, w.written - before, kinds, w.left()])
	check(w.made.size() == kinds and Ink.asked == null, "the same kinds: %d" % w.made.size())
	info["most_in_a_picture"] = most


## What the keys and buttons are called, what is played and whose it is, whatever it is bound to: in signs that are made ready.
func test_no_sign_is_forgotten() -> void:
	Ink.load_fonts()
	Bindings.install()
	var W := preload("res://src/ui/warm.gd")
	var words: Array = []
	for l: Array in Bindings.LIST:
		for pad: bool in [false, true]:
			words.append(Bindings.name_of(l[0], pad))
	for k in range(KEY_SPACE, KEY_ASCIITILDE):
		words.append(Bindings.key_name(k))
	words.append_array(Bindings.PAD.values())
	words.append_array(Bindings.PAD_PS.values())
	for r: Array in Screens.ROWS + Screens.MORE:
		for x: Variant in r:
			if x is String:
				words.append(x)
	for l: Array in Coach.LESSONS:
		words.append(Coach.words(l[2], false))
		words.append(Coach.words(l[2], true))
	var rd := Radio.new()
	holder.add_child(rd)
	for t: Dictionary in rd.tracks if rd.get("tracks") != null else []:
		words.append(String(t.get("title", "")) + String(t.get("artist", "")))
	var n := words.size()
	if FileAccess.file_exists("res://CREDITS.txt"):
		words.append(FileAccess.get_file_as_string("res://CREDITS.txt"))
	var lack := {}
	for w: String in words:
		for c in w:
			if not W.SIGNS.contains(c) and c != "\n" and c != "\t":
				lack[c] = w.left(40)
	check(n > 60, "words: %d" % n)
	check(lack.is_empty(), "signs nobody makes ready: %s" % str(lack))
	# and the fonts have them all
	for f: Font in [Ink.cond, Ink.reg, Ink.bold, Ink.tab]:
		for c: String in W.SIGNS:
			check(f.has_char(c.unicode_at(0)), "%s has no '%s'" % [f.get_font_name(), c])
