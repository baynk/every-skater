extends SceneTree
## Pictures of the engine's motion vectors while the skater rides (what temporal antialiasing goes by): those of shirt and trousers have to
## go on from those of head, arms and shoes.
##   godot --fixed-fps 60 --path game --resolution 1280x720 -s res://tests/cloth_mv.gd -- OUT_DIR FRAME,FRAME
var out := ""
var at: Array = []
var n := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	at = Array(a[1].split(",")).map(func(z: String) -> int: return int(z))
	DirAccess.make_dir_recursive_absolute(out)
	root.add_child((load("res://src/lot.tscn") as PackedScene).instantiate())
	root.use_taa = true
	_go.call_deferred()


func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _go() -> void:
	for i in 400:
		await process_frame
		if i == 30:
			_key(KEY_W, true)
		if i == 150:
			_key(KEY_E, true)
		var want: bool = (i in at) or ((i - 1) in at)
		root.debug_draw = Viewport.DEBUG_DRAW_MOTION_VECTORS if want and not (i in at) else Viewport.DEBUG_DRAW_DISABLED
		if want:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%03d_%s.jpg" % [out, i, "plain" if i in at else "vectors"], 0.95)
		if i > int(at.max()) + 2:
			break
	quit()
