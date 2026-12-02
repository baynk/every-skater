extends TestCase
## A body is solid to itself: arms lie against the trunk and do not go into it, a foot that pushes goes round the other one, a
## shoe is over the board that turns under it, and whoever stands on the board at the start stands there from the first frame.
## (Every move is measured by tests/touch_audit.gd; this holds the ones seen all the time.)

const AUDIT := preload("res://tests/touch_audit.gd")
const DEEP := 0.020


func _kit() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -90, 60, 60)
	k.box("granite", Vector3(0.0, 0, -14), Vector3(0.6, 0.42, -6), true)
	return k


## [frames, {pair: [frames, worst]}]; `first` is how many frames at the start are looked at apart.
func _watch(sim: SkaterSim, goofy: bool, at: Vector3, speed: float, secs: float, script: Array, first := 0) -> Array:
	sim.goofy = goofy
	sim.reset(at, Vector3(0, 0, -1), speed, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var k := 0
	var n := 0
	var seen := {}
	for f in int(secs * 60.0):
		while k < script.size() and float(script[k][0]) <= f / 60.0 + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		n += 1
		if first > 0 and f >= first:
			break
		for q: Array in AUDIT.inside(an.rig, an.board.transform):
			if q[1] > DEEP:
				var s: Array = seen.get(q[0], [0, 0.0])
				seen[q[0]] = [int(s[0]) + 1, maxf(s[1], q[1])]
	an.queue_free()
	return [n, seen]


func test_he_stands_as_he_would_from_the_first_frame() -> void:
	var sim := await make_sim(_kit())
	for goofy: bool in [false, true]:
		for speed: float in [0.0, 3.0, 7.0]:
			var r := _watch(sim, goofy, Vector3(20, 0, 8), speed, 0.5, [], 14)
			check((r[1] as Dictionary).is_empty(), "%s at %.0f m/s: %s" % ["goofy" if goofy else "regular", speed, r[1]])


func test_a_push_goes_round_the_other_foot() -> void:
	var sim := await make_sim(_kit())
	for goofy: bool in [false, true]:
		var r := _watch(sim, goofy, Vector3(20, 0, 8), 4.0, 4.0, [[0.05, "push", true]])
		check((r[1] as Dictionary).is_empty(), "%s: %s" % ["goofy" if goofy else "regular", r[1]])


func test_arms_stay_out_of_the_trunk() -> void:
	var sim := await make_sim(_kit())
	var moves := {
		"ollie": [[0.4, "pop", true], [0.85, "pop", false]],
		"kickflip": [[0.4, "pop", true], [0.85, "pop", false], [0.87, "flip", true], [0.97, "flip", false]],
		"grind": [[0.5, "pop", true], [2.28, "pop", false], [2.38, "lock", true]],
		"boardslide": [[0.5, "pop", true], [2.28, "pop", false], [2.30, "x", 1.0], [2.38, "lock", true], [2.95, "x", 0.0]],
		"noseslide": [[0.5, "pop", true], [2.28, "pop", false], [2.30, "x", -1.0], [2.38, "lock", true], [2.95, "x", 0.0]],
		"manual": [[0.4, "lock", true], [1.8, "lock", false]],
		"carve": [[0.3, "x", 1.0], [1.2, "x", -1.0], [2.4, "x", 0.0]],
	}
	var all := {}
	for goofy: bool in [false, true]:
		for m: String in moves:
			var r := _watch(sim, goofy, Vector3(-0.45, 0, 8), 6.0, 3.6, moves[m])
			for p: String in r[1]:
				all["%s%s: %s" % [m, " goofy" if goofy else "", p]] = r[1][p]
			for p: String in ["forearm in trunk", "hand in trunk", "forearm in head", "hand in head", "upper arm in head"]:
				check(not (r[1] as Dictionary).has(p), "%s%s: %s %s" % [m, " (goofy)" if goofy else "", p, r[1].get(p)])
			if r[1].has("shoe in deck"):
				check(int(r[1]["shoe in deck"][0]) <= 3 and float(r[1]["shoe in deck"][1]) < 0.045, "%s%s: shoe in deck %s" % [m, " (goofy)" if goofy else "", r[1]["shoe in deck"]])
	info["more than 20 mm inside, frames and worst"] = all
