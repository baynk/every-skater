extends TestCase
## The picture is left alone: the last trick of a line and no more, a place when it is new; what is told and then known
## (the keys in practice, how the last pop was, a lesson) goes after ten seconds; nothing that comes by itself is written over him, over a
## lamp or over a sign. (The awe panel of round 2: "the only fault that is in nearly every picture"; the rehearsal: the last lesson's
## sentence stood there through all of practice, words stood over a lamp and over the FOREBAY sign.) Written before it.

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


func _session() -> Session:
	var st: Stage = (load("res://tests/stage_lot.gd") as GDScript).new()
	holder.add_child(st)
	await st.build()
	var s := Session.new()
	holder.add_child(s)
	s.setup(st, Hero.build())
	s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
	s.listening = false
	var box := Control.new()
	holder.add_child(box)
	hud = Hud.new()
	hud.session = s
	box.add_child(hud)
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.size = Vector2(1920, 1080)
	hud.clear()
	return s


func _go(s: Session, frames: int) -> void:
	for i in frames:
		await tree.process_frame
		hud.feed(s.score, s.stage)
		hud.tick(1.0 / 60.0)


func _written() -> Array:
	Ink.spy = []
	hud.redraw_all()
	await _f(2)
	var out: Array = Ink.spy
	Ink.spy = null
	return out.filter(func(w): return w[2] > 0.05 and String(w[0]).strip_edges() != "")


func _tricks(w: Array) -> Array:
	var t := w.filter(func(x): return String(x[0]).begins_with("Trick "))
	t.sort_custom(func(a, b): return (a[1] as Rect2).position.y < (b[1] as Rect2).position.y)
	return t.map(func(x): return x[0])


func _ten(s: Session) -> void:
	s.score.on_event({"e": "lock", "type": "5050", "fs": false, "group": 3, "pos": s.sim.pos, "t": 0.0})
	s.score.on_event({"e": "grind_end", "why": "pop", "type": "5050", "len": 3.0, "dur": 0.6, "group": 3})
	for i in 10:
		s.score.feed.append({"k": "trick", "name": "Trick %d" % i, "pts": 100 + i, "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": ""})


# ---- what stands there of a line ---------------------------------------------------------------------

## (three and two lines of places until the fresh critic of round 2: "the trick list is far too small ... fewer things"; how large they are is t77's)
func test_the_last_trick() -> void:
	var s := await _session()
	_ten(s)
	await _go(s, 4)
	check(_tricks(await _written()) == ["Trick 9"], "of a line of ten that goes on: %s" % str(_tricks(await _written())))
	# one that he is in the middle of is the one
	s.score.on_event({"e": "lock", "type": "5050", "fs": false, "group": 1, "pos": s.sim.pos, "t": 0.0})
	s.score.grind.len = 4.0
	s.score.grind.dur = 0.8
	s.sim.grind_len = 4.0
	s.sim.grind_t = 0.8
	await _go(s, 4)
	var w := await _written()
	check(_tricks(w).is_empty() and w.any(func(x): return String(x[0]).contains("50-50")), "with a grind in hand: %s" % str(w.map(func(x): return x[0])))
	s.score.on_event({"e": "bail", "why": "Slipped out"})
	s.sim.state = SkaterSim.S.BAIL
	s.sim.stay_down = true
	await _go(s, 3)
	check(_tricks(await _written()).size() <= 1, "of one that is lost: %s" % str(_tricks(await _written())))
	s = await _session()
	_ten(s)
	await _go(s, 4)
	s.score.bank()
	await _go(s, 4)
	check(_tricks(await _written()) == ["Trick 9"], "of one that is paid: %s" % str(_tricks(await _written())))


## (Beside him since round 4, with what it multiplies by: t124.)
func test_one_place() -> void:
	var s := await _session()
	hud.once = {"safe": true, "mult": true, "bank": true, "steer": true}
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(2520, 1080), Vector2(1440, 1080)]:
		hud.size = size
		hud.him_for_test = Rect2(size.x * 0.5 - 140.0, 360, 280, 520)
		s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0}, 120.0)
		s.listening = false
		hud.clear()
		for i in 12:
			hud._place_names[500 + i] = "Viaduct Pier Number %d" % i
		_ten(s)
		for i in 12:
			s.score.spots[500 + i] = true
		s.score.feed.append({"k": "mult", "n": 12})
		await _go(s, 12)
		var w: Array = (await _written()).filter(func(x): return String(x[0]).begins_with("Viaduct"))
		check(w.size() == 1 and w[0][0] == "Viaduct Pier Number 11", "%s: the newest: %s" % [str(size), str(w.map(func(x): return x[0]))])
		for x: Array in w:
			# (until round 4 the newest place was the last line of the column at the left, and ended before 0.40 of the width. Now it is under the one large word beside him, and nowhere else:
			# rounds/04/briefs/round4.md no. 8, from the fresh critic's worst thing 5: "one large word when something is won or lost". Where it stands, and that it lies on nothing: t124 test_what_is_won_is_one_large_word)
			check((x[1] as Rect2).end.y < size.y - 30.0 and (x[1] as Rect2).end.x < size.x - 30.0 and not (x[1] as Rect2).intersects(hud.him), "%s: '%s' is inside, and not on him: %s" % [str(size), x[0], str(x[1])])
		s.score.bank()
		await _go(s, 6)
		check((await _written()).all(func(x): return not String(x[0]).begins_with("Viaduct")), "%s: none when it is paid" % str(size))
	hud.him_for_test = null


# ---- where words that come by themselves stand -------------------------------------------------------

func _note(w: Array) -> Rect2:
	for x: Array in w:
		if x[0] == "Headwall Drop":
			return x[1]
	return Rect2()


## Low at the right, on the ground: where there is sky and lamps and signs he skates past they do not stand, if there is anywhere else.
func test_a_word_keeps_off_lamps_and_signs_and_off_him() -> void:
	var s := await _session()
	hud.him_for_test = Rect2(820, 360, 280, 520)
	var low := Rect2(1500, 860, 420, 220)
	var high := Rect2(1500, 120, 420, 200)
	for k: Array in [[[], "low", "nothing in the way"], [[low], "high", "a sign low at the right"], [[high], "low", "a lamp high at the right"]]:
		hud.clear_notices()
		hud.quiet_t = 9.0
		hud.signs_for_test = k[0]
		hud.notice("Headwall Drop", "new", 3.0)
		await _go(s, 30)
		var r := _note(await _written())
		check(r.size.x > 0.0, "%s: it is said" % k[2])
		check(r.position.x > 960.0, "%s: at the right: %s" % [k[2], str(r)])
		check((r.position.y > 1080.0 * 0.6) == (k[1] == "low"), "%s: %s: %s" % [k[2], k[1], str(r)])
		for m: Rect2 in k[0]:
			check(not r.grow(-2.0).intersects(m), "%s: not over it: %s, %s" % [k[2], str(r), str(m)])
	# he is what it keeps off first
	for him: Rect2 in [Rect2(1450, 560, 380, 520), Rect2(1450, 60, 380, 520)]:
		hud.clear_notices()
		hud.quiet_t = 9.0
		hud.him_for_test = him
		hud.signs_for_test = []
		hud.notice("Headwall Drop", "new", 3.0)
		await _go(s, 30)
		var r := _note(await _written())
		check(r.size.x > 0.0 and not r.intersects(him), "he at %s: %s" % [str(him), str(r)])
	# nowhere to stand: it waits until there is, and not for ever
	hud.him_for_test = Rect2(820, 360, 280, 520)
	for free_again: bool in [true, false]:
		hud.clear_notices()
		hud.quiet_t = 9.0
		hud.signs_for_test = [low, high]
		hud.notice("Headwall Drop", "new", 3.0)
		await _go(s, 30)
		check(_note(await _written()).size.x == 0.0, "nowhere to stand: it waits")
		if free_again:
			hud.signs_for_test = []
			await _go(s, 20)
			check(_note(await _written()).size.x > 0.0, "now there is")
		else:
			await _go(s, 90)
			check(_note(await _written()).size.x > 0.0, "it is said all the same")
	hud.signs_for_test = null
	hud.him_for_test = null


## The song's name is nothing that has to be read just then: it is not there as long as a lamp or a sign is behind it.
func test_the_song_keeps_off_them_too() -> void:
	var s := await _session()
	var r := Radio.new()
	holder.add_child(r)
	r.now = {"title": "The Days Go Slow", "artist": "Unheard Music Concepts"}
	r.role = "run"
	hud.radio = r
	# (in practice: in a run there is no song to be read since round 4, t124)
	hud.practice = true
	hud.him_for_test = Rect2(820, 360, 280, 520)
	var there := func() -> bool: return (await _written()).any(func(x): return x[0] == "The Days Go Slow")
	for k: Array in [[[], true], [[Rect2(1700, 150, 120, 90)], false], [[Rect2(300, 150, 120, 90)], true]]:
		hud.signs_for_test = k[0]
		for i in 40:
			r.to_role = ""
			r.changed = 2.0
			await _go(s, 1)
		check(await there.call() == k[1], "%s: %s" % [str(k[0]), str(k[1])])
	hud.signs_for_test = null
	hud.him_for_test = null


## Where they are in the picture is worked out from where they are in the place.
func test_where_the_signs_are() -> void:
	var s := await _session()
	await _go(s, 10)
	s.cam.make_current()
	await _go(s, 2)
	var c := s.cam
	var ahead := c.global_position - c.global_basis.z * 10.0
	hud.signs = [[ahead.x, ahead.y, ahead.z, 0.5], [c.global_position.x + c.global_basis.z.x * 10.0, c.global_position.y, c.global_position.z + c.global_basis.z.z * 10.0, 0.5], [ahead.x - c.global_basis.z.x * 300.0, ahead.y, ahead.z - c.global_basis.z.z * 300.0, 0.5]]
	var m := hud.marks()
	check(m.size() == 1, "one before the camera, one behind it, one far away: %s" % str(m))
	if m.size() == 1:
		var mid := c.unproject_position(ahead)
		check((m[0] as Rect2).get_center().distance_to(mid) < 2.0, "where it is: %s, %s" % [str(m[0]), str(mid)])
		var want := 0.5 / 10.0 / tan(deg_to_rad(c.fov) * 0.5) * hud.size.y * 0.5
		check(absf((m[0] as Rect2).size.y * 0.5 - want) < want * 0.4, "as large as it is: %.0f, %.0f" % [(m[0] as Rect2).size.y * 0.5, want])
	var l := Hud.read_signs("res://plan/signs.json")
	check(l.size() > 150, "the place's: %d" % l.size())


## Why he fell, and a lesson, are said all the same: at the other side. (A lesson in practice: in a run it has one place, and waits there while he is in it, t124.)
func test_what_has_to_be_said_is_said_beside_him() -> void:
	var s := await _session()
	hud.practice = true
	var c := Coach.new()
	c.begin()
	hud.coach = c
	for him: Rect2 in [Rect2(820, 360, 280, 520), Rect2(60, 560, 500, 520), Rect2(1400, 560, 460, 520)]:
		hud.him_for_test = him
		s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 5.0})
		hud.clear()
		c.begin()
		for i in 200:
			await tree.process_frame
			hud.feed(s.score, s.stage)
			c.tick(1.0 / 60.0, s.sim, true)
			hud.tick(1.0 / 60.0)
			if c.a >= 1.0 and i > 60:
				break
		var w := await _written()
		# (the first of all is how to push, since Nov 29)
		var l: Array = w.filter(func(x): return String(x[0]).begins_with("Hold Shift"))
		check(l.size() == 1 and not (l[0][1] as Rect2).intersects(him), "he at %s: the lesson is there, and not on him: %s" % [str(him), str(l)])
		s.sim._bail("Came down on the stairs")
		var said := false
		for i in 60:
			await tree.process_frame
			hud.feed(s.score, s.stage)
			c.tick(1.0 / 60.0, s.sim, false)
			hud.tick(1.0 / 60.0)
			if i % 10 == 9:
				for x: Array in await _written():
					if x[0] == "Came down on the stairs" or String(x[0]).contains("back on"):
						said = said or x[0] == "Came down on the stairs"
						check(not (x[1] as Rect2).grow(-2.0).intersects(him), "he at %s: '%s' is not on him: %s" % [str(him), x[0], str(x[1])])
		check(said, "he at %s: why he fell is said" % str(him))
		s.sim.respawn()
		await _go(s, 20)
	hud.him_for_test = null
	hud.coach = null


func test_nothing_at_all_lies_on_him() -> void:
	var s := await _session()
	_ten(s)
	hud.best = 123456
	for him: Rect2 in [Rect2(40, 460, 420, 560), Rect2(30, 30, 300, 520), Rect2(1600, 30, 300, 520), Rect2(300, 500, 500, 560)]:
		hud.him_for_test = him
		await _go(s, 40)
		for x: Array in await _written():
			check(not (x[1] as Rect2).grow(-3.0).intersects(him), "he at %s: '%s' lies on him (%s, %.2f)" % [str(him), x[0], str(x[1]), x[2]])
	hud.him_for_test = null


## Nothing on the picture is smaller than can be read in a small window, or thin.
func test_no_small_thin_words() -> void:
	var s := await _session()
	for k in [1, 2]:
		Ink.spy = []
		hud.sample(k)
		await _f(2)
		var w: Array = Ink.spy
		Ink.spy = null
		check(w.size() > 10, "they are written: %d" % w.size())
		for x: Array in w:
			if x.size() > 5 and x[5] == Ink.PLATE:
				continue
			# (the one that Ryan asked for on Nov 28: "very small on the screen somewhere", which key opens the controls; it has no other and is not to be read at speed)
			if String(x[0]) == Hud.KEYLINE_SAYS:
				continue
			check(int(x[3]) >= Ink.SMALL and x[6] != Ink.reg and x[6] != Ink.text, "'%s': %d" % [x[0], int(x[3])])
	hud.sample(0)


# ---- what goes when it has been read -----------------------------------------------------------------

func _practice() -> void:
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
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()


## He rolls on the flat for so many seconds. Returns the last moment at which `what` was there.
func _roll(secs: float, what := Callable()) -> float:
	var last := -1.0
	for i in int(secs * 60.0):
		if i % 100 == 0:
			main.test_place(0.6, 0.0, 12.0, 0.0, 5.0)
		await tree.process_frame
		if what.is_valid() and what.call():
			last = i / 60.0
	return last


func _tap(k: String) -> void:
	drive.send_key(k, true)
	await _f(3)
	drive.send_key(k, false)
	await _f(3)


func _list_there() -> bool:
	return not main.hud.keys.is_empty() and main.hud._piece("keys").visible and main.hud._piece("keys").modulate.a > 0.05


func test_the_keys_go_after_ten_seconds() -> void:
	await _practice()
	main.coach.on = false
	var last := await _roll(14.0, _list_there)
	check(last > 9.0 and last < 11.0, "they stand there for ten seconds: %.1f" % last)
	check(not _list_there() and main.hud.keys.is_empty(), "and then they do not")
	await _tap("h")
	check(_list_there(), "H brings them back")
	last = await _roll(14.0, _list_there)
	check(last > 9.0 and last < 11.0, "... for ten seconds more: %.1f" % last)
	await _tap("h")
	check(_list_there(), "once more")
	await _tap("h")
	check(main.hud.keys.is_empty(), "and puts them away at once")
	await _roll(1.0)
	check(not _list_there() and main.settings.list == "Off", "for good: %s" % main.settings.list)
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	main.coach.on = false
	await _roll(1.0)
	check(not _list_there(), "the next time too")
	await _tap("h")
	check(_list_there() and main.settings.list == "On", "until it is asked for: %s" % main.settings.list)
	# who wants them always has them always
	main.settings.list = "Always"
	main._apply_settings()
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	main.coach.on = false
	last = await _roll(13.0, _list_there)
	check(last > 12.8, "always: %.1f" % last)


## What he has not met yet brings its keys with it, twice: a wall, a manual, a grind. Then he knows.
func test_the_keys_come_with_what_is_new() -> void:
	await _practice()
	main.coach.on = false
	await _roll(11.0)
	check(not _list_there(), "they have gone")
	var s: SkaterSim = main.session.sim
	var seen: Array = []
	for k in 3:
		main.test_place(4.0, 0.0, -71.0, 0.0, 6.0)
		var there := ""
		for i in 60 * 3:
			await tree.process_frame
			if s.up.y < 0.6 and s.state == SkaterSim.S.RIDE and _list_there():
				there = str(main.hud.keys)
		seen.append(there)
		await _roll(1.0)
		check(not _list_there(), "and go with it")
	check(String(seen[0]).contains("lip") and String(seen[1]).contains("lip") and seen[2] == "", "up a wall: the first two times: %s" % str(seen))


func test_how_it_was_goes_after_ten_seconds() -> void:
	await _practice()
	main.coach.on = false
	await _roll(11.0)
	check(main.hud.extra.is_empty(), "nothing has happened for ten seconds: %s" % str(main.hud.extra))
	main.session.happened.emit({"e": "pop", "pow": 0.5})
	await _f(3)
	var all: Array = main.hud.extra.map(func(x): return x[0])
	check(all.has("Pop") and all.has("Speed"), "how the pop was: %s" % str(all))
	await _roll(5.0)
	main.session.happened.emit({"e": "land", "kind": "pop", "quality": 2, "height": 0.5})
	await _f(3)
	all = main.hud.extra.map(func(x): return x[0])
	check(all.has("Pop") and all.has("Landing"), "and the landing: %s" % str(all))
	await _roll(6.5)
	all = main.hud.extra.map(func(x): return x[0])
	check(not all.has("Pop") and all.has("Landing"), "each goes by itself: %s" % str(all))
	await _roll(5.0)
	check(main.hud.extra.is_empty(), "and then nothing: %s" % str(main.hud.extra))


func test_a_lesson_goes_after_ten_seconds_and_is_not_said_for_ever() -> void:
	await _practice()
	main.coach.falls = 9
	for l: Array in Coach.LESSONS:
		if l[0] != "kerb":
			main.coach.known[l[0]] = true
	main.coach.begin()
	var times := [0, 0.0, 0.0]
	var was := [false]
	await _roll(75.0, func() -> bool:
		var now: bool = main.coach.a > 0.05 and main.coach.asking == "kerb"
		if now and not was[0]:
			times[0] += 1
			times[1] = 0.0
		if now:
			times[1] += 1.0 / 60.0
			times[2] = maxf(times[2], times[1])
		was[0] = now
		return now)
	check(times[0] == 2, "it is asked twice: %d" % times[0])
	check(times[2] > 8.0 and times[2] < 10.6, "for ten seconds: %.1f" % times[2])
	check(main.coach.a <= 0.0 and not main.coach.known.has("kerb"), "and not again, done or not")
	# the next time there is another chance
	main.go("practice")
	main.session.ext = func(inp: SimInput, _dt: float) -> void: inp.clear()
	check(await _roll(6.0, func() -> bool: return main.coach.a > 0.5 and main.coach.asking == "kerb") > 0.0, "the next time in practice it is")
