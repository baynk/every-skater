extends TestCase
## On a wall: crouched into it, leant out from it, one hand on it all the way, the eyes on where he comes down, and off it with a push (the critic of round 2 and the director's pair p05b:
## "hand or forearm on the wall, more lean, at least 0.7 s, a clear exit"; the one tracked person on a wall, brc_wallride, study only: trunk 29 to 32 degrees from the vertical, knees 84
## at the touch and 169 as the wheels leave it). How long it lasts is the simulation's (t99).

const A := preload("res://tests/air_audit.gd")
const CASES := [["toes", Vector3(38.2, 0, 0), 14.0, 7.5, false], ["fast", Vector3(38.0, 0, 6), 12.0, 9.0, false], ["heels", Vector3(38.2, 0, 0), 14.0, 7.5, true], ["back along it", Vector3(38.4, 0, -30), 166.0, 7.5, false]]


func _knee(an: RiderAnimator, s: int) -> float:
	var a: Vector3 = (an.rig.g[RiderRig.LUL if s == 0 else RiderRig.RUL] as Transform3D).origin
	var b: Vector3 = (an.rig.g[RiderRig.LLL if s == 0 else RiderRig.RLL] as Transform3D).origin
	var c: Vector3 = (an.rig.g[RiderRig.LF if s == 0 else RiderRig.RF] as Transform3D).origin
	return rad_to_deg((a - b).angle_to(c - b))


func _ride(sim0: SkaterSim, c: Array) -> Dictionary:
	var sim := SkaterSim.new()
	sim.setup(sim0.wq, sim0.edges)
	sim.goofy = c[4]
	var deg: float = deg_to_rad(c[2])
	sim.reset(c[1], Vector3(sin(deg), 0, -cos(deg)), c[3], 7)
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var script := [[0.4, "pop", true], [0.75, "pop", false], [0.8, "lock", true], [1.9, "lock", false]]
	var k := 0
	var fr: Array = []
	var aft: Array = []
	var landed := Vector3.INF
	var t_land := -1.0
	for f in 200:
		while k < script.size() and float(script[k][0]) <= f / 60.0 + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.push_rest = 99.0
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if fr.size() > 0 and sim.state == SkaterSim.S.RIDE and t_land < 0.0:
			landed = sim.pos
			t_land = f / 60.0
		if t_land >= 0.0 and f / 60.0 > t_land + 0.40:
			break
		var gx := an.global_transform
		var P := func(j: int) -> Vector3: return gx * (an.rig.g[j] as Transform3D).origin
		var leg: Vector3 = P.call(RiderRig.HIPS) - 0.5 * (P.call(RiderRig.LF) + P.call(RiderRig.RF))
		if sim.state != SkaterSim.S.WALL:
			if fr.size() > 0:
				aft.append({"leg": rad_to_deg(leg.angle_to(Vector3.UP)), "over": leg.y})
			continue
		var spine: Vector3 = (P.call(RiderRig.NECK) - P.call(RiderRig.HIPS)).normalized()
		var hand := 9.0
		for s in 2:
			var h: Vector3 = P.call(RiderRig.LH if s == 0 else RiderRig.RH)
			var lo: Vector3 = P.call(RiderRig.LLA if s == 0 else RiderRig.RLA)
			hand = minf(hand, (h + (h - lo).normalized() * 0.08 - sim.pos).dot(sim.wall_n))
		var face: Vector3 = (gx.basis * (an.rig.g[RiderRig.HEAD] as Transform3D).basis * (an.rig.rest_g[RiderRig.HEAD] as Transform3D).basis.inverse()) * Vector3.BACK
		fr.append({"trunk": rad_to_deg(spine.angle_to(Vector3.UP)), "off": rad_to_deg(spine.angle_to(sim.wall_n)), "knee": 0.5 * (_knee(an, 0) + _knee(an, 1)), "hand": hand, "face": face, "head": P.call(RiderRig.HEAD), "leg": rad_to_deg(leg.angle_to(Vector3.UP)), "over": leg.y})
	an.queue_free()
	return {"fr": fr, "to": landed, "aft": aft}


func test_he_rides_the_wall() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.box("concrete", Vector3(40.0, 0, -60), Vector3(41.0, 5.0, 60), true)
	var sim := await make_sim(k)
	for c: Array in CASES:
		var o := _ride(sim, c)
		var fr: Array = o.fr
		check(fr.size() > 20, "%s: no wallride" % c[0])
		if fr.size() <= 20:
			continue
		var n := fr.size()
		var mid := fr.slice(int(n * 0.28), int(n * 0.78))
		var med := func(a: Array, key: String) -> float:
			var v: Array = a.map(func(f): return float(f[key]))
			v.sort()
			return v[v.size() / 2]
		var tr: float = med.call(mid, "trunk")
		var kn: float = med.call(mid, "knee")
		var out: float = fr.slice(n - 6).map(func(f): return float(f.knee)).max()
		var on := fr.filter(func(f): return float(f.hand) < 0.07).size() / 60.0
		var look := 0.0
		var late := fr.slice(int(n * 0.55))
		for f: Dictionary in late:
			look += rad_to_deg((f.face as Vector3).angle_to((o.to as Vector3) - (f.head as Vector3))) / late.size()
		info[c[0]] = "%.2f s; trunk %.0f deg from the vertical (%.0f from the wall's normal), knees %.0f, and %.0f as he pushes off; a hand on it %.2f s; looks %.0f deg past where he comes down, from the middle on" % [n / 60.0, tr, med.call(mid, "off"), kn, out, on, look]
		check(tr >= 27.0 and tr <= 49.0, "%s: the trunk is %.0f degrees from the vertical (27 to 49; people 29 to 32)" % [c[0], tr])
		check(kn <= 98.0, "%s: he stands on it, knees %.0f (people 84 at the touch)" % [c[0], kn])
		check(out - kn >= 10.0, "%s: no push off it, knees %.0f, then %.0f" % [c[0], kn, out])
		check(on >= 0.62 * n / 60.0, "%s: a hand on it for %.2f of %.2f s" % [c[0], on, n / 60.0])
		check(look <= 42.0, "%s: looks %.0f degrees past where he comes down" % [c[0], look])
		# (round 3's blind pairs, a wallride: "shins folded as if kneeling, then dragged with the legs flat on the ground, then snaps upright". The tracked person's line from the ankles to the
		# pelvis is 22 to 34 degrees from the vertical all along the wall and 0.58 to 0.68 m long: he stands over his board, under the sky, and does not hang out from the wall by his feet)
		var leg: float = med.call(mid, "leg")
		var over: float = med.call(mid, "over")
		var all_: Array = fr.slice(6) + (o.aft as Array)
		var worst: float = all_.map(func(f): return float(f.leg)).max()
		var low: float = all_.map(func(f): return float(f.over)).min()
		info[c[0]] += "; ankles to pelvis %.0f deg from the vertical, %.2f m over them (the worst of it, to 0.4 s after the wheels are down: %.0f deg, %.2f m)" % [leg, over, worst, low]
		check(leg <= 45.0, "%s: he hangs out from the wall, his legs %.0f degrees from the vertical (people 22 to 34)" % [c[0], leg])
		check(over >= 0.42, "%s: his hips are %.2f m over his ankles on the wall" % [c[0], over])
		check(worst <= 62.0 and low >= 0.26, "%s: his legs trail, at worst %.0f degrees from the vertical, the hips %.2f m over the ankles" % [c[0], worst, low])
