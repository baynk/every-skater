extends SceneTree
## The filmer in tight places, with a clumsy rider: pipes, tunnels, walls, corners, standing still, falling, getting up.
## The first camera test keeps off walls; the first outside player did not, and saw the inside of them.
##   godot --headless --fixed-fps 60 --path game -s res://tests/camera_tight.gd -- [--json ABS.json] [--secs 5] [--shard 0/2] [--only NAME] [--trace 1] [--cam ABS.gd]
## Written before the camera was rebuilt. In every picture, falls included:
##   the line from the lens to the chest is free (nothing between, so the lens is never in or behind anything),
##   nothing within a hand of the lens, the lens not in the body, head and feet (lying: the hips) in the picture.

const ASPECT := 16.0 / 9.0

var stage: LevelStage
var session: Session
var rng := RandomNumberGenerator.new()
var plan := {}
var fails: Array[String] = []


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


## Somebody who does not know the place: steers anywhere, brakes, stands, pops, turns, holds keys too long.
func _clumsy(inp: SimInput, dt: float) -> void:
	var sim := session.sim
	plan.t = float(plan.get("t", 0.0)) - dt
	if plan.t <= 0.0:
		plan = {"t": rng.randf_range(0.25, 1.4), "x": [-1.0, -0.5, 0.0, 0.0, 0.5, 1.0][rng.randi() % 6], "y": [1.0, 1.0, 0.0, 0.0, -1.0][rng.randi() % 5],
			"pop": rng.randf() < 0.35, "hold": rng.randf_range(0.05, 0.5), "flip": rng.randf() < 0.25, "grab": rng.randf() < 0.2,
			"lock": rng.randf() < 0.3, "left": rng.randf() < 0.15, "right": rng.randf() < 0.15, "age": 0.0}
	plan.age = float(plan.age) + dt
	inp.clear()
	inp.x = plan.x
	inp.y = plan.y
	inp.pop = plan.pop and plan.age < float(plan.hold)
	inp.flip = plan.flip and plan.age > float(plan.hold) + 0.05 and plan.age < float(plan.hold) + 0.2
	inp.grab = plan.grab and plan.age > float(plan.hold) + 0.1
	inp.lock = plan.lock and plan.age > float(plan.hold)
	inp.left = plan.left
	inp.right = plan.right
	if sim.state == SkaterSim.S.BAIL:
		inp.pop = sim.respawn_ready and rng.randf() < 0.05


## Everywhere: beside each edge, in the pipes and tunnels, against the walls.
func _starts() -> Array:
	var out: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var wq := session.sim.wq
	var put := func(p: Vector3, name: String) -> void:
		for dy: float in [1.2, 0.4, 2.5]:
			if wq.ray(p + Vector3.UP * dy, p - Vector3.UP * 4.0) and wq.hit_n.y > 0.5:
				var at := wq.hit_pos
				if not wq.touch_capsule(at + Vector3.UP * 0.35, at + Vector3.UP * 1.5, 0.22):
					var a := r.randf() * TAU
					out.append({"id": name, "pos": [at.x, at.y + 0.02, at.z], "dir": [sin(a), 0.0, cos(a)], "speed": [0.0, 1.5, 3.0, 5.0, 7.0][r.randi() % 5]})
					return
	var ed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://level/edges.json"))
	for e in ed:
		var n: int = e.pts.size()
		var a := Vector3(e.pts[n / 2 - 1][0], e.pts[n / 2 - 1][1], e.pts[n / 2 - 1][2])
		var b := Vector3(e.pts[n / 2][0], e.pts[n / 2][1], e.pts[n / 2][2])
		var d := (b - a).normalized()
		var side := d.cross(Vector3.UP).normalized()
		for s: float in [1.0, -1.0]:
			put.call(a.lerp(b, r.randf()) + side * s * r.randf_range(0.5, 1.6), str(e.name))
	for v in stage.meta.volumes:
		for k in 24:
			var lo: Array = v.box[0]
			var hi: Array = v.box[1]
			put.call(Vector3(r.randf_range(lo[0], hi[0]), lerpf(lo[1], hi[1], 0.45), r.randf_range(lo[2], hi[2])), v.name)
	return out


func _run() -> void:
	await process_frame
	var secs := float(_arg("--secs", "5"))
	var sh: PackedStringArray = _arg("--shard", "0/1").split("/")
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	session = Session.new()
	root.add_child(session)
	session.setup(stage, Hero.build())
	session.cam.make_current()
	if _arg("--cam", "") != "":
		# (another filmer, from a file: it must not be called FilmerCam too)
		var g := GDScript.new()
		g.source_code = FileAccess.get_file_as_string(_arg("--cam", "")).replace("class_name FilmerCam", "")
		if g.source_code == "" or g.reload() != OK:
			printerr("no such filmer: ", _arg("--cam", ""))
			quit(2)
			return
		session.cam.set_script(g)
		session.cam.set("sim", session.sim)
		session.cam.set("tube_of", stage.tube_at)
		if "room_of" in session.cam:
			session.cam.set("room_of", stage.room_at)
		print("the filmer of ", _arg("--cam", ""))
	var starts := _starts()
	var total := 0
	var hidden := 0
	var buried := 0
	var inbody := 0
	var out_head := 0
	var out_feet := 0
	var fall_n := 0
	var fall_out := 0
	var fall_hidden := 0
	var fast := 0
	var jump := 0
	var close := 0
	var worst := {}
	var runs := 0
	for k in starts.size():
		if k % int(sh[1]) != int(sh[0]):
			continue
		var st: Dictionary = starts[k]
		if _arg("--run", "") != "" and k != int(_arg("--run", "")):
			continue
		if _arg("--only", "") != "" and not String(st.id).contains(_arg("--only", "")):
			continue
		rng.seed = 100 + k
		plan = {}
		runs += 1
		session.begin(st, 9999.0)
		session.listening = false
		session.ext = _clumsy
		var prev_f := Vector3.ZERO
		var prev_p := Vector3.ZERO
		var prev_v := Vector3.ZERO
		var have := false
		var bad := 0
		for f in int(secs * 60.0):
			await process_frame
			var sim := session.sim
			var c := session.cam
			var root_t := session.anim.global_transform
			var head: Vector3 = root_t * session.anim.rig.bone_global(RiderRig.HEAD).origin
			var hips: Vector3 = root_t * session.anim.rig.bone_global(RiderRig.HIPS).origin
			var chest: Vector3 = root_t * session.anim.rig.bone_global(RiderRig.CHEST).origin
			var feet: Vector3 = session.anim.frame_pos
			var p := c.global_position
			var down: bool = session.fall.active
			if session.since_cut < 0.05:
				have = false
				continue
			total += 1
			var why := ""
			# something between the lens and both the chest and the head
			var blocked: bool = sim.wq.ray(p, chest + (p - chest).normalized() * 0.16) and sim.wq.ray(p, head + (p - head).normalized() * 0.14)
			if blocked:
				hidden += 1
				fall_hidden += int(down)
				why += " hidden"
			if sim.wq.touch(p, 0.07):
				buried += 1
				why += " buried"
			var dmin := 9.0
			for b: Vector3 in [head, hips, chest]:
				dmin = minf(dmin, b.distance_to(p))
			if dmin < 0.42:
				inbody += 1
				why += " in the body (%.2f)" % dmin
			elif dmin < 0.8:
				close += 1
			if down:
				fall_n += 1
				if not _inside(hips, 0.98):
					fall_out += 1
					why += " fallen out of the picture"
			else:
				if not _inside(head, 1.0):
					out_head += 1
					why += " head out"
				if not _inside(feet, 1.0):
					out_feet += 1
					why += " feet out"
			var b := c.global_transform.basis
			if have:
				var rate := rad_to_deg(acos(clampf(b.z.dot(prev_f), -1.0, 1.0))) * 60.0
				if rate > 260.0:
					fast += 1
					why += " turned at %.0f deg/s" % rate
				if prev_v != Vector3.ZERO and (p - prev_p - prev_v / 60.0).length() > 0.45:
					jump += 1
					why += " jumped %.2f" % (p - prev_p - prev_v / 60.0).length()
				prev_v = (p - prev_p) * 60.0
			prev_f = b.z
			prev_p = p
			have = true
			if why != "":
				bad += 1
				if _arg("--trace", "") != "":
					print("   %s run %d frame %d %s at %v lens %v:%s" % [st.id, k, f, SkaterSim.S.keys()[sim.state], feet, p, why])
		if bad > 0:
			worst["%s (run %d)" % [st.id, k]] = bad
	var pc := func(n: int) -> float:
		return 100.0 * n / maxf(total, 1)
	print("%d runs, %d pictures (%d of them down), %d cuts" % [runs, total, fall_n, session.cam.get("cuts") if session.cam.get("cuts") != null else 0])
	var keys := worst.keys()
	keys.sort_custom(func(a, b): return worst[a] > worst[b])
	for key in keys.slice(0, 14):
		print("   %4d  %s" % [worst[key], key])
	var r := {"pictures": total, "down": fall_n, "hidden": pc.call(hidden), "buried": pc.call(buried), "in_body": pc.call(inbody), "head_out": pc.call(out_head), "feet_out": pc.call(out_feet),
		"fallen_out": 100.0 * fall_out / maxf(fall_n, 1), "fallen_hidden": 100.0 * fall_hidden / maxf(fall_n, 1), "fast": pc.call(fast), "jumps_per_min": jump / maxf(total / 3600.0, 0.001), "close": pc.call(close)}
	check(r.hidden <= 0.05, "something between lens and skater in %.3f%% of pictures (0.05)" % r.hidden)
	check(r.buried <= 0.05, "lens within a hand of something in %.3f%% (0.05)" % r.buried)
	check(r.in_body <= 0.05, "lens in the body in %.3f%% (0.05)" % r.in_body)
	check(r.close <= 1.0, "lens within 80 cm of head, chest or hips in %.2f%% (1.0)" % r.close)
	check(r.head_out <= 1.0, "head out of the picture in %.2f%% (1.0)" % r.head_out)
	check(r.feet_out <= 1.0, "feet out of the picture in %.2f%% (1.0)" % r.feet_out)
	check(r.fallen_out <= 1.0, "fallen skater out of the picture in %.2f%% of fall pictures (1.0)" % r.fallen_out)
	check(r.fast <= 0.3, "picture turning faster than 260 deg/s in %.2f%% (0.3)" % r.fast)
	check(r.jumps_per_min <= 1.0, "camera jumps %.2f a minute (1)" % r.jumps_per_min)
	var js := _arg("--json", "")
	if js != "":
		var fa := FileAccess.open(js, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"result": r, "failed": fails, "worst": worst}, "  "))
		fa.close()
	print("%d failed" % fails.size())
	quit(1 if fails.size() > 0 else 0)
