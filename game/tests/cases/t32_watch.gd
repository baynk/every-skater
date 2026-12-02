extends TestCase
## Watching a line, by its keys: from its first trick, stopped, slowed, stepped, gone through, from the top, from another camera, and
## back where one came from. The best one and the best of the lost from the result page, the last seconds from the pause.
## Runs the game itself (headless, on the lot). Written before the view.

var main: Node
var drive: Node


func _game() -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	await _until("title", 1500)
	await _f(10)


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _until(m: String, most: int) -> bool:
	for i in most:
		if main.mode == m:
			return true
		await tree.process_frame
	return false


func _tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await _f(hold)
	drive.send_key(k, false)
	await _f(3)


func _bot(inp: SimInput, _dt: float) -> void:
	var t: float = main.session.ticks / 120.0 - 0.8
	var k := fmod(t, 3.1)
	inp.clear()
	if t < 0.0:
		return
	inp.pop = k > 0.4 and k < 0.8
	inp.flip = k > 0.86 and k < 1.0
	inp.lock = k > 1.0 and k < 1.9
	if main.session.sim.state == SkaterSim.S.BAIL:
		# (once he makes haste, the second time he is put on his board)
		inp.clear()
		inp.pop = int(main.session.sim.bail_t * 4.0) % 2 == 1


## A run with a line that is banked and one that is lost: both for certain, whatever falls the simulation of the day has (on m30's he fell in the first of them by himself, and
## there was none that was banked).
func _run_it() -> void:
	main.go("run")
	main.session.ext = _bot
	main.test_clock(16.0)
	var fell := false
	for i in 60 * 25:
		await tree.process_frame
		var sc: LineScore = main.session.score
		if sc.lines.is_empty():
			if sc.open and sc.items.size() >= 1 and main.session.sim.state == SkaterSim.S.RIDE:
				main.test_bank()
		elif not fell and sc.open and sc.items.size() >= 1:
			fell = true
			main.test_bail()
		if main.mode != "run":
			break
	main.session.ext = Callable()
	await _until("result", 60 * 10)
	await _f(20)


## The cursor to an entry of the list, and taken.
func _choose(id: String) -> void:
	var at: int = main.screens.items.map(func(i): return i.id).find(id)
	check(at >= 0, "'%s' is in the list: %s" % [id, str(main.screens.items.map(func(i): return i.id))])
	if at < 0:
		return
	while main.screens.sel != at:
		await _tap("s")
	await _f(10)
	await _tap("enter")
	await _f(4)


func test_the_best_line_and_the_lost_one() -> void:
	await _game()
	await _run_it()
	check(main.mode == "result", "the run is over: %s" % main.mode)
	var rp: Replay = main.session.replay
	var L: Array = main.session.run_log.lines
	check(not main.session.run_log.best().is_empty() and not main.session.run_log.best_lost().is_empty(), "a line was banked and one lost: %s" % str(L.map(func(l): return [l.value, l.lost])))
	check(rp.on and rp.clip.kind == "best", "the best line goes round behind the page")
	await _f(90)
	await _choose("watch")
	check(main.mode == "watch", "it can be watched: %s" % main.mode)
	check(rp.on and rp.now - rp.t0 < 0.5, "from its beginning: %.2f s in" % (rp.now - rp.t0))
	# stop
	await _f(40)
	await _tap("space")
	var t: float = rp.now
	await _f(20)
	check(rp.paused and rp.now == t, "space stops it")
	await _tap("d", 2)
	check(rp.now > t and rp.now - t < 0.06, "a tap to the right: a picture on (%.3f)" % (rp.now - t))
	await _tap("a", 2)
	near(rp.now, t, 0.001, "to the left: back")
	drive.send_key("d", true)
	await _f(60)
	drive.send_key("d", false)
	check(rp.now > t + 0.5, "held: through it (%.2f s)" % (rp.now - t))
	await _f(2)
	await _tap("space")
	check(not rp.paused, "space lets it go on")
	# slow
	await _tap("s")
	check(rp.speed == 1, "down: half speed")
	await _tap("s")
	check(rp.speed == 2, "down: a quarter")
	await _tap("w")
	await _tap("w")
	check(rp.speed == 0, "up: as it was")
	# camera
	var was := rp.camera_name()
	await _tap("v")
	check(rp.camera_name() != was, "V: another camera (%s)" % rp.camera_name())
	# from the top
	await _f(30)
	await _tap("r")
	check(rp.now - rp.t0 < 0.3, "R: from the top (%.2f)" % (rp.now - rp.t0))
	# the keys are shown, go, and come back
	check(main.watch.hints_shown() > 0.9, "the keys are shown")
	await _f(60 * 6)
	check(main.watch.hints_shown() < 0.1, "and go by themselves (%.2f)" % main.watch.hints_shown())
	await _tap("v")
	check(main.watch.hints_shown() > 0.9, "any key brings them back")
	await _tap("esc")
	await _f(10)
	check(main.mode == "result" and rp.on and rp.camera == 0, "Esc goes back to the page, and the line goes round behind it")
	check(main.screens.items[main.screens.sel].id == "watch", "the cursor where it was")
	# the one that got away
	await _choose("lost")
	check(main.mode == "watch" and rp.clip.kind == "lost", "the lost line can be watched: %s" % rp.clip.get("kind", ""))
	var d := false
	for i in 60 * 20:
		await tree.process_frame
		if main.session.film.down:
			d = true
			break
	check(d, "down to the fall")
	await _tap("esc")
	await _f(10)
	check(main.mode == "result" and rp.clip.kind == "best", "back to the page with the best line")
	main.go("run")
	await _f(10)
	check(not rp.on and tree.root.get_camera_3d() == main.session.cam and main.session.sim != main.session.film.ghost, "a new run is a new run")


func test_the_last_seconds_from_the_pause() -> void:
	await _game()
	main.go("run")
	main.session.ext = _bot
	await _f(60 * 5)
	main.session.ext = Callable()
	await _tap("esc")
	check(main.mode == "pause", "paused: %s" % main.mode)
	var clock: float = main.session.score.time_left
	var state := str(main.session.sim.save())
	await _choose("last")
	check(main.mode == "watch" and main.session.replay.clip.kind == "last", "the last seconds: %s" % main.mode)
	await _f(90)
	await _tap("s")
	await _f(30)
	await _tap("esc")
	await _f(8)
	check(main.mode == "pause" and main.screens.items[main.screens.sel].id == "last", "back to the pause, the cursor where it was: %s" % main.mode)
	check(not main.session.replay.on and str(main.session.sim.save()) == state and main.session.score.time_left == clock, "nothing has happened meanwhile")
	await _tap("esc")
	await _f(30)
	check(main.mode == "run" and main.session.score.time_left < clock - 0.2, "and it goes on")


func test_nothing_to_see_is_not_offered() -> void:
	await _game()
	main.go("run")
	main.test_clock(0.4)
	await _until("result", 600)
	await _f(10)
	var ids: Array = main.screens.items.map(func(i): return i.id)
	check(not ids.has("watch") and not ids.has("lost"), "no line, nothing to watch: %s" % str(ids))


## The film of a run is open, and goes: the last seconds of it, from the pause.
func _watching() -> Replay:
	await _game()
	main.go("run")
	main.session.ext = _bot
	await _f(60 * 5)
	main.session.ext = Callable()
	await _tap("esc")
	await _choose("last")
	await _f(30)
	return main.session.replay


func _count_of(cat: String) -> int:
	return main.session.sound.played.filter(func(p): return String(p.cat) == cat).size()


## Held while it runs, A goes back from the first picture on, and what happens there does not happen again for every picture.
func test_by_hand_while_it_runs() -> void:
	var rp: Replay = await _watching()
	var pops: Array = main.session.film.events.filter(func(e): return e[1] == "e" and e[2].e == "pop" and e[0] > rp.t0 + 0.6)
	check(pops.size() >= 1, "he jumps in it")
	if pops.is_empty():
		return
	var at: float = pops[0][0]
	for hold in [3, 18, 30]:
		rp.seek(at - 0.2)
		for i in 60:
			await tree.process_frame
			if rp.now >= at:
				break
		main.session.sound.played.clear()
		var t: float = rp.now
		drive.send_key("a", true)
		await _f(hold)
		drive.send_key("a", false)
		var gone: float = rp.now - t
		check(gone < -0.015 * minf(hold - 1, 18), "held for %d pictures it has gone back %.3f s" % [hold, -gone])
		check(gone > -0.12 * hold, "and not too far: %.3f s" % -gone)
		check(_count_of("flick") + _count_of("pop_concrete") == 0, "held for %d pictures: nothing is heard of it: %s" % [hold, str(main.session.sound.played.map(func(p): return p.cat))])
		await _f(1)
	# let go, it runs on
	var b: float = rp.now
	await _f(20)
	check(rp.now > b + 0.25, "let go, it runs on: %.3f s" % (rp.now - b))
	# and on, by hand
	rp.seek(rp.t0 + 0.5)
	drive.send_key("d", true)
	await _f(18)
	drive.send_key("d", false)
	check(rp.now - rp.t0 > 0.5 + 0.2 and rp.now - rp.t0 < 0.5 + 0.6, "D for 18 pictures: %.3f s on" % (rp.now - rp.t0 - 0.5))
	await _f(3)
	# a key that is down as the page is left holds nothing up
	drive.send_key("a", true)
	await _f(4)
	main._leave_watch()
	drive.send_key("a", false)
	await _f(4)
	check(not rp.by_hand, "nobody holds it any more")


func _written() -> Array:
	Ink.spy = []
	main.watch.redraw_all()
	await tree.process_frame
	await tree.process_frame
	var out: Array = Ink.spy
	Ink.spy = null
	return out.filter(func(w): return w[2] > 0.05).map(func(w): return String(w[0]))


func test_the_line_of_keys_says_what_is() -> void:
	var rp: Replay = await _watching()
	var last := ""
	var all: Array = await _all_cameras(rp)
	check(all.size() >= 3, "there are several cameras: %d" % all.size())
	for w: Array in all:
		check(w[1].has("camera: " + String(w[0])), "the camera is '%s': %s" % [w[0], str(w[1])])
		check(w[1].has("round him") == (w[0] == "round him"), "'round him' is offered where it can be done: %s" % str(w[1]))
		check(w[0] != last, "another one")
		last = w[0]


## V, and what is drawn because of it.
func _all_cameras(rp: Replay) -> Array:
	var out: Array = []
	for i in rp.CAMERAS.size():
		Ink.spy = []
		await _tap("v")
		await _f(2)
		var w: Array = Ink.spy
		Ink.spy = null
		out.append([rp.camera_name().to_lower(), w.map(func(x): return String(x[0]))])
	return out


func test_one_is_one() -> void:
	check(WatchView.counted(1, 1) == "1 trick, 1 obstacle", WatchView.counted(1, 1))
	check(WatchView.counted(3, 4) == "3 tricks, 4 obstacles", WatchView.counted(3, 4))
	check(WatchView.counted(0, 1) == "1 obstacle", WatchView.counted(0, 1))
	check(WatchView.counted(2, 0) == "2 tricks", WatchView.counted(2, 0))
	check(WatchView.counted(0, 0) == "", "'%s'" % WatchView.counted(0, 0))
	check(Replay.last_name(0.6) == "The last second" and Replay.last_name(1.4) == "The last second" and Replay.last_name(19.8) == "The last 20 seconds", "%s, %s" % [Replay.last_name(0.6), Replay.last_name(19.8)])
	# one that is lost in its first grind
	await _game()
	main.go("run")
	await _f(60)
	var sc: LineScore = main.session.score
	sc.on_event({"e": "lock", "type": "5050", "fs": false, "group": 1, "pos": main.session.sim.pos, "t": 0.0})
	sc.grind.len = 4.0
	sc.grind.dur = 0.8
	main.session.sim.grind_len = 4.0
	main.session.sim.grind_t = 0.8
	await _f(10)
	main.test_bail()
	await _f(100)
	var l: Dictionary = main.session.run_log.best_lost()
	check(not l.is_empty() and l.items.is_empty() and l.spots.size() == 1, "lost in its first grind: %s" % str(l))
	main.go("pause")
	main._watch(main.session.replay.lost_clip(), "pause")
	await _f(4)
	var w := await _written()
	check(w.has("1 obstacle") and not w.any(func(x): return x.contains("0 trick") or x.contains("1 obstacles") or x.contains("1 tricks")), "'1 obstacle': %s" % str(w))


## A piece that cannot be seen changes nothing.
func test_nothing_to_start_changes_nothing() -> void:
	await _game()
	await _run_it()
	var rp: Replay = main.session.replay
	check(main.mode == "result" and rp.on and rp.aside_to == 1.0, "the line goes round beside the page")
	main._watch({}, "result")
	check(main.mode == "result" and rp.on and rp.aside_to == 1.0, "and still does: %s %.1f" % [main.mode, rp.aside_to])


## However long the page with the results stands there, the one that was lost can be watched.
func test_the_page_may_stand_there_for_long() -> void:
	await _game()
	main.go("run")
	main.session.ext = _bot
	main.test_clock(9.0)
	var fell := false
	for i in 60 * 14:
		await tree.process_frame
		var sc: LineScore = main.session.score
		if not fell and sc.open and sc.items.size() >= 1:
			fell = true
			main.test_bail()
			main.session.ext = Callable()
		if main.mode == "result":
			break
	check(main.mode == "result" and not main.session.replay.on, "a page with no banked line behind it: %s" % main.mode)
	var k: int = main.session.film.size()
	await _f(60)
	main.session.film.note({"e": "land"})
	check(main.session.film.size() == k and main.session.film._due.is_empty(), "nothing more is filmed: %d, %d, and %d waiting" % [k, main.session.film.size(), main.session.film._due.size()])
	await _choose("lost")
	check(main.mode == "watch" and main.session.replay.on, "it can be watched: %s" % main.mode)
