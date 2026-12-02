extends RefCounted
## Two starts of the game, for tools/ui/second_start.py (second_start.gd begins it, once there is a game to be named): what somebody has done and set in the first (an "hour": a whole run from a tape, a line of
## many places in practice, goals, gaps, lessons, every setting, keys and buttons of his own), and all that is written anywhere about it, as it is
## shown. The second start only looks. What is not the same there was not kept.

var tree: SceneTree
var main: Node
var out := {}


func opt(k: String, d := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--" + k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func _f(n: int) -> void:
	for i in n:
		await tree.process_frame


func _until(f: Callable, most := 4000) -> bool:
	for i in most:
		if f.call():
			return true
		await tree.process_frame
	push_error("it did not come to that")
	return false


func go() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	tree.current_scene = main
	await _until(func(): return main.mode == "title")
	await _f(20)
	out.began = _records()
	match opt("do"):
		"hour":
			await _hour()
		"clear":
			main._on_chosen("settings")
			await _f(5)
			main._on_chosen("clear")
			main._on_chosen("clear")
			main._on_chosen("done")
			await _f(5)
		"crash":
			# in the middle of practice, a line banked, and nothing is said to anybody any more
			main.go("practice")
			await _f(60)
			_line([1, 2, 3, 5])
			await _f(10)
	out.shown = await _shown()
	out.records = _records()
	var f := FileAccess.open(opt("out"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " ", true))
	f.close()
	if opt("do") == "crash":
		OS.kill(OS.get_process_id())
		return
	# as it is closed by anybody
	f = null
	# (twenty seconds as the clock on the wall has them: the game leaves after 160 ms of those, and a fast Mac goes through twenty of the game's own in less)
	var t0 := Time.get_ticks_msec()
	tree.process_frame.connect(func() -> void:
		if Time.get_ticks_msec() - t0 > 20000:
			tree.quit(7))
	tree.root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)


func _line(groups: Array) -> void:
	var sc: LineScore = main.session.score
	for g: int in groups:
		sc.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": main.session.sim.pos, "t": 0.0})
		sc.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 9.0, "dur": 1.4, "group": g})
	sc.bank()
	main.session._tell()


func _hour() -> void:
	# everything that can be set, as it was not
	main._on_chosen("settings")
	await _f(5)
	for it: Dictionary in main.settings_items():
		if it.has("value"):
			for k in 2:
				main._on_chosen(String(it.id) + (":-" if Options.CHOICES.get(it.id, []).size() != 2 else ":+") if k == 0 or not Options.CHOICES.has(it.id) else "")
	main._on_chosen("done")
	await _f(5)
	# keys and buttons
	Bindings.set_key("pop", KEY_P)
	Bindings.set_key("turn_r", KEY_PAGEDOWN)
	main.settings.keys = Bindings.save()
	# where a run begins is another place than at first, and something has been done from it
	main._choose_start(4)
	main.scores.starts[String(main.start_at().id)] = {"run": 4321, "line": 1234, "spots": ["Guide Wall"]}
	main.scores.card = 1
	# a run from a tape
	main.go("run")
	main.play_tape(opt("played"))
	main.tape_wait = -1.0
	await _until(func(): return main.mode == "result", 60 * 140)
	out.run = main.session.score.total
	await _f(30)
	main._on_chosen("title")
	await _f(10)
	# practice: a line of places the tape was not at, a marker, lessons, the keys of the moment put away
	main.go("practice")
	await _f(60)
	var all: Array = main.session.atlas.groups.keys()
	var left: Array = all.filter(func(g): return not (main.scores.spots as Dictionary).has(str(g)) and (main.session.atlas.groups[g].edges as Array).size() > 0)
	for k in 6:
		_line(left.slice(k * 5, k * 5 + 5))
		await _f(20)
	for id: String in ["flip", "manual", "grab"]:
		main.coach._learned(id)
	for k in 3:
		main._on_event({"e": "air", "kind": "pop", "late": true})
	main.session.score.gaps_banked.append("Basin Seventeen")
	main.practice.show = not main.practice.show
	main.settings.list = "On" if main.practice.show else "Off"
	main.go("pause")
	await _f(10)
	main._on_chosen("title")
	await _f(20)


func _records() -> Dictionary:
	var c: Coach = main.coach
	return {"scores": main.scores.duplicate(true), "settings": main.settings.duplicate(true), "known": c.known.duplicate(), "late": c.late, "falls": c.falls, "goals": main.session.goals.count(),
		"bound": Bindings.save(), "list": main.practice.show}


## All that is written on the pages that tell of it.
func _shown() -> Dictionary:
	var o := {}
	if main.mode != "title":
		main.go("title")
	await _f(6)
	o.title = await _words()
	for pad: bool in [false, true]:
		Controls.last_device_pad = pad
		main._on_chosen("controls")
		await _f(6)
		o["controls" + (" pad" if pad else "")] = await _words()
		main._on_chosen("cancel")
		await _f(6)
		main._on_chosen("settings")
		await _f(6)
		o["settings" + (" pad" if pad else "")] = await _words()
		main._on_chosen("keys")
		await _f(6)
		o["keys" + (" pad" if pad else "")] = await _words()
		main._on_chosen("cancel")
		main._on_chosen("done")
		await _f(6)
	Controls.last_device_pad = false
	main._on_chosen("place")
	await _f(6)
	var p: PlacePage = main.screens.place
	for i in p._entries():
		p.look(i, true)
		await _f(3)
		var rows: Array = []
		for r: Dictionary in p.rows:
			rows.append([r.k, r.text, r.done])
		o["place %d" % i] = [rows, p.heads.map(func(h): return [h[0], h[2]]), p.said(), p.plan.marks.filter(func(m): return m[0] in ["edge", "arrow"]).map(func(m): return [m[0], str(m[2 if m[0] == "edge" else 3])])]
	main._on_chosen("cancel")
	await _f(6)
	# a pause in practice, in three districts; and what is taught there
	main.go("practice")
	await _f(30)
	for at: Array in [[-31.0, 5.0, -38.0], [20.0, 5.2, -45.0], [0.0, 0.5, 15.0]]:
		main.test_place(at[0], at[1], at[2], 90.0, 3.0)
		await _f(45)
		main.go("pause")
		await _f(6)
		o["pause at %s" % str(at)] = JSON.parse_string(JSON.stringify(main.screens.about))
		main._on_chosen("resume")
		await _f(4)
	main.coach.begin()
	for i in 600:
		if main.coach.a > 0.8:
			break
		await tree.process_frame
	o.lesson = [main.coach.asking, main.coach.text, main.coach.done_n]
	main.go("title")
	await _f(6)
	return JSON.parse_string(JSON.stringify(o))


func _words() -> Array:
	Ink.spy = []
	main.screens.redraw_all()
	await _f(3)
	var w: Array = (Ink.spy as Array).map(func(x): return String(x[0]))
	Ink.spy = null
	return w
