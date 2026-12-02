extends SceneTree
## The window is closed, or Cmd-Q pressed, in whatever state the game is: it leaves at once and without a word, and what was set and
## reached is kept. One state for each start, because it leaves; tools/ui/quit_states.py starts it for all of them and looks at what is
## left. It writes scores and settings, so it runs only with a place of its own for them:
##   OWN=SCRATCH HOME=SCRATCH godot --headless --fixed-fps 60 --path game -s res://tests/quit_test.gd -- --state=fall [--stage=lot] [--twice=1]
## Written before anything was changed for it.

const STATES := ["loading_first", "loading", "title", "card", "controls", "run", "air", "grind", "fall", "getting_up", "pause", "settings", "settings_changed", "keys",
	"place", "sources", "replay_dark", "replay", "replay_paused", "result", "result_watch", "horn", "practice", "practice_pause", "quit_item"]

var main: Node
var drive: Node
var state := ""
var asked := -1
var pictures := 0
var drawn := 0
var made := 0                     # pipelines the graphics card has had to make
var built := false                # has a place been made after the request?


func opt(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func _initialize() -> void:
	var own := OS.get_environment("OWN")
	if own == "" or not OS.get_user_data_dir().begins_with(own):
		print("QUIT no place of its own for scores and settings: ", OS.get_user_data_dir())
		quit(2)
		return
	state = opt("state")
	if not STATES.has(state):
		print("QUIT no such state: ", state)
		quit(2)
		return
	process_frame.connect(func() -> void:
		pictures += int(asked >= 0)
		built = built or (asked >= 0 and is_instance_valid(main) and main.stage != null))
	_run.call_deferred()


func f(n := 1) -> void:
	for i in n:
		await process_frame


func tap(k: String, after := 4) -> void:
	drive.send_key(k, true)
	await f(3)
	drive.send_key(k, false)
	await f(after)


func until(c: Callable, most := 6000) -> bool:
	for i in most:
		if c.call():
			return true
		await process_frame
	print("QUIT did not come to it: ", state, " ", main.mode)
	return false


func choose(id: String, after := 20) -> void:
	for i in 24:
		if main.screens.items.size() > 0 and main.screens.items[main.screens.sel].id == id:
			break
		await tap("s", 2)
	await tap("enter", after)


func _ask() -> void:
	print("QUIT asked in ", state, " mode ", main.mode, " paused ", paused)
	asked = Time.get_ticks_usec()
	pictures = 0
	drawn = Engine.get_frames_drawn()
	made = _made()
	if state == "quit_item":
		drive.send_key("enter", true)
	else:
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	if opt("twice") == "1":
		await process_frame
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		await f(3)
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)


## A line is banked with an obstacle in it, and one is worth something: what must not be lost.
func _something() -> void:
	var sc: LineScore = main.session.score
	for g in [3, 1]:
		sc.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": main.session.sim.pos, "t": 0.0})
		sc.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": g})
	sc.bank()
	await f(3)


func _into_run() -> void:
	main.go("run")
	await f(40)
	await _something()


func _run() -> void:
	await process_frame
	drive = root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	if opt("stage") != "":
		main.set("stage_name", opt("stage"))
	root.add_child(main)
	if state == "loading_first":
		await _ask()
		return
	if state == "loading":
		await until(func() -> bool: return main.stage != null)
		await f(4)
		await _ask()
		return
	await until(func() -> bool: return main.mode == "title", 60000)
	main.session.listening = true
	await f(40)
	match state:
		"card":
			await choose("run")
		"controls":
			await choose("controls")
		"run":
			await _into_run()
		"air":
			await _into_run()
			drive.send_key("space", true)
			await f(24)
			drive.send_key("space", false)
			await until(func() -> bool: return main.session.sim.state == SkaterSim.S.AIR, 60)
			await f(6)
		"grind":
			await _into_run()
			main.session.sim.manual = 1
			await f(6)
		"fall":
			await _into_run()
			main.test_bail()
			await f(14)
		"getting_up":
			await _into_run()
			main.test_bail()
			await until(func() -> bool: return main.session.sim.state != SkaterSim.S.BAIL, 600)
		"pause", "settings", "settings_changed", "keys", "place", "sources", "replay_dark", "replay", "replay_paused":
			await _into_run()
			await f(90)
			await tap("esc", 20)
			match state:
				"settings":
					await choose("settings")
				"settings_changed":
					await choose("settings")
					# (sound level, one step down)
					await tap("a", 6)
				"keys":
					await choose("settings")
					await choose("keys")
				"place":
					await choose("place")
				"sources":
					await choose("title")
					await choose("credits")
				"replay_dark":
					await choose("last", 0)
				"replay", "replay_paused":
					await choose("last")
					await f(40)
					if state == "replay_paused":
						await tap("space", 10)
		"result", "result_watch", "horn":
			await _into_run()
			main.test_clock(0.05)
			if state == "horn":
				await f(20)
			else:
				await until(func() -> bool: return main.mode == "result", 900)
				await f(30)
				if state == "result_watch":
					await choose("watch")
					await f(20)
		"practice", "practice_pause":
			await choose("practice")
			await f(60)
			if state == "practice_pause":
				await tap("esc", 20)
		"quit_item":
			for i in 24:
				if main.screens.items[main.screens.sel].id == "quit":
					break
				await tap("s", 2)
	await _ask()


func _made() -> int:
	var n := 0
	for m: int in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += int(Performance.get_monitor(m))
	return n


func _finalize() -> void:
	if asked >= 0:
		print("QUIT left %s after %.0f ms and %d pictures, %d drawn, %d made%s" % [state, (Time.get_ticks_usec() - asked) / 1000.0, pictures, Engine.get_frames_drawn() - drawn, _made() - made, ", with a place" if built else ""])
