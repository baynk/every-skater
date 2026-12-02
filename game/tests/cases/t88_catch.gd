extends TestCase
## Critic of round 2: "catching: good, but always over the bolts, always level; no late or crooked catch". Twenty-four flips from places a hand's breadth apart: how the board lies in the
## moment it is caught, and that it lies straight when the wheels are down. People's (tools/anim/catch_people.py, 24 catches of 24 pieces of footage): the board's pitch -6 to 8 degrees (a
## tenth less, a tenth more), its yaw -20 to 15 off the way he lands, half of them 8 and more away from it, wheels down 0.05 to 0.28 s later.

const A := preload("res://tests/air_audit.gd")
const IDS := ["kickflip", "heelflip", "treflip", "shove", "fs_shove", "laser", "hardflip", "inward"]


func _fly(id: String, x: float, goofy: bool, sim0: SkaterSim, nth: int) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = goofy
	sim.reset(Vector3(x, 0, 40), Vector3(0, 0, -1), 6.0, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	if "cl_n" in an:
		an.set("cl_n", nth)            # (he has flipped so often before)
	var d: Array = A.FLIP_IDS[id]
	var script := [[0.4, "pop", true], [0.76, "pop", false], [0.80, "x", float(d[0])], [0.80, "y", float(d[1])], [0.82, "flip", true], [0.94, "flip", false], [0.96, "x", 0.0], [0.96, "y", 0.0]]
	var inp := SimInput.new()
	var k := 0
	var out := {"caught": false, "pitch": 0.0, "roll": 0.0, "yaw": 0.0, "late": 0.0, "pitch_down": 0.0, "roll_down": 0.0, "jump": 0.0}
	var caught_now := false
	var ready := false
	for f in 150:
		var t := f / 60.0
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		caught_now = false
		for i in 2:
			sim.push_rest = 9.0
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				if e.e == "catch":
					caught_now = true
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		var b := an.board_xf.basis
		if caught_now:
			var axis := -b.z
			out.caught = true
			out.pitch = rad_to_deg(asin(clampf(axis.y, -1.0, 1.0)))
			out.roll = rad_to_deg(asin(clampf(b.x.y, -1.0, 1.0)))
			var ya := rad_to_deg(atan2(axis.x, -axis.z))
			out.yaw = wrapf(ya * 2.0, -180.0, 180.0) / 2.0
			ready = true
		if ready and sim.state == SkaterSim.S.RIDE and out.pitch_down == 0.0 and out.late == 0.0:
			out.late = t
			var axis := -b.z
			out.pitch_down = rad_to_deg(asin(clampf(axis.y, -1.0, 1.0)))
			out.roll_down = rad_to_deg(asin(clampf(b.x.y, -1.0, 1.0)))
			break
		if sim.state == SkaterSim.S.BAIL:
			break
	an.queue_free()
	return out


func test_no_two_catches_are_the_same_and_none_is_level() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	var pitch: Array = []
	var yaw: Array = []
	var down: Array = []
	for i in 24:
		var id: String = IDS[i % IDS.size()]
		var o := _fly(id, 0.37 * i, i % 2 == 1, sim, i)
		check(o.caught, "%s: no catch" % id)
		if not o.caught:
			continue
		pitch.append(float(o.pitch))
		yaw.append(float(o.yaw))
		down.append(maxf(absf(o.pitch_down), absf(o.roll_down)))
		info["%d %s" % [i, id]] = "pitch %+.1f roll %+.1f yaw %+.1f at the catch; %+.1f %+.1f on the wheels" % [o.pitch, o.roll, o.yaw, o.pitch_down, o.roll_down]
	pitch.sort()
	yaw.sort()
	down.sort()
	var spread := func(a: Array) -> float:
		var m := 0.0
		for v: float in a:
			m += v / a.size()
		var s := 0.0
		for v: float in a:
			s += (v - m) * (v - m) / a.size()
		return sqrt(s)
	info["spread"] = "pitch %.1f, yaw %.1f degrees (people 6 and 11)" % [spread.call(pitch), spread.call(yaw)]
	check(spread.call(pitch) >= 2.0, "the board is caught at the same pitch every time (spread %.1f)" % spread.call(pitch))
	check(spread.call(yaw) >= 3.0, "the board is caught straight every time (spread %.1f)" % spread.call(yaw))
	for v: float in pitch:
		check(absf(v) <= 14.0, "pitch %.1f at the catch" % v)
	for v: float in yaw:
		check(absf(v) <= 26.0, "yaw %.1f at the catch" % v)
	check(float(down[-1]) <= 6.0, "the board is %.1f degrees off level as the wheels are down" % down[-1])
