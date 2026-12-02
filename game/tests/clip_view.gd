extends SceneTree
## Tracked clips on the rider, several moments side by side, from the toe side and from ahead.
## godot --path game -s res://tests/clip_view.gd -- --clip ollie_a --out /abs.png [--n 10] [--from 0] [--to 1.5] [--pose name]

func _initialize() -> void:
	_run()


func _run() -> void:
	var opt := {}
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		opt[a[i].trim_prefix("--")] = a[i + 1]
	var clips := MotionClip.load_all()
	var c: MotionClip = clips[opt.get("clip", "ollie_a")]
	var n := int(opt.get("n", "10"))
	var t0 := float(opt.get("from", "0"))
	var t1 := float(opt.get("to", str(c.length())))
	root.size = Vector2i(200 * n, 640)
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.17, 0.18)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.environment.ambient_light_energy = 0.5
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 60, 0)
	sun.light_energy = 1.1
	w.add_child(sun)
	await process_frame
	for row in 2:
		for k in n:
			var t := lerpf(t0, t1, k / maxf(n - 1.0, 1.0))
			_body(w, c, t, Vector3(0 if row == 0 else 400, 0, -1.3 * k), row)
	var views := []
	for row in 2:
		var vp := SubViewport.new()
		vp.size = Vector2i(200 * n, 320)
		vp.own_world_3d = false
		vp.world_3d = root.world_3d
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var cam := Camera3D.new()
		vp.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 320.0 / 200.0 * 1.3
		cam.far = 30.0
		if row == 0:
			cam.position = Vector3(8, 0.85, -1.3 * (n - 1) * 0.5)
			cam.look_at(Vector3(0, 0.85, -1.3 * (n - 1) * 0.5))
		else:
			cam.position = Vector3(408, 0.85, -1.3 * (n - 1) * 0.5)
			cam.look_at(Vector3(400, 0.85, -1.3 * (n - 1) * 0.5))
		views.append(vp)
	for i in 6:
		await process_frame
	var img := Image.create(200 * n, 640, false, Image.FORMAT_RGB8)
	for row in 2:
		var im: Image = views[row].get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		img.blit_rect(im, Rect2i(0, 0, 200 * n, 320), Vector2i(0, 320 * row))
	img.save_png(opt.get("out", "/tmp/clip.png"))
	print("saved ", opt.get("out"))
	quit()


func _body(w: Node3D, c: MotionClip, t: float, at: Vector3, row: int) -> void:
	var holder := Node3D.new()
	w.add_child(holder)
	var sk := Hero.build()
	holder.add_child(sk)
	var rig := RiderRig.new()
	holder.add_child(rig)
	rig.bind(sk)
	var deck := Board.DECK_TOP
	var bd := c.board_at(t)
	var b := Board.new()
	holder.add_child(b)
	b.build()
	var basis := Basis(Vector3.UP, deg_to_rad(bd[1])) * Basis(Vector3.RIGHT, deg_to_rad(bd[0])) * Basis(Vector3.BACK, deg_to_rad(bd[2] + bd[4]))
	var piv := Vector3(0, deck - 0.01, 0)
	b.transform = Transform3D(basis, piv - basis * piv)
	var p := Pose.new()
	var feet := [c.foot_at(0, t), c.foot_at(1, t)]
	for i in 2:
		p.foot[i] = Vector3(feet[i][0], 0, feet[i][2])
	c.sample(t, p, rig, deck)
	var fp := [Vector3.ZERO, Vector3.ZERO]
	var fq := [Quaternion.IDENTITY, Quaternion.IDENTITY]
	var kd := [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		fp[i] = Vector3(feet[i][0], deck + maxf(feet[i][1], -0.12), feet[i][2])
		fq[i] = Quaternion(Vector3.UP, deg_to_rad(90.0 + feet[i][3])) * Quaternion(Vector3.RIGHT, deg_to_rad(-feet[i][4] - 8.0))
		var toe: Vector3 = fq[i] * Vector3.BACK
		var hf := p.q_hips * Vector3.BACK
		kd[i] = (toe * 0.75 + hf * 0.45 + Vector3(0, 0.15, 0)).normalized()
	rig.solve(p.hips, p.q_hips, p.q_chest, p.q_head, p.ua, p.la, fp, fq, kd)
	# row 0: from the toe side with travel to the right; row 1: from ahead
	var h := bd[3]
	holder.transform = Transform3D(Basis(Vector3.UP, 0.0 if row == 0 else -PI * 0.5), at + Vector3(0, h, 0))
	var slab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.02, 1.2)
	slab.mesh = bm
	slab.position = at + Vector3(0, -0.01, 0)
	w.add_child(slab)
