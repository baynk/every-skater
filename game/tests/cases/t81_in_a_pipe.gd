extends TestCase
## Inside a pipe (the penstocks: 1.5 m from its middle, closed). He pops off its wall, and what stands opposite is over his head a moment later.
## Found on level n14.1 with 5 to 7 m/s: head or trunk more than 20 mm in the concrete in 23 of 48 rides, the head up to 471, hands 408.
## (What is measured is wall_audit.gd's: is there a surface between a part of him and the middle of the skater, does its skin reach into one.)

const AUDIT := preload("res://tests/wall_audit.gd")
const R := 1.5
const TRUNK := ["head", "chest", "ribs", "waist", "pelvis"]
const ARMS := ["hand", "forearm"]


func _pipe() -> SkaterSim:
	var k := TestKit.new(holder)
	var n := 64
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := Vector3(R * sin(a), R - R * cos(a), 0)
		var q := Vector3(R * sin(b), R - R * cos(b), 0)
		k.quad("concrete", p + Vector3(0, 0, 30), q + Vector3(0, 0, 30), q + Vector3(0, 0, -30), p + Vector3(0, 0, -30))
	return await make_sim(k)


## {part: [pictures over `most`, worst (m)]}, pictures looked at
func _ride(sim: SkaterSim, deg: float, v: float, at: float, hold: float, goofy: bool, script: Array) -> Dictionary:
	var me := SkaterSim.new()
	me.setup(sim.wq, sim.edges)
	me.goofy = goofy
	me.reset(Vector3(0, 0, 8), Vector3(sin(deg_to_rad(deg)), 0, -cos(deg_to_rad(deg))), v, 7)
	me.push_rest = 99.0
	var an := RiderAnimator.new()
	holder.add_child(an)
	an.setup(me, Hero.build())
	an.teleport()
	var inp := SimInput.new()
	var out := {"n": 0, "airs": 0, "worst": {}, "at": {}, "jump": {}}
	var was := {}
	var v_ := {}
	var sc: Array = [[at - hold, "pop", true], [at, "pop", false]] + script
	var k := 0
	for f in 96:
		while k < sc.size() and float(sc[k][0]) <= f / 60.0 + 1e-6:
			inp.set(sc[k][1], sc[k][2])
			k += 1
		for i in 2:
			me.push_rest = 99.0
			me.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in me.events:
				an.on_event(e)
			me.events.clear()
		an.update(1.0 / 60.0, 1.0)
		if me.state == SkaterSim.S.BAIL:
			break
		for q: Array in [["hips", RiderRig.HIPS], ["chest", RiderRig.UCHEST], ["head", RiderRig.HEAD]]:
			var at_: Vector3 = an.global_transform * (an.rig.g[q[1]] as Transform3D).origin
			if was.has(q[0]):
				var v2: Vector3 = at_ - was[q[0]]
				if v_.has(q[0]):
					var j := (v2 - (v_[q[0]] as Vector3)).length() * 1000.0
					if j > float(out.jump.get(q[0], 0.0)):
						out.jump[q[0]] = j
						out.at["jump " + str(q[0])] = f
				v_[q[0]] = v2
			was[q[0]] = at_
		out.n += 1
		out.airs += 1 if me.state == SkaterSim.S.AIR else 0
		for q: Array in AUDIT.in_place(an, me, me.wq):
			if float(q[1]) > float(out.worst.get(q[0], 0.0)):
				out.worst[q[0]] = q[1]
				out.at[q[0]] = f
	holder.remove_child(an)
	an.free()
	return out


## [what is wrong], and how far hips, chest and head go in one picture besides the way they went (mm).
func _wrong(o: Dictionary) -> String:
	var t := ""
	for p: String in o.worst:
		var d := float(o.worst[p]) * 1000.0
		if p in TRUNK and d > 20.0 or p in ARMS and d > 60.0:
			t += " %s %.0f mm (picture %d)" % [p, d, o.at[p]]
	return t


func test_off_its_wall_he_stays_inside_it() -> void:
	var sim := await _pipe()
	var bad := 0
	var rides := 0
	var airs := 0
	for v: float in [5.0, 6.0, 7.0]:
		for deg: float in [40.0, 62.0]:
			for at: float in [0.30, 0.42, 0.54]:
				var goofy := rides % 2 == 1
				var o := _ride(sim, deg, v, at, 0.20, goofy, [])
				rides += 1
				airs += 1 if int(o.airs) > 6 else 0
				var nm := "%.0f m/s at %.0f degrees, pop at %.2f%s" % [v, deg, at, ", goofy" if goofy else ""]
				var t := _wrong(o)
				info[nm] = "%d pictures in the air;%s; jumps %.0f (picture %d) %.0f %.0f mm" % [o.airs, t if t != "" else " clean", o.jump.hips, o.at["jump hips"], o.jump.chest, o.jump.head]
				bad += 1 if t != "" else 0
				check(t == "", "%s:%s in the pipe's wall" % [nm, t])
	info["all"] = "%d of %d rides, %d with an air" % [bad, rides, airs]
	check(airs > rides / 2, "only %d of %d rides have an air" % [airs, rides])


## Rolling round in it, up its walls and over, and with a flip or the board in his hand.
func test_rolling_and_tricks() -> void:
	var sim := await _pipe()
	var n := 0
	for v: float in [4.0, 5.5, 7.0]:
		for deg: float in [35.0, 60.0, 85.0]:
			var o := _ride(sim, deg, v, 9.0, 0.2, n % 2 == 1, [])
			n += 1
			var nm := "rolling %.1f m/s at %.0f degrees%s" % [v, deg, ", goofy" if n % 2 == 0 else ""]
			info[nm] = "%d pictures;%s; jumps %.0f %.0f %.0f mm" % [o.n, _wrong(o), o.jump.hips, o.jump.chest, o.jump.head]
			check(_wrong(o) == "", "%s:%s in the pipe's wall" % [nm, _wrong(o)])
	for k: Array in [["kickflip", [[0.44, "flip", true], [0.54, "flip", false]]], ["indy", [[0.46, "grab", true], [0.9, "grab", false]]], ["melon", [[0.44, "x", -1.0], [0.46, "grab", true], [0.52, "x", 0.0], [0.9, "grab", false]]], ["turn", [[0.40, "right", true], [0.8, "right", false]]]]:
		for v: float in [5.5, 7.0]:
			var o := _ride(sim, 55.0, v, 0.40, 0.20, n % 2 == 1, k[1])
			n += 1
			var nm := "%s %.1f m/s%s" % [k[0], v, ", goofy" if n % 2 == 0 else ""]
			info[nm] = "%d pictures, %d in the air;%s; jumps %.0f %.0f %.0f mm" % [o.n, o.airs, _wrong(o), o.jump.hips, o.jump.chest, o.jump.head]
			check(_wrong(o) == "", "%s:%s in the pipe's wall" % [nm, _wrong(o)])


## A bank under a soffit (the undercroft): he goes up it and pops where it is already low over him.
func test_under_a_soffit_over_a_bank() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -40, -90, 60, 60)
	k.bank("concrete", Vector3(0, 0, -2), Vector3(0, 0, -1), 12.0, 1.6, 26.0, 6.0)
	k.box("concrete", Vector3(-6, 2.75, -14), Vector3(6, 3.4, -2.6), false)
	k.quad("concrete", Vector3(-6, 2.75, -2.6), Vector3(6, 2.75, -2.6), Vector3(6, 2.75, -14), Vector3(-6, 2.75, -14))
	var sim := await make_sim(k)
	var n := 0
	for v: float in [4.0, 5.2]:
		for at: float in [0.40, 0.52, 0.66]:
			for flip: bool in [false, true]:
				var me := SkaterSim.new()
				me.setup(sim.wq, sim.edges)
				me.goofy = n % 2 == 1
				n += 1
				me.reset(Vector3(0, 0, 0.2), Vector3(0, 0, -1), v, 7)
				me.push_rest = 99.0
				var an := RiderAnimator.new()
				holder.add_child(an)
				an.setup(me, Hero.build())
				an.teleport()
				var inp := SimInput.new()
				var sc: Array = [[at - 0.2, "pop", true], [at, "pop", false]]
				if flip:
					sc += [[at + 0.04, "flip", true], [at + 0.14, "flip", false]]
				var q := 0
				var worst := {}
				for f in 110:
					while q < sc.size() and float(sc[q][0]) <= f / 60.0 + 1e-6:
						inp.set(sc[q][1], sc[q][2])
						q += 1
					for i in 2:
						me.push_rest = 99.0
						me.tick(inp, 1.0 / 120.0)
						an.record_tick()
						for e in me.events:
							an.on_event(e)
						me.events.clear()
					an.update(1.0 / 60.0, 1.0)
					if me.state == SkaterSim.S.BAIL:
						break
					for z: Array in AUDIT.in_place(an, me, me.wq):
						if z[0] in TRUNK and float(z[1]) > float(worst.get(z[0], 0.0)):
							worst[z[0]] = z[1]
				holder.remove_child(an)
				an.free()
				var t := ""
				for p: String in worst:
					if float(worst[p]) > 0.020:
						t += " %s %.0f mm" % [p, float(worst[p]) * 1000.0]
				var nm := "%.1f m/s, pop at %.2f%s" % [v, at, ", kickflip" if flip else ""]
				info[nm] = t if t != "" else "clean (head %.0f mm)" % (float(worst.get("head", 0.0)) * 1000.0)
				check(t == "", "%s:%s in the soffit" % [nm, t])


## Where nothing curves over him, nothing of this: not in an air out of a quarter and back into it, not on the way out of it, not down three metres, not over a bank.
## (At first the ground in front of him was told from under it, as a ceiling: 0.31 m down and 25 degrees bowed on the way out of a quarter.)
func test_in_the_open_nothing_of_it() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -80, -120, 80, 60)
	k.quarter("concrete", Vector3(-20, 0, -30), Vector3(0, 0, -1), 24, 2.4, 86.0, 3.0)
	k.quarter("concrete", Vector3(12, 0, -30), Vector3(0, 0, -1), 16, 1.6, 70.0, 3.0)
	k.bank("concrete", Vector3(40, 0, -30), Vector3(0, 0, -1), 16, 1.5, 35.0, 3.0)
	k.box("concrete", Vector3(56, 0, -6), Vector3(64, 3.0, 20), true)
	var sim := await make_sim(k)
	var rides := []
	for v: float in [6.0, 8.5]:
		rides.append(["quarter %.1f" % v, Vector3(-20, 0, -20), 6.0, v, []])
		rides.append(["quarter pop grab %.1f" % v, Vector3(-20, 0, -20), 6.0, v, [[0.6, "pop", true], [0.95, "pop", false], [1.2, "grab", true], [1.8, "grab", false]]])
		rides.append(["small quarter %.1f" % v, Vector3(12, 0, -20), 12.0, v, [[0.7, "pop", true], [1.3, "pop", false]]])
		rides.append(["bank %.1f" % v, Vector3(40, 0, -20), 10.0, v, [[0.7, "pop", true], [1.2, "pop", false]]])
		rides.append(["3 m down %.1f" % v, Vector3(60, 3.0, 6), 0.0, v, []])
		rides.append(["3 m down, ollie %.1f" % v, Vector3(60, 3.0, 8), 0.0, v, [[0.3, "pop", true], [1.0, "pop", false]]])
	var worst := 0.0
	for goofy: bool in [false]:
		for r: Array in rides:
			var me := SkaterSim.new()
			me.setup(sim.wq, sim.edges)
			me.goofy = goofy
			me.reset(r[1], Vector3(sin(deg_to_rad(float(r[2]))), 0, -cos(deg_to_rad(float(r[2])))), r[3], 7)
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(me, Hero.build())
			an.teleport()
			var inp := SimInput.new()
			var sc: Array = r[4]
			var n := 0
			var most := 0.0
			var when := 0.0
			for f in 170:
				while n < sc.size() and float(sc[n][0]) <= f / 60.0 + 1e-6:
					inp.set(sc[n][1], sc[n][2])
					n += 1
				for i in 2:
					me.push_rest = 99.0
					me.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in me.events:
						an.on_event(e)
					me.events.clear()
				an.update(1.0 / 60.0, 1.0)
				if me.state == SkaterSim.S.BAIL:
					break
				var m := an.tucked.length() + an.bowed.length() + an.shy.length()
				if m > most:
					most = m
					when = f / 60.0
			an.queue_free()
			worst = maxf(worst, most)
			check(most < 0.01, "%s%s: kept in by %.2f (m, rad) at %.2f s where nothing is over him" % [r[0], ", goofy" if goofy else "", most, when])
	info["worst"] = snappedf(worst, 0.001)
