extends TestCase
## Hands that go through the game's help before the simulation gets them (Session.step: Controls -> AimHelp -> tape -> simulation), as a player's always do.
## A line is what the simulation did: it is put on record without it. Only the plays with presses that are off go through it. What is asked of them is the same.

const P3 := preload("res://tests/prove/cases/p3_lines.gd")
const Lines := preload("res://tests/prove/lib/lines.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")

var lot := P3.new()


## A help that does nothing ...
class Idle extends RefCounted:
	var asked := 0

	func setup(_s: SkaterSim) -> void:
		pass

	func step(_i: SimInput) -> void:
		asked += 1


## ... and one that, with L down, holds the stick over, and after the twentieth tick of it lets POP go. (What it counts has to be as it was when a run is gone back to.)
class Leaner extends RefCounted:
	var n := 0
	var seen: Array = []

	func setup(_s: SkaterSim) -> void:
		pass

	func step(i: SimInput) -> void:
		if not i.lock:
			n = 0
			return
		n += 1
		if n % 5 == 0:
			seen.append(n)
		i.x = 1.0
		if seen.size() > 4:
			i.pop = false


func _world():
	lot.tree = tree
	lot.holder = holder
	return await lot._world(lot._lot())


func _rig(w, help: Script = null):
	var r := Rig.new()
	r.setup(w)
	r.help_script = help
	return r


func _drive(r, t: PackedByteArray, from := 0, to := -1) -> Array:
	var said: Array = []
	for k in range(from, t.size() / 3 if to < 0 else to):
		r.inp.x = (t[k * 3] - 128) / 100.0
		r.inp.y = (t[k * 3 + 1] - 128) / 100.0
		r.inp.set_bits(t[k * 3 + 2])
		r.step()
		said.append(r.state_text())
	return said


## A tape of somebody who jumps about. `locks`: with L now and then.
func _jumps(n: int, locks: bool) -> PackedByteArray:
	var t := PackedByteArray()
	for k in n:
		var bits := 0
		bits |= 1 if k % 160 in range(40, 80) else 0
		bits |= 2 if k % 320 in range(84, 92) else 0
		bits |= 64 if k % 160 < 30 else 0
		if locks:
			bits |= 8 if k % 160 in range(60, 110) else 0
		t.append_array(PackedByteArray([128 + (40 if k % 400 in range(100, 180) else 0), 128 - (90 if k % 320 in range(82, 94) else 0), bits]))
	return t


func test_without_L_it_is_the_same_run() -> void:
	var w = await _world()
	var at: Dictionary = w.meta.spawns[0]
	var t := _jumps(900, false)
	var helps := [Idle, Leaner]
	if Rig.game_help() != null:
		helps.append(Rig.game_help())
	info["the game's own help is here"] = Rig.game_help() != null
	for h: Script in helps:
		var a = _rig(w)
		a.begin(at, 120.0)
		var b = _rig(w, h)
		b.begin(at, 120.0)
		check(b.help != null and a.help == null, "one has it, one has not")
		check(_drive(a, t) == _drive(b, t), "the same to the tick")
		check(a.tape == b.tape and b.helped == 0, "the same tape, and nothing given: %d" % b.helped)


func test_what_it_gives_is_what_the_simulation_gets_and_the_tape_keeps() -> void:
	var w = await _world()
	var at: Dictionary = w.meta.spawns[0]
	var t := _jumps(900, true)
	var b = _rig(w, Leaner)
	b.begin(at, 120.0)
	var said := _drive(b, t)
	check(b.helped > 100, "it has given something: %d" % b.helped)
	check(b.inp.x == (t[-3] - 128) / 100.0, "the hands are as they were: %s" % b.inp.x)
	check(b.tape != t, "what the tape keeps is what was given")
	var c = _rig(w)
	c.begin(at, 120.0)
	check(_drive(c, b.tape) == said, "played again without it: the same run")
	for k in 900:
		var on := t[k * 3 + 2] & 8 != 0
		if not on and (b.tape[k * 3] != t[k * 3] or b.tape[k * 3 + 2] != t[k * 3 + 2]):
			check(false, "without L nothing is changed: tick %d" % k)
			break


func test_a_run_that_is_gone_back_to_goes_on_with_the_help_as_it_was() -> void:
	var w = await _world()
	var at: Dictionary = w.meta.spawns[0]
	var t := _jumps(700, true)
	for h: Script in [Leaner] + ([Rig.game_help()] if Rig.game_help() != null else []):
		var b = _rig(w, h)
		b.begin(at, 120.0)
		for q: int in [70, 73, 231, 395]:
			b.begin(at, 120.0)
			_drive(b, t, 0, q)
			var s: Dictionary = b.save()
			var on := _drive(b, t, q)
			var tape: PackedByteArray = b.tape.duplicate()
			_drive(b, t, 0, 100)
			b.restore(s)
			check(_drive(b, t, q) == on and b.tape == tape, "from tick %d: the same" % q)
			# (another rig without it, from the same save: as it would be for hands that have none)
			var a = _rig(w)
			a.begin(at, 120.0)
			a.restore(s)
			check(a.help == null, "and who has none gets none")
		# every run begins with a fresh one
		b.begin(at, 120.0)
		var x := _drive(b, t)
		b.begin(at, 120.0)
		check(_drive(b, t) == x, "begun again: the same")


## The line is on record as the simulation skated it; only the plays have the help; with none the numbers are those of before.
func test_a_line_is_shaken_with_the_help_and_without() -> void:
	var w = await _world()
	var ln := Lines.new()
	ln.setup(w, 13)
	ln.explore(2500)
	var tr: Array = ln.singles("grind", 3)
	check(tr.size() > 0, "somebody gets on")
	for l: Dictionary in tr:
		var at: Dictionary = ln.start_of(l)
		var tape: PackedByteArray = ln.tape_of(l)
		var got: Array = []
		for h in [null, Idle, Leaner]:
			var j := Jitter.new()
			j.setup(w)
			j.line_of([int(ln.nodes[int(l.node)].last)])
			j.help_script = h
			var r: Dictionary = j.shake(l, at, tape, 6, 5, Jitter.MOST, [Jitter.STEERED, Jitter.SIGHT], [])
			got.append([j.truth.duplicate(), j.path.duplicate(), r])
			check(j.rig.help_script == null and j.rig.help == null, "afterwards it has none")
			check(j.gave == 0 if h != Leaner else j.gave > 0, "ticks in which it gave something: %d" % j.gave)
		check(got[0][0] == got[1][0] and got[0][0] == got[2][0] and got[0][1] == got[2][1], "the same line on record: %s" % [got[2][0]])
		check(JSON.stringify(got[0][2]) == JSON.stringify(got[1][2]), "a help that does nothing: the same numbers")
		check(JSON.stringify(got[0][2]) != JSON.stringify(got[2][2]), "one that does something: others")


## The game's own, where it is: somebody who holds L and jumps beside a ledge without leaning gets on it oftener than without.
func test_the_games_own_help_helps() -> void:
	var w = await _world()
	var of := Rig.game_help()
	info["here"] = of != null
	if of == null:
		check(not ResourceLoader.exists(Rig.HELP), "it is not in this tree yet (%s)" % Rig.HELP)
		return
	var on := {true: 0, false: 0}
	var n := 0
	for e: EdgeSet.Poly in w.edges.polys:
		if e.kind == "coping" or e.pts.size() < 2 or e.bar() or e.cum[-1] < 2.0:
			continue
		var a := e.pts[0]
		var b := e.pts[e.pts.size() - 1]
		var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var out := e.out_at(e.cum[-1] * 0.5)
		if out == Vector3.ZERO or a.y > 0.6 or a.y < 0.15:
			continue
		for beside: float in [0.3, 0.5, 0.7]:
			var from := Vector3(a.x, 0.0, a.z) + Vector3(out.x, 0, out.z).normalized() * beside - d * 4.0
			n += 1
			for h: bool in [false, true]:
				var r = _rig(w, of if h else null)
				r.begin({"pos": [from.x, 0.0, from.z], "dir": [d.x, 0.0, d.z], "speed": 5.5, "spawn": -1, "name": "", "vars": {}}, 120.0)
				var locked := false
				for k in 220:
					r.inp.clear()
					r.inp.pop = k >= 30 and k < 72
					r.inp.lock = k >= 50 and k < 150
					r.step()
					for x: Dictionary in r.events:
						locked = locked or x.e == "lock"
				on[h] += int(locked)
	info["tries, on the edge without, with"] = [n, on[false], on[true]]
	check(n > 0 and on[true] > on[false], "%s of %d" % [on, n])


## A try of mine (lib/flick_try.gd): a flick in the last tenth before the ground is for the jump after the landing.
func test_a_flick_just_before_the_ground_is_kept_for_the_next_jump() -> void:
	var w = await _world()
	var Try := load("res://tests/prove/lib/flick_try.gd")
	var at: Dictionary = w.meta.spawns[0]
	var down := 0
	var a = _rig(w)
	a.begin(at, 120.0)
	for k in 400:
		a.inp.clear()
		a.inp.pop = k >= 20 and k < 60
		a.step()
		for e: Dictionary in a.events:
			if e.e == "land" and down == 0 and k > 60:
				down = k
	check(down > 60, "he lands: %d" % down)
	var got := {}
	for before: int in [-4, 2, 6, 10]:
		for h in [null, Try]:
			var r = _rig(w, h)
			r.begin(at, 120.0)
			var said: Array = []
			for k in 400:
				r.inp.clear()
				r.inp.pop = k >= 20 and k < 60
				r.inp.flip = k >= down - before and k < down - before + 5
				r.step()
				for e: Dictionary in r.events:
					if e.e in ["flip", "bail", "catch"]:
						said.append(e.e)
			got["%d ticks before, %s" % [before, "kept" if h != null else "as it is"]] = " ".join(said)
	info["a flick so long before the landing"] = got
	for before: int in [2, 6, 10]:
		check(String(got["%d ticks before, kept" % before]).begins_with("flip catch"), "kept for the jump after it: %s" % got)
		check(not String(got["%d ticks before, as it is" % before]).begins_with("flip catch"), "as it is it is no flip: %s" % got)
	check(got["-4 ticks before, kept"] == got["-4 ticks before, as it is"], "after the landing nothing is another: %s" % got)
	# no flick in that tenth: the same run
	var t := _jumps(900, true)
	var b = _rig(w)
	b.begin(at, 120.0)
	var c = _rig(w, Try)
	c.begin(at, 120.0)
	var x := _drive(b, t)
	var y := _drive(c, t)
	check(c.helped > 0 or x == y, "nothing kept: the same run")


## A try of mine (lib/lock_try.gd): LOCK let go of on an edge up to a tenth of a second before the pop is held at it: he goes up along the edge, as if it had been held.
func test_LOCK_let_go_of_on_an_edge_a_moment_before_the_pop_is_held_at_it() -> void:
	var w = await _world()
	var Try := load("res://tests/prove/lib/lock_try.gd")
	var ln := Lines.new()
	ln.setup(w, 13)
	ln.explore(2500)
	var n := 0
	var got := {}
	for l: Dictionary in ln.singles("grind", 6):
		var at: Dictionary = ln.start_of(l)
		var tape: PackedByteArray = ln.tape_of(l)
		# where he locks, and how long that grind goes on
		var r = _rig(w)
		r.begin(at, 120.0)
		var lock := -1
		for k in tape.size() / 3:
			r.inp.x = (tape[k * 3] - 128) / 100.0
			r.inp.y = (tape[k * 3 + 1] - 128) / 100.0
			r.inp.set_bits(tape[k * 3 + 2])
			r.step()
			for e: Dictionary in r.events:
				if e.e == "lock" and lock < 0:
					lock = k
			if lock >= 0:
				break
		if lock < 0:
			continue
		n += 1
		for up: int in [0, 4, 10, 30]:                 # LOCK let go of so many ticks before FLIP (0: held)
			for h in [null, Try]:
				var q = _rig(w, h)
				q.begin(at, 120.0)
				var said: Array = []
				for k in lock + 140:
					q.inp.clear()
					if k <= lock:
						q.inp.x = (tape[k * 3] - 128) / 100.0
						q.inp.y = (tape[k * 3 + 1] - 128) / 100.0
						q.inp.set_bits(tape[k * 3 + 2])
					else:
						q.inp.lock = k < lock + 40 - up if up > 0 else k < lock + 41
						q.inp.flip = k >= lock + 40 and k < lock + 44
					q.step()
					for e: Dictionary in q.events:
						if k > lock and e.e in ["grind_end", "pop"]:
							said.append([e.e, k - lock])
							if e.e == "pop":
								said.append(Vector3(q.sim.vel.x, 0, q.sim.vel.z).snapped(Vector3.ONE * 0.01))
				got.get_or_add("%d%s" % [up, " kept" if h != null else ""], []).append(str(said))
	info["grinds"] = n
	check(n > 0, "somebody grinds")
	for up: int in [4, 10]:
		check(got["%d kept" % up] == got["0"], "let go %d ticks before: as held: %s instead of %s" % [up, got["%d kept" % up].slice(0, 2), got["0"].slice(0, 2)])
		check(got["%d" % up] != got["0"], "without it: off to the side: %s" % [got["%d" % up].slice(0, 2)])
	check(got["30 kept"] == got["30"], "a quarter of a second before: the hands'")
	check(got["0 kept"] == got["0"], "held: nothing another")
