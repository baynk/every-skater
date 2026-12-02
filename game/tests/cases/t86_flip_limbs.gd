extends TestCase
## Critic of round 2 (rounds/02/critic/verdict.md, 3 and 9.6; flip_close.jpg): "at the top of a 360 flip the rear hand hangs inside/over the shin beside the ankle; laser: the board's edge
## stands against the thigh". His words for what is fixed: in 360 and laser flips no hand nearer than 5 cm to a shin, no deck nearer than 3 cm to a thigh. (Other flips as well: they are
## held to the same, as far as it can be seen that they are not there already; those named are the two.) Surface to surface: touch_audit's shapes.

const A := preload("res://tests/air_audit.gd")
const TOUCH := preload("res://tests/touch_audit.gd")
const HAND_SHIN := 0.05
const DECK_THIGH := 0.03


## The board's distance to a limb's axis, less its radius (m): the box of the deck, the touch audit's.
static func _deck_to(board: Transform3D, a: Vector3, b: Vector3, r: float) -> float:
	var inv := board.affine_inverse()
	var best := 9.0
	for i in 17:
		var q: Vector3 = inv * a.lerp(b, i / 16.0)
		q.y -= RiderAnimator.DECK - 0.006
		var d := Vector3(absf(q.x), absf(q.y), absf(q.z)) - TOUCH.BOARD
		best = minf(best, Vector3(maxf(d.x, 0.0), maxf(d.y, 0.0), maxf(d.z, 0.0)).length() + minf(maxf(d.x, maxf(d.y, d.z)), 0.0) - r)
	return best


func _fly(id: String, goofy: bool, x: float, sim0: SkaterSim, drop: float) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = goofy
	sim.reset(Vector3(x, 0, 40), Vector3(0, 0, -1), 6.0, 7)
	sim.push_rest = 9.0
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var d: Array = A.FLIP_IDS[id]
	var script := [[0.4, "pop", true], [0.76, "pop", false], [0.80, "x", float(d[0])], [0.80, "y", float(d[1])], [0.82, "flip", true], [0.94, "flip", false], [0.96, "x", 0.0], [0.96, "y", 0.0]]
	var inp := SimInput.new()
	var k := 0
	var w := {"hand_shin": 9.0, "hs_at": 0.0, "hs": "", "deck_thigh": 9.0, "dt_at": 0.0, "dt": "", "n": 0}
	var t0 := -1.0
	for f in 150:
		var t := f / 60.0
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.push_rest = 9.0
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		if sim.state != SkaterSim.S.AIR:
			if t0 >= 0.0:
				break
			continue
		if t0 < 0.0:
			t0 = t
		w.n += 1
		var P := TOUCH.parts(an.rig)
		for h: String in ["l", "r"]:
			for s: String in ["l", "r"]:
				var c: float = TOUCH.seg_seg(P["hand " + h][0], P["hand " + h][1], P["shin " + s][0], P["shin " + s][1]) - float(P["hand " + h][2]) - float(P["shin " + s][2])
				if c < w.hand_shin:
					w.hand_shin = c
					w.hs_at = t - t0
					w.hs = "hand %s, shin %s" % [h, s]
		for s: String in ["l", "r"]:
			var T: Array = P["thigh " + s]
			var c := _deck_to(an.board_local, T[0], T[1], float(T[2]))
			if c < w.deck_thigh:
				w.deck_thigh = c
				w.dt_at = t - t0
				w.dt = "thigh " + s
	an.queue_free()
	return w


func test_hands_and_board_keep_clear_of_the_legs_in_the_360s() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	for id: String in ["treflip", "laser"]:
		for goofy: bool in [false, true]:
			for x: float in [0.0, 1.37, 2.91, 4.4]:
				var w := _fly(id, goofy, x, sim, 0.0)
				var nm := "%s%s %.1f" % [id, " goofy" if goofy else "", x]
				check(w.n > 20, "%s: %d pictures in the air" % [nm, w.n])
				info[nm] = "a hand %.1f cm from a shin (%s, %.2f s after the pop), the deck %.1f cm from a thigh (%s, %.2f s)" % [w.hand_shin * 100.0, w.hs, w.hs_at, w.deck_thigh * 100.0, w.dt, w.dt_at]
				check(w.hand_shin >= HAND_SHIN, "%s: a hand %.1f cm from a shin (%s, %.2f s; his 5)" % [nm, w.hand_shin * 100.0, w.hs, w.hs_at])
				check(w.deck_thigh >= DECK_THIGH, "%s: the deck %.1f cm from a thigh (%s, %.2f s; his 3)" % [nm, w.deck_thigh * 100.0, w.dt, w.dt_at])
