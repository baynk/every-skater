extends TestCase
## Walls close together. A wild player of the prover (run 129 on n14, Nov 26) rode a barrier that stands 0.80 m from the boundary wall: on the
## wall his body lies across, so it lay through the boundary wall, was pushed out on its far side and fell out of the place. A wallride and a
## plant ask for room across now, at the start and all the way; a body is never pushed out to the side its board is not on; and the inside
## of a wall is nothing to ride.

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0
const S := SkaterSim.S


## Two walls along z, `gap` apart (the near one's face at x = 0, its solid at x > 0; the far one's face at x = -gap).
func _slot(gap: float, thick: float, high := 3.0) -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("concrete", Vector3(0.0, 0, -50), Vector3(thick, high, 50), false)
	k.box("brick", Vector3(-gap - thick, 0, -50), Vector3(-gap, high, 50), false)
	return k


func _clear_away() -> void:
	for c in holder.get_children():
		c.queue_free()
	await tree.physics_frame
	await tree.physics_frame


## How far he is in anything: ticks in which the line from his board to his head goes through a surface, and how far out he has got.
func _watch(sim: SkaterSim, gap: float, r: Dictionary) -> void:
	if sim.state == S.BAIL:
		return
	var a := sim.pos + sim.up * 0.165
	var b := sim.pos + sim.up * 1.36
	var through := sim.wq.ray(a, b)
	r.run = int(r.run) + 1 if through else 0
	r.most = maxi(r.most, r.run)
	r.out = maxf(r.out, maxf(sim.pos.x, -gap - sim.pos.x))


func test_a_plant_in_a_slot() -> void:
	for gap: float in [0.70, 0.90, 1.20]:
		for thick: float in [0.25, 0.6]:
			var sim := await make_sim(_slot(gap, thick))
			var inp := SimInput.new()
			var r := {"run": 0, "most": 0, "out": 0.0}
			var wedged := 0
			var walls := 0
			for vx: float in [1.2, 2.2, 3.4]:
				for vz: float in [0.0, 0.6, -2.0, -4.5]:
					for y: float in [0.35, 0.70, 1.3]:
						for side: float in [0.35, 0.6]:
							sim.reset(Vector3(-gap * side, y, 0), Vector3(1, 0, 0), 0.0, 5)
							sim.state = S.AIR
							sim.grounded = false
							sim.pos.y = y
							sim.vel = Vector3(vx, 0.5, vz)
							r.run = 0
							for i in 150:
								inp.clear()
								inp.lock = true
								sim.push_rest = 99.0
								sim.tick(inp, DT)
								for e: Dictionary in sim.events:
									if e.e == "wall":
										walls += 1
									elif e.e == "bail" and String(e.why) == "Wedged in":
										wedged += 1
								sim.events.clear()
								_watch(sim, gap, r)
								if sim.state == S.BAIL:
									break
			info["slot %.2f, walls %.2f thick: walls caught, longest through a surface (ticks), out by (m), wedged" % [gap, thick]] = [walls, r.most, snappedf(r.out, 0.001), wedged]
			check(r.most <= 6, "slot of %.2f m (walls %.2f m): from board to head he is through a surface for %d ticks" % [gap, thick, r.most])
			check(r.out <= 0.06, "slot of %.2f m (walls %.2f m): his board gets %.2f m past a face" % [gap, thick, r.out])
			check(wedged == 0, "slot of %.2f m: wedged in %d times" % [gap, wedged])
			await _clear_away()


func test_a_ride_in_a_slot() -> void:
	for gap: float in [0.80, 1.10, 1.30]:
		for thick: float in [0.25, 0.6]:
			var sim := await make_sim(_slot(gap, thick))
			var inp := SimInput.new()
			var r := {"run": 0, "most": 0, "out": 0.0}
			var wedged := 0
			var walls := 0
			for ang: float in [8.0, 16.0, 26.0]:
				for v: float in [3.5, 5.5, 7.5]:
					for hold: float in [0.05, 0.14, 0.30]:
						for out: int in [0, 1, 2]:
							var a := deg_to_rad(ang)
							sim.reset(Vector3(-gap * 0.55, 0, 30), Vector3(sin(a), 0, -cos(a)), v, 7)
							r.run = 0
							var on := -1.0
							for i in 260:
								var t := i * DT
								inp.clear()
								inp.pop = t < hold or out == 1 and on >= 0.0 and t - on > 0.10 and t - on < 0.16
								inp.lock = t > hold and not (out == 2 and on >= 0.0 and t - on > 0.28)
								sim.push_rest = 99.0
								sim.tick(inp, DT)
								for e: Dictionary in sim.events:
									if e.e == "wall":
										walls += 1
										on = t
									elif e.e == "bail" and String(e.why) == "Wedged in":
										wedged += 1
								sim.events.clear()
								_watch(sim, gap, r)
								if sim.state == S.BAIL:
									break
			info["slot %.2f, walls %.2f thick: walls caught, longest through a surface (ticks), out by (m), wedged" % [gap, thick]] = [walls, r.most, snappedf(r.out, 0.001), wedged]
			check(r.most <= 6, "slot of %.2f m (walls %.2f m): from board to head he is through a surface for %d ticks" % [gap, thick, r.most])
			check(r.out <= 0.06, "slot of %.2f m (walls %.2f m): his board gets %.2f m past a face" % [gap, thick, r.out])
			check(wedged == 0, "slot of %.2f m: wedged in %d times" % [gap, wedged])
			await _clear_away()


## Where there is room, nothing is lost: a wall beside another one two metres away is ridden as one that stands alone.
func test_with_room_it_is_a_wall_like_any_other() -> void:
	var n := {}
	for gap: float in [2.0, 30.0]:
		var sim := await make_sim(_slot(gap, 0.6))
		var inp := SimInput.new()
		n[gap] = [0, 0.0]
		for ang: float in [14.0, 22.0, 32.0]:
			for v: float in [4.5, 6.0]:
				for q in 8:
					var a := deg_to_rad(ang)
					var dir := Vector3(sin(a), 0, -cos(a))
					var d := 0.45 + 0.12 * q
					if d > 1.5:
						continue
					sim.reset(Vector3(-d, 0, 30) - dir * 0.0, dir, v, 7)
					for i in 200:
						var t := i * DT
						inp.clear()
						inp.pop = t < 0.10
						inp.lock = t > 0.14
						sim.push_rest = 99.0
						sim.tick(inp, DT)
						for e: Dictionary in sim.events:
							if e.e == "wall":
								n[gap][0] += 1
						sim.events.clear()
						if sim.state == S.WALL:
							n[gap][1] += DT
		await _clear_away()
	info["walls caught and seconds on them: two metres, thirty"] = [n[2.0], n[30.0]]
	check(n[30.0][0] > 12, "walls caught: %d" % n[30.0][0])
	check(n[2.0][0] >= n[30.0][0] - 1 and n[2.0][1] >= n[30.0][1] * 0.93, "in a slot of 2 m: %s, alone: %s" % [n[2.0], n[30.0]])


## From inside a wall there is no wall to ride.
func test_the_inside_of_a_wall_is_no_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 60, 60)
	k.box("concrete", Vector3(0.0, 0, -50), Vector3(0.9, 3.0, 50), false)
	var sim := await make_sim(k)
	sim.reset(Vector3(-0.3, 0.8, 0), F, 0.0)
	sim.vel = Vector3(-1.0, 0, -4.0)
	# he stands inside, 12 cm from the face, and goes towards it
	sim.pos = Vector3(0.12, 0.8, 0)
	check(not sim._start_wall(Vector3(1, 0, 0), sim.pos), "the inside of a wall was caught")
	# and outside, from as far, it is one
	sim.pos = Vector3(-0.10, 0.8, 0)
	sim.vel = Vector3(1.0, 0, -4.0)
	check(sim._start_wall(Vector3(-1, 0, 0), sim.pos), "the outside of a wall was not caught")
