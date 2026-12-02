extends TestCase
## How fast a held key, or a stick pushed all the way, turns him is a setting: Calm (as it comes: 75 degrees a second, 88 when it has been held, the stick in proportion; Ryan, Dec 1: "when I'm turning and stuff, the camera is just
## like whipping around at an incredible breakneck speed") or Quick (110 and 140 and the whole stick, as it was). It lies in the hands: a tape has the hands it got, and is the same with either. Written before it.

const DT := 1.0 / 120.0
const F := Vector3(0, 0, -1)

var main: Node


func finish() -> void:
	_set_quick(false)
	var d: Node = tree.root.get_node_or_null("Drive")
	if d != null:
		(d.get("opts") as Dictionary).erase("turn")
	super.finish()


func _help() -> GDScript:
	return load("res://src/game/aim_help.gd")


func _has() -> bool:
	if not "quick" in AimHelp.new():
		check(false, "AimHelp.quick")
		return false
	return true


func _set_quick(on: bool) -> void:
	if "quick" in AimHelp.new():
		_help().set("quick", on)


func _quick() -> bool:
	return bool(_help().get("quick"))


func _flat() -> SkaterSim:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	return await make_sim(k)


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


## What the hands become, at that speed, held for so many seconds: degrees a second that it turns him.
func _deg(a: AimHelp, sim: SkaterSim, keyed: bool, speed: float, secs: float) -> float:
	sim.reset(Vector3(0, 0, 40), F, speed)
	a.reset()
	var inp := SimInput.new()
	for i in int(secs / DT):
		inp.x = 1.0
		a.keys(inp, keyed)
	return inp.x * minf(165.0, rad_to_deg(SkaterSim.GRIP / speed))


func test_two_rates() -> void:
	if not _has():
		return
	var sim := await _flat()
	var a := AimHelp.new()
	a.setup(sim)
	check(not _quick(), "Calm as it comes")
	for k: Array in [[false, 75.0, 88.0], [true, 110.0, 140.0]]:
		_set_quick(k[0])
		# a key: at 5 m/s the whole stick would be 103 degrees a second, and at 3 m/s 165
		for sp: float in [3.0, 5.0]:
			var rate := minf(165.0, rad_to_deg(SkaterSim.GRIP / sp))
			near(_deg(a, sim, true, sp, 0.55), minf(k[1], rate * 0.95), maxf(0.6, rate * 0.06), "%s, a key held for half a second at %.0f m/s, degrees a second" % ["quick" if k[0] else "calm", sp])
			near(_deg(a, sim, true, sp, 1.5), minf(k[2], rate), 0.6, "%s, held, at %.0f m/s" % ["quick" if k[0] else "calm", sp])
			# a stick
			near(_deg(a, sim, false, sp, 0.1), minf(k[1], rate) if not k[0] else rate, 0.6, "%s, a stick pushed all the way at %.0f m/s" % ["quick" if k[0] else "calm", sp])
			near(_deg(a, sim, false, sp, 1.5), minf(k[2], rate) if not k[0] else rate, 0.6, "%s, held" % ["quick" if k[0] else "calm"])
	# as finely as it is pushed
	for q: bool in [false, true]:
		_set_quick(q)
		sim.reset(Vector3(0, 0, 40), F, 3.0)
		a.reset()
		var inp := SimInput.new()
		inp.x = 0.3
		a.keys(inp, false)
		near(inp.x, 0.3 if q else 0.3 * 75.0 / minf(165.0, rad_to_deg(SkaterSim.GRIP / 3.0)), 0.001, "a little of a stick, quick %s" % q)


## In the air, on an edge and turning on the spot both are what they were: the whole of it.
func test_only_where_he_rolls() -> void:
	if not _has():
		return
	var sim := await _flat()
	var a := AimHelp.new()
	a.setup(sim)
	for q: bool in [false, true]:
		_set_quick(q)
		sim.reset(Vector3(0, 0, 40), F, 4.0)
		sim.state = SkaterSim.S.AIR
		for keyed: bool in [false, true]:
			var inp := SimInput.new()
			inp.x = 1.0
			a.keys(inp, keyed)
			check(inp.x == 1.0, "in the air, quick %s, keys %s: %.2f" % [q, keyed, inp.x])


func test_the_line_in_settings() -> void:
	if not Options.DEFAULTS.has("turn"):
		check(false, "Options.DEFAULTS turn")
		return
	var s: Dictionary = Options.DEFAULTS.duplicate(true)
	check(s.turn == "Calm" and Options.CHOICES.turn == ["Calm", "Quick"], "Calm as it comes: %s" % s.turn)
	var items := Options.items(s, null, false)
	var ids: Array = items.map(func(x): return x.id)
	check(ids.has("turn") and absi(ids.find("turn") - ids.find("grindhelp")) <= 1 and ids.find("turn") > ids.find("shake"), "under Hands, by the grind help: %s" % str(ids))
	var it: Dictionary = items[ids.find("turn")]
	check(it.text == "Turning" and it.value == "Calm" and String(it.help).contains("Calm:") and String(it.help).contains("Quick:"), "in plain words: %s" % str(it))
	check(Options.step(s, "turn", 1) and s.turn == "Quick", "Quick")
	var back: Dictionary = Options.DEFAULTS.duplicate(true)
	Options.take(back, JSON.parse_string(JSON.stringify(s)))
	Options.mend(back)
	check(back.turn == "Quick", "kept: %s" % back.turn)
	for bad: Variant in ["quick as anything", 3, null, true]:
		var d: Dictionary = Options.DEFAULTS.duplicate(true)
		d.turn = bad
		Options.mend(d)
		check(d.turn == "Calm", "%s: %s" % [str(bad), str(d.turn)])
	# what an older game kept has none of it
	var old: Dictionary = Options.DEFAULTS.duplicate(true)
	Options.take(old, {"music": 3.0, "camera": "High"})
	Options.mend(old)
	check(old.turn == "Calm" and old.music == 3, "from an older game: %s" % old.turn)


func _game() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	await _f(10)


## It is heeded at once, also while he skates; --turn= goes before it for that one game, and is not kept.
func test_at_once_and_from_the_command_line() -> void:
	if not _has():
		return
	var d: Node = tree.root.get_node_or_null("Drive")
	await _game()
	check(not _quick(), "Calm")
	main.go("run")
	await _f(20)
	main._settings_key("turn:+")
	check(main.settings.turn == "Quick" and _quick(), "Quick, while he skates: %s, %s" % [main.settings.turn, _quick()])
	main._settings_key("turn:+")
	check(main.settings.turn == "Calm" and not _quick(), "and Calm again")
	for k: Array in [["quick", "Calm", true], ["calm", "Quick", false], ["", "Quick", true], ["sideways", "Calm", false], ["Quick", "Calm", true]]:
		(d.get("opts") as Dictionary)["turn"] = k[0]
		main.settings.turn = k[1]
		main._apply_settings()
		check(_quick() == k[2], "--turn=%s with %s: quick %s" % [k[0], k[1], _quick()])
		check(main.settings.turn == k[1] and JSON.parse_string(JSON.stringify(main.settings)).turn == k[1], "not kept: %s" % main.settings.turn)


## The hands differ, and a tape of them is the same with either.
func test_a_tape_is_the_same_with_either() -> void:
	if not _has():
		return
	await _game()
	var s: Session = main.session
	var at := {"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}
	var ends := {}
	var tapes := {}
	var drive: Node = tree.root.get_node_or_null("Drive")
	for q: bool in [false, true]:
		_set_quick(q)
		main.go("run")
		s.begin(at, 120.0)
		s.listening = true
		drive.send_key("d", true)
		for i in 60:
			await tree.physics_frame
			if s.ticks >= 100:
				break
		drive.send_key("d", false)
		for i in 60:
			await tree.physics_frame
			if s.ticks >= 150:
				break
		tapes[q] = s.tape.duplicate()
		ends[q] = [s.sim.pos, s.sim.vel]
	check(ends[false] != ends[true], "(the hands are other ones: %s)" % str(ends))
	for q: bool in [false, true]:
		var got: Array = []
		for how: bool in [false, true]:
			_set_quick(how)
			main.go("run")
			s.begin(at, 120.0)
			s.play(tapes[q])
			for i in 400:
				await tree.physics_frame
				if s.ticks >= 120:
					break
			got.append([s.ticks, s.sim.pos, s.sim.vel])
		check(got[0] == got[1], "the tape of quick %s, played with either: %s" % [q, str(got)])
