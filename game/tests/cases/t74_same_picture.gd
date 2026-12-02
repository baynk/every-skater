extends TestCase
## A piece of the screen can be asked to be drawn again in the very picture in which what it draws is given up: another device has been taken
## up, or the window is another size, and in the same picture the next run begins. (Found Nov 27: the released app ended with a segmentation
## fault when "Again" was chosen with another device than the run was played with; WatchView drew from a clip that had just been cleared.)
## An error anywhere fails the test. Written before the cure.

var main: Node
var drive: Node
var n := 0


func finish() -> void:
	Controls.last_device_pad = false
	if drive != null:
		drive.opts.erase("tapes")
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


func _bot(inp: SimInput, _dt: float) -> void:
	n += 1
	var k := fmod(n / 120.0, 3.1)
	inp.clear()
	inp.pop = k > 0.4 and k < 0.8
	inp.flip = k > 0.86 and k < 1.0
	inp.lock = k > 1.0 and k < 1.9


## A run of some seconds that is over, with a line behind its page.
func _result() -> bool:
	n = 0
	main.go("run")
	main.session.ext = _bot
	main.test_clock(9.0)
	for i in 60 * 16:
		await tree.process_frame
		if main.mode == "result":
			break
	main.session.ext = Callable()
	await _f(40)
	return main.mode == "result" and main.session.replay.on


## What asks for everything to be drawn again: another device; another window.
func _again(how: String) -> void:
	if how == "device":
		Controls.last_device_pad = not Controls.last_device_pad
		main.watch.tick()
		main.screens.tick(0.0)
	else:
		for c: Control in [main.watch, main.hud, main.screens]:
			c.redraw_all()


## From the page of a run that is over, and from what is watched, everywhere it leads to.
func test_the_next_thing_begins_in_that_picture() -> void:
	await _game()
	check(await _result(), "a run is over, its best line goes round behind the page: %s" % main.mode)
	for how: String in ["device", "window"]:
		for to: String in ["run", "practice", "title"]:
			if main.mode != "result":
				check(await _result(), "a run is over")
			_again(how)
			main._on_chosen(to)
			_again(how)
			await _f(4)
			check(main.mode == to, "%s: %s" % [how, main.mode])
		# a line that is watched: back to the page, and from a pause
		check(await _result(), "a run is over")
		main._on_chosen("watch")
		await _f(20)
		check(main.mode == "watch", "watched: %s" % main.mode)
		_again(how)
		main._on_chosen("cancel")
		_again(how)
		await _f(4)
		main._on_chosen("run")
		_again(how)
		await _f(60)
		main.go("pause")
		await _f(12)
		main._on_chosen("last")
		await _f(20)
		check(main.mode == "watch", "the last seconds: %s" % main.mode)
		_again(how)
		main._on_chosen("cancel")
		_again(how)
		main._on_chosen("restart")
		_again(how)
		await _f(4)
		main.go("title")
		await _f(4)


## Everything the display and what is seen again can show is there, and all of what they show it from is given up before it is drawn.
func test_everything_is_given_up_before_it_is_drawn() -> void:
	await _game()
	for k in [1, 2]:
		main.hud.sample(k)
		await _f(2)
		main.hud.redraw_all()
		main.hud.notices = []
		main.hud.out = {}
		main.hud._live = {}
		main.hud._places = []
		main.hud.rows = []
		main.hud.fell = {}
		main.hud.tell = {}
		main.hud.keys = []
		main.hud.extra = []
		var now: Dictionary = main.radio.now
		main.radio.now = {}
		await _f(2)
		main.hud.redraw_all()
		var c: Coach = main.hud.coach
		main.hud.coach = null
		await _f(2)
		main.hud.coach = c
		main.radio.now = now
	main.hud.sample(0)
	main.watch.sample(true)
	await _f(2)
	main.watch.redraw_all()
	main.session.replay.clip = {}
	main.session.replay.items = []
	await _f(2)
	main.watch.redraw_all()
	await _f(2)
	main.watch.sample(false)
	var s: Screens = main.screens
	for p: Array in [["title", main.title_items()], ["pause", main.pause_items()], ["result", []], ["settings", main.settings_items()], ["keys", []], ["credits", []], ["howto", []], ["place", []]]:
		s.about = {"name": "x", "best": "y", "goals": [], "more": [], "count": ""}
		s.result = {"total": 5, "best_line": {"value": 5, "base": 5, "mult": 1, "items": []}, "lines": 1}
		s.open(p[0], p[1])
		s.sel = maxi(0, (p[1] as Array).size() - 1)
		await _f(2)
		s.redraw_all()
		s.items = []
		s.about = {}
		s.result = {}
		s.credits = []
		await _f(2)
	s.open("")


## --tapes=DIR: two runs of as many ticks are two runs.
func test_every_run_is_kept() -> void:
	await _game()
	var dir := OS.get_user_data_dir().path_join("tapes_test")
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	drive.opts["tapes"] = dir
	for i in 3:
		main.go("run")
		# (as many ticks in each, whatever the picture)
		while main.session.tape.size() < 3 * 300:
			main.session.step(1.0 / 120.0)
		main.session.running = false
		main.session.tape.resize(3 * 300)
	main.go("run")
	var kept := DirAccess.get_files_at(dir)
	check(kept.size() == 3, "three runs, three tapes: %s" % str(kept))
	# ... and one of them is not two
	while main.session.tape.size() < 3 * 300:
		main.session.step(1.0 / 120.0)
	main._keep_tape()
	main._keep_tape()
	check(DirAccess.get_files_at(dir).size() == 4, "once each: %s" % str(DirAccess.get_files_at(dir)))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
