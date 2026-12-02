extends TestCase
## Walls, steps and edges as bodies (rounds/02/critic/verdict.md 9.5): no half of a board hangs in the air while he "rolls" at a walk and less; what he is about to meet, and
## what it will be, is known before it is there. Written before the code.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


func _stairs(drop: float, n: int) -> TestKit:
	var k := TestKit.new(holder)
	var h := drop * n
	k.plane("concrete", -20, 0, 20, 40, h)
	k.stairs("concrete", Vector3(0, h, 0), F, 40.0, n, drop, 1.2)
	k.plane("concrete", -20, -60, 20, -1.2 * (n - 1))
	return k


func _gap(sim: SkaterSim, at: float) -> float:
	var p := sim.pos + sim.fwd * at
	return (p - sim.wq.hit_pos).dot(sim.up) if sim.wq.ray(p + sim.up * 0.2, p - sim.up * 2.5) else 9.0


## Left standing, or rolling at less than a metre a second, with one pair of wheels over an edge: within a quarter of a second he is off it or back from it.
func test_no_half_board_in_the_air() -> void:
	for c: Array in [[0.17, 6, "steps"], [0.30, 1, "a kerb"], [1.40, 1, "a drop"]]:
		var sim := await make_sim(_stairs(c[0], c[1]))
		var worst := {}
		for yaw: float in [0.0, 25.0, 60.0, 180.0]:
			for v: float in [0.0, 0.3, 0.7]:
				for off: float in [0.10, 0.0, -0.08]:
					for x: float in [0.0, 1.0, -1.0]:
						for tread: int in ([0, 2] if c[1] > 2 else [0]):
							var d := F.rotated(Vector3.UP, deg_to_rad(yaw))
							sim.reset(Vector3(0, float(c[0]) * (int(c[1]) - tread), -1.2 * tread + off), d, v, 5)
							sim.push_rest = 9.0
							var inp := SimInput.new()
							inp.x = x
							inp.y = -1.0 if v == 0.0 else 0.0
							var hung := 0.0
							var most := 0.0
							for f in int(1.5 / DT):
								sim.push_rest = 9.0
								sim.tick(inp, DT)
								sim.events.clear()
								if sim.state != SkaterSim.S.RIDE or not sim.grounded:
									hung = 0.0
									continue
								var g := maxf(_gap(sim, SkaterSim.AXLE), _gap(sim, -SkaterSim.AXLE))
								hung = hung + DT if g > 0.03 and sim.vel.length() < 1.0 else 0.0
								most = maxf(most, hung)
							if most > 0.25:
								worst["%.0f deg, %.1f m/s, %.2f before the edge, stick %.0f, tread %d" % [yaw, v, off, x, tread]] = snappedf(most, 0.01)
		info[c[2]] = worst.size()
		check(worst.is_empty(), "%s: hangs: %s" % [c[2], str(worst).left(500)])


## A wall ahead is known of 0.3 s before, with what it will be; and that is what it is.
func test_what_is_ahead() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -40, 40, 40)
	k.box("concrete", Vector3(-30, 0, -22), Vector3(30, 4, -20), false)
	var sim := await make_sim(k)
	var rows := {}
	for v: float in [2.0, 3.0, 4.2, 5.6, 7.0]:
		for ang: float in [0.0, 30.0, 60.0]:
			var d := F.rotated(Vector3.UP, deg_to_rad(ang))
			sim.reset(Vector3(0, 0, -20 + 0.5) - d * (v * 1.0) + Vector3(0, 0, 0.35), d, v, 5)
			sim.push_rest = 9.0
			var inp := SimInput.new()
			var first := -1.0
			var said := ""
			var met := ""
			var met_t := -1.0
			for f in int(2.0 / DT):
				sim.push_rest = 9.0
				var a := sim.wall_ahead()
				if not a.is_empty() and met == "":
					if first < 0.0:
						first = f * DT
					said = a.will
				sim.tick(inp, DT)
				for e in sim.events:
					if met == "" and e.e in ["bail", "stumble", "brush"]:
						met = {"bail": "fall", "stumble": "knock", "brush": "brush"}[e.e]
						met_t = f * DT
				sim.events.clear()
				if met != "":
					break
			rows["%.1f m/s, %.0f deg" % [v, ang]] = [said, met, snappedf(met_t - first, 0.01)]
			if met != "":
				check(said == met, "%.1f m/s, %.0f deg: said %s, was %s" % [v, ang, said, met])
				check(met_t - first >= 0.18 or v < 2.5, "%.1f m/s, %.0f deg: known %.2f s before" % [v, ang, met_t - first])
	info["said, was, before"] = rows


## LOCK held for an edge that was not met: it is told, and it is no manual.
func test_a_miss_is_no_manual() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -60, 40, 40)
	k.box("granite", Vector3(0, 0, -20), Vector3(1.2, 0.42, 60), true)
	var sim := await make_sim(k)
	for far: float in [0.75, 0.85]:
		sim.reset(Vector3(1.2 + far, 0, 20), F, 5.5, 5)
		sim.push_rest = 9.0
		var inp := SimInput.new()
		var got := {}
		for f in int(1.6 / DT):
			var t := f * DT
			sim.push_rest = 9.0
			inp.pop = t > 0.1 and t < 0.45
			inp.lock = t > 0.45
			sim.tick(inp, DT)
			for e in sim.events:
				got[e.e] = e
			sim.events.clear()
		check(got.has("missed") and not got.has("lock"), "%.2f m beside it: %s" % [far, got.keys()])
		check(not got.has("manual"), "%.2f m beside it: a manual" % far)
	# and with nothing about it is the manual it always was
	sim.reset(Vector3(20, 0, 20), F, 5.5, 5)
	var inp := SimInput.new()
	var got := {}
	for f in int(1.6 / DT):
		var t := f * DT
		sim.push_rest = 9.0
		inp.pop = t > 0.1 and t < 0.45
		inp.lock = t > 0.45
		sim.tick(inp, DT)
		for e in sim.events:
			got[e.e] = e
		sim.events.clear()
	check(got.has("manual"), "on open ground: %s" % [got.keys()])
