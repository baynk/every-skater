extends SceneTree
## Plays tapes in the game itself (its Session, its rider, its camera), picture by picture, and tells whether it is the run it says
## it is, and what the camera made of it.
##   godot --headless --fixed-fps 60 --path SNAP -s res://tests/director/film_check.gd -- --tapes A.json,B.json --out ABS.jsonl [--fps 60] [--camera 1]
## (--fixed-fps and --fps have to say the same.) One line of --out a tape: {tape, fps, total, said, same, end, end_same, falls, stumbles,
##   over, cuts: [t], hidden: [[t, pictures]], quick: [[t, degrees]], steps: [[t, m]], out: [[t, pictures]], close: [[t, pictures]],
##   way: what he was at every tenth of a second, as a sum (md5 of all the places, to the last bit: the same at every rate, and in guard_tape.gd),
##   crop: [[t, pictures]] (outside the rectangle the judges cut out), ahead: [[t, pictures]], near: [t]}
## The measures are those of tests/camera_lines.gd.

const ASPECT := 16.0 / 9.0

var opt := {"tapes": "", "out": "", "fps": "60", "camera": "1"}
var session: Session
var stage: LevelStage


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i + 1 < a.size():
		opt[a[i].trim_prefix("--")] = a[i + 1]
		i += 2
	_run.call_deferred()


func _ndc(p: Vector3) -> Vector3:
	var c := session.cam
	var l := c.global_transform.affine_inverse() * p
	var z := -l.z
	if z < 0.05:
		return Vector3(9, 9, z)
	var t := tan(deg_to_rad(c.fov) * 0.5)
	return Vector3(l.x / (z * t * ASPECT), l.y / (z * t), z)


func _run() -> void:
	await process_frame
	stage = LevelStage.new()
	root.add_child(stage)
	await stage.build()
	for p in String(opt.tapes).split(",", false):
		# a session of its own for every tape, as a game that has just been started (LineScore.start() keeps its clock and trail:
		# a second run of one session pays a little differently, Nov 26)
		if session != null:
			root.remove_child(session)
			session.free()
		session = Session.new()
		root.add_child(session)
		session.setup(stage, Hero.build())
		session.cam.make_current()
		await process_frame
		var r: Dictionary = await _one(p)
		print("%s at %s: %d (said %d)%s, ends %s%s, %d falls, %d stumbles, %s; cuts %d, hidden %s, quick %s, out %s, close %s, crop %s, ahead %s, near %s" % [String(p).get_file(), opt.fps, r.total, r.said, "" if r.same else " NOT THE SAME", r.end, "" if r.end_same else " NOT THERE", r.falls, r.stumbles, "over" if r.over else "NOT OVER", r.cuts.size(), r.hidden, r.quick.slice(0, 6), r.out.slice(0, 6), r.close, r.crop, r.ahead, r.near])
		if opt.out != "":
			var f := FileAccess.open(opt.out, FileAccess.READ_WRITE) if FileAccess.file_exists(opt.out) else FileAccess.open(opt.out, FileAccess.WRITE)
			f.seek_end()
			f.store_line(JSON.stringify(r))
			f.close()
	quit(0)


func _one(path: String) -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var fps := int(opt.fps)
	var r := {"tape": path.get_file(), "fps": fps, "said": int(d.total), "cuts": [], "hidden": [], "quick": [], "steps": [], "out": [], "close": [], "crop": [], "ahead": [], "near": []}
	var falls := [0]
	var stumbles := [0]
	var on := func(e: Dictionary) -> void:
		if e.e == "bail":
			falls[0] += 1
		elif e.e == "stumble":
			stumbles[0] += 1
	session.happened.connect(on)
	session.ext = Callable()
	session.begin(d.at, float(d.seconds))
	session.listening = false
	# (a tape with a fall in it says when he was up again)
	if d.get("downs") is Array:
		session.call("play", Marshalls.base64_to_raw(d.tape), d.downs)
	else:
		session.playing = Marshalls.base64_to_raw(d.tape)
	var n_ticks: int = session.playing.size() / 3
	var c := session.cam
	var cuts0 := c.cuts
	var have := false
	var p0 := Vector3.ZERO
	var f0 := Vector3.ZERO
	var hidden := 0
	var out := 0
	var close := 0
	var crop := 0
	var ahead := 0
	var heads: Array = []
	var landed := 0
	var was_air := false
	var frames := int(n_ticks / 120.0 * fps) + 2
	var cam: bool = opt.camera == "1" and fps == 60
	var way := PackedVector3Array()
	for f in frames:
		await process_frame
		if session.ticks % 12 == 0 and session.ticks <= n_ticks and session.ticks / 12 > way.size():
			way.append(session.sim.pos)
		var sim := session.sim
		if not cam:
			continue
		var t := snappedf(f / 60.0, 0.01)
		if sim.state == SkaterSim.S.BAIL or session.since_cut < 0.05:
			have = false
			continue
		var eye := c.global_position
		var fw := -c.global_transform.basis.z
		if have:
			if c.cuts != cuts0:
				cuts0 = c.cuts
				r.cuts.append(t)
			else:
				var an := rad_to_deg(fw.angle_to(f0))
				if an > 5.0:
					r.quick.append([t, snappedf(an, 0.1)])
				if eye.distance_to(p0) > 0.25:
					r.steps.append([t, snappedf(eye.distance_to(p0), 0.01)])
		have = true
		p0 = eye
		f0 = fw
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
		elif hidden > 0:
			if hidden > 2:
				r.hidden.append([snappedf(t - hidden / 60.0, 0.01), hidden])
			hidden = 0
		var hd := _ndc(rt * session.anim.rig.bone_global(RiderRig.HEAD).origin)
		var ft := _ndc(session.anim.frame_pos)
		if not (hd.z > 0.05 and absf(hd.x) <= 0.98 and absf(hd.y) <= 0.98 and ft.z > 0.05 and absf(ft.x) <= 0.98 and absf(ft.y) <= 0.98):
			out += 1
		elif out > 0:
			if out > 2:
				r.out.append([snappedf(t - out / 60.0, 0.01), out])
			out = 0
		var chest := eye.distance_to(rt * session.anim.rig.bone_global(RiderRig.CHEST).origin)
		if chest < 1.5:
			close += 1
		elif close > 0:
			if close > 3:
				r.close.append([snappedf(t - close / 60.0, 0.01), close])
			close = 0
		var cr := _ndc(rt * session.anim.rig.bone_global(RiderRig.HEAD).origin + session.anim.frame_basis.y * 0.17)
		if cr.y > 1.0 - 2.0 * 0.17 or ft.y < 1.0 - 2.0 * 0.80 or absf(cr.x) > 0.6 or absf(ft.x) > 0.6:
			crop += 1
		elif crop > 0:
			if crop > 3:
				r.crop.append([snappedf(t - crop / 60.0, 0.01), crop])
			crop = 0
		# what is ahead of his nose
		var flat := Vector3(sim.vel.x, 0, sim.vel.z)
		if was_air and sim.state != SkaterSim.S.AIR:
			landed = 0
		was_air = sim.state == SkaterSim.S.AIR
		landed += 1
		heads.append(atan2(flat.x, flat.z) if flat.length() > 0.5 else 99.0)
		if heads.size() > 31:
			heads.pop_front()
		var not_seen := false
		if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.9 and flat.length() > 2.5 and landed >= 30 and heads.size() == 31:
			var turned := 0.0
			for h: float in heads:
				turned = maxf(turned, absf(wrapf(h - float(heads[30]), -PI, PI)) if h < 9.0 else PI)
			if turned < deg_to_rad(25.0):
				var q := _ndc(sim.pos + flat.normalized() * 4.35 + Vector3.UP * 0.1)
				not_seen = not (q.z > 0.1 and absf(q.x) <= 1.0 and absf(q.y) <= 1.0)
		if not_seen:
			ahead += 1
		elif ahead > 0:
			if ahead > 3:
				r.ahead.append([snappedf(t - ahead / 60.0, 0.01), ahead])
			ahead = 0
		if f % 6 == 0:
			var hits := 0
			var tn := tan(deg_to_rad(c.fov) * 0.5)
			for iy in 7:
				for ix in 12:
					var dd := (c.global_transform.basis * Vector3(((ix + 0.5) / 6.0 - 1.0) * tn * ASPECT, (1.0 - (iy + 0.5) / 3.5) * tn, -1.0)).normalized()
					if sim.wq.ray(eye, eye + dd * 1.1) and not (sim.wq.hit_n.y > 0.6 and sim.wq.hit_pos.y < session.anim.frame_pos.y + 0.2):
						hits += 1
			if hits > 8:
				r.near.append(t)
	session.happened.disconnect(on)
	var pos := session.sim.pos
	r.total = session.score.total
	r.same = r.total == r.said
	r.end = [snappedf(pos.x, 0.001), snappedf(pos.y, 0.001), snappedf(pos.z, 0.001)]
	r.end_same = not d.has("end") or pos.distance_to(Vector3(d.end[0], d.end[1], d.end[2])) < 0.5
	r.ticks = session.ticks
	r.way = Marshalls.raw_to_base64(way.to_byte_array()).md5_text()
	r.ways = way.size()
	r.falls = falls[0]
	r.stumbles = stumbles[0]
	r.over = session.score.over
	return r
