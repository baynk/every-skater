extends TestCase
## What his body does in the air.  Ryan: "And he also seems to float in the air a little bit too long at times as well."
##
## The simulation says when the board is where (t42_air.gd). The body above it floated all the same: hips went up and down with the board,
## 0.73 m instead of 0.4, at 30 to 43 m/s2 round the top, and in big airs he held still for half a second. So here: the hips fall as
## anything falls, the board comes up under them; and something always moves.

const A := preload("res://tests/air_audit.gd")
const TA := preload("res://tests/touch_audit.gd")
const FLAT := Vector3(13, 0, 40)


func _flat() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.box("concrete", Vector3(-38.0, 0, 0), Vector3(-30.0, 1.6, 12), true)
	k.box("concrete", Vector3(-58.0, 0, 0), Vector3(-50.0, 3.0, 12), true)
	A.pipe_kit(k)
	return k


const JUMPS := [
	["tap", FLAT, 6.0, 2.4, [[0.6, "pop", true], [0.62, "pop", false]]],
	["0.1", FLAT, 6.0, 2.4, [[0.6, "pop", true], [0.70, "pop", false]]],
	["0.2", FLAT, 6.0, 2.4, [[0.6, "pop", true], [0.80, "pop", false]]],
	["0.4", FLAT, 6.0, 2.6, [[0.6, "pop", true], [1.00, "pop", false]]],
	["0.4 grab", FLAT, 6.0, 2.6, [[0.6, "pop", true], [1.00, "pop", false], [1.10, "grab", true], [1.40, "grab", false]]],
	["1.6 m down", Vector3(-34, 1.6, 6), 6.0, 2.8, []],
	["1.6 m ollie", Vector3(-34, 1.6, 7), 6.0, 3.2, [[0.4, "pop", true], [1.0, "pop", false]]],
	["3 m down", Vector3(-54, 3.0, 6), 6.5, 2.8, []],
	["3 m ollie", Vector3(-54, 3.0, 10), 6.5, 3.4, [[0.6, "pop", true], [1.22, "pop", false]]],
	["3 m ollie grab", Vector3(-54, 3.0, 10), 6.5, 3.4, [[0.6, "pop", true], [1.22, "pop", false], [1.40, "grab", true], [2.1, "grab", false]]],
]


func _airs(sim: SkaterSim) -> Dictionary:
	var out := {}
	for j: Array in JUMPS:
		var r := A.play(holder, sim.wq, sim.edges, j[1], 0.0, j[2], j[3], j[4], false, false, Callable(), A.no_push)
		var ta := A.at(r, "pop", 0.2)
		if ta < 0.0:
			ta = A.at(r, "air", 0.2)
		out[j[0]] = A.air_frames(r, ta)
	for id: String in ["kickflip", "heelflip", "shove", "treflip", "hardflip"]:
		var r := A.flip_run(holder, sim.wq, sim.edges, id)
		out[id] = A.air_frames(r, A.at(r, "pop", 0.2))
	return out


## Nothing holds his body up and nothing pulls it down: 9.81 and no more than 1.5 off it, over five frames, from the moment he is stretched
## until the wheels are down.  (A tracked skater has undone his crouch before the tail hits the ground, in 0.2 s. Ours pops 25 ms after the
## thumb, whatever the crouch: 0.25 m to make up, at no more than 90 m/s2, which takes 0.15 s; and the window is 0.05 s to either side.)
func test_the_hips_fall_as_anything_falls() -> void:
	var sim := await make_sim(_flat())
	var all := _airs(sim)
	for nm: String in all:
		var fr: Array = all[nm]
		check(fr.size() > 20, "%s: no air" % nm)
		var o := A.falls(fr, 0.20, 0.05)
		info[nm] = "%.2f s: %.1f to %.1f m/s2, %.1f cm off the body's arc" % [fr.size() / 60.0, o.lo, o.hi, o.off * 100.0]
		check(int(o.n) > 5, "%s: too short to say" % nm)
		check(o.lo > 8.3 and o.hi < 11.3, "%s: hips fall with %.1f to %.1f m/s2" % [nm, o.lo, o.hi])
		check(o.off < 0.03, "%s: hips %.1f cm off the body's arc" % [nm, o.off * 100.0])


## Tracked ollies: hips 0.80 m over the board when it leaves the ground and when it is back, 0.50 to 0.66 at the top, knees 95 to 60; they
## come up to the top and reach down from it.  (From 0.14 s after the pop: until then the board stands on its tail or hangs from it, its
## middle is up to 0.13 m higher than its wheels, and how far that is under the hips says nothing about the legs.)
func test_the_board_comes_up_under_him_and_is_let_down() -> void:
	var sim := await make_sim(_flat())
	var all := _airs(sim)
	for nm: String in ["tap", "0.1", "0.2", "0.4", "kickflip", "shove"]:
		var fr: Array = all[nm]
		var T := fr.size() / 60.0
		var free := fr.filter(func(f: Dictionary) -> bool: return float(f.t) - float(fr[0].t) > 0.14)
		var low := A.least(free, "hip")
		var at := 0.0
		for f: Dictionary in free:
			if float(f.hip) <= low + 1e-6:
				at = (float(f.t) - float(fr[0].t)) / T
		var end := float(fr[-1].hip)
		info[nm] = "%.2f s: %.2f over the board at the least, after %.2f of it, %.2f at the end, knees %.0f at the end" % [T, low, at, end, A.knees(fr[-1])]
		check(low < (0.72 if nm == "tap" else 0.62), "%s: the knees come up to %.2f only" % [nm, low])
		check(at > 0.40 and at < 0.66, "%s: drawn up most after %.2f of it" % [nm, at])
		check(end > 0.80, "%s: hips %.2f over the board when the wheels touch" % [nm, end])
		check(A.knees(fr[-1]) > 108.0, "%s: knees %.0f when the wheels touch" % [nm, A.knees(fr[-1])])


## In no air does he stand still for more than a tenth of a second: nine parts of him together never move less for longer than that than
## tracked skaters move at their stillest (560 degrees a second, 2 % of 714 moments of 37 airs: work/bodyb/air_speeds.py).
func test_he_is_never_a_statue_in_the_air() -> void:
	var sim := await make_sim(_flat())
	var all := _airs(sim)
	for goofy: bool in [false, true]:
		for a: Array in [["none", "", 0, 8.5], ["lower", "", 0, 7.0], ["indy", "indy", 0, 8.5], ["melon", "melon", 0, 8.5], ["method", "method", 0, 8.5], ["tail", "tail", 0, 8.5], ["stale", "stale", 0, 8.5], ["mute", "mute", 0, 8.5], ["nose", "nose", 0, 8.5],
				["turn left", "", -1, 8.5], ["turn right", "", 1, 8.5], ["indy turn", "indy", 1, 8.5]]:
			if goofy and not (a[0] in ["none", "indy", "stale", "turn left"]):
				continue
			var who := A.Piper.new()
			who.grab = a[1]
			who.turn = a[2]
			var r := A.pipe(holder, sim.wq, sim.edges, a[3], 4.6, who, goofy)
			var o := A.big_air_of(r, 0.5)
			if o.is_empty():
				check(false, "%s: no big air" % a[0])
				continue
			all["pipe %s%s" % [a[0], " goofy" if goofy else ""]] = A.air_frames(r, o.ta)
	for nm: String in all:
		var fr: Array = all[nm]
		var d := A.dull(fr)
		info[nm] = "%.2f s: still for %.2f s (at %.2f), least %.0f" % [fr.size() / 60.0, d[0], float(d[1]) - float(fr[0].t), d[2]]
		check(float(d[0]) <= 0.101, "%s: stands still for %.2f s of %.2f" % [nm, d[0], fr.size() / 60.0])


## A hand that has the board is on it: a tenth of a second after it came there it is never more than 5 cm off the edge it holds and on
## average no more than 2 (a wrist 10 cm from what its fingers hold), whichever grab, until it lets go. (Measured before: 38 cm in a
## stalefish, 13 in a method, 8 in an indy; the legs bring the board up to a hand that has no further to go.)
func test_a_hand_that_holds_the_board_is_on_it() -> void:
	var sim := await make_sim(_flat())
	for goofy: bool in [false, true]:
		for a: Array in [["indy", 0], ["melon", 0], ["mute", 0], ["stale", 0], ["method", 0], ["tail", 0], ["nose", 0], ["crail", 0], ["indy", 1], ["indy", -1]]:
			if goofy and not (a[0] in ["indy", "stale", "method"]):
				continue
			var who := A.Piper.new()
			who.grab = a[0]
			who.turn = a[1]
			var r := A.pipe(holder, sim.wq, sim.edges, 8.5, 4.6, who, goofy)
			var o := A.big_air_of(r, 0.5)
			var nm := "%s%s%s" % [a[0], ["", " right", " left"][int(a[1])], " goofy" if goofy else ""]
			if o.is_empty():
				check(false, "%s: no big air" % nm)
				continue
			var from := -1.0
			var worst := 0.0
			var sum := 0.0
			var n := 0
			var was := 0.0
			for f: Dictionary in A.span(r, o.ta, o.tl):
				if not f.has("gap"):
					continue
				if from < 0.0:
					from = f.t
				# (until he begins to let go: the first picture of that was counted as held, 5.1 cm off)
				if float(f.gw) < was - 0.004:
					break
				was = f.gw
				if float(f.t) < from + 0.10:
					continue
				worst = maxf(worst, float(f.gap))
				sum += float(f.gap)
				n += 1
			info[nm] = "held for %.2f s, %.1f cm off it on average, %.1f at the most" % [n / 60.0, sum / maxi(n, 1) * 100.0, worst * 100.0]
			check(n > 25, "%s: held for %.2f s only" % [nm, n / 60.0])
			check(worst <= 0.05, "%s: the hand is up to %.1f cm from the board it holds" % [nm, worst * 100.0])
			check(sum / maxi(n, 1) <= 0.02, "%s: the hand is %.1f cm from the board on average" % [nm, sum / maxi(n, 1) * 100.0])


## Where limbs fold they end at each other.  (Big airs of 1.7 s and the curve below, 4.6 s each: something of him was more than 2 cm inside
## something else of him in 10.4 % of the pictures, a chest up to 14 cm in the thighs at a landing. On the flat it is 0.8 %. The chest and the
## thighs give 1.4 cm; what may still be seen for single pictures is an arm that comes down past a knee.)
func test_he_does_not_fold_into_himself() -> void:
	var sim := await make_sim(_flat())
	var all := 0
	var bad := 0
	for a: Array in [["", 0, false], ["indy", 0, false], ["melon", 0, true], ["stale", 0, false], ["tail", 0, false], ["indy", -1, false], ["indy", 1, true]]:
		var who := A.Piper.new()
		who.grab = a[0]
		who.turn = a[1]
		var deep := {"n": 0, "bad": 0, "chest": 0.0}
		var me := SkaterSim.new()
		me.setup(sim.wq, sim.edges)
		me.goofy = a[2]
		me.reset(A.PIPE + Vector3(0, 0, 2.5), Vector3(0, 0, -1), 8.5, 7)
		me.push_rest = 9.0
		var an := RiderAnimator.new()
		holder.add_child(an)
		an.setup(me, Hero.build())
		an.teleport()
		var inp := SimInput.new()
		for f in 276:
			for i in 2:
				who.tick(me, inp)
				me.tick(inp, 1.0 / 120.0)
				an.record_tick()
				for e in me.events:
					an.on_event(e)
				me.events.clear()
			an.update(1.0 / 60.0, 1.0)
			if me.state == SkaterSim.S.BAIL:
				break
			var any := false
			for q: Array in TA.inside(an.rig, an.board.transform):
				any = any or float(q[1]) > 0.02
				if q[0] == "knee in chest":
					deep.chest = maxf(float(deep.chest), float(q[1]))
			deep.n += 1
			deep.bad += 1 if any else 0
		holder.remove_child(an)
		an.free()
		var nm := "%s%s%s" % [a[0] if a[0] != "" else "none", ["", " right", " left"][int(a[1])], " goofy" if a[2] else ""]
		info[nm] = "%d of %d, chest in thighs %.1f cm" % [deep.bad, deep.n, float(deep.chest) * 100.0]
		check(int(deep.n) > 200, "%s: %d pictures" % [nm, deep.n])
		check(float(deep.chest) <= 0.06, "%s: the chest is %.1f cm in the thighs" % [nm, float(deep.chest) * 100.0])
		all += int(deep.n)
		bad += int(deep.bad)
	check(bad <= 0.04 * all, "something of him is in something of him in %d of %d pictures" % [bad, all])


## An arm goes round him, not through him. (Out of a crook, goofy, the forearm that lay across him came back straight through his side: 84 mm
## of it and 113 of the hand for seven pictures; regular, the hand went 68 mm into a thigh for four.)
func test_an_arm_goes_round_his_side() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.box("granite", Vector3(20.0, 0, -16), Vector3(20.6, 0.42, 1), true)
	var sim := await make_sim(k)
	for g: Array in [["crook", -1.0, 1.0], ["5-0", 0.0, -1.0], ["smith", 1.0, -1.0], ["lip", -1.0, 0.0]]:
		for goofy: bool in [false, true]:
			var me := SkaterSim.new()
			me.setup(sim.wq, sim.edges)
			me.goofy = goofy
			var script: Array = [[0.45, "pop", true], [0.85, "pop", false], [1.0, "lock", true], [1.06, "x", g[1]], [1.06, "y", g[2]], [1.51, "x", 0.0], [1.51, "y", 0.0], [2.36, "lock", false]]
			me.reset(A.start_for(sim.wq, sim.edges, Vector3(19.35, 0, 9.0), 4.0, 6.5, script, String(g[0]).replace("5-0", "50"), goofy), Vector3(sin(deg_to_rad(4.0)), 0, -cos(deg_to_rad(4.0))), 6.5, 7)
			me.push_rest = 9.0
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(me, Hero.build())
			an.teleport()
			var inp := SimInput.new()
			var n := 0
			var deep := {"in trunk": 0.0, "in thigh": 0.0}
			var many := 0
			var locked := false
			for f in 240:
				while n < script.size() and float(script[n][0]) <= f / 60.0 + 1e-6:
					inp.set(script[n][1], script[n][2])
					n += 1
				for i in 2:
					me.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in me.events:
						an.on_event(e)
					me.events.clear()
				an.update(1.0 / 60.0, 1.0)
				if me.state == SkaterSim.S.BAIL:
					break
				locked = locked or me.state == SkaterSim.S.GRIND
				var any := false
				for q: Array in TA.inside(an.rig, an.board.transform):
					if str(q[0]).begins_with("forearm") or str(q[0]).begins_with("hand "):
						for w: String in deep:
							if str(q[0]).ends_with(w):
								deep[w] = maxf(float(deep[w]), float(q[1]))
								any = any or float(q[1]) > 0.02
				many += 1 if any else 0
			holder.remove_child(an)
			an.free()
			var nm := "%s%s" % [g[0], " goofy" if goofy else ""]
			info[nm] = "%d pictures, trunk %.0f mm, thigh %.0f mm" % [many, float(deep["in trunk"]) * 1000.0, float(deep["in thigh"]) * 1000.0]
			check(locked, "%s: no grind" % nm)
			check(float(deep["in trunk"]) <= 0.03, "%s: an arm is %.0f mm in his trunk" % [nm, float(deep["in trunk"]) * 1000.0])
			check(float(deep["in thigh"]) <= 0.05, "%s: an arm is %.0f mm in a thigh" % [nm, float(deep["in thigh"]) * 1000.0])
			check(many <= 3, "%s: an arm is in him in %d pictures" % [nm, many])
