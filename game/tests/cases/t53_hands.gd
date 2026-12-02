extends TestCase
## Hands that are somewhere else than on the keys. A mouse works on every page: what it is over is what the cursor is on, a click is Enter, the
## other button is back, the wheel goes up and down; its arrow is seen while it is moved on a page and at no other time. And whoever goes to
## another program in the middle of a run, or whose gamepad goes, finds the run as he left it. Written before it.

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
	await _f(15)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.relative = Vector2(3, 2)
	tree.root.push_input(e, true)
	await _f(2)


func _press(p: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = which
		e.pressed = down
		tree.root.push_input(e, true)
		await _f(1)
	await _f(2)


## A page that has just been opened takes no clicks for a moment, as it takes no keys.
func _settle() -> void:
	await _f(22)


func _rect(i: int, do := "accept") -> Rect2:
	for h: Array in main.screens.hits:
		if int(h[1]) == i and String(h[2]) == do:
			return h[0]
	return Rect2()


## Every line of a list can be pointed at, each by itself, and that is where it is written.
func _whole(what: String, n: int) -> void:
	await _settle()
	var sc: Screens = main.screens
	for i in n:
		var r := _rect(i)
		check(r.size.x > 60.0 and r.size.y > 24.0, "%s: line %d can be pointed at: %s" % [what, i, str(r)])
		for j in range(i + 1, n):
			check(not r.grow(-1.0).intersects(_rect(j).grow(-1.0)), "%s: line %d is not line %d" % [what, i, j])
		await _move(r.get_center())
		check(sc.sel == i, "%s: the cursor is on line %d: %d" % [what, i, sc.sel])
		if failures.size() > 8:
			return


func test_every_line_of_a_list() -> void:
	await _game()
	await _whole("title", main.screens.items.size())
	main.go("run")
	await _f(30)
	main.go("pause")
	await _whole("pause", main.screens.items.size())
	main._on_chosen("settings")
	await _whole("settings", main.screens.items.size())
	main.screens.sel = main.screens.items.map(func(i): return i.id).find("keys")
	main._on_chosen("keys")
	await _whole("keys", Bindings.LIST.size() + 2)
	main._on_chosen("cancel")
	main._on_chosen("done")
	main._on_chosen("resume")
	await _f(5)
	main.go("result")
	await _f(60)
	await _whole("result", main.screens.items.size())


func test_a_click_is_enter() -> void:
	await _game()
	await _settle()
	var ids: Array = main.screens.items.map(func(i): return i.id)
	await _press(_rect(ids.find("place")).get_center())
	check(main.mode == "place", "a click on Goals and places opens it: %s" % main.mode)
	await _settle()
	await _press(Vector2(900, 60), MOUSE_BUTTON_RIGHT)
	check(main.mode == "title", "the other button is back: %s" % main.mode)
	await _settle()
	await _press(Vector2(1500, 300))
	check(main.mode == "title", "a click on nothing is nothing: %s" % main.mode)
	await _press(_rect(ids.find("run")).get_center())
	check(main.mode == "howto", "the run's card: %s" % main.mode)
	await _f(1)
	await _press(Vector2(900, 500))
	check(main.mode == "howto", "the second half of a double click does not start it")
	await _settle()
	await _press(Vector2(900, 500))
	check(main.mode == "run", "a click anywhere on the card starts the run: %s" % main.mode)
	await _f(20)
	await _press(Vector2(900, 500))
	await _press(Vector2(900, 500), MOUSE_BUTTON_RIGHT)
	check(main.mode == "run", "and in a run it does nothing: %s" % main.mode)
	main.go("pause")
	await _settle()
	ids = main.screens.items.map(func(i): return i.id)
	await _press(_rect(ids.find("controls")).get_center())
	check(main.mode == "howto", "(controls)")
	await _settle()
	await _press(Vector2(900, 500))
	check(main.mode == "pause", "a click on the controls goes back: %s" % main.mode)
	await _settle()
	await _press(Vector2(900, 500), MOUSE_BUTTON_RIGHT)
	check(main.mode == "run", "back from a pause is the run: %s" % main.mode)


func test_settings_by_mouse() -> void:
	await _game()
	main._on_chosen("settings")
	await _settle()
	var ids: Array = main.screens.items.map(func(i): return i.id)
	for id: String in ["music", "camera"]:
		var i := ids.find(id)
		var was: Variant = main.settings[id]
		await _move(_rect(i).get_center())
		await _press(_rect(i, "-").get_center())
		var less: Variant = main.settings[id]
		check(less != was, "%s: a click left of it: %s instead of %s" % [id, str(less), str(was)])
		await _press(_rect(i, "+").get_center())
		check(main.settings[id] == was, "%s: a click right of it: %s again" % [id, str(main.settings[id])])
		var v: Rect2 = _rect(i, "-").merge(_rect(i, "+"))
		check(v.has_point(Vector2(640, v.get_center().y)) and not _rect(i, "-").grow(-1.0).intersects(_rect(i, "+").grow(-1.0)), "%s: both round what it is: %s" % [id, str(v)])
	var k := ids.find("keys")
	await _press(_rect(k).get_center())
	check(main.mode == "keys", "keys: %s" % main.mode)
	await _settle()
	await _press(_rect(1).get_center())
	check(main.screens.waiting and main.screens.sel == 1, "a click on a line of the keys waits for the key")
	await _press(Vector2(300, 500), MOUSE_BUTTON_RIGHT)
	check(not main.screens.waiting and main.mode == "keys", "the other button leaves it as it is")
	await _settle()
	await _press(_rect(Bindings.LIST.size() + 1).get_center())
	check(main.mode == "settings", "Done is done: %s" % main.mode)
	await _settle()
	await _press(_rect(ids.find("done")).get_center())
	check(main.mode == "title", "and so is this: %s" % main.mode)


func test_the_wheel() -> void:
	await _game()
	main._on_chosen("credits")
	await _settle()
	var sc: Screens = main.screens
	for i in 5:
		await _press(Vector2(900, 500), MOUSE_BUTTON_WHEEL_DOWN)
	var down := sc.credits_scroll
	check(down > 100.0, "the wheel goes down the sources: %.0f" % down)
	await _press(Vector2(900, 500), MOUSE_BUTTON_WHEEL_UP)
	check(sc.credits_scroll < down, "and up: %.0f" % sc.credits_scroll)
	for i in 400:
		sc._wheel(1)
	var most := sc.credits_scroll
	sc._wheel(1)
	check(sc.credits_scroll == most and most > down, "and not beyond its end: %.0f" % most)
	await _press(Vector2(900, 500), MOUSE_BUTTON_RIGHT)
	check(main.mode == "title", "back: %s" % main.mode)
	await _settle()
	var was := sc.sel
	await _press(Vector2(1500, 300), MOUSE_BUTTON_WHEEL_DOWN)
	check(sc.sel == posmod(was + 1, sc.items.size()), "in a list it goes to the next line")


func test_goals_and_places_by_mouse() -> void:
	await _game()
	main._on_chosen("place")
	await _settle()
	var p: PlacePage = main.screens.place
	# the lot has no districts: one of its own
	p.atlas.zones = [{"id": "a", "name": "One", "min": Vector2(-20, -60), "max": Vector2(20, 0), "groups": [1, 2, 3, 4], "gaps": [], "spawns": [{"id": "Here", "pos": [0, 0, 0], "dir": [0, 0, -1], "speed": 4.0}]},
		{"id": "b", "name": "Two", "min": Vector2(-20, 0), "max": Vector2(20, 40), "groups": [5, 6], "gaps": [], "spawns": []}]
	p.atlas._area = {"a": PackedVector2Array(), "b": PackedVector2Array()}
	p.starts = true
	p.open("")
	await _f(4)
	for i in 3:
		var r: Rect2 = p.zone_rect(i)
		check(r.size.x > 100.0 and r.size.y > 24.0, "district %d can be pointed at: %s" % [i, str(r)])
		for j in range(i + 1, 3):
			check(not r.grow(-1.0).intersects(p.zone_rect(j).grow(-1.0)), "district %d is not %d" % [i, j])
		var was := p.zone
		await _move(r.get_center())
		check(p.zone == was and not p.inside, "the plan does not go along with the mouse: %d %d" % [was, p.zone])
		await _press(r.get_center())
		check(p.zone == i and not p.inside, "a click shows it: %d %d" % [i, p.zone])
	await _press(p.zone_rect(1).get_center())
	check(p.rows.size() > 4, "(rows: %d)" % p.rows.size())
	for i in p.rows.size():
		var r: Rect2 = p.row_rect(i)
		await _move(r.get_center())
		check(p.zone == 1 and p.inside and p.at == i, "row %d, %s: %d" % [i, p.rows[i].text, p.at])
	await _move(Vector2(1600, 1000))
	check(p.zone == 1 and p.inside, "over nothing it stays where it was")
	for i in p.rows.size():
		for j in range(i + 1, p.rows.size()):
			check(not p.row_rect(i).grow(-1.0).intersects(p.row_rect(j).grow(-1.0)), "row %d is not row %d: %s %s" % [i, j, str(p.row_rect(i)), str(p.row_rect(j))])
	await _press(Vector2(1600, 1000), MOUSE_BUTTON_RIGHT)
	check(main.mode == "title", "the other button is back: %s" % main.mode)
	main._on_chosen("place")
	p.starts = true
	p.open("a")
	await _settle()
	await _press(Vector2(1600, 600), MOUSE_BUTTON_WHEEL_DOWN)
	check(p.zone == 2, "the wheel goes through the districts: %d" % p.zone)
	await _press(p.zone_rect(1).get_center())
	var k: int = p.rows.map(func(r): return r.k).find("start")
	await _press(p.row_rect(0).get_center())
	check(main.mode == "place", "a click on a goal shows it and nothing else: %s" % main.mode)
	await _press(p.row_rect(k).get_center())
	check(main.mode == "run", "a click on a start begins a run there (from the title): %s" % main.mode)


func test_the_line_of_time() -> void:
	await _game()
	main.go("practice")
	await _f(60 * 5)
	main.go("pause")
	main._watch(main.session.replay.last_clip(4.0), "pause")
	await _f(40)
	var rp: Replay = main.session.replay
	var line: Rect2 = main.watch._time_rect()
	await _press(Vector2(900, 400))
	check(rp.paused, "a click stops it")
	await _press(Vector2(900, 400))
	check(not rp.paused, "and lets it go on")
	var at := Vector2(line.position.x + line.size.x * 0.75, line.get_center().y + 6.0)
	await _press(at)
	check(rp.paused and absf((rp.now - rp.t0) / (rp.t1 - rp.t0) - 0.75) < 0.01, "on the line of time it goes there: %.2f" % ((rp.now - rp.t0) / (rp.t1 - rp.t0)))
	var e := InputEventMouseButton.new()
	e.position = at
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	tree.root.push_input(e, true)
	await _f(1)
	var m := InputEventMouseMotion.new()
	m.position = Vector2(line.position.x + line.size.x * 0.25, 500)
	m.relative = Vector2(-300, 0)
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(m, true)
	await _f(2)
	check(absf((rp.now - rp.t0) / (rp.t1 - rp.t0) - 0.25) < 0.01, "and along it: %.2f" % ((rp.now - rp.t0) / (rp.t1 - rp.t0)))
	e = e.duplicate()
	e.pressed = false
	tree.root.push_input(e, true)
	await _f(1)
	await _move(Vector2(900, 300))
	check(absf((rp.now - rp.t0) / (rp.t1 - rp.t0) - 0.25) < 0.01 and main.mode == "watch" and rp.paused, "let go, it stays there")
	await _press(Vector2(900, 400), MOUSE_BUTTON_RIGHT)
	check(main.mode == "pause", "the other button is back: %s" % main.mode)


func test_the_arrow() -> void:
	await _game()
	var sc: Screens = main.screens
	await _f(60 * 4)
	check(not sc.arrow_seen(), "nobody has moved it: it is not seen")
	await _move(Vector2(1500, 300))
	check(sc.arrow_seen(), "moved, it is")
	drive.send_key("s", true)
	await _f(3)
	drive.send_key("s", false)
	await _f(2)
	check(not sc.arrow_seen(), "a key, and it is gone")
	await _move(Vector2(1510, 310))
	await _f(60 * 4)
	check(not sc.arrow_seen(), "left alone it goes")
	await _move(Vector2(1500, 300))
	main.go("run")
	await _f(3)
	check(not sc.arrow_seen(), "in a run it is never seen")
	await _move(Vector2(1300, 300))
	check(not sc.arrow_seen(), "not even when it is moved")


## Behind the loading screen every page is opened once: what the mouse does then is for none of them.
func test_not_while_it_loads() -> void:
	drive = tree.root.get_node_or_null("Drive")
	drive.opts["warm"] = "1"
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	var modes := {}
	var sel := {}
	for i in 6000:
		if main.mode == "title":
			break
		for p: Vector2 in [Vector2(300, 480), Vector2(640, 420), Vector2(300, 700)]:
			var e := InputEventMouseButton.new()
			e.position = p
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = i % 2 == 0
			tree.root.push_input(e, true)
		if main.get("screens") != null and main.screens != null:
			modes[main.mode] = true
			if main.screens.sel != 0:
				sel[main.screens.page] = main.screens.sel
		await tree.process_frame
	drive.opts.erase("warm")
	check(modes.keys() == ["boot"] and sel.is_empty(), "nothing is opened and nothing chosen: %s %s" % [str(modes.keys()), str(sel)])


# ---- gone ------------------------------------------------------------------------------------------------

func test_who_goes_to_another_program() -> void:
	await _game()
	main.waits = true
	main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(main.mode == "title", "at the title nothing has to wait: %s" % main.mode)
	for m: String in ["run", "practice"]:
		for n: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
			main.go(m)
			await _f(30)
			main._notification(n)
			await _f(3)
			check(main.mode == "pause" and not main.session.running and main.back_to == m, "%s: it waits: %s" % [m, main.mode])
			var left: float = main.session.score.time_left
			main._notification(n)
			await _f(60)
			check(main.mode == "pause" and main.session.score.time_left == left, "%s: and goes on waiting" % m)
			main._on_chosen("resume")
			await _f(3)
			check(main.mode == m and main.session.running, "%s: until he is back and carries on: %s" % [m, main.mode])
	main.waits = false
	main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(main.mode == "practice", "a game that is not played by hand does not wait: %s" % main.mode)


func test_a_line_that_is_seen_again_waits_too() -> void:
	await _game()
	main.waits = true
	main.go("practice")
	await _f(60 * 5)
	main.go("pause")
	main._watch(main.session.replay.last_clip(4.0), "pause")
	await _f(30)
	check(main.mode == "watch" and not main.session.replay.paused, "(it runs)")
	main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(main.session.replay.paused, "it stops where it was")
	main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(main.session.replay.paused, "and does not go on because he goes once more")


func test_a_gamepad_that_goes() -> void:
	await _game()
	main.waits = true
	main.go("run")
	await _f(20)
	Controls.last_device_pad = false
	main._on_pad(0, false)
	check(main.mode == "run", "who plays with the keys does not mind: %s" % main.mode)
	Controls.last_device_pad = true
	main._on_pad(0, true)
	check(main.mode == "run", "nor who gets one: %s" % main.mode)
	main._on_pad(0, false)
	await _f(3)
	check(main.mode == "pause", "who plays with it is waited for: %s" % main.mode)
