extends TestCase
## Nobody rides a bar that he did not lock on to (the prover's run along the Upper Handrail: 1.2 s on top of it, faster all the way,
## and then a stop of 2.8 m/s out of nothing).

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


func _bar_y(z: float, slope: float) -> float:
	return 1.2 + slope * z


func test_nobody_floats_along_a_bar() -> void:
	var tries := 0
	var falls := 0
	var worst := 0.0
	for slope: float in [0.0, 0.42]:
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		k.rail("steel", PackedVector3Array([Vector3(0, _bar_y(3.0, slope), 3.0), Vector3(0, _bar_y(-2.4, slope), -2.4)]), 0.025, false)
		var sim := await make_sim(k)
		for v: float in [0.4, 1.5, 3.0, 5.0]:
			for off: float in [-0.06, -0.02, 0.0, 0.03, 0.07]:
				for head: float in [0.0, 25.0, 55.0, 90.0]:
					for drop: float in [0.06, 0.35]:
						var d := F.rotated(Vector3.UP, deg_to_rad(head))
						var at := Vector3(off, _bar_y(2.4, slope) + 0.06 + drop, 2.4)
						sim.reset(at, d, 0.0)
						sim.state = SkaterSim.S.AIR
						sim.grounded = false
						sim.takeoff_kind = "roll"
						sim.takeoff_pos = at
						sim.air_t = 0.3
						sim.lock_cool = 0.0
						sim.vel = F * v
						tries += 1
						var inp := SimInput.new()
						var on := 0.0
						var most := 0.0
						var e0 := 0.5 * v * v + 9.81 * at.y
						var gained := 0.0
						var jerk := 0.0
						var down := false
						for i in 300:
							var v0 := sim.vel
							sim.tick(inp, DT)
							var told := not sim.events.is_empty()
							sim.events.clear()
							if sim.state == SkaterSim.S.BAIL:
								falls += 1
								break
							if sim.state != SkaterSim.S.AIR:
								down = true
								break
							var over := sim.pos.y - _bar_y(sim.pos.z, slope)
							var above: bool = absf(sim.pos.x) < 0.30 and sim.pos.z > -2.5 and over > -0.02 and over < 0.16
							on = on + DT if above else 0.0
							most = maxf(most, on)
							gained = maxf(gained, 0.5 * sim.vel.length_squared() + 9.81 * sim.pos.y - e0)
							if not told:
								jerk = maxf(jerk, (sim.vel - v0 + Vector3(0, 9.81 * DT, 0)).length())
						worst = maxf(worst, most)
						var what := "slope %.2f, %.1f m/s, %.2f m off, %.0f degrees, from %.2f m" % [slope, v, off, head, drop]
						check(most < 0.75, "%s: %.2f s along the bar in the air" % [what, most])
						check(gained < 0.6, "%s: %.1f J/kg out of nothing" % [what, gained])
						check(jerk < 2.0, "%s: %.1f m/s in one tick and not a word" % [what, jerk])
		k.root.queue_free()
		await tree.physics_frame
	info["tries, falls, longest on it"] = [tries, falls, snappedf(worst, 0.01)]
	check(falls > 20, "only %d of %d fell" % [falls, tries])
