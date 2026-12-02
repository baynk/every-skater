extends "res://tests/motion_audit.gd"
## How near the hand that grabs comes to the edge of the board, and what else goes through the deck, in every scripted grab (no window):
##   godot --headless --fixed-fps 60 --path game -s res://tests/grab_reach.gd -- [--only NAME]
## For every play: the palm's distance from the place it holds (cm, mean and most while the grab is whole), the same along the board's
## edge, up and out of it, how straight the arm is (% of its length), and how far a sole is under the deck's top (cm).

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--only":
			only = a[i + 1]
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var kit := build()
	await physics_frame
	await physics_frame
	var es := EdgeSet.new()
	for e in kit.edges:
		es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
	es.build()
	var wq := WorldQuery.new(root.get_world_3d())
	Hero.still_clothes = true
	for goofy: bool in [false, true]:
		for sc: Array in scenarios():
			if not String(sc[0]).contains("grab"):
				continue
			var nm: String = sc[0] + (" (goofy)" if goofy else "")
			if only != "" and not nm.contains(only):
				continue
			var sim := SkaterSim.new()
			sim.setup(wq, es)
			sim.goofy = goofy
			sim.reset(sc[1], Vector3(sin(deg_to_rad(sc[2])), 0, -cos(deg_to_rad(sc[2]))), sc[3], 7)
			var an := RiderAnimator.new()
			root.add_child(an)
			an.setup(sim, Hero.build())
			an.teleport()
			var sk := an.skel
			var inp := SimInput.new()
			var script: Array = sc[5].duplicate()
			script.sort_custom(func(x, y): return x[0] < y[0])
			var k := 0
			var n := 0
			var sum := 0.0
			var most := 0.0
			var off := Vector3.ZERO
			var straight := 0.0
			var deep := [0.0, 0.0]
			var needs := []
			var lefts := 0.0
			var cls := 0.0
			for f in int(float(sc[4]) * 60):
				var t := f / 60.0
				while k < script.size() and float(script[k][0]) <= t + 1e-6:
					inp.set(script[k][1], script[k][2])
					k += 1
				for i in 2:
					sim.tick(inp, 1.0 / 120.0)
					an.record_tick()
					for e in sim.events:
						an.on_event(e)
					sim.events.clear()
				an.update(1.0 / 60.0, 1.0)
				if an.grab_w < 0.97:
					continue
				var side: String = ["Left", "Right"][an.grab_hand]
				var at := func(b: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(side + b)).origin
				var wrist: Vector3 = at.call("Hand")
				# the middle of the palm: between the wrist and the knuckles
				var palm := wrist.lerp(at.call("MiddleProximal"), 0.75)
				var bd := an.C * an.board_local
				var d := bd.affine_inverse() * palm - an.grab_point
				n += 1
				sum += d.length()
				most = maxf(most, d.length())
				off += d.abs()
				# how far the palm is from facing the edge, round the forearm: as the arm comes, and as the hand is drawn
				var gp := an.grab_point
				var o := Vector3(gp.x, 0.0, 0.0).normalized() if absf(gp.z) < 0.28 else Vector3.UP
				var fore := (wrist - (at.call("LowerArm") as Vector3)).normalized()
				var want := -(bd.basis * o)
				want -= fore * want.dot(fore)
				cls += want.length()
				var turned := func(b: String) -> float:
					var i := sk.find_bone(side + b)
					var pl := (sk.get_bone_global_pose(i).basis.orthonormalized() * sk.get_bone_global_rest(i).basis.orthonormalized().inverse()) * Vector3.DOWN
					pl -= fore * pl.dot(fore)
					return rad_to_deg(pl.signed_angle_to(want, fore))
				needs.append(turned.call("LowerArm"))
				lefts += absf(turned.call("Hand"))
				straight += ((at.call("UpperArm") as Vector3).distance_to(wrist)) / (float(an.rig.len_ua[an.grab_hand]) + float(an.rig.len_la[an.grab_hand]))
				for s in 2:
					var fb := sk.find_bone(["LeftFoot", "RightFoot"][s])
					var g := sk.get_bone_global_pose(fb)
					var q := g.basis.orthonormalized() * sk.get_bone_global_rest(fb).basis.orthonormalized().inverse()
					for z: float in [-0.08, 0.0, 0.10, 0.17]:
						var sole: Vector3 = bd.affine_inverse() * (g.origin + q * Vector3(0, -0.097, z))
						if absf(sole.x) < 0.10 and absf(sole.z) < 0.40:
							deep[s] = maxf(deep[s], RiderAnimator.DECK - sole.y)
			an.free()
			if n > 0:
				off /= n
				print("%-30s %3d frames: palm off %.1f cm (most %.1f; across %.1f up %.1f along %.1f), arm %3.0f %%, soles under the deck's top %.1f %.1f cm; palm to the edge: as the arm comes %.0f to %.0f, drawn %.0f off (across the forearm %.2f)" % [nm, n, sum / n * 100, most * 100, off.x * 100, off.y * 100, off.z * 100, straight / n * 100, deep[0] * 100, deep[1] * 100, needs.min(), needs.max(), lefts / n, cls / n])
	quit()
