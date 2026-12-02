extends TestCase
## The words on the screen while skating: every place of the line by name, the first one too; points times places is what is banked;
## a lost grind is worth what it was shown to be worth; why he fell is gone when he rides; and no word lies on him or on another word.
## Written before the screen was taken apart.

const F := Vector3(0, 0, -1)
const SIZES := [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(2520, 1080), Vector2(1920, 1440)]

var hud: Hud
var box: Control


func _session(secs := 120.0) -> Session:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, secs)
	s.listening = false
	box = Control.new()
	holder.add_child(box)
	hud = Hud.new()
	hud.session = s
	box.add_child(hud)
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.size = SIZES[0]
	hud.clear()
	# (what is said once at the bar has been said: t121)
	hud.once = {"safe": true, "mult": true, "bank": true, "steer": true}
	# (he is at an edge, and tries: what missed is told to nobody else, t124)
	hud.prompts.at_edge_t = 0.0
	return s


## Frames as the game goes through them.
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


## What is written now: [text, where (in the whole picture), how much of it is there].
func _written() -> Array:
	Ink.spy = []
	hud.redraw_all()
	await tree.process_frame
	await tree.process_frame
	var out: Array = Ink.spy
	Ink.spy = null
	return out.filter(func(w): return w[2] > 0.05 and String(w[0]).strip_edges() != "")


func _texts(w: Array) -> Array:
	return w.map(func(x): return x[0])


func test_every_place_of_the_line_is_listed() -> void:
	var s := await _session()
	_grind(s, 3)
	await _go(s, 4)
	check(hud.places() == ["Pad"], "the first place is there from the start: %s" % str(hud.places()))
	_grind(s, 1)
	_grind(s, 2)
	await _go(s, 4)
	check(hud.places() == ["Pad", "Long ledge", "Bar"], "and every one after it, in order: %s" % str(hud.places()))
	var w := _texts(await _written())
	# (written is the newest, and it goes: t77)
	check(w.has("Bar") and not w.has("Pad"), "the newest is on the screen: %s" % str(w))
	check(s.score.mult == 3 and w.has("× 3"), "as many as the number it is multiplied by: %s" % str(w))


func test_what_is_shown_is_what_is_banked() -> void:
	var s := await _session()
	for g in [3, 1, 2, 6]:
		_grind(s, g, 2.0 + g)
		await _go(s, 3)
	var shown := hud.shown_line()
	s.score.bank()
	await _go(s, 2)
	var o := hud.shown_line()
	check(int(o.base) * int(o.mult) == int(o.value), "points times places is the line: %d x %d = %d" % [o.base, o.mult, o.value])
	check(int(o.value) == s.score.total, "which is what was banked: %d, %d" % [o.value, s.score.total])
	check(int(shown.base) == int(o.base) and int(shown.mult) == int(o.mult), "and what was shown before: %s" % str(shown))
	var w := _texts(await _written())
	check(w.has(Ink.commas(int(o.value))), "it is written: %s" % str(w))
	check(hud.places().is_empty(), "its places go with it")


func test_a_lost_grind_is_not_struck_out_as_nothing() -> void:
	var s := await _session()
	# put on a bar and left to grind
	s.begin({"pos": [1.0, 0.0, 2.0], "dir": [0, 0, -1], "speed": 6.0}, 120.0)
	s.listening = false
	s.score.on_event({"e": "lock", "type": "5050", "fs": false, "group": 1, "pos": s.sim.pos, "t": 0.0})
	s.score.grind.len = 4.0
	s.score.grind.dur = 0.8
	s.sim.grind_len = 4.0
	s.sim.grind_t = 0.8
	await _go(s, 6)
	var lv := s.score.live()
	check(s.score.open and s.score.items.is_empty() and float(lv.get("got", 0.0)) > 50.0, "a grind goes on: %s" % str(lv))
	var was := hud.shown_line()
	s.score.on_event({"e": "bail", "why": "Slipped out"})
	s.sim.state = SkaterSim.S.BAIL
	s.sim.stay_down = true
	await _go(s, 3)
	var o := hud.shown_line()
	check(o.lost and int(o.value) == int(was.value) and int(o.value) > 50, "it is lost at what it was worth: %s" % str(o))
	var w := _texts(await _written())
	check(w.has(Ink.commas(int(o.value))), "that is what is written: %s" % str(w))
	var low: Array = (await _written()).filter(func(x): return x[0] == "0" and (x[1] as Rect2).position.y > 400.0)
	check(low.is_empty(), "no 0 is struck out: %s" % str(low))


func test_why_he_fell_is_gone_when_he_rides() -> void:
	var s := await _session()
	_grind(s, 3)
	await _go(s, 3)
	s.sim._bail("Hit the wall")
	await _go(s, 20)
	check(_texts(await _written()).has("Hit the wall"), "why he fell is said")
	s.sim.respawn()
	await _go(s, 14)
	check(s.sim.state == SkaterSim.S.RIDE, "he rides")
	check(not _texts(await _written()).has("Hit the wall"), "and it is gone")
	# without a line too
	s.sim._bail("Caught the edge")
	await _go(s, 20)
	check(_texts(await _written()).has("Tripped over the edge"), "why, when there was no line")
	s.sim.respawn()
	await _go(s, 14)
	check(not _texts(await _written()).has("Tripped over the edge"), "gone again")


func test_a_word_about_what_missed() -> void:
	var s := await _session()
	await _go(s, 3)
	s.score.feed.append({"k": "tell", "text": "Too far from the ledge"})
	await _go(s, 10)
	var w := _texts(await _written())
	# (what the simulation says of it, in the words of round 7)
	check(w.has("Too far"), "it is said: %s" % str(w))
	s.score.feed.append({"k": "tell", "text": "Going too fast"})
	await _go(s, 10)
	w = _texts(await _written())
	check(w.has("Going too fast") and not w.any(func(x): return String(x).begins_with("Too far")), "one at a time: %s" % str(w))
	await _go(s, 100)
	w = _texts(await _written())
	check(not w.has("Going too fast"), "and not for long")


## What is told of a key is told with the key that is in his hands.
func test_a_word_about_a_key_names_it() -> void:
	var s := await _session()
	await _go(s, 3)
	for k: Array in [[false, "Hold L to grind the rail"], [true, "Hold Y to grind the rail"]]:
		Controls.last_device_pad = k[0]
		s.score.feed.append({"k": "tell", "text": LineScore.missed_words("unlocked", "rail")})
		await _go(s, 10)
		var w := _texts(await _written())
		check(w.has(k[1]), "%s: %s" % [k[1], str(w)])
	Controls.last_device_pad = false
	Bindings.set_key("lock", KEY_U)
	s.score.feed.append({"k": "tell", "text": LineScore.missed_words("unlocked", "ledge")})
	await _go(s, 10)
	var w := _texts(await _written())
	check(w.has("Hold U to grind the ledge"), "with another key: %s" % str(w))
	Bindings.reset()


func test_time_stands_on_the_clock() -> void:
	var s := await _session()
	s.score.time_left = 0.02
	await _go(s, 20)
	var w := await _written()
	var t: Array = w.filter(func(x): return x[0] == "Time")
	check(t.size() == 1, "the end of the two minutes is said once: %s" % str(_texts(w)))
	if t.size() == 1:
		check((t[0][1] as Rect2).position.x > 1920.0 * 0.72 and (t[0][1] as Rect2).end.y < 1080.0 * 0.22, "where the clock was: %s" % str(t[0][1]))


## When a lesson has room: while nothing is at stake, and nothing of a line or a fall is to be read.
func test_when_a_lesson_fits() -> void:
	var s := await _session()
	await _go(s, 4)
	check(hud.lesson_fits(), "nothing is there")
	s.score.on_event({"e": "air", "kind": "pop"})
	s.score.open = true
	# (until round 4 a lesson stood under a line for which no place counted: "a lesson ... stands over the trick names for nearly the whole timed run", the fresh critic)
	check(s.score.spots.is_empty() and not hud.lesson_fits(), "a line for which no place counts yet")
	s.score.spots[3] = true
	check(not hud.lesson_fits(), "... and for which one does")
	s.score.spots.clear()
	hud._live = {"name": "Manual", "pts": 12}
	check(not hud.lesson_fits(), "something he is in the middle of")
	hud._live = {}
	s.score.open = false
	hud.fell = {"why": "Landed sideways", "t": 0.5}
	check(not hud.lesson_fits(), "why he fell, with no line lost by it")
	hud.out = {"lost": true, "mult": 2, "told": "", "places": [], "value": 100}
	check(not hud.lesson_fits(), "... and with one")
	hud.fell = {}
	check(not hud.lesson_fits(), "a line that was lost")
	for k: Dictionary in [{"lost": false, "mult": 1, "places": [], "value": 100}, {"lost": false, "mult": 3, "places": ["A", "B", "C"], "value": 100}]:
		hud.out = k
		check(not hud.lesson_fits(), "one that is banked: %s" % str(k))
	hud.out = {}
	check(hud.lesson_fits(), "nothing again")


func test_no_word_lies_on_another_or_outside() -> void:
	var s := await _session()
	# somebody new, with a lesson that stands there whatever else there is
	var c := Coach.new()
	c.begin()
	hud.coach = c
	var lesson := func() -> void:
		c.a = 1.0
		c.asking = "lock"
		c.text = Coach.words(Coach.LESSONS.filter(func(l): return l[0] == "lock")[0][2], false)
		c.note = "H skips it"
	s.score.feed.append({"k": "gap", "name": "Headwall Drop over the long way round", "first": true})
	for g in [3, 1, 2, 6, 5]:
		_grind(s, g, 3.0)
	s.score.feed.append({"k": "trick", "name": "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind", "pts": 1834, "again": true, "factor": 0.5, "q": 1.0, "tight": false, "why": "3rd Crooked Grind"})
	s.score.feed.append({"k": "tell", "text": "Too far from the ledge"})
	hud.notice("Camera: High")
	hud.best = 123456
	for size: Vector2 in SIZES:
		hud.size = size
		await _go(s, 12, lesson)
		var w := await _written()
		_tidy_words(w, size)
		check(not _texts(w).any(func(x): return String(x).begins_with("Beside an edge")), "%s: no lesson while a line is open" % str(size))
	# as it is lost ...
	s.sim._bail("Landed sideways")
	await _go(s, 12, lesson)
	var l := await _written()
	_tidy_words(l, hud.size)
	check(_texts(l).has("Landed sideways") and not _texts(l).any(func(x): return String(x).begins_with("Beside an edge")), "nor while it says why he fell: %s" % str(_texts(l)))
	# ... and gone: the lesson is there again (when what was won has been said, and nothing has been for a while: t124)
	s.sim.respawn()
	await _go(s, 260, lesson)
	l = await _written()
	_tidy_words(l, hud.size)
	check(_texts(l).any(func(x): return String(x).begins_with("Beside an edge")), "then the lesson is there again: %s" % str(_texts(l)))
	# as one is banked, and one that ends because something was knocked
	for why in ["", "Knocked the kerb"]:
		for size: Vector2 in SIZES:
			hud.size = size
			for g in [3, 1, 2, 6]:
				_grind(s, g, 3.0)
			s.score._bank("stumble" if why != "" else "time", s.score.mult, why)
			for k in 3:
				await _go(s, 22, lesson)
				l = await _written()
				# (as the sum comes in there is nothing but it and the clock: t77)
				_tidy_words(l, size, 2)
				if not hud.out.is_empty():
					check(not _texts(l).any(func(x): return String(x).begins_with("Beside an edge")), "%s: nor while a banked line goes: %s" % [str(size), str(_texts(l))])
			await _go(s, 60, lesson)
	# what missed: while a banked line goes, and when there is no line at all (the lesson waits for it, and for a while after it: t124)
	for size: Vector2 in SIZES:
		hud.size = size
		s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 3.0})
		for g in [3, 1, 2, 6]:
			_grind(s, g, 3.0)
		s.score.bank()
		for there: String in ["out", "lesson"]:
			hud._tell_was.clear()
			s.score.feed.append({"k": "tell", "text": "Too far from the ledge"})
			var said := 0
			for k in 3:
				await _go(s, 10, lesson)
				l = await _written()
				_tidy_words(l, size, 2)
				said += int(_texts(l).has("Too far"))
				# (while the sum flies to the total, which is over it, it waits: t77)
				check(_texts(l).has("Too far") or hud.flies(), "%s: what missed is said: %s" % [str(size), str(_texts(l))])
				check(not hud.out.is_empty() if there == "out" else not _texts(l).any(func(x): return String(x).begins_with("Beside an edge")), "%s: with the %s there" % [str(size), there])
			check(said >= 2, "%s: it is there to be read: %d" % [str(size), said])
			await _go(s, 160, lesson)
	# a fall with no line
	s.sim._bail("Caught the edge")
	for k in 8:
		await _go(s, 2, lesson)
		_tidy_words(await _written(), hud.size, 2)
	hud.coach = null


func _tidy_words(w: Array, size: Vector2, least := 3) -> void:
	check(w.size() >= least, "%s: there is writing to look at: %d pieces" % [str(size), w.size()])
	for x: Array in w:
		var r: Rect2 = x[1]
		check(r.position.x >= 24.0 and r.end.x <= size.x - 24.0 and r.position.y >= 8.0 and r.end.y <= size.y - 4.0, "%s: '%s' is inside (%s)" % [str(size), x[0], str(r)])
	for i in w.size():
		for j in range(i + 1, w.size()):
			var a: Rect2 = (w[i][1] as Rect2).grow(-2.0)
			if a.intersects((w[j][1] as Rect2).grow(-2.0)):
				check(false, "%s: '%s' lies on '%s' (%s, %s)" % [str(size), w[i][0], w[j][0], str(w[i][1]), str(w[j][1])])


func test_no_word_lies_on_him() -> void:
	var s := await _session()
	for g in [3, 1, 2, 6, 5]:
		_grind(s, g, 3.0)
	var W := 1920.0
	var H := 1080.0
	# wherever he is in the picture: in the middle, low, high, at the right under the clock, at the left over the list
	for him: Rect2 in [Rect2(820, 360, 280, 520), Rect2(820, 520, 300, 540), Rect2(800, 20, 300, 480), Rect2(W - 520, 80, 360, 620), Rect2(40, 460, 420, 560), Rect2(300, 300, 400, 700)]:
		hud.clear_notices()
		hud.him_for_test = him
		s.score.feed.append({"k": "gap", "name": "Balcony Sixteen", "first": true})
		hud.notice("Marker set. R brings you back to it")
		await _go(s, 30)
		var w := await _written()
		# (a name waits while a line is open, since round 4)
		check(w.size() >= 2, "there is writing to look at: %d pieces" % w.size())
		for x: Array in w:
			# what stays put and is over him is not there; what can move has moved
			if (x[1] as Rect2).grow(-3.0).intersects(him):
				check(false, "he at %s: '%s' lies on him (%s, %.2f)" % [str(him), x[0], str(x[1]), x[2]])
	hud.him_for_test = null


func test_the_meter_stands_beside_him() -> void:
	var s := await _session()
	await _go(s, 3)
	s.hold(true)
	s.sim.manual = 1
	s.sim.bal = 0.4
	for him: Rect2 in [Rect2(820, 360, 280, 520), Rect2(820, 620, 300, 440), Rect2(1500, 360, 300, 520)]:
		hud.him_for_test = him
		await _go(s, 60)
		var m: Rect2 = hud.meter_rect()
		check(m.size.x > 0.0, "the meter is there")
		check(not m.intersects(him) and Rect2(0, 0, 1920, 1080).encloses(m), "he at %s: beside him, not over him (%s)" % [str(him), str(m)])
	hud.him_for_test = null


func test_nothing_is_drawn_again_that_has_not_changed() -> void:
	var s := await _session(1.0e9)
	hud.practice = false
	hud.show_clock = true
	s.score.free = true
	await _go(s, 60)
	var before := Piece.draws
	await _go(s, 120)
	info["redraws_in_two_seconds"] = Piece.draws - before
	check(Piece.draws - before <= 6, "two seconds of rolling: %d pieces drawn again" % (Piece.draws - before))


func test_a_fall_right_after_a_line_is_banked() -> void:
	var s := await _session()
	for g in [3, 1, 2, 6]:
		_grind(s, g)
	await _go(s, 4)
	s.score.bank()
	await _go(s, 20)
	s.sim._bail("Caught a ledge")
	for k in 6:
		await _go(s, 8)
		var w := await _written()
		for i in w.size():
			for j in i:
				var a: Rect2 = (w[i][1] as Rect2).grow(-2.0)
				check(not a.intersects((w[j][1] as Rect2).grow(-2.0)), "'%s' does not lie on '%s'" % [w[i][0], w[j][0]])
	check(_texts(await _written()).has("Tripped over a ledge"), "and why he fell is said: %s" % str(_texts(await _written())))


## As the simulation has it when he comes down across the way out of a spin.
func _spun(s: Session, spin: float, wound := 0.0, rel := 0.0, kind := "pop", up := Vector3.UP) -> void:
	s.sim.takeoff_kind = kind
	s.sim.takeoff_up = up
	s.sim.spin_total = spin
	s.sim.spin_wound = wound
	s.sim.turn_rel = rel


## Who wants a whole turn off the flat, and has not wound up for it, is told under why he fell how it comes round, with the key he had
## down; nobody else is.
func test_a_360_that_came_short() -> void:
	var s := await _session()
	var told := func(w: Array) -> Array: return _texts(w).filter(func(x): return String(x).begins_with("For a 360"))
	for k: Array in [[280.0, 0.0, false, "Space", "E"], [-262.0, 0.3, false, "Space", "Q"], [290.0, 0.0, true, "A", "RB"], [-280.0, 0.0, true, "A", "LB"]]:
		Controls.last_device_pad = k[2]
		_spun(s, k[0], k[1])
		s.sim._bail("Landed sideways")
		await _go(s, 20)
		var w := await _written()
		check(_texts(w).has("Landed sideways") and _texts(w).has("For a 360 hold %s and %s together, %s until you land" % [k[3], k[4], k[4]]), "%s: %s" % [str(k), str(_texts(w))])
		s.sim.respawn()
		await _go(s, 20)
		check(told.call(await _written()).is_empty(), "and it goes with it: %s" % str(_texts(await _written())))
	Controls.last_device_pad = false
	Bindings.set_key("turn_r", KEY_P)
	_spun(s, 280.0)
	s.sim._bail("Landed sideways")
	await _go(s, 20)
	check(str(told.call(await _written())).contains("hold Space and P together, P until"), "with another key: %s" % str(_texts(await _written())))
	# (a long name has room too)
	Bindings.set_key("turn_r", KEY_CAPSLOCK)
	s.sim.respawn()
	await _go(s, 20)
	_spun(s, 280.0)
	s.sim._bail("Landed sideways")
	await _go(s, 20)
	var far := 0.0
	for x: Array in await _written():
		if String(x[0]).begins_with("For a 360"):
			far = (x[1] as Rect2).end.x
			check(int(x[3]) >= Ink.SMALL, "it can be read: %d" % int(x[3]))
	check(far > 400.0 and far <= 1920.0 * 0.44, "in the left of the picture: to %.0f" % far)
	# (nor does it reach further in a narrow one, with two long names)
	Bindings.set_key("pop", KEY_PAGEDOWN)
	hud.size = Vector2(1440, 1080)
	s.sim.respawn()
	await _go(s, 20)
	_spun(s, 280.0)
	s.sim._bail("Landed sideways")
	await _go(s, 20)
	far = 0.0
	for x: Array in await _written():
		if String(x[0]).begins_with("For a 360"):
			far = (x[1] as Rect2).end.x
			check(int(x[3]) == Ink.SMALL, "as small as type gets: %d" % int(x[3]))
	info["narrow"] = far
	check(far > 400.0 and far <= hud.size.x * 0.58, "not far beyond the middle: to %.0f" % far)
	hud.size = Vector2(1920, 1080)
	Bindings.reset()
	s.sim.respawn()
	await _go(s, 20)
	for k: Array in [["wound up it was", 290.0, 1.0, 0.0, "pop", Vector3.UP, "Landed sideways"], ["half a turn and too far, let go of", 244.0, 0.0, 0.3, "pop", Vector3.UP, "Landed sideways"],
			["half a turn that came short", 110.0, 0.0, 0.0, "pop", Vector3.UP, "Landed sideways"], ["a turn and a half", 450.0, 0.0, 0.0, "pop", Vector3.UP, "Landed sideways"],
			["off a ramp", 280.0, 0.0, 0.0, "pop", Vector3(0, 0.6, 0.8), "Landed sideways"], ["not jumped", 280.0, 0.0, 0.0, "roll", Vector3.UP, "Landed sideways"],
			["it was something else", 280.0, 0.0, 0.0, "pop", Vector3.UP, "Caught the edge"]]:
		_spun(s, k[1], k[2], k[3], k[4], k[5])
		s.sim._bail(k[6])
		await _go(s, 20)
		check(_texts(await _written()).has(Hud.Plain.fell(k[6])) and told.call(await _written()).is_empty(), "%s: nothing of it: %s" % [k[0], str(_texts(await _written()))])
		s.sim.respawn()
		await _go(s, 20)
	hud.him_for_test = null


## ... and it lies on nothing: not on what he lost, not on how to get up.
func test_what_is_said_of_a_360_has_its_room() -> void:
	for places in [0, 4]:
		var s := await _session()
		for size: Vector2 in SIZES:
			hud.size = size
			var c := Coach.new()
			c.begin()
			hud.coach = c
			s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 3.0})
			for g in [3, 1, 2, 6].slice(0, places):
				_grind(s, g)
			await _go(s, 4)
			_spun(s, 280.0)
			s.sim._bail("Landed sideways")
			var both := false
			for k in 60:
				for i in 3:
					await tree.process_frame
					hud.feed(s.score, s.stage)
					c.tick(1.0 / 60.0, s.sim, false)
					hud.tick(1.0 / 60.0)
				if s.sim.state != SkaterSim.S.BAIL:
					break
				var w := await _written()
				_tidy_words(w, size, 0)
				both = both or _texts(w).has(c.text) and _way_up(c.text) and str(_texts(w)).contains("For a 360 hold")
			check(both, "%s, %d places: what it was and how to get up are both there" % [str(size), places])
			await _go(s, 60)


## (the first press of two makes him get up, the second puts him on his board: Coach.again)
func _way_up(words: String) -> bool:
	return words.ends_with(": up") or words.ends_with(": straight back on")


## While he lies there: why he fell, what he lost and how to get up again. No marks of any lesson, and nothing lies on anything else.
func test_what_is_said_while_he_lies_there() -> void:
	for places in [0, 1, 4]:
		var s := await _session()
		var c := Coach.new()
		c.begin()
		hud.coach = c
		for g in [3, 1, 2, 6].slice(0, places):
			_grind(s, g)
		await _go(s, 4)
		s.sim._bail("Came down on the stairs")
		var up := false
		var after := 0
		# until he has been rolling again for half a second
		for k in 200:
			for i in 3:
				await tree.process_frame
				hud.feed(s.score, s.stage)
				c.tick(1.0 / 60.0, s.sim, false)
				hud.tick(1.0 / 60.0)
			after += int(s.sim.state != SkaterSim.S.BAIL)
			if after > 10:
				break
			var w := await _written()
			for i in w.size():
				for j in i:
					var a: Rect2 = (w[i][1] as Rect2).grow(-2.0)
					check(not a.intersects((w[j][1] as Rect2).grow(-2.0)), "%d places: '%s' does not lie on '%s'" % [places, w[i][0], w[j][0]])
			# (where he is himself it is drawn paler, and at less than a twentieth nothing counts as written)
			if (hud._piece("coach") as Piece).modulate.a > 0.06 and _way_up(c.text):
				up = true
				check(int((hud._piece("coach") as Piece).key[3]) == 0, "no marks beside the word about getting up")
				check(_texts(w).has(c.text), "it is written: %s" % str(_texts(w)))
		check(up, "%d places: how to get up is said" % places)
		check(after > 10, "he got up")
		hud.coach = null


## A lesson that stands there when he falls is gone before why he fell is there.
func test_a_lesson_makes_room_for_a_fall() -> void:
	var s := await _session()
	var c := Coach.new()
	c.begin()
	hud.coach = c
	for i in 400:
		await tree.process_frame
		hud.feed(s.score, s.stage)
		c.tick(1.0 / 60.0, s.sim, true)
		hud.tick(1.0 / 60.0)
		if c.a >= 1.0:
			break
	check(c.a >= 1.0 and c.asking != "", "a lesson stands there")
	s.sim._bail("Came down on the stairs")
	for k in 30:
		await tree.process_frame
		hud.feed(s.score, s.stage)
		c.tick(1.0 / 60.0, s.sim, false)
		hud.tick(1.0 / 60.0)
		var w := await _written()
		for i in w.size():
			for j in i:
				var a: Rect2 = (w[i][1] as Rect2).grow(-2.0)
				check(not a.intersects((w[j][1] as Rect2).grow(-2.0)), "picture %d: '%s' does not lie on '%s'" % [k, w[i][0], w[j][0]])
	hud.coach = null


## A run that is begun again in the same moment as something was done: nothing of that is in it.
func test_a_new_run_begins_with_nothing_said() -> void:
	var s := await _session()
	_grind(s, 3)
	s.score.on_event({"e": "bail", "why": "Slipped out"})
	check(s.score.feed.size() >= 2, "something was said that nobody has read yet: %s" % str(s.score.feed))
	var heard: Array = []
	s.scored.connect(func(f: Dictionary) -> void: heard.append(f.k))
	hud.clear()
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	s.listening = false
	await _go(s, 4)
	check(hud.rows.is_empty() and hud.out.is_empty() and hud.fell.is_empty(), "no row, no line, no fall: %s %s %s" % [str(hud.rows), str(hud.out), str(hud.fell)])
	check(heard.is_empty() and s.run_log.lines.is_empty(), "nor does anybody hear of it: %s %s" % [str(heard), str(s.run_log.lines)])
