extends SceneTree
# Does a retargeted clip land on the hero's skeleton in Godot?
#   godot --headless --path work/godot_check -s res://clip_check.gd -- clip.glb expected.json
# Plays the clip's tracks on the hero's own Skeleton3D by bone name and compares joint positions with Python's.
func _initialize():
	var a := OS.get_cmdline_user_args()
	var hero: Node = (load("res://hero.glb") as PackedScene).instantiate(); get_root().add_child(hero)
	var clip: Node = (load("res://" + a[0]) as PackedScene).instantiate()
	await process_frame
	var sk: Skeleton3D = hero.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = clip.find_children("*", "AnimationPlayer", true, false)[0]
	var an: Animation = ap.get_animation(ap.get_animation_list()[0])
	var exp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://" + a[1]))
	var unknown := []
	var worst := 0.0
	for k in range(exp["t"].size()):
		for t in an.get_track_count():
			var bn := String(an.track_get_path(t).get_concatenated_subnames()); var b := sk.find_bone(bn)
			if b < 0:
				if not unknown.has(bn): unknown.append(bn)
				continue
			if an.track_get_type(t) == Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(b, an.rotation_track_interpolate(t, exp["t"][k]))
			elif an.track_get_type(t) == Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(b, an.position_track_interpolate(t, exp["t"][k]))
		await process_frame
		for bn in exp["x"]:
			var e = exp["x"][bn][k]
			worst = maxf(worst, sk.get_bone_global_pose(sk.find_bone(bn)).origin.distance_to(Vector3(e[0], e[1], e[2])))
	print("clip ", a[0], " length ", snappedf(an.length, .01), " s, tracks ", an.get_track_count(), ", tracks with no bone ", unknown, ", worst joint error mm ", snappedf(worst * 1000.0, .01))
	quit(1 if worst > .005 or unknown.size() > 0 else 0)
