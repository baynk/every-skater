extends TestCase
## His body at a lip. Down from standing on a deck (five tracked drop-ins; research/track, moves drop_in; their X is level, so the trunk against the board's upright is trunk_along
## plus the board's pitch): 10 to 28 degrees behind it as it tips in one, 10 to 48 in front in four, and 5 to 20 in front on the way down; the back knee 80 to 104 degrees,
## the front one 110 to 159, hips 0.67 to 0.82 of standing. Ours only followed its board and was late: 8 degrees behind it in the middle and 21 at the bottom, sat down at 0.53.


const A := preload("res://tests/air_audit.gd")


func test_he_goes_down_with_the_board() -> void:
	var k := TestKit.new(holder)
	k.plane("concrete", -60, -60, 200, 60)
	var walls := [[1.5, 72.0], [1.8, 84.0], [2.4, 78.0]]
	var hs := []
	for i in walls.size():
		hs.append(k.quarter("smooth", Vector3(40.0 * i, 0, -8), Vector3(0, 0, -1), 14.0, walls[i][0], walls[i][1], 4.0, 0.0))
	var sim := await make_sim(k)
	for i in walls.size():
		for goofy: bool in [false, true]:
			var sp := 2.0 if not goofy else 3.0
			var me := SkaterSim.new()
			me.setup(sim.wq, sim.edges)
			me.goofy = goofy
			me.reset(Vector3(40.0 * i, float(hs[i]) + 0.01, -8.0 - float(walls[i][0]) * sin(deg_to_rad(float(walls[i][1]))) - 1.2), Vector3(0, 0, 1), sp)
			var an := RiderAnimator.new()
			holder.add_child(an)
			an.setup(me, Hero.build())
			an.teleport()
			var inp := SimInput.new()
			var t0 := -1.0
			var al: Array = []
			var back := 0.0
			var kb: Array = []
			var kf: Array = []
			var hip: Array = []
			var was := {}
			var jump := {"hips": 0.0, "head": 0.0}
			var face: Array = []
			var neck: Array = []
			for f in 120:
				for j in 2:
					me.push_rest = 9.0
					me.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in me.events:
						an.on_event(e)
						if e.e == "drop_in":
							t0 = f / 60.0
					me.events.clear()
				an.update(1.0 / 60.0, 1.0)
				for q: Array in [["hips", RiderRig.HIPS], ["head", RiderRig.HEAD]]:
					var at: Vector3 = an.global_transform * (an.rig.g[q[1]] as Transform3D).origin
					if was.has(q[0]):
						var v: Vector3 = at - was[q[0]][0]
						if was[q[0]][1] != Vector3.INF:
							jump[q[0]] = maxf(jump[q[0]], (v - was[q[0]][1]).length() * 1000.0)
						was[q[0]] = [at, v]
					else:
						was[q[0]] = [at, Vector3.INF]
				if t0 < 0.0:
					continue
				var o := A.body(an, me, f / 60.0)
				var tr: Vector3 = o.trunk
				var a := rad_to_deg(atan2(tr.dot((an.C.basis * Vector3.FORWARD).normalized()), tr.dot((an.C.basis * Vector3.UP).normalized())))
				# (from a tenth of a second after it tips until it is half round)
				if f / 60.0 > t0 + 0.12 and rad_to_deg(me.up.angle_to(Vector3.UP)) > 28.0:
					al.append(a)
					var hg: Transform3D = an.rig.g[RiderRig.HEAD]
					var fd: Vector3 = (an.global_transform.basis * ((hg.basis * (an.rig.rest_g[RiderRig.HEAD] as Transform3D).basis.inverse()) * Vector3.BACK)).normalized()
					face.append(rad_to_deg(asin(clampf(fd.y, -1.0, 1.0))))
					var nv: Vector3 = an.global_transform * hg.origin - an.global_transform * (an.rig.g[RiderRig.NECK] as Transform3D).origin
					neck.append(rad_to_deg(nv.angle_to(Vector3.UP)))
					kb.append(o.knee_b)
					kf.append(o.knee_f)
					hip.append(o.hip)
				if f / 60.0 > t0 and f / 60.0 < t0 + 1.0:
					back = minf(back, a)
			an.queue_free()
			var nm := "wall %d%s" % [i, " goofy" if goofy else ""]
			# (as much as it is anywhere: motion_audit's limits)
			check(jump.hips <= 30.0 and jump.head <= 40.0, "%s: hips jump %.0f mm, head %.0f" % [nm, jump.hips, jump.head])
			check(t0 > 0.0 and al.size() > 8, "%s: no drop-in (%d pictures)" % [nm, al.size()])
			if al.size() < 4:
				continue
			al.sort()
			kb.sort()
			kf.sort()
			info[nm] = "trunk %.0f %.0f %.0f in front, knees front %.0f back %.0f (middle), least %.0f, hips %.2f, jumps %.0f %.0f" % [al[0], al[al.size() / 2], al[-1], kf[kf.size() / 2], kb[kb.size() / 2], back, hip.reduce(func(x, y): return x + y, 0.0) / hip.size(), jump.hips, jump.head]
			face.sort()
			neck.sort()
			info[nm] += ", looks %.0f %.0f %.0f, neck %.0f (middle)" % [face[0], face[face.size() / 2], face[-1], neck[neck.size() / 2]]
			# (people, tools/anim/head_dropin_people.py, 0 to 0.6 s after they tip, six of them: between 7 and 65 degrees down in seven of ten, 40 in the middle, and the
			# neck stands 30 to 75 degrees from upright, 49 in the middle; nobody's head hangs between his arms)
			check(face[face.size() / 2] >= -58.0, "%s: he looks straight down, %.0f degrees (people 40, between 7 and 65 in seven of ten)" % [nm, face[face.size() / 2]])
			check(neck[neck.size() / 2] <= 72.0, "%s: his head hangs: the neck is %.0f degrees from upright (people 49, 30 to 75)" % [nm, neck[neck.size() / 2]])
			check(al[al.size() / 2] >= 6.0, "%s: the trunk is %.0f degrees in front of the board's upright (people 5 to 20)" % [nm, al[al.size() / 2]])
			check(al[-1] <= 50.0, "%s: the trunk lies %.0f degrees in front" % [nm, al[-1]])
			check(back >= -15.0, "%s: he sits %.0f degrees behind it (people 10 to 28 in one of five, as it tips)" % [nm, -back])
			hip.sort()
			check(hip[hip.size() / 2] >= 0.57, "%s: he sits down to %.2f" % [nm, hip[hip.size() / 2]])
			check(kf[kf.size() / 2] - kb[kb.size() / 2] >= 12.0, "%s: the front leg is no straighter than the back one (%.0f, %.0f)" % [nm, kf[kf.size() / 2], kb[kb.size() / 2]])
			check(kb[kb.size() / 2] <= 112.0 and kf[kf.size() / 2] >= 96.0, "%s: front knee %.0f, back knee %.0f" % [nm, kf[kf.size() / 2], kb[kb.size() / 2]])
