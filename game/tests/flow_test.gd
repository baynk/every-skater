extends SceneTree
## The whole game from the first screen to the last, by key presses only.
##   godot --headless --fixed-fps 60 --path game -s res://tests/flow_test.gd -- [--json ABS.json]
## Written before the flow. Any engine error or script error logged on the way fails it.

class Ears:
	extends Logger
	var errors: Array[String] = []
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		errors.append("%s:%d %s %s" % [file, line, code, rationale])
	func _log_message(message: String, error: bool) -> void:
		pass

var main: Node
var drive: Node
var ears := Ears.new()
var fails: Array[String] = []
var info := {}


func _initialize() -> void:
	OS.add_logger(ears)
	_run.call_deferred()


func check(c: bool, msg: String) -> void:
	print(("ok    " if c else "FAIL  ") + msg)
	if not c:
		fails.append(msg)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await frames(hold)
	drive.send_key(k, false)
	await frames(2)


func st() -> Dictionary:
	return main.drive_state()


func until(mode: String, limit: int) -> bool:
	for i in limit:
		if st().mode == mode:
			return true
		await process_frame
	return false


func _run() -> void:
	await process_frame
	drive = root.get_node_or_null("Drive")
	check(drive != null, "harness is there")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	root.add_child(main)
	check(await until("title", 1200), "reaches the title")
	await frames(30)
	await tap("enter")
	check(await until("howto", 60), "controls are shown before the run")
	await frames(20)
	await tap("enter")
	check(await until("run", 60), "the run starts")
	var s := st()
	check(s.clock > 119.0 and s.clock <= 120.0, "two minutes on the clock: %.2f" % s.clock)
	check(s.speed > 2.0, "already rolling: %.1f m/s" % s.speed)

	# something landed in the first ten seconds, with nothing but POP and FLIP
	await frames(30)
	drive.send_key("space", true)
	await frames(22)
	drive.send_key("space", false)
	await frames(6)
	drive.send_key("j", true)
	await frames(6)
	drive.send_key("j", false)
	var got := false
	for i in 120:
		await process_frame
		if st().tricks > 0:
			got = true
			info["first_trick_s"] = 120.0 - st().clock
			break
	check(got and float(info.get("first_trick_s", 99.0)) < 10.0, "a trick is landed within ten seconds")
	check(main.coach.known.has("pop") and main.coach.known.has("flip"), "what has been done is not explained again: %s" % str(main.coach.known))
	# (the first of all, since the third fresh person of Nov 29, is how to push: a second of it)
	check(main.coach.asking == "push", "how to push is the first: '%s'" % main.coach.text)
	drive.send_key("w", true)
	await frames(75)
	drive.send_key("w", false)
	check(main.coach.known.has("push"), "and done in a second: %s" % str(main.coach.known))
	for i in 60 * 14:
		await process_frame
		if main.coach.a >= 1.0:
			break
	# (the next is the first grind. Until m48 it said where LOCK comes in; since Nov 29 it says where to ride as long as he is not at an edge, with an arrow on it, and the keys when he is there: t120)
	check(main.coach.a >= 1.0 and main.coach.asking == "lock" and not main.coach.text.contains("\n"), "what has not is, in one line: '%s'" % main.coach.text)
	check(main.coach.text.contains(Bindings.name_of("lock")) or main.coach.text.begins_with("Ride to the ") and main.coach.target is Vector3, "with its key, or where that is to be done: '%s', %s" % [main.coach.text, str(main.coach.target)])

	# pause stops everything
	await tap("esc")
	check(await until("pause", 30), "Esc pauses")
	var a := st()
	await frames(90)
	var b := st()
	check(absf(a.clock - b.clock) < 0.001 and a.pos == b.pos, "nothing moves while paused")
	# from every page of the pause and back the cursor is where it was, and the game can still go on
	for k in [["controls", "howto"], ["settings", "settings"], ["place", "place"]]:
		var at: int = main.screens.items.map(func(i): return i.id).find(k[0])
		for i in at:
			await tap("s")
		await frames(10)
		await tap("enter")
		check(await until(k[1], 30), "%s opens from the pause" % k[0])
		await frames(12)
		await tap("esc")
		check(await until("pause", 30) and int(st().sel) == at, "Esc goes back to the pause, cursor on %s (%d, %d)" % [k[0], int(st().sel), at])
		await frames(10)
		for i in at:
			await tap("w")
	await frames(10)
	await tap("enter")
	check(await until("run", 30), "resume goes back to the run")
	await frames(30)
	check(st().clock < b.clock - 0.3, "the clock goes on")

	# hold R: back at the start within half a second
	drive.send_key("r", true)
	var n := 0
	while n < 60 and st().clock < 119.5:
		await process_frame
		n += 1
	drive.send_key("r", false)
	check(st().clock > 119.0 and n <= 30, "hold R restarts in %d frames" % n)
	check(st().total == 0 and st().tricks == 0, "a restart is a clean slate")

	# a run saved as its buttons is the same run again, to the last digit
	await frames(20)
	for step in [["space", 22], ["j", 10], ["", 40], ["d", 18], ["space", 25], ["", 8], ["k", 20], ["", 60], ["l", 60], ["", 30]]:
		if step[0] != "":
			drive.send_key(step[0], true)
		await frames(step[1])
		if step[0] != "":
			drive.send_key(step[0], false)
	var ticks: int = main.session.tape.size() / 3
	var was := [main.session.sim.pos, main.session.sim.vel, main.session.score.total, main.session.score.value()]
	var path := "user://flow_tape.json"
	check(main.save_tape(path), "the run is saved")
	main.play_tape(path)
	main.tape_wait = -1.0
	for i in 1500:
		if main.session.play_i + 3 > main.session.playing.size():
			break
		await physics_frame
	var again := [main.session.sim.pos, main.session.sim.vel, main.session.score.total, main.session.score.value()]
	check(ticks > 400 and str(was) == str(again), "the tape is the same run: %s then %s" % [str(was), str(again)])
	main.go("run")
	await frames(30)

	# the camera key says what it did and is remembered
	var saves: int = main.saves
	await tap("v")
	check(main.saves > saves and main.hud.hint.contains("High"), "V changes the camera, says so and keeps it: '%s'" % main.hud.hint)
	await tap("v")
	check(not main.session.score.free, "in a run wear lasts the run")

	# a fall on purpose: POP skips the rest of it, the clock never stops
	main.test_bail()
	await frames(4)
	check(st().state == "bail", "fell")
	var c0: float = st().clock
	await frames(50)
	check(st().clock < c0 - 0.7, "the clock runs through a fall")
	check(main.coach.a > 0.5 and main.coach.text.contains("Space"), "a fall says how to get straight back on: '%s'" % main.coach.text)
	# (since Nov 27 it takes two: the first makes him get up and hurry, the second is the cut)
	await tap("space", 4)
	await frames(10)
	check(st().state == "bail", "POP once: he gets up, and nothing is cut")
	await tap("space", 4)
	await frames(10)
	check(st().state != "bail", "POP twice cuts to rolling again")
	# (it was to be rolling, over 2 m/s, until m60: the critic and the player of round 3 were put back rolling at walls, and since then falls puts him back standing, facing open ground. What he has to be then: there at once when he
	# is asked to go)
	check(st().speed < 0.2, "and he stands: %.1f" % st().speed)
	drive.send_key("w", true)
	var moves := 0
	while moves < 60 and st().speed < 0.1:
		await frames(1)
		moves += 1
	info["moves_after_s"] = moves / 60.0
	check(moves <= 12, "W moves him within 0.2 s: %.2f s" % (moves / 60.0))
	drive.send_key("w", false)

	# the end of the run
	main.test_clock(1.0)
	check(await until("result", 60 * 8), "the run ends by itself")
	await frames(60)
	await tap("enter")
	check(await until("run", 60), "again, in one press")
	check(main.hud.flash.is_empty() and main.hud.rows.is_empty(), "nothing of the last run is on the screen")
	main.test_clock(0.5)
	check(await until("result", 60 * 8), "ends again")
	await frames(60)
	await tap("esc")
	check(await until("title", 60), "back to the title")

	# practice: no clock, a marker to come back to
	await frames(20)
	await tap("s")
	await tap("enter")
	check(await until("practice", 90), "practice starts")
	check(main.session.score.free, "in practice every line starts fresh")
	await frames(60)
	await tap("f")
	var mark: Array = st().pos
	await frames(180)
	var far: Array = st().pos
	await tap("r", 4)
	await frames(6)
	var back: Array = st().pos
	var d := Vector3(back[0] - mark[0], back[1] - mark[1], back[2] - mark[2]).length()
	check(d < 2.5, "R comes back to the marker (%.1f m away, was %.1f m)" % [d, Vector3(far[0] - mark[0], far[1] - mark[1], far[2] - mark[2]).length()])
	await frames(60 * 4)
	check(st().mode == "practice", "practice has no end")
	await tap("esc")
	check(await until("pause", 30), "Esc pauses practice")

	# five runs back to back leave nothing behind
	var nodes0 := 0
	for k in 5:
		main.go("run")
		await frames(120)
		main.test_clock(0.2)
		await until("result", 60 * 8)
		await frames(5)
		if k == 1:
			nodes0 = get_node_count()
	check(get_node_count() <= nodes0 + 2, "no nodes pile up: %d then %d" % [nodes0, get_node_count()])

	for e in ears.errors:
		print("      error: ", e)
	check(ears.errors.is_empty(), "no errors logged (%d)" % ears.errors.size())
	var js := ""
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--json":
			js = args[i + 1]
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"failed": fails, "errors": ears.errors, "info": info}, "  "))
		fa.close()
	print("%d failed" % fails.size())
	Buses.leave(self, 1 if fails.size() > 0 else 0)
