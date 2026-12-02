extends "res://tests/cloth_audit.gd"
## Pictures of the head in a play (needs a window):
##   godot --fixed-fps 60 --path game --resolution 800x800 -s res://tests/face_shots.gd -- --part moves --only NAME --shots ABS_DIR --at "play:frame,frame"
##      [--dist 1.5] [--from 0,40,90] [--tall 0.36] [--aim 0,0.07,0.04] [--set "BlinkLeft=1,JawOpen=0.4"]
## Each picture looks at the head from `--from` degrees round it, 0 = into the face; `--tall` is how many metres of it fill the picture.

var froms := [0.0]
var tall := 0.36
var aim := Vector3(0, 0.07, 0.04)        # what is looked at, from the head's joint, in the head's own axes
var sets := {}
var sheet: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--from":
				froms = Array(a[i + 1].split(",")).map(func(z: String) -> float: return float(z))
			"--tall":
				tall = float(a[i + 1])
			"--aim":
				var z := a[i + 1].split(",")
				aim = Vector3(float(z[0]), float(z[1]), float(z[2]))
			"--set":                        # several sets with ; between them make several pictures
				for one: String in a[i + 1].split(";", false):
					var d := {}
					for e: String in one.split(",", false):
						d[e.get_slice("=", 0)] = float(e.get_slice("=", 1))
					sheet.append(d)
	super._initialize()


func _shoot(sk: Skeleton3D, nm: String, f: int) -> void:
	if shots_dir == "" or not (f in (shots.get(nm, []) as Array)):
		return
	if cam == null:
		shots["_"] = [0]
		await super._shoot(sk, "_", 0)
	var hi := sk.find_bone("Head")
	var q := (sk.global_transform.basis * sk.get_bone_global_pose(hi).basis).orthonormalized() * sk.get_bone_global_rest(hi).basis.orthonormalized().inverse()
	var at := sk.global_transform * sk.get_bone_global_pose(hi).origin + q * aim
	cam.fov = rad_to_deg(2.0 * atan(tall * 0.5 / shot_dist))
	for k in maxi(froms.size(), sheet.size()):
		var fr: float = froms[k % froms.size()]
		if not sheet.is_empty():
			sets = sheet[k]
		for n: String in ["HeadMesh", "LashMesh"]:
			var mi := sk.get_node_or_null(n) as MeshInstance3D
			if mi == null:
				continue
			for b in mi.mesh.get_blend_shape_count():
				if not sets.is_empty():
					mi.set_blend_shape_value(b, sets.get(String(mi.mesh.get_blend_shape_name(b)), 0.0))
		cam.global_position = at + (q * Vector3(0, 0, 1)).rotated(q * Vector3.UP, deg_to_rad(fr)).normalized() * shot_dist
		cam.look_at(at, q * Vector3.UP)
		await process_frame
		await process_frame
		RenderingServer.force_draw(true, 1.0 / 60.0)
		DirAccess.make_dir_recursive_absolute(shots_dir)
		root.get_texture().get_image().save_jpg("%s/%s_%03d_%02d_%03d.jpg" % [shots_dir, nm.replace(" ", "_").replace("(", "").replace(")", ""), f, k, int(fr) + (360 if fr < 0.0 else 0)], 0.94)
