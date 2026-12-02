extends TestCase
## He settles on an edge and on two wheels in 0.45 s at the most in the mean (games 0.31 read by eye, game/tests/measure_ours.gd's reading, the same rides and definition: the pose is the one he then
## holds, eight joints within 2 cm and 15 % of what they were at the touch), and lives all the while: "frozen, arms out, stiff" said the critic of manuals, long grinds and big airs. So he moves in
## the first half second after he has settled too, and more from 0.9 s on: cm a second of eight joints against his feet. Measured as frozen (round 3): grinds 0.625 s, manuals 0.508 s; since 011f4241
## (Nov 27), before it 0.40 and 0.42 on a body that stood still.

const M := preload("res://tests/measure_ours.gd")
const J := {"lsh": RiderRig.LUA, "rsh": RiderRig.RUA, "lel": RiderRig.LLA, "rel": RiderRig.RLA, "lhi": RiderRig.LUL, "rhi": RiderRig.RUL, "lkn": RiderRig.LLL, "rkn": RiderRig.RLL, "lft": RiderRig.LF, "rft": RiderRig.RF}

static var _got := {}


func _play(sim0: SkaterSim, pos: Vector3, deg: float, speed: float, secs: float, script: Array) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.reset(pos, Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))), speed, 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var sc := script.duplicate()
	sc.sort_custom(func(x, y): return x[0] < y[0])
	var k := 0
	var fr: Array = []
	var ev: Array = []
	for f in int(secs * 60.0):
		while k < sc.size() and float(sc[k][0]) <= f / 60.0 + 1e-6:
			inp.set(sc[k][1], sc[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
				var x: Dictionary = e.duplicate()
				x["f"] = f
				ev.append(x)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		var P := {}
		for n: String in J:
			P[n] = an.global_transform * (an.rig.g[J[n]] as Transform3D).origin
		fr.append({"J": P, "st": sim.state, "fwd": sim.fwd, "up": sim.up})
	an.queue_free()
	return {"fr": fr, "ev": ev}


## [seconds until he has settled, cm a second of eight joints at 0.45 to 0.80 s, and at 0.90 to 1.40 s] of every ride.
func _rides() -> Dictionary:
	if not _got.is_empty():
		return _got
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.box("granite", Vector3(20.0, 0, -16), Vector3(20.6, 0.42, 1), true)
	k.rail("steel", PackedVector3Array([Vector3(30, 0.40, 1), Vector3(30, 0.40, -14)]))
	var sim0 := await make_sim(k)
	_got = {"grind": [], "manual": []}
	for m: Array in [["ledge", Vector3(19.35, 0, 9.0)], ["rail", Vector3(29.35, 0, 9.0)]]:
		for d: Array in [[0, 0], [0, -1], [0, 1], [-1, 1], [1, -1], [1, 0], [-1, 0], [1, 1], [-1, -1]]:
			for when: float in [0.95, 1.0, 1.05]:
				var p := _play(sim0, m[1], 4.0, 6.5, 3.4, [[0.45, "pop", true], [0.85, "pop", false], [when, "lock", true], [when, "x", float(d[0])], [when, "y", float(d[1])], [2.6, "lock", false]])
				_take(_got.grind, p, "lock", SkaterSim.S.GRIND)
	for hold: float in [0.2, 0.35]:
		var p := _play(sim0, Vector3(0, 0, 30), 0.0, 6.0, 4.5, [[1.5, "pop", true], [1.5 + hold, "pop", false], [1.9 + hold, "lock", true], [3.6 + hold, "lock", false]])
		_take(_got.manual, p, "manual", SkaterSim.S.RIDE)
	return _got


func _take(into: Array, p: Dictionary, what: String, st: int) -> void:
	for e: Dictionary in p.ev:
		if e.e != what:
			continue
		var s := M.settled(p.fr, int(e.f), st)
		if s >= 0.0:
			into.append([s, _moves(p.fr, int(e.f), 0.45, 0.80), _moves(p.fr, int(e.f), 0.90, 1.40)])
		return


func _moves(fr: Array, f0: int, from: float, to: float) -> float:
	var sum := 0.0
	var n := 0
	for f in range(f0 + int(from * 60.0) + 1, f0 + int(to * 60.0) + 1):
		if f >= fr.size() or fr[f].st != fr[f0].st:
			break
		sum += M.step(fr, f) * M.HEIGHT * 100.0 * 60.0
		n += 1
	return sum / n if n > 4 else -1.0


func _mean(a: Array, i: int) -> Array:
	var x := a.filter(func(q): return float(q[i]) >= 0.0)
	return [x.reduce(func(s, q): return s + float(q[i]), 0.0) / maxf(x.size(), 1.0), x.size()]


func test_settled_in_time() -> void:
	var all := await _rides()
	for what: String in ["grind", "manual"]:
		var m: Array = _mean(all[what], 0)
		var most := 0.0
		for q: Array in all[what]:
			most = maxf(most, float(q[0]))
		info[what] = "settled after %.3f s in the mean (%d of them), the longest %.3f" % [m[0], m[1], most]
		check(m[1] >= (36 if what == "grind" else 2), "%s: %d rides" % [what, m[1]])
		check(float(m[0]) <= 0.45, "%s: settled after %.3f s in the mean (0.45)" % [what, m[0]])
		check(most <= 0.56, "%s: the longest %.3f s (0.56)" % [what, most])


func test_he_lives_on_it() -> void:
	var all := await _rides()
	for what: String in ["grind", "manual"]:
		var a: Array = _mean(all[what], 1)
		var b: Array = _mean(all[what], 2)
		info[what] = "moves %.0f cm/s of eight joints at 0.45 to 0.80 s, %.0f at 0.90 to 1.40 s (%d and %d rides)" % [a[0], b[0], a[1], b[1]]
		check(float(a[0]) >= (20.0 if what == "grind" else 12.0), "%s: moves %.0f cm/s at 0.45 to 0.80 s: frozen" % [what, a[0]])
		check(float(b[0]) >= (45.0 if what == "grind" else 40.0), "%s: moves %.0f cm/s at 0.90 to 1.40 s: frozen" % [what, b[0]])
