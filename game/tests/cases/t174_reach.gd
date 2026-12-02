extends TestCase
## Who pops off the face of a ramp and grabs in the same moment bends to the board as a body bends: hips, chest and head are not flung. Random play on the place (motion_audit --fuzz 12 --level, play 1006, picture
## 792): popped off a wall of 69 degrees under its edge, the hand already on its way, the chest was turned 37 degrees more in four pictures and the head's way bent by 96 mm.

const A := preload("res://tests/motion_audit.gd")


func test_he_bends_to_the_board_and_is_not_flung() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.quarter("concrete", Vector3(0, 0, -12), Vector3(0, 0, -1), 60.0, 2.6, 80.0, 6.0)
	var sim := await make_sim(k)
	var worst := {"Hips": [0.0, ""], "UpperChest": [0.0, ""], "Head": [0.0, ""]}
	var plays := 0
	for goofy: bool in [false, true]:
		for slant: float in [0.0, 30.0, 55.0, -30.0, -55.0]:
			for off: float in [0.60, 0.48, 0.36]:
				for st: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					var me := SkaterSim.new()
					me.setup(sim.wq, sim.edges)
					me.goofy = goofy
					var dir := Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(slant))
					me.reset(Vector3(0, 0, -12) - dir * 2.0, dir, 7.4, 7)
					var an := RiderAnimator.new()
					holder.add_child(an)
					an.setup(me, Hero.build())
					an.teleport()
					var inp := SimInput.new()
					var hist := {}
					var popped := -1
					var air := 0
					var t_ := 0
					for f in 150:
						t_ += 1
						if f == 4:
							inp.pop = true
						if popped < 0 and f > 12 and me.state == SkaterSim.S.RIDE and me.up.y < off:
							inp.pop = false
							inp.grab = true
							inp.x = st.x
							inp.y = st.y
							popped = f
						if popped > 0 and f == popped + 26:
							inp.grab = false
						var knock := false
						for i in 2:
							me.push_rest = 9.0
							me.tick(inp, 1.0 / 120.0)
							an.record_tick()
							for e in me.events:
								an.on_event(e)
								knock = knock or e.e in ["air", "land", "pop", "bail", "lock", "wall", "brush", "bump", "roll_off", "clip"]
							me.events.clear()
						an.update(1.0 / 60.0, 1.0)
						if knock:
							t_ = 0
						if me.state == SkaterSim.S.BAIL or popped > 0 and f > popped + 34:
							break
						for j: String in worst:
							var p: Vector3 = an.global_transform * (an.rig.g[{"Hips": RiderRig.HIPS, "UpperChest": RiderRig.UCHEST, "Head": RiderRig.HEAD}[j]] as Transform3D).origin
							var h: Array = hist.get_or_add(j, [])
							h.append(p)
							if h.size() > 3 and popped > 0 and me.state == SkaterSim.S.AIR and t_ > 2:
								air += 1
								var b: float = (p - 2.0 * (h[-2] as Vector3) + (h[-3] as Vector3)).length() * 1000.0
								if b > worst[j][0]:
									worst[j] = [b, "%s slant %.0f off at %.2f stick %s, %.2f s after the pop (%s)" % ["goofy" if goofy else "regular", slant, off, st, (f - popped) / 60.0, an.grab_pose]]
					plays += int(air > 20)
					an.queue_free()
	info["flights"] = plays
	for j: String in worst:
		info[j] = "%.0f mm: %s" % worst[j]
		check(worst[j][0] <= A.JUMP[j], "%s: its way bends by %.0f mm in a picture (%.0f): %s" % [j, worst[j][0], A.JUMP[j], worst[j][1]])
	check(plays > 60, "only %d flights" % plays)
