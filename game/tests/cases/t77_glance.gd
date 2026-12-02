extends TestCase
## The display is read in a glance, from two metres, at speed: the sum and the last trick large, nothing else of the line; being paid and being
## lost are seen without looking for them; what is hardly worth anything is not written; and no word ever lies on another. (The fresh critic of
## round 2: "half of the words cannot be read in motion"; "the moment of being paid has no weight: I often did not know whether a line was
## safe"; "'Ollie 0' and 'Kickflip 3' are insults"; "Leaned too far back" printed on "Space straight back on".) Written before it.

const SIZES := [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(1440, 1080), Vector2(2520, 1080)]

var hud: Hud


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
	hud.him_for_test = Rect2(860, 360, 240, 520)
	# (what is said once at the bar has been said: t121)
	hud.once = {"safe": true, "mult": true, "bank": true, "steer": true}
	return s


func _go(s: Session, frames: int) -> void:
	for i in frames:
		await tree.process_frame
		hud.feed(s.score, s.stage)
		hud.tick(1.0 / 60.0)


func _written() -> Array:
	Ink.spy = []
	hud.redraw_all()
	await tree.process_frame
	await tree.process_frame
	var out: Array = Ink.spy
	Ink.spy = null
	return out.filter(func(w): return w[2] > 0.05 and String(w[0]).strip_edges() != "")


func _of(w: Array, t: String) -> Array:
	var l: Array = w.filter(func(x): return String(x[0]) == t)
	return l[0] if not l.is_empty() else []


func _grind(s: Session, g: int, len := 3.0, type := "5050") -> void:
	s.score.on_event({"e": "lock", "type": type, "fs": false, "group": g, "pos": s.sim.pos, "t": 0.0})
	s.score.on_event({"e": "grind_end", "why": "pop", "type": type, "len": len, "dur": 0.6, "group": g})


func _trick(s: Session, name: String, pts: int, why := "") -> void:
	s.score.feed.append({"k": "trick", "name": name, "pts": pts, "again": false, "factor": 1.0, "q": 1.0, "tight": false, "why": why})


## How high a letter is in the picture (of 1080): a thing to be read at a glance from two metres is 30 or more, what is told now and then 24.
func _high(w: Array) -> float:
	return float(w[3]) * 0.71


func test_the_sum_and_the_last_trick_are_large() -> void:
	var s := await _session()
	hud.him_for_test = Rect2(1000, 360, 240, 520)
	for g in [3, 1, 2]:
		_grind(s, g)
	_trick(s, "Kickflip", 120)
	_trick(s, "Switch Frontside 540 Stalefish", 860)
	await _go(s, 120)
	var w := await _written()
	# (what the line is worth, multiplied, since round 4)
	var base := _of(w, Ink.commas(int(hud.shown_line().value)))
	check(not base.is_empty() and _high(base) >= 80.0, "the sum: %s" % str(base))
	var last := _of(w, "Switch Frontside 540 Stalefish")
	check(not last.is_empty() and _high(last) >= 30.0, "the last trick: %s" % str(last))
	check(_of(w, "Kickflip").is_empty(), "and no other: %s" % str(w.map(func(x): return x[0])))
	check(w.filter(func(x): return (x[1] as Rect2).position.y > 540.0).size() <= 5, "nothing else of the line: %s" % str(w.map(func(x): return x[0])))
	for x: Array in w:
		check(_high(x) >= 24.0, "'%s' is %.0f high" % [x[0], _high(x)])
	# the longest there is has room
	_trick(s, "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind", 1834, "3rd Crooked Grind")
	await _go(s, 4)
	for size: Vector2 in SIZES:
		hud.size = size
		s.score.patience = LineScore.PATIENCE
		await _go(s, 4)
		var l: Array = (await _written()).filter(func(x): return String(x[0]).contains("Crooked Grind") and not String(x[0]).contains("again"))
		check(l.size() == 1 and _high(l[0]) >= 29.0 and (l[0][1] as Rect2).end.x < size.x * 0.52, "%s: %s" % [str(size), str(l)])


## A place is named when it is new and multiplies, large, and then goes: how many there are the number says. (Beside him since round 4, and the first of a line is not named: t124.)
func test_a_new_place_is_named_and_goes() -> void:
	var s := await _session()
	_grind(s, 3)
	_grind(s, 1)
	await _go(s, 12)
	var p := _of(await _written(), "Long ledge")
	check(not p.is_empty() and _high(p) >= 30.0, "the new one: %s" % str(p))
	check(_of(await _written(), "Pad").is_empty(), "not the one before")
	await _go(s, 120)
	check(_of(await _written(), "Long ledge").is_empty(), "two seconds later it is gone")
	check(hud.places() == ["Pad", "Long ledge"], "(they are known all the same)")


func test_what_is_worth_nothing_is_not_written() -> void:
	var s := await _session()
	_trick(s, "Kickflip", 120)
	_trick(s, "Ollie", 0, "4th time")
	_trick(s, "Heelflip", 3, "5th Heelflip")
	s.score.open = true
	await _go(s, 4)
	var w := await _written()
	check(_of(w, "Ollie").is_empty() and _of(w, "Heelflip").is_empty() and not _of(w, "Kickflip").is_empty(), "neither: %s" % str(w.map(func(x): return x[0])))


# ---- being paid, and being lost ----------------------------------------------------------------------

## For a second it is there to be seen: the sum, larger, with a tick; then it goes to the total, which waits for it and jumps.
func test_being_paid_is_seen() -> void:
	var s := await _session()
	for g in [3, 1, 2, 6]:
		_grind(s, g)
	await _go(s, 6)
	s.score.bank()
	await _go(s, 1)
	var v: int = s.score.total
	check(v > 0, "a line was paid: %d" % v)
	var seen := 0.0
	var first := -1.0
	var biggest := 0.0
	var ticks := 0
	var early := 0
	for i in 60 * 3:
		await _go(s, 1)
		var r := hud.paid_rect()
		var t := i / 60.0
		if r.size.x > 0.0:
			seen += 1.0 / 60.0
			biggest = maxf(biggest, r.size.y)
			if float(hud.shown_total) > 1.0:
				early += 1
			if int((hud._piece("paid") as Piece).key[1]) >= 5:
				ticks += 1
		elif first < 0.0 and float(hud.shown_total) >= v - 0.5:
			first = t
	check(seen >= 1.0 and seen <= 1.6, "it stands and flies for %.2f s" % seen)
	check(biggest >= 120.0, "as large as %.0f" % biggest)
	check(ticks >= 25, "with a tick for %.2f s" % (ticks / 60.0))
	check(early == 0, "and the total waits for it: %d" % early)
	check(first > 0.0 and first < seen + 0.45, "then it has it: after %.2f s" % first)
	# where it flies: from where the sum stood to the total, and nothing else is drawn for it
	s.score.feed.clear()
	for g in [5, 4]:
		_grind(s, g)
	await _go(s, 4)
	s.score.bank()
	await _go(s, 50)
	var n := Piece.draws
	var from := hud.paid_rect()
	await _go(s, 12)
	var to := hud.paid_rect()
	check(to.position.y < from.position.y - 80.0 and absf(to.position.x - from.position.x) < 4.0, "it goes up to the total: %s %s" % [str(from), str(to)])
	info["drawn"] = Piece.draws - n
	check(Piece.draws - n <= 12 * 2, "nothing else is drawn for it: %d" % (Piece.draws - n))


## Two in a row, one that is new while the first still stands, the end of a run: nothing is lost on the way.
func test_every_sum_arrives() -> void:
	var s := await _session()
	for k in 3:
		for g in [3 + k, 1]:
			_grind(s, g)
		await _go(s, 4)
		s.score.bank()
		await _go(s, 12)
	await _go(s, 150)
	check(absf(hud.shown_total - s.score.total) < 0.5 and hud.paying.is_empty(), "the total is the total: %.0f of %d" % [hud.shown_total, s.score.total])
	hud.clear()
	check(hud.shown_total == 0.0 and hud.paying.is_empty(), "begun anew")


## What is new waits until it has gone by, and not for long.
func test_what_is_new_waits_for_it() -> void:
	var s := await _session()
	for g in [3, 1]:
		_grind(s, g)
	await _go(s, 4)
	s.score.bank()
	await _go(s, 6)
	_grind(s, 2)
	var hidden := 0
	for i in 70:
		await _go(s, 1)
		if hud.paid_rect().size.x > 0.0 and (hud._piece("number") as Piece).visible and (hud._piece("number") as Piece).modulate.a > 0.05 and hud._piece("number").key != null:
			var a := hud.paid_rect()
			check(not a.grow(-4.0).intersects(hud._number_rect().grow(-4.0)), "picture %d: the old sum and the new one lie on each other" % i)
		hidden += int(hud.flies())
	check(hidden > 10 and hidden < 40, "it flies for %.2f s" % (hidden / 60.0))
	await _go(s, 4)
	check((hud._piece("number") as Piece).modulate.a > 0.9, "then the new one is there")


func test_being_lost_is_seen() -> void:
	var s := await _session()
	for g in [3, 1, 2]:
		_grind(s, g)
	await _go(s, 6)
	var was := int(hud.shown_line().value)
	s.sim._bail("Landed sideways")
	s.sim.stay_down = true
	await _go(s, 20)
	var w := await _written()
	var v := _of(w, Ink.commas(was))
	check(not v.is_empty() and _high(v) >= 80.0 and (v[4] as Color).r > (v[4] as Color).b * 1.3, "what it was worth, in red and large: %s" % str(v))
	check(not _of(w, "lost").is_empty() and _high(_of(w, "lost")) >= 30.0, "and it says lost: %s" % str(w.map(func(x): return x[0])))
	check(not _of(w, "Landed sideways").is_empty() and _high(_of(w, "Landed sideways")) >= 30.0, "and why: %s" % str(_of(w, "Landed sideways")))
	check(hud.paying.is_empty() and hud.shown_total == 0.0, "nothing is paid")
	await _go(s, 60)
	check(not _of(await _written(), "lost").is_empty(), "more than a second later it still is there")
	# wherever he lies
	for him: Rect2 in [Rect2(60, 560, 520, 500), Rect2(1350, 560, 520, 500)]:
		hud.clear()
		hud.him_for_test = him
		s.place_at({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0})
		for g in [3, 1, 2]:
			_grind(s, g)
		await _go(s, 6)
		s.sim._bail("Landed sideways")
		s.sim.stay_down = true
		await _go(s, 40)
		w = await _written()
		var l := _of(w, "lost")
		check(not l.is_empty() and not (l[1] as Rect2).intersects(him), "he at %s: it says lost, beside him: %s" % [str(him), str(l)])
		check(not _of(w, "Landed sideways").is_empty() and not (_of(w, "Landed sideways")[1] as Rect2).intersects(him), "and why: %s" % str(_of(w, "Landed sideways")))


# ---- no word on another, in any state ----------------------------------------------------------------

## Everything the display can show at once, put together by chance, with him where he can be: no word lies on another, or on him, or outside.
func test_no_word_lies_on_another_in_any_state() -> void:
	var s := await _session()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261127
	var c := Coach.new()
	c.begin()
	var rd := Radio.new()
	holder.add_child(rd)
	rd.now = {"title": "Orbiting A Distant Planet", "artist": "Quantum Jazz"}
	rd.role = "run"
	var why := ["Landed sideways", "Looped out of the manual", "Came down on the stairs", "Hung up", "Clipped the edge of the planter"]
	var miss := []
	for k: String in ["low", "wide", "angle", "late", "early", "fast", "slow"]:
		miss.append(LineScore.missed_words(k, ["ledge", "rail", "coping", "kerb"][rng.randi() % 4]))
	var states := 0
	var pairs := 0
	var bad := {}
	for round_ in 130:
		hud.clear()
		hud._right = {}
		hud._dim = {}
		hud.size = SIZES[rng.randi() % SIZES.size()]
		var W := hud.size.x
		var H := hud.size.y
		hud.practice = rng.randf() < 0.5
		hud.show_clock = not hud.practice
		hud.best = 123456 if rng.randf() < 0.5 else 0
		s.begin({"pos": [0.6, 0.0, 12.0], "dir": [0, 0, -1], "speed": 4.0}, 1.0e9 if hud.practice else 120.0)
		s.listening = false
		hud.keys = []
		hud.extra = []
		if hud.practice and rng.randf() < 0.7:
			hud.keys = [[["Space"], "straight back on"], [["R"], "back to the start"], [["H"], "hide this list"]] if rng.randf() < 0.5 else \
				[[["Space"], "hold: crouch"], [["J"], "pop with a flip"], [["L"], "hold: manual"], [["Q", "E"], "hold: slide. Tap: turn round"], [["Shift"], "push harder"], [["F"], "marker here"], [["R"], "back to the start"], [["H"], "skip the lesson"]]
		if hud.practice and rng.randf() < 0.7:
			hud.extra = [["Speed", "5.1 m/s"], ["Pop", "100 %, held 0.51 s, went by itself"], ["Flip", "Frontside Shove-It, caught 0.19 s before the ground"], ["Landing", "clean, fakie"]].slice(0, 1 + rng.randi() % 4)
		# he: in the middle, at the left, at the right, close
		var him: Rect2 = [Rect2(W * 0.44, 360, 240, 520), Rect2(60, H - 560, 420, 540), Rect2(W - 480, H - 560, 420, 540), Rect2(W * 0.30, 200, 700, 860), Rect2(W * 0.44, 20, 260, 400)][rng.randi() % 5]
		hud.him_for_test = him
		hud.signs_for_test = []
		hud.coach = null
		hud.radio = rd if rng.randf() < 0.4 else null
		rd.changed = 1.5
		var lesson := rng.randf() < 0.5
		if lesson:
			c.forget()
			c.begin()
			hud.coach = c
			c.a = 1.0
			var l: Array = Coach.LESSONS[rng.randi() % Coach.LESSONS.size()]
			c.asking = l[0]
			c.text = Coach.words(l[2], rng.randf() < 0.3)
			c.note = "H skips it"
			c._on = true
			c._t = 0.0
		if rng.randf() < 0.5:
			hud.notice(["Headwall Drop over the long way round", "Forebay Basin", "Camera: High"][rng.randi() % 3], ["new", "Three of the basin's walls in one line", ""][rng.randi() % 3], 3.0)
		var line := rng.randi() % 5        # 0 none, 1 open, 2 being paid, 3 lost, 4 ended by a knock
		if line > 0:
			for i in 1 + rng.randi() % 4:
				_grind(s, [3, 1, 2, 6, 5][i], 2.0 + i)
			if rng.randf() < 0.5:
				_trick(s, "Switch Frontside 360 Kickflip Melon to Switch Backside Crooked Grind", 1834, "3rd Crooked Grind")
			await _go(s, 3)
			if line == 2:
				s.score.bank()
			elif line == 4:
				s.score._bank("stumble", s.score.mult, "Knocked the edge of the planter")
			elif line == 3:
				s.sim._bail(why[rng.randi() % why.size()])
				s.sim.stay_down = true
		elif rng.randf() < 0.3:
			s.sim._bail(why[rng.randi() % why.size()])
			s.sim.stay_down = true
		if s.sim.state == SkaterSim.S.BAIL:
			s.sim.takeoff_kind = "pop"
			if hud.coach == null and rng.randf() < 0.5:
				hud.coach = c
		if rng.randf() < 0.5:
			s.score.feed.append({"k": "tell", "text": miss[rng.randi() % miss.size()]})
		# an edge within reach
		hud.reach_for_test = {} if rng.randf() < 0.6 else {"poly": 0, "s": 1.0, "takes": rng.randf() < 0.5, "hand": -1 if rng.randf() < 0.5 else 1, "own": false, "off": 0.4, "name": "Retaining Wall Ledge"}
		# a new one at once
		var again := rng.randf() < 0.3
		for k in 5:
			for i in 6 + rng.randi() % 10:
				rd.changed = minf(rd.changed, 4.0)
				await tree.process_frame
				hud.feed(s.score, s.stage)
				if hud.coach != null and s.sim.state == SkaterSim.S.BAIL:
					c.tick(1.0 / 60.0, s.sim, false)
				elif hud.coach != null:
					c.a = move_toward(c.a, 1.0 if hud.lesson_fits() else 0.0, 0.1)
				hud.tick(1.0 / 60.0)
			if again and k == 1 and s.sim.state != SkaterSim.S.BAIL:
				_grind(s, 2)
			var w := await _written()
			states += 1
			for i in w.size():
				var r: Rect2 = w[i][1]
				if not (r.position.x >= 20.0 and r.end.x <= W - 20.0 and r.position.y >= 6.0 and r.end.y <= H - 4.0):
					bad["'%s' is outside (%s of %s)" % [w[i][0], str(r), str(hud.size)]] = true
				for j in i:
					pairs += 1
					if r.grow(-2.0).intersects((w[j][1] as Rect2).grow(-2.0)):
						bad["'%s' lies on '%s'" % [w[i][0], w[j][0]]] = true
				if r.size.x > 9.0 and r.grow(-4.0).intersects(him) and float(w[i][2]) > 0.9:
					bad["'%s' lies on him (%s, %s)" % [w[i][0], str(r), str(him)]] = true
	info["states"] = states
	info["pairs"] = pairs
	for b: String in bad:
		check(false, b)
	check(states > 500 and pairs > 10000, "there was something to look at: %d states, %d pairs" % [states, pairs])
