extends TestCase
## Balance on an edge (the rehearsal's worst thing 4: "the dot goes from near the middle to red in 25-30 frames; pressing back for 5, 10, 12, 14
## frames did not save it; three falls, three whole lines"). What the tapes show: a tap of 8 frames gave the needle a way of its own that went
## on when the key was up, right through the middle and off the other end; and past 0.75 no key could bring it back.
## A beginner holds a grind of a second and a half with two presses; somebody who is good holds one of four seconds over kinks; what is done well
## is done with eyes and hands, not with luck. Written before the code that allows it.
## The games' numbers: tools/measure/balance.py (clips of good players).

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


func _flat(load: float, seed: int, sim: SkaterSim, secs: float, hand: Callable, at := 0.0, start := 99.0) -> Dictionary:
	# on a long straight rail, as if he had been on it for `at` seconds, the needle at `start`
	sim.reset(Vector3(0.0, 0, 9.5), F, 6.0, seed)
	sim.pos = Vector3(0.0, 0.56, 9.0)
	sim.state = SkaterSim.S.AIR
	sim.vel = F * 6.0 + Vector3.DOWN * 0.5
	sim.air_t = 0.3
	sim.takeoff_kind = "roll"
	sim.takeoff_pos = sim.pos
	sim.bal_load = load
	var inp := SimInput.new()
	inp.lock = true
	var r := {"held": 0.0, "bals": PackedFloat32Array(), "fell": false, "t0": -1.0}
	for i in int((secs + 0.3) / DT):
		if sim.state == SkaterSim.S.GRIND:
			if r.t0 < 0.0:
				r.t0 = sim.time
				if at > 0.0:
					sim.grind_t = at
				if start < 9.0:
					sim.bal = start
					sim.bal_v = 0.0
			inp.x = hand.call(sim, sim.time - float(r.t0)) if i % 2 == 0 else inp.x
			sim.grind_v = maxf(sim.grind_v, 5.5)
			# (the same stretch of rail again and again)
			if sim.grind_s > 40.0:
				sim.grind_s -= 20.0
		sim.tick(inp, DT)
		sim.events.clear()
		if sim.state == SkaterSim.S.GRIND and r.t0 >= 0.0:
			r.held = sim.time - float(r.t0)
			r.bals.append(sim.bal)
			if r.held >= secs:
				break
		elif r.t0 >= 0.0:
			r.fell = sim.state == SkaterSim.S.BAIL
			break
	return r


func _rail() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -90, 60, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 0.5, 10), Vector3(0, 0.5, -60)]), 0.025, false)
	return k


## A person who sees the needle leave the middle (0.35) and answers a quarter of a second later with one press of 8 frames. He has two of them.
func test_two_presses_hold_a_second_and_a_half() -> void:
	var sim := await make_sim(_rail())
	var worst := 9.0
	var n := 0
	var ok := 0
	for load: float in [0.0, 3.0, 6.0, 10.0]:
		for seed in 12:
			var st := {"seen": -1.0, "from": -1.0, "dir": 0.0, "left": 2}
			var hand := func(s: SkaterSim, t: float) -> float:
				if st.from >= 0.0:
					if t < st.from:
						return 0.0
					if t < float(st.from) + 8.0 / 60.0:
						return st.dir
					st.from = -1.0
					st.seen = t
				if st.left > 0 and absf(s.bal) > 0.35 and t - float(st.seen) > 0.25:
					st.from = t + 0.25
					st.dir = -signf(s.bal)
					st.left -= 1
				return 0.0
			var r := _flat(load, 40 + seed, sim, 1.5, hand)
			n += 1
			ok += int(r.held >= 1.49)
			worst = minf(worst, r.held)
	info["held 1.5 s"] = "%d of %d, shortest %.2f s" % [ok, n, worst]
	check(ok == n, "%d of %d held for 1.5 s with two presses (shortest %.2f s)" % [ok, n, worst])


## From the middle to the red takes time to see and to answer, and in the red there is still time for who sees it.
func test_there_is_time_to_answer() -> void:
	var sim := await make_sim(_rail())
	var red := SkaterSim.BAL_RED
	var mid_worst := 9.0
	var red_worst := 9.0
	for load: float in [0.0, 5.0, 10.0]:
		for at: float in [0.4, 1.5, 3.0]:
			for start: float in [0.2, -0.2]:
				var r := _flat(load, 3, sim, 6.0, func(_s, _t): return 0.0, at, start)
				var t_red := -1.0
				for i in r.bals.size():
					if absf(r.bals[i]) >= red and t_red < 0.0:
						t_red = i * DT
				check(r.fell and t_red > 0.0, "no hand on it and no fall in six seconds (load %.0f, %.1f s)" % [load, at])
				mid_worst = minf(mid_worst, t_red)
				red_worst = minf(red_worst, float(r.held) - t_red)
				if at < 2.0:
					check(t_red >= 0.55, "load %.0f, %.1f s into it: from 0.2 to the red in %.2f s" % [load, at, t_red])
				check(t_red >= 0.40, "load %.0f, %.1f s into it: from 0.2 to the red in %.2f s" % [load, at, t_red])
				check(float(r.held) - t_red >= 0.20, "load %.0f, %.1f s into it: from the red to the fall in %.2f s" % [load, at, float(r.held) - t_red])
	info["0.2 to red, shortest"] = snappedf(mid_worst, 0.01)
	info["red to fall, shortest"] = snappedf(red_worst, 0.01)


## In the red a press saves it: ten frames (it is seen at 0.75 and answered at 0.85, going outwards as it goes by itself).
func test_a_press_in_the_red_saves_it() -> void:
	var sim := await make_sim(_rail())
	var n := 0
	var ok := 0
	var bad := {}
	for load: float in [0.0, 5.0, 10.0]:
		for at: float in [0.5, 1.5, 3.0, 4.0]:
			for sg: float in [1.0, -1.0]:
				for frames: int in [10, 14]:
					var st := {"on": -1.0}
					var hand := func(s: SkaterSim, t: float) -> float:
						if st.on < 0.0 and absf(s.bal) >= 0.85:
							st.on = t
						return -sg if st.on >= 0.0 and t < float(st.on) + frames / 60.0 else 0.0
					var r := _flat(load, 5, sim, 4.0, hand, at, 0.55 * sg)
					var low := 9.0
					for i in r.bals.size():
						if st.on >= 0.0 and i * DT > float(st.on) and i * DT < float(st.on) + frames / 60.0 + 0.15:
							low = minf(low, r.bals[i] * sg)
					n += 1
					var saved: bool = low < 0.62
					ok += int(saved)
					if not saved:
						bad["load %.0f at %.1f s, %d frames" % [load, at, frames]] = snappedf(low, 0.01)
	info["saved"] = "%d of %d" % [ok, n]
	check(ok == n, "%d of %d saved by a press in the red: %s" % [ok, n, bad])


## A press moves the needle and stops moving it when the key is up: what is in the middle and gets a press of 8 frames is not gone a second later.
func test_a_press_too_many_is_no_fall() -> void:
	var sim := await make_sim(_rail())
	for load: float in [0.0, 10.0]:
		for start: float in [0.10, -0.10, 0.0]:
			for frames: int in [4, 8]:
				for dir: float in [1.0, -1.0]:
					var r := _flat(load, 9, sim, 0.75, func(_s, t): return dir if t > 0.1 and t < 0.1 + frames / 60.0 else 0.0, 0.5, start)
					var far := 0.0
					for b in r.bals:
						far = maxf(far, absf(b))
					check(not r.fell and far < 0.85, "load %.0f, from %+.2f, %d frames of %+.0f: %.2f within 0.6 s" % [load, start, frames, dir, far])
	# and short presses are small: 4 frames less than 8, and neither more than half of the way
	var moved := {}
	for frames: int in [3, 5, 8, 12]:
		var r := _flat(0.0, 9, sim, 0.6, func(_s, t): return 1.0 if t > 0.1 and t < 0.1 + frames / 60.0 else 0.0, 0.4, -0.001)
		moved[frames] = snappedf(r.bals[int(0.45 / DT)], 0.01)
	info["a press of so many frames moves it by"] = moved
	check(moved[3] > 0.05 and moved[3] < moved[5] and moved[5] < moved[8] and moved[8] < moved[12] and moved[8] < 0.55, "what a press does: %s" % moved)


## Somebody good: sees the needle a seventh of a second late, taps it back. Over a kinked rail, four seconds and more.
func test_who_is_good_holds_a_kinked_rail() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -90, 60, 60)
	# three kinks down and level again, then round to the side and back
	k.rail("steel", PackedVector3Array([Vector3(0, 2.6, 10), Vector3(0, 2.6, 4), Vector3(0, 1.6, 1.5), Vector3(0, 1.6, -3), Vector3(0, 0.6, -5.5), Vector3(0, 0.6, -10), Vector3(1.0, 0.6, -14), Vector3(1.0, 0.6, -30)]), 0.025, false)
	var sim := await make_sim(k)
	var table := {}
	for type: Array in [["50-50", 0.0, 0.0], ["boardslide", 1.0, 0.0], ["5-0", 0.0, -1.0], ["smith or feeble", -1.0, -1.0]]:
		var held: Array = []
		for seed in 12:
			sim.reset(Vector3(0.0, 0, 9.5), F, 5.5, 60 + seed)
			sim.pos = Vector3(0.0, 2.66, 9.0)
			sim.state = SkaterSim.S.AIR
			sim.vel = F * 5.5 + Vector3.DOWN * 0.5
			sim.air_t = 0.3
			sim.takeoff_kind = "roll"
			sim.takeoff_pos = sim.pos
			sim.bal_load = 4.0
			var inp := SimInput.new()
			inp.lock = true
			inp.x = type[1]
			inp.y = type[2]
			var late: Array = []
			var on := -1.0
			var off := -1.0
			for f in 480:
				if sim.state == SkaterSim.S.GRIND:
					if on < 0.0:
						on = sim.time
					off = sim.time
					sim.grind_v = clampf(sim.grind_v, 4.5, 6.0)
					inp.y = 0.0
					late.append([sim.bal, sim.bal_v])
					var q: Array = late[maxi(0, late.size() - 9)]
					var c := float(q[0]) + 0.16 * float(q[1])
					inp.x = 0.0 if absf(c) < 0.22 or sim.time - on < 0.25 else -signf(c)
				for i in 2:
					sim.tick(inp, DT)
					sim.events.clear()
				if on > 0.0 and sim.state != SkaterSim.S.GRIND:
					break
			held.append(off - on if sim.state != SkaterSim.S.BAIL else -(off - on))
		var n: int = held.filter(func(x): return x >= 4.0).size()
		table[type[0]] = held.map(func(x): return snappedf(x, 0.1))
		check(n >= 10, "%s: %d of 12 hold it for four seconds: %s" % [type[0], n, table[type[0]]])
	info["seconds (minus: fell)"] = table


## A kink makes more of whatever lean he has: level over it, nothing happens.
func test_a_kink_makes_more_of_a_lean() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -90, 60, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 1.6, 10), Vector3(0, 1.6, 4), Vector3(0, 0.6, 1.0), Vector3(0, 0.6, -20)]), 0.025, false)
	k.rail("steel", PackedVector3Array([Vector3(20, 1.6, 10), Vector3(20, 1.6, -20)]), 0.025, false)
	var sim := await make_sim(k)
	var more := {}
	for lean: float in [0.0, 0.3, -0.3]:
		var at := []
		for x: float in [0.0, 20.0]:
			sim.reset(Vector3(x, 0, 9.5), F, 5.0, 3)
			sim.pos = Vector3(x, 1.66, 7.0)
			sim.state = SkaterSim.S.AIR
			sim.vel = F * 5.0 + Vector3.DOWN * 0.5
			sim.air_t = 0.3
			sim.takeoff_kind = "roll"
			sim.takeoff_pos = sim.pos
			var done := [false]
			run(sim, 1.6, [[0.0, "lock", true]], 60, func(s):
				if s.state == SkaterSim.S.GRIND and s.pos.z < 4.6 and not done[0]:
					done[0] = true
					s.bal = lean
					s.bal_v = 0.0
				if s.state == SkaterSim.S.GRIND and s.pos.z > 3.0:
					at.resize(1 if x == 0.0 else 2)
					at[-1] = s.bal
				s.events.clear())
		more[lean] = snappedf(absf(at[0]) - absf(at[1]), 0.01)
	info["further off over the kink"] = more
	check(absf(more[0.0]) < 0.06, "level over it: %.2f" % more[0.0])
	check(more[0.3] > 0.06 and more[-0.3] > 0.06 and more[0.3] < 0.35, "leaning 0.3: %s" % more)


## Round a pier with round corners (0.35 m, as many kinks as a corner has; 3 m by 3 m) at 7 m/s: a corner shakes whoever leans, once, and not ten times over in a
## tenth of a second. Whoever sees the needle a seventh of a second late goes once round it. (The prover's 187 falls of hands that keep the balance, on Viaduct Pier One to Four.)
func test_round_a_corner_of_many_kinks() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("concrete", Vector3(-1.5, 0, -1.5), Vector3(1.5, 1.9, 1.5), false)
	var pts := PackedVector3Array()
	var outs := PackedVector3Array()
	for c in 4:
		for i in 39:
			var a := (c + i / 38.0) * PI * 0.5
			var m := Vector3(1.15, 1.9, 1.15) * Vector3([1.0, -1.0, -1.0, 1.0][c], 1.0, [1.0, 1.0, -1.0, -1.0][c])
			pts.append(m + Vector3(cos(a), 0, sin(a)) * 0.35)
			outs.append(Vector3(cos(a), 0, sin(a)))
	pts.append(pts[0])
	outs.append(outs[0])
	k.edges.append({"pts": pts, "kind": "coping", "surf": "concrete", "out": Vector3(1, 0, 0), "up": Vector3.UP, "width": 0.0, "group": 5})
	var sim := await make_sim(k)
	sim.edges.polys[-1].closed = true
	sim.edges.polys[-1].outs = outs
	var held: Array = []
	var worst := 0.0
	for seed in 24:
		var sp := 4.5 if seed % 2 == 0 else 7.0
		# along the side at x = 1.5, towards -z
		sim.reset(Vector3(1.5, 0, 40), F, sp, 160 + seed)
		sim.pos = Vector3(1.5, 1.95, 1.0)
		sim.state = SkaterSim.S.AIR
		sim.vel = F * sp + Vector3.DOWN * 0.5
		sim.air_t = 0.3
		sim.takeoff_kind = "roll"
		sim.takeoff_pos = sim.pos
		sim.bal_load = 3.0
		var inp := SimInput.new()
		inp.lock = true
		var late: Array = []
		var on := -1.0
		var off := -1.0
		var went := 0.0
		for f in 360:
			if sim.state == SkaterSim.S.GRIND:
				if on < 0.0:
					on = sim.time
				off = sim.time
				sim.grind_v = sp
				late.append([sim.bal, sim.bal_v])
				var q: Array = late[maxi(0, late.size() - 9)]
				var c := float(q[0]) + 0.16 * float(q[1])
				inp.x = 0.0 if absf(c) < 0.22 or sim.time - on < 0.25 else -signf(c)
			for i in 2:
				var b0 := sim.bal
				var fly := sim.grind_t
				sim.tick(inp, DT)
				if sim.state == SkaterSim.S.GRIND and fly > 0.3 and late.size() > 20:
					worst = maxf(worst, absf(sim.bal) - absf(b0))
				sim.events.clear()
			if on > 0.0 and sim.state != SkaterSim.S.GRIND:
				break
			if on > 0.0 and (sim.time - on) * sp > 11.4:
				break
		held.append(snappedf(off - on if sim.state != SkaterSim.S.BAIL else -(off - on), 0.01))
	var n: int = held.filter(func(x): return x > 1.5).size()
	info["seconds (minus: fell)"] = held
	info["most a tick makes it more"] = snappedf(worst, 0.01)
	check(n >= 22, "%d of 24 go once round it: %s" % [n, held])


## The stick that chose the grind is no hand on the balance.
func test_the_stick_that_chose_it_does_not_tip_him() -> void:
	var sim := await make_sim(_rail())
	for x: float in [1.0, -1.0]:
		for y: float in [0.0, 1.0, -1.0]:
			sim.reset(Vector3(0.0, 0, 9.5), F, 6.0, 3)
			sim.pos = Vector3(0.0, 0.56, 9.0)
			sim.state = SkaterSim.S.AIR
			sim.vel = F * 6.0 + Vector3.DOWN * 0.5
			sim.air_t = 0.3
			sim.takeoff_kind = "roll"
			sim.takeoff_pos = sim.pos
			var far := [0.0, -1.0, 0.0]
			run(sim, 1.1, [[0.0, "lock", true], [0.0, "x", x], [0.0, "y", y], [0.42, "x", 0.0], [0.60, "x", x], [0.72, "x", 0.0]], 60, func(s):
				if s.state == SkaterSim.S.GRIND:
					if far[1] < 0.0: far[1] = s.time
					if s.time < 0.42: far[0] = maxf(far[0], absf(s.bal))
					far[2] = s.bal * x
				s.events.clear())
			check(far[1] > 0.0 and far[0] < 0.20, "stick %+.0f %+.0f held into it: %.2f off the middle" % [x, y, far[0]])
			check(far[2] > 0.12, "let go and pressed again it is a hand on it: %.2f" % far[2])


## A long grind goes on paying, however long it is.
func test_a_long_grind_pays_on() -> void:
	var was := 0.0
	for m: float in [6.0, 12.0, 20.0, 28.0, 36.0, 48.0]:
		var p := LineScore.grind_points({"type": "5050", "stall": false, "len": m, "dur": m / 5.0, "stance": ""})
		check(p > was + 20.0, "%.0f m pay %.0f, what came before %.0f" % [m, p, was])
		was = p


## In a manual too: S or W held into it says which one it is, and tips nobody.
func test_the_stick_that_chose_the_manual_does_not_tip_him() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -90, 60, 60)
	var sim := await make_sim(k)
	for y: float in [1.0, -1.0]:
		sim.reset(Vector3(0, 0, 30), F, 5.0, 4)
		sim.push_rest = 99.0
		var far := [0.0, 0.0]
		var r := {"bail": ""}
		run(sim, 1.0, [[0.1, "y", y], [0.12, "lock", true], [0.55, "y", 0.0]], 60, func(s):
			if s.manual != 0 and s.manual_t < 0.45:
				far[0] = maxf(far[0], absf(s.bal))
				far[1] = s.manual
			for e in s.events:
				if e.e == "bail": r.bail = e.why
			s.events.clear())
		check(int(far[1]) == (-1 if y > 0.0 else 1) and far[0] < 0.40 and r.bail == "", "stick %+.0f: manual %d, %.2f off, %s" % [y, int(far[1]), far[0], r.bail])
