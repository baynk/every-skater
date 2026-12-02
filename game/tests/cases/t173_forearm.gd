extends TestCase
## A forearm that has to be somewhere else at once - the way out of a leg it was in has changed sides, the elbow's own point lies between - goes there; it is not there in one picture. Random play on the place
## (motion_audit --fuzz 12 --level, play 1009, pictures 684 to 690): the right forearm turned 84 degrees in one picture and 105 in the next, the hand's way bent by 467 mm.

const BENDS := 75.0                    # mm: motion_audit's limit of a hand


func test_a_forearm_goes_where_it_has_to_be() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	var sim := await make_sim(k)
	sim.reset(Vector3(0, 0, 40), Vector3(0, 0, -1), 4.0, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	for f in 40:
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
	var rig: RiderRig = an.rig
	var q := an.qc
	var fp := []
	var fq := []
	for i in 2:
		var b: Transform3D = rig.g[RiderRig.LF if i == 0 else RiderRig.RF]
		fp.append(b.origin - Vector3(0, rig.ankle_h, 0))
		fq.append(Quaternion(Vector3.UP, 0.0))
	var up := [Vector3(0.75, -0.65, 0.1).normalized(), Vector3(0.75, -0.65, 0.1).normalized()]
	# (forearm before and after, upper arm before and after)
	for turn: Array in [[Vector3(0.9, 0.1, 0.4), Vector3(-0.2, -0.95, 0.2), up[0], up[0]], [Vector3(0.95, -0.2, 0.1), Vector3(-0.4, 0.3, 0.85), up[0], up[0]], [Vector3(0.3, -0.2, 0.93), Vector3(0.5, 0.2, -0.84), up[0], up[0]], [Vector3(0.68, -0.72, 0.12), Vector3(0.2, -0.4, 0.89), Vector3(0.65, -0.53, -0.54), Vector3(0.53, -0.75, 0.40)]]:
		var hist: Array = []
		var worst := 0.0
		var late := 0.0
		for f in 70:
			var f_: Vector3 = (turn[0] if f < 35 else turn[1]).normalized()
			rig.dt = 1.0 / 60.0
			rig.hand_ik = [null, null]
			rig.keep_out = false
			var u_: Vector3 = (turn[2] if f < 35 else turn[3]).normalized()
			rig.solve(an.h, an.qh, q, an.qd, [u_, u_], [f_, f_], fp, fq, an.kdir)
			var h: Vector3 = (rig.g[RiderRig.RH] as Transform3D).origin
			hist.append(h)
			if f > 22:
				worst = maxf(worst, (h - 2.0 * (hist[-2] as Vector3) + (hist[-3] as Vector3)).length() * 1000.0)
			if f >= 35 + 20:
				var el: Vector3 = (rig.g[RiderRig.RLA] as Transform3D).origin
				late = maxf(late, rad_to_deg((q.inverse() * (h - el)).angle_to(Vector3(-f_.x, f_.y, f_.z))))
		var nm := "%s to %s" % [turn[0], turn[1]]
		info[nm] = "%.0f degrees at once: the hand's way bends by %.0f mm in a picture; a third of a second later it is within %.0f degrees of it" % [rad_to_deg((turn[0] as Vector3).angle_to(turn[1])), worst, late]
		check(worst <= BENDS, "%s: the hand's way bends by %.0f mm in a picture (%.0f)" % [nm, worst, BENDS])
		check(late <= 4.0, "%s: a third of a second later the forearm is still %.0f degrees off" % [nm, late])
	an.queue_free()
