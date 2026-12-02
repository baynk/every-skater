extends TestCase
## Away from a landing (three judges, Nov 27: "on landing the head and trunk stay bent far down and turned to the side, both arms hanging, as if looking for something on the
## ground"). Tracked people, touch to a second after it: the trunk 31 33 34 30 28 27 24 17 13 degrees over (0, .1, .2, .3, .4, .5, .6, .8, 1.0 s). So: the trunk comes up again
## with them (within eight degrees of their middle, at .8 and 1.0 s), the eyes go where he goes a third of a second after the touch (no more than 32 degrees to the side in the
## middle of what follows), and he looks at the ground for a quarter of a second at the most.

const ST := preload("res://tests/stance.gd")
const F := Vector3(0, 0, -1)


func _floor() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -200, -500, 200, 80)
	k.box("granite", Vector3(-3, 0, 30), Vector3(3, 0.6, 60), false)
	return k


func _ride(sim: SkaterSim, goofy: bool, at: Vector3, speed: float, secs: float, script: Array, seed_: float) -> Array:
	sim.goofy = goofy
	sim.reset(at, F, speed, 7)
	sim.push_rest = 99.0
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(sim, Hero.build())
	an.rig.dress = null
	an.teleport()
	an.t = seed_
	an.gl_n = int(seed_ * 7.0)
	var inp := SimInput.new()
	var out: Array = []
	var k := 0
	for f in int(secs * 60.0):
		var t := f / 60.0
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		sim.push_rest = 9.0
		var landed := false
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				landed = landed or e.e == "land"
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			break
		var P: Dictionary = ST.take(an, sim, t).joints
		var pel: Vector3 = (P.hip_l + P.hip_r) * 0.5
		var tr: Vector3 = (an.global_transform.basis * (P.neck - pel)).normalized()
		var look: Vector3 = (an.global_transform.basis * (an.qd * Vector3.BACK)).normalized()
		var go := Vector3(sim.vel.x, 0, sim.vel.z).normalized()
		out.append({"t": t, "landed": landed, "trunk": rad_to_deg(acos(clampf(tr.y, -1.0, 1.0))), "down": rad_to_deg(asin(clampf(-look.y, -1.0, 1.0))),
			"aside": rad_to_deg(Vector2(look.x, look.z).normalized().angle_to(Vector2(go.x, go.z)))})
	holder.remove_child(an)
	an.free()
	return out


func test_head_and_trunk_come_up() -> void:
	var sim := await make_sim(_floor())
	for goofy: bool in [false, true]:
		for q: Array in [["an ollie at 5 m/s", Vector3(0, 0, 20), 5.0, [[0.5, "pop", true], [1.0, "pop", false]]], ["an ollie at 8 m/s", Vector3(0, 0, 20), 8.0, [[0.5, "pop", true], [0.8, "pop", false]]],
				["down 0.6 m", Vector3(0, 0.6, 33.0), 5.0, []]]:
			var who := "%s, %s" % [q[0], "goofy" if goofy else "regular"]
			var tr8: Array = []
			var tr10: Array = []
			var asd: Array = []
			var most := 0.0
			var line := ""
			for sd: float in [0.0, 3.1, 7.7, 11.2]:
				var fr := _ride(sim, goofy, q[1], q[2], 4.6, q[3], sd)
				var at := -1.0
				for f: Dictionary in fr:
					if f.landed:
						at = f.t
				check(at > 0.0, who + ": no landing")
				if at < 0.0:
					continue
				var low := 0.0
				for f: Dictionary in fr:
					var s: float = f.t - at
					if absf(s - 0.8) < 0.009:
						tr8.append(f.trunk)
					if absf(s - 1.0) < 0.009:
						tr10.append(f.trunk)
					if s > 0.33 and s < 1.3:
						asd.append(absf(f.aside))
						if f.down > 24.0:
							low += 1.0 / 60.0
				most = maxf(most, low)
				if sd == 0.0:
					for s: float in [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.8, 1.0]:
						for f: Dictionary in fr:
							if absf(f.t - at - s) < 0.009:
								line += " %.0f/%.0f/%.0f" % [f.trunk, f.aside, f.down]
								break
			tr8.sort()
			tr10.sort()
			asd.sort()
			info[who] = "trunk at .8 s %.0f, at 1.0 s %.0f (middle; people 17, 13); eyes aside %.0f (middle), %.0f (nine of ten); at the ground for %.2f s; trunk/aside/down:%s" % [tr8[tr8.size() / 2], tr10[tr10.size() / 2], asd[asd.size() / 2], asd[int(asd.size() * 0.9)], most, line]
			check(tr8[tr8.size() / 2] <= 25.0, "%s: the trunk is %.0f degrees over after .8 s (people 17)" % [who, tr8[tr8.size() / 2]])
			check(tr10[tr10.size() / 2] <= 21.0, "%s: the trunk is %.0f degrees over after 1.0 s (people 13)" % [who, tr10[tr10.size() / 2]])
			check(asd[asd.size() / 2] <= 32.0, "%s: he looks %.0f degrees to the side" % [who, asd[asd.size() / 2]])
			check(most <= 0.25, "%s: he looks at the ground for %.2f s" % [who, most])
