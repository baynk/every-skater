extends TestCase
## What a third fresh person did not understand in its first ten minutes (Nov 29, rounds/02/screens/person/person_3_report.txt), and main's list made of it:
## that a line is safe when the bar is empty, and why the number is multiplied; a lesson that ticks on what it did not ask for, and one that does not on what it
## did; why a wall was not ridden; how to be on the board again; half of it is paid; three things in a corner and no more; an arrow that lies on no word; and
## where a goal is. Written before it.

const Plain := preload("res://src/ui/plain.gd")
const SIZES := [Vector2(1920, 1080), Vector2(1920, 1247), Vector2(2520, 1080)]
const SAFE := "Ride on: when the bar is empty, the points are yours"

var hud: Hud
var main: Node
var drive: Node


func finish() -> void:
	Controls.last_device_pad = false
	Bindings.reset()
	super.finish()


func _f(k: int) -> void:
	for i in k:
		await tree.process_frame


func _session(secs := 120.0) -> Session:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, secs)
	s.listening = false
	var box := Control.new()
	holder.add_child(box)
	hud = Hud.new()
	hud.session = s
	box.add_child(hud)
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.size = SIZES[0]
	hud.clear()
	# (he is at an edge, and tries: what missed is told to nobody else, t124)
	hud.prompts.at_edge_t = 0.0
	return s


func _go(s: Session, frames: int, each := Callable()) -> void:
	for i in frames:
		await tree.process_frame
		hud.feed(s.score, s.stage)
		hud.tick(1.0 / 60.0)
		if each.is_valid():
			each.call()


func _grind(s: Session, g: int, len := 3.0, type := "5050") -> void:
	s.score.on_event({"e": "lock", "type": type, "fs": false, "group": g, "pos": s.sim.pos, "t": 0.0})
	s.score.on_event({"e": "grind_end", "why": "pop", "type": type, "len": len, "dur": 0.6, "group": g})


func _written() -> Array:
	Ink.spy = []
	hud.redraw_all()
	await tree.process_frame
	await tree.process_frame
	var out: Array = Ink.spy
	Ink.spy = null
	return out.filter(func(w): return w[2] > 0.05 and String(w[0]).strip_edges() != "")


func _has(w: Array, t: String) -> bool:
	return w.any(func(x): return String(x[0]) == t)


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


# ---- 2: a line is safe when the bar is empty --------------------------------------------------------

func test_a_line_of_300_says_when_it_is_his() -> void:
	var s := await _session()
	s.hold(true)
	# a line of less says nothing
	_grind(s, 3)
	s.score.base = 120.0
	await _go(s, 60)
	check(s.score.open and not _has(await _written(), SAFE), "120: nothing")
	s.score.bank()
	await _go(s, 200)
	hud.once.clear()
	# in the air it waits
	_grind(s, 1)
	s.score.base = 340.0
	s.sim.state = SkaterSim.S.AIR
	await _go(s, 20)
	check(not _has(await _written(), SAFE), "not in the air")
	s.sim.state = SkaterSim.S.RIDE
	s.score.patience = LineScore.PATIENCE
	await _go(s, 24)
	var w := await _written()
	check(_has(w, SAFE), "he rides, and it is said: %s" % str(w.map(func(x): return x[0])))
	for x: Array in w:
		if String(x[0]) == SAFE:
			check(int(x[3]) >= 36 and (x[1] as Rect2).position.y > hud._bar.position.y and (x[1] as Rect2).position.y - hud._bar.position.y < 90.0, "large, and right under the bar: %d, %s, bar %s" % [x[3], str(x[1]), str(hud._bar.position)])
	check(hud.places() == ["Long ledge"] and not _has(w, "Long ledge"), "one thing there: the name of the place waits")
	# it is there as long as there is something on the bar
	s.score.patience = LineScore.PATIENCE
	await _go(s, 90)
	check(_has(await _written(), SAFE), "it stays to be read")
	s.score.bank()
	await _go(s, 6)
	w = await _written()
	check(not _has(w, SAFE) and _has(w, "Banked"), "and then it is banked, and says so: %s" % str(w.map(func(x): return x[0])))
	await _go(s, 260)
	check(hud.once.has("safe") and hud.once.has("bank"), "both have been said: %s" % str(hud.once))
	# never again
	_grind(s, 2)
	s.score.base = 900.0
	await _go(s, 60)
	check(not _has(await _written(), SAFE), "not a second time")
	s.score.bank()
	await _go(s, 6)
	check(not _has(await _written(), "Banked"), "nor that")


## Who had no time to read it is told with the next line; a small sum is banked without a word.
func test_it_is_said_until_it_can_have_been_read() -> void:
	var s := await _session()
	s.hold(true)
	_grind(s, 3)
	s.score.base = 60.0
	s.score.bank()
	await _go(s, 10)
	check(not _has(await _written(), "Banked") and not hud.once.has("bank"), "60 points are banked without it")
	await _go(s, 200)
	_grind(s, 1)
	s.score.base = 400.0
	await _go(s, 20)
	s.sim.state = SkaterSim.S.AIR
	await _go(s, 40)
	s.score.bank()
	s.sim.state = SkaterSim.S.RIDE
	await _go(s, 260)
	check(not hud.once.has("safe"), "a third of a second is not read")
	_grind(s, 2)
	s.score.base = 500.0
	await _go(s, 40)
	check(_has(await _written(), SAFE), "so it is said again")
	# nor while something has missed, or while somebody reads a lesson: that goes first
	hud.once.clear()
	s.score.bank()
	await _go(s, 260)
	hud.once.erase("safe")
	var c := Coach.new()
	c.begin()
	hud.coach = c
	c.text = "Hold Shift: push"
	c.asking = "push"
	c.a = 1.0
	check(hud.lesson_fits(), "(a lesson could stand)")
	_grind(s, 5)
	s.score.base = 500.0
	hud.tell = {"text": "Too far from the ledge", "t": 0.0}
	await _go(s, 20)
	check(not _has(await _written(), SAFE), "what has missed goes first")
	hud.tell = {}
	await _go(s, 4)
	check(not hud.lesson_fits(), "no lesson while it is to be said")
	c.a = 0.0
	s.score.patience = LineScore.PATIENCE
	await _go(s, 20)
	check(_has(await _written(), SAFE), "then it is")


func test_another_obstacle_is_said_once() -> void:
	var s := await _session()
	s.hold(true)
	hud.once["safe"] = true
	_grind(s, 3)
	await _go(s, 30)
	check(not _has(await _written(), Hud.MULT_SAYS), "one obstacle: nothing")
	_grind(s, 1)
	await _go(s, 12)
	# (large and beside him since round 4: t124)
	var w := await _written()
	check(_has(w, Hud.MULT_SAYS) and Hud.MULT_SAYS == "every new obstacle multiplies", "the second: %s" % str(w.map(func(x): return x[0])))
	s.score.patience = LineScore.PATIENCE
	await _go(s, 90)
	check(_has(await _written(), Hud.MULT_SAYS), "long enough to be read")
	s.score.patience = LineScore.PATIENCE
	await _go(s, 90)
	check(not _has(await _written(), Hud.MULT_SAYS) and hud.once.has("mult"), "and then it is gone")
	_grind(s, 2)
	await _go(s, 20)
	check(not _has(await _written(), Hud.MULT_SAYS) and _has(await _written(), "Bar"), "and not again: its name")


func test_what_has_been_said_is_kept() -> void:
	await _game()
	check(is_same(main.hud.once, main.scores.once), "with the scores: %s" % str(main.scores.get("once", "none")))
	# to who plays and wants to be told, not in films and not while the last line is looked at again
	main.go("run")
	await _f(5)
	check(main.hud.says_once, "who plays is told")
	main.settings.lessons = "Off"
	main._apply_settings()
	await _f(3)
	check(not main.hud.says_once, "who wants nothing said is not")
	main.settings.lessons = "On"
	main._apply_settings()
	drive.opts["replay"] = "x"
	await _f(3)
	check(not main.hud.says_once and not main.hud.prompts.on, "nor is a tape")
	drive.opts.erase("replay")


# ---- 4 and 5: a lesson ticks on what it asked for -----------------------------------------------------

## A 180 is no 360; and who got one, with the lesson there, is told what was missing.
func test_a_180_says_what_was_missing() -> void:
	# [degrees, wound, up.y where he jumped, s since TURN was let go of, what is said]
	for k: Array in [[181.0, 0.0, 1.0, 0.0, "A 180. Hold Space and E together first"], [-176.0, 1.0, 1.0, 0.3, "A 180. Keep Q down until you land"], [182.0, 1.0, 0.6, 0.0, "A 180. On flat ground it comes round"],
			[200.0, 1.0, 1.0, 0.0, "A 180. Hold Space longer"], [362.0, 1.0, 1.0, 0.0, ""], [60.0, 1.0, 1.0, 0.0, ""]]:
		var c := Coach.new()
		var sim := SkaterSim.new()
		c.begin()
		for l: Array in Coach.LESSONS:
			c.known[l[0]] = l[0] != "spin"
			if l[0] == "spin":
				c.known.erase("spin")
		for i in 300:
			c.tick(1.0 / 60.0, sim)
		check(c.asking == "spin" and c.a > 0.5, "it is asked: '%s'" % c.asking)
		sim.state = SkaterSim.S.AIR
		sim.takeoff_kind = "pop"
		sim.takeoff_up = Vector3(0, float(k[2]), sqrt(maxf(0.0, 1.0 - float(k[2]) * float(k[2]))))
		sim.spin_wound = k[1]
		c.on_event({"e": "air", "kind": "pop"})
		for i in 20:
			c.tick(1.0 / 60.0, sim)
		sim.turn_rel = k[3]
		sim.spin_total = k[0]
		c.on_event({"e": "land", "spin": k[0], "kind": "pop", "quality": 2})
		check(c.known.has("spin") == (absf(k[0]) >= 300.0), "%s: done %s" % [str(k), str(c.known.has("spin"))])
		check(c.answer == k[4], "%s: '%s'" % [str(k), c.answer])
	# with no lesson there nothing is said
	var d := Coach.new()
	d.begin()
	var sm := SkaterSim.new()
	d.tick(1.0 / 60.0, sm)
	d.on_event({"e": "land", "spin": 181.0, "kind": "pop", "quality": 2})
	check(d.answer == "", "nobody asked: '%s'" % d.answer)


func _lesson(id: String) -> String:
	for l: Array in Coach.LESSONS:
		if l[0] == id:
			return Coach.words(l[2], false)
	return ""


## A row of one of the two pages as it reads.
func _row(page: Array, what: String) -> String:
	for r: Array in page:
		if r[0] != what:
			continue
		var o := ""
		for l: Variant in (r[1] if r[1][0] is Array else [r[1]]):
			for w: Variant in l:
				if w is Array:
					var names: Array = []
					for a: String in w:
						if a not in ["or", "and"]:
							names.append(Bindings.name_of(a))
					o += " " + (" or " if (w as Array).has("or") else " and ").join(names)
				else:
					o += ("" if String(w).left(1) in [".", ",", ":"] else " ") + String(w)
		return o.strip_edges()
	return ""


## One order of keys for it, wherever it is told. (tests/lesson_try.gd spin: 200 of 200 so, on four flat starts at 3 to 6 m/s; TURN before POP 157, TURN a moment before the jump 105, TURN in the air 0.)
func test_a_360_is_told_one_way() -> void:
	var t := _lesson("spin")
	check(t == "Hold Space and Q or E together, let go of Space,\nkeep Q or E down until you land: a 360", "the lesson: '%s'" % t)
	t = _row(Screens.TRICKS, "Spin")
	check(t == "In the air, hold Q or E. For a 360: hold Space and Q or E together, let go of Space, keep the other.", "the first page: '%s'" % t)
	t = _row(Screens.MORE_TRICKS, "Spin 360")
	check(t == "Hold Space and Q or E together, let go of Space", "the second: '%s'" % t)
	var h := Hud.new()
	check(h._turn_tip(true) == "For a 360 hold Space and E together, E until you land", "after a fall: '%s'" % h._turn_tip(true))
	h.free()


## The lip wants speed (tests/lesson_try.gd lip: 7 m/s at the foot 42 to 69 of 72, 5 m/s 27, 4 m/s none), got before the wall: on it nothing pushes. The lesson said "without much speed", the answer "too slow".
func test_a_lip_is_told_one_way() -> void:
	check(_lesson("stall") == "Push to a wall; as you go up, hold L:\nyou stand on its lip. Space drops back in", "the lesson: '%s'" % _lesson("stall"))
	check(Plain.tell("Too slow for the coping") == "Too slow for the lip: push more before it", Plain.tell("Too slow for the coping"))
	check(Plain.tell("Too fast for the coping") == "Too fast for the lip: push less before it", Plain.tell("Too fast for the coping"))
	check(Plain.tell("Too late for the coping") == "Too late for the lip: hold L as you go up", Plain.tell("Too late for the coping"))
	# (an edge in the words of edges: round 7)
	check(Plain.tell("Too slow for the ledge") == "Too slow: more speed", "an edge is an edge: '%s'" % Plain.tell("Too slow for the ledge"))
	check(_row(Screens.TRICKS, "Lip trick") == "Push to a ramp; as you go up, hold L. Space drops back in.", "the first page: '%s'" % _row(Screens.TRICKS, "Lip trick"))
	check(_row(Screens.MORE_TRICKS, "Lip trick") == "Push to a ramp; as you go up, hold L", "the second: '%s'" % _row(Screens.MORE_TRICKS, "Lip trick"))


## The first air off a wall that was held through the curve is what the lesson asked for, whether or not the legs gave enough for the simulation to say so (the third person's paid
## 107, and was not it). One without it is not, nor one that he fell from.
func test_an_air_off_a_wall_is_the_lesson() -> void:
	# [POP held through the curve, how he left it, high, came down, is that it]
	for k: Array in [[true, "pop", true, "land", true], [false, "pop", true, "land", false], [true, "ride", true, "land", false], [true, "pop", false, "land", false], [true, "pop", true, "bail", false], [true, "pop", true, "lock", true]]:
		var c := Coach.new()
		var sim := SkaterSim.new()
		c.begin()
		sim.curve_acc = 7.0
		sim.up = Vector3(0, 0.75, sqrt(1.0 - 0.75 * 0.75))
		sim.loading = k[0]
		for i in 15:
			c.tick(1.0 / 60.0, sim)
		sim.curve_acc = 0.0
		sim.up = Vector3(0, 0.1, sqrt(0.99))
		for i in 10:
			c.tick(1.0 / 60.0, sim)
		sim.loading = false
		sim.state = SkaterSim.S.AIR
		c.on_event({"e": "air", "kind": k[1], "vert": k[2]})
		for i in 20:
			c.tick(1.0 / 60.0, sim)
		sim.state = SkaterSim.S.RIDE
		c.on_event({"e": k[3], "kind": k[1], "vert": k[2], "quality": 2, "height": 0.5, "spin": 0.0})
		check(c.known.has("pump") == k[4], "%s: %s" % [str(k), str(c.known.has("pump"))])


# ---- 6: why a wall was not ridden ----------------------------------------------------------------------

## What was wrong with it, said as a thing to do, and it names the wall: [metres beside it, m/s along it, m/s into it, LOCK was down].
func test_why_a_wall_was_not_ridden() -> void:
	for k: Array in [[{}, true, "Too far from the wall: ride up to it"], [{"far": 1.7, "along": 4.0, "into": 1.0}, true, "Too far from the wall: ride up to it"], [{"far": 0.5, "along": 2.0, "into": 3.0}, true, "Too straight at the wall: more along it"],
			[{"far": 0.5, "along": 1.0, "into": 0.6}, true, "Too slow for the wall: push first"], [{"far": 0.5, "along": 4.0, "into": 1.0}, false, "Hold L before you reach the wall"], [{"far": 0.6, "along": 4.0, "into": -1.0}, true, "Away from the wall: ride at it on a slant"],
			[{"far": 0.5, "along": 4.0, "into": 1.0}, true, "Missed the wall: hold L before you reach it"]]:
		var got := Coach.wall_words(k[0], k[1], false)
		check(got == k[2], "%s: '%s'" % [str(k), got])


## What works for hands that are not exact (tests/lesson_try.gd wall, the walls of the level, 4 to 7 m/s): on a slant of 20 to 40 degrees, LOCK held as he rides at it and no jump, 189 of 266; a jump with LOCK,
## which the lesson said, 86 of 273 there (only who rides along it, 10 degrees, jumps onto it: 79 of 94). Straighter than that nothing does.
func test_a_wall_is_told_one_way() -> void:
	check(_lesson("wall") == "Ride at a wall on a slant, hold L:\nyou ride along it. Space jumps off", "the lesson: '%s'" % _lesson("wall"))
	check(_row(Screens.TRICKS, "Wallride") == "Ride at a wall on a slant, hold L. Space jumps off.", "the first page: '%s'" % _row(Screens.TRICKS, "Wallride"))
	check(_row(Screens.MORE_TRICKS, "Wallride") == "Ride at a wall on a slant, hold L", "the second: '%s'" % _row(Screens.MORE_TRICKS, "Wallride"))


## Who holds LOCK and rides into it instead of along it is told that, and not that he has brushed something.
func test_who_rides_into_the_wall_is_told() -> void:
	var c := Coach.new()
	var sim := SkaterSim.new()
	c.begin()
	c.asking = "wall"
	c._on = true
	c.a = 1.0
	for l: Array in Coach.LESSONS:
		if l[0] != "wall":
			c.known[l[0]] = true
	sim._bits = SkaterSim.B_LOCK
	c.tick(1.0 / 60.0, sim)
	c._wall_seen = {"far": 0.6, "along": 1.6, "into": 4.0}
	c.on_event({"e": "brush", "what": "the wall", "dv": 1.0})
	check(c.instead(false) == "Too straight at the wall: more along it", "'%s'" % c.instead(false))
	check(c.answer == "Too straight at the wall: more along it", "'%s'" % c.answer)
	# without LOCK he has not tried
	c.answer = ""
	c._wall_t = 9.0
	sim._bits = 0
	c.tick(1.0 / 60.0, sim)
	c._wall_look_t = 9.0
	c._wall_seen = {"far": 0.6, "along": 1.6, "into": 4.0}
	c.on_event({"e": "brush", "what": "the wall", "dv": 1.0})
	check(c.answer == "" and c.instead(false) == "", "no LOCK: '%s'" % c.answer)


## With the lesson of the wall there, what the simulation says of an edge is not what he tried.
func test_the_reason_names_the_wall() -> void:
	var s := await _session()
	var c := Coach.new()
	c.begin()
	hud.coach = c
	c.asking = "wall"
	c._on = true
	c.on = true
	c.a = 1.0
	c.target = Vector3(3, 1, 12)
	s.score.feed.append({"k": "tell", "text": "Too low for the ledge"})
	await _go(s, 3)
	check(not String(hud.tell.get("text", "")).contains("wall"), "nobody has jumped at a wall: '%s'" % hud.tell.get("text", ""))
	hud.tell = {}
	c.wall_try = {"far": 0.5, "along": 1.0, "into": 0.6}
	c.wall_held = true
	c._wall_t = 0.0
	s.score.feed.append({"k": "tell", "text": "Too low for the ledge"})
	await _go(s, 3)
	check(hud.tell.get("text", "") == "Too slow for the wall: push first", "'%s'" % hud.tell.get("text", ""))
	# another lesson, another matter (where there is an edge: t124)
	hud.tell = {}
	c.asking = "lock"
	c.edge_near = true
	hud._tell_was.clear()
	s.score.feed.append({"k": "tell", "text": "Too low for the ledge"})
	await _go(s, 3)
	# (until round 7 the ledge was named: "Too low for the ledge")
	check(hud.tell.get("text", "") == "Too low: hold longer", "'%s'" % hud.tell.get("text", ""))


# ---- 8: on his board again ------------------------------------------------------------------------------

func test_he_gets_up_by_himself() -> void:
	check(Coach.lying_words("Space", false) == "He gets up by himself. Space twice: straight back on", "'%s'" % Coach.lying_words("Space", false))
	check(Coach.lying_words("Space", true) == "Space again: straight back on", "after the first press: '%s'" % Coach.lying_words("Space", true))
	await _game()
	main.scores.falls = 0
	main.coach.falls = 0
	main.go("practice")
	await _f(20)
	main.test_bail()
	var sim: SkaterSim = main.session.sim
	for i in 200:
		await tree.process_frame
		if sim.respawn_ready and main.coach.a > 0.95:
			break
	check(main.coach.text == "He gets up by himself. Space twice: straight back on", "'%s'" % main.coach.text)
	var before: String = main.coach.text
	drive.send_key("space", true)
	await _f(3)
	drive.send_key("space", false)
	var n := 0
	while main.coach.text == before and n < 30:
		await _f(1)
		n += 1
	check(n <= 3 and main.coach.text == "Space again: straight back on", "the first press shows at once that something happens (%d pictures): '%s'" % [n, main.coach.text])
	check(main.coach.a > 0.9, "and it stands there: %.2f" % main.coach.a)
	await _f(6)
	drive.send_key("space", true)
	await _f(3)
	drive.send_key("space", false)
	n = 0
	while sim.state == SkaterSim.S.BAIL and n < 30:
		await _f(1)
		n += 1
	check(n <= 6 and sim.state == SkaterSim.S.RIDE, "and the second puts him on it: %d pictures" % n)


# ---- 9: what can be read ----------------------------------------------------------------------------------

## (Since round 4 a touch keeps the line, a second one at once ends it and it is paid whole: t170. Nothing is halved any more.)
func test_a_touch_halves_nothing() -> void:
	var s := await _session()
	_grind(s, 3)
	s.score.base = 232.0
	s.score.on_event({"e": "stumble", "why": "Knocked the ledge"})
	await _go(s, 20)
	var w := await _written()
	check(not _has(w, "half is paid") and not _has(w, "116") and _has(w, "232"), "a touch: %s" % str(w.map(func(x): return x[0])))
	s.score.on_event({"e": "stumble", "why": "Knocked the ledge"})
	await _go(s, 20)
	w = await _written()
	check(s.score.total == 232 and not _has(w, "half is paid") and _has(w, "232"), "a second one: %d, %s" % [s.score.total, str(w.map(func(x): return x[0]))])
	check(Hud.WHY >= 42 and Hud.SAID >= 44 and Hud.TOLD >= 50, "one size larger: %d %d %d" % [Hud.WHY, Hud.SAID, Hud.TOLD])


## Three things in the lower left, whatever happens: what is less urgent waits.
func test_three_things_in_the_corner() -> void:
	var s := await _session()
	var rng := RandomNumberGenerator.new()
	rng.seed = 121
	var c := Coach.new()
	var most := 0
	var seen := {}
	for round_ in 60:
		hud.clear()
		hud._right = {}
		hud._dim = {}
		hud.once.clear()
		hud.size = SIZES[rng.randi() % SIZES.size()]
		s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0}, 120.0)
		s.listening = false
		hud.him_for_test = Rect2(hud.size.x * 0.44, 360, 240, 520)
		hud.signs_for_test = []
		hud.coach = null
		if rng.randf() < 0.6:
			c.forget()
			c.begin()
			hud.coach = c
			c.a = 1.0
			c.asking = "wall"
			c.text = "At a wall, on a slant: jump and hold L,\nand you ride along it. Space jumps off"
			c.note = "H skips it"
			c._on = true
		var line := rng.randi() % 5        # 0 none, 1 a jump, 2 places, 3 banked, 4 ended by a knock
		if line == 1:
			s.score.feed.append({"k": "open"})
			s.score.open = true
			s.score.base = 70.0
			s.score.patience = 3.0
			s.score.feed.append({"k": "trick", "name": "Switch Ollie", "pts": 70, "again": true, "factor": 0.7, "q": 1.0, "tight": false, "why": "2nd time"})
		elif line > 1:
			for i in 1 + rng.randi() % 3:
				_grind(s, [3, 1, 2][i], 2.0 + i)
			s.score.base = [80.0, 400.0][rng.randi() % 2]
			s.score.feed.append({"k": "trick", "name": "Kickflip", "pts": 120, "again": true, "factor": 0.5, "q": 1.0, "tight": false, "why": "same spot"})
		await _go(s, 2)
		if line == 3:
			s.score.bank()
		elif line == 4:
			s.score.on_event({"e": "stumble", "why": "Knocked the ledge"})
		if rng.randf() < 0.7:
			s.score.feed.append({"k": "tell", "text": "Too low for the ledge"})
		for k in 12:
			for i in 10:
				await tree.process_frame
				hud.feed(s.score, s.stage)
				if hud.coach != null:
					c.a = move_toward(c.a, 1.0 if hud.lesson_fits() else 0.0, 0.1)
				hud.tick(1.0 / 60.0)
			var there: Array = hud.corner()
			seen[there] = true
			most = maxi(most, there.size())
			check(there.size() <= 3, "round %d, line %d: %s" % [round_, line, str(there)])
			# (and nothing of it on anything else: what is said once at the bar is in none of the other tests of this)
			if k % 4 == 1:
				var w := await _written()
				for i in w.size():
					for j in i:
						check(not (w[i][1] as Rect2).grow(-3.0).intersects((w[j][1] as Rect2).grow(-3.0)), "round %d, line %d: '%s' lies on '%s'" % [round_, line, w[i][0], w[j][0]])
	info["different ones seen"] = seen.size()
	info["at the most"] = most
	# (eight sorts until round 4, when no lesson stands with a line any more)
	check(seen.size() >= 6 and most == 3, "(all sorts have been seen: %d, at the most %d)" % [seen.size(), most])


## The arrow of a lesson lies on no word: it goes over them.
func test_the_arrow_lies_on_no_word() -> void:
	await _game()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(30)
	main.test_place(0.6, 0.0, 12.0, 0.0, 0.0)
	await _f(60)
	var h: Hud = main.hud
	var c: Coach = main.coach
	c._sites = {}
	# (with a line open there is no lesson, and so no arrow, since round 4: t124)
	var cam: Camera3D = main.session.cam
	var lies := 0
	var shown := 0
	for k in 40:
		c._on = true
		c.asking = "wall"
		c.a = 1.0
		# (in the picture, all over it: it stands on the thing itself or nowhere, since round 4)
		c.target = cam.project_position(h.size * Vector2(0.08 + 0.021 * k, 0.2 + 0.07 * (k % 10)), 9.0) - Vector3.UP * 0.30
		# (it comes up elsewhere once a second: t122)
		h._mark_new = 9.0
		for i in 3:
			h.tick(1.0 / 60.0)
			h._tick_mark(1.0 / 60.0)
		Ink.spy = []
		h.redraw_all()
		await _f(2)
		var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.1 and String(x[0]).strip_edges() != "")
		Ink.spy = null
		var p := h._piece("mark")
		if not p.visible or p.modulate.a < 0.1:
			continue
		shown += 1
		var r := Rect2(p.position - Vector2(40, 40), Vector2(80, 80))
		for x: Array in w:
			if r.intersects(x[1]):
				lies += 1
				check(false, "%d: the arrow at %s lies on '%s' %s" % [k, str(p.position), x[0], str(x[1])])
				break
	check(shown >= 12 and shown < 40, "(it was there, and not over the words: %d of 40)" % shown)


## The white words of the card stand on a field of their own, dark enough, whatever the picture is; what is left of the picture goes on beside it.
func test_the_card_has_a_field() -> void:
	await _game()
	drive.send_key("enter", true)
	await _f(3)
	drive.send_key("enter", false)
	await _f(20)
	check(main.mode == "howto", main.mode)
	Ink.spy = []
	main.screens.redraw_all()
	await _f(2)
	var w: Array = (Ink.spy as Array).filter(func(x): return x[2] > 0.3)
	Ink.spy = null
	var r: Rect2 = main.screens.field_rect()
	between(main.screens.FIELD, 0.30, 0.5, "how dark")
	check(r.size.x > 600.0 and r.end.x < main.screens.size.x * 0.62, "the left of the picture: %s" % str(r))
	var n := 0
	for x: Array in w:
		if (x[1] as Rect2).position.y < main.screens.size.y - 150.0:
			n += 1
			check(r.encloses(x[1]), "'%s' is on it: %s in %s" % [x[0], str(x[1]), str(r)])
	check(n > 20, "(words: %d)" % n)


# ---- 10: goals at the lower right ------------------------------------------------------------------------

## In the first run a district says its name and no more; later the goal is said with which way it is and how far, the first times.
func test_a_goal_says_where_it_is() -> void:
	await _game()
	var a: Atlas = main.session.atlas
	a._area = {"yard": PackedVector2Array([Vector2(-500, -500), Vector2(500, -500), Vector2(500, 500), Vector2(-500, 500)])}
	a.zones.append({"id": "yard", "name": "The Yard", "min": Vector2(-500, -500), "max": Vector2(500, 500), "groups": [], "gaps": []})
	main.session.goals.list.append({"id": "yard1", "zone": "yard", "text": "Grind the Bar", "need": {"k": "grind", "on": ["Bar"], "m": 2.0}, "done": false})
	var said := func() -> Dictionary:
		main.hud.notices.clear()
		main.been.clear()
		main.in_zone = ""
		for i in 200:
			await tree.process_frame
			for x: Dictionary in main.hud.notices:
				if x.text == "The Yard":
					return x
		return {}
	main.settings.lessons = "Off"
	main._apply_settings()
	main.scores.runs = 0
	main.go("run")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(10)
	main.test_place(0.6, 0.0, 12.0, 0.0, 3.0)
	var n: Dictionary = await said.call()
	check(not n.is_empty() and n.sub == "", "the first run: its name: %s" % str(n))
	main.scores.runs = 2
	main.go("run")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(10)
	main.test_place(0.6, 0.0, 12.0, 0.0, 3.0)
	n = await said.call()
	# ("Names I had never seen on anything, metres without an arrow. I ignored all of them", the fresh player of round 3)
	check(not n.is_empty() and n.sub == "", "in every other run too: %s" % str(n))
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(10)
	main.test_place(0.6, 0.0, 12.0, 0.0, 3.0)
	n = await said.call()
	check(String(n.get("sub", "")).begins_with("Grind the Bar: "), "in practice what there is to do: %s" % str(n))
	var rest := String(n.get("sub", "")).trim_prefix("Grind the Bar: ")
	check(rest.contains(" m ") and int(rest.get_slice(" ", 0)) > 0 and rest.get_slice(" m ", 1) in ["ahead", "to the left", "to the right", "behind you"], "how far, and which way: '%s'" % rest)
	check(main.scores.once.has("goal yard1"), "that once")
	# what nobody knows the place of says no distance
	main.session.goals.list[-1].need = {"k": "air", "on": [], "m": 2.0}
	main.session.goals.list[-1].text = "Two metres of air"
	n = await said.call()
	check(n.get("sub", "") == "Two metres of air", "no place: %s" % str(n))
	# once for each, and then he knows his way about
	main.session.goals.list[-1].need = {"k": "grind", "on": ["Bar"], "m": 2.0}
	main.session.goals.list[-1].text = "Grind the Bar"
	n = await said.call()
	check(n.get("sub", "") == "Grind the Bar", "the second time without: %s" % str(n))


# ---- what the fourth fresh person found (Nov 29, rounds/02/screens/person/person_4_report.txt) --------------

## The line at an edge and its sign lie on nothing: not on what has ended a line, not on the list of keys in practice, nor under a notice.
func test_the_edge_line_lies_on_nothing() -> void:
	await _game()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	main.coach.on = false
	await _f(40)
	var h: Hud = main.hud
	h.him_for_test = Rect2(900, 360, 120, 300)
	var edge := {"id": "tail", "parts": [{"edge": 1}, "Hold", ["pop", "+", "lock", "+", "fwd", "+", "left"], ", let go of", ["pop"], "try: frontside crooked grind"], "poly": 0, "hand": 1}
	for how: String in ["keys", "ended", "notice"]:
		main.settings.lessons = "Off"
		main._apply_settings()
		h.clear()
		main.test_prompt(edge, true)
		await _f(30)
		if how == "ended":
			h.keys = []
			h.out = {"value": 116, "base": 116, "mult": 1, "t": 0.0, "lost": false, "why": "", "rows": [], "places": []}
		elif how == "notice":
			# (in practice, where it may stand beside the line at an edge)
			h.notice("Forebay Basin", "Three of the basin's walls in one line: 18 m ahead", 3.0)
		var seen := false
		for i in 60:
			await tree.process_frame
			if how == "ended" and not h.out.is_empty():
				h.out.t = 0.3
			var r := h._prompt_rect(h._prompt_side)
			# (beside what has ended a line there is no room for it: it waits that long)
			if how == "ended" and i > 30:
				seen = true
				check(h._piece("prompt").modulate.a < 0.1 and h._piece("now").modulate.a < 0.1 or not r.intersects(h._out_rect()), "it waits: %.2f" % h._piece("prompt").modulate.a)
			if h._piece("prompt").modulate.a < 0.3 or i < 20:
				continue
			var q := Rect2()
			match how:
				"keys":
					q = h._keys_rect() if not h.keys.is_empty() else Rect2()
				"ended":
					q = h._out_rect() if not h.out.is_empty() else Rect2()
				"notice":
					q = h._note_rect(h.notices[0], h._place) if not h.notices.is_empty() and h._place >= 0 and float(h.notices[0].t) > 0.1 else Rect2()
			if q.size.x > 0.0:
				seen = true
				check(not r.intersects(q) and not h.now_rect().intersects(q), "%s: the line at %s lies on %s" % [how, str(r), str(q)])
		check(seen, "%s: (both were there)" % how)
		main.test_prompt({}, false)
	h.him_for_test = null


## The arrow of a lesson stays on what it points to as long as that is near: two places that are about as far do not take turns.
func test_the_arrow_does_not_hop() -> void:
	var c := Coach.new()
	var sim := SkaterSim.new()
	c.begin()
	for l: Array in Coach.LESSONS:
		if l[0] != "stall":
			c.known[l[0]] = true
	c._sites = {"lip": PackedVector3Array([Vector3(5, 2, 0), Vector3(-5, 2, 0), Vector3(0, 2, 6)])}
	sim.pos = Vector3.ZERO
	var changes := 0
	var last: Variant = null
	for i in 60 * 6:
		# to and fro between them, half a metre, as in the mouth of a pipe
		sim.pos = Vector3(0.6 * sin(i * 0.07), 0.0, 0.4 * cos(i * 0.11))
		sim.vel = Vector3(2.5 * cos(i * 0.07), 0.0, -2.5 * sin(i * 0.11))
		c.tick(1.0 / 60.0, sim)
		if c.target is Vector3:
			if last is Vector3 and c.target != last:
				changes += 1
			last = c.target
	check(last is Vector3, "it points somewhere")
	check(changes == 0, "and stays there: %d changes" % changes)
	# what is much nearer takes it
	sim.pos = Vector3(-3.6, 0, 0)
	sim.vel = Vector3(-2, 0, 0)
	for i in 120:
		c.tick(1.0 / 60.0, sim)
	check(c.target == Vector3(-5, 2, 0), "what he goes to: %s" % str(c.target))


## A kerb is what he can roll up on: 5 to 19 centimetres (higher it is a ledge, and nothing of the lesson comes at it); and who jumps instead, or rolls into it without Space, is told.
func test_a_kerb_is_a_kerb() -> void:
	check(Coach.UPS.kerb[0] >= 0.05 and Coach.UPS.kerb[1] <= 0.19, "as high as wheels are lifted: %s" % str(Coach.UPS.kerb))
	var c := Coach.new()
	var sim := SkaterSim.new()
	c.begin()
	c.asking = "kerb"
	c._on = true
	c.a = 1.0
	for l: Array in Coach.LESSONS:
		if l[0] != "kerb":
			c.known[l[0]] = true
	c.target = Vector3(1.5, 0.12, 0)
	c.tick(1.0 / 60.0, sim)
	c.target = Vector3(1.5, 0.12, 0)
	c.on_event({"e": "air", "kind": "pop"})
	c.on_event({"e": "land", "kind": "pop", "quality": 2, "spin": 0.0})
	check(c.answer == "The kerb: keep Space held, no jump", "he jumped: '%s'" % c.answer)
	c.answer = ""
	c.target = Vector3(1.5, 0.12, 0)
	c.on_event({"e": "brush", "what": "the kerb", "dv": 0.5})
	check(c.answer == "The kerb: hold Space before you reach it", "he rolled into it: '%s'" % c.answer)
	c.answer = ""
	c.target = Vector3(14, 0.12, 0)
	c.on_event({"e": "air", "kind": "pop"})
	c.on_event({"e": "land", "kind": "pop", "quality": 2, "spin": 0.0})
	check(c.answer == "", "far from it: '%s'" % c.answer)


## What is said of an edge is not said to who makes a manual because he was asked to; "Let go" goes when he has; and after a fall the board that lies apart hides nothing.
func test_small_words() -> void:
	var s := await _session()
	var c := Coach.new()
	c.begin()
	hud.coach = c
	c.asking = "manual"
	c._on = true
	c.a = 1.0
	s.hold(true)
	s.sim.manual = 1
	s.score.feed.append({"k": "tell", "text": "Too early for the ledge"})
	await _go(s, 3)
	check(hud.tell.is_empty(), "he wanted no ledge: %s" % str(hud.tell))
	s.sim.manual = 0
	s.score.feed.append({"k": "tell", "text": "Too early for the ledge"})
	await _go(s, 3)
	check(not hud.tell.is_empty(), "without one it is said")
	hud.coach = null
	hud.prompts.at_edge_t = 9.0
	check(Plain.tell("Past the edge: no pop") == "Too late to jump", Plain.tell("Past the edge: no pop"))
	# (who holds it too long is told, until he has let go)
	hud.tell = {"text": "Let go of K", "t": 0.1, "held": true}
	s.sim.grab_id = "indy"
	await _go(s, 4)
	check(not hud.tell.is_empty(), "he holds it")
	s.sim.grab_id = ""
	await _go(s, 4)
	check(hud.tell.is_empty(), "he has let go: %s" % str(hud.tell))
	check(Hud.BODY_POINTS == 7, "of him who lies there it is his body, and not the board")
	# in the list of practice it is the same word
	check(Coach.again(s.sim).begins_with("twice"), "'%s'" % Coach.again(s.sim))


## Put somewhere else (R), nothing of what was before stands there; and a goal's way is as it is now.
func test_put_back_nothing_of_before_stands_there() -> void:
	await _game()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(30)
	var h: Hud = main.hud
	h.out = {"value": 116, "base": 116, "mult": 1, "t": 0.0, "lost": false, "why": "", "rows": [], "places": []}
	h.tell = {"text": "Too far from the ledge", "t": 0.0}
	h.notice("Forebay Basin", "Grab the hip: 18 m ahead", 3.0)
	await _f(3)
	drive.send_key("r", true)
	await _f(4)
	drive.send_key("r", false)
	await _f(8)
	check(h.out.is_empty() and h.tell.is_empty() and not h.notices.any(func(n): return n.text == "Forebay Basin"), "gone: %s %s %s" % [str(h.out), str(h.tell), str(h.notices)])


func test_how_far_it_is_goes_on() -> void:
	await _game()
	var a: Atlas = main.session.atlas
	a._area = {"yard": PackedVector2Array([Vector2(-500, -500), Vector2(500, -500), Vector2(500, 500), Vector2(-500, 500)])}
	a.zones.append({"id": "yard", "name": "The Yard", "min": Vector2(-500, -500), "max": Vector2(500, 500), "groups": [], "gaps": []})
	main.session.goals.list.append({"id": "yard1", "zone": "yard", "text": "Grind the Bar", "need": {"k": "grind", "on": ["Bar"], "m": 2.0}, "done": false})
	main.settings.lessons = "Off"
	main._apply_settings()
	main.scores.runs = 2
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(10)
	main.test_place(0.6, 0.0, 16.0, 0.0, 5.0)
	var seen := {}
	for i in 300:
		await tree.process_frame
		for x: Dictionary in main.hud.notices:
			if x.text == "The Yard" and float(x.t) > 0.0:
				seen[x.sub] = true
	check(seen.size() >= 3, "as he rides it is less far: %s" % str(seen.keys()))
	check(seen.keys().all(func(k): return String(k).begins_with("Grind the Bar: ")), "of the same goal: %s" % str(seen.keys()))


## The name of an edge within a lean stood there with a key in a box ("A The Weighbridge"), which the line at the edge says better: one of the two.
func test_one_thing_is_said_of_an_edge() -> void:
	await _game()
	main.scores.runs = 0
	main.go("run")
	await _f(5)
	check(main.first_run and main.settings.prompts == "On" and not main.hud.reach_on, "the line at the edge, and not the name with a key")
	main.settings.edges = "On"
	main._apply_settings()
	await _f(3)
	check(main.hud.reach_on, "who wants the name has it, and then not both (t124)")
	main.settings.edges = "Off"
