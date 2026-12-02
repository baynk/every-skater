extends SceneTree
## The real game with the hooks the art desk asks for already in place, so that they can be looked at before anybody builds them in:
## PLAY_PORT=7790; godot --path game --resolution 1920x1080 --fixed-fps 60 -s res://src/art/ingame.gd -- --drive=7790 --state [--nofollow] [--upscale] [--nofuzz] [--pairs=DIR]
## then tools/play.py as usual. With --pairs, a file DIR/want.txt holding a path asks for the next picture twice more: without the rider's
## shadow (PATH_him.png) and without the rider (PATH_bare.png), so that what is him can be told from what lies behind him.

var told: Node = null
var pairs := ""
var busy := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pairs="):
			pairs = a.substr(8)
			RenderingServer.frame_post_draw.connect(_drawn)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


func _process(_dt: float) -> bool:
	if current_scene == null or current_scene.get("session") == null or told == current_scene.session:
		return false
	var A: GDScript = load("res://src/art/art_director.gd")
	if A.current == null:
		return false
	told = current_scene.session
	if not OS.get_cmdline_user_args().has("--nofollow"):
		A.current.follow(told)
	if OS.get_cmdline_user_args().has("--upscale"):
		A.setup_viewport(get_root())
	if OS.get_cmdline_user_args().has("--nofuzz"):                # to see what the engine's RIM does (it knows no shadow)
		for mi in current_scene.find_children("*", "MeshInstance3D", true, false):
			for k in mi.get_surface_override_material_count():
				var m: Material = mi.get_surface_override_material(k)
				if m is ShaderMaterial and m.get_shader_parameter("fuzz") != null:
					m.set_shader_parameter("fuzz", 0.0)
					print("no fuzz on ", mi.name)
	print("art hooks in")
	return false


func _drawn() -> void:
	if busy or told == null or not FileAccess.file_exists(pairs.path_join("want.txt")):
		return
	busy = true
	var base := FileAccess.get_file_as_string(pairs.path_join("want.txt")).strip_edges()
	DirAccess.remove_absolute(pairs.path_join("want.txt"))
	var A: GDScript = load("res://src/art/art_director.gd")
	var his: Array[GeometryInstance3D] = []
	for g in current_scene.find_children("*", "GeometryInstance3D", true, false):
		if not A.current.is_ancestor_of(g) and g.is_visible_in_tree():
			his.append(g)
	# nor what is written over the picture: its dark band lies across his feet
	var over: Array = []
	for q in get_root().find_children("*", "CanvasLayer", true, false):
		if q.visible:
			over.append(q)
			q.visible = false
	var was: Array[int] = []
	for g in his:
		was.append(g.cast_shadow)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_again(8, base + "_him.png")
	for g in his:
		g.visible = false
	_again(12, base + "_bare.png")
	for i in his.size():
		his[i].visible = true
		his[i].cast_shadow = was[i] as GeometryInstance3D.ShadowCastingSetting
	for q in over:
		q.visible = true
	_again(8, "")
	busy = false


func _again(n: int, path: String) -> void:
	for i in n:
		RenderingServer.force_draw(false, 0.0)                  # no time goes by: leaves stay where they are
	if path != "":
		get_root().get_texture().get_image().save_png(path)
