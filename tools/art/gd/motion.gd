extends SceneTree
## The real game in motion, picture by picture, with one way of smoothing edges after the other: the same seconds of the same tapes for each.
## godot --embedded -d --ignore-error-breaks --fixed-fps 60 --resolution 1920x1080 --path game -s ABS/tools/art/gd/motion.gd -- --nosave=1 --warm=0 --hud=0 --job=ABS.json
## job: {"tapes": DIR, "out": DIR, "segs": [{"tape", "t", "n"}], "modes": [{"name", "aa": "taa"|"mfxt"|"mfxs"|"fsr2"|"none" (several with +: msaa2, msaa4, smaa, fxaa), "lines" (0: as many as the window's) or "scale", "mip", "shadow": 0..5}],
##       "crop": [x, y, w, h] (nothing: all of it)}     pictures: out/MODE/SEG/fNNN.jpg      (a "mode" without "aa" is what the game itself does in a window of that size)

var job: Dictionary
var mi := 0
var si := 0
var state := "wait"
var waited := 0
var got := 0
var dir := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--job="):
			job = JSON.parse_string(FileAccess.get_file_as_string(a.substr(6)))
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


func _process(_dt: float) -> bool:
	var m := current_scene
	waited += 1
	if waited > 60 * 300:
		print("gave up waiting in ", state)
		quit()
		return true
	if m == null or m.get("session") == null or m.session == null or m.mode == "load":
		return false
	match state:
		"wait":
			if m.mode != "title":
				return false
			_mode()
			_seg(m)
		"go":
			if m.mode != "run":
				return false
			var s: Dictionary = job.segs[si]
			var left: int = int(round(s.t * 60.0)) - int(m.session.play_i / 6)
			RenderingServer.render_loop_enabled = left < 45
			if left <= 0:
				state = "film"
				got = 0
		"film":
			var im := root.get_texture().get_image()
			if job.has("crop") and (job.crop as Array).size() == 4:
				im = im.get_region(Rect2i(job.crop[0], job.crop[1], job.crop[2], job.crop[3]))
			im.save_jpg(dir.path_join("f%03d.jpg" % got), 0.97)
			got += 1
			if got >= int(job.segs[si].n):
				si += 1
				if si >= job.segs.size():
					si = 0
					mi += 1
					print("mode done ", job.modes[mi - 1].name, " ", Time.get_ticks_msec())
					if mi >= job.modes.size():
						quit()
						return true
					_mode()
				_seg(m)
	return false


func _seg(m: Node) -> void:
	waited = 0
	dir = String(job.out).path_join(job.modes[mi].name).path_join(str(si))
	DirAccess.make_dir_recursive_absolute(dir)
	m.play_tape(String(job.tapes).path_join(job.segs[si].tape + ".json"))
	state = "go"


func _mode() -> void:
	(load(get_script().resource_path.get_base_dir().path_join("aa.gd")) as GDScript).put(root, job.modes[mi])
