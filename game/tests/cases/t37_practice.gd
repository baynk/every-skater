extends TestCase
## Practice and the first minute: R brings him back and never brings a line with it, F says what it did or why it did not, the keys
## that do something just now are listed, speed and timing stand there; lessons one at a time, in practice and on the first run only,
## out of the way, gone when done or skipped. Written before it.

var main: Node
var drive: Node


func finish() -> void:
	Controls.last_device_pad = false
	Bindings.reset()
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
	# (Dec 2: these rides with nothing held were laid out at 6 m/s. With Speed: Fast, as the game comes, he is at other things by then: 2 of 40 red. They are ridden at Usual; what the coach says at Fast is not tested.)
	main.settings.speed = "Usual"
	main._apply_settings()


func _practice() -> void:
	await _game()
	main.go("practice")
	await _f(20)


func _tap(k: String, hold := 3) -> void:
	drive.send_key(k, true)
	await _f(hold)
	drive.send_key(k, false)
	await _f(3)


func _grind(g: int) -> void:
	var sc: LineScore = main.session.score
	sc.on_event({"e": "lock", "type": "5050", "fs": false, "group": g, "pos": main.session.sim.pos, "t": 0.0})
	sc.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": g})


func _pop() -> void:
	drive.send_key("space", true)
	await _f(24)
	drive.send_key("space", false)
	for i in 40:
		await tree.process_frame
		if main.session.sim.state == SkaterSim.S.AIR and main.session.sim.air_t > 0.08:
			return


# ---- R and F -----------------------------------------------------------------------------------------

func test_r_rolling_banks_the_line() -> void:
	await _practice()
	var sc: LineScore = main.session.score
	var begin: Vector3 = main.session.sim.pos
	await _f(50)
	_grind(1)
	_grind(2)
	await _f(2)
	check(sc.open and sc.mult == 2, "a line is open")
	var worth := sc.value()
	var total := sc.total
	var at: Vector3 = main.session.sim.pos
	await _tap("r", 4)
	await _f(2)
	check(main.session.sim.pos.distance_to(begin) < 2.5 and at.distance_to(begin) > 3.0, "he is back at the start: %.1f m from it, was %.1f" % [main.session.sim.pos.distance_to(begin), at.distance_to(begin)])
	check(not sc.open, "the line is not")
	check(sc.total == total + worth, "what it was worth is his: %d and %d make %d" % [total, worth, sc.total])
	check(sc.lines.size() == 1 and int(sc.lines[0].mult) == 2, "one line, of two places")
	# ... and what comes after it is a new line
	_grind(1)
	await _f(2)
	check(sc.open and sc.mult == 1, "the next one begins from nothing: %d" % sc.mult)


func test_r_in_the_air_takes_it() -> void:
	await _practice()
	var sc: LineScore = main.session.score
	_grind(1)
	await _f(2)
	await _pop()
	check(main.session.sim.state == SkaterSim.S.AIR and sc.open, "in the air with a line open")
	var total := sc.total
	var falls := sc.falls
	await _tap("r", 4)
	await _f(2)
	check(not sc.open and sc.total == total and sc.lines.is_empty(), "nothing is banked by it: %d" % sc.total)
	check(sc.falls == falls, "and it is no fall")
	check(main.session.sim.state == SkaterSim.S.RIDE, "he rolls")
	await _f(120)
	check(sc.lines.is_empty(), "nor later")


func test_r_lying_down() -> void:
	await _practice()
	_grind(1)
	await _f(2)
	main.test_bail()
	await _f(10)
	await _tap("r", 4)
	await _f(6)
	check(main.session.sim.state == SkaterSim.S.RIDE and not main.session.fall.active, "he is up and rolling")
	check(not main.session.score.open, "with nothing")


func test_f_says_what_it_did() -> void:
	await _practice()
	await _tap("f")
	check(not main.practice.marker.is_empty(), "a marker")
	check(main.hud.hint.contains("R"), "it says what comes back to it: '%s'" % main.hud.hint)
	var was: Dictionary = main.practice.marker.duplicate(true)
	await _f(30)
	await _pop()
	await _tap("f", 2)
	check(main.practice.marker == was, "not in the air")
	check(main.hud.hint.contains("roll"), "and it says so: '%s'" % main.hud.hint)
	# with other keys it says those
	for i in 200:
		await tree.process_frame
		if main.session.sim.state == SkaterSim.S.RIDE:
			break
	Bindings.set_key("restart", KEY_T)
	await _f(20)
	await _tap("f")
	check(main.hud.hint.contains("T"), "another key: '%s'" % main.hud.hint)


## The mark is for who practises: not in what is seen again, nor in a picture without the display, which is how one films.
func test_no_mark_in_what_is_seen_again() -> void:
	await _practice()
	await _f(60)
	await _tap("f")
	await _f(40)
	check(main.practice.mark_shown(), "a mark")
	main.go("pause")
	await _f(3)
	check(main.practice.mark_shown(), "behind the page it is there")
	var seen := 0
	for camera in [0, 1, 2]:
		main._watch(main.session.replay.last_clip(20.0), "pause")
		check(main.mode == "watch", "it is seen again")
		main.session.replay.camera = camera
		for i in 8:
			await tree.process_frame
			seen += int(main.practice.mark_shown() or main.practice.ring.is_visible_in_tree())
		main._leave_watch()
		await _f(2)
		check(main.mode == "pause" and main.practice.mark_shown(), "and again when that is over")
	check(seen == 0, "never in what is seen again: %d" % seen)
	main._resume()
	await _f(2)
	check(main.practice.mark_shown(), "he rides on, and it is there")
	main.settings.words = "Off"
	main._apply_settings()
	main.hud.visible = main.hud.on
	await _f(2)
	check(not main.practice.mark_shown(), "not without the display")
	await _tap("f")
	await _f(2)
	check(not main.practice.marker.is_empty() and not main.practice.mark_shown(), "nor one that is set then")
	main.settings.words = "On"
	main._apply_settings()
	main.hud.visible = main.hud.on
	await _f(2)
	check(main.practice.mark_shown(), "with it again")
	main.hud.modulate.a = 0.0
	await _f(2)
	check(not main.practice.mark_shown(), "nor in a film that is made without it (--hud=0)")
	main.hud.modulate.a = 1.0


func test_the_marker_is_drawn_on_the_ground() -> void:
	await _practice()
	check(not main.practice.mark_shown(), "nothing yet")
	await _tap("f")
	await _f(2)
	var m: Dictionary = main.practice.marker
	check(main.practice.mark_shown(), "a mark")
	check(main.practice.ring.global_position.distance_to(Vector3(m.pos[0], m.pos[1], m.pos[2])) < 0.2, "where it was set")
	main.go("title")
	await _f(3)
	check(not main.practice.mark_shown(), "not over the title")
	main.go("run")
	await _f(3)
	check(not main.practice.mark_shown(), "and not in a run")


func test_a_place_from_the_plan() -> void:
	await _practice()
	var s := {"id": "Beside the ledge", "pos": [4.0, 0.0, 6.0], "dir": [1, 0, 0], "speed": 3.5, "zone": ""}
	main.go("pause")
	await _f(12)
	main._open_place("pause")
	await _f(12)
	check(main.screens.place.starts, "practice can begin from the plan")
	main.screens.place.start_here.emit(s, "practice")
	await _f(3)
	check(main.mode == "practice" and main.session.running, "practice: %s" % main.mode)
	check(main.session.sim.pos.distance_to(Vector3(4, 0, 6)) < 1.0, "there: %s" % main.session.sim.pos)
	await _f(90)
	await _tap("r", 4)
	await _f(2)
	check(main.session.sim.pos.distance_to(Vector3(4, 0, 6)) < 1.5, "R comes back there: %s" % main.session.sim.pos)
	# from the title too
	main.go("title")
	await _f(12)
	main._open_place("title")
	check(main.screens.place.starts, "from the title")
	main.screens.place.start_here.emit(s, "practice")
	await _f(3)
	check(main.mode == "practice" and main.session.sim.pos.distance_to(Vector3(4, 0, 6)) < 1.0, "there: %s %s" % [main.mode, main.session.sim.pos])
	# not while a run stands still
	main.go("title")
	main.go("run")
	await _f(12)
	main.go("pause")
	main._open_place("pause")
	check(not main.screens.place.starts, "a run stays a run")


# ---- what the keys do, and how it was -------------------------------------------------------------------

func _keys() -> Array:
	var out: Array = []
	for k: Array in main.practice.keys():
		out.append_array(k[0])
	return out


func test_the_keys_of_the_moment() -> void:
	await _practice()
	await _f(30)
	var k := _keys()
	check(k.has("Space") and k.has("F") and k.has("R"), "rolling: %s" % str(main.practice.keys()))
	check(main.hud.keys.size() >= 4, "and they are on the screen: %d" % main.hud.keys.size())
	check(main.practice.keys().size() <= 8, "no more than that: %d" % main.practice.keys().size())
	drive.send_key("space", true)
	await _f(10)
	check(str(main.practice.keys()).contains("let go"), "crouched: %s" % str(main.practice.keys()))
	check(str(main.practice.keys()).contains("wind up") and _keys().has("Q") and _keys().has("E"), "and what TURN does then: %s" % str(main.practice.keys()))
	drive.send_key("space", false)
	await _f(12)
	k = _keys()
	check(main.session.sim.state == SkaterSim.S.AIR, "in the air")
	check(k.has("J") and k.has("K") and k.has("L") and not k.has("F"), "in the air: %s" % str(k))
	Bindings.set_key("flip", KEY_B)
	check(_keys().has("B") and not _keys().has("J"), "as they are set: %s" % str(_keys()))
	Controls.last_device_pad = true
	check(_keys().has("X"), "gamepad: %s" % str(_keys()))
	Controls.last_device_pad = false
	# not in a run
	main.go("run")
	await _f(10)
	check(main.hud.keys.is_empty() and main.hud.extra.is_empty(), "not in a run")


## Up a wall they do what they do there: POP pushes off it, LOCK takes the lip, forward goes over it; and the list keeps its length.
func test_the_keys_up_a_wall() -> void:
	await _practice()
	var s: SkaterSim = main.session.sim
	for push: bool in [false, true]:
		main.test_place(4.0, 0.0, -71.0, 0.0, 6.0)
		main.session.ext = func(inp: SimInput, _dt: float) -> void:
			inp.clear()
			inp.pop = push and s.state == SkaterSim.S.RIDE
		var flat := ""
		var up := ""
		var most := 0
		for i in 60 * 3:
			await tree.process_frame
			most = maxi(most, main.practice.keys().size())
			if s.state != SkaterSim.S.RIDE:
				break
			if s.up.y > 0.98 and s.pos.z < -72.0 and s.pos.z > -76.0:
				flat = str(main.practice.keys())
			elif s.up.y < 0.5 and s.pos.y > 1.0 and s.vel.y > 0.5:
				up = str(main.practice.keys())
		if push:
			check(flat.contains("let go: jump") and not flat.contains("at the top"), "crouched on the flat: %s" % flat)
			check(up.contains("let go at the top") and not up.contains("let go: jump"), "crouched up the wall: %s" % up)
		else:
			check(flat.contains("hold: crouch") and flat.contains("manual"), "on the flat: %s" % flat)
			check(up.contains("push off it") and up.contains("lip") and not up.contains("manual"), "up the wall: %s" % up)
		check(most <= 8, "no more than that: %d" % most)


func test_they_can_be_put_away() -> void:
	await _practice()
	main.coach.on = false
	await _f(20)
	check(not main.hud.keys.is_empty(), "there")
	await _tap("h")
	await _f(3)
	check(main.hud.keys.is_empty(), "put away")
	await _tap("h")
	await _f(3)
	check(not main.hud.keys.is_empty(), "and back")


## One key does both: the list says which it would be just now, and pressing it does that.
func test_the_list_says_what_h_does() -> void:
	await _practice()
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	main.coach.falls = 9
	check(await _wait_for_lesson(), "a lesson stands there")
	var all: Array = main.hud.keys.map(func(x): return x[1])
	check(all[-1] == "skip the lesson" and not all.has("hide this list"), "with a lesson: %s" % str(all))
	var n := all.size()
	var what: String = main.coach.asking
	await _tap("h")
	check(main.coach.known.has(what), "it skips the lesson")
	await _f(20)
	all = main.hud.keys.map(func(x): return x[1])
	check(main.coach.a <= 0.0, "the lesson is gone")
	check(not all.is_empty() and all[-1] == "hide this list" and not all.has("skip the lesson") and all.size() == n, "without one: %s" % str(all))
	await _tap("h")
	await _f(3)
	check(main.hud.keys.is_empty(), "and it is put away")


## Lying there with a lesson half asked: that key is not for the lesson, which he cannot see.
func test_h_lying_down() -> void:
	await _practice()
	check(await _wait_for_lesson(), "a lesson stands there")
	var what: String = main.coach.asking
	main.test_bail()
	for i in 240:
		await tree.process_frame
		if main.coach.lying() and main.coach.a > 0.5:
			break
	check(main.coach.lying() and main.coach.a > 0.5 and main.session.sim.state == SkaterSim.S.BAIL, "he lies there, and how to get up is said: %.2f" % main.coach.a)
	var all: Array = main.hud.keys.map(func(x): return x[1])
	check(all[-1] == "hide this list", "the list: %s" % str(all))
	await _tap("h")
	check(not main.coach.known.has(what), "'%s' is not taken for learned" % what)
	await _f(3)
	check(main.hud.keys.is_empty(), "the list is put away")


func test_speed_and_timing() -> void:
	await _practice()
	# (no lessons here: one that comes while a line stands there moves it up, which is a change)
	main.coach.on = false
	await _f(30)
	var x: Array = main.practice.extra()
	check(x.size() >= 1 and absf(float(x[0][1]) - main.session.sim.speed()) < 0.4, "speed: %s, %.2f" % [str(x), main.session.sim.speed()])
	await _pop()
	await _tap("j", 8)
	for i in 200:
		await tree.process_frame
		if main.session.sim.state == SkaterSim.S.RIDE:
			break
	await _f(4)
	x = main.practice.extra()
	var all := str(x)
	check(all.contains("Pop"), "how the pop was: %s" % all)
	check(all.contains("Kickflip"), "how the flip was caught: %s" % all)
	check(main.hud.extra == x, "it is on the screen")
	check(not all.contains("not caught"), "caught it was: %s" % all)
	var d := Piece.draws
	main.session.hold(true)
	await _f(20)
	check(Piece.draws - d <= 3, "and not drawn when nothing changes: %d" % (Piece.draws - d))


func _line(what: String) -> String:
	for x: Array in main.practice.extra():
		if x[0] == what:
			return x[1]
	return ""


## What is said about a flip is true while it turns, when it is caught and when it was not.
func test_a_flip_is_told_as_it_was() -> void:
	await _practice()
	var p: Practice = main.practice
	var kick: String = SkaterSim.FLIPS.kickflip.name
	p.on_event({"e": "flip", "id": "kickflip"})
	check(_line("Flip") == kick, "while it turns, its name: '%s'" % _line("Flip"))
	p.on_event({"e": "catch", "id": "kickflip", "n": 2, "clean": true, "to_land": 0.21})
	check(_line("Flip").contains("caught 0.21 s") and not _line("Flip").contains("not"), "caught: '%s'" % _line("Flip"))
	p.on_event({"e": "land", "quality": 2, "kind": "pop"})
	check(_line("Flip").contains("caught 0.21 s"), "it stays when he lands: '%s'" % _line("Flip"))
	p.on_event({"e": "flip", "id": "heelflip"})
	p.on_event({"e": "bail", "why": "feet"})
	check(_line("Flip").contains("not caught"), "he came down with it turning: '%s'" % _line("Flip"))
	# a fall later on says nothing about it
	p.on_event({"e": "flip", "id": "kickflip"})
	p.on_event({"e": "catch", "id": "kickflip", "n": 1, "clean": true, "to_land": 0.1})
	p.on_event({"e": "bail", "why": "wall"})
	check(not _line("Flip").contains("not caught"), "a caught one is caught: '%s'" % _line("Flip"))


## Coming off a kerb is no landing to speak of; how long the crouch was is said of a crouch only.
func test_what_is_said_of_a_pop_and_a_landing() -> void:
	await _practice()
	var p: Practice = main.practice
	p.on_event({"e": "land", "quality": 0, "kind": "roll", "height": 0.0, "drop": 0.12})
	check(_line("Landing") == "", "a kerb: '%s'" % _line("Landing"))
	p.on_event({"e": "land", "quality": 0, "kind": "pop", "height": 0.4, "drop": 0.0})
	check(_line("Landing") == "sketchy", "a jump: '%s'" % _line("Landing"))
	p.on_event({"e": "land", "quality": 2, "kind": "roll", "height": 0.0, "drop": 1.1, "fakie": true})
	check(_line("Landing") == "clean, fakie", "a drop of a metre: '%s'" % _line("Landing"))
	# J on the ground pops at once: nothing was held
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(4)
	p.on_event({"e": "load"})
	p.on_event({"e": "air", "kind": "roll"})
	p.on_event({"e": "pop_start"})
	p.on_event({"e": "pop", "pow": 0.5})
	check(_line("Pop") == "50 %", "nothing held: '%s'" % _line("Pop"))
	# one that came by itself, at the last moment, is told from one that was let go
	p.on_event({"e": "load"})
	p.on_event({"e": "pop_start", "pow": 0.6, "last": true})
	p.on_event({"e": "pop", "pow": 0.6})
	check(_line("Pop").begins_with("60 %") and _line("Pop").ends_with(", went by itself"), "it came by itself: '%s'" % _line("Pop"))
	p.on_event({"e": "load"})
	p.on_event({"e": "pop_start", "pow": 0.6})
	p.on_event({"e": "pop", "pow": 0.6})
	check(_line("Pop").begins_with("60 %") and not _line("Pop").contains("late"), "he let go: '%s'" % _line("Pop"))


## How high an air out of a ramp went is said, so that it can be seen to grow; one on the flat has its pop, and says nothing of it.
func test_how_high_it_was() -> void:
	await _practice()
	var p: Practice = main.practice
	check(_line("Air") == "", "nothing yet: '%s'" % _line("Air"))
	p.on_event({"e": "land", "quality": 2, "kind": "pop", "vert": false, "height": 0.6, "drop": 0.0})
	check(_line("Air") == "", "on the flat: '%s'" % _line("Air"))
	p.on_event({"e": "land", "quality": 2, "kind": "roll", "vert": true, "height": 1.84, "drop": 0.1})
	check(_line("Air") == "1.8 m", "out of a ramp: '%s'" % _line("Air"))
	p.on_event({"e": "land", "quality": 2, "kind": "pop", "vert": true, "height": 2.36, "drop": 0.0})
	check(_line("Air") == "2.4 m", "the next one: '%s'" % _line("Air"))
	p.on_event({"e": "land", "quality": 2, "kind": "pop", "vert": false, "height": 0.5, "drop": 0.0})
	check(_line("Air") == "2.4 m", "it stays there to be bettered: '%s'" % _line("Air"))
	p.begin(main.session.here())
	check(_line("Air") == "", "begun again: '%s'" % _line("Air"))


# ---- lessons -----------------------------------------------------------------------------------------

## What a lesson says can be done with what is in the hands: keys on the keyboard, the stick on a gamepad; nothing is left unnamed.
func test_the_lessons_name_what_is_in_the_hands() -> void:
	for l: Array in Coach.LESSONS:
		for pad in [false, true]:
			var t := Coach.words(l[2], pad)
			check(not t.contains("{") and not t.contains("}"), "%s: every key has its name: '%s'" % [l[0], t])
	var by := {}
	for l: Array in Coach.LESSONS:
		by[l[0]] = l[2]
	# (how a grind is balanced is said while he grinds: prompts.gd, t120)
	check(Coach.words(by.lock, false).contains("Space") and Coach.words(by.lock, false).contains("L"), "how an edge is ground: '%s'" % Coach.words(by.lock, false))
	check(Coach.words(by.manual, false).contains("W and S"), "how a manual is: '%s'" % Coach.words(by.manual, false))
	check(Coach.words(by.manual, true).contains("left stick"), "with the stick: '%s'" % Coach.words(by.manual, true))
	check(Coach.words(by.kerb, false).contains("Space"), "a kerb: '%s'" % Coach.words(by.kerb, false))
	check(Coach.words(by.get("pump", ""), false).contains("Space"), "a wall: '%s'" % Coach.words(by.get("pump", ""), false))
	var ids: Array = Coach.LESSONS.map(func(l): return l[0])
	check(ids.find("pump") == ids.find("grab") + 1, "after the one about grabs: %s" % str(ids))
	# each is done by doing it
	var c := Coach.new()
	c.begin()
	for k: Array in [["pop", {"e": "pop", "pow": 0.4}], ["flip", {"e": "catch", "id": "kickflip"}], ["lock", {"e": "lock"}], ["manual", {"e": "manual"}], ["kerb", {"e": "hop", "h": 0.12}], ["grab", {"e": "grab", "id": "indy"}], ["pump", {"e": "pump", "gain": 0.7}], ["turn", {"e": "revert"}]]:
		check(by.has(k[0]), "a lesson about %s" % k[0])
		c.on_event(k[1])
		check(c.known.has(k[0]), "%s is done by doing it" % k[0])
	var d := Coach.new()
	d.begin()
	d.on_event({"e": "hop", "h": 0.3, "wall": true})
	check(not d.known.has("kerb"), "off a wall is no kerb")


## A spin is done when one that was wound up has come round, a whole turn, and he has ridden away from it (until Nov 29 half of one was enough: the lesson says "a 360 comes round", and
## was ticked on a 180).
func test_a_spin_is_one_that_was_wound_up() -> void:
	var ids: Array = Coach.LESSONS.map(func(l): return l[0])
	check(ids.has("spin") and ids.find("spin") > ids.find("pump") and ids.find("spin") < ids.find("turn"), "among the last: %s" % str(ids))
	if not ids.has("spin"):
		return
	var says: String = Coach.LESSONS[ids.find("spin")][2]
	for k: Array in [[false, "Space", "Q", "E"], [true, "A", "LB", "RB"]]:
		var t := Coach.words(says, k[0])
		check(t.contains("Hold %s and %s or %s together" % [k[1], k[2], k[3]]), "with what is in the hands, and both at once: '%s'" % t)
		check(t.contains("until you land"), "and how long: '%s'" % t)
	var c := Coach.new()
	var sim := SkaterSim.new()
	c.begin()
	# [what, degrees, wound, how it ended, is that it]
	# (not wound up it is one all the same since Nov 29: off a ramp a fifth fresh person made a 360, was paid for it, and was told "A 180")
	for k: Array in [["not wound up", 360.0, 0.0, "land", true], ["hardly", 340.0, 0.3, "land", true], ["he fell", 362.0, 1.0, "bail", false],
			["after a fall, one that was not wound up", 355.0, 0.0, "land", true], ["a short one", 60.0, 1.0, "land", false], ["onto an edge", 180.0, 1.0, "lock", false],
			["half a turn", 180.0, 1.0, "land", false], ["a whole one to the right", 352.0, 1.0, "land", true], ["a whole one, the other way", -358.0, 0.8, "land", true]]:
		c.known.erase("spin")
		sim.state = SkaterSim.S.AIR
		sim.spin_wound = k[2]
		c.on_event({"e": "air", "kind": "pop"})
		_roll(c, sim, 0.1)
		sim.state = SkaterSim.S.RIDE
		c.on_event({"e": k[3], "spin": k[1], "kind": "pop"})
		check(c.known.has("spin") == k[4], "%s: %s" % [k[0], str(c.known.has("spin"))])
		_roll(c, sim, 0.1)


## In the game: TURN and POP together, whichever goes down first, TURN kept to the landing, is a 360 that is landed, and the lesson is done.
## TURN with the jump is a fall, and he is told why.
func test_a_real_360() -> void:
	await _practice()
	var s: SkaterSim = main.session.sim
	for from: float in [0.8, 0.46, 0.4, 0.33]:
		var wound := from < 0.6
		main.coach.known.erase("spin")
		main.test_place(0.6, 0.0, 12.0, 0.0, 5.0)
		await _f(2)
		var at := {"t": 0.0, "was": false, "down": false, "spin": 0.0, "told": "", "fell": false}
		main.session.ext = func(inp: SimInput, dt: float) -> void:
			inp.clear()
			at.t += dt
			if s.state == SkaterSim.S.AIR:
				at.was = true
				at.spin = s.spin_total
			elif at.was:
				at.down = true
			inp.pop = at.t > 0.4 and at.t < 0.8
			inp.right = not at.down and at.t > from
		for i in 150:
			await tree.process_frame
			at.fell = at.fell or s.state == SkaterSim.S.BAIL
			if not main.hud.fell.is_empty() and at.t < 2.4:
				at.told = str(main.hud.fell)
		check(at.down, "%s: he has jumped and come down" % ("wound up" if wound else "not"))
		info["spin, TURN %.2f s after POP" % (from - 0.4)] = int(absf(at.spin))
		if wound:
			check(not at.fell and absf(at.spin) > 320.0 and main.coach.known.has("spin"), "wound up: %d degrees, fell %s, done %s" % [int(at.spin), str(at.fell), str(main.coach.known.has("spin"))])
			check(_line("Spin").contains("wound up"), "and how it was: '%s'" % _line("Spin"))
		else:
			check(at.fell and at.told.contains("For a 360 hold"), "with the pop: %d degrees, %s" % [int(at.spin), at.told])
			check(not main.coach.known.has("spin"), "that is not it")
			check(_line("Spin") != "" and not _line("Spin").contains("wound up"), "and how it was: '%s'" % _line("Spin"))
		for i in 600:
			if s.state == SkaterSim.S.RIDE:
				break
			await tree.process_frame


## How far a spin came is said when he is down again: in degrees, and whether it was wound up; nothing of one he did not mean.
func test_how_far_a_spin_came() -> void:
	await _practice()
	var p: Practice = main.practice
	var s: SkaterSim = main.session.sim
	main.session.hold(true)
	for k: Array in [[12.0, 0.0, "land", ""], [184.0, 0.0, "land", "184"], [-361.0, 1.0, "land", "361, wound up"], [320.0, 0.6, "land", "320, half wound up"], [270.0, 0.0, "bail", "270"]]:
		p.spin = ""
		p.on_event({"e": "air", "kind": "pop"})
		s.spin_total = k[0]
		s.spin_wound = k[1]
		p.on_event({"e": k[2], "spin": k[0], "why": "Landed sideways", "kind": "pop", "quality": 1, "height": 0.4, "drop": 0.0})
		check(_line("Spin") == k[3], "%s: '%s'" % [str(k), _line("Spin")])
	# a fall long after it says nothing of it
	p.spin = ""
	s.spin_total = 270.0
	p.on_event({"e": "bail", "why": "Hit the wall"})
	check(_line("Spin") == "", "rolling into a wall: '%s'" % _line("Spin"))
	# nor does one off the rail it was turned on to
	p.on_event({"e": "air", "kind": "pop"})
	s.spin_total = 184.0
	p.on_event({"e": "lock", "type": "5050", "group": 3})
	p.on_event({"e": "bail", "why": "Caught the edge"})
	check(_line("Spin") == "", "off a rail: '%s'" % _line("Spin"))
	p.spin = "361"
	p.begin(p.from)
	check(_line("Spin") == "", "begun again: '%s'" % _line("Spin"))


## A coach without a game: so many seconds of him rolling on the flat (or through a curve).
func _roll(c: Coach, sim: SkaterSim, secs: float) -> void:
	for i in int(round(secs * 60.0)):
		c.tick(1.0 / 60.0, sim)


func _curve(c: Coach, sim: SkaterSim, push := false) -> void:
	sim.curve_acc = 7.0
	sim.up = Vector3(0, 0.75, sqrt(1.0 - 0.75 * 0.75))
	sim.loading = push
	_roll(c, sim, 0.25)
	if push:
		c.on_event({"e": "pump", "gain": 0.9})
	sim.curve_acc = 0.0
	sim.up = Vector3.UP
	sim.loading = false
	_roll(c, sim, 0.5)


## Until the next lesson stands there: which it is.
func _asks(c: Coach, sim: SkaterSim, most := 60.0) -> String:
	var t := 0.0
	while t < most and c.a > 0.0:
		_roll(c, sim, 0.1)
		t += 0.1
	while t < most and c.a < 0.5:
		_roll(c, sim, 0.1)
		t += 0.1
	return c.asking if c.a >= 0.5 else "nothing"


## Who rides up walls and does not push off them is told of it there, and not when he has done everything else before: in two minutes
## nobody comes to the eighth of nine.
func test_at_a_wall_he_is_told_about_walls() -> void:
	var c := Coach.new()
	var sim := SkaterSim.new()
	c.begin()
	# (what multiplies comes after the grind since round 4, and here it is known)
	c.known["link"] = true
	_pushed(c, sim)
	check(_asks(c, sim) == "pop", "first a jump: '%s'" % c.asking)
	for i in 4:
		_curve(c, sim)
	check(_asks(c, sim) == "pop", "which he has to be able to do first: '%s'" % c.asking)
	c.on_event({"e": "pop", "pow": 0.4})
	check(_asks(c, sim) == "pump", "then what he is just doing: '%s'" % c.asking)
	# it was there to be read: then the others have their turn, until he has been up two more
	# (the grind comes right after the jump since Nov 29)
	check(_asks(c, sim) == "lock", "he did not do it; the next one: '%s'" % c.asking)
	c.on_event({"e": "lock"})
	check(_asks(c, sim) == "flip", "and the next: '%s'" % c.asking)
	_curve(c, sim)
	_curve(c, sim)
	c.on_event({"e": "catch", "id": "kickflip"})
	check(_asks(c, sim) == "pump", "two more walls, and it is asked again: '%s'" % c.asking)
	c.on_event({"e": "pump", "gain": 0.6})
	check(c.known.has("pump"), "done by doing it")
	for i in 4:
		_curve(c, sim)
	check(_asks(c, sim) == "manual", "and not asked again: '%s'" % c.asking)


## He pushes until that is done (Nov 29: the first of all; here it is not what it is about).
func _pushed(c: Coach, sim: SkaterSim) -> void:
	sim._bits = SkaterSim.B_PUSH
	_roll(c, sim, 1.1)
	sim._bits = 0
	check(c.known.has("push"), "he has pushed")


## The third fresh person rolled for fifty seconds before it found by guessing that he can be made to push: that is the first of all, in five words,
## and it is gone when he has held it for a second. A tap is no push, and what is held in the air or lying is none.
func test_the_first_of_all_is_to_push() -> void:
	check(Coach.LESSONS[0][0] == "push", "the first: %s" % str(Coach.LESSONS[0]))
	# (W and the stick up are the nose manual as well: "W is push and also nose manual", the fresh player of round 5; the push with the key that does only that is the one to learn)
	check(Coach.words(Coach.LESSONS[0][2], false) == "Hold Shift: push", "'%s'" % Coach.words(Coach.LESSONS[0][2], false))
	check(Coach.words(Coach.LESSONS[0][2], true) == "Hold RT: push", "'%s'" % Coach.words(Coach.LESSONS[0][2], true))
	for how: String in ["push", "stick", "stands"]:
		var c := Coach.new()
		var sim := SkaterSim.new()
		sim._in = SimInput.new()
		c.begin()
		check(_asks(c, sim) == "push", "it is asked first: '%s'" % c.asking)
		check(c.text == "Hold Shift: push", "'%s'" % c.text)
		check(c.target == null, "it can be done anywhere")
		# taps
		for i in 6:
			sim._bits = SkaterSim.B_PUSH
			_roll(c, sim, 0.2)
			sim._bits = 0
			_roll(c, sim, 0.1)
		check(not c.known.has("push"), "taps are no push")
		# in the air, and lying
		for st: int in [SkaterSim.S.AIR, SkaterSim.S.BAIL]:
			sim.state = st
			sim._bits = SkaterSim.B_PUSH
			for i in 120:
				c.tick(1.0 / 60.0, sim)
			sim._bits = 0
			check(not c.known.has("push"), "state %d: none" % st)
		sim.state = SkaterSim.S.RIDE
		if how == "stick":
			sim._in.y = 0.8
		else:
			sim._bits = SkaterSim.B_PUSH
		_roll(c, sim, 0.8)
		check(not c.known.has("push"), "not yet")
		_roll(c, sim, 0.3)
		check(c.known.has("push"), "%s: a second of it, and it is done" % how)
		var t := 0.0
		while c.a > 0.0 and t < 2.0:
			_roll(c, sim, 0.05)
			t += 0.05
		check(t < 0.4, "and gone: %.2f s" % t)
		check(_asks(c, sim, 1.2) == "pop", "and soon it is the jump: '%s'" % c.asking)
	# who pushes before it is asked is not asked
	var d := Coach.new()
	var sm := SkaterSim.new()
	d.on = false
	_pushed(d, sm)
	d.on = true
	d.begin()
	check(_asks(d, sm) == "pop", "he knows: '%s'" % d.asking)


func test_what_is_no_wall_asks_for_nothing() -> void:
	# one wall only; a bank, which has no curve; the curve at the foot of one; walls that he does push off
	# (who knows about the air is told about the lip there, since there is a lesson about it: t76; who knows both is told nothing)
	for how: String in ["one", "bank", "foot", "pushed", "known"]:
		var c := Coach.new()
		var sim := SkaterSim.new()
		c.begin()
		c.known["stall"] = how in ["pushed", "known"]
		if not c.known["stall"]:
			c.known.erase("stall")
		c.known["push"] = true
		c.on_event({"e": "pop", "pow": 0.4})
		check(_asks(c, sim) == "lock", "first a grind: '%s'" % c.asking)
		match how:
			"one":
				_curve(c, sim)
			"bank":
				for i in 5:
					sim.up = Vector3(0, 0.85, sqrt(1.0 - 0.85 * 0.85))
					_roll(c, sim, 0.1)
					sim.up = Vector3.UP
					_roll(c, sim, 0.1)
			"foot":
				for i in 5:
					sim.curve_acc = 6.0
					sim.up = Vector3(0, 0.88, sqrt(1.0 - 0.88 * 0.88))
					_roll(c, sim, 0.1)
					sim.curve_acc = 0.0
					sim.up = Vector3.UP
					_roll(c, sim, 0.1)
			"pushed":
				_curve(c, sim, true)
				_curve(c, sim, true)
			"known":
				c.known["pump"] = true
				_curve(c, sim)
				_curve(c, sim)
		check(_asks(c, sim) == "lock", "%s, so a grind once more: '%s'" % [how, c.asking])
	# in a run that is not the first nothing is asked
	var d := Coach.new()
	var sm := SkaterSim.new()
	d.begin()
	d.on = false
	for i in 4:
		_curve(d, sm)
	check(_asks(d, sm) == "nothing", "no lessons, no walls: '%s'" % d.asking)
	# and what he did before it began is not counted
	var e := Coach.new()
	for i in 2:
		e.begin()
		e.known["push"] = true
		e.on_event({"e": "pop", "pow": 0.4})
		check(_asks(e, sm) == "lock", "first a grind: '%s'" % e.asking)
		_curve(e, sm)
	check(_asks(e, sm) == "lock", "one in each of two runs: '%s'" % e.asking)


## Somebody who is nowhere near a kerb, or a wall, is not asked for one for ever: each is asked twice, and then nothing is said until the next
## run or the next time in practice (the rehearsal: the last one's sentence stood there through all of practice).
func test_what_is_not_done_is_not_asked_for_ever() -> void:
	var c := Coach.new()
	var sim := SkaterSim.new()
	c.begin()
	var asked: Array = []
	for i in Coach.LESSONS.size() * 2 + 2:
		asked.append(_asks(c, sim))
	var want: Array = []
	for l: Array in Coach.LESSONS:
		want.append_array([l[0], l[0]])
	want.append_array(["nothing", "nothing"])
	check(asked == want, "each twice, and no more: %s" % str(asked))
	check(c.known.is_empty() and c.done_n == 0 and not c.text.begins_with("That is all"), "nothing of it is done by waiting: '%s'" % c.text)
	# one that is done in between is not asked again
	# (that is for three minutes, which have gone by here: t76)
	c._since.clear()
	c.away.clear()
	c.begin()
	check(_asks(c, sim) == "push", "the next time from the first: '%s'" % c.asking)
	c.known["push"] = true
	c.on_event({"e": "pop", "pow": 0.4})
	c.on_event({"e": "catch", "id": "kickflip"})
	check(_asks(c, sim) == "lock" and _asks(c, sim) == "lock", "what is done is done: '%s'" % c.asking)


## A real push through the curve of a real wall is what it asks for.
func test_a_push_up_a_wall() -> void:
	await _practice()
	var s: SkaterSim = main.session.sim
	for push: bool in [false, true]:
		main.coach.known.erase("pump")
		main.test_place(4.0, 0.0, -71.0, 0.0, 6.5)
		main.session.ext = func(inp: SimInput, _dt: float) -> void:
			inp.clear()
			inp.pop = push and s.state == SkaterSim.S.RIDE and s.pos.y < 2.0
		for i in 60 * 4:
			await tree.process_frame
			if s.state == SkaterSim.S.BAIL:
				break
		check(main.coach.known.has("pump") == push, "with POP held up it, and without: %s" % str(push))


## A place with a Guide Wall that begins at x 0 and goes on to x 17, and a ledge beside it; and a coach who knows of them.
func _guided() -> Coach:
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0, -0.25), Vector3(1, 0.33, -0.25), Vector3(1.6, 0.42, -0.25), Vector3(17, 0.42, -0.25)]), "ledge", "steel", Vector3(0, 0, -1), Vector3.UP, 0.0, false, "", 184)
	es.add_polyline(PackedVector3Array([Vector3(0, 0, 0.25), Vector3(1, 0.33, 0.25), Vector3(1.6, 0.42, 0.25), Vector3(17, 0.42, 0.25)]), "ledge", "steel", Vector3(0, 0, 1), Vector3.UP, 0.0, false, "", 184)
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 6), Vector3(17, 0.4, 6)]), "ledge", "granite", Vector3(0, 0, 1), Vector3.UP, 0.0, false, "", 5)
	var c := Coach.new()
	c.know({184: "Guide Wall", 5: "Planter One"}, es)
	c.begin()
	c.on = false
	c.known = {"pop": true}
	return c


## He rolls from here for so many seconds: where he was when it stood there to be read ([] when it never did).
func _rolls(c: Coach, from: Vector3, vel: Vector3, secs: float, sim := SkaterSim.new()) -> Array:
	sim.pos = from
	sim.vel = vel
	var out: Array = []
	for i in int(round(secs * 60.0)):
		sim.pos += vel / 60.0
		c.tick(1.0 / 60.0, sim)
		if c.a > 0.5 and c.asking == "Guide Wall":
			out.append(sim.pos)
	return out


## The Guide Wall lies on the way from the start, and LOCK alone does nothing at it: who comes at it and has never been on it is told what
## it wants, in time to read it, and it is gone when he is there.
func test_who_comes_at_the_guide_wall_is_told() -> void:
	var c := _guided()
	var seen := _rolls(c, Vector3(-40, 0, 1.4), Vector3(6.5, 0, 0), 9.0)
	check(not seen.is_empty(), "it is said")
	if seen.is_empty():
		return
	var t: float = -(seen[0] as Vector3).x / 6.5
	between(t, 1.9, 3.2, "seconds before he is there")
	check((seen[-1] as Vector3).x < 4.0, "gone when he is there: x %.1f" % (seen[-1] as Vector3).x)
	for k: Array in [[false, "Space", "L"], [true, "A", "Y"]]:
		var w := Coach.words(Coach.PLACES["Guide Wall"], k[0])
		check(w.contains("Guide Wall") and w.contains(k[1]) and w.contains(k[2]) and not w.contains("{"), "by the keys: '%s'" % w)
	check(not c.listed(), "it is no lesson of the list")
	# it can be skipped
	var d := _guided()
	_rolls(d, Vector3(-40, 0, 1.4), Vector3(6.5, 0, 0), 4.6)
	check(d.stands() and d.asking == "Guide Wall", "it stands: '%s'" % d.asking)
	check(d.skip(), "and can be skipped")
	_rolls(d, Vector3(40, 0, 0), Vector3(6.5, 0, 0), 12.0)
	check(_rolls(d, Vector3(-40, 0, 1.4), Vector3(6.5, 0, 0), 9.0).is_empty(), "for good")


func test_who_is_not_told_about_the_guide_wall() -> void:
	# [why not, from where, how fast and where to, what he knows]
	for k: Array in [["he cannot jump yet", Vector3(-40, 0, 1.4), Vector3(6.5, 0, 0), {}], ["he rides away from it", Vector3(-3, 0, 1.4), Vector3(-6.5, 0, 0), {"pop": true}],
			["he goes by five metres beside it", Vector3(-40, 0, 5.4), Vector3(6.5, 0, 0), {"pop": true}], ["he goes across", Vector3(-9, 0, -30), Vector3(0.6, 0, 6.5), {"pop": true}],
			["he hardly rolls", Vector3(-8, 0, 1.4), Vector3(1.2, 0, 0), {"pop": true}], ["he is a floor below it", Vector3(-40, -3.5, 1.4), Vector3(6.5, 0, 0), {"pop": true}], ["he has been on it", Vector3(-40, 0, 1.4), Vector3(6.5, 0, 0), {"pop": true, "Guide Wall": true}]]:
		var c := _guided()
		c.known = k[3]
		check(_rolls(c, k[1], k[2], 9.0).is_empty(), k[0])
		check(c.a <= 0.0 and c._told.is_empty(), "%s: not for a moment, and it does not count: %.2f, %s" % [k[0], c.a, str(c._told)])
	# what he is on is told from what is beside it
	var d := _guided()
	d.on_event({"e": "lock", "group": 5})
	check(not d.known.has("Guide Wall"), "another ledge")
	d.on_event({"e": "lock", "group": 184})
	check(d.known.has("Guide Wall"), "that one")
	# nothing is said to who wants nothing said, nor while there is something else to look at
	var e := _guided()
	e.may = false
	check(_rolls(e, Vector3(-40, 0, 1.4), Vector3(6.5, 0, 0), 9.0).is_empty(), "lessons are off")
	var sim := SkaterSim.new()
	var f := _guided()
	var said := false
	sim.vel = Vector3(6.5, 0, 0)
	sim.pos = Vector3(-40, 0, 1.4)
	for i in 60 * 9:
		sim.pos += sim.vel / 60.0
		f.tick(1.0 / 60.0, sim, false)
		said = said or f.a > 0.0
	check(not said, "a line is open")
	# a lesson that stands there stays
	var g := _guided()
	g.on = true
	g.known["push"] = true
	check(_asks(g, sim) == "lock", "a lesson: '%s'" % g.asking)
	_rolls(g, Vector3(-30, 0, 1.4), Vector3(6.5, 0, 0), 2.0)
	check(g.asking == "lock", "and it stays: '%s'" % g.asking)
	# and there is nothing to be said where there is none
	var h := Coach.new()
	h.know({5: "Planter One"}, EdgeSet.new())
	h.begin()
	h.on = false
	h.known = {"pop": true}
	check(_rolls(h, Vector3(-40, 0, 1.4), Vector3(6.5, 0, 0), 9.0).is_empty(), "no such place")


## Not at every turn, though he never does it.
func test_the_guide_wall_is_told_a_few_times() -> void:
	var c := _guided()
	var n := 0
	for i in 12:
		n += int(not _rolls(c, Vector3(-40, 0, 1.4), Vector3(6.5, 0, 0), 9.0).is_empty())
		c.begin()
		c.on = false
	between(n, 2, 4, "so often")
	check(not c.known.has("Guide Wall"), "it is not known by waiting")


func _wait_for_lesson(most := 900) -> bool:
	for i in most:
		await tree.process_frame
		if main.coach.a > 0.5:
			return true
	return false


## From pressing start on: within a second it stands there what to do, and whoever reads it and does it has landed something, with its
## name and what it is worth, in half of the ten seconds there are for it.
func test_the_first_ten_seconds() -> void:
	await _game()
	# (how to push is asked before it since Nov 29, and takes its time: test_the_first_ten_seconds_with_the_push. Here it is done already)
	main.coach.known["push"] = true
	main.from = "run"
	main.go("howto")
	await _f(40)
	drive.send_key("enter", true)
	await _f(3)
	drive.send_key("enter", false)
	var t := 0
	while main.mode != "run" and t < 60:
		await _f(1)
		t += 1
	while main.coach.a < 0.5 and t < 600:
		await _f(1)
		t += 1
	check(t <= 60, "what to do can be read after %.2f s" % (t / 60.0))
	check(main.coach.asking == "pop" and main.coach.text.contains("Space"), "a jump: '%s'" % main.coach.text)
	var landed: Array = []
	main.session.scored.connect(func(f: Dictionary) -> void:
		if f.k == "trick":
			landed.append([f.get("name", ""), int(f.get("pts", 0))]))
	# he reads for a second and a half, and does it
	await _f(90)
	drive.send_key("space", true)
	await _f(27)
	drive.send_key("space", false)
	t += 90 + 27
	while landed.is_empty() and t < 600:
		await _f(1)
		t += 1
	check(t <= 300, "something is landed after %.2f s: %s" % [t / 60.0, str(landed)])
	await _f(6)
	Ink.spy = []
	main.hud.redraw_all()
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.5).map(func(x): return String(x[0]))
	Ink.spy = null
	check(not landed.is_empty() and int(landed[0][1]) > 0 and w.has(String(landed[0][0])), "and stands there: %s, %s" % [str(landed), str(w)])
	# what comes next does not wait until his one jump is banked and gone: he has time to do that, too. But he sees first what he has done
	# (round 4, Nov 29: the lesson never stands over a line; in the first thirty seconds of the first run of all it does, over a small one, at its own place: the seventh fresh person, who had to wait for it, made its first
	# line of five tricks after 1:09 and not after 17 s)
	main.coach.known["link"] = true
	var at := t
	var gone := 0
	while main.coach.a > 0.0 and gone < 60:
		await _f(1)
		gone += 1
	var none := 0
	while main.coach.a <= 0.0 and none < 120:
		await _f(1)
		none += 1
	t += gone + none
	check(gone < 30 and 8 + gone + none >= 20, "he sees what he has landed: the lesson that is done is gone, and the next comes %d pictures after he is down" % (8 + gone + none))
	# (the edge is next since Nov 29: by its lesson, or drawn at it when he is at one)
	while (main.coach.a < 0.8 or main.coach.asking != "lock") and main.hud.prompts.a < 0.8 and t < 600:
		await _f(1)
		t += 1
	check(t - at <= 120, "the next can be read %.2f s after it" % ((t - at) / 60.0))
	await _f(90)
	drive.send_key("space", true)
	await _f(27)
	drive.send_key("space", false)
	await _f(5)
	drive.send_key("j", true)
	await _f(20)
	drive.send_key("j", false)
	t += 90 + 27 + 5 + 20
	while not landed.any(func(x): return String(x[0]).contains("flip")) and t < 600:
		await _f(1)
		t += 1
	check(landed.any(func(x): return String(x[0]).contains("flip")) and t < 560, "a flip after %.2f s: %s" % [t / 60.0, str(landed)])


## The same for who knows nothing: he reads how to push and does it, then how to jump and does that, and has landed something within the ten
## seconds of the order (PROMPT.md). The flip is for afterwards.
func test_the_first_ten_seconds_with_the_push() -> void:
	await _game()
	main.from = "run"
	main.go("howto")
	await _f(40)
	drive.send_key("enter", true)
	await _f(3)
	drive.send_key("enter", false)
	var t := 0
	while main.mode != "run" and t < 60:
		await _f(1)
		t += 1
	while main.coach.a < 0.5 and t < 600:
		await _f(1)
		t += 1
	check(t <= 60 and main.coach.asking == "push" and main.coach.text == "Hold Shift: push", "how to push, after %.2f s: '%s'" % [t / 60.0, main.coach.text])
	var landed: Array = []
	main.session.scored.connect(func(f: Dictionary) -> void:
		if f.k == "trick":
			landed.append([f.get("name", ""), int(f.get("pts", 0))]))
	await _f(60)
	t += 60
	var v0: float = main.session.sim.vel.length()
	drive.send_key("w", true)
	while (main.coach.asking != "pop" or main.coach.a < 0.5) and t < 600:
		await _f(1)
		t += 1
	drive.send_key("w", false)
	check(main.coach.known.has("push") and main.session.sim.vel.length() > v0 + 0.5, "he is faster: %.1f, %.1f m/s" % [v0, main.session.sim.vel.length()])
	info["how to jump stands there after, s"] = t / 60.0
	await _f(90)
	drive.send_key("space", true)
	await _f(27)
	drive.send_key("space", false)
	t += 117
	while landed.is_empty() and t < 900:
		await _f(1)
		t += 1
	info["something is landed after, s"] = t / 60.0
	check(t <= 480, "something is landed after %.2f s: %s" % [t / 60.0, str(landed)])


func test_one_thing_at_a_time() -> void:
	await _practice()
	check(main.coach.on, "in practice there are lessons")
	check(await _wait_for_lesson(), "the first comes by itself")
	check(main.coach.asking == "push", "how to push: '%s'" % main.coach.text)
	main.coach._learned("push")
	await _f(60)
	check(await _wait_for_lesson(), "the next")
	var first: String = main.coach.text
	check(first.contains("Space"), "a jump: '%s'" % first)
	check(main.coach.of >= 5 and main.coach.done_n == 1, "marks: %d of %d" % [main.coach.done_n, main.coach.of])
	await _pop()
	await _f(6)
	check(main.coach.known.has("pop") and main.coach.done_n == 2, "done is done: %s" % str(main.coach.known))
	# (the grind, which is next, asks to ride to an edge: here it is done already)
	main.coach.on_event({"e": "lock"})
	main.coach.known["link"] = true
	await _f(60)
	check(await _wait_for_lesson(), "the next one")
	check(main.coach.text != first and main.coach.text.contains("J"), "the flip: '%s'" % main.coach.text)
	# other keys
	Bindings.set_key("flip", KEY_B)
	await _f(3)
	check(main.coach.text.contains("B"), "said with the keys as they are: '%s'" % main.coach.text)


func test_a_lesson_can_be_skipped_and_then_there_are_none() -> void:
	await _practice()
	main.coach.falls = 9                 # (nothing is said about getting up)
	main.coach.stood = Coach.STAND_TIMES  # (nor about how to roll on from standing: since m60 he who has fallen is put back standing, and he falls here, nobody steering; test_who_is_put_back_is_told_how_to_go_on)
	main.coach._sites = {}               # (nor is it asked what there is to do it on: t76)
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	var seen: Array = []
	# (as many as there are, the last word, and one more: there are two more lessons than there were when this was a number)
	for k in Coach.LESSONS.size() + 2:
		# (he goes on rolling)
		main.test_place(0.6, 0.0, 12.0, 0.0, 5.0)
		if not await _wait_for_lesson(700):
			break
		check(not seen.has(main.coach.text), "never the same twice: '%s'" % main.coach.text)
		seen.append(main.coach.text)
		if main.coach.asking == "":
			break
		await _tap("h")
		await _f(40)
	check(seen.size() == Coach.LESSONS.size() + 1, "all of them: %s" % str(seen))
	check(main.coach.asking == "", "the last word")
	await _f(60 * 9)
	check(main.coach.a == 0.0, "and then nothing")
	await _f(60 * 12)
	check(main.coach.a == 0.0, "for good: '%s'" % main.coach.text)


## Who has fallen is put back on his board and stands (m60; he was put back rolling). How he goes on is said to him there and then, so often to the same player and no more; and it goes when he does.
func test_who_is_put_back_is_told_how_to_go_on() -> void:
	await _game()
	main.scores.runs = 0
	main.go("run")
	main.coach.stood = 0
	await _f(120)
	var sim: SkaterSim = main.session.sim
	for k in Coach.STAND_TIMES + 1:
		main.test_bail()
		await _f(60)
		await _tap("space", 4)
		await _f(10)
		await _tap("space", 4)
		for i in 400:
			if sim.state == SkaterSim.S.RIDE:
				break
			await _f(1)
		check(sim.state == SkaterSim.S.RIDE and sim.stands, "fall %d: he stands" % k)
		var n := 0
		while n < 150 and not (main.coach.a > 0.5 and main.coach.text == "W: push"):
			await _f(1)
			n += 1
		if k == Coach.STAND_TIMES:
			check(n == 150, "the fourth time it is not said")
			break
		check(n / 60.0 <= 1.0, "fall %d: it is said after %.2f s" % [k, n / 60.0])
		Ink.spy = []
		main.hud.redraw_all()
		await _f(2)
		var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.05)
		Ink.spy = null
		for x: Array in w:
			for y: Array in w:
				if x[1] != y[1] and x[0] == "W: push":
					check(not (x[1] as Rect2).grow(-2.0).intersects((y[1] as Rect2).grow(-2.0)), "fall %d: it lies on '%s'" % [k, y[0]])
		drive.send_key("w", true)
		for i in 30:
			await _f(1)
		check((main.coach.a < 0.1 or main.coach.text != "W: push") and Vector2(sim.vel.x, sim.vel.z).length() > 0.3, "fall %d: it goes, and he does: '%s' %.2f, %.2f m/s" % [k, main.coach.text, main.coach.a, Vector2(sim.vel.x, sim.vel.z).length()])
		await _f(40)
		drive.send_key("w", false)
		await _f(30)


func test_only_on_the_first_run() -> void:
	await _game()
	main.go("run")
	check(main.coach.on, "on the first run")
	main.scores.runs = 3
	# (who has never ground is told where in any run, since Nov 29: t120)
	main.scores.grinds["n"] = 1
	main.go("run")
	check(not main.coach.on, "not on the fourth")
	await _f(60 * 8)
	check(main.coach.a == 0.0, "nothing is said")
	main.go("practice")
	check(main.coach.on, "in practice")
	main.settings.lessons = "Off"
	main._apply_settings()
	main.go("practice")
	check(not main.coach.on, "not when they are off")


func test_never_in_the_way() -> void:
	await _practice()
	check(await _wait_for_lesson(), "a lesson")
	_grind(1)
	await _f(45)
	check(main.session.score.open, "a line is open")
	check(main.coach.a <= 0.0, "no lesson over it: %.2f" % main.coach.a)
	Ink.spy = []
	main.hud.redraw_all()
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.05)
	Ink.spy = null
	check(w.size() >= 4, "there is writing to look at: %d pieces" % w.size())
	for x: Array in w:
		for y: Array in w:
			if x[1] != y[1]:
				check(not (x[1] as Rect2).grow(-2.0).intersects((y[1] as Rect2).grow(-2.0)), "'%s' lies on '%s'" % [x[0], y[0]])


func _late_pop(late := true) -> void:
	main.session.happened.emit({"e": "air", "t": 0.0, "pos": main.session.sim.pos, "kind": "pop", "late": late, "vert": false, "group": 0})


const LATE_WORDS := "Let go of Space at the edge:\na pop that comes by itself pays half"


## A pop that comes by itself: the second time he is told how not to, once and never again, also long after the first run.
func test_late_pops_are_told_of_once() -> void:
	await _game()
	for l: Array in Coach.LESSONS:
		main.coach.known[l[0]] = true
	main.scores.runs = 3
	# (in practice: in a timed run there are no lessons but the six of the first minute, round 6)
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(30)
	_late_pop()
	await _f(60 * 5)
	check(main.coach.a == 0.0, "after the first nothing is said: '%s'" % main.coach.text)
	_late_pop(false)
	_late_pop()
	check(await _wait_for_lesson(600), "after the second it is")
	check(main.coach.text == LATE_WORDS, "'%s'" % main.coach.text)
	var k: Array = (main.hud._piece("coach") as Piece).key
	check(int(k[3]) == 0, "it is no lesson of the list, there are no marks: %s" % str(k))
	Ink.spy = []
	main.hud.redraw_all()
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.05).map(func(x): return String(x[0]))
	Ink.spy = null
	check(Array(LATE_WORDS.split("\n")).all(func(x): return w.has(x)) and w.any(func(x): return x.contains("skips it")), "it is written, and can be skipped: %s" % str(w))
	# it goes by itself when it has been there long enough to be read (he goes on rolling), and that was it
	var read := 0
	for i in 60 * 14:
		if i % 120 == 0:
			main.test_place(0.6, 0.0, 12.0, 0.0, 5.0)
		await tree.process_frame
		read += int(main.coach.a > 0.5)
		if main.coach.a <= 0.0 and main.coach.known.has("late"):
			break
	check(main.coach.a == 0.0 and main.coach.known.has("late"), "it goes, and is known: %s" % str(main.coach.known))
	check(read > 60 * 4 and read < 60 * 7, "after some five seconds: %.1f" % (read / 60.0))
	for i in 3:
		_late_pop()
	main.test_place(0.6, 0.0, 12.0, 0.0, 5.0)
	await _f(60 * 5)
	check(main.coach.a == 0.0, "it is not said again: '%s'" % main.coach.text)
	main.go("run")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	_late_pop()
	_late_pop()
	await _f(60 * 5)
	check(main.coach.a == 0.0, "nor in the next run")


func test_late_pops_are_counted_over_runs() -> void:
	await _game()
	for l: Array in Coach.LESSONS:
		main.coach.known[l[0]] = true
	main.scores.runs = 1
	main.go("run")
	_late_pop()
	main._save_files()
	check(int(main.scores.late) == 1, "the first is kept: %s" % str(main.scores.late))
	# (the lesson of it comes in practice: in a timed run there are none but the six of the first minute, round 6)
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(20)
	_late_pop()
	check(await _wait_for_lesson(600) and main.coach.text == LATE_WORDS, "the second comes in another run: '%s'" % main.coach.text)
	# skipped is done
	await _tap("h")
	await _f(30)
	check(main.coach.known.has("late") and main.coach.a == 0.0, "skipped")


## Done right, it is done; and a jump that comes at once, before it can be read, is not.
func test_a_good_pop_is_all_it_asks_for() -> void:
	await _game()
	for l: Array in Coach.LESSONS:
		main.coach.known[l[0]] = true
	main.scores.runs = 1
	# (in practice: in a timed run there are no lessons but the six of the first minute, round 6)
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(20)
	_late_pop()
	_late_pop()
	check(await _wait_for_lesson(600), "it is said")
	_late_pop(false)
	check(not main.coach.known.has("late"), "he cannot have read it yet")
	await _f(60 * 3)
	_late_pop(false)
	check(main.coach.known.has("late"), "now he has")


func test_no_word_of_it_where_there_are_to_be_none() -> void:
	await _game()
	main.settings.lessons = "Off"
	main._apply_settings()
	main.go("run")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(20)
	for i in 4:
		_late_pop()
	await _f(60 * 5)
	check(main.coach.a == 0.0, "lessons are off: '%s'" % main.coach.text)
	# with the first lessons still to come it waits its turn like any of them, and does not stand in their count
	main.settings.lessons = "On"
	main._apply_settings()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	check(await _wait_for_lesson(900), "in practice")
	check(main.coach.text == LATE_WORDS and main.coach.of == Coach.LESSONS.size() and main.coach.done_n == 0, "first what has just gone wrong: '%s', %d of %d" % [main.coach.text, main.coach.done_n, main.coach.of])
	await _tap("h")
	main.test_place(0.6, 0.0, 12.0, 0.0, 5.0)
	await _f(20)
	check(await _wait_for_lesson(900) and main.coach.asking == "push", "then the list: '%s'" % main.coach.text)


## The song's name and the list of keys stand in the same corner.
func test_the_corner_is_shared() -> void:
	await _practice()
	await _f(30)
	main.radio.now = {"title": "The Days Go Slow", "artist": "Unheard Music Concepts"}
	main.radio.role = "run"
	main.radio.to_role = ""
	main.radio.changed = 2.0
	main.hud.tick(0.016)
	Ink.spy = []
	main.hud.redraw_all()
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.05)
	Ink.spy = null
	check(w.any(func(x): return x[0] == "The Days Go Slow"), "the song is named")
	for i in w.size():
		for j in range(i + 1, w.size()):
			check(not (w[i][1] as Rect2).grow(-2.0).intersects((w[j][1] as Rect2).grow(-2.0)), "'%s' lies on '%s'" % [w[i][0], w[j][0]])
		check(main.hud.get_viewport_rect().encloses(w[i][1]), "'%s' is on the screen: %s of %s" % [w[i][0], w[i][1], main.hud.get_viewport_rect()])
