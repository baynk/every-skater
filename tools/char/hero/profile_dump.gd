extends SceneTree
# Print Godot's humanoid reference skeleton as JSON: godot --headless -s tools/char/hero/profile_dump.gd -- OUT.json
func _init():
	var p := SkeletonProfileHumanoid.new()
	var out := {}
	for i in p.bone_size:
		var t: Transform3D = p.get_reference_pose(i)
		var b := t.basis
		out[p.get_bone_name(i)] = {"parent": p.get_bone_parent(i), "o": [t.origin.x, t.origin.y, t.origin.z],
			"x": [b.x.x, b.x.y, b.x.z], "y": [b.y.x, b.y.y, b.y.z], "z": [b.z.x, b.z.y, b.z.z], "tail": p.get_bone_tail(i)}
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	quit()
