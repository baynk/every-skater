extends SceneTree
## The skater, close, in the place as it is played in (its light, its air): head, trunk and feet from four sides. Needs a window:
##   godot --fixed-fps 60 --audio-driver Dummy --path game --resolution 640x360 -s res://tests/dressed_shots.gd -- --out ABS_DIR [--spawns 0,1,2] [--frames 50]
##       [--at "x,y,z,degrees,speed;..."] [--what head,eyes,trunk,feet,board] [--times 1 --step 30] [--from 20,110,200,290] [--size 460]
## or moments of a tape (a saved run), a row for each, from those sides:  --tape ABS.json --moments 144,150 [--dist 2.0] [--look 0.1] [--name x]

var out_dir := ""
var spawns := [0, 1, 2, 3]
var frames := 50
var at := ""
var what := ["head", "trunk", "feet"]
var from := [20.0, 110.0, 200.0, 290.0]
var side := 460
var times := 1
var step := 30
var tape := ""
var moments: Array = []
var dist_t := 2.0
var look_t := 0.1
var name_t := "tape"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--out":
				out_dir = a[i + 1]
			"--spawns":
				spawns = Array(a[i + 1].split(",")).map(func(z: String) -> int: return int(z))
			"--frames":
				frames = int(a[i + 1])
			"--at":
				at = a[i + 1]
			"--what":
				what = Array(a[i + 1].split(","))
			"--from":
				from = Array(a[i + 1].split(",")).map(func(z: String) -> float: return float(z))
			"--size":
				side = int(a[i + 1])
			"--times":
				times = int(a[i + 1])
			"--step":
				step = int(a[i + 1])
			"--tape":
				tape = a[i + 1]
			"--moments":
				moments = Array(a[i + 1].split(",")).map(func(z: String) -> int: return int(z))
			"--dist":
				dist_t = float(a[i + 1])
			"--look":
				look_t = float(a[i + 1])
			"--name":
				name_t = a[i + 1]
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var st := LevelStage.new()
	root.add_child(st)
	await st.build()
	var s := Session.new()
	root.add_child(s)
	s.setup(st, Hero.build())
	DirAccess.make_dir_recursive_absolute(out_dir)
	var vps: Array[SubViewport] = []
	for i in from.size():
		var v := SubViewport.new()
		v.size = Vector2i(side, side)
		v.msaa_3d = Viewport.MSAA_4X
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.positional_shadow_atlas_size = 0
		root.add_child(v)
		v.world_3d = root.world_3d
		var c := Camera3D.new()
		c.near = 0.05
		v.add_child(c)
		c.make_current()
		vps.append(v)
	if tape != "":
		await _moments(s, vps)
		quit(0)
		return
	var list: Array = []
	if at == "":
		for k: int in spawns:
			var sp: Dictionary = st.meta.spawns[k % st.meta.spawns.size()]
			list.append(["spawn%d" % k, {"pos": sp.pos, "dir": sp.dir, "speed": 4.0, "seed": 1}])
	else:
		for e in at.split(";", false):
			var p := Array(e.split(",")).map(func(z: String) -> float: return float(z))
			var d := deg_to_rad(p[3])
			list.append(["at_%.0f_%.0f" % [p[0], p[2]], {"pos": [p[0], p[1], p[2]], "dir": [sin(d), 0.0, -cos(d)], "speed": p[4], "seed": 1}])
	for e: Array in list:
		s.ext = func(_inp: SimInput, _dt: float) -> void: pass
		s.begin(e[1], 1.0e7)
		for f in frames:
			await process_frame
		var sk := s.anim.skel
		var sheet := Image.create(side * from.size(), side * what.size() * times, false, Image.FORMAT_RGB8)
		for row in what.size() * times:
			var r := row % what.size()
			if row > 0 and r == 0:
				for f in step:
					await process_frame
			var gx := sk.global_transform
			var bone := func(b: String) -> Vector3: return gx * sk.get_bone_global_pose(sk.find_bone(b)).origin
			var p: Vector3 = bone.call("Head") + Vector3(0, 0.07, 0)
			var dist := 1.0
			var over := 0.05
			match what[r]:
				"trunk":
					p = bone.call("Hips") + Vector3(0, 0.2, 0)
					dist = 1.9
					over = 0.2
				"feet":
					p = (bone.call("LeftFoot") + bone.call("RightFoot")) * 0.5 + Vector3(0, -0.02, 0)
					dist = 1.1
					over = 0.35
				"board":
					p = (bone.call("LeftFoot") + bone.call("RightFoot")) * 0.5 + Vector3(0, -0.10, 0)
					dist = 1.0
					over = 0.04
			var fw := sk.global_basis.z
			fw.y = 0.0
			fw = fw.normalized() if fw.length() > 0.2 else Vector3.BACK
			if what[r] == "eyes":
				p = bone.call("Head") + Vector3(0, 0.065, 0)
				dist = 1.0
				over = 0.0
			if what[r] in ["head", "eyes"]:
				var hq := gx.basis.orthonormalized() * (sk.get_bone_global_pose(sk.find_bone("Head")).basis.orthonormalized() * sk.get_bone_global_rest(sk.find_bone("Head")).basis.orthonormalized().inverse())
				fw = hq * Vector3.BACK
				if what[r] == "eyes":
					p = bone.call("Head") + hq * Vector3(0, 0.075, 0.09)
				fw.y = 0.0
				fw = fw.normalized()
			for i in from.size():
				var c: Camera3D = vps[i].get_camera_3d()
				c.fov = 26.0 if what[r] == "head" else 8.0 if what[r] == "eyes" else 34.0
				c.global_position = p + fw.rotated(Vector3.UP, deg_to_rad(float(from[i]))) * dist + Vector3(0, over, 0)
				c.look_at(p)
				vps[i].render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			for i in from.size():
				var im := vps[i].get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, side, side), Vector2i(i * side, row * side))
		sheet.save_jpg("%s/%s.jpg" % [out_dir, e[0]], 0.92)
		print("made ", e[0], " at ", s.sim.pos)
	quit(0)


## The run goes on while the pictures are taken: one frame is drawn for each moment, from all sides at once.
func _moments(s: Session, vps: Array[SubViewport]) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(tape))
	s.ext = Callable()
	s.begin(d.at, float(d.seconds))
	s.play(Marshalls.base64_to_raw(d.tape), d.get("downs"))
	var sheet := Image.create(side * from.size(), side * moments.size(), false, Image.FORMAT_RGB8)
	var last := 0
	for m: int in moments:
		last = maxi(last, m)
	for f in last + 1:
		await process_frame
		var row := moments.find(f)
		if row < 0:
			continue
		var sk := s.anim.skel
		var p := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin + Vector3(0, look_t, 0)
		var fw := sk.global_basis.z
		fw.y = 0.0
		fw = fw.normalized() if fw.length() > 0.2 else Vector3.BACK
		for i in from.size():
			var c: Camera3D = vps[i].get_camera_3d()
			c.fov = 34.0
			c.global_position = p + fw.rotated(Vector3.UP, deg_to_rad(float(from[i]))) * dist_t + Vector3(0, 0.25, 0)
			c.look_at(p)
			vps[i].render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		for i in from.size():
			var im := vps[i].get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, side, side), Vector2i(i * side, row * side))
		print("moment ", f, " tick ", s.play_i / 3, " at ", s.sim.pos)
	sheet.save_jpg("%s/%s.jpg" % [out_dir, name_t], 0.92)
