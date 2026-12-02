extends "res://tests/touch_audit.gd"
## Parts of the body that are inside the place: a head in a wall, a hand in a ledge. Written before anything kept them out.
##   godot --headless --path game -s res://tests/wall_audit.gd -- [--json ABS.json] [--only NAME] [--fuzz N [--level]]
## Every part is asked two things: is there a surface between it and the middle of the skater (which the sim keeps on the
## free side of everything), and does its skin reach into one.

const UPPER := ["head", "chest", "ribs", "waist", "pelvis", "upper arm l", "upper arm r", "forearm l", "forearm r", "hand l", "hand r", "thigh l", "thigh r", "shin l", "shin r"]
const IN := 0.030                # metres inside that can be seen


func _run() -> void:
	await process_frame
	var plays: Array = []
	var wq: WorldQuery
	var es: EdgeSet
	if fuzz > 0 and on_level:
		var lv := Level.new()
		lv.auto_load = false
		root.add_child(lv)
		lv.load_level()
		await physics_frame
		await physics_frame
		wq = WorldQuery.new(root.get_world_3d())
		es = lv.edges
		for k in fuzz:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed0 * 1000 + k
			var s: Dictionary = lv.meta.spawns[k % lv.meta.spawns.size()]
			plays.append(["fuzz %d" % (seed0 * 1000 + k), Vector3(s.pos[0], s.pos[1], s.pos[2]), rad_to_deg(atan2(s.dir[0], -s.dir[2])), 5.0, FUZZ_SECS, random_script(rng, FUZZ_SECS)])
	else:
		var kit := build()
		await physics_frame
		await physics_frame
		es = EdgeSet.new()
		for e in kit.edges:
			es.add_polyline(e.pts, e.kind, e.surf, e.out, e.up, e.width)
		es.build()
		wq = WorldQuery.new(root.get_world_3d())
		plays = wall_scenarios()
	for sc: Array in plays:
		if only != "" and not String(sc[0]).contains(only):
			continue
		for goofy: bool in ([false, true] if fuzz == 0 else [false]):
			_watch(sc, goofy, wq, es)
	var keys := sums.keys()
	keys.sort_custom(func(a, b): return sums[a][0] > sums[b][0])
	print("\n%d frames, %d with something more than %.0f mm inside the place (%.2f %%)" % [all_frames, bad_frames, IN * 1000.0, 100.0 * bad_frames / maxi(all_frames, 1)])
	for k: String in keys:
		print("  %-22s %5d frames  %4.2f %%   worst %3.0f mm  %s" % [k, sums[k][0], 100.0 * sums[k][0] / maxi(all_frames, 1), sums[k][1] * 1000.0, sums[k][2]])
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"in_m": IN, "frames": all_frames, "bad": bad_frames, "parts": sums, "plays": results}, " "))
		fa.close()
	quit(0)


## How far the parts are inside the place: [[part, depth]...]
static func in_place(an: RiderAnimator, sim: SkaterSim, wq: WorldQuery) -> Array:
	var P := parts(an.rig)
	var xf := an.global_transform
	var lo := sim.pos + sim.up * 0.30 - sim.legs_low()      # (the body, not the board)
	var hi := sim.pos + sim.up * maxf(sim.head, 0.6) - sim.legs_low()
	var out: Array = []
	for n: String in UPPER:
		var A: Array = P[n]
		var deep := 0.0
		for e in 2:
			if n.begins_with("shin") and e == 1:
				continue             # the foot's end: shoes and board are the sim's business
			var p: Vector3 = xf * (A[e] as Vector3)
			var from := RiderRig._near(p, lo, hi)
			var d := 0.0
			if from.distance_to(p) > 0.01 and wq.ray(from, p):
				d = float(A[2]) + (wq.hit_pos - p).dot(wq.hit_n)
			elif wq.touch(p, float(A[2])):
				d = float(A[2]) - p.distance_to(wq.hit_pos)
			deep = maxf(deep, d)
		if deep > 0.0:
			out.append([n.trim_suffix(" l").trim_suffix(" r"), deep])
	return out


func _watch(sc: Array, goofy: bool, wq: WorldQuery, es: EdgeSet) -> void:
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
	script.sort_custom(func(a, b): return a[0] < b[0])
	var k := 0
	var here := {}
	var n := 0
	var nb := 0
	for f in int(float(sc[4]) * FPS):
		var t := f / float(FPS)
		while k < script.size() and float(script[k][0]) <= t + 1e-6:
			inp.set(script[k][1], script[k][2])
			k += 1
		for i in 2:
			sim.tick(inp, 1.0 / 120.0)
			an.record_tick()
			for e in sim.events:
				an.on_event(e)
			sim.events.clear()
		an.update(1.0 / FPS, 1.0)
		if sim.state == SkaterSim.S.BAIL:
			if fuzz == 0:
				break
			sim.respawn()
			sim.events.clear()
			an.teleport()
			continue
		n += 1
		var any := false
		for q: Array in in_place(an, sim, wq):
			if q[1] > IN:
				any = true
				if only != "":
					print("   f%03d st %d sp %.2f %-14s %3.0f mm" % [f, sim.state, sim.vel.length(), q[0], q[1] * 1000.0])
				if not here.has(q[0]):
					here[q[0]] = [0, 0.0]
				here[q[0]][0] += 1
				here[q[0]][1] = maxf(here[q[0]][1], q[1])
				if not sums.has(q[0]):
					sums[q[0]] = [0, 0.0, ""]
				sums[q[0]][0] += 1
				if q[1] > sums[q[0]][1]:
					sums[q[0]][1] = q[1]
					sums[q[0]][2] = "%s%s f%d at (%.2f, %.2f, %.2f)" % [sc[0], " (goofy)" if goofy else "", f, sim.pos.x, sim.pos.y, sim.pos.z]
		if any:
			nb += 1
	all_frames += n
	bad_frames += nb
	var ks := here.keys()
	ks.sort_custom(func(a, b): return here[a][0] > here[b][0])
	if nb > 0:
		print("%-38s %3d of %3d  %s" % [String(sc[0]) + (" (goofy)" if goofy else ""), nb, n, ", ".join(ks.slice(0, 4).map(func(x): return "%s %d x %.0f mm" % [x, here[x][0], here[x][1] * 1000.0]))])
	results.append({"name": String(sc[0]) + (" (goofy)" if goofy else ""), "frames": n, "bad": nb, "parts": here})
	an.queue_free()
