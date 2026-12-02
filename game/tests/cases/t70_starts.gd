extends TestCase
## Where a run begins is for the player to say: on the title, on the page of a run that is over, on the plan. It is remembered, R brings him
## back there, each has its own best, and the controls are shown before a run once and on a key. (The rehearsal, worst thing 6: "every timed
## run starts at the same place ... Enter shows the controls page every time".) Written before it.

const STARTS := [{"id": "start", "name": "Headworks", "zone": "plaza", "pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.6},
	{"id": "ledge", "name": "Beside the ledge", "zone": "plaza", "pos": [4.0, 0.0, 6.0], "dir": [1, 0, 0], "speed": 4.6},
	{"id": "far", "name": "Far away", "zone": "plaza", "pos": [14.0, 0.0, 24.0], "dir": [0, 0, -1], "speed": 4.6}]

var main: Node
var drive: Node


func finish() -> void:
	Controls.last_device_pad = false
	Bindings.reset()
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _game(starts := STARTS) -> void:
	drive = tree.root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	main.stage.meta["spawns"] = starts.duplicate(true)
	main.go("title")
	await _f(20)


func _tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await _f(hold)
	drive.send_key(k, false)
	await _f(8)


func _at(id: String) -> Vector3:
	for s: Dictionary in STARTS:
		if s.id == id:
			return Vector3(s.pos[0], s.pos[1], s.pos[2])
	return Vector3.INF


func _here(id: String, most := 1.2) -> bool:
	return main.session.sim.pos.distance_to(_at(id)) < most


func _written() -> Array:
	Ink.spy = []
	main.screens.redraw_all()
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.3).map(func(x): return String(x[0]))
	Ink.spy = null
	return w


func test_a_run_begins_where_it_is_told_to() -> void:
	await _game()
	main.scores.card = 1
	check(main.mode == "title" and main.screens.items[0].id == "run", "the title, on the run")
	check(str(await _written()).contains("Headworks"), "it says where: %s" % str(await _written()))
	await _tap("d")
	check(main.scores.start == "ledge" and str(await _written()).contains("Beside the ledge"), "D is the next: %s" % main.scores.start)
	await _tap("a")
	await _tap("a")
	check(main.scores.start == "far", "A is the one before, round and round: %s" % main.scores.start)
	await _tap("a")
	check(main.scores.start == "ledge" and main.screens.sel == 0, "and one more: %s" % main.scores.start)
	await _tap("enter")
	check(main.mode == "run" and _here("ledge"), "there it begins: %s, %s" % [main.mode, main.session.sim.pos])
	check(main.session.score.time_left > 119.0, "two minutes: %.1f" % main.session.score.time_left)
	# R brings him back there
	await _f(120)
	check(not _here("ledge", 2.0), "he has rolled on")
	await _tap("r", 24)
	check(main.mode == "run" and _here("ledge", 1.8) and main.session.score.time_left > 119.0, "R held: there again: %s" % main.session.sim.pos)
	# the pause, too
	await _f(60)
	main.go("pause")
	await _f(12)
	main._on_chosen("restart")
	await _f(2)
	check(main.mode == "run" and _here("ledge"), "and from the pause")
	# and practice begins there
	main.go("title")
	await _f(10)
	main.go("practice")
	await _f(2)
	check(_here("ledge"), "practice: %s" % main.session.sim.pos)
	await _f(60)
	await _tap("r", 4)
	check(_here("ledge", 1.6), "R in practice: %s" % main.session.sim.pos)


func test_it_is_remembered() -> void:
	await _game()
	main.scores.start = "far"
	var d: Dictionary = JSON.parse_string(JSON.stringify(main.scores))
	var s := {"best": 0, "start": "start", "starts": {}, "card": 0}
	Options.take(s, d)
	check(s.start == "far", "it is kept with the scores: %s" % str(s))
	main.go("run")
	await _f(2)
	check(_here("far"), "and used")
	# one that is not there any more
	main.scores.start = "gone"
	main.go("run")
	await _f(2)
	check(main.session.sim.pos.distance_to(_at("gone")) > 1e6 and main.session.running and main.mode == "run", "what is not there is the place's own")
	check(_here("start"), "... which is the first: %s" % main.session.sim.pos)
	# a place with one start has nothing to choose
	main.stage.meta["spawns"] = []
	main.go("title")
	await _f(12)
	await _tap("d")
	check(main.mode == "title", "nothing happens")
	main.go("run")
	await _f(2)
	check(main.mode == "run" and main.session.running, "and it runs")


func test_the_controls_are_shown_once_and_on_a_key() -> void:
	await _game()
	await _tap("enter")
	check(main.mode == "howto", "the first time: the controls: %s" % main.mode)
	await _f(20)
	await _tap("enter")
	check(main.mode == "run" and int(main.scores.card) == 1, "then the run: %s" % main.mode)
	main.go("title")
	await _f(20)
	await _tap("enter")
	check(main.mode == "run", "the second time at once: %s" % main.mode)
	main.go("title")
	await _f(20)
	var w := await _written()
	check(w.has("controls") and w.has("Tab"), "the title says which key shows them: %s" % str(w))
	await _tap("h")
	check(main.mode == "howto", "H: the controls: %s" % main.mode)
	await _f(20)
	await _tap("esc")
	check(main.mode == "title", "and back")
	# with a gamepad it is a button that is nothing else there
	Controls.last_device_pad = true
	await _f(4)
	w = await _written()
	check(w.has("controls") and w.has("Y"), "gamepad: %s" % str(w))
	Controls.last_device_pad = false
	# whoever backs out of it has not seen it
	main.scores.card = 0
	await _f(4)
	main.go("title")
	await _f(20)
	await _tap("enter")
	await _f(20)
	await _tap("esc")
	check(main.mode == "title" and int(main.scores.card) == 0, "Esc: not begun: %s" % main.mode)


func _end(total: int) -> void:
	main.session.score.total = total
	main.test_clock(0.02)
	for i in 600:
		await tree.process_frame
		if main.mode == "result":
			break
	await _f(20)


func test_each_start_has_its_own_best() -> void:
	await _game()
	main.scores.start = "ledge"
	main.go("run")
	await _f(10)
	for g in [3, 1]:
		main.test_grind(g)
	main.test_bank()
	var line := int(main.session.score.best.value)
	await _end(4321)
	check(main.mode == "result", "over")
	var m: Dictionary = main.scores.starts.get("ledge", {})
	check(int(m.get("run", 0)) == 4321 and int(m.get("line", 0)) == line and line > 0, "what was done from there: %s, %d" % [str(m), line])
	check((m.get("spots", []) as Array).size() == 2, "and where its best line went: %s" % str(m))
	check(str(await _written()).contains("Beside the ledge"), "the page says where it began: %s" % str(await _written()))
	# another start has nothing yet; a worse run from there does not take the better one's place
	main.scores.start = "far"
	main.go("run")
	await _f(10)
	await _end(100)
	check(int(main.scores.starts.far.run) == 100 and int(main.scores.starts.ledge.run) == 4321 and int(main.scores.best) == 4321, "each its own: %s" % str(main.scores.starts))
	# on the page of a run that is over it can be another one
	check(main.screens.items[0].id == "run" and String(main.screens.items[0].get("value", "")) == "Far away", "again, from there: %s" % str(main.screens.items[0]))
	main.screens.sel = 0
	await _tap("d")
	check(main.scores.start == "start" and main.mode == "result", "or from another: %s" % main.scores.start)
	await _tap("enter")
	check(main.mode == "run" and _here("start"), "there it begins")
	main.scores.start = "ledge"
	main.go("run")
	await _f(10)
	await _end(50)
	check(int(main.scores.starts.ledge.run) == 4321, "the better one stays")
	main.go("title")
	await _f(12)
	check(str(await _written()).contains("4,321"), "the title says it: %s" % str(await _written()))
	main._clear_scores()
	check((main.scores.starts as Dictionary).is_empty() and main.scores.start == "ledge", "cleared with the others; where it begins is none of them")


## While one is chosen the place is seen from there.
func test_a_start_is_seen_as_it_is_chosen() -> void:
	await _game()
	await _tap("d")
	await _f(3)
	var c: Camera3D = main.get_viewport().get_camera_3d()
	check(c == main.title_cam, "the title's own camera")
	var p := _at("ledge")
	check(Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() < 5.0 and c.global_position.y > p.y + 1.0 and c.global_position.y < p.y + 3.0, "beside where he would stand: %s" % c.global_position)
	check((-c.global_basis.z).dot(Vector3(1, 0, 0)) > 0.6, "the way he would go: %s" % -c.global_basis.z)
	check(not main.session.anim.visible, "and nobody in it")
	await _f(60 * 12)
	check(main.title_cam.global_position.distance_to(p) > 5.5 or main.attract.on, "then the title is as it was: %s" % main.title_cam.global_position)


func test_from_the_plan() -> void:
	await _game()
	main._open_place("title")
	await _f(6)
	check(main.screens.place.starts, "from the title")
	main.screens.place.start_here.emit(STARTS[1], "run")
	await _f(3)
	check(main.mode == "run" and _here("ledge") and main.scores.start == "ledge", "a run from there, and remembered: %s %s" % [main.mode, main.scores.start])
	main.go("title")
	await _f(6)
	main._open_place("title")
	main.screens.place.start_here.emit(STARTS[2], "practice")
	await _f(3)
	check(main.mode == "practice" and _here("far"), "practice from there: %s" % main.mode)
	check(main.scores.start == "ledge", "which does not change where a run begins")
