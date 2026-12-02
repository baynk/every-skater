extends "res://tests/motion_audit.gd"
## Parts of the body that go through one another, or through the board, in every move. Measured on the solved skeleton with
## capsules a little thinner than the figure (skin, not cloth), so what is counted is really inside.
##   godot --headless --path game -s res://tests/touch_audit.gd -- [--json ABS.json] [--only NAME] [--fuzz N [--level]]
## Written before the rig kept the arms out of the trunk.

const DEEP := 0.020              # metres inside: less than this is cloth and flesh giving way
const BOARD := Vector3(0.095, 0.006, 0.39)
# trunk and head, as they stand at rest (metres): bone, end, end, radius
const TRUNK := [
	["pelvis", RiderRig.HIPS, Vector3(-0.07, 0.975, 0.015), Vector3(0.07, 0.975, 0.015), 0.090],
	["waist", RiderRig.SPINE, Vector3(-0.06, 1.10, 0.02), Vector3(0.06, 1.10, 0.02), 0.088],
	["ribs", RiderRig.CHEST, Vector3(-0.07, 1.25, 0.03), Vector3(0.07, 1.25, 0.03), 0.100],
	["chest", RiderRig.UCHEST, Vector3(-0.075, 1.37, 0.04), Vector3(0.075, 1.37, 0.04), 0.100],
	["head", RiderRig.HEAD, Vector3(0, 1.70, 0.07), Vector3(0, 1.73, 0.07), 0.095],
]
var sums := {}                   # pair -> [frames, worst, where]
var all_frames := 0
var bad_frames := 0


static func cap_points(rig: RiderRig, b: int, p: Vector3) -> Vector3:
	return rig.g[b] * (rig.rest_g[b].affine_inverse() * p)


## Distance between two segments.
static func seg_seg(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	var r := Geometry3D.get_closest_points_between_segments(p1, q1, p2, q2)
	return (r[0] as Vector3).distance_to(r[1])


## Every part as [name, a, b, radius] in rider space.
static func parts(rig: RiderRig) -> Dictionary:
	var out := {}
	for t: Array in TRUNK:
		out[t[0]] = [cap_points(rig, t[1], t[2]), cap_points(rig, t[1], t[3]), t[4]]
	for s in 2:
		var L := s == 0
		var n := "l" if L else "r"
		var sh: Vector3 = rig.g[RiderRig.LUA if L else RiderRig.RUA].origin
		var el: Vector3 = rig.g[RiderRig.LLA if L else RiderRig.RLA].origin
		var hg: Transform3D = rig.g[RiderRig.LH if L else RiderRig.RH]
		var wr := hg.origin
		var hd: Vector3 = (hg.basis.orthonormalized() * (rig.rest_g[RiderRig.LH if L else RiderRig.RH].basis.inverse() * rig.rest_dir[RiderRig.LH if L else RiderRig.RH])).normalized()
		out["upper arm " + n] = [sh.lerp(el, 0.45), el, 0.040]
		out["forearm " + n] = [el, wr, 0.030]
		out["hand " + n] = [wr, wr + hd * 0.085, 0.024]
		var hip: Vector3 = rig.g[RiderRig.LUL if L else RiderRig.RUL].origin
		var kn: Vector3 = rig.g[RiderRig.LLL if L else RiderRig.RLL].origin
		var an: Vector3 = rig.g[RiderRig.LF if L else RiderRig.RF].origin
		out["thigh " + n] = [hip.lerp(kn, 0.40), kn, 0.062]
		out["shin " + n] = [kn, an, 0.045]
		var fg: Transform3D = rig.g[RiderRig.LF if L else RiderRig.RF]
		var fq := (fg.basis * (rig.rest_g[RiderRig.LF if L else RiderRig.RF].basis.inverse())).get_rotation_quaternion()
		var sole: Vector3 = fg.origin - fq * Vector3(0, rig.ankle_h, -rig.sole_shift)
		out["foot " + n] = [sole + fq * Vector3(0, 0.045, -0.09), sole + fq * Vector3(0, 0.040, 0.10), 0.036]
		out["sole " + n] = [sole + fq * Vector3(0, 0, -0.10), sole + fq * Vector3(0, 0, 0.10), 0.0]
	return out


## What is inside what: [[pair, depth]...]
static func inside(rig: RiderRig, board: Transform3D) -> Array:
	var P := parts(rig)
	var out: Array = []
	var pair := func(a: String, b: String, name: String) -> void:
		var A: Array = P[a]
		var B: Array = P[b]
		var d: float = A[2] + B[2] - seg_seg(A[0], A[1], B[0], B[1])
		if d > 0.0:
			out.append([name, d])
	for n: String in ["l", "r"]:
		var o := "r" if n == "l" else "l"
		for arm: String in ["forearm ", "hand "]:
			for t: String in ["pelvis", "waist", "ribs", "chest"]:
				pair.call(arm + n, t, arm + "in trunk")
			pair.call(arm + n, "head", arm + "in head")
			for s: String in ["l", "r"]:
				pair.call(arm + n, "thigh " + s, arm + "in thigh")
				pair.call(arm + n, "shin " + s, arm + "in shin")
		for t: String in ["waist", "ribs"]:
			pair.call("upper arm " + n, t, "upper arm in trunk")
		pair.call("upper arm " + n, "head", "upper arm in head")
		for t: String in ["ribs", "chest"]:
			pair.call("thigh " + n, t, "knee in chest")
		pair.call("thigh " + n, "head", "knee in head")
		pair.call("foot " + n, "shin " + o, "foot in other shin")
	pair.call("forearm l", "forearm r", "arms crossed")
	pair.call("hand l", "hand r", "hands crossed")
	pair.call("thigh l", "thigh r", "thighs crossed")
	pair.call("shin l", "shin r", "shins crossed")
	pair.call("foot l", "foot r", "feet crossed")
	# the board
	var inv := board.affine_inverse()
	for n: String in ["l", "r"]:
		for leg: String in ["thigh ", "shin "]:
			var A: Array = P[leg + n]
			var deep := 0.0
			for i in 9:
				var q: Vector3 = inv * (A[0] as Vector3).lerp(A[1], i / 8.0)
				q.y -= RiderAnimator.DECK - 0.006
				var d := Vector3(absf(q.x), absf(q.y), absf(q.z)) - BOARD
				var dist := Vector3(maxf(d.x, 0.0), maxf(d.y, 0.0), maxf(d.z, 0.0)).length() + minf(maxf(d.x, maxf(d.y, d.z)), 0.0)
				deep = maxf(deep, A[2] - dist)
			if deep > 0.0:
				out.append(["board in " + leg, deep])
		var S: Array = P["sole " + n]
		for e in 2:
			var q: Vector3 = inv * (S[e] as Vector3)
			if absf(q.x) < 0.085 and absf(q.z) < 0.37 and q.y < RiderAnimator.DECK and q.y > RiderAnimator.DECK - 0.08:
				out.append(["shoe in deck", RiderAnimator.DECK - q.y])
	return out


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
		plays = scenarios()
	for sc: Array in plays:
		if only != "" and not String(sc[0]).contains(only):
			continue
		for goofy: bool in ([false, true] if fuzz == 0 else [false]):
			_watch(sc, goofy, wq, es)
	var keys := sums.keys()
	keys.sort_custom(func(a, b): return sums[a][0] > sums[b][0])
	print("\n%d frames, %d with something more than %.0f mm inside something (%.1f %%)" % [all_frames, bad_frames, DEEP * 1000.0, 100.0 * bad_frames / maxi(all_frames, 1)])
	for k: String in keys:
		print("  %-22s %5d frames  %4.1f %%   worst %3.0f mm  %s" % [k, sums[k][0], 100.0 * sums[k][0] / maxi(all_frames, 1), sums[k][1] * 1000.0, sums[k][2]])
	if json_out != "":
		var fa := FileAccess.open(json_out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"deep_m": DEEP, "frames": all_frames, "bad": bad_frames, "pairs": sums, "moves": results}, " "))
		fa.close()
	quit(0)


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
		if OS.has_environment("TRACE_SHOE") and only != "":
			_shoes(an, sim, f)
		if OS.has_environment("TRACE_LIMB") and only != "":
			_limbs(an, f)
		var any := false
		for q: Array in inside(an.rig, an.board.transform):
			if q[1] > DEEP:
				any = true
				if only != "":
					print("   f%03d %-20s %3.0f mm" % [f, q[0], q[1] * 1000.0])
				if not here.has(q[0]):
					here[q[0]] = [0, 0.0]
				here[q[0]][0] += 1
				here[q[0]][1] = maxf(here[q[0]][1], q[1])
				if not sums.has(q[0]):
					sums[q[0]] = [0, 0.0, ""]
				sums[q[0]][0] += 1
				if q[1] > sums[q[0]][1]:
					sums[q[0]][1] = q[1]
					sums[q[0]][2] = "%s%s f%d" % [sc[0], " (goofy)" if goofy else "", f]
		if any:
			nb += 1
	all_frames += n
	bad_frames += nb
	var ks := here.keys()
	ks.sort_custom(func(a, b): return here[a][0] > here[b][0])
	if nb > 0:
		print("%-30s %3d of %3d  %s" % [String(sc[0]) + (" (goofy)" if goofy else ""), nb, n, ", ".join(ks.slice(0, 4).map(func(x): return "%s %d x %.0f mm" % [x, here[x][0], here[x][1] * 1000.0]))])
	results.append({"name": String(sc[0]) + (" (goofy)" if goofy else ""), "frames": n, "bad": nb, "pairs": here})
	an.queue_free()


func _limbs(an: RiderAnimator, f: int) -> void:
	var P := parts(an.rig)
	var line := "   f%03d gw %.2f hand %d |" % [f, an.grab_w, an.grab_hand]
	for n: String in ["l", "r"]:
		for k: String in ["upper arm ", "forearm ", "thigh ", "shin "]:
			line += " %s%s (%4.0f %4.0f %4.0f)" % [k.left(4), n, P[k + n][1].x * 1000, P[k + n][1].y * 1000, P[k + n][1].z * 1000]
	print(line)


## Where each shoe's ends are in the deck's own space (mm above the grip, across, along), for looking at flips.
func _shoes(an: RiderAnimator, sim: SkaterSim, f: int) -> void:
	var P := parts(an.rig)
	var inv := an.board.transform.affine_inverse()
	var up: Vector3 = an.board.transform.basis.y
	var line := "   f%03d %s phase %.2f up %5.2f %5.2f |" % [f, ["RIDE", "AIR", "GRIND", "WALL", "BAIL"][sim.state], sim.flip_phase if sim.flip_id != "" else -1.0, up.x, up.y]
	for n: String in ["l", "r"]:
		for e in 2:
			var q: Vector3 = inv * (P["sole " + n][e] as Vector3)
			line += " %s%s %4.0f (%4.0f %4.0f)" % [n, ["heel", "toe"][e], (q.y - RiderAnimator.DECK) * 1000.0, q.x * 1000.0, q.z * 1000.0]
	print(line + " att %.2f %.2f" % [an.ft_att[0], an.ft_att[1]])
