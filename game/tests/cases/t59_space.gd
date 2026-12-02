extends TestCase
## Every release of POP gives a pop or a reason (the rehearsal's worst thing 8: swallowed without a word at a ledge, held off the top of a flight and
## nothing, "goes off by itself at Pop 35 %"). Written before the code that allows it.
##
## What the tapes show: held through a stumble the load was thrown away and the release was nothing (5928-5988); held over the edge of a step
## without being let go within 0.14 s, nothing (9467); pressed less than 0.15 s before the edge, a tap of 35 % at once, key still down (9595).

const F := Vector3(0, 0, -1)


func _watch(sim: SkaterSim, secs: float, script: Array = [], each: Callable = Callable()) -> Dictionary:
	var r := {"bail": "", "stumble": "", "by": {}, "events": []}
	run(sim, secs, script, 120, func(s):
		for e in s.events:
			r.events.append(e)
			if not r.by.has(e.e):
				r.by[e.e] = []
			r.by[e.e].append(e)
			if e.e == "bail" and r.bail == "": r.bail = e.why
			if e.e == "stumble" and r.stumble == "": r.stumble = e.why
		s.events.clear()
		if each.is_valid():
			each.call(s))
	return r


func _step(k: TestKit, h: float) -> void:
	k.box("concrete", Vector3(-20, 0, -0.0), Vector3(20, h, 40), false)
	k.plane("concrete", -60, -60, 60, 60)


## Held over the edge of a drop it is a jump at the edge, as big as it was loaded; let go soon after, it is the jump he meant, not one that came by
## itself.
func test_held_over_an_edge_is_a_jump_at_the_edge() -> void:
	var k := TestKit.new(holder)
	_step(k, 0.9)
	var sim := await make_sim(k)
	var table := {}
	for sp: float in [3.5, 5.0, 6.5]:
		for load: float in [0.30, 0.20, 0.10, 0.06]:
			for after: float in [0.02, 0.08, 0.14, 0.40]:
				var t0 := 4.0 / sp
				sim.reset(Vector3(0, 0.9, 4.0), F, sp)
				sim.push_rest = 99.0
				# (his front wheels are over it a truck's length sooner than his back ones)
				var te := (4.0 + 0.19) / sp
				var top := [0.0]
				var r := _watch(sim, te + 0.9, [[te - load, "pop", true], [te + after, "pop", false]], func(s): top[0] = maxf(top[0], s.pos.y - 0.9))
				var pops: Array = r.by.get("pop", [])
				check(pops.size() == 1, "%.1f m/s, loaded %.2f s, let go %.2f s after the edge: %d pops %s" % [sp, load, after, pops.size(), r.by.keys()])
				if pops.size() != 1:
					continue
				var want := 0.60 if load >= 0.20 else (0.42 if load >= 0.10 else 0.33)
				if after < 0.05:
					want = 0.42 if load >= 0.10 else 0.33
				check(top[0] > want, "%.1f m/s, loaded %.2f s, let go %.2f s after: %.2f m over where he left (%.2f)" % [sp, load, after, top[0], want])
				# (by itself, if he goes on holding it)
				var late: bool = r.by.has("air") and bool(r.by.air[-1].late) and not r.by.has("meant")
				if after <= 0.10:
					check(not late, "let go %.2f s after the edge: told as one that came by itself" % after)
				if after >= 0.40:
					check(late, "held on to: not told as one that came by itself")
				table["%.1f m/s loaded %.2f after %.2f" % [sp, load, after]] = [snappedf(pops[0].pow, 0.01), snappedf(top[0], 0.01)]
	info["some"] = {"3.5 m/s loaded 0.30 after 0.40": table.get("3.5 m/s loaded 0.30 after 0.40"), "5.0 m/s loaded 0.10 after 0.14": table.get("5.0 m/s loaded 0.10 after 0.14")}


## Off a kerb, a hand's height, he just rolls: there is nothing to jump.
func test_held_off_a_kerb_he_rolls() -> void:
	var k := TestKit.new(holder)
	_step(k, 0.15)
	var sim := await make_sim(k)
	sim.reset(Vector3(0, 0.15, 3.0), F, 5.0)
	sim.push_rest = 99.0
	var r := _watch(sim, 1.4, [[0.2, "pop", true], [1.2, "pop", false]])
	check(r.by.has("pop") and float(r.by.pop[0].t) > 1.15, "popped by itself off a kerb: %s" % [r.by.get("pop", [])])


## Held through a stumble it loads as soon as he has his balance; let go in it, it says why not.
func test_held_through_a_stumble() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-3, 0, -2), Vector3(3, 1.4, -1.5), false)
	var sim := await make_sim(k)
	# rides at a wall at 3.6 m/s with POP down, is knocked, holds on, lets go when he has his balance
	for rel: Array in [[1.3, true], [0.15, false]]:
		sim.reset(Vector3(0, 0, 1.0), F, 3.6)
		sim.push_rest = 99.0
		var t_hit := [-1.0]
		var inp := SimInput.new()
		var seen := {"pop": false, "no": "", "stumble": -1.0}
		for i in 400:
			var t := i / 120.0
			inp.pop = t >= 0.2 and (seen.stumble < 0.0 or t < float(seen.stumble) + float(rel[0]))
			sim.tick(inp, 1.0 / 120.0)
			for e in sim.events:
				if e.e == "stumble" and seen.stumble < 0.0: seen.stumble = t
				if e.e == "pop": seen.pop = true
				if e.e == "no_pop": seen.no = e.why
			sim.events.clear()
		check(seen.stumble > 0.0, "he was not knocked")
		check(seen.pop == bool(rel[1]), "let go %.2f s after the knock: pop %s" % [rel[0], seen.pop])
		check((seen.no == "stumble") == not bool(rel[1]), "let go %.2f s after the knock: told '%s'" % [rel[0], seen.no])


## On a coping and in a drop-in a press that comes a little too soon is not lost.
func test_pressed_too_soon_on_a_coping() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	var h := k.quarter("smooth", Vector3(0, 0, -8), F, 14.0, 1.8, 84.0, 4.0)
	var sim := await make_sim(k)
	for press: float in [0.04, 0.12, 0.2]:
		for rel: float in [0.06, 0.25]:
			sim.reset(Vector3(0, 0, -5), F, 6.2)
			sim.push_rest = 9.0
			var t_lock := [-1.0]
			var inp := SimInput.new()
			var popped := false
			for i in 360:
				var t := i / 120.0
				inp.lock = t > 0.4
				if t_lock[0] > 0.0:
					inp.pop = t >= t_lock[0] + press and t < t_lock[0] + press + rel
				sim.tick(inp, 1.0 / 120.0)
				for e in sim.events:
					if e.e == "lock" and t_lock[0] < 0.0: t_lock[0] = t
					if e.e == "pop": popped = true
				sim.events.clear()
			check(t_lock[0] > 0.0 and popped, "POP %.2f s after he is on it, held %.2f s: no pop" % [press, rel])
	for press: float in [0.05, 0.2]:
		sim.reset(Vector3(0, h + 0.01, -11.0), -F, 1.8)
		sim.push_rest = 99.0
		var t_in := [-1.0]
		var popped := false
		var inp := SimInput.new()
		for i in 360:
			var t := i / 120.0
			if t_in[0] > 0.0:
				inp.pop = t >= t_in[0] + press and t < t_in[0] + press + 0.08
			sim.tick(inp, 1.0 / 120.0)
			for e in sim.events:
				if e.e == "drop_in": t_in[0] = t
				if e.e == "pop": popped = true
			sim.events.clear()
		check(t_in[0] > 0.0 and popped, "POP %.2f s into a drop-in: no pop" % press)


## The words.
func test_the_reason_is_told() -> void:
	var sc := LineScore.new()
	sc.start(60.0)
	for w: String in ["stumble", "edge"]:
		sc.feed.clear()
		sc.on_event({"e": "no_pop", "t": 1.0, "pos": Vector3.ZERO, "why": w})
		check(sc.feed.size() == 1 and sc.feed[0].k == "tell" and String(sc.feed[0].text).length() > 5, "%s: %s" % [w, sc.feed])
	# one that came by itself and was let go of in time is the one he meant
	for meant: bool in [false, true]:
		sc.start(60.0)
		sc.on_event({"e": "air", "t": 0.0, "pos": Vector3.ZERO, "kind": "pop", "vert": false, "group": 0, "late": true})
		if meant:
			sc.on_event({"e": "meant", "t": 0.1, "pos": Vector3.ZERO})
		sc.on_event({"e": "catch", "t": 0.3, "pos": Vector3.ZERO, "id": "kickflip", "n": 1, "clean": false, "to_land": 0.1})
		sc.on_event({"e": "land", "t": 0.6, "pos": Vector3(3, 0, 0), "quality": 2, "spin": 0.0, "air": 0.6, "height": 0.4, "dist": 3.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0, "group": 0, "up": Vector3.UP, "over": []})
		check((sc.items.size() == 1 and int(sc.items[0].pts) > 100) == meant, "meant %s: %s" % [meant, sc.items])


## A bench is open under its seat: POP held into it is a jump at the last moment, as at a ledge (the rehearsal's 4219: "Space and L at a bench: a fall").
func test_held_into_a_bench_is_a_jump() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-3, 0.30, -1.2), Vector3(3, 0.42, 0), true)
	k.box("granite", Vector3(-2.6, 0, -0.9), Vector3(-2.2, 0.30, -0.3), false)
	k.box("granite", Vector3(2.2, 0, -0.9), Vector3(2.6, 0.30, -0.3), false)
	var sim := await make_sim(k)
	for sp: float in [3.6, 4.6, 5.6, 6.6]:
		for lock: bool in [false, true]:
			sim.reset(Vector3(0.3, 0, 4.0), F, sp)
			sim.push_rest = 99.0
			var r := _watch(sim, 4.0 / sp + 0.5, [[0.1, "pop", true], [4.0 / sp - 0.1, "lock", lock]])
			check(r.by.has("pop") and r.bail == "" and r.stumble == "", "%.1f m/s, LOCK %s: %s %s" % [sp, lock, r.bail, r.by.keys()])
