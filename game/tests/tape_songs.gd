extends SceneTree
## A whole run that was played, again, once as it comes and once with another song chosen and N pressed all the time: the same points, the same place.
##   godot --headless --fixed-fps 60 --path game -s res://tests/tape_songs.gd -- --nosave --of ABS.json
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	await process_frame
	var main: Node = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("save_scores", false)
	root.add_child(main)
	for i in 20000:
		if main.mode == "title": break
		await process_frame
	var a := OS.get_cmdline_user_args()
	var of := a[a.find("--of") + 1]
	var ends: Array = []
	for k in 2:
		if k == 1:
			main.settings.song = String((load("res://src/ui/options.gd") as GDScript).call("songs")[0].id)
			main.settings.order = "Calm first"
			main._apply_settings()
		main.play_tape(of)
		main.tape_wait = 0.0
		var n := 0
		var heard := {}
		while not main.session.score.over and n < 60 * 130:
			n += 1
			await process_frame
			heard[main.radio.now.get("file", "")] = true
			if k == 1 and n % 240 == 100:
				main._song(1)
		ends.append([main.session.score.total, main.session.sim.pos, main.session.sim.vel, main.session.ticks])
		print("TAPE %s songs heard %d" % [str(ends[-1]), heard.size()])
		main.session.sim.events.clear()
		await process_frame
	print("TAPE the same: %s" % (ends[0] == ends[1]))
	quit(0)
