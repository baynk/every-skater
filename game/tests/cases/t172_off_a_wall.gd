extends TestCase
## Round 4, see below. Written before the code (which is the simulation's: main has to say yes first).

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0


## Off a wall or a parapet to the side that is held (the fresh player, frame 16,545: out of speed on the River Parapet he pressed A and Space, for the quay, and came down in the river): out of speed
## Space in the moment in which he comes off it still jumps, to the side of A or D.
func test_off_a_wall_to_the_side_that_is_held() -> void:
	var n := [0, 0]
	for out_x: float in [1.0, -1.0]:
		for c in holder.get_children(): c.free()
		var k := TestKit.new(holder)
		k.plane("concrete", -60, -60, 60, 60)
		k.box("granite", Vector3(-0.25, 0, -40), Vector3(0.25, 0.5, 4), false)
		k.edges.append({"pts": PackedVector3Array([Vector3(0.25 * out_x, 0.5, 4), Vector3(0.25 * out_x, 0.5, -40)]), "kind": "ledge", "surf": "granite", "out": Vector3(out_x, 0, 0), "up": Vector3.UP, "width": 0.0, "group": 0})
		var sim := await make_sim(k)
		for side: float in [1.0, -1.0]:
			for space: bool in [false, true]:
				for when: int in [-30, -6, -1, 0, 1, 4]:
					# (he slides to a stop along it; `when`: ticks before he is out of speed at which A or D goes down, and Space too)
					var stops := -1
					for round_ in 2:
						sim.reset(Vector3(0.6 * out_x, 0, 2), F, 1.7, 3)
						sim.events.clear()
						var a := AimHelp.new()
						a.setup(sim)
						var got := ""
						var off := 0.0
						var popped := false
						for i in 700:
							var inp := SimInput.new()
							inp.pop = i >= 10 and i < 50
							inp.lock = i >= 10 and (stops < 0 or i < stops + when + 8)
							if stops >= 0 and i >= stops + when:
								inp.x = side
								inp.pop = space and i < stops + when + 10
							sim.push_rest = 9.0
							a.hands(inp, false)
							sim.tick(inp, DT)
							for e in sim.events:
								if e.e == "grind_end" and got == "":
									got = e.why
									if stops < 0: stops = i
								popped = popped or (e.e == "pop" and got != "")
								if e.e == "land" and got != "" and off == 0.0: off = sim.pos.x
							sim.events.clear()
						if round_ == 0:
							check(got == "slow", "he is out of speed: %s" % got)
							continue
						n[0] += 1
						var right := side > 0.0
						# (the stick alone is his balance: it decides nothing. Space with it, let go up to 0.14 s after he is off it, is a jump to that side; on the top of it he is not in the river either)
						if space:
							var ok := popped and (signf(off) == side or absf(off) <= 0.25)
							n[1] += int(ok)
							check(ok, "open on the %s, %s held %d ticks after it, Space %s: %s, popped %s, down at x %.2f" % ["right" if out_x > 0 else "left", "D" if right else "A", when, space, got, popped, off])
	info["tries, to that side"] = n
