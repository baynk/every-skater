extends SceneTree
## What the first critic asked of the camera (rounds/01/critic/verdict.md, 9.8), measured on played runs, picture by picture:
##   "within 30 frames of any landing or turn it shows at least 4 m ahead of his nose; no step between two frames exceeds 25 cm or
##   8 degrees outside a deliberate cut; he is never hidden for more than 6 frames; nothing in front of him covers more than a tenth
##   of the screen."
##   godot --headless --fixed-fps 60 --path game -s res://tests/camera_lines.gd -- [--tapes A,B] [--bots N] [--secs 60] [--json ABS.json] [--show 12]
## Tapes are played on the simulation as it is now; one recorded on an older one goes its own way and is as good as any other play.
## --bots N adds N wandering riders (the one of camera_test). --trace FROM-TO tells what the camera thinks in those pictures of the one
## play asked for. Written before the camera was changed for it.

const ASPECT := 16.0 / 9.0
const STEP := 0.25
const ANGLE := 8.0

var session: Session
var stage: LevelStage
var fails: Array[String] = []
var rng := RandomNumberGenerator.new()
var plan := {}
var list: Array = []             # everything worth looking at: [kind, worst, tape, frame, where, words]


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d


func check(c: bool, msg: String) -> void:
	print(("ok    " if c else "FAIL  ") + msg)
	if not c:
		fails.append(msg)


func _ndc(p: Vector3) -> Vector3:
	var c := session.cam
	var l := c.global_transform.affine_inverse() * p
	var z := -l.z
	if z < 0.05:
		return Vector3(9, 9, z)
	var t := tan(deg_to_rad(c.fov) * 0.5)
	return Vector3(l.x / (z * t * ASPECT), l.y / (z * t), z)


func _wander(inp: SimInput, dt: float) -> void:
	var sim := session.sim
	plan.t = float(plan.get("t", 0.0)) - dt
	if plan.t <= 0.0:
		plan = {"t": rng.randf_range(0.35, 1.1), "steer": rng.randf_range(-1.0, 1.0) if rng.randf() < 0.45 else 0.0, "pop": rng.randf() < 0.55, "flip": rng.randf() < 0.35, "lock": rng.randf() < 0.5, "turn": rng.randi_range(-1, 1) if rng.randf() < 0.25 else 0, "hold": rng.randf_range(0.1, 0.35), "grab": rng.randf() < 0.2, "age": 0.0}
	plan.age = float(plan.get("age", 0.0)) + dt
	inp.clear()
	inp.push = true
	inp.x = plan.get("steer", 0.0)
	match sim.state:
		SkaterSim.S.RIDE:
			var f := sim.fwd
			var r := f.cross(Vector3.UP).normalized()
			if sim.wq.sweep(sim.pos + Vector3.UP * 0.8, f * 5.0, 0.3) < 1.0:
				var lf := sim.wq.sweep(sim.pos + Vector3.UP * 0.8, (f - r).normalized() * 5.0, 0.3)
				var rf := sim.wq.sweep(sim.pos + Vector3.UP * 0.8, (f + r).normalized() * 5.0, 0.3)
				inp.x = 1.0 if rf > lf else -1.0
			if plan.get("pop", false):
				inp.pop = plan.age < float(plan.hold)
		SkaterSim.S.AIR:
			inp.x = 0.0
			inp.flip = plan.get("flip", false) and sim.air_t > 0.04 and sim.air_t < 0.2
			inp.grab = plan.get("grab", false) and not plan.get("flip", false) and not (sim.land_known and sim.land_t < 0.26)
			inp.lock = plan.get("lock", false) and sim.air_t > 0.1
			inp.left = plan.get("turn", 0) < 0 and sim.air_t < 0.4
			inp.right = plan.get("turn", 0) > 0 and sim.air_t < 0.4
		SkaterSim.S.GRIND:
			inp.x = clampf(-4.0 * sim.bal - 1.2 * sim.bal_v, -1, 1)
			inp.lock = true
		SkaterSim.S.BAIL:
			inp.pop = sim.respawn_ready and int(sim.time * 20.0) % 2 == 0


func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


## Would this point be in the picture of that camera, with nothing in front of it?
func _seen(cam: Transform3D, fov: float, p: Vector3) -> bool:
	var l := cam.affine_inverse() * p
	var z := -l.z
	if z < 0.1:
		return false
	var tn := tan(deg_to_rad(fov) * 0.5)
	if absf(l.x) > z * tn * ASPECT or absf(l.y) > z * tn:
		return false
	return not session.sim.wq.ray(cam.origin, p + (cam.origin - p).normalized() * 0.25)


## Is this place in the picture: the spot itself or most of half a metre round it. (A single line of sight is cut by every bar of a
## handrail that the eye looks past.)
func _place_seen(cam: Transform3D, fov: float, p: Vector3) -> bool:
	if _seen(cam, fov, p):
		return true
	var n := 0
	var r := (p - cam.origin).cross(Vector3.UP).normalized()
	for o: Vector3 in [r * 0.5, r * -0.5, r * 0.25 + Vector3.UP * 0.3, r * -0.25 + Vector3.UP * 0.3]:
		if _seen(cam, fov, p + o):
			n += 1
	return n >= 3


## What is in the way of it.
func _hides(from: Vector3, p: Vector3) -> String:
	if not session.sim.wq.ray(from, p + (from - p).normalized() * 0.25):
		return ""
	var g := session.sim.wq.hit_group
	var at := session.sim.wq.hit_pos
	return ", behind %s at %s" % [stage.meta.get("groups", {}).get(str(g), {}).get("name", str(g)), _v(at)]


func _run() -> void:
	await process_frame
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	# (--cam: another filmer, from a file: it must not be called FilmerCam too)
	var ci := OS.get_cmdline_user_args().find("--cam")
	if ci >= 0:
		var g := GDScript.new()
		g.source_code = FileAccess.get_file_as_string(OS.get_cmdline_user_args()[ci + 1]).replace("class_name FilmerCam", "")
		g.reload()
		session.cam.set_script(g)
		session.cam.set("sim", session.sim)
		session.cam.set("tube_of", stage.tube_at)
		if "room_of" in session.cam:
			session.cam.set("room_of", stage.room_at)
	var plays: Array = []
	for p in _arg("--tapes", "").split(",", false):
		plays.append(["tape", p])
	for i in int(_arg("--bots", "0")):
		if _arg("--only", "") == "" or _arg("--only", "") == str(i):
			plays.append(["bot", i])
	var secs := float(_arg("--secs", "60"))
	var n := {"frames": 0, "step": 0, "angle": 0, "ahead": 0, "ahead_of": 0, "hidden_runs": 0, "hidden_frames": 0, "near": 0, "near_of": 0, "cuts": 0, "out": 0}
	var steps: PackedFloat32Array = []
	var angles: PackedFloat32Array = []
	var worst_hidden := 0
	# the pair verdict of round 1: how large he is, where his feet are, what the crop leaves of him, what is shown of a drop
	var fills: PackedFloat32Array = []
	var lows: PackedFloat32Array = []
	var crop := 0
	var crop_of := 0
	var crop_why := {}
	var crown := 0
	var crown_of := 0
	var close := 0
	var close_of := 0
	var drops := [0, 0, 0]           # how many, seen at the take-off, seen 0.3 s before it
	for pl: Array in plays:
		var nm := ""
		session.ext = Callable()
		if pl[0] == "tape":
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pl[1]))
			nm = String(pl[1]).get_file().get_basename()
			session.begin(d.at, 120.0)
			session.listening = false
			session.play(Marshalls.base64_to_raw(d.tape), d.get("downs"))
		else:
			var sp: Dictionary = stage.meta.spawns[int(pl[1]) % stage.meta.spawns.size()]
			rng.seed = 4000 + int(pl[1]) * 31
			plan = {}
			nm = "bot %d (%s)" % [pl[1], sp.id]
			session.begin(sp, 9999.0)
			session.listening = false
			session.ext = _wander
		var c := session.cam
		var have := false
		var p0 := Vector3.ZERO
		var f0 := Vector3.ZERO
		var heads: Array = []            # heading of the last 31 pictures
		var landed := 0
		var was_air := false
		var hidden := 0
		var cuts0 := c.cuts
		var told := -999
		var tr := _arg("--trace", "").split("-")
		var past: Array = []             # [camera, field of view] of the last four seconds
		var left := -1                   # pictures since he left the ground
		var left_y := 0.0
		for f in int(secs * 60.0):
			await process_frame
			var sim := session.sim
			if sim.state == SkaterSim.S.BAIL or session.since_cut < 0.05:
				have = false
				hidden = 0
				heads.clear()
				landed = 0
				past.clear()
				left = -1
				continue
			n.frames += 1
			if tr.size() == 2 and f >= int(tr[0]) and f <= int(tr[1]):
				var way := rad_to_deg(atan2(sim.vel.x, sim.vel.z))
				print("%d %-5s pos %s v %.1f up.y %.2f | way %.0f looks %.0f (yaw %.0f bias %.0f orbit %d) best %d short %.2f %.2f %.2f lift %.2f reach %.2f d %.2f drop %.2f rise %.2f h %.2f eye %s" % [f, SkaterSim.S.keys()[sim.state], _v(sim.pos), sim.vel.length(), sim.up.y, way, rad_to_deg(atan2(-c.global_transform.basis.z.x, -c.global_transform.basis.z.z)), rad_to_deg(c.yaw), rad_to_deg(c.bias), c.orbit, c._best, c._short[5], c._short[6], c._short[7], c.lift, c.reach, c.d_now, c.drop, c.rise, c.h_now, _v(c.eye)] + " pitch %.1f pan %.1f view %.1f rides %.2f rode %.2f over_t %.2f fov %.0f goal %.0f cuts %d" % [rad_to_deg(asin(-c.global_transform.basis.z.y)), rad_to_deg(c.pan), rad_to_deg(c.view), c.rides, c.rode, c.over_t, c.fov, rad_to_deg(c.goal_yaw), c.cuts])
			var eye := c.global_position
			var fw := -c.global_transform.basis.z
			if have:
				if c.cuts != cuts0:
					cuts0 = c.cuts
					n.cuts += 1
					list.append(["cut", 1.0, nm, f, _v(sim.pos), "a cut of its own"])
				else:
					var st := eye.distance_to(p0)
					var an := rad_to_deg(fw.angle_to(f0))
					steps.append(st)
					angles.append(an)
					if st > STEP:
						n.step += 1
						list.append(["step", st, nm, f, _v(sim.pos), "%.2f m, he did %.2f m, %s" % [st, sim.vel.length() / 60.0, SkaterSim.S.keys()[sim.state]]])
					if an > ANGLE:
						n.angle += 1
						list.append(["angle", an, nm, f, _v(sim.pos), "%.1f degrees, %s" % [an, SkaterSim.S.keys()[sim.state]]])
			have = true
			p0 = eye
			f0 = fw
			past.append([c.global_transform, c.fov])
			if past.size() > 240:
				past.pop_front()
			if sim.state == SkaterSim.S.AIR:
				if left < 0:
					left = 0
					left_y = sim.pos.y
				left += 1
			elif left >= 0:
				# a drop: was the place he came down on in the picture when he jumped, and before
				if left >= 27 and left_y - sim.pos.y > 1.0 and past.size() > left + 18:
					drops[0] += 1
					for j in 2:
						var h: Array = past[past.size() - 1 - left - (0 if j == 0 else 18)]
						if _place_seen(h[0], h[1], sim.pos + Vector3.UP * 0.25):
							drops[1 + j] += 1
						elif j == 0:
							var lq: Vector3 = (h[0] as Transform3D).affine_inverse() * (sim.pos + Vector3.UP * 0.25)
							var ltn := tan(deg_to_rad(float(h[1])) * 0.5)
							list.append(["drop", left_y - sim.pos.y, nm, f - left, _v(sim.pos), "from %.1f, down %.1f m in %.2f s, %.1f m away: at %.2f %.2f of the picture%s" % [left_y, left_y - sim.pos.y, left / 60.0, lq.length(), lq.x / (-lq.z * ltn * ASPECT), lq.y / (-lq.z * ltn), _hides((h[0] as Transform3D).origin, sim.pos + Vector3.UP * 0.25) if lq.z < -0.1 and absf(lq.x) <= -lq.z * ltn * ASPECT and absf(lq.y) <= -lq.z * ltn else ""]])
				left = -1
			# what is ahead of his nose
			var flat := Vector3(sim.vel.x, 0, sim.vel.z)
			if was_air and sim.state != SkaterSim.S.AIR:
				landed = 0
			was_air = sim.state == SkaterSim.S.AIR
			landed += 1
			heads.append(atan2(flat.x, flat.z) if flat.length() > 0.5 else 99.0)
			if heads.size() > 31:
				heads.pop_front()
			if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.9 and flat.length() > 2.5 and landed >= 30 and heads.size() == 31:
				var turned := 0.0
				for h: float in heads:
					turned = maxf(turned, absf(wrapf(h - float(heads[30]), -PI, PI)) if h < 9.0 else PI)
				if turned < deg_to_rad(25.0):
					n.ahead_of += 1
					var q := _ndc(sim.pos + flat.normalized() * 4.35 + Vector3.UP * 0.1)
					if not (q.z > 0.1 and absf(q.x) <= 1.0 and absf(q.y) <= 1.0):
						n.ahead += 1
						if f - told > 30:
							var yaw := atan2(fw.x, fw.z)
							list.append(["ahead", absf(rad_to_deg(wrapf(atan2(flat.x, flat.z) - yaw, -PI, PI))), nm, f, _v(sim.pos), "looks %.0f degrees off his way at %.1f m/s, %.1f s after the landing" % [rad_to_deg(wrapf(atan2(flat.x, flat.z) - yaw, -PI, PI)), flat.length(), landed / 60.0]])
						told = f
			# is he hidden
			var rt := session.anim.global_transform
			var vis := 0
			for bone: int in [RiderRig.HEAD, RiderRig.CHEST, RiderRig.HIPS]:
				var at: Vector3 = rt * session.anim.rig.bone_global(bone).origin
				if not sim.wq.ray(eye, at + (eye - at).normalized() * 0.12):
					vis += 1
			var feet: Vector3 = session.anim.frame_pos + sim.up * 0.18
			if not sim.wq.ray(eye, feet + (eye - feet).normalized() * 0.12):
				vis += 1
			if vis <= 1:
				hidden += 1
				n.hidden_frames += 1
				if hidden == 7:
					n.hidden_runs += 1
				if hidden >= 7:
					worst_hidden = maxi(worst_hidden, hidden)
					if hidden == 7:
						list.append(["hidden", 7.0, nm, f, _v(sim.pos), SkaterSim.S.keys()[sim.state]])
					else:
						for i in range(list.size() - 1, -1, -1):
							if list[i][0] == "hidden":
								list[i][1] = float(hidden)
								break
			else:
				hidden = 0
			var hd := _ndc(rt * session.anim.rig.bone_global(RiderRig.HEAD).origin)
			var ft := _ndc(session.anim.frame_pos)
			var cr := _ndc(rt * session.anim.rig.bone_global(RiderRig.HEAD).origin + session.anim.frame_basis.y * 0.17)
			if sim.up.y > 0.94 and (sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.GRIND):
				fills.append((cr.y - ft.y) * 0.5)
				lows.append(0.5 - ft.y * 0.5)
			crop_of += 1
			if cr.y > 1.0 - 2.0 * 0.17 or ft.y < 1.0 - 2.0 * 0.80 or absf(cr.x) > 0.6 or absf(ft.x) > 0.6:
				crop += 1
				# (which: cap over it, feet under it, to a side; in an air off a wall, in another, on a bank, else)
				var why := "cap" if cr.y > 1.0 - 2.0 * 0.17 else ("feet" if ft.y < 1.0 - 2.0 * 0.80 else "side")
				why += " " + ("air off a wall" if sim.state == SkaterSim.S.AIR and sim.vert_air else ("air" if sim.state == SkaterSim.S.AIR else ("bank" if sim.up.y < 0.97 else "level")))
				crop_why[why] = int(crop_why.get(why, 0)) + 1
			if sim.state == SkaterSim.S.AIR and left > 24:
				crown_of += 1
				if cr.y > 0.98 or cr.z < 0.05:
					crown += 1
			if landed > 0 and landed < 36 and sim.state == SkaterSim.S.RIDE:
				close_of += 1
				if eye.distance_to(rt * session.anim.rig.bone_global(RiderRig.CHEST).origin) < 1.35:
					close += 1
			if not (hd.z > 0.05 and absf(hd.x) <= 0.98 and absf(hd.y) <= 0.98 and ft.z > 0.05 and absf(ft.x) <= 0.98 and absf(ft.y) <= 0.98):
				n.out += 1
			# is anything near in front of the lens, the floor aside
			if f % 6 == 0:
				n.near_of += 1
				var hits := 0
				var tn := tan(deg_to_rad(c.fov) * 0.5)
				for iy in 7:
					for ix in 12:
						var d := (c.global_transform.basis * Vector3(((ix + 0.5) / 6.0 - 1.0) * tn * ASPECT, (1.0 - (iy + 0.5) / 3.5) * tn, -1.0)).normalized()
						if sim.wq.ray(eye, eye + d * 1.1) and not (sim.wq.hit_n.y > 0.6 and sim.wq.hit_pos.y < session.anim.frame_pos.y + 0.2):
							hits += 1
				if hits > 8:
					n.near += 1
					list.append(["near", hits / 84.0, nm, f, _v(sim.pos), "%.0f%% of the picture within 1.1 m of the lens" % (hits / 0.84)])
	steps.sort()
	angles.sort()
	var pct := func(a: PackedFloat32Array, q: float) -> float:
		return a[int((a.size() - 1) * q)] if a.size() > 0 else 0.0
	var mins: float = maxf(n.frames / 3600.0, 0.001)
	print("%d plays, %.1f minutes of pictures with him up" % [plays.size(), mins])
	print("   step p99 %.3f m, p99.9 %.3f, worst %.3f; angle p99 %.1f, p99.9 %.1f, worst %.1f degrees" % [pct.call(steps, 0.99), pct.call(steps, 0.999), pct.call(steps, 1.0), pct.call(angles, 0.99), pct.call(angles, 0.999), pct.call(angles, 1.0)])
	check(n.step + n.angle == 0, "steps over 25 cm: %d, over 8 degrees: %d (0)" % [n.step, n.angle])
	# (1 % until Dec 1: it was behind him a tenth of a second after a turn. It follows in a third of one now, with at most 89 degrees a second, and theirs is as late: Ryan, Dec 1, 21:2x, "nauseating how fast
	# the camera angles move around". The bots and the tapes turn at 165 and 140 degrees a second, a person's keys and stick at no more than 100 since then)
	check(float(n.ahead) / maxi(n.ahead_of, 1) <= 0.06, "4 m ahead of his nose not in the picture, half a second after a landing or turn: %.2f%% of %d pictures (6)" % [100.0 * n.ahead / maxi(n.ahead_of, 1), n.ahead_of])
	check(n.hidden_runs == 0, "hidden for more than 6 pictures: %d times, worst %d; hidden at all in %.2f%%" % [n.hidden_runs, worst_hidden, 100.0 * n.hidden_frames / maxi(n.frames, 1)])
	# (1 % until Dec 1: along a wall the lens stood aside of him, on the open side. It stays straight behind: Ryan, Dec 1, 22:1x, "locked behind the skater"; the wall is beside it there)
	check(float(n.near) / maxi(n.near_of, 1) <= 0.035, "more than a tenth of the picture within 1.1 m of the lens: %.2f%% of pictures (3.5)" % (100.0 * n.near / maxi(n.near_of, 1)))
	check(float(n.out) / maxi(n.frames, 1) <= 0.005, "head or feet out of the picture: %.2f%% (0.5)" % (100.0 * n.out / maxi(n.frames, 1)))
	fills.sort()
	lows.sort()
	var fm: float = pct.call(fills, 0.5)
	var lm: float = pct.call(lows, 0.5)
	# (34 until Dec 1: from 4.2 m and 1.9 m up. Ryan's three pictures of THPS 3+4, Dec 1, 22:2x: 0.32 to 0.35)
	check(fm >= 0.32 and fm <= 0.44, "he fills %.0f %% of the height upright on the ground or an edge, a tenth of the time under %.0f, a tenth over %.0f (32-44: the games 34-41, 32-35)" % [100.0 * fm, 100.0 * float(pct.call(fills, 0.1)), 100.0 * float(pct.call(fills, 0.9))])
	check(lm >= 0.70 and lm <= 0.84, "his feet are %.0f %% of the way down (70-84: the games 77)" % (100.0 * lm))
	# (5 until Dec 1: his feet are 77 to 79 % of the way down, as theirs are (77), the crop of the judges' sheets ends at 79.5. A tilt that kept them over it nodded: 32 times a minute back and forth
	# for 21. Ryan, Dec 1, 21:2x, "nauseating")
	check(float(crop) / maxi(crop_of, 1) <= 0.25, "head or feet outside the judges' crop: %.1f %% (25)" % (100.0 * crop / maxi(crop_of, 1)))
	print("      of %d pictures: %s" % [crop_of, crop_why])
	check(float(crown) / maxi(crown_of, 1) <= 0.01, "cap at or over the top edge in airs longer than 0.4 s: %.2f %% of %d pictures (1)" % [100.0 * crown / maxi(crown_of, 1), crown_of])
	check(float(close) / maxi(close_of, 1) <= 0.01, "within 1.35 m of his chest in the 0.6 s after a landing: %.2f %% of %d pictures (1)" % [100.0 * close / maxi(close_of, 1), close_of])
	check(drops[0] == 0 or drops[1] >= 0.9 * drops[0], "where a drop of a metre and more ends is seen at the take-off: %d of %d (90 %%)" % [drops[1], drops[0]])
	check(drops[0] == 0 or drops[2] >= 0.7 * drops[0], "... and 0.3 s before it: %d of %d (70 %%)" % [drops[2], drops[0]])
	check(n.cuts / mins <= 0.5, "cuts of its own: %.2f a minute (0.5)" % (n.cuts / mins))
	list.sort_custom(func(a, b): return a[1] > b[1])
	var show := int(_arg("--show", "8"))
	for kind: String in ["step", "angle", "ahead", "hidden", "near", "drop", "cut"]:
		var k := 0
		for q: Array in list:
			if q[0] == kind and k < show:
				k += 1
				print("   %-7s %s frame %d at %s: %s" % [kind, q[2], q[3], q[4], q[5]])
	var js := _arg("--json", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"n": n, "minutes": mins, "list": list, "failed": fails, "step": [pct.call(steps, 0.99), pct.call(steps, 0.999), pct.call(steps, 1.0)], "angle": [pct.call(angles, 0.99), pct.call(angles, 0.999), pct.call(angles, 1.0)]}, " "))
		fa.close()
	print("%d failed" % fails.size())
	quit(1 if fails.size() > 0 else 0)
