extends TestCase
## Things he touches (the rehearsal's worst thing 5: "things stop him like glass"; "Knocked ... The line ends here" ended more lines than anything
## else, and none looked like anything). A brush under a walking pace's change of speed costs points, not the line, and is told to whoever draws
## him at once, with the side and the height of it; what ends a line is what anybody would call a mistake; and with the board over the top of
## something he gets on to it. Written before the code that allows it.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0
const WALK := 1.5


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


## A tenth of a metre of the nose over the top as he comes down to it: he is on it.
func test_the_board_over_the_top_gets_on() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-20, 0, -4), Vector3(20, 0.42, 0), true)
	var sim := await make_sim(k)
	var bad := {}
	var n := 0
	for ang: float in [0.0, 20.0, -35.0]:
		for sp: float in [3.2, 4.2, 5.5]:
			for fall: float in [0.8, 1.6, 2.4, 3.0]:
				for over: float in [0.10, 0.16, 0.22, 0.30, 0.40]:
					var d := F.rotated(Vector3.UP, deg_to_rad(ang))
					var t0 := 0.2
					var v0: float = -fall + 9.81 * t0
					var h: float = v0 * t0 - 0.5 * 9.81 * t0 * t0
					sim.reset(Vector3(0, 0, 5), F, sp)
					sim.state = SkaterSim.S.AIR
					sim.grounded = false
					sim.vel = d * sp + Vector3.UP * v0
					sim.pos = Vector3(0, 0.42, 0.40 * cos(deg_to_rad(ang)) - over) - d * sp * t0 - Vector3.UP * h
					sim.fwd = d
					sim.takeoff_kind = "pop"
					sim.takeoff_pos = sim.pos - Vector3.UP * 0.4
					sim.air_t = 0.3
					var r := _watch(sim, 0.6)
					n += 1
					if absf(sim.pos.y - 0.42) > 0.02 or r.bail != "" or r.stumble != "":
						bad["%.0f deg %.1f m/s fall %.1f over %.2f" % [ang, sp, fall, over]] = [snappedf(sim.pos.y, 0.01), r.bail, r.stumble]
	info["on it"] = "%d of %d" % [n - bad.size(), n]
	check(bad.size() <= n / 50, "not on it: %s" % bad)


## Along the side of a ledge, or a wall, with the stick into it: he rides along it. No stumble, no end of a line, whatever the sum of it.
func test_steering_along_the_side_of_something_is_no_knock() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -90, 60, 60)
	for i in 4:
		k.box("granite", Vector3(20.0 * i - 30.0, 0, -60), Vector3(20.0 * i - 29.0, [0.15, 0.30, 0.45, 2.0][i], 20), false)
	var sim := await make_sim(k)
	for i in 4:
		for sp: float in [2.2, 3.2, 4.5, 6.0]:
			for x: float in [0.4, 1.0]:
				for off: float in [0.16, 0.30]:
					sim.reset(Vector3(20.0 * i - 29.0 + off, 0, 15), F, sp)
					sim.push_rest = 99.0
					var r := _watch(sim, 1.6, [[0.1, "x", -x]])
					check(r.stumble == "" and r.bail == "", "side %d (%.2f m), %.1f m/s, stick %.1f, %.2f m beside it: %s%s" % [i, [0.15, 0.30, 0.45, 2.0][i], sp, x, off, r.stumble, r.bail])


## At a slant into a wall, a ledge, a post: what takes less than a walking pace from him ends nothing, and is told at once.
func test_a_brush_is_told_and_ends_nothing() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(0, 0, -30), Vector3(1, 2.5, 20), false)
	k.box("granite", Vector3(20, 0, -30), Vector3(21, 0.45, 20), false)
	var sim := await make_sim(k)
	var n := 0
	var told := 0
	for wall: Array in [["wall", 0.0, false], ["ledge", 20.0, true]]:
		for sp: float in [2.5, 3.5, 4.5, 5.5]:
			for into: float in [0.7, 1.0, 1.3]:
				var a := asin(minf(into / sp, 0.5))
				var d := Vector3(sin(a), 0, -cos(a))
				sim.reset(Vector3(float(wall[1]), 0, 2.0) - d * 2.0 - Vector3(0.25, 0, 0), d, sp)
				sim.push_rest = 99.0
				var r := _watch(sim, 1.2)
				n += 1
				check(r.stumble == "" and r.bail == "", "%s, %.1f m/s, %.1f of it into it: %s%s" % [wall[0], sp, into, r.stumble, r.bail])
				if r.by.has("brush"):
					told += 1
					var e: Dictionary = r.by.brush[0]
					check(bool(e.right) and absf(float(e.dv) - into) < 0.5, "%s: told %s" % [wall[0], e])
					check(bool(e.low) == bool(wall[2]), "%s: low %s" % [wall[0], e.low])
	info["told"] = "%d of %d" % [told, n]
	check(told >= int(n * 0.9), "told %d of %d" % [told, n])


## What takes three metres a second and more from him straight on is a stumble (as ever), and where it came from is told with it.
func test_a_hit_is_a_stumble_and_says_where() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("granite", Vector3(-5, 0, -6), Vector3(5, 2.5, -5), false)
	var sim := await make_sim(k)
	for sp: float in [3.2, 4.2]:
		sim.reset(Vector3(0, 0, 0), F, sp)
		sim.push_rest = 99.0
		var r := _watch(sim, 2.2)
		check(r.stumble != "" and r.bail == "", "%.1f m/s straight on: %s %s" % [sp, r.stumble, r.bail])
		if r.by.has("stumble"):
			var e: Dictionary = r.by.stumble[0]
			check(e.has("n") and (e.n as Vector3).dot(-F) > 0.8 and float(e.dv) > 2.5, "told %s" % e)
		check((r.by.get("stumble", []) as Array).size() == 1, "%d stumbles of one hit" % (r.by.get("stumble", []) as Array).size())


## In the score a brush is nothing (round 4: "touching something has four different prices"; until Nov 29 it took up to 40 points off the next trick): the same points, the line goes on.
func test_a_brush_costs_nothing() -> void:
	var paid := {}
	for brush: bool in [false, true]:
		var sc := LineScore.new()
		sc.start(60.0)
		for i in 2:
			var t := i * 1.5
			sc.on_event({"e": "air", "t": t, "pos": Vector3(6.0 * i, 0, 0), "kind": "pop", "vert": false, "group": 0, "late": false})
			sc.on_event({"e": "catch", "t": t + 0.3, "pos": Vector3(6.0 * i, 0, 0), "id": ["kickflip", "heelflip"][i], "n": 1, "clean": false, "to_land": 0.1})
			sc.on_event({"e": "land", "t": t + 0.6, "pos": Vector3(6.0 * i + 3, 0, 0), "quality": 2, "spin": 0.0, "air": 0.6, "height": 0.4, "dist": 3.0, "kind": "pop", "vert": false, "fakie": false, "drop": 0.0, "group": 0, "up": Vector3.UP, "over": []})
			if i == 0 and brush:
				sc.on_event({"e": "brush", "t": t + 0.9, "pos": Vector3.ZERO, "dv": 1.2, "what": "the ledge", "right": true, "low": true})
		check(sc.open, "brush %s: the line is open" % brush)
		paid[brush] = [sc.items[0].pts, sc.items[1].pts, sc.base]
	info["points"] = paid
	check(paid[true] == paid[false], "what it costs: %s" % paid)


