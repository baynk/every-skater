extends TestCase
## Why a line does not land with hands that are off (why.gd): of all the presses that were moved in a play that did not land, the one that did it,
## and by how much it may be off.

const P3 := preload("res://tests/prove/cases/p3_lines.gd")
const Lines := preload("res://tests/prove/lib/lines.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")
const Why := preload("res://tests/prove/lib/why.gd")
const Repro := preload("res://tests/prove/repro.gd")

var lot := P3.new()


func _world():
	lot.tree = tree
	lot.holder = holder
	return await lot._world(lot._lot())


## The dice are thrown for every press in the same order as they are when a whole line is shaken: the same seed is the same play.
func test_the_same_dice_move_the_same_presses() -> void:
	var t := PackedByteArray()
	for k in 400:
		var bits := 0
		bits |= 1 if k % 90 in range(20, 50) else 0
		bits |= 2 if k % 110 in range(60, 75) else 0
		bits |= 8 if k > 370 else 0
		bits |= 64 if k % 70 < 30 else 0
		t.append_array(PackedByteArray([128 + (k % 7) * 9, 128 - (k % 5) * 11, bits]))
	for from: int in [0, 100]:
		for seed_ in 5:
			var r1 := RandomNumberGenerator.new()
			r1.seed = seed_
			var r2 := RandomNumberGenerator.new()
			r2.seed = seed_
			for n in 3:
				var a := Jitter.move_presses(t, r1, 12, from)
				var by := Why.draw(t, r2, 12, from)
				var b := Why.moved(t, by, from)
				check(a == b, "seed %d, from %d, the %d. time: the same tape" % [seed_, from, n + 1])
	var none := PackedInt32Array()
	none.resize(Why.edges_of(t).size())
	check(Why.moved(t, none, 0) == t, "nothing moved is the tape")


## A skater who locks only when LOCK went down between 0.06 and 0.09 s before he touches: LOCK is told, and how little room there is.
func test_the_press_that_did_it_is_told() -> void:
	var w = await _world()
	var ln := Lines.new()
	ln.setup(w, 13, P3.Picky.new())
	ln.early = 0.075
	ln.explore(2500)
	var tr: Array = ln.singles("grind", 4)
	check(tr.size() > 0, "somebody gets on")
	var n := 0
	var lock := 0
	var of_lock: Array = []
	var other := {}
	for l: Dictionary in tr:
		var at: Dictionary = ln.start_of(l)
		var tape: PackedByteArray = ln.tape_of(l)
		var j := Jitter.new()
		j.setup(w, P3.Picky.new())
		j.line_of([int(ln.nodes[int(l.node)].last)])
		var y := Why.new()
		y.setup(j, at, tape)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for k in 8:
			var by := Why.draw(tape, rng, Jitter.MOST, j.begin_at)
			# (from the last moment before the first moved press it is what it is from the beginning)
			var whole: Dictionary = j._play(at, Why.moved(tape, by, j.begin_at), Jitter.SIGHT)
			check(bool(y.play(by, Jitter.SIGHT).line) == bool(whole.line), "the same from there on as from the beginning: %s" % whole.line)
			var c: Dictionary = y.cause(by, Jitter.SIGHT)
			check(c.is_empty() == bool(whole.line), "a cause for what does not land, none for what does")
			if c.is_empty():
				continue
			n += 1
			check(c.guilty.size() >= 1 and int(c.trick) < j.truth.size() and String(c.what) != "", "%s" % [c])
			var only: Dictionary = c.guilty[0]
			if c.guilty.size() == 1 and only.press == "LOCK down":
				lock += 1
				of_lock.append(only.room)
				check(absi(int(only.room)) < absi(int(only.by)) and int(only.room) * int(only.by) >= 0, "it lands with less of it: %s" % only)
				var d := PackedInt32Array()
				d.resize(by.size())
				d[only.i] = only.room
				check(y.play(d, Jitter.SIGHT).line, "by so much it lands: %s" % only)
				d[only.i] = int(only.room) + signi(int(only.by))
				check(not y.play(d, Jitter.SIGHT).line, "by one tick more it does not: %s" % only)
			else:
				other[str(c.guilty.map(func(q): return q.press))] = int(other.get(str(c.guilty.map(func(q): return q.press)), 0)) + 1
	info["plays, of LOCK, its room (ticks), others"] = [n, lock, of_lock, other]
	check(n > 5, "there are plays that do not land: %d" % n)
	check(lock > n / 2, "most of them are LOCK's: %d of %d, others %s" % [lock, n, other])
	check(of_lock.all(func(q): return absi(int(q)) <= 5), "a window of 0.03 s leaves no more than 0.04: %s" % [of_lock])


## Played again by its tape a row is only told by what the driver looks for: what the program judges that found it (a lean that did not come, pulled, moved aside, an angle) is not "no more"
## because the driver did not say it (Nov 28: play read "0 of 18" of the hubbas, which all still fail).
func test_what_is_not_judged_here_is_not_told_to_be_gone() -> void:
	for q: String in ["through legs", "through drawn board", "graze board", "tree's top: through body", "stopped", "jump", "swallowed lip", "turned at once", "held up", "hang", "lock unasked", "went up a kerb"]:
		check(Repro.judged(q), "the driver looks for it: %s" % q)
	for q: String in ["a lean that was asked for did not come", "pulled in from a distance", "pulled sideways in flight", "moved aside over 0.12 m", "drawn aside over 0.12 m", "leaned further than a lean goes", "lock angle over 50", "lock height over 0.12 m", "locked from further than its wood reaches", "not locked: landed on plaza/Guide Wall", "ground: landed on plaza/Headworks plaza", "dropped in the middle", "stuck"]:
		check(not Repro.judged(q), "only its own program does: %s" % q)
