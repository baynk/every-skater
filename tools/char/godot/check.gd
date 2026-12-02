extends SceneTree
# Does Godot see what we think we exported?
#   godot --headless --path work/godot_check -s res://check.gd -- OUT.json
# Compares the imported skeleton with SkeletonProfileHumanoid, lists meshes, shapes, triangles, textures, and compares
# hero_shapes.gd with the weights Python computed for the same poses.
func _initialize():
	var ok := 0
	var bad: Array[String] = []
	var chk := func(c: bool, m: String):
		if not c: bad.append(m)
		return c
	var sc: PackedScene = load("res://hero.glb")
	var root: Node = sc.instantiate()
	get_root().add_child(root); await process_frame
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var prof := SkeletonProfileHumanoid.new()
	var missing := []
	var worst := 0.0
	var worst_b := ""
	for i in prof.bone_size:
		var bn := prof.get_bone_name(i)
		var b := sk.find_bone(bn)
		if b < 0:
			missing.append(String(bn)); continue
		var want := prof.get_reference_pose(i).basis
		var p := prof.find_bone(prof.get_bone_parent(i))
		var a := sk.get_bone_global_rest(b).basis.orthonormalized()
		var ref := want
		while p >= 0:
			ref = prof.get_reference_pose(p).basis * ref
			p = prof.find_bone(prof.get_bone_parent(p))
		var ang := rad_to_deg((a.inverse() * ref.orthonormalized()).get_rotation_quaternion().get_angle())
		if ang > worst: worst = ang; worst_b = String(bn)
	chk.call(missing.is_empty(), "missing bones " + str(missing)); chk.call(worst < 1.0, "rest rotation off by %.2f at %s" % [worst, worst_b])
	var ms := []
	var tris := 0
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n
		var arr := m.mesh.surface_get_arrays(0)
		var mat: BaseMaterial3D = m.mesh.surface_get_material(0)
		var t := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		tris += t
		var shapes := []
		for k in m.mesh.get_blend_shape_count(): shapes.append(String(m.mesh.get_blend_shape_name(k)))
		ms.append({"name": m.name, "verts": (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "tris": t, "surfaces": m.mesh.get_surface_count(), "shapes": shapes,
			"albedo": mat.albedo_texture.get_size() if mat.albedo_texture else null, "normal": mat.normal_texture.get_size() if mat.normal_texture else null,
			"rough": mat.roughness_texture.get_size() if mat.roughness_texture else null, "cull": mat.cull_mode, "bones4or8": m.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS})
	chk.call(tris < 45000, "tris %d" % tris)
	var hs = load("res://hero_shapes.gd").new()
	hs.setup(root)
	var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://poses.json"))
	var dmax := 0.0
	for nm in poses:
		for b in poses[nm]["bones"]:
			var i := sk.find_bone(b)
			if i < 0: continue
			var e: Dictionary = poses[nm]["bones"][b]
			sk.set_bone_pose_position(i, Vector3(e.p[0], e.p[1], e.p[2])); sk.set_bone_pose_rotation(i, Quaternion(e.q[0], e.q[1], e.q[2], e.q[3]))
		sk.force_update_all_bone_transforms(); await process_frame
		var w: Dictionary = hs.weights()
		for k in w:
			var df := absf(w[k] - poses[nm]["weights"][k]); dmax = maxf(dmax, df)
			if df > .02: print("differs ", nm, " ", k, " engine ", w[k], " python ", poses[nm]["weights"][k])
	chk.call(dmax < 0.02, "shape weights differ from Python by %.3f" % dmax)
	var out := {"bones": sk.get_bone_count(), "missing_profile_bones": missing, "worst_rest_angle_deg": snappedf(worst, .001), "worst_bone": worst_b, "meshes": ms, "tris": tris, "driver_max_diff": snappedf(dmax, .0001), "failed": bad}
	print(JSON.stringify(out, "  "))
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		var f := FileAccess.open(a[0], FileAccess.WRITE); f.store_string(JSON.stringify(out, "  ")); f.close()
	quit(1 if bad.size() else 0)
