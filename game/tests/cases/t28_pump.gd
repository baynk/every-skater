extends TestCase
## Speed in ramps: legs that work by themselves keep him rolling, legs that are asked to (POP held through the curve, let go at the lip)
## take him two metres and more over the coping within a few walls. (Round 1's judge: "a big air: we have none"; the critic's airs in the
## basin rose 0.6 to 1.1 m, theirs two to three, and nothing in the game said how it is done.)

const F := Vector3(0, 0, -1)
const DT := 1.0 / 120.0
const RAD := 2.4
const H := 2.233                 # the coping: RAD * (1 - cos 86)


## Two walls that face each other, 2.23 m to the coping, a deck on each.
func _halfpipe() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("smooth", -30, -3, 30, 3)
	k.quarter("smooth", Vector3(0, 0, -3), F, 60.0, RAD, 86.0, 6.0)
	k.quarter("smooth", Vector3(0, 0, 3), -F, 60.0, RAD, 86.0, 6.0)
	return k


func _foot(s: SkaterSim) -> float:
	return sqrt(s.vel.length_squared() + 2.0 * 9.81 * maxf(s.pos.y, 0.0))


## Nothing held: he goes on from wall to wall, as fast as he rolls on the flat, and does not fly out of it by himself.
func test_legs_keep_him_rolling() -> void:
	var sim := await make_sim(_halfpipe())
	for hard: bool in [false, true]:
		for v: float in [3.5, 5.0, 6.0]:
			# (who comes that slow pushes with his foot where it is flat; the others are left to their legs)
			sim.reset(Vector3(0, 0, 2.5), F, v)
			var inp := SimInput.new()
			var feet: Array = []
			var at: Array = []
			var was_z := 2.5
			var top := 0.0
			for i in int(20.0 / DT):
				if v > 4.0:
					sim.push_rest = 99.0
				inp.push = hard
				sim.tick(inp, DT)
				sim.events.clear()
				top = maxf(top, sim.pos.y)
				if sim.state == SkaterSim.S.BAIL:
					break
				if signf(sim.pos.z) != signf(was_z) and sim.state == SkaterSim.S.RIDE:
					feet.append(snappedf(_foot(sim), 0.01))
					at.append(i * DT)
				was_z = sim.pos.z
			info["%.1f m/s%s" % [v, ", PUSH" if hard else ""]] = [feet.slice(0, 3), feet.slice(-2), snappedf(top, 0.01)]
			check(sim.state != SkaterSim.S.BAIL, "%.1f m/s: fell (%s)" % [v, sim.bail_why])
			# (Eight crossings in 20 s, Nov 26, counts how long he takes to the first one too. Who comes with 3.5 m/s is 0.15 s later there than who comes with 6; his eighth with PUSH held is at 20.02 s since 170a17fd, which made
			# PUSH faster (8.3 m/s at the foot; the limit had been 6.6 to 7.8). His swings take 2.76 s: to the hundredth what a body takes without any friction that has 8.32 m/s at the foot of these walls (6 m flat, 2.4 m round,
			# up to 3.52 m and down again at 9.81), and the first one, from 5.2 m/s, 2.87. Nobody can be there sooner at that speed. So for him seven; and for everybody that no swing from the third on takes longer than 2.80 s,
			# which was not asked before and is what "he keeps rolling" means)
			var most := 7 if hard and v < 4.0 else 8
			check(feet.size() >= most, "%.1f m/s: crossed the flat only %d times in 20 s" % [v, feet.size()])
			var longest := 0.0
			for k in range(3, at.size()):
				longest = maxf(longest, at[k] - at[k - 1])
			check(longest <= 2.80, "%.1f m/s%s: a swing of %.2f s" % [v, ", PUSH held" if hard else "", longest])
			if feet.size() >= most:
				var last: float = feet[-1]
				check(last >= (7.2 if hard else 5.8) and last <= (9.0 if hard else 6.7), "%.1f m/s%s: after 20 s %.2f m/s" % [v, ", PUSH held" if hard else "", last])
			if not hard:
				check(top <= H + 0.05, "%.1f m/s: flew out of it with nothing held: %.2f m" % [v, top])


## POP held through the bottom and up the wall, let go at the lip.
func test_pumped_airs_are_big() -> void:
	var sim := await make_sim(_halfpipe())
	for v: float in [5.0, 6.0, 7.0]:
		sim.reset(Vector3(0, 0, 2.5), F, v)
		var inp := SimInput.new()
		var airs: Array = []
		var most := 0.0
		var t_air := 0.0
		var longest := 0.0
		var fastest := 0.0
		for i in int(26.0 / DT):
			sim.push_rest = 99.0
			var up_wall: bool = sim.state == SkaterSim.S.RIDE and sim.vel.y > 0.3
			var at_lip: bool = sim.state == SkaterSim.S.RIDE and sim.pos.y > H - 0.30 and sim.vel.y > 0.0
			inp.pop = sim.state == SkaterSim.S.RIDE and (sim.up.y > 0.30 or up_wall) and not at_lip
			sim.tick(inp, DT)
			sim.events.clear()
			if sim.state == SkaterSim.S.BAIL:
				break
			if sim.state == SkaterSim.S.RIDE:
				fastest = maxf(fastest, _foot(sim))
			if sim.state == SkaterSim.S.AIR:
				most = maxf(most, sim.pos.y - H)
				t_air += DT
			else:
				if t_air > 0.25:
					airs.append(snappedf(most, 0.01))
					longest = maxf(longest, t_air)
				most = 0.0
				t_air = 0.0
		info["%.1f m/s" % v] = {"airs": airs, "longest": snappedf(longest, 0.01), "fastest": snappedf(fastest, 0.01)}
		check(sim.state != SkaterSim.S.BAIL, "%.1f m/s: fell (%s)" % [v, sim.bail_why])
		check(airs.size() >= 5, "%.1f m/s: only %d airs in 26 s" % [v, airs.size()])
		if airs.size() >= 5:
			check(float(airs.slice(0, 2).max()) >= 1.0, "%.1f m/s: the second wall: %s" % [v, airs])
			check(float(airs.slice(0, 4).max()) >= 2.0, "%.1f m/s: the fourth wall: %s" % [v, airs])
			check(float(airs.max()) >= 2.7 and float(airs.max()) <= 3.6, "%.1f m/s: the best %s" % [v, airs])
			check(longest >= 1.4, "%.1f m/s: the longest air %.2f s" % [v, longest])


## What a push of the legs gave is told, once, when it is over: the lesson about it is done by it.
func test_a_pump_is_told() -> void:
	var sim := await make_sim(_halfpipe())
	sim.reset(Vector3(0, 0, 2.5), F, 6.0)
	var inp := SimInput.new()
	var told: Array = []
	for i in int(3.0 / DT):
		sim.push_rest = 99.0
		inp.pop = sim.state == SkaterSim.S.RIDE and not (sim.pos.y > H - 0.30 and sim.vel.y > 0.0)
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "pump":
				told.append(snappedf(float(e.gain), 0.01))
		sim.events.clear()
	info["told"] = told.duplicate()
	check(told.size() >= 1 and float(told[0]) >= 0.5, "pumps told: %s" % [told])
	# nothing held: the legs do it, nothing is told
	sim.reset(Vector3(0, 0, 2.5), F, 5.0)
	told.clear()
	for i in int(6.0 / DT):
		sim.push_rest = 99.0
		inp.pop = false
		sim.tick(inp, DT)
		for e in sim.events:
			if e.e == "pump":
				told.append(e.gain)
		sim.events.clear()
	check(told.is_empty(), "nothing held, and told: %s" % [told])
	# and on the flat a crouch is no pump
	sim.reset(Vector3(0, 0, 0), Vector3.RIGHT, 6.0)
	for i in int(2.0 / DT):
		inp.pop = true
		sim.tick(inp, DT)
		for e in sim.events:
			check(e.e != "pump", "a crouch on the flat is told as a pump")
		sim.events.clear()
