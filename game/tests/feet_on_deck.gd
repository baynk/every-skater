extends "res://tests/motion_audit.gd"
## A shoe that stands on the board stands on it: how far soles are out under the deck's underside (its real shape, make_board.py:
## nose and tail rise, the sides are higher than the middle), over every play of motion_audit, regular and goofy. No window:
##   godot --headless --fixed-fps 60 --path game -s res://tests/feet_on_deck.gd [-- --only ollie] [--json ABS]
## A fault: a shoe on the board (attached) with a part of its sole more than 2 mm under the deck, in any frame.

const UNDER := 0.002
var json := ""


static func profile(z: float) -> float:
	var a := absf(z)
	var s := 0.0
	var n := 40
	for i in n:
		var t := clampf((a * (i + 0.5) / n - 0.232) / 0.040, 0.0, 1.0)
		s += tan(deg_to_rad(17.5)) * t * t * (3.0 - 2.0 * t) * a / n
	return s


static func concave(x: float, z: float) -> float:
	var t := clampf((absf(z) - 0.22) / 0.12, 0.0, 1.0)
	return 0.0085 * pow(absf(x) / 0.103, 2.3) * (1.0 - 0.55 * t * t * (3.0 - 2.0 * t))


static func half_width(z: float) -> float:
	var a := absf(z)
	if a < 0.275:
		return 0.103
	return 0.1014 * pow(maxf(0.0, 1.0 - pow(minf(1.0, (a - 0.275) / (0.4075 - 0.275)), 2.25)), 0.5)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		if a[i] == "--only":
			only = a[i + 1]
		elif a[i] == "--json":
			json = a[i + 1]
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
	# on the board / off it: feet looked at, under it by more than 2 mm, by more than 8 mm, the most (mm)
	var sum := {"on": [0, 0, 0, 0.0], "off": [0, 0, 0, 0.0]}
	var rows := {}
	for goofy: bool in [false, true]:
		for sc: Array in scenarios():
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
			var inp := SimInput.new()
			var script: Array = sc[5].duplicate()
			script.sort_custom(func(x, y): return x[0] < y[0])
			var k := 0
			var worst := 0.0
			var wf := ""
			var cnt := 0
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
				var inv := an.board_local.affine_inverse()
				for s in 2:
					var deep := 0.0
					for z: float in [-0.12, -0.08, 0.0, 0.08, 0.14]:
						for x: float in [-0.046, 0.0, 0.046]:
							var p: Vector3 = inv * ((an.foot_now[s] as Vector3) + (an.foot_q_now[s] as Quaternion) * Vector3(x, 0.0, z))
							if absf(p.z) < 0.40 and absf(p.x) < half_width(p.z):
								var d := 0.100 + profile(p.z) + concave(p.x, p.z) - 0.0105 - p.y
								if d > deep and d < 0.08:
									deep = d
					var c: Array = sum["on" if float(an.ft_att[s]) > 0.98 else "off"]
					c[0] += 1
					c[1] += int(deep > UNDER)
					c[2] += int(deep > 0.008)
					c[3] = maxf(c[3], deep * 1000.0)
					if float(an.ft_att[s]) > 0.98 and deep > UNDER:
						cnt += 1
						if deep > worst:
							worst = deep
							wf = "frame %d, %s foot" % [f, ["left", "right"][s]]
			an.free()
			if cnt > 0:
				rows[nm] = [cnt, worst * 1000.0, wf]
				print("FAIL %-34s %3d feet under the deck, most %.1f mm: %s" % [nm, cnt, worst * 1000, wf])
	print("shoes on the board: %d looked at, %d under the deck by more than 2 mm, %d by more than 8 mm, most %.1f mm" % sum.on)
	print("shoes off it:       %d looked at, %d under the deck by more than 2 mm, %d by more than 8 mm, most %.1f mm" % sum.off)
	if json != "":
		var fa := FileAccess.open(json, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"sum": sum, "faults": rows}, " "))
		fa.close()
	quit(1 if rows.size() > 0 else 0)
