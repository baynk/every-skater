extends SceneTree
## Eight places of the game as it is played (its own loading, its own way to the title), each twice a second apart.   -- --out=ABS_DIR --nosave=1        (tools/art/same.py)

const FROM := 2400

var out := ""
var wanted := PackedStringArray()      # which starts (none said: the first eight)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--places="):
			wanted = a.get_slice("=", 1).split(",")
	root.add_child((load("res://src/art/painter.gd") as GDScript).new())
	change_scene_to_file.call_deferred("res://src/main.tscn")
	_go.call_deferred()


func _go() -> void:
	var t := Time.get_ticks_msec()
	while (current_scene == null or current_scene.get("mode") == null or current_scene.mode == "boot" or current_scene.get("stage") == null) and Time.get_ticks_msec() - t < 100000:
		await process_frame
	var art: GDScript = load("res://src/art/art_director.gd")
	while not (art.current != null and is_instance_valid(art.current) and art.current.warmed >= 1.0) and Time.get_ticks_msec() - t < 100000:
		await process_frame
	# (the shaders' clock and the scaler's turn go by pictures since the start: both runs begin at the same one, however many their loading took)
	if Engine.get_process_frames() >= FROM:
		print("too many pictures for the loading: ", Engine.get_process_frames())
	while Engine.get_process_frames() < FROM:
		await process_frame
	for n: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		if n.name != &"Sharp":
			n.visible = false
	var c := Camera3D.new()
	c.fov = 62.0
	c.far = 900.0
	root.add_child(c)
	var k := 0
	var n := 0
	for s: Dictionary in current_scene.stage.meta.spawns:
		if s.id == "start":
			continue
		n += 1
		if (wanted.is_empty() and k >= 8) or (not wanted.is_empty() and not wanted.has(str(n - 1))):
			continue
		var p := Vector3(s.pos[0], s.pos[1], s.pos[2])
		var v := Vector3(s.dir[0], s.dir[1], s.dir[2]).normalized()
		c.look_at_from_position(p - v * 3.5 + Vector3(0.0, 1.7, 0.0), p + v * 4.0 + Vector3(0.0, 0.9, 0.0), Vector3.UP)
		for i in 100:
			c.make_current()
			if i == 2:
				art.current.adapt_now()
			await process_frame
		for q in 2:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("%d_%s.png" % [k, "ab"[q]]))
			for i in 60:
				c.make_current()
				await process_frame
		k += 1
	print("places ", k)
	quit()
