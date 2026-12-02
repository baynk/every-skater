extends TestCase
## Over a sharp corner at a walk (a steep bank's lip, a pool's) the board is a board and not a line between its wheels: the corner is never
## further in than the deck's underside is over the wheels' bottoms. (A wild player of the prover, Gauge Pool, Nov 26: 11 cm under the deck.)

const DT := 1.0 / 120.0
const F := Vector3(0, 0, -1)
const UNDER := 0.0895


## How far what is solid stands in over the wheels' line at the board's middle.
func _in(sim: SkaterSim) -> float:
	if not sim.wq.ray(sim.pos + sim.up * 0.30, sim.pos - sim.up * 0.001):
		return 0.0
	return (sim.wq.hit_pos - sim.pos).dot(sim.up)


func test_up_over_a_lip_and_down_it() -> void:
	for arc: float in [30.0, 45.0, 60.0, 68.0, 75.0]:
		for down: bool in [false, true]:
			var k := TestKit.new(holder)
			k.plane("concrete", -60, -60, 60, 60)
			var R := 1.8
			var h := k.quarter("concrete", Vector3(0, 0, -10), F, 24, R, arc, 8.0)
			var dl := 10.0 + R * sin(deg_to_rad(arc))
			var sim := await make_sim(k)
			var inp := SimInput.new()
			var worst := 0.0
			var ticks := 0
			var how := ""
			var over := 0
			var fell := 0
			var tries := 0
			var step := 0.0
			for ang: float in [0.0, 20.0, 40.0]:
				for vl in range(3, 34, 2):
					tries += 1
					var v := vl * 0.1
					var dir := F.rotated(Vector3.UP, deg_to_rad(ang))
					if down:
						dir = -dir
						sim.reset(Vector3(0, h, -dl - 1.2) - dir * 0.0, dir, maxf(v, 1.2), 3)
					else:
						sim.reset(Vector3(0, 0, -9.5) - dir * 1.0, dir, sqrt(v * v + 2.0 * 9.81 * h), 3)
					var got := false
					var was := sim.pos + sim.snap_off
					for i in 260:
						inp.clear()
						sim.push_rest = 99.0
						sim.tick(inp, DT)
						for e: Dictionary in sim.events:
							if e.e == "bail":
								fell += 1
						sim.events.clear()
						var now := sim.pos + sim.snap_off
						if sim.grounded:
							step = maxf(step, (now - was).length() - sim.vel.length() * DT)
							var d := _in(sim)
							if d > UNDER + 0.004:
								ticks += 1
							if d > worst:
								worst = d
								how = "%d deg, %.1f m/s, tick %d, up.y %.2f" % [ang, v, i, sim.up.y]
							got = got or (sim.pos.y < 0.02 if down else -sim.pos.z - dl > 0.4 and sim.pos.y > h - 0.02)
						was = now
						if sim.state == SkaterSim.S.BAIL:
							break
					over += int(got)
			info["%d deg %s: deepest (m), ticks too deep, over of tries, falls, quickest step (m)" % [arc, "down" if down else "up"]] = [snappedf(worst, 0.001), ticks, "%d of %d" % [over, tries], fell, snappedf(step, 0.001)]
			check(ticks == 0, "%d degrees, %s: the corner is %.3f m in over the wheels (%s), %d ticks" % [arc, "down" if down else "up", worst, how, ticks])
			for c in holder.get_children():
				c.queue_free()
			await tree.physics_frame
			await tree.physics_frame
