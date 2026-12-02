extends TestCase
## A timed run is quiet (the fresh critic of round 3, worst thing 5: "The screen talks all the time, small and in grey ... a lesson with twelve dots stands over the trick names for nearly the whole timed run,
## its white arrow hops about the picture ... On top of it hints for edges, place, distance, song title, reasons for 'less'. Over brick and leaves the grey words cannot be read in motion. Wanted: ... in the run only
## score, bar and clock, and one large word when something is won or lost"). The rule: one thing is said at one time; a lesson and a place only while no line is open and he rolls; what is said in a sentence lies
## on a plate; a word stands long enough to be read; the sign at an edge says one thing and keeps saying it; one reason for less; what is won or lost is one large word beside him. Written before it.

const Prompts := preload("res://src/ui/prompts.gd")
const SIZES := [Vector2(1920, 1080), Vector2(1920, 1247), Vector2(1440, 1080), Vector2(2520, 1080)]
const HIM := Rect2(840, 360, 240, 520)

const LARGE := 60                # what is larger than that needs no plate
const LEAST := 4.5               # what is written against what lies round it, over the brightest and the darkest picture ...
const GROUNDS := [Color.WHITE, Color.BLACK, Color(0.64, 0.36, 0.26), Color(0.93, 0.62, 0.16), Color(0.82, 0.83, 0.86)]      # ... and over brick, leaves and sky
const READ := 0.22               # s that a word of a sentence wants, at least ...
const LEAST_S := 1.2             # ... and any sentence
const CALL_S := 0.9              # s that a large word stands
const NOW_S := 0.20               # ... and "now": no longer than that at the least, so that it is true (main, Nov 30: in nine tenths of its time; rounds/04/screens/sign.txt)
const QUIET := 0.8               # s of nothing before a lesson comes

## Pieces that say something; everything else is score, clock, number, bar, the last trick, the balance, and the one large word.
const SAY := ["fell", "tell", "prompt", "steer", "once", "coach", "note", "radio", "within", "keys", "extra"]

var hud: Hud
var main: Node


func finish() -> void:
	Controls.last_device_pad = false
	Bindings.reset()
	Ink.spy = null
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
	hud.him_for_test = HIM
	hud.signs_for_test = []
	hud.once = {"safe": true, "mult": true, "bank": true, "steer": true}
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
	await _f(2)
	var out: Array = Ink.spy
	Ink.spy = null
	return out.filter(func(w): return w[2] > 0.05 and String(w[0]).strip_edges() != "")


func _texts(w: Array) -> Array:
	return w.map(func(x): return String(x[0]))


func _there(n: String, a := 0.10) -> bool:
	return hud._pieces.has(n) and hud._piece(n).visible and hud._piece(n).modulate.a > a


func _says() -> Array:
	return SAY.filter(func(n: String) -> bool: return _there(n) and not (n == "coach" and hud.coach.lying()))


func _lesson(id := "flip") -> Coach:
	var c := Coach.new()
	for l: Array in Coach.LESSONS:
		if l[0] != id:
			c.known[l[0]] = true
	c.run = true
	c.begin()
	hud.coach = c
	return c


static func lum(c: Color) -> float:
	var v := c.srgb_to_linear()
	return 0.2126 * v.r + 0.7152 * v.g + 0.0722 * v.b


static func ratio(a: Color, b: Color) -> float:
	var x := lum(a)
	var y := lum(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


# ---- one thing at one time --------------------------------------------------------------------------------

## Everything that can be said, put together by chance, at any moment of a line and between two: never two sentences in one picture, never two large words, and while a line is open no lesson, no place, no song.
func test_one_thing_is_said_at_one_time() -> void:
	var s := await _session()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var c := _lesson()
	var rd := Radio.new()
	holder.add_child(rd)
	rd.now = {"title": "Orbiting A Distant Planet", "artist": "Quantum Jazz"}
	rd.role = "run"
	hud.radio = rd
	hud.lit_for_test = null
	hud.prompts.at_edge_t = 0.0
	var two := {}
	var over := {}
	var seen := {}
	for k in 6000:
		rd.changed = 2.0 if k % 400 < 200 else 9.0
		# (five seconds in which something happens all the time, and five in which he is left alone)
		if k % 600 == 300:
			if s.score.open:
				s.score.bank()
			if s.sim.state == SkaterSim.S.BAIL:
				s.sim.respawn()
			hud.prompts.for_test = false
			hud.prompts.say = {}
			hud.prompts.wants = false
			c.known.clear()
			for l: Array in Coach.LESSONS:
				c.known[l[0]] = l[0] != "flip"
			c.known.erase("flip")
			c.begin()
			hud._tell_was.clear()
		if k % 100 == 0 and s.sim.state != SkaterSim.S.BAIL:
			s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
		if k % 1200 == 350:
			hud.notice("Forebay Basin", "", 2.4)
		if k % 40 == 0 and k % 600 < 300:
			match rng.randi() % 12:
				0, 1:
					_grind(s, [3, 1, 2, 6, 5][rng.randi() % 5])
				2:
					if s.score.open:
						s.score.bank()
				3:
					s.sim._bail("Landed sideways")
				4:
					s.sim.respawn()
					s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
				5:
					s.score.feed.append({"k": "tell", "text": "Too far from the ledge"})
				6:
					s.score.feed.append({"k": "gap", "name": "Headwall Drop", "first": true})
				7:
					hud.notice("Forebay Basin", "", 2.4)
				8:
					s.score.feed.append({"k": "touch", "what": "ledge", "why": "Knocked the ledge", "share": 0.5, "n": 1, "left": 1.0, "had": 2.0})
				9:
					hud.won("Goal done", "A line of five obstacles")
				10:
					hud.prompts.for_test = true
					hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true}), "poly": 0, "hand": 1}
					hud.prompts.wants = true
				11:
					hud.prompts.for_test = false
					hud.prompts.say = {}
					hud.prompts.wants = false
		hud.prompts.a = move_toward(hud.prompts.a, 1.0 if not hud.prompts.say.is_empty() and c.a < 0.05 and hud.prompt_free() else 0.0, 0.1)
		c.tick(1.0 / 60.0, s.sim, hud.lesson_fits() and not hud.prompts.wants)
		await _go(s, 1)
		var v := _says()
		for n: String in v:
			seen[n] = true
		seen["call"] = seen.has("call") or _there("call")
		if v.size() > 1 and not v == ["prompt", "steer"]:
			two[str(v)] = k
		if (s.score.open or not hud._live.is_empty()) and v.any(func(n: String) -> bool: return n in ["coach", "note", "radio", "keys", "extra"]):
			over[str(v)] = k
	check(two.is_empty(), "two things at one time (and the picture it was in): %s" % str(two))
	check(over.is_empty(), "over a line that is open: %s" % str(over))
	for n: String in ["fell", "tell", "prompt", "coach", "note", "call"]:
		check(seen.get(n, false), "%s was there at all: %s" % [n, str(seen)])
	hud.coach = null
	hud.radio = null


## The song, what the best was, and the names of places over the number are not there in a run; the clock, the total and the key that opens the controls (Ryan's own) are.
func test_what_is_not_there_in_a_run() -> void:
	var s := await _session()
	var rd := Radio.new()
	holder.add_child(rd)
	rd.now = {"title": "Orbiting A Distant Planet", "artist": "Quantum Jazz"}
	rd.role = "run"
	rd.changed = 2.0
	hud.radio = rd
	hud.best = 123456
	hud.key_line = true
	await _go(s, 30)
	var t := _texts(await _written())
	check(not t.has("Orbiting A Distant Planet") and not t.any(func(x): return x.begins_with("best ")), "no song, no best: %s" % str(t))
	check(t.has("0") and t.has("2:00") and t.has("controls and tricks"), "score, clock, and which key: %s" % str(t))
	_grind(s, 3)
	_grind(s, 1)
	await _go(s, 8)
	check(not _there("places"), "no name under the number")
	# practice has them
	hud.practice = true
	rd.changed = 2.0
	hud.clear()
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 1.0e9)
	s.listening = false
	await _go(s, 30)
	check(_there("radio"), "in practice the song is named")
	hud.radio = null


# ---- the lesson -------------------------------------------------------------------------------------------

## No lesson while a line is open, whatever it is worth, nor while one goes, nor when he does not roll; and then it waits until there has been nothing for a while.
func test_a_lesson_waits_for_the_line() -> void:
	var s := await _session()
	await _go(s, 4)
	check(hud.lesson_fits(), "nothing is there")
	s.score.on_event({"e": "air", "kind": "pop"})
	s.score.open = true
	check(not hud.lesson_fits(), "a line for which no place counts yet is a line")
	s.score.open = false
	check(hud.lesson_fits() or hud.quiet_t < QUIET, "nothing again")
	hud.out = {"lost": false, "mult": 1, "told": "", "places": [], "value": 100, "base": 100, "t": 0.0, "rows": [], "why": ""}
	check(not hud.lesson_fits(), "nor while one that was banked goes")
	hud.out = {}
	for st: int in [SkaterSim.S.AIR, SkaterSim.S.GRIND, SkaterSim.S.BAIL]:
		s.sim.state = st
		check(not hud.lesson_fits(), "state %d: he does not roll" % st)
	s.sim.state = SkaterSim.S.RIDE
	# (who crouches is about to jump: it would stand there for a tenth of a second)
	hud.quiet_t = 9.0
	s.sim.loading = true
	check(not hud.lesson_fits(), "nor does one begin as he crouches for a jump")
	s.sim.loading = false
	# a whole one: it stands, a line opens, it is gone within a tenth of a second, and is back only when nothing has been there for QUIET
	var c := _lesson()
	var t := [0.0]
	for k in 600:
		c.tick(1.0 / 60.0, s.sim, hud.lesson_fits() and not hud.prompts.wants)
		await _go(s, 1)
		if k % 100 == 0:
			s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
		if _there("coach") and c.a >= 1.0:
			break
	check(_there("coach"), "a lesson stands")
	s.score.open = true
	s.score.patience = LineScore.PATIENCE
	s.score.base = 12.0
	for k in 7:
		c.tick(1.0 / 60.0, s.sim, hud.lesson_fits())
		await _go(s, 1)
	check(not _there("coach", 0.02), "a line opens, and it is gone")
	s.score.bank()
	var since := -1
	for k in 400:
		c.tick(1.0 / 60.0, s.sim, hud.lesson_fits())
		await _go(s, 1)
		if k % 100 == 0:
			s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
		if hud.line_there() or not hud.paying.is_empty() or _there("call"):
			since = -1
			check(not _there("coach"), "not while anything of the line is there")
		else:
			since += 1
		if _there("coach"):
			check(since >= int(QUIET * 60.0) - 2, "it has been quiet for %.2f s" % (since / 60.0))
			break
	check(_there("coach"), "and it comes again")
	hud.coach = null


## In a run it stands in one place, on a plate, whoever is where; without its marks, and with no arrow; H skips it, and it says so.
func test_a_lesson_is_calm_and_can_be_read() -> void:
	var s := await _session()
	var c := _lesson("spin")
	var at := {}
	for size: Vector2 in SIZES:
		hud.size = size
		for him: Rect2 in [HIM, Rect2(1300, 420, 300, 560), Rect2(900, 100, 240, 420)]:
			hud.him_for_test = him
			c.a = 1.0
			c._on = true
			c.asking = "spin"
			c.text = Coach.words(Coach.LESSONS.filter(func(l): return l[0] == "spin")[0][2], false)
			c.note = "H skips it"
			c.target = Vector3(0.6, 0.4, 2.0)
			s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
			hud.quiet_t = 9.0
			await _go(s, 12)
			var w := await _written()
			var l := w.filter(func(x): return String(x[0]).begins_with("Hold Space and") or String(x[0]).begins_with("keep Q"))
			check(l.size() == 2, "%s, %s: it stands there: %s" % [str(size), str(him), str(_texts(w))])
			for x: Array in l:
				check(x[5] is Color and (x[5] as Color).is_equal_approx(Ink.PLATE), "'%s' on a plate" % x[0])
				check(int(x[3]) >= 40, "'%s': %d" % [x[0], int(x[3])])
				if x[0] == l[0][0]:
					at[[size, (x[1] as Rect2).position.round()]] = true
			check(_texts(w).has("H skips it"), "what skips it: %s" % str(_texts(w)))
			check(not _there("mark", 0.02), "no arrow")
			check(int((hud._piece("coach").key as Array)[3]) == 0, "no marks: %s" % str(hud._piece("coach").key))
	check(at.size() == SIZES.size(), "in one place in every window: %s" % str(at.keys()))
	# in practice it has its marks
	hud.practice = true
	hud.size = SIZES[0]
	hud.him_for_test = HIM
	c.run = false
	c._count()
	await _go(s, 6)
	check(int((hud._piece("coach").key as Array)[3]) > 5, "in practice: %s" % str(hud._piece("coach").key))
	hud.coach = null


## What a first run asks is asked where it can be done, in the picture before him, and not again and again.
func test_a_lesson_of_a_place_is_asked_where_it_is_seen() -> void:
	var edges := EdgeSet.new()
	edges.add_polyline(PackedVector3Array([Vector3(-4, 1.5, -20), Vector3(4, 1.5, -20)]), "coping", "steel", Vector3(0, 0, 1), Vector3.UP, 0.0, false, "Lip", 1)
	edges.build()
	var c := Coach.new()
	c.on = true
	c.run = true
	c.know({1: "Lip"}, edges)
	var sim := SkaterSim.new()
	sim.pos = Vector3(0, 0, 0)
	for k: Array in [[Vector3(0, 0, -5), 20.0, false, "20 m before him"], [Vector3(0, 0, -5), 10.0, true, "10 m before him"], [Vector3(0, 0, 5), 10.0, false, "10 m behind him"], [Vector3(5, 0, 0), 10.0, false, "10 m at his side"]]:
		sim.pos = Vector3(0, 0, -20.0 + float(k[1]))
		sim.vel = k[0]
		check((c.site("pump", sim) is Vector3) == k[2], "%s: %s" % [k[3], str(c.site("pump", sim))])
	c.run = false
	sim.pos = Vector3.ZERO
	sim.vel = Vector3(0, 0, -5)
	check(c.site("pump", sim) is Vector3, "in practice 20 m before him is near enough")
	check(Coach.RUN_TIMES == 1, "in a run each is asked once: %d" % Coach.RUN_TIMES)


# ---- what is won and lost ---------------------------------------------------------------------------------

func _call() -> Array:
	return (hud._piece("call").key as Array) if _there("call") else []


func _call_ok(w: Array, text: String, sub: String, where: String) -> void:
	# (the number of the line says "× 2" too, low at the left)
	var l := w.filter(func(x): return String(x[0]) == text and not ((x[1] as Rect2).position.x < 700.0 and (x[1] as Rect2).position.y > 780.0))
	check(l.size() == 1, "%s: '%s' is there: %s" % [where, text, str(_texts(w))])
	if l.size() != 1:
		return
	check(int(l[0][3]) >= 72, "%s: large: %d" % [where, int(l[0][3])])
	var r: Rect2 = l[0][1]
	check(not r.intersects(hud.him), "%s: not on him: %s %s" % [where, str(r), str(hud.him)])
	var near := maxf(maxf(hud.him.position.x - r.end.x, r.position.x - hud.him.end.x), 0.0)
	var up := maxf(maxf(hud.him.position.y - r.end.y, r.position.y - hud.him.end.y), 0.0)
	check(near <= 160.0 and up <= 40.0, "%s: beside him: %.0f across, %.0f up" % [where, near, up])
	if sub != "":
		var q := w.filter(func(x): return String(x[0]) == sub)
		check(q.size() == 1 and int(q[0][3]) >= 36 and q[0][5] is Color and (q[0][5] as Color).is_equal_approx(Ink.PLATE), "%s: '%s' under it, on a plate: %s" % [where, sub, str(q)])


## A touch: one large word where he is, in the same moment, with what it costs; the bar shows what goes. A second ends the line, which is paid whole. With no line open it says nothing.
func test_a_touch_is_shown_large_where_he_is() -> void:
	var s := await _session()
	for him: Rect2 in [HIM, Rect2(200, 300, 260, 560), Rect2(1500, 300, 300, 560)]:
		hud.clear()
		hud.him_for_test = him
		s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
		s.listening = false
		for g in [3, 1, 2]:
			_grind(s, g)
		await _go(s, 120)
		s.score.patience = 2.0
		s.score.open = true
		await _go(s, 2)
		s.score.patience = 1.0
		s.score.feed.append({"k": "touch", "what": "ledge", "why": "Knocked the ledge", "share": 0.5, "n": 1, "left": 1.0, "had": 2.0})
		await _go(s, 6)
		_call_ok(await _written(), "Bump", "half of the bar", str(him))
		check(not _there("tell"), "no other sentence")
		check(hud._bar_gone.visible and hud._bar_gone.size.x > 30.0, "the piece that goes is seen: %s %s" % [str(hud._bar_gone.visible), str(hud._bar_gone.size)])
		var stood := 0
		for k in 120:
			s.score.patience = 1.0
			await _go(s, 1)
			stood += int(_there("call", 0.5))
		check(stood / 60.0 >= CALL_S - 0.15 and stood / 60.0 < 2.2, "it stands %.2f s" % (stood / 60.0))
		check(not hud._bar_gone.visible, "and the piece is gone")
		# the second
		s.score.feed.append({"k": "touch", "what": "ledge", "why": "Knocked the ledge", "share": 0.0, "n": 2, "left": 1.0, "had": 1.0})
		var worth := int(hud.shown_line().value)
		s.score._bank("stumble", s.score.mult, "Knocked the ledge")
		await _go(s, 8)
		_call_ok(await _written(), "Line over", "two bumps: %s paid" % Ink.commas(int(s.score.lines[-1].value)), "the second, " + str(him))
		check(worth > 0, "there was a line")
		check(not _texts(await _written()).any(func(x): return x.contains("half is paid") or x.begins_with("Bumped")), "nothing else about it: %s" % str(_texts(await _written())))
	# no line
	hud.clear()
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	s.listening = false
	await _go(s, 4)
	s.score.on_event({"e": "brush", "what": "wall", "dv": 1.0, "why": "brushed the wall"})
	s.score.on_event({"e": "stumble", "t": 0.0, "pos": Vector3.ZERO, "why": "Knocked the wall"})
	await _go(s, 10)
	check(not _there("call") and not _there("tell"), "with no line open nothing is said")


## Another obstacle, a goal, a gap that is new, the first line that is paid: one large word. A gap that is known says nothing, nor does the first obstacle.
func test_what_is_won_is_one_large_word() -> void:
	var s := await _session()
	_grind(s, 3)
	await _go(s, 10)
	check(not _there("call"), "the first obstacle multiplies nothing: %s" % str(_call()))
	_grind(s, 1)
	await _go(s, 8)
	_call_ok(await _written(), "× 2", "Long ledge", "the second")
	await _go(s, 120)
	check(not _there("call"), "it goes")
	s.score.patience = LineScore.PATIENCE
	s.score.open = true
	s.score.feed.append({"k": "gap", "name": "Headwall Drop", "first": true})
	await _go(s, 8)
	_call_ok(await _written(), "New gap", "Headwall Drop", "a gap")
	check(hud.notices.is_empty(), "and it is in no other place")
	await _go(s, 130)
	hud.known_gaps = {"Headwall Drop": true}
	hud._gaps_now.clear()
	s.score.feed.append({"k": "gap", "name": "Headwall Drop", "first": false})
	await _go(s, 8)
	check(not _there("call") and hud.notices.is_empty(), "one that is known: %s" % str(_call()))
	hud.won("Goal done", "A line of five obstacles")
	await _go(s, 8)
	_call_ok(await _written(), "Goal done", "A line of five obstacles", "a goal")
	# the first time: why it is multiplied; that it is paid
	await _go(s, 130)
	hud.clear()
	hud.once = {"safe": true, "steer": true}
	hud.says_once = true
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	s.listening = false
	_grind(s, 3)
	_grind(s, 1)
	await _go(s, 8)
	_call_ok(await _written(), "× 2", Hud.MULT_SAYS, "the first time it is said why")
	await _go(s, 170)
	_grind(s, 2)
	await _go(s, 8)
	_call_ok(await _written(), "× 3", "Bar", "then by its name")
	await _go(s, 130)
	s.score.bank()
	await _go(s, 8)
	_call_ok(await _written(), "Banked", "", "the first line that is paid")
	await _go(s, 200)
	_grind(s, 3)
	s.score.bank()
	await _go(s, 8)
	check(not _there("call"), "and only the first: %s" % str(_call()))


## Two at once: one after the other, each for as long as it needs; none that is old.
func test_large_words_wait_for_one_another() -> void:
	var s := await _session()
	await _go(s, 4)
	# (and a goal is a sentence: it is to be read)
	var goal := "Flip into a planter, grind two metres of it"
	hud.won("× 2", "Long ledge")
	hud.won("Goal done", goal)
	hud.won("New gap", "Headwall Drop")
	var stood := {}
	for k in 600:
		# (the lot is small: he does not come to its end)
		if k % 100 == 0:
			s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
		await _go(s, 1)
		if _there("call", 0.5):
			stood[_call()[0]] = int(stood.get(_call()[0], 0)) + 1
	for t: String in ["× 2", "Goal done", "New gap"]:
		var least := maxf(CALL_S, READ * goal.split(" ").size() if t == "Goal done" else 0.0) - 0.15
		check(stood.get(t, 0) / 60.0 >= least, "'%s' stood %.2f s of %.2f" % [t, stood.get(t, 0) / 60.0, least])
	# what is lost comes at once
	hud.won("× 2", "Long ledge")
	await _go(s, 20)
	s.score.open = true
	s.score.feed.append({"k": "touch", "what": "ledge", "why": "Knocked the ledge", "share": 0.5, "n": 1, "left": 1.0, "had": 2.0})
	await _go(s, 6)
	check(_call().size() > 0 and _call()[0] == "Bump", "what is lost does not wait: %s" % str(_call()))


# ---- what is not said any more ----------------------------------------------------------------------------

## One reason for less, and only where it matters.
func test_one_reason_for_less() -> void:
	var said := {}
	for w: String in ["flat ground", "same spot", "same place", "late pop", "2nd time", "3rd Kickflip", "4th time", "2nd Frontside 50-50", "brushed the wall", "brushed the hubba"]:
		for pay: float in [0.05, 0.3, 0.5, 0.7, 0.9]:
			var t: String = Hud.Plain.why(w, pay)
			if t != "":
				said[t] = true
			check(t == "" or pay < 0.6, "'%s' at %.1f: '%s'" % [w, pay, t])
	# (until Nov 30 it was all "done before": said beside a trick that had not been, where the obstacle had; round 5. Each is one word, and true)
	check(said.keys() == ["same obstacle", "in one place", "done before"], "what is said: %s" % str(said.keys()))


## What missed is told to who was at an edge and tried; not "too late to jump", nor of a lip he never wanted; nothing twice within a few seconds.
func test_what_missed_is_told_to_who_tried() -> void:
	var s := await _session()
	await _go(s, 4)
	# (of the two that do not count the one for the balance is told since round 7: test_a_jump_that_does_not_count_is_told)
	for t: String in ["Past the edge: no pop"]:
		s.score.feed.append({"k": "tell", "text": t})
		await _go(s, 6)
		check(not _there("tell"), "'%s' is not told in a run" % t)
	hud.prompts.at_edge_t = 9.0
	s.score.feed.append({"k": "tell", "text": "Too far from the ledge"})
	await _go(s, 6)
	check(not _there("tell"), "he was at no edge")
	hud.prompts.for_test = true
	hud.prompts.at_edge_t = 0.4
	s.score.feed.append({"k": "tell", "text": "Too square to the ledge"})
	await _go(s, 6)
	check(_there("tell"), "he was")
	await _go(s, 120)
	hud.prompts.at_edge_t = 0.4
	s.score.feed.append({"k": "tell", "text": "Too square to the ledge"})
	await _go(s, 6)
	check(not _there("tell"), "not the same again at once")
	s.score.feed.append({"k": "tell", "text": "Too fast for the coping"})
	await _go(s, 6)
	check(not _there("tell"), "nobody asked him for a lip")
	var c := _lesson("stall")
	c.asking = "stall"
	c._on = true
	s.score.feed.append({"k": "tell", "text": "Too fast for the coping"})
	await _go(s, 6)
	check(_there("tell"), "now somebody has")
	hud.coach = null


## A district is named, and nothing else: no goal, no metres; and the name goes when a line opens.
func test_a_place_is_a_name_and_no_more() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	await _f(10)
	main.scores.runs = 3
	main.go("run")
	await _f(30)
	hud = main.hud
	hud.clear_notices()
	main.been.clear()
	main.in_zone = "plaza"
	main.in_zone_t = 5.0
	main.coach.on = false
	main.settings.lessons = "Off"
	main.settings.prompts = "Off"
	main._apply_settings()
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	main.test_place(0.6, 0.0, 12.0, 0.0, 3.0)
	await _f(30)
	hud.clear_notices()
	main.been.clear()
	main.in_zone = "plaza"
	main.in_zone_t = 5.0
	main._where(1.0 / 60.0)
	if not hud.notices.is_empty():
		check(String(hud.notices[0].sub) == "" and not hud.notices[0].has("goal"), "its name and no more: %s" % str(hud.notices[0]))
	hud.clear_notices()
	hud.notice("Forebay Basin", "", 2.4)
	for k in 60:
		await _f(1)
		if _there("note", 0.9):
			break
	check(_there("note", 0.5), "a name stands")
	main.session.score.open = true
	main.session.score.patience = LineScore.PATIENCE
	await _f(14)
	check(not _there("note"), "a line opens, and it goes")


# ---- it can be read ---------------------------------------------------------------------------------------

## Everything a run can write: what is small lies on a plate, what is large has an edge of its own, and both stand out from what they lie on over white, black, brick, leaves and sky.
func test_every_word_of_a_run_can_be_read() -> void:
	var s := await _session()
	var w: Array = []
	hud.practice = false
	Ink.spy = []
	hud.sample(1)
	# (the list of the keys and what stands under the score are practice's)
	hud._piece("keys").put(null)
	hud._piece("extra").put(null)
	await _f(2)
	w.append_array(Ink.spy)
	Ink.spy = null
	hud.sample(0)
	# what he is told as he lies there, and a small reason beside the trick
	for k in 2:
		_grind(s, 3)
		_grind(s, 1)
		s.score.feed.append({"k": "trick", "name": "Kickflip", "pts": 120, "again": true, "factor": 0.4, "q": 1.0, "tight": false, "why": "3rd Kickflip"})
		await _go(s, 8)
		w.append_array(await _written())
		if k == 1:
			s.sim._bail("Landed sideways")
			s.sim.stay_down = true
			await _go(s, 20)
			w.append_array(await _written())
	check(w.size() > 20, "they are written: %d" % w.size())
	var worst := 99.0
	var what := ""
	for x: Array in w:
		# (Ryan's own small line, which is not to be read at speed: t109)
		if String(x[0]) in [Hud.KEYLINE_SAYS, "Tab"]:
			continue
		var t := String(x[0])
		var row: bool = int(x[3]) >= Hud.PTS and (x[6] == Ink.bold or x[6] == Ink.tab)
		if int(x[3]) < LARGE and not row:
			check(x[5] is Color and not (x[5] as Color).is_equal_approx(Ink.EDGE), "'%s' (%d) lies on a plate" % [t, int(x[3])])
		for g: Color in GROUNDS:
			if not x[5] is Color:
				continue
			var u := g.blend(x[5])
			var r := ratio(u.blend(x[4]), u)
			if r < worst:
				worst = r
				what = t
	check(worst >= LEAST, "'%s': %.2f" % [what, worst])
	info["the least contrast in a run"] = "%.2f ('%s')" % [worst, what]


## The plates are small and have sharp edges: none is larger than what is written on it and a little.
func test_the_plates_are_small() -> void:
	var s := await _session()
	var c := _lesson("spin")
	c.a = 1.0
	c._on = true
	c.asking = "spin"
	c.text = Coach.words(Coach.LESSONS.filter(func(l): return l[0] == "spin")[0][2], false)
	c.note = "H skips it"
	hud.quiet_t = 9.0
	await _go(s, 12)
	var w := (await _written()).filter(func(x): return String(x[0]).begins_with("Hold Space and") or String(x[0]).begins_with("keep Q") or String(x[0]) == "H skips it")
	var all := Rect2()
	for x: Array in w:
		all = x[1] if all.size.x == 0.0 else all.merge(x[1])
	var r: Rect2 = hud.lesson_rect()
	check(r.encloses(all) and r.size.x <= all.size.x + 70.0 and r.size.y <= all.size.y + 60.0, "the plate %s of %s" % [str(r), str(all)])
	check(r.size.x * r.size.y <= 0.075 * 1920.0 * 1080.0, "of the picture: %.1f %%" % (100.0 * r.size.x * r.size.y / (1920.0 * 1080.0)))
	hud.coach = null


# ---- the sign at an edge ----------------------------------------------------------------------------------

## What it says is chosen once and kept: it was asked ten times a second, and said so. (What is all that is missing to "now", W still down, waits for no other reason to have been read.)
func test_the_sign_says_one_thing() -> void:
	await _session()
	var g := hud.sign
	# (what the simulation answers ten times a second, as it was at the parapet in the critic's third run)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var most := 0
	for round_ in 40:
		g.forget()
		var last := ""
		var turns := 0
		var since := 0.0
		var words := {}
		for k in 240:
			if k % 6 == 0:
				g.ask("now" if rng.randf() < 0.15 else ["closer", "turn along", "not yet", "slower", "let go of W", "", "too close"][rng.randi() % 7])
			g.tick(1.0 / 60.0)
			if g.word != last:
				if last != "":
					turns += 1
					check(since >= (NOW_S if last == "now" else (0.0 if g.word == "now" or g.word.begins_with("let go") else LEAST_S)) - 0.02, "'%s' stood %.2f s before '%s'" % [last, since, g.word])
				last = g.word
				since = 0.0
			since += 1.0 / 60.0
			if g.word != "":
				words[g.word] = true
			check(g.word != "not yet", "that says nothing")
		most = maxi(most, words.keys().filter(func(x): return x != "now").size())
	check(most <= 2, "two reasons at the most at one edge: %d" % most)
	# what is steady comes soon
	g.forget()
	for k in 30:
		if k % 6 == 0:
			g.ask("closer")
		g.tick(1.0 / 60.0)
	check(g.word == "closer", "half a second of the same is said: '%s'" % g.word)
	g.ask("now")
	g.tick(1.0 / 60.0)
	check(g.word == "now", "now comes at once")
	g.ask("closer")
	for k in 10:
		g.tick(1.0 / 60.0)
	check(g.word == "now", "and stays %.2f s" % NOW_S)
	for k in 5:
		g.tick(1.0 / 60.0)
	check(g.word != "now", "and then it is gone, whatever the reason is: '%s'" % g.word)
	# a reason that is gone leaves nothing behind it: the sign is empty, not another word
	g.forget()
	check(g.word == "", "a new edge begins with nothing")


## It stands on the edge itself, beside him, and is as clear before "now" as after: what is not there yet is not grey.
func test_the_sign_stands_at_the_edge() -> void:
	var s := await _session()
	hud.prompts.for_test = true
	hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true}), "poly": 0, "hand": 1}
	hud.prompts.a = 1.0
	for k: Array in [[false, "closer"], [true, "now"]]:
		hud.lit_for_test = k[0]
		hud.sign.forget()
		for i in 60:
			hud.prompts.beside = 1.5
			await _go(s, 1)
		var w := await _written()
		var l := w.filter(func(x): return String(x[0]) == k[1])
		check(l.size() == 1 and float(l[0][2]) > 0.95, "'%s': %s" % [k[1], str(_texts(w))])
		if l.size() == 1:
			check(not (l[0][1] as Rect2).intersects(hud.him) and int(l[0][3]) >= 44, "not on him, %d: %s" % [int(l[0][3]), str(l[0][1])])
			check((l[0][1] as Rect2).end.y < 1080.0 - 130.0, "not at the foot of the picture: %s" % str(l[0][1]))
		var keys := w.filter(func(x): return String(x[0]) == "Hold")
		check(keys.size() == 1 and float(keys[0][2]) > 0.95 and keys[0][5] is Color and (keys[0][5] as Color).is_equal_approx(Ink.PLATE), "what to press is as clear, on a plate: %s" % str(keys))
	hud.prompts.for_test = false


# ---- how long ---------------------------------------------------------------------------------------------

## A sentence that comes stands long enough to be read, as long as nothing better has come (a line, a fall, what is won).
func test_a_sentence_can_be_read() -> void:
	var s := await _session()
	await _go(s, 4)
	hud.prompts.at_edge_t = 0.2
	hud.prompts.for_test = true
	s.score.feed.append({"k": "tell", "text": "Too square to the ledge"})
	var stood := 0
	var text := ""
	for k in 300:
		await _go(s, 1)
		if _there("tell", 0.5):
			stood += 1
			text = String((hud._piece("tell").key as Array)[0])
	check(stood / 60.0 >= maxf(LEAST_S, READ * text.split(" ").size()), "'%s' stood %.2f s" % [text, stood / 60.0])
	hud.notice("Forebay Basin", "", 2.4)
	stood = 0
	for k in 300:
		await _go(s, 1)
		stood += int(_there("note", 0.5))
	check(stood / 60.0 >= LEAST_S, "a name stood %.2f s" % (stood / 60.0))
	# a lesson: from when it can be read until it goes for good
	var c := _lesson("flip")
	stood = 0
	for k in 1500:
		if k % 100 == 0:
			s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
		c.tick(1.0 / 60.0, s.sim, hud.lesson_fits())
		await _go(s, 1)
		if _there("coach", 0.5):
			stood += 1
		elif stood > 0:
			break
	check(stood / 60.0 >= READ * c.text.split(" ").size() and stood / 60.0 <= 8.0, "a lesson stood %.2f s" % (stood / 60.0))
	var gone := 0
	for k in 1500:
		if k % 100 == 0:
			s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
		c.tick(1.0 / 60.0, s.sim, hud.lesson_fits())
		await _go(s, 1)
		if _there("coach", 0.5):
			break
		gone += 1
	check(gone / 60.0 >= 8.0, "and the next came %.1f s after it" % (gone / 60.0))
	hud.coach = null


# ---- what two fresh readers found missing (Nov 29, 20:55) --------------------------------------------------

## Who holds LOCK at a wall where there is no edge, and does not ride it, is told what was missing, asked for or not; who has ridden one is not, nor who is at an edge, nor who holds nothing.
func test_a_wall_that_was_not_ridden_is_told() -> void:
	var at := {"far": 0.6, "along": 1.6, "into": 4.0}
	for k: Array in [[at, true, false, false, "Too straight at the wall: more along it"], [at, false, false, false, ""], [at, true, true, false, ""], [at, true, false, true, ""],
			[{"far": 2.2, "along": 1.6, "into": 4.0}, true, false, false, ""], [{"far": 0.6, "along": 5.0, "into": 0.2}, true, false, false, ""]]:
		for how: String in ["brush", "stumble"]:
			var c := Coach.new()
			var sim := SkaterSim.new()
			c.begin()
			c.on = false
			if k[2]:
				c.known["wall"] = true
			c.edge_near = k[3]
			sim._bits = SkaterSim.B_LOCK if k[1] else 0
			c.tick(1.0 / 60.0, sim)
			c._wall_look_t = 0.1 if k[1] else 9.0
			c._wall_seen = k[0]
			c.on_event({"e": how, "what": "the wall", "dv": 1.0, "why": "Knocked the wall"})
			check(c.answer == k[4], "%s, %s: '%s'" % [how, str(k), c.answer])
	# he falls at it: it stands under why
	var s := await _session()
	var d := Coach.new()
	d.begin()
	d.on = false
	hud.coach = d
	s.sim._bits = SkaterSim.B_LOCK
	d.tick(1.0 / 60.0, s.sim)
	d._wall_look_t = 0.1
	d._wall_seen = at
	s.sim.stay_down = true
	s.sim._bail("Hit the wall")
	d.on_event({"e": "bail", "why": "Hit the wall"})
	await _go(s, 20)
	var t := _texts(await _written())
	check(t.has("Hit the wall") and t.has("Too straight at the wall: more along it"), "why, and what to do: %s" % str(t))
	hud.coach = null


## The rule of the game is one of the first lessons, and is said where he looks when it happens; nothing in the settings is there for nothing, and none names what makes no sound.
func test_the_rule_and_the_settings() -> void:
	var ids: Array = Coach.LESSONS.map(func(l): return l[0])
	check(ids.find("link") <= 3, "what multiplies is the third lesson after how to push: %s" % str(ids))
	check(String(Coach.LESSONS[ids.find("link")][2]).begins_with("Every new obstacle in a line multiplies it."), "in these words: '%s'" % Coach.LESSONS[ids.find("link")][2])
	check(Hud.MULT_SAYS == "every new obstacle multiplies", "and as it happens: '%s'" % Hud.MULT_SAYS)
	check(Options.CHOICES.edges == ["Off", "On"] and Options.DEFAULTS.edges == "Off", "the edge within reach: %s, %s" % [str(Options.CHOICES.edges), Options.DEFAULTS.edges])
	var s := {}
	Options.mend(s)
	for x: Dictionary in Options.items(s, null, false):
		if x.id == "place":
			check(not String(x.help).contains("people"), "'%s'" % x.help)


# ---- sooner and smaller than theirs (rounds/04/measured_first/compare_all.md) -------------------------------

const LINE_AREA := 3.47           # % of the picture: the score and one line of tricks of THPS 1+2
const BANNER_AREA := 1.6          # ... its goal banner
const IDLE_AREA := 2.63           # ... what is always there
const LANDED_S := 0.30            # from the touchdown to what the line is worth (THPS 3+4: 0.335)
const NAMED_S := 0.22             # from the balance to the manual's name (0.238)


func _percent(area: float) -> float:
	return 100.0 * area / (hud.size.x * hud.size.y)


## What stands on the picture covers no more of it than theirs.
func test_smaller_than_theirs() -> void:
	var s := await _session()
	var areas: Array = []
	for k: Array in [["Backside 50-50", 151, 1161, 3], ["Kickflip", 296, 812, 1], ["Switch Frontside Shove-It", 188, 2036, 5], ["Manual", 52, 346, 2], ["Frontside Boardslide", 210, 10420, 4]]:
		hud.clear()
		s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
		s.listening = false
		s.score.open = true
		s.score.base = k[2]
		s.score.mult = k[3]
		s.score.feed.append({"k": "trick", "name": k[0], "pts": k[1], "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": ""})
		s.score.patience = LineScore.PATIENCE
		await _go(s, 8)
		areas.append(_percent(hud._rows_rect().get_area() + hud._number_rect().get_area()))
		# (what is said of it is in it)
		var w := await _written()
		for x: Array in w:
			if (x[1] as Rect2).position.y > 540.0 and (x[1] as Rect2).position.x < 960.0:
				var r: Rect2 = hud._rows_rect().merge(hud._number_rect()).grow(14.0)
				check(r.encloses(x[1]), "'%s' at %s is in what is counted: %s" % [x[0], str(x[1]), str(r)])
	areas.sort()
	info["line, % of the picture"] = areas.map(func(a): return snappedf(a, 0.01))
	check(areas[areas.size() / 2] <= LINE_AREA and areas[-1] <= 4.57, "a line: %s" % str(areas))
	check(_percent(hud.idle_area()) <= IDLE_AREA, "what is always there: %.2f %%" % _percent(hud.idle_area()))
	info["always, %"] = snappedf(_percent(hud.idle_area()), 0.01)
	var b: Array = []
	for g: Dictionary in Goals.LIST:
		hud.clear()
		hud.won("Goal done", String(g.text))
		await _go(s, 4)
		check(_there("call"), "'%s' is there" % g.text)
		b.append(_percent(hud.call_area()))
	b.sort()
	info["goal, %: middle, most"] = [snappedf(b[b.size() / 2], 0.01), snappedf(b[-1], 0.01)]
	check(b[b.size() / 2] <= BANNER_AREA and b[-1] <= 2.4, "a goal: middle %.2f, most %.2f" % [b[b.size() / 2], b[-1]])


## What the line is worth, times what it is multiplied by, stands there from the touchdown on: nobody has to multiply, and it is the sum that is paid.
func test_what_it_is_worth_is_there_at_the_touchdown() -> void:
	var s := await _session()
	for g in [3, 1, 2]:
		_grind(s, g)
	await _go(s, 20)
	var worth := int(s.score.base) * s.score.mult
	var w := await _written()
	var l := w.filter(func(x): return String(x[0]) == Ink.commas(worth) and int(x[3]) >= 100)
	check(l.size() == 1, "%s = %d × %d: %s" % [Ink.commas(worth), int(s.score.base), s.score.mult, str(_texts(w))])
	check(_texts(w).has("× 3"), "and what it is multiplied by: %s" % str(_texts(w)))
	# a trick that lands: how soon its points are in it
	s.score.on_event({"e": "air", "kind": "pop", "t": 0.0, "pos": Vector3.ZERO, "vert": false, "group": 0, "late": false})
	s.score.on_event({"e": "flip", "id": "kickflip", "dir": 1, "t": 0.1})
	s.score.on_event({"e": "catch", "id": "kickflip", "t": 0.3, "n": 1})
	s.score.on_event({"e": "land", "t": 0.6, "pos": Vector3.ZERO, "quality": 2, "spin": 0.0, "kind": "pop", "dur": 0.6, "height": 0.4, "vert": false, "n": Vector3.UP, "group": 0})
	var n := 0
	while n < 60:
		await _go(s, 1)
		n += 1
		if int(hud._piece("number").key[0]) == int(s.score.base) * s.score.mult and int(s.score.base) * s.score.mult > worth:
			break
	check(n / 60.0 <= LANDED_S, "from the landing to what the line is worth: %.2f s (%d, %d)" % [n / 60.0, int(s.score.base) * s.score.mult, worth])
	# and what is paid is what stood there
	var stood := int(hud._piece("number").key[0])
	s.score.bank()
	check(int(s.score.lines[-1].value) == stood, "paid: %d, it stood there: %d" % [int(s.score.lines[-1].value), stood])


## A manual is named as soon as he is in it, before it is long enough to count.
func test_a_manual_is_named_at_once() -> void:
	var s := await _session()
	s.hold(true)
	s.sim.state = SkaterSim.S.RIDE
	for nose: bool in [false, true]:
		s.sim.manual = 0
		s.score.man = {}
		await _go(s, 10)
		s.sim.manual = -1 if nose else 1
		s.score.man = {"nose": nose, "d": 0.2, "t": 0.0, "group": 0, "tight": false}
		var n := 0
		while n < 60:
			s.score.man.t = n / 60.0
			await _go(s, 1)
			n += 1
			if _there("rows", 0.5) and String(hud._trick().get("name", "")) == ("Nose Manual" if nose else "Manual"):
				break
		check(n / 60.0 <= NAMED_S, "named after %.2f s" % (n / 60.0))
		check(n / 60.0 >= 0.08, "(but not who touches it and is gone: %.2f s)" % (n / 60.0))
		check(not _texts(await _written()).has("0") or _texts(await _written()).count("0") == 1, "with no points yet: %s" % str(_texts(await _written())))
	s.sim.manual = 0
	s.score.man = {}


## What is to be pressed at an edge does not wait for a name; the name goes.
func test_a_name_gives_way_to_an_edge() -> void:
	var s := await _session()
	hud.quiet_t = 9.0
	hud.notice("Forebay Basin", "", 2.4)
	await _go(s, 20)
	check(_there("note"), "a name stands")
	hud.prompts.wants = true
	check(hud.prompt_free(), "what is to be pressed may be said")
	await _go(s, 2)
	check(not _there("note"), "the name is gone")


## What is won comes again when what was lost has been said; and it gives way to him as he moves, at once, without going away. (Counted on the critic's first run: "A line of five obstacles" three times for a fifth of a second.)
func test_a_large_word_is_there_to_be_read() -> void:
	var s := await _session()
	await _go(s, 4)
	hud.won("Goal done", "A line of five obstacles")
	await _go(s, 12)
	s.score.open = true
	s.score.patience = LineScore.PATIENCE
	s.score.feed.append({"k": "touch", "what": "ledge", "why": "Knocked the ledge", "share": 0.5, "n": 1, "left": 1.0, "had": 2.0})
	var stood := {}
	for k in 300:
		await _go(s, 1)
		if _there("call", 0.5):
			stood[_call()[0]] = int(stood.get(_call()[0], 0)) + 1
	check(stood.get("Bump", 0) / 60.0 >= CALL_S - 0.15 and stood.get("Goal done", 0) / 60.0 >= CALL_S - 0.15, "both could be read: %s" % str(stood))
	# he comes towards it
	for way: float in [14.0, -14.0]:
		hud.clear()
		hud.him_for_test = HIM
		hud.won("Goal done", "A line of five obstacles")
		await _go(s, 10)
		check(_there("call", 0.9), "it is there")
		var least := 1.0
		for k in 30:
			hud.him_for_test = Rect2(HIM.position + Vector2(way * k, 0.0), HIM.size)
			await _go(s, 1)
			least = minf(least, hud._piece("call").modulate.a if hud._piece("call").visible else 0.0)
			check(not hud.call_rect().intersects(hud.him), "%d: not on him: %s %s" % [k, str(hud.call_rect()), str(hud.him)])
		check(least > 0.9, "and it stays: %.2f" % least)


# ---- what the seventh fresh person found (rounds/04/screens/person_7_report.txt) ---------------------------

## Once he has jumped the sign says what it said: it was "closer" and "turn along" in the air, to who had done what it asked.
func test_the_sign_does_not_change_in_the_air() -> void:
	var s := await _session()
	hud.prompts.for_test = true
	hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true}), "poly": 0, "hand": 1}
	hud.prompts.a = 1.0
	hud.lit_for_test = true
	s.sim.state = SkaterSim.S.RIDE
	await _go(s, 10)
	check(hud.sign.word == "now", "now: '%s'" % hud.sign.word)
	s.hold(true)
	s.sim.state = SkaterSim.S.AIR
	hud.lit_for_test = false
	hud.prompts.beside = 1.5
	for k in 60:
		await _go(s, 1)
		check(hud.sign.word == "now", "%d: in the air it says what it said: '%s'" % [k, hud.sign.word])
	s.sim.state = SkaterSim.S.RIDE
	hud.prompts.for_test = false


## Goals that are done with one line are one word, not a queue of them.
func test_goals_of_one_line_are_one_word() -> void:
	var s := await _session()
	await _go(s, 4)
	for g: String in ["Link the plaza to the basin", "Two metres above the basin", "A line of five obstacles"]:
		hud.won("Goal done", g)
	await _go(s, 8)
	var w := await _written()
	_call_ok(w, "3 goals done", "", "three at once")
	# (until Nov 30 each stood there by its name: five of them covered the skating for seconds, the fresh critic of round 4. Now the first, and how many more; two are both named; the page at the end has all)
	check(_texts(w).has("Link the plaza to the basin") and _texts(w).has("and 2 more"), "the first, and how many more: %s" % str(_texts(w)))
	var stood := 0
	for k in 400:
		if k % 100 == 0:
			s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
		await _go(s, 1)
		stood += int(_there("call", 0.5))
	check(stood / 60.0 >= 2.0 and stood / 60.0 <= 4.0, "once, for %.2f s" % (stood / 60.0))
	# two are both named
	for g: String in ["Link the plaza to the basin", "Two metres above the basin"]:
		hud.won("Goal done", g)
	await _go(s, 8)
	check(_texts(await _written()).has("Link the plaza to the basin") and _texts(await _written()).has("Two metres above the basin"), "two by their names: %s" % str(_texts(await _written())))
	for k in 260:
		await _go(s, 1)
	# one by itself is as it was
	hud.won("Goal done", "A line of five obstacles")
	await _go(s, 8)
	_call_ok(await _written(), "Goal done", "A line of five obstacles", "one")


## The sign at an edge stands off the large word.
func test_the_sign_keeps_off_the_large_word() -> void:
	var s := await _session()
	hud.won("Goal done", "Link the plaza to the basin")
	await _go(s, 8)
	var c := hud.call_rect()
	check(c.size.x > 0.0, "it is there")
	hud.prompts.for_test = true
	hud.prompts.a = 1.0
	for hand: int in [1, -1]:
		hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": hand > 0}), "poly": hand, "hand": hand}
		hud.lit_for_test = true
		hud.him_for_test = HIM
		for k in 20:
			await _go(s, 1)
			if _there("now") and _there("call"):
				check(not hud.now_rect().intersects(hud.call_rect()), "%d, %d: %s %s" % [hand, k, str(hud.now_rect()), str(hud.call_rect())])
	hud.prompts.for_test = false


## Which way to turn is said: "turn along" did not ("only after guessing the direction").
func test_which_way_to_turn() -> void:
	var W: GDScript = load("res://src/ui/why_not.gd")
	# [degrees towards the edge, it is on his right, what is said]
	for k: Array in [[40.0, true, "turn left"], [40.0, false, "turn right"], [-30.0, true, "turn right"], [-30.0, false, "turn left"]]:
		check(W.call("turn_word", k[0], k[1]) == k[2], "%s: '%s'" % [str(k), W.call("turn_word", k[0], k[1])])


# ---- the first thirty seconds of somebody new (main, Nov 29 23:50: "the lesson may stand then, calmly") ----

## In them a lesson stands over a small line too (a plain jump, for which no obstacle counts), in its one place, which is above where a line stands: nothing lies on anything. With an obstacle in it there is no lesson, and after them
## it is as ever.
func test_the_first_thirty_seconds() -> void:
	var s := await _session()
	var c := _lesson("flip")
	hud.early = true
	c.a = 1.0
	c._on = true
	c.asking = "flip"
	c.text = Coach.words(Coach.LESSONS.filter(func(l): return l[0] == "flip")[0][2], false)
	c.note = "H skips it"
	for size: Vector2 in SIZES:
		hud.size = size
		hud.clear()
		s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0}, 120.0)
		s.listening = false
		c.a = 1.0
		await _go(s, 6)
		var alone: Rect2 = hud.lesson_rect()
		s.score.open = true
		s.score.base = 12.0
		s.score.patience = LineScore.PATIENCE
		s.score.feed.append({"k": "trick", "name": "Switch Ollie", "pts": 12, "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": ""})
		for k in 30:
			c.a = 1.0
			await _go(s, 1)
		var w := await _written()
		check(hud.lesson_fits() and _texts(w).any(func(x): return x.begins_with("In the air, hold")) and _texts(w).has("Switch Ollie"), "%s: both: %s" % [str(size), str(_texts(w))])
		check(hud.lesson_rect() == alone, "%s: in its place: %s, %s" % [str(size), str(alone), str(hud.lesson_rect())])
		check(not alone.intersects(hud._rows_rect()) and not alone.intersects(hud._number_rect()), "%s: not on the line: %s, %s, %s" % [str(size), str(alone), str(hud._rows_rect()), str(hud._number_rect())])
		for i in w.size():
			for j in i:
				check(not (w[i][1] as Rect2).grow(-2.0).intersects((w[j][1] as Rect2).grow(-2.0)), "%s: '%s' lies on '%s'" % [str(size), w[i][0], w[j][0]])
		# while it is paid
		s.score.bank()
		await _go(s, 3)
		check(hud.lesson_fits(), "%s: nor does a small sum put it away" % str(size))
		# an obstacle
		s.score.open = true
		s.score.spots[3] = true
		check(not hud.lesson_fits(), "%s: with an obstacle in it there is none" % str(size))
		s.score.spots.clear()
		s.score.open = false
		await _go(s, 150)
	hud.early = false
	s.score.open = true
	check(not hud.lesson_fits(), "after them it is as ever")
	hud.coach = null


## In them the edge of the first grind has an arrow as well, which stands on it and does not move; and its lesson stands for as long as it takes to ride there.
func test_the_first_edge_has_an_arrow() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	main.scores.runs = 0
	main.go("run")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	await _f(20)
	hud = main.hud
	check(hud.early and main.coach.early, "a new player's first run has begun")
	var c: Coach = main.coach
	c.known["push"] = true
	c.known["pop"] = true
	main.test_place(0.6, 0.0, 12.0, 0.0, 2.0)
	await _f(60)
	main.session.hold(true)
	var cam: Camera3D = main.session.cam
	c._on = true
	c.asking = "lock"
	c.a = 1.0
	# (by what the camera has of the picture, which is square here; 0.45 of the display's height until the camera went up, n353)
	c.target = cam.project_position(cam.get_viewport().get_visible_rect().size * Vector2(0.62, 0.45), 9.0) - Vector3.UP * 0.30
	hud.coach = c
	for i in 3:
		hud._tick_mark(1.0 / 60.0)
	check(_there("mark"), "an arrow on the edge")
	c.asking = "pump"
	hud._mark_new = 9.0
	hud._tick_mark(1.0 / 60.0)
	check(not hud._piece("mark").visible, "for nothing else")
	main.session.hold(false)
	main.session.score.time_left = 89.0
	await _f(3)
	check(not hud.early and not c.early, "after thirty seconds it is over")
	main.scores.runs = 2
	main.go("run")
	await _f(3)
	check(not hud.early, "nor in any other run")


## Who jumps already and does not push is not asked to push all the half minute (in tools/ui/early_look.py it stood in 13 of 34 pictures, and how to grind never did): it could be read, and then the first grind is said.
func test_pushing_is_not_all_he_is_told() -> void:
	for early: bool in [true, false]:
		var c := Coach.new()
		c.run = true
		c.on = true
		c.early = early
		var sim := SkaterSim.new()
		sim.state = SkaterSim.S.RIDE
		sim.grounded = true
		sim.vel = Vector3(0, 0, -5)
		sim.fwd = Vector3(0, 0, -1)
		for i in 300:
			c.tick(1.0 / 60.0, sim, true)
			if c.asking == "push" and c.a >= 1.0:
				break
		check(c.asking == "push", "he is asked to: '%s'" % c.asking)
		c.known["pop"] = true
		var t := 0.0
		for i in 330:
			c.tick(1.0 / 60.0, sim, true)
			if c.asking == "push" and c._on:
				t += 1.0 / 60.0
		check(t >= READ * 5.0, "it could be read: %.1f s" % t)
		if early:
			check(c.asking == "lock" and c._on, "then the grind: '%s' after %.1f s" % [c.asking, t])
		else:
			check(c.asking == "push" and c._on, "later it is as ever: '%s'" % c.asking)


## What another obstacle is worth is no lesson for who has not ground one yet.
func test_the_rule_waits_for_the_first_grind() -> void:
	var c := Coach.new()
	c.run = true
	c.on = true
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.vel = Vector3(0, 0, -5)
	for id: String in ["push", "pop"]:
		c.known[id] = true
	# (the first edge is behind him: how to grind is not asked)
	c._first = [{"at": Vector3(0, 0.4, 60), "kind": "ledge", "dir": Vector3.FORWARD}]
	check(c.site("lock", sim) == null, "(no edge to say it of)")
	check(c._pick(sim) == "flip", "then the next that he can do: '%s'" % c._pick(sim))
	c.known["lock"] = true
	check(c._pick(sim) == "link", "after it, the rule: '%s'" % c._pick(sim))


# ---- what the eighth fresh person found (rounds/04/screens/person_8_report.txt) ----------------------------

class Tells extends "res://src/ui/why_not.gd":
	var w := ""
	func tick(_dt: float, _sim: SkaterSim, _e: Dictionary, _right: bool) -> void:
		said = w


## The line at an edge comes only where a jump would take it, or where one thing he can do would make it so: 12 of 30 lines in its first three runs (tests/edge_log.gd) had no sign, all but one of them because nothing helps, and
## "I did not know which edge was meant".
func test_a_line_only_where_something_can_be_done() -> void:
	var p := Prompts.new()
	var flag := [false]
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, -30)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "It", 7)
	es.build()
	var sim := SkaterSim.new()
	sim.edges = es
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	sim.vel = Vector3(0, 0, -4)
	sim.fwd = Vector3(0, 0, -1)
	sim.pos = Vector3(0.7, 0, -3)
	if not "could" in p:
		check(false, "Prompts.could: whether anything can be done about an edge")
		return
	p.could = func(_e: Dictionary, _takes: bool) -> bool: return flag[0]
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(p.a == 0.0 and not p.wants and p._told.is_empty(), "nothing can be done: no line, a lesson may stand, nothing counts as told: %.2f %s %s" % [p.a, p.wants, str(p._told)])
	check(p.at_edge_t < 0.2, "(there is an edge all the same: what missed is told)")
	flag[0] = true
	for i in 40:
		p.tick(1.0 / 60.0, sim)
	check(p.a == 1.0 and p.wants and not p._told.is_empty(), "it can: the line: %.2f" % p.a)
	flag[0] = false
	for i in 9:
		p.tick(1.0 / 60.0, sim)
	check(p.a == 1.0, "it does not blink: %.2f" % p.a)
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(p.a == 0.0, "and then it is gone: %.2f" % p.a)
	# as the screen asks: what would help is known, or a jump would take it
	await _session()
	var t := Tells.new()
	hud.why_not = t
	hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true}), "poly": 0, "hand": 1}
	hud.lit_for_test = null
	for k: Array in [["not yet", false, false], ["closer", false, true], ["turn left", false, true], ["faster", false, true], ["", true, true], ["not yet", true, true]]:
		hud._could_key = -1
		hud._dt = 1.0 / 60.0
		t.w = k[0]
		var got := false
		for i in 12:
			got = hud._could({"poly": 0, "right": true, "at": Vector3.ZERO, "s": 0.0, "dir": 1}, k[1])
		check(got == k[2] or not hud._can_tell(), "'%s', takes %s: %s" % [k[0], k[1], got])
	# (a moment of nothing is none; a quarter of a second is)
	hud._could_key = -1
	t.w = "closer"
	for i in 12:
		hud._could({"poly": 0, "right": true, "at": Vector3.ZERO, "s": 0.0, "dir": 1}, false)
	t.w = "not yet"
	var kept := []
	for i in 40:
		kept.append(hud._could({"poly": 0, "right": true, "at": Vector3.ZERO, "s": 0.0, "dir": 1}, false))
	check(kept[5] and not kept[-1] or not hud._can_tell(), "it does not blink: %s, %s" % [kept[5], kept[-1]])


## "let go of W" is gone as W is up, whatever comes then; what has been read and is not so any more goes as well.
func test_the_sign_stops_when_it_is_done() -> void:
	await _session()
	var g := hud.sign
	g.forget()
	g.ask("let go of W")
	for k in 40:
		g.tick(1.0 / 60.0)
	check(g.word == "let go of W", "it says so: '%s'" % g.word)
	g.ask("")
	g.tick(1.0 / 60.0)
	check(g.word == "", "W is up: gone: '%s'" % g.word)
	g.forget()
	g.ask("closer")
	for k in 40:
		g.tick(1.0 / 60.0)
	g.ask("not yet")
	for k in 80:
		g.tick(1.0 / 60.0)
	check(g.word == "", "he is closer, and nothing is said of it: '%s'" % g.word)
	# in the air it is not said
	hud.prompts.for_test = true
	hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true}), "poly": 0, "hand": 1}
	hud.prompts.a = 1.0
	hud.lit_for_test = false
	for k in 3:
		hud._tick_prompt()
	g._say("let go of W")
	hud.session.sim.state = SkaterSim.S.AIR
	hud._tick_prompt()
	check(g.word == "", "nor does it stand in the jump: '%s'" % g.word)
	g._say("closer")
	hud._tick_prompt()
	check(g.word == "closer", "(what else it said it has said: '%s')" % g.word)
	hud.lit_for_test = null
	hud.session.sim.state = SkaterSim.S.RIDE
	hud.prompts.for_test = false


## What was won and waits is not said after something has been lost: "Banked: the points are yours" came back beside him right after "169 lost". A bump says how much of the bar it took only where there is one, and does not stand
## beside a line that has just been paid.
func test_what_is_lost_is_the_last_word() -> void:
	var s := await _session()
	hud.once.erase("bank")
	s.score.feed.append({"k": "bank", "value": 400, "mult": 1, "base": 400, "why": "", "cause": ""})
	await _go(s, 3)
	s.score.feed.append({"k": "lost", "value": 169, "why": "Caught the ledge"})
	s.sim._bail("Caught the ledge")
	var banked := 0
	for k in 420:
		await _go(s, 1)
		if _there("call", 0.4) and _call()[0] == "Banked":
			banked += 1
	check(banked == 0, "'Banked' after the fall: %d pictures" % banked)
	check(not hud.once.has("bank"), "it is said the next time")
	hud.clear()
	s.score.open = false
	s.score.feed.append({"k": "touch", "what": "ledge", "why": "Knocked the ledge", "share": 0.5, "n": 1, "left": 1.0, "had": 2.0})
	await _go(s, 4)
	check(hud.big.get("text", "") == "Bump" and String(hud.big.get("sub", "?")) == "", "no bar: '%s' '%s'" % [hud.big.get("text", ""), hud.big.get("sub", "?")])
	hud.clear()
	s.score.open = true
	s.score.patience = 0.6
	s.score.feed.append({"k": "touch", "what": "ledge", "why": "Knocked the ledge", "share": 0.5, "n": 1, "left": 0.6, "had": 1.2})
	await _go(s, 4)
	check(hud.big.get("text", "") == "Bump" and hud.big.get("sub", "") == "half of the bar", "with a bar: '%s'" % hud.big.get("sub", ""))
	s.score.feed.append({"k": "bank", "value": 36, "mult": 1, "base": 36, "why": "", "cause": ""})
	await _go(s, 3)
	check(hud.big.get("text", "") != "Bump", "and it is gone as the points have their tick: '%s'" % hud.big.get("text", ""))


## Who has held LOCK all the way to a wall is not told to; and what is knee-high is no wall.
func test_who_held_lock_is_not_told_to_hold_it() -> void:
	var W8: GDScript = load("res://src/ui/coach.gd")
	check(Coach.wall_words({"far": 0.5, "along": 4.0, "into": 1.0}, true, false) == "Missed the wall: hold L before you reach it", "who pressed it late is")
	if W8.call("wall_words", {"far": 0.5, "along": 4.0, "into": 1.0}, true, false, true) != "":
		check(false, "who held it as he rode there: '%s'" % W8.call("wall_words", {"far": 0.5, "along": 4.0, "into": 1.0}, true, false, true))
	check(W8.call("wall_words", {"far": 0.5, "along": 1.0, "into": 0.6}, true, false, true) == "Too slow for the wall: push first", "what is known is said")


## A lesson in a run is in one place, whatever he does; and who has read it and was interrupted is not told it again and again ("shown again and again, flickers away, jumps from left to right").
func test_a_lesson_in_a_run_does_not_come_again_and_again() -> void:
	var s := await _session()
	var c := _lesson("flip")
	c.a = 1.0
	c._on = true
	c.asking = "flip"
	c.text = Coach.words(Coach.LESSONS.filter(func(l): return l[0] == "flip")[0][2], false)
	hud.quiet_t = 9.0
	await _go(s, 12)
	var left: Rect2 = hud.lesson_rect()
	hud.him_for_test = Rect2(left.position.x + 40.0, left.position.y - 100.0, 200, 400)
	for k in 60:
		c.a = 1.0
		await _go(s, 1)
		check(not hud._right.has("coach"), "in one place: the left")
		if hud._right.has("coach"):
			break
	hud.him_for_test = HIM
	var d := Coach.new()
	d.run = true
	d.on = true
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	sim.vel = Vector3(0, 0, -5)
	sim.fwd = Vector3(0, 0, -1)
	for id: String in ["push", "pop", "lock", "flip", "link"]:
		d.known[id] = true
	d.known.erase("flip")
	var said := 0
	var up := false
	for i in 60 * 70:
		# (free for five seconds, then busy for two)
		var free := (i % 420) < 300
		d.tick(1.0 / 60.0, sim, free)
		if d.a > 0.5 and not up and d.asking == "flip":
			said += 1
			up = true
		if d.a == 0.0:
			up = false
	check(said <= 2, "a lesson that has been read and interrupted: it came %d times" % said)
	check(d.asking != "flip" or not d._on, "and it is over")


# ---- round 5: what the fresh critic and the fresh player of round 4's app found in words and drawing --------

## Beside a trick on an obstacle that has been used it says "same obstacle": it was "done before" (Switch Crail, Nose Manual: both had only been done where others had been; tests/done_before.gd).
func test_what_is_said_is_what_is_true() -> void:
	for k: Array in [["same spot", 0.5, "same obstacle"], ["same place", 0.42, "in one place"], ["2nd time", 0.5, "done before"], ["4th Kickflip", 0.5, "done before"], ["3rd flip in a row", 0.4, ""], ["same spot", 0.65, ""]]:
		check(Hud.Plain.why(k[0], k[1]) == k[2], "'%s' %.2f: '%s'" % [k[0], k[1], Hud.Plain.why(k[0], k[1])])


## Five goals in one line are one word and two lines beside him, not a list that covers the skating for seconds: the page at the end lists all of them.
func test_many_goals_are_two_lines() -> void:
	var s := await _session()
	await _go(s, 4)
	for g: String in ["A line of five obstacles", "5,000 in one line", "Link the plaza to the basin", "The Guide Wall and down the stairs in one line", "A flip, a grab, a grind, a manual: one line"]:
		hud.won("Goal done", g)
	await _go(s, 8)
	var t := _texts(await _written())
	_call_ok(await _written(), "5 goals done", "", "five at once")
	check(t.has("A line of five obstacles") and t.has("and 4 more"), "what they are: %s" % str(t))
	check(t.filter(func(x): return x in ["5,000 in one line", "Link the plaza to the basin", "The Guide Wall and down the stairs in one line"]).is_empty(), "not all of them: %s" % str(t))
	var stood := 0
	for k in 300:
		await _go(s, 1)
		stood += int(_there("call", 0.5))
	check(stood / 60.0 >= 1.4 and stood / 60.0 <= 2.6, "for %.2f s" % (stood / 60.0))


## While the balance meter or a large word stands the sign at an edge says nothing but "now" and "let go"; and the meter and the word are never on one spot ("closer", "New gap" and the meter lay on top of each other).
func test_one_thing_beside_him() -> void:
	var s := await _session()
	hud.him_for_test = Rect2(820, 360, 280, 520)
	hud.won("New gap", "Upper Eight")
	await _go(s, 10)
	var man := SkaterSim.new()
	man.state = SkaterSim.S.RIDE
	man.manual = 1
	for k in 3:
		hud._tick_meter(man, 1.0 / 60.0)
	check(hud.meter_rect().size.x > 0.0, "(a meter)")
	check(not hud.meter_rect().intersects(hud.call_rect().grow(4.0)), "the meter is not on the word: %s, %s" % [str(hud.meter_rect()), str(hud.call_rect())])
	# the word comes to the meter
	hud.clear()
	for k in 3:
		hud._tick_meter(man, 1.0 / 60.0)
	var at := hud.meter_rect()
	hud.won("New gap", "Upper Eight")
	await _go(s, 1)
	hud._tick_call(man, 1.0 / 60.0)
	hud._tick_call(man, 1.0 / 60.0)
	check(hud.call_rect().size.x > 0.0 and not hud.call_rect().intersects(at.grow(4.0)), "and the word is not on the meter: %s, %s" % [str(hud.call_rect()), str(at)])
	# the sign
	hud.prompts.for_test = true
	hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true}), "poly": 0, "hand": 1}
	hud.prompts.a = 1.0
	hud.lit_for_test = false
	hud._meter_on = true
	hud.sign._say("closer")
	for k in 3:
		hud._tick_prompt()
		hud.sign.word = "closer"
	check(not hud._piece("now").visible, "'closer' is not there with the meter")
	hud.lit_for_test = true
	for k in 6:
		hud._tick_prompt()
	check(hud.sign.word == "now" and hud._piece("now").visible, "'now' is: '%s'" % hud.sign.word)
	hud._meter_on = false
	hud.lit_for_test = null
	hud.prompts.for_test = false


## What missed is forgotten when it worked: "Too early for the ledge" stood under a 50-50 that did.
func test_a_miss_is_forgotten_when_it_works() -> void:
	var s := await _session()
	hud.prompts.at_edge_t = 0.0
	hud.tell_him("Too early for the ledge: jump later")
	await _go(s, 3)
	check(not hud.tell.is_empty(), "it is told")
	s.sim.state = SkaterSim.S.GRIND
	s.sim.grind_t = 0.4
	hud._tick_words(s.sim, 1.0 / 60.0)
	check(hud.tell.is_empty(), "on an edge: gone")
	s.sim.state = SkaterSim.S.RIDE
	hud.tell_him("Too far from the ledge")
	s.score.feed.append({"k": "trick", "name": "Kickflip", "pts": 120, "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": ""})
	await _go(s, 2)
	check(not hud.tell.is_empty(), "a trick right after it does not: it has not been read yet")
	for k in 55:
		await _go(s, 1)
	s.score.feed.append({"k": "trick", "name": "Heelflip", "pts": 120, "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": ""})
	await _go(s, 2)
	check(hud.tell.is_empty(), "one that comes a second later does")


## In a run a lesson is short and early: the six that make a line, in the first minute, and then no more (the rest is for practice).
func test_a_lesson_in_a_run_is_short_and_early() -> void:
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	sim.vel = Vector3(0, 0, -5)
	sim.fwd = Vector3(0, 0, -1)
	var asked := {}
	var c := Coach.new()
	c.run = true
	c.on = true
	for i in 60 * 120:
		c.tick(1.0 / 60.0, sim, true)
		if c._on:
			asked[c.asking] = true
		if i % 600 == 0 and c.asking != "":
			c.known[c.asking] = true
	check(asked.size() >= 2 and asked.keys().all(func(x): return x in ["push", "pop", "lock", "link", "flip", "manual"]), "those: %s" % str(asked.keys()))
	if "closed" in c:
		var d := Coach.new()
		d.run = true
		d.on = true
		d.closed = true
		var any := false
		for i in 60 * 40:
			d.tick(1.0 / 60.0, sim, true)
			any = any or d.a > 0.0 and d.text != "W: push"
		check(not any, "after the first minute none")
		var k := Coach.new()
		k.run = true
		k.on = true
		k._on = true
		k.asking = "flip"
		k.text = "In the air"
		k.a = 1.0
		k.closed = true
		for i in 60:
			k.tick(1.0 / 60.0, sim, true)
		check(k.a == 0.0, "and what stands there goes: %.2f" % k.a)
	else:
		check(false, "Coach.closed: the minute is over")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	main.scores.runs = 0
	main.go("run")
	main.session.score.time_left = 90.0
	await _f(3)
	check(not bool(main.coach.get("closed")), "in the first minute: open")
	main.session.score.time_left = 58.0
	await _f(3)
	check(bool(main.coach.get("closed")), "after it: closed")
	main.go("practice")
	await _f(3)
	check(not bool(main.coach.get("closed")), "in practice: open")


## A plate is as high as what is written on it: "W: push" stood in the lower half of one with an empty first row.
func test_a_plate_is_as_high_as_its_words() -> void:
	var s := await _session()
	var c := _lesson("flip")
	c.a = 1.0
	c._on = true
	c.text = "W: push"
	c.note = ""
	hud.quiet_t = 9.0
	await _go(s, 12)
	var w := (await _written()).filter(func(x): return x[0] == "W: push")
	check(w.size() == 1, "it is there")
	if w.size() == 1:
		var r: Rect2 = hud.lesson_rect()
		var t: Rect2 = w[0][1]
		check(r.encloses(t), "in its plate: %s %s" % [str(t), str(r)])
		check(t.position.y - r.position.y <= 34.0 and r.end.y - t.end.y <= 34.0, "and the plate is no higher: %.0f over it, %.0f under it" % [t.position.y - r.position.y, r.end.y - t.end.y])
	c.note = "H skips it"
	await _go(s, 4)
	check(hud.lesson_rect().size.y > 100.0, "with a first row it has room for one: %s" % str(hud.lesson_rect()))
	hud.coach = null


## Who rubs along a wall or has just bumped into something is told of no other edge ("turn right" while he rubs along a wall); and which way to steer is said with the key, for the arrow says where the edge is.
func test_a_rub_is_no_moment_for_a_word() -> void:
	var s := await _session()
	for k: Array in [["turn left", false, "A: along it"], ["turn right", false, "D: along it"], ["turn left", true, "stick left: along it"], ["faster", false, "faster: Shift"], ["closer", false, "closer"]]:
		check(not hud.has_method("_sign_words") or hud.call("_sign_words", k[0], k[1]) == k[2], "%s: '%s'" % [str(k), hud.call("_sign_words", k[0], k[1]) if hud.has_method("_sign_words") else "none"])
	check(hud.has_method("_sign_words"), "the words of the sign")
	hud.prompts.for_test = true
	hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true}), "poly": 0, "hand": 1}
	hud.prompts.a = 1.0
	hud.lit_for_test = false
	hud.why_not.said = "closer"
	if not "rubs_t" in hud:
		check(false, "Hud.rubs_t: s since he rubbed along something")
		return
	hud.rubs_t = 0.3
	for k in 40:
		hud._dt = 1.0 / 60.0
		hud.why_not.said = "closer"
		hud._tick_prompt()
	check(hud.sign.word == "", "after a rub nothing: '%s'" % hud.sign.word)
	hud.lit_for_test = true
	hud._tick_prompt()
	check(hud.sign.word == "now", "but now is now: '%s'" % hud.sign.word)
	hud.lit_for_test = null
	hud.prompts.for_test = false


class Ears:
	extends Logger
	var found := {}
	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor: bool, error_type: int, backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var where := ""
		for b: ScriptBacktrace in backtraces:
			if b.get_frame_count() > 0:
				where = "%s:%d" % [b.get_frame_file(0), b.get_frame_line(0)]
		found["%s %s %s" % [code, rationale, where]] = int(found.get("%s %s %s" % [code, rationale, where], 0)) + 1
	func _log_message(_m: String, _e: bool) -> void:
		pass


## A picture of any size gives no engine error: not where a rectangle is the picture less something (179 times "Rect2 size is negative" in a render of 160x90: the mark over the first edge), nor where a size of type is none.
## (In the game it is worked out for 1920x1080 and more, whatever the window is; renders and tools are not.)
func test_a_picture_of_any_size_gives_no_error() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	var ears := Ears.new()
	OS.add_logger(ears)
	hud = main.hud
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	main.screens.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for size: Vector2 in [Vector2(160, 90), Vector2(320, 180), Vector2(640, 360), Vector2(200, 800), Vector2(90, 160), Vector2(1920, 1080)]:
		hud.size = size
		main.screens.size = size
		main.scores.runs = 0
		main.go("run")
		main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
		await _f(10)
		var c: Coach = main.coach
		c.known["push"] = true
		c.known["pop"] = true
		main.test_place(0.6, 0.0, 12.0, 0.0, 2.0)
		await _f(20)
		main.session.hold(true)
		c._on = true
		c.asking = "lock"
		c.a = 1.0
		c.target = main.session.cam.project_position(hud.size * Vector2(0.62, 0.45), 9.0) - Vector3.UP * 0.30
		hud._mark_new = 9.0
		for i in 3:
			hud._tick_mark(1.0 / 60.0)
		hud.won("Goal done", "A line of five obstacles")
		hud.notice("Headworks Plaza", "", 2.0)
		hud.prompts.for_test = true
		hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true}), "poly": 0, "hand": 1}
		hud.prompts.a = 1.0
		hud.lit_for_test = false
		for i in 30:
			hud.tell_him("Too far from the ledge")
			hud._tick_prompt()
			await _f(1)
		hud.redraw_all()
		main.session.hold(false)
		hud.lit_for_test = null
		hud.prompts.for_test = false
		await _f(4)
		for page: String in ["title", "howto", "credits", "settings", "place"]:
			if page in ["credits", "settings", "place"]:
				main._on_chosen(page)
			else:
				main.go(page)
			main.screens.redraw_all()
			await _f(4)
		main.go("title")
		await _f(4)
	OS.remove_logger(ears)
	check(ears.found.is_empty(), "no error at any size: %s" % str(ears.found))


## How much of the picture the screen covers, as tools/measure/measure_rec.gd records it (the HUD's own rectangles), against the games (rounds/04/measured_first_2: THPS 1+2 and 3+4): what is always there, the line of a trick with its
## sum, the banner of a goal, and how soon a manual has its name. (Those rows had been measured on the game of round 3. In the game of round 4 they were 2.01, 2.8 and 0.118 on the ten runs; the banner is 1.56 over the 60 goals.)
func test_what_covers_the_picture() -> void:
	var s := await _session()
	await _go(s, 4)
	hud.size = SIZES[0]
	var per := hud.size.x * hud.size.y / 100.0
	check(hud.idle_area() / per <= 2.4, "always there: %.2f %%" % (hud.idle_area() / per))
	var line: Array = []
	for k: Array in [["Switch Frontside 50-50", 126, 12340, 5], ["Kickflip", 120, 1218, 2], ["Switch Backside Crooked Grind", 244, 4320, 3], ["Frontside 360 Indy", 198, 845, 1], ["Switch Kickflip Nosegrab", 310, 6580, 4], ["Manual", 53, 253, 1], ["Switch Hardflip", 276, 723, 1], ["360 Flip", 270, 993, 1]]:
		hud.clear()
		s.score.open = true
		s.score.base = float(k[2])
		s.score.mult = int(k[3])
		s.score.feed.append({"k": "trick", "name": k[0], "pts": k[1], "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": ""})
		await _go(s, 4)
		line.append((hud._rows_rect().get_area() + hud._number_rect().get_area()) / per)
	line.sort()
	check(line[line.size() / 2] <= 3.3, "the line of a trick with its sum: %s" % str(line))
	var goal: Array = []
	hud.him_for_test = Rect2(820, 360, 280, 520)
	for g: Dictionary in (load("res://src/game/goals.gd") as GDScript).LIST:
		hud.clear()
		hud.won("Goal done", String(g.text))
		hud._tick_call(s.sim, 1.0 / 60.0)
		if hud.big.has("at"):
			goal.append(hud.call_area() / per)
	goal.sort()
	check(goal.size() >= 40 and goal[goal.size() / 2] <= 1.5, "the banner of a goal: middle %.2f of %d, nine of ten %.2f" % [goal[goal.size() / 2] if not goal.is_empty() else -1.0, goal.size(), goal[int(goal.size() * 0.9)] if not goal.is_empty() else -1.0])
	check(Hud.EARLY <= 0.15, "a manual is named after %.2f s" % Hud.EARLY)


# ---- round 6: what the last critic of round 5 found (rounds/05/last_critic/verdict_play.md) ---------------------

## Who jumped with L down at an edge and came down on none is told why, in two or three words, as the sign knew it when he jumped: nine of the critic's tries had a reason in the simulation, twenty-five failed.
func test_a_missed_edge_always_has_its_reason() -> void:
	var s := await _session()
	hud.prompts.at_edge_t = 0.0
	# (the words are round 7's: test_one_vocabulary_for_no; what nobody knows is "too far", with the side it is on)
	for k: Array in [["closer", "Too far: edge right"], ["too close", "Too close: edge right"], ["turn left", "Not along it: turn left"], ["faster", "Too slow: more speed"], ["slower", "Too fast: less speed"], ["now", "Too far: edge right"], ["not yet", "Too far: edge right"]]:
		hud.tell = {}
		hud._tell_was.clear()
		hud.why_not.said = k[0] if k[0] != "now" else ""
		hud.prompts.takes = k[0] == "now"
		hud.prompts._seen = {"poly": 0, "right": true, "at": Vector3.ZERO, "s": 0.0, "dir": 1}
		hud.prompts.at_edge_t = 0.0
		hud.call("edge_event", {"e": "air", "kind": "pop"}, true)
		hud.call("edge_event", {"e": "land", "quality": 2}, true)
		for i in 4:
			hud._tick_words(s.sim, 1.0 / 60.0)
			hud.call("_tick_edge_tell")
		check(hud.tell.get("text", "") == k[1], "%s: '%s'" % [k[0], hud.tell.get("text", "")])
	# an edge that took him, one that he did not mean, one of which the simulation has told: nothing of this
	for how: String in ["lock", "no L", "no edge", "missed"]:
		hud.tell = {}
		hud._tell_was.clear()
		hud.why_not.said = "closer"
		hud.prompts.takes = false
		hud.prompts._seen = {"poly": 0, "right": true, "at": Vector3.ZERO, "s": 0.0, "dir": 1}
		hud.prompts.at_edge_t = 0.0 if how != "no edge" else 3.0
		hud.call("edge_event", {"e": "air", "kind": "pop"}, how != "no L")
		if how == "lock":
			hud.call("edge_event", {"e": "lock"}, true)
		if how == "missed":
			hud.call("edge_event", {"e": "missed"}, true)
		hud.call("edge_event", {"e": "land", "quality": 2}, true)
		for i in 4:
			hud._tick_words(s.sim, 1.0 / 60.0)
			hud.call("_tick_edge_tell")
		check(hud.tell.is_empty(), "%s: '%s'" % [how, hud.tell.get("text", "")])


## "now" says what to do: press before he presses; the second key where only Space is down; let go while he holds for it.
func test_now_says_what_to_do() -> void:
	var s := await _session()
	hud.sign._say("now")
	s.sim.loading = false
	check(hud.call("_now_do") == "press", "'%s'" % hud.call("_now_do"))
	s.sim.loading = true
	s.sim._bits = 0
	check(hud.call("_now_do") == "hold L", "'%s'" % hud.call("_now_do"))
	s.sim._bits = SkaterSim.B_LOCK
	check(hud.call("_now_do") == "let go", "'%s'" % hud.call("_now_do"))
	s.sim.loading = false
	s.sim._bits = 0
	# as it is written: two words in one box that fits them
	hud._sign_at = Vector2(1200, 600)
	var r := hud.now_rect()
	check(r.size.x > Ink.width("now", Hud.NOW, Ink.bold) + Ink.width("press", 40, Ink.cond), "the box is as wide as both: %s" % str(r))
	check(hud.has_method("_now_do"), "Hud._now_do")


## The sentence about A and D comes with the first line at an edge, and not only with those that ask for a direction.
func test_steering_comes_with_the_first_line() -> void:
	var s := await _session()
	hud.once.erase("steer")
	hud.prompts.for_test = true
	hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true}), "poly": 0, "hand": 1}
	hud.prompts.a = 1.0
	hud.lit_for_test = true
	hud.prompts.kept["n"] = 0
	hud._dt = 1.0 / 60.0
	for i in 12:
		hud._tick_prompt()
	check(hud._piece("steer").visible, "it stands over the first line")
	hud.lit_for_test = null
	hud.prompts.for_test = false


## After the last grind the sign stays for a while after a miss, without a line, and is quiet after a grind.
func test_who_does_not_land_them_still_has_a_sign() -> void:
	var p := Prompts.new()
	for t: String in Recipes_all():
		p.kept[t] = 1
	p.kept["n"] = 30
	check(p.all_done(), "all are done")
	if not p.has_method("miss"):
		check(false, "Prompts.miss: a try that missed")
		return
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, -30)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "It", 7)
	es.build()
	var sim := SkaterSim.new()
	sim.edges = es
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	sim.vel = Vector3(0, 0, -4)
	sim.fwd = Vector3(0, 0, -1)
	sim.pos = Vector3(0.7, 0, -3)
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(not p.wants and p.say.get("id", "") != "again", "quiet: nothing is said at edges")
	p.call("miss")
	for i in 60:
		p.tick(1.0 / 60.0, sim)
	check(p.wants and p.say.get("id", "") == "again", "a miss: a sign: %s" % str(p.say.get("id", "")))
	p.on_event({"e": "lock", "type": "5050", "kind": "ledge"}, true)
	for i in 120:
		p.tick(1.0 / 60.0, sim)
	check(not p.wants, "a grind: quiet again")


static func Recipes_all() -> Array:
	return (load("res://src/ui/recipes.gd") as GDScript).LADDER


## "0 lost" is never drawn.
func test_nothing_lost_is_not_said() -> void:
	var s := await _session()
	s.score.feed.append({"k": "lost", "value": 0, "why": "Caught the ledge"})
	s.sim._bail("Caught the ledge")
	for k in 60:
		await _go(s, 1)
		var t := _texts(await _written())
		check(not t.has("lost") and not t.has("0 lost"), "'%s'" % str(t))
		if t.has("lost"):
			break
	check(true, "")


## A cue at the board, small, with the help on: let go of FLIP when what is turning is the last whole turn before the ground, let go of TURN when a turn that is held can still come round square and would not again.
func test_let_go_in_time() -> void:
	var H: GDScript = load("res://src/ui/hud.gd")
	if not H.has_method("catch_cue") and not (H as GDScript).get_script_method_list().any(func(m): return m.name == "catch_cue"):
		check(false, "Hud.catch_cue")
		return
	# [phase, seconds of one turn, rate, held, how long it is until the ground, the cue]
	for k: Array in [[0.2, 0.5, 1.0, true, 0.6, true], [0.2, 0.5, 1.0, true, 1.6, false], [0.2, 0.5, 1.0, false, 0.6, false], [0.6, 0.5, 1.0, true, 0.25, true], [0.6, 0.5, 1.0, true, 0.95, false]]:
		check(H.call("catch_cue", k[0], k[1], k[2], k[3], true, k[4]) == k[5], "flip %s: %s" % [str(k), str(H.call("catch_cue", k[0], k[1], k[2], k[3], true, k[4]))])
	check(not H.call("catch_cue", 0.2, 0.5, 1.0, true, false, 0.6), "not before it is known where he lands")
	# [degrees clockwise the board is off his way, degrees a second, seconds to the ground, the cue]: a right turn of 500 stops 48 degrees after it is let go of
	for k: Array in [[-188.0, 500.0, 0.75, true], [-100.0, 500.0, 0.4, true], [-100.0, 500.0, 1.3, false], [-100.0, 500.0, 0.12, false], [30.0, 500.0, 0.75, false], [-188.0, 100.0, 0.75, false]]:
		check(H.call("spin_cue", k[0], k[1], true, k[2]) == k[3], "spin %s: %s" % [str(k), str(H.call("spin_cue", k[0], k[1], true, k[2]))])


## The word at the board is there only while the help is on, in the air, and is beside him.
func test_the_cue_is_at_the_board_and_small() -> void:
	var s := await _session()
	if not hud.has_method("_tick_cue"):
		check(false, "Hud._tick_cue")
		return
	s.sim.state = SkaterSim.S.AIR
	s.sim.flip_id = "kickflip"
	s.sim.flip_phase = 0.4
	s.sim.flip_held = true
	s.sim.land_known = true
	s.sim.land_t = 0.35
	hud.lit_for_test = true
	hud.call("_tick_cue", s.sim, 1.0 / 60.0)
	check(not hud._piece("cue").visible or int(hud._piece("cue").key[1]) <= 40, "small: %s" % str(hud._piece("cue").key))
	s.sim.state = SkaterSim.S.RIDE
	hud.call("_tick_cue", s.sim, 1.0 / 60.0)
	check(not hud._piece("cue").visible, "not on the ground")
	hud.lit_for_test = null


## The drop is water: a small sign before it, as he heads into it and as he is over it; on dry ground and along the bank none.
func test_water_ahead_is_said() -> void:
	var s := await _session()
	if not hud.has_method("_water_ahead"):
		check(false, "Hud._water_ahead")
		return
	var sim := SkaterSim.new()
	sim.water = [{"name": "River", "level": -2.2, "min": [-75.0, 37.0], "max": [90.0, 95.0]}]
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	sim.up = Vector3.UP
	sim.pos = Vector3(0, 3.0, 32.0)
	# [where he goes, as fast as, riding or in the air, what is said: seconds to the water or -1]
	for k: Array in [[Vector3(0, 0, 6), SkaterSim.S.RIDE, true], [Vector3(0, 0, -6), SkaterSim.S.RIDE, false], [Vector3(6, 0, 0), SkaterSim.S.RIDE, false], [Vector3(0, 0, 2), SkaterSim.S.RIDE, false], [Vector3(0, 2, 6), SkaterSim.S.AIR, true]]:
		sim.vel = k[0]
		sim.state = k[1]
		sim.pos = Vector3(0, 3.0, 33.0) if k[1] == SkaterSim.S.RIDE else Vector3(0, 3.0, 31.0)
		var t: float = hud.call("_water_ahead", sim)
		check((t >= 0.0) == k[2], "%s: %.2f" % [str(k), t])
	sim.water = []
	sim.vel = Vector3(0, 0, 6)
	sim.state = SkaterSim.S.RIDE
	check(float(hud.call("_water_ahead", sim)) < 0.0, "a place without water")


## The line "controls and tricks" goes half a minute into a run, and never stands with a place's name.
func test_the_key_line_is_for_the_start() -> void:
	await _session()
	hud.key_line = true
	hud.practice = false
	hud.set("_run_t", 2.0)
	hud._dt = 1.0 / 60.0
	hud.key_line_tick()
	check(hud._piece("keyline").visible and hud._piece("keyline").modulate.a > 0.1, "at the start it is there")
	hud.set("_run_t", 31.0)
	hud.key_line_tick()
	check(not hud._piece("keyline").visible, "half a minute later not")
	hud.set("_run_t", 2.0)
	hud.notice("Tailrace Channel", "", 2.0)
	hud.notices[0].t = 0.5
	hud._note_there = true
	hud.key_line_tick()
	check(not hud._piece("keyline").visible, "nor with a place's name")
	hud.notices.clear()
	hud._note_there = false
	hud.practice = true
	hud.set("_run_t", 400.0)
	hud.key_line_tick()
	check(hud._piece("keyline").visible, "in practice it stays")


## What is counted is lit when it is named: the edges of the obstacle of "same obstacle" and of a new "x 3 Name", for a moment.
func test_what_is_counted_is_lit() -> void:
	var s := await _session()
	var edges: EdgeSet = s.sim.edges
	var g := 0
	for P in edges.polys:
		if P.group != 0:
			g = P.group
			break
	if not hud.has_method("light"):
		check(false, "Hud.light")
		return
	hud.call("light", g)
	check((hud.get("_lit_polys") as Array).size() > 0, "its edges: %s" % str(hud.get("_lit_polys")))
	check((hud.get("_lit_polys") as Array).all(func(i): return edges.polys[int(i)].group == g), "of it and of nothing else")
	for i in 90:
		hud.call("_tick_light", 1.0 / 60.0)
	check((hud.get("_lit_polys") as Array).is_empty(), "and after a moment they are not")
	s.score.feed.append({"k": "trick", "name": "Switch Crail", "pts": 155, "again": true, "factor": 0.5, "q": 1.0, "tight": false, "why": "same spot"})
	s.score.items.append({"name": "Switch Crail", "pts": 155, "full": 300, "spot": g, "at": 0.0})
	await _go(s, 4)
	check((hud.get("_lit_polys") as Array).size() > 0, "named: lit")


## "A: along it" is not said while he rides along it: from twelve degrees on.
func test_along_it_is_said_where_it_is_not() -> void:
	var W: GDScript = load("res://src/ui/why_not.gd")
	for k: Array in [[3.0, false], [11.0, false], [13.0, true], [40.0, true], [-14.0, true], [-5.0, false]]:
		var is_ := {"lat": 0.6, "deg": k[0], "v": 5.0}
		check(bool(W.call("_can", "along", is_)) == k[1], "%s: %s" % [str(k), str(W.call("_can", "along", is_))])


## Also where the screen had no line and no sign: an edge close by that is too high, across, or too far off has a word too. (The last critic jumped with L down 14 times in its first run; by the screen it was near an edge 3 times.)
func test_an_edge_out_of_reach_has_a_word() -> void:
	var s := await _session()
	if not hud.has_method("_edge_by"):
		check(false, "Hud._edge_by")
		return
	var sim := SkaterSim.new()
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, -30)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "It", 7)
	es.build()
	sim.edges = es
	sim.vel = Vector3(0, 0, -5)
	sim.state = SkaterSim.S.RIDE
	for k: Array in [[Vector3(1.2, 0, -8), Vector3(0, 0, -5), ""], [Vector3(2.0, 0, -8), Vector3(0, 0, -5), "Too far: edge left"], [Vector3(0.9, 0, -8), Vector3(5, 0, -1), "Not along it: turn left"], [Vector3(0.9, -0.9, -8), Vector3(0, 0, -5), "Too high"], [Vector3(9, 0, -8), Vector3(0, 0, -5), ""]]:
		sim.pos = k[0]
		sim.vel = k[1]
		check(hud.call("_edge_by", sim) == k[2], "%s: '%s'" % [str(k), hud.call("_edge_by", sim)])


## Where he is put back after the river is said, as a place's name is; and the flip that was begun too late has its tip.
func test_where_he_is_put_back_is_said() -> void:
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	main.set("stage_name", "lot")
	main.set("save_scores", false)
	holder.add_child(main)
	for i in 1500:
		if main.mode == "title":
			break
		await tree.process_frame
	main.go("run")
	await _f(10)
	main.hud.notices.clear()
	main._on_event({"e": "bail", "why": "In the river", "t": 0.0})
	main._on_event({"e": "respawn", "t": 0.1})
	check(main.hud.notices.any(func(n): return String(n.text).begins_with("Back at")), "said: %s" % str(main.hud.notices))
	main.hud.notices.clear()
	main._on_event({"e": "bail", "why": "Hit the wall", "t": 0.0})
	main._on_event({"e": "respawn", "t": 0.1})
	check(not main.hud.notices.any(func(n): return String(n.text).begins_with("Back at")), "but not of a fall that puts him back near by")
	hud = main.hud
	check(hud._tip("Landed before the catch") == "J sooner: a flip takes a third of a second", "'%s'" % hud._tip("Landed before the catch"))
	check(hud._tip("Board still turning") == "J sooner: a flip takes a third of a second", "'%s'" % hud._tip("Board still turning"))


# ---- what the fresh player of round 5 found (rounds/05/player/verdict.md) ------------------------------------

## Where he is about to run into the edge's own face before he could have jumped it is not "now".
func test_now_is_not_said_before_a_touch() -> void:
	var s := await _session()
	if not hud.has_method("_contact"):
		check(false, "Hud._contact")
		return
	var sim := SkaterSim.new()
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, -30)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "It", 7)
	es.build()
	sim.edges = es
	sim.state = SkaterSim.S.RIDE
	sim.pos = Vector3(0.36, 0, -8)
	for k: Array in [[Vector3(-1.33, 0, -6.5), true], [Vector3(-0.3, 0, -6.5), false], [Vector3(1.0, 0, -6.5), false], [Vector3(0, 0, -6.5), false]]:
		sim.vel = k[0]
		var t: float = hud.call("_contact", sim, 0, 1)
		check((t < 0.28) == k[1], "%s: %.2f s" % [str(k), t])
	var p := Prompts.new()
	if not "touches" in p:
		check(false, "Prompts.touches")
		return
	p.touches = func(_e: Dictionary) -> bool: return true
	p.ask = func() -> Dictionary: return {"poly": 0, "side": 1, "t": 0.3}
	sim.vel = Vector3(0, 0, -5)
	sim.grounded = true
	sim.fwd = Vector3(0, 0, -1)
	sim.up = Vector3.UP
	sim.pos = Vector3(0.7, 0, -8)
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(not p.takes, "it is taken by nobody's word while he would touch it")
	p.touches = func(_e: Dictionary) -> bool: return false
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.takes, "and is when he would not")


## A line that asks for four keys comes from far enough to be read; else the plain one. And what stays down is said as a key, not as "only".
func test_four_keys_from_far_enough() -> void:
	var parts: Array = Prompts.parts("nose", {"right": true, "side": 1, "faces": true})
	check(not parts.has("only") and parts.any(func(x): return x is String and String(x).contains("keep")), "what stays down: %s" % str(parts))
	var p := Prompts.new()
	p.kept["n"] = 6
	for t: String in ["nose", "50", "board", "tailslide", "noseslide"]:
		p.kept[t] = 1
	var ids := {}
	for rest: float in [2.0, 12.0]:
		var es := EdgeSet.new()
		es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, -rest - 3.0)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "It", 7)
		es.build()
		var sim := SkaterSim.new()
		sim.edges = es
		sim.state = SkaterSim.S.RIDE
		sim.grounded = true
		sim.up = Vector3.UP
		sim.vel = Vector3(0, 0, -5)
		sim.fwd = Vector3(0, 0, -1)
		sim.pos = Vector3(0.7, 0, -3.0)
		for i in 30:
			p.tick(1.0 / 60.0, sim)
		ids[rest] = [p.say.get("id", ""), (p.say.get("parts", []) as Array).size()]
	var four := float((Prompts as GDScript).get_script_constant_map().get("FOUR", 0.0))
	check(four >= 0.8, "seconds of edge before him for a line of two directions: %.2f" % four)
	check(str(ids[12.0][0]) in ["crook", "smith", "lip"] or str(ids[12.0][0]) == "grind", "far: %s" % str(ids))


## What to do about it stands with what he hit, and the key that would have held him with a fall off a ledge; the dot is red in good time.
func test_what_to_do_stands_with_what_happened() -> void:
	var s := await _session()
	for k: Array in [["Hit the wall", "go round it"], ["Hit the block", "jump it or go round"], ["Caught the ledge", "jump it or go round"], ["Caught the steps", "jump them, or Space held up a kerb"], ["Hit the ramp", "go round it"]]:
		check(hud._tip(k[0]).contains(k[1]), "%s: '%s'" % [str(k), hud._tip(k[0])])
	hud.set("_last_bal", 0.6)
	check(hud._tip("Fell off the ledge").begins_with("Tap A"), "'%s'" % hud._tip("Fell off the ledge"))
	hud.set("_last_bal", -0.6)
	check(hud._tip("Fell off the rail").begins_with("Tap D"), "'%s'" % hud._tip("Fell off the rail"))
	var H: GDScript = load("res://src/ui/hud.gd")
	check((H as GDScript).get_script_method_list().any(func(m): return m.name == "warn_of"), "Hud.warn_of")
	if (H as GDScript).get_script_method_list().any(func(m): return m.name == "warn_of"):
		check(float(H.call("warn_of", 0.5)) > 0.4 and float(H.call("warn_of", 0.2)) == 0.0 and float(H.call("warn_of", 0.9)) == 1.0, "red from half of the way: %.2f" % float(H.call("warn_of", 0.5)))


## The first lesson says the push that has no trap (W is also the nose manual); the manual says to let go of W first; and in a run no lesson comes that is for a place, late, or a drop.
func test_the_lessons_do_not_set_traps() -> void:
	var t := {}
	for l: Array in Coach.LESSONS:
		t[l[0]] = Coach.words(l[2], false)
	check(not String(t["push"]).contains("W or") and String(t["push"]).contains("Shift"), "push: '%s'" % t["push"])
	check(String(t["manual"]).contains("Let go of W"), "manual: '%s'" % t["manual"])
	var c := Coach.new()
	c.run = true
	c.on = true
	c.late = 9
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	sim.up = Vector3.UP
	sim.vel = Vector3(0, 0, -5)
	sim.fwd = Vector3(0, 0, -1)
	for id: String in Coach.RUN_LESSONS:
		c.known[id] = true
	# (he has read the rule, too: it stands until it has been read, since round 7)
	c.known["rule"] = true
	var asked := {}
	for i in 60 * 30:
		c.tick(1.0 / 60.0, sim, true)
		if c._on:
			asked[c.asking] = true
	check(asked.is_empty(), "none of those: %s" % str(asked.keys()))


## After a fall over the nose what to do is said so that it is not its opposite: with a gamepad "the stick up" is push everywhere else in the game (round 5's placeholder reader). And what is said begins with a capital.
func test_the_nose_tip_says_let_go() -> void:
	await _session()
	for pad: bool in [false, true]:
		Controls.last_device_pad = pad
		var t := hud._tip("Went over the nose")
		check(t.begins_with("Let go of "), "%s: '%s'" % ["pad" if pad else "keys", t])
		check(not t.contains("up as you land"), "'%s'" % t)
	Controls.last_device_pad = false
	check(hud._tip("Went over the nose").contains("W"), "the key it is: '%s'" % hud._tip("Went over the nose"))


## A lesson about the lit kerb is not said where none lies ahead of him (critic 439 of round 5: no lit kerb in the picture).
func test_the_kerb_lesson_wants_a_kerb_ahead() -> void:
	var c := Coach.new()
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.pos = Vector3.ZERO
	sim.vel = Vector3(0, 0, -5)
	c.run = false
	c._sites["kerb"] = PackedVector3Array([Vector3(0, 0.1, 12)])
	check(c.site("kerb", sim) == null, "behind him: none")
	c._sites["kerb"] = PackedVector3Array([Vector3(0, 0.1, -10)])
	check(c.site("kerb", sim) is Vector3, "ahead: there")


## White figures on a white sky (critic 572 and 720 of round 5): no bigger and no thicker an edge than t56 allows, but a darker one: the edge by itself stands out from a white sky by 17.5 to 1, and the shadow under it
## is as dark as t56 lets it be. (A wider edge, as it was for an evening, was more than t56's limits: it looks like a sticker.)
func test_white_figures_on_a_white_sky() -> void:
	var sky := Color(0.96, 0.97, 0.98)
	var e := Ink.EDGE
	var on_sky := Color(lerpf(sky.r, e.r, e.a), lerpf(sky.g, e.g, e.a), lerpf(sky.b, e.b, e.a))
	var r := (lum(sky) + 0.05) / (lum(on_sky) + 0.05)
	check(r >= 17.5, "the edge on a white sky: %.1f to 1" % r)
	check(Ink.SHADOW >= 0.25 and Ink.SHADOW <= 0.3, "the shadow under it: %.2f" % Ink.SHADOW)
	Ink.px = 1.0
	for s in [40, 64, 76, 84, 102]:
		check(Ink.rim(s) / 4.0 <= (2.3 if s < 76 else 3.1), "no thicker than it may be: %d: %.2f" % [s, Ink.rim(s) / 4.0])


# ---- round 7: what the fresh player and the last critic of round 6 found (rounds/06/player/verdict.md, rounds/06/last_critic/verdict_play.md) ---------------------

## "The game says now, I do what it says, and it is a miss" (186, 290, 045, 050 ...): it is not now where a jump would take the edge at once but not a fifth of a second later, as he moves (tests/promise.gd: pressed at once 99 %, 0.3 s
## later 85 to 90; with this 99 in both), nor in a stumble. Who has pressed already is asked nothing more.
func test_now_is_still_so_when_he_has_pressed() -> void:
	var sim := _beside_an_edge()
	var p := Prompts.new()
	if not "soon" in p:
		check(false, "Prompts.soon")
		return
	var later := [-1]
	p.ask = func() -> Dictionary: return {"poly": 0, "side": 1, "t": 0.3}
	p.set("soon", func(_start: bool) -> int: return later[0])
	var could := [null]
	p.could = func(_e: Dictionary, can: bool) -> bool:
		could[0] = can
		return can
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(not p.takes, "a jump would take it now, and not a moment later: no now")
	# (the line of it stands there as it did: what can be done is not less for it. Found by t176: without the line the first edge was asked for sooner)
	check(could[0] == true and p.wants, "but the line: %s %s" % [could[0], p.wants])
	later[0] = 0
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.takes, "both: now")
	later[0] = 3
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(not p.takes, "a moment later it would be another edge: no")
	later[0] = -1
	sim.loading = true
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	check(p.takes, "he has pressed: what it says is of the jump")
	sim.loading = false
	later[0] = 0
	for i in 30:
		p.tick(1.0 / 60.0, sim)
	sim.stumble_t = 0.4
	p.tick(1.0 / 60.0, sim)
	check(not p.takes, "he stumbles: at once no")


## ... and where a jump would take it now, and not a moment later, the sign says no reason ("closer" to who could have it).
func test_no_reason_where_it_is_in_reach() -> void:
	var s := await _session()
	await _go(s, 4)
	for can: bool in [false, true]:
		hud.sign.forget()
		hud.prompts.for_test = true
		hud.prompts.say = {"id": "grind", "parts": Prompts.parts("grind", {"right": true, "side": 1, "faces": true}), "poly": 0, "hand": 1}
		hud.prompts.a = 1.0
		hud.prompts._hold = 99.0
		hud.prompts.beside = 1.5
		hud.prompts.set("can", can)
		hud.lit_for_test = false
		hud.why_not.said = ""
		await _go(s, 60)
		check(hud.sign.word == ("" if can else "closer"), "in reach %s: '%s'" % [can, hud.sign.word])
	hud.prompts.for_test = false
	hud.lit_for_test = null


## The look a moment ahead itself: beside an edge that goes on it is still so, before its end it is not; nothing of it touches him who skates, and it is made in pieces.
func test_the_look_ahead() -> void:
	if not ResourceLoader.exists("res://src/ui/ahead.gd"):
		check(false, "src/ui/ahead.gd")
		return
	var s := await _session()
	var lot: EdgeSet = s.sim.edges
	# (the longest edge that is not a coping or a kerb)
	var P: Variant = null
	for q in lot.polys:
		if not q.kind in ["coping", "kerb"] and not q.closed and (P == null or q.length > P.length) and q.pts[0].y < 0.8:
			P = q
	var at0: Vector3 = lot.at(P.id, 0.0)[0]
	var at1: Vector3 = lot.at(P.id, P.length)[0]
	var way := Vector3(at1.x - at0.x, 0, at1.z - at0.z).normalized()
	var out: Vector3 = P.out_at(P.length * 0.5)
	if out == Vector3.ZERO:
		out = way.cross(Vector3.UP)
	var Ahead: GDScript = load("res://src/ui/ahead.gd")
	for k: Array in [[P.length * 0.35, true], [P.length - 0.5, false]]:
		var pos: Vector3 = lot.at(P.id, k[0])[0] + out * 0.55
		pos.y = 0.0
		s.sim.reset(pos, way, 5.0, 1)
		for i in 4:
			s.sim.tick(SimInput.new(), 1.0 / 120.0)
		var before: Array = s.sim.save()
		var a: RefCounted = Ahead.new()
		a.call("begin", s.sim)
		var n := 0
		while not bool(a.call("step")) and n < 20:
			n += 1
		check(n >= 1 and n < 8, "in pieces: %d" % n)
		check((int(a.get("poly")) == P.id) == k[1], "%.1f m of it before him: %d (edge %d)" % [P.length - float(k[0]), int(a.get("poly")), P.id])
		check(s.sim.save() == before, "he is as he was")


func _beside_an_edge() -> SkaterSim:
	var es := EdgeSet.new()
	es.add_polyline(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, -60)]), "ledge", "steel", Vector3(1, 0, 0), Vector3.UP, 0.0, false, "It", 7)
	es.build()
	var sim := SkaterSim.new()
	sim.edges = es
	sim.state = SkaterSim.S.RIDE
	sim.grounded = true
	sim.up = Vector3.UP
	sim.vel = Vector3(0, 0, -5)
	sim.fwd = Vector3(0, 0, -1)
	sim.pos = Vector3(0.7, 0, -8)
	return sim


const NOES := ["Too far", "Too close", "Too low", "Too high", "Too early", "Too late", "Too slow", "Too fast", "Not along it"]

## "A dozen names for no": whoever tells it (the sign at the jump, the screen, the simulation), an edge that was missed has one of nine reasons, of three words at most, and after it two or three on what to do or on which side it is.
func test_one_vocabulary_for_no() -> void:
	var pl: RefCounted = (load("res://src/ui/plain.gd") as GDScript).new()
	if not pl.has_method("no"):
		check(false, "Plain.no")
		return
	for why: String in ["low", "wide", "angle", "late", "early", "fast", "slow"]:
		for kind: String in ["ledge", "rail", "hubba", "kerb", "pipe", "edge"]:
			for held: bool in [false, true]:
				for side in [-1, 0, 1]:
					var t: String = pl.callv("tell", [LineScore.missed_words(why, kind), false, 0.4, false, held, {"side": side, "far": 0.6}])
					var r := t.get_slice(":", 0)
					check(NOES.has(r) and r.split(" ").size() <= 3, "'%s'" % t)
					check(t.split(" ").size() <= 6, "short: '%s'" % t)
	for k: Array in [[["wide", -1, 0], "Too far: edge left"], [["wide", 1, 0], "Too far: edge right"], [["wide", 0, 0], "Too far"], [["close", 1, 0], "Too close: edge right"], [["angle", 1, -1], "Not along it: turn left"], [["angle", 0, 0], "Not along it"],
			[["low", 0, 0], "Too low: hold longer"], [["early", 0, 0], "Too early: jump later"], [["late", 0, 0], "Too late: jump sooner"], [["slow", 0, 0], "Too slow: more speed"], [["fast", 0, 0], "Too fast: less speed"], [["high", 1, 0], "Too high"]]:
		check(pl.callv("no", k[0]) == k[1], "%s: '%s'" % [str(k), pl.callv("no", k[0])])
	# who had L down all the time is not told to hold it sooner; right beside the edge he was too close to it
	check(pl.callv("tell", ["Too late for the ledge", false, 0.07, false, true, {"side": 1, "far": 0.18}]) == "Too close: edge right", "beside it: '%s'" % pl.callv("tell", ["Too late for the ledge", false, 0.07, false, true, {"side": 1, "far": 0.18}]))
	check(pl.callv("tell", ["Too late for the ledge", false, -1.0, false, false, {}]) == "Too late: L sooner", "pressed late: '%s'" % pl.callv("tell", ["Too late for the ledge", false, -1.0, false, false, {}]))
	# the sign's own
	var s := await _session()
	for k: Array in [["closer", "Too far: edge right"], ["too close", "Too close: edge right"], ["turn left", "Not along it: turn left"], ["turn right", "Not along it: turn right"], ["faster", "Too slow: more speed"], ["slower", "Too fast: less speed"]]:
		hud.tell = {}
		hud._tell_was.clear()
		hud.why_not.said = k[0]
		hud.prompts.takes = false
		hud.prompts._seen = {"poly": 0, "right": true, "at": Vector3.ZERO, "s": 0.0, "dir": 1}
		hud.prompts.at_edge_t = 0.0
		hud.edge_event({"e": "air", "kind": "pop"}, true)
		hud.edge_event({"e": "land", "quality": 2}, true)
		for i in 4:
			hud._tick_words(s.sim, 1.0 / 60.0)
			hud._tick_edge_tell()
		check(hud.tell.get("text", "") == k[1], "%s: '%s'" % [k[0], hud.tell.get("text", "")])
	# nothing else says no
	for f: String in ["res://src/ui/hud.gd", "res://src/ui/plain.gd", "res://src/main.gd"]:
		var src := FileAccess.get_file_as_string(f)
		for line: String in src.split("\n"):
			if line.strip_edges().begins_with("#") or not line.contains("\""):
				continue
			var code := line.get_slice("# (", 0)
			for bad: String in ["\"Just missed", "\"Missed: ", "out of reach\"", "\"Steer to the"]:
				check(not code.contains(bad), "%s: %s" % [f, line.strip_edges().left(120)])


## "A jump that does not come after a bump, with no word about it" (560, 580, 500, 448): in all four he knocked something as he crouched, and the simulation says that the jump does not count. It is told, in a run too.
func test_a_jump_that_does_not_count_is_told() -> void:
	var s := await _session()
	await _go(s, 4)
	hud.rubs_t = 0.1
	s.score.feed.append({"k": "tell", "text": "Off balance: no pop"})
	await _go(s, 6)
	check(hud.tell.get("text", "") == "Bump: no jump" and _there("tell"), "after a bump: '%s'" % hud.tell.get("text", ""))
	await _go(s, 300)
	hud.tell = {}
	hud._tell_was.clear()
	hud.rubs_t = 9.0
	s.score.feed.append({"k": "tell", "text": "Off balance: no pop"})
	await _go(s, 6)
	check(hud.tell.get("text", "") == "Off balance: no jump", "in another stumble: '%s'" % hud.tell.get("text", ""))


## "Board still turning. J sooner": there is no sooner where he flips within a seventh of a second of leaving the ground (532: four frames after Space, off a stall). Then the air was too short: higher, where he jumped; nothing, where he dropped.
func test_j_sooner_only_where_there_is_a_sooner() -> void:
	var s := await _session()
	await _go(s, 2)
	for k: Array in [[0.30, 0.9, false, "J sooner: a flip takes a third of a second"], [0.07, 0.3, false, "Hold Space longer for a flip"], [0.07, 0.95, false, ""], [0.07, 0.01, true, ""], [0.30, 0.01, true, "J sooner: a flip takes a third of a second"]]:
		hud.edge_event({"e": "pop", "pow": k[1], "grind": k[2], "t": 10.0}, false)
		hud.edge_event({"e": "air", "kind": "pop", "t": 10.0}, false)
		hud.edge_event({"e": "flip", "id": "kickflip", "t": 10.0 + float(k[0])}, false)
		for why: String in ["Board still turning", "Landed before the catch"]:
			check(hud._tip(why) == k[3], "%s %s: '%s'" % [str(k), why, hud._tip(why)])
	# off an edge without a jump
	hud.edge_event({"e": "air", "kind": "end", "t": 20.0}, false)
	hud.edge_event({"e": "flip", "id": "kickflip", "t": 20.05}, false)
	check(hud._tip("Board still turning") == "", "dropped: '%s'" % hud._tip("Board still turning"))


## The rule of the game is said on the first ride: when the first line is paid or lost, or after half a minute; not only to who has ground, and not only where an edge is near.
func test_the_rule_is_said_on_the_first_ride() -> void:
	var sim := SkaterSim.new()
	sim.state = SkaterSim.S.RIDE
	sim.up = Vector3.UP
	sim.vel = Vector3(0, 0, -4)
	for how: String in ["a line", "half a minute", "neither"]:
		var c := Coach.new()
		c.run = true
		c.on = true
		c.early = true
		c.known["push"] = true
		c.known["pop"] = true
		c.begin()
		c._sites["edge"] = PackedVector3Array([Vector3(0, 0.4, -200)])
		c._first = [{"at": Vector3(0, 0.4, -20), "kind": "ledge"}]
		if not c.has_method("line_over"):
			check(false, "Coach.line_over")
			return
		var said := 0.0
		var t := 0.0
		while t < ({"a line": 20.0, "half a minute": 45.0, "neither": 25.0}[how] as float) and said == 0.0:
			t += 1.0 / 60.0
			if how == "a line" and t > 1.0:
				c.call("line_over")
			c.tick(1.0 / 60.0, sim, true)
			if c._on and c.asking == "link" and c.a > 0.5:
				said = t
		match how:
			"a line":
				# (not in the first ten seconds, in which something is to be landed: t176)
				check(said > 12.0 and said < 16.0, "after a line: %.1f s" % said)
			"half a minute":
				check(said > 25.0 and said < 36.0, "after half a minute: %.1f s" % said)
			_:
				check(said == 0.0, "not before: %.1f s" % said)
	# who has made his first x 2 without knowing how is told all the same, once (the last critic of round 6 had made it, and found the rule on a page at frame 18,588); who has read it is not told again
	for read: bool in [false, true]:
		var d := Coach.new()
		d.run = true
		d.on = true
		d.known["push"] = true
		d.known["pop"] = true
		if read:
			d.known["rule"] = true
		d.begin()
		d.on_places(2)
		d.call("line_over")
		var asked := 0.0
		for i in 60 * 24:
			d.tick(1.0 / 60.0, sim, true)
			if i % 60 == 0:
				d.on_places(2)
			asked += 1.0 / 60.0 if d._on and d.asking == "link" and d.a > 0.9 else 0.0
		check(asked > 2.5 and asked < 8.0 if not read else asked == 0.0, "read before: %s, it stood %.1f s" % [read, asked])
		check(d.known.has("rule"), "and is kept")


## A tap of Space that gets him up and goes on as a jump is ten points of the score's ("10", an Ollie: 471, 614): while it stands alone it is not shown, and the ten points do not fly over the total (271); with a second trick it is a line like any other.
func test_a_jump_of_getting_up_is_not_shown() -> void:
	for late: float in [0.3, 3.0]:
		var s := await _session()
		await _go(s, 4)
		s.sim.time = 10.0
		hud.edge_event({"e": "respawn", "t": 10.0}, false)
		s.sim.time = 10.0 + late
		hud.edge_event({"e": "air", "kind": "pop", "t": 10.0 + late}, false)
		s.score.open = true
		s.score.base = 10.0
		s.score.mult = 1
		s.score.items = [{"name": "Ollie", "pts": 10, "full": 10, "spot": 0, "at": 10.0}]
		s.score.patience = 2.0
		s.score.feed.append({"k": "trick", "name": "Ollie", "pts": 10, "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": ""})
		hud.him_for_test = Rect2(1500, 360, 100, 200)
		await _go(s, 4)
		var there: bool = _there("number") or _there("rows") or hud._bar.visible
		check(there == (late > 1.0), "%.1f s after getting up: shown %s" % [late, there])
		s.score.items.append({"name": "Kickflip", "pts": 80, "full": 80, "spot": 0, "at": 11.0})
		s.score.base = 90.0
		s.score.feed.append({"k": "trick", "name": "Kickflip", "pts": 80, "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": ""})
		await _go(s, 4)
		check(_there("number") and _there("rows"), "with another it is a line")


## A small sum ticks into the total and does not fly: the total is not gone for a "10" (271).
func test_small_sums_do_not_fly() -> void:
	for v: int in [10, 90, 400]:
		var s := await _session()
		await _go(s, 4)
		hud.early = false
		s.score.total = v
		hud.paying = [{"value": v, "t": 0.0, "y": hud._y()}]
		var flew := false
		var gone := false
		for i in 120:
			await _go(s, 1)
			flew = flew or hud.flies()
			gone = gone or hud._gone_for_it() < 0.99
		check(flew == (v >= 100) and gone == (v >= 100), "%d: flies %s, total gone %s" % [v, flew, gone])


## What is lit in the place is behind what is written, and not under the trick's name (226: "struck through by the yellow outline").
func test_what_is_lit_is_behind_the_words() -> void:
	var s := await _session()
	await _go(s, 2)
	for n: String in ["lit", "edgeline"]:
		for w: String in ["rows", "number", "score", "clock", "call", "tell", "fell", "coach"]:
			check(hud._piece(n).get_index() < hud._piece(w).get_index(), "%s is drawn before %s" % [n, w])
	if not hud.has_method("_off_words"):
		check(false, "Hud._off_words")
		return
	_grind(s, 3)
	await _go(s, 6)
	var r: Rect2 = hud._rows_rect()
	check(r.size.x > 0.0, "a trick stands there")
	check(not bool(hud.call("_off_words", r.get_center())) and bool(hud.call("_off_words", Vector2(960, 200))), "no line under it")


## How many tricks the line has, small, over the x and inside what the number takes anyway: "five" was counted from memory (the fresh player, worst thing 5).
func test_the_tricks_of_a_line_are_counted() -> void:
	var s := await _session()
	await _go(s, 4)
	for k: Array in [[1, 1, ""], [2, 2, "2 tricks"], [5, 3, "5 tricks"], [12, 5, "12 tricks"]]:
		hud.clear()
		s.score.open = true
		s.score.base = 800.0
		s.score.mult = k[1]
		s.score.patience = 2.0
		s.score.items = []
		for i in int(k[0]):
			s.score.items.append({"name": "Kickflip", "pts": 80, "full": 80, "spot": 0, "at": 10.0})
		s.score.feed.append({"k": "trick", "name": "Kickflip", "pts": 80, "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": ""})
		await _go(s, 4)
		var w := await _written()
		var got: Array = w.filter(func(x): return String(x[0]).ends_with("tricks"))
		check((got[0][0] if not got.is_empty() else "") == k[2], "%d tricks: %s" % [k[0], str(_texts(w))])
		if not got.is_empty():
			check(hud._number_rect().grow(2.0).encloses(got[0][1]), "inside the number: %s in %s" % [str(got[0][1]), str(hud._number_rect())])
			check(got[0][5] is Color and int(got[0][3]) >= 30, "on a plate, and to be read: %d" % int(got[0][3]))


## The advice and the cue do not say two things (408, 411): who has wound himself up keeps the key until he lands, as the lesson says, and has no cue; a turn begun without that has one.
func test_the_cue_is_not_against_the_advice() -> void:
	var s := await _session()
	await _go(s, 2)
	hud.lit_for_test = true
	for wound: float in [0.0, 1.0]:
		s.sim.state = SkaterSim.S.AIR
		s.sim.flip_id = ""
		s.sim.vel = Vector3(0, -2, -5)
		s.sim.fwd = Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(-150.0))
		s.sim.spin_v = 400.0
		s.sim.spin_wound = wound
		s.sim.land_known = true
		s.sim.land_t = 0.22
		s.sim._bits = SkaterSim.B_RIGHT
		hud._cue_t = 0.0
		hud._piece("cue").put(null)
		var any := false
		for a in range(0, 360, 10):
			s.sim.fwd = Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(-float(a)))
			hud._cue_t = 0.0
			hud._tick_cue(s.sim, 1.0 / 60.0)
			any = any or hud._piece("cue").visible
		check(any == (wound < 0.5), "wound %.0f: cue %s" % [wound, any])
