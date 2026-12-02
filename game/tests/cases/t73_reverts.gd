extends TestCase
## After a revert (play's fuzz of Nov 28: "0.20 to 0.25 s after its end chest, head and both hands move 95 to 114 mm together in one picture, hips still", 4 of 48 reverts on main):
## many reverts, at every speed, out of every turn, at any moment of what he does by himself; nothing of him jumps (motion_audit's measure and limits: how far a joint ends
## from where it was heading, mm a picture at sixty).

const F := Vector3(0, 0, -1)
const JUMP := {"Hips": 30.0, "UpperChest": 34.0, "Head": 40.0, "LeftHand": 75.0, "RightHand": 75.0}
const JOINT := {"Hips": RiderRig.HIPS, "UpperChest": RiderRig.UCHEST, "Head": RiderRig.HEAD, "LeftHand": RiderRig.LH, "RightHand": RiderRig.RH}


func _floor() -> TestKit:
	var k := TestKit.new(holder)
	k.plane("concrete", -300, -500, 300, 120)
	return k


func test_nothing_jumps_after_a_revert() -> void:
	var sim := await make_sim(_floor())
	var n := 0
	var ended := 0
	var bad: Array = []
	var worst := {}
	for goofy: bool in [false, true]:
		for v: float in [3.0, 5.5, 8.0]:
			for x: float in [-1.0, -0.4, 0.0, 0.4, 1.0]:
				for d: String in ["left", "right"]:
					for at: float in [0.40, 0.67, 1.03, 1.31]:
						n += 1
						sim.goofy = goofy
						sim.reset(Vector3(0, 0, 80), F, v, 7)
						var an := RiderAnimator.new()
						holder.add_child(an)
						an.setup(sim, Hero.build())
						an.rig.dress = null
						an.teleport()
						an.t = at * 7.0 + v
						var inp := SimInput.new()
						inp.set("x", x)
						var was := {}
						var vel := {}
						var end := -1.0
						for f in int((at + 1.3) * 60.0):
							var t := f / 60.0
							inp.set(d, t >= at and t < at + 0.09)
							# (a push as it comes, a second one right after it)
							if n % 3 == 0:
								inp.set("left" if d == "right" else "right", t >= at + 0.72 and t < at + 0.80)
							for i in 2:
								sim.tick(inp, 1.0 / 120.0)
								an.record_tick()
								for e in sim.events:
									an.on_event(e)
									if e.e == "revert_end":
										end = t
								sim.events.clear()
							an.update(1.0 / 60.0, 1.0)
							for j: String in JOINT:
								var p: Vector3 = an.global_transform * (an.rig.g[JOINT[j]] as Transform3D).origin
								if was.has(j):
									var w: Vector3 = p - was[j]
									if vel.has(j) and t > at - 0.1:
										var jump := (w - (vel[j] as Vector3)).length() * 1000.0
										if jump > float(worst.get(j, [0.0])[0]):
											worst[j] = [jump, "%s %s %.1f m/s x %.1f at %.2f: %.2f s after its end" % ["goofy" if goofy else "regular", d, v, x, at, t - end]]
										if jump > float(JUMP[j]):
											bad.append("%s %.0f mm, %s %s %.1f m/s x %.1f at %.2f: %.2f s after its end (t %.2f)" % [j, jump, "goofy" if goofy else "regular", d, v, x, at, t - end, t])
									vel[j] = w
								was[j] = p
						ended += 1 if end > 0.0 else 0
						holder.remove_child(an)
						an.free()
	info["reverts"] = "%d of %d rides" % [ended, n]
	info["worst"] = worst
	check(ended > n * 2 / 3, "only %d of %d rides had a revert" % [ended, n])
	for s: String in bad.slice(0, 20):
		check(false, s)
	check(bad.is_empty(), "%d jumps in %d rides" % [bad.size(), n])


## Rolled to a stop on a slope and back: with `fakie` he is the other way round (play's fuzz: on 31 degrees the hips went 200 mm in one picture).
func test_nothing_jumps_as_he_rolls_back_down() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -300, -500, 300, 120)
	for i in 4:
		k.bank("concrete", Vector3(-60.0 + 40.0 * i, 0, 0), Vector3(0, 0, -1), 16.0, 4.0, [18.0, 25.0, 31.0, 38.0][i], 20.0)
	# (and two under a ceiling that his head would meet: what he ducks by turns round with him)
	for i in 2:
		k.bank("concrete", Vector3(120.0 + 40.0 * i, 0, 0), Vector3(0, 0, -1), 16.0, 4.0, [25.0, 31.0][i], 20.0)
		k.box("granite", Vector3(111.0 + 40.0 * i, 2.15, -12.0), Vector3(129.0 + 40.0 * i, 2.5, -0.4), false)
	var sim := await make_sim(k)
	var n := 0
	var met := 0
	var bad: Array = []
	var worst := {}
	for i in 6:
		for goofy: bool in [false, true]:
			for v: float in [3.0, 4.2, 5.2]:
				for x: float in [0.0, 0.5, -0.5]:
					for push: bool in [false, true]:
						if i > 3 and (push or v > 4.5):
							continue
						n += 1
						sim.goofy = goofy
						sim.reset(Vector3(-60.0 + 40.0 * i if i < 4 else 120.0 + 40.0 * (i - 4), 0, 4.0), F, v, 7)
						sim.push_rest = 0.0 if push else 9.0
						var an := RiderAnimator.new()
						holder.add_child(an)
						an.setup(sim, Hero.build())
						an.rig.dress = null
						an.teleport()
						an.t = n * 0.37
						var inp := SimInput.new()
						inp.set("x", x)
						var was := {}
						var vel := {}
						var at := -1.0
						for f in 210:
							var t := f / 60.0
							for q in 2:
								if not push:
									sim.push_rest = 9.0
								sim.tick(inp, 1.0 / 120.0)
								an.record_tick()
								for e in sim.events:
									an.on_event(e)
									if e.e == "fakie":
										at = t
								sim.events.clear()
							an.update(1.0 / 60.0, 1.0)
							if sim.state != SkaterSim.S.RIDE:
								break
							for j: String in JOINT:
								var p: Vector3 = an.global_transform * (an.rig.g[JOINT[j]] as Transform3D).origin
								if was.has(j):
									var w: Vector3 = p - was[j]
									if vel.has(j) and at >= 0.0 and t > at - 0.1:
										var jump := (w - (vel[j] as Vector3)).length() * 1000.0
										if jump > float(worst.get(j, [0.0])[0]):
											worst[j] = [jump, "slope %d, %s %.1f m/s x %.1f: %.2f s after fakie" % [i, "goofy" if goofy else "regular", v, x, t - at]]
										if jump > float(JUMP[j]):
											bad.append("%s %.0f mm, slope %d, %s %.1f m/s x %.1f push %s: %.2f s after fakie" % [j, jump, i, "goofy" if goofy else "regular", v, x, push, t - at])
									vel[j] = w
								was[j] = p
							if at >= 0.0 and t > at + 0.9:
								break
						met += 1 if at >= 0.0 else 0
						holder.remove_child(an)
						an.free()
	info["fakies"] = "%d of %d rides" % [met, n]
	info["worst"] = worst
	check(met > n / 4, "only %d of %d rides came to it" % [met, n])
	for s: String in bad.slice(0, 20):
		check(false, s)
	check(bad.is_empty(), "%d jumps in %d rides" % [bad.size(), n])

