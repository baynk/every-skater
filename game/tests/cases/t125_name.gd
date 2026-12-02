extends TestCase
## The game is called Every Skater (Ryan, Nov 29), and the logo of Every is on it: the logo's own word and SKATER in the game's type, once on a screen, never stretched, in its own colour; and a splash that is a moment: the script
## E is written while wheels roll in, a pop, the cut to the place. It hides the loading and adds nothing to it, any key is taken, and it is seen once. Written before it.

const ASPECT := 1000.0 / 278.28
const WARM := Color8(0xff, 0xfe, 0xfb)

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


func _game(hold := 0, splash := false) -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	main.set("hold_title", hold)
	main.set("splash_for_test", splash)
	holder.add_child(main)


func _title(most := 1500) -> int:
	for i in most:
		if main.mode == "title":
			return i
		await tree.process_frame
	return -1


func _written() -> Array:
	Ink.spy = []
	main.screens.redraw_all()
	if main.get("splash") != null and is_instance_valid(main.splash):
		main.splash.redraw_all()
	await _f(2)
	var w: Array = []
	for x: Array in (Ink.spy as Array).filter(func(x): return x[2] > 0.3):
		# (what moves is drawn more than once)
		if not w.any(func(y): return y[0] == x[0] and y[1] == x[1]):
			w.append(x)
	Ink.spy = null
	return w


## The logo's word and the other one, in one line: [the logo, the word], or [].
func _lockup(w: Array) -> Array:
	var e := w.filter(func(x): return x[0] == "EVERY" and x[6] == null)
	var s := w.filter(func(x): return x[0] == "SKATER")
	return [e, s]


func _page_ok(w: Array, page: String, size: Vector2) -> void:
	var l := _lockup(w)
	check(l[0].size() == 1 and l[1].size() == 1, "%s: the name once: %s" % [page, str(w.map(func(x): return x[0]).slice(0, 40))])
	if l[0].size() != 1 or l[1].size() != 1:
		return
	var e: Rect2 = l[0][0][1]
	var s: Rect2 = l[1][0][1]
	check(absf(e.size.x / e.size.y - ASPECT) < 0.02, "%s: not stretched: %s" % [page, str(e.size)])
	check((l[0][0][4] as Color).is_equal_approx(WARM) or (l[0][0][4] as Color).is_equal_approx(Color.WHITE), "%s: in its own colour: %s" % [page, str(l[0][0][4])])
	check(s.position.x > e.end.x and s.position.x - e.end.x < e.size.y * 0.6, "%s: side by side: %s %s" % [page, str(e), str(s)])
	# (its capitals stand on the line of the word and are as high)
	var base := e.position.y + e.size.y * (221.06 / 278.28)
	var cap := e.size.y * (192.75 / 278.28)
	var sb := s.position.y + float(l[1][0][3]) * 0.0
	check(absf(cap - float(l[1][0][3]) * 0.6904) < cap * 0.04, "%s: as high as the word: %.1f, %.1f" % [page, cap, float(l[1][0][3]) * 0.6904])
	check(Rect2(Vector2.ZERO, size).encloses(e.merge(s)), "%s: inside: %s" % [page, str(e.merge(s))])
	for x: Array in w:
		if x == l[0][0] or x == l[1][0]:
			continue
		check(not (x[1] as Rect2).grow(-3.0).intersects(e.grow(-2.0)) and not (x[1] as Rect2).grow(-3.0).intersects(s), "%s: '%s' lies on it" % [page, x[0]])


# ---- the name --------------------------------------------------------------------------------------------

func test_what_it_is_called() -> void:
	check(String(ProjectSettings.get_setting("application/config/name")) == "Every Skater", "the program and its window: %s" % ProjectSettings.get_setting("application/config/name"))
	check(Ink.game_name() == ["EVERY", "SKATER"], "as it is written: %s" % str(Ink.game_name()))
	for f: String in ["res://src/ui/screens.gd", "res://src/main.gd", "res://src/ui/hud.gd", "res://src/ui/options.gd", "res://src/ui/place_page.gd", "res://src/ui/warm.gd", "res://src/ui/splash.gd"]:
		check(not FileAccess.get_file_as_string(f).contains("TAILRACE"), "the old name is not in %s" % f)


## Once on the title (large), the pause, the end of a run and the sources (small); on no other page, and not while he skates.
func test_the_name_is_on_the_screens() -> void:
	await _game()
	await _title()
	await _f(20)
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1920, 1247)]:
		main.screens.size = size
		await _f(3)
		_page_ok(await _written(), "title %s" % size, size)
		var big: Array = _lockup(await _written())[0]
		check(not big.is_empty() and (big[0][1] as Rect2).size.x > 400.0, "large on the title: %s" % str(big))
		main._on_chosen("credits")
		await _f(20)
		_page_ok(await _written(), "sources", size)
		main._back()
		await _f(20)
		main.go("run")
		await _f(30)
		check(_lockup(await _written())[0].is_empty(), "not while he skates")
		main.go("pause")
		await _f(20)
		_page_ok(await _written(), "pause", size)
		main._resume()
		await _f(5)
		main._finish_run()
		main.screens.open("result", []) if main.mode == "result" else main.go("result")
		await _f(40)
		_page_ok(await _written(), "the end of a run", size)
		main.go("title")
		await _f(20)


# ---- the splash ------------------------------------------------------------------------------------------

const Splash := "res://src/ui/splash.gd"


## It is four seconds at the most, and in the first picture of it, as in the engine's own before it, the letters stand there without the one that is written.
func test_how_long_it_is_and_how_it_begins() -> void:
	var G: GDScript = load(Splash)
	var c := G.get_script_constant_map()
	check(float(c.LONG) <= 4.0 and float(c.POP) < float(c.LONG) and float(c.STROKE_TO) < float(c.POP) and float(c.STROKE_FROM) >= 0.1, "its times: %s" % str(c))
	check(ResourceLoader.exists(c.FILM), "its film is there")
	check(bool(ProjectSettings.get_setting("application/boot_splash/show_image")), "the engine shows ours")
	var boot := String(ProjectSettings.get_setting("application/boot_splash/image"))
	check(boot.begins_with("res://") and FileAccess.file_exists(boot), "it is there: '%s'" % boot)
	check((ProjectSettings.get_setting("application/boot_splash/bg_color") as Color).is_equal_approx(Color(Ink.DARK, 1.0)), "on the splash's first colour: %s" % str(ProjectSettings.get_setting("application/boot_splash/bg_color")))
	# the same picture: what the splash draws first lies where the engine's lies
	var img := Image.load_from_file(ProjectSettings.globalize_path(boot)) if FileAccess.file_exists(boot) else Image.create(4, 4, false, Image.FORMAT_RGB8)
	check(img.get_size() == Vector2i(1920, 1080), "as large as the picture is made for: %s" % str(img.get_size()))
	var ink := Rect2i()
	var warm := 0
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			if img.get_pixel(x, y).get_luminance() > 0.5:
				warm += 1
				ink = Rect2i(x, y, 1, 1) if ink.size == Vector2i.ZERO else ink.expand(Vector2i(x, y))
	var r: Rect2 = G.call("logo_rect", Vector2(1920, 1080))
	check(warm > 200 and absf(ink.position.x - r.position.x) < 8.0 and absf(ink.end.x - r.end.x) < 8.0, "the letters: %s of %s" % [str(ink), str(r)])


## Everything of it: the E is written, then the pop and the cut; in every picture there is something to be seen that is not black from the cut on; it ends by itself.
func test_it_goes_by_itself() -> void:
	await _game(500, true)
	var s: Node = main.splash
	check(s != null, "it is there from the first picture")
	if s == null:
		return
	var t := 0.0
	var was := -1.0
	var pop := -1.0
	var rolled := -1.0
	var over := -1.0
	for i in 400:
		await tree.process_frame
		t += 1.0 / 60.0
		if not is_instance_valid(main.splash) or main.splash == null or pop >= 0.0 and s._film_gone:
			over = t
			break
		check(float(s.far) >= was - 1e-6, "what is written stays written: %.2f after %.2f" % [s.far, was])
		was = s.far
		if rolled < 0.0 and s.told.has("roll"):
			rolled = t
		if pop < 0.0 and s.told.has("pop"):
			pop = t
			check(float(s.far) >= 0.999, "all of it is written before the cut: %.2f" % s.far)
			check(s.shows_place(), "in the picture of the pop the place is there")
		if pop >= 0.0:
			check(s.shows_place() or main.mode == "title", "%.2f: no black picture after the cut" % t)
	check(rolled >= 0.0 and rolled < 0.6, "wheels roll in from %.2f s on" % rolled)
	check(pop > rolled and pop < 3.2, "the pop: %.2f s" % pop)
	check(over > 0.0 and over <= float((load(Splash) as GDScript).get_script_constant_map().LONG) + 0.3, "over by itself after %.2f s" % over)


## It adds nothing to the loading: the title comes in the same picture with it and without it, whenever that is.
func test_it_adds_nothing() -> void:
	var at: Array = []
	for with: bool in [false, true, false, true]:
		await _game(0, with)
		at.append(await _title())
		await _f(3)
		if with:
			check(main.splash == null or not is_instance_valid(main.splash) or main.splash.under_the_words(), "the title's words are over it as soon as they are there")
			_page_ok(await _written(), "title", main.screens.size)
		main.queue_free()
		await _f(3)
	info["pictures until the title, without and with"] = at
	check(at[0] >= 0 and absi(at[1] - at[0]) <= 1 and absi(at[3] - at[2]) <= 1, "as many pictures: %s" % str(at))


## Any key, any button of a pad, any click ends it at once, and what is there then can be used.
func test_any_key_ends_it() -> void:
	for how: String in ["key", "pad", "mouse"]:
		await _game(90, true)
		await _f(30)
		var s: Node = main.splash
		check(s != null and not s.told.has("pop"), "%s: (it is in its first part)" % how)
		var e: InputEvent = InputEventKey.new()
		if how == "key":
			(e as InputEventKey).keycode = KEY_X
			(e as InputEventKey).physical_keycode = KEY_X
			(e as InputEventKey).pressed = true
		elif how == "pad":
			e = InputEventJoypadButton.new()
			(e as InputEventJoypadButton).button_index = JOY_BUTTON_X
			(e as InputEventJoypadButton).pressed = true
		else:
			e = InputEventMouseButton.new()
			(e as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
			(e as InputEventMouseButton).pressed = true
		Input.parse_input_event(e)
		await _f(3)
		check(main.splash == null or not is_instance_valid(main.splash) or main.splash.skipped, "%s: skipped" % how)
		check(await _title() >= 0, "%s: the title comes" % how)
		main.queue_free()
		await _f(3)


## It is never seen again: not when somebody comes back to the title, nor where pictures are counted, nor where no picture is drawn.
func test_it_is_seen_once() -> void:
	await _game(0, true)
	await _title()
	for i in 400:
		if main.splash == null or not is_instance_valid(main.splash):
			break
		await tree.process_frame
	check(main.splash == null or not is_instance_valid(main.splash), "it is over")
	main.go("run")
	await _f(30)
	main.go("title")
	await _f(30)
	check(main.splash == null or not is_instance_valid(main.splash), "back at the title: none")
	main.queue_free()
	await _f(3)
	await _game(0, false)
	await _f(5)
	check(main.splash == null, "where nothing is drawn there is none")


## Its picture is cut to any window: nothing of it is stretched, all of the window is covered; the name stands where the title has it, in windows of every shape.
func test_every_window() -> void:
	var G: GDScript = load(Splash)
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(1440, 1080), Vector2(2520, 1080), Vector2(3413, 1080)]:
		var c: Rect2 = G.call("cover", Vector2(1920, 1200), size)
		check(absf(c.size.x / c.size.y - 1.6) < 0.001, "%s: not stretched: %s" % [str(size), str(c)])
		check(c.position.x <= 0.01 and c.position.y <= 0.01 and c.end.x >= size.x - 0.01 and c.end.y >= size.y - 0.01, "%s: all of it: %s" % [str(size), str(c)])
		var l: Rect2 = G.call("logo_rect", size)
		check(absf(l.size.x / l.size.y - ASPECT) < 0.01 and Rect2(Vector2.ZERO, size).grow(-60.0).encloses(l), "%s: the logo: %s" % [str(size), str(l)])
		check(absf(l.get_center().x - size.x * 0.5) < 1.0 and absf(l.get_center().y - size.y * 0.5) < 1.0, "in the middle")


## Who has set the camera steady wants little movement: the word stands there whole, and the picture of the place instead of the film.
func test_little_movement() -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	main.set("hold_title", 400)
	main.set("splash_for_test", true)
	(main.get("settings") as Dictionary)["sway"] = "Steady"
	holder.add_child(main)
	await _f(3)
	var s: Node = main.splash
	check(main.settings.sway == "Steady", "(it is set)")
	check(s != null and float(s.far) >= 1.0, "nothing is written: %s" % str(s.far if s != null else -1))
	for i in 160:
		await tree.process_frame
		if s.told.has("pop"):
			break
	check(s.told.has("pop") and s.shows_place() and (s._film == null or not s._film.visible), "a picture, and no film")
