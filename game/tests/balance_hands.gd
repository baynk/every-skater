extends SceneTree
## How long three kinds of hands hold a grind (rail, 5.5 m/s, no end): who begins, who can, who is good.
##   godot --headless --fixed-fps 60 --path game -s res://tests/balance_hands.gd
## A hand sees the needle when it is further off than `sees`, answers `late` seconds after that with a press of so many frames towards the middle,
## sometimes the wrong way, and looks again when the press is over.

const DT := 1.0 / 120.0
const HANDS := {"begins": [0.30, 0.36, 0.10, 8.0, 3.0, 0.10], "can": [0.22, 0.26, 0.06, 6.0, 2.0, 0.03], "is good": [0.15, 0.17, 0.03, 4.0, 1.5, 0.0]}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -90, 60, 60)
	k.rail("steel", PackedVector3Array([Vector3(0, 0.5, 10), Vector3(0, 0.5, -60)]), 0.025, false)
	k.commit()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in k.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var sim := SkaterSim.new()
	sim.setup(WorldQuery.new(root.get_world_3d()), es)
	for load: float in [0.0, 8.0]:
		for h: String in HANDS:
			var held: Array = []
			for seed in 40:
				held.append(_hold(sim, HANDS[h], load, seed))
			held.sort()
			print("balances spent %2.0f, who %-8s holds (s): shortest %.1f, quarter %.1f, middle %.1f, three quarters %.1f; %d of 40 to the end (12 s)" % [load, h, held[0], held[10], held[20], held[30], held.filter(func(x): return x >= 11.9).size()])
	quit(0)


func _hold(sim: SkaterSim, h: Array, load: float, seed: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + seed
	sim.reset(Vector3(0, 0, 9.5), Vector3(0, 0, -1), 6.0, 7 + seed)
	sim.pos = Vector3(0.0, 0.56, 9.0)
	sim.state = SkaterSim.S.AIR
	sim.vel = Vector3(0, -0.5, -6.0)
	sim.air_t = 0.3
	sim.takeoff_kind = "roll"
	sim.takeoff_pos = sim.pos
	sim.bal_load = load
	var inp := SimInput.new()
	inp.lock = true
	var t0 := -1.0
	var at := -1.0
	var until := -1.0
	var dir := 0.0
	for i in 1500:
		if sim.state == SkaterSim.S.GRIND:
			if t0 < 0.0:
				t0 = sim.time
			sim.grind_v = maxf(sim.grind_v, 5.5)
			if sim.grind_s > 40.0:
				sim.grind_s -= 20.0
			if until < 0.0 and absf(sim.bal) > float(h[0]):
				at = sim.time + maxf(0.10, rng.randfn(h[1], h[2]))
				until = at + maxf(2.0, rng.randfn(h[3], h[4])) / 60.0
				dir = -signf(sim.bal) * (-1.0 if rng.randf() < float(h[5]) else 1.0)
			inp.x = dir if at >= 0.0 and sim.time >= at and sim.time < until else 0.0
			if until >= 0.0 and sim.time >= until:
				until = -1.0
		elif t0 >= 0.0:
			return sim.time - t0
		sim.tick(inp, DT)
		sim.events.clear()
		if t0 >= 0.0 and sim.time - t0 > 12.0:
			return 12.0
	return 0.0
