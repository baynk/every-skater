extends TestCase
## How he comes down on the flat. Of 26 tracked people who landed an ollie or a flip and stayed on (tools/anim/along_people.py), 23 have their trunk at most 19 degrees
## behind, along the board, at the touch; 14 degrees in front of it in the middle, and as much 0.1, 0.2, 0.35 s later; who comes down 30 degrees and more behind it turns
## half round or falls. Three of the pieces of footage we came down with (an ollie, the 360 flip, what follows a kickflip) were of men on their way off the
## back: 20 to 36 degrees behind in three of five tricks, for half a second.

const A := preload("res://tests/air_audit.gd")


func _down(sim: SkaterSim, n: int, goofy: bool, extra: Array) -> Array:
	var me := SkaterSim.new()
	me.setup(sim.wq, sim.edges)
	me.goofy = goofy
	me.reset(Vector3(0, 0, 40), Vector3(0, 0, -1), 6.0, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(me, Hero.build())
	# (which piece of footage it is goes by how often he has jumped)
	an.air_n = n
	an.teleport()
	var inp := SimInput.new()
	var sc: Array = [[0.3, "pop", true], [0.7, "pop", false]] + extra
	var k := 0
	var td := -1.0
	var out: Array = []
	for f in 110:
		var t := f / 60.0
		while k < sc.size() and float(sc[k][0]) <= t + 1e-6:
			inp.set(sc[k][1], sc[k][2])
			k += 1
		for i in 2:
			me.push_rest = 9.0
			me.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in me.events:
				an.on_event(e)
				if e.e == "land":
					td = t
			me.events.clear()
		an.update(1.0 / 60.0, 1.0)
		var o := A.body(an, me, t)
		out.append([t, rad_to_deg(atan2((o.trunk as Vector3).z, (o.trunk as Vector3).y))])
		if td > 0.0 and t > td + 0.36:
			break
	an.queue_free()
	return out.filter(func(q): return td > 0.0 and q[0] >= td - 0.03).map(func(q): return [q[0] - td, q[1]])


func test_he_comes_down_over_his_feet() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	var moves: Array = []
	for n in 3:
		moves.append(["ollie %d" % n, n, []])
	for id: String in ["kickflip", "heelflip", "shove", "treflip", "hardflip"]:
		var d: Array = A.FLIP_IDS[id]
		for n in (2 if id in ["kickflip", "treflip"] else 1):
			moves.append(["%s %d" % [id, n], n, [[0.74, "x", float(d[0])], [0.74, "y", float(d[1])], [0.76, "flip", true], [0.88, "flip", false], [0.9, "x", 0.0], [0.9, "y", 0.0]]])
	moves.append(["indy", 0, [[0.78, "grab", true], [1.06, "grab", false]]])
	var worst := 0.0
	for goofy: bool in [false, true]:
		for m: Array in moves:
			var fr := _down(sim, m[1], goofy, m[2])
			check(fr.size() > 15, "%s: no landing" % m[0])
			var most := -INF
			var when := 0.0
			for q: Array in fr:
				if q[1] > most:
					most = q[1]
					when = q[0]
			worst = maxf(worst, most)
			info["%s%s" % [m[0], " goofy" if goofy else ""]] = "%.0f at %+.2f" % [most, when]
			check(most <= 20.0, "%s%s: the trunk %.0f degrees behind, %.2f s after the touch" % [m[0], " goofy" if goofy else "", most, when])
	info["worst"] = snappedf(worst, 0.1)
