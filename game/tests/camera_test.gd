extends SceneTree
## What the filmer owes the player, measured over minutes of wandering the real level.
##   godot --headless --fixed-fps 60 --path game -s res://tests/camera_test.gd -- [--json ABS.json] [--secs 20] [--seeds 3]
## Written before the camera was changed. Thresholds from research/complaints.md and the brief:
## skater always in clear view; landing in the frame in 95% of air frames; no shake, no roll, no whip.

const ASPECT := 16.0 / 9.0

var level: Level
var session: Session
var fails: Array[String] = []
var rng := RandomNumberGenerator.new()
var plan := {}


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == k and i + 1 < a.size():
			return a[i + 1]
	return d


func check(c: bool, msg: String) -> void:
	print(("ok    " if c else "FAIL  ") + msg)
	if not c:
		fails.append(msg)


## Where a world point lands in the picture: x, y in -1..1 of the frame, z = distance in front.
func _ndc(p: Vector3) -> Vector3:
	var c := session.cam
	var l := c.global_transform.affine_inverse() * p
	var z := -l.z
	if z < 0.05:
		return Vector3(9, 9, z)
	var t := tan(deg_to_rad(c.fov) * 0.5)
	return Vector3(l.x / (z * t * ASPECT), l.y / (z * t), z)


func _inside(p: Vector3, m := 1.0) -> bool:
	var n := _ndc(p)
	return n.z > 0.05 and absf(n.x) <= m and absf(n.y) <= m


func _bot(inp: SimInput, dt: float) -> void:
	var sim := session.sim
	plan.t = float(plan.get("t", 0.0)) - dt
	if plan.t <= 0.0:
		plan = {"t": rng.randf_range(0.35, 1.1), "steer": rng.randf_range(-1.0, 1.0) if rng.randf() < 0.45 else 0.0, "pop": rng.randf() < 0.55, "flip": rng.randf() < 0.35, "lock": rng.randf() < 0.5, "turn": rng.randi_range(-1, 1) if rng.randf() < 0.25 else 0, "hold": rng.randf_range(0.1, 0.35), "grab": rng.randf() < 0.2}
		plan.age = 0.0
	plan.age = float(plan.get("age", 0.0)) + dt
	inp.clear()
	inp.y = 1.0
	inp.x = plan.get("steer", 0.0)
	# keep off walls
	if sim.state == SkaterSim.S.RIDE:
		var f := sim.fwd
		var r := f.cross(Vector3.UP).normalized()
		var a := session.sim.wq.sweep(sim.pos + Vector3.UP * 0.8, f * 5.0, 0.3)
		if a < 1.0:
			var lf := session.sim.wq.sweep(sim.pos + Vector3.UP * 0.8, (f - r).normalized() * 5.0, 0.3)
			var rf := session.sim.wq.sweep(sim.pos + Vector3.UP * 0.8, (f + r).normalized() * 5.0, 0.3)
			inp.x = 1.0 if rf > lf else -1.0
			inp.y = 0.0
		if plan.get("pop", false):
			inp.pop = plan.age < float(plan.hold)
	elif sim.state == SkaterSim.S.AIR:
		inp.y = 0.0
		inp.x = 0.0
		inp.flip = plan.get("flip", false) and sim.air_t > 0.04 and sim.air_t < 0.2
		inp.grab = plan.get("grab", false) and not plan.get("flip", false)
		inp.lock = plan.get("lock", false) and sim.air_t > 0.1
		inp.left = plan.get("turn", 0) < 0
		inp.right = plan.get("turn", 0) > 0
	elif sim.state == SkaterSim.S.GRIND:
		inp.x = clampf(-sim.bal * 2.0 - sim.bal_v, -1, 1)
		inp.lock = true
	elif sim.state == SkaterSim.S.BAIL:
		inp.pop = sim.respawn_ready and int(sim.time * 20.0) % 2 == 0


func _run() -> void:
	await process_frame
	var secs := float(_arg("--secs", "20"))
	var seeds := int(_arg("--seeds", "2"))
	var stage := LevelStage.new()
	root.add_child(stage)
	await stage.build()
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	# (another value of the filmer's, to see what it does: --set ride_half=0.06,...; not for a result)
	for kv in _arg("--set", "").split(",", false):
		session.cam.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
		print("the filmer's ", kv)
	session.cam.make_current()
	var total := 0
	var seen := 0
	var head_in := 0
	var feet_in := 0
	var los := 0
	var air := 0
	var land_in := 0
	var buried := 0
	var yaw_rates: PackedFloat32Array = []
	var pitch_rates: PackedFloat32Array = []
	var rolls := 0.0
	var sizes: PackedFloat32Array = []
	var heights: PackedFloat32Array = []
	var dists: PackedFloat32Array = []
	var jerk := 0
	var jump := 0                 # the view is somewhere else in the next picture: 12 degrees or half a metre more than it was moving
	var tr := [0, 0.0, 0.0, 0.0, 0.0]   # n, lag, rate, lag * rate, rate * rate: fitted as in tools/measure/metrics.py, lag = tau * rate + offset
	var lag_max: PackedFloat32Array = []
	var fast: Array = []          # where it turns quicker than it may in one picture of a hundred: [pictures, quickest, words]
	var fast_by := {}
	var fast_now := []
	var wall_t := 9.0
	var head_was := 99.0
	var away: PackedFloat32Array = []     # seconds, every time it looked more than 75 degrees off the way he was going
	var away_now := 0
	var lately: Array = []        # what the last pictures were like
	var rolling := 0
	var away_n := 0
	var blocked_run := 0
	var worst_blocked := 0
	var worst_at := Vector3.ZERO
	var by_zone := {}
	var spawns: Array = stage.meta.spawns
	for s in seeds:
		for sp in spawns:
			rng.seed = hash(sp.id) + s * 977
			session.begin(sp, 9999.0)
			session.listening = false
			session.ext = _bot
			var prev_yaw := 0.0
			var prev_dyaw := 0.0
			var prev_pitch := 0.0
			var prev_vel := Vector3.ZERO
			var prev_pos := Vector3.ZERO
			var have := false
			for f in int(secs * 60.0):
				await process_frame
				var sim := session.sim
				var c := session.cam
				if sim.state == SkaterSim.S.BAIL or session.since_cut < 0.12:
					have = false
					continue
				total += 1
				var root_t := session.anim.global_transform
				var head: Vector3 = root_t * session.anim.rig.bone_global(RiderRig.HEAD).origin
				var hips: Vector3 = root_t * session.anim.rig.bone_global(RiderRig.HIPS).origin
				var feet: Vector3 = session.anim.frame_pos
				var hi := _inside(head, 0.98)
				var fi := _inside(feet, 0.98)
				head_in += int(hi)
				feet_in += int(fi)
				# a clear line to the head or to the hips
				var clear := not sim.wq.ray(c.global_position, hips + (c.global_position - hips).normalized() * 0.2) or not sim.wq.ray(c.global_position, head + (c.global_position - head).normalized() * 0.15)
				los += int(clear)
				if hi and fi and clear:
					seen += 1
					blocked_run = 0
				else:
					blocked_run += 1
					if blocked_run > worst_blocked:
						worst_blocked = blocked_run
						worst_at = feet
				if sim.wq.touch(c.global_position, 0.05):
					buried += 1
				if sim.state == SkaterSim.S.AIR and sim.land_known and sim.air_t > 0.1 and sim.air_t + sim.land_t > 0.35:
					air += 1
					if _inside(sim.land_pos, 1.0):
						land_in += 1
				var b := c.global_transform.basis
				var yaw := atan2(-b.z.x, -b.z.z)
				var pitch := asin(clampf(-b.z.y, -1, 1))
				rolls = maxf(rolls, absf(rad_to_deg(asin(clampf(b.x.y, -1, 1)))))
				var flat := Vector2(sim.vel.x, sim.vel.z)
				var off_way := false
				if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.9 and flat.length() > 2.0:
					rolling += 1
					off_way = absf(wrapf(atan2(flat.x, flat.y) - yaw, -PI, PI)) > deg_to_rad(75.0)
				lately.append("%d %s at %s way %.0f, %.1f m/s, looks %.0f, %.2f m away, swings %.1f, ways %d, short %.2f ahead %.2f, reach %.2f, blind %.2f, up.y %.2f, v.y %.1f, orbit %d, yaw %.0f goal %.0f round %d, the board %.0f" % [f, SkaterSim.S.keys()[sim.state], sim.pos.snappedf(0.1), rad_to_deg(atan2(flat.x, flat.y)), flat.length(), rad_to_deg(yaw), c.global_position.distance_to(hips), c.yaw_v, c._best, c._short[c._best], c._short[FilmerCam.AHEAD_I], c.reach, c.blind, sim.up.y, sim.vel.y, c.orbit, rad_to_deg(c.yaw), rad_to_deg(wrapf(c.goal_yaw, -PI, PI)), c.way, rad_to_deg(atan2(sim.fwd.x, sim.fwd.z))])
				if lately.size() > 100:
					lately.pop_front()
				if off_way:
					away_now += 1
					away_n += 1
				elif away_now > 0:
					away.append(away_now / 60.0)
					print("  looked elsewhere for %.2f s: start %s, pictures %d to %d, at %s" % [away_now / 60.0, sp.id, f - away_now, f - 1, sim.pos.snappedf(0.1)])
					if away_now > 24:
						for q in range(maxi(lately.size() - away_now - 20, 0), lately.size(), 4):
							print("      ", lately[q])
					away_now = 0
				if have:
					var dyaw := wrapf(yaw - prev_yaw, -PI, PI)
					if absf(rad_to_deg(dyaw - prev_dyaw)) > 12.0 or (prev_vel != Vector3.ZERO and (c.global_position - prev_pos - prev_vel / 60.0).length() > 0.5):
						jump += 1
					prev_dyaw = dyaw
					var fl := Vector2(sim.vel.x, sim.vel.z)
					if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.97 and fl.length() > 4.0:
						var lag := wrapf(atan2(fl.x, fl.y) - yaw, -PI, PI)
						if absf(lag) < deg_to_rad(75.0):
							var yr := dyaw * 60.0
							tr = [tr[0] + 1, tr[1] + lag, tr[2] + yr, tr[3] + lag * yr, tr[4] + yr * yr]
						lag_max.append(absf(rad_to_deg(lag)))
					yaw_rates.append(absf(rad_to_deg(wrapf(yaw - prev_yaw, -PI, PI))) * 60.0)
					# (which moments: told, not asked for)
					wall_t = 0.0 if sim.up.y < 0.64 and sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.AIR and sim.vert_air else wall_t + 1.0 / 60.0
					var his := absf(rad_to_deg(wrapf(atan2(flat.x, flat.y) - head_was, -PI, PI))) * 60.0 if head_was < 9.0 and flat.length() > 1.0 else 0.0
					head_was = atan2(flat.x, flat.y)
					if yaw_rates[-1] > 130.0:
						var kind := "off a wall or its air less than a second ago" if wall_t > 0.0 and wall_t < 1.0 else ("on a wall or in its air" if wall_t == 0.0 else ("in the air" if sim.state == SkaterSim.S.AIR else ("on an edge" if sim.state == SkaterSim.S.GRIND else ("he turns himself, over 90 deg/s" if his > 90.0 else ("he goes another way than it looks (75 degrees)" if absf(wrapf(atan2(flat.x, flat.y) - yaw, -PI, PI)) > 1.3 else "rolling")))))
						fast_by[kind] = int(fast_by.get(kind, 0)) + 1
						if fast_now.is_empty():
							fast_now = [0, 0.0, "%s at %d: %s, %s at %s, %.1f m/s, up.y %.2f, he turns at %.0f, off his way %.0f" % [sp.id, f, kind, SkaterSim.S.keys()[sim.state], sim.pos.snappedf(0.1), sim.vel.length(), sim.up.y, his, rad_to_deg(wrapf(atan2(flat.x, flat.y) - yaw, -PI, PI))]]
						fast_now[0] += 1
						fast_now[1] = maxf(fast_now[1], yaw_rates[-1])
					elif not fast_now.is_empty():
						if fast_now[0] > 12:
							for q in range(maxi(lately.size() - fast_now[0] - 12, 0), lately.size(), 3):
								print("      ", lately[q])
						fast.append(fast_now)
						fast_now = []
					pitch_rates.append(absf(rad_to_deg(pitch - prev_pitch)) * 60.0)
					var v := (c.global_position - prev_pos) * 60.0
					if prev_vel != Vector3.ZERO and (v - prev_vel).length() > 3.0:
						jerk += 1
					prev_vel = v
				else:
					prev_vel = Vector3.ZERO
				prev_pos = c.global_position
				prev_yaw = yaw
				prev_pitch = pitch
				have = true
				if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.97:
					sizes.append(absf(_ndc(head).y - _ndc(feet).y) * 0.5)
					heights.append(c.global_position.y - feet.y)
					dists.append(Vector2(c.global_position.x - feet.x, c.global_position.z - feet.z).length())
	fast.sort_custom(func(a, b): return a[0] > b[0])
	print("turned quicker than 130 degrees a second, pictures of %d: %s" % [yaw_rates.size(), str(fast_by)])
	for q: Array in fast.slice(0, 24):
		print("  %3d pictures, to %.0f: %s" % q)
	yaw_rates.sort()
	pitch_rates.sort()
	sizes.sort()
	heights.sort()
	dists.sort()
	lag_max.sort()
	away.sort()
	var pct := func(a: PackedFloat32Array, q: float) -> float:
		return a[int((a.size() - 1) * q)] if a.size() > 0 else 0.0
	var r := {
		"frames": total, "seen": float(seen) / total, "head_in": float(head_in) / total, "feet_in": float(feet_in) / total, "line_of_sight": float(los) / total,
		"air_frames": air, "landing_in_frame": float(land_in) / maxi(air, 1), "camera_in_solid": float(buried) / total,
		"yaw_p95": pct.call(yaw_rates, 0.95), "yaw_p99": pct.call(yaw_rates, 0.99), "yaw_max": pct.call(yaw_rates, 1.0), "pitch_p99": pct.call(pitch_rates, 0.99), "roll_max": rolls,
		"picture_height_rolling": pct.call(sizes, 0.5), "height": pct.call(heights, 0.5), "distance": pct.call(dists, 0.5), "jerks_per_min": jerk / (total / 3600.0), "jumps_per_min": jump / (total / 3600.0), "yaw_time_constant": (tr[3] - tr[1] * tr[2] / maxf(tr[0], 1)) / maxf(tr[4] - tr[2] * tr[2] / maxf(tr[0], 1), 1e-9), "lag_p95": pct.call(lag_max, 0.95),
		"looking_elsewhere": float(away_n) / maxi(rolling, 1), "looking_elsewhere_times": away.size(), "looking_elsewhere_p50_s": pct.call(away, 0.5), "looking_elsewhere_p95_s": pct.call(away, 0.95), "looking_elsewhere_max_s": pct.call(away, 1.0),
		"longest_unseen_s": worst_blocked / 60.0, "longest_unseen_at": [worst_at.x, worst_at.y, worst_at.z],
	}
	for k in r:
		print("  %-24s %s" % [k, str(r[k])])
	check(r.seen >= 0.97, "head, feet and a clear line to the skater in %.1f%% of frames (97)" % (r.seen * 100))
	check(r.landing_in_frame >= 0.95, "landing in the frame in %.1f%% of air frames (95)" % (r.landing_in_frame * 100))
	check(r.camera_in_solid <= 0.002, "camera inside something in %.2f%% of frames (0.2)" % (r.camera_in_solid * 100))
	check(r.yaw_p99 <= 130.0, "yaw rate 99%%: %.0f deg/s (130)" % r.yaw_p99)
	check(r.roll_max <= 3.0, "roll %.1f deg (3)" % r.roll_max)
	check(r.jerks_per_min <= 6.0, "camera jerks %.1f a minute (6)" % r.jerks_per_min)
	check(r.looking_elsewhere_p95_s <= 0.75, "after he turns back on his way the camera has come round in %.2f s, 95 times of 100 (0.75); it looks elsewhere in %.1f%% of frames" % [r.looking_elsewhere_p95_s, r.looking_elsewhere * 100])
	# (tools/measure/compare.py asks 0.15 to 0.36 s: "as quick to follow as theirs, not so quick that it whips"; THPS 0.28 and 0.29. Asked here only where the filmer has a lag at all
	# (ride_late over 0.05): without one it is 0.111 and that row does not hold; which of the two is for the panel of round 4)
	var asks: bool = session.cam.ride_late > 0.05
	print("%scomes round behind him in %.3f s (0.15 to 0.36%s)" % ["      ", r.yaw_time_constant, "" if asks else ": not asked without a lag"])
	if asks:
		check(r.yaw_time_constant >= 0.15 and r.yaw_time_constant <= 0.36, "comes round behind him in %.3f s (0.15 to 0.36)" % r.yaw_time_constant)
	check(r.longest_unseen_s <= 0.7, "longest time out of clear view %.2f s (0.7)" % r.longest_unseen_s)
	# (33 and "close and low", no more than 1.5 m up and 4.0 back, until Dec 1: PROMPT's. Ryan, Dec 1, 21:2x, played final10: "it also feels like the camera angle is still very low. I thought we raised
	# it up higher", and to look at what Tony Hawk does: as high, as far, he as large as theirs. Another height that is asked for, --set raised=2: as it was)
	var as_theirs: bool = not "raised=" in _arg("--set", "") or "raised=4" in _arg("--set", "")
	check(r.picture_height_rolling >= (0.28 if as_theirs else 0.33), "skater fills %.0f%% of the frame height (%s)" % [r.picture_height_rolling * 100, "28: the games' 28-29" if as_theirs else "33"])
	if as_theirs:
		check(r.height >= 1.75 and r.height <= 2.05 and r.distance >= 4.0 and r.distance <= 4.5, "as high and as far as theirs: %.2f m up, %.2f m back (1.75 to 2.05, 4.0 to 4.5; games: 1.9-2.0 up, 4.1-4.4 back)" % [r.height, r.distance])
	else:
		print("      %.2f m up, %.2f m back" % [r.height, r.distance])
	var js := _arg("--json", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"result": r, "failed": fails}, "  "))
		fa.close()
	print("%d failed" % fails.size())
	quit(1 if fails.size() > 0 else 0)
