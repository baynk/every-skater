extends Node3D
var sk: Skeleton3D
var hs: Node
var poses: Dictionary
var cam: Camera3D

func _ready() -> void:
	var we := WorldEnvironment.new(); var env := Environment.new(); var sky := Sky.new(); var pm := PanoramaSkyMaterial.new()
	var img := Image.load_from_file(OS.get_cmdline_user_args()[0])
	pm.panorama = ImageTexture.create_from_image(img); sky.sky_material = pm; sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_sky_contribution = 1.0; env.sky_rotation = Vector3(0, deg_to_rad(120), 0)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.15; env.ssao_enabled = true; env.ssao_radius = .5; env.ssao_intensity = 2.0; env.ssil_enabled = false
	we.environment = env; add_child(we)
	var l := DirectionalLight3D.new(); l.light_energy = 2.0; l.light_color = Color(1, .9, .76); l.shadow_enabled = true; l.light_angular_distance = .5; l.directional_shadow_max_distance = 12
	l.rotation = Vector3(deg_to_rad(-26), deg_to_rad(28), 0); add_child(l)
	var g := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(60, 60); g.mesh = pl; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(.42, .41, .40); gm.roughness = .9; g.material_override = gm; add_child(g)
	var root: Node = (load("res://hero.glb") as PackedScene).instantiate(); add_child(root)
	sk = root.find_children("*", "Skeleton3D", true, false)[0]
	hs = load("res://hero_shapes.gd").new(); root.add_child(hs); hs.setup(root)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var m: BaseMaterial3D = (n as MeshInstance3D).mesh.surface_get_material(0)
		m.ao_enabled = true
		if n.name in ["HeadMesh", "ArmsMesh"]:
			m.subsurf_scatter_enabled = true; m.subsurf_scatter_strength = .22; m.subsurf_scatter_skin_mode = true
	poses = JSON.parse_string(FileAccess.get_file_as_string("res://poses.json"))
	cam = Camera3D.new(); cam.fov = 26; cam.keep_aspect = Camera3D.KEEP_HEIGHT; add_child(cam); cam.current = true
	get_viewport().mesh_lod_threshold = 0.0
	DirAccess.make_dir_recursive_absolute("res://shots")
	for nm in ["rest", "idle", "stance", "crouch", "armsup"]:
		for b in poses[nm]["bones"]:
			var i := sk.find_bone(b)
			if i >= 0:
				var e: Dictionary = poses[nm]["bones"][b]
				sk.set_bone_pose_position(i, Vector3(e.p[0], e.p[1], e.p[2])); sk.set_bone_pose_rotation(i, Quaternion(e.q[0], e.q[1], e.q[2], e.q[3]))
		sk.force_update_all_bone_transforms(); hs.update()
		var hip := sk.get_bone_global_pose(sk.find_bone("Hips")).origin; var head := sk.get_bone_global_pose(sk.find_bone("Head")).origin
		var zc := (head.y + .22) / 2
		for v in ["f", "b", "c", "u"]:
			match v:
				"f": look(Vector3(hip.x, zc, hip.z), 4.6, 35, 1.35)
				"b": look(Vector3(hip.x, zc, hip.z), 4.6, 145, 1.45)
				"c": look(Vector3(head.x, head.y + .04, head.z + .03), 1.15, 28, head.y + .06)
				"u": look(Vector3(hip.x, head.y - .28, hip.z + .02), 2.0, 32, head.y - .1)
			for k in 6: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://shots/%s_%s.png" % [nm, v])
	get_tree().quit()

func look(t: Vector3, d: float, az: float, h: float) -> void:
	var a := deg_to_rad(az)
	cam.position = Vector3(t.x + d * sin(a), h, t.z + d * cos(a)); cam.look_at(t)
