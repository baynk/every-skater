extends SceneTree
## How much of the picture the screen covers where nothing is measured on a run (the HUD's own rectangles, the same ones tools/measure/measure_rec.gd records): what is always there, the line of a trick and a sum, the banner of a goal,
## over the names of all goals and over many lines.   godot --headless --fixed-fps 60 --path game -s res://tests/cover_try.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var main: Node = (load("res://src/main.tscn") as PackedScene).instantiate()
	# (the place itself, with all its goals)
	main.set("save_scores", false)
	root.add_child(main)
	for i in 8000:
		if main.mode == "title":
			break
		await process_frame
	main.go("run")
	for i in 20:
		await process_frame
	var hud: Hud = main.hud
	var per := hud.size.x * hud.size.y / 100.0
	print("hud size %s; always there: %.2f %% (%s and %s, key line %.2f %%)" % [str(hud.size), hud.idle_area() / per, str(Hud.SCORE_BOX), str(Hud.CLOCK_BOX), hud._keyline_rect(false).get_area() / per])
	hud.him_for_test = Rect2(860, 360, 280, 520)
	# the banner of a goal
	var all: Array = []
	for g: Dictionary in main.session.goals.list:
		hud.clear()
		hud.won("Goal done", String(g.text))
		hud._tick_call(main.session.sim, 1.0 / 60.0)
		var big: Dictionary = hud.big
		if not big.has("at"):
			continue
		all.append(hud.call_area() / per)
	# (five goals in one line: what stands there then)
	hud.clear()
	for g: Dictionary in main.session.goals.list.slice(0, 5):
		hud.won("Goal done", String(g.text))
	hud._tick_call(main.session.sim, 1.0 / 60.0)
	print("the banner of five goals: %.2f" % (hud.call_area() / per))
	all.sort()
	print("the banner of one goal, over %d goals: middle %.2f, nine of ten %.2f, most %.2f" % [all.size(), all[all.size() / 2], all[int(all.size() * 0.9)], all[-1]])
	quit(0)
