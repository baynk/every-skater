extends TestCase
## How fast he rolls is a setting (Ryan, Dec 2: "it is obvious that ours is like much slower ... could we speed him up", "Let's go with the bolder option"):
## Fast, as the game comes: 8.0 m/s by himself and 12.0 with PUSH held; Usual: 6.0 and 8.45, as it was. It is the simulation's own, so a tape says which it was
## ridden with, and a tape that does not say is Usual: the saved runs stay the runs they were. Written before it.

const DT := 1.0 / 120.0
const F := Vector3(0, 0, -1)


func _flat() -> SkaterSim:
	var k := TestKit.new(holder)
	k.plane("concrete", -400, -400, 400, 400)
	return await make_sim(k)


## The speed he has after so many seconds on the flat, with PUSH held or not.
func _settles(sim: SkaterSim, fast: bool, push: bool, secs := 14.0) -> float:
	sim.reset(Vector3(0, 0, 380), F, 4.0)
	if "fast" in sim:
		sim.set("fast", fast)
	var inp := SimInput.new()
	var most := 0.0
	for i in int(secs / DT):
		inp.y = 1.0 if push else 0.0
		sim.tick(inp, DT)
		if i > int((secs - 3.0) / DT):
			most = maxf(most, Vector2(sim.vel.x, sim.vel.z).length())
	return most


func test_two_speeds() -> void:
	var sim := await _flat()
	check("fast" in sim, "SkaterSim.fast")
	check(not bool(sim.get("fast")), "a simulation is Usual until it is told: tapes and tests are what they were")
	near(_settles(sim, false, false), 6.0, 0.25, "usual, by himself, m/s")
	near(_settles(sim, false, true), 8.45, 0.3, "usual, pushing, m/s")
	near(_settles(sim, true, false), 8.0, 0.3, "fast, by himself, m/s")
	near(_settles(sim, true, true), 12.0, 0.4, "fast, pushing, m/s")


func test_the_line_in_settings() -> void:
	check(Options.DEFAULTS.get("speed") == "Fast", "Fast as it comes: %s" % Options.DEFAULTS.get("speed"))
	check(Options.CHOICES.get("speed") == ["Usual", "Fast"], "Usual or Fast")
	var its := Options.items(Options.DEFAULTS.duplicate(true), null, false).filter(func(i): return i.id == "speed")
	check(its.size() == 1 and String(its[0].help).length() > 20, "a line Speed that says what it is")
	var o: GDScript = load("res://src/ui/options.gd")
	if not o.has_method("goes_fast") and not "goes_fast" in o.get_script_method_list().map(func(m): return m.name):
		check(false, "Options.goes_fast")
		return
	check(o.call("goes_fast", {"speed": "Fast"}, ""), "the setting")
	check(not o.call("goes_fast", {"speed": "Usual"}, ""), "the setting, usual")
	check(not o.call("goes_fast", {"speed": "Fast"}, "usual"), "--speed=usual goes before it")
	check(o.call("goes_fast", {"speed": "Usual"}, "fast"), "--speed=fast goes before it")


## A run that is played from a tape rides as the tape says, and Usual if it does not say; one that a player rides, as the setting says.
func test_a_tape_says_which() -> void:
	var s: Object = load("res://src/game/session.gd").new()
	check("fast" in s, "Session.fast")
	if not "fast" in s:
		if s is Node:
			s.free()
		return
	s.set("fast", true)
	var t := PackedByteArray([128, 128, 0, 128, 128, 0, 128, 128, 0])
	s.call("play", t, null)
	check(not bool(s.sim.get("fast")), "a tape that does not say is Usual")
	s.call("play", t, null, true)
	check(bool(s.sim.get("fast")), "a tape that says Fast")
	if s is Node:
		s.free()


## In the game itself: Fast as it comes, heeded at once while he skates, --speed= before the setting; a kept tape says it and is played with it.
func test_in_the_game() -> void:
	var main: Node = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	var d: Node = tree.root.get_node_or_null("Drive")
	(d.get("opts") as Dictionary).erase("speed")
	main.settings.speed = "Fast"
	main._apply_settings()
	main.go("run")
	for i in 20:
		await tree.process_frame
	var s: Session = main.session
	check(s.fast and s.sim.fast, "Fast as it comes: %s %s" % [s.fast, s.sim.fast])
	main._settings_key("speed:+")
	check(main.settings.speed == "Usual" and not s.sim.fast, "Usual, while he skates: %s %s" % [main.settings.speed, s.sim.fast])
	(d.get("opts") as Dictionary)["speed"] = "fast"
	main._apply_settings()
	check(s.sim.fast and main.settings.speed == "Usual", "--speed=fast before the setting, not kept")
	var p := "user://t180_tape.json"
	main.save_tape(p)
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
	check(kept.get("rides_fast") == true, "the tape says it: %s" % str(kept.get("rides_fast")))
	(d.get("opts") as Dictionary).erase("speed")
	main._apply_settings()
	main.play_tape(p)
	check(s.sim.fast, "and is played with it, whatever the setting")
	kept.erase("rides_fast")
	# (the director's tapes have a list "fast" of their own, of other things: Dec 2, film11a rode Fast by it)
	kept["fast"] = [[1.0, 2.0]]
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify(kept))
	f.close()
	main.settings.speed = "Fast"
	main._apply_settings()
	main.play_tape(p)
	check(not s.sim.fast, "a tape that does not say is Usual")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
