extends "res://tests/keys_again.gd"
## Somebody's whole play, again from the keys he pressed, in the game itself with its pages (keys_again.gd), and what its camera made of it: how much of him is hidden in every picture of a
## run or a practice, and (--rec ABSDIR) everything that the filmer was told, as cam_rec.gd writes it (cam_lost.gd plays it through other filmers).
##   godot --headless --fixed-fps 60 --path game -s res://tests/cam_app.gd -- --replay=KEYS.json --nosave --state --out=ABS.jsonl [--was=log.json] [--until=N] [--name=critic] [--rec=ABSDIR] [--trace=FROM-TO]
## One line of --out a picture: [frame, mode, state, share in hundredths, x, y, z, eye x, y, z, yaw, falls, since the cut, what hides him].

const Hide := preload("res://tests/cam_hide.gd")
const Rec := preload("res://tests/cam_rec.gd")


func _run() -> void:
	await process_frame
	drive = root.get_node_or_null("Drive")
	main = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	if opt("was") != "": was = JSON.parse_string(FileAccess.get_file_as_string(opt("was"))).events
	_keys()
	var end := mini(int(drive.replay_end), int(opt("until", "999999999")))
	var seen := 0
	var hide: RefCounted = null
	var of: Session = null
	var out := FileAccess.open(opt("out"), FileAccess.WRITE)
	var rows: Array = []
	var told := {}
	var since := 99.0
	var tr := opt("trace")
	var part := 0
	while int(drive.frame) < end - 2:
		await process_frame
		var s: Session = main.session
		if s == null or s.sim == null: continue
		if of != s:
			of = s
			hide = Hide.new()
			hide.setup(s.sim.wq, s.stage.meta)
		var log: Array = main.event_log
		while seen < log.size():
			if log[seen].e == "respawn" and not was.is_empty(): _put(s, log[seen])
			seen += 1
		if not main.mode in ["run", "practice"]:
			if rows.size() > 60: _keep(rows, part)
			if not rows.is_empty(): part += 1
			rows = []
			told = {}
			continue
		var an := s.anim
		var bt := an.board.global_transform
		var b := func(i: int) -> Vector3: return an.global_transform * an.rig.bone_global(i).origin
		var pts := PackedVector3Array([b.call(RiderRig.HEAD), b.call(RiderRig.CHEST), b.call(RiderRig.HIPS), b.call(RiderRig.LH), b.call(RiderRig.RH), b.call(RiderRig.LLL),
			b.call(RiderRig.RLL), b.call(RiderRig.LF), b.call(RiderRig.RF), bt * Vector3(0, 0.08, -0.38), bt * Vector3(0, 0.08, 0.38), an.frame_pos, an.frame_basis.y, s.sim.body_vel()])
		var c := s.cam
		var sh: float = hide.share(c.global_transform, c.fov, pts)
		out.store_line(JSON.stringify([int(drive.frame), main.mode, s.sim.state, int(round(sh * 100.0)), snappedf(s.sim.pos.x, 0.01), snappedf(s.sim.pos.y, 0.01), snappedf(s.sim.pos.z, 0.01), snappedf(c.eye.x, 0.01), snappedf(c.eye.y, 0.01), snappedf(c.eye.z, 0.01),
			snappedf(rad_to_deg(c.yaw), 0.1), int(s.fall.active), snappedf(s.since_cut, 0.01), hide.what]))
		if tr != "" and int(drive.frame) >= int(tr.get_slice("-", 0)) and int(drive.frame) <= int(tr.get_slice("-", 1)):
			print("%d st %d share %.2f %s near %.2f pos %s v %s in %s eye %s yaw %.0f goal %.0f way %d best %.2f/%.2f reach %.2f d %.2f tight %.2f blind %.2f stick %.1f rides %.2f" % [drive.frame, s.sim.state, sh, hide.what, hide.near, s.sim.pos.snappedf(0.01), s.sim.vel.snappedf(0.1), Vector2(s.inp.x, s.inp.y), c.eye.snappedf(0.01), rad_to_deg(c.yaw), rad_to_deg(c.goal_yaw), c.way, c.FAN[c._best % c.FAN.size()], c.UPS[c._best / c.FAN.size()], c.reach, c.d_now, c._tight, c.blind, c.stick, c.rides])
		if opt("rec") != "":
			var row := {}
			for k: String in Rec.FIELDS:
				var v: Variant = s.sim.get(k)
				if not told.has(k) or told[k] != v:
					row[k] = v
					told[k] = v
			row["pts"] = pts
			row["legs"] = s.sim.legs_at(Engine.get_physics_interpolation_fraction())
			row["in"] = Vector2(s.inp.x, s.inp.y)
			row["tube"] = s.stage.tube_at(s.sim.pos)
			if s.fall.active: row["fall"] = s.fall.focus(Engine.get_physics_interpolation_fraction())
			if s.since_cut < since or rows.is_empty(): row["snap"] = true
			since = s.since_cut
			row["cam"] = c.global_transform
			row["fov"] = c.fov
			row["frame"] = int(drive.frame)
			rows.append(row)
	if rows.size() > 60: _keep(rows, part)
	out.close()
	print("done at %d" % drive.frame)
	quit(0)


func _keep(rows: Array, part: int) -> void:
	if opt("rec") == "": return
	DirAccess.make_dir_recursive_absolute(opt("rec"))
	var fa := FileAccess.open(opt("rec").path_join("%s_app_%02d_f%d.cam" % [opt("name", "critic"), part, rows[0].frame]), FileAccess.WRITE)
	var b := var_to_bytes(rows)
	fa.store_64(b.size())
	fa.store_buffer(b.compress(FileAccess.COMPRESSION_DEFLATE))
	fa.close()
