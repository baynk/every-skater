extends SceneTree
## Where the game's own camera is and looks on a tape, ten times a second (headless, nothing is drawn):
## godot --headless --fixed-fps 60 --path game -s ABS/tools/art/gd/camway.gd -- --nosave=1 --tape=ABS.json --tape_tail=600 --way=ABS_OUT.json

var out := ""
var rows: Array = []
var n := 0
var idle := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--way="):
			out = a.substr(6)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


func _process(_dt: float) -> bool:
	n += 1
	var m := current_scene
	if m == null or m.get("session") == null or m.session == null or m.mode != "run":
		idle += 1
		if idle > 3600 or not rows.is_empty() and idle > 120:
			return _done()
		return false
	var s: Node = m.session
	if s.play_i + 3 > s.playing.size() and not rows.is_empty():
		return _done()
	if n % 6 == 0:
		var c := root.get_viewport().get_camera_3d()
		if c != null:
			var f := -c.global_transform.basis.z
			var p := c.global_position
			rows.append([s.play_i / 360.0, p.x, p.y, p.z, f.x, f.y, f.z, c.fov, s.sim.pos.x, s.sim.pos.y, s.sim.pos.z])
	return false


func _done() -> bool:
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f.close()
	print("way ", rows.size())
	quit()
	return true
