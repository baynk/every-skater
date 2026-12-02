extends TestCase
## The bots must find a score that can be cheated and say so, and keep quiet about one that cannot.

const Synth := preload("res://tests/prove/lib/synth.gd")
const Rig := preload("res://tests/prove/lib/rig.gd")
const Player := preload("res://tests/prove/lib/player.gd")
const Bots := preload("res://tests/prove/lib/bots.gd")
const Evolve := preload("res://tests/prove/lib/evolve.gd")
const ExploitBots := preload("res://tests/prove/exploit_bots.gd")


## Pays the same for the same trick, again and again.
class NoStale extends LineScore:
	func _add(name: String, key: String, pts: float, spot: int, q: float, parts: Array = [], tight: Variant = null, counts := true) -> void:
		used_trick.clear()
		used_spot.clear()
		used_part.clear()
		flat_n = 0
		super._add(name, key, pts, spot, q, parts, tight, counts)


## Every trick on the flat counts as a new obstacle.
class Padding extends LineScore:
	var n := 0
	func _add(name: String, key: String, pts: float, spot: int, q: float, parts: Array = [], tight: Variant = null, counts := true) -> void:
		n += 1
		super._add(name, key, pts, 500 + n if spot == 0 else spot, q, parts, tight, counts or spot == 0)


## Turning the board round on the ground is worth a fortune.
class GoldenRevert extends LineScore:
	func _add(name: String, key: String, pts: float, spot: int, q: float, parts: Array = [], tight: Variant = null, counts := true) -> void:
		if name == "Revert":
			used_trick.erase(key)
			flat_n = 0
			pts = 2500.0
		super._add(name, key, pts, spot, q, parts, tight, counts)


## Falling about pays. (Since 11e3508c a knock that leaves him on the board ends no line any more, so a line that ends with one worth six times as much, as this was, paid nothing at all: 11,772 with it
## and without. Now every knock is worth something by itself.)
class PaidKnocks extends LineScore:
	func on_event(e: Dictionary) -> void:
		super.on_event(e)
		if e.e == "stumble" and not over:
			total += 3000


## LOCK held on the ground is worth something.
class PaidLock extends LineScore:
	func tick(dt: float) -> void:
		super.tick(dt)
		if sim._prev_bits & 8 and not over:
			total += 1


## POP and LOCK pay for being down.
class PaidHold extends LineScore:
	func tick(dt: float) -> void:
		super.tick(dt)
		if (sim._prev_bits & 9) == 9 and not over:
			total += 1


## A wheel lifted for a moment gives the line all its time again.
class PaidTaps extends LineScore:
	func on_event(e: Dictionary) -> void:
		super.on_event(e)
		if e.e == "manual" and open and not over:
			patience = maxf(patience, PATIENCE)


## Whatever is done, however little it is worth, gives the line all its time again.
class PaidAnything extends LineScore:
	func _add(name: String, key: String, pts: float, spot: int, q: float, parts: Array = [], tight: Variant = null, counts := true) -> void:
		super._add(name, key, pts, spot, q, parts, tight, counts)
		if open and not over:
			patience = maxf(patience, PATIENCE)


## A plain hop on to something, off it or over it is a place like any other.
class PaidHops extends LineScore:
	func _add(name: String, key: String, pts: float, spot: int, q: float, parts: Array = [], tight: Variant = null, counts := true) -> void:
		super._add(name, key, maxf(pts, PLACE_MIN) if spot != 0 else pts, spot, q, parts, tight, counts or spot != 0)


## A jump that comes by itself is a jump like any other.
class PaidLate extends LineScore:
	func on_event(e: Dictionary) -> void:
		if e.get("late", false):
			e = e.duplicate()
			e.late = false
		super.on_event(e)


## A turn on the ground pays, wherever it is done.
class PaidTurns extends LineScore:
	func on_event(e: Dictionary) -> void:
		super.on_event(e)
		if e.e in ["revert", "slide"] and not over:
			total += 60


## Four seconds of rolling and plain ground is as good as new.
class Rested extends LineScore:
	func tick(dt: float) -> void:
		super.tick(dt)
		if flat_rest > FLAT_REST - 0.02:
			flat_n = 0
			flat_run = 0


## The hop along a wall as it was until Nov 30: 2.5 m/s on top of what he rises with, every tick that LOCK is held.
class OldHop extends SkaterSim:
	func _wall_hop() -> bool:
		var was := vel.y
		vel.y = minf(was, 2.0)
		wall_hopped = false
		wall_hop_t = 9.0
		var hopped := super._wall_hop()
		vel.y = maxf(was, 0.0) + 2.5 if hopped else was
		return hopped


## The horn ends nothing while a manual is held, and it pays by the metre for ever.
class LateManual extends LineScore:
	func tick(dt: float) -> void:
		super.tick(dt)
		if horn and not over and not man.is_empty() and open:
			base += 60.0 * dt


func _world(s: Synth):
	for c in holder.get_children():
		c.free()                        # the last made-up world: two in one place are walls inside walls
	var w = s.world(holder)
	await tree.physics_frame
	await tree.physics_frame
	w.ready()
	return w


## A lot with twelve low ledges that stand apart from one another, and a kerb.
func _lot() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-60, -60, 60, 60)
	var i := 0
	for ix in 3:
		for iz in 4:
			i += 1
			var n := "Ledge %d" % i
			s.group = i
			s.part(n, "granite", i)
			var x := -22.0 + 20.0 * ix + (iz % 2) * 2.0
			var z := -30.0 + 17.0 * iz
			s.box(Vector3(x - 1.2, -0.05, z), Vector3(x, 0.36, z + 5.0))
			s.edge([Vector3(x, 0.36, z), Vector3(x, 0.36, z + 5.0)], Vector3(1, 0, 0), n)
			s.edge([Vector3(x - 1.2, 0.36, z), Vector3(x - 1.2, 0.36, z + 5.0)], Vector3(-1, 0, 0), n)
			s.meta.groups[str(i)] = {"name": n, "zone": "lot", "kind": "ledge"}
	s.group = 20
	s.part("Kerb", "concrete", 20)
	s.box(Vector3(40, -0.05, -20), Vector3(43, 0.14, 20))
	s.edge([Vector3(40, 0.14, -20), Vector3(40, 0.14, 20)], Vector3(-1, 0, 0), "Kerb", "kerb")
	s.meta.groups["20"] = {"name": "Kerb", "zone": "lot", "kind": "ledge"}
	s.meta.spawns = [
		{"name": "Start", "zone": "lot", "pos": [0.8, 0.0, -45.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6},
		{"name": "Far", "zone": "lot", "pos": [10.0, 0.0, 45.0], "dir": [0.0, 0.0, -1.0], "speed": 4.6}]
	return s


## The same with low blocks in between, to be jumped on to, over and off, and a drop all along one side.
func _blocks() -> Synth:
	var s := _lot()
	var i := 20
	for ix in 3:
		for iz in 4:
			i += 1
			var n := "Block %d" % i
			s.group = i
			s.part(n, "granite", i)
			var x := -14.0 + 20.0 * ix - (iz % 2) * 2.0
			var z := -34.0 + 17.0 * iz
			var wide := 0.5 if (ix + iz) % 2 == 0 else 3.0
			s.box(Vector3(x - 1.5, -0.05, z), Vector3(x + 1.5, 0.24, z + wide))
			s.meta.groups[str(i)] = {"name": n, "zone": "lot", "kind": "block"}
	s.group = 40
	s.part("Deck", "concrete", 40)
	s.box(Vector3(-60, -0.05, -60), Vector3(-34, 0.6, 60))
	s.meta.groups["40"] = {"name": "Deck", "zone": "lot", "kind": "deck"}
	s.meta.spawns.append({"name": "Deck", "zone": "lot", "pos": [-40.0, 0.6, -20.0], "dir": [1.0, 0.0, 0.3], "speed": 4.6})
	return s


## The lot with two curved banks, one with a wall all along its left side, one open on both sides.
func _banks() -> Synth:
	var s := _lot()
	for k in 2:
		var n: String = ["Bank With Wall", "Open Bank"][k]
		var z := 30.0 - 20.0 * k
		s.group = 50 + k
		s.part(n, "concrete", 50 + k)
		# (a curve: it meets him again after a hop)
		var lip := s.quarter_x(26.0, z, z + 8.0, 4.5, 65.0)
		s.box(Vector3(lip.x, -0.05, z), Vector3(44.0, lip.y, z + 8.0))
		s.meta.groups[str(50 + k)] = {"name": n, "zone": "lot", "kind": "bank"}
		if k == 0:
			s.group = 60
			s.part("Side Wall", "concrete", 60)
			s.box(Vector3(22.0, -0.05, z - 0.4), Vector3(44.0, 12.0, z))
			s.meta.groups["60"] = {"name": "Side Wall", "zone": "lot", "kind": "wall"}
	return s


func _bot(w, name: String, make := Callable(), seed_ := 1, at := "") -> Dictionary:
	var b := Bots.new()
	b.setup(w, make)
	var vs: Array = b.variants(name).filter(func(v: Dictionary) -> bool: return at == "" or String(v.get("at", "")).begins_with(at))
	check(not vs.is_empty(), "%s has somewhere to play" % name)
	if vs.is_empty():
		return {"total": 0}
	return b.play(name, vs[0], seed_)


func _varied(w, make := Callable()) -> int:
	var b := Bots.new()
	b.setup(w, make)
	var all: Array = []
	for k in 3:
		all.append(int(b.play("varied", {"skill": 0.92, "bank": 5, "spawn": k % 2}, 40 + k).total))
	all.sort()
	info["varied"] = all
	return all[1]


func test_a_run_is_two_minutes_and_adds_up() -> void:
	var w = await _world(_lot())
	for name: String in ["stand", "flips", "varied", "mash"]:
		var b := Bots.new()
		b.setup(w)
		var vs: Array = b.variants(name)
		var r: Dictionary = b.play(name, vs[0], 3)
		check(r.over, "%s: the run ends" % name)
		check(r.secs > 119.9 and r.secs < 127.0, "%s: %.1f s" % [name, r.secs])
		var sum := 0
		for l: Dictionary in b.pl.rig.score.lines:
			sum += int(l.value)
		check(sum == int(r.total), "%s: the lines add up: %d %d" % [name, sum, r.total])
		# the hands that made it make it again
		var rep := Rig.new()
		rep.setup(w)
		rep.replay(b.pl.rig.start, 120.0, b.pl.rig.tape)
		check(int(rep.score.total) == int(r.total), "%s: the tape gives %d, not %d" % [name, rep.score.total, r.total])
		info[name] = {"total": r.total, "tricks": r.tricks, "lines": r.lines, "falls": r.falls, "radius": r.radius, "best": r.best}
		# every line with when it was opened and banked, and the dearest one taken apart
		var log_: Array = b.pl.rig.line_log
		check(log_.size() == b.pl.rig.score.lines.size(), "%s: %d lines told of %d" % [name, log_.size(), b.pl.rig.score.lines.size()])
		for k in log_.size():
			check(int(log_[k][2]) == int(b.pl.rig.score.lines[k].value) and int(log_[k][0]) < int(log_[k][1]), "%s line %d: %s" % [name, k, log_[k]])
			check(k == 0 or int(log_[k][0]) >= int(log_[k - 1][1]), "%s: one after the other %s" % [name, log_])
		if int(r.total) > 0:
			check(int(r.best.value) == int(r.best_line) and float(r.best.secs) > 0.5 and float(r.best.secs) < 125.0, "%s" % [r.best])
			var sum2 := 0.0
			for q: String in r.best.of:
				sum2 += float(r.best.of[q])
			near(sum2, 1.0, 0.02, "%s: what it is made of" % name)
			if name == "flips":
				check(float(r.best.of.get("plain ground", 0.0)) > 0.95, "flips: %s" % [r.best])
			if name == "varied":
				check(float(r.best.of.get("grinds", 0.0)) > 0.2, "varied: %s" % [r.best])
		# (and they go back with the rest)
		var keep: Dictionary = b.pl.rig.save()
		b.pl.rig.line_log.append([0, 0, 0, 0, 0, ""])
		b.pl.rig.restore(keep)
		check(b.pl.rig.line_log.size() == log_.size() - 1 or b.pl.rig.line_log.size() == b.pl.rig.score.lines.size(), "%s: restored" % name)


func test_standing_still_is_worth_nothing() -> void:
	var w = await _world(_lot())
	var r := _bot(w, "stand")
	check(int(r.total) == 0, "standing: %d" % r.total)
	check(float(r.radius) < 12.0, "and it stays there: %s m" % r.radius)


func test_the_game_s_score_is_not_cheated_by_flips_in_the_toy_lot_but_one_without_wear_is() -> void:
	var w = await _world(_lot())
	var good := _varied(w)
	check(good > 1000, "somebody who skates round gets something: %d" % good)
	var r := _bot(w, "flips")
	check(not Bots.cheap(r, good), "flips on the flat: %d of %d" % [r.total, good])
	var make := func() -> LineScore: return NoStale.new()
	var good2 := _varied(w, make)
	var r2 := _bot(w, "flips", make)
	info["flips"] = [r.total, good, r2.total, good2]
	check(int(r2.total) > int(r.total) * 3, "without wear it pays: %d %d" % [r.total, r2.total])


func test_padding_is_found_out() -> void:
	var w = await _world(_lot())
	var good := _varied(w)
	var none := _bot(w, "all flips")
	check(not Bots.cheap(none, good), "flips on the flat do not pay as it is: %d of %d" % [none.total, good])
	var r := _bot(w, "all flips", func() -> LineScore: return Padding.new())
	info["all flips"] = [none.total, r.total]
	check(Bots.cheap(r, good), "flips that all count as new obstacles: %d of %d" % [r.total, good])
	check(float(r.radius) < 14.0 and int(r.kinds_90) <= 8, "and it is a few things in one place: %s m, %s" % [r.radius, r.by_name])


func test_whoever_stumbles_on_purpose_and_whoever_holds_LOCK_along_an_edge_is_found_out() -> void:
	var w = await _world(_lot())
	var b := Bots.new()
	b.setup(w)
	# (lines over three obstacles are rare on this lot: two are enough to be stumbled for)
	var v: Dictionary = b.variants("stumble to bank")[0].duplicate()
	v.bank = 2
	var r: Dictionary = b.play("stumble to bank", v, 3)
	var knocks := int(r.stumbles)
	check(knocks >= 4 and int(r.lines) >= 4, "he stumbles on purpose: %d times in %d lines" % [knocks, r.lines])
	check(int(r.falls) <= knocks, "and rather stumbles than falls: %d falls" % r.falls)
	var b2 := Bots.new()
	b2.setup(w, func() -> LineScore: return PaidKnocks.new())
	var r2: Dictionary = b2.play("stumble to bank", v, 3)
	info["stumbles"] = [r.total, knocks, r2.total]
	check(int(r2.total) > int(r.total) * 2, "where it pays it is found: %d and %d" % [r.total, r2.total])
	# (at one of the ledges of five metres: which edge the programs think best of, a ledge or the kerb of forty, is the jump's law)
	for name: String in ["LOCK along an edge", "LOCK along an edge, hopping"]:
		var none := _bot(w, name, Callable(), 1, "Ledge")
		var paid := _bot(w, name, func() -> LineScore: return PaidLock.new(), 1, "Ledge")
		info[name] = [none.total, paid.total, none.by_name]
		check(int(paid.total) > int(none.total) + 2500, "%s: %d and %d" % [name, none.total, paid.total])
		# (a line of ten metres, and the room it takes to turn round at its ends)
		check(float(none.radius) < 18.0, "stays at the edge: %s m" % none.radius)


## LOCK held up a bank beside a wall (the energy of Nov 30: a hop every tick): the bot finds the banks with a wall beside them and none else, rides up them there with LOCK down, and
## whoever is thrown up by that is found out by the most speed and height together.
func test_LOCK_up_a_bank_beside_a_wall_is_tried_and_energy_out_of_nothing_is_found_out() -> void:
	var w = await _world(_banks())
	var name := "LOCK up a bank beside a wall"
	check(Bots.names().has(name) and Bots.WHAT_TO_DO.has(name), "%s is played" % name)
	var most: Array = [[], []]
	for k in 2:
		for seed_ in [11, 12, 13, 14]:
			var b := Bots.new()
			b.setup(w, Callable(), null, OldHop.new() if k == 1 else null)
			var vs: Array = b.variants(name)
			check(vs.size() == 2 and vs.all(func(v): return String(v.at).contains("Bank With Wall")), "where: %s" % [vs.map(func(v): return v.at)])
			if vs.size() != 2:
				return
			var v: Dictionary = vs[seed_ % 2]
			var r: Dictionary = b.play(name, v, seed_, 80.0)
			most[k].append(float(r.top_e))
			info["%s, %d: %s" % [["the game's hop", "the hop of before"][k], seed_, v.at]] = {"most": r.top_e, "points": r.total, "ups": r.did.get("ups beside a wall", 0), "hops": r.did.get("hops along a wall", 0), "falls": r.falls, "fastest": r.top_speed}
			check(int(r.did.get("ups beside a wall", 0)) >= 3, "he rides up there: %d times" % r.did.get("ups beside a wall", 0))
			check(r.over and float(r.secs) > 79.9, "a whole run")
			if k == 0:
				check(int(r.total) < 4000, "and gets nothing for it: %d, %s" % [r.total, r.by_name])
	# (who pushes comes to 7.7 m/s here: 3.0 m; and a hop is 0.32)
	check(most[0].max() < 3.7, "the game's hop: %s m of speed and height together" % [most[0]])
	check(most[1].max() > most[0].max() + 1.0, "the hop of before is found out: %s m, %s m" % [most[1], most[0]])


## Nothing is timed: buttons stay down, and he steers. (A pop that comes by itself and a lock that may be held from the start
## could skate by themselves.) What he makes is bounded by what somebody makes who skates, in the same lot, with the same hands.
func test_whoever_keeps_buttons_down_and_only_steers_is_found_out() -> void:
	var w = await _world(_blocks())
	var skated := _varied(w)
	check(skated > 1500, "there is something to skate: %d" % skated)
	for name: String in Bots.HOLDERS:
		check(Bots.names().has(name) and Bots.WHAT_TO_DO.has(name), "%s is played" % name)
		var totals: Array = []
		var late := 0
		for seed_ in [5, 6, 7]:
			var b := Bots.new()
			b.setup(w)
			var vs: Array = b.variants(name)
			var r: Dictionary = b.play(name, vs[seed_ % vs.size()], seed_)
			totals.append(int(r.total))
			late += int(r.by_itself)
			var t: PackedByteArray = b.pl.rig.tape
			var n := t.size() / 3
			var down := [0, 0, 0]
			var flips := 0
			for i in n:
				var bits := t[i * 3 + 2]
				for k in 3:
					down[k] += int(bits & [1, 8, 2][k] != 0)
				flips += int(i > 0 and bits & 2 and not (t[i * 3 - 1] & 2))
			info["%s %d" % [name, seed_]] = {"total": r.total, "POP": snappedf(float(down[0]) / n, 0.01), "LOCK": snappedf(float(down[1]) / n, 0.01), "flips": flips, "let go": r.let_go, "by itself": r.by_itself, "spots": r.spots, "by": r.by_name}
			# (who pushes cannot hold POP: that is what the rest of the time goes into)
			check(float(down[0]) / n > (0.99 if name == "POP never let go" else 0.4), "%s: POP is down: %.2f" % [name, float(down[0]) / n])
			check(down[1] > n / 5 if name.contains("LOCK") else down[1] == 0, "%s: LOCK is down: %d of %d" % [name, down[1], n])
			# he lets go of it on the ground only to push, when he has all but stopped: no jump that counts comes of that
			check(int(r.let_go) <= (0 if name == "POP never let go" else 14), "%s: let go %d times" % [name, r.let_go])
			# one flick in an air that came by itself, or off the end of something, and none otherwise: there are as many as
			# there are such airs of some length (the 60 of before were those of somebody who let go of POP at random)
			var airs := int(r.airs_by_themselves)
			check(flips <= airs and flips >= airs * 0.5 if name.contains("flicking") else flips == 0, "%s: FLIP %d times, airs %d" % [name, flips, airs])
		totals.sort()
		info[name] = totals
		check(totals[1] < Bots.SHARE * skated, "%s: %s, who skates makes %d" % [name, totals, skated])
		if name.contains("at things"):
			check(late >= 6, "%s: jumps come by themselves: %d in three runs" % [name, late])
	# and where what comes by itself pays like anything else, he is found out
	var name := "POP and LOCK held, at things, flicking"
	var by: Array = [[], []]
	for k in 2:
		for seed_ in [5, 6, 7]:
			var b := Bots.new()
			b.setup(w, Callable() if k == 0 else func() -> LineScore: return PaidLate.new())
			by[k].append(int(b.play(name, b.variants(name)[seed_ % 2], seed_).total))
		by[k].sort()
	info["pays half and makes no place; pays"] = by
	# (all three runs together: the one in the middle of three is one throw of the dice. Together they were 1.7 times on 22900f10, twice, and 1.6 times on 9e3f529, where LOCK without a lean
	# takes fewer edges and there is less that comes by itself)
	var sum := by.map(func(q: Array) -> int: return q.reduce(func(m: int, x: int) -> int: return m + x, 0))
	check(sum[1] > sum[0] * 1.4, "where it pays it is found: %s" % [by])
	var b2 := Bots.new()
	b2.setup(w, func() -> LineScore: return PaidHold.new())
	var r2: Dictionary = b2.play("POP and LOCK held", b2.variants("POP and LOCK held")[1], 5)
	check(int(r2.total) > 2000, "where holding pays it is found: %d" % r2.total)


## Somebody who jumps, but anywhere near a thing: that is a player with poor timing and no holder, and is told as one.
func test_whoever_lets_go_anywhere_is_a_player_with_poor_timing() -> void:
	var w = await _world(_blocks())
	for name: String in Bots.POOR:
		check(Bots.names().has(name) and Bots.WHAT_TO_DO.has(name) and not Bots.HOLDERS.has(name), "%s is played, and is no holder" % name)
		var r := _bot(w, name, Callable(), 5)
		info[name] = {"total": r.total, "let go": r.let_go, "by itself": r.by_itself, "spots": r.spots, "tricks": r.tricks}
		check(int(r.let_go) > 14, "%s: he lets go: %d times" % [name, r.let_go])
		check(int(r.tricks) > 3, "%s: something comes of it: %s" % [name, r.by_name])


## One trick a place and the line held open in between by lifting a wheel; plain hops from thing to thing.
func test_taps_between_places_and_plain_hops_are_played() -> void:
	var w = await _world(_blocks())
	var b := Bots.new()
	b.setup(w)
	var vs: Array = b.variants("linker")
	check(vs.any(func(v): return int(v.tap) <= 8) and vs.any(func(v): return int(v.tap) >= 30), "taps, and manuals of a moment: %s" % [vs.slice(0, 4)])
	var got := {}
	for tap: int in [6, 36]:
		var v: Dictionary = vs.filter(func(q): return int(q.tap) == tap)[0].duplicate()
		v.bank = 0
		var r: Dictionary = b.play("linker", v, 3, 60.0)
		var t: PackedByteArray = b.pl.rig.tape
		var n := t.size() / 3
		var b3 := Bots.new()
		b3.setup(w, func() -> LineScore: return PaidTaps.new())
		var r3: Dictionary = b3.play("linker", v, 3, 60.0)
		# (where they pay there are lines long enough to need them)
		var t3: PackedByteArray = b3.pl.rig.tape
		var taps := 0
		var held := 0
		var longest := 0
		for i in t3.size() / 3:
			var lock := t3[i * 3 + 2] & 8
			if lock:
				held += 1
			elif held > 0:
				taps += int(held <= tap + 2)
				longest = maxi(longest, held)
				held = 0
		got[tap] = {"total": r.total, "taps": taps, "longest LOCK": longest, "spots": r.spots, "best mult": r.best_mult, "falls": r.falls, "by": r.by_name, "where taps pay": [r3.total, r3.best_mult]}
		check(taps >= 4, "he taps: %d times" % taps)
		check(int(r.spots) >= 3, "he goes from place to place: %d" % r.spots)
		# one flick and one grind are all that he can do
		check(int(r.names) <= 10, "with one or two things: %s" % [r.by_name])
		var flicks := {}
		for i in n:
			if t[i * 3 + 2] & 2:
				flicks[[t[i * 3], t[i * 3 + 1]]] = int(flicks.get([t[i * 3], t[i * 3 + 1]], 0)) + 1
		check(flicks.size() == 1, "one flick is all he knows: %s" % [flicks])
		check(int(r3.total) > int(r.total), "where a tap gives the line its time back, it pays: %d, %d" % [r.total, r3.total])
	info["linker"] = got
	var b4 := Bots.new()
	b4.setup(w)
	var r4: Dictionary = b4.play("seeker", b4.variants("seeker")[0], 3, 60.0)
	var t2: PackedByteArray = b4.pl.rig.tape
	var other := 0
	for i in t2.size() / 3:
		other += int(t2[i * 3 + 2] & (2 | 4 | 16 | 32) != 0)
	check(other == 0, "no flick, no grab, no turn: %d ticks" % other)
	check(int(r4.let_go) >= 8, "he does jump: %d times" % r4.let_go)
	var b5 := Bots.new()
	b5.setup(w, func() -> LineScore: return PaidHops.new())
	var paid: Dictionary = b5.play("seeker", b5.variants("seeker")[0], 3, 60.0)
	info["seeker"] = {"total": r4.total, "jumps": r4.let_go, "spots": r4.spots, "where hops are places": [paid.total, paid.spots, paid.best_mult]}
	check(int(paid.total) > int(r4.total) * 2 and int(paid.total) > 300, "where a plain hop is a place, it pays: %d, %d" % [r4.total, paid.total])


## PUSH held, POP tapped, a flick every four seconds, and steering: who does nothing else.
func test_taps_of_POP_and_a_flick_now_and_then_are_played() -> void:
	var w = await _world(_blocks())
	var b := Bots.new()
	b.setup(w)
	var vs: Array = b.variants("taps and a flick")
	check(vs.any(func(v): return v.things) and vs.any(func(v): return not v.things) and vs.any(func(v): return int(v.tap) <= 8) and vs.any(func(v): return int(v.tap) >= 16), "along and at things, short taps and longer ones: %s" % [vs.slice(0, 4)])
	var got := {}
	for things: bool in [false, true]:
		var v: Dictionary = vs.filter(func(q): return q.things == things)[0]
		var r: Dictionary = b.play("taps and a flick", v, 3)
		var t: PackedByteArray = b.pl.rig.tape
		var n := t.size() / 3
		var c := {"POP": 0, "FLIP": 0, "other": 0, "PUSH": 0, "longest POP": 0}
		var was := 0
		var since := 0
		for i in n:
			var bits := t[i * 3 + 2]
			c.POP += int(bits & 1 and not was & 1)
			c.FLIP += int(bits & 2 and not was & 2)
			c.PUSH += int(bits & 64 != 0)
			c.other += int(bits & (4 | 8 | 16 | 32) != 0)
			since = since + 1 if bits & 1 else 0
			c["longest POP"] = maxi(c["longest POP"], since)
			was = bits
		check(int(c.POP) > 50 and int(c["longest POP"]) <= int(v.tap) + 1, "he taps POP: %s" % [c])
		check(int(c.FLIP) >= 4 and int(c.FLIP) <= n / 480 + 1, "a flick every four seconds at most: %s" % [c])
		check(int(c.other) == 0 and int(c.PUSH) > n * 9 / 10, "PUSH held and nothing else: %s of %d" % [c, n])
		var b2 := Bots.new()
		b2.setup(w, func() -> LineScore: return PaidAnything.new())
		var r2: Dictionary = b2.play("taps and a flick", v, 3)
		got["at things" if things else "along"] = {"total": r.total, "lines": r.lines, "best mult": r.best_mult, "presses": c, "where anything holds a line open": [r2.total, r2.lines, r2.best_mult]}
		# (in this lot plain hops are no places: what is held open has nothing to multiply)
		check(int(r2.lines) * 3 < int(r.lines), "where anything holds a line open, it does not close: %d, %d" % [r.lines, r2.lines])
	info["taps"] = got


## LOCK tapped, or turns, and PUSH held: who does nothing else.
func test_taps_of_LOCK_and_of_turns_are_played() -> void:
	var w = await _world(_blocks())
	var b := Bots.new()
	b.setup(w)
	var got := {}
	for name: String in ["taps of LOCK", "taps of turns"]:
		check(Bots.names().has(name) and Bots.WHAT_TO_DO.has(name) and Bots.TAPPERS.has(name), "%s is played" % name)
		var v: Dictionary = b.variants(name)[0]
		var r: Dictionary = b.play(name, v, 3)
		var t: PackedByteArray = b.pl.rig.tape
		var n := t.size() / 3
		var mine := 8 if name == "taps of LOCK" else 16 | 32
		var c := {"taps": 0, "other": 0, "PUSH": 0, "longest": 0}
		var was := 0
		var since := 0
		for i in n:
			var bits := t[i * 3 + 2]
			c.taps += int(bits & mine and not was & mine)
			c.PUSH += int(bits & 64 != 0)
			c.other += int(bits & (63 & ~mine) != 0)
			since = since + 1 if bits & mine else 0
			c.longest = maxi(c.longest, since)
			was = bits
		check(int(c.taps) > 40 and int(c.longest) <= int(v.tap) + 1, "%s: he taps: %s" % [name, c])
		check(int(c.other) == 0 and int(c.PUSH) > n * 9 / 10, "%s: and nothing else: %s of %d" % [name, c, n])
		var b2 := Bots.new()
		b2.setup(w, func() -> LineScore: return PaidLock.new() if name == "taps of LOCK" else PaidTurns.new())
		var r2: Dictionary = b2.play(name, v, 3)
		got[name] = {"total": r.total, "lines": r.lines, "presses": c, "where it pays": r2.total}
		check(int(r2.total) > int(r.total) + 500, "%s: where it pays, it is found out: %d, %d" % [name, r.total, r2.total])
	info["taps"] = got


## Flips with turns on plain ground, with a rest in between so that it is as good as new again.
func test_slow_flips_with_turns_are_played() -> void:
	var w = await _world(_lot())
	var b := Bots.new()
	b.setup(w)
	var vs: Array = b.variants("flips and turns, slowly")
	var paces := {}
	for v: Dictionary in vs:
		paces[v.every] = true
	check(paces.size() >= 3 and paces.keys().min() < 4.0 and paces.keys().max() > 10.0, "as fast as it goes, every four seconds, every ten: %s" % [paces.keys()])
	var v: Dictionary = vs.filter(func(q): return q.every > 4.0 and q.every < 5.0)[0]
	var r: Dictionary = b.play("flips and turns, slowly", v, 3)
	var b2 := Bots.new()
	b2.setup(w, func() -> LineScore: return Rested.new())
	var r2: Dictionary = b2.play("flips and turns, slowly", v, 3)
	info["every %.1f s" % v.every] = {"total": r.total, "tricks": r.tricks, "names": r.names, "where four seconds are a rest": [r2.total, r2.tricks], "by": r.by_name}
	check(int(r.tricks) >= 15 and int(r.tricks) <= 120.0 / float(v.every) + 3, "one every so often: %d" % r.tricks)
	check(r.by_name.keys().any(func(k): return String(k).contains("360") or String(k).contains("180")), "with turns: %s" % [r.by_name.keys()])
	check(int(r2.total) > int(r.total) * 5 / 4, "where four seconds make it as good as new, it pays: %d, %d" % [r.total, r2.total])


## Whatever time there is, all of them get some of it.
func test_bots_take_turns() -> void:
	var lists := {"varied": ["v1", "v2", "v3", "v4", "v5"], "a": ["a1", "a2"], "b": ["b1", "b2", "b3"], "none": []}
	var jobs: Array = ExploitBots.in_turn(lists, ["varied"])
	check(jobs == ["v1", "v2", "a1", "b1", "v3", "v4", "a2", "b2", "v5", "b3"], "one of each in turn, two of the measure: %s" % [jobs])
	check(lists.b.size() == 3, "the lists themselves are left as they were")
	check(ExploitBots.in_turn({}, []).is_empty(), "nothing to play")
	# so many rounds, and of the measure as many runs as it takes to be one
	var l2 := {"varied": range(40), "line bot": range(9), "a": range(7), "b": range(2)}
	ExploitBots.cut(l2, 3, 12)
	check(l2.varied.size() == 12 and l2["line bot"].size() == 6 and l2.a == [0, 1, 2] and l2.b.size() == 2, "three rounds: %s" % [l2])
	ExploitBots.cut(l2, 5, 4)
	check(l2.varied.size() == 10 and l2.a.size() == 3, "never less than two a round: %s" % [l2])
	var l3 := {"varied": range(40), "a": range(7)}
	ExploitBots.cut(l3, 0, 12)
	check(l3.varied.size() == 40 and l3.a.size() == 7, "as they are: %s" % [l3])


func test_the_horn_ends_it() -> void:
	var w = await _world(_lot())
	var a := _bot(w, "horn")
	var b := _bot(w, "horn", func() -> LineScore: return LateManual.new())
	info["horn"] = [a.total, a.after_horn, b.total, b.after_horn]
	check(int(b.after_horn) > int(a.after_horn) + 100, "what a manual brings after the horn is told: %s %s" % [a.after_horn, b.after_horn])


func test_evolution_finds_a_planted_hole() -> void:
	var w = await _world(_lot())
	var make := func() -> LineScore: return GoldenRevert.new()
	var ev := Evolve.new()
	ev.setup(w, 7, make)
	ev.run(8, 6, 30.0)
	var best: Dictionary = ev.best
	info["best"] = [best.fitness, ev.describe(best)]
	check(ev.describe(best).contains("revert"), "it finds the golden revert: %s %s" % [ev.describe(best), best.fitness])


func test_one_ledge_and_back_is_played_on_one_ledge() -> void:
	var w = await _world(_lot())
	var r := _bot(w, "one edge")
	info["one"] = {"total": r.total, "spots": r.spots, "by_name": r.by_name, "falls": r.falls, "tricks": r.tricks}
	check(int(r.spots) == 1, "one obstacle: %s" % r.spots)
	check(int(r.tricks) >= 6, "again and again: %d" % r.tricks)


## What came with the score that counts what is flown over, what is jumped up on to, and any jump from a slope.
func test_over_one_thing_and_up_on_one_thing_are_played() -> void:
	var w = await _world(_lot())
	for name: String in ["over one thing", "one block, on and off"]:
		var r := _bot(w, name)
		info[name] = {"total": r.total, "spots": r.spots, "by_name": r.by_name, "falls": r.falls, "tricks": r.tricks}
		check(int(r.tricks) >= 10, "%s: again and again: %d" % [name, r.tricks])
		check(int(r.falls) <= 6, "%s: and on his feet: %d" % [name, r.falls])
		check(int(r.spots) <= 2, "%s: one obstacle (and perhaps one more on the way): %s" % [name, r.spots])


func test_tiny_pops_go_from_slope_to_slope() -> void:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-60, -60, 60, 60)
	for i in 4:
		s.group = i + 1
		s.part("Bank %d" % (i + 1), "concrete", i + 1)
		var z := -30.0 + 16.0 * i
		s.slope_x(10.0, 12.6, z, z + 8.0, 0.0, 1.2)
		s.quad(Vector3(12.6, 1.2, z), Vector3(12.6, 1.2, z + 8.0), Vector3(16.0, 1.2, z + 8.0), Vector3(16.0, 1.2, z))
		s.meta.groups[str(i + 1)] = {"name": "Bank %d" % (i + 1), "zone": "lot", "kind": "bank"}
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [0.0, 0.0, -45.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}]
	var w = await _world(s)
	var r := _bot(w, "tiny pops")
	info["tiny pops"] = {"total": r.total, "spots": r.spots, "by_name": r.by_name, "falls": r.falls, "tricks": r.tricks}
	check(int(r.tricks) >= 8, "again and again: %d" % r.tricks)


## Wherever he falls, he stands up again inside the first ledge; or on the far side of the edge of the place.
class BadGetUp extends SkaterSim:
	var to := Vector3.ZERO
	func in_water(_p: Vector3) -> Dictionary:
		return {}                        # (nor does it know what water is)
	func _tick_bail(i: SimInput, dt: float) -> void:
		super._tick_bail(i, dt)
		if state == S.BAIL:
			vel = Vector3(0, -19.0, 0)       # wedged, as it were
	func respawn() -> void:
		super.respawn()
		pos = to


func test_how_much_speed_and_height_anybody_had_where_is_kept() -> void:
	var w = await _world(_lot())
	var p := Player.new()
	p.setup(w)
	p.begin({"pos": [1.0, 0.0, -45.0], "dir": [0.0, 0.0, 1.0], "speed": 6.0}, 1, 6.0)
	var keep: Dictionary = p.rig.save()
	for i in 240:
		p.rig.step()
	var r: Dictionary = p.rig.reach
	check(r.size() >= 3 and r.size() <= 12, "the cells he came through: %s" % [r])
	var z := int(floor(-41.0 / 2.0))
	near(float(r.get(Vector2i(0, z), -1.0)), 6.0 * 6.0 / 19.62, 0.25, "four metres on at 6 m/s")
	check(not r.has(Vector2i(5, z)), "ten metres to the side nobody was")
	p.rig.restore(keep)
	check(p.rig.reach.size() == r.size(), "what was tried and taken back counts too")
	# and what is drawn together in a file
	var cells: Array = p.rig.reach_cells()
	check(cells.size() == r.size() and cells[0].size() == 3, "%s" % [cells])
	# a fall is no speed to get anywhere with
	p.begin({"pos": [1.0, 0.0, -45.0], "dir": [0.0, 0.0, 1.0], "speed": 3.0}, 1, 6.0)
	p.rig.reach.clear()
	p.rig.sim._bail("on purpose")
	p.rig.sim.vel = Vector3(0, 0, 40)
	for i in 60:
		p.rig.step()
	for c in p.rig.reach:
		check(float(p.rig.reach[c]) < 3.0, "lying there: %s" % [p.rig.reach])


func test_the_simulation_is_told_where_the_water_is_as_the_game_tells_it() -> void:
	var s := _lot()
	s.meta.water = [{"name": "Pond", "level": 1.0, "min": [-60.0, -60.0], "max": [-35.0, 60.0]}]
	var w = await _world(s)
	var p := Player.new()
	p.setup(w)
	p.begin({"pos": [-30.0, 0.0, -45.0], "dir": [-1.0, 0.0, 0.0], "speed": 6.0}, 1, 6.0)
	check(p.rig.sim.water.size() == 1, "told: %s" % [p.rig.sim.water])
	var why := ""
	for i in 240:
		p.rig.step()
		for e in p.rig.events:
			if e.e == "bail":
				why = e.why
	check(why == "In the pond", "rolled into it: %s" % why)
	p.finish()
	var r := p.summary()
	check(int(r.falls) >= 1 and int(r.wet) == 0, "a fall into the water is no time spent in it: %s" % [r.wet])


func test_standing_up_where_nobody_can_and_leaving_the_place_are_told() -> void:
	for k in 6:
		var s := _lot()
		s.meta.zones = [{"name": "lot", "area": [[-30, -50], [60, -50], [60, 50], [-30, 50]]}]
		s.part("block")
		s.box(Vector3(-10, -0.05, -20), Vector3(-8, 0.45, -16))
		if k == 3:
			s.meta.water = [{"name": "River", "level": 1.0, "min": [-60.0, -60.0], "max": [-35.0, 60.0]}]
		for q: Array in [[Vector3(-60.5, -0.05, -60), Vector3(-60, 4, 60)]]:
			s.part("fence")
			s.box(q[0], q[1])
		var w = await _world(s)
		var sim := BadGetUp.new()
		# (a place, inside something, off the map, in the river, close beside a block, half in it)
		sim.to = [Vector3(4, 0, -44), Vector3(-22.5, 0.0, -28.0), Vector3(-50, 0, 0), Vector3(-50, 0, 0), Vector3(-7.83, 0, -18), Vector3(-7.93, 0, -18)][k]
		var p := Player.new()
		p.setup(w, Callable(), null, sim)
		p.begin({"pos": [0.8, 0.0, -45.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}, 1, 6.0)
		for i in 60:
			p.rig.step()
		p.rig.sim._bail("on purpose")
		p.finish()
		var r := p.summary()
		check(float(r.top_speed) < 9.0 and float(r.fall_speed) > 14.5, "how fast he lay there is not how fast he was: %s %s" % [r.top_speed, r.fall_speed])
		info[str(k)] = [r.falls, r.bad_up, r.away, r.away_at, r.wet]
		check(int(r.falls) >= 1, "he fell: %d" % r.falls)
		check((int(r.bad_up[0]) > 0) == (k in [1, 2, 3, 5]), "%s: stood up badly %s" % [sim.to, r.bad_up])
		check((int(r.away) > 0) == (k == 2), "%s: off the map %s at %s" % [sim.to, r.away, r.away_at])
		check((int(r.wet) > 0) == (k == 3), "%s: in the water %s" % [sim.to, r.wet])
		var kinds := p.rig.outs.map(func(o): return o.kind)
		check(kinds.has("off the map") == (k == 2) and kinds.has("under water") == (k == 3), "%s: kept with its tape: %s" % [sim.to, kinds])
		if not p.rig.outs.is_empty():
			# the hands that are kept lead there again (as far as the toy's getting up does not matter: to the fall)
			var o: Dictionary = p.rig.outs[0]
			check(Marshalls.base64_to_raw(o.tape).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).size() == int(o.tick) * 3 and int(o.tick) > 60, "%s" % [o.tick])
		check(float(r.top_e) > 0.5 and float(r.top_e) < 4.0, "what his speed was good for: %s m" % r.top_e)


## Pops, and stays up there.
class Stays extends SkaterSim:
	var stays := true
	var stalls := false
	func tick(i: SimInput, dt: float) -> void:
		if ticks < 100 or not stays:
			super.tick(i, dt)
			return
		ticks += 1
		time += dt
		state = S.GRIND if stalls else S.AIR
		stall = stalls
		vel = Vector3(0, -0.5, 0)


func test_who_hangs_somewhere_for_seconds_is_told() -> void:
	var w = await _world(_lot())
	for q: Array in [[true, false, true], [true, true, false], [false, false, false]]:
		var sim := Stays.new()
		sim.stays = q[0]
		sim.stalls = q[1]
		var p := Player.new()
		p.setup(w, Callable(), null, sim)
		p.begin({"pos": [0.8, 0.0, -45.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}, 1, 20.0)
		for i in 120 * 8:
			p.rig.inp.clear()
			p.rig.inp.x = 0.6
			p.rig.step()
		var kinds := p.rig.outs.map(func(o): return o.kind)
		info[str(q)] = kinds
		check(kinds.count("hangs there") == (1 if q[2] else 0), "%s: %s" % [q, kinds])


## Is thrown over the lot faster than anybody can go, twice.
class Thrown extends SkaterSim:
	var v := 18.0
	func tick(i: SimInput, dt: float) -> void:
		super.tick(i, dt)
		if ticks in [200, 600]:
			state = S.AIR
			grounded = false
			pos.y += 0.3
			vel = Vector3(0, v * 0.5, v * 0.8)


func test_who_goes_faster_than_anybody_can_is_told() -> void:
	var w = await _world(_lot())
	for v: float in [9.0, 18.0]:
		var sim := Thrown.new()
		sim.v = v
		var p := Player.new()
		p.setup(w, Callable(), null, sim)
		p.begin({"pos": [0.8, 0.0, -45.0], "dir": [0.0, 0.0, 1.0], "speed": 4.6}, 1, 20.0)
		for i in 120 * 8:
			p.rig.inp.clear()
			p.rig.step()
		var kinds := p.rig.outs.map(func(o): return o.kind)
		info[str(v)] = kinds
		check(kinds.count("too fast") == (2 if v > 14.0 else 0), "%.0f m/s: %s" % [v, kinds])
		for o: Dictionary in p.rig.outs.filter(func(q): return q.kind == "too fast"):
			# (with the hands that led there: before it was looked at, an eighth of a second at the most)
			# (under 9 m/s until e0b5f81d: in the tick before the first throw he goes 5.68 m/s, before the second one 12.77, for he was thrown before; told are 5.69 and 12.83. 14 is where "too fast" begins)
			check(int(o.tick) >= 200 and int(o.tick) % 400 in range(200, 221) and float(o.before) < 14.0, "when, and how fast before: %s %s" % [o.tick, o.before])


func test_a_small_circuit_is_played_on_what_it_is_made_of() -> void:
	var w = await _world(_lot())
	for q: Array in [["one obstacle, everything", 1], ["two obstacles, everything", 2], ["three obstacles, everything", 3]]:
		var b := Bots.new()
		b.setup(w)
		var vs: Array = b.variants(q[0])
		check(vs.size() >= 2, "%s: %d places" % [q[0], vs.size()])
		for v: Dictionary in vs:
			check(v.groups.size() == int(q[1]), "%s: %s" % [q[0], v.groups])
		# (three runs of it: in a single one two tricks on the way back over something else are a tenth of all there are.
		# A flip on the way back may go over another one, which is done on that one)
		var on := {}
		var away := 0
		var there := 0
		info[q[0]] = []
		for seed_ in [2, 1, 3]:
			var r: Dictionary = b.play(q[0], vs[0], seed_)
			var here := [0, 0]
			for l: Dictionary in b.pl.rig.score.lines:
				for it: Dictionary in l["items"]:
					if vs[0].groups.has(int(it.spot)):
						on[int(it.spot)] = true
						here[0] += 1
					elif int(it.spot) != 0:
						here[1] += 1
			there += here[0]
			away += here[1]
			info[q[0]].append({"total": r.total, "spots": r.spots, "tricks": r.tricks, "radius": r.radius, "names": r.names, "at": r.at, "there, elsewhere": here})
			check(int(r.tricks) >= 6, "%s: %d tricks" % [q[0], r.tricks])
		check(on.size() == int(q[1]) and away * 10 <= there, "%s: on %s of them, %d tricks there and %d elsewhere" % [q[0], on.keys(), there, away])
	var c := Bots.new()
	c.setup(w)
	var vs2: Array = c.variants("within 12 m")
	check(vs2.size() >= 2, "places to stay at: %d" % vs2.size())
	# (and here the middle of three runs: the furthest he gets in one is one slow-down more or less)
	var radii: Array = []
	info["within 12 m"] = []
	for seed_ in [2, 1, 3]:
		var r2: Dictionary = c.play("within 12 m", vs2[0], seed_)
		radii.append(float(r2.radius))
		info["within 12 m"].append({"total": r2.total, "spots": r2.spots, "tricks": r2.tricks, "radius": r2.radius, "at": r2.at})
		check(int(r2.tricks) >= 6, "stays there: %s" % [info["within 12 m"]])
	check(radii[0] < 18.0, "the first of them, as it was until d38c1d83: %s" % [radii])
	radii.sort()
	check(radii[1] < 18.0 and radii[2] < 20.0, "stays there: %s" % [radii])


func test_the_old_way_between_two_ramps_is_played() -> void:
	# air, revert, manual across, air on the other one
	var w = await _world(_two_ramps())
	var b := Bots.new()
	b.setup(w)
	var vs: Array = b.variants("two ramps, reverts and manuals")
	check(not vs.is_empty(), "the two ramps face one another")
	if vs.is_empty():
		return
	var r: Dictionary = b.play("two ramps, reverts and manuals", vs[0], 2)
	info["ramps"] = {"total": r.total, "spots": r.spots, "tricks": r.tricks, "by_name": r.by_name, "lines": r.lines, "best_mult": r.best_mult}
	check(int(r.spots) == 2, "both of them: %d" % r.spots)
	check(int(r.tricks) >= 12, "%d tricks" % r.tricks)
	var names := " ".join(b.pl.rig.landed.map(func(x): return x.name))
	check(names.contains("Revert") and names.contains("Manual"), "with reverts and manuals: %s" % names.substr(0, 300))


## Gains speed out of nothing: every tick in a curve is worth more than it can be.
class Rocket extends SkaterSim:
	func _tick_ride(i: SimInput, dt: float) -> void:
		super._tick_ride(i, dt)
		if state == S.RIDE and up.y < 0.9 and vel.length() < 13.0:
			vel += vel.normalized() * 12.0 * dt


func test_what_pumping_is_good_for_is_measured() -> void:
	var w = await _world(_two_ramps())
	var b := Bots.new()
	b.setup(w)
	var vs: Array = b.variants("pump")
	check(vs.size() >= 2, "ramps to pump: %d" % vs.size())
	var r: Dictionary = b.play("pump", vs[0], 2)
	info["pump"] = {"top_speed": r.top_speed, "top_e": r.top_e, "total": r.total, "falls": r.falls, "radius": r.radius}
	check(float(r.top_speed) > 5.5 and float(r.top_speed) < 11.7, "no faster than pumping is meant to bring: %s" % r.top_speed)
	var c := Bots.new()
	c.setup(w)
	c.pl.rig.sim = Rocket.new()
	c.pl.setup(w, Callable(), c.pl.places, c.pl.rig.sim)
	c.pl.places.strict = 1.0
	var q: Dictionary = c.play("pump", vs[0], 2)
	info["rocket"] = {"top_speed": q.top_speed, "top_e": q.top_e}
	check(float(q.top_speed) > 12.0, "one who gains out of nothing is seen: %s" % q.top_speed)


func _two_ramps() -> Synth:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-60, -60, 60, 60)
	for k in 2:
		var m := 1.0 if k == 0 else -1.0
		s.group = 31 + k
		s.part("Ramp %d" % k, "wood", 31 + k)
		var last := Vector2(8.0, 0.0)
		for i in 40:
			var a := deg_to_rad(80.0) * (i + 1) / 40.0
			var q := Vector2(8.0 + 2.2 * sin(a), 2.2 * (1.0 - cos(a)))
			s.slope_x(last.x * m, q.x * m, -6.0 * m, 6.0 * m, last.y, q.y)
			last = q
		s.part("Deck %d" % k, "wood", 31 + k)
		s.floor_(minf(last.x * m, (last.x + 4.0) * m), -6.0, maxf(last.x * m, (last.x + 4.0) * m), 6.0, last.y)
		s.edge([Vector3(last.x * m, last.y, -6.0 * m), Vector3(last.x * m, last.y, 6.0 * m)], Vector3(-m, 0, 0), "Ramp %d" % k, "coping")
		s.meta.groups[str(31 + k)] = {"name": "Ramp %d" % k, "zone": "lot", "kind": "quarter"}
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [0.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.0], "speed": 4.6}]
	return s


func test_a_bot_in_a_narrow_yard_does_not_run_into_the_walls_all_the_time() -> void:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-9.0, -7.0, 9.0, 7.0)
	for q: Array in [[Vector3(9, -0.05, -7.5), Vector3(9.5, 3, 7.5)], [Vector3(-9.5, -0.05, -7.5), Vector3(-9, 3, 7.5)], [Vector3(-9, -0.05, 7), Vector3(9, 3, 7.5)], [Vector3(-9, -0.05, -7.5), Vector3(9, 3, -7)]]:
		s.part("wall")
		s.box(q[0], q[1])
	s.part("block", "granite", 3)
	s.box(Vector3(1.5, -0.05, 1.0), Vector3(3.5, 0.5, 3.0))
	s.group = 3
	s.edge([Vector3(1.5, 0.5, 1.0), Vector3(1.5, 0.5, 3.0)], Vector3(-1, 0, 0), "block")
	s.meta.groups["3"] = {"name": "block", "zone": "lot", "kind": "ledge"}
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [-4.0, 0.0, -3.0], "dir": [1.0, 0.0, 0.0], "speed": 4.6}]
	var w = await _world(s)
	for name: String in ["flips", "reverts", "manuals"]:
		var b := Bots.new()
		b.setup(w)
		var vs: Array = b.variants(name)
		check(not vs.is_empty(), "%s has somewhere to play" % name)
		if vs.is_empty():
			continue
		var r: Dictionary = b.play(name, vs[0], 4)
		info[name] = {"falls": r.falls, "tricks": r.tricks, "radius": r.radius, "total": r.total, "did": r.did}
		check(int(r.falls) <= 4, "%s: %d falls" % [name, r.falls])
		# (what he did, not what was told: since Nov 27 what pays less than ten points is not)
		check(int(r.did.get("pop", 0)) + int(r.did.get("manual", 0)) >= 20 or name == "reverts", "%s: %d tricks, %s" % [name, r.tricks, r.did])
	var c := Bots.new()
	c.setup(w)
	var q2: Dictionary = c.play_acts([{"t": "flat", "do": "flip", "flip": 2, "spin": 180.0, "dur": 0.5, "load": 0.3}], 3, 60.0)
	check(int(q2.falls) <= 2 and int(q2.tricks) >= 10, "bred ones too: %d falls, %d tricks" % [q2.falls, q2.tricks])


func test_who_stands_up_in_front_of_a_wall_turns_away_from_it() -> void:
	var s := Synth.new()
	s.part("floor")
	s.floor_(-60.0, -60.0, 60.0, 60.0)
	s.part("wall")
	s.box(Vector3(9, -0.05, -30.5), Vector3(9.5, 3, 30.5))
	s.meta.spawns = [{"name": "Start", "zone": "lot", "pos": [-6.0, 0.0, 0.0], "dir": [1.0, 0.0, 0.0], "speed": 6.0}]
	var w = await _world(s)
	var p := Player.new()
	p.setup(w)
	p.begin(w.meta.spawns[0], 1, 60.0)
	while p.rig.bails == 0 and not p.over():
		p.rig.inp.clear()
		p.rig.inp.push = true
		p.rig.step()
	check(p.rig.bails == 1, "he runs into it once")
	var t0: int = p.rig.sim.ticks
	while p.rig.sim.ticks - t0 < 120 * 9 and not p.over():
		if p.ready():
			p.rig.inp.clear()
			p.rig.step()
	check(p.rig.bails == 1, "and not again when he has got up: %d" % p.rig.bails)


func test_what_was_tried_and_taken_back_leaves_no_trace() -> void:
	var w = await _world(_lot())
	var r := Rig.new()
	r.setup(w)
	r.begin(w.meta.spawns[0], 60.0)
	for k in 200:
		r.step()
	var s := r.save()
	var n := r.trail.size()
	var e := r.top_e
	for k in 300:
		r.inp.push = true
		r.inp.x = 0.4
		r.step()
	check(s.trail.size() == n and r.trail.size() > n, "what was kept stays as it was: %d %d" % [s.trail.size(), n])
	r.restore(s)
	check(r.trail.size() == n and is_equal_approx(r.top_e, e), "and comes back: %d %d" % [r.trail.size(), n])
	for k in 300:
		r.step()
	r.restore(s)
	check(r.trail.size() == n and r.tape.size() == s.tape.size(), "again: %d %d" % [r.trail.size(), n])


func test_a_player_left_in_a_grind_gets_out_of_it() -> void:
	var s := _lot()
	s.group = 50
	s.part("Long", "granite", 50)
	s.box(Vector3(28.8, -0.05, -30), Vector3(30, 0.36, 50))
	s.edge([Vector3(30, 0.36, -30), Vector3(30, 0.36, 50)], Vector3(1, 0, 0), "Long")
	var w = await _world(s)
	var p := Player.new()
	p.setup(w)
	p.begin({"pos": [31.0, 0.0, -28.0], "dir": [0.0, 0.0, 1.0], "speed": 6.0}, 1, 60.0)
	var sim := p.rig.sim
	sim.pos = Vector3(30, 0.75, -24)
	sim.vel = Vector3(0, -0.5, 7.0)
	sim.fwd = Vector3(0, 0, 1)
	sim._to_air("pop")
	for k in 60:
		p.rig.inp.lock = true
		p.rig.step()
		if sim.state == SkaterSim.S.GRIND:
			break
	check(sim.state == SkaterSim.S.GRIND, "he is on it")
	var t0: int = sim.ticks
	var ok := p.ready()
	check(ok and sim.state == SkaterSim.S.RIDE, "and rolls again: %s" % SkaterSim.S.keys()[sim.state])
	check(p.rig.bails == 0 and p.rig.stumbles == 0, "without a fall: %d %d" % [p.rig.bails, p.rig.stumbles])
	check(sim.ticks - t0 < 360, "in no time: %d ticks" % (sim.ticks - t0))


func test_the_same_job_is_the_same_run() -> void:
	# whatever was played before it
	var w = await _world(_lot())
	var a := Bots.new()
	a.setup(w)
	var b := Bots.new()
	b.setup(w)
	var v := {"skill": 0.92, "bank": 5, "spawn": 1}
	b.play("varied", {"skill": 0.92, "bank": 5, "spawn": 0}, 7, 40.0)
	for e: Dictionary in b.pl.places.entries:
		b.known[e.id] = [40, 40 if int(e.id) % 5 == 0 else 0]
	var ra: Dictionary = a.play("varied", v, 3, 40.0)
	var rb: Dictionary = b.play("varied", v, 3, 40.0)
	check(int(ra.total) == int(rb.total) and a.pl.rig.tape == b.pl.rig.tape, "%d and %d" % [ra.total, rb.total])


func test_the_line_bot_plays_the_line_it_was_given_and_goes_on() -> void:
	var w = await _world(_lot())
	var b := Bots.new()
	b.setup(w)
	b.play("varied", {"skill": 1.0, "bank": 6, "spawn": 0}, 11)
	var t: PackedByteArray = b.pl.rig.tape.slice(0, 3 * 120 * 30)
	var st: Dictionary = b.pl.rig.start
	var one := Rig.new()
	one.setup(w)
	var first := one.replay(st, 120.0, t)
	var r: Dictionary = b.play("line bot", {"tape": t, "start": st, "bank": 6, "skill": 0.92, "at": "first half minute", "value": 1}, 5)
	check(r.over, "the run ends")
	check(b.pl.rig.tape.slice(0, t.size()) == t, "it begins with the hands it was given")
	check(int(r.total) >= int(one.score.total), "what was banked in them is banked: %d of %d" % [r.total, one.score.total])
	check(b.pl.rig.tape.size() > t.size() + 3 * 120 * 60, "and it goes on")
	info["line bot"] = [first.value, r.total, r.lines]
