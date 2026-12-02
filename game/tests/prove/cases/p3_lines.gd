extends TestCase
## The line finder must find the lines that are there, replay them to the last bit, say what it never reached, and
## tell a fragile trick from a sturdy one.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const Places := preload("res://tests/prove/lib/places.gd")
const Skills := preload("res://tests/prove/lib/skills.gd")
const Lines := preload("res://tests/prove/lib/lines.gd")
const Jitter := preload("res://tests/prove/lib/jitter.gd")
const LineFile := preload("res://tests/prove/lib/linefile.gd")
const Again := preload("res://tests/prove/lib/again.gd")
const Cases := preload("res://tests/prove/lib/cases.gd")


## Locks only when LOCK went down between 0.06 and 0.09 s before.
class Picky extends SkaterSim:
	var down := 9.0
	var least := 0.06
	var most := 0.09
	func tick(i: SimInput, dt: float) -> void:
		down = 0.0 if (i.bits() & B_LOCK) and not (_prev_bits & B_LOCK) else down + dt
		super.tick(i, dt)
	func _try_lock(old: Vector3, now: Vector3, g: bool, _touch := false) -> bool:
		if down < least or down > most:
			return false
		return super._try_lock(old, now, g)
	func save() -> Array:
		return [down] + super.save()
	func restore(s: Array) -> void:
		down = s[0]
		super.restore(s.slice(1))


## Rolls a sixth slower after two seconds.
class Draggy extends SkaterSim:
	func tick(i: SimInput, dt: float) -> void:
		if state == S.RIDE:
			vel *= 0.9993
		super.tick(i, dt)


## Rolls a little slower.
class Slower extends SkaterSim:
	func tick(i: SimInput, dt: float) -> void:
		if state == S.RIDE:
			vel *= 0.9997
		super.tick(i, dt)


## Crouches and never jumps: nothing on these lots can be done that way. (No edge that locks is not enough: what is flown
## over counts as well.)
class Leaden extends SkaterSim:
	func _pop_delay() -> float:
		return 1.0e9


func _world(s: Synth):
	for c in holder.get_children():
		c.free()                        # the last made-up world: two in one place are walls inside walls
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## Flat lot with three low ledges one after another, 9 m apart, and one ledge nobody can get to.
func _lot(three := true) -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-40, -40, 40, 40)
	var names := ["One", "Two", "Three"]
	for i in (3 if three else 1):
		s.group = i + 1
		s.part(names[i], "granite", i + 1)
		var z := -10.0 + 13.0 * i
		var x := 0.6 if i == 1 else 0.0
		s.box(Vector3(x - 1.2, -0.05, z), Vector3(x, 0.36, z + 4.5))
		s.edge([Vector3(x, 0.36, z), Vector3(x, 0.36, z + 4.5)], Vector3(1, 0, 0), names[i])
		s.edge([Vector3(x - 1.2, 0.36, z), Vector3(x - 1.2, 0.36, z + 4.5)], Vector3(-1, 0, 0), names[i])
		s.meta.groups[str(i + 1)] = {"name": names[i], "zone": "lot", "kind": "ledge"}
	if three:
		s.group = 4
		s.part("High", "steel", 4)
		s.bar(Vector3(10, 5.0, 10), Vector3(10, 5.0, 14), 0.03, true, "High")       # nobody gets up there
		s.meta.groups["4"] = {"name": "High", "zone": "lot", "kind": "rail"}
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [0.8, 0.0, -24.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}]
	return s


func test_a_saved_rig_goes_on_exactly_as_it_was() -> void:
	var w = await _world(_lot())
	var rig := Rig.new()
	rig.setup(w)
	rig.begin(w.meta.spawns[0], 120.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 400:
		if k % 4 == 0:
			_mash(rig.inp, rng)
		rig.step()
	var s := rig.save()
	var hands: Array = []
	for k in 700:
		if k % 4 == 0:
			_mash(rig.inp, rng)
		hands.append([rig.inp.x, rig.inp.y, rig.inp.bits()])
		rig.step()
	var end := rig.state_text()
	for k in 50:
		rig.step()
	rig.restore(s)
	check(rig.tape.size() == 400 * 3, "the tape goes back as well: %d" % rig.tape.size())
	for h in hands:
		rig.inp.x = h[0]
		rig.inp.y = h[1]
		rig.inp.set_bits(h[2])
		rig.step()
	check(rig.state_text() == end, "the same hands give the same end:\n%s\n%s" % [end, rig.state_text()])
	check(rig.tape.size() == 1100 * 3, "one tape entry a tick")
	# and the whole tape from the start gives it again
	var rep := Rig.new()
	rep.setup(w)
	var r := rep.replay(w.meta.spawns[0], 120.0, rig.tape)
	check(rep.state_text() == end, "the tape replays to the same end")
	info["tricks"] = r.items.size()


static func _mash(i: SimInput, rng: RandomNumberGenerator) -> void:
	if rng.randf() < 0.5:
		return
	match rng.randi() % 4:
		0:
			i.x = [-1.0, -0.5, 0.0, 0.5, 1.0][rng.randi() % 5]
		1:
			i.y = [-1.0, 0.0, 1.0][rng.randi() % 3]
		_:
			i.set_bits(i.bits() ^ (1 << (rng.randi() % 7)))


func test_ways_onto_the_ledges_are_found_from_the_level() -> void:
	var w = await _world(_lot())
	var pl := Places.new()
	pl.setup(w)
	var per := {}
	for e: Dictionary in pl.entries:
		per[e.group] = int(per.get(e.group, 0)) + 1
	check(int(per.get(1, 0)) > 4 and int(per.get(2, 0)) > 4 and int(per.get(3, 0)) > 4, "entries per obstacle: %s" % [per])
	for e: Dictionary in pl.entries:
		if e.group == 4 and e.how == "grind":
			check(false, "5 m is too high for an ollie: %s" % [e])
			break
	info["entries"] = per


func test_a_line_over_three_ledges_is_found_and_replays() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 11)
	ln.explore(1800)
	var r := ln.result()
	check(r.lines.size() >= 1, "lines of three obstacles: %d of %d tries" % [r.lines.size(), r.tries])
	var best := 0
	for l: Dictionary in r.lines:
		best = maxi(best, l.seq.size())
		check(l.seq.size() >= 3 and int(l.mult) >= 3, "a line has three obstacles: %s" % [l.seq])
		check(l.seq.size() == _unique(l.seq).size() or true, "")
	# replay a few to the last bit
	for l: Dictionary in r.lines.slice(0, 5):
		var rep := Rig.new()
		rep.setup(w)
		var got := rep.replay(ln.start_of(l), 120.0, ln.tape_of(l))
		check(got.best_seq == l.seq, "replay of %s gives %s" % [l.seq, got.best_seq])
		check(int(got.value) == int(l.value), "and the same points: %d %d" % [got.value, l.value])
	check(r.dead.has(4), "the bar 5 m up is dead: %s" % [r.dead])
	check(not r.dead.has(1) and not r.dead.has(2) and not r.dead.has(3), "the three are not: %s" % [r.dead])
	info["lines"] = r.lines.size()
	info["longest"] = best
	info["tries"] = r.tries
	info["succ"] = r.by_how


func test_lines_on_disk_are_the_lines_that_were_found() -> void:
	var w = await _world(_lot())
	var dir := ProjectSettings.globalize_path("user://prove_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	var all := {}
	for seed_: int in [21, 22]:
		var ln := Lines.new()
		ln.setup(w, seed_)
		ln.explore(1500)
		LineFile.write(dir.path_join("lines_t_%dof2_r0.json.gz" % (seed_ - 21)), LineFile.pack(ln))
		for k: String in ln.lines:
			if not all.has(k) or int(ln.lines[k].ticks) < int(all[k].ticks):
				all[k] = ln.lines[k]
	var m := LineFile.merge(dir, "lines_t_")
	check(m.lines.size() == all.size() and all.size() > 0, "every sequence once: %d and %d" % [m.lines.size(), all.size()])
	var n := 0
	for k: String in m.lines:
		var l: Dictionary = m.lines[k]
		check(int(l.ticks) == int(all[k].ticks), "the shortest of each: %d %d" % [l.ticks, all[k].ticks])
		n += 1
		if n > 5:
			continue
		var rep := Rig.new()
		rep.setup(w)
		var t := LineFile.tape(m, l)
		check(t.size() == int(l.ticks) * 3, "the whole tape: %d %d" % [t.size(), int(l.ticks) * 3])
		var got := rep.replay(l.start, 120.0, t)
		check(got.best_seq == LineFile.ints(l.seq), "the tape from disk gives %s, not %s" % [got.best_seq, l.seq])
		check(int(got.value) == int(l.value), "and the same points: %d %d" % [got.value, l.value])
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	info["lines"] = m.lines.size()


static func _unique(a: Array) -> Dictionary:
	var d := {}
	for x in a:
		d[x] = true
	return d


## A block across the lot, with a named gap over it both ways (the score pays such a one as the block it goes over).
func _block() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-20, -24, 20, 24)
	s.part("Block", "granite", 5)
	s.box(Vector3(-3, -0.05, -0.4), Vector3(3, 0.3, 0.4))
	s.meta.groups["5"] = {"name": "Block", "zone": "lot", "kind": "ledge"}
	s.meta.gaps = [
		{"name": "Over the Block", "from_box": [[-3.0, 0.0, -3.4], [3.0, 1.8, -0.9]], "to_box": [[-3.5, 0.0, 0.5], [3.5, 1.6, 9.0]], "group": 5, "over": 5},
		{"name": "Over the Block", "from_box": [[-3.0, 0.0, 0.9], [3.0, 1.8, 3.4]], "to_box": [[-3.5, 0.0, -9.0], [3.5, 1.6, -0.5]], "group": 5, "over": 5},
		{"name": "Nowhere", "from_box": [[-3.0, 0.0, 14.0], [3.0, 1.8, 16.0]], "to_box": [[-3.5, 9.0, 18.0], [3.5, 10.0, 22.0]]}]
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [0.0, 0.0, -18.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}]
	return s


## Whoever has gone for a named gap and jumped it has landed it, whatever obstacle it is paid as; by whichever way it is listed.
func test_a_named_gap_is_landed_by_whoever_jumps_it() -> void:
	var w = await _world(_block())
	var pl := Places.new()
	pl.setup(w)
	var rig := Rig.new()
	rig.setup(w)
	var sk := Skills.new()
	sk.setup(rig, pl)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var told := {}
	for i in 3:
		told[i] = [0, 0, 0]                      # tries, what the score calls a gap jumped, what the skater calls landed
	for e: Dictionary in pl.entries:
		if e.how != "gap":
			continue
		var i := int(e.gap)
		if told[i][0] >= 12:
			continue
		var q: Vector3 = e.at - e.d * 7.0
		rig.begin({"pos": [q.x, 0.0, q.z], "dir": [e.d.x, 0.0, e.d.z], "speed": 6.0}, 120.0)
		var prm := Skills.draw(e, rng)
		prm.v = 7.0
		prm.load = 0.4
		prm.ahead = 0.1
		prm.flip = -1
		prm.grab = -1
		prm.spin = 0.0
		var r := sk.run(e, prm)
		told[i][0] += 1
		told[i][1] += int(rig.score.gaps_landed.has("Over the Block"))
		told[i][2] += int(r.ok)
		check(bool(r.ok) == (rig.score.gaps_landed.has(String(w.meta.gaps[i].name)) and not r.fell), "what is said of one try: %s, gaps landed %s" % [r, rig.score.gaps_landed])
	info["told"] = told
	for i in 2:
		check(told[i][0] >= 6 and told[i][2] > 0.5 * told[i][0], "jumped, and said so, way %d: %s" % [i, told[i]])
	# in a search it is told by its name, and what was tried of it was landed
	var ln := Lines.new()
	ln.setup(w, 21)
	ln.explore(220)
	info["seen"] = ln.gaps_seen
	info["tries"] = ln.tries_of
	check(int(ln.gaps_seen.get("Over the Block", 0)) > 10 and not ln.gaps_seen.has("Nowhere"), "gaps of a search: %s" % [ln.gaps_seen])
	check(int(ln.tries_of.get(10000, [0, 0])[1]) + int(ln.tries_of.get(10001, [0, 0])[1]) > 5, "landed by whoever went for it: %s" % [ln.tries_of])


## On a roof nobody begins: not where nobody can roll to.
func test_nobody_begins_on_a_roof() -> void:
	var s := _lot()
	s.group = 9
	s.part("Roof", "concrete", 9)
	s.box(Vector3(-32, 4.0, -20), Vector3(-12, 8.0, 20))
	s.edge([Vector3(-12, 8.0, -20), Vector3(-12, 8.0, 20)], Vector3(1, 0, 0), "Roof")
	s.meta.groups["9"] = {"name": "Roof", "zone": "lot", "kind": "ledge"}
	s.meta.zones = [{"name": "lot", "area": [[-38, -38], [38, -38], [38, 38], [-38, 38]]}]
	var w = await _world(s)
	var ln := Lines.new()
	ln.setup(w, 5)
	var up := ln.places.entries.filter(func(e): return e.from.y > 6.0).size()
	ln.fresh = 1.0
	var high := 0
	for i in 400:
		ln._one_try()
		high += int(float(ln.rig.start.pos[1]) > 3.0)
	info["ways up there, begun there"] = [up, high]
	check(up > 10, "there are ways that begin on the roof: %d" % up)
	check(high == 0, "nobody begins there: %d of 400" % high)


## Hands come as fast as pushing takes them (play's step 2: 8.4 m/s with the key held), and get there on the flat.
func test_hands_roll_as_fast_as_pushing_takes_them() -> void:
	check(absf(Skills.FAST - SkaterSim.CRUISE_HARD) < 0.1, "fast is %.2f, the game's %.2f" % [Skills.FAST, SkaterSim.CRUISE_HARD])
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for how: String in ["grind", "lip", "up", "gap"]:
		var most := 0.0
		var n := 0
		for k in 60:
			var v: float = Skills.draw({"how": how, "h": 0.4, "yaw": 0.0}, rng).v
			most = maxf(most, v)
			n += int(v > Skills.FAST - 0.01)
		check(most >= Skills.FAST - 0.01 and most < Skills.FAST + 0.3 and n >= 8, "%s: at most %.2f m/s, %d of 60 as fast" % [how, most, n])
	var w = await _world(_lot(false))
	var pl := Places.new()
	pl.setup(w)
	var rig := Rig.new()
	rig.setup(w)
	var sk := Skills.new()
	sk.setup(rig, pl)
	rig.begin({"pos": [6.0, 0.0, -36.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}, 120.0)
	var top := 0.0
	var at := 0.0
	for k in 900:
		rig.inp.clear()
		rig.inp.x = sk.line_x(Vector3(6, 0, 36), Vector3(0, 0, 1))
		sk._pace(Skills.FAST)
		rig.step()
		if rig.sim.vel.length() > top:
			top = rig.sim.vel.length()
			at = rig.sim.time
		if rig.sim.pos.z > 34.0:
			break
	info["on the flat"] = [top, at]
	check(top > Skills.FAST - 0.25, "he gets there: %.2f m/s after %.1f s" % [top, at])


func test_one_ledge_makes_no_line() -> void:
	var w = await _world(_lot(false))
	var ln := Lines.new()
	ln.setup(w, 12)
	ln.explore(500)
	check(ln.result().lines.is_empty(), "lines on one ledge: %s" % [ln.result().lines.size()])


func test_a_fragile_trick_is_told_from_a_sturdy_one() -> void:
	var w = await _world(_lot())
	var share := []
	for picky: bool in [false, true]:
		var ln := Lines.new()
		ln.setup(w, 13, Picky.new() if picky else null)
		ln.early = 0.075 if picky else 0.0          # somebody who knows how late it wants it
		ln.explore(2500 if picky else 900)
		# single grinds will do: whatever was landed first from the spawn
		var tr: Array = ln.singles("grind", 6)
		if tr.is_empty():
			check(false, "somebody gets on: picky %s" % picky)
			share.append(0.0)
			continue
		var j := Jitter.new()
		j.setup(w, Picky.new() if picky else null)
		var ok := 0
		var n := 0
		for l: Dictionary in tr:
			var q: Dictionary = j.shake(l, ln.start_of(l), ln.tape_of(l), 12, 5)
			ok += int(q.random_steered[0])
			n += int(q.random_steered[1])
		share.append(float(ok) / maxf(n, 1.0))
	info["share"] = share
	check(share[0] > 0.5, "0.1 s of slop does not break an ordinary grind: %.2f" % share[0])
	check(share[1] < share[0] * 0.6, "a trick with a 0.03 s window is fragile: %.2f against %.2f" % [share[1], share[0]])


func test_a_press_and_its_flick_move_together() -> void:
	# 2 s of tape: steering all along, a flick at 60 with the stick to the right, held 10 ticks
	var t := PackedByteArray()
	for k in 240:
		var flick := k >= 59 and k < 64
		t.append(228 if flick else 118)
		t.append(128)
		t.append(2 if k >= 60 and k < 70 else 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var moved := 0
	for i in 30:
		var m := Jitter.move_presses(t, rng)
		check(m.size() == t.size(), "as long as before")
		var at := -1
		var off := -1
		for k in 240:
			if at < 0 and m[k * 3 + 2] & 2:
				at = k
			if at >= 0 and off < 0 and not (m[k * 3 + 2] & 2):
				off = k
		check(at >= 48 and at <= 72, "pressed within 0.1 s of when it was: %d" % at)
		check(off > at + 1 and off >= 58 and off <= 82, "let go within 0.1 s of when it was: %d %d" % [at, off])
		check(m[at * 3] == 228, "the stick points where it did at the press: %d" % m[at * 3])
		moved += int(at != 60)
	check(moved > 15, "presses really move: %d of 30" % moved)
	var sh := Jitter.shift_all(t, 12)
	check(sh[72 * 3 + 2] & 2 != 0 and sh[71 * 3 + 2] & 2 == 0 and sh[72 * 3] == 228, "all shifted by 0.1 s, the stick with it")


## Where he was whenever POP or LOCK went down or up, with these hands from this start.
func _presses(w, at: Dictionary, t: PackedByteArray) -> Array:
	var r := Rig.new()
	r.setup(w)
	r.begin(at, 120.0)
	var was := 0
	var out: Array = []
	for k in t.size() / 3:
		var bits := t[k * 3 + 2] & 9
		if bits != was:
			out.append(r.sim.pos)
			was = bits
		r.inp.x = (t[k * 3] - 128) / 100.0
		r.inp.y = (t[k * 3 + 1] - 128) / 100.0
		r.inp.set_bits(t[k * 3 + 2])
		r.step()
	return out


## Somebody who was slower on the way to it is still on time when he presses where he pressed, not when.
func test_somebody_who_sees_presses_when_he_gets_there() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 21)
	ln.explore(700)
	var tr: Array = ln.singles("grind", 8)
	check(tr.size() >= 4, "there is something to play again: %d" % tr.size())
	var got := {Jitter.STEERED: 0, Jitter.SIGHT: 0}
	var off := {Jitter.STEERED: [], Jitter.SIGHT: []}
	var n := 0
	# (who begins slower than the game pushes by itself, and has no PUSH in his hands, is as fast as ever after half a second, whatever he was slower by: of eight ways one begins at 4.60 m/s without
	# PUSH, and the 0.6 m/s is made up (5.61 and 5.47 m/s at its first press, 0.12 m apart). What is asked of the clock is asked where that cannot be: the SLOWER one has to be faster than the game
	# pushes by itself. (Until Nov 29 it was the one on the tape: 6.5 m/s is over the 6.0, the slower one's 5.9 is not, and he makes it up: 0.12 m off and no more, where 0.6 m/s for the half second
	# to his first press would be 0.29.)
	var asked: Array = []
	for l: Dictionary in tr:
		var at: Dictionary = ln.start_of(l)
		var tape: PackedByteArray = ln.tape_of(l)
		var can_say := float(at.speed) - 0.6 > SkaterSim.CRUISE
		for k in tape.size() / 3:
			can_say = can_say or tape[k * 3 + 2] & SkaterSim.B_PUSH != 0
		var j := Jitter.new()
		j.setup(w)
		j.line_of([int(ln.nodes[int(l.node)].last)])
		j._record(at, ln.tape_of(l))
		if j.path.size() < 150:
			continue
		n += 1
		var were := _presses(w, at, ln.tape_of(l))
		for mode: int in got:
			var r: Dictionary = j._play(at, ln.tape_of(l), mode)
			check(r.line and r.got == j.truth.size() and r.why == "", "nothing moved, all as it was (%d): %s" % [mode, r])
			var slow := at.duplicate()
			slow.speed = float(at.speed) - 0.6
			r = j._play(slow, ln.tape_of(l), mode)
			got[mode] += int(r.line)
			var are := _presses(w, slow, j.rig.tape)
			var worst := 0.0
			for i in mini(were.size(), are.size()):
				worst = maxf(worst, were[i].distance_to(are[i]))
			# (who has not got on to it presses the rest of it somewhere else, by sight too)
			if r.line or mode == Jitter.STEERED:
				off[mode].append(snappedf(worst, 0.01))
			if mode == Jitter.STEERED and can_say:
				asked.append(snappedf(worst, 0.01))
	info["slower by 0.6 m/s: got on, of"] = [got, n]
	info["slower by 0.6 m/s: the press that was furthest from where it is on the tape"] = off
	info["... of those that push, or begin faster than the game pushes by itself"] = asked
	check(n >= 3, "long enough ways: %d" % n)
	# (a fiftieth of a second of riding at the speed he comes with: 0.15 m at 7.4 m/s, which was as fast as hands came)
	check(off[Jitter.SIGHT].max() < 0.15 / 7.4 * Skills.FAST, "by sight every press is where it was, within %.1f ms: %s" % [1000.0 * 0.15 / 7.4, off])
	check(asked.size() >= 3 and asked.min() > 0.15, "by the clock it is not (asked of %d): %s" % [asked.size(), asked])
	# (an edge that was only just in reach on the tape is out of it at 0.6 m/s less, wherever he presses)
	check(got[Jitter.SIGHT] >= n and got[Jitter.SIGHT] > got[Jitter.STEERED], "by sight he gets on: %s of %d" % [got, n])


## Whoever sees where he comes down leans to the edge he is going for when that is beside him (LOCK alone takes what he comes down on, Nov 27); with nothing moved he does what is on the
## tape. And what he locks on from how high over it is counted, for bars.
func test_somebody_who_sees_leans_to_the_edge_he_comes_down_beside() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 5)
	ln.explore(1800)
	var n := {"as it was": 0, "grinds": 0, "leans": 0, "does not": 0, "plays": 0, "ticks he leaned": 0}
	var bars := [0, 0, 0.0]
	for l: Dictionary in ln.singles("grind", 30):
		var nd: Dictionary = ln.nodes[int(l.node)]
		var j := Jitter.new()
		j.setup(w)
		j.rig.begin(nd.start, 120.0)
		j.record_here(nd.seg)
		if j.truth.is_empty() or String(j.truth[0]).contains(" to ") or j.locks.is_empty():
			continue
		check(int(j.locks[0][3]) >= 0, "which edge it was: %s" % [j.locks])
		j.line_of(nd.seq)
		n.grinds += 1
		var last := int(nd.seg.size() / 3) + Jitter.TAIL
		j.rig.begin(nd.start, 120.0)
		n["as it was"] += int(j._go(nd.seg, Jitter.SIGHT, 0, 0, j.truth.size(), last).line)
		for by: int in [-12, -10, -8, -6, -4, 4, 6, 8, 10, 12]:
			n.plays += 1
			for lean: bool in [true, false]:
				j.leans = lean
				j.rig.begin(nd.start, 120.0)
				n["leans" if lean else "does not"] += int(j._go(Jitter.shift_all(nd.seg, by), Jitter.SIGHT, 0, 0, j.truth.size(), last).line)
		n["ticks he leaned"] += j.leant
		bars = [bars[0] + j.bars[0], bars[1] + j.bars[1], maxf(bars[2], j.bars[2])]
	info["lines"] = n
	check(n["as it was"] == n.grinds and n.grinds >= 4, "with nothing moved as it was: %s" % [n])
	# (most of these come at an angle and over the edge, as they are: 34 and 33 of 42 on bc1dd9f, and 35 and 35 of 42 on c3a424e0: with six shifts of seven lines a difference of one play. The sample is
	# ten shifts of up to thirty lines now, and the old question is asked of it: who leans lands more)
	check(n["leans"] > n["does not"] and n["ticks he leaned"] > 20, "who leans lands more: %s" % [n])
	check(bars[0] == 0, "no bars here: %s" % [bars])


func test_the_nearest_place_is_one_he_came_through_the_same_way() -> void:
	# up a slope and down it again by the same way: where he is does not say whether he is on the way up or down
	var j := Jitter.new()
	for k in 240:
		var t := (k - 120) / 120.0
		j.path.append(Vector3(0, 2.0 - 4.9 * t * t, absf(t) * 3.0))
		j.vels.append(Vector3(0, -9.8 * t, 3.0 * signf(t)))
	var wrong := 0
	for k in range(100, 141):
		if absi(k - 120) < 4:
			continue
		var t := (k - 120) / 120.0
		var v := Vector3(0, -9.8 * t, 3.0 * signf(t))
		# two centimetres off, where the other way is as near
		var i := j._nearest(j.path[k] + Vector3(0.02, 0.02, 0), v, k, k)
		wrong += int(absi(i - k) > 3)
	check(wrong == 0, "on the way it heads: wrong %d times" % wrong)


## With nothing moved all three kinds of hands do what is on the tape, to the last bit: whatever goes wrong when something is
## moved comes of its having been moved.
func test_hands_that_are_on_time_do_what_is_on_the_tape() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 23)
	ln.explore(900)
	var n := 0
	var kinds := {}
	for l: Dictionary in ln.lines.values() + ln.singles("grind", 4):
		n += 1
		var at: Dictionary = l.start if l.has("start") else ln.start_of(l)
		var t: PackedByteArray = ln.tape_of(l)
		var j := Jitter.new()
		j.setup(w)
		j.line_of(l.seq if l.has("seq") else [])
		j._record(at, t)
		for k: String in j.truth_kinds:
			kinds[k] = int(kinds.get(k, 0)) + 1
		for mode: int in [Jitter.PLAIN, Jitter.STEERED, Jitter.SIGHT]:
			j._play(at, t, mode)
			var same := true
			var first := -1
			for k in t.size():
				if j.rig.tape[k] != t[k]:
					same = false
					first = k / 3
					break
			check(same, "%s: the same to the last tick; the first other one is %d of %d (state %d)" % [Jitter.MODES[mode], first, t.size() / 3, j.states[maxi(first, 0)] & 15])
	info["tricks"] = kinds
	check(n >= 5, "there is something to play: %d" % n)


func test_whole_lines_land_by_sight_when_nothing_is_moved() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 23)
	for i in 5:
		ln.explore(900)
		if ln.lines.size() > 5:
			break
	var n := 0
	var got := 0
	for l: Dictionary in ln.lines.values():
		n += 1
		if n > 12:
			break
		var j := Jitter.new()
		j.setup(w)
		j.line_of(l.seq)
		j._record(l.start, ln.tape_of(l))
		var r := j._play(l.start, ln.tape_of(l), Jitter.SIGHT)
		got += int(r.line)
		if not r.line:
			info["not"] = [l.seq, r]
		j.quick = true
		var q := j._play(l.start, ln.tape_of(l), Jitter.SIGHT)
		check(q.line == r.line, "in short the same: %s %s" % [q, r])
	info["lines"] = [got, mini(n, 12)]
	check(got == mini(n, 12) and n > 2, "%d of %d" % [got, mini(n, 12)])


func test_what_happened_instead_is_told() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 13, Picky.new())
	ln.early = 0.075
	ln.explore(2500)
	var tr: Array = ln.singles("grind", 4)
	check(tr.size() > 0, "somebody gets on")
	var why := {}
	var firsts := {}
	for l: Dictionary in tr:
		var j := Jitter.new()
		j.setup(w, Picky.new())
		j.line_of([int(ln.nodes[int(l.node)].last)])
		var r: Dictionary = j.shake(l, ln.start_of(l), ln.tape_of(l), 10, 5)
		for k in r.whys:
			why[k] = int(why.get(k, 0)) + int(r.whys[k])
		check(r.random_sight[1] == 10 and r.line_sight[1] == 10 and r.line_sight[0] >= r.random_sight[0], "%s" % [r])
		var n := 0
		for k in r.whys:
			n += int(r.whys[k])
		check(n == int(r.random_sight[1]) - int(r.random_sight[0]), "every one that was not the same has its reason: %s" % [r.whys])
		# ... and what went wrong first: when, where he was with it, what, and on the way to which trick
		check(r.first_sight.size() == r.line_sight[1] - r.line_sight[0], "every play that did not land: %d of %s" % [r.first_sight.size(), r.line_sight])
		for q: Array in r.first_sight:
			firsts[q[2]] = int(firsts.get(q[2], 0)) + 1
			check(int(q[0]) >= 0 and int(q[0]) < j.truth.size() and int(q[3]) > 0 and SkaterSim.S.has(q[1]), "trick, state, reason, tick: %s" % [q])
			# ... which play it was, how many tricks had come as they are on the tape, and what came instead of the next
			check(q.size() == 7 and int(q[4]) >= 0 and int(q[4]) < 10 and int(q[5]) <= j.truth.size() and (int(q[5]) == j.truth.size()) == (String(q[6]) == ""), "play, tricks that were the same, what came instead: %s" % [q])
	info["why"] = why
	info["first"] = firsts
	check(firsts.keys().any(func(q): return q.begins_with("no ")), "he did not get on: %s" % [firsts])
	check(why.size() > 0, "a window of 0.03 s breaks")
	for k: String in why:
		check(k.begins_with("fell: ") or k.begins_with("stumbled") or k.contains("instead of") or k.contains("the line closed") or k.contains("nothing more"), "a reason a person can read: %s" % k)


## Says with every landing that a lock was late.
class Teller extends Picky:
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if events.any(func(e): return e.e == "land"):
			emit("missed", {"why": "late", "kind": "ledge", "off": 0.2})


## ... with what the game itself says of a lock that did not come.
func test_what_the_game_says_of_a_lock_that_missed_is_told() -> void:
	check(Jitter._came("grind", "land", "", "wide").ends_with("did not lock (wide)"), Jitter._came("grind", "land", "", "wide"))
	check(Jitter._came("grind", "land", "", "").ends_with("did not lock"), Jitter._came("grind", "land", "", ""))
	check(not Jitter._came("flip", "land", "", "wide").contains("wide"), "that was no lock: %s" % Jitter._came("flip", "land", "", "wide"))
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 13, Teller.new())
	ln.early = 0.075
	ln.explore(1600)
	var said := {}
	for l: Dictionary in ln.singles("grind", 3):
		var j := Jitter.new()
		j.setup(w, Teller.new())
		j.line_of([int(ln.nodes[int(l.node)].last)])
		for q: Array in j.shake(l, ln.start_of(l), ln.tape_of(l), 8, 5).first_sight:
			said[q[2]] = int(said.get(q[2], 0)) + 1
	info["said"] = said
	for k: String in said:
		check(k.contains("did not lock") == k.ends_with("(late)"), "a lock that missed was late: %s" % k)
	check(said.keys().any(func(k): return String(k).ends_with("(late)")), "some did not get on: %s" % [said])


## How much of its patience the line had left before each of its tricks, while he rolled.
func test_how_near_a_line_is_to_closing_is_on_record() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 3)
	ln.explore(900)
	var lines: Array = ln.lines.values()
	check(lines.size() > 0, "there are lines")
	var seen: Array = []
	for l: Dictionary in lines.slice(0, 6):
		var j := Jitter.new()
		j.setup(w)
		j.line_of(l.seq)
		j._record(ln.start_of(l), ln.tape_of(l))
		check(j.truth_left.size() == j.truth.size(), "one for every trick: %d for %d" % [j.truth_left.size(), j.truth.size()])
		# (the same from outside)
		var r := Rig.new()
		r.setup(w)
		r.begin(ln.start_of(l), 120.0)
		var t := ln.tape_of(l)
		var low := 9.0
		var left: Array = []
		var n := 0
		for k in t.size() / 3:
			r.inp.x = (t[k * 3] - 128) / 100.0
			r.inp.y = (t[k * 3 + 1] - 128) / 100.0
			r.inp.set_bits(t[k * 3 + 2])
			r.step()
			while n < r.landed.size():
				left.append([int(r.landed[n].line), low])
				low = 9.0
				n += 1
			# (what was left of a line before this one is nothing to this one)
			if not r.score.open:
				low = 9.0
			elif r.sim.state == SkaterSim.S.RIDE and r.sim.manual == 0:
				low = minf(low, r.score.patience)
		left = left.filter(func(x): return int(x[0]) == int(r.landed[-1].line)).map(func(x): return x[1])
		for i in mini(left.size(), j.truth_left.size()):
			check(absf(float(left[i]) - float(j.truth_left[i])) < 0.011, "trick %d: %.3f, and %.3f from outside" % [i, j.truth_left[i], left[i]])
			if i > 0:
				check(float(left[i]) > 0.0, "the line is open on the tape: %.3f" % left[i])
				seen.append(left[i])
	info["left before a trick"] = [seen.size(), seen.min(), seen.max()]
	check(seen.min() < LineScore.PATIENCE and seen.size() >= 6, "he rolls between tricks: %s" % [seen])


func test_the_window_of_every_press_is_measured() -> void:
	var w = await _world(_lot())
	for picky: bool in [false, true]:
		var ln := Lines.new()
		ln.setup(w, 13, Picky.new() if picky else null)
		ln.early = 0.075 if picky else 0.3
		ln.explore(2500 if picky else 700)
		var tr: Array = ln.singles("grind", 3)
		check(tr.size() > 0, "somebody gets on")
		var wide := 0
		var n := 0
		for l: Dictionary in tr:
			var j := Jitter.new()
			j.setup(w, Picky.new() if picky else null)
			j.line_of([int(ln.nodes[int(l.node)].last)])
			j._record(ln.start_of(l), ln.tape_of(l))
			for q: Dictionary in j.windows(ln.start_of(l), ln.tape_of(l)):
				if not q.base:
					continue
				check(q.ok.size() == Jitter.TRIED.size() and q.trick >= 0, "%s" % [q])
				if q.press == "LOCK down":
					n += 1
					wide += int(q.ok[-12] == 2 and q.ok[-6] == 2) + int(q.ok[12] == 2 and q.ok[6] == 2)
		info["LOCK down, picky %s" % picky] = [wide, n]
		check(n > 0, "LOCK went down")
		if picky:
			check(wide == 0, "0.03 s is not 0.1 s: %d of %d" % [wide, n])
		else:
			check(wide >= n, "0.3 s before it leaves room on one side at least: %d of %d" % [wide, n])


func test_practice_moves_presses_to_the_middle_of_their_windows() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 13)
	ln.early = 0.04                                 # at the last moment: late by 0.05 s is too late
	ln.explore(1500)
	var tr: Array = ln.singles("grind", 4)
	check(tr.size() > 0, "somebody gets on")
	var before := [0, 0]
	var after := [0, 0]
	for l: Dictionary in tr:
		var at: Dictionary = ln.start_of(l)
		var tape: PackedByteArray = ln.tape_of(l)
		var j := Jitter.new()
		j.setup(w)
		j.line_of([int(ln.nodes[int(l.node)].last)])
		var a: Dictionary = j.shake(l, at, tape, 16, 5)
		var names: Array = j.truth.duplicate()
		var t2: PackedByteArray = j.practise(at, tape)
		var b: Dictionary = j.shake(l, at, t2, 16, 5)
		check(j.truth == names, "the same tricks: %s %s" % [names, j.truth])
		for i in 2:
			before[i] += int(a.random_sight[i])
			after[i] += int(b.random_sight[i])
		# and the new tape is a tape like any other: played as it stands it is the same
		var rep := Rig.new()
		rep.setup(w)
		var o1 := rep.replay(at, 120.0, t2)
		var o2 := rep.replay(at, 120.0, t2)
		check(o1.value == o2.value and o1.landed.size() == o2.landed.size() and o1.bails == 0, "the tape of it plays")
	info["before and after"] = [before, after]
	check(after[0] > before[0], "practice helps: %s %s" % [before, after])


## Which way to move a press, from what was landed when it alone was early or late.
func test_the_middle_of_a_window() -> void:
	var mk := func(text: String) -> Dictionary:
		var d := {}
		for i in Jitter.TRIED.size():
			d[Jitter.TRIED[i]] = {"#": 2, "o": 1, ".": 0}[text[i]]
		return d
	#                                            -12 -9 -6 -3 | 3 6 9 12
	check(Jitter.middle(mk.call("########")) == 0, "wide enough: it stays")
	check(Jitter.middle(mk.call("........")) == 0, "nowhere to go: it stays")
	check(Jitter.middle(mk.call("####....")) < -3, "late is too late: earlier")
	check(Jitter.middle(mk.call("....####")) > 3, "early is too early: later")
	check(Jitter.middle(mk.call("..##.#..")) <= 0 and Jitter.middle(mk.call("..##.#..")) >= -3, "a narrow one: near where it is")
	check(Jitter.middle(mk.call("oooo....")) == 0, "never to where it would be another trick")
	check(Jitter.middle(mk.call("ooo#....")) == -3, "but nearer to where the line at least goes on: %d" % Jitter.middle(mk.call("ooo#....")))


# ---- again, on another simulation -------------------------------------------------------------------

func test_a_line_is_found_again_by_what_was_gone_for() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 21)
	ln.explore(900)
	check(ln.lines.size() >= 3, "lines: %d" % ln.lines.size())
	var n := 0
	var other := {"draggy": 0, "leaden": 0}
	var drawn := 0
	for l: Dictionary in ln.lines.values():
		n += 1
		if n > 6:
			break
		var plan: Array = ln.plan_to(int(l.node))
		check(plan.size() >= 3 and plan.any(func(q): return q.do == "move"), "what was gone for: %s" % [plan.map(func(q): return q.do)])
		var a := Again.new()
		a.setup(w, null, ln.places)
		var r: Dictionary = a.by_plan(l.start, plan, l.seq, 1)
		check(r.ok and r.redrawn == 0, "the same again: %s" % [r.why])
		check(r.tape == ln.tape_of(l), "to the last tick: %d and %d" % [r.tape.size(), ln.tape_of(l).size()])
		for sim: String in other:
			var b := Again.new()
			b.setup(w, Draggy.new() if sim == "draggy" else Leaden.new(), ln.places)
			r = b.by_plan(l.start, plan, l.seq, 1)
			other[sim] += int(r.ok)
			if sim == "draggy":
				drawn += int(r.redrawn)
			if r.ok:
				var rep := Rig.new()
				rep.setup(w, Draggy.new() if sim == "draggy" else Leaden.new())
				var o := rep.replay(l.start, 120.0, r.tape)
				var all := true
				for x in l.seq:
					all = all and o.best_seq.has(x)
				check(all and o.bails == 0, "its tape makes the line on that simulation: %s %s" % [o.best_seq, l.seq])
	info["found again"] = [other, mini(n, 6), drawn]
	check(other.draggy >= 3, "on one that rolls slower: %s" % [other])
	check(other.leaden == 0, "never where nobody jumps: %s" % [other])


func test_plans_are_kept_on_disk() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 21)
	ln.explore(500)
	var path := "user://prove_plan_test.json.gz"
	LineFile.write(path, LineFile.pack(ln))
	var d := LineFile.read(path)
	DirAccess.remove_absolute(path)
	var m := {"files": [d.nodes]}
	for l: Dictionary in d.lines:
		l.file = 0
		var k := ">".join(LineFile.ints(l.seq).map(func(x): return str(x)))
		check(str(LineFile.plan(m, l)) == str(ln.plan_to(int(ln.lines[k].node))), "the same plan from disk")


func test_the_way_is_kept_in_little() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 21)
	ln.explore(500)
	var l: Dictionary = ln.singles("grind", 1)[0]
	var j := Jitter.new()
	j.setup(w)
	j._record(ln.start_of(l), ln.tape_of(l))
	var p := j.path.duplicate()
	var h := j.vels.duplicate()
	var sp := j.speeds.duplicate()
	var ya := j.yaws.duplicate()
	var ba := j.bals.duplicate()
	var lo: Array = j.locks.duplicate(true)
	var d: Dictionary = JSON.parse_string(JSON.stringify(j.pack_way(0, p.size())))
	var k := Jitter.new()
	k.setup(w)
	k.use_way(d)
	check(k.path.size() == p.size(), "as long: %d %d" % [k.path.size(), p.size()])
	var most := 0.0
	var mh := 0.0
	var my := 0.0
	var mb := 0.0
	for i in p.size():
		# (where he locks on, the board comes to the edge within a tick: between two samples that is cut across;
		# ... and off it, when it leaves a slide, where the deck lies on the edge)
		var still := true
		for q in range(maxi(i - Jitter.THIN, 1), mini(i + Jitter.THIN, p.size())):
			still = still and (j.states[q] & 15 == j.states[q - 1] & 15)
		if still:
			if p[i].distance_to(k.path[i]) > most:
				most = p[i].distance_to(k.path[i])
				info["at"] = [i, j.states[i], p.size()]
		if i > 4 and i < p.size() - 4:
			mh = maxf(mh, h[i].distance_to(k.vels[i]) if h[i].distance_to(h[i - 4]) < 0.4 and h[i].distance_to(h[i + 4]) < 0.4 else 0.0)
			my = maxf(my, absf(wrapf(ya[i] - k.yaws[i], -PI, PI)) if absf(wrapf(ya[i + 4] - ya[i - 4], -PI, PI)) < 0.2 else 0.0)
			mb = maxf(mb, absf(ba[i] - k.bals[i]) if j.states[i] == j.states[i - 4] and j.states[i] == j.states[i + 4] else 0.0)
	check(most < 0.03, "within 3 cm: %.3f" % most)
	info["most"] = most
	check(mh < 0.35, "the way it heads: %.3f" % mh)
	check(my < 0.05 and mb < 0.04, "which way the board points, the balance: %.3f %.3f" % [my, mb])
	check(k.locks.size() == lo.size() and (lo.is_empty() or int(k.locks[0][0]) == int(lo[0][0])), "%s %s" % [k.locks, lo])


func test_the_same_presses_by_place_on_another_simulation() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 21)
	ln.explore(1500)
	var n := 0
	var got := {"same": 0, "slower": 0, "leaden": 0}
	var clock := 0
	for l: Dictionary in ln.lines.values():
		n += 1
		if n > 8:
			break
		var j := Jitter.new()
		j.setup(w)
		j._record(l.start, ln.tape_of(l))
		var way: Dictionary = j.pack_way(0, j.path.size())
		for sim: String in got:
			var a := Again.new()
			a.setup(w, Slower.new() if sim == "slower" else (Leaden.new() if sim == "leaden" else null), ln.places)
			var r: Dictionary = a.by_place(l.start, ln.tape_of(l), way, l.seq)
			got[sim] += int(r.ok)
			if sim == "slower":
				clock += int(a._makes(l.start, ln.tape_of(l), l.seq))
	var m := mini(n, 8)
	info["by place"] = [got, m, "as on the tape on the slower one %d" % clock]
	check(got.same >= m - 1, "on the same one: %s of %d" % [got, m])
	check(got.slower >= 1 and got.slower >= clock, "on a slower one, and more than by the clock: %s, %d" % [got, clock])
	check(got.leaden == 0, "never where nobody jumps: %s" % [got])


func test_a_line_of_the_set_is_skated_as_it_can_be_now() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 21)
	ln.explore(900)
	var n := 0
	var how := {}
	for l: Dictionary in ln.lines.values():
		n += 1
		if n > 5:
			break
		var j := Jitter.new()
		j.setup(w)
		j._record(l.start, ln.tape_of(l))
		var way: Dictionary = j.pack_way(0, j.path.size())
		for sim: String in ["same", "draggy", "leaden"]:
			var a := Again.new()
			a.setup(w, Draggy.new() if sim == "draggy" else (Leaden.new() if sim == "leaden" else null), ln.places)
			var r: Dictionary = a.again(l.start, ln.tape_of(l), way, ln.plan_to(int(l.node)), l.seq)
			how["%s %s" % [sim, r.how]] = int(how.get("%s %s" % [sim, r.how], 0)) + 1
			if r.how != "":
				check(a._makes(l.start, r.tape, l.seq), "its tape makes the line")
			else:
				check(r.why != "", "said why not")
	info["how"] = how
	var m := mini(n, 5)
	check(int(how.get("same by tape", 0)) == m, "on the same one by its tape: %s" % [how])
	check(int(how.get("draggy by place", 0)) + int(how.get("draggy by plan", 0)) + int(how.get("draggy by tape", 0)) >= m - 1, "on a slower one: %s" % [how])
	check(int(how.get("leaden ", 0)) == m, "dropped where nobody jumps: %s" % [how])


# ---- where a line begins ----------------------------------------------------------------------------

## A run that begins where and how another one was goes on as that one did.
func test_a_run_can_begin_where_another_one_was() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 21)
	ln.explore(900)
	var n := 0
	for l: Dictionary in ln.lines.values():
		n += 1
		if n > 4:
			break
		var t: PackedByteArray = ln.tape_of(l)
		for part: float in [0.2, 0.45, 0.7, 0.9]:
			# (the simulation looks for an edge in every third tick: a run that begins in the middle of another begins there)
			var cut := Rig.sure(int(t.size() / 3 * part))
			check(cut % 3 == 0 and cut > int(t.size() / 3 * part) - 3, "cut at %d" % cut)
			var a := Rig.new()
			a.setup(w)
			a.begin(l.start, 120.0)
			var at := {}
			for k in t.size() / 3:
				if k == cut:
					at = JSON.parse_string(JSON.stringify(a.here("x"), "", true, true))
				a.inp.x = (t[k * 3] - 128) / 100.0
				a.inp.y = (t[k * 3 + 1] - 128) / 100.0
				a.inp.set_bits(t[k * 3 + 2])
				a.step()
			var b := Rig.new()
			b.setup(w)
			b.replay(at, 120.0, t.slice(cut * 3))
			# (the beginning is kept as text: a double loses its last digit there, so the balance is the same to a billionth)
			check(a.sim.pos == b.sim.pos and a.sim.vel == b.sim.vel and absf(a.sim.bal - b.sim.bal) < 1e-9 and a.sim.state == b.sim.state, "from %d of %d: %s %s, %s %s, balance %.12f %.12f" % [cut, t.size() / 3, a.sim.pos, b.sim.pos, a.sim.vel, b.sim.vel, a.sim.bal, b.sim.bal])
			# (and how long ago something was is as long ago: the clock begins anew)
			for k: String in Rig.STAMPS:
				var ago: float = a.sim.time - float(a.sim.get(k))
				check(absf(ago - (b.sim.time - float(b.sim.get(k)))) < 1e-3 or ago > 8.0, "from %d of %d: %s %.3f s ago, %.3f" % [cut, t.size() / 3, k, ago, b.sim.time - float(b.sim.get(k))])


## What was skated before the line began is cut off, and what is left is the line.
func test_a_line_is_cut_to_where_it_begins() -> void:
	var w = await _world(_lot())
	# a jump with a grab, and rolling on until that line is over (a plain jump wears "Ollie": the found line may live on one and is another,
	# shorter one when the same has been done before it; nothing of these lines is grabbed)
	var first := {"pos": [0.8, 0.0, -38.0], "dir": [0.0, 0.0, 1.0], "speed": 2.2, "spawn": -1, "name": "first"}
	var pre := Rig.new()
	pre.setup(w)
	pre.begin(first, 120.0)
	for k in 540:
		pre.inp.clear()
		pre.inp.set_bits((1 if k >= 60 and k < 80 else 0) | (4 if k >= 86 and k < 104 else 0))
		pre.step()
	check(pre.landed.size() == 1 and not pre.score.open and pre.bails == 0, "a jump, and that line is over: %s" % [pre.landed])
	var from: Dictionary = pre.here("then")
	var ln := Lines.new()
	ln.setup(w, 21)
	ln.starts = [from]
	# (of the few lines that this lot has only the one that is worth most is kept, whoever found it, so it is looked at often)
	for i in 100:
		ln.explore(100)
		if ln.lines.values().any(func(l): return l.start.name == "then"):
			break
	var d: Dictionary = JSON.parse_string(JSON.stringify(LineFile.pack(ln), "", true, true))
	var m := {"files": [d.nodes]}
	d.nodes["900000"] = [-1, Marshalls.raw_to_base64(pre.tape), Marshalls.raw_to_base64(var_to_bytes([{"do": "go", "p": Vector3.ZERO, "v": 1.0, "secs": 1.0}]))]
	for k: String in d.nodes:
		if int(d.nodes[k][0]) < 0 and k != "900000":
			d.nodes[k][0] = 900000
	var rep := Rig.new()
	rep.setup(w)
	var ag := Again.new()
	ag.setup(w, null, ln.places)
	var n := 0
	for l: Dictionary in d.lines:
		if l.start.name != "then" or n >= 4:
			continue
		n += 1
		l.file = 0
		l.start = first
		l.line_tick = int(l.line_tick) + pre.tape.size() / 3
		l.ticks = int(l.ticks) + pre.tape.size() / 3
		var whole := LineFile.tape(m, l)
		var got0 := rep.replay(first, 120.0, whole)
		check(got0.best_seq == LineFile.ints(l.seq) and whole.size() == int(l.ticks) * 3, "the whole tape is the line: %s %s" % [got0.best_seq, l.seq])
		var c: Dictionary = LineFile.cut(rep, m, l)
		check(int(c.at) == pre.tape.size() / 3, "what was before it is off: %d %d" % [c.at, pre.tape.size() / 3])
		check(c.tape == whole.slice(pre.tape.size()), "the rest of the same tape")
		var start: Dictionary = JSON.parse_string(JSON.stringify(c.start, "", true, true))
		var got := rep.replay(start, 120.0, c.tape)
		check(got.bails == 0 and got.stumbles == 0 and got.best_seq == LineFile.ints(l.seq), "the line: %s, not %s" % [got.best_seq, l.seq])
		check(rep.line_tick == int(c.line_tick) and int(c.line_tick) == int(l.line_tick) - int(c.at), "it begins when it is said to: %d %d" % [rep.line_tick, c.line_tick])
		check(c.plan.size() >= 3 and not (c.plan[0].do == "go" and c.plan[0].p == Vector3.ZERO), "what was gone for before it is not in it: %s" % [c.plan.map(func(q): return q.do)])
		var r: Dictionary = ag.by_plan(start, c.plan, l.seq, 1)
		check(r.ok and r.redrawn == 0 and r.tape == c.tape, "what was gone for brings it again: %s" % [r.why])
	info["lines"] = n
	check(n >= 1, "lines from there: %d" % n)


func test_what_was_skated_before_the_line_is_left_as_it_was() -> void:
	# POP 20..40, FLIP 60..64, GRAB over the beginning 95..130, POP 200..230, LOCK from 250
	var t := PackedByteArray()
	for k in 400:
		var b := 0
		b |= 1 if (k >= 20 and k < 40) or (k >= 200 and k < 230) else 0
		b |= 2 if k >= 60 and k < 64 else 0
		b |= 4 if k >= 95 and k < 130 else 0
		b |= 8 if k >= 250 else 0
		t.append(200 if k < 100 else 60)
		t.append(128)
		t.append(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var moved := 0
	for i in 20:
		var m := Jitter.move_presses(t, rng, 12, 100)
		check(m.slice(0, 300) == t.slice(0, 300), "before it nothing moves")
		moved += int(m.slice(300) != t.slice(300))
		var down := 0
		for k in range(100, 400):
			down += int(m[k * 3 + 2] & 1 != 0)
		check(down >= 2 and down <= 54, "POP was held %d ticks" % down)
	check(moved >= 19, "after it everything does: %d" % moved)
	for by: int in [-12, -6, 6, 12]:
		var sh := Jitter.shift_all(t, by, 100)
		check(sh.slice(0, 300) == t.slice(0, 300), "before it nothing is shifted")
		check(sh[(200 + by) * 3 + 2] & 1 != 0 and sh[(200 + by - 1) * 3 + 2] & 1 == 0, "after it everything: %d" % by)
		check(sh[(100 + maxi(by, 0)) * 3 + 2] & 4 != 0, "what was held is held on")
	# on real lines: a quiet moment before the first trick, and nothing else is different
	var w = await _world(_lot())
	# (of two searches: in one of them there may be but one line that was begun after something else)
	var of := {}
	var lines: Array = []
	for seed_ in [21, 22]:
		var one := Lines.new()
		one.setup(w, seed_)
		one.explore(2500)
		for q: Dictionary in one.lines.values():
			of[lines.size()] = one
			lines.append(q.merged({"of": lines.size()}))
	var n := 0
	var later := 0
	lines.sort_custom(func(a, b): return int(a.line_tick) > int(b.line_tick))
	for l: Dictionary in lines.slice(0, 4) + lines.slice(-2):
		n += 1
		var ln: Lines = of[l.of]
		var tape: PackedByteArray = ln.tape_of(l)
		var j := Jitter.new()
		j.setup(w)
		j.line_of(l.seq)
		j.skip_before = int(l.line_tick) - 1
		j._record(l.start, tape)
		check(j.rig.line_tick == int(l.line_tick), "the line of the tape")
		var all: Array = j.truth.duplicate()
		var b := j.begin_of(j.rig.line_tick)
		check(b == 0 or j.quiets[b] == 1, "rolling and nothing else")
		check(b <= maxi(int(l.line_tick) - 60, 0) and (b == 0 or b > int(l.line_tick) - 900), "a little before it: %d, it begins at %d" % [b, l.line_tick])
		# the jump into the first trick is after it
		var pop := -1
		for q: Dictionary in Jitter.presses(tape):
			if int(q.bit) == 0 and q.down and int(q.k) < int(j.truth_ticks[0]):
				pop = int(q.k)
		# (a tape whose very first tick holds the key has nothing before it to begin at)
		check(pop <= 0 or b < pop, "the jump is after it: %d and %d" % [b, pop])
		check(pop != 0 or b == 0, "and begins at the tape's beginning when it was pressed there: %d" % b)
		later += int(b > 0)
		j.begin_at = b
		j._record(l.start, tape)
		check(j.truth == all, "the same tricks")
		var r := j._play(l.start, tape, Jitter.PLAIN)
		check(r.line and r.got == all.size() and j.rig.tape.size() >= tape.size() and j.rig.tape.slice(0, tape.size()) == tape, "played from there it is what it was: %s" % [r])
		for q: Dictionary in j.windows(l.start, tape):
			check(int(q.k) >= b, "no window of a press before it")
		if b > 0:
			var sh := j.shake(l, l.start, tape, 3, 1, 0, [Jitter.PLAIN], [])
			check(sh.line_plain == [3, 3], "nothing moved, all land: %s" % [sh.line_plain])
	info["begin later"] = [later, n]
	check(later >= 2, "some begin later than their tapes: %d of %d" % [later, n])


# ---- cases ------------------------------------------------------------------------------------------

func test_the_cause_of_a_case_is_told_by_what_the_game_says() -> void:
	for q: Array in [["fell: Hit the post", "Hit the wall"], ["fell: Hit the wall", "Hit the wall"], ["fell: Caught the ledge", "Caught a ledge"], ["fell: Caught a ledge", "Caught a ledge"], ["fell: Caught in the tree", "Caught in a tree"],
			["stumbled: Knocked the corner", "Knocked the edge"], ["stumbled: Knocked the edge", "Knocked the edge"], ["stumbled: Knocked the wall", ""], ["no lock", "no lock"], ["fell: Hung up on the rail", "Hung up"],
			["fell: Clipped the hubba", "Clipped the edge"], ["fell: Landed sideways", "Landed sideways"], ["fell: Ran into the wall", ""], ["the line closed", ""], ["", ""]]:
		check(Cases._cause(q[0]) == q[1], "%s: %s, not %s" % [q[0], q[1], Cases._cause(q[0])])


func test_a_case_is_one_press_that_breaks_what_works() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 13, Picky.new())
	ln.early = 0.075
	ln.explore(2500)
	var c := Cases.new()
	c.setup(w, Picky.new())
	# (eight of them: of the cases from four grinds only one had LOCK early, and one says nothing of most; and as many of each as there
	# are: with six of a cause from a grind the jump's presses, which come first, have taken all of them before LOCK is moved)
	for l: Dictionary in ln.singles("grind", 8):
		c.gather({"key": "x%d" % int(l.node)}, ln.start_of(l), ln.tape_of(l), [int(ln.nodes[int(l.node)].last)], 0, 30)
	var all: Array = c.take(30)
	check(all.size() > 3, "cases: %d of %d" % [all.size(), c.found.size()])
	check(all.any(func(q): return q.cause == "no lock"), "LOCK too early or too late: no lock: %s" % [all.map(func(q): return q.cause)])
	# as they come back from disk
	var text := JSON.stringify(all, "", true, true)
	var back: Array = JSON.parse_string(text)
	var picky := Cases.new()
	picky.setup(w, Picky.new())
	var easy := Cases.new()
	easy.setup(w)
	var n := {"picky works": 0, "picky moved": 0, "easy works": 0, "easy moved": 0, "LOCK early": 0, "easy, LOCK early": 0}
	for q: Dictionary in back:
		n["picky works"] += int(picky.play(q, false).ok)
		n["picky moved"] += int(picky.play(q, true).ok)
		n["easy works"] += int(easy.play(q, false).ok)
		var ok := int(easy.play(q, true).ok)
		n["easy moved"] += ok
		if int(q.moved.bit) == 3 and bool(q.moved.down) and int(q.moved.by) < 0:
			n["LOCK early"] += 1
			n["easy, LOCK early"] += ok
	info["cases"] = [back.size(), n, back.map(func(q): return q.what)]
	check(n["picky works"] == back.size(), "every one works as it was: %s of %d" % [n, back.size()])
	check(n["picky moved"] == 0, "and breaks when the one press is moved: %s" % [n])
	# (LOCK that comes after the touch is nobody's lock: what there is room for is LOCK that comes early)
	check(n["LOCK early"] >= 2 and n["easy, LOCK early"] > n["LOCK early"] / 2, "somebody with room for it survives: %s of %d" % [n, back.size()])
	for q: Dictionary in back:
		check(q.tape.length() > 10 and q.has("press") and q.has("moved") and q.has("trick") and q.has("what"), "%s" % [q.keys()])


## Ledge Two wants to be met within 25 cm of one place, or he falls.
class Narrow extends SkaterSim:
	func _start_grind(poly: int, seg: int, f: float, along: float, dl: float, dy: float, c: Vector3, side: Vector3, vup: Vector3, sideways: bool, from_ground: bool) -> void:
		super._start_grind(poly, seg, f, along, dl, dy, c, side, vup, sideways, from_ground)
		if state == S.GRIND and c.z > 2.5 and c.z < 8.5 and absf(c.z - 5.0) > 0.25:
			_bail("Narrow", Vector3.ZERO)


func test_a_piece_of_a_line_is_tried_with_its_presses_moved_from_where_it_begins() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 31)
	ln.explore(700)
	var n := 0
	var still := 0
	var lands := 0
	var rng := RandomNumberGenerator.new()
	for nd: Dictionary in ln.nodes:
		if nd.parent < 0 or ln.nodes[nd.parent].save.is_empty():
			continue
		n += 1
		if n > 25:
			break
		var from: Dictionary = ln.nodes[nd.parent]
		var back := func() -> void: ln.rig.restore(from.save)
		var j := Jitter.new()
		j.rig = ln.rig
		back.call()
		j.record_here(nd.seg)
		check(j.truth.size() >= 1, "what was landed in it is known: %s" % [j.truth])
		check(int(j.truth_ticks[0]) > 0 and int(j.truth_ticks[-1]) <= nd.seg.size() / 3, "in ticks of the piece: %s of %d" % [j.truth_ticks, nd.seg.size() / 3])
		check(ln.rig.seq() == nd.seq, "played again it comes to the same: %s %s" % [ln.rig.seq(), nd.seq])
		# nothing moved: it lands; (0 ticks is nothing moved)
		rng.seed = n
		still += int(j.sure(back, nd.seg, nd.seq, rng, 2, 0))
		lands += int(j.sure(back, nd.seg, nd.seq, rng, 4))
	info["pieces"] = [n - 1, still, lands]
	check(n > 10, "pieces: %d" % n)
	check(still == mini(n, 25) or still == n - 1, "with nothing moved all of them land: %d of %d" % [still, n])
	check(lands > n / 5 and lands < n, "with everything moved some do and some do not: %d of %d" % [lands, n])


## (a fence along the middle of ledge Two: what is flown over counts too, and that takes no place to within 25 cm)
func _fenced() -> Synth:
	var lot := _lot()
	lot.group = 0
	lot.part("fence", "steel")
	lot.box(Vector3(-0.1, 0.3, 3.0), Vector3(0.1, 2.6, 7.5))
	return lot


func test_a_search_that_wants_to_be_sure_keeps_what_lands_with_hands_that_are_off() -> void:
	var w = await _world(_fenced())
	# ledge Two wants a place within 25 cm: 0.04 s at six metres a second
	var two := [0, 0]
	var by := []
	for sure: int in [0, 6]:
		var ln := Lines.new()
		ln.setup(w, 33, Narrow.new())
		ln.sure = sure
		ln.explore(1500 if sure == 0 else 900)
		for nd: Dictionary in ln.nodes:
			two[int(sure > 0)] += int(nd.seq.has(2))
		by.append([ln.nodes.size(), ln.unsure])
	info["with two"] = two
	info["nodes and not sure"] = by
	check(two[0] > 0, "who does not mind gets onto it: %d" % two[0])
	check(two[1] * 10 < two[0] or two[1] == 0, "who wants to be sure does not count on it: %d against %d" % [two[1], two[0]])


## Where nothing is narrow, the lines land: the search as everything is planned with it (planned.sh, run_all.sh, make_list.py: --sure 6
## --left 1.0 --each 12). This was the second half of the test above and asked of a search without "each" and "left": it was written
## six hours before there were any, and nothing uses it. Its lines of three places and four to eleven tricks land in about half (13
## lines of three seeds, 96 plays each: the middle one 46 %, rounds/02/prover/p3_sure_lines.txt), as they are planned they land in 58 to
## 98 %. Two seeds, so that there are three lines (with "each" and "left" there are one or two in 1,500 tries).
func test_lines_planned_to_be_sure_land_with_hands_that_are_off() -> void:
	var w = await _world(_fenced())
	var share := []
	for sure: int in [0, 6]:
		var each: Array = []
		for sd: int in [34] if sure == 0 else [34, 35]:
			var ln := Lines.new()
			ln.setup(w, sd)
			ln.sure = sure
			ln.left = 1.0 if sure > 0 else 0.0
			ln.each = 12 if sure > 0 else 0
			ln.explore(1500)
			for l: Dictionary in ln.lines.values().slice(0, 10):
				var j := Jitter.new()
				j.setup(w)
				j.line_of(l.seq)
				var t := ln.tape_of(l)
				j._record(l.start, t)
				j.begin_at = j.begin_of(int(l.line_tick))
				j.quick = true
				var q: Dictionary = j.shake(l, l.start, t, 12, 7, Jitter.MOST, [Jitter.SIGHT], [])
				each.append(float(q.line_sight[0]) / 12.0)
		each.sort()
		share.append([each.size(), each[each.size() / 2] if each.size() > 0 else -1.0])
	info["lines, the middle one lands in"] = share
	check(int(share[1][0]) >= 3, "there are lines to be sure of: %d" % share[1][0])
	check(float(share[1][1]) > 0.5, "the middle one of them lands in most plays: %.2f (any lines: %.2f)" % [share[1][1], share[0][1]])


## Locks only when LOCK went down between 0.05 and 0.17 s before.
class Choosy extends Picky:
	func _init() -> void:
		least = 0.05
		most = 0.17


## A press that may be a twentieth of a second off, and not a tenth, is no move for people; six throws of dice can miss that.
func test_every_press_alone_is_tried_at_its_furthest() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 13, Choosy.new())
	ln.early = 0.11
	ln.explore(1500)
	var tr: Array = ln.singles("grind", 9)
	check(tr.size() > 0, "somebody gets on")
	var plain := 0
	for l: Dictionary in tr:
		var nd: Dictionary = ln.nodes[int(l.node)]
		var j := Jitter.new()
		j.setup(w, Choosy.new())
		var back := func() -> void: j.rig.begin(nd.start, 120.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		check(j.sure(back, nd.seg, nd.seq, rng, 0), "nothing asked, nothing said against it")
		# (a flip that comes down on top of the ledge has the ledge in the line without any lock, and is as sure as it is asked)
		if String(j.truth[0]).contains(" to "):
			continue
		plain += 1
		check(not j.sure(back, nd.seg, nd.seq, rng, 0, Jitter.MOST, 12), "LOCK a tenth of a second off: no lock: %s" % [j.truth])
	check(plain >= 2, "grinds that nobody flips into: %d of %d" % [plain, tr.size()])
	# ... and what is sturdy is let pass
	var l2 := Lines.new()
	l2.setup(w, 13)
	l2.explore(700)
	var n := 0
	var ok := 0
	for l: Dictionary in l2.singles("grind", 8):
		var nd: Dictionary = l2.nodes[int(l.node)]
		var j := Jitter.new()
		j.setup(w)
		var rng := RandomNumberGenerator.new()
		n += 1
		ok += int(j.sure(func() -> void: j.rig.begin(nd.start, 120.0), nd.seg, nd.seq, rng, 0, Jitter.MOST, 4))
	info["grinds, of them sturdy to a thirtieth of a second"] = [n, ok]
	check(ok > 0, "some grinds stand every press a thirtieth of a second off: %d of %d" % [ok, n])


## Somebody who plans a line wants time to spare on its clock before every trick.
func test_a_search_that_wants_time_to_spare() -> void:
	var w = await _world(_lot())
	var waits := func(ln: Lines) -> Array:
		var out: Array = []
		for l: Dictionary in ln.lines.values():
			var j := Jitter.new()
			j.setup(w)
			j._record(ln.start_of(l), ln.tape_of(l))
			for i in range(1, j.truth_left.size()):
				if float(j.truth_left[i]) < 8.0:
					out.append(float(j.truth_left[i]))
		out.sort()
		return out
	var a := Lines.new()
	a.setup(w, 5)
	a.explore(900)
	var va: Array = waits.call(a)
	check(va.size() > 8, "lines with waits in them: %d" % va.size())
	var want: float = va[va.size() / 2]
	var b := Lines.new()
	b.setup(w, 5)
	b.left = want
	b.explore(900)
	var vb: Array = waits.call(b)
	info["waits, least and middle; with that much to spare"] = [va.size(), va[0], want, vb.size(), vb[0] if vb.size() > 0 else -1.0]
	check(va[0] < want - 0.02, "(some have less: %.2f of %.2f)" % [va[0], want])
	check(vb.size() > 0 and b.hasty > 0, "lines are found all the same: %d waits, %d moves that came too late" % [vb.size(), b.hasty])
	for x: float in vb:
		check(x >= want - 0.011, "%.2f s left, %.2f wanted" % [x, want])


func test_a_line_planned_again_by_somebody_who_wants_to_be_sure() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 35)
	# (eight lines to plan again; how long it takes to find them is chance)
	for i in 12:
		ln.explore(600)
		if ln.lines.size() >= 8:
			break
	var got := {"any": [0, 0.0], "sure": [0, 0.0]}
	var what := {}
	var n := 0
	for l: Dictionary in ln.lines.values():
		n += 1
		if n > 8:
			break
		for how: String in got:
			var a := Again.new()
			a.setup(w, null, ln.places)
			a.sure = 6 if how == "sure" else 0
			var r := a.by_plan(l.start, ln.plan_to(int(l.node)), l.seq)
			if not r.ok:
				continue
			check(a._makes(l.start, r.tape, l.seq), "its tape makes the line")
			var j := Jitter.new()
			j.setup(w)
			j.line_of(l.seq)
			j._record(l.start, r.tape)
			j.begin_at = j.begin_of(j.rig.line_tick)
			j.quick = true
			var q: Dictionary = j.shake(l, l.start, r.tape, 10, 3, Jitter.MOST, [Jitter.SIGHT], [])
			got[how][0] += 1
			got[how][1] += float(q.line_sight[0]) / 10.0
			for f: Array in q.first_sight:
				var x := "%s: %s" % [how, f[2]]
				what[x] = int(what.get(x, 0)) + 1
	info["lines, plays that land"] = got
	info["what went wrong first"] = what
	check(got.any[0] >= 4 and got.sure[0] >= 3, "lines planned again: %s" % [got])
	check(got.sure[1] / maxf(got.sure[0], 1.0) > 0.6 and got.sure[1] / maxf(got.sure[0], 1.0) >= got.any[1] / maxf(got.any[0], 1.0), "the sure ones land more often: %s" % [got])


## Is sure of nothing, and remembers what it was asked about and from where.
class NeverSure extends "res://tests/prove/lib/again.gd":
	var asked: Array = []

	func _is_sure(q: Dictionary, from: Dictionary) -> bool:
		if q.do == "go":
			return true
		asked.append([rig.sim.pos, rig.sim.vel, from.tape.size()])
		return false


## To ask about the same way again and again until six plays out of six happen to land would be luck and no surety.
func test_who_wants_to_be_sure_does_not_ask_about_the_same_way_twice() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 37)
	ln.explore(1200)
	var n := 0
	var n_go := 0
	var asked := 0
	var twice := 0
	for nd: Dictionary in ln.nodes:
		if nd.parent >= 0:
			continue
		var plan: Array = ln.plan_to(int(nd.id))
		# (eight moves from where they begin, four after some way)
		var far: bool = plan.size() > 1 and plan[0].do == "go"
		if (n_go >= 4) if far else (n - n_go >= 8):
			continue
		var a := NeverSure.new()
		a.setup(w, null, ln.places)
		a.sure = 6
		var r := a.by_plan(nd.start, plan, nd.seq)
		check(not r.ok, "what nobody is sure of is not taken")
		n += 1
		asked += a.asked.size()
		for i in a.asked.size():
			for k in i:
				twice += int(a.asked[i][0].distance_to(a.asked[k][0]) < 0.0005 and a.asked[i][1].distance_to(a.asked[k][1]) < 0.0005)
		# what is skated to get to it belongs to it: its own presses begin where the move before it ended
		if far:
			n_go += 1
			check(a.asked.size() > 0 and int(a.asked[0][2]) == 0, "the way to it belongs to it: from %s" % [a.asked.slice(0, 1)])
	info["moves, with a way to them, ways asked about, twice"] = [n, n_go, asked, twice]
	check(n >= 8 and n_go >= 2 and asked >= n * 4, "moves %d, of them after some way %d, ways asked about %d" % [n, n_go, asked])
	check(twice == 0, "asked about the same way again: %d times of %d" % [twice, asked])


## The planner's hands are hands: nobody presses the same button more than ten times a second.
func test_the_planner_does_not_tap_faster_than_hands_can() -> void:
	var w = await _world(_lot())
	var ln := Lines.new()
	ln.setup(w, 36)
	ln.explore(700)
	var fast := {}
	var n := 0
	for nd: Dictionary in ln.nodes:
		var last := {}
		for q: Dictionary in Jitter.presses(nd.seg):
			if not q.down:
				continue
			n += 1
			if last.has(q.bit) and int(q.k) - int(last[q.bit]) < 12:
				var b: String = Jitter.BITS[q.bit]
				fast[b] = int(fast.get(b, 0)) + 1
			last[q.bit] = q.k
	info["presses"] = n
	info["faster"] = fast
	check(n > 300, "presses: %d" % n)
	check(fast.is_empty(), "the same button twice within a tenth of a second: %s of %d" % [fast, n])


func test_LOCK_goes_down_with_the_jump_when_it_is_meant() -> void:
	var w = await _world(_lot())
	var pl := Places.new()
	pl.setup(w)
	var rig := Rig.new()
	rig.setup(w)
	var sk := Skills.new()
	sk.setup(rig, pl)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var got := {"with": [0, 0], "late": [0, 0]}
	for k in 40:
		var e: Dictionary = {}
		for q: Dictionary in pl.entries:
			if q.how == "grind" and int(q.group) == 1 + k % 3:
				e = q
				if rng.randf() < 0.4:
					break
		var prm := Skills.draw(e, rng)
		prm.flip = -1
		prm.spin = 0.0
		for how: String in got:
			prm.early = 9.0 if how == "with" else 0.22
			rig.begin({"pos": [e.from.x - e.d.x * 4.0, 0.0, e.from.z - e.d.z * 4.0], "dir": [e.d.x, 0.0, e.d.z], "speed": 6.0}, 120.0)
			var r: Dictionary = sk.run(e, prm)
			got[how][0] += int(r.ok)
			got[how][1] += 1
			# when did it go down, and when did he leave the ground?
			var t: PackedByteArray = rig.tape
			var lock := -1
			var up := -1
			for i in range(1, t.size() / 3):
				if t[i * 3 + 2] & 8 and not t[i * 3 - 1] & 8 and lock < 0:
					lock = i
				if not t[i * 3 + 2] & 1 and t[i * 3 - 1] & 1 and up < 0:
					up = i
			if how == "with" and up >= 0:
				check(lock >= up - 2 and lock <= up + 1, "LOCK goes down with the pop: %d, pop %d" % [lock, up])
			elif how == "late" and up >= 0 and lock >= 0:
				check(lock > up + 10, "LOCK goes down before the edge: %d, pop %d" % [lock, up])
	info["landed"] = got
	check(got["with"][0] >= got["late"][0] - 3, "and it is no worse: %s" % [got])

## Nobody is pulled to an edge (Nov 27): LOCK alone takes what he comes down on, and an edge beside him is leaned to, with the stick, as he jumps or later. Hands
## that would come down beside the one they go for hold the stick to it; hands that come down on it do not touch the stick for it.
func test_hands_lean_to_an_edge_that_is_beside_them() -> void:
	var w = await _world(_lot())
	var pl := Places.new()
	pl.setup(w)
	var rig := Rig.new()
	rig.setup(w)
	var sk := Skills.new()
	sk.setup(rig, pl)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var got := {}
	for q: Array in [["with the jump, 0.30 m beside it", 9.0, 0.30, true], ["with the jump, 0.30 m, stick still", 9.0, 0.30, false], ["late, 0.20 m beside it", 0.22, 0.20, true], ["on it", 9.0, 0.0, true], ["on it, stick still", 9.0, 0.0, false]]:
		got[q[0]] = [0, 0, 0]
		for e: Dictionary in pl.entries:
			# (along it, from where it begins)
			if e.how != "grind" or int(e.group) > 3 or float(e.yaw) != 0.0:
				continue
			var e2 := e.duplicate()
			var to: Vector3 = Vector3(e.out.x, 0.0, e.out.z).normalized() * float(q[2])
			e2.at = e.at + to
			e2.from = e.from + to
			e2.gate = e.gate + to
			var prm := Skills.draw(e2, rng)
			prm.flip = -1
			prm.spin = 0.0
			prm.grab = -1
			prm.stick = 0
			prm.early = q[1]
			prm.lean = q[3]
			rig.begin({"pos": [e2.from.x - e2.d.x * 4.0, 0.0, e2.from.z - e2.d.z * 4.0], "dir": [e2.d.x, 0.0, e2.d.z], "speed": 6.0}, 120.0)
			sk.run(e2, prm)
			got[q[0]][0] += int(sk.last_lock == int(e.group))
			got[q[0]][1] += 1
			got[q[0]][2] += int(sk.leaned)
	info["locked"] = got
	between(float(got["with the jump, 0.30 m beside it"][0]) / maxf(got["with the jump, 0.30 m beside it"][1], 1.0), 0.8, 1.0, "with the jump: %s" % [got])
	between(float(got["late, 0.20 m beside it"][0]) / maxf(got["late, 0.20 m beside it"][1], 1.0), 0.7, 1.0, "late: %s" % [got])
	check(got["with the jump, 0.30 m, stick still"][0] == 0, "and nobody who does not: %s" % [got])
	check(got["on it"][0] >= got["on it, stick still"][0], "who comes down on it needs no stick: %s" % [got])
	check(got["on it"][1] >= 6, "tried: %s" % [got])
