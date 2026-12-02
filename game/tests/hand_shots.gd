extends "res://tests/cloth_audit.gd"
## Pictures of the hands in a play (needs a window):
##   godot --fixed-fps 60 --path game --resolution 700x700 -s res://tests/hand_shots.gd -- --part moves --only NAME --shots ABS_DIR --at "play:frame,frame" [--dist 0.45] [--hand Left|Right] [--from 0,90,180]
## Each picture looks at the hand from `--from` degrees round the forearm, 0 = on the back of the hand.

var hand := "Left"
var froms := [0.0, 90.0, 180.0]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		if a[i] == "--hand":
			hand = a[i + 1]
		if a[i] == "--from":
			froms = Array(a[i + 1].split(",")).map(func(z: String) -> float: return float(z))
	super._initialize()


func _shoot(sk: Skeleton3D, nm: String, f: int) -> void:
	if shots_dir == "" or not (f in (shots.get(nm, []) as Array)):
		return
	if cam == null:
		shots["_"] = [0]
		await super._shoot(sk, "_", 0)
	for s: String in hand.split(","):
		var hi := sk.find_bone(s + "Hand")
		var lo := sk.find_bone(s + "LowerArm")
		var at := sk.global_transform * (sk.get_bone_global_pose(sk.find_bone(s + "MiddleProximal")).origin)
		var el := sk.global_transform * sk.get_bone_global_pose(lo).origin
		var q := (sk.global_transform.basis * sk.get_bone_global_pose(hi).basis).orthonormalized() * sk.get_bone_global_rest(hi).basis.orthonormalized().inverse()
		var fore := (at - el).normalized()
		for fr: float in froms:
			cam.global_position = at + (q * Vector3.UP).rotated(fore, deg_to_rad(fr)).normalized() * (shot_dist if shot_dist < 1.5 else 0.45)
			var up := -fore if absf((-fore).dot((at - cam.global_position).normalized())) < 0.95 else Vector3.UP
			cam.look_at(at, up)
			await process_frame
			await process_frame
			RenderingServer.force_draw(true, 1.0 / 60.0)
			DirAccess.make_dir_recursive_absolute(shots_dir)
			root.get_texture().get_image().save_jpg("%s/%s_%03d_%s_%03d.jpg" % [shots_dir, nm.replace(" ", "_").replace("(", "").replace(")", ""), f, s, int(fr)], 0.92)
