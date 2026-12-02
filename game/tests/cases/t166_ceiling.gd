extends TestCase
## A ceiling that comes into sight over where he will be in a quarter of a second takes his hips down as fast as legs go, not in one picture. Random play (motion_audit --fuzz, play 1011): flying past the
## side of a bank in the lot (whose side is open), under its plateau at 1.40 m, the hips went 0.36 m down in one picture, the head, the chest and the hands with them.

const JERK := 45.0                     # mm a picture that a hip's way may be bent by (motion audit: 30 in what it plays, 38 where the board jumps): what was 337


func test_a_ceiling_ahead_takes_him_down_smoothly() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.bank("concrete", Vector3(0, 0, -24), Vector3(0, 0, -1), 6, 1.4, 28.0, 4.0)
	var sim := await make_sim(k)
	for goofy: bool in [false, true]:
		for dx: float in [0.0, 0.15, -0.15]:
			var me := SkaterSim.new()
			me.setup(sim.wq, sim.edges)
			me.goofy = goofy
			me.reset(Vector3(3.865 + dx, 0.0, -26.64), Vector3(-0.59, 0, -0.81), 3.8, 7)
			me.pos = Vector3(3.865 + dx, 0.868, -26.64)
			me.state = SkaterSim.S.AIR
			me.vel = Vector3(-2.29, -0.976, -3.10)
			me.air_t = 0.3
			me.takeoff_kind = "pop"
			me.takeoff_pos = me.pos
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(me, Hero.build())
			an.teleport()
			var inp := SimInput.new()
			var hist: Array = []
			var worst := 0.0
			var at := 0.0
			var low := 9.0
			for f in 26:
				for i in 2:
					me.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in me.events:
						an.on_event(e)
					me.events.clear()
				an.update(1.0 / 60.0, 1.0)
				if me.state != SkaterSim.S.AIR:
					break
				var h: Vector3 = an.global_transform * (an.rig.g[RiderRig.HIPS] as Transform3D).origin
				hist.append(h)
				low = minf(low, h.y - me.pos.y)
				if hist.size() > 3 and f > 3:
					var j: float = ((hist[-1] as Vector3) - 2.0 * (hist[-2] as Vector3) + (hist[-3] as Vector3)).length() * 1000.0
					if j > worst:
						worst = j
						at = f / 60.0
			info["%s dx %.2f" % ["goofy" if goofy else "regular", dx]] = "the hips' way bends by %.0f mm a picture at the most (%.2f s), lowest %.2f over the board" % [worst, at, low]
			check(hist.size() > 8, "he flew %d pictures" % hist.size())
			check(worst <= JERK, "%s dx %.2f: the hips' way bends by %.0f mm in a picture, at %.2f s (%.0f)" % ["goofy" if goofy else "regular", dx, worst, at, JERK])
			an.queue_free()
